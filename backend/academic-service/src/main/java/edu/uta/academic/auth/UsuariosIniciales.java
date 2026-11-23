package edu.uta.academic.auth;

import edu.uta.common.StoredProcedureExecutor;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Map;

/**
 * Al iniciar el servicio:
 * - crea el usuario administrador si no existe;
 * - crea el usuario de cada estudiante que aún no tenga uno (contraseña inicial = su matrícula).
 * Las contraseñas se guardan cifradas con BCrypt.
 */
@Component
public class UsuariosIniciales implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(UsuariosIniciales.class);

    private final StoredProcedureExecutor sp;
    private final BCryptPasswordEncoder encoder;
    private final String adminCorreo;
    private final String adminPassword;

    public UsuariosIniciales(StoredProcedureExecutor sp, BCryptPasswordEncoder encoder,
                             @Value("${uta.admin.correo}") String adminCorreo,
                             @Value("${uta.admin.password}") String adminPassword) {
        this.sp = sp;
        this.encoder = encoder;
        this.adminCorreo = adminCorreo;
        this.adminPassword = adminPassword;
    }

    @Override
    public void run(ApplicationArguments args) {
        Map<String, Object> r = sp.queryOne("sp_Usuario_ExisteAdmin", Map.of());
        if (((Number) r.get("total")).intValue() == 0) {
            crear(adminCorreo, adminPassword, "ADMIN", null);
            log.info("Usuario administrador creado: {}", adminCorreo);
        }
        List<Map<String, Object>> pendientes = sp.query("sp_Usuario_EstudiantesSinUsuario");
        for (Map<String, Object> e : pendientes) {
            crear((String) e.get("correo"), (String) e.get("matricula"), "ESTUDIANTE", ((Number) e.get("id")).intValue());
        }
        if (!pendientes.isEmpty()) {
            log.info("Se crearon {} usuarios de estudiantes (contraseña inicial = matrícula).", pendientes.size());
        }
    }

    public void crear(String correo, String password, String rol, Integer estudianteId) {
        sp.query("sp_Usuario_Crear", StoredProcedureExecutor.params(
                "correo", correo, "passwordHash", encoder.encode(password), "rol", rol, "estudianteId", estudianteId));
    }
}
