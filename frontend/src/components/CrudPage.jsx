import { useEffect, useMemo, useState } from 'react';
import { api } from '../api.js';
import MapaRecintos from './MapaRecintos.jsx';
import { validarFormulario } from '../validaciones.js';

/**
 * Página CRUD genérica (listar, buscar, crear, editar, eliminar).
 * Se configura con: titulo, descripcion, endpoint, columnas, campos y valoresIniciales.
 * Los campos tipo "select" cargan sus opciones desde otro endpoint.
 */
export default function CrudPage({ titulo, descripcion, endpoint, columnas, campos, valoresIniciales = {} }) {
  const [filas, setFilas] = useState([]);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [aviso, setAviso] = useState('');
  const [busqueda, setBusqueda] = useState('');
  const [opciones, setOpciones] = useState({});
  const [editando, setEditando] = useState(null); // null = cerrado, {} = nuevo, {id..} = editar

  async function cargar() {
    setCargando(true);
    try {
      setFilas(await api(endpoint));
      setError('');
    } catch (e) {
      setError(e.message);
    } finally {
      setCargando(false);
    }
  }

  useEffect(() => {
    cargar();
    campos
      .filter((c) => c.opciones)
      .forEach((c) =>
        c.opciones()
          .then((ops) => setOpciones((o) => ({ ...o, [c.campo]: ops })))
          .catch(() => setOpciones((o) => ({ ...o, [c.campo]: [] })))
      );
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [endpoint]);

  const filtradas = useMemo(() => {
    const q = busqueda.trim().toLowerCase();
    if (!q) return filas;
    return filas.filter((f) => Object.values(f).some((v) => String(v ?? '').toLowerCase().includes(q)));
  }, [filas, busqueda]);

  async function eliminar(fila) {
    if (!window.confirm(`¿Eliminar este registro? Esta acción no se puede deshacer.`)) return;
    try {
      await api(`${endpoint}/${fila.id}`, { method: 'DELETE' });
      mostrarAviso('Registro eliminado.');
      cargar();
    } catch (e) {
      setError(e.message);
    }
  }

  function mostrarAviso(t) {
    setAviso(t);
    setTimeout(() => setAviso(''), 3500);
  }

  return (
    <>
      <div className="encabezado">
        <div>
          <h1>{titulo}</h1>
          {descripcion && <p className="sub">{descripcion}</p>}
        </div>
        <button className="btn" onClick={() => setEditando({ ...valoresIniciales })}>+ Nuevo</button>
      </div>

      {error && <div className="alerta error">{error}<button onClick={() => setError('')}>×</button></div>}
      {aviso && <div className="alerta exito">{aviso}</div>}

      <div className="tarjeta">
        <div className="barra-tabla">
          <input className="buscador" placeholder="🔎 Buscar..." value={busqueda} onChange={(e) => setBusqueda(e.target.value)} />
          <span className="contador">{filtradas.length} registro(s)</span>
        </div>
        <div className="tabla-scroll">
          <table className="tabla">
            <thead>
              <tr>
                {columnas.map((c) => <th key={c.campo}>{c.titulo}</th>)}
                <th className="acciones">Acciones</th>
              </tr>
            </thead>
            <tbody>
              {cargando && <tr><td colSpan={columnas.length + 1} className="vacio">Cargando...</td></tr>}
              {!cargando && filtradas.length === 0 && (
                <tr><td colSpan={columnas.length + 1} className="vacio">No hay registros.</td></tr>
              )}
              {!cargando && filtradas.map((f) => (
                <tr key={f.id}>
                  {columnas.map((c) => (
                    <td key={c.campo}>{c.render ? c.render(f, opciones) : String(f[c.campo] ?? '—')}</td>
                  ))}
                  <td className="acciones">
                    <button className="btn-mini" onClick={() => setEditando({ ...f })}>Editar</button>
                    <button className="btn-mini peligro" onClick={() => eliminar(f)}>Eliminar</button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>

      {editando && (
        <Formulario
          titulo={editando.id ? `Editar ${titulo.toLowerCase()}` : `Nuevo registro`}
          campos={campos}
          opciones={opciones}
          inicial={editando}
          onCancelar={() => setEditando(null)}
          onGuardar={async (datos) => {
            if (editando.id) await api(`${endpoint}/${editando.id}`, { method: 'PUT', body: datos });
            else await api(endpoint, { method: 'POST', body: datos });
            setEditando(null);
            mostrarAviso(editando.id ? 'Cambios guardados.' : 'Registro creado.');
            cargar();
          }}
        />
      )}
    </>
  );
}

function Formulario({ titulo, campos, opciones, inicial, onCancelar, onGuardar }) {
  const [datos, setDatos] = useState(inicial);
  const [error, setError] = useState('');
  const [campoInvalido, setCampoInvalido] = useState(null);
  const [guardando, setGuardando] = useState(false);
  const cambiar = (campo, valor) => {
    setDatos((d) => ({ ...d, [campo]: valor }));
    if (campo === campoInvalido) setCampoInvalido(null);
  };

  async function enviar(e) {
    e.preventDefault();
    // 1) Validación en la web (mismas reglas que los stored procedures)
    const invalido = validarFormulario(campos, datos);
    if (invalido) {
      setError(invalido.mensaje);
      setCampoInvalido(invalido.campo);
      document.getElementById(invalido.campo)?.focus();
      return;
    }
    // 2) Se envía al backend; si el SP rechaza algún dato, su mensaje se muestra igual
    setGuardando(true);
    setError('');
    setCampoInvalido(null);
    try {
      await onGuardar(datos);
    } catch (err) {
      setError(err.message);
    } finally {
      setGuardando(false);
    }
  }

  return (
    <div className="modal-fondo" onMouseDown={(e) => e.target === e.currentTarget && onCancelar()}>
      <form className="modal" onSubmit={enviar} noValidate>
        <h2>{titulo}</h2>
        {error && <div className="alerta error">{error}</div>}
        <div className="form-grid">
          {campos.map((c) => (
            <Campo key={c.campo} c={c} valor={datos[c.campo]} datos={datos} opciones={opciones[c.campo]}
                   cambiar={cambiar} invalido={campoInvalido === c.campo} />
          ))}
        </div>
        <div className="modal-botones">
          <button type="button" className="btn secundario" onClick={onCancelar}>Cancelar</button>
          <button className="btn" disabled={guardando}>{guardando ? 'Guardando...' : 'Guardar'}</button>
        </div>
      </form>
    </div>
  );
}

function Campo({ c, valor, datos, opciones, cambiar, invalido }) {
  const comun = { id: c.campo, required: c.requerido, maxLength: c.largo, inputMode: c.modo, 'aria-invalid': invalido || undefined };
  let control;
  switch (c.tipo) {
    case 'textarea':
      control = <textarea {...comun} rows={c.filas ?? 4} value={valor ?? ''} onChange={(e) => cambiar(c.campo, e.target.value)} />;
      break;
    case 'select':
      control = (
        <select {...comun} value={valor ?? ''} onChange={(e) => cambiar(c.campo, e.target.value === '' ? null : (c.texto ? e.target.value : Number(e.target.value)))}>
          <option value="">{c.vacio ?? '— Seleccione —'}</option>
          {(opciones ?? c.lista ?? []).map((o) => <option key={o.valor} value={o.valor}>{o.texto}</option>)}
        </select>
      );
      break;
    case 'checkbox':
      return (
        <label className="check">
          <input type="checkbox" checked={!!valor} onChange={(e) => cambiar(c.campo, e.target.checked)} /> {c.etiqueta}
        </label>
      );
    case 'coordenadas':
      return <SelectorCoordenadas datos={datos} cambiar={cambiar} etiqueta={c.etiqueta} />;
    default:
      control = (
        <input {...comun} type={c.tipo ?? 'text'} step={c.paso} min={c.min} max={c.max} placeholder={c.ayuda}
               value={valor ?? ''} onChange={(e) => cambiar(c.campo, c.tipo === 'number' && e.target.value !== '' ? Number(e.target.value) : e.target.value)} />
      );
  }
  return (
    <label className={`${c.ancho ? 'completo' : ''} ${invalido ? 'invalido' : ''}`.trim()} htmlFor={c.campo}>
      <span>{c.etiqueta}{c.requerido && ' *'}</span>
      {control}
    </label>
  );
}

/** Selección de latitud/longitud: clic en el mapa o búsqueda de dirección (Nominatim / OpenStreetMap, gratis). */
function SelectorCoordenadas({ datos, cambiar, etiqueta }) {
  const [direccion, setDireccion] = useState('');
  const [estado, setEstado] = useState('');
  const punto = datos.latitud != null && datos.longitud != null && datos.latitud !== '' ? [Number(datos.latitud), Number(datos.longitud)] : null;
  const [destino, setDestino] = useState(punto ? { centro: punto, zoom: 16 } : null);

  function fijar(lat, lng) {
    cambiar('latitud', Number(lat.toFixed(6)));
    cambiar('longitud', Number(lng.toFixed(6)));
  }

  async function buscar() {
    if (!direccion.trim()) return;
    setEstado('Buscando...');
    try {
      const url = `https://nominatim.openstreetmap.org/search?format=json&limit=1&countrycodes=do&q=${encodeURIComponent(direccion)}`;
      const r = await fetch(url, { headers: { 'Accept-Language': 'es' } }).then((x) => x.json());
      if (!r.length) { setEstado('No se encontró la dirección.'); return; }
      const lat = Number(r[0].lat), lng = Number(r[0].lon);
      fijar(lat, lng);
      setDestino({ centro: [lat, lng], zoom: 16 });
      setEstado('📍 ' + r[0].display_name);
    } catch {
      setEstado('No se pudo consultar el servicio de mapas.');
    }
  }

  return (
    <div className="completo coordenadas">
      <span>{etiqueta ?? 'Ubicación'} — haga clic en el mapa o busque una dirección</span>
      <div className="fila-busqueda">
        <input placeholder="Ej.: Av. 27 de Febrero, Santo Domingo" value={direccion}
               onChange={(e) => setDireccion(e.target.value)}
               onKeyDown={(e) => { if (e.key === 'Enter') { e.preventDefault(); buscar(); } }} />
        <button type="button" className="btn secundario" onClick={buscar}>Buscar</button>
      </div>
      {estado && <small className="sub">{estado}</small>}
      <MapaRecintos alto={240} destino={destino} onClic={(ll) => fijar(ll.lat, ll.lng)} punto={punto} />
      <div className="fila-coord">
        <label>Latitud<input type="number" step="0.000001" value={datos.latitud ?? ''} onChange={(e) => cambiar('latitud', e.target.value === '' ? null : Number(e.target.value))} /></label>
        <label>Longitud<input type="number" step="0.000001" value={datos.longitud ?? ''} onChange={(e) => cambiar('longitud', e.target.value === '' ? null : Number(e.target.value))} /></label>
      </div>
    </div>
  );
}
