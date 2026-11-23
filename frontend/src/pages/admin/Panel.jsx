import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { api } from '../../api.js';

export default function Panel() {
  const [r, setR] = useState(null);
  const [extra, setExtra] = useState({ recintos: 0, aulas: 0, anuncios: 0, ia: null });
  const [error, setError] = useState('');

  useEffect(() => {
    api('/academico/dashboard').then(setR).catch((e) => setError(e.message));
    Promise.all([
      api('/campus/recintos').catch(() => []),
      api('/campus/aulas').catch(() => []),
      api('/anuncios/vigentes').catch(() => []),
      api('/ia/estado').catch(() => null),
    ]).then(([rec, au, an, ia]) => setExtra({ recintos: rec.length, aulas: au.length, anuncios: an.length, ia }));
  }, []);

  if (error) return <div className="alerta error">{error}</div>;
  if (!r) return <div className="cargando">Cargando panel...</div>;

  const tarjetas = [
    { t: 'Estudiantes activos', v: r.estudiantesActivos, a: '/admin/estudiantes' },
    { t: 'Carreras', v: r.carreras, a: '/admin/carreras' },
    { t: 'Asignaturas', v: r.asignaturas, a: '/admin/asignaturas' },
    { t: `Secciones ${r.periodoActivo ?? ''}`, v: r.seccionesActivas, a: '/admin/secciones' },
    { t: 'Inscripciones del periodo', v: r.inscripcionesActivas, a: '/admin/calificaciones' },
    { t: 'Recintos', v: extra.recintos, a: '/admin/recintos' },
    { t: 'Aulas', v: extra.aulas, a: '/admin/aulas' },
    { t: 'Anuncios vigentes', v: extra.anuncios, a: '/admin/anuncios' },
  ];

  return (
    <>
      <div className="bienvenida">
        <div>
          <h1>Panel de administración</h1>
          <p>Periodo activo: <strong>{r.periodoActivo ?? 'ninguno'}</strong></p>
        </div>
        {extra.ia && (
          <span className={`estado-ia ${extra.ia.modo === 'ia' ? 'ok' : 'basico'}`}>
            <i /> Asistente: {extra.ia.modo === 'ia' ? `IA activa (${extra.ia.modelo})` : 'modo básico'}
          </span>
        )}
      </div>
      <div className="kpis">
        {tarjetas.map((k) => (
          <Link key={k.t} to={k.a} className="kpi enlace">
            <span>{k.t}</span>
            <strong>{k.v}</strong>
            <small>Gestionar →</small>
          </Link>
        ))}
      </div>
      <section className="tarjeta">
        <h2>Arquitectura del sistema</h2>
        <p className="sub">Cada módulo es un microservicio Spring Boot independiente registrado en Eureka; el frontend se comunica solo con el API Gateway.</p>
        <div className="arquitectura">
          <div className="caja">React<small>:5173</small></div>
          <div className="flecha">→</div>
          <div className="caja principal">API Gateway<small>:8080 · JWT</small></div>
          <div className="flecha">→</div>
          <div className="servicios">
            <div className="caja">academic-service<small>:8081 · UTA_Academico</small></div>
            <div className="caja">campus-service<small>:8082 · UTA_Campus</small></div>
            <div className="caja">announcement-service<small>:8083 · UTA_Comunicacion</small></div>
            <div className="caja">ai-service<small>:8084 · Ollama</small></div>
          </div>
        </div>
      </section>
    </>
  );
}
