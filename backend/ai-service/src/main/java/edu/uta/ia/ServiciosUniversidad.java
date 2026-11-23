package edu.uta.ia;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

import java.util.List;
import java.util.Map;

/**
 * Consulta a los demás microservicios (vía Eureka) para obtener datos reales
 * con los que el asistente responde. Si un servicio no responde, devuelve vacío
 * para que el asistente siga funcionando con el resto de la información.
 */
@Component
public class ServiciosUniversidad {

    private static final Logger log = LoggerFactory.getLogger(ServiciosUniversidad.class);
    private static final ParameterizedTypeReference<List<Map<String, Object>>> LISTA = new ParameterizedTypeReference<>() {
    };
    private static final ParameterizedTypeReference<Map<String, Object>> OBJETO = new ParameterizedTypeReference<>() {
    };

    private static final String ACADEMICO = "http://academic-service/api/academico";
    private static final String CAMPUS = "http://campus-service/api/campus";
    private static final String COMUNICACION = "http://announcement-service/api";

    private final RestClient http;

    public ServiciosUniversidad(RestClient.Builder restClientBalanceado) {
        this.http = restClientBalanceado.build();
    }

    public Map<String, Object> perfil(int estudianteId) {
        return objeto(ACADEMICO + "/me", estudianteId);
    }

    public Map<String, Object> indice(int estudianteId) {
        return objeto(ACADEMICO + "/me/indice", estudianteId);
    }

    public List<Map<String, Object>> notas(int estudianteId) {
        return lista(ACADEMICO + "/me/notas", estudianteId);
    }

    public List<Map<String, Object>> oferta(int estudianteId) {
        return lista(ACADEMICO + "/me/oferta", estudianteId);
    }

    public List<Map<String, Object>> anunciosVigentes() {
        return lista(COMUNICACION + "/anuncios/vigentes", null);
    }

    public List<Map<String, Object>> buscarProcesos(String pregunta) {
        return lista(COMUNICACION + "/procesos/buscar?q={q}", null, pregunta);
    }

    public List<Map<String, Object>> recintos() {
        return lista(CAMPUS + "/recintos", null);
    }

    public List<Map<String, Object>> aulas() {
        return lista(CAMPUS + "/aulas", null);
    }

    public List<Map<String, Object>> buscarAulas(String texto) {
        return lista(CAMPUS + "/aulas/buscar?texto={t}", null, texto);
    }

    private List<Map<String, Object>> lista(String url, Integer estudianteId, Object... variables) {
        try {
            RestClient.RequestHeadersSpec<?> req = http.get().uri(url, variables);
            if (estudianteId != null) req.header("X-Estudiante-Id", estudianteId.toString());
            List<Map<String, Object>> r = req.retrieve().body(LISTA);
            return r == null ? List.of() : r;
        } catch (Exception e) {
            log.warn("No se pudo consultar {}: {}", url, e.getMessage());
            return List.of();
        }
    }

    private Map<String, Object> objeto(String url, Integer estudianteId) {
        try {
            RestClient.RequestHeadersSpec<?> req = http.get().uri(url);
            if (estudianteId != null) req.header("X-Estudiante-Id", estudianteId.toString());
            Map<String, Object> r = req.retrieve().body(OBJETO);
            return r == null ? Map.of() : r;
        } catch (Exception e) {
            log.warn("No se pudo consultar {}: {}", url, e.getMessage());
            return Map.of();
        }
    }
}
