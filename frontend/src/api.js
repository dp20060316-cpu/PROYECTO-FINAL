// Cliente HTTP: agrega el token JWT y convierte los errores del backend en mensajes legibles.

const CLAVE = 'uta_sesion';

export function leerSesion() {
  try {
    return JSON.parse(localStorage.getItem(CLAVE)) || null;
  } catch {
    return null;
  }
}

export function guardarSesion(sesion) {
  try {
    if (sesion) localStorage.setItem(CLAVE, JSON.stringify(sesion));
    else localStorage.removeItem(CLAVE);
  } catch {
    /* almacenamiento no disponible: la sesión dura mientras la página esté abierta */
  }
}

let alExpirar = () => {};
export function onSesionExpirada(fn) {
  alExpirar = fn;
}

export async function api(ruta, { method = 'GET', body } = {}) {
  const sesion = leerSesion();
  const headers = { 'Content-Type': 'application/json' };
  if (sesion?.token) headers.Authorization = `Bearer ${sesion.token}`;

  let res;
  try {
    res = await fetch('/api' + ruta, { method, headers, body: body ? JSON.stringify(body) : undefined });
  } catch {
    throw new Error('No se pudo conectar con el servidor. Verifique que el backend esté iniciado.');
  }

  if (res.status === 401 && !ruta.startsWith('/auth')) {
    alExpirar();
  }
  if (res.status === 204) return null;

  const texto = await res.text();
  let datos = null;
  try {
    datos = texto ? JSON.parse(texto) : null;
  } catch {
    datos = null;
  }

  if (!res.ok) {
    if (datos?.error) throw new Error(datos.error);
    if ([500, 502, 503, 504].includes(res.status)) {
      throw new Error('El servicio no está disponible en este momento. Verifique que el backend esté iniciado.');
    }
    throw new Error(`Error ${res.status}`);
  }
  return datos;
}

/** Formatea una fecha "2026-11-23" como "23 nov. 2026". */
export function fecha(iso) {
  if (!iso) return '—';
  const [a, m, d] = iso.split('-').map(Number);
  return new Date(a, m - 1, d).toLocaleDateString('es-DO', { day: 'numeric', month: 'short', year: 'numeric' });
}

export function numero(n, decimales = 2) {
  if (n === null || n === undefined) return '—';
  return Number(n).toFixed(decimales);
}
