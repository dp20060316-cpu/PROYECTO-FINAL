package edu.uta.gateway;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.JwtException;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.cloud.gateway.filter.GatewayFilterChain;
import org.springframework.cloud.gateway.filter.GlobalFilter;
import org.springframework.core.Ordered;
import org.springframework.core.io.buffer.DataBuffer;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.server.reactive.ServerHttpRequest;
import org.springframework.http.server.reactive.ServerHttpResponse;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;

/**
 * Seguridad centralizada:
 * 1. Valida el token JWT de cada petición (excepto /api/auth/**).
 * 2. Verifica permisos por rol (ADMIN o ESTUDIANTE).
 * 3. Pasa la identidad a los microservicios con cabeceras X-User-Id, X-User-Rol y X-Estudiante-Id.
 */
@Component
public class JwtAuthFilter implements GlobalFilter, Ordered {

    private final SecretKey clave;

    public JwtAuthFilter(@Value("${uta.jwt.secret}") String secreto) {
        this.clave = Keys.hmacShaKeyFor(secreto.getBytes(StandardCharsets.UTF_8));
    }

    @Override
    public Mono<Void> filter(ServerWebExchange exchange, GatewayFilterChain chain) {
        ServerHttpRequest req = exchange.getRequest();
        String ruta = req.getURI().getPath();
        HttpMethod metodo = req.getMethod();

        // Nunca confiar en cabeceras de identidad enviadas por el cliente
        ServerHttpRequest.Builder peticion = req.mutate().headers(h -> {
            h.remove("X-User-Id");
            h.remove("X-User-Rol");
            h.remove("X-Estudiante-Id");
        });

        if (HttpMethod.OPTIONS.equals(metodo) || ruta.startsWith("/api/auth/") || !ruta.startsWith("/api/")) {
            return chain.filter(exchange.mutate().request(peticion.build()).build());
        }

        String auth = req.getHeaders().getFirst(HttpHeaders.AUTHORIZATION);
        if (auth == null || !auth.startsWith("Bearer ")) {
            return error(exchange, HttpStatus.UNAUTHORIZED, "Debe iniciar sesión.");
        }

        Claims claims;
        try {
            claims = Jwts.parser().verifyWith(clave).build().parseSignedClaims(auth.substring(7)).getPayload();
        } catch (JwtException | IllegalArgumentException e) {
            return error(exchange, HttpStatus.UNAUTHORIZED, "Su sesión expiró o no es válida. Inicie sesión de nuevo.");
        }

        String rol = claims.get("rol", String.class);
        if (!"ADMIN".equals(rol) && requiereAdmin(metodo, ruta)) {
            return error(exchange, HttpStatus.FORBIDDEN, "No tiene permisos para realizar esta operación.");
        }

        peticion.header("X-User-Id", claims.getSubject()).header("X-User-Rol", rol);
        Object estudianteId = claims.get("estudianteId");
        if (estudianteId != null) {
            peticion.header("X-Estudiante-Id", estudianteId.toString());
        }
        return chain.filter(exchange.mutate().request(peticion.build()).build());
    }

    /** Reglas de autorización: el estudiante solo lee información y gestiona su propia inscripción. */
    static boolean requiereAdmin(HttpMethod metodo, String ruta) {
        if (ruta.startsWith("/api/academico/me") || ruta.startsWith("/api/ia/")) {
            return false;
        }
        if (HttpMethod.GET.equals(metodo)) {
            return ruta.startsWith("/api/academico/estudiantes")
                    || ruta.startsWith("/api/academico/inscripciones")
                    || ruta.startsWith("/api/academico/dashboard")
                    || ruta.matches("/api/academico/secciones/\\d+/estudiantes");
        }
        return true; // cualquier escritura fuera de /me es solo para administradores
    }

    private Mono<Void> error(ServerWebExchange exchange, HttpStatus status, String mensaje) {
        ServerHttpResponse res = exchange.getResponse();
        res.setStatusCode(status);
        res.getHeaders().setContentType(MediaType.APPLICATION_JSON);
        String json = "{\"error\":\"" + mensaje.replace("\"", "'") + "\"}";
        DataBuffer buffer = res.bufferFactory().wrap(json.getBytes(StandardCharsets.UTF_8));
        return res.writeWith(Mono.just(buffer));
    }

    @Override
    public int getOrder() {
        return -100;
    }
}
