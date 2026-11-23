import { useEffect, useMemo, useState } from 'react';
import { api } from '../api.js';
import MapaRecintos, { linkComoLlegar } from '../components/MapaRecintos.jsx';

/**
 * Geolocalización de recintos y aulas:
 * - Mapa interactivo (Leaflet + OpenStreetMap).
 * - "Usar mi ubicación": API de geolocalización del navegador + cálculo de distancias en SQL Server (GEOGRAPHY).
 * - Buscador de aulas: centra el mapa en el aula seleccionada.
 */
export default function Recintos() {
  const [recintos, setRecintos] = useState([]);
  const [aulas, setAulas] = useState([]);
  const [usuario, setUsuario] = useState(null);
  const [distancias, setDistancias] = useState({});
  const [destino, setDestino] = useState(null);
  const [aulaSel, setAulaSel] = useState(null);
  const [busqueda, setBusqueda] = useState('');
  const [estado, setEstado] = useState('');
  const [error, setError] = useState('');

  useEffect(() => {
    Promise.all([api('/campus/recintos'), api('/campus/aulas')])
      .then(([r, a]) => { setRecintos(r); setAulas(a); })
      .catch((e) => setError(e.message));
  }, []);

  function ubicarme() {
    if (!navigator.geolocation) { setEstado('Tu navegador no permite obtener la ubicación.'); return; }
    setEstado('Obteniendo tu ubicación...');
    navigator.geolocation.getCurrentPosition(
      async (pos) => {
        const { latitude: lat, longitude: lng } = pos.coords;
        setUsuario([lat, lng]);
        try {
          const cercanos = await api(`/campus/recintos/cercanos?lat=${lat}&lng=${lng}`);
          setDistancias(Object.fromEntries(cercanos.map((c) => [c.id, c.distanciaKm])));
          const masCercano = cercanos[0];
          setEstado(`El recinto más cercano es ${masCercano.nombre}, a ${Number(masCercano.distanciaKm).toFixed(1)} km.`);
          setDestino({ centro: [masCercano.latitud, masCercano.longitud], zoom: 12 });
        } catch (e) {
          setEstado(e.message);
        }
      },
      () => setEstado('No se pudo obtener tu ubicación. Revisa los permisos de ubicación del navegador.'),
      { enableHighAccuracy: true, timeout: 10000 }
    );
  }

  function verAula(a) {
    setAulaSel(a.id);
    setDestino({ centro: [a.latitud, a.longitud], zoom: 19 });
  }

  const recintosOrdenados = useMemo(() => {
    const lista = recintos.map((r) => ({ ...r, distanciaKm: distancias[r.id] }));
    return Object.keys(distancias).length ? lista.sort((a, b) => a.distanciaKm - b.distanciaKm) : lista;
  }, [recintos, distancias]);

  const aulasFiltradas = aulas.filter((a) =>
    `${a.codigo} ${a.edificio} ${a.recinto} ${a.tipo}`.toLowerCase().includes(busqueda.trim().toLowerCase())
  );

  if (error) return <div className="alerta error">{error}</div>;

  return (
    <>
      <div className="encabezado">
        <div>
          <h1>Recintos y aulas</h1>
          <p className="sub">Encuentra tu recinto, tus aulas y cómo llegar.</p>
        </div>
        <button className="btn" onClick={ubicarme}>📍 Usar mi ubicación</button>
      </div>
      {estado && <div className="alerta info">{estado}</div>}

      <div className="mapa-layout">
        <div className="tarjeta sin-padding">
          <MapaRecintos recintos={recintosOrdenados} aulas={aulas} usuario={usuario} destino={destino} seleccion={aulaSel} alto={520} />
          <div className="leyenda">
            <span><i className="punto sede" /> Sede central</span>
            <span><i className="punto recinto" /> Recinto</span>
            <span><i className="punto teorica" /> Aula</span>
            <span><i className="punto lab" /> Laboratorio</span>
          </div>
        </div>

        <div className="panel-lateral">
          <section className="tarjeta">
            <h2>Recintos</h2>
            {recintosOrdenados.map((r) => (
              <div key={r.id} className="recinto-item">
                <div onClick={() => { setAulaSel(null); setDestino({ centro: [r.latitud, r.longitud], zoom: 17 }); }}>
                  <strong>{r.nombre}</strong>
                  {r.esSede && <span className="etiqueta azul">Sede</span>}
                  <span>{r.direccion}, {r.ciudad}</span>
                  <span>☎ {r.telefono} · {r.totalAulas} aulas</span>
                  {r.distanciaKm != null && <span className="distancia">📏 {Number(r.distanciaKm).toFixed(1)} km de ti</span>}
                </div>
                <a className="btn-mini" href={linkComoLlegar(r.latitud, r.longitud)} target="_blank" rel="noreferrer">Cómo llegar</a>
              </div>
            ))}
          </section>

          <section className="tarjeta">
            <h2>Buscar aula</h2>
            <input className="buscador" placeholder="Ej.: SD-LAB1, Edificio B..." value={busqueda} onChange={(e) => setBusqueda(e.target.value)} />
            <ul className="lista-aulas">
              {aulasFiltradas.map((a) => (
                <li key={a.id} className={aulaSel === a.id ? 'activo' : ''} onClick={() => verAula(a)}>
                  <strong>{a.codigo}</strong>
                  <span>{a.edificio}, piso {a.piso} · {a.recinto}</span>
                </li>
              ))}
              {aulasFiltradas.length === 0 && <li className="vacio">Sin resultados.</li>}
            </ul>
          </section>
        </div>
      </div>
    </>
  );
}
