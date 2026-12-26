# prep2.py D : ref.blend (whole parts) -> loose pieces "Mat.0001", pieces.txt (boxes); saved back as reference/ref.blend (whole one kept as ref_whole.blend)
import bpy,sys,os,colorsys,re
import numpy as np
D=sys.argv[sys.argv.index("--")+1]; W=D+"/reference"; src=W+"/ref_whole.blend"
if not os.path.exists(src): bpy.ops.wm.open_mainfile(filepath=W+"/ref.blend"); bpy.ops.wm.save_as_mainfile(filepath=src)
bpy.ops.wm.open_mainfile(filepath=src)
SH={"polySurface1":"WheelFL","polySurface204":"WheelFR","polySurface407":"WheelRL","polySurface541":"WheelRR","polySurface679":"CalFL","polySurface781":"CalFR","polySurface883":"CalRL","polySurface1001":"CalRR"}
P=[]
for o in list(bpy.data.objects):
    if o.type!="MESH": continue
    me=o.data; n=len(me.vertices); v=np.empty(n*3); me.vertices.foreach_get("co",v); v=v.reshape(-1,3)
    cn=np.empty(len(me.loops)*3); me.corner_normals.foreach_get("vector",cn); cn=cn.reshape(-1,3)
    m=re.match(r"RS3:([A-Za-z0-9]+)_Geo",o.name); nm=m.group(1) if m else SH.get(o.name,"Cal")
    P.append((nm,v,[(tuple(p.vertices),p.loop_start) for p in me.polygons],cn))
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; out=[]; k=0
for nm,v,f,cn in sorted(P,key=lambda x:x[0]):
    q=np.round(v/2.5e-4).astype(int); _,inv=np.unique(q,axis=0,return_inverse=True); inv=inv.ravel(); par=list(range(inv.max()+1))
    def fd(a):
        while par[a]!=a: par[a]=par[par[a]]; a=par[a]
        return a
    for t,_ in f:
        a=fd(inv[t[0]])
        for i in t[1:]: par[fd(inv[i])]=a
    comp={}
    for t,l in f: comp.setdefault(fd(inv[t[0]]),[]).append((t,l))
    for fs in sorted(comp.values(),key=lambda x:-len(x)):
        u=np.unique(np.concatenate([np.array(t) for t,_ in fs])); s=v[u]; mp={i:j for j,i in enumerate(u)}
        me=bpy.data.meshes.new("m"); me.from_pydata([tuple(x) for x in s],[],[tuple(mp[i] for i in t) for t,_ in fs]); me.polygons.foreach_set("use_smooth",[True]*len(me.polygons)); me.update()
        me.normals_split_custom_set([tuple(cn[l+i]) for t,l in fs for i in range(len(t))])
        o=bpy.data.objects.new(f"{nm}.{k:04}",me); o["mat"]=nm; o["n"]=len(fs); sc.collection.objects.link(o); a,b=s.min(0),s.max(0); tr=sum(len(t)-2 for t,_ in fs)
        o.color=(*colorsys.hsv_to_rgb((k*.618)%1,.35+.6*((k*.37)%1),.5+.5*((k*.71)%1)),1); o["tr"]=tr; out.append((nm,k,tr,a,b)); k+=1
with open(W+"/pieces.txt","w") as g:
    for mt,k,tr,a,b in out: g.write(f"{mt:14} {k:04} t{tr:5} x{a[0]:+.3f}..{b[0]:+.3f} y{a[1]:+.3f}..{b[1]:+.3f} z{a[2]:.3f}..{b[2]:.3f}\n")
bpy.ops.wm.save_as_mainfile(filepath=W+"/ref.blend",compress=True); print(len(out),"pieces")
