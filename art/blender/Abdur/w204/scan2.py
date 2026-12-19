import bpy, sys, math, json, time, traceback
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
W=sys.argv[sys.argv.index("--")+1]
log=open(W+"/scan2.log","w"); t0=time.time()
EXT=["w204_body_sedan","w204_door_FL","w204_door_RL_sedan","w204_bumper_F_amg","w204_headlight_L","w204_headlightglass_halogen_L","w204_bumper_RAMG","w204_trunk_sedan","w204_hood","w204_avant","w204_roof_sedan","w204_fender_L","w204_taillight_euro_L","w204_lajsnaFL","w204_lajsnaRL","w204_windshield","w204_rearglass_sedan","w204_doorglass_FL","w204_doorglass_RL_sedan"]
try:
    bpy.ops.wm.open_mainfile(filepath=W+"/ref.blend")
    exec(open(W+"/norm.py").read(),globals()); log.write(f"SX {SX:.4f} SY {SY:.4f} SZ {SZ:.4f}\n")
    V=[];F=[];lab=[];names=[]
    for n in EXT:
        o=bpy.data.objects.get(n)
        if not o: log.write("missing "+n+"\n"); continue
        b=len(V); V+=[NORM(o.matrix_world@v.co) for v in o.data.vertices]
        ms=[m.name for m in o.data.materials]
        for p in o.data.polygons:
            F.append([i+b for i in p.vertices]); k=n.replace("w204_","")+"|"+ms[p.material_index].replace("w204_","")
            if k not in names: names.append(k)
            lab.append(names.index(k))
    bvh=BVHTree.FromPolygons(V,F)
    S=0.0025
    def scan(name,us,vs,fn):
        T=np.full((len(vs),len(us)),np.nan,np.float32); Lb=np.full(T.shape,-1,np.int16)
        for j,v in enumerate(vs):
            for i,u in enumerate(us):
                o,d=fn(u,v); h=bvh.ray_cast(o,d,6)
                if h[0] is not None: T[j,i]=h[3]; Lb[j,i]=lab[h[2]]
        np.savez_compressed(f"{W}/scan_{name}.npz",T=T,L=Lb,u=us,v=vs); log.write(f"{name} {T.shape} {time.time()-t0:.0f}s\n"); log.flush()
    R=3.0
    # SIDE: angle round the y axis through (x=.2,z=.7); v = angle*0.7
    def side(u,v):
        a=v/.7; d=Vector((math.cos(a),0,math.sin(a))); return Vector((.2,u,.7))+d*R,-d
    scan("side",np.arange(-2.3,2.6,S),np.arange(-.55,.9,S),side)
    scan("top",np.arange(0,.95,S),np.arange(-2.3,2.6,S),lambda u,v:(Vector((u,v,3.)),Vector((0,0,-1))))
    def front(u,v):
        a=u/.9; d=Vector((math.sin(a),-math.cos(a),0)); return Vector((0,-1.35,v))+d*R,-d
    scan("front",np.arange(0,1.5,S),np.arange(.1,1.0,S),front)
    def rear(u,v):
        a=u/.9; d=Vector((math.sin(a),math.cos(a),0)); return Vector((0,1.65,v))+d*R,-d
    scan("rear",np.arange(0,1.5,S),np.arange(.1,1.2,S),rear)
    def trunk(u,v):
        a=v/.6; d=Vector((0,math.cos(a),math.sin(a))); return Vector((u,1.70,.62))+d*R,-d
    scan("trunk",np.arange(0,.80,S),np.arange(-.12,1.08,S),trunk)
    json.dump(names,open(W+"/labels.json","w"))
    # false-colour maps
    rng=np.random.RandomState(4); C=rng.rand(len(names),3)*.75+.2
    for n in ("side","top","front","rear"):
        z=np.load(f"{W}/scan_{n}.npz"); L=z["L"]; T=z["T"]; img=np.zeros((*L.shape,4),np.float32); img[...,3]=1
        ok=L>=0; img[ok,:3]=C[L[ok]]
        gy,gx=np.gradient(np.nan_to_num(T,nan=0)); sh=np.clip(1-60*np.abs(gx-np.median(gx))*0.5-60*np.abs(gy)*.2,.35,1); img[...,:3]*=sh[...,None]
        if n=="top": img=np.rot90(img,1).copy()
        im=bpy.data.images.new(n,img.shape[1],img.shape[0]); im.pixels.foreach_set(img.ravel()); im.filepath_raw=f"{W}/lab_{n}.png"; im.file_format="PNG"; im.save()
        for k in np.unique(L[ok]):
            jj,ii=np.where(L==k); 
            if len(ii)>60: pass
    log.write("done")
except Exception: log.write(traceback.format_exc())
log.close()
