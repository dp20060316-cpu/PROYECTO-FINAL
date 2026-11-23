import { useEffect, useRef, useState } from 'react';
import { api } from '../api.js';
import { useAuth } from '../auth.jsx';
import Markdown from '../components/Markdown.jsx';

const SUGERENCIAS = [
  '¿Cuál es mi índice académico?',
  '¿Cuál es mi horario de este periodo?',
  '¿Cómo me inscribo en una asignatura?',
  '¿Qué anuncios hay?',
  '¿Dónde queda el SD-LAB1?',
  '¿Cómo solicito una beca?',
  '¿Cuándo son los exámenes finales?',
  '¿Qué necesito para graduarme?',
];

export default function Asistente() {
  const { sesion } = useAuth();
  const [mensajes, setMensajes] = useState([
    {
      rol: 'asistente',
      texto: `¡Hola, ${sesion.nombre.split(' ')[0]}! Soy **Atlas**, el asistente virtual de la UTA. Pregúntame sobre tus notas, horario, inscripción, anuncios, recintos o cualquier proceso institucional.`,
    },
  ]);
  const [texto, setTexto] = useState('');
  const [pensando, setPensando] = useState(false);
  const [estadoIa, setEstadoIa] = useState(null);
  const finRef = useRef(null);

  useEffect(() => {
    api('/ia/estado').then(setEstadoIa).catch(() => setEstadoIa(null));
  }, []);

  useEffect(() => {
    finRef.current?.scrollIntoView({ behavior: 'smooth' });
  }, [mensajes, pensando]);

  async function enviar(pregunta) {
    const q = (pregunta ?? texto).trim();
    if (!q || pensando) return;
    setTexto('');
    const historial = mensajes.slice(1).map((m) => ({ rol: m.rol, texto: m.texto }));
    setMensajes((m) => [...m, { rol: 'usuario', texto: q }]);
    setPensando(true);
    try {
      const r = await api('/ia/chat', { method: 'POST', body: { mensaje: q, historial } });
      setMensajes((m) => [...m, { rol: 'asistente', texto: r.respuesta, fuente: r.fuente }]);
    } catch (e) {
      setMensajes((m) => [...m, { rol: 'asistente', texto: `⚠️ ${e.message}`, error: true }]);
    } finally {
      setPensando(false);
    }
  }

  const modoIa = estadoIa?.modo === 'ia';

  return (
    <div className="chat-pagina">
      <div className="encabezado">
        <div>
          <h1>🤖 Atlas · Asistente virtual</h1>
          <p className="sub">Responde con información real de la universidad y de tu expediente.</p>
        </div>
        {estadoIa && (
          <span className={`estado-ia ${modoIa ? 'ok' : 'basico'}`}
                title={modoIa ? `Modelo local: ${estadoIa.modelo}` : 'Instale Ollama para activar la IA completa (ver README).'}>
            <i /> {modoIa ? `IA activa · ${estadoIa.modelo}` : 'Modo básico (IA local no iniciada)'}
          </span>
        )}
      </div>

      <div className="chat tarjeta">
        <div className="mensajes">
          {mensajes.map((m, i) => (
            <div key={i} className={`burbuja ${m.rol} ${m.error ? 'error' : ''}`}>
              {m.rol === 'asistente' && <div className="avatar-bot">A</div>}
              <div className="contenido-burbuja">
                {m.rol === 'asistente' ? <Markdown texto={m.texto} /> : m.texto}
              </div>
            </div>
          ))}
          {pensando && (
            <div className="burbuja asistente">
              <div className="avatar-bot">A</div>
              <div className="contenido-burbuja escribiendo"><span /><span /><span /></div>
            </div>
          )}
          <div ref={finRef} />
        </div>

        {mensajes.length <= 2 && (
          <div className="sugerencias">
            {SUGERENCIAS.map((s) => <button key={s} className="chip" onClick={() => enviar(s)}>{s}</button>)}
          </div>
        )}

        <form className="entrada" onSubmit={(e) => { e.preventDefault(); enviar(); }}>
          <input value={texto} onChange={(e) => setTexto(e.target.value)} placeholder="Escribe tu pregunta..." maxLength={1000} disabled={pensando} />
          <button className="btn" disabled={pensando || !texto.trim()}>Enviar</button>
        </form>
      </div>
    </div>
  );
}
