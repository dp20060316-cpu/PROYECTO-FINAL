package edu.uta.academic.controller;

import edu.uta.academic.auth.UsuariosIniciales;
import edu.uta.common.CrudController;
import edu.uta.common.StoredProcedureExecutor;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/academico/estudiantes")
public class EstudianteController extends CrudController {

    private final UsuariosIniciales usuarios;

    public EstudianteController(StoredProcedureExecutor sp, UsuariosIniciales usuarios) {
        super(sp, "Estudiante", List.of("matricula", "nombres", "apellidos", "correo", "telefono",
                "carreraId", "recintoId", "fechaIngreso", "estado"));
        this.usuarios = usuarios;
    }

    /** Crea el estudiante y su usuario de acceso (contraseña inicial = matrícula), todo en una transacción. */
    @Override
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public Map<String, Object> crear(@RequestBody Map<String, Object> body) {
        Map<String, Object> est = super.crear(body);
        usuarios.crear((String) est.get("correo"), (String) est.get("matricula"), "ESTUDIANTE",
                ((Number) est.get("id")).intValue());
        return est;
    }
}
