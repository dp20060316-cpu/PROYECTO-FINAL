package edu.uta.academic.controller;

import edu.uta.common.StoredProcedureExecutor;
import edu.uta.common.UsuarioActual;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * Portal del estudiante: todo se filtra por el estudiante autenticado
 * (cabecera X-Estudiante-Id que agrega el gateway a partir del token).
 */
@RestController
@RequestMapping("/api/academico/me")
public class MiPortalController {

    private final StoredProcedureExecutor sp;

    public MiPortalController(StoredProcedureExecutor sp) {
        this.sp = sp;
    }

    @GetMapping
    public Map<String, Object> perfil(HttpServletRequest req) {
        return sp.queryOne("sp_Estudiante_Obtener", Map.of("id", UsuarioActual.estudianteId(req)));
    }

    @GetMapping("/indice")
    public Map<String, Object> indice(HttpServletRequest req) {
        return sp.queryOne("sp_Estudiante_Indice", Map.of("id", UsuarioActual.estudianteId(req)));
    }

    /** Historial completo: asignaturas cursadas y en curso, con notas. */
    @GetMapping("/notas")
    public List<Map<String, Object>> notas(HttpServletRequest req) {
        return sp.query("sp_Inscripcion_ListarPorEstudiante", Map.of("estudianteId", UsuarioActual.estudianteId(req)));
    }

    /** Secciones disponibles del periodo activo para su carrera. */
    @GetMapping("/oferta")
    public List<Map<String, Object>> oferta(HttpServletRequest req) {
        return sp.query("sp_Seccion_OfertaEstudiante", Map.of("estudianteId", UsuarioActual.estudianteId(req)));
    }

    @PostMapping("/inscripciones")
    @ResponseStatus(HttpStatus.CREATED)
    public Map<String, Object> inscribir(HttpServletRequest req, @RequestBody Map<String, Object> body) {
        return sp.queryOne("sp_Inscripcion_Crear", StoredProcedureExecutor.params(
                "estudianteId", UsuarioActual.estudianteId(req), "seccionId", body.get("seccionId")));
    }

    @DeleteMapping("/inscripciones/{seccionId:\\d+}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void retirar(HttpServletRequest req, @PathVariable int seccionId) {
        sp.execute("sp_Inscripcion_Retirar", StoredProcedureExecutor.params(
                "estudianteId", UsuarioActual.estudianteId(req), "seccionId", seccionId));
    }
}
