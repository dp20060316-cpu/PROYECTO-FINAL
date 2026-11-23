import { useState } from 'react';
import { NavLink, Outlet, useLocation } from 'react-router-dom';
import { useAuth } from '../auth.jsx';

const MENU_ESTUDIANTE = [
  { a: '/', icono: '🏠', texto: 'Inicio' },
  { a: '/notas', icono: '📊', texto: 'Mis notas' },
  { a: '/inscripcion', icono: '📝', texto: 'Inscripción' },
  { a: '/anuncios', icono: '📢', texto: 'Anuncios' },
  { a: '/recintos', icono: '📍', texto: 'Recintos y aulas' },
  { a: '/asistente', icono: '🤖', texto: 'Asistente IA' },
];

const MENU_ADMIN = [
  { a: '/', icono: '🏠', texto: 'Panel' },
  { grupo: 'Académico' },
  { a: '/admin/estudiantes', icono: '🎓', texto: 'Estudiantes' },
  { a: '/admin/carreras', icono: '📚', texto: 'Carreras' },
  { a: '/admin/asignaturas', icono: '📘', texto: 'Asignaturas' },
  { a: '/admin/periodos', icono: '🗓️', texto: 'Periodos' },
  { a: '/admin/secciones', icono: '🧩', texto: 'Secciones' },
  { a: '/admin/calificaciones', icono: '✅', texto: 'Calificaciones' },
  { grupo: 'Campus' },
  { a: '/admin/recintos', icono: '🏛️', texto: 'Recintos' },
  { a: '/admin/aulas', icono: '🚪', texto: 'Aulas' },
  { a: '/recintos', icono: '🗺️', texto: 'Mapa' },
  { grupo: 'Comunicación' },
  { a: '/admin/anuncios', icono: '📢', texto: 'Anuncios' },
  { a: '/admin/procesos', icono: '📄', texto: 'Procesos (base IA)' },
  { a: '/asistente', icono: '🤖', texto: 'Probar asistente' },
];

export default function Layout() {
  const { sesion, logout } = useAuth();
  const [abierto, setAbierto] = useState(false);
  const { pathname } = useLocation();
  const menu = sesion.rol === 'ADMIN' ? MENU_ADMIN : MENU_ESTUDIANTE;
  const iniciales = sesion.nombre.split(' ').slice(0, 2).map((p) => p[0]).join('');

  return (
    <div className="app">
      <aside className={`sidebar ${abierto ? 'abierto' : ''}`}>
        <div className="marca">
          <div className="logo">UTA</div>
          <div>
            <strong>Universidad Tecnológica</strong>
            <span>Atlántica</span>
          </div>
        </div>
        <nav onClick={() => setAbierto(false)}>
          {menu.map((m, i) =>
            m.grupo ? (
              <div key={i} className="grupo">{m.grupo}</div>
            ) : (
              <NavLink key={m.a} to={m.a} end={m.a === '/'} className={({ isActive }) => (isActive ? 'activo' : '')}>
                <span className="icono">{m.icono}</span>
                {m.texto}
              </NavLink>
            )
          )}
        </nav>
        <div className="usuario">
          <div className="avatar">{iniciales}</div>
          <div className="datos">
            <strong>{sesion.nombre}</strong>
            <span>{sesion.rol === 'ADMIN' ? 'Administrador' : sesion.correo}</span>
          </div>
          <button className="btn-icono" title="Cerrar sesión" onClick={logout}>⏻</button>
        </div>
      </aside>
      {abierto && <div className="velo" onClick={() => setAbierto(false)} />}
      <main className="contenido">
        <header className="barra-movil">
          <button className="btn-icono" onClick={() => setAbierto(true)} aria-label="Abrir menú">☰</button>
          <strong>Portal UTA</strong>
        </header>
        <div className="pagina" key={pathname}>
          <Outlet />
        </div>
      </main>
    </div>
  );
}
