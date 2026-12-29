"""semillas.py READER [FILE]: listens to every word the game says alone, or to the lines of FILE, as READER says them now, and looks for another seed
for the ones that come out wrong. Writes them in Voces/semillas.tsv. Run it from the repository, after `make voz`, when there are new cards."""
import sys,subprocess,tempfile
from juez import Juez
B=".build/release/baraja-cli"; V="Sources/BarajaVista/Voces"; T=V+"/semillas.tsv"; PRUEBAS,TERCAS=12,48
# The build carries the table inside, and what is heard has to be what the table says.
subprocess.run(["swift","build","-c","release"],check=True,stdout=subprocess.DEVNULL)
lector=sys.argv[1]; textos=[l for l in (open(sys.argv[2]).read() if len(sys.argv)>2 else subprocess.run([B,"voz","palabras"],capture_output=True,text=True,check=True).stdout).split("\n") if l]
tabla=dict(l.rsplit("\t",1) for l in open(T).read().split("\n") if l); j=Juez()
def dice(l,*mas):
    """Each text said to a file."""
    d=tempfile.mkdtemp(); open(d+"/l.txt","w").write("\n".join(l)); subprocess.run([B,"voz","lineas",d+"/l.txt","--voz",f"{V}/voces/{lector}.voz","-o",d,*mas],check=True,stdout=subprocess.DEVNULL)
    return [f"{d}/{i:02d}.wav" for i in range(len(l))]
def cuenta(q): return f"{q[2]:5.1f} ahead of «{q[3]}», heard «{q[4]}»"
antes={t:j.juzga(f,t) for t,f in zip(textos,dice(textos))}; mal=[t for t in textos if not antes[t][0]]
print(f"{lector}: {len(textos)} texts, {sum(not q[1] for q in antes.values())} heard as something else, {len(mal)} of them or others not to be trusted",flush=True)
for t in textos:
    if antes[t][0] and not antes[t][1]: print(f"  right after all: {t}: {cuenta(antes[t])}",flush=True)
mejor={t:(antes[t],None) for t in mal}
for s in range(1,TERCAS+1):
    # The stubborn ones get more tries.
    if s>PRUEBAS: mal=[t for t in mal if not mejor[t][0][0]]
    for t,f in zip(mal,dice(mal,"--semilla",str(s)) if mal else []): mejor[t]=max(mejor[t],(j.juzga(f,t),s),key=lambda m:m[0][:3])
for t,(q,s) in mejor.items():
    if s: tabla[f"{lector}\t{t}"]=str(s)
    print(f"  {'ok ' if q[0] else 'BAD'} {t}: {cuenta(antes[t])}  ->  seed {s}: {cuenta(q)}",flush=True)
open(T,"w").write("".join(f"{k}\t{v}\n" for k,v in sorted(tabla.items())))
print("still not to be trusted:",", ".join(t for t,(q,_) in mejor.items() if not q[0]) or "none")
