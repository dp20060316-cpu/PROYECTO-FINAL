package edu.uta.comunicacion;

import edu.uta.common.CrudController;
import edu.uta.common.StoredProcedureExecutor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.text.Normalizer;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

public final class ComunicacionControllers {

    private ComunicacionControllers() {
    }

    @RestController
    @RequestMapping("/api/anuncios")
    public static class AnuncioController extends CrudController {
        public AnuncioController(StoredProcedureExecutor sp) {
            super(sp, "Anuncio", List.of("titulo", "contenido", "categoria", "recintoId",
                    "fechaPublicacion", "fechaExpiracion", "destacado"));
        }

        @GetMapping("/vigentes")
        public List<Map<String, Object>> vigentes() {
            return sp.query("sp_Anuncio_ListarVigentes");
        }
    }

    @RestController
    @RequestMapping("/api/procesos")
    public static class ProcesoController extends CrudController {

        /** Palabras sin significado que no sirven para buscar. */
        private static final Set<String> IGNORAR = Set.of(
                "como", "cual", "cuales", "cuando", "donde", "que", "quien", "para", "por", "puedo", "hacer",
                "tengo", "quiero", "necesito", "saber", "sobre", "una", "uno", "los", "las", "del", "con", "mis",
                "mi", "esta", "este", "eso", "hay", "hola", "favor", "porfa", "debo", "seria", "cuanto", "cuanta",
                "son", "ser", "algo", "info", "informacion", "the", "dime", "decir", "explica", "explicame", "pasos");

        public ProcesoController(StoredProcedureExecutor sp) {
            super(sp, "Proceso", List.of("titulo", "categoria", "descripcion", "pasos", "requisitos",
                    "departamento", "palabrasClave"));
        }

        /**
         * Busca los procesos más relevantes para una pregunta en lenguaje natural.
         * Normaliza el texto (sin acentos), quita palabras vacías y recorta cada palabra a su raíz
         * (6 letras) para que "inscribirme" encuentre "inscripción".
         */
        @GetMapping("/buscar")
        public List<Map<String, Object>> buscar(@RequestParam String q) {
            String terminos = raices(q);
            if (terminos.isBlank()) return List.of();
            return sp.query("sp_Proceso_Buscar", Map.of("texto", terminos));
        }

        static String raices(String texto) {
            String sinAcentos = Normalizer.normalize(texto.toLowerCase(), Normalizer.Form.NFD)
                    .replaceAll("\\p{M}", "")
                    .replaceAll("[^a-z0-9ñ ]", " ");
            return Arrays.stream(sinAcentos.split("\\s+"))
                    .filter(p -> p.length() >= 3 && !IGNORAR.contains(p))
                    .map(p -> p.length() > 6 ? p.substring(0, 6)
                            : (p.length() >= 5 && p.endsWith("s") ? p.substring(0, p.length() - 1) : p))
                    .distinct()
                    .limit(12)
                    .collect(Collectors.joining(" "));
        }
    }
}
