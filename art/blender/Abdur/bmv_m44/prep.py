# prep.py D : reference/ref.blend -> ref_n.blend : metres, nose -Y, ground z=0, origin midway between the axles; doubled faces dropped
import bpy,sys,re,json,numpy as np,bmesh
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref.blend"); bpy.context.view_layer.update()
P=json.load(open(D+"/reference/parts.json")); big=[p for p in P if "Tires1" in p["mats"] or "Tires2" in p["mats"]]
lo=np.array([p["lo"] for p in big]); hi=np.array([p["hi"] for p in big]); c=(lo+hi)/2; f=c[:,1]<100; zf,zr=lo[f,2].min(),lo[~f,2].min()
yf=(lo[f,1].min()+hi[f,1].max())/2; yr=(lo[~f,1].min()+hi[~f,1].max())/2; xm=47.515; S=2.856/(yr-yf); print("AX",yf,yr,"zlow",zf,zr,"tyre d",hi[f,2].max()-zf,hi[~f,2].max()-zr,"S",S,"xm",xm)
Z=min(zf,zr); out=[]
C=dict(Base1=(.55,.58,.62),ChromeTrims=(.7,.71,.73),Windows=(.08,.12,.16),RedMain=(.6,.03,.03),BrakeLightsGlass=(.6,.03,.03),HeadLightsGlass=(.8,.82,.85),DRLs=(.95,.95,.8),Interior1=(.13,.13,.14),Mirrors=(.4,.45,.5),Rims1=(.3,.3,.32),Rims2=(.5,.5,.52),Grille1=(.05,.05,.06),Black1=(.05,.05,.055),Calipers=(.1,.2,.6),Misc4=(.3,.6,.3),Misc5=(.7,.5,.2),Misc3=(.6,.3,.6),lambert1=(.3,.5,.6),Default_Material=(.6,.6,.3))
n0=n1=0
for o in list(bpy.data.objects):
    M=o.matrix_world.copy(); me=o.data; mn=[m.name for m in me.materials]
    if all("edge_color" in m for m in mn): bpy.data.objects.remove(o,do_unlink=True); continue
    b=bmesh.new(); b.from_mesh(me); b.transform(M)
    for v in b.verts: v.co=((v.co.x-xm)*S,(v.co.y-(yf+yr)/2)*S,(v.co.z-Z)*S)
    n0+=len(b.faces); bmesh.ops.remove_doubles(b,verts=b.verts,dist=2e-5); seen=set(); dl=[]
    for q in b.faces:
        k=frozenset(v.index for v in q.verts)
        (dl.append(q) if k in seen or len(k)<3 else seen.add(k))
    bmesh.ops.delete(b,geom=dl,context="FACES"); n1+=len(b.faces); b.to_mesh(me); b.free(); o.matrix_world.identity(); me.polygons.foreach_set("use_smooth",[True]*len(me.polygons)); me.set_sharp_from_angle(angle=.6)
    v=np.empty(len(me.vertices)*3); me.vertices.foreach_get("co",v); v=v.reshape(-1,3)
    if len(v): out.append((o.name,len(me.polygons),v.min(0).round(3).tolist(),v.max(0).round(3).tolist(),",".join(mn)))
for m in bpy.data.materials: m.use_nodes=False; m.diffuse_color=(*C.get(m.name,(.2,.2,.21)),1); m.roughness=.3 if m.name=="Base1" else .45
open(D+"/reference/pieces.txt","w").write("\n".join(f"{a} {b:6} {c} {d} {e}" for a,b,c,d,e in sorted(out,key=lambda q:-q[1])))
L=np.array([q[2] for q in out]);H=np.array([q[3] for q in out]); print("faces",n0,n1,"box",L.min(0),H.max(0)); mc={}
for q in out: mc[q[4]]=mc.get(q[4],0)+q[1]
print(mc); bpy.ops.wm.save_as_mainfile(filepath=D+"/reference/ref_n.blend",compress=True)
