#!/usr/bin/env python3
"""Builds the word data from an open dictionary.

  lexico.py baja      stream the Spanish Wiktionary extract, keep what the game needs in .cache/diccionario.jsonl
  lexico.py palabra W print what the dictionary says about a word

Source: kaikki.org (Wiktionary, CC BY-SA 4.0). The extract is 1.1 GB; it is filtered on the way in.
"""
import http.client, json, pathlib, sys, time, urllib.error, urllib.request
RAIZ = pathlib.Path(__file__).resolve().parent.parent
URL = "https://kaikki.org/dictionary/Spanish/kaikki.org-dictionary-Spanish.jsonl"
CACHE = RAIZ / ".cache/diccionario.jsonl"
CLASES = {"noun", "verb", "adj", "adv", "intj", "pron", "prep", "conj", "det", "num", "particle", "contraction", "article", "phrase", "proverb", "prep_phrase"}

def frecuencia():
    f = {}
    for l in open(RAIZ / "Datos/frecuencia.txt", encoding="utf8"):
        w, c = l.rsplit(" ", 1); f[w] = int(c)
    return f

def lineas(url):
    """Yields the lines of a large file, picking up where it stopped when the connection drops."""
    leido = 0
    while True:
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"Range": f"bytes={leido}-"}), timeout=60) as r:
                for l in r:
                    if not l.endswith(b"\n"): break
                    leido += len(l); yield l
        except (OSError, http.client.HTTPException) as e:
            if isinstance(e, urllib.error.HTTPError) and e.code == 416: return
            print(f"{leido / 1e6:.0f} MB in: {e}; again in 10 s", flush=True); time.sleep(10)

def baja():
    f = frecuencia(); n = k = 0
    with open(CACHE, "w", encoding="utf8") as s:
        for l in lineas(URL):
            n += 1
            d = json.loads(l)
            if d.get("pos") not in CLASES: continue
            sentidos = [x for x in d.get("senses", []) if x.get("glosses")]
            # A page that only says "plural of X" is a form, not a word.
            propios = [x for x in sentidos if not x.get("form_of") and not x.get("alt_of")]
            if not propios: continue
            formas = [(x["form"], x.get("tags", [])) for x in d.get("forms", []) if x.get("form") and not {"table-tags", "inflection-template"} & set(x.get("tags", []))]
            if d["word"].lower() not in f and not any(x.lower() in f for x, _ in formas) and " " not in d["word"]: continue
            genero = sorted({t for x in propios for t in x.get("tags", []) if t in ("masculine", "feminine")} | {t for h in d.get("head_templates", []) for t in ("masculine", "feminine") if (h.get("args", {}).get("1", "") or "").startswith(t[0]) and d["pos"] == "noun"})
            s.write(json.dumps(dict(w=d["word"], pos=d["pos"], g=genero, gl=[x["glosses"][-1][:140] for x in propios[:6]], tg=[x.get("tags", [])[:6] for x in propios[:6]], et=(d.get("etymology_text") or "")[:400], f=formas), ensure_ascii=False) + "\n"); k += 1
    print(f"{n} pages read, {k} words kept, {CACHE.stat().st_size / 1e6:.0f} MB")

def palabra(w):
    for l in open(CACHE, encoding="utf8"):
        if f'"w": "{w}"' in l[:80]:
            d = json.loads(l)
            print(d["w"], d["pos"], d["g"], d["gl"], "\n  ", d["et"][:200], "\n  ", [(a, b) for a, b in d["f"]][:12], len(d["f"]))

if __name__ == "__main__":
    {"baja": baja, "palabra": lambda: palabra(sys.argv[2])}[sys.argv[1]]()
