"""mide.py LINES DIR... : for each voice's folder of WAVs, wrong words by Whisper, clipping, noise, pace, silences."""
import sys,os,re,io,contextlib,unicodedata,numpy as np,soundfile as sf,json
import logging,warnings; warnings.filterwarnings("ignore"); os.environ["TRANSFORMERS_VERBOSITY"]="error"
from mlx_audio.stt.utils import load_model
N="cero uno dos tres cuatro cinco seis siete ocho nueve diez once doce".split()
def norma(s):
    s=s.lower().replace("+"," más "); s=re.sub(r"-(?=\d)"," menos ",s); s=re.sub(r"\d+",lambda m:" "+(N[int(m[0])] if int(m[0])<13 else m[0])+" ",s)
    s=''.join(c for c in unicodedata.normalize('NFD',s) if c=='\u0303' or not unicodedata.combining(c)); s=unicodedata.normalize('NFC',s)
    return re.sub(r"[^a-zñ0-9 ]"," ",s).split()
def dist(a,b):
    d=list(range(len(b)+1))
    for i,x in enumerate(a,1):
        p,d[0]=d[0],i
        for j,y in enumerate(b,1): p,d[j]=d[j],min(d[j]+1,d[j-1]+1,p+(x!=y))
    return d[-1]
L=[l for l in open(sys.argv[1]).read().split("\n") if l]
M=load_model(os.path.expanduser("~/.cache/baraja/whisper"))
def oye(x):
    x=np.concatenate([np.zeros(4800),x,np.zeros(9600)]).astype('f4')
    import scipy.signal as S
    with contextlib.redirect_stderr(io.StringIO()): return M.generate(S.resample_poly(x,2,3).astype('f4'),language="es",verbose=False,temperature=0.0,condition_on_previous_text=False).text.strip()
R={}
for d in sys.argv[2:]:
    bad=tot=0; mal=[]; pk=[];noise=[];pace=[];lead=[];tail=[]
    for i,l in enumerate(L):
        x,sr=sf.read(f"{d}/{i:02d}.wav"); t=oye(x); a,b=norma(l),norma(t); e=dist(a,b); bad+=e; tot+=len(a)
        if e: mal.append(f"{l} -> {t}")
        w=sr//50; r=np.sqrt((x[:len(x)//w*w].reshape(-1,w)**2).mean(1)+1e-12); db=20*np.log10(r); on=np.where(db>db.max()-30)[0]
        pk.append(np.abs(x).max()); noise.append(np.percentile(db,5)-np.percentile(db,90)); lead.append(on[0]*.02); tail.append((len(r)-1-on[-1])*.02)
        syl=len(re.findall(r"[aeiouáéíóúü]+",l.lower())); pace.append((syl,(db>db.max()-30).sum()*.02))
    s=sum(p[0] for p in pace)/sum(p[1] for p in pace)
    print(f"{d:28s} wrong {bad:3d}/{tot}  peak {max(pk):.2f}  floor {np.median(noise):.0f} dB  {s:.1f} syl/s  silence before {np.median(lead):.2f} after {np.median(tail):.2f}",flush=True)
    for m in mal: print("     ",m)
