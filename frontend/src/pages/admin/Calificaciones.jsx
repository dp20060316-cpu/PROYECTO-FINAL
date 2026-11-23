import { useEffect, useState } from 'react';
import { api } from '../../api.js';

/** Registro de notas: elegir periodo → sección → escribir la nota de cada estudiante. */
export default function Calificaciones() {
  const [periodos, setPeriodos] = useState([]);
  const [periodoId, setPeriodoId] = useState('');
  const [secciones, setSecciones] = useState([]);
  const [seccion, setSeccion] = useState(null);
  const [estudiantes, setEstudiantes] = useState([]);
  const [notas, setNotas] = useState({});
  const [error, setError] = useState('');
  const [aviso, setAviso] = useState('');

  useEffect(() => {
    api('/academico/periodos').then((p) => {
      setPeriodos(p);
      const activo = p.find((x) => x.activo) ?? p[0];
      if (activo) setPeriodoId(activo.id);
    }).catch((e) => setError(e.message));
    api('/academico/secciones').then(setSecciones).catch((e) => setError(e.message));
  }, []);

  async function abrir(s) {
    setSeccion(s);
    try {
      const lista = await api(`/academico/secciones/${s.id}/estudiantes`);
      setEstudiantes(lista);
      setNotas(Object.fromEntries(lista.map((e) => [e.id, e.nota ?? ''])));
    } catch (e) {
      setError(e.message);
    }
  }

  async function guardar() {
    setError('');
    const cambios = estudiantes.filter((e) => String(e.nota ?? '') !== String(notas[e.id] ?? ''));
    try {
      for (const e of cambios) {
        const valor = notas[e.id] === '' ? null : Number(notas[e.id]);
        await api(`/academico/inscripciones/${e.id}/nota`, { method: 'PUT', body: { nota: valor } });
      }
      setAviso(cambios.length ? `Se guardaron ${cambios.length} calificación(es).` : 'No había cambios.');
      setTimeout(() => setAviso(''), 3500);
      abrir(seccion);
    } catch (e) {
      setError(e.message);
    }
  }

  const visibles = secciones.filter((s) => String(s.periodoId) === String(periodoId));

  return (
    <>
      <div className="encabezado">
        <div><h1>Calificaciones</h1><p className="sub">Seleccione una sección para registrar las notas finales (0-100).</p></div>
        <select className="select-grande" value={periodoId} onChange={(e) => { setPeriodoId(e.target.value); setSeccion(null); }}>
          {periodos.map((p) => <option key={p.id} value={p.id}>Periodo {p.nombre}{p.activo ? ' (activo)' : ''}</option>)}
        </select>
      </div>
      {error && <div className="alerta error">{error}<button onClick={() => setError('')}>×</button></div>}
      {aviso && <div className="alerta exito">{aviso}</div>}

      <div className="dos-columnas">
        <section className="tarjeta">
          <h2>Secciones</h2>
          <ul className="lista-aulas">
            {visibles.map((s) => (
              <li key={s.id} className={seccion?.id === s.id ? 'activo' : ''} onClick={() => abrir(s)}>
                <strong>{s.codigoAsignatura} · {s.asignatura} (sec. {s.numero})</strong>
                <span>{s.profesor} · {s.inscritos} estudiante(s)</span>
              </li>
            ))}
            {visibles.length === 0 && <li className="vacio">No hay secciones en este periodo.</li>}
          </ul>
        </section>

        <section className="tarjeta">
          {!seccion ? <p className="vacio">← Elija una sección.</p> : (
            <>
              <div className="tarjeta-titulo">
                <h2>{seccion.asignatura} · sec. {seccion.numero}</h2>
                <button className="btn" onClick={guardar} disabled={!estudiantes.length}>Guardar notas</button>
              </div>
              <table className="tabla">
                <thead><tr><th>Matrícula</th><th>Estudiante</th><th>Nota</th><th>Literal</th></tr></thead>
                <tbody>
                  {estudiantes.map((e) => (
                    <tr key={e.id}>
                      <td>{e.matricula}</td>
                      <td>{e.estudiante}</td>
                      <td>
                        <input className="input-nota" type="number" min="0" max="100" step="0.01" value={notas[e.id]}
                               onChange={(ev) => setNotas((n) => ({ ...n, [e.id]: ev.target.value }))} />
                      </td>
                      <td>{e.literal ? <span className={`literal l-${e.literal}`}>{e.literal}</span> : '—'}</td>
                    </tr>
                  ))}
                  {estudiantes.length === 0 && <tr><td colSpan={4} className="vacio">No hay estudiantes inscritos.</td></tr>}
                </tbody>
              </table>
            </>
          )}
        </section>
      </div>
    </>
  );
}
