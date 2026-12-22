# plans a smooth way through the moving machines: plan(file) -> list of (s,u_world,y,t,clear)
import json,sys,numpy as np
def dist(parts,X,Y,Z):
    P=np.stack([X,Y,np.full_like(X,Z)],-1); best=np.full(X.shape,9.0); who=np.full(X.shape,-1)
    for i,(ty,g,z,kind,ms) in enumerate(parts):
        M=np.array(g[:9]).reshape(3,3); q=P@M.T+np.array(g[9:])
        if ty=='box':
            d=np.abs(q)-np.array(z)/2; d=np.linalg.norm(np.maximum(d,0),axis=-1)+np.minimum(d.max(-1),0)
        elif ty=='ball': d=np.linalg.norm(q,axis=-1)-z[0]
        elif ty=='rod':
            h=max(z[1]/2-z[0],0); d=np.sqrt(q[...,0]**2+(q[...,1]-np.clip(q[...,1],-h,h))**2+q[...,2]**2)-z[0]
        else:
            dz=np.abs(q[...,2])-z[2]/2; dr=z[0]-np.hypot(q[...,0],q[...,1])
            d=np.where(dz<=0,dr,np.where(dr<0,np.hypot(dz,np.minimum(dr,0)),np.hypot(dz,dr)))
        m=d<best; best=np.where(m,d,best); who=np.where(m,i,who)
    return best,who
def grids(L):
    xs=np.arange(-12.2,12.21,.2); ys=np.arange(0,10.6,.2); X,Y=np.meshgrid(xs,ys,indexing='ij'); G=[];W=[]
    for l in L:
        r=l['room']; d=np.minimum(np.minimum(r[4]-np.abs(X-l['c']),Y),r[5]-Y)
        if r[0]=='duct': d=5.2-np.hypot(X-l['c'],Y-5.2)
        # near a doorway the neighbour room counts too
        q=np.full(X.shape,9.0); w=np.full(X.shape,-1)
        for dz in (-1,-.5,0,.5):
            q2,w2=dist(l['parts'],X,Y+l['f'],-l['s']-dz); m=q2<q; q=np.where(m,q2,q); w=np.where(m,w2,w)
        G.append(np.minimum(d,q)); W.append(np.where(q<d,w,-1))
    for i in range(1,len(L)):
        if L[i]['room'][0:2]!=L[i-1]['room'][0:2]:
            m=np.minimum(G[i],G[i-1])
            for k in (i-1,i): G[k]=m
    return xs,ys,G,W
def plan(L,start,end,hard=.75,soft=1.8,wa=1.0,NU=4,NV=3,want=None,pull=1.0):
    xs,ys,G,W=grids(L); n=len(L); U=2*NU+1;V=2*NV+1; sh=(len(xs),len(ys),U,V)
    INF=1e9; C=np.full(sh,INF,np.float32); i0=int(round((start[0]+12.2)/.2)); j0=int(round(start[1]/.2)); C[i0,j0,NU,NV]=0
    back=[]
    dst=[ (a,b) for a in (-1,0,1) for b in (-1,0,1)]
    for k in range(1,n):
        # change slope, then move
        best=np.full(sh,INF,np.float32); arg=np.zeros(sh,np.int8)
        for ai,(a,b) in enumerate(dst):
            T=np.full(sh,INF,np.float32)
            su=slice(max(0,-a),U-max(0,a)); du=slice(max(0,a),U-max(0,-a)); sv=slice(max(0,-b),V-max(0,b)); dv=slice(max(0,b),V-max(0,-b))
            T[:,:,du,dv]=C[:,:,su,sv]+wa*(a*a*.25+b*b*.4)
            m=T<best; best=np.where(m,T,best); arg=np.where(m,ai,arg)
        N=np.full(sh,INF,np.float32)
        g=G[k]; pen=np.where(g<hard,INF,np.maximum(0,soft-g)**2*3.0).astype(np.float32)
        if k>=n-6: pen=np.where(ys[None,:]<end[1]+.24*(n-1-k)*2-.01,INF,0*pen).astype(np.float32)
        if k<6: pen=np.zeros_like(pen)
        if want is not None and k in want:
            tu,ty=want[k]; X,Y=np.meshgrid(xs,ys,indexing='ij'); pen=pen+(pull*(np.abs(X-L[k]['c']-tu)*.5+np.abs(Y-ty)*.35)).astype(np.float32)
        for a in range(U):
            for b in range(V):
                mu=a-NU; mv=b-NV; src=best[:,:,a,b]; t=np.full(src.shape,INF,np.float32)
                t[max(0,mu):len(xs)+min(0,mu),max(0,mv):len(ys)+min(0,mv)]=src[max(0,-mu):len(xs)-max(0,mu),max(0,-mv):len(ys)-max(0,mv)]
                N[:,:,a,b]=t+pen+.02*(mu*mu+mv*mv)
        back.append(arg); C=np.minimum(N,INF)
        if C.min()>=INF:
            print('STUCK at s=%.0f t=%.2f'%(L[k]['s'],L[k]['t']),set((p[3],p[4]) for p in L[k]['parts'])); return None
    # finish at the pad
    ie=int(round((end[0]+12.2)/.2)); je=int(round(end[1]/.2)); F=C[ie-1:ie+2,je:je+2]; q=np.unravel_index(F.argmin(),F.shape)
    if F.min()>=INF: print('no way to the pad'); return None
    st=(ie-1+q[0],je+q[1],q[2],q[3]); cost=F.min(); path=[]
    for k in range(n-1,-1,-1):
        i,j,a,b=st; l=L[k]; w=W[k][i,j]; path.append((l['s'],xs[i],ys[j],l['t'],G[k][i,j],l['parts'][w][3] if w>=0 else 'room',l['f']))
        if k==0: break
        pi,pj=i-(a-NU),j-(b-NV); d=dst[back[k-1][pi,pj,a,b]]; st=(pi,pj,a-d[0],b-d[1])
    path.reverse(); print('cost %.1f'%cost); return path
if __name__=='__main__':
    L=json.load(open(sys.argv[1])); s=[float(x) for x in sys.argv[2].split(',')]; e=[float(x) for x in sys.argv[3].split(',')]
    pull=float(sys.argv[4]) if len(sys.argv)>4 else 1.0
    hz=sorted(set(q[4] for l in L for q in l['parts'] if q[3] in('shutter','press','gear','paint','robot','toy','laser','ram','fan','crate') and not (q[3]=='crate' and False))); keep=[]
    for h in hz:
        near=[q for l in L for q in l['parts'] if q[4]==h]
        if len(near)<30 or (keep and h-keep[-1]<6): continue
        keep.append(h)
    want={}; pat=[(-3.6,3),(3.2,6.4),(-2.4,6.2),(3.8,2.6),(0.6,4.6)]
    for i,h in enumerate(keep):
        k=min(range(len(L)),key=lambda k:abs(L[k]['s']-h)); 
        for d in (0,):
            if 6<k+d<len(L)-6: want[k+d]=pat[i%5]
    print('hazards',len(keep))
    p=plan(L,s,e,want=want,pull=pull)
    if p:
        # stars: off the ring line, but open when the plane comes by
        xs,ys,G,W=grids(L); stars=[]; mids=[k for k in range(12,len(L)-14) if not any(abs(L[k]['s']-h)<5 for h in keep)]
        ns=2 if len(L)<300 else 4
        for q in range(ns):
            ks=mids[int(len(mids)*(q+.35)/ns):int(len(mids)*(q+.75)/ns)]; bestv=None
            for k in ks:
                X,Y=np.meshgrid(xs,ys,indexing='ij'); d=np.hypot(X-p[k][1],Y-p[k][2]); g=np.minimum(np.minimum(G[k],G[k-1]),G[k+1]); v=np.where((g>1.3)&(d<3.6)&(Y>1.0),d,-1); m=np.unravel_index(v.argmax(),v.shape)
                if bestv is None or v[m]>bestv[0]: bestv=(v[m],[float(L[k]['s']),float(xs[m[0]]),float(ys[m[1]])])
            if bestv and bestv[0]>2: stars.append(bestv[1])
        json.dump({'hazards':keep,'stars':stars},open(sys.argv[1].replace('.json','_h.json'),'w'))
        json.dump([[float(v) if not isinstance(v,str) else v for v in q] for q in p],open(sys.argv[1].replace('.json','_p.json'),'w'))
        P=np.array([q[1:3] for q in p]); print('sideways %.0f m, up/down %.0f m, straight-line hits: '%(np.abs(np.diff(P[:,0])).sum(),np.abs(np.diff(P[:,1])).sum()))
        print(' '.join('%d:%.1f,%.1f'%(q[0],q[1],q[2]) for q in p[::4]))
        for q in sorted(p[8:-4],key=lambda q:q[4])[:14]: print('s=%.0f u=%.1f y=%.1f t=%.1f clear=%.2f %s'%q[:6])
