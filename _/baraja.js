// The whole page: the cards, the open card, and the small things in the rulebook that answer a tap.
const COSAS = new URL('.', import.meta.url).href, RAIZ = new URL('..', COSAS).href
const $ = s => document.querySelector(s), html = document.documentElement
const es = () => html.lang === 'es'
const quieto = matchMedia('(prefers-reduced-motion: reduce)').matches, raton = matchMedia('(hover: hover)').matches

// How much larger cards are laid out; see the style sheet.
if (navigator.userAgentData) html.style.setProperty('--n', Math.min(3, Math.ceil(devicePixelRatio)))

/** Makes an element: h('a.marca', {href}, child, child…). A null child is left out. */
function h(sel, attrs = {}, ...hijos) {
  const [tag, ...clases] = sel.split('.'), e = document.createElement(tag || 'div')
  if (clases.length) e.className = clases.join(' ')
  for (const [k, v] of Object.entries(attrs)) if (k.startsWith('on')) e.addEventListener(k.slice(2), v); else if (v != null) e.setAttribute(k, v)
  e.append(...hijos.flat().filter(x => x != null))
  return e
}
/** A text in both languages; the page shows one. */
const dos = (a, b) => [h('span.es', {}, a), h('span.en', {}, b)]
const svg = (id, cl) => { const t = document.createElement('template'); t.innerHTML = `<svg class="${cl}" aria-hidden="true"><use href="#${id}"/></svg>`; return t.content.firstChild }

const cartas = await (await fetch(COSAS + 'cartas.json')).json()
const por = Object.fromEntries(cartas.map(c => [c.lema, c]))
// The mark of any color: a disc in five slices.
$('#gajos').innerHTML = ['#e8c05c', '#3d6488', '#332b2a', '#ad3b2a', '#5f7e58'].map((c, i) => {
  const p = a => `${12 + 10.8 * Math.sin(a * Math.PI / 180)} ${12 - 10.8 * Math.cos(a * Math.PI / 180)}`
  return `<path fill="${c}" d="M12 12L${p(i * 72)}A10.8 10.8 0 0 1 ${p(i * 72 + 72)}z"/>` }).join('')

// ---------------------------------------------------------------- the voice

const hay = 'speechSynthesis' in window
function di(texto) {
  if (!hay) return
  speechSynthesis.cancel()
  const u = new SpeechSynthesisUtterance(texto.replaceAll(' / ', ', ').replace(/[«»…]/g, ' ')), v = speechSynthesis.getVoices()
  u.lang = 'es-ES'; u.rate = 0.88
  u.voice = v.find(x => /es[-_]ES/i.test(x.lang) && /m[oó]nica|marisol|jorge|premium|enhanced|natural|google/i.test(x.name)) ?? v.find(x => /es[-_]ES/i.test(x.lang)) ?? v.find(x => /^es/i.test(x.lang)) ?? null
  speechSynthesis.speak(u)
}
if (hay) speechSynthesis.getVoices()

// ---------------------------------------------------------------- a card

const mana = x => svg('mana-' + (x === '*' ? 'todo' : x), 'mana')
function coste(c) {
  if (c.tipo === 'Lugar') return [mana(c.da[0])]
  const n = c.coste.match(/^\d+/)?.[0]
  return [n ? h('span.generico', {}, n) : null, ...c.coste.replace(/^\d+/, '').split('').map(mana)]
}
/** The picture: a wall, and figures standing in front of it. The files are asked for when it comes near the screen. */
function cuadro(c) {
  const im = k => h('img.' + k, { alt: '', 'data-src': `${COSAS}arte/${c.ruta}-${k}.avif`, width: 800, height: 600, draggable: 'false' })
  const e = h('div.cuadro', {}, im('fondo'), im('figura')); e.carta = c
  mira.observe(e); return e
}
const mira = new IntersectionObserver(v => { for (const x of v) if (x.isIntersecting) { mira.unobserve(x.target); carga(x.target) } }, { rootMargin: '250px' })
const carga = q => q.querySelectorAll('[data-src]').forEach(i => { i.src = i.dataset.src; i.removeAttribute('data-src') })

// A picture is still until somebody touches it. Then its pieces swing like a paper puppet's, and settle about three seconds later.
const PERIODO = 2400, hojas = {}
/** The pieces of a card: their sheet, and where each goes. */
const piezas = r => hojas[r] ??= (async () => {
  const i = new Image(); i.src = `${COSAS}piezas/${r}.avif`
  const [lista] = await Promise.all([fetch(`${COSAS}piezas/${r}.json`).then(x => x.json()), i.decode()])
  return { i, lista }
})().catch(() => { delete hojas[r] })

/** Stirs a picture, or keeps it moving if it already is. `fuerza` 1 is the full swing. */
async function anima(q, fuerza = 1, dura = 2100) {
  if (quieto) return
  carga(q); q.hasta = performance.now() + dura; q.meta = fuerza
  if (q.vivo) return
  q.vivo = true
  const p = await piezas(q.carta.ruta)
  if (!p || !q.isConnected) { q.vivo = false; return }
  const lienzos = Object.entries(p.lista).map(([capa, ps]) => {
    const quieta = q.querySelector('.' + capa), c = h('canvas.' + capa, { width: 800, height: 600 })
    return { ps, quieta, c, g: c.getContext('2d') }
  })
  let f = 0, antes = performance.now(); const t0 = antes
  q.hasta = antes + dura
  const paso = ahora => {
    const dt = Math.min(50, ahora - antes), sigue = ahora < q.hasta
    antes = ahora; f += ((sigue ? q.meta : 0) - f) * (1 - Math.exp(-dt / (sigue ? 160 : 260)))
    const fin = !q.isConnected || (!sigue && f < 0.006)
    for (const { ps, quieta, c, g } of lienzos) {
      if (fin) { quieta.style.visibility = ''; c.remove(); continue }
      g.setTransform(2, 0, 0, 2, 0, 0); g.clearRect(0, 0, 400, 300)
      for (const { hoja, marco, vaivenes } of ps) {
        g.setTransform(2, 0, 0, 2, 0, 0)
        for (const [dx, dy, giro, cx, cy, fase] of vaivenes) {
          const k = f * Math.sin(2 * Math.PI * ((ahora - t0) / PERIODO + fase))
          g.translate(cx + k * dx, cy + k * dy); g.rotate(k * giro * Math.PI / 180); g.translate(-cx, -cy)
        }
        g.drawImage(p.i, ...hoja, ...marco)
      }
      if (!c.isConnected) { quieta.after(c); quieta.style.visibility = 'hidden' }
    }
    fin ? q.vivo = false : requestAnimationFrame(paso)
  }
  requestAnimationFrame(paso)
}

/** One card. Open, its texts turn into English when tapped. */
function carta(c, abierta = false) {
  // Verses are printed with a bar between them; rules separate abilities with newlines and italicize reminder text in parentheses.
  const versos = (s, cl) => s.split(/\n| \/ /).flatMap((v, i) => {
    const partes = cl === 'regla'
      ? v.split(/(\([^)]*\))/).filter(Boolean).map(p => p.startsWith('(') && p.endsWith(')') ? h('em.nota', {}, p) : p)
      : [v]
    return i ? [h('br'), ...partes] : partes
  })
  const texto = (cl, t) => {
    if (!t.es) return null
    if (!abierta) return h('p.' + cl, { lang: 'es' }, versos(t.es, cl))
    const e = h('button.' + cl, { type: 'button', lang: 'es', onclick() { const en = e.lang === 'es'; e.lang = en ? 'en' : 'es'; e.replaceChildren(...versos(en ? t.en : t.es, cl)); ajusta(e.closest('.carta')) } }, versos(t.es, cl))
    return e
  }
  return h('article.carta', { 'data-color': c.color, 'data-rareza': c.rareza, lang: 'es' }, h('div.tabla-carta', {},
    h('header.cinta', {}, h('h3', {}, c.titulo), h('span.coste', { 'aria-label': c.coste || null }, coste(c))),
    cuadro(c),
    h('p.tipo.cinta', {}, c.lineaTipo || (c.tipo + (c.subtipo ? ' · ' + c.subtipo : '')), h('i.rombo', { title: c.rareza })),
    h('div.texto.cinta', {}, h('div.caben', {}, texto('regla', c.regla), c.sabor.es ? h('hr') : null, texto('sabor', c.sabor), c.sabor.fuente ? h('p.fuente', {}, c.sabor.fuente) : null),
      c.fuerza != null ? h('b.fuerza', {}, `${c.fuerza}/${c.resistencia}`) : null),
    h('footer', {}, `ROM · ${String(c.numero).padStart(3, '0')} · ${c.tipo === 'Lugar' ? 'lugar' : c.estante === 'fichas' ? 'criatura' : c.rareza}`)))
}
/** Makes the letters a little smaller until the text fits its panel. */
function ajusta(k) {
  const t = k.querySelector('.texto'), d = k.querySelector('.caben')
  for (let s = 1; s > 0.55; s -= 0.04) { t.style.setProperty('--letra', s); if (d.scrollHeight <= t.clientHeight) break }
}

/** Leans a card: x and y run from −1 to 1. */
const inclina = (k, x, y) => { k.style.setProperty('--x', x.toFixed(3)); k.style.setProperty('--y', y.toFixed(3)) }
function conRaton(e, k) {
  if (!raton || quieto) return e
  e.addEventListener('pointerenter', () => { k.classList.add('encima'); anima(k.querySelector('.cuadro')) })
  e.addEventListener('pointermove', v => { const r = e.getBoundingClientRect(); inclina(k, (v.clientX - r.left) / r.width * 2 - 1, (v.clientY - r.top) / r.height * 2 - 1); anima(k.querySelector('.cuadro')) })
  e.addEventListener('pointerleave', () => { k.classList.remove('encima'); inclina(k, 0, 0) })
  return e
}
/** A card that opens. It is a link, so it can be copied, or opened elsewhere. */
function enlace(c, dentro = carta(c)) {
  const a = h('a.naipe', { href: RAIZ + c.ruta + '/', 'aria-label': `${c.titulo}: ${c.en}` }, dentro)
  a.addEventListener('click', v => { if (v.metaKey || v.ctrlKey || v.shiftKey) return; v.preventDefault(); abre(c) })
  return dentro.classList.contains('carta') ? conRaton(a, dentro) : a
}

// Where there is no pointer, cards lean as they pass up the screen, and as the phone tips.
let gx = 0, gy = 0, vx = 0, vy = 0, pendiente = false
const cerca = new Set(), pasa = new IntersectionObserver(v => { for (const x of v) x.isIntersecting ? cerca.add(x.target) : cerca.delete(x.target); mece() })
function mece() {
  if (raton || quieto || pendiente) return
  pendiente = true
  requestAnimationFrame(() => {
    pendiente = false
    for (const k of cerca) { const r = k.getBoundingClientRect(); inclina(k, gx, Math.max(-1, Math.min(1, ((r.top + r.height / 2) / innerHeight * 2 - 1) * 0.7 + gy))) }
    if (dialogo.open && !arrastra) { const k = $('#cartaza .carta'); if (k) { inclina(k, gx, gy); if (Math.hypot(gx - vx, gy - vy) > 0.25) { vx = gx; vy = gy; anima(k.querySelector('.cuadro')) } } }
  })
}
let cero
function gira(v) {
  if (v.gamma == null) return
  cero ??= [v.gamma, v.beta]
  // The rest position drifts toward how the phone is held.
  cero = [cero[0] + (v.gamma - cero[0]) * 0.01, cero[1] + (v.beta - cero[1]) * 0.01]
  gx = Math.max(-1, Math.min(1, (v.gamma - cero[0]) / 18)); gy = Math.max(-1, Math.min(1, (v.beta - cero[1]) / 18)); mece()
}
const pide = window.DeviceOrientationEvent?.requestPermission
let conMovimiento = false
if (!raton && !quieto) { addEventListener('scroll', mece, { passive: true }); if (window.DeviceOrientationEvent && !pide) addEventListener('deviceorientation', gira) }

// ---------------------------------------------------------------- first screen: a sentence, and the cards it is made of

// [word on the card, how the sentence says it]; words without a card are plain text.
const dichos = [
  { f: [['', 'El '], ['perro', 'perro'], ['', ' '], ['negro', 'negro'], ['', ' '], ['morder', 'muerde'], ['', ' al '], ['caballero', 'caballero'], ['', '.']], en: 'The black dog bites the knight.',
    pasa: ['Tres de daño. Descanse en paz el caballero.', 'Three damage. Rest in peace, sir knight.'] },
  { f: [['si', 'Si'], ['', ' el '], ['verdugo', 'verdugo'], ['', ' ataca, el '], ['jabalí', 'jabalí'], ['', ' se lo '], ['comer', 'come'], ['', '.']], en: 'If the executioner attacks, the boar eats him.',
    pasa: ['Era una advertencia. El jabalí crece: 8/7.', 'It was a warning. The boar grows: 8/7.'] },
  { f: [['', 'La '], ['loba', 'loba'], ['', ' '], ['siempre', 'siempre'], ['', ' '], ['morder', 'muerde'], ['', ' a la '], ['abuela', 'abuela'], ['', '.']], en: 'The she-wolf always bites the grandmother.',
    pasa: ['Dos de daño cada turno. La abuela aguanta cuatro y ni se inmuta.', 'Two damage every turn. The grandmother can take four, and doesn’t even blink.'] },
  { f: [['', 'La '], ['abuela', 'abuela'], ['', ' y el '], ['pulpo', 'pulpo'], ['', ' '], ['bailar', 'bailan'], ['', ' '], ['dos', 'dos veces'], ['', '.']], en: 'The grandmother and the octopus dance twice.',
    pasa: ['Ahora el pulpo es un 11/11, y la abuela no se queda atrás: 5/8.', 'The octopus is now an 11/11, and the grandmother isn’t far behind: 5/8.'] },
]
let dicho = 0
function pon(i) {
  const d = dichos[dicho = i % dichos.length], mano = $('#mano'), usadas = d.f.filter(x => x[0])
  mano.replaceChildren(...usadas.map(([l], j) => { const a = enlace(por[l]); a.style.setProperty('--j', j); return a }))
  $('#frase').replaceChildren(...d.f.map(([l, t]) => l ? h('a', { href: RAIZ + por[l].ruta + '/', 'data-color': por[l].color, onclick(v) { v.preventDefault(); abre(por[l]) } }, t) : t),
    hay ? h('button.oir', { type: 'button', 'aria-label': 'Oír la frase', onclick: () => di(d.f.map(x => x[1]).join('')) }, svg('voz', 'icono')) : '')
  $('#pasa').replaceChildren(h('span.en.traduce', {}, d.en + ' '), ...dos(...d.pasa))
  const ks = [...mano.querySelectorAll('.carta')]; ks.forEach(k => { ajusta(k); pasa.observe(k); carga(k.querySelector('.cuadro')) })
  const mueve = () => setTimeout(() => ks.forEach((k, j) => setTimeout(() => k.isConnected && anima(k.querySelector('.cuadro')), j * 250)), 300)
  document.readyState === 'complete' ? mueve() : addEventListener('load', mueve, { once: true })
}
$('#otra').addEventListener('click', () => pon(dicho + 1))

// ---------------------------------------------------------------- the album

const mundos = {
  blanco: { m: 'B', es: 'el pueblo', en: 'the village', pal: ['Gente, familia, trabajo, casas, leyes, pan', 'People, family, work, houses, law, bread'], hace: ['Muchas criaturas pequeñas, vida y protección', 'Many small creatures, healing, protection'], adj: 'vigilancia' },
  azul: { m: 'A', es: 'el mar', en: 'the sea', pal: ['Agua, cielo, viajes, preguntas, libros, sueño', 'Water, sky, travel, questions, books, sleep'], hace: ['Robar cartas, volar, devolver criaturas a la mano', 'Drawing cards, flying, bouncing creatures'], adj: 'vuela' },
  negro: { m: 'N', es: 'la noche', en: 'the night', pal: ['Muerte, hambre, deudas, robos, miedo', 'Death, hunger, debts, theft, fear'], hace: ['Destruir, robarle al otro, regresar del cementerio', 'Destroying, stealing, returning from the graveyard'], adj: 'amedrentar' },
  rojo: { m: 'R', es: 'el fuego', en: 'the fire', pal: ['Rabia, amor, música, fiestas, guerra', 'Anger, love, music, parties, war'], hace: ['Daño, prisa y riesgo', 'Damage, haste, risk'], adj: 'daña primero' },
  verde: { m: 'V', es: 'el campo', en: 'the country', pal: ['Animales, plantas, comida, crecer', 'Animals, plants, food, growing'], hace: ['Criaturas grandes que crecen y devoran a las demás', 'Big creatures that grow and devour the rest'], adj: 'arrolla' },
}
const estantes = [
  ...Object.entries(mundos).map(([k, m]) => ({ k, m: m.m, n: [m.es, m.es], d: [m.pal[0] + '.', `${m.en[0].toUpperCase() + m.en.slice(1)}. ${m.pal[1]}.`] })),
  { k: 'cosas', n: ['las cosas', 'las cosas'], d: ['Objetos que se compran con maná de cualquier color y se quedan en la mesa, o en la mano de alguien.', 'Things. Any color of mana buys them, and they stay on the table or in somebody’s hand.'] },
  { k: 'lugares', n: ['los lugares', 'los lugares'], d: ['De aquí sale el maná. Se va a uno por turno, y el baño sirve para todo.', 'Places. This is where mana comes from. You go to one each turn, and the bathroom gives any color.'] },
  { k: 'fichas', n: ['los acompañantes', 'los acompañantes'], d: ['No están en ningún mazo. Los traen la campana, la madre, la cigüeña y la bruja.', 'The ones who come with others. They are in no deck: the bell, the mother, the stork and the witch bring them.'] },
]
let estante = null
function ensena(k) {
  const e = estantes.find(x => x.k === k); estante = k
  for (const b of $('#estantes').children) b.setAttribute('aria-pressed', b.dataset.k === k)
  $('#lema').replaceChildren(...dos(...e.d))
  pasa.disconnect(); cerca.clear(); document.querySelectorAll('#mano .carta').forEach(x => pasa.observe(x))
  $('#rejilla').replaceChildren(...cartas.filter(c => c.estante === k).map(c => enlace(c)))
  document.querySelectorAll('#rejilla .carta').forEach(x => { ajusta(x); pasa.observe(x) })
}
for (const e of estantes) $('#estantes').append(h('button', { type: 'button', 'data-k': e.k, lang: 'es', onclick: () => ensena(e.k) }, e.m ? mana(e.m) : null, e.n[0]))
for (const s of ['#cuantas', '#how-many']) $(s).textContent = cartas.length

// ---------------------------------------------------------------- an open card

// The three grammar cards have no shelf: they are in the rulebook, and come last here.
const dialogo = $('#abierta'), orden = [...estantes.map(e => e.k), 'gramática'].flatMap(k => cartas.filter(c => c.estante === k))
let actual = null, desdeAqui = false, arrastra = null

function abre(c, historia = 'pushState') {
  const nueva = !dialogo.open, sentido = actual && !nueva ? Math.sign(orden.indexOf(c) - orden.indexOf(actual)) : 0
  actual = c; document.title = `${c.titulo} · Baraja`
  if (historia) { if (nueva) desdeAqui = historia === 'pushState'; history[nueva ? historia : 'replaceState']({ carta: c.lema }, '', RAIZ + c.ruta + '/') }
  const k = carta(c, true), q = k.querySelector('.cuadro')
  $('#cartaza').replaceChildren(k); if (sentido) k.classList.add(sentido > 0 ? 'entra-d' : 'entra-i')
  $('#ficha').replaceChildren(...ficha(c))
  if (nueva) { dialogo.showModal(); dialogo.focus() }
  dialogo.scrollTop = 0; ajusta(k); carga(q)
  // A verb makes its gesture broadly, so that it can be read.
  c.tipo === 'Verbo' ? anima(q, 1.25, 3000) : anima(q)
  // Its neighbors are ready by the time they are wanted.
  for (const d of [1, -1]) for (const l of ['fondo', 'figura']) new Image().src = `${COSAS}arte/${vecina(d).ruta}-${l}.avif`
}
const vecina = d => orden[(orden.indexOf(actual) + d + orden.length) % orden.length]
function cierra() {
  dialogo.close(); document.title = 'Baraja'; actual = null; if (hay) speechSynthesis.cancel()
  if (desdeAqui) { desdeAqui = false; history.back() } else history.replaceState(null, '', RAIZ)
}
function ficha(c) {
  const suena = (t, en, x) => hay ? h('button.boton.suena', { type: 'button', onclick: () => di(x) }, svg('voz', 'icono'), ...dos(t, en)) : null
  const n = es() ? c.rango.toLocaleString('es') : c.rango.toLocaleString('en')
  return [
    h('h2', { lang: 'es' }, c.titulo), h('p.significa', { lang: 'en' }, c.en),
    c.formas.length ? h('div.formas', { lang: 'es' }, c.formas.map(f => h('button', { type: 'button', onclick: () => di(f.replace('…', '')) }, f))) : null,
    h('div.botones', {}, suena('La palabra', 'The word', c.formas[0]?.includes(' ') ? c.formas[0] : c.lema), suena('La regla', 'The rule', c.regla.es), c.sabor.es ? suena('La cita', 'The quotation', c.sabor.es) : null),
    h('p.pista', {}, dos('Toca el texto de la carta para verlo en inglés.', 'Tap the text on the card to read it in English.')),
    c.sabor.contexto ? h('p.historia', {}, dos(c.historia ?? c.sabor.contexto, c.sabor.contexto)) : null,
    h('p.datos', {}, dos(c.rango > 50000 ? 'No está entre las 50.000 palabras más oídas en el cine y la tele.' : `Es la palabra n.º ${n} de las más oídas en el cine y la tele.`, c.rango > 50000 ? 'Not among the 50,000 words most heard in films and television.' : `No. ${n} among the words most heard in films and television.`),
      c.medida != null ? [' ', ...dos(`Robarla ${c.medida < 0 ? 'resta' : 'suma'} ${num(Math.abs(c.medida))} puntos a tus posibilidades de ganar.`, `Drawing it ${c.medida < 0 ? 'takes' : 'adds'} ${num(Math.abs(c.medida))} points ${c.medida < 0 ? 'from' : 'to'} your chance of winning.`)] : null),
    h('div.botones', {},
      h('button.boton.llano', { type: 'button', async onclick(v) {
        const b = v.currentTarget, url = RAIZ + c.ruta + '/'
        if (navigator.share && !raton) return void navigator.share({ title: c.titulo + ' · Baraja', url }).catch(() => {})
        await navigator.clipboard.writeText(url); b.replaceChildren(...dos('Enlace copiado', 'Link copied')) } }, dos('Enviar esta carta', 'Send this card')),
      pide && !raton && !conMovimiento && !quieto ? h('button.boton.llano', { type: 'button', async onclick(v) { const b = v.currentTarget; if (await pide.call(DeviceOrientationEvent) === 'granted') { conMovimiento = true; addEventListener('deviceorientation', gira) } b.remove() } }, dos('Mover con el móvil', 'Move it with the phone')) : null),
  ].filter(Boolean)
}
const num = x => es() ? x.toFixed(1).replace('.', ',') : x.toFixed(1)

$('.antes').onclick = () => abre(vecina(-1)); $('.luego').onclick = () => abre(vecina(1)); $('.cierra').onclick = cierra
dialogo.addEventListener('cancel', v => { v.preventDefault(); cierra() })
dialogo.addEventListener('click', v => { if (v.target === dialogo || v.target.classList.contains('escena')) cierra() })
addEventListener('keydown', v => { if (!dialogo.open) return; const d = { ArrowRight: 1, ArrowLeft: -1 }[v.key]; if (d) { v.preventDefault(); abre(vecina(d)) } })
addEventListener('popstate', () => { const c = deLaDireccion(); if (c) abre(c, null); else if (dialogo.open) { dialogo.close(); document.title = 'Baraja'; actual = null; desdeAqui = false } })
const deLaDireccion = () => { const r = decodeURI(location.pathname).split('/').filter(Boolean).pop(); return location.href.startsWith(RAIZ) && location.href.slice(RAIZ.length) && cartas.find(c => c.ruta === r) }

// The open card leans under the pointer. Under a finger it leans as it is dragged, and a longer drag turns to the next card.
{
  const z = $('#cartaza'), k = () => z.querySelector('.carta')
  z.addEventListener('pointermove', v => {
    if (quieto || !k()) return
    if (v.pointerType === 'mouse' || arrastra) anima(k().querySelector('.cuadro'))
    if (v.pointerType === 'mouse') { const r = z.getBoundingClientRect(); inclina(k(), (v.clientX - r.left) / r.width * 2 - 1, (v.clientY - r.top) / r.height * 2 - 1) }
    else if (arrastra) { const dx = v.clientX - arrastra.x, dy = v.clientY - arrastra.y; inclina(k(), Math.max(-1, Math.min(1, dx / 90)), Math.max(-1, Math.min(1, dy / 120))); k().style.translate = `${dx * 0.45}px 0` }
  })
  z.addEventListener('pointerleave', v => { if (v.pointerType === 'mouse' && k()) inclina(k(), 0, 0) })
  z.addEventListener('pointerdown', v => { if (v.pointerType !== 'mouse') { arrastra = { x: v.clientX, y: v.clientY }; k().classList.add('arrastrada'); anima(k().querySelector('.cuadro')) } })
  const suelta = v => {
    if (!arrastra) return
    const dx = v.type === 'pointerup' ? v.clientX - arrastra.x : 0; arrastra = null
    k().classList.remove('arrastrada')
    if (Math.abs(dx) > 70) return abre(vecina(dx < 0 ? 1 : -1))
    k().style.translate = ''; inclina(k(), gx, gy)
  }
  z.addEventListener('pointerup', suelta); z.addEventListener('pointercancel', suelta)
}

// ---------------------------------------------------------------- the rulebook

const oficios = [
  ['mar', 'Lugar', 'Place', 'Voy al mar.', 'Da maná.', 'Gives mana.', 'land'],
  ['loba', 'Criatura', 'Creature', 'Viene una loba.', 'Ataca y bloquea.', 'Attacks and blocks.', 'creature'],
  ['espada', 'Objeto', 'Thing', 'La niña tiene una espada.', 'Alguien la lleva. En este caso, la niña.', 'Somebody carries it. Here, the little girl.', 'artifact'],
  ['hambre', 'Idea', 'Idea', 'La loba tiene hambre.', 'No se toca, pero se nota.', 'You can’t touch it, but you notice it.', 'enchantment'],
  ['morder', 'Verbo', 'Verb', 'La loba muerde al caballero.', 'Alguien se lo hace a alguien.', 'Somebody does it to somebody.', 'sorcery'],
  ['azul', 'Adjetivo con ser', 'Adjective with ser', 'El perro es azul.', 'Para siempre. Y además vuela.', 'For good. It also flies.', 'aura'],
  ['loco', 'Adjetivo con estar', 'Adjective with estar', 'El caballero está loco.', 'Se le pasa al acabar el turno.', 'It wears off when the turn ends.', 'instant'],
  ['nunca', 'Adverbio', 'Adverb', 'El toro nunca ataca ni bloquea.', 'Pobre toro.', 'Poor bull.', 'aura'],
  ['adiós', 'Interjección', 'Interjection', '¡Adiós, caballero!', 'Se suelta en cualquier momento, también en el turno del otro.', 'Say it at any time, even on your rival’s turn.', 'instant'],
  ['dónde', 'Pregunta', 'Question', '¿Dónde está la playa?', 'Si entiendes la respuesta, la playa es tuya.', 'Understand the answer and the beach is yours.', 'tutor'],
]
$('#oficios').append(...oficios.map(([l, t, te, f, e, en, magic]) => enlace(por[l], h('div.oficio', {}, cuadro(por[l]), h('div', {},
  h('h4', {}, dos(t, te), h('small.en', {}, ` ${magic} in Magic`)), h('p.ejemplo', { lang: 'es' }, f), h('p', {}, dos(e, en)))))))

$('#mundos').append(...Object.entries(mundos).map(([k, m]) => h('section.mundo', { 'data-color': k },
  mana(m.m), h('h3', { lang: 'es' }, m.es), h('p.traduce.en', {}, m.en), h('p', {}, dos(m.pal[0] + '.', m.pal[1] + '.')), h('p.hace', {}, dos(m.hace[0] + '.', m.hace[1] + '.')),
  enlace(por[k], h('div.adjetivo', {}, cuadro(por[k]), h('p', { lang: 'es' }, h('b', {}, k), ' ', h('i', {}, m.adj)))))))

$('#gramatica').append(...[
  ['dos', ['Vienen ', 'dos', ' perros.'], 'Pagas el doble y 3 más, y pasa dos veces. También vale con verbos: la loba muerde dos veces.', 'You pay double and 3 more, and it happens twice. It works with verbs too: the she-wolf bites twice.'],
  ['siempre', ['La loba ', 'siempre', ' muerde al caballero.'], 'El verbo se repite cada turno. Cuando el caballero se acaba, la loba busca a otro.', 'The verb repeats every turn. When she runs out of knight, the she-wolf finds somebody else.'],
  ['si', ['', 'Si', ' el caballero ataca, la loba lo muerde.'], 'La frase espera. Si el caballero ataca, pasa lo prometido y robas una carta.', 'The sentence waits. If the knight attacks, the promise is kept and you draw a card.'],
].map(([l, [a, b, c], e, en]) => h('div', {}, enlace(por[l]), h('p.ejemplo', { lang: 'es' }, a, h('mark', {}, b), c), h('p', {}, dos(e, en)))))

const retos = [
  { a: 'La loba y el perro', o: ['muerde', 'muerden'], b: 'al gigante.', bien: 1, si: ['Muerden los dos: cinco de daño. El gigante cae cuan largo es.', 'Both bite: five damage. The giant comes down, all of him.'], no: ['«Muerde» es de uno solo, y aquí muerden dos.', '“Muerde” is one biter, and here there are two.'] },
  { a: 'El caballero', o: ['es', 'está'], b: 'muerto.', bien: 1, si: ['Pues ya está. Muerto, pero con «estar»: así de optimista es el español.', 'And so he is. Dead takes “estar”, the verb for passing states: Spanish is an optimist.'], no: ['Con «es» no. Se está muerto, aunque sea para rato.', 'Not with “es”. In Spanish being dead is a state, however long it lasts.'] },
  { a: 'La abuela es', o: ['rojo', 'roja'], b: '.', bien: 1, si: ['Obtiene +1/+1 y daña primero. Cuidado con la abuela.', 'She gets +1/+1 and has first strike. Watch out for the grandmother.'], no: ['«Rojo» no concuerda con «la abuela».', '“Rojo” is masculine, and “la abuela” isn’t.'] },
  { a: 'Si la bruja ataca, el oso', o: ['lo', 'la'], b: 'muerde.', bien: 1, si: ['Cuatro de daño, en cuanto a la bruja se le ocurra atacar.', 'Four damage, as soon as the witch thinks of attacking.'], no: ['Con «lo», el oso muerde a otro. La bruja es «la».', 'With “lo” the bear bites somebody else. The witch is “la”.'] },
]
function reta(i) {
  const r = retos[i % retos.length], sale = h('p.sale', { 'aria-live': 'polite' }), hueco = h('span.hueco', {}, r.o.map((t, j) => h('button', { type: 'button', onclick(v) {
    const bien = j === r.bien
    sale.replaceChildren(...dos(...(bien ? r.si : r.no)))
    v.currentTarget.classList.add(bien ? 'bien' : 'mal')
    if (!bien) return
    hueco.replaceChildren(h('b', {}, t)); di(`${r.a} ${t} ${r.b}`)
    sale.append(' ', h('button.boton', { type: 'button', onclick: () => { reta(i + 1); $('#elige button').focus({ preventScroll: true }) } }, dos('Otra', 'Another')))
  } }, t)))
  $('#elige').replaceChildren(h('p.reto', { lang: 'es' }, r.a + ' ', hueco, r.b === '.' ? '.' : ' ' + r.b), sale)
}
// A question, four cards, and clues that fit only one of them, in the game's own words.
const acertijos = [
  { q: '¿Quién ataca?', p: 'Se dice «el», no «la». Es más fuerte que la loba.', en: 'You say “el”, not “la”. It’s stronger than the she-wolf.', c: ['gato', 'loba', 'oso', 'gaviota'], b: 'oso', si: ['El oso. Queda girado y no se endereza en su próximo turno.', 'The bear. It’s tapped and won’t untap on its next turn.'] },
  { q: '¿Qué tienes?', p: 'Vuela. No es de color rojo.', en: 'It flies. Its color isn’t red.', c: ['dragón', 'murciélago', 'bruja', 'bailaora'], b: 'murciélago', si: ['El murciélago. Tu rival lo descarta, y tú robas una carta.', 'The bat. Your rival discards it, and you draw a card.'] },
]
function acierta(i) {
  const a = acertijos[i % acertijos.length], sale = h('p.sale', { 'aria-live': 'polite' })
  $('#acertijo').replaceChildren(h('p.reto', { lang: 'es' }, a.q), h('p.pistas', { lang: 'es' }, a.p),
    h('div.cuatro', {}, a.c.map(l => h('button', { type: 'button', lang: 'es', onclick(v) {
      const e = v.currentTarget, bien = l === a.b
      e.classList.add(bien ? 'bien' : 'mal'); if (bien) anima(e.querySelector('.cuadro'))
      sale.replaceChildren(...(bien ? [...dos(...a.si), ' ', h('button.boton', { type: 'button', onclick: () => acierta(i + 1) }, dos('Otra', 'Another'))] : dos('No, lee otra vez las pistas.', 'No. ' + a.en)))
    } }, cuadro(por[l]), por[l].titulo))), sale)
}
$('#gastada').onclick = v => { const b = v.currentTarget, x = b.getAttribute('aria-pressed') === 'true'; b.setAttribute('aria-pressed', !x); if (!x) di(b.textContent) }
$('#olvido').append(...[['Recién aprendida', 'Just learned'], ['Hace un mes', 'A month ago'], ['Ay', 'Oh dear'], ['¿Cómo se decía?', 'What was it again?']].map((t, i) =>
  h('figure', {}, h('img', { src: `${COSAS}enlace/olvido-${i}.jpg`, alt: '', width: 600, height: 450, loading: 'lazy' }), h('figcaption', {}, dos(...t)))))

// The measured cards: one row for each rarity, every card a face at the points it adds, stacked where they would overlap.
function dibuja() {
  const g = $('#enjambre'), W = g.clientWidth, d = W < 560 ? 23 : 32, x0 = -5, x1 = 18, izq = d / 2 + 2, der = W < 560 ? 50 : izq, X = v => izq + (v - x0) / (x1 - x0) * (W - izq - der)
  g.style.setProperty('--d', d + 'px')
  const filas = ['común', 'infrecuente', 'rara', 'mítica'].map(r => {
    const cs = cartas.filter(c => c.medida != null && c.rareza === r).sort((a, b) => a.medida - b.medida), puestas = []
    for (const c of cs) {
      const x = X(c.medida), cercanas = puestas.filter(p => Math.abs(p.x - x) < d + 1)
      const libres = [0, ...cercanas.flatMap(p => { const s = Math.sqrt((d + 1.5) ** 2 - (p.x - x) ** 2); return [p.y + s, p.y - s] })].filter(y => cercanas.every(p => Math.hypot(p.x - x, p.y - y) > d + 1)).sort((a, b) => Math.abs(a) - Math.abs(b))
      puestas.push({ c, x, y: libres[0] })
    }
    const arriba = Math.min(...puestas.map(p => p.y)) - d / 2, abajo = Math.max(...puestas.map(p => p.y)) + d / 2, media = cs.reduce((s, c) => s + c.medida, 0) / cs.length
    const palabra = { 'común': ['Comunes', 'Common'], infrecuente: ['Infrecuentes', 'Uncommon'], rara: ['Raras', 'Rare'], 'mítica': ['Míticas', 'Mythic'] }[r]
    return h('div.fila', { style: `height:${abajo - arriba}px` },
      h('p.quien', {}, dos(...palabra), h('span.media', {}, dos(`media ${num(media)}`, `mean ${num(media)}`))),
      h('i.raya', { style: `left:${X(media)}px` }),
      // The two ends of each row are named.
      [puestas[0], puestas.at(-1)].map((p, i) => {
        const cabe = i || p.x > 90, y = p.y - arriba
        return h('span.nombre' + (cabe ? (i ? '' : '.izq') : '.encima'), { lang: 'es', style: cabe ? `left:${p.x + (i ? 1 : -1) * (d / 2 + 5)}px;top:${y}px` : `left:${p.x}px;top:${y - d / 2 - 3}px` }, p.c.titulo)
      }),
      puestas.map(p => h('button.cara', { type: 'button', 'data-color': p.c.color, 'aria-label': `${p.c.titulo}: ${num(p.c.medida)}`,
        style: `left:${p.x}px;top:${p.y - arriba}px;background-position:${(p.c.numero - 1) % 10 / 9 * 100}% ${Math.floor((p.c.numero - 1) / 10) / (Math.ceil(cartas.length / 10) - 1) * 100}%`,
        onclick: () => abre(p.c), onpointerenter: v => globo(v.currentTarget, p.c), onfocus: v => globo(v.currentTarget, p.c), onpointerleave: () => globo(), onblur: () => globo() })))
  })
  g.replaceChildren(h('div.reticula', { 'aria-hidden': 'true' }, [-5, 0, 5, 10, 15].map(v => h('i', { style: `left:${X(v)}px`, class: v ? null : 'cero' }, h('span', {}, (v > 0 ? '+' : v < 0 ? '−' : '') + Math.abs(v))))), ...filas)
}
function globo(e, c) {
  const g = $('#globo'); g.hidden = !e; if (!e) return
  g.replaceChildren(h('b', { lang: 'es' }, c.titulo), ` ${c.medida < 0 ? '−' : '+'}${num(Math.abs(c.medida))} ± ${num(c.error)}`)
  const r = e.getBoundingClientRect(); g.style.left = Math.max(70, Math.min(innerWidth - 70, r.left + r.width / 2)) + 'px'; g.style.top = r.top - 8 + 'px'
}
function tabla() {
  $('#tabla').replaceChildren(h('table', {}, h('thead', {}, h('tr', {}, [['Carta', 'Card'], ['Coste', 'Cost'], ['Rareza', 'Rarity'], ['Puntos', 'Points']].map(t => h('th', {}, dos(...t))))),
    h('tbody', {}, cartas.filter(c => c.medida != null).sort((a, b) => b.medida - a.medida).map(c => h('tr', {}, h('td', { lang: 'es' }, c.titulo), h('td', {}, h('span.coste', { 'aria-label': c.coste }, coste(c))), h('td', { lang: 'es' }, c.rareza), h('td', {}, `${num(c.medida)} ± ${num(c.error)}`))))))
}
let ancho = 0
new ResizeObserver(() => { const w = $('#enjambre').clientWidth; if (w !== ancho) { ancho = w; requestAnimationFrame(dibuja) } }).observe($('#enjambre'))

$('.idioma').onclick = () => {
  html.lang = es() ? 'en' : 'es'; try { localStorage.idioma = html.lang } catch {}
  dibuja(); tabla(); if (actual) $('#ficha').replaceChildren(...ficha(actual))
}
$('.marca').onclick = v => { v.preventDefault(); scrollTo({ top: 0, behavior: quieto ? 'auto' : 'smooth' }) }

await document.fonts.ready
pon(0); ensena('blanco'); reta(0); acierta(0); tabla()
document.querySelectorAll('#gramatica .carta').forEach(k => { ajusta(k); pasa.observe(k) })
{ const c = deLaDireccion(); if (c) abre(c, 'replaceState') }
