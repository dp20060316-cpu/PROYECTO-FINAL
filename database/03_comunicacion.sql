/* =====================================================================
   UTA - Base de datos del microservicio COMUNICACIÓN (announcement-service)
   Anuncios institucionales y base de conocimiento de procesos
   (la usa el asistente de IA para responder preguntas).
   ¡OJO! Este script recrea las tablas y reinicia los datos de ejemplo.
   ===================================================================== */
IF DB_ID('UTA_Comunicacion') IS NULL CREATE DATABASE UTA_Comunicacion;
GO
USE UTA_Comunicacion;
GO

DROP TABLE IF EXISTS Anuncio, Proceso;
GO

CREATE TABLE Anuncio (
    AnuncioId        INT IDENTITY PRIMARY KEY,
    Titulo           NVARCHAR(150) NOT NULL,
    Contenido        NVARCHAR(MAX) NOT NULL,
    Categoria        VARCHAR(20)   NOT NULL DEFAULT 'ACADEMICO'
                     CHECK (Categoria IN ('ACADEMICO','ADMINISTRATIVO','EVENTO','URGENTE')),
    RecintoId        INT NULL,                   -- NULL = todos los recintos (ref. lógica a campus-service)
    FechaPublicacion DATE NOT NULL DEFAULT CAST(GETDATE() AS DATE),
    FechaExpiracion  DATE NULL,
    Destacado        BIT  NOT NULL DEFAULT 0
);

CREATE TABLE Proceso (
    ProcesoId     INT IDENTITY PRIMARY KEY,
    Titulo        NVARCHAR(150) NOT NULL,
    Categoria     NVARCHAR(60)  NOT NULL,
    Descripcion   NVARCHAR(MAX) NOT NULL,
    Pasos         NVARCHAR(MAX) NULL,
    Requisitos    NVARCHAR(MAX) NULL,
    Departamento  NVARCHAR(120) NULL,
    PalabrasClave NVARCHAR(400) NULL
);
GO

/* -------------------------- VALIDACIONES -------------------------- */
/* Cada SP de Crear/Actualizar llama a su sp_*_Validar antes de guardar (THROW 50001 = mensaje para el usuario). */
CREATE OR ALTER PROCEDURE sp_Anuncio_Validar
    @titulo NVARCHAR(150), @contenido NVARCHAR(MAX), @fechaPublicacion DATE, @fechaExpiracion DATE
AS
BEGIN
    SET NOCOUNT ON;
    IF @titulo IS NULL OR LEN(@titulo) < 3 OR @titulo NOT LIKE N'%[a-zA-Z]%'
        THROW 50001, N'Escriba un título válido para el anuncio (mínimo 3 caracteres).', 1;
    IF @contenido IS NULL OR LEN(@contenido) < 10
        THROW 50001, N'El contenido del anuncio debe tener al menos 10 caracteres.', 1;
    IF @fechaExpiracion IS NOT NULL AND @fechaExpiracion < ISNULL(@fechaPublicacion, CAST(GETDATE() AS DATE))
        THROW 50001, N'La fecha de expiración no puede ser anterior a la de publicación.', 1;
END;
GO
CREATE OR ALTER PROCEDURE sp_Proceso_Validar
    @titulo NVARCHAR(150), @categoria NVARCHAR(60), @descripcion NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    IF @titulo IS NULL OR LEN(@titulo) < 3 OR @titulo NOT LIKE N'%[a-zA-Z]%'
        THROW 50001, N'Escriba un título válido para el proceso (mínimo 3 caracteres).', 1;
    IF @categoria IS NULL OR @categoria LIKE N'%[^a-zA-ZáéíóúÁÉÍÓÚñÑüÜ /-]%'
        THROW 50001, N'La categoría solo puede contener letras y espacios.', 1;
    IF @descripcion IS NULL OR LEN(@descripcion) < 10
        THROW 50001, N'La descripción del proceso debe tener al menos 10 caracteres.', 1;
END;
GO

/* ============================ ANUNCIO ============================= */
CREATE OR ALTER PROCEDURE sp_Anuncio_Listar AS
BEGIN
    SET NOCOUNT ON;
    SELECT AnuncioId AS id, Titulo AS titulo, Contenido AS contenido, Categoria AS categoria, RecintoId AS recintoId,
           CONVERT(VARCHAR(10), FechaPublicacion, 23) AS fechaPublicacion,
           CONVERT(VARCHAR(10), FechaExpiracion, 23) AS fechaExpiracion, Destacado AS destacado,
           CAST(CASE WHEN FechaExpiracion IS NULL OR FechaExpiracion >= CAST(GETDATE() AS DATE) THEN 1 ELSE 0 END AS BIT) AS vigente
    FROM Anuncio ORDER BY FechaPublicacion DESC, AnuncioId DESC;
END;
GO
CREATE OR ALTER PROCEDURE sp_Anuncio_ListarVigentes AS
BEGIN
    SET NOCOUNT ON;
    SELECT AnuncioId AS id, Titulo AS titulo, Contenido AS contenido, Categoria AS categoria, RecintoId AS recintoId,
           CONVERT(VARCHAR(10), FechaPublicacion, 23) AS fechaPublicacion,
           CONVERT(VARCHAR(10), FechaExpiracion, 23) AS fechaExpiracion, Destacado AS destacado
    FROM Anuncio
    WHERE FechaPublicacion <= CAST(GETDATE() AS DATE)
      AND (FechaExpiracion IS NULL OR FechaExpiracion >= CAST(GETDATE() AS DATE))
    ORDER BY Destacado DESC, CASE Categoria WHEN 'URGENTE' THEN 0 ELSE 1 END, FechaPublicacion DESC;
END;
GO
CREATE OR ALTER PROCEDURE sp_Anuncio_Obtener @id INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT AnuncioId AS id, Titulo AS titulo, Contenido AS contenido, Categoria AS categoria, RecintoId AS recintoId,
           CONVERT(VARCHAR(10), FechaPublicacion, 23) AS fechaPublicacion,
           CONVERT(VARCHAR(10), FechaExpiracion, 23) AS fechaExpiracion, Destacado AS destacado
    FROM Anuncio WHERE AnuncioId = @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Anuncio_Crear
    @titulo NVARCHAR(150), @contenido NVARCHAR(MAX), @categoria VARCHAR(20) = 'ACADEMICO', @recintoId INT = NULL,
    @fechaPublicacion DATE = NULL, @fechaExpiracion DATE = NULL, @destacado BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    EXEC sp_Anuncio_Validar @titulo, @contenido, @fechaPublicacion, @fechaExpiracion;
    INSERT INTO Anuncio (Titulo, Contenido, Categoria, RecintoId, FechaPublicacion, FechaExpiracion, Destacado)
    VALUES (@titulo, @contenido, ISNULL(@categoria, 'ACADEMICO'), @recintoId,
            ISNULL(@fechaPublicacion, CAST(GETDATE() AS DATE)), @fechaExpiracion, ISNULL(@destacado, 0));
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC sp_Anuncio_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Anuncio_Actualizar
    @id INT, @titulo NVARCHAR(150), @contenido NVARCHAR(MAX), @categoria VARCHAR(20) = 'ACADEMICO', @recintoId INT = NULL,
    @fechaPublicacion DATE = NULL, @fechaExpiracion DATE = NULL, @destacado BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    EXEC sp_Anuncio_Validar @titulo, @contenido, @fechaPublicacion, @fechaExpiracion;
    UPDATE Anuncio SET Titulo = @titulo, Contenido = @contenido, Categoria = ISNULL(@categoria, 'ACADEMICO'),
           RecintoId = @recintoId, FechaPublicacion = ISNULL(@fechaPublicacion, FechaPublicacion),
           FechaExpiracion = @fechaExpiracion, Destacado = ISNULL(@destacado, 0)
    WHERE AnuncioId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'El anuncio no existe.', 1;
    EXEC sp_Anuncio_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Anuncio_Eliminar @id INT AS
BEGIN
    SET NOCOUNT ON;
    DELETE FROM Anuncio WHERE AnuncioId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'El anuncio no existe.', 1;
END;
GO

/* ============================ PROCESO ============================= */
CREATE OR ALTER PROCEDURE sp_Proceso_Listar AS
BEGIN
    SET NOCOUNT ON;
    SELECT ProcesoId AS id, Titulo AS titulo, Categoria AS categoria, Descripcion AS descripcion, Pasos AS pasos,
           Requisitos AS requisitos, Departamento AS departamento, PalabrasClave AS palabrasClave
    FROM Proceso ORDER BY Categoria, Titulo;
END;
GO
CREATE OR ALTER PROCEDURE sp_Proceso_Obtener @id INT AS
BEGIN
    SET NOCOUNT ON;
    SELECT ProcesoId AS id, Titulo AS titulo, Categoria AS categoria, Descripcion AS descripcion, Pasos AS pasos,
           Requisitos AS requisitos, Departamento AS departamento, PalabrasClave AS palabrasClave
    FROM Proceso WHERE ProcesoId = @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Proceso_Crear
    @titulo NVARCHAR(150), @categoria NVARCHAR(60), @descripcion NVARCHAR(MAX), @pasos NVARCHAR(MAX) = NULL,
    @requisitos NVARCHAR(MAX) = NULL, @departamento NVARCHAR(120) = NULL, @palabrasClave NVARCHAR(400) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    EXEC sp_Proceso_Validar @titulo, @categoria, @descripcion;
    INSERT INTO Proceso (Titulo, Categoria, Descripcion, Pasos, Requisitos, Departamento, PalabrasClave)
    VALUES (@titulo, @categoria, @descripcion, @pasos, @requisitos, @departamento, @palabrasClave);
    DECLARE @id INT = SCOPE_IDENTITY();
    EXEC sp_Proceso_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Proceso_Actualizar
    @id INT, @titulo NVARCHAR(150), @categoria NVARCHAR(60), @descripcion NVARCHAR(MAX), @pasos NVARCHAR(MAX) = NULL,
    @requisitos NVARCHAR(MAX) = NULL, @departamento NVARCHAR(120) = NULL, @palabrasClave NVARCHAR(400) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    EXEC sp_Proceso_Validar @titulo, @categoria, @descripcion;
    UPDATE Proceso SET Titulo = @titulo, Categoria = @categoria, Descripcion = @descripcion, Pasos = @pasos,
           Requisitos = @requisitos, Departamento = @departamento, PalabrasClave = @palabrasClave
    WHERE ProcesoId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'El proceso no existe.', 1;
    EXEC sp_Proceso_Obtener @id;
END;
GO
CREATE OR ALTER PROCEDURE sp_Proceso_Eliminar @id INT AS
BEGIN
    SET NOCOUNT ON;
    DELETE FROM Proceso WHERE ProcesoId = @id;
    IF @@ROWCOUNT = 0 THROW 50404, N'El proceso no existe.', 1;
END;
GO
/* Búsqueda por relevancia: @texto = palabras separadas por espacio (ya normalizadas).
   Cuenta cuántas palabras aparecen en título / palabras clave (peso 3) o descripción (peso 1),
   ignorando mayúsculas y acentos. */
CREATE OR ALTER PROCEDURE sp_Proceso_Buscar @texto NVARCHAR(400) AS
BEGIN
    SET NOCOUNT ON;
    WITH palabras AS (
        SELECT DISTINCT LTRIM(RTRIM(value)) AS p FROM STRING_SPLIT(@texto, ' ')
        WHERE LEN(LTRIM(RTRIM(value))) >= 3
    ), puntaje AS (
        SELECT pr.ProcesoId,
               SUM(CASE WHEN (pr.Titulo + N' ' + ISNULL(pr.PalabrasClave, N'')) COLLATE Latin1_General_CI_AI
                             LIKE N'%' + w.p + N'%' THEN 3 ELSE 0 END
                 + CASE WHEN pr.Descripcion COLLATE Latin1_General_CI_AI LIKE N'%' + w.p + N'%' THEN 1 ELSE 0 END) AS relevancia
        FROM Proceso pr CROSS JOIN palabras w
        GROUP BY pr.ProcesoId
    )
    SELECT TOP 3 pr.ProcesoId AS id, pr.Titulo AS titulo, pr.Categoria AS categoria, pr.Descripcion AS descripcion,
           pr.Pasos AS pasos, pr.Requisitos AS requisitos, pr.Departamento AS departamento, pu.relevancia
    FROM puntaje pu JOIN Proceso pr ON pr.ProcesoId = pu.ProcesoId
    WHERE pu.relevancia >= 3      -- al menos una coincidencia en el título o en las palabras clave
    ORDER BY pu.relevancia DESC;
END;
GO

/* ========================= DATOS DE EJEMPLO ======================= */
INSERT INTO Anuncio (Titulo, Contenido, Categoria, RecintoId, FechaPublicacion, FechaExpiracion, Destacado) VALUES
 (N'Exámenes finales del cuatrimestre 2026-3',
  N'Los exámenes finales se realizarán del 8 al 13 de diciembre de 2026. Consulta con tu profesor el aula y la hora de tu examen. Recuerda llevar tu carnet estudiantil.',
  'ACADEMICO', NULL, '2026-11-18', '2026-12-13', 1),
 (N'Inscripción del cuatrimestre 2027-1',
  N'La inscripción para el cuatrimestre 2027-1 estará abierta del 1 al 12 de diciembre de 2026 desde el portal estudiantil. Debes estar al día con tus pagos para poder inscribirte.',
  'ADMINISTRATIVO', NULL, '2026-11-15', '2026-12-12', 1),
 (N'Feria de Empleo UTA 2026',
  N'Más de 30 empresas estarán reclutando estudiantes y egresados el viernes 28 de noviembre de 9:00 a.m. a 3:00 p.m. en el Auditorio del Recinto Santo Domingo. Lleva tu currículum impreso.',
  'EVENTO', 1, '2026-11-10', '2026-11-28', 0),
 (N'Corte de energía programado en el Recinto Santiago',
  N'El martes 25 de noviembre no habrá energía eléctrica de 8:00 a.m. a 12:00 p.m. por mantenimiento. Las clases de ese horario serán virtuales.',
  'URGENTE', 2, '2026-11-20', '2026-11-25', 1),
 (N'Charla: Inteligencia Artificial en el desarrollo de software',
  N'Conferencia gratuita el jueves 4 de diciembre a las 6:00 p.m. en el SD-AUD. Abierta a todos los estudiantes. Inscríbete en la Dirección de Vida Estudiantil.',
  'EVENTO', 1, '2026-11-19', '2026-12-04', 0),
 (N'Fecha límite de pago de la tercera cuota',
  N'El plazo para pagar la tercera cuota del cuatrimestre 2026-3 vence el 30 de noviembre de 2026. Después de esa fecha se aplicará un recargo del 5 %.',
  'ADMINISTRATIVO', NULL, '2026-11-01', '2026-11-30', 0),
 (N'Bienvenida al cuatrimestre 2026-3',
  N'¡Bienvenidos de vuelta! Las clases inician el 7 de septiembre.',
  'ACADEMICO', NULL, '2026-09-01', '2026-09-15', 0);

INSERT INTO Proceso (Titulo, Categoria, Descripcion, Pasos, Requisitos, Departamento, PalabrasClave) VALUES
 (N'Inscripción de asignaturas', N'Registro',
  N'Proceso para seleccionar las asignaturas y secciones que cursarás en el periodo. Se realiza en línea desde el portal estudiantil (menú "Inscripción") mientras la inscripción del periodo esté abierta. El máximo es de 24 créditos por periodo.',
  N'1. Inicia sesión en el portal estudiantil. 2. Entra a "Inscripción". 3. Revisa la oferta de tu carrera. 4. Pulsa "Inscribir" en la sección que prefieras (verifica cupo y horario). 5. Confirma que la asignatura aparece en "Mis asignaturas inscritas".',
  N'Estar activo, estar al día con los pagos, no exceder 24 créditos.',
  N'Departamento de Registro', N'inscribir inscripcion seleccion materias asignaturas matricular secciones cupo creditos'),
 (N'Retiro de asignaturas', N'Registro',
  N'Puedes retirar una asignatura del periodo activo mientras no tenga calificación final. El retiro no afecta tu índice académico, pero el pago no es reembolsable después de la segunda semana de clases.',
  N'1. Entra a "Inscripción" en el portal. 2. En "Mis asignaturas inscritas" pulsa "Retirar". 3. Confirma el retiro.',
  N'La asignatura debe pertenecer al periodo activo y no estar calificada.',
  N'Departamento de Registro', N'retirar retiro quitar eliminar materia asignatura baja'),
 (N'Sistema de calificaciones e índice académico', N'Académico',
  N'Las notas van de 0 a 100. Literales: A (90-100) = 4 puntos, B (80-89) = 3, C (70-79) = 2, D (60-69) = 1, F (0-59) = 0. La nota mínima para aprobar es 60. El índice académico es el promedio ponderado de los puntos por los créditos. Con índice menor de 2.00 el estudiante queda en prueba académica. Honores al graduarse: Cum Laude (3.20), Magna Cum Laude (3.50), Summa Cum Laude (3.80).',
  NULL, NULL, N'Vicerrectoría Académica', N'nota notas calificacion indice promedio literal aprobar reprobar puntos honor prueba academica'),
 (N'Revisión de calificación', N'Académico',
  N'Si no estás de acuerdo con una calificación final puedes solicitar una revisión dentro de los 5 días hábiles siguientes a su publicación.',
  N'1. Habla primero con tu profesor. 2. Si no se resuelve, llena el formulario de revisión en Registro. 3. La coordinación de la carrera responde en un máximo de 10 días hábiles.',
  N'Formulario de revisión, copia del examen o evidencia (si la tienes).',
  N'Coordinación de Carrera / Registro', N'revision revisar reclamo reclamar nota calificacion error'),
 (N'Solicitud de récord de notas y certificaciones', N'Registro',
  N'Puedes solicitar tu récord de notas oficial, certificación de estudios o carta de estudiante activo.',
  N'1. Paga el servicio en Caja o en línea (récord: RD$500, certificación: RD$350). 2. Solicítalo en Registro con el comprobante. 3. Se entrega en 3 días hábiles.',
  N'Comprobante de pago, cédula o carnet estudiantil.',
  N'Departamento de Registro', N'record certificacion certificado carta constancia documento estudiante activo'),
 (N'Pagos, cuotas y formas de pago', N'Finanzas',
  N'El cuatrimestre se paga en 3 cuotas. Se aceptan pagos en Caja de cualquier recinto, transferencia bancaria y tarjeta de crédito/débito en línea. Los pagos tardíos tienen un recargo del 5 %.',
  N'1. Consulta tu estado de cuenta en Caja o por correo a finanzas@uta.edu.do. 2. Realiza el pago. 3. Conserva tu comprobante.',
  NULL, N'Departamento de Finanzas (Caja)', N'pago pagar cuota cuotas deuda precio costo colegiatura tarjeta transferencia recargo'),
 (N'Becas y ayudas financieras', N'Finanzas',
  N'La UTA ofrece becas por excelencia académica (índice de 3.50 o más: 50 % de descuento), becas socioeconómicas y descuentos para hermanos (10 %). Las solicitudes se reciben durante el mes previo a cada cuatrimestre.',
  N'1. Llena la solicitud en la Oficina de Becas. 2. Entrega los documentos. 3. Espera la evaluación (15 días hábiles).',
  N'Índice académico (para beca de excelencia), carta de solicitud, documentos de ingresos familiares (beca socioeconómica).',
  N'Oficina de Becas', N'beca becas descuento ayuda financiera excelencia'),
 (N'Carnet estudiantil', N'Servicios',
  N'El carnet es obligatorio para entrar a los recintos, usar la biblioteca y presentar exámenes. La primera emisión es gratis; la reposición cuesta RD$300.',
  N'1. Ve a Servicios Estudiantiles con tu cédula. 2. Toma de foto. 3. Recíbelo en 2 días hábiles.',
  N'Cédula de identidad, comprobante de inscripción.', N'Servicios Estudiantiles', N'carnet carne identificacion tarjeta perdida reposicion'),
 (N'Admisión de nuevo ingreso', N'Admisiones',
  N'Para ingresar a la UTA debes completar la solicitud de admisión y aprobar la prueba de admisión (POMA o prueba interna).',
  N'1. Llena la solicitud en línea. 2. Entrega los documentos. 3. Toma la prueba de admisión. 4. Paga la inscripción. 5. Asiste a la orientación.',
  N'Récord de notas de bachillerato, certificado de bachiller, acta de nacimiento, cédula, 2 fotos 2x2, certificado médico.',
  N'Oficina de Admisiones', N'admision nuevo ingreso ingresar entrar estudiar requisitos prueba'),
 (N'Reingreso', N'Registro',
  N'Si dejaste de estudiar uno o más periodos, debes solicitar reingreso antes de inscribirte.',
  N'1. Llena la solicitud de reingreso en Registro. 2. Paga la tarifa de reingreso (RD$1,000). 3. Espera la aprobación (5 días hábiles).',
  N'No tener deudas pendientes.', N'Departamento de Registro', N'reingreso volver regresar retomar inactivo'),
 (N'Requisitos y solicitud de graduación', N'Registro',
  N'Para graduarte debes aprobar todas las asignaturas del plan de estudios, tener índice acumulado de 2.00 o más, completar 60 horas de servicio comunitario y no tener deudas.',
  N'1. Solicita la revisión de pensum en Registro. 2. Completa el formulario de graduación. 3. Paga el derecho de graduación. 4. Asiste al ensayo de la ceremonia.',
  N'Pensum completado, índice de 2.00 o más, servicio comunitario, paz y salvo financiero.',
  N'Departamento de Registro', N'graduacion graduarme graduar titulo investidura pensum egresar'),
 (N'Convalidación de asignaturas', N'Registro',
  N'Si estudiaste en otra universidad puedes convalidar asignaturas equivalentes (contenido similar al menos en 75 % y nota mínima de 70).',
  N'1. Solicita la convalidación en Registro. 2. Entrega los programas de las asignaturas. 3. La coordinación evalúa (10 días hábiles).',
  N'Récord de notas legalizado, programas de las asignaturas.', N'Departamento de Registro', N'convalidar convalidacion transferencia otra universidad equivalencia'),
 (N'Cambio de carrera', N'Registro',
  N'Puedes cambiar de carrera una vez. Las asignaturas comunes se reconocen automáticamente.',
  N'1. Entrevista con la coordinación de la nueva carrera. 2. Llena el formulario de cambio en Registro. 3. Se aplica en el siguiente periodo.',
  N'Índice de 2.00 o más.', N'Departamento de Registro', N'cambio cambiar carrera traslado'),
 (N'Horarios de atención y contacto', N'Información general',
  N'Registro: lun-vie 8:00 a.m.-6:00 p.m., registro@uta.edu.do, ext. 1201. Finanzas (Caja): lun-vie 8:00 a.m.-7:00 p.m., sáb 8:00 a.m.-12:00 p.m., finanzas@uta.edu.do, ext. 1301. Admisiones: admisiones@uta.edu.do, ext. 1101. Soporte tecnológico: soporte@uta.edu.do, ext. 1501. Teléfono central: 809-555-1000.',
  NULL, NULL, N'Rectoría', N'horario atencion contacto telefono correo oficina extension llamar'),
 (N'Calendario académico 2026-3', N'Información general',
  N'Inicio de clases: 7 de septiembre de 2026. Último día para retiro con reembolso: 18 de septiembre. Exámenes parciales: 19 al 24 de octubre. Exámenes finales: 8 al 13 de diciembre. Publicación de notas: 17 de diciembre. Fin del periodo: 19 de diciembre. Inscripción 2027-1: 1 al 12 de diciembre.',
  NULL, NULL, N'Vicerrectoría Académica', N'calendario fechas fecha inicio fin examenes parciales finales vacaciones cuando'),
 (N'Biblioteca y laboratorios', N'Servicios',
  N'La biblioteca abre de lunes a viernes de 7:00 a.m. a 9:00 p.m. y sábados de 8:00 a.m. a 1:00 p.m. Se pueden tomar prestados hasta 3 libros por 7 días. Los laboratorios de computación están disponibles fuera del horario de clases presentando el carnet.',
  NULL, N'Carnet estudiantil vigente.', N'Biblioteca Central', N'biblioteca libro libros prestamo laboratorio computadora estudiar'),
 (N'Acceso al portal y cambio de contraseña', N'Soporte tecnológico',
  N'Tu usuario es tu correo institucional o tu matrícula. Si olvidaste tu contraseña, solicita el restablecimiento a Soporte Tecnológico (soporte@uta.edu.do) desde tu correo institucional.',
  N'1. Escribe a soporte@uta.edu.do indicando tu matrícula. 2. Recibirás una contraseña temporal. 3. Cámbiala al entrar.',
  NULL, N'Soporte Tecnológico', N'contrasena clave password usuario acceso portal olvide entrar login correo institucional');
GO
PRINT 'UTA_Comunicacion creada correctamente.';
