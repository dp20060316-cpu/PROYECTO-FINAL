import { useEffect } from 'react';
import L from 'leaflet';
import { CircleMarker, MapContainer, Marker, Popup, TileLayer, Tooltip, useMap, useMapEvents } from 'react-leaflet';

// Mapa con OpenStreetMap (gratuito, sin API key).
const CENTRO_RD = [18.9, -70.2];

const iconoRecinto = (sede) =>
  L.divIcon({
    className: '',
    html: `<div class="pin ${sede ? 'pin-sede' : ''}"><span>🎓</span></div>`,
    iconSize: [34, 34],
    iconAnchor: [17, 34],
    popupAnchor: [0, -30],
  });

const iconoUsuario = L.divIcon({
  className: '',
  html: '<div class="pin-usuario"></div>',
  iconSize: [18, 18],
  iconAnchor: [9, 9],
});

function Volar({ destino }) {
  const map = useMap();
  useEffect(() => {
    if (destino) map.flyTo(destino.centro, destino.zoom ?? 17, { duration: 1.2 });
  }, [destino, map]);
  return null;
}

function AjustarARecintos({ recintos }) {
  const map = useMap();
  // Solo se reajusta cuando cambia el conjunto de recintos (no en cada render)
  const clave = recintos.map((r) => r.id).join(',');
  useEffect(() => {
    if (recintos.length > 1) {
      map.fitBounds(recintos.map((r) => [r.latitud, r.longitud]), { padding: [40, 40] });
    } else if (recintos.length === 1) {
      map.setView([recintos[0].latitud, recintos[0].longitud], 16);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [clave, map]);
  return null;
}

function AlHacerClic({ onClic }) {
  useMapEvents({ click: (e) => onClic?.(e.latlng) });
  return null;
}

export function linkComoLlegar(lat, lng) {
  return `https://www.google.com/maps/dir/?api=1&destination=${lat},${lng}`;
}

export default function MapaRecintos({ recintos = [], aulas = [], usuario, destino, onClic, alto = 460, seleccion, punto }) {
  return (
    <MapContainer center={CENTRO_RD} zoom={8} style={{ height: alto }} className="mapa" scrollWheelZoom>
      <TileLayer
        attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>'
        url="https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png"
      />
      <AjustarARecintos recintos={recintos} />
      <Volar destino={destino} />
      {onClic && <AlHacerClic onClic={onClic} />}

      {recintos.map((r) => (
        <Marker key={`r${r.id}`} position={[r.latitud, r.longitud]} icon={iconoRecinto(r.esSede)}>
          <Popup>
            <strong>{r.nombre}</strong>
            <br />
            {r.direccion}, {r.ciudad}
            {r.telefono && (<><br />☎ {r.telefono}</>)}
            {r.distanciaKm != null && (<><br />📏 A {Number(r.distanciaKm).toFixed(1)} km de ti</>)}
            <br />
            <a href={linkComoLlegar(r.latitud, r.longitud)} target="_blank" rel="noreferrer">Cómo llegar ↗</a>
          </Popup>
        </Marker>
      ))}

      {aulas.map((a) => (
        <CircleMarker
          key={`a${a.id}`}
          center={[a.latitud, a.longitud]}
          radius={seleccion === a.id ? 11 : 7}
          pathOptions={{
            color: seleccion === a.id ? '#d9480f' : '#0b3d91',
            fillColor: seleccion === a.id ? '#ff922b' : a.tipo === 'LABORATORIO' ? '#12b886' : '#4dabf7',
            fillOpacity: 0.9,
            weight: 2,
          }}
        >
          <Tooltip direction="top">{a.codigo}</Tooltip>
          <Popup>
            <strong>{a.codigo}</strong> · {a.tipo?.toLowerCase()}
            <br />
            {a.edificio}, piso {a.piso} — capacidad {a.capacidad}
            {a.equipamiento && (<><br />🛠 {a.equipamiento}</>)}
          </Popup>
        </CircleMarker>
      ))}

      {punto && (
        <CircleMarker center={punto} radius={10} pathOptions={{ color: '#d9480f', fillColor: '#ff922b', fillOpacity: 0.9 }}>
          <Tooltip direction="top">Ubicación seleccionada</Tooltip>
        </CircleMarker>
      )}

      {usuario && (
        <Marker position={usuario} icon={iconoUsuario}>
          <Tooltip permanent direction="right">Estás aquí</Tooltip>
        </Marker>
      )}
    </MapContainer>
  );
}
