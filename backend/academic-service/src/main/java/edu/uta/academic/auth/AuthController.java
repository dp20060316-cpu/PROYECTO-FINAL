package edu.uta.academic.auth;

import edu.uta.common.StoredProcedureExecutor;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.util.LinkedHashMap;
import java.util.Map;

@RestController
@RequestMapping("/api/auth")
public class AuthController {

    private final StoredProcedureExecutor sp;
    private final BCryptPasswordEncoder encoder;
    private final JwtService jwt;

    public AuthController(StoredProcedureExecutor sp, BCryptPasswordEncoder encoder, JwtService jwt) {
        this.sp = sp;
        this.encoder = encoder;
        this.jwt = jwt;
    }

    public record LoginRequest(String usuario, String password) {
    }

    /** Inicia sesión con correo institucional o matrícula. */
    @PostMapping("/login")
    public Map<String, Object> login(@RequestBody LoginRequest req) {
        if (req.usuario() == null || req.usuario().isBlank() || req.password() == null || req.password().isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Escriba su usuario y contraseña.");
        }
        Map<String, Object> u = sp.queryOne("sp_Usuario_ObtenerPorCorreo", Map.of("correo", req.usuario().trim()));
        if (u == null || !encoder.matches(req.password(), (String) u.get("passwordHash"))) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Usuario o contraseña incorrectos.");
        }
        if (!Boolean.TRUE.equals(u.get("activo"))) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Su cuenta está inactiva. Contacte a Registro.");
        }

        int id = ((Number) u.get("id")).intValue();
        String rol = (String) u.get("rol");
        Integer estudianteId = u.get("estudianteId") == null ? null : ((Number) u.get("estudianteId")).intValue();
        String nombre = (String) u.get("nombre");

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("token", jwt.generar(id, rol, estudianteId, nombre));
        res.put("rol", rol);
        res.put("nombre", nombre);
        res.put("correo", u.get("correo"));
        res.put("estudianteId", estudianteId);
        return res;
    }
}
