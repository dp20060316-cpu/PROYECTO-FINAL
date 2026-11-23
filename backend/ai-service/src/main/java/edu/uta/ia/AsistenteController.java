package edu.uta.ia;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/ia")
public class AsistenteController {

    private final AsistenteService asistente;

    public AsistenteController(AsistenteService asistente) {
        this.asistente = asistente;
    }

    public record ChatRequest(String mensaje, List<AsistenteService.Mensaje> historial) {
    }

    @PostMapping("/chat")
    public AsistenteService.Respuesta chat(@RequestBody ChatRequest req,
                                           @RequestHeader(value = "X-Estudiante-Id", required = false) Integer estudianteId) {
        if (req.mensaje() == null || req.mensaje().isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Escribe una pregunta.");
        }
        if (req.mensaje().length() > 1000) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "La pregunta es demasiado larga (máximo 1000 caracteres).");
        }
        return asistente.responder(req.mensaje().trim(), req.historial(), estudianteId);
    }

    /** Indica si la IA completa (Ollama) está disponible o si se usa el modo básico. */
    @GetMapping("/estado")
    public Map<String, Object> estado() {
        OllamaClient.Estado e = asistente.estadoIa();
        return Map.of("ollamaActivo", e.servidorActivo(), "modeloInstalado", e.modeloInstalado(),
                "modelo", e.modelo(), "modo", e.listo() ? "ia" : "basico");
    }

    @ExceptionHandler(ResponseStatusException.class)
    public org.springframework.http.ResponseEntity<Map<String, String>> error(ResponseStatusException ex) {
        return org.springframework.http.ResponseEntity.status(ex.getStatusCode()).body(Map.of("error", String.valueOf(ex.getReason())));
    }
}
