"""How far apart a voice says s and z: strength between 4 and 11 kHz of the hiss in casa, coser… minus that in caza, cocer… A Castilian z is much the weaker."""
import sys,numpy as np,soundfile as sf
def silba(f):
    x,sr=sf.read(f); w=480; r=[]
    for a in range(0,len(x)-960,240):
        p=np.abs(np.fft.rfft(x[a:a+960]*np.hanning(960)))**2; fr=np.fft.rfftfreq(960,1/sr); r.append((p[(fr>4000)&(fr<11000)].sum(),p[(fr>150)&(fr<4000)].sum()))
    r=np.array(r); return 10*np.log10(np.convolve(r[:,0],np.ones(5)/5,'same').max()/np.percentile(r[:,1],90))
for d in sys.argv[1:]:
    v=np.array([silba(f"{d}/{i:02d}.wav") for i in range(12)]).reshape(6,2); D=v[:,0]-v[:,1]
    print(f"{d:22s} s {v[:,0].mean():6.1f} dB  z {v[:,1].mean():6.1f} dB  apart {np.median(D):5.1f}  "+" ".join(f"{q:5.1f}" for q in D))
