import numpy as np, subprocess, sys, os, math, random
from multiprocessing import Pool
from PIL import Image, ImageDraw, ImageFont, ImageFilter
sys.path.insert(0,'F:/ppp_trailer')
from edl import T as CUTS, TOTAL, B
W,H,FPS=1920,1080,60
SRC=os.environ.get('SRC','F:/ppp_trailer/clips'); FB='F:/ppp_trailer/prev'; TMP='F:/ppp_trailer/edit'
BR='F:/flypaperplane/fonts/CaveatBrush-Regular.ttf'; UI='F:/flypaperplane/fonts/BarlowCondensed-SemiBold.ttf'
INK=(47,95,168); DARK=(36,50,79); PAPER=(251,249,242); GOLD=(242,193,78); PINK=(255,61,139)
MAJOR={0:.5,.8:.4,1.6:.4,7.2:.75,13.6:.6,20.0:.6,31.2:.45,37.6:.75,47.2:.55}   # hits: flash amount
WHIP=[7.2,13.6,20.0,31.2,37.6]
def near(d,t): 
    for k in d:
        if abs(k-t)<.004: return d[k]
    return 0
def cl(x,a=0.,b=1.): return max(a,min(b,x))
def back(x): x=cl(x); c=2.2; return 1+(c+1)*(x-1)**3+c*(x-1)**2
def ease(x): x=cl(x); return 1-(1-x)**3
_s={}
def text(tx,size,fill=PAPER,ow=0,oc=DARK,font=BR,shadow=.55):
    k=(tx,size,fill,ow,oc,font)
    if k in _s: return _s[k]
    f=ImageFont.truetype(font,size); b=list(f.getbbox(tx,stroke_width=ow)); q=f.getbbox('Tfgjy',stroke_width=ow); b[1]=min(b[1],q[1]); b[3]=max(b[3],q[3]); p=int(size*.25)+12
    im=Image.new('RGBA',(b[2]-b[0]+2*p,b[3]-b[1]+2*p),(0,0,0,0)); sh=Image.new('RGBA',im.size,(20,18,30,0))
    o=(p-b[0],p-b[1]); ImageDraw.Draw(sh).text((o[0]+size*.02,o[1]+size*.05),tx,font=f,fill=(20,18,30,int(255*shadow)),stroke_width=ow+2,stroke_fill=(20,18,30,int(255*shadow)))
    sh=sh.filter(ImageFilter.GaussianBlur(max(2,size*.06))); d=ImageDraw.Draw(im); d.text(o,tx,font=f,fill=fill+(255,),stroke_width=ow,stroke_fill=oc+(255,))
    _s[k]=Image.alpha_composite(sh,im); return _s[k]
def tag(tx,size,small=None,seed=1,tape=PINK):
    k=('tag',tx,size,small)
    if k in _s: return _s[k]
    r=random.Random(seed); f=ImageFont.truetype(BR,size); tw=f.getlength(tx); fs=ImageFont.truetype(UI,int(size*.36)); sw=fs.getlength(small) if small else 0
    w=int(max(tw,sw)+size*1.1); h=int(size*(1.75 if small else 1.4)); p=40; ss=2
    im=Image.new('RGBA',((w+2*p)*ss,(h+2*p)*ss),(0,0,0,0)); pts=[]
    def j(): return r.uniform(-3.2,3.2)*ss
    n=34
    for i in range(n): pts.append(((p+w*i/n)*ss,p*ss+j()))
    for i in range(10): pts.append(((p+w)*ss+j(),(p+h*i/10)*ss))
    for i in range(n): pts.append(((p+w-w*i/n)*ss,(p+h)*ss+j()))
    for i in range(10): pts.append((p*ss+j(),(p+h-h*i/10)*ss))
    sh=Image.new('RGBA',im.size,(30,22,20,0)); ImageDraw.Draw(sh).polygon([(x+5*ss,y+9*ss) for x,y in pts],fill=(30,22,20,130)); sh=sh.filter(ImageFilter.GaussianBlur(9*ss))
    d=ImageDraw.Draw(im); d.polygon(pts,fill=PAPER+(255,))
    y=p+h*(.46 if small else .3)
    while y<p+h-8: d.line([((p+6)*ss,y*ss),((p+w-6)*ss,y*ss)],fill=(169,200,232,120),width=2*ss); y+=size*.36
    tp=Image.new('RGBA',im.size,(0,0,0,0)); cx=(p+w/2)*ss; ImageDraw.Draw(tp).polygon([(cx-62*ss,(p-15)*ss),(cx+60*ss,(p-19)*ss),(cx+63*ss,(p+13)*ss),(cx-59*ss,(p+17)*ss)],fill=tape+(150,))
    im=Image.alpha_composite(Image.alpha_composite(sh,im),tp).resize((w+2*p,h+2*p),Image.LANCZOS); d=ImageDraw.Draw(im)
    if small:
        d.text((p+w/2,p+h*.27),small,font=fs,fill=(226,122,114,255),anchor='mm'); d.text((p+w/2,p+h*.62),tx,font=f,fill=DARK+(255,),anchor='mm')
    else: d.text((p+w/2,p+h*.5),tx,font=f,fill=DARK+(255,),anchor='mm')
    _s[k]=im; return im
def put(fr,sp,cx,cy,sc=1,rot=0,al=1):
    if al<=.01 or sc<=.02: return
    if abs(sc-1)>.002: sp=sp.resize((max(1,int(sp.width*sc)),max(1,int(sp.height*sc))),Image.BICUBIC)
    if abs(rot)>.05: sp=sp.rotate(rot,Image.BICUBIC,expand=True)
    if al<.995: a=sp.getchannel('A').point(lambda v:int(v*al)); sp=sp.copy(); sp.putalpha(a)
    fr.paste(sp,(int(round(cx-sp.width/2)),int(round(cy-sp.height/2))),sp)
def words(fr,t,ws,cy,size,t1,drift=0,**kw):
    """ws=[(word,time)]; each word pops in on its beat, the line leaves at t1."""
    sp=[text(w,size,**kw) for w,_ in ws]; p=int(size*.25)+12; gap=size*.24
    wid=[s.width-2*p for s in sp]; x=W/2-(sum(wid)+gap*(len(ws)-1))/2
    out=cl((t-t1)/.14)
    for s,wd,(w,t0) in zip(sp,wid,ws):
        k=(t-t0)/.2
        if k>0 and out<1: put(fr,s,x+wd/2,cy+(1-ease(k))*34-out*30,(.6+.4*back(k))*(1+drift*(t-ws[0][1])),(1-ease(k))*-5,cl(k*3)*(1-out))
        x+=wd+gap
def maptag(fr,t,t0,name,small,seed,rot):
    if t0<=t<t0+2.05:
        k=ease((t-t0)/.22); o=cl((t-t0-1.8)/.22)**2; s=tag(name,118,small,seed)
        put(fr,s,-400+k*(400+110+s.width/2)-o*1100,H-210,.9+.1*back((t-t0)/.3),rot+(1-k)*-14)
def planeicon(size):
    k=('pi',size)
    if k in _s: return _s[k]
    ss=3; im=Image.new('RGBA',(size*ss,size*ss),(0,0,0,0)); d=ImageDraw.Draw(im); q=lambda *a:[((x-8)/112*size*ss,(y-10)/112*size*ss) for x,y in a]
    for pts,c in [(q((112,26),(58,70),(52,84)),(205,196,178)),(q((112,26),(58,70),(66,104)),(236,230,216)),(q((112,26),(18,62),(58,70)),(252,250,244))]: d.polygon(pts,fill=c+(255,)); d.line(pts+[pts[0]],fill=(80,74,66,255),width=3*ss,joint='curve')
    _s[k]=im.resize((size,size),Image.LANCZOS); return _s[k]
def title(fr,t):
    t0=49.6
    if t<t0+.2: return
    k=cl((t-t0-.2)/.5); g=np.exp(-((np.arange(H)-H*.40)/360.)**2)*k; m=(1-g[:,None]*np.array([.50,.40,.18]))[:,None,:]; fr.paste(Image.fromarray(np.clip(np.asarray(fr)*m,0,255).astype(np.uint8)),(0,0))
    breathe=1+.004*(t-t0)
    # a dashed flight line under the name, drawn by a little plane
    g=cl((t-51.4)/1.2); g=g*g*(3-2*g)
    if g>0:
        path=[]; n=260
        for i in range(n+1):
            u=i/n; x=330+1250*u; y=800-30*math.sin(u*math.pi*2.2)
            path.append((x,y))
        d=ImageDraw.Draw(fr); m=int(g*n)
        for i in range(0,m,7):
            e=min(i+4,m)
            if e>i: d.line([(x+2,y+4) for x,y in path[i:e+1]],fill=(30,36,60),width=8,joint='curve'); d.line(path[i:e+1],fill=GOLD,width=7,joint='curve')
        a,b=path[max(0,m-3)],path[min(n,m+1)]; put(fr,planeicon(130),path[m][0],path[m][1],1,-math.degrees(math.atan2(b[1]-a[1],b[0]-a[0]))-26)
    for w,tw,x,y,s,r in [('Paper',50.0,700,320,250,3),('Plane',50.4,1225,312,250,-1.5),('Playground',50.8,965,560,270,1.2)]:
        z=(t-tw)/.24
        if z>0: put(fr,text(w,s,fill=PAPER,ow=12,oc=INK),W/2+(x-W/2)*breathe,H*.42+(y-H*.42)*breathe,(1.5-.5*ease(z) if z<1 else 1)*breathe,r+(1-ease(z))*6,cl(z*3))
    z=(t-52.8)/.26
    if z>0: pulse=1+.05*math.exp(-max(0,t-54.4)*7)*(t>=54.4); put(fr,tag('Coming soon to Steam',84,None,9,GOLD),W/2,905,(.5+.5*back(z))*pulse,-1.6,cl(z*4))
def captions(fr,t):
    if 2.4<=t<5.75:
        k=cl((t-2.5)/.3)*(1-cl((t-5.45)/.15)); g=np.exp(-((np.arange(H)-(H-225))/105.)**2)*k*.5; fr.paste(Image.fromarray((np.asarray(fr)*(1-g[:,None,None]*np.array([1,.94,.8]))).astype(np.uint8)),(0,0))
        words(fr,t,[("It's",2.6),('just',2.8),('a',3.0),('piece',3.4),('of',3.6),('paper.',3.8)],H-215,132,5.45,.006)
    if 5.5<=t<7.2: words(fr,t,[('Until',5.7),('you',5.9),('throw',6.2),('it.',6.4)],H-250,150,7.05,.02)
    maptag(fr,t,7.45,'Linden Lane','GARDENS, WINDOWS AND AN OLD BRIDGE',3,2.2)
    maptag(fr,t,13.85,'Seaside Harbour','BOATS, PIERS AND SEA BREEZES',5,-2)
    maptag(fr,t,20.25,'City Rooftops','NARROW ALLEYS AND OPEN WINDOWS',7,2)
    if 26.4<=t<28.1: words(fr,t,[('Easy',26.6),('to',26.8),('throw.',27.0)],H-230,160,27.85)
    if 30.5<=t<31.2: words(fr,t,[('Tricky',30.6),('to',30.7),('land.',30.8)],H-230,160,31.15)
    if 33.0<=t<36.2: words(fr,t,[('22',33.2),('handmade',33.4),('flights.',33.8)],H-230,160,35.9,.01)
    if 47.2<=t<49.7: words(fr,t,[('Nail',47.6),('the',47.8),('landing.',48.0)],H-215,165,49.4,.01)
    if t>=49.6: title(fr,t)
yy,xx=np.mgrid[0:H,0:W].astype(np.float32); VG=(1-.30*np.clip((((xx-W/2)/(W/2))**2+((yy-H/2)/(H/2))**2)/2-.18,0,1)**1.3)[...,None]
VGi=(VG*256).astype(np.uint16)
def hblur(a,w):
    c=np.cumsum(np.pad(a.astype(np.float32),((0,0),(w+1,w),(0,0)),'edge'),axis=1); return ((c[:,2*w+1:]-c[:,:-2*w-1])/(2*w+1))
def frames(path,ins,count):
    v=subprocess.Popen(['ffmpeg','-loglevel','error','-ss','%.5f'%(ins+.002),'-i',path,'-vf',f'scale={W}:{H}:flags=lanczos,eq=contrast=1.06:saturation=1.10:gamma=1.015','-frames:v',str(count),'-f','rawvideo','-pix_fmt','rgb24','-'],stdout=subprocess.PIPE)
    last=None
    for _ in range(count):
        b=v.stdout.read(W*H*3)
        if len(b)==W*H*3: last=b
        yield last
    v.stdout.close(); v.wait()
def job(i):
    t0,c,ins,d=CUTS[i]; f0=round(t0*FPS); f1=round((t0+d)*FPS); p=f'{SRC}/{c}.mp4'
    if not os.path.exists(p) or os.path.getsize(p)<5000: p=f'{FB}/{c}.mp4'
    out=f'{TMP}/{i:02d}.mp4'
    e=subprocess.Popen(['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r',str(FPS),'-i','-','-c:v','libx264','-preset','ultrafast','-qp','6','-pix_fmt','yuv444p',out],stdin=subprocess.PIPE)
    quiet=c in('m1','e1','z2','n6','g0'); nxt=t0+d; sgn=1 if i%2 else -1
    for k,b in enumerate(frames(p,ins,f1-f0)):
        t=(f0+k)/FPS; im=Image.frombytes('RGB',(W,H),b); s=1.0; rot=0
        if not quiet:
            s+=(.09 if d>.5 else .06)*math.exp(-k/4.5)
            bt=(t-t0)%B
            if t-t0>=B-.005 and d>.5: s+=.022*math.exp(-bt*FPS/5)
        if c in('g3','g2','g4'):
            for hit in (28.8,29.8,30.6):
                if 0<=t-hit<.35: h=math.exp(-(t-hit)*11); s+=.07*h; rot=2.2*h*math.sin((t-hit)*70)
        if s>1.002 or rot:
            cx,cy=W/2,H/2; a=math.radians(rot); ca,sa=math.cos(a)/(s+abs(rot)*.02),math.sin(a)/(s+abs(rot)*.02)
            im=im.transform((W,H),Image.AFFINE,(ca,sa,cx-ca*cx-sa*cy,-sa,ca,cy+sa*cx-ca*cy),Image.BICUBIC)
        a=np.asarray(im)
        w=0
        for q in WHIP:
            x=(t-q)*FPS
            if -5<=x<0: w=int(20+34*(x+5)); 
            elif 0<=x<7: w=int(170*(1-x/7)**2)
        if w>3: a=np.clip(hblur(a,w),0,255).astype(np.uint8)
        hit=0
        for q,g in MAJOR.items():
            x=(t-q)*FPS
            if -.1<=x<12: hit=max(hit,g*math.exp(-x/3.2))
        if hit>.06:
            sh=int(hit*16); a=a.copy()
            if sh: a[:,sh:,0]=a[:,:-sh,0].copy(); a[:,:-sh,2]=a[:,sh:,2].copy()
        a=((a.astype(np.uint16)*VGi)>>8)
        if hit>.02: a=a+((255-a)*(hit*.8)).astype(np.uint16)
        fr=Image.fromarray(a.astype(np.uint8))
        # cinema bars for the quiet moments, thrown open on the drop and the landing
        bar=0
        if 2.3<=t<7.4: bar=ease((t-2.4)/.35)*(1-ease((t-7.2)/.15))
        if 45.6<=t<47.5: bar=ease((t-45.6)/.4)*(1-ease((t-47.2)/.15))
        if bar>0: h=int(116*bar); dd=ImageDraw.Draw(fr); dd.rectangle((0,0,W,h),fill=(8,8,12)); dd.rectangle((0,H-h,W,H),fill=(8,8,12))
        captions(fr,t)
        fa=cl((t-55.45)/.5)
        if fa>0: fr=Image.blend(fr,Image.new('RGB',(W,H),(10,12,22)),fa)
        e.stdin.write(fr.tobytes())
    e.stdin.close(); e.wait(); return i
if __name__=='__main__':
    os.makedirs(TMP,exist_ok=True); only=[int(x) for x in sys.argv[2].split(',')] if len(sys.argv)>2 else range(len(CUTS))
    with Pool(int(os.environ.get('J','5'))) as po:
        for i in po.imap_unordered(job,only): pass
    open(f'{TMP}/l.txt','w').write(''.join(f"file '{i:02d}.mp4'\n" for i in range(len(CUTS))))
    out=sys.argv[1]
    subprocess.run(['ffmpeg','-y','-loglevel','error','-f','concat','-safe','0','-i',f'{TMP}/l.txt','-i','F:/ppp_trailer/music.wav','-c:v','libx264','-preset','slow','-crf','15','-maxrate','45M','-bufsize','60M','-pix_fmt','yuv420p','-color_primaries','bt709','-color_trc','bt709','-colorspace','bt709','-vf','scale=out_color_matrix=bt709:out_range=tv','-c:a','aac','-b:a','320k','-af','loudnorm=I=-14:TP=-1:LRA=11','-ar','48000','-t','56','-movflags','+faststart',out])
