"""Whether a recording says a text. Whisper guesses at a word said alone, and prefers the commoner one, so it isn't asked only what it hears:
the text also stands against every word one sound away from it (muerde: muerte, muerdo, pierde…), each weighed by how likely it already seemed in silence."""
import os,re,unicodedata,warnings,numpy as np,soundfile as sf,scipy.signal as S
warnings.filterwarnings("ignore"); os.environ["TRANSFORMERS_VERBOSITY"]="error"
import mlx.core as mx
from mlx_audio.stt.utils import load_model
from mlx_audio.stt.models.whisper.decoding import decode,DecodingOptions
N="cero uno dos tres cuatro cinco seis siete ocho nueve diez once doce".split()
VOCAL="aeiouáéíóú"
def letras(s): return re.sub(r"[^a-záéíóúüñ ]"," ",re.sub(r"\d+",lambda m:N[int(m[0])] if int(m[0])<13 else m[0],unicodedata.normalize('NFC',s.lower()))).split()
def sonidos(w):
    """A word as it sounds in Castilian, with its stressed vowel in capitals."""
    for a,b in (("ch","C"),("ll","y"),("rr","R"),("qu","k"),("gü","gw"),("ü","u")): w=w.replace(a,b)
    w=re.sub(r"gu(?=[eiéí])","g",re.sub(r"g(?=[eiéí])","x",w)); w=re.sub(r"c(?=[eiéí])","z",w)
    w=re.sub(r"^r","R",w).replace("j","x").replace("v","b").replace("h","").replace("c","k"); w=re.sub(r"y$","i",w)
    v=[i for i,c in enumerate(w) if c in VOCAL]
    if not v: return w
    t=next((i for i in v if w[i] in "áéíóú"),None)
    if t is None:
        # Syllables: a weak vowel beside another vowel makes one with it.
        n=[]
        for i in v:
            if n and n[-1][-1]==i-1 and (w[i] in "iu" or w[i-1] in "iu"): n[-1].append(i)
            else: n.append([i])
        g=n[-2] if len(n)>1 and w[-1] in VOCAL+"ns" else n[-1]; t=next((i for i in g if w[i] in "aeo"),g[-1])
    w="".join(c.translate(str.maketrans("áéíóú","aeiou")) if i!=t else c for i,c in enumerate(w))
    return w[:t]+w[t].translate(str.maketrans("áéíóúaeiou","AEIOUAEIOU"))+w[t+1:]
def suena(s): return "".join(sonidos(w) for w in letras(s))
def seguido(s): return re.sub(r"(.)\1",r"\1",suena(s).lower())
class Juez:
    def __init__(j,frecuencia="Datos/frecuencia.txt"):
        j.m=load_model(os.path.expanduser("~/.cache/baraja/whisper")); j.t=j.m.get_tokenizer(language="es"); j.previo={}
        # Every word by what is left of it when one sound is missing: two words one sound apart share one of these.
        j.cerca={}; j.puesto={}
        for i,l in enumerate(open(frecuencia)):
            w=l.split()[0]
            if i>=30000: break
            if len(w)<2 and w not in "aeoyu": continue
            j.puesto[w]=i
            for k in j._huecos(sonidos(w)): j.cerca.setdefault(k,[]).append(w)
        j.nada=j._oido(np.random.default_rng(1).normal(0,1e-4,24000).astype("f4"))
    @staticmethod
    def _huecos(s): return {s}|{s[:i]+"_"+s[i+1:] for i in range(len(s))}|{s[:i]+"_"+s[i:] for i in range(len(s)+1)}
    def rivales(j,texto,n=16):
        """What the text could be mistaken for: the same words with one of them changed by a sound."""
        w=letras(texto); r=[]
        for i,x in enumerate(w):
            if len(w)>1 and x in ("el","la","los","las","un","una"): continue
            c={y for k in j._huecos(sonidos(x)) for y in j.cerca.get(k,[]) if sonidos(y)!=sonidos(x)}
            r+=[" ".join(w[:i]+[y]+w[i+1:]) for y in sorted(c,key=j.puesto.get)[:n]]
        # Said without a pause, "la atormenta" is "la tormenta".
        return [x for x in r if len(w)==1 or seguido(x)!=seguido(texto)]
    def _lee(j,f):
        x,sr=sf.read(f); x=S.resample_poly(x,16000,sr); return np.concatenate([np.zeros(3200),x,np.zeros(6400)]).astype("f4")
    def _oido(j,x): m,_=j.m._prepare_audio(mx.array(x)); a=j.m.embed_audio(m[:3000][None].astype(j.m.dtype)); mx.eval(a); return a
    def _peso(j,a,textos,pregunta):
        """How likely each text is, written any of the ways Whisper would."""
        sot=list(j.t.sot_sequence_including_notimestamps); q=[(i,j.t.encode(" "+v)+[j.t.eot]) for i,s in enumerate(textos) for c in [s[0].upper()+s[1:]] for v in (["¿"+c+"?"] if pregunta else [c+".",c,s])]
        L=max(len(k) for _,k in q); T=mx.array([sot+k+[j.t.eot]*(L-len(k)) for _,k in q]); g=j.m.logits(T,mx.broadcast_to(a,(len(q),)+a.shape[1:])).astype(mx.float32)
        p=np.array(mx.take_along_axis(g-mx.logsumexp(g,-1,keepdims=True),mx.concatenate([T[:,1:],T[:,-1:]],1)[...,None],-1)[...,0]); r=np.full(len(textos),-np.inf)
        for f,(i,k) in enumerate(q): r[i]=np.logaddexp(r[i],p[f,len(sot)-1:len(sot)-1+len(k)].sum())
        return r
    def oye(j,f):
        """What Whisper hears, and what it heard it in."""
        a=j._oido(j._lee(f)); return decode(j.m,a[0],DecodingOptions(language="es",without_timestamps=True)).text.strip(),a
    def ventaja(j,a,texto,h):
        """How far ahead of its nearest rival the text is, and that rival. What Whisper heard is a rival too."""
        t=" ".join(letras(texto)); p="?" in texto; o=" ".join(letras(h)); r=[t]+j.rivales(texto)+([o] if o and suena(o)!=suena(t) and (seguido(o)!=seguido(t) or " " not in o+t) else [])
        if len(r)==1: return np.inf,""
        for x in r:
            if (x,p) not in j.previo: j.previo[x,p]=j._peso(j.nada,[x],p)[0]
        d=j._peso(a,r,p)-np.array([j.previo[x,p] for x in r]); k=1+int(np.argmax(d[1:])); return float(d[0]-d[k]),r[k]
    def juzga(j,f,texto):
        """(whether it can be trusted, whether Whisper hears it right, its lead, the nearest rival, what Whisper hears).
        The system's Mónica said 82 texts, and for each another word, nearly always a sound away: no wrong word ever led, and 69 of the right ones led by 1 or more."""
        h,a=j.oye(f); v,r=j.ventaja(a,texto,h); b=suena(h)==suena(texto); return v>=1 or b and v>=-.5,b,v,r,h
