import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import os; OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','textures','')
# A shop window: warm room, two shelves of goods, hanging lamps, a low display with a cloth.
W,H=1024,640; rng=np.random.default_rng(8)
yy,xx=np.mgrid[0:H,0:W].astype('f4'); u=xx/W; v=yy/H
c=np.array([150,98,62.])*(1-v[...,None]*.35)
g=sum(np.exp(-(((u-l)/.16)**2+((v-.2)/.42)**2)) for l in(.2,.5,.8))[...,None]
c=c+np.array([120,92,52.])*g
im=Image.fromarray(c.clip(0,255).astype('u1')); d=ImageDraw.Draw(im)
cols=[(200,72,62),(240,184,72),(92,142,120),(76,110,160),(236,220,196),(170,96,130),(224,132,74),(120,150,80)]
def goods(y,s):
    x=30
    while x<W-60:
        k=rng.integers(5); q=cols[rng.integers(8)]; dk=tuple(int(a*.72) for a in q); w=int(s*rng.uniform(.7,1.2)); h=int(s*rng.uniform(.8,1.5))
        if k==0: d.rounded_rectangle([x,y-h,x+w,y],8,fill=q); d.rectangle([x,y-h*.62,x+w,y-h*.36],fill=(248,238,220))
        elif k==1: d.ellipse([x,y-w,x+w,y],fill=q); d.ellipse([x+w*.2,y-w*.85,x+w*.45,y-w*.6],fill=tuple(min(255,a+40) for a in q))
        elif k==2:
            for i in range(4): d.rectangle([x+i*w//4,y-h+rng.integers(12),x+(i+1)*w//4-2,y],fill=cols[rng.integers(8)])
        elif k==3: d.rounded_rectangle([x+w*.1,y-h*.8,x+w*.9,y],10,fill=(226,214,190)); d.rectangle([x+w*.05,y-h,x+w*.95,y-h*.78],fill=dk)
        else: d.polygon([(x,y),(x+w,y),(x+w*.8,y-h*.5),(x+w*.2,y-h*.5)],fill=(168,110,66)); d.ellipse([x+w*.1,y-h*.8,x+w*.5,y-h*.35],fill=q); d.ellipse([x+w*.45,y-h*.75,x+w*.9,y-h*.35],fill=dk)
        x+=w+int(rng.uniform(10,34))
for y in(230,390):
    d.rectangle([0,y,W,y+14],fill=(104,66,42)); d.rectangle([0,y+14,W,y+30],fill=(78,50,36)); goods(y,72)
d.rectangle([0,560,W,H],fill=(238,226,204)); 
for x in range(0,W,64): d.polygon([(x,560),(x+64,560),(x+32,600)],fill=(206,92,78) if (x//64)%2 else (90,140,130))
goods(560,104)
for l in(.2,.5,.8):
    x=int(l*W); d.line([(x,0),(x,70)],fill=(50,40,36),width=5); d.polygon([(x-44,108),(x+44,108),(x+20,68),(x-20,68)],fill=(60,96,92)); d.ellipse([x-18,98,x+18,130],fill=(255,240,190))
a=np.asarray(im).astype('f4')
s=((np.abs(u*1.5+v*.6-.55)<.10)*.13+(np.abs(u*1.5+v*.6-.72)<.025)*.12+(np.abs(u*1.5+v*.6-1.45)<.07)*.10)[...,None]
a=a*(1-s)+np.array([236,240,246.])*s
Image.fromarray(a.clip(0,255).astype('u1')).resize((512,320),Image.LANCZOS).save(OUT+'shopfront.png')
e=np.clip(.2+g[...,0]*.8,0,1); Image.fromarray((np.dstack([e*255,e*215,e*160])).clip(0,255).astype('u1')).resize((128,80)).save(OUT+'shopfront_glow.png')
