# scan.py D chart : distance along a fan of rays to the outside skin + which reference piece was hit (measuring only)
import bpy,sys,math,json,time
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D,CHN=sys.argv[sys.argv.index("--")+1:][:2]; W=D+"/cache"; t0=time.time()
BODY="Paint.1017"; MATS=("Paint","Window","Coloured","Light","Grille","Badge","Carbon","Base","Manuf","Textured")
bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref.blend"); V=[];F=[];lab=[];names=[];NN=[]
for o in bpy.data.objects:
    if o.type!="MESH" or not o.name.startswith(MATS): continue
    k=o.name.split(".")[1]
    me=o.data; n=len(me.vertices); v=np.empty(n*3); me.vertices.foreach_get("co",v); v=v.reshape(-1,3)
    if v[:,0].max()<-.02: continue
    if v[:,0].min()>.78 and v[:,1].min()>-.66 and v[:,1].max()<-.42 and v[:,2].min()>.86: continue   # mirror
    t=o.name; names.append(t)
    cn=np.empty(len(me.loops)*3); me.corner_normals.foreach_get("vector",cn); cn=cn.reshape(-1,3); bb=len(V); V+=[Vector(x) for x in v]
    for p in me.polygons:
        if max(abs(v[i][0]) for i in p.vertices)>.935 and -.66<v[p.vertices[0]][1]<-.42: continue
        F.append([i+bb for i in p.vertices]); NN.append(cn[p.loop_start:p.loop_start+p.loop_total]); lab.append(len(names)-1)
bvh=BVHTree.FromPolygons(V,F); S=.0025; R=3.; P=np.array([tuple(x) for x in V])
def front(u,v): a=u/.9; d=Vector((math.sin(a),-math.cos(a),0)); return Vector((0,-1.35,v))+d*R,-d
def rear(u,v): a=u/.9; d=Vector((math.sin(a),math.cos(a),0)); return Vector((0,1.30,v))+d*R,-d
def over(u,v): a=u/.9; d=Vector((math.sin(a),0,math.cos(a))); return Vector((0,v,.10))+d*R,-d
def trunk(u,v): a=v/.6; d=Vector((0,math.cos(a),math.sin(a))); return Vector((u,1.45,.60))+d*R,-d
us,vs,fn=dict(over=(np.arange(0,1.42,S),np.arange(-2.27,2.36,S),over),front=(np.arange(0,1.45,S),np.arange(.10,1.05,S),front),rear=(np.arange(0,1.45,S),np.arange(.14,1.18,S),rear),deck=(np.arange(0,.95,S),np.arange(-.15,1.0,S),trunk))[CHN]
T=np.full((len(vs),len(us)),np.nan,np.float32); Lb=np.full(T.shape,-1,np.int16); NM=np.zeros((*T.shape,3),np.float32)
def bary(p,a,b,c):
    u=b-a; v=c-a; w=p-a; uu=u@u; uv=u@v; vv=v@v; wu=w@u; wv=w@v; D_=uu*vv-uv*uv
    if abs(D_)<1e-18: return np.array([1.,0,0])
    s=(vv*wu-uv*wv)/D_; t=(uu*wv-uv*wu)/D_; return np.array([1-s-t,s,t])
for j,v in enumerate(vs):
    for i,u in enumerate(us):
        o,d=fn(u,v); h=bvh.ray_cast(o,d,4)
        if h[0] is None: continue
        f=F[h[2]]; q=P[f]; n=NN[h[2]]; p=np.array(h[0]); t=h[3]
        if len(f)>3:
            best=None
            for k in range(1,len(f)-1):
                w=bary(p,q[0],q[k],q[k+1]); m=min(w)
                if best is None or m>best[0]: best=(m,w,[0,k,k+1])
            w=best[1]; q=q[best[2]]; n=n[best[2]]
        else: w=bary(p,*q)
        w=np.clip(w,0,1); w=w/w.sum(); nn=w@n; nn/=np.linalg.norm(nn)+1e-12; dv=np.array(d)
        if nn@dv>0: nn=-nn; n=-n
        e=(w[:,None]*-(((p-q)*n).sum(1)[:,None]*n)).sum(0)*.75; c=nn@dv
        if abs(c)>.2: t+=float(np.clip((e@nn)/c,-.004,.004))
        T[j,i]=t; Lb[j,i]=lab[h[2]]; NM[j,i]=nn
json.dump(names,open(f"{W}/labels.json","w"))
np.savez_compressed(f"{W}/scan_{CHN}.npz",T=T,L=Lb,N=NM,u=us,v=vs)
rng=np.random.RandomState(7); C=rng.rand(len(names),3)*.7+.25; C[next(i for i,n in enumerate(names) if n==BODY)]=(.75,.75,.78); img=np.zeros((*Lb.shape,4),np.float32); img[...,3]=1; ok=Lb>=0; img[ok,:3]=C[Lb[ok]]; c=np.zeros(T.shape)
for dj,di in ((2,0),(0,2)): c=np.maximum(c,np.nan_to_num(np.abs(np.roll(T,(dj,di),(0,1))+np.roll(T,(-dj,-di),(0,1))-2*T),nan=.01))
img[...,:3]*=np.clip(1-c/.0016,.12,1)[...,None]
# pixel grid every 100 px, to read seams off
img[::100,::4,:3]=(1,1,0); img[::4,::100,:3]=(1,1,0)
if CHN=="over": img=img.transpose(1,0,2)[::-1]
im=bpy.data.images.new("l",img.shape[1],img.shape[0]); im.pixels.foreach_set(np.ascontiguousarray(img).ravel()); im.filepath_raw=f"{W}/lab_{CHN}.png"; im.file_format="PNG"; im.save()
cnt=np.bincount(Lb[ok].ravel(),minlength=len(names)); print(CHN,T.shape,f"{time.time()-t0:.0f}s"," ".join(f"{n}:{k}:{(C[i]*255).astype(int).tolist()}" for i,(n,k) in sorted(enumerate(zip(names,cnt)),key=lambda x:-x[1][1]) if k>300))
