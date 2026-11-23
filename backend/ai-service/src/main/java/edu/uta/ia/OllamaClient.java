package edu.uta.ia;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.net.http.HttpClient;
import java.time.Duration;
import java.util.List;
import java.util.Map;

/**
 * Cliente de Ollama (https://ollama.com): ejecuta modelos de lenguaje gratis y localmente.
 * API usada: GET /api/tags (modelos instalados) y POST /api/chat.
 */
@Component
public class OllamaClient {

    private static final Logger log = LoggerFactory.getLogger(OllamaClient.class);
    private static final ParameterizedTypeReference<Map<String, Object>> JSON = new ParameterizedTypeReference<>() {
    };

    public record Estado(boolean servidorActivo, boolean modeloInstalado, String modelo) {
        public boolean listo() {
            return servidorActivo && modeloInstalado;
        }
    }

    private final RestClient rapido;   // para consultar el estado
    private final RestClient lento;    // para generar respuestas
    private final String modelo;

    private volatile Estado ultimoEstado;
    private volatile long estadoValidoHasta;

    public OllamaClient(@Value("${uta.ia.ollama-url}") String url,
                        @Value("${uta.ia.modelo}") String modelo,
                        @Value("${uta.ia.timeout-segundos}") long timeout) {
        this.modelo = modelo;
        this.rapido = crear(url, Duration.ofSeconds(3));
        this.lento = crear(url, Duration.ofSeconds(timeout));
    }

    private static RestClient crear(String url, Duration lectura) {
        HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(2)).build();
        JdkClientHttpRequestFactory factory = new JdkClientHttpRequestFactory(http);
        factory.setReadTimeout(lectura);
        return RestClient.builder().baseUrl(url).requestFactory(factory).build();
    }

    /** Verifica (con caché de 15 s) si Ollama está encendido y si el modelo está descargado. */
    @SuppressWarnings("unchecked")
    public Estado estado() {
        if (ultimoEstado != null && System.currentTimeMillis() < estadoValidoHasta) {
            return ultimoEstado;
        }
        Estado e;
        try {
            Map<String, Object> tags = rapido.get().uri("/api/tags").retrieve().body(JSON);
            List<Map<String, Object>> modelos = tags == null ? List.of()
                    : (List<Map<String, Object>>) tags.getOrDefault("models", List.of());
            boolean instalado = modelos.stream().map(m -> String.valueOf(m.get("name")))
                    .anyMatch(n -> n.equals(modelo) || n.equals(modelo + ":latest"));
            e = new Estado(true, instalado, modelo);
        } catch (Exception ex) {
            e = new Estado(false, false, modelo);
        }
        ultimoEstado = e;
        estadoValidoHasta = System.currentTimeMillis() + 15_000;
        return e;
    }

    /**
     * Carga el modelo en memoria al iniciar el servicio (la primera carga tarda ~1 minuto),
     * así el primer estudiante no tiene que esperar.
     */
    @org.springframework.context.event.EventListener(org.springframework.boot.context.event.ApplicationReadyEvent.class)
    public void precalentar() {
        Thread.ofVirtual().start(() -> {
            if (!estado().listo()) {
                log.info("IA local no disponible ({}). El asistente usará el modo básico.", modelo);
                return;
            }
            try {
                long inicio = System.currentTimeMillis();
                lento.post().uri("/api/generate")
                        .body(Map.of("model", modelo, "prompt", "", "keep_alive", "60m"))
                        .retrieve().toBodilessEntity();
                log.info("Modelo {} cargado en memoria en {} ms", modelo, System.currentTimeMillis() - inicio);
            } catch (Exception e) {
                log.warn("No se pudo precargar el modelo: {}", e.getMessage());
            }
        });
    }

    @SuppressWarnings("unchecked")
    public String chat(List<Map<String, String>> mensajes) {
        Map<String, Object> peticion = Map.of(
                "model", modelo,
                "messages", mensajes,
                "stream", false,
                "keep_alive", "60m",   // mantiene el modelo en memoria para responder rápido
                "options", Map.of("temperature", 0.1, "num_ctx", 8192));
        long inicio = System.currentTimeMillis();
        Map<String, Object> r = lento.post().uri("/api/chat").body(peticion).retrieve().body(JSON);
        log.info("Respuesta de Ollama ({}) en {} ms", modelo, System.currentTimeMillis() - inicio);
        Map<String, Object> mensaje = r == null ? null : (Map<String, Object>) r.get("message");
        String contenido = mensaje == null ? null : (String) mensaje.get("content");
        if (contenido == null || contenido.isBlank()) {
            throw new IllegalStateException("Ollama devolvió una respuesta vacía");
        }
        return contenido.trim();
    }
}
