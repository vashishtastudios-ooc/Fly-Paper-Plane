import numpy as np, wave, json, glob, os, sys
sys.path.insert(0,'F:/ppp_trailer')
from edl import T as CUTS, TOTAL, B
SR=48000; N=int((TOTAL+1.5)*SR); rng=np.random.default_rng(5)
def bus(): return np.zeros((N,2))
def midi(n): return 440*2**((n-69)/12)
NAMES={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}
def n(s):
    k=NAMES[s[0]]+(1 if '#' in s else 0); return 12*(int(s[-1])+1)+k
def tt(d): return np.arange(int(d*SR))/SR
def filt(x,lo=None,hi=None,s=2):
    X=np.fft.rfft(x,axis=0); f=np.fft.rfftfreq(len(x),1/SR)+1e-6; H=np.ones_like(f)
    if lo: H/=np.sqrt(1+(lo/f)**(2*s))
    if hi: H/=np.sqrt(1+(f/hi)**(2*s))
    return np.fft.irfft(X*(H if x.ndim==1 else H[:,None]),len(x),axis=0)
def add(b,x,t,g=1,pan=0):
    i=int(t*SR)
    if i>=N or i<0: return
    x=x[:N-i]; l=np.cos((pan+1)*np.pi/4)*1.2; r=np.sin((pan+1)*np.pi/4)*1.2
    b[i:i+len(x),0]+=x*g*l; b[i:i+len(x),1]+=x*g*r
cache={}
def memo(f):
    def w(*a):
        k=(f.__name__,)+a
        if k not in cache: cache[k]=f(*a)
        return cache[k]
    return w
@memo
def pluck(m,d=1.2,br=.5):   # ukulele: Karplus-Strong
    f=midi(m); P=int(SR/f); x=rng.uniform(-1,1,P); x=x*(1-br)+br*np.convolve(np.r_[x[-8:],x],np.ones(9)/9,'valid')
    out=[x]; c=.996**(220/f*1.0)
    for _ in range(int(d*f)+2):
        y=out[-1]; out.append(c*(.5*y+.5*np.r_[y[-1],y[:-1]]))
    y=np.concatenate(out); r=f/(SR/(P+.5)); y=np.interp(np.arange(int(d*SR))*r,np.arange(len(y)),y)
    y=filt(y,120,7000,1); e=np.minimum(1,(d-tt(d))/.08); return y[:len(e)]*e/np.abs(y).max()
@memo
def glock(m,d=1.6):
    t=tt(d);f=midi(m); return (np.sin(2*np.pi*f*t)*np.exp(-3.2*t)+.45*np.sin(2*np.pi*f*2.76*t)*np.exp(-7*t)+.2*np.sin(2*np.pi*f*5.4*t)*np.exp(-16*t))*np.minimum(1,t/.002)*.6
@memo
def marimba(m,d=.7):
    t=tt(d);f=midi(m); return (np.sin(2*np.pi*f*t)*np.exp(-6*t)+.4*np.sin(2*np.pi*f*3.93*t)*np.exp(-18*t)+.15*rng.normal(size=len(t))*np.exp(-220*t))*np.minimum(1,t/.0015)
@memo
def whistle(m,d):
    t=tt(d+.12);f=midi(m); v=1+.006*np.sin(2*np.pi*5.6*t)*np.minimum(1,t/.25); g=1-.03*np.exp(-t/.02)
    ph=2*np.pi*np.cumsum(f*v*g)/SR; a=np.minimum(1,t/.035)*np.minimum(1,np.maximum(0,(d+.12-t)/.11))
    br=filt(rng.normal(size=len(t)),f*.8,f*1.6,2); return (np.sin(ph)+.12*np.sin(2*ph)+.04*np.sin(3*ph)+.25*br)*a
def saws(f,t,det=(-.12,-.05,0,.06,.13)):
    y=0
    for k,c in enumerate(det):
        ff=f*2**(c/12); p=(t*ff+k*.37)%1; y=y+2*p-1
    return y/len(det)
@memo
def stac(m,d=.2):            # short strings
    t=tt(d+.12); y=saws(midi(m),t); y=filt(y,midi(m)*.7,min(5200,midi(m)*7),2); return y*np.minimum(1,t/.008)*np.exp(-np.maximum(0,t-d*.4)*16)
@memo
def horn(m,d):
    t=tt(d+.25); f=midi(m); y=filt(saws(f,t,(-.07,0,.07)),None,f*3.2,1.5)+.4*filt(saws(f,t,(-.07,.07)),None,f*7,1)*np.exp(-t*5)
    return y*np.minimum(1,t/.03)*np.minimum(1,np.maximum(0,(d+.25-t)/.25))
@memo
def pad(m,d):
    t=tt(d+.8); y=filt(saws(midi(m),t,(-.15,-.06,.05,.14)),None,1400,1); return y*np.minimum(1,t/.4)*np.minimum(1,np.maximum(0,(d+.8-t)/.8))
@memo
def bass(m,d):
    t=tt(d+.05); f=midi(m); y=np.sin(2*np.pi*f*t)+.5*filt(saws(f,t,(0,.05)),None,600,2)+.2*np.sin(4*np.pi*f*t); return np.tanh(1.4*y)*np.minimum(1,t/.006)*np.exp(-2.2*t)*np.minimum(1,np.maximum(0,(d+.05-t)/.05))
@memo
def kick():
    t=tt(.42); f=48+130*np.exp(-t*38); return np.tanh(1.8*np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*7.5))+.35*rng.normal(size=len(t))*np.exp(-t*420)
@memo
def stomp():
    t=tt(.5); y=filt(rng.normal(size=len(t)),50,240,2)*np.exp(-t*16)*3.2+np.sin(2*np.pi*np.cumsum(58+50*np.exp(-t*30))/SR)*np.exp(-t*10); return np.tanh(1.3*y)
@memo
def clap(k):
    t=tt(.35); y=np.zeros(len(t))
    for j in range(7):
        o=abs(rng.normal(0,.009)); e=np.where(t>o,np.exp(-(t-o)*rng.uniform(55,95)),0); y+=filt(rng.normal(size=len(t)),700+rng.uniform(0,500),5200,1.5)*e
    return y/np.abs(y).max()
@memo
def snare():
    t=tt(.3); return .7*filt(rng.normal(size=len(t)),900,9000,1)*np.exp(-t*20)+.6*np.sin(2*np.pi*195*t)*np.exp(-t*28)
@memo
def hat(o):
    t=tt(.25); return filt(rng.normal(size=len(t)),7500,15000,2)*np.exp(-t*(14 if o else 75))
@memo
def shaker():
    t=tt(.12); return filt(rng.normal(size=len(t)),5000,12000,1)*np.minimum(1,t/.02)*np.exp(-np.maximum(0,t-.02)*50)
@memo
def crash():
    t=tt(2.6); return filt(rng.normal(size=len(t)),3000,14000,1)*(np.exp(-t*2.1)+.6*np.exp(-t*18))*.8
@memo
def taiko(f0=62):
    t=tt(1.4); y=np.sin(2*np.pi*np.cumsum(f0*(1+.9*np.exp(-t*26)))/SR)*np.exp(-t*4.2)+filt(rng.normal(size=len(t)),70,900,1)*np.exp(-t*24)*1.4; return np.tanh(1.7*y)
def riser(d,lo=300,hi=9000):
    t=tt(d); x=rng.normal(size=len(t)); out=np.zeros(len(t)); K=24
    for k in range(K):   # sweep through bands
        c=lo*(hi/lo)**(k/(K-1)); w=np.exp(-.5*((t/d*(K-1)-k)/1.6)**2); out+=filt(x,c*.75,c*1.35,2)*w
    return out*(t/d)**1.6
def whoosh(d=.5,c=.45,hi=4200):
    t=tt(d); x=rng.normal(size=len(t)); out=0; K=10
    for k in range(K):
        u=k/(K-1); f=350+(hi-350)*np.exp(-((u-c)/.28)**2); w=np.exp(-.5*((t/d-u)*K/1.3)**2); out=out+filt(x,f*.6,f*1.5,1.5)*w
    e=np.where(t/d<c,(t/d/c)**2.2,((1-t/d)/(1-c))**1.6); return out*e
def sub(d=1.6,f0=75,f1=28):
    t=tt(d); f=f1+(f0-f1)*np.exp(-t*3); return np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t*2.2)

dr,ba,ch,le,st,fx,pd=[bus() for _ in range(7)]; kicks=[]
CH={'G':('G2',['G3','B3','D4','G4']),'D':('D2',['F#3','A3','D4','F#4']),'Em':('E2',['G3','B3','E4','G4']),'C':('C2',['G3','C4','E4','G4'])}
MEL={'G':[(0,'B4',2),(2,'D5',1),(3,'G5',3),(6,'D5',2)],'D':[(0,'A4',2),(2,'D5',1),(3,'F#5',3),(6,'E5',1),(7,'D5',1)],
     'Em':[(0,'B4',2),(2,'E5',1),(3,'G5',3),(6,'A5',2)],'C':[(0,'G5',2),(2,'E5',1),(3,'D5',2),(5,'B4',1),(6,'A4',2)]}
E=B/2; S=B/4; BAR=4*B
def K(t,g=1): add(dr,kick(),t,.95*g); kicks.append(t)
def strum(t,c,g=1,up=False,d=.5):
    ns=CH[c][1]; ns=ns[::-1] if up else ns
    for k,x in enumerate(ns): add(ch,pluck(n(x),d,.5),t+k*.011+rng.uniform(0,.003),.2*g*(.75 if up else 1),-.35+.1*k)
def strumbar(t,c,g=1):
    for e,u,a in [(0,0,1),(2,0,.7),(3,1,.8),(5,1,.75),(6,0,.9),(7,1,.7)]: strum(t+e*E,c,a*g,bool(u))
def drums(t,lvl,bars=1):
    for b in range(bars):
        o=t+b*BAR
        for q in range(4):
            K(o+q*B,1 if q%2==0 else .8)
            if lvl>=1 and q%2==1: add(dr,clap(1),o+q*B,.55,-.25); add(dr,clap(2),o+q*B+.006,.55,.3); add(dr,snare(),o+q*B,.4 if lvl>1 else .2)
            if lvl>=2: add(dr,hat(1),o+q*B+E,.16,.2)
            add(dr,stomp(),o+q*B,.35 if q%2==0 else .12)
        for s in range(8 if lvl<3 else 16): add(dr,shaker(),o+s*(E if lvl<3 else S),.13*(1 if s%2 else .6),-.3)
def bassbar(t,c,drive=True):
    r=n(CH[c][0])
    for e in (range(8) if drive else [0,3,6]): add(ba,bass(r+(12 if drive and e in(3,7) else 0),E*.92 if drive else E*2),t+e*E,.42)
def melody(t,c,inst,g=1,o=0):
    for e,x,l in MEL[c]:
        m=n(x)+o
        if 'w' in inst: add(le,whistle(m+12,l*E*.95),t+e*E,.085*g,.08)
        if 'g' in inst: add(le,glock(m+12),t+e*E,.13*g,.25)
        if 'm' in inst: add(le,marimba(m),t+e*E,.3*g,-.15)
        if 'h' in inst: add(st,horn(m-12,l*E*.95),t+e*E,.2*g,-.1)
def stacbar(t,c,g=1,sixteen=False):
    ns=[n(x)+12 for x in CH[c][1]][:3]; step=S if sixteen else E
    for k in range(int(BAR/step+.5)):
        a=1 if k%(4 if sixteen else 4)==0 else .62
        for j,m in enumerate(ns): add(st,stac(m-12,.14 if sixteen else .2),t+k*step,.17*g*a,-.45+.4*j)
def boom(t,g=1): add(fx,taiko(62),t,.75*g); add(fx,taiko(93),t+.004,.35*g,.3); add(fx,sub(),t,.5*g)

# A: cold open, three hits
for k,(t,ns) in enumerate([(0,['G2','D3','G3']),(.8,['A2','E3','A3']),(1.6,['B2','F#3','B3'])]):
    boom(t,1); add(fx,crash(),t,.16)
    for x in ns: add(st,horn(n(x),.5),t,.3); add(st,stac(n(x)+24,.25),t,.22)
    for s in range(4): add(fx,taiko(93),t+B+s*S,.18+.08*s,.3*(-1)**s)
add(fx,riser(.8),1.6,.35)
# B: just a piece of paper
t=2.4; add(fx,sub(1.2,60,26),t,.3)
for k,x in enumerate(['G4','D5','B4','D5','G5','D5','B4','A4','E4','B4','G4','B4','C5','B4','G4','E4']): add(ch,pluck(n(x),1.5,.65),t+k*E,.28,-.2+.4*(k%2))
for k,x in [(0,'B5'),(4,'D6'),(8,'G5'),(12,'E6')]: add(le,glock(n(x)),t+k*E,.1,.2)
for x in ['G3','D4','B4']: add(pd,pad(n(x),1.5),t,.09)
for x in ['C3','G3','E4']: add(pd,pad(n(x),1.5),t+1.6,.09)
# C: the throw (hand lets go at 6.85)
t=5.6
for x in ['D3','A3','D4','F#4']: add(pd,pad(n(x),1.5),t,.11)
add(fx,riser(1.6,250,11000),t,.6)
for k in range(8): add(dr,snare(),t+k*E,.08+.03*k)
for k in range(8): add(dr,snare(),t+1.2+k*S*.5,.16+.03*k)
for k in range(8): add(st,stac(n('D4')+[0,4,7,12][k%4],.15),t+k*E,.1+.02*k)
# drop: Linden, Harbour, City
P=['G','D','Em','C']; t0=7.2
for sec in range(3):
    for b,c in enumerate(P):
        t=t0+(sec*4+b)*BAR
        drums(t,1+sec); strumbar(t,c,1 if sec<2 else .8); bassbar(t,c)
        melody(t,c,['mg','mwg','wgh'][sec],1 if sec else 1.1)
        if sec>=1: stacbar(t,c,.6+.25*sec,False)
        if sec==2: stacbar(t,c,.35,True)
        if b==3:
            for k in range(4): add(dr,snare(),t+3*B+k*S,.2+.07*k); add(fx,taiko(93),t+3*B+k*S,.2+.05*k,.4*(-1)**k)
    boom(t0+sec*4*BAR,.9); add(fx,crash(),t0+sec*4*BAR,.28)
# gag: sneaky pizzicato, stopped dead by every crash
t=26.4; boom(t,.5)
def pz(t,s,g=1): add(ch,pluck(n(s),.3,.8),t,.42*g,-.1); add(le,marimba(n(s)),t,.2*g,.2)
for k,s in enumerate(['G3','B3','D4','B3','G3','B3','D4','G4']): pz(t+k*E,s); add(dr,shaker(),t+k*E,.1)
for k,s in enumerate(['A3','C4','D4','F#4']): pz(28.0+k*E,s)
for k,s in enumerate(['B3','D4','E4','G4']): pz(29.0+k*E,s)
for k,s in enumerate(['C4','E4','G4']): pz(30.0+k*E,s)
# night: half time
for b,c in enumerate(['Em','C','G','D']):
    t=31.2+b*BAR
    for x in CH[c][1]: add(pd,pad(n(x),1.6),t,.1); 
    add(pd,pad(n(CH[c][0])+12,1.6),t,.12)
    K(t,.9); add(dr,stomp(),t,.5); add(dr,clap(1),t+2*B,.4,-.2); add(dr,clap(2),t+2*B,.4,.2); add(dr,snare(),t+2*B,.25)
    bassbar(t,c,False)
    ar=[n(x)+12 for x in CH[c][1]]
    for k in range(16): add(le,glock(ar[[0,2,1,3,2,3,1,2][k%8]]+(12 if k>=8 else 0)),t+k*S,.05+.0015*k,-.5+k/16)
    melody(t,c,'w',1.15)
add(fx,crash(),31.2,.2); boom(31.2,.8)
t=36.0; add(fx,riser(1.6,250,11000),t,.65)
for k in range(16): add(dr,snare(),t+k*S,.07+.022*k); stacbar if 0 else None
for k in range(16): add(st,stac(n('D4')+[0,4,7,12][k%4]+(12 if k>7 else 0),.12),t+k*S,.08+.012*k)
# frenzy
for b,c in enumerate(['G','D','Em','C','G']):
    t=37.6+b*BAR; drums(t,3); strumbar(t,c,.8); bassbar(t,c); stacbar(t,c,1.0,True); melody(t,c,'wgh',1.15)
    add(fx,crash(),t,.22); boom(t,.5 if b else 1)
    if b==4:
        for k in range(16): add(dr,snare(),t+k*S,.14+.025*k); add(fx,taiko(93),t+k*S,.15+.02*k,.4*(-1)**k)
# landing: everything drops away, then the chord
t=45.6; LAND=47.2
add(fx,sub(1.5,60,26),t,.4); add(pd,pad(n('C4'),1.2),t,.12); add(pd,pad(n('E4'),1.2),t,.12); add(pd,pad(n('G4'),1.2),t,.1)
for k in range(8): add(le,glock([n('G5'),n('A5'),n('B5'),n('D6'),n('E6'),n('G6'),n('A6'),n('B6')][k]),t+k*E,.06+.006*k,-.4+.1*k)
add(fx,riser(1.6,400,8000),t,.25)
t=LAND; boom(t,1); add(fx,crash(),t,.3); K(t)
for x in ['G2','D3','G3','B3','D4']: add(st,horn(n(x),1.6),t,.2); add(pd,pad(n(x)+12,2.2),t,.08)
for k,x in enumerate(['G5','B5','D6','G6']): add(le,glock(n(x),2.4),t+k*.05,.2,.1*k)
strum(t,'G',1.4,False,1.8)
# title: the tune, small and warm, then a last chord
t=49.6
for b,c in enumerate(['G','D','C']):
    o=t+b*BAR; drums(o,1) if b<2 else None; strumbar(o,c,1) if b<2 else strum(o,c,1.2,False,1.6); bassbar(o,c,b<2)
    melody(o,c,'mwg' if b<2 else 'mg',1.1); boom(o,.6 if b==0 else .25)
    for x in CH[c][1]: add(pd,pad(n(x),1.5),o,.05)
add(fx,crash(),t,.25)
t=54.4; boom(t,.7); strum(t,'G',1.5,False,2.4)
for k,x in enumerate(['G5','D6','G6','B6']): add(le,glock(n(x),2.6),t+k*.06,.18,.1*k)
for x in ['G3','D4','B4']: add(pd,pad(n(x),1.6),t,.1)

# ---- sound effects: cuts, throw, crashes, and the game's own rings/stars/rolls from the filmed shots
sf=bus(); big={1,2,3,5,13,21,30,34,39,64}
for i,(t,c,ins,d) in enumerate(CUTS):
    if i==0: continue
    if d>=.5 or i%2==0: add(sf,whoosh(.42 if d>.5 else .3,.5,rng.uniform(3000,5200)),t-.19 if d>.5 else t-.13,.2 if d>.5 else .14,rng.uniform(-.5,.5))
add(sf,whoosh(.7,.4,5200),6.7,.6)          # the throw
ev={}
for f in sorted(glob.glob('F:/ppp_trailer/clips/events_*.json')): ev.update(json.load(open(f)))
PENT=[n(x) for x in ['G5','A5','B5','D6','E6','G6']]; ri=0
CR=json.load(open('F:/ppp_trailer/crash.json')) if os.path.exists('F:/ppp_trailer/crash.json') else {}
for (t,c,ins,d) in CUTS:
    for kind,at in ev.get(c,[]):
        a=t+at-ins
        if not (t-.02<=a<t+d): continue
        if kind=='ring':
            for k,s in enumerate([0,2,4]): add(sf,glock(PENT[(ri+s)%6],.8),a+k*.045,.1,.2*(k-1))
            ri+=1
        if kind=='star':
            for k in range(5): add(sf,glock(n('B6')+[0,3,5,8,12][k],.5),a+k*.03,.05,-.4+.2*k)
        if kind=='roll': add(sf,whoosh(.35,.4,3000),a,.4)
        if kind=='crash':
            t_=tt(.5)
            if c=='g4':
                y=filt(rng.normal(size=len(tt(.9))),300,5000,1)*np.exp(-tt(.9)*6)*np.minimum(1,tt(.9)/.01); add(sf,y,a,.55)
                for k in range(9): f=rng.uniform(500,1500); q=tt(.07); add(sf,np.sin(2*np.pi*f*(q+6*q*q))*np.sin(np.pi*q/.07),a+.1+k*.06+rng.uniform(0,.03),.16,rng.uniform(-.5,.5))
            else:
                add(sf,stomp(),a,1.0); add(sf,np.sin(2*np.pi*np.cumsum(420*np.exp(-t_*9)+130)/SR)*np.exp(-t_*9),a,.5)   # bonk
                for k in range(14): q=tt(.03); add(sf,filt(rng.normal(size=len(q)),1500,9000,1)*np.exp(-q*140),a+.03+k*.022+rng.uniform(0,.01),.4,rng.uniform(-.3,.3))  # paper crumple

# ---- mix
def verb(x,d,g,lo=250,hi=6500):
    m=int(d*SR); ir=rng.normal(size=(m,2))*np.exp(-np.arange(m)/SR*6.9/d)[:,None]; ir=filt(ir,lo,hi,1); ir/=np.sqrt((ir**2).sum(0))
    L=1<<int(np.ceil(np.log2(N+m))); return np.fft.irfft(np.fft.rfft(x,L,axis=0)*np.fft.rfft(ir,L,axis=0),L,axis=0)[:N]*g
duck=np.ones(N)
for k in kicks:
    i=int(k*SR); L=int(.22*SR); e=1-.42*np.exp(-np.arange(L)/SR*16); duck[i:i+L]=np.minimum(duck[i:i+L],e[:max(0,N-i)][:len(duck[i:i+L])])
D=duck[:,None]
mus=dr*.5+ba*D*.8+ch*(.5+.5*D)*2.0+le*1.75+st*D*2.1+pd*D*1.5+fx*.6
mus+=verb(le+ch*.5+st*.6+pd*.8,2.2,.17)+verb(fx*.7+dr*.22,1.6,.13)
sfm=sf+verb(sf,1.4,.2)
mix=mus+sfm*.9
mix=filt(mix,28,None,2)
def loud(x): return np.sqrt(np.convolve((x**2).mean(1),np.ones(4800)/4800,'same'))+1e-4
env=loud(mix); g=(np.percentile(env,90)/np.maximum(env,np.percentile(env,90)*.5))**.2; mix*=g[:,None]
mix*=1.0/np.percentile(np.abs(mix),99.5)*.78; mix=np.tanh(mix)
f=np.ones(N); a=int(55.2*SR); f[a:]=np.linspace(1,0,N-a)**1.5; mix*=f[:,None]; mix*=.89/np.abs(mix).max()
w=wave.open('F:/ppp_trailer/music.wav','wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((mix*32767).astype('<i2').tobytes()); w.close()
for s in range(0,56,4): print(s,round(20*np.log10(np.sqrt((mix[s*SR:(s+4)*SR]**2).mean())),1),end=' | ')
for nm,b in [('dr',dr*.5),('ba',ba*.8),('ch',ch*2),('le',le*1.75),('st',st*2.1),('pd',pd*1.5),('fx',fx*.6),('sf',sf*.9)]: print(nm,round(20*np.log10(np.sqrt((b[int(14*SR):int(26*SR)]**2).mean())+1e-9),1),end=' ')

if 'tune' in sys.argv:
    for f in (pluck,):
        for x in ['G3','D4','G4','B4','D5']:
            y=f(n(x),1.0,.5); X=np.abs(np.fft.rfft(y*np.hanning(len(y)),1<<19)); fr=np.fft.rfftfreq(1<<19,1/SR); w=(fr>midi(n(x))*.9)&(fr<midi(n(x))*1.1); p=fr[w][X[w].argmax()]; print(x,round(1200*np.log2(p/midi(n(x))),1),'cents')
