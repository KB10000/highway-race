import bpy,sys,numpy as np
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref_n.blend")
def sec(p,ax,w):
    o=bpy.data.objects[p]; v=np.empty(len(o.data.vertices)*3); o.data.vertices.foreach_get("co",v); v=v.reshape(-1,3); e=np.empty(len(o.data.edges)*2,int); o.data.edges.foreach_get("vertices",e); e=e.reshape(-1,2); a,b=v[e[:,0]],v[e[:,1]]; m=(a[:,ax]-w)*(b[:,ax]-w)<0; a,b=a[m],b[m]
    return a+(b-a)*((w-a[:,ax])/(b[:,ax]-a[:,ax]))[:,None] if len(a) else np.zeros((0,3))
f=lambda P,k:"-" if not len(P) else f"{P[:,k].min():.3f}..{P[:,k].max():.3f}"
for x in (.79,.81,.83,.85,.87,.90,.93,.96,.985,1.0,1.015,1.025,1.033): print("M",x,*[f"{n}: y {f(P,1)} z {f(P,2)}" for n,p in (("cap","p0570"),("blk","p0556"),("gls","p0572"),("body","p0559")) for P in [sec(p,0,x)]])
for z in (.95,.965,.98): print("arm z",z,f(sec("p0555",2,z),0),f(sec("p0555",2,z),1))
for y in (-.55,-.45,-.40): print("sail y",y,f(sec("p0582",1,y),0),f(sec("p0582",1,y),2))
for p in ("p0584","p0286"):
    for y in np.linspace(*((.01,.215) if p=="p0584" else (.905,1.115)),5): P=sec(p,1,y); print(p,round(y,3),"x",f(P,0),"z",f(P,2))
# wheel pieces
for l in open(D+"/reference/pieces.txt"):
    if any(k in l for k in ("Rims","Tires","Rotors","Caliper","lambert1")) and " [0." in l and "-1." in l.split("[")[1]: print(l.strip()[:110])
