import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import os; OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','textures','')
def noise(h,w,cell,rng,oct=4):
    o=np.zeros((h,w)); a=1; t=0
    for k in range(oct):
        c=max(2,int(cell/2**k)); g=rng.random((h//c+3,w//c+3)).astype('f4')
        o+=a*np.asarray(Image.fromarray(g).resize(((w//c+3)*c,(h//c+3)*c),Image.BICUBIC))[:h,:w]; t+=a; a*=.5
    return o/t
def blur(a,sig):
    k=np.exp(-np.arange(-3*sig,3*sig+1)**2/(2*sig*sig)); k/=k.sum()
    a=np.apply_along_axis(lambda r:np.convolve(r,k,'same'),0,a); return np.apply_along_axis(lambda r:np.convolve(r,k,'same'),1,a)
def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
# Puffy clouds: overlapping balls lit from the upper left, flat soft bottom.
def cloud(seed,puffs):
    rng=np.random.default_rng(seed); W,H=1024,512
    yy,xx=np.mgrid[0:H,0:W].astype('f4')
    n1=noise(H,W,90,rng)-.5; n2=noise(H,W,90,rng)-.5; n3=noise(H,W,28,rng,3)-.5
    x=xx+n1*70+n3*22; y=yy+n2*60+n3*18
    z=np.full((H,W),-1.0); base=350
    for cx,cy,r in puffs:
        d=r*r-(x-cx)**2-((y-cy)*1.05)**2
        z=np.maximum(z,np.where(d>0,np.sqrt(np.maximum(d,0)),-1))
    z=np.where(z<0,0,z)
    zs=blur(z,5)
    gy,gx=np.gradient(zs); nz=1/np.sqrt(gx**2+gy**2+1)
    L=np.array([-.45,-.72,.53]); lit=(-gx*nz)*L[0]+(-gy*nz)*L[1]+nz*L[2]
    lit=smooth(-.35,.95,lit)
    a=smooth(2,46,zs)*(1-smooth(base-34,base+22,y+n1*20))
    a=blur(a,3)
    low=smooth(130,base,yy)
    s=np.clip(lit*(1-.35*low)+.12,0,1)[...,None]
    dark=np.array([198,186,205.]); mid=np.array([240,228,226.]); hi=np.array([255,252,246.])
    c=np.where(s<.5,dark+(mid-dark)*s*2,mid+(hi-mid)*(s-.5)*2)
    im=np.dstack([c,a*255]).clip(0,255).astype('u1')
    Image.fromarray(im,'RGBA').resize((512,256),Image.LANCZOS).save(OUT+f'cloud_{seed}.png')
cloud(1,[(300,300,105),(420,235,130),(545,190,140),(665,245,125),(775,300,95),(210,330,62),(860,335,58),(480,310,130),(610,315,130)])
cloud(2,[(240,310,85),(340,265,105),(460,285,110),(590,225,125),(700,205,115),(800,280,100),(880,325,60),(160,338,50),(560,315,120)])
cloud(3,[(330,315,70),(420,270,95),(520,245,105),(610,285,90),(700,320,62),(250,338,42)])
# A round clump of small leaves: dark ones at the back, bright ones on top.
rng=np.random.default_rng(5); S=1024; im=Image.new('RGBA',(S,S),(150,150,150,0))
for k in range(150):
    t=k/150; a=rng.random()*6.283; r=np.sqrt(rng.random())*(.40-.10*t); cx,cy=.5+np.cos(a)*r,.5+np.sin(a)*r-.03*t
    out=np.arctan2(cy-.5,cx-.5)+rng.normal()*.6; L=rng.uniform(.075,.105); w=L*rng.uniform(.5,.62)
    pts=[];
    for u in np.linspace(0,1,14): pts.append((u,np.sin(np.pi*u**.85)*.5*(1-u*.12)))
    pts=pts+[(u,-v) for u,v in pts[::-1]]
    P=[((cx+(u-.5)*2*L*np.cos(out)-v*2*w*np.sin(out))*S,(cy+(u-.5)*2*L*np.sin(out)+v*2*w*np.cos(out))*S) for u,v in pts]
    v=.60+.36*t+rng.uniform(-.06,.06)-(cy-.5)*.22; wm=rng.uniform(-.05,.05)
    col=tuple(int(np.clip(255*q,0,255)) for q in (v*(1+wm),v,v*(1-wm)*.96))+(255,)
    d=ImageDraw.Draw(im); d.polygon(P,fill=col)
    d.line([P[0],P[13]],fill=tuple(int(c*.86) for c in col[:3])+(255,),width=4)
A=np.asarray(im.resize((256,256),Image.LANCZOS)).copy()
rgb=A[...,:3].astype('f4'); al=A[...,3]; rgb[al<8]=rgb[al>200].mean(0); A[...,:3]=rgb.astype('u1')
Image.fromarray(A,'RGBA').save(OUT+'leaf_clump.png')
# A house window: sky in the glass, cream curtains, a warm room behind, a plant on the sill.
W,H=360,520; yy,xx=np.mgrid[0:H,0:W].astype('f4'); u=xx/W; v=yy/H
top=np.array([92,128,168.]); bot=np.array([196,178,160.])
c=top+(bot-top)*smooth(.0,1,v)[...,None]
room=np.array([94,66,52.]); warm=np.array([255,190,112.])
g=np.exp(-(((u-.5)/.33)**2+((v-.62)/.34)**2))[...,None]
c=c*.55+room*.45; c=c*(1-g*.75)+warm*g*.75
st=smooth(.03,.0,np.abs((u*.8+v*.55)%1-.38))*.0+smooth(.09,.05,np.abs(u*.8+v*.5-.42))*.22+smooth(.03,.015,np.abs(u*.8+v*.5-.60))*.18
c=c*(1-st[...,None])+np.array([232,240,248.])*st[...,None]
def curtain(edge,side):
    k=(edge-u) if side<0 else (u-edge)
    m=smooth(0,.012,k); f=.86+.14*np.sin(k*95+np.sin(v*5)*.6); f*=1-.35*smooth(.03,0,k)
    return m,f
w=.20+.07*(np.abs(v-.62)/.62)**1.5
for side,e in((-1,w),(1,1-w)):
    m,f=curtain(e,side); cc=np.array([250,238,214.])*f[...,None]; c=c*(1-m[...,None])+cc*m[...,None]
m=smooth(.105,.095,v+.012*np.abs(np.sin(u*28))); f=.88+.12*np.sin(u*88)
c=c*(1-m[...,None])+np.array([238,222,196.])*f[...,None]*m[...,None]
c*=(1-.3*smooth(.06,0,v))[...,None]
im=Image.fromarray(c.clip(0,255).astype('u1')); d=ImageDraw.Draw(im)
d.polygon([(158,470),(206,470),(200,515),(164,515)],fill=(176,92,62))
for a in np.linspace(-1.1,1.1,9): 
    x,y=182+np.sin(a)*42,468-np.cos(a)*58; d.line([(182,470),(x,y)],fill=(70,104,58),width=6); d.ellipse([x-11,y-11,x+11,y+11],fill=(86,128,66))
im.resize((180,260),Image.LANCZOS).save(OUT+'window.png')
e=np.clip(g[...,0]*.95+.12,0,1)
Image.fromarray((np.dstack([e*255,e*205,e*150])).astype('u1')).resize((90,130),Image.LANCZOS).save(OUT+'window_glow.png')
s=Image.new('RGB',(1100,560),(120,160,215))
for i in (1,2,3):
    t=Image.open(OUT+f'cloud_{i}.png').resize((360,180)); s.paste(t,((i-1)*366,10),t)
t=Image.open(OUT+'leaf_clump.png'); s.paste(t,(20,240),t); s.paste(Image.open(OUT+'window.png'),(320,240)); s.paste(Image.open(OUT+'window_glow.png'),(540,240)); s.save('bake_preview.png')
