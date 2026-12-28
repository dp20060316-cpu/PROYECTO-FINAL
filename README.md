# PROYECTO FINAL · UTA, plataforma universitaria con microservicios

## 🎥 Video de presentación

[![Video del proyecto](https://img.youtube.com/vi/pJOrRSt6eOs/hqdefault.jpg)](https://youtu.be/pJOrRSt6eOs)

**Ver en YouTube:** https://youtu.be/pJOrRSt6eOs

## Capturas

| Inicio del estudiante | Recintos y aulas |
|---|---|
| ![Inicio](docs/uta-inicio.jpg) | ![Mapa de recintos](docs/uta-recintos.jpg) |

Proyecto universitario de la **Universidad Tecnológica Atlántica (UTA)**, una universidad ficticia con recintos en Santo Domingo, Santiago y La Romana.

| Requisito | Cómo se cumple |
|---|---|
| Lenguaje Java | Java 21 en todo el backend |
| Ambiente web | Portal web en React para estudiantes y administradores |
| Spring Boot + microservicios | 6 aplicaciones Spring Boot 3.5 con Spring Cloud: Eureka y API Gateway |
| Base de datos SQL con stored procedures para los CRUD | SQL Server con 3 bases de datos. **Todos** los CRUD se hacen con stored procedures (`sp_Entidad_Listar/Obtener/Crear/Actualizar/Eliminar`) |
| API de geolocalización de aulas | Mapa con Leaflet + OpenStreetMap, API de geolocalización del navegador ("Usar mi ubicación") y distancias calculadas en SQL Server con `GEOGRAPHY` (`sp_Recinto_Cercanos`). Los recintos y aulas se ubican haciendo clic en el mapa o buscando la dirección con Nominatim |
| Módulo de IA como asistente institucional | `ai-service`: el asistente "Atlas" responde sobre procesos, inscripción, notas, horario, anuncios, recintos y aulas, con datos reales (patrón RAG). Usa **Ollama**, que es gratuito y corre en tu computadora |

Todo es **gratis**: no hay API keys de pago. OpenStreetMap, Nominatim y Ollama no tienen costo.

---

## Arquitectura

```
                    ┌────────────────────┐
  React (5173) ───▶ │  API Gateway 8080  │  ← valida el token JWT y los permisos por rol
                    └─────────┬──────────┘
                              │ lb://  (descubrimiento con Eureka 8761)
     ┌───────────────┬────────┴─────────┬────────────────────┐
     ▼               ▼                  ▼                    ▼
academic-service  campus-service  announcement-service    ai-service
     8081            8082               8083                8084
 UTA_Academico    UTA_Campus      UTA_Comunicacion    consulta a los otros
 estudiantes,     recintos,       anuncios,           3 servicios + Ollama
 carreras,        aulas,          procesos (base      (IA local gratuita)
 notas, login     geolocalización conocimiento IA)
```

Cada microservicio tiene **su propia base de datos** (patrón *database per service*).

| Carpeta | Contenido |
|---|---|
| `database/` | Scripts SQL: tablas, funciones, **stored procedures** y datos de ejemplo |
| `backend/common` | Ejecutor genérico de stored procedures, CRUD genérico y manejo de errores |
| `backend/discovery-server` | Eureka (registro de servicios) |
| `backend/api-gateway` | Spring Cloud Gateway + seguridad JWT |
| `backend/academic-service` | Login, estudiantes, carreras, asignaturas, periodos, secciones, inscripción y notas |
| `backend/campus-service` | Recintos y aulas con coordenadas |
| `backend/announcement-service` | Anuncios y procesos institucionales |
| `backend/ai-service` | Asistente virtual con IA |
| `frontend/` | Portal en React (Vite, React Router, Leaflet) |

---

## Requisitos

- Java 21 y Maven 3.9 o superior
- SQL Server (Express sirve) con **autenticación de Windows**
- Node.js 20 o superior
- *(Opcional, para la IA completa)* [Ollama](https://ollama.com)

## Cómo ejecutarlo

Abre PowerShell en la carpeta del proyecto y sigue estos pasos.

**1. Crear las bases de datos.** Basta hacerlo una vez. Si lo vuelves a ejecutar, se reinician los datos de ejemplo.
```powershell
.\database\crear-bases.ps1
```

**2. Iniciar el backend.** La primera vez compila con Maven y tarda unos minutos.
```powershell
.\iniciar-backend.ps1
```
Abre una ventana por cada microservicio. Para iniciarlos en segundo plano usa `.\iniciar-backend.ps1 -Oculto` (los registros quedan en `backend\logs`). Para detenerlos: `.\detener-backend.ps1`.

**3. Iniciar el frontend.** En otra ventana:
```powershell
cd frontend
npm install
npm run dev
```
Luego abre **http://localhost:5173**.

### Usuarios de prueba

| Rol | Usuario | Contraseña |
|---|---|---|
| Administrador | `admin@uta.edu.do` | la de `uta.admin.password` en `backend/academic-service/src/main/resources/application.yml` |
| Estudiante | su matrícula, por ejemplo `20230001` (María, Ing. de Software) | su misma matrícula |

Otros estudiantes: `20230002`, `20230003`, `20240004`, `20240005` y `20250006`. Cuando el administrador crea un estudiante, se genera su usuario automáticamente y la contraseña inicial es la matrícula. Todas las contraseñas se guardan cifradas con BCrypt.

---

## Asistente de IA ("Atlas")

Funciona en tres pasos (**RAG**, *Retrieval-Augmented Generation*):

1. **Detecta el tema** de la pregunta: notas, horario, inscripción, anuncios, recintos o procesos.
2. **Recupera datos reales** de los microservicios: el expediente del estudiante, la oferta, los anuncios y las aulas. También busca en la base de conocimiento de procesos con `sp_Proceso_Buscar`.
3. **Genera la respuesta** con un modelo de lenguaje local (Ollama) usando **solo** esos datos, para que no invente información.

Tiene dos modos:
- **IA completa** (con Ollama): respuestas redactadas de forma natural, que entienden el contexto de la conversación.
- **Modo básico** (sin Ollama): arma la respuesta directamente con los datos. El asistente **siempre funciona**, aunque la IA no esté instalada.

### Activar la IA completa (gratis)
1. Instala Ollama desde https://ollama.com/download, o con `winget install Ollama.Ollama`.
2. Descarga el modelo una sola vez (unos 4.7 GB):
   ```powershell
   ollama pull qwen2.5:7b
   ```
3. Listo. El asistente lo detecta solo en unos 15 segundos y la pantalla muestra **"IA activa"**.

Si la computadora tiene poca memoria, usa un modelo más liviano: `ollama pull qwen2.5:3b` y antes de iniciar el backend ejecuta `$env:OLLAMA_MODEL="qwen2.5:3b"`.

Para que el asistente sepa responder sobre un tema nuevo, el administrador lo agrega en **Procesos (base IA)**. No hace falta programar nada.

---

## Stored procedures

Todas las operaciones CRUD pasan por stored procedures que siguen esta convención:

| Base | Entidades con CRUD completo | Procedimientos especiales |
|---|---|---|
| UTA_Academico | Carrera, Periodo, Estudiante, Asignatura, Seccion | `sp_Estudiante_Indice` (índice ponderado), `sp_Seccion_OfertaEstudiante`, `sp_Inscripcion_Crear` (valida cupo con bloqueo, periodo abierto, máximo 24 créditos, duplicados y asignaturas ya aprobadas), `sp_Inscripcion_Retirar`, `sp_Inscripcion_Calificar`, `sp_Usuario_*`, `sp_Dashboard_Resumen` |
| UTA_Campus | Recinto, Aula | `sp_Recinto_Cercanos` (distancia con `GEOGRAPHY::Point(...).STDistance`), `sp_Aula_Buscar`, `sp_Aula_ListarPorRecinto` |
| UTA_Comunicacion | Anuncio, Proceso | `sp_Anuncio_ListarVigentes`, `sp_Proceso_Buscar` (búsqueda por relevancia sin distinguir acentos) |

Los errores de negocio se lanzan desde SQL con `THROW 50001, 'mensaje'` y el usuario los ve tal cual, por ejemplo: *"La sección no tiene cupo disponible."*

En Java, `StoredProcedureExecutor` ejecuta `EXEC sp_X @param = ?` con parámetros JDBC, así que es seguro contra inyección SQL. `CrudController` implementa el CRUD REST de cualquier entidad a partir de la convención de nombres.

## API principal (a través del gateway, http://localhost:8080)

| Método y ruta | Descripción | Rol |
|---|---|---|
| `POST /api/auth/login` | Inicia sesión y devuelve el token JWT | público |
| `GET /api/academico/me`, `/me/notas`, `/me/indice`, `/me/oferta` | Portal del estudiante | estudiante |
| `POST /api/academico/me/inscripciones` · `DELETE /me/inscripciones/{seccionId}` | Inscribir o retirar una asignatura | estudiante |
| `GET/POST/PUT/DELETE /api/academico/{carreras,asignaturas,periodos,secciones,estudiantes}` | CRUD | admin (lectura de catálogos: todos) |
| `PUT /api/academico/inscripciones/{id}/nota` | Registrar una calificación | admin |
| `GET/POST/PUT/DELETE /api/campus/{recintos,aulas}` | CRUD de recintos y aulas | admin (lectura: todos) |
| `GET /api/campus/recintos/cercanos?lat=&lng=` | Recintos por distancia | todos |
| `GET/POST/PUT/DELETE /api/anuncios`, `/api/procesos` | CRUD de anuncios y procesos | admin (lectura: todos) |
| `POST /api/ia/chat` · `GET /api/ia/estado` | Asistente virtual | todos |

## Configuración

| Variable | Para qué sirve |
|---|---|
| `DB_URL_ACADEMICO`, `DB_URL_CAMPUS`, `DB_URL_COMUNICACION` | Cambiar la conexión. Por ejemplo, para usar usuario y contraseña de SQL en vez de autenticación de Windows: `jdbc:sqlserver://localhost:1433;databaseName=UTA_Academico;user=...;password=...;encrypt=true;trustServerCertificate=true` |
| `JWT_SECRET` | Clave para firmar los tokens. Debe ser la misma en el gateway y en academic-service |
| `OLLAMA_URL`, `OLLAMA_MODEL` | Servidor y modelo de la IA |

La autenticación de Windows usa `backend/lib/mssql-jdbc_auth-*.x64.dll`, que Maven descarga solo al compilar.
