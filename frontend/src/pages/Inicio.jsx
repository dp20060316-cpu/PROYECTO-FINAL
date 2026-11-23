import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { api, numero } from '../api.js';
import { useAuth } from '../auth.jsx';
import { TarjetaAnuncio } from './Anuncios.jsx';

export default function Inicio() {
  const { sesion } = useAuth();
  const [datos, setDatos] = useState(null);
  const [error, setError] = useState('');

  useEffect(() => {
    Promise.all([
      api('/academico/me'),
      api('/academico/me/indice'),
      api('/academico/me/notas'),
      api('/anuncios/vigentes').catch(() => []),
      api('/campus/aulas').catch(() => []),
    ])
      .then(([perfil, indice, notas, anuncios, aulas]) => setDatos({ perfil, indice, notas, anuncios, aulas }))
      .catch((e) => setError(e.message));
  }, []);

  if (error) return <div className="alerta error">{error}</div>;
  if (!datos) return <div className="cargando">Cargando tu información...</div>;

  const { perfil, indice, notas, anuncios, aulas } = datos;
  const actuales = notas.filter((n) => n.periodoActivo);
  const aula = (id) => aulas.find((a) => a.id === id);
  const hora = new Date().getHours();
  const saludo = hora < 12 ? 'Buenos días' : hora < 19 ? 'Buenas tardes' : 'Buenas noches';

  return (
    <>
      <div className="bienvenida">
        <div>
          <h1>{saludo}, {sesion.nombre.split(' ')[0]} 👋</h1>
          <p>{perfil.carrera} · Matrícula <strong>{perfil.matricula}</strong></p>
        </div>
        <Link to="/asistente" className="btn claro">🤖 Preguntar a Atlas</Link>
      </div>

      <div className="kpis">
        <div className="kpi">
          <span>Índice general</span>
          <strong>{numero(indice.indiceGeneral)}</strong>
          <small>{indice.condicion}</small>
        </div>
        <div className="kpi">
          <span>Créditos aprobados</span>
          <strong>{indice.creditosAprobados}</strong>
          <small>de {indice.creditosCursados} cursados</small>
        </div>
        <div className="kpi">
          <span>Asignaturas aprobadas</span>
          <strong>{indice.asignaturasAprobadas}</strong>
          <small>{indice.asignaturasReprobadas} reprobada(s)</small>
        </div>
        <div className="kpi">
          <span>Este periodo</span>
          <strong>{actuales.length}</strong>
          <small>asignatura(s) en curso</small>
        </div>
      </div>

      <div className="dos-columnas">
        <section className="tarjeta">
          <div className="tarjeta-titulo">
            <h2>Mi horario actual</h2>
            <Link to="/inscripcion">Gestionar →</Link>
          </div>
          {actuales.length === 0 ? (
            <p className="vacio">No tienes asignaturas inscritas en el periodo actual. <Link to="/inscripcion">Inscríbete aquí</Link>.</p>
          ) : (
            <ul className="lista-clases">
              {actuales.map((n) => (
                <li key={n.id}>
                  <div>
                    <strong>{n.asignatura}</strong>
                    <span>{n.codigoAsignatura} · Sec. {n.numero} · {n.profesor}</span>
                  </div>
                  <div className="derecha">
                    <span className="etiqueta azul">{n.horario}</span>
                    <span>📍 {aula(n.aulaId)?.codigo ?? 'Por confirmar'}</span>
                  </div>
                </li>
              ))}
            </ul>
          )}
        </section>

        <section className="tarjeta">
          <div className="tarjeta-titulo">
            <h2>Anuncios</h2>
            <Link to="/anuncios">Ver todos →</Link>
          </div>
          {anuncios.slice(0, 3).map((a) => <TarjetaAnuncio key={a.id} a={a} compacto />)}
          {anuncios.length === 0 && <p className="vacio">No hay anuncios vigentes.</p>}
        </section>
      </div>
    </>
  );
}
