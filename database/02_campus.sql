/* =====================================================================
   UTA - Base de datos del microservicio CAMPUS (campus-service)
   Recintos y aulas con geolocalización (latitud / longitud).
   Usa el tipo espacial GEOGRAPHY de SQL Server para calcular distancias.
   ¡OJO! Este script recrea las tablas y reinicia los datos de ejemplo.
   ===================================================================== */
IF DB_ID('UTA_Campus') IS NULL CREATE DATABASE UTA_Campus;
GO
USE UTA_Campus;
GO

DROP TABLE IF EXISTS Aula, Recinto;
GO

CREATE TABLE Recinto (
    RecintoId  INT IDENTITY PRIMARY KEY,
    Codigo     VARCHAR(10)   NOT NULL UNIQUE,
    Nombre     NVARCHAR(120) NOT NULL,
    Direccion  NVARCHAR(200) NOT NULL,
    Ciudad     NVARCHAR(80)  NOT NULL,
    Latitud    DECIMAL(9,6)  NOT NULL CHECK (Latitud BETWEEN -90 AND 90),
    Longitud   DECIMAL(9,6)  NOT NULL CHECK (Longitud BETWEEN -180 AND 180),
    Telefono   VARCHAR(20)   NULL,
    Horario    NVARCHAR(120) NULL,
    EsSede     BIT           NOT NULL DEFAULT 0
);

CREATE TABLE Aula (
    AulaId       INT IDENTITY PRIMARY KEY,
    RecintoId    INT           NOT NULL REFERENCES Recinto(RecintoId),
    Codigo       VARCHAR(15)   NOT NULL UNIQUE,
    Edificio     NVARCHAR(60)  NOT NULL,
    Piso         TINYINT       NOT NULL DEFAULT 1,
    Capacidad    SMALLINT      NOT NULL CHECK (Capacidad > 0),
    Tipo         VARCHAR(15)   NOT NULL DEFAULT 'TEORICA'
                 CHECK (Tipo IN ('TEORICA','LABORATORIO','AUDITORIO')),
    Latitud      DECIMAL(9,6)  NOT NULL,
    Longitud     DECIMAL(9,6)  NOT NULL,
    Equipamiento NVARCHAR(200) NULL
);
GO

/* -------------------------- VALIDACIONES -------------------------- */
/* Cada SP de Crear/Actualizar llama a su sp_*_Validar antes de guardar (THROW 50001 = mensaje para el usuario). */
CREATE OR ALTER PROCEDURE sp_Validar_Telefono @telefono VARCHAR(20) AS
BEGIN
    SET NOCOUNT ON;
    IF @telefono IS NULL RETURN;   -- el teléfono es opcional
    IF @telefono LIKE '%[^0-9 ()+-]%'
        THROW 50001, N'El teléfono solo puede contener números (ej. 809-555-1000).', 1;
    DECLARE @digitos VARCHAR(20) =
        REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(@telefono, ' ', ''), '-', ''), '(', ''), ')', ''), '+', '');
    IF LEN(@digitos) NOT IN (10, 11) OR (LEN(@digitos) = 11 AND LEFT(@digitos, 1) <> '1')
        THROW 50001, N'El teléfono debe tener 10 dígitos (ej. 809-555-1000).', 1;
END;
GO
CREATE OR ALTER PROCEDURE sp_Validar_Coordenadas @latitud DECIMAL(9,6), @longitud DECIMAL(9,6) AS
BEGIN
    SET NOCOUNT ON;
    IF @latitud NOT BETWEEN -90 AND 90 THROW 50001, N'La latitud debe estar entre -90 y 90.', 1;
    IF @longitud NOT BETWEEN -180 AND 180 THROW 50001, N'La longitud debe estar entre -180 y 180.', 1;
END;
GO
CREATE OR ALTER PROCEDURE sp_Recinto_Validar
    @codigo VARCHAR(10), @nombre NVARCHAR(120), @direccion NVARCHAR(200), @ciudad NVARCHAR(80),
    @latitud DECIMAL(9,6), @longitud DECIMAL(9,6), @telefono VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    IF @codigo IS NULL OR LEN(@codigo) < 2 OR @codigo LIKE '%[^A-Za-z0-9]%'
        THROW 50001, N'El código del recinto debe tener de 2 a 10 letras o números, sin espacios (ej. SD).', 1;
    IF @nombre IS NULL OR @nombre NOT LIKE N'%[a-zA-Z]%'
        THROW 50001, N'Escriba un nombre válido para el recinto.', 1;
    IF @direccion IS NULL OR @direccion NOT LIKE N'%[a-zA-Z]%'
        THROW 50001, N'Escriba una dirección válida.', 1;
    IF @ciudad IS NULL OR @ciudad LIKE N'%[^a-zA-ZáéíóúÁÉÍÓÚñÑüÜ .''-]%'
        THROW 50001, N'La ciudad solo puede contener letras y espacios.', 1;
    IF @latitud IS NULL OR @longitud IS NULL
        THROW 50001, N'Indique la ubicación del recinto en el mapa.', 1;
    EXEC sp_Validar_Coordenadas @latitud, @longitud;
    EXEC sp_Validar_Telefono @telefono;
END;
GO
CREATE OR ALTER PROCEDURE sp_Aula_Validar
    @codigo VARCHAR(15), @edificio NVARCHAR(60), @piso INT, @capacidad INT,
    @latitud DECIMAL(9,6), @longitud DECIMAL(9,6)
AS
BEGIN
    SET NOCOUNT ON;
    IF @codigo IS NULL OR LEN(@codigo) < 2 OR @codigo LIKE '%[^A-Za-z0-9-]%'
        THROW 50001, N'El código del aula solo puede contener letras, números y guiones (ej. SD-A103).', 1;
    IF @edificio IS NULL OR @edificio NOT LIKE N'%[a-zA-Z]%'
        THROW 50001, N'Escriba un nombre válido para el edificio.', 1;
    IF @piso IS NOT NULL AND @piso NOT BETWEEN 0 AND 50
        THROW 50001, N'El piso debe estar entre 0 y 50.', 1;
    IF @capacidad IS NULL OR @capacidad NOT BETWEEN 1 AND 1000
        THROW 50001, N'La capacidad debe estar entre 1 y 1000 personas.', 1;
    EXEC sp_Validar_Coordenadas @latitud, @longitud;
END;
GO

/* ============================ RECINTO ============================= */
CREATE OR ALTER PROCEDURE sp_Recinto_Listar AS
BEGIN
    SET NOCOUNT ON;
    SELECT r.RecintoId AS id, r.Codigo AS codigo, r.Nombre AS nombre, r.Direccion AS direccion, r.Ciudad AS ciudad,
           r.Latitud AS latitud, r.Longitud AS longitud, r.Telefono AS telefono, r.Horario AS horario, r.EsSede AS esSede,
           (SELECT COUNT(*) FROM Aula a WHERE a.RecintoId = r.RecintoId) AS totalAulas
    FROM Recinto r ORDER BY r.EsSede DESC, r.Nombre;
END;
GO
CREATE OR ALTER PROCEDURE sp_Recinto_Obtener @id INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT RecintoId AS id, Codigo AS codigo, Nombre AS nombre, Direccion AS direccion, Ciudad AS ciudad,
           Latitud AS latitud, Longitud AS longitud, Telefono AS telefono, Horario AS horario, EsSede AS esSede
    FROM Recinto WHERE RecintoId = @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Recinto_Crear
    @codigo VARCHAR(10), @nombre NVARCHAR(120), @direccion NVARCHAR(200), @ciudad NVARCHAR(80),
    @latitud DECIMAL(9,6), @longitud DECIMAL(9,6), @telefono VARCHAR(20) = NULL, @horario NVARCHAR(120) = NULL,
    @esSede BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    EXEC sp_Recinto_Validar @codigo, @nombre, @direccion, @ciudad, @latitud, @longitud, @telefono;
    INSERT INTO Recinto (Codigo, Nombre, Direccion, Ciudad, Latitud, Longitud, Telefono, Horario, EsSede)
    VALUES (UPPER(@codigo), @nombre, @direccion, @ciudad, @latitud, @longitud, @telefono, @horario, ISNULL(@esSede, 0));
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC sp_Recinto_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Recinto_Actualizar
    @id INT, @codigo VARCHAR(10), @nombre NVARCHAR(120), @direccion NVARCHAR(200), @ciudad NVARCHAR(80),
    @latitud DECIMAL(9,6), @longitud DECIMAL(9,6), @telefono VARCHAR(20) = NULL, @horario NVARCHAR(120) = NULL,
    @esSede BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    EXEC sp_Recinto_Validar @codigo, @nombre, @direccion, @ciudad, @latitud, @longitud, @telefono;
    UPDATE Recinto SET Codigo = UPPER(@codigo), Nombre = @nombre, Direccion = @direccion, Ciudad = @ciudad,
           Latitud = @latitud, Longitud = @longitud, Telefono = @telefono, Horario = @horario, EsSede = ISNULL(@esSede, 0)
    WHERE RecintoId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'El recinto no existe.', 1;
    EXEC sp_Recinto_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Recinto_Eliminar @id INT AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM Aula WHERE RecintoId = @id)
        THROW 50001, N'No se puede eliminar el recinto porque tiene aulas registradas.', 1;
    DELETE FROM Recinto WHERE RecintoId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'El recinto no existe.', 1;
END;
GO
/* Recintos ordenados por distancia a un punto (geolocalización del usuario) */
CREATE OR ALTER PROCEDURE sp_Recinto_Cercanos @latitud FLOAT, @longitud FLOAT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @punto GEOGRAPHY = GEOGRAPHY::Point(@latitud, @longitud, 4326);
    SELECT r.RecintoId AS id, r.Codigo AS codigo, r.Nombre AS nombre, r.Direccion AS direccion, r.Ciudad AS ciudad,
           r.Latitud AS latitud, r.Longitud AS longitud, r.Telefono AS telefono, r.Horario AS horario,
           CAST(GEOGRAPHY::Point(r.Latitud, r.Longitud, 4326).STDistance(@punto) / 1000.0 AS DECIMAL(9,2)) AS distanciaKm
    FROM Recinto r
    ORDER BY distanciaKm;
END;
GO

/* ============================== AULA ============================== */
CREATE OR ALTER PROCEDURE sp_Aula_Listar AS
BEGIN
    SET NOCOUNT ON;
    SELECT a.AulaId AS id, a.RecintoId AS recintoId, r.Nombre AS recinto, r.Ciudad AS ciudad, a.Codigo AS codigo,
           a.Edificio AS edificio, a.Piso AS piso, a.Capacidad AS capacidad, a.Tipo AS tipo,
           a.Latitud AS latitud, a.Longitud AS longitud, a.Equipamiento AS equipamiento
    FROM Aula a JOIN Recinto r ON r.RecintoId = a.RecintoId
    ORDER BY r.Nombre, a.Codigo;
END;
GO
CREATE OR ALTER PROCEDURE sp_Aula_Obtener @id INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT a.AulaId AS id, a.RecintoId AS recintoId, r.Nombre AS recinto, r.Ciudad AS ciudad, a.Codigo AS codigo,
           a.Edificio AS edificio, a.Piso AS piso, a.Capacidad AS capacidad, a.Tipo AS tipo,
           a.Latitud AS latitud, a.Longitud AS longitud, a.Equipamiento AS equipamiento
    FROM Aula a JOIN Recinto r ON r.RecintoId = a.RecintoId WHERE a.AulaId = @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Aula_ListarPorRecinto @recintoId INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT a.AulaId AS id, a.RecintoId AS recintoId, a.Codigo AS codigo, a.Edificio AS edificio, a.Piso AS piso,
           a.Capacidad AS capacidad, a.Tipo AS tipo, a.Latitud AS latitud, a.Longitud AS longitud,
           a.Equipamiento AS equipamiento
    FROM Aula a WHERE a.RecintoId = @recintoId ORDER BY a.Codigo;
END;
GO
CREATE OR ALTER PROCEDURE sp_Aula_Buscar @texto NVARCHAR(60) AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP 10 a.AulaId AS id, a.RecintoId AS recintoId, r.Nombre AS recinto, r.Direccion AS direccion,
           a.Codigo AS codigo, a.Edificio AS edificio, a.Piso AS piso, a.Capacidad AS capacidad, a.Tipo AS tipo,
           a.Latitud AS latitud, a.Longitud AS longitud, a.Equipamiento AS equipamiento
    FROM Aula a JOIN Recinto r ON r.RecintoId = a.RecintoId
    WHERE a.Codigo LIKE '%' + @texto + '%' OR a.Edificio LIKE '%' + @texto + '%'
    ORDER BY a.Codigo;
END;
GO
CREATE OR ALTER PROCEDURE sp_Aula_Crear
    @recintoId INT, @codigo VARCHAR(15), @edificio NVARCHAR(60), @piso INT = 1, @capacidad INT,
    @tipo VARCHAR(15) = 'TEORICA', @latitud DECIMAL(9,6) = NULL, @longitud DECIMAL(9,6) = NULL,
    @equipamiento NVARCHAR(200) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    -- Si no se indican coordenadas, se usan las del recinto
    IF @latitud IS NULL OR @longitud IS NULL
        SELECT @latitud = Latitud, @longitud = Longitud FROM Recinto WHERE RecintoId = @recintoId;
    EXEC sp_Aula_Validar @codigo, @edificio, @piso, @capacidad, @latitud, @longitud;
    INSERT INTO Aula (RecintoId, Codigo, Edificio, Piso, Capacidad, Tipo, Latitud, Longitud, Equipamiento)
    VALUES (@recintoId, UPPER(@codigo), @edificio, ISNULL(@piso, 1), @capacidad, ISNULL(@tipo, 'TEORICA'),
            @latitud, @longitud, @equipamiento);
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC sp_Aula_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Aula_Actualizar
    @id INT, @recintoId INT, @codigo VARCHAR(15), @edificio NVARCHAR(60), @piso INT = 1, @capacidad INT,
    @tipo VARCHAR(15) = 'TEORICA', @latitud DECIMAL(9,6) = NULL, @longitud DECIMAL(9,6) = NULL,
    @equipamiento NVARCHAR(200) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @latitud IS NULL OR @longitud IS NULL
        SELECT @latitud = Latitud, @longitud = Longitud FROM Recinto WHERE RecintoId = @recintoId;
    EXEC sp_Aula_Validar @codigo, @edificio, @piso, @capacidad, @latitud, @longitud;
    UPDATE Aula SET RecintoId = @recintoId, Codigo = UPPER(@codigo), Edificio = @edificio, Piso = ISNULL(@piso, 1),
           Capacidad = @capacidad, Tipo = ISNULL(@tipo, 'TEORICA'), Latitud = @latitud, Longitud = @longitud,
           Equipamiento = @equipamiento
    WHERE AulaId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'El aula no existe.', 1;
    EXEC sp_Aula_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Aula_Eliminar @id INT AS
BEGIN
    SET NOCOUNT ON;
    DELETE FROM Aula WHERE AulaId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'El aula no existe.', 1;
END;
GO

/* ========================= DATOS DE EJEMPLO ======================= */
INSERT INTO Recinto (Codigo, Nombre, Direccion, Ciudad, Latitud, Longitud, Telefono, Horario, EsSede) VALUES
 ('SD',  N'Recinto Santo Domingo (Sede Central)', N'Av. Winston Churchill #1050, Ensanche Piantini',
         N'Santo Domingo', 18.470100, -69.939200, '809-555-1000', N'Lun-Vie 7:00 a.m.-10:00 p.m. / Sáb 8:00 a.m.-2:00 p.m.', 1),
 ('STI', N'Recinto Santiago', N'Av. Juan Pablo Duarte #210, Los Jardines Metropolitanos',
         N'Santiago de los Caballeros', 19.450500, -70.690600, '809-555-2000', N'Lun-Vie 7:00 a.m.-10:00 p.m. / Sáb 8:00 a.m.-1:00 p.m.', 0),
 ('LRM', N'Recinto La Romana', N'Av. Padre Abreu #45, Centro',
         N'La Romana', 18.427300, -68.972800, '809-555-3000', N'Lun-Vie 8:00 a.m.-9:00 p.m.', 0);

INSERT INTO Aula (RecintoId, Codigo, Edificio, Piso, Capacidad, Tipo, Latitud, Longitud, Equipamiento) VALUES
 (1, 'SD-A101',  N'Edificio A', 1, 40, 'TEORICA',     18.470350, -69.939450, N'Proyector, aire acondicionado'),
 (1, 'SD-A102',  N'Edificio A', 1, 40, 'TEORICA',     18.470380, -69.939300, N'Proyector, pizarra digital'),
 (1, 'SD-LAB1',  N'Edificio B', 2, 30, 'LABORATORIO', 18.469850, -69.938950, N'30 computadoras, proyector'),
 (1, 'SD-B201',  N'Edificio B', 2, 45, 'TEORICA',     18.469800, -69.939150, N'Proyector, sonido'),
 (2, 'STI-A101', N'Edificio Principal', 1, 40, 'TEORICA',     19.450700, -70.690800, N'Proyector'),
 (2, 'STI-A102', N'Edificio Principal', 1, 40, 'TEORICA',     19.450650, -70.690400, N'Proyector, aire acondicionado'),
 (2, 'STI-LAB1', N'Edificio de Tecnología', 2, 28, 'LABORATORIO', 19.450250, -70.690700, N'28 computadoras'),
 (3, 'LRM-A101', N'Edificio Único', 1, 35, 'TEORICA',  18.427450, -68.972950, N'Proyector'),
 (3, 'LRM-A102', N'Edificio Único', 2, 35, 'TEORICA',  18.427150, -68.972650, N'Proyector, aire acondicionado'),
 (1, 'SD-AUD',   N'Edificio C', 1, 250, 'AUDITORIO',  18.470600, -69.938900, N'Escenario, sonido, proyector');
GO
PRINT 'UTA_Campus creada correctamente.';
