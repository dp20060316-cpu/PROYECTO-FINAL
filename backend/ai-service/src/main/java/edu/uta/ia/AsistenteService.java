package edu.uta.ia;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.text.Normalizer;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Collectors;

/**
 * Cerebro del asistente. Funciona en 3 pasos (patrón RAG: Retrieval-Augmented Generation):
 * 1. Detecta los temas de la pregunta (notas, inscripción, anuncios, recintos...).
 * 2. Recupera datos REALES de los microservicios y de la base de conocimiento de procesos.
 * 3. Genera la respuesta con el modelo de IA local (Ollama) usando solo esos datos.
 *    Si Ollama no está disponible, arma una respuesta directa con los mismos datos (modo básico).
 */
@Service
public class AsistenteService {

    private static final Logger log = LoggerFactory.getLogger(AsistenteService.class);
    private static final Locale ES = Locale.forLanguageTag("es-DO");
    private static final Pattern CODIGO_AULA = Pattern.compile("\\b([A-Za-z]{2,4}-[A-Za-z0-9]{2,6})\\b");

    public enum Tema { SALUDO, PERFIL, NOTAS, HORARIO, INSCRIPCION, ANUNCIOS, RECINTOS }

    private static final Map<Tema, List<String>> CLAVES = new EnumMap<>(Tema.class);

    static {
        CLAVES.put(Tema.SALUDO, List.of("hola", "buenas", "buenos dias", "saludos", "gracias", "hey", "que tal"));
        CLAVES.put(Tema.PERFIL, List.of("matricula", "mi carrera", "que carrera", "mis datos", "perfil", "quien soy",
                "mi nombre", "mi correo", "mi recinto", "mi estado"));
        CLAVES.put(Tema.NOTAS, List.of("nota", "calific", "indice", "promedio", "aprob", "reprob", "record",
                "literal", "honor", "cum laude", "prueba academica", "credito", "rendimiento", "como voy"));
        CLAVES.put(Tema.HORARIO, List.of("horario", "clase", "materia", "asignatura", "profesor", "maestro",
                "cursando", "estoy inscrito", "mis secciones", "que tengo", "aula"));
        CLAVES.put(Tema.INSCRIPCION, List.of("inscri", "oferta", "seccion", "cupo", "retir", "selecci",
                "disponible", "puedo tomar", "matricular"));
        CLAVES.put(Tema.ANUNCIOS, List.of("anuncio", "noticia", "aviso", "evento", "novedad", "comunicado", "feria",
                "charla", "examen", "final", "que hay de nuevo", "pasando", "actividad", "corte de energia"));
        CLAVES.put(Tema.RECINTOS, List.of("recinto", "campus", "sede", "ubica", "direcc", "donde", "queda", "llegar",
                "mapa", "edificio", "laboratorio", "telefono", "santiago", "romana", "santo domingo", "auditorio"));
    }

    public record Mensaje(String rol, String texto) {
    }

    public record Respuesta(String respuesta, String fuente, String modelo, Set<Tema> temas) {
    }

    /** Datos recuperados para responder. */
    static class Contexto {
        Map<String, Object> perfil = Map.of();
        Map<String, Object> indice = Map.of();
        List<Map<String, Object>> notas = List.of();
        List<Map<String, Object>> oferta = List.of();
        List<Map<String, Object>> anuncios = List.of();
        List<Map<String, Object>> recintos = List.of();
        List<Map<String, Object>> aulasMencionadas = List.of();
        List<Map<String, Object>> procesos = List.of();
        Map<Object, Map<String, Object>> aulasPorId = Map.of();
        boolean esEstudiante;
        String pregunta = "";   // normalizada (minúsculas, sin acentos)
    }

    private final ServiciosUniversidad servicios;
    private final OllamaClient ollama;

    public AsistenteService(ServiciosUniversidad servicios, OllamaClient ollama) {
        this.servicios = servicios;
        this.ollama = ollama;
    }

    public OllamaClient.Estado estadoIa() {
        return ollama.estado();
    }

    public Respuesta responder(String pregunta, List<Mensaje> historial, Integer estudianteId) {
        String texto = normalizar(pregunta);
        Set<Tema> temas = detectarTemas(texto);
        Contexto ctx = recuperar(pregunta, texto, temas, estudianteId);

        OllamaClient.Estado estado = ollama.estado();
        if (estado.listo()) {
            try {
                String r = ollama.chat(mensajesParaModelo(ctx, historial, pregunta));
                return new Respuesta(r, "ollama", estado.modelo(), temas);
            } catch (Exception e) {
                log.warn("Ollama falló, se usa el modo básico: {}", e.getMessage());
            }
        }
        return new Respuesta(RespuestaBasica.generar(ctx, temas), "basico", null, temas);
    }

    // ------------------------------------------------------------------ 1. temas

    static Set<Tema> detectarTemas(String texto) {
        Set<Tema> temas = EnumSet.noneOf(Tema.class);
        CLAVES.forEach((tema, claves) -> {
            if (claves.stream().anyMatch(texto::contains)) temas.add(tema);
        });
        return temas;
    }

    static String normalizar(String s) {
        return Normalizer.normalize(s.toLowerCase(ES), Normalizer.Form.NFD).replaceAll("\\p{M}", "");
    }

    // ------------------------------------------------------------- 2. recuperar

    private Contexto recuperar(String original, String texto, Set<Tema> temas, Integer estudianteId) {
        Contexto c = new Contexto();
        c.esEstudiante = estudianteId != null;
        c.pregunta = texto;
        boolean soloSaludo = temas.equals(EnumSet.of(Tema.SALUDO));

        if (c.esEstudiante) {
            c.perfil = servicios.perfil(estudianteId);
            if (temas.contains(Tema.NOTAS)) c.indice = servicios.indice(estudianteId);
            if (temas.contains(Tema.NOTAS) || temas.contains(Tema.HORARIO) || temas.contains(Tema.INSCRIPCION)) {
                c.notas = servicios.notas(estudianteId);
            }
            if (temas.contains(Tema.INSCRIPCION)) c.oferta = servicios.oferta(estudianteId);
        }
        if (temas.contains(Tema.ANUNCIOS)) c.anuncios = servicios.anunciosVigentes();
        if (temas.contains(Tema.RECINTOS)) c.recintos = servicios.recintos();

        // Aulas: para mostrar dónde es cada clase y para preguntas como "¿dónde queda el SD-LAB1?"
        if (!c.notas.isEmpty() || !c.oferta.isEmpty() || temas.contains(Tema.RECINTOS)) {
            c.aulasPorId = servicios.aulas().stream().collect(Collectors.toMap(a -> a.get("id"), a -> a, (a, b) -> a));
        }
        List<Map<String, Object>> mencionadas = new ArrayList<>();
        Matcher m = CODIGO_AULA.matcher(original);
        while (m.find()) mencionadas.addAll(servicios.buscarAulas(m.group(1)));
        c.aulasMencionadas = mencionadas;

        if (!soloSaludo) c.procesos = servicios.buscarProcesos(original);

        // Pregunta general sin tema claro: dar los anuncios como apoyo
        if (temas.isEmpty() && c.procesos.isEmpty() && c.aulasMencionadas.isEmpty()) {
            c.anuncios = servicios.anunciosVigentes();
        }
        return c;
    }

    // --------------------------------------------------------------- 3. modelo

    private List<Map<String, String>> mensajesParaModelo(Contexto c, List<Mensaje> historial, String pregunta) {
        List<Map<String, String>> msgs = new ArrayList<>();
        msgs.add(Map.of("role", "system", "content", """
                Eres "Atlas", el asistente virtual oficial de la Universidad Tecnológica Atlántica (UTA), \
                en República Dominicana. Ayudas a los estudiantes con procesos, inscripción, notas, horarios, \
                anuncios y ubicación de recintos y aulas.

                Reglas obligatorias:
                1. Responde SIEMPRE en español, con tono amable, claro y breve (máximo 180 palabras).
                2. Usa ÚNICAMENTE la información del CONTEXTO INSTITUCIONAL. No inventes fechas, montos, nombres, \
                notas, horarios ni procesos.
                3. Si la respuesta no está en el contexto, dilo con honestidad y sugiere contactar al departamento \
                correspondiente (por defecto Registro: registro@uta.edu.do, ext. 1201).
                4. Para procesos usa pasos numerados. Usa **negritas** para los datos importantes y listas con "- ".
                5. Los datos personales del contexto pertenecen al estudiante que te escribe; puedes compartirlos con él.
                6. Si preguntan algo ajeno a la universidad, indica amablemente que solo atiendes temas institucionales.
                7. Cuando menciones un profesor, horario o aula, cópialo exactamente del bloque de ESA asignatura.
                8. No firmes los mensajes ni te despidas con tu nombre.
                """));
        msgs.add(Map.of("role", "system", "content", "CONTEXTO INSTITUCIONAL:\n" + construirContexto(c)));

        List<Mensaje> recientes = historial == null ? List.of()
                : historial.subList(Math.max(0, historial.size() - 6), historial.size());
        for (Mensaje h : recientes) {
            if (h == null || h.texto() == null || h.texto().isBlank()) continue;
            msgs.add(Map.of("role", "asistente".equals(h.rol()) ? "assistant" : "user", "content", h.texto()));
        }
        msgs.add(Map.of("role", "user", "content", pregunta));
        return msgs;
    }

    static String construirContexto(Contexto c) {
        StringBuilder sb = new StringBuilder();
        sb.append("Fecha de hoy: ").append(LocalDate.now().format(DateTimeFormatter.ofPattern("EEEE d 'de' MMMM 'de' yyyy", ES)))
                .append("\n\n");

        if (!c.esEstudiante) {
            sb.append("El usuario NO es estudiante (es administrador): no hay datos personales de notas ni inscripción.\n\n");
        } else if (!c.perfil.isEmpty()) {
            sb.append("ESTUDIANTE QUE PREGUNTA:\n")
                    .append("- Nombre: ").append(c.perfil.get("nombreCompleto")).append('\n')
                    .append("- Matrícula: ").append(c.perfil.get("matricula")).append('\n')
                    .append("- Carrera: ").append(c.perfil.get("carrera")).append(" (").append(c.perfil.get("facultad")).append(")\n")
                    .append("- Correo: ").append(c.perfil.get("correo")).append('\n')
                    .append("- Estado: ").append(c.perfil.get("estado")).append('\n')
                    .append("- Fecha de ingreso: ").append(c.perfil.get("fechaIngreso")).append("\n\n");
        }

        if (!c.indice.isEmpty()) {
            sb.append("ÍNDICE ACADÉMICO:\n")
                    .append("- Índice general: ").append(num(c.indice.get("indiceGeneral")))
                    .append(" (condición: ").append(c.indice.get("condicion")).append(")\n")
                    .append("- Créditos aprobados: ").append(c.indice.get("creditosAprobados"))
                    .append(" de ").append(c.indice.get("creditosCursados")).append(" cursados\n")
                    .append("- Asignaturas aprobadas: ").append(c.indice.get("asignaturasAprobadas"))
                    .append(", reprobadas: ").append(c.indice.get("asignaturasReprobadas")).append("\n\n");
        }

        if (!c.notas.isEmpty()) {
            sb.append("HISTORIAL DE ASIGNATURAS DEL ESTUDIANTE (cada bloque es una asignatura; no mezcles datos entre bloques):\n");
            for (Map<String, Object> n : c.notas) {
                sb.append("* ").append(n.get("codigoAsignatura")).append(" ").append(n.get("asignatura")).append('\n')
                        .append("  - Periodo: ").append(n.get("periodo"))
                        .append(Boolean.TRUE.equals(n.get("periodoActivo")) ? " (periodo actual, en curso)" : "").append('\n')
                        .append("  - Créditos: ").append(n.get("creditos")).append('\n')
                        .append("  - Nota: ").append(n.get("nota") == null ? "sin nota todavía"
                                : num(n.get("nota")) + " (literal " + n.get("literal") + ")").append('\n')
                        .append("  - Estado: ").append(n.get("estado")).append('\n')
                        .append("  - Profesor: ").append(n.get("profesor")).append('\n')
                        .append("  - Horario: ").append(n.get("horario")).append('\n')
                        .append("  - Aula: ").append(aula(c, n.get("aulaId"))).append('\n');
            }
            sb.append('\n');
        }

        if (!c.oferta.isEmpty()) {
            sb.append("OFERTA DEL PERIODO ").append(c.oferta.get(0).get("periodo"))
                    .append(Boolean.TRUE.equals(c.oferta.get(0).get("inscripcionAbierta")) ? " (inscripción ABIERTA)" : " (inscripción cerrada)")
                    .append(" para su carrera:\n");
            for (Map<String, Object> o : c.oferta) {
                sb.append("* ").append(o.get("codigoAsignatura")).append(' ').append(o.get("asignatura"))
                        .append(", sección ").append(o.get("numero")).append(": horario ").append(o.get("horario"))
                        .append("; profesor ").append(o.get("profesor")).append("; aula ").append(aula(c, o.get("aulaId")))
                        .append("; cupos libres ").append(o.get("disponibles"))
                        .append(Boolean.TRUE.equals(o.get("inscrito")) ? "; EL ESTUDIANTE YA ESTÁ INSCRITO" : "")
                        .append(Boolean.TRUE.equals(o.get("aprobada")) ? "; YA LA APROBÓ" : "").append('\n');
            }
            sb.append('\n');
        }

        if (!c.anuncios.isEmpty()) {
            sb.append("ANUNCIOS VIGENTES:\n");
            for (Map<String, Object> a : c.anuncios) {
                sb.append("- [").append(a.get("categoria")).append("] ").append(a.get("titulo"))
                        .append(" (publicado ").append(a.get("fechaPublicacion")).append("): ")
                        .append(a.get("contenido")).append('\n');
            }
            sb.append('\n');
        }

        if (!c.recintos.isEmpty()) {
            sb.append("RECINTOS:\n");
            for (Map<String, Object> r : c.recintos) {
                sb.append("- ").append(r.get("nombre")).append(": ").append(r.get("direccion")).append(", ")
                        .append(r.get("ciudad")).append(". Tel. ").append(r.get("telefono"))
                        .append(". Horario: ").append(r.get("horario"))
                        .append(". Coordenadas: ").append(r.get("latitud")).append(", ").append(r.get("longitud")).append('\n');
            }
            sb.append('\n');
        }

        if (!c.aulasMencionadas.isEmpty()) {
            sb.append("AULAS CONSULTADAS:\n");
            for (Map<String, Object> a : c.aulasMencionadas) {
                sb.append("- ").append(a.get("codigo")).append(": ").append(a.get("recinto")).append(", ")
                        .append(a.get("edificio")).append(", piso ").append(a.get("piso")).append(". Tipo: ")
                        .append(a.get("tipo")).append(", capacidad ").append(a.get("capacidad"))
                        .append(". Equipamiento: ").append(a.get("equipamiento")).append('\n');
            }
            sb.append('\n');
        }

        if (!c.procesos.isEmpty()) {
            sb.append("PROCESOS E INFORMACIÓN INSTITUCIONAL RELACIONADA:\n");
            for (Map<String, Object> p : c.procesos) {
                sb.append("### ").append(p.get("titulo")).append(" (").append(p.get("departamento")).append(")\n")
                        .append(p.get("descripcion")).append('\n');
                if (p.get("pasos") != null) sb.append("Pasos: ").append(p.get("pasos")).append('\n');
                if (p.get("requisitos") != null) sb.append("Requisitos: ").append(p.get("requisitos")).append('\n');
            }
        }
        return sb.toString();
    }

    static String aula(Contexto c, Object aulaId) {
        Map<String, Object> a = c.aulasPorId.get(aulaId);
        if (a == null) return "aula por confirmar";
        return a.get("codigo") + " (" + a.get("edificio") + ", piso " + a.get("piso") + ", " + a.get("recinto") + ")";
    }

    static String num(Object o) {
        if (o instanceof BigDecimal b) return b.stripTrailingZeros().toPlainString();
        if (o instanceof Double d) return BigDecimal.valueOf(d).stripTrailingZeros().toPlainString();
        return String.valueOf(o);
    }
}
