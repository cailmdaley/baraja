"""Cuts passages of ten to fourteen seconds, from pause to pause, out of longer recordings, and encodes them for the Spanish model."""
import numpy as np,soundfile as sf,onnxruntime as o,sys,glob,os
s=o.InferenceSession("sg/mimi_encoder.onnx"); m=np.fromfile("sg/lang/es/voice_map.f32","<f4"); A,B=m[:32768].reshape(1024,32),m[32768:].reshape(32,1024)
bos=np.fromfile("sg/lang/es/bos_before_voice.f32","<f4")
def codifica(x):
    x=x[:len(x)//1920*1920].astype("f4"); z=s.run(None,{"audio":x[None,None]})[0][0]; return np.vstack([bos,z@A@B])
if __name__=="__main__":
    os.makedirs("ref",exist_ok=True)
    for f in sorted(glob.glob("librivox/*.wav")):
        x,sr=sf.read(f); n=os.path.basename(f)[:-4]; w=480; r=20*np.log10(np.sqrt((x[:len(x)//w*w].reshape(-1,w)**2).mean(1))+1e-7); hi=np.percentile(r,90)
        q=r<hi-25; p=[i for i in range(8,len(q)-8) if q[i-7:i+8].all()]  # middles of pauses of 0.3 s
        c=[(np.percentile(r[a:b],5)-hi, a,b) for a in p for b in p if 500<=b-a<=700]; c.sort()
        k=0; used=[]
        for z,a,b in c:
            if any(a<d and c_<b for c_,d in used): continue
            used.append((a,b)); y=x[a*w:b*w]; y=y/np.abs(y).max()*.7; k+=1
            sf.write(f"ref/{n}{k}.wav",y,sr); codifica(y).astype("<f2").tofile(f"ref/{n}{k}.f16"); print(n,k,f"{(b-a)*.02:.1f}s floor {z:.0f} dB")
            if k==3: break
        if not k: print(n,"no passage",len(p),hi)
