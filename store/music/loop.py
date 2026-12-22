"""loop.py in.mp3 out.ogg : find the smoothest loop in a track, crossfade it, set the level"""
import numpy as np, subprocess, sys, os
SR=44100; H=1024; W=4096
src,out=sys.argv[1:3]; hand=[float(v) for v in sys.argv[3:5]]   # optional: loop start and length, by hand
x=np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',src,'-f','f32le','-ac','2','-ar',str(SR),'-'],capture_output=True).stdout,np.float32).reshape(-1,2)
m=x.mean(1); n=(len(m)-W)//H; win=np.hanning(W); f=np.fft.rfftfreq(W,1/SR)
S=np.array([np.abs(np.fft.rfft(m[i*H:i*H+W]*win)) for i in range(n)])
edges=np.geomspace(60,10000,73); B=np.array([S[:,(f>=a)&(f<max(b,a+SR/W))].sum(1) for a,b in zip(edges[:-1],edges[1:])]).T
L=np.log1p(B*20/ B.mean()); L-=L.mean(0); L/=np.linalg.norm(L,axis=1,keepdims=True)+1e-9
rms=np.sqrt(np.array([(m[i*H:i*H+W]**2).mean() for i in range(n)])); loud=np.median(rms)
# tempo from the onset envelope
o=np.maximum(0,np.diff(np.log1p(B*20/B.mean()),axis=0)).sum(1); o-=o.mean(); ac=np.correlate(o,o,'full')[len(o)-1:]
lag=np.arange(1,len(ac)); bpm=60*SR/H/lag; ok=(bpm>70)&(bpm<150); print('length %.1f s, tempo about %.1f'%(len(m)/SR,bpm[ok][ac[1:][ok].argmax()]))
fps=SR/H; K=int(5*fps); best=[]
for a in range(int(.3*fps),int(25*fps),2):
    if rms[a:a+20].mean()<loud*.5: continue
    for b in range(max(a+int(70*fps),n-K-int(30*fps)),n-K):
        best.append(((L[a:a+K]*L[b:b+K]).sum(1).mean(),a,b))
best.sort(reverse=True); score,a,b=best[0]
# sample-exact alignment, then an equal-power crossfade
A=a*H; w=int(.35*SR); ref=m[A:A+w]; lo=b*H-2*H; seg=m[lo:lo+w+4*H]; N=1<<int(np.ceil(np.log2(len(seg)+w)))
c=np.fft.irfft(np.fft.rfft(seg,N)*np.conj(np.fft.rfft(ref,N)),N)[:4*H]; E=lo+int(c.argmax())
if hand: A=int(hand[0]*SR); E=A+int(hand[1]*SR)
F=min(int(.12*SR),A); t=np.linspace(0,np.pi/2,F)[:,None]; y=x[A:E].copy(); y[-F:]=y[-F:]*np.cos(t)+x[A-F:A]*np.sin(t)
print('match %.3f, loop %.2f -> %.2f s (%.2f s)'%(score,A/SR,E/SR,(E-A)/SR))
j=np.concatenate([y[-SR*4:],y[:SR*4]]); d=np.abs(np.diff(j.mean(1))); print('step at the join %.4f, biggest normal step %.4f'%(d[SR*4-1],np.percentile(d,99.9)))
raw=out.rsplit('.',1)[0]+'_tmp.f32'; y.tofile(raw)
I=['-f','f32le','-ac','2','-ar',str(SR),'-i',raw]
e=subprocess.run(['ffmpeg','-hide_banner']+I+['-af','ebur128=peak=true:framelog=quiet','-f','null','-'],capture_output=True,text=True).stderr
lufs=float(e.split('I:')[-1].split('LUFS')[0]); pk=float(e.split('Peak:')[-1].split('dBFS')[0]); g=min(-20-lufs,-1.5-pk); print('loudness %.1f LUFS, peak %.1f, gain %.1f dB'%(lufs,pk,g))
subprocess.run(['ffmpeg','-y','-v','error']+I+['-af',f'volume={g}dB','-c:a','libvorbis','-q:a','5',out]); np.savetxt(out+'.join.txt',[len(y)/SR])
prev=out.rsplit('.',1)[0]+'_join.mp3'; (np.concatenate([y[-SR*8:],y[:SR*8]])*10**(g/20)).astype(np.float32).tofile(raw); subprocess.run(['ffmpeg','-y','-v','error']+I+[prev]); os.remove(raw); os.remove(out+'.join.txt')
