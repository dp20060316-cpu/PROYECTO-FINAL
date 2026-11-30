package edu.uta.common;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.NestedExceptionUtils;
import org.springframework.dao.DataAccessException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.server.ResponseStatusException;

import java.sql.SQLException;
import java.util.Map;

/**
 * Convierte errores en respuestas JSON claras: {"error": "mensaje"}.
 * Los errores de negocio que lanzan los Stored Procedures con THROW 50001
 * llegan al usuario tal cual; THROW 50404 se convierte en HTTP 404.
 */
@RestControllerAdvice
public class ApiExceptionHandler {

    private static final Logger log = LoggerFactory.getLogger(ApiExceptionHandler.class);

    @ExceptionHandler(DataAccessException.class)
    public ResponseEntity<Map<String, String>> baseDeDatos(DataAccessException ex) {
        Throwable causa = NestedExceptionUtils.getMostSpecificCause(ex);
        if (causa instanceof SQLException sql) {
            int codigo = sql.getErrorCode();
            if (codigo == 50404) return error(HttpStatus.NOT_FOUND, sql.getMessage());
            if (codigo >= 50000) return error(HttpStatus.BAD_REQUEST, sql.getMessage());
            if (codigo == 2627 || codigo == 2601)
                return error(HttpStatus.CONFLICT, "Ya existe un registro con ese código, correo o matrícula.");
            if (codigo == 547)
                return error(HttpStatus.CONFLICT,
                        "No se puede completar: el registro está relacionado con otros datos o una referencia no existe.");
            if (codigo == 201 || codigo == 515)
                return error(HttpStatus.BAD_REQUEST, "Faltan campos obligatorios.");
            if (codigo == 245 || codigo == 8114 || codigo == 241)
                return error(HttpStatus.BAD_REQUEST,
                        "Algún valor tiene un formato incorrecto (por ejemplo, letras en un campo numérico o una fecha inválida).");
            if (codigo == 220 || codigo == 8115)
                return error(HttpStatus.BAD_REQUEST, "Algún número está fuera del rango permitido.");
            if (codigo == 8152 || codigo == 2628)
                return error(HttpStatus.BAD_REQUEST, "Algún texto es demasiado largo.");
        }
        log.error("Error de base de datos", ex);
        return error(HttpStatus.INTERNAL_SERVER_ERROR, "Error en la base de datos. Revise el registro del servidor.");
    }

    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<Map<String, String>> estado(ResponseStatusException ex) {
        return error(HttpStatus.valueOf(ex.getStatusCode().value()), ex.getReason());
    }

    @ExceptionHandler({IllegalArgumentException.class, HttpMessageNotReadableException.class})
    public ResponseEntity<Map<String, String>> peticionInvalida(Exception ex) {
        return error(HttpStatus.BAD_REQUEST, "Petición inválida: " + ex.getMessage());
    }

    private static ResponseEntity<Map<String, String>> error(HttpStatus status, String mensaje) {
        return ResponseEntity.status(status).body(Map.of("error", mensaje == null ? status.getReasonPhrase() : mensaje));
    }
}
