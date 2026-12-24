import onnxruntime as ort, numpy as np, os, shutil, struct, time, glob, re, sys, tempfile
W=os.getcwd(); print(ort.__version__, os.uname().machine, os.popen('sysctl -n machdep.cpu.brand_string; sw_vers -productVersion').read().split('\n'))
SH=[(64,6),(384,16),(384,6),(384,18),(384,54),(192,8),(192,6),(192,18),(192,54),(96,5),(96,6),(96,18),(96,54),(48,3),(48,6),(48,18),(48,54),(48,6)]
d=open('golden.bin','rb').read(); F,S=struct.unpack('<II',d[4:12]); lat=np.frombuffer(d,'<f4',F*64,12).reshape(F,64); ref=np.frombuffer(d,'<f4',S,12+F*256)
def vi(n):
    o=b''
    while True:
        b=n&127;n>>=7;o+=bytes([b|(128 if n else 0)])
        if not n:return o
def ld(f,b): return vi(f<<3|2)+vi(len(b))+b
def mk(dirn,key=None):
    os.makedirs(dirn,exist_ok=True); shutil.copy('decoder.weights',dirn); b=open('decoder_f8.onnx','rb').read()
    if key: b+=ld(14,ld(1,b'COREML_CACHE_KEY')+ld(2,key))
    open(dirn+'/decoder_f8.onnx','wb').write(b); return dirn+'/decoder_f8.onnx'
def sess(path,cache,cpu=False,log=None):
    o=ort.SessionOptions(); o.intra_op_num_threads=2; o.add_session_config_entry('session.intra_op.allow_spinning','0')
    if log: o.log_severity_level=0
    sv=os.dup(2)
    if log: f=os.open(log,os.O_CREAT|os.O_WRONLY|os.O_TRUNC); os.dup2(f,2)
    t=time.time()
    s=ort.InferenceSession(path,o,providers=['CPUExecutionProvider'] if cpu else [('CoreMLExecutionProvider',{'ModelFormat':'MLProgram','MLComputeUnits':'CPUOnly','RequireStaticInputShapes':'1','ModelCacheDirectory':cache}),'CPUExecutionProvider'])
    os.dup2(sv,2); print('  tạo session %.1f s'%(time.time()-t),s.get_providers()); return s
def run(s,lat):
    st={f'state_{i}':np.zeros((1,c,l),'f4') for i,(c,l) in enumerate(SH)}; out=[]; names=[o.name for o in s.get_outputs()]
    for k in range(0,len(lat),8):
        r=dict(zip(names,s.run(None,{'latents':lat[None,k:k+8],**st}))); out.append(r['wave'].ravel()); st={f'state_{i}':r[f'new_state_{i}'] for i in range(18)}
    return np.concatenate(out)
snr=lambda w:10*np.log10((ref**2).sum()/max(1e-30,((w-ref)**2).sum()))
ent=lambda c:sorted(os.path.relpath(p,c) for p in glob.glob(c+'/*/*_mlprogram'))
def bench(s,n=40):
    L=np.concatenate([lat]*n); run(s,lat); r=[]
    for _ in range(3):
        c=time.process_time();t=time.time();run(s,L);r.append((1e3*(time.process_time()-c)/len(L),1e3*(time.time()-t)/len(L)))
    print('  CPU ms/khung, wall ms/khung:',[tuple(round(x,2) for x in y) for y in r])
C=W+'/c0'; os.makedirs(C,exist_ok=True)
print('A: cache trống, không khoá'); s=sess(mk(W+'/pA'),C,log='a.log'); print('  SNR %.1f'%snr(run(s,lat)),ent(C)); bench(s)
for l in open('a.log',errors='ignore'):
    if 'GetCapability' in l or 'supported: [0]' in l or 'not support' in l.lower(): print('  LOG',l.strip()[:300])
print('A2: cùng chỗ, nạp lại'); s=sess(W+'/pA/decoder_f8.onnx',C); print('  SNR %.1f'%snr(run(s,lat)),ent(C))
print('B: đổi đường dẫn, cùng cache'); s=sess(mk(W+'/pB'),C); print('  SNR %.1f'%snr(run(s,lat)),ent(C))
C=W+'/c1'; os.makedirs(C,exist_ok=True)
print('K1: có khoá, cache trống'); s=sess(mk(W+'/pK1',b'dldecf8xf533e5187fab'),C); print('  SNR %.1f'%snr(run(s,lat)),ent(C))
print('K2: có khoá, đổi đường dẫn'); s=sess(mk(W+'/pK2',b'dldecf8xf533e5187fab'),C); print('  SNR %.1f'%snr(run(s,lat)),ent(C)); bench(s)
print('CPU EP'); s=sess(W+'/pA/decoder_f8.onnx',None,cpu=True); print('  SNR %.1f'%snr(run(s,lat))); bench(s,15)
