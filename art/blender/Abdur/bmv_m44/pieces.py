# pieces.py D : loose pieces of the reference, with boxes -> reference/pieces.txt ; numbers stay the same every run
import bpy,sys,numpy as np
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref_whole.blend"); out=[]
def comps(o,tol=2e-4):
    me=o.data; n=len(me.vertices); v=np.empty(n*3); me.vertices.foreach_get("co",v); v=v.reshape(-1,3); _,inv=np.unique(np.round(v/tol).astype(int),axis=0,return_inverse=True); inv=inv.ravel(); par=list(range(inv.max()+1))
    def fd(i):
        while par[i]!=i: par[i]=par[par[i]]; i=par[i]
        return i
    for p in me.polygons:
        r=fd(inv[p.vertices[0]])
        for i in p.vertices[1:]: par[fd(inv[i])]=r
    root=np.array([fd(i) for i in inv]); fr=np.array([root[p.vertices[0]] for p in me.polygons]); return v,root,fr
if __name__=="__main__":
    for o in sorted(bpy.data.objects,key=lambda o:o.name):
        if o.type!="MESH" or "Icos" in o.name or o.name[:5] in("Wheel","Brake"): continue
        v,root,fr=comps(o); us,c=np.unique(fr,return_counts=True)
        for k,(r,t) in enumerate(sorted(zip(us,c),key=lambda x:-x[1])):
            s=v[root==r]; a,b=s.min(0),s.max(0)
            if b[0]<-.02: continue
            out.append(f"{o.name:24} #{k:<4} f{t:5} x{a[0]:+.3f}..{b[0]:+.3f} y{a[1]:+.3f}..{b[1]:+.3f} z{a[2]:.3f}..{b[2]:.3f}")
    open(D+"/reference/pieces.txt","w").write("\n".join(out)); print(len(out))
