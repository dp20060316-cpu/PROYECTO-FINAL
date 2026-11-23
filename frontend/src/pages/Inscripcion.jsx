import { useEffect, useState } from 'react';
import { api } from '../api.js';

export default function Inscripcion() {
  const [oferta, setOferta] = useState(null);
  const [aulas, setAulas] = useState([]);
  const [error, setError] = useState('');
  const [aviso, setAviso] = useState('');
  const [ocupado, setOcupado] = useState(null);

  async function cargar() {
    try {
      setOferta(await api('/academico/me/oferta'));
    } catch (e) {
      setError(e.message);
    }
  }

  useEffect(() => {
    cargar();
    api('/campus/aulas').then(setAulas).catch(() => {});
  }, []);

  async function accion(seccion, inscribir) {
    if (!inscribir && !window.confirm(`¿Retirar ${seccion.asignatura}?`)) return;
    setOcupado(seccion.id);
    setError('');
    try {
      if (inscribir) await api('/academico/me/inscripciones', { method: 'POST', body: { seccionId: seccion.id } });
      else await api(`/academico/me/inscripciones/${seccion.id}`, { method: 'DELETE' });
      setAviso(inscribir ? `✅ Inscrito en ${seccion.asignatura} (sec. ${seccion.numero}).` : `Retiraste ${seccion.asignatura}.`);
      setTimeout(() => setAviso(''), 4000);
      await cargar();
    } catch (e) {
      setError(e.message);
    } finally {
      setOcupado(null);
    }
  }

  if (!oferta && !error) return <div className="cargando">Cargando oferta académica...</div>;

  const aula = (id) => aulas.find((a) => a.id === id);
  const inscritas = (oferta ?? []).filter((o) => o.inscrito);
  const creditos = inscritas.reduce((s, o) => s + o.creditos, 0);
  const abierta = oferta?.[0]?.inscripcionAbierta;

  return (
    <>
      <div className="encabezado">
        <div>
          <h1>Inscripción {oferta?.[0] && `· Periodo ${oferta[0].periodo}`}</h1>
          <p className="sub">
            {oferta?.length
              ? abierta ? 'La inscripción está abierta. Máximo 24 créditos por periodo.' : 'La inscripción de este periodo está cerrada.'
              : 'No hay oferta disponible para tu carrera en el periodo activo.'}
          </p>
        </div>
        <div className="kpi mini"><span>Créditos inscritos</span><strong>{creditos} / 24</strong></div>
      </div>

      {error && <div className="alerta error">{error}<button onClick={() => setError('')}>×</button></div>}
      {aviso && <div className="alerta exito">{aviso}</div>}

      <section className="tarjeta">
        <h2>Mis asignaturas inscritas</h2>
        {inscritas.length === 0 ? (
          <p className="vacio">Todavía no tienes asignaturas inscritas en este periodo.</p>
        ) : (
          <div className="tabla-scroll">
            <table className="tabla">
              <thead><tr><th>Asignatura</th><th>Sec.</th><th>Horario</th><th>Profesor</th><th>Aula</th><th>Créditos</th><th></th></tr></thead>
              <tbody>
                {inscritas.map((o) => (
                  <tr key={o.id}>
                    <td><strong>{o.asignatura}</strong><br /><small>{o.codigoAsignatura}</small></td>
                    <td>{o.numero}</td>
                    <td>{o.horario}</td>
                    <td>{o.profesor}</td>
                    <td>{aula(o.aulaId) ? `${aula(o.aulaId).codigo} · ${aula(o.aulaId).recinto}` : '—'}</td>
                    <td>{o.creditos}</td>
                    <td className="acciones">
                      {abierta && (
                        <button className="btn-mini peligro" disabled={ocupado === o.id} onClick={() => accion(o, false)}>Retirar</button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>

      <section className="tarjeta">
        <h2>Oferta disponible para tu carrera</h2>
        <div className="tabla-scroll">
          <table className="tabla">
            <thead><tr><th>Asignatura</th><th>Sec.</th><th>Horario</th><th>Profesor</th><th>Aula</th><th>Créditos</th><th>Cupos</th><th></th></tr></thead>
            <tbody>
              {(oferta ?? []).filter((o) => !o.inscrito).map((o) => (
                <tr key={o.id} className={o.aprobada ? 'atenuada' : ''}>
                  <td><strong>{o.asignatura}</strong><br /><small>{o.codigoAsignatura} · Cuatrimestre {o.cuatrimestre}</small></td>
                  <td>{o.numero}</td>
                  <td>{o.horario}</td>
                  <td>{o.profesor}</td>
                  <td>{aula(o.aulaId) ? `${aula(o.aulaId).codigo} · ${aula(o.aulaId).ciudad}` : '—'}</td>
                  <td>{o.creditos}</td>
                  <td>
                    <span className={`etiqueta ${o.disponibles > 5 ? 'verde' : o.disponibles > 0 ? 'amarillo' : 'rojo'}`}>
                      {o.disponibles > 0 ? `${o.disponibles} libres` : 'Lleno'}
                    </span>
                  </td>
                  <td className="acciones">
                    {o.aprobada ? <span className="etiqueta gris">Ya aprobada</span> : (
                      <button className="btn-mini" disabled={!abierta || o.disponibles <= 0 || ocupado === o.id} onClick={() => accion(o, true)}>
                        {ocupado === o.id ? '...' : 'Inscribir'}
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
    </>
  );
}
