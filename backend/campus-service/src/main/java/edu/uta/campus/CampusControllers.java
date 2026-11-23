package edu.uta.campus;

import edu.uta.common.CrudController;
import edu.uta.common.StoredProcedureExecutor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

public final class CampusControllers {

    private CampusControllers() {
    }

    @RestController
    @RequestMapping("/api/campus/recintos")
    public static class RecintoController extends CrudController {
        public RecintoController(StoredProcedureExecutor sp) {
            super(sp, "Recinto", List.of("codigo", "nombre", "direccion", "ciudad", "latitud", "longitud",
                    "telefono", "horario", "esSede"));
        }

        /** Recintos ordenados por distancia (km) a la ubicación del usuario. */
        @GetMapping("/cercanos")
        public List<Map<String, Object>> cercanos(@RequestParam double lat, @RequestParam double lng) {
            if (lat < -90 || lat > 90 || lng < -180 || lng > 180) {
                throw new IllegalArgumentException("Coordenadas fuera de rango.");
            }
            return sp.query("sp_Recinto_Cercanos", StoredProcedureExecutor.params("latitud", lat, "longitud", lng));
        }

        @GetMapping("/{id:\\d+}/aulas")
        public List<Map<String, Object>> aulas(@PathVariable int id) {
            return sp.query("sp_Aula_ListarPorRecinto", Map.of("recintoId", id));
        }
    }

    @RestController
    @RequestMapping("/api/campus/aulas")
    public static class AulaController extends CrudController {
        public AulaController(StoredProcedureExecutor sp) {
            super(sp, "Aula", List.of("recintoId", "codigo", "edificio", "piso", "capacidad", "tipo",
                    "latitud", "longitud", "equipamiento"));
        }

        @GetMapping("/buscar")
        public List<Map<String, Object>> buscar(@RequestParam String texto) {
            return sp.query("sp_Aula_Buscar", Map.of("texto", texto.trim()));
        }
    }
}
