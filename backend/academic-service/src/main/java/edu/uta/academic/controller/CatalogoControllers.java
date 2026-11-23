package edu.uta.academic.controller;

import edu.uta.common.CrudController;
import edu.uta.common.StoredProcedureExecutor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

/**
 * CRUD de los catálogos académicos. Cada clase solo declara la entidad y sus campos;
 * el trabajo lo hacen los Stored Procedures sp_[Entidad]_Listar/Obtener/Crear/Actualizar/Eliminar.
 */
public final class CatalogoControllers {

    private CatalogoControllers() {
    }

    @RestController
    @RequestMapping("/api/academico/carreras")
    public static class CarreraController extends CrudController {
        public CarreraController(StoredProcedureExecutor sp) {
            super(sp, "Carrera", List.of("codigo", "nombre", "facultad", "duracionAnios"));
        }
    }

    @RestController
    @RequestMapping("/api/academico/periodos")
    public static class PeriodoController extends CrudController {
        public PeriodoController(StoredProcedureExecutor sp) {
            super(sp, "Periodo", List.of("nombre", "fechaInicio", "fechaFin", "inscripcionAbierta", "activo"));
        }
    }

    @RestController
    @RequestMapping("/api/academico/asignaturas")
    public static class AsignaturaController extends CrudController {
        public AsignaturaController(StoredProcedureExecutor sp) {
            super(sp, "Asignatura", List.of("codigo", "nombre", "creditos", "carreraId", "cuatrimestre"));
        }
    }

    @RestController
    @RequestMapping("/api/academico/secciones")
    public static class SeccionController extends CrudController {
        public SeccionController(StoredProcedureExecutor sp) {
            super(sp, "Seccion", List.of("asignaturaId", "periodoId", "numero", "profesor", "aulaId", "horario", "cupo"));
        }

        /** Lista de estudiantes inscritos en una sección (para calificar). */
        @GetMapping("/{id:\\d+}/estudiantes")
        public List<Map<String, Object>> estudiantes(@PathVariable int id) {
            return sp.query("sp_Inscripcion_ListarPorSeccion", Map.of("seccionId", id));
        }
    }

    @RestController
    @RequestMapping("/api/academico")
    public static class AdminAcademicoController {
        private final StoredProcedureExecutor sp;

        public AdminAcademicoController(StoredProcedureExecutor sp) {
            this.sp = sp;
        }

        /** Registrar o corregir la nota final de una inscripción. */
        @PutMapping("/inscripciones/{id:\\d+}/nota")
        public Map<String, Object> calificar(@PathVariable int id, @RequestBody Map<String, Object> body) {
            return sp.queryOne("sp_Inscripcion_Calificar", StoredProcedureExecutor.params("id", id, "nota", body.get("nota")));
        }

        @GetMapping("/dashboard")
        public Map<String, Object> dashboard() {
            return sp.queryOne("sp_Dashboard_Resumen", Map.of());
        }
    }
}
