# scan.py W chart : distances along a fan of rays, with a label for what was hit. Reference -> published size (1854 x 1292 x 4379 mm)
import bpy,sys,math,json,time,traceback
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
a=sys.argv[sys.argv.index("--")+1:]; D,CHN=a[0],a[1]; W=D+"/cache"; log=open(f"{W}/scan_{CHN}.log","w"); t0=time.time()
EXT="body_sedan door_FL door_RL_sedan bumper_F_amg headlight_L headlightglass_halogen_L bumper_RAMG trunk_sedan hood avant roof_sedan fender_L taillight_euro_L lajsnaFL lajsnaRL windshield rearglass_sedan doorglass_FL doorglass_RL_sedan".split()
try:
    bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref_n.blend"); V=[];F=[];lab=[];names=[];NN=[]
    for q in EXT:
        o=bpy.data.objects["w204_"+q]; n=len(o.data.vertices); v=np.empty(n*3); o.data.vertices.foreach_get("co",v); v=v.reshape(-1,3)
        cn=np.empty(len(o.data.loops)*3); o.data.corner_normals.foreach_get("vector",cn); cn=cn.reshape(-1,3); cn/=np.linalg.norm(cn,axis=1)[:,None]+1e-12; b=len(V); V+=[Vector(x) for x in v]; mn=[m.name.replace("w204_","") for m in o.data.materials]
        for p in o.data.polygons:
            t=q+"|"+mn[p.material_index]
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
    def front(u,v): a=u/.9; d=Vector((math.sin(a),-math.cos(a),0)); return Vector((0,-1.42,v))+d*R,-d
    def rear(u,v): a=u/.9; d=Vector((math.sin(a),math.cos(a),0)); return Vector((0,1.45,v))+d*R,-d
    def trunk(u,v): a=v/.6; d=Vector((0,math.cos(a),math.sin(a))); return Vector((u,1.75,.60))+d*R,-d
    def over(u,v): a=u/.9; d=Vector((math.sin(a),0,math.cos(a))); return Vector((0,v,.10))+d*R,-d
    dd_=1/math.hypot(.22,1)
    def corn(u,v): d=Vector((.22*dd_,-dd_,0)); return Vector((u,-1.1,v))+d*R,-d
    def corr(u,v): d=Vector((.22*dd_,dd_,0)); return Vector((u,1.1,v))+d*R,-d
    def nose(u,v): a=v/.8; d=Vector((0,-math.cos(a),math.sin(a))); return Vector((u,-1.0,.20))+d*R,-d
    C=dict(nose=(np.arange(0,.95,S),np.arange(.0,1.50,S),nose),fr0=(np.arange(.0,.95,S),np.arange(.12,.95,S),lambda u,v:(Vector((u,-1.1-R,v)),Vector((0,1,0)))),re0=(np.arange(.0,.95,S),np.arange(.12,1.12,S),lambda u,v:(Vector((u,1.1+R,v)),Vector((0,-1,0)))),corn=(np.arange(.0,.95,S),np.arange(.12,.95,S),corn),corr=(np.arange(.0,.95,S),np.arange(.12,1.12,S),corr),over=(np.arange(0,1.35,S),np.arange(-2.32,2.52,S),over),side=(np.arange(-2.32,2.52,S),np.arange(-.60,.95,S),side),top=(np.arange(0,.96,S),np.arange(-2.32,2.52,S),lambda u,v:(Vector((u,v,3.)),Vector((0,0,-1)))),front=(np.arange(0,1.45,S),np.arange(.12,1.05,S),front),rear=(np.arange(0,1.45,S),np.arange(.12,1.15,S),rear),trunk=(np.arange(0,.95,S),np.arange(-.15,1.0,S),trunk))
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
