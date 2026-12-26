# scan.py W chart : distances along a fan of rays, with a label for what was hit. Reference -> published size (1854 x 1292 x 4379 mm)
import bpy,sys,math,json,time,traceback
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
a=sys.argv[sys.argv.index("--")+1:]; D,CHN=a[0],a[1]; W=D+"/cache"; log=open(f"{W}/scan_{CHN}.log","w"); t0=time.time()
SX,SZ=.927/.938,1.292/1.315
KEY=[("Hood0a_Paint","hood"),("Wing0a_Paint","duck"),("Wing0a_Carbon","wingc"),("Kit0_Carbon","carbon"),("Kit0_Light","light"),("Kit0_WindowInside",None),("Kit0_Window","window"),("Kit0_Coloured","black"),("Hood0a_Coloured","hoodvent"),("Hood0a_Grille","hoodvent"),("Kit0_Base","base"),("Kit0_Paint","paint"),("Grille","grille"),("Badge","badge"),("ManufacturerPlate","plate")]
try:
    bpy.ops.wm.open_mainfile(filepath=D+"/../A91_SUPRA_work/ref.blend"); V=[];F=[];lab=[];names=[];NN=[]
    for o in bpy.data.objects:
        if o.type!="MESH" or not len(o.data.materials): continue
        k=next((b for a_,b in KEY if a_ in o.name),None)
        if not k: continue
        n=len(o.data.vertices); v=np.empty(n*3); o.data.vertices.foreach_get("co",v); v=v.reshape(-1,3)*[SX,1,SZ]
        q=np.round(v/2e-4).astype(int); _,inv=np.unique(q,axis=0,return_inverse=True); inv=inv.ravel(); par=list(range(inv.max()+1))
        def fd(i):
            while par[i]!=i: par[i]=par[par[i]]; i=par[i]
            return i
        for p in o.data.polygons:
            r=fd(inv[p.vertices[0]])
            for i in p.vertices[1:]: par[fd(inv[i])]=r
        root=np.array([fd(i) for i in inv]); u,c=np.unique(root,return_counts=True); nm={}
        for r,ct in zip(u,c):
            s=v[root==r]; lo,hi=s.min(0),s.max(0); t=k
            if k=="paint": t="shell" if ct>8000 else "bumper" if 4000<ct<5000 else "door" if 900<ct<960 and abs(s[:,0]).min()>.6 else "handle" if 300<ct<600 and lo[2]>.7 and hi[2]<.8 else "pmisc"
            if k=="black": t=f"black{ct}" if ct>200 else "bmisc"
            if k=="base": t=f"base{ct}" if ct>80 else "bsmall"
            if k=="light": t="lampF" if ct>1500 else "lampR" if 1200<ct<1300 else "lsmall"
            nm[r]=t
        cn=np.empty(len(o.data.loops)*3); o.data.corner_normals.foreach_get("vector",cn); cn=cn.reshape(-1,3)/[SX,1,SZ]; cn/=np.linalg.norm(cn,axis=1)[:,None]+1e-12; b=len(V); V+=[Vector(x) for x in v]; mn=[m.name for m in o.data.materials]
        for p in o.data.polygons:
            t=nm[root[p.vertices[0]]]; m=mn[p.material_index]
            if k=="window": t="glass" if "Window" in m else {"Light_Glass":"lensF","red_glass":"lensR","glass_surr":"surr","Orange_Glass":"lensO"}.get(m,m)
            cc=v[list(p.vertices)].mean(0)
            if abs(cc[0])>.775 and .80<cc[2]<1.15 and -.36<cc[1]<.12 and t not in("door","shell","hood"): continue   # mirrors
            if t not in names: names.append(t)
            F.append([i+b for i in p.vertices]); NN.append(cn[p.loop_start:p.loop_start+p.loop_total]); lab.append(names.index(t))
    order=sorted(names); lab=[order.index(names[i]) for i in lab]; names=order
    if CHN=="side": json.dump(names,open(W+"/labels.json","w"))
    bvh=BVHTree.FromPolygons(V,F); S=.0025; R=3.
    def bary(p,a,b,c):
        u=b-a; v=c-a; w=p-a; uu=u@u; uv=u@v; vv=v@v; wu=w@u; wv=w@v; D=uu*vv-uv*uv
        if abs(D)<1e-18: return np.array([1.,0,0])
        s=(vv*wu-uv*wv)/D; t=(uu*wv-uv*wu)/D; return np.array([1-s-t,s,t])
    def side(u,v):
        a=v/.7; d=Vector((math.cos(a),0,math.sin(a))); return Vector((.2,u,.7))+d*R,-d
    def front(u,v): a=u/.9; d=Vector((math.sin(a),-math.cos(a),0)); return Vector((0,-1.35,v))+d*R,-d
    def rear(u,v): a=u/.9; d=Vector((math.sin(a),math.cos(a),0)); return Vector((0,1.30,v))+d*R,-d
    def trunk(u,v): a=v/.6; d=Vector((0,math.cos(a),math.sin(a))); return Vector((u,1.55,.60))+d*R,-d
    def over(u,v): a=u/.9; d=Vector((math.sin(a),0,math.cos(a))); return Vector((0,v,.10))+d*R,-d
    dd_=1/math.hypot(.22,1)
    def corn(u,v): d=Vector((.22*dd_,-dd_,0)); return Vector((u,-1.0,v))+d*R,-d
    def corr(u,v): d=Vector((.22*dd_,dd_,0)); return Vector((u,1.0,v))+d*R,-d
    C=dict(fr0=(np.arange(.0,.95,S),np.arange(.08,.85,S),lambda u,v:(Vector((u,-1-R,v)),Vector((0,1,0)))),re0=(np.arange(.0,.95,S),np.arange(.08,1.10,S),lambda u,v:(Vector((u,1+R,v)),Vector((0,-1,0)))),corn=(np.arange(.0,.95,S),np.arange(.08,.85,S),corn),corr=(np.arange(.0,.95,S),np.arange(.08,1.10,S),corr),over=(np.arange(0,1.35,S),np.arange(-2.25,2.2,S),over),side=(np.arange(-2.25,2.2,S),np.arange(-.60,.95,S),side),top=(np.arange(0,.96,S),np.arange(-2.25,2.2,S),lambda u,v:(Vector((u,v,3.)),Vector((0,0,-1)))),front=(np.arange(0,1.45,S),np.arange(.08,1.0,S),front),rear=(np.arange(0,1.45,S),np.arange(.08,1.15,S),rear),trunk=(np.arange(0,.95,S),np.arange(-.15,1.0,S),trunk))
    us,vs,fn=C[CHN]; T=np.full((len(vs),len(us)),np.nan,np.float32); Lb=np.full(T.shape,-1,np.int16); NM=np.zeros((*T.shape,3),np.float32); P=np.array([tuple(x) for x in V])
    for j,v in enumerate(vs):
        for i,u in enumerate(us):
            o,d=fn(u,v); h=bvh.ray_cast(o,d,6)
            if h[0] is not None: 
                f=F[h[2]]; q=P[f]; n=NN[h[2]]; p=np.array(h[0]); t=h[3]
                if len(f)>3:   # pick the triangle of the fan that holds the point
                    best=None
                    for k in range(1,len(f)-1):
                        w=bary(p,q[0],q[k],q[k+1]); m=min(w)
                        if best is None or m>best[0]: best=(m,w,[0,k,k+1])
                    w=best[1]; q=q[best[2]]; n=n[best[2]]
                else: w=bary(p,*q)
                w=np.clip(w,0,1); w=w/w.sum(); nn=w@n; nn/=np.linalg.norm(nn)+1e-12; dv=np.array(d)
                if nn@dv>0: nn=-nn; n=-n
                e=(w[:,None]*-(((p-q)*n).sum(1)[:,None]*n)).sum(0)*.75; c=nn@dv   # curve the flat triangle the way its shading says it bends
                if abs(c)>.2: t+=float(np.clip((e@nn)/c,-.006,.006))
                T[j,i]=t; Lb[j,i]=lab[h[2]]; NM[j,i]=nn
    np.savez_compressed(f"{W}/scan_{CHN}.npz",T=T,L=Lb,N=NM,u=us,v=vs)
    rng=np.random.RandomState(7); C=rng.rand(len(names),3)*.7+.25; fixed=dict(shell=(.75,.75,.78),hood=(.55,.7,.9),bumper=(.6,.85,.6),door=(.9,.8,.55),duck=(.85,.6,.85)); 
    for k_,c_ in fixed.items():
        if k_ in names: C[names.index(k_)]=c_
    img=np.zeros((*Lb.shape,4),np.float32); img[...,3]=1; ok=Lb>=0; img[ok,:3]=C[Lb[ok]]
    c=np.zeros(T.shape)
    for dj,di in ((2,0),(0,2)): c=np.maximum(c,np.nan_to_num(np.abs(np.roll(T,(dj,di),(0,1))+np.roll(T,(-dj,-di),(0,1))-2*T),nan=.01))
    img[...,:3]*=np.clip(1-c/.0016,.12,1)[...,None]
    im=bpy.data.images.new("l",img.shape[1],img.shape[0]); im.pixels.foreach_set(img.ravel()); im.filepath_raw=f"{W}/lab_{CHN}.png"; im.file_format="PNG"; im.save()
    cnt=np.bincount(Lb[ok].ravel(),minlength=len(names)); log.write(" ".join(f"{n}:{k}" for n,k in zip(names,cnt) if k>30)+f"\n{T.shape} {time.time()-t0:.0f}s\n")
except Exception: log.write(traceback.format_exc())
log.write("done"); log.close()
