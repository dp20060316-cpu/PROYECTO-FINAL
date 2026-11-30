/* =====================================================================
   UTA - Universidad Tecnológica Atlántica
   Base de datos del microservicio ACADÉMICO (academic-service)
   Todas las operaciones CRUD se hacen mediante Stored Procedures.
   ¡OJO! Este script recrea las tablas y reinicia los datos de ejemplo.
   ===================================================================== */
IF DB_ID('UTA_Academico') IS NULL CREATE DATABASE UTA_Academico;
GO
USE UTA_Academico;
GO

DROP TABLE IF EXISTS Inscripcion, Seccion, Asignatura, Usuario, Estudiante, Periodo, Carrera;
GO

/* ----------------------------- TABLAS ----------------------------- */
CREATE TABLE Carrera (
    CarreraId     INT IDENTITY PRIMARY KEY,
    Codigo        VARCHAR(10)   NOT NULL UNIQUE,
    Nombre        NVARCHAR(120) NOT NULL,
    Facultad      NVARCHAR(120) NOT NULL,
    DuracionAnios TINYINT       NOT NULL DEFAULT 4
);

CREATE TABLE Periodo (
    PeriodoId          INT IDENTITY PRIMARY KEY,
    Nombre             VARCHAR(20) NOT NULL UNIQUE,
    FechaInicio        DATE        NOT NULL,
    FechaFin           DATE        NOT NULL,
    InscripcionAbierta BIT         NOT NULL DEFAULT 0,
    Activo             BIT         NOT NULL DEFAULT 0,
    CONSTRAINT CK_Periodo_Fechas CHECK (FechaFin > FechaInicio)
);

CREATE TABLE Estudiante (
    EstudianteId INT IDENTITY PRIMARY KEY,
    Matricula    VARCHAR(12)   NOT NULL UNIQUE,
    Nombres      NVARCHAR(80)  NOT NULL,
    Apellidos    NVARCHAR(80)  NOT NULL,
    Correo       VARCHAR(120)  NOT NULL UNIQUE,
    Telefono     VARCHAR(20)   NULL,
    CarreraId    INT           NOT NULL REFERENCES Carrera(CarreraId),
    RecintoId    INT           NOT NULL,          -- referencia lógica a campus-service
    FechaIngreso DATE          NOT NULL DEFAULT CAST(GETDATE() AS DATE),
    Estado       VARCHAR(15)   NOT NULL DEFAULT 'ACTIVO'
                 CHECK (Estado IN ('ACTIVO','INACTIVO','GRADUADO'))
);

CREATE TABLE Usuario (
    UsuarioId    INT IDENTITY PRIMARY KEY,
    Correo       VARCHAR(120) NOT NULL UNIQUE,
    PasswordHash VARCHAR(100) NOT NULL,           -- BCrypt
    Rol          VARCHAR(15)  NOT NULL CHECK (Rol IN ('ADMIN','ESTUDIANTE')),
    EstudianteId INT NULL REFERENCES Estudiante(EstudianteId) ON DELETE CASCADE,
    Activo       BIT NOT NULL DEFAULT 1
);

CREATE TABLE Asignatura (
    AsignaturaId INT IDENTITY PRIMARY KEY,
    Codigo       VARCHAR(10)   NOT NULL UNIQUE,
    Nombre       NVARCHAR(120) NOT NULL,
    Creditos     TINYINT       NOT NULL CHECK (Creditos BETWEEN 1 AND 6),
    CarreraId    INT           NOT NULL REFERENCES Carrera(CarreraId),
    Cuatrimestre TINYINT       NOT NULL DEFAULT 1
);

CREATE TABLE Seccion (
    SeccionId    INT IDENTITY PRIMARY KEY,
    AsignaturaId INT          NOT NULL REFERENCES Asignatura(AsignaturaId),
    PeriodoId    INT          NOT NULL REFERENCES Periodo(PeriodoId),
    Numero       VARCHAR(5)   NOT NULL,
    Profesor     NVARCHAR(120) NOT NULL,
    AulaId       INT          NOT NULL,           -- referencia lógica a campus-service
    Horario      NVARCHAR(60) NOT NULL,
    Cupo         SMALLINT     NOT NULL CHECK (Cupo > 0),
    CONSTRAINT UQ_Seccion UNIQUE (AsignaturaId, PeriodoId, Numero)
);

CREATE TABLE Inscripcion (
    InscripcionId    INT IDENTITY PRIMARY KEY,
    EstudianteId     INT NOT NULL REFERENCES Estudiante(EstudianteId) ON DELETE CASCADE,
    SeccionId        INT NOT NULL REFERENCES Seccion(SeccionId),
    FechaInscripcion DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    Nota             DECIMAL(5,2) NULL CHECK (Nota BETWEEN 0 AND 100),
    CONSTRAINT UQ_Inscripcion UNIQUE (EstudianteId, SeccionId)
);
GO

/* ---------------------------- FUNCIONES --------------------------- */
CREATE OR ALTER FUNCTION dbo.fn_Literal(@Nota DECIMAL(5,2)) RETURNS VARCHAR(2) AS
BEGIN
    RETURN CASE WHEN @Nota IS NULL THEN NULL
                WHEN @Nota >= 90 THEN 'A' WHEN @Nota >= 80 THEN 'B'
                WHEN @Nota >= 70 THEN 'C' WHEN @Nota >= 60 THEN 'D' ELSE 'F' END;
END;
GO
CREATE OR ALTER FUNCTION dbo.fn_Puntos(@Nota DECIMAL(5,2)) RETURNS DECIMAL(3,1) AS
BEGIN
    RETURN CASE WHEN @Nota IS NULL THEN NULL
                WHEN @Nota >= 90 THEN 4 WHEN @Nota >= 80 THEN 3
                WHEN @Nota >= 70 THEN 2 WHEN @Nota >= 60 THEN 1 ELSE 0 END;
END;
GO

/* -------------------------- VALIDACIONES -------------------------- */
/* Cada SP de Crear/Actualizar llama a su sp_*_Validar antes de guardar.
   Si un dato no es válido se lanza THROW 50001 y el mensaje llega tal cual a la web. */
CREATE OR ALTER PROCEDURE sp_Validar_Telefono @telefono VARCHAR(20) AS
BEGIN
    SET NOCOUNT ON;
    IF @telefono IS NULL RETURN;   -- el teléfono es opcional
    IF @telefono LIKE '%[^0-9 ()+-]%'
        THROW 50001, N'El teléfono solo puede contener números (ej. 809-555-0101).', 1;
    DECLARE @digitos VARCHAR(20) =
        REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(@telefono, ' ', ''), '-', ''), '(', ''), ')', ''), '+', '');
    IF LEN(@digitos) NOT IN (10, 11) OR (LEN(@digitos) = 11 AND LEFT(@digitos, 1) <> '1')
        THROW 50001, N'El teléfono debe tener 10 dígitos (ej. 809-555-0101).', 1;
END;
GO
CREATE OR ALTER PROCEDURE sp_Carrera_Validar
    @codigo VARCHAR(10), @nombre NVARCHAR(120), @facultad NVARCHAR(120), @duracionAnios INT
AS
BEGIN
    SET NOCOUNT ON;
    IF @codigo IS NULL OR LEN(@codigo) < 2 OR @codigo LIKE '%[^A-Za-z0-9]%'
        THROW 50001, N'El código de la carrera debe tener de 2 a 10 letras o números, sin espacios (ej. ISW).', 1;
    IF @nombre IS NULL OR @nombre LIKE N'%[^a-zA-ZáéíóúÁÉÍÓÚñÑüÜ ,.''-]%'
        THROW 50001, N'El nombre de la carrera solo puede contener letras y espacios.', 1;
    IF @facultad IS NULL OR @facultad LIKE N'%[^a-zA-ZáéíóúÁÉÍÓÚñÑüÜ ,.''-]%'
        THROW 50001, N'La facultad solo puede contener letras y espacios.', 1;
    IF @duracionAnios IS NOT NULL AND @duracionAnios NOT BETWEEN 1 AND 8
        THROW 50001, N'La duración de la carrera debe estar entre 1 y 8 años.', 1;
END;
GO
CREATE OR ALTER PROCEDURE sp_Periodo_Validar @nombre VARCHAR(20), @fechaInicio DATE, @fechaFin DATE AS
BEGIN
    SET NOCOUNT ON;
    IF @nombre IS NULL OR @nombre NOT LIKE '[12][0-9][0-9][0-9]-[1-3]'
        THROW 50001, N'El nombre del periodo debe tener el formato AÑO-NÚMERO (ej. 2027-1).', 1;
    IF @fechaInicio IS NULL OR @fechaFin IS NULL
        THROW 50001, N'Indique la fecha de inicio y la fecha de fin del periodo.', 1;
    IF @fechaFin <= @fechaInicio
        THROW 50001, N'La fecha de fin debe ser posterior a la fecha de inicio.', 1;
END;
GO
CREATE OR ALTER PROCEDURE sp_Estudiante_Validar
    @matricula VARCHAR(12), @nombres NVARCHAR(80), @apellidos NVARCHAR(80), @correo VARCHAR(120),
    @telefono VARCHAR(20), @fechaIngreso DATE
AS
BEGIN
    SET NOCOUNT ON;
    IF @matricula IS NULL OR @matricula NOT LIKE '[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'
        THROW 50001, N'La matrícula debe tener 8 dígitos (ej. 20260001).', 1;
    IF @nombres IS NULL OR LEN(@nombres) < 2 OR @nombres LIKE N'%[^a-zA-ZáéíóúÁÉÍÓÚñÑüÜ .''-]%'
        THROW 50001, N'Los nombres solo pueden contener letras y espacios.', 1;
    IF @apellidos IS NULL OR LEN(@apellidos) < 2 OR @apellidos LIKE N'%[^a-zA-ZáéíóúÁÉÍÓÚñÑüÜ .''-]%'
        THROW 50001, N'Los apellidos solo pueden contener letras y espacios.', 1;
    IF @correo IS NULL OR @correo NOT LIKE '_%@_%._%' OR @correo LIKE '% %' OR @correo LIKE '%@%@%'
        THROW 50001, N'El correo no tiene un formato válido (ej. nombre@dominio.com).', 1;
    EXEC sp_Validar_Telefono @telefono;
    IF @fechaIngreso > CAST(GETDATE() AS DATE)
        THROW 50001, N'La fecha de ingreso no puede ser una fecha futura.', 1;
END;
GO
CREATE OR ALTER PROCEDURE sp_Asignatura_Validar
    @codigo VARCHAR(10), @nombre NVARCHAR(120), @creditos INT, @cuatrimestre INT
AS
BEGIN
    SET NOCOUNT ON;
    IF @codigo IS NULL OR @codigo NOT LIKE '[A-Za-z][A-Za-z]%-[0-9][0-9][0-9]' OR @codigo LIKE '%[^A-Za-z0-9-]%'
        THROW 50001, N'El código de la asignatura debe tener letras, un guion y 3 números (ej. ISW-101).', 1;
    IF @nombre IS NULL OR @nombre NOT LIKE N'%[a-zA-Z]%'
        THROW 50001, N'Escriba un nombre válido para la asignatura.', 1;
    IF @creditos IS NULL OR @creditos NOT BETWEEN 1 AND 6
        THROW 50001, N'Los créditos deben estar entre 1 y 6.', 1;
    IF @cuatrimestre IS NOT NULL AND @cuatrimestre NOT BETWEEN 1 AND 15
        THROW 50001, N'El cuatrimestre debe estar entre 1 y 15.', 1;
END;
GO
CREATE OR ALTER PROCEDURE sp_Seccion_Validar
    @numero VARCHAR(5), @profesor NVARCHAR(120), @horario NVARCHAR(60), @cupo INT
AS
BEGIN
    SET NOCOUNT ON;
    IF @numero IS NULL OR @numero LIKE '%[^0-9]%'
        THROW 50001, N'El número de sección solo puede contener números (ej. 01).', 1;
    IF @profesor IS NULL OR LEN(@profesor) < 3 OR @profesor LIKE N'%[^a-zA-ZáéíóúÁÉÍÓÚñÑüÜ .''-]%'
        THROW 50001, N'El nombre del profesor solo puede contener letras, espacios y puntos (ej. Dra. Carmen Reyes).', 1;
    IF @horario IS NULL OR @horario NOT LIKE N'%[0-9]%'
        THROW 50001, N'El horario debe indicar días y horas (ej. Lun/Mié 8:00-10:00).', 1;
    IF @cupo IS NULL OR @cupo NOT BETWEEN 1 AND 500
        THROW 50001, N'El cupo debe estar entre 1 y 500 estudiantes.', 1;
END;
GO

/* ============================ CARRERA ============================= */
CREATE OR ALTER PROCEDURE sp_Carrera_Listar AS
BEGIN
    SET NOCOUNT ON;
    SELECT c.CarreraId AS id, c.Codigo AS codigo, c.Nombre AS nombre, c.Facultad AS facultad,
           c.DuracionAnios AS duracionAnios,
           (SELECT COUNT(*) FROM Estudiante e WHERE e.CarreraId = c.CarreraId) AS totalEstudiantes
    FROM Carrera c ORDER BY c.Nombre;
END;
GO
CREATE OR ALTER PROCEDURE sp_Carrera_Obtener @id INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT CarreraId AS id, Codigo AS codigo, Nombre AS nombre, Facultad AS facultad, DuracionAnios AS duracionAnios
    FROM Carrera WHERE CarreraId = @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Carrera_Crear
    @codigo VARCHAR(10), @nombre NVARCHAR(120), @facultad NVARCHAR(120), @duracionAnios INT = 4
AS
BEGIN
    SET NOCOUNT ON;
    EXEC sp_Carrera_Validar @codigo, @nombre, @facultad, @duracionAnios;
    INSERT INTO Carrera (Codigo, Nombre, Facultad, DuracionAnios)
    VALUES (UPPER(@codigo), @nombre, @facultad, ISNULL(@duracionAnios, 4));
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC sp_Carrera_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Carrera_Actualizar
    @id INT, @codigo VARCHAR(10), @nombre NVARCHAR(120), @facultad NVARCHAR(120), @duracionAnios INT = 4
AS
BEGIN
    SET NOCOUNT ON;
    EXEC sp_Carrera_Validar @codigo, @nombre, @facultad, @duracionAnios;
    UPDATE Carrera SET Codigo = UPPER(@codigo), Nombre = @nombre, Facultad = @facultad,
                       DuracionAnios = ISNULL(@duracionAnios, 4)
    WHERE CarreraId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'La carrera no existe.', 1;
    EXEC sp_Carrera_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Carrera_Eliminar @id INT AS
BEGIN
    SET NOCOUNT ON;
    DELETE FROM Carrera WHERE CarreraId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'La carrera no existe.', 1;
END;
GO

/* ============================ PERIODO ============================= */
CREATE OR ALTER PROCEDURE sp_Periodo_Listar AS
BEGIN
    SET NOCOUNT ON;
    SELECT PeriodoId AS id, Nombre AS nombre,
           CONVERT(VARCHAR(10), FechaInicio, 23) AS fechaInicio,
           CONVERT(VARCHAR(10), FechaFin, 23) AS fechaFin,
           InscripcionAbierta AS inscripcionAbierta, Activo AS activo
    FROM Periodo ORDER BY FechaInicio DESC;
END;
GO
CREATE OR ALTER PROCEDURE sp_Periodo_Obtener @id INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT PeriodoId AS id, Nombre AS nombre,
           CONVERT(VARCHAR(10), FechaInicio, 23) AS fechaInicio,
           CONVERT(VARCHAR(10), FechaFin, 23) AS fechaFin,
           InscripcionAbierta AS inscripcionAbierta, Activo AS activo
    FROM Periodo WHERE PeriodoId = @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Periodo_Crear
    @nombre VARCHAR(20), @fechaInicio DATE, @fechaFin DATE, @inscripcionAbierta BIT = 0, @activo BIT = 0
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    EXEC sp_Periodo_Validar @nombre, @fechaInicio, @fechaFin;
    BEGIN TRAN;
        IF ISNULL(@activo, 0) = 1 UPDATE Periodo SET Activo = 0;   -- solo un periodo activo
        INSERT INTO Periodo (Nombre, FechaInicio, FechaFin, InscripcionAbierta, Activo)
        VALUES (@nombre, @fechaInicio, @fechaFin, ISNULL(@inscripcionAbierta, 0), ISNULL(@activo, 0));
        DECLARE @id INT = SCOPE_IDENTITY();
    COMMIT;
    EXEC sp_Periodo_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Periodo_Actualizar
    @id INT, @nombre VARCHAR(20), @fechaInicio DATE, @fechaFin DATE, @inscripcionAbierta BIT = 0, @activo BIT = 0
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF NOT EXISTS (SELECT 1 FROM Periodo WHERE PeriodoId = @id) THROW 50404, N'El periodo no existe.', 1;
    EXEC sp_Periodo_Validar @nombre, @fechaInicio, @fechaFin;
    BEGIN TRAN;
        IF ISNULL(@activo, 0) = 1 UPDATE Periodo SET Activo = 0 WHERE PeriodoId <> @id;
        UPDATE Periodo SET Nombre = @nombre, FechaInicio = @fechaInicio, FechaFin = @fechaFin,
               InscripcionAbierta = ISNULL(@inscripcionAbierta, 0), Activo = ISNULL(@activo, 0)
        WHERE PeriodoId = @id;
    COMMIT;
    EXEC sp_Periodo_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Periodo_Eliminar @id INT AS
BEGIN
    SET NOCOUNT ON;
    DELETE FROM Periodo WHERE PeriodoId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'El periodo no existe.', 1;
END;
GO

/* =========================== ESTUDIANTE =========================== */
CREATE OR ALTER PROCEDURE sp_Estudiante_Listar AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.EstudianteId AS id, e.Matricula AS matricula, e.Nombres AS nombres, e.Apellidos AS apellidos,
           e.Nombres + ' ' + e.Apellidos AS nombreCompleto, e.Correo AS correo, e.Telefono AS telefono,
           e.CarreraId AS carreraId, c.Nombre AS carrera, e.RecintoId AS recintoId,
           CONVERT(VARCHAR(10), e.FechaIngreso, 23) AS fechaIngreso, e.Estado AS estado
    FROM Estudiante e JOIN Carrera c ON c.CarreraId = e.CarreraId
    ORDER BY e.Apellidos, e.Nombres;
END;
GO
CREATE OR ALTER PROCEDURE sp_Estudiante_Obtener @id INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.EstudianteId AS id, e.Matricula AS matricula, e.Nombres AS nombres, e.Apellidos AS apellidos,
           e.Nombres + ' ' + e.Apellidos AS nombreCompleto, e.Correo AS correo, e.Telefono AS telefono,
           e.CarreraId AS carreraId, c.Nombre AS carrera, c.Facultad AS facultad, e.RecintoId AS recintoId,
           CONVERT(VARCHAR(10), e.FechaIngreso, 23) AS fechaIngreso, e.Estado AS estado
    FROM Estudiante e JOIN Carrera c ON c.CarreraId = e.CarreraId
    WHERE e.EstudianteId = @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Estudiante_Crear
    @matricula VARCHAR(12) = NULL, @nombres NVARCHAR(80), @apellidos NVARCHAR(80), @correo VARCHAR(120) = NULL,
    @telefono VARCHAR(20) = NULL, @carreraId INT, @recintoId INT, @fechaIngreso DATE = NULL, @estado VARCHAR(15) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    -- Matrícula automática: AÑO + secuencia de 4 dígitos (ej. 20260001)
    IF @matricula IS NULL OR LTRIM(@matricula) = ''
    BEGIN
        DECLARE @anio VARCHAR(4) = CAST(YEAR(GETDATE()) AS VARCHAR(4));
        DECLARE @sec INT = (SELECT ISNULL(MAX(CAST(RIGHT(Matricula, 4) AS INT)), 0) + 1
                            FROM Estudiante WHERE Matricula LIKE @anio + '[0-9][0-9][0-9][0-9]');
        SET @matricula = @anio + RIGHT('0000' + CAST(@sec AS VARCHAR(4)), 4);
    END
    IF @correo IS NULL OR LTRIM(@correo) = '' SET @correo = @matricula + '@est.uta.edu.do';
    EXEC sp_Estudiante_Validar @matricula, @nombres, @apellidos, @correo, @telefono, @fechaIngreso;

    INSERT INTO Estudiante (Matricula, Nombres, Apellidos, Correo, Telefono, CarreraId, RecintoId, FechaIngreso, Estado)
    VALUES (@matricula, @nombres, @apellidos, LOWER(@correo), @telefono, @carreraId, @recintoId,
            ISNULL(@fechaIngreso, CAST(GETDATE() AS DATE)), ISNULL(@estado, 'ACTIVO'));
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC sp_Estudiante_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Estudiante_Actualizar
    @id INT, @matricula VARCHAR(12), @nombres NVARCHAR(80), @apellidos NVARCHAR(80), @correo VARCHAR(120),
    @telefono VARCHAR(20) = NULL, @carreraId INT, @recintoId INT, @fechaIngreso DATE = NULL, @estado VARCHAR(15) = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF NOT EXISTS (SELECT 1 FROM Estudiante WHERE EstudianteId = @id) THROW 50404, N'El estudiante no existe.', 1;
    EXEC sp_Estudiante_Validar @matricula, @nombres, @apellidos, @correo, @telefono, @fechaIngreso;
    BEGIN TRAN;
        UPDATE Estudiante SET Matricula = @matricula, Nombres = @nombres, Apellidos = @apellidos,
               Correo = LOWER(@correo), Telefono = @telefono, CarreraId = @carreraId, RecintoId = @recintoId,
               FechaIngreso = ISNULL(@fechaIngreso, FechaIngreso), Estado = ISNULL(@estado, Estado)
        WHERE EstudianteId = @id;
        UPDATE Usuario SET Correo = LOWER(@correo),
               Activo = CASE WHEN ISNULL(@estado, 'ACTIVO') = 'INACTIVO' THEN 0 ELSE 1 END
        WHERE EstudianteId = @id;
    COMMIT;
    EXEC sp_Estudiante_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Estudiante_Eliminar @id INT AS
BEGIN
    SET NOCOUNT ON;
    DELETE FROM Estudiante WHERE EstudianteId = @id;   -- Usuario e Inscripciones se eliminan en cascada
    IF @@ROWCOUNT = 0 THROW 50404, N'El estudiante no existe.', 1;
END;
GO
CREATE OR ALTER PROCEDURE sp_Estudiante_Indice @id INT AS
BEGIN
    SET NOCOUNT ON;
    WITH cal AS (
        SELECT a.Creditos, i.Nota, dbo.fn_Puntos(i.Nota) AS Puntos
        FROM Inscripcion i
        JOIN Seccion s    ON s.SeccionId = i.SeccionId
        JOIN Asignatura a ON a.AsignaturaId = s.AsignaturaId
        WHERE i.EstudianteId = @id AND i.Nota IS NOT NULL
    ), res AS (
        SELECT CAST(ISNULL(SUM(Puntos * Creditos) / NULLIF(SUM(Creditos), 0), 0) AS DECIMAL(3,2)) AS indiceGeneral,
               ISNULL(SUM(CASE WHEN Nota >= 60 THEN Creditos END), 0) AS creditosAprobados,
               ISNULL(SUM(Creditos), 0) AS creditosCursados,
               COUNT(*) AS asignaturasCalificadas,
               ISNULL(SUM(CASE WHEN Nota >= 60 THEN 1 ELSE 0 END), 0) AS asignaturasAprobadas,
               ISNULL(SUM(CASE WHEN Nota < 60 THEN 1 ELSE 0 END), 0) AS asignaturasReprobadas
        FROM cal
    )
    SELECT res.*,
           CASE WHEN asignaturasCalificadas = 0 THEN N'Sin calificaciones'
                WHEN indiceGeneral >= 3.80 THEN N'Summa Cum Laude'
                WHEN indiceGeneral >= 3.50 THEN N'Magna Cum Laude'
                WHEN indiceGeneral >= 3.20 THEN N'Cum Laude'
                WHEN indiceGeneral >= 2.00 THEN N'Normal'
                ELSE N'Prueba académica' END AS condicion,
           (SELECT COUNT(*) FROM Inscripcion i JOIN Seccion s ON s.SeccionId = i.SeccionId
              JOIN Periodo p ON p.PeriodoId = s.PeriodoId
            WHERE i.EstudianteId = @id AND p.Activo = 1) AS asignaturasPeriodoActual
    FROM res;
END;
GO

/* ============================ USUARIO ============================= */
CREATE OR ALTER PROCEDURE sp_Usuario_ObtenerPorCorreo @correo VARCHAR(120) AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.UsuarioId AS id, u.Correo AS correo, u.PasswordHash AS passwordHash, u.Rol AS rol,
           u.EstudianteId AS estudianteId, u.Activo AS activo,
           ISNULL(e.Nombres + ' ' + e.Apellidos, N'Administrador') AS nombre
    FROM Usuario u LEFT JOIN Estudiante e ON e.EstudianteId = u.EstudianteId
    WHERE u.Correo = LOWER(LTRIM(RTRIM(@correo))) OR e.Matricula = LTRIM(RTRIM(@correo));
END;
GO
CREATE OR ALTER PROCEDURE sp_Usuario_Crear
    @correo VARCHAR(120), @passwordHash VARCHAR(100), @rol VARCHAR(15), @estudianteId INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO Usuario (Correo, PasswordHash, Rol, EstudianteId)
    VALUES (LOWER(@correo), @passwordHash, @rol, @estudianteId);
    SELECT SCOPE_IDENTITY() AS id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Usuario_ExisteAdmin AS
BEGIN
    SET NOCOUNT ON;
    SELECT COUNT(*) AS total FROM Usuario WHERE Rol = 'ADMIN';
END;
GO
CREATE OR ALTER PROCEDURE sp_Usuario_EstudiantesSinUsuario AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.EstudianteId AS id, e.Correo AS correo, e.Matricula AS matricula
    FROM Estudiante e WHERE NOT EXISTS (SELECT 1 FROM Usuario u WHERE u.EstudianteId = e.EstudianteId);
END;
GO

/* =========================== ASIGNATURA =========================== */
CREATE OR ALTER PROCEDURE sp_Asignatura_Listar AS
BEGIN
    SET NOCOUNT ON;
    SELECT a.AsignaturaId AS id, a.Codigo AS codigo, a.Nombre AS nombre, a.Creditos AS creditos,
           a.CarreraId AS carreraId, c.Nombre AS carrera, a.Cuatrimestre AS cuatrimestre
    FROM Asignatura a JOIN Carrera c ON c.CarreraId = a.CarreraId
    ORDER BY c.Nombre, a.Cuatrimestre, a.Codigo;
END;
GO
CREATE OR ALTER PROCEDURE sp_Asignatura_Obtener @id INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT a.AsignaturaId AS id, a.Codigo AS codigo, a.Nombre AS nombre, a.Creditos AS creditos,
           a.CarreraId AS carreraId, c.Nombre AS carrera, a.Cuatrimestre AS cuatrimestre
    FROM Asignatura a JOIN Carrera c ON c.CarreraId = a.CarreraId WHERE a.AsignaturaId = @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Asignatura_Crear
    @codigo VARCHAR(10), @nombre NVARCHAR(120), @creditos INT, @carreraId INT, @cuatrimestre INT = 1
AS
BEGIN
    SET NOCOUNT ON;
    EXEC sp_Asignatura_Validar @codigo, @nombre, @creditos, @cuatrimestre;
    INSERT INTO Asignatura (Codigo, Nombre, Creditos, CarreraId, Cuatrimestre)
    VALUES (UPPER(@codigo), @nombre, @creditos, @carreraId, ISNULL(@cuatrimestre, 1));
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC sp_Asignatura_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Asignatura_Actualizar
    @id INT, @codigo VARCHAR(10), @nombre NVARCHAR(120), @creditos INT, @carreraId INT, @cuatrimestre INT = 1
AS
BEGIN
    SET NOCOUNT ON;
    EXEC sp_Asignatura_Validar @codigo, @nombre, @creditos, @cuatrimestre;
    UPDATE Asignatura SET Codigo = UPPER(@codigo), Nombre = @nombre, Creditos = @creditos,
           CarreraId = @carreraId, Cuatrimestre = ISNULL(@cuatrimestre, 1)
    WHERE AsignaturaId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'La asignatura no existe.', 1;
    EXEC sp_Asignatura_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Asignatura_Eliminar @id INT AS
BEGIN
    SET NOCOUNT ON;
    DELETE FROM Asignatura WHERE AsignaturaId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'La asignatura no existe.', 1;
END;
GO

/* ============================ SECCION ============================= */
CREATE OR ALTER PROCEDURE sp_Seccion_Listar @periodoId INT = NULL AS
BEGIN
    SET NOCOUNT ON;
    SELECT s.SeccionId AS id, s.AsignaturaId AS asignaturaId, a.Codigo AS codigoAsignatura,
           a.Nombre AS asignatura, a.Creditos AS creditos, s.PeriodoId AS periodoId, p.Nombre AS periodo,
           p.Activo AS periodoActivo, s.Numero AS numero, s.Profesor AS profesor, s.AulaId AS aulaId,
           s.Horario AS horario, s.Cupo AS cupo,
           (SELECT COUNT(*) FROM Inscripcion i WHERE i.SeccionId = s.SeccionId) AS inscritos,
           s.Cupo - (SELECT COUNT(*) FROM Inscripcion i WHERE i.SeccionId = s.SeccionId) AS disponibles
    FROM Seccion s
    JOIN Asignatura a ON a.AsignaturaId = s.AsignaturaId
    JOIN Periodo p    ON p.PeriodoId = s.PeriodoId
    WHERE @periodoId IS NULL OR s.PeriodoId = @periodoId
    ORDER BY p.FechaInicio DESC, a.Codigo, s.Numero;
END;
GO
CREATE OR ALTER PROCEDURE sp_Seccion_Obtener @id INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT s.SeccionId AS id, s.AsignaturaId AS asignaturaId, a.Codigo AS codigoAsignatura,
           a.Nombre AS asignatura, a.Creditos AS creditos, s.PeriodoId AS periodoId, p.Nombre AS periodo,
           s.Numero AS numero, s.Profesor AS profesor, s.AulaId AS aulaId, s.Horario AS horario, s.Cupo AS cupo,
           (SELECT COUNT(*) FROM Inscripcion i WHERE i.SeccionId = s.SeccionId) AS inscritos
    FROM Seccion s JOIN Asignatura a ON a.AsignaturaId = s.AsignaturaId JOIN Periodo p ON p.PeriodoId = s.PeriodoId
    WHERE s.SeccionId = @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Seccion_Crear
    @asignaturaId INT, @periodoId INT, @numero VARCHAR(5), @profesor NVARCHAR(120),
    @aulaId INT, @horario NVARCHAR(60), @cupo INT
AS
BEGIN
    SET NOCOUNT ON;
    EXEC sp_Seccion_Validar @numero, @profesor, @horario, @cupo;
    INSERT INTO Seccion (AsignaturaId, PeriodoId, Numero, Profesor, AulaId, Horario, Cupo)
    VALUES (@asignaturaId, @periodoId, @numero, @profesor, @aulaId, @horario, @cupo);
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC sp_Seccion_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Seccion_Actualizar
    @id INT, @asignaturaId INT, @periodoId INT, @numero VARCHAR(5), @profesor NVARCHAR(120),
    @aulaId INT, @horario NVARCHAR(60), @cupo INT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Seccion WHERE SeccionId = @id) THROW 50404, N'La sección no existe.', 1;
    EXEC sp_Seccion_Validar @numero, @profesor, @horario, @cupo;
    IF @cupo < (SELECT COUNT(*) FROM Inscripcion WHERE SeccionId = @id)
        THROW 50001, N'El cupo no puede ser menor que la cantidad de estudiantes inscritos.', 1;
    UPDATE Seccion SET AsignaturaId = @asignaturaId, PeriodoId = @periodoId, Numero = @numero,
           Profesor = @profesor, AulaId = @aulaId, Horario = @horario, Cupo = @cupo
    WHERE SeccionId = @id;
    EXEC sp_Seccion_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Seccion_Eliminar @id INT AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM Inscripcion WHERE SeccionId = @id)
        THROW 50001, N'No se puede eliminar la sección porque tiene estudiantes inscritos.', 1;
    DELETE FROM Seccion WHERE SeccionId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'La sección no existe.', 1;
END;
GO
/* Oferta del periodo activo para la carrera del estudiante */
CREATE OR ALTER PROCEDURE sp_Seccion_OfertaEstudiante @estudianteId INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT s.SeccionId AS id, a.Codigo AS codigoAsignatura, a.Nombre AS asignatura, a.Creditos AS creditos,
           a.Cuatrimestre AS cuatrimestre, p.Nombre AS periodo, p.InscripcionAbierta AS inscripcionAbierta,
           s.Numero AS numero, s.Profesor AS profesor, s.AulaId AS aulaId, s.Horario AS horario, s.Cupo AS cupo,
           s.Cupo - (SELECT COUNT(*) FROM Inscripcion i WHERE i.SeccionId = s.SeccionId) AS disponibles,
           CAST(CASE WHEN EXISTS (SELECT 1 FROM Inscripcion i WHERE i.SeccionId = s.SeccionId
                                   AND i.EstudianteId = @estudianteId) THEN 1 ELSE 0 END AS BIT) AS inscrito,
           CAST(CASE WHEN EXISTS (SELECT 1 FROM Inscripcion i JOIN Seccion s2 ON s2.SeccionId = i.SeccionId
                                   WHERE i.EstudianteId = @estudianteId AND s2.AsignaturaId = s.AsignaturaId
                                     AND i.Nota >= 60) THEN 1 ELSE 0 END AS BIT) AS aprobada
    FROM Seccion s
    JOIN Asignatura a ON a.AsignaturaId = s.AsignaturaId
    JOIN Periodo p    ON p.PeriodoId = s.PeriodoId AND p.Activo = 1
    JOIN Estudiante e ON e.EstudianteId = @estudianteId AND e.CarreraId = a.CarreraId
    ORDER BY a.Cuatrimestre, a.Codigo, s.Numero;
END;
GO

/* ========================== INSCRIPCION =========================== */
CREATE OR ALTER PROCEDURE sp_Inscripcion_ListarPorEstudiante @estudianteId INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT i.InscripcionId AS id, s.SeccionId AS seccionId, a.Codigo AS codigoAsignatura, a.Nombre AS asignatura,
           a.Creditos AS creditos, p.Nombre AS periodo, p.Activo AS periodoActivo, s.Numero AS numero,
           s.Profesor AS profesor, s.AulaId AS aulaId, s.Horario AS horario,
           i.Nota AS nota, dbo.fn_Literal(i.Nota) AS literal, dbo.fn_Puntos(i.Nota) AS puntos,
           CASE WHEN i.Nota IS NULL THEN N'En curso' WHEN i.Nota >= 60 THEN N'Aprobada' ELSE N'Reprobada' END AS estado
    FROM Inscripcion i
    JOIN Seccion s    ON s.SeccionId = i.SeccionId
    JOIN Asignatura a ON a.AsignaturaId = s.AsignaturaId
    JOIN Periodo p    ON p.PeriodoId = s.PeriodoId
    WHERE i.EstudianteId = @estudianteId
    ORDER BY p.FechaInicio DESC, a.Codigo;
END;
GO
CREATE OR ALTER PROCEDURE sp_Inscripcion_ListarPorSeccion @seccionId INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT i.InscripcionId AS id, e.EstudianteId AS estudianteId, e.Matricula AS matricula,
           e.Nombres + ' ' + e.Apellidos AS estudiante, i.Nota AS nota, dbo.fn_Literal(i.Nota) AS literal
    FROM Inscripcion i JOIN Estudiante e ON e.EstudianteId = i.EstudianteId
    WHERE i.SeccionId = @seccionId ORDER BY e.Apellidos, e.Nombres;
END;
GO
CREATE OR ALTER PROCEDURE sp_Inscripcion_Crear @estudianteId INT, @seccionId INT AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @periodoId INT, @asignaturaId INT, @cupo SMALLINT, @creditos INT;

    SELECT @periodoId = s.PeriodoId, @asignaturaId = s.AsignaturaId, @cupo = s.Cupo, @creditos = a.Creditos
    FROM Seccion s JOIN Asignatura a ON a.AsignaturaId = s.AsignaturaId WHERE s.SeccionId = @seccionId;

    IF @periodoId IS NULL THROW 50404, N'La sección no existe.', 1;
    IF NOT EXISTS (SELECT 1 FROM Estudiante WHERE EstudianteId = @estudianteId AND Estado = 'ACTIVO')
        THROW 50001, N'Solo los estudiantes activos pueden inscribirse.', 1;
    IF NOT EXISTS (SELECT 1 FROM Periodo WHERE PeriodoId = @periodoId AND Activo = 1 AND InscripcionAbierta = 1)
        THROW 50001, N'El periodo de inscripción de esta sección no está abierto.', 1;
    IF EXISTS (SELECT 1 FROM Inscripcion i JOIN Seccion s ON s.SeccionId = i.SeccionId
               WHERE i.EstudianteId = @estudianteId AND s.AsignaturaId = @asignaturaId AND i.Nota >= 60)
        THROW 50001, N'Ya aprobaste esta asignatura.', 1;
    IF EXISTS (SELECT 1 FROM Inscripcion i JOIN Seccion s ON s.SeccionId = i.SeccionId
               WHERE i.EstudianteId = @estudianteId AND s.AsignaturaId = @asignaturaId AND s.PeriodoId = @periodoId)
        THROW 50001, N'Ya estás inscrito en otra sección de esta asignatura en el periodo.', 1;
    IF (SELECT ISNULL(SUM(a.Creditos), 0) FROM Inscripcion i JOIN Seccion s ON s.SeccionId = i.SeccionId
        JOIN Asignatura a ON a.AsignaturaId = s.AsignaturaId
        WHERE i.EstudianteId = @estudianteId AND s.PeriodoId = @periodoId) + @creditos > 24
        THROW 50001, N'No puedes exceder 24 créditos por periodo.', 1;

    BEGIN TRAN;
        -- bloqueo para evitar que dos estudiantes tomen el último cupo a la vez
        IF (SELECT COUNT(*) FROM Inscripcion WITH (UPDLOCK, HOLDLOCK) WHERE SeccionId = @seccionId) >= @cupo
            THROW 50001, N'La sección no tiene cupo disponible.', 1;
        INSERT INTO Inscripcion (EstudianteId, SeccionId) VALUES (@estudianteId, @seccionId);
    COMMIT;

    SELECT SCOPE_IDENTITY() AS id, N'Inscripción realizada correctamente.' AS mensaje;
END;
GO
CREATE OR ALTER PROCEDURE sp_Inscripcion_Retirar @estudianteId INT, @seccionId INT AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Inscripcion WHERE EstudianteId = @estudianteId AND SeccionId = @seccionId)
        THROW 50404, N'No estás inscrito en esta sección.', 1;
    IF EXISTS (SELECT 1 FROM Inscripcion i JOIN Seccion s ON s.SeccionId = i.SeccionId
               JOIN Periodo p ON p.PeriodoId = s.PeriodoId
               WHERE i.EstudianteId = @estudianteId AND i.SeccionId = @seccionId
                 AND (p.Activo = 0 OR i.Nota IS NOT NULL))
        THROW 50001, N'Solo puedes retirar asignaturas del periodo activo que no estén calificadas.', 1;
    DELETE FROM Inscripcion WHERE EstudianteId = @estudianteId AND SeccionId = @seccionId;
END;
GO
CREATE OR ALTER PROCEDURE sp_Inscripcion_Calificar @id INT, @nota DECIMAL(5,2) AS
BEGIN
    SET NOCOUNT ON;
    IF @nota IS NOT NULL AND (@nota < 0 OR @nota > 100) THROW 50001, N'La nota debe estar entre 0 y 100.', 1;
    UPDATE Inscripcion SET Nota = @nota WHERE InscripcionId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'La inscripción no existe.', 1;
    SELECT InscripcionId AS id, Nota AS nota, dbo.fn_Literal(Nota) AS literal FROM Inscripcion WHERE InscripcionId = @id;
END;
GO

/* =========================== DASHBOARD ============================ */
CREATE OR ALTER PROCEDURE sp_Dashboard_Resumen AS
BEGIN
    SET NOCOUNT ON;
    SELECT (SELECT COUNT(*) FROM Estudiante WHERE Estado = 'ACTIVO') AS estudiantesActivos,
           (SELECT COUNT(*) FROM Carrera) AS carreras,
           (SELECT COUNT(*) FROM Asignatura) AS asignaturas,
           (SELECT TOP 1 Nombre FROM Periodo WHERE Activo = 1) AS periodoActivo,
           (SELECT COUNT(*) FROM Seccion s JOIN Periodo p ON p.PeriodoId = s.PeriodoId WHERE p.Activo = 1) AS seccionesActivas,
           (SELECT COUNT(*) FROM Inscripcion i JOIN Seccion s ON s.SeccionId = i.SeccionId
              JOIN Periodo p ON p.PeriodoId = s.PeriodoId WHERE p.Activo = 1) AS inscripcionesActivas;
END;
GO

/* ========================= DATOS DE EJEMPLO ======================= */
INSERT INTO Carrera (Codigo, Nombre, Facultad, DuracionAnios) VALUES
 ('ISW', N'Ingeniería de Software',     N'Facultad de Ingeniería y Tecnología', 4),
 ('ADM', N'Administración de Empresas', N'Facultad de Ciencias Económicas',     4),
 ('PSI', N'Psicología',                 N'Facultad de Humanidades',             4);

INSERT INTO Periodo (Nombre, FechaInicio, FechaFin, InscripcionAbierta, Activo) VALUES
 ('2026-1', '2026-01-05', '2026-04-25', 0, 0),
 ('2026-2', '2026-05-04', '2026-08-22', 0, 0),
 ('2026-3', '2026-09-07', '2026-12-19', 1, 1);

INSERT INTO Asignatura (Codigo, Nombre, Creditos, CarreraId, Cuatrimestre) VALUES
 ('ISW-101', N'Fundamentos de Programación',      4, 1, 1),  -- 1
 ('ISW-102', N'Matemática Discreta',              3, 1, 1),  -- 2
 ('ISW-201', N'Programación Orientada a Objetos', 4, 1, 2),  -- 3
 ('ISW-202', N'Base de Datos I',                  4, 1, 2),  -- 4
 ('ISW-301', N'Ingeniería de Software',           4, 1, 3),  -- 5
 ('ISW-302', N'Desarrollo Web',                   4, 1, 3),  -- 6
 ('ISW-303', N'Inteligencia Artificial',          3, 1, 3),  -- 7
 ('ADM-101', N'Introducción a la Administración', 3, 2, 1),  -- 8
 ('ADM-102', N'Contabilidad I',                   4, 2, 1),  -- 9
 ('ADM-201', N'Fundamentos de Mercadeo',          3, 2, 2),  -- 10
 ('ADM-202', N'Finanzas Corporativas',            4, 2, 2),  -- 11
 ('PSI-101', N'Psicología General',               3, 3, 1),  -- 12
 ('PSI-102', N'Estadística Aplicada',             4, 3, 1),  -- 13
 ('PSI-201', N'Psicología del Desarrollo',        3, 3, 2);  -- 14

-- RecintoId: 1 = Santo Domingo, 2 = Santiago, 3 = La Romana (ver UTA_Campus)
INSERT INTO Estudiante (Matricula, Nombres, Apellidos, Correo, Telefono, CarreraId, RecintoId, FechaIngreso) VALUES
 ('20230001', N'María Fernanda', N'Pérez Gómez',      '20230001@est.uta.edu.do', '809-555-0101', 1, 1, '2023-01-09'),
 ('20230002', N'José Manuel',    N'Rodríguez Tavárez','20230002@est.uta.edu.do', '809-555-0102', 1, 2, '2023-01-09'),
 ('20230003', N'Ana Lucía',      N'Martínez Reyes',   '20230003@est.uta.edu.do', '829-555-0103', 2, 1, '2023-05-08'),
 ('20240004', N'Carlos Alberto', N'Santana Díaz',     '20240004@est.uta.edu.do', '849-555-0104', 3, 3, '2024-01-08'),
 ('20240005', N'Laura Victoria', N'Núñez Castillo',   '20240005@est.uta.edu.do', '809-555-0105', 1, 1, '2024-09-02'),
 ('20250006', N'Pedro Luis',     N'Almonte Guzmán',   '20250006@est.uta.edu.do', '829-555-0106', 2, 2, '2025-01-06');

-- AulaId (ver UTA_Campus): 1 SD-A101, 2 SD-A102, 3 SD-LAB1, 4 SD-B201, 5 STI-A101, 6 STI-A102, 7 STI-LAB1, 8 LRM-A101, 9 LRM-A102
INSERT INTO Seccion (AsignaturaId, PeriodoId, Numero, Profesor, AulaId, Horario, Cupo) VALUES
 -- 2026-1
 (1, 1, '01', N'Ing. Ramón Castillo',  3, N'Lun/Mié 8:00-10:00',  30),  -- 1
 (2, 1, '01', N'Dra. Carmen Reyes',    1, N'Mar/Jue 8:00-10:00',  30),  -- 2
 (8, 1, '01', N'Lic. Rafael Peña',     2, N'Lun/Mié 18:00-20:00', 35),  -- 3
 (9, 1, '01', N'Lic. Sonia Vargas',    5, N'Mar/Jue 18:00-20:00', 35),  -- 4
 (12,1, '01', N'Dra. Elena Marte',     8, N'Lun/Mié 10:00-12:00', 30),  -- 5
 (13,1, '01', N'Mtro. Julio Taveras',  9, N'Vie 8:00-12:00',      30),  -- 6
 -- 2026-2
 (3, 2, '01', N'Ing. Luis Ferreira',   3, N'Lun/Mié 10:00-12:00', 30),  -- 7
 (4, 2, '01', N'Ing. Patricia Gil',    7, N'Mar/Jue 14:00-16:00', 30),  -- 8
 (10,2, '01', N'Lic. Rafael Peña',     6, N'Lun/Mié 18:00-20:00', 35),  -- 9
 (14,2, '01', N'Dra. Elena Marte',     8, N'Mar/Jue 10:00-12:00', 30),  -- 10
 -- 2026-3 (periodo activo, inscripción abierta)
 (5, 3, '01', N'Ing. Luis Ferreira',   4, N'Lun/Mié 8:00-10:00',  30),  -- 11
 (6, 3, '01', N'Ing. Patricia Gil',    3, N'Mar/Jue 10:00-12:00', 25),  -- 12
 (6, 3, '02', N'Ing. Marco Díaz',      7, N'Sáb 8:00-12:00',      25),  -- 13
 (7, 3, '01', N'Dr. Andrés Polanco',   3, N'Vie 14:00-18:00',      3),  -- 14 (cupo pequeño para demostrar "sin cupo")
 (11,3, '01', N'Lic. Sonia Vargas',    2, N'Mar/Jue 18:00-20:00', 35),  -- 15
 (10,3, '02', N'Lic. Rafael Peña',     5, N'Lun/Mié 18:00-20:00', 35),  -- 16
 (14,3, '02', N'Dra. Elena Marte',     9, N'Lun/Mié 10:00-12:00', 30),  -- 17
 (3, 3, '02', N'Ing. Luis Ferreira',   5, N'Mar/Jue 8:00-10:00',  30),  -- 18
 (4, 3, '02', N'Ing. Patricia Gil',    1, N'Lun/Mié 14:00-16:00', 30);  -- 19

INSERT INTO Inscripcion (EstudianteId, SeccionId, Nota) VALUES
 -- María (ISW)
 (1, 1, 92), (1, 2, 85), (1, 7, 88), (1, 8, 95), (1, 11, NULL), (1, 12, NULL), (1, 14, NULL),
 -- José (ISW)
 (2, 1, 74), (2, 2, 58), (2, 7, 81), (2, 13, NULL), (2, 14, NULL),
 -- Ana (ADM)
 (3, 3, 90), (3, 4, 79), (3, 9, 86), (3, 15, NULL),
 -- Carlos (PSI)
 (4, 5, 68), (4, 6, 77), (4, 10, 83), (4, 17, NULL),
 -- Laura (ISW)
 (5, 1, 99), (5, 2, 93), (5, 14, NULL),
 -- Pedro (ADM)
 (6, 3, 65), (6, 4, 55), (6, 16, NULL);
GO
PRINT 'UTA_Academico creada correctamente.';
