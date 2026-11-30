// Validaciones de los formularios del administrador.
// Cada función recibe el valor (ya sin espacios al inicio/fin) y devuelve un mensaje de error o null si es válido.
// Son las mismas reglas que aplican los stored procedures (sp_*_Validar), así el usuario ve el error antes de enviar.

const LETRAS = /^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ .'-]+$/;

export const soloLetras = (v) =>
  LETRAS.test(v) ? null : 'solo puede contener letras y espacios.';

export const conLetras = (v) =>
  /[A-Za-zÁÉÍÓÚÜÑáéíóúüñ]/.test(v) ? null : 'debe contener texto (no solo números o símbolos).';

export const telefono = (v) => {
  if (!/^[0-9 ()+-]+$/.test(v)) return 'solo puede contener números (ej. 809-555-0101).';
  const digitos = v.replace(/\D/g, '');
  const valido = digitos.length === 10 || (digitos.length === 11 && digitos.startsWith('1'));
  return valido ? null : 'debe tener 10 dígitos (ej. 809-555-0101).';
};

export const correo = (v) =>
  /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v) ? null : 'no tiene un formato válido (ej. nombre@dominio.com).';

export const matricula = (v) =>
  /^\d{8}$/.test(v) ? null : 'debe tener 8 dígitos (ej. 20260001).';

export const codigoSimple = (v) =>
  /^[A-Za-z0-9]{2,10}$/.test(v) ? null : 'debe tener de 2 a 10 letras o números, sin espacios.';

export const codigoAsignatura = (v) =>
  /^[A-Za-z]{2,}-\d{3}$/.test(v) ? null : 'debe tener letras, un guion y 3 números (ej. ISW-101).';

export const codigoAula = (v) =>
  /^[A-Za-z0-9-]{2,15}$/.test(v) ? null : 'solo puede contener letras, números y guiones (ej. SD-A103).';

export const nombrePeriodo = (v) =>
  /^[12]\d{3}-[1-3]$/.test(v) ? null : 'debe tener el formato AÑO-NÚMERO (ej. 2027-1).';

export const soloNumeros = (v) =>
  /^\d+$/.test(v) ? null : 'solo puede contener números (ej. 01).';

export const horario = (v) =>
  /\d/.test(v) ? null : 'debe indicar días y horas (ej. Lun/Mié 8:00-10:00).';

export const minimo = (n) => (v) =>
  v.length >= n ? null : `debe tener al menos ${n} caracteres.`;

export const fechaNoFutura = (v) =>
  v <= new Date().toISOString().slice(0, 10) ? null : 'no puede ser una fecha futura.';

/** La fecha del campo debe ser posterior (o igual, si se permite) a la de otro campo del formulario. */
export const posteriorA = (otroCampo, nombreOtro, permitirIgual = false) => (v, datos) => {
  const otra = datos[otroCampo];
  if (!otra) return null;
  return v > otra || (permitirIgual && v === otra) ? null : `debe ser posterior a la ${nombreOtro}.`;
};

/** Combina varias reglas: devuelve el primer error encontrado. */
export const todas = (...reglas) => (v, datos) => {
  for (const r of reglas) {
    const e = r(v, datos);
    if (e) return e;
  }
  return null;
};

/** Revisa todos los campos del formulario. Devuelve { campo, mensaje } del primer error, o null. */
export function validarFormulario(campos, datos) {
  for (const c of campos) {
    const valor = datos[c.campo];
    const texto = valor === null || valor === undefined ? '' : String(valor).trim();
    if (c.requerido && texto === '' && c.tipo !== 'checkbox') {
      return { campo: c.campo, mensaje: `${c.etiqueta}: es obligatorio.` };
    }
    if (texto !== '' && c.tipo === 'number') {
      const n = Number(valor);
      if (Number.isNaN(n)) return { campo: c.campo, mensaje: `${c.etiqueta}: debe ser un número.` };
      if (c.min !== undefined && n < c.min) return { campo: c.campo, mensaje: `${c.etiqueta}: el mínimo es ${c.min}.` };
      if (c.max !== undefined && n > c.max) return { campo: c.campo, mensaje: `${c.etiqueta}: el máximo es ${c.max}.` };
    }
    if (texto !== '' && c.valida) {
      const error = c.valida(texto, datos);
      if (error) return { campo: c.campo, mensaje: `${c.etiqueta}: ${error}` };
    }
  }
  return null;
}
