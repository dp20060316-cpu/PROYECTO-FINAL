import { useEffect, useState } from 'react';
import { api, numero } from '../api.js';

export default function Notas() {
  const [notas, setNotas] = useState(null);
  const [indice, setIndice] = useState(null);
  const [error, setError] = useState('');

  useEffect(() => {
    Promise.all([api('/academico/me/notas'), api('/academico/me/indice')])
      .then(([n, i]) => { setNotas(n); setIndice(i); })
      .catch((e) => setError(e.message));
  }, []);

  if (error) return <div className="alerta error">{error}</div>;
  if (!notas) return <div className="cargando">Cargando calificaciones...</div>;

  // Agrupar por periodo (ya vienen ordenadas del más reciente al más antiguo)
  const periodos = [...new Set(notas.map((n) => n.periodo))];

  return (
    <>
      <div className="encabezado">
        <div>
          <h1>Mis notas</h1>
          <p className="sub">Escala: A (90-100) = 4 · B (80-89) = 3 · C (70-79) = 2 · D (60-69) = 1 · F (0-59) = 0</p>
        </div>
      </div>

      <div className="kpis">
        <div className="kpi destacado">
          <span>Índice general</span>
          <strong>{numero(indice.indiceGeneral)}</strong>
          <small>{indice.condicion}</small>
        </div>
        <div className="kpi"><span>Créditos aprobados</span><strong>{indice.creditosAprobados}</strong><small>de {indice.creditosCursados}</small></div>
        <div className="kpi"><span>Aprobadas</span><strong>{indice.asignaturasAprobadas}</strong><small>asignaturas</small></div>
        <div className="kpi"><span>Reprobadas</span><strong>{indice.asignaturasReprobadas}</strong><small>asignaturas</small></div>
      </div>

      {periodos.length === 0 && <div className="tarjeta vacio">Aún no tienes asignaturas registradas.</div>}

      {periodos.map((p) => {
        const filas = notas.filter((n) => n.periodo === p);
        const calificadas = filas.filter((n) => n.nota != null);
        const creditos = calificadas.reduce((s, n) => s + n.creditos, 0);
        const indicePeriodo = creditos ? calificadas.reduce((s, n) => s + n.puntos * n.creditos, 0) / creditos : null;
        return (
          <section className="tarjeta" key={p}>
            <div className="tarjeta-titulo">
              <h2>Periodo {p} {filas[0].periodoActivo && <span className="etiqueta azul">Actual</span>}</h2>
              {indicePeriodo != null && <span className="sub">Índice del periodo: <strong>{numero(indicePeriodo)}</strong></span>}
            </div>
            <div className="tabla-scroll">
              <table className="tabla">
                <thead>
                  <tr><th>Código</th><th>Asignatura</th><th>Créditos</th><th>Profesor</th><th>Nota</th><th>Literal</th><th>Estado</th></tr>
                </thead>
                <tbody>
                  {filas.map((n) => (
                    <tr key={n.id}>
                      <td>{n.codigoAsignatura}</td>
                      <td>{n.asignatura}</td>
                      <td>{n.creditos}</td>
                      <td>{n.profesor}</td>
                      <td><strong>{n.nota != null ? Number(n.nota) : '—'}</strong></td>
                      <td>{n.literal ? <span className={`literal l-${n.literal}`}>{n.literal}</span> : '—'}</td>
                      <td>
                        <span className={`etiqueta ${n.estado === 'Aprobada' ? 'verde' : n.estado === 'Reprobada' ? 'rojo' : 'gris'}`}>{n.estado}</span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </section>
        );
      })}
    </>
  );
}
