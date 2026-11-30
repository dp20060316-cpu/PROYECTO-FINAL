import { api, fecha } from '../../api.js';
import * as v from '../../validaciones.js';

// Configuración de cada pantalla CRUD del administrador.
// "opciones" carga listas desde otros microservicios para los campos de selección.

const carreras = () => api('/academico/carreras').then((l) => l.map((c) => ({ valor: c.id, texto: c.nombre })));
const recintos = () => api('/campus/recintos').then((l) => l.map((r) => ({ valor: r.id, texto: r.nombre })));
const periodos = () => api('/academico/periodos').then((l) => l.map((p) => ({ valor: p.id, texto: p.nombre })));
const asignaturas = () => api('/academico/asignaturas').then((l) => l.map((a) => ({ valor: a.id, texto: `${a.codigo} · ${a.nombre}` })));
const aulas = () => api('/campus/aulas').then((l) => l.map((a) => ({ valor: a.id, texto: `${a.codigo} (${a.recinto})` })));

const textoDe = (ops, valor) => ops?.find((o) => o.valor === valor)?.texto ?? (valor ?? '—');
const siNo = (v) => (v ? 'Sí' : 'No');
const etiqueta = (texto, clase) => <span className={`etiqueta ${clase}`}>{texto}</span>;

export const CRUDS = {
  estudiantes: {
    titulo: 'Estudiantes',
    descripcion: 'Al crear un estudiante se genera su usuario: entra con su matrícula y la contraseña inicial es la misma matrícula.',
    endpoint: '/academico/estudiantes',
    valoresIniciales: { estado: 'ACTIVO' },
    columnas: [
      { campo: 'matricula', titulo: 'Matrícula' },
      { campo: 'nombreCompleto', titulo: 'Nombre' },
      { campo: 'carrera', titulo: 'Carrera' },
      { campo: 'recintoId', titulo: 'Recinto', render: (f, o) => textoDe(o.recintoId, f.recintoId) },
      { campo: 'correo', titulo: 'Correo' },
      { campo: 'estado', titulo: 'Estado', render: (f) => etiqueta(f.estado, f.estado === 'ACTIVO' ? 'verde' : 'gris') },
    ],
    campos: [
      { campo: 'matricula', etiqueta: 'Matrícula', ayuda: 'Vacío = se genera automáticamente', valida: v.matricula, largo: 8, modo: 'numeric' },
      { campo: 'estado', etiqueta: 'Estado', tipo: 'select', texto: true, lista: ['ACTIVO', 'INACTIVO', 'GRADUADO'].map((v) => ({ valor: v, texto: v })) },
      { campo: 'nombres', etiqueta: 'Nombres', requerido: true, valida: v.todas(v.minimo(2), v.soloLetras), largo: 80 },
      { campo: 'apellidos', etiqueta: 'Apellidos', requerido: true, valida: v.todas(v.minimo(2), v.soloLetras), largo: 80 },
      { campo: 'correo', etiqueta: 'Correo', tipo: 'email', ayuda: 'Vacío = matricula@est.uta.edu.do', valida: v.correo, largo: 120 },
      { campo: 'telefono', etiqueta: 'Teléfono', ayuda: 'Ej.: 809-555-0101', valida: v.telefono, largo: 20, modo: 'tel' },
      { campo: 'carreraId', etiqueta: 'Carrera', tipo: 'select', requerido: true, opciones: carreras },
      { campo: 'recintoId', etiqueta: 'Recinto', tipo: 'select', requerido: true, opciones: recintos },
      { campo: 'fechaIngreso', etiqueta: 'Fecha de ingreso', tipo: 'date', valida: v.fechaNoFutura },
    ],
  },

  carreras: {
    titulo: 'Carreras',
    endpoint: '/academico/carreras',
    valoresIniciales: { duracionAnios: 4 },
    columnas: [
      { campo: 'codigo', titulo: 'Código' },
      { campo: 'nombre', titulo: 'Nombre' },
      { campo: 'facultad', titulo: 'Facultad' },
      { campo: 'duracionAnios', titulo: 'Duración', render: (f) => `${f.duracionAnios} años` },
      { campo: 'totalEstudiantes', titulo: 'Estudiantes' },
    ],
    campos: [
      { campo: 'codigo', etiqueta: 'Código', requerido: true, ayuda: 'Ej.: ISW', valida: v.codigoSimple, largo: 10 },
      { campo: 'duracionAnios', etiqueta: 'Duración (años)', tipo: 'number', min: 1, max: 8 },
      { campo: 'nombre', etiqueta: 'Nombre', requerido: true, ancho: true, valida: v.soloLetras, largo: 120 },
      { campo: 'facultad', etiqueta: 'Facultad', requerido: true, ancho: true, valida: v.soloLetras, largo: 120 },
    ],
  },

  asignaturas: {
    titulo: 'Asignaturas',
    endpoint: '/academico/asignaturas',
    valoresIniciales: { creditos: 3, cuatrimestre: 1 },
    columnas: [
      { campo: 'codigo', titulo: 'Código' },
      { campo: 'nombre', titulo: 'Nombre' },
      { campo: 'creditos', titulo: 'Créditos' },
      { campo: 'carrera', titulo: 'Carrera' },
      { campo: 'cuatrimestre', titulo: 'Cuatrimestre' },
    ],
    campos: [
      { campo: 'codigo', etiqueta: 'Código', requerido: true, ayuda: 'Ej.: ISW-101', valida: v.codigoAsignatura, largo: 10 },
      { campo: 'creditos', etiqueta: 'Créditos', tipo: 'number', min: 1, max: 6, requerido: true },
      { campo: 'nombre', etiqueta: 'Nombre', requerido: true, ancho: true, valida: v.conLetras, largo: 120 },
      { campo: 'carreraId', etiqueta: 'Carrera', tipo: 'select', requerido: true, opciones: carreras },
      { campo: 'cuatrimestre', etiqueta: 'Cuatrimestre del plan', tipo: 'number', min: 1, max: 15 },
    ],
  },

  periodos: {
    titulo: 'Periodos',
    descripcion: 'Solo puede haber un periodo activo. La inscripción en línea funciona si el periodo está activo y con inscripción abierta.',
    endpoint: '/academico/periodos',
    columnas: [
      { campo: 'nombre', titulo: 'Periodo' },
      { campo: 'fechaInicio', titulo: 'Inicio', render: (f) => fecha(f.fechaInicio) },
      { campo: 'fechaFin', titulo: 'Fin', render: (f) => fecha(f.fechaFin) },
      { campo: 'activo', titulo: 'Activo', render: (f) => (f.activo ? etiqueta('Activo', 'verde') : siNo(false)) },
      { campo: 'inscripcionAbierta', titulo: 'Inscripción', render: (f) => (f.inscripcionAbierta ? etiqueta('Abierta', 'azul') : 'Cerrada') },
    ],
    campos: [
      { campo: 'nombre', etiqueta: 'Nombre (ej. 2027-1)', requerido: true, ancho: true, valida: v.nombrePeriodo, largo: 6 },
      { campo: 'fechaInicio', etiqueta: 'Fecha de inicio', tipo: 'date', requerido: true },
      { campo: 'fechaFin', etiqueta: 'Fecha de fin', tipo: 'date', requerido: true, valida: v.posteriorA('fechaInicio', 'fecha de inicio') },
      { campo: 'activo', etiqueta: 'Periodo activo', tipo: 'checkbox' },
      { campo: 'inscripcionAbierta', etiqueta: 'Inscripción abierta', tipo: 'checkbox' },
    ],
  },

  secciones: {
    titulo: 'Secciones',
    endpoint: '/academico/secciones',
    valoresIniciales: { numero: '01', cupo: 30 },
    columnas: [
      { campo: 'periodo', titulo: 'Periodo' },
      { campo: 'asignatura', titulo: 'Asignatura', render: (f) => `${f.codigoAsignatura} · ${f.asignatura}` },
      { campo: 'numero', titulo: 'Sec.' },
      { campo: 'profesor', titulo: 'Profesor' },
      { campo: 'horario', titulo: 'Horario' },
      { campo: 'aulaId', titulo: 'Aula', render: (f, o) => textoDe(o.aulaId, f.aulaId) },
      { campo: 'inscritos', titulo: 'Inscritos', render: (f) => `${f.inscritos}/${f.cupo}` },
    ],
    campos: [
      { campo: 'asignaturaId', etiqueta: 'Asignatura', tipo: 'select', requerido: true, opciones: asignaturas, ancho: true },
      { campo: 'periodoId', etiqueta: 'Periodo', tipo: 'select', requerido: true, opciones: periodos },
      { campo: 'numero', etiqueta: 'Número de sección', requerido: true, valida: v.soloNumeros, largo: 5, modo: 'numeric' },
      { campo: 'profesor', etiqueta: 'Profesor', requerido: true, ancho: true, ayuda: 'Ej.: Dra. Carmen Reyes', valida: v.todas(v.minimo(3), v.soloLetras), largo: 120 },
      { campo: 'horario', etiqueta: 'Horario', requerido: true, ayuda: 'Ej.: Lun/Mié 8:00-10:00', valida: v.horario, largo: 60 },
      { campo: 'cupo', etiqueta: 'Cupo', tipo: 'number', min: 1, max: 500, requerido: true },
      { campo: 'aulaId', etiqueta: 'Aula', tipo: 'select', requerido: true, opciones: aulas, ancho: true },
    ],
  },

  recintos: {
    titulo: 'Recintos',
    endpoint: '/campus/recintos',
    columnas: [
      { campo: 'codigo', titulo: 'Código' },
      { campo: 'nombre', titulo: 'Nombre' },
      { campo: 'ciudad', titulo: 'Ciudad' },
      { campo: 'direccion', titulo: 'Dirección' },
      { campo: 'coordenadas', titulo: 'Coordenadas', render: (f) => `${Number(f.latitud).toFixed(4)}, ${Number(f.longitud).toFixed(4)}` },
      { campo: 'totalAulas', titulo: 'Aulas' },
    ],
    campos: [
      { campo: 'codigo', etiqueta: 'Código', requerido: true, ayuda: 'Ej.: SD', valida: v.codigoSimple, largo: 10 },
      { campo: 'ciudad', etiqueta: 'Ciudad', requerido: true, valida: v.soloLetras, largo: 80 },
      { campo: 'nombre', etiqueta: 'Nombre', requerido: true, ancho: true, valida: v.conLetras, largo: 120 },
      { campo: 'direccion', etiqueta: 'Dirección', requerido: true, ancho: true, valida: v.conLetras, largo: 200 },
      { campo: 'telefono', etiqueta: 'Teléfono', ayuda: 'Ej.: 809-555-1000', valida: v.telefono, largo: 20, modo: 'tel' },
      { campo: 'horario', etiqueta: 'Horario de atención' },
      { campo: 'esSede', etiqueta: 'Es la sede central', tipo: 'checkbox' },
      { campo: 'ubicacion', etiqueta: 'Ubicación del recinto', tipo: 'coordenadas' },
    ],
  },

  aulas: {
    titulo: 'Aulas',
    descripcion: 'Si no indica coordenadas, el aula toma la ubicación de su recinto.',
    endpoint: '/campus/aulas',
    valoresIniciales: { tipo: 'TEORICA', piso: 1, capacidad: 30 },
    columnas: [
      { campo: 'codigo', titulo: 'Código' },
      { campo: 'recinto', titulo: 'Recinto' },
      { campo: 'edificio', titulo: 'Edificio' },
      { campo: 'piso', titulo: 'Piso' },
      { campo: 'tipo', titulo: 'Tipo', render: (f) => etiqueta(f.tipo, f.tipo === 'LABORATORIO' ? 'verde' : f.tipo === 'AUDITORIO' ? 'morado' : 'azul') },
      { campo: 'capacidad', titulo: 'Capacidad' },
    ],
    campos: [
      { campo: 'recintoId', etiqueta: 'Recinto', tipo: 'select', requerido: true, opciones: recintos, ancho: true },
      { campo: 'codigo', etiqueta: 'Código', requerido: true, ayuda: 'Ej.: SD-A103', valida: v.codigoAula, largo: 15 },
      { campo: 'edificio', etiqueta: 'Edificio', requerido: true, valida: v.conLetras, largo: 60 },
      { campo: 'piso', etiqueta: 'Piso', tipo: 'number', min: 0, max: 50 },
      { campo: 'capacidad', etiqueta: 'Capacidad', tipo: 'number', min: 1, max: 1000, requerido: true },
      { campo: 'tipo', etiqueta: 'Tipo', tipo: 'select', texto: true, lista: ['TEORICA', 'LABORATORIO', 'AUDITORIO'].map((v) => ({ valor: v, texto: v })) },
      { campo: 'equipamiento', etiqueta: 'Equipamiento' },
      { campo: 'ubicacion', etiqueta: 'Ubicación del aula', tipo: 'coordenadas' },
    ],
  },

  anuncios: {
    titulo: 'Anuncios',
    endpoint: '/anuncios',
    valoresIniciales: { categoria: 'ACADEMICO' },
    columnas: [
      { campo: 'titulo', titulo: 'Título' },
      { campo: 'categoria', titulo: 'Categoría', render: (f) => etiqueta(f.categoria, { URGENTE: 'rojo', EVENTO: 'morado', ADMINISTRATIVO: 'azul' }[f.categoria] ?? 'verde') },
      { campo: 'recintoId', titulo: 'Recinto', render: (f, o) => (f.recintoId ? textoDe(o.recintoId, f.recintoId) : 'Todos') },
      { campo: 'fechaPublicacion', titulo: 'Publicado', render: (f) => fecha(f.fechaPublicacion) },
      { campo: 'fechaExpiracion', titulo: 'Expira', render: (f) => fecha(f.fechaExpiracion) },
      { campo: 'vigente', titulo: 'Estado', render: (f) => (f.vigente ? etiqueta('Vigente', 'verde') : etiqueta('Expirado', 'gris')) },
    ],
    campos: [
      { campo: 'titulo', etiqueta: 'Título', requerido: true, ancho: true, valida: v.todas(v.minimo(3), v.conLetras), largo: 150 },
      { campo: 'contenido', etiqueta: 'Contenido', tipo: 'textarea', requerido: true, ancho: true, valida: v.minimo(10) },
      { campo: 'categoria', etiqueta: 'Categoría', tipo: 'select', texto: true, lista: ['ACADEMICO', 'ADMINISTRATIVO', 'EVENTO', 'URGENTE'].map((v) => ({ valor: v, texto: v })) },
      { campo: 'recintoId', etiqueta: 'Recinto', tipo: 'select', opciones: recintos, vacio: 'Todos los recintos' },
      { campo: 'fechaPublicacion', etiqueta: 'Fecha de publicación', tipo: 'date' },
      { campo: 'fechaExpiracion', etiqueta: 'Fecha de expiración', tipo: 'date', valida: v.posteriorA('fechaPublicacion', 'fecha de publicación', true) },
      { campo: 'destacado', etiqueta: 'Destacado', tipo: 'checkbox' },
    ],
  },

  procesos: {
    titulo: 'Procesos institucionales',
    descripcion: 'Base de conocimiento del asistente de IA. Lo que registre aquí, el asistente lo podrá responder. Las palabras clave mejoran la búsqueda.',
    endpoint: '/procesos',
    columnas: [
      { campo: 'titulo', titulo: 'Título' },
      { campo: 'categoria', titulo: 'Categoría' },
      { campo: 'departamento', titulo: 'Departamento' },
    ],
    campos: [
      { campo: 'titulo', etiqueta: 'Título', requerido: true, ancho: true, valida: v.todas(v.minimo(3), v.conLetras), largo: 150 },
      { campo: 'categoria', etiqueta: 'Categoría', requerido: true, valida: v.soloLetras, largo: 60 },
      { campo: 'departamento', etiqueta: 'Departamento responsable' },
      { campo: 'descripcion', etiqueta: 'Descripción', tipo: 'textarea', requerido: true, ancho: true, valida: v.minimo(10) },
      { campo: 'pasos', etiqueta: 'Pasos (1. ... 2. ...)', tipo: 'textarea', ancho: true },
      { campo: 'requisitos', etiqueta: 'Requisitos', tipo: 'textarea', filas: 2, ancho: true },
      { campo: 'palabrasClave', etiqueta: 'Palabras clave (separadas por espacio)', ancho: true },
    ],
  },
};
