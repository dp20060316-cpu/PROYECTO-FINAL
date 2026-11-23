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
  let lista = null;       // 'ul' | 'ol'
  let subLista = false;   // viñetas anidadas dentro de un paso numerado
  const cerrarSub = () => {
    if (subLista) { html += '</ul>'; subLista = false; }
  };
  const cerrar = () => {
    cerrarSub();
    if (lista) { html += lista === 'ol' ? '</li></ol>' : '</ul>'; lista = null; }
  };
  for (const linea of lineas) {
    const l = linea.trim();
    let m;
    if ((m = l.match(/^[-•*]\s+(.*)/))) {
      if (lista === 'ol') {
        // viñeta debajo de "1. ..." => sub-lista dentro de ese paso
        if (!subLista) { html += '<ul>'; subLista = true; }
        html += `<li>${enLinea(m[1])}</li>`;
      } else {
        if (lista !== 'ul') { cerrar(); html += '<ul>'; lista = 'ul'; }
        html += `<li>${enLinea(m[1])}</li>`;
      }
    } else if ((m = l.match(/^(\d+)[.)]\s+(.*)/))) {
      if (lista === 'ol') { cerrarSub(); html += '</li>'; } else { cerrar(); html += '<ol>'; lista = 'ol'; }
      html += `<li value="${m[1]}">${enLinea(m[2])}`;
    } else if ((m = l.match(/^#{1,4}\s+(.*)/))) {
      cerrar();
      html += `<h4>${enLinea(m[1])}</h4>`;
    } else if (l === '') {
      // las líneas en blanco no cortan una lista numerada (así no se reinicia en 1)
      if (lista !== 'ol') cerrar();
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
