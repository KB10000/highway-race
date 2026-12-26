# refprep.py D : raw.blend -> ref_whole.blend: one mesh per (part, material), metres, nose -Y, wheelbase 2.84, own normals kept
import bpy,sys,numpy as np,re
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/raw.blend"); bpy.context.view_layer.update()
G={}; ty=[]
for o in bpy.data.objects:
    if o.type!="MESH" or not len(o.data.vertices): continue
    M=np.array(o.matrix_world); me=o.data; n=len(me.vertices); v=np.empty(n*3); me.vertices.foreach_get("co",v); v=v.reshape(-1,3)@M[:3,:3].T+M[:3,3]
    cn=np.empty(len(me.loops)*3); me.corner_normals.foreach_get("vector",cn); cn=cn.reshape(-1,3)@np.linalg.inv(M[:3,:3]); cn/=np.linalg.norm(cn,axis=1)[:,None]+1e-12
    neg=np.linalg.det(M[:3,:3])<0; m=me.materials[0].name if me.materials else "-"
    P="Wheel" if "whee" in m else "Brake" if re.search("Tire",m) else re.search(r"(FrontKit|RearKit|Hood|Interior|Base|Door_[LR]|SteeringWheel|D_Body|Trunk|[A-Z][a-z]+Kit|Exhaust|Mirror|Bumper)",o.name)
    P=P if isinstance(P,str) else P.group(1) if P else o.name[:20]
    M_=re.sub(r"c63:|MAT_|Details_|_0000|_00\d|AMG_C63_","",m)
    if P=="Wheel": M_="tyre"; ty.append(v)
    F=[tuple(p.vertices) for p in me.polygons]; ls=[p.loop_start for p in me.polygons]
    g=G.setdefault((P,M_[:12]),dict(v=[],f=[],n=[],b=0)); b=g["b"]
    for f,l in zip(F,ls):
        r=range(len(f)); r=list(r)[::-1] if neg else r; g["f"].append(tuple(f[i]+b for i in r)); g["n"]+=[tuple(cn[l+i]) for i in r]
    g["v"].append(v); g["b"]+=n
c=np.array([(t.min(0)+t.max(0))/2 for t in ty]); xm=(c[:,0].min()+c[:,0].max())/2; ym=(c[:,1].min()+c[:,1].max())/2; S=2.84/(c[:,1].max()-c[:,1].min()); zg=min(t[:,2].min() for t in ty)
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; T=0; lo=np.full(3,9.);hi=-lo
COL={"Base":(.60,.62,.65),"tyre":(.05,.05,.055),"MAT1":(.06,.06,.07),"EXT1":(.3,.3,.32),"Lights1":(.85,.8,.75),"light_glass":(.8,.85,.9),"Glass1":(.1,.15,.2),"Tire_Hub1":(.35,.35,.37),"Tire_Disk1":(.5,.45,.45),"Tire_Brake1":(.6,.05,.05),"Carbon1":(.12,.12,.14),"Chassis":(.09,.09,.1),"INT1":(.35,.3,.28),"Grid03":(.15,.12,.02),"Grid01":(.02,.12,.15)}
for (P,m),g in sorted(G.items()):
    v=(np.concatenate(g["v"])-[xm,ym,zg])*S; me=bpy.data.meshes.new("m"); me.from_pydata(v.tolist(),[],g["f"]); me.polygons.foreach_set("use_smooth",[True]*len(me.polygons)); me.update()
    if len(me.loops)==len(g["n"]): me.normals_split_custom_set(g["n"])
    o=bpy.data.objects.new(f"{P}.{m}",me); o["part"]=P; o["mat"]=m; sc.collection.objects.link(o); t=sum(len(f)-2 for f in g["f"]); T+=t; k=next((c for q,c in COL.items() if q in m),(.7,0,.7)); mt=bpy.data.materials.new(m); mt.diffuse_color=(*k,1); mt.use_nodes=True; mt.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(*k,1); me.materials.append(mt); o.color=(*k,1)
    a,b=v.min(0),v.max(0); print(f"{P+'.'+m:28} t{t:6} "+" ".join(f"{p:+.2f}..{q:+.2f}" for p,q in zip(a,b)))
    if abs(a).max()<4: lo=np.minimum(lo,a); hi=np.maximum(hi,b)
print("scale",round(S,4),"total",T,"size",(hi-lo).round(3)); bpy.ops.wm.save_as_mainfile(filepath=D+"/reference/ref_whole.blend")
