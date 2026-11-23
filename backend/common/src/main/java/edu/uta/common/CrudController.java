package edu.uta.common;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Controlador CRUD genérico basado en Stored Procedures.
 * <p>
 * Para una entidad "Carrera" usa por convención:
 * sp_Carrera_Listar, sp_Carrera_Obtener, sp_Carrera_Crear, sp_Carrera_Actualizar, sp_Carrera_Eliminar.
 * Cada subclase indica la entidad y los campos que acepta del JSON.
 */
public abstract class CrudController {

    protected final StoredProcedureExecutor sp;
    private final String entidad;
    private final List<String> campos;

    protected CrudController(StoredProcedureExecutor sp, String entidad, List<String> campos) {
        this.sp = sp;
        this.entidad = entidad;
        this.campos = campos;
    }

    @GetMapping
    public List<Map<String, Object>> listar() {
        return sp.query("sp_" + entidad + "_Listar");
    }

    @GetMapping("/{id:\\d+}")
    public Map<String, Object> obtener(@PathVariable int id) {
        Map<String, Object> fila = sp.queryOne("sp_" + entidad + "_Obtener", Map.of("id", id));
        if (fila == null) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "No se encontró el registro " + id + ".");
        }
        return fila;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public Map<String, Object> crear(@RequestBody Map<String, Object> body) {
        return sp.queryOne("sp_" + entidad + "_Crear", extraer(body, null));
    }

    @PutMapping("/{id:\\d+}")
    public Map<String, Object> actualizar(@PathVariable int id, @RequestBody Map<String, Object> body) {
        return sp.queryOne("sp_" + entidad + "_Actualizar", extraer(body, id));
    }

    @DeleteMapping("/{id:\\d+}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void eliminar(@PathVariable int id) {
        sp.execute("sp_" + entidad + "_Eliminar", Map.of("id", id));
    }

    /** Toma del JSON solo los campos permitidos (en orden) y agrega el id si aplica. */
    protected Map<String, Object> extraer(Map<String, Object> body, Integer id) {
        Map<String, Object> p = new LinkedHashMap<>();
        if (id != null) p.put("id", id);
        for (String c : campos) {
            p.put(c, body.get(c));
        }
        return p;
    }
}
