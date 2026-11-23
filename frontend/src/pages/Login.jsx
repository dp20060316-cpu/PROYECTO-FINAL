import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { useAuth } from '../auth.jsx';

export default function Login() {
  const { login } = useAuth();
  const navigate = useNavigate();
  const [usuario, setUsuario] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [cargando, setCargando] = useState(false);

  async function entrar(e) {
    e.preventDefault();
    setError('');
    setCargando(true);
    try {
      await login(usuario, password);
      navigate('/', { replace: true });
    } catch (err) {
      setError(err.message);
    } finally {
      setCargando(false);
    }
  }

  return (
    <div className="login">
      <div className="login-arte">
        <div className="logo grande">UTA</div>
        <h1>Universidad Tecnológica Atlántica</h1>
        <p>Portal estudiantil y administrativo</p>
        <ul>
          <li>📊 Consulta tus notas e índice académico</li>
          <li>📝 Inscríbete en línea</li>
          <li>📍 Encuentra tu recinto y tus aulas en el mapa</li>
          <li>🤖 Pregúntale lo que quieras a Atlas, el asistente con IA</li>
        </ul>
        <small>Recintos Santo Domingo · Santiago · La Romana</small>
      </div>
      <form className="login-form" onSubmit={entrar}>
        <h2>Iniciar sesión</h2>
        <p className="sub">Usa tu matrícula o tu correo institucional.</p>
        {error && <div className="alerta error">{error}</div>}
        <label>
          <span>Usuario</span>
          <input autoFocus value={usuario} onChange={(e) => setUsuario(e.target.value)} placeholder="20230001 o correo@uta.edu.do" required />
        </label>
        <label>
          <span>Contraseña</span>
          <input type="password" value={password} onChange={(e) => setPassword(e.target.value)} required />
        </label>
        <button className="btn ancho" disabled={cargando}>{cargando ? 'Entrando...' : 'Entrar'}</button>
        <p className="nota-login">¿Olvidaste tu contraseña? Escribe a soporte@uta.edu.do</p>
      </form>
    </div>
  );
}
