import { useEffect, useState } from 'react';
import { api, fecha } from '../api.js';

const CATEGORIAS = {
  URGENTE: { texto: 'Urgente', clase: 'rojo', icono: '⚠️' },
  ACADEMICO: { texto: 'Académico', clase: 'verde', icono: '🎓' },
  ADMINISTRATIVO: { texto: 'Administrativo', clase: 'azul', icono: '🏛️' },
  EVENTO: { texto: 'Evento', clase: 'morado', icono: '🎉' },
};

export function TarjetaAnuncio({ a, compacto, recinto }) {
  const c = CATEGORIAS[a.categoria] ?? CATEGORIAS.ACADEMICO;
  return (
    <article className={`anuncio ${a.destacado ? 'destacado' : ''} ${compacto ? 'compacto' : ''}`}>
      <div className="anuncio-icono">{c.icono}</div>
      <div>
        <div className="anuncio-meta">
          <span className={`etiqueta ${c.clase}`}>{c.texto}</span>
          {recinto && <span className="etiqueta gris">📍 {recinto}</span>}
          <span>{fecha(a.fechaPublicacion)}</span>
        </div>
        <h3>{a.titulo}</h3>
        <p>{compacto && a.contenido.length > 120 ? a.contenido.slice(0, 120) + '…' : a.contenido}</p>
        {!compacto && a.fechaExpiracion && <small>Vigente hasta el {fecha(a.fechaExpiracion)}</small>}
      </div>
    </article>
  );
}

export default function Anuncios() {
  const [anuncios, setAnuncios] = useState(null);
  const [recintos, setRecintos] = useState([]);
  const [filtro, setFiltro] = useState('TODOS');
  const [error, setError] = useState('');

  useEffect(() => {
    api('/anuncios/vigentes').then(setAnuncios).catch((e) => setError(e.message));
    api('/campus/recintos').then(setRecintos).catch(() => {});
  }, []);

  if (error) return <div className="alerta error">{error}</div>;
  if (!anuncios) return <div className="cargando">Cargando anuncios...</div>;

  const visibles = anuncios.filter((a) => filtro === 'TODOS' || a.categoria === filtro);
  const nombreRecinto = (id) => recintos.find((r) => r.id === id)?.nombre;

  return (
    <>
      <div className="encabezado"><div><h1>Anuncios</h1><p className="sub">Avisos y eventos vigentes de la universidad.</p></div></div>
      <div className="chips">
        {['TODOS', ...Object.keys(CATEGORIAS)].map((k) => (
          <button key={k} className={`chip ${filtro === k ? 'activo' : ''}`} onClick={() => setFiltro(k)}>
            {k === 'TODOS' ? 'Todos' : CATEGORIAS[k].texto}
          </button>
        ))}
      </div>
      <div className="lista-anuncios">
        {visibles.map((a) => <TarjetaAnuncio key={a.id} a={a} recinto={a.recintoId ? nombreRecinto(a.recintoId) : null} />)}
        {visibles.length === 0 && <div className="tarjeta vacio">No hay anuncios en esta categoría.</div>}
      </div>
    </>
  );
}
