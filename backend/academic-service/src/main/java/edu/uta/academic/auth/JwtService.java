package edu.uta.academic.auth;

import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.util.Date;

/** Genera los tokens JWT que luego valida el API Gateway. */
@Service
public class JwtService {

    private final SecretKey clave;
    private final Duration validez;

    public JwtService(@Value("${uta.jwt.secret}") String secreto, @Value("${uta.jwt.horas-validez}") long horas) {
        this.clave = Keys.hmacShaKeyFor(secreto.getBytes(StandardCharsets.UTF_8));
        this.validez = Duration.ofHours(horas);
    }

    public String generar(int usuarioId, String rol, Integer estudianteId, String nombre) {
        Instant ahora = Instant.now();
        var builder = Jwts.builder()
                .subject(String.valueOf(usuarioId))
                .claim("rol", rol)
                .claim("nombre", nombre)
                .issuedAt(Date.from(ahora))
                .expiration(Date.from(ahora.plus(validez)));
        if (estudianteId != null) {
            builder.claim("estudianteId", estudianteId);
        }
        return builder.signWith(clave).compact();
    }
}
