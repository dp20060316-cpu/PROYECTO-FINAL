import { createContext, useContext, useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { api, guardarSesion, leerSesion, onSesionExpirada } from './api.js';

const AuthContext = createContext(null);

export function AuthProvider({ children }) {
  const [sesion, setSesion] = useState(leerSesion);
  const navigate = useNavigate();

  useEffect(() => {
    onSesionExpirada(() => {
      guardarSesion(null);
      setSesion(null);
      navigate('/login', { replace: true });
    });
  }, [navigate]);

  async function login(usuario, password) {
    const datos = await api('/auth/login', { method: 'POST', body: { usuario, password } });
    guardarSesion(datos);
    setSesion(datos);
    return datos;
  }

  function logout() {
    guardarSesion(null);
    setSesion(null);
    navigate('/login', { replace: true });
  }

  return <AuthContext.Provider value={{ sesion, login, logout }}>{children}</AuthContext.Provider>;
}

export function useAuth() {
  return useContext(AuthContext);
}
