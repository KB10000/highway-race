import bpy,sys,math,colorsys,pickle
import numpy as np
from mathutils import Vector
D=sys.argv[sys.argv.index("--")+1]; W=D+"/reference"; P=pickle.load(open(W+"/pieces_raw.pkl","rb"))
ty=[p for p in P if "Tire1" in p[1]]; T=np.vstack([p[2] for p in ty]); Q=np.vstack([p[2][np.unique(np.concatenate([np.array(t) for t,_ in p[3]]))] for p in P if 'paint14' in p[1]]); XM=(Q[:,0].min()+Q[:,0].max())/2; YM=(T[:,1].min()+T[:,1].max())/2
P=[(a,b,(v-[XM,YM,0])*[-1,-1,1],f,cn*[-1,-1,1]) for a,b,v,f,cn in P]; ty=[p for p in P if "Tire1" in p[1]]; T=np.vstack([p[2] for p in ty]);
V=T; ext=lambda s: (V[(V[:,1]<0)==s].min(0),V[(V[:,1]<0)==s].max(0))
(a0,b0),(a1,b1)=ext(True),ext(False); yf,yr=(a0+b0)[1]/2,(a1+b1)[1]/2; S=2.825/(yr-yf); ym=(yf+yr)/2; zg=T[:,2].min(); print("scale",S,"ym",ym,"tyre dia F/R",(b0-a0)[1]*S,(b1-a1)[1]*S,"z",(b0-a0)[2]*S)
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; out=[]; k=0
for nm,mt,v,f,cn in P:
    v=(v-[0,ym,zg])*S; mt=mt.replace("1Mtl","").replace("Meshes","")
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
        N=[tuple(cn[l+i]) for t,l in fs for i in range(len(t))]; me.normals_split_custom_set(N)
        o=bpy.data.objects.new(f"{mt}.{k:04}",me); o["mat"]=mt; o["n"]=len(fs); sc.collection.objects.link(o); a,b=s.min(0),s.max(0); tr=sum(len(t)-2 for t,_ in fs)
        o.color=(*colorsys.hsv_to_rgb((k*.618)%1,.35+.6*((k*.37)%1),.5+.5*((k*.71)%1)),1); o["tr"]=tr
        out.append((mt,k,tr,a,b)); k+=1
with open(W+"/pieces.txt","w") as g:
    for mt,k,tr,a,b in out: g.write(f"{mt:14} {k:04} t{tr:5} x{a[0]:+.3f}..{b[0]:+.3f} y{a[1]:+.3f}..{b[1]:+.3f} z{a[2]:.3f}..{b[2]:.3f}\n")
bpy.ops.wm.save_as_mainfile(filepath=W+"/ref.blend",compress=True)
print(len(out),"pieces")
