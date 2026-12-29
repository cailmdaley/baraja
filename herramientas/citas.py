#!/usr/bin/env python3
"""Public-domain Spanish quotation library for Baraja.

  citas.py baja [id ...]            download works from Datos/biblioteca.json into .cache/biblioteca/
  citas.py busca <palabra> [forma…] search for short, clear, memorable passages
  citas.py revisa                   verify quotes in Datos/citas.json and Sources/Baraja/Cartas/
"""
import collections
import html
import json
import math
import pathlib
import re
import sys
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request

RAIZ = pathlib.Path(__file__).resolve().parent.parent
BIBLIOTECA = RAIZ / "Datos/biblioteca.json"
FRECUENCIA = RAIZ / "Datos/frecuencia.txt"
CITAS = RAIZ / "Datos/citas.json"
CARTAS = RAIZ / "Sources/Baraja/Cartas"
CACHE = RAIZ / ".cache/biblioteca"

UA = "Baraja/1.0 (https://github.com/cdaley/baraja; educational Spanish card game) python-urllib"

LATAM = {
    "Argentina", "Bolivia", "Chile", "Colombia", "Costa Rica", "Cuba",
    "Ecuador", "El Salvador", "Guatemala", "Honduras", "México", "Nicaragua",
    "Panamá", "Paraguay", "Perú", "Puerto Rico", "República Dominicana",
    "Uruguay", "Venezuela",
}

ACENTOS = str.maketrans("áéíóúàèìòùâêîôûäëïöü", "aeiouaeiouaeiouaeiou")


def cargar_biblioteca():
    return json.loads(BIBLIOTECA.read_text(encoding="utf-8"))


def fetch(url, timeout=30, retries=4):
    for intento in range(retries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=timeout) as r:
                return r.read()
        except urllib.error.HTTPError as e:
            if e.code in (429, 500, 502, 503, 504) and intento < retries - 1:
                espera = float(e.headers.get("Retry-After", 2 * (intento + 1)))
                time.sleep(min(espera, 15))
                continue
            raise
        except (urllib.error.URLError, TimeoutError, OSError):
            if intento < retries - 1:
                time.sleep(2 * (intento + 1))
                continue
            raise


def limpiar_gutenberg(texto):
    texto = texto.lstrip("\ufeff").replace("\r\n", "\n").replace("\r", "\n")
    m = re.search(r"\*\*\*\s*START OF (?:THE|THIS) PROJECT GUTENBERG EBOOK[^\n]*\*\*\*", texto, re.I)
    if m:
        texto = texto[m.end():]
    m = re.search(
        r"(?:\*\*\*\s*END OF (?:THE|THIS) PROJECT GUTENBERG EBOOK|End of (?:the )?Project Gutenberg)",
        texto,
        re.I,
    )
    if m:
        texto = texto[:m.start()]
    return re.sub(r"\n{3,}", "\n\n", texto).strip() + "\n"


def html_a_texto(h):
    # Drop chrome, scripts, styles, navigation headers, footnote markers, TOC, edit links
    h = re.sub(r"<(script|style)[^>]*>.*?</\1>", "", h, flags=re.S | re.I)
    h = re.sub(r'<div[^>]*class="[^"]*(?:toc|navbox|ambox|mw-editsection|printfooter|catlinks|ws-noexport|headertemplate|footertemplate|noprint)[^"]*"[^>]*>.*?</div>', "", h, flags=re.S | re.I)
    h = re.sub(r'<table[^>]*class="[^"]*(?:ambox|navbox|headertemplate|footertemplate|noprint|ws-noexport)[^"]*"[^>]*>.*?</table>', "", h, flags=re.S | re.I)
    h = re.sub(r'<span[^>]*class="[^"]*(?:mw-editsection|pagenum|ws-pagenum)[^"]*"[^>]*>.*?</span>', "", h, flags=re.S | re.I)
    h = re.sub(r"<sup[^>]*>.*?</sup>", "", h, flags=re.S | re.I)
    h = re.sub(r"<(br|p|div|li|dd|dt|tr|h[1-6]|blockquote)[^>]*>", "\n", h, flags=re.I)
    h = re.sub(r"<[^>]+>", "", h)
    t = html.unescape(h).replace("\xa0", " ")
    lineas = [re.sub(r"[ \t]+", " ", l).strip() for l in t.splitlines()]
    # Drop Wikisource navigation chrome lines at top/bottom
    limpias = []
    for l in lineas:
        if re.match(r"^(?:←|→|Descargar como|metadatos\.|Esta página contiene texto disponible|Ir a la navegación|Ir a la búsqueda)", l):
            continue
        limpias.append(l)
    return re.sub(r"\n{3,}", "\n\n", "\n".join(limpias)).strip()


def wikitext_a_texto(w):
    w = re.sub(r"<!--.*?-->", "", w, flags=re.S)
    w = re.sub(r"<ref[^>]*>.*?</ref>", "", w, flags=re.S | re.I)
    w = re.sub(r"<ref[^>]*/\s*>", "", w, flags=re.I)
    w = re.sub(r"\[\[(?:Categoría|Category|Archivo|File|Imagen|Image):[^\]]+\]\]", "", w, flags=re.I)
    # Unwrap content templates (e.g. {{bc|...}} block-center) and strip metadata templates
    wrapper = re.compile(
        r"\{\{\s*(?:bc|c|centrar|centrado|bloque centrado|versos|poema|sangría|verso|pequeño|versalita|cursiva|diálogo)\s*\|([^{}]*)\}\}",
        re.I | re.S,
    )
    for _ in range(8):
        nuevo = wrapper.sub(r"\1", w)
        nuevo = re.sub(r"\{\{[^{}]*\}\}", "", nuevo)
        if nuevo == w:
            break
        w = nuevo
    w = re.sub(r"\[\[(?:[^|\]]*\|)?([^\]]+)\]\]", r"\1", w)
    w = re.sub(r"\[https?://\S+\s+([^\]]+)\]", r"\1", w)
    w = re.sub(r"\[https?://\S+\]", "", w)
    w = re.sub(r"</?(?:poem|center|div|span|small|big|font|blockquote|p|br|b|i|u|s|em|strong|noinclude|includeonly)[^>]*>", "\n", w, flags=re.I)
    w = re.sub(r"'{2,5}", "", w)
    w = re.sub(r"^=+\s*(.*?)\s*=+$", r"\n## \1", w, flags=re.M)
    w = re.sub(r"^\*+\s*", "", w, flags=re.M)
    w = html.unescape(w).replace("\xa0", " ")
    lineas = [re.sub(r"[ \t]+", " ", l).strip() for l in w.splitlines()]
    return re.sub(r"\n{3,}", "\n\n", "\n".join(lineas)).strip()


def wiki_api(host, params):
    url = f"https://{host}/w/api.php?" + urllib.parse.urlencode({**params, "format": "json"})
    return json.loads(fetch(url).decode("utf-8"))


def bajar_mediawiki(url):
    p = urllib.parse.urlparse(url)
    host = p.netloc
    titulo = urllib.parse.unquote(p.path.split("/wiki/", 1)[1]).replace("_", " ")

    d = wiki_api(host, {"action": "parse", "page": titulo, "redirects": 1, "prop": "text|links"})
    titulo_real = d["parse"]["title"]
    texto = html_a_texto(d["parse"]["text"]["*"])
    enlaces = [x["*"] for x in d["parse"].get("links", []) if x.get("ns") == 0 and x.get("exists") is not None]

    # Decide which linked pages belong to this work if this is an index or Author page
    subpaginas = []
    if host == "es.wikiquote.org":
        if titulo_real == "Refranes en español":
            subpaginas = [e for e in enlaces if e.startswith("Refranes en español (") or e == "Refranes que comienzan con la preposición A"]
    elif titulo_real.startswith("Autor:"):
        ignorar = {"enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto",
                   "septiembre", "octubre", "noviembre", "diciembre", "Editorial Claridad", "Los Poetas"}
        subpaginas = [e for e in enlaces if e not in ignorar and not e.startswith(("Portal:", "Autor:"))]
    else:
        hijos = [e for e in enlaces if e.startswith(titulo_real + "/") and not e.endswith("/Introducción/") and "Soluciones" not in e]
        if hijos:
            subpaginas = hijos
        elif (len(re.sub(r"\.{3,}", "", texto)) < 7000 or titulo_real == "El romancero viejo") and len(enlaces) >= 3:
            # Book index page linking directly to individual poems or stories
            ignorar_sub = {titulo_real, titulo_real.split(" (")[0]}
            subpaginas = [e for e in enlaces if e not in ignorar_sub and not any(x in e for x in ("Editorial", "Imprenta", "Wikisource", "Prólogo"))]

    if not subpaginas:
        return texto + "\n"

    # Fetch subpages in batches via revisions; fall back to action=parse when <pages> transclusion is used
    subpaginas = list(dict.fromkeys(subpaginas))[:120]
    partes = []
    para_parse = []
    for i in range(0, len(subpaginas), 30):
        lote = subpaginas[i:i + 30]
        q = wiki_api(host, {
            "action": "query",
            "titles": "|".join(lote),
            "redirects": 1,
            "prop": "revisions",
            "rvprop": "content",
            "rvslots": "main",
        })
        mapa = {}
        for info in q["query"]["pages"].values():
            if "missing" not in info and "revisions" in info:
                mapa[info["title"]] = info["revisions"][0]["slots"]["main"]["*"]
        redirs = {r["from"]: r["to"] for r in q["query"].get("redirects", [])}
        for sub in lote:
            destino = redirs.get(sub, sub)
            raw = mapa.get(destino, "")
            if not raw:
                continue
            if "<pages" in raw or "<page " in raw:
                para_parse.append(destino)
            else:
                limpio = wikitext_a_texto(raw)
                if len(limpio) >= 40:
                    partes.append(f"## {sub}\n\n{limpio}")
        time.sleep(0.25)

    for sub in para_parse:
        try:
            dp = wiki_api(host, {"action": "parse", "page": sub, "redirects": 1, "prop": "text"})
            limpio = html_a_texto(dp["parse"]["text"]["*"])
            if len(limpio) >= 40:
                partes.append(f"## {sub}\n\n{limpio}")
        except Exception as e:
            print(f"  aviso: no se pudo leer subpágina {sub}: {e}", file=sys.stderr)
        time.sleep(0.25)

    return ("\n\n".join(partes) if partes else texto) + "\n"


def bajar_obra(obra):
    url = obra["url"]
    if "wikisource.org/wiki/" in url or "wikiquote.org/wiki/" in url:
        return bajar_mediawiki(url)
    crudo = fetch(url, timeout=45)
    try:
        texto = crudo.decode("utf-8")
    except UnicodeDecodeError:
        texto = crudo.decode("latin-1")
    if "gutenberg.org" in url:
        return limpiar_gutenberg(texto)
    texto = texto.lstrip("\ufeff").replace("\r\n", "\n").replace("\r", "\n").replace("\f", "\n\n")
    texto = re.sub(r"([a-záéíóúüñÁÉÍÓÚÜÑ])-[ \t]*\n+[ \t]*([a-záéíóúüñ])", r"\1\2", texto)
    return re.sub(r"\n{3,}", "\n\n", texto).strip() + "\n"


def cmd_baja(args):
    CACHE.mkdir(parents=True, exist_ok=True)
    forzar = "--force" in args
    filtro = {a for a in args if not a.startswith("-")}
    obras = cargar_biblioteca()
    ok = errores = 0
    for obra in obras:
        oid = obra["id"]
        if filtro and oid not in filtro:
            continue
        destino = CACHE / f"{oid}.txt"
        if destino.exists() and destino.stat().st_size > 100 and not forzar:
            ok += 1
            continue
        try:
            texto = bajar_obra(obra)
            destino.write_text(texto, encoding="utf-8")
            print(f"OK  {oid:<28} {len(texto):>8,} chars")
            ok += 1
        except Exception as e:
            print(f"ERR {oid:<28} {e}", file=sys.stderr)
            errores += 1
    print(f"Descargadas: {ok} obras ({errores} errores)")
    if errores:
        sys.exit(1)


def cargar_frecuencia():
    rangos = {}
    with open(FRECUENCIA, encoding="utf-8") as f:
        for i, linea in enumerate(f, 1):
            w = linea.split(" ", 1)[0].lower()
            if w not in rangos:
                rangos[w] = i
    return rangos


def extraer_pasajes(texto):
    """Yield (linea_num, seccion, pasaje) of complete sentences, lines, and short couplets."""
    lineas = texto.splitlines()
    seccion = ""
    par = []
    par_inicio = 1

    def emitir_parrafo(bloque, inicio, sec):
        if not bloque:
            return
        # Check if verse or proverb list (most lines short)
        cortas = sum(1 for l in bloque if len(l) <= 72)
        es_verso = len(bloque) >= 2 and cortas / len(bloque) >= 0.75
        if es_verso:
            for j, l in enumerate(bloque):
                if 10 <= len(l) <= 110:
                    yield inicio + j, sec, l
            for j in range(len(bloque) - 1):
                par2 = f"{bloque[j]} / {bloque[j + 1]}"
                if 15 <= len(par2) <= 110:
                    yield inicio + j, sec, par2
            return
        unido = re.sub(r"\s+", " ", " ".join(bloque)).strip()
        # Split into sentences keeping terminal punctuation
        oraciones = re.split(r"(?<=[.!?…»\"])\s+(?=[A-ZÁÉÍÓÚÑ¡¿—«\"])", unido)
        for o in oraciones:
            o = o.strip()
            if 10 <= len(o) <= 110:
                yield inicio, sec, o

    for idx, raw in enumerate(lineas, 1):
        l = raw.strip()
        if l.startswith("## "):
            yield from emitir_parrafo(par, par_inicio, seccion)
            par = []
            seccion = l[3:].strip()
            continue
        if not l:
            yield from emitir_parrafo(par, par_inicio, seccion)
            par = []
            continue
        if not par:
            par_inicio = idx
        par.append(l)
    yield from emitir_parrafo(par, par_inicio, seccion)


def cmd_busca(args):
    limite = 25
    formas = []
    i = 0
    while i < len(args):
        if args[i] in ("-n", "--limit") and i + 1 < len(args):
            limite = int(args[i + 1])
            i += 2
        else:
            formas.append(args[i])
            i += 1
    if not formas:
        print("Uso: citas.py busca <palabra> [forma ...]", file=sys.stderr)
        sys.exit(2)

    rangos = cargar_frecuencia()
    patron = re.compile(r"\b(?:" + "|".join(re.escape(f) for f in formas) + r")\b", re.I)
    formas_set = {f.lower() for f in formas}
    obras = cargar_biblioteca()
    resultados = []
    vistos = set()

    for obra in obras:
        ruta = CACHE / f"{obra['id']}.txt"
        if not ruta.exists():
            continue
        texto = ruta.read_text(encoding="utf-8")
        if not patron.search(texto):
            continue
        for num_linea, seccion, pasaje in extraer_pasajes(texto):
            if len(pasaje) > 110 or not patron.search(pasaje):
                continue
            if re.search(r"http|www\.|gutenberg|wikisource|\[\d+\]|\d{3,}|^(?:Versión|Variante|Significado|Referencia|Fuente|Nota|Sinónimo|Véase|Original|Equivalente)\s*:", pasaje, re.I):
                continue
            if pasaje.isupper():
                continue
            clave = normalizar(pasaje)
            if clave in vistos:
                continue
            vistos.add(clave)

            palabras = re.findall(r"[a-zA-ZáéíóúüñÁÉÍÓÚÜÑ]+", pasaje.lower())
            if len(palabras) < 4:
                continue
            otras = [w for w in palabras if w not in formas_set]
            if not otras:
                continue
            # Prefer passages made mostly of common words, with the target word central and complete punctuation
            log_rangos = [math.log10(rangos.get(w, 60000) + 1) for w in otras]
            media_log = sum(log_rangos) / len(log_rangos)
            comunes = sum(1 for w in otras if rangos.get(w, 60000) <= 5000) / len(otras)
            centralidad = min(1.0, 2.5 / len(palabras))
            completa = 0.7 if re.search(r"[.!?…»\"]$", pasaje) else 0.0
            inicio_ok = 0.4 if re.match(r"^[A-ZÁÉÍÓÚÑ¡¿—«\"]", pasaje) else -0.4
            largo_ok = 0.6 if 28 <= len(pasaje) <= 95 else 0.0
            score = comunes * 3.0 - media_log * 0.8 + centralidad * 2.5 + completa + inicio_ok + largo_ok
            resultados.append((score, obra, num_linea, seccion, pasaje))

    resultados.sort(key=lambda x: x[0], reverse=True)
    for score, obra, num_linea, seccion, pasaje in resultados[:limite]:
        loc = f"L{num_linea}" + (f" · {seccion}" if seccion else "")
        anio = obra["año"] if obra["año"] is not None else "trad."
        print(f"[{obra['id']}] {obra['autor']} — {obra['obra']} ({obra['pais']}, {anio}) [{loc}]")
        print(f"  {pasaje}")


def normalizar(s):
    s = re.sub(r"\[\d+\]", "", s)
    s = unicodedata.normalize("NFC", s).lower().translate(ACENTOS)
    s = s.replace("«", '"').replace("»", '"').replace("“", '"').replace("”", '"')
    s = s.replace("‘", "'").replace("’", "'").replace("—", "-").replace("–", "-")
    s = re.sub(r"\s+", " ", s).strip()
    return s


def limpiar_extremos(s):
    return s.strip(" .,;:!?¡¿\"'()-[]/…")


def cita_en_texto(cita, texto_norm):
    # Split on ellipsis (cut marker) or slash (verse line break)
    partes_elipsis = [p for p in re.split(r"(?:\.\.\.|…)", cita) if limpiar_extremos(p)]
    if not partes_elipsis:
        return False
    # Also allow verse lines separated by " / " to match across whitespace
    pos = 0
    for seg in partes_elipsis:
        subsegs = [limpiar_extremos(normalizar(x)) for x in seg.split(" / ") if limpiar_extremos(x)]
        for sub in subsegs:
            # Match ignoring minor punctuation differences around line breaks if exact fails
            idx = texto_norm.find(sub, pos)
            if idx < 0:
                # Try matching with flexible punctuation/whitespace between words
                palabras = re.findall(r"[a-z0-9ñ]+", sub)
                if not palabras:
                    return False
                pat = r"[^\wñ]{0,8}".join(re.escape(p) for p in palabras)
                m = re.search(pat, texto_norm[pos:])
                if not m:
                    return False
                idx = pos + m.start()
                fin = pos + m.end()
            else:
                fin = idx + len(sub)
            if pos > 0 and idx - pos > 800:
                return False
            pos = fin
    return True


def siglo(anio):
    if anio is None:
        return "Tradicional"
    s = (int(anio) - 1) // 100 + 1
    romanos = {12: "XII", 13: "XIII", 14: "XIV", 15: "XV", 16: "XVI",
               17: "XVII", 18: "XVIII", 19: "XIX", 20: "XX"}
    return f"s. {romanos.get(s, str(s))}"


def cmd_revisa():
    obras = {o["id"]: o for o in cargar_biblioteca()}
    textos_norm = {}

    def obtener_texto(oid):
        if oid not in textos_norm:
            ruta = CACHE / f"{oid}.txt"
            textos_norm[oid] = normalizar(ruta.read_text(encoding="utf-8")) if ruta.exists() else None
        return textos_norm[oid]

    citas_dict = json.loads(CITAS.read_text(encoding="utf-8")) if CITAS.exists() else {}
    registros = []
    saltadas = []

    for lema, entrada in sorted(citas_dict.items()):
        registros.append((f"citas.json:{lema}", entrada.get("es", ""), entrada.get("obra")))

    for ruta in sorted(CARTAS.glob("*.json")):
        carta = json.loads(ruta.read_text(encoding="utf-8"))
        lema = carta.get("lema", ruta.stem)
        if lema in citas_dict:
            continue
        sabor = carta.get("sabor", {})
        oid = sabor.get("obra")
        if not oid:
            saltadas.append(lema)
            continue
        registros.append((f"Cartas/{ruta.name}", sabor.get("es", ""), oid))

    fallos = []
    por_autor = collections.Counter()
    por_pais = collections.Counter()
    por_siglo = collections.Counter()
    latam_n = 0

    for etiqueta, es, oid in registros:
        if not oid or oid not in obras:
            fallos.append((etiqueta, oid, "obra desconocida", es))
            continue
        texto = obtener_texto(oid)
        if texto is None:
            fallos.append((etiqueta, oid, "archivo no descargado (.cache/biblioteca)", es))
            continue
        if not cita_en_texto(es, texto):
            fallos.append((etiqueta, oid, "no encontrada en el texto", es))
            continue
        obra = obras[oid]
        por_autor[obra["autor"]] += 1
        por_pais[obra["pais"]] += 1
        por_siglo[siglo(obra["año"])] += 1
        if obra["pais"] in LATAM:
            latam_n += 1

    total = len(registros) - len(fallos)
    print(f"Verificadas: {total}/{len(registros)} citas (omitidas sin obra: {len(saltadas)})")
    if saltadas:
        print("  Sin obra:", ", ".join(saltadas))
    if fallos:
        print("\nERRORES:")
        for etiqueta, oid, motivo, es in fallos:
            print(f"  FAIL {etiqueta} [{oid}] ({motivo}): {es}")

    print("\nPor autor:")
    for k, v in por_autor.most_common():
        print(f"  {v:>3}  {k}")

    print("\nPor país:")
    for k, v in por_pais.most_common():
        print(f"  {v:>3}  {k}")
    if total:
        print(f"  América Latina: {latam_n}/{total} ({100 * latam_n / total:.1f}%)")

    print("\nPor siglo:")
    orden = ["s. XIV", "s. XV", "s. XVI", "s. XVII", "s. XVIII", "s. XIX", "s. XX", "Tradicional"]
    for k in orden:
        if por_siglo[k]:
            print(f"  {por_siglo[k]:>3}  {k}")
    for k, v in sorted(por_siglo.items()):
        if k not in orden:
            print(f"  {v:>3}  {k}")

    if fallos:
        sys.exit(1)


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(2)
    cmd, args = sys.argv[1], sys.argv[2:]
    if cmd == "baja":
        cmd_baja(args)
    elif cmd == "busca":
        cmd_busca(args)
    elif cmd == "revisa":
        cmd_revisa()
    else:
        print(__doc__)
        sys.exit(2)


if __name__ == "__main__":
    main()
