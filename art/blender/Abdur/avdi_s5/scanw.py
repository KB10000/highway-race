# scanw.py D : wheel measuring only: lathe profile of tyre and rim, depth scan of the face, one 72 degree sector averaged over 5 arms -> cache/sector.npz + png
import bpy,sys,math,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D=sys.argv[sys.argv.index("--")+1]; W=D+"/cache"; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref.blend"); O=[]
for o in bpy.data.objects:
    if o.type!="MESH" or not o.name.startswith(("Meshpart","Tire","Rotor","Caliper")): continue
    v=np.array([o.matrix_world@x.co for x in o.data.vertices])
    if v[:,0].mean()<0 or v[:,1].mean()>0: continue
    O.append((o.name,v,[tuple(p.vertices) for p in o.data.polygons]))
print([(n,len(f)) for n,_,f in O])
R=next(v for n,v,f in O if n.startswith("Meshpart") and len(f)>2000); rr=lambda v:np.hypot(v[:,1]-c[1],v[:,2]-c[2]); c=(R.min(0)+R.max(0))/2; print("rim centre",c,"half",(R.max(0)-R.min(0))/2)
q=R-R.mean(0); far=np.hypot(R[:,1]-c[1],R[:,2]-c[2]); L=R[(far>far.max()-.004)&(R[:,0]>.85)]; A=np.c_[L[:,1]-c[1],L[:,2]-c[2],np.ones(len(L))]; k=np.linalg.lstsq(A,L[:,0],rcond=None)[0]; print("lip tilt deg y,z",np.degrees(k[:2]),"x",k[2])
for n,v,f in O:
    v[:,0]-=(v[:,1]-c[1])*k[0]+(v[:,2]-c[2])*k[1]
    r=rr(v); P=np.unique(np.round(np.c_[r,v[:,0]]/.002).astype(int),axis=0)*.002
    if n.startswith("Tire"): print("PROF",n," ".join(f"{a:.3f}/{b:.3f}" for a,b in P[np.lexsort((P[:,0],-P[:,1]))][:70]))
    print(n,len(f),"r",r.min().round(4),r.max().round(4),"x",v[:,0].min().round(4),v[:,0].max().round(4))
V=[];F=[]
for n,v,f in O:
    if n.startswith(("Rotor","Caliper","Tire")) : continue
    b=len(V); V+=[Vector((x[0]-.780,x[1]-c[1],x[2]-c[2])) for x in v]; F+=[[i+b for i in p] for p in f]
b=BVHTree.FromPolygons(V,F); S=.0015; g=np.arange(-.279,.2791,S); T=np.full((len(g),len(g)),np.nan)
for j,z in enumerate(g):
    for i,y in enumerate(g):
        if math.hypot(y,z)>.278: continue
        h=b.ray_cast(Vector((.5,y,z)),Vector((-1,0,0)),2)
        if h[0]: T[j,i]=h[0].x
np.savez(W+"/wheel.npz",T=T,g=g)
def png(a,nm):
    im=np.ones((*a.shape,4),np.float32); im[...,:3]=a[...,None] if a.ndim==2 else a; i=bpy.data.images.new("w",a.shape[1],a.shape[0]); i.pixels.foreach_set(im.ravel()); i.filepath_raw=W+"/"+nm; i.file_format="PNG"; i.save()
gy,gx=np.gradient(np.nan_to_num(T,nan=-.1)); a=np.clip(.55+(gx-gy)*60,.05,1); a[np.isnan(T)]=0; png(a.repeat(2,0).repeat(2,1),"wheel.png")
# angle of the arms: 5-fold correlation
n0=np.nan_to_num(T,nan=-.2); 
def pol(rad,th): i=np.round((rad*np.cos(th)-g[0])/S).astype(int); j=np.round((rad*np.sin(th)-g[0])/S).astype(int); return n0[j.clip(0,len(g)-1),i.clip(0,len(g)-1)]
th=np.arange(0,2*math.pi,math.radians(.5)); prof=np.mean([pol(r_,th) for r_ in np.arange(.13,.23,.004)],0); s5=np.mean([np.roll(prof,-144*i) for i in range(5)],0)[:144]; print("5fold std within",np.std([np.roll(prof,-144*i)[:144] for i in range(5)],0).mean()); print("sector x mean by 3 deg",[round(float(x)*1000) for x in s5[::6]])
