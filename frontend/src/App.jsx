import { Navigate, Route, Routes } from 'react-router-dom';
import { useAuth } from './auth.jsx';
import Layout from './components/Layout.jsx';
import Login from './pages/Login.jsx';
import Inicio from './pages/Inicio.jsx';
import Notas from './pages/Notas.jsx';
import Inscripcion from './pages/Inscripcion.jsx';
import Recintos from './pages/Recintos.jsx';
import Anuncios from './pages/Anuncios.jsx';
import Asistente from './pages/Asistente.jsx';
import Panel from './pages/admin/Panel.jsx';
import Calificaciones from './pages/admin/Calificaciones.jsx';
import CrudPage from './components/CrudPage.jsx';
import { CRUDS } from './pages/admin/crudConfigs.jsx';

export default function App() {
  const { sesion } = useAuth();

  if (!sesion) {
    return (
      <Routes>
        <Route path="/login" element={<Login />} />
        <Route path="*" element={<Navigate to="/login" replace />} />
      </Routes>
    );
  }

  const esAdmin = sesion.rol === 'ADMIN';
  return (
    <Routes>
      <Route element={<Layout />}>
        {esAdmin ? (
          <>
            <Route index element={<Panel />} />
            {Object.entries(CRUDS).map(([ruta, config]) => (
              <Route key={ruta} path={`admin/${ruta}`} element={<CrudPage key={ruta} {...config} />} />
            ))}
            <Route path="admin/calificaciones" element={<Calificaciones />} />
          </>
        ) : (
          <>
            <Route index element={<Inicio />} />
            <Route path="notas" element={<Notas />} />
            <Route path="inscripcion" element={<Inscripcion />} />
            <Route path="anuncios" element={<Anuncios />} />
          </>
        )}
        <Route path="recintos" element={<Recintos />} />
        <Route path="asistente" element={<Asistente />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Route>
      <Route path="/login" element={<Navigate to="/" replace />} />
    </Routes>
  );
}
