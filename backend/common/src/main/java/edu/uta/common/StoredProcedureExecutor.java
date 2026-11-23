package edu.uta.common;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Pattern;

/**
 * Ejecuta Stored Procedures de SQL Server con parámetros nombrados.
 * <p>
 * Construye sentencias del tipo {@code EXEC sp_Carrera_Crear @codigo=?, @nombre=?}
 * y envía los valores como parámetros JDBC (nunca concatenados), por lo que
 * es seguro contra inyección SQL. Los nombres de SP y parámetros se validan.
 */
@Component
public class StoredProcedureExecutor {

    private static final Pattern NOMBRE_VALIDO = Pattern.compile("^[A-Za-z_][A-Za-z0-9_]*$");

    private final JdbcTemplate jdbc;

    public StoredProcedureExecutor(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** Ejecuta un SP y devuelve todas las filas del resultado. */
    public List<Map<String, Object>> query(String sp, Map<String, Object> params) {
        Sentencia s = construir(sp, params);
        return jdbc.queryForList(s.sql, s.valores.toArray());
    }

    public List<Map<String, Object>> query(String sp) {
        return query(sp, Map.of());
    }

    /** Ejecuta un SP y devuelve la primera fila, o null si no hay resultados. */
    public Map<String, Object> queryOne(String sp, Map<String, Object> params) {
        List<Map<String, Object>> filas = query(sp, params);
        return filas.isEmpty() ? null : filas.get(0);
    }

    /** Ejecuta un SP que no devuelve filas (ej. eliminar). */
    public void execute(String sp, Map<String, Object> params) {
        Sentencia s = construir(sp, params);
        jdbc.update(s.sql, s.valores.toArray());
    }

    /** Atajo para construir mapas de parámetros que admiten valores null. */
    public static Map<String, Object> params(Object... pares) {
        Map<String, Object> m = new LinkedHashMap<>();
        for (int i = 0; i < pares.length; i += 2) {
            m.put((String) pares[i], pares[i + 1]);
        }
        return m;
    }

    private Sentencia construir(String sp, Map<String, Object> params) {
        validar(sp);
        StringBuilder sql = new StringBuilder("EXEC ").append(sp);
        List<Object> valores = new ArrayList<>();
        boolean primero = true;
        for (Map.Entry<String, Object> e : params.entrySet()) {
            validar(e.getKey());
            sql.append(primero ? " " : ", ").append('@').append(e.getKey()).append(" = ?");
            valores.add(normalizar(e.getValue()));
            primero = false;
        }
        return new Sentencia(sql.toString(), valores);
    }

    /** Las cadenas vacías se envían como NULL (evita que '' se convierta en 0 o 1900-01-01). */
    private static Object normalizar(Object valor) {
        if (valor instanceof String s) {
            String t = s.trim();
            return t.isEmpty() ? null : t;
        }
        return valor;
    }

    private static void validar(String nombre) {
        if (nombre == null || !NOMBRE_VALIDO.matcher(nombre).matches()) {
            throw new IllegalArgumentException("Nombre no válido: " + nombre);
        }
    }

    private record Sentencia(String sql, List<Object> valores) {
    }
}
