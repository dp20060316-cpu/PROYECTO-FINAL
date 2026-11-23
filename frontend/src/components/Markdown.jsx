// Renderizador mínimo de Markdown para las respuestas del asistente.
// Primero escapa todo el HTML (seguro contra inyección) y luego aplica negritas, cursivas y listas.

function escapar(t) {
  return t.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
}

function enLinea(t) {
  return escapar(t)
    .replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>')
    .replace(/(^|[\s(])[_*]([^_*\n]+?)[_*](?=[\s.,;:)!?]|$)/g, '$1<em>$2</em>')
    .replace(/`([^`]+)`/g, '<code>$1</code>');
}

export function markdownAHtml(texto = '') {
  const lineas = texto.replace(/\r/g, '').split('\n');
  let html = '';
  let lista = null; // 'ul' | 'ol'
  const cerrar = () => {
    if (lista) {
      html += `</${lista}>`;
      lista = null;
    }
  };
  for (const linea of lineas) {
    const l = linea.trim();
    let m;
    if ((m = l.match(/^[-•*]\s+(.*)/))) {
      if (lista !== 'ul') { cerrar(); html += '<ul>'; lista = 'ul'; }
      html += `<li>${enLinea(m[1])}</li>`;
    } else if ((m = l.match(/^\d+[.)]\s+(.*)/))) {
      if (lista !== 'ol') { cerrar(); html += '<ol>'; lista = 'ol'; }
      html += `<li>${enLinea(m[1])}</li>`;
    } else if ((m = l.match(/^#{1,4}\s+(.*)/))) {
      cerrar();
      html += `<h4>${enLinea(m[1])}</h4>`;
    } else if (l === '') {
      cerrar();
    } else {
      cerrar();
      html += `<p>${enLinea(l)}</p>`;
    }
  }
  cerrar();
  return html;
}

export default function Markdown({ texto }) {
  return <div className="markdown" dangerouslySetInnerHTML={{ __html: markdownAHtml(texto) }} />;
}
