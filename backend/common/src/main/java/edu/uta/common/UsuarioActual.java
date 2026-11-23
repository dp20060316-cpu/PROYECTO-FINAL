package edu.uta.common;

import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

/**
 * Lee el usuario autenticado de las cabeceras que agrega el API Gateway
 * después de validar el token JWT (X-User-Id, X-User-Rol, X-Estudiante-Id).
 */
public final class UsuarioActual {

    public static final String H_USUARIO = "X-User-Id";
    public static final String H_ROL = "X-User-Rol";
    public static final String H_ESTUDIANTE = "X-Estudiante-Id";

    private UsuarioActual() {
    }

    public static int estudianteId(HttpServletRequest req) {
        String v = req.getHeader(H_ESTUDIANTE);
        if (v == null || v.isBlank()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Esta opción es solo para estudiantes.");
        }
        return Integer.parseInt(v);
    }

    public static String rol(HttpServletRequest req) {
        return req.getHeader(H_ROL);
    }
}
