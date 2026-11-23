package edu.uta.ia;

import edu.uta.ia.AsistenteService.Contexto;
import edu.uta.ia.AsistenteService.Tema;

import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

import static edu.uta.ia.AsistenteService.aula;
import static edu.uta.ia.AsistenteService.num;

/**
 * Modo básico (sin modelo de IA): construye la respuesta directamente con los datos recuperados.
 * Garantiza que el asistente siempre responda con información correcta, aunque Ollama no esté instalado.
 */
final class RespuestaBasica {

    private RespuestaBasica() {
    }

    static String generar(Contexto c, Set<Tema> temas) {
        StringBuilder sb = new StringBuilder();
        String nombre = c.perfil.isEmpty() ? "" : " " + String.valueOf(c.perfil.get("nombres")).split(" ")[0];

        if (temas.contains(Tema.SALUDO) && temas.size() == 1) {
            return "¡Hola" + nombre + "! Soy **Atlas**, el asistente virtual de la UTA. Puedo ayudarte con:\n"
                    + "- Tus **notas** e **índice académico**\n"
                    + "- Tu **horario** y asignaturas inscritas\n"
                    + "- La **oferta** de secciones e **inscripción**\n"
                    + "- **Anuncios** y eventos\n"
                    + "- **Recintos** y ubicación de **aulas**\n"
                    + "- **Procesos**: becas, pagos, retiro, graduación, récord de notas y más.\n\n"
                    + "¿En qué te ayudo?";
        }

        boolean personal = temas.contains(Tema.NOTAS) || temas.contains(Tema.HORARIO)
                || temas.contains(Tema.INSCRIPCION) || temas.contains(Tema.PERFIL);
        if (personal && !c.esEstudiante) {
            sb.append("Las consultas personales (notas, horario, inscripción) están disponibles cuando inicias sesión como **estudiante**.\n\n");
        }

        if (temas.contains(Tema.PERFIL) && !c.perfil.isEmpty()) {
            sb.append("**Tus datos**\n")
                    .append("- Nombre: ").append(c.perfil.get("nombreCompleto")).append('\n')
                    .append("- Matrícula: **").append(c.perfil.get("matricula")).append("**\n")
                    .append("- Carrera: ").append(c.perfil.get("carrera")).append('\n')
                    .append("- Correo: ").append(c.perfil.get("correo")).append('\n')
                    .append("- Estado: ").append(c.perfil.get("estado")).append("\n\n");
        }

        if (temas.contains(Tema.NOTAS) && c.esEstudiante) {
            if (!c.indice.isEmpty()) {
                sb.append("Tu **índice académico** es **").append(num(c.indice.get("indiceGeneral"))).append("** (")
                        .append(c.indice.get("condicion")).append("). Has aprobado **")
                        .append(c.indice.get("creditosAprobados")).append(" créditos**.\n\n");
            }
            List<Map<String, Object>> calificadas = c.notas.stream().filter(n -> n.get("nota") != null).toList();
            if (!calificadas.isEmpty()) {
                sb.append("**Tus calificaciones**\n");
                for (Map<String, Object> n : calificadas) {
                    sb.append("- ").append(n.get("periodo")).append(" · ").append(n.get("asignatura")).append(": **")
                            .append(num(n.get("nota"))).append(" (").append(n.get("literal")).append(")**")
                            .append("Reprobada".equals(n.get("estado")) ? " ⚠️ reprobada" : "").append('\n');
                }
                sb.append('\n');
            }
        }

        List<Map<String, Object>> actuales = c.notas.stream()
                .filter(n -> Boolean.TRUE.equals(n.get("periodoActivo"))).toList();
        if ((temas.contains(Tema.HORARIO) || temas.contains(Tema.INSCRIPCION)) && c.esEstudiante) {
            if (actuales.isEmpty()) {
                sb.append("No tienes asignaturas inscritas en el periodo actual.\n\n");
            } else {
                sb.append("**Tus asignaturas de este periodo**\n");
                for (Map<String, Object> n : actuales) {
                    sb.append("- **").append(n.get("asignatura")).append("** (sec. ").append(n.get("numero")).append("): ")
                            .append(n.get("horario")).append(" · ").append(n.get("profesor")).append(" · ")
                            .append(aula(c, n.get("aulaId"))).append('\n');
                }
                sb.append('\n');
            }
        }

        if (temas.contains(Tema.INSCRIPCION) && !c.oferta.isEmpty()) {
            List<Map<String, Object>> libres = c.oferta.stream()
                    .filter(o -> !Boolean.TRUE.equals(o.get("inscrito")) && !Boolean.TRUE.equals(o.get("aprobada")))
                    .toList();
            boolean abierta = Boolean.TRUE.equals(c.oferta.get(0).get("inscripcionAbierta"));
            sb.append("La inscripción del periodo **").append(c.oferta.get(0).get("periodo")).append("** está **")
                    .append(abierta ? "abierta" : "cerrada").append("**.");
            if (!libres.isEmpty()) {
                sb.append(" Secciones que puedes tomar:\n");
                for (Map<String, Object> o : libres) {
                    int cupos = ((Number) o.get("disponibles")).intValue();
                    sb.append("- ").append(o.get("asignatura")).append(" sec. ").append(o.get("numero")).append(": ")
                            .append(o.get("horario")).append(" · ")
                            .append(cupos > 0 ? cupos + " cupos" : "**sin cupo**").append('\n');
                }
            }
            sb.append("\nPuedes inscribirte desde el menú **Inscripción**.\n\n");
        }

        List<Map<String, Object>> anuncios = anunciosRelacionados(c);
        if (!anuncios.isEmpty()) {
            sb.append(anuncios.size() < c.anuncios.size() ? "**Anuncios relacionados**\n" : "**Anuncios vigentes**\n");
            for (Map<String, Object> a : anuncios.stream().limit(5).toList()) {
                sb.append("- **").append(a.get("titulo")).append("**: ").append(a.get("contenido")).append('\n');
            }
            sb.append('\n');
        }

        if (!c.aulasMencionadas.isEmpty()) {
            for (Map<String, Object> a : c.aulasMencionadas) {
                sb.append("El aula **").append(a.get("codigo")).append("** está en el **").append(a.get("recinto"))
                        .append("**, ").append(a.get("edificio")).append(", piso ").append(a.get("piso"))
                        .append(" (").append(String.valueOf(a.get("tipo")).toLowerCase()).append(", capacidad ")
                        .append(a.get("capacidad")).append("). Puedes verla en el menú **Recintos**.\n");
            }
            sb.append('\n');
        } else if (!c.recintos.isEmpty()) {
            sb.append("**Nuestros recintos**\n");
            for (Map<String, Object> r : c.recintos) {
                sb.append("- **").append(r.get("nombre")).append("**: ").append(r.get("direccion")).append(", ")
                        .append(r.get("ciudad")).append(". Tel. ").append(r.get("telefono")).append(". ")
                        .append(r.get("horario")).append('\n');
            }
            sb.append("\nEn el menú **Recintos** puedes ver el mapa y cuál te queda más cerca.\n\n");
        }

        if (!c.procesos.isEmpty() && (sb.isEmpty() || !personal)) {
            Map<String, Object> p = c.procesos.get(0);
            sb.append("**").append(p.get("titulo")).append("**\n").append(p.get("descripcion")).append('\n');
            if (p.get("pasos") != null) sb.append("\n**Pasos:**\n").append(formatearPasos((String) p.get("pasos"))).append('\n');
            if (p.get("requisitos") != null) sb.append("\n**Requisitos:** ").append(p.get("requisitos")).append('\n');
            if (p.get("departamento") != null) sb.append("\n_Responsable: ").append(p.get("departamento")).append("_\n");
            if (c.procesos.size() > 1) {
                sb.append("\nTambién te puede interesar: ")
                        .append(c.procesos.stream().skip(1).map(x -> "**" + x.get("titulo") + "**").collect(Collectors.joining(", ")))
                        .append(".\n");
            }
        }

        if (sb.isEmpty()) {
            return "No encontré información sobre eso en la base de conocimiento institucional. "
                    + "Te recomiendo escribir a **registro@uta.edu.do** o llamar al **809-555-1000, ext. 1201**.\n\n"
                    + "Puedes preguntarme, por ejemplo: *¿Cuál es mi índice?*, *¿Cómo solicito una beca?*, "
                    + "*¿Dónde queda el SD-LAB1?* o *¿Qué anuncios hay?*";
        }
        return sb.toString().trim();
    }

    private static final Set<String> GENERICAS = Set.of("anuncio", "anuncios", "noticia", "noticias", "aviso", "avisos",
            "evento", "eventos", "novedad", "novedades", "comunicado", "cuando", "donde", "nuevo", "pasando", "actividad", "actividades");

    /**
     * Si la pregunta menciona algo concreto (ej. "exámenes finales"), devuelve solo los anuncios que lo contienen;
     * si pregunta en general ("¿qué anuncios hay?"), devuelve todos.
     */
    private static List<Map<String, Object>> anunciosRelacionados(Contexto c) {
        List<String> raices = java.util.Arrays.stream(c.pregunta.replaceAll("[^a-z0-9ñ ]", " ").split("\\s+"))
                .filter(p -> p.length() >= 5 && !GENERICAS.contains(p))
                .map(p -> p.substring(0, Math.min(6, p.length())))
                .toList();
        if (raices.isEmpty()) return c.anuncios;
        List<Map<String, Object>> rel = c.anuncios.stream().filter(a -> {
            String t = AsistenteService.normalizar(a.get("titulo") + " " + a.get("contenido"));
            return raices.stream().anyMatch(t::contains);
        }).toList();
        return rel.isEmpty() ? c.anuncios : rel;
    }

    /** "1. Paso uno. 2. Paso dos." -> una línea por paso. */
    private static String formatearPasos(String pasos) {
        return pasos.replaceAll("\\s*(\\d+)\\.\\s", "\n$1. ").trim();
    }
}
