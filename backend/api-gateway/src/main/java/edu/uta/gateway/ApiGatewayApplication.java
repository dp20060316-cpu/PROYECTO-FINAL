package edu.uta.gateway;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.gateway.route.RouteLocator;
import org.springframework.cloud.gateway.route.builder.RouteLocatorBuilder;
import org.springframework.context.annotation.Bean;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.reactive.CorsWebFilter;
import org.springframework.web.cors.reactive.UrlBasedCorsConfigurationSource;

/**
 * API Gateway: única puerta de entrada (puerto 8080).
 * Enruta cada petición al microservicio correspondiente usando Eureka (lb://nombre-servicio).
 */
@SpringBootApplication
public class ApiGatewayApplication {

    public static void main(String[] args) {
        SpringApplication.run(ApiGatewayApplication.class, args);
    }

    @Bean
    public RouteLocator rutas(RouteLocatorBuilder builder) {
        return builder.routes()
                .route("academico", r -> r.path("/api/auth/**", "/api/academico/**").uri("lb://academic-service"))
                .route("campus", r -> r.path("/api/campus/**").uri("lb://campus-service"))
                .route("comunicacion", r -> r.path("/api/anuncios/**", "/api/procesos/**").uri("lb://announcement-service"))
                .route("asistente-ia", r -> r.path("/api/ia/**").uri("lb://ai-service"))
                .build();
    }

    /** Permite llamadas desde el frontend en desarrollo (cualquier puerto de localhost). */
    @Bean
    public CorsWebFilter corsWebFilter() {
        CorsConfiguration config = new CorsConfiguration();
        config.addAllowedOriginPattern("http://localhost:*");
        config.addAllowedHeader("*");
        config.addAllowedMethod("*");
        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", config);
        return new CorsWebFilter(source);
    }
}
