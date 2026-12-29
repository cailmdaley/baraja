"""Kyutai's voice files (.safetensors) -> the memory layout of Locutora: layer, keys then values, head, step, 64 halves."""
import sys,numpy as np,json
def load(p):
    b=open(p,'rb').read(); n=int.from_bytes(b[:8],'little'); h=json.loads(b[8:8+n]); return {k:(v,b[8+n+v['data_offsets'][0]:8+n+v['data_offsets'][1]]) for k,v in h.items() if k!='__metadata__'}
def tensor(v):
    m,b=v
    if m['dtype']=='BF16': a=np.frombuffer(b,'<u2').astype('<u4')<<16; return a.view('<f4').reshape(m['shape'])
    return np.frombuffer(b,{'F32':'<f4','F16':'<f2','I64':'<i8'}[m['dtype']]).reshape(m['shape'])
def kv(p):
    d=load(p); out=[]
    for l in range(sum(k.endswith('/cache') for k in d)):
        c=tensor(d[f'transformer.layers.{l}.self_attn/cache']); n=int(tensor(d[f'transformer.layers.{l}.self_attn/offset'])[0])
        out.append(c[:,0,:n].transpose(0,2,1,3))
    return np.stack(out)
if __name__=='__main__':
    a=kv(sys.argv[1]); print(a.shape,np.abs(a).max()); a.astype('<f2').tofile(sys.argv[2])
