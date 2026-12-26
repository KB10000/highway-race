import bpy,sys,numpy as np
W=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=W+"/reference/ref.blend")
for o in bpy.data.objects:
    if o.type!="MESH": continue
    n=len(o.data.vertices); v=np.empty(n*3); o.data.vertices.foreach_get("co",v); v=v.reshape(-1,3); M=np.array(o.matrix_world); v=v@M[:3,:3].T+M[:3,3]
    par=list(range(n))
    q=np.round(v/2e-4).astype(int); _,inv=np.unique(q,axis=0,return_inverse=True); inv=inv.ravel(); par=list(range(inv.max()+1))
    def fd(i):
        while par[i]!=i: par[i]=par[par[i]]; i=par[i]
        return i
    for p in o.data.polygons:
        r=fd(inv[p.vertices[0]])
        for i in p.vertices[1:]: par[fd(inv[i])]=r
    root=np.array([fd(i) for i in inv]); u,c=np.unique(root,return_counts=True)
    for r,ct in zip(u,c):
        s=v[root==r]; lo,hi=s.min(0),s.max(0); m=(lo+hi)/2
        if lo[0]<.3: continue
        t=None
        if .78<lo[0]+.1 and lo[2]>.82 and hi[2]<1.15 and -.95<m[1]<-.4 and ct>25: t="MIR"
        elif .3<m[1]<.9 and .70<m[2]<.82 and lo[0]>.78 and hi[1]-lo[1]<.35: t="HANDLE"
        elif abs(m[1]+1.235)<.12 and lo[0]>.55 and m[2]<.6 and ct>60: t="WHF"
        if t and ct>20: print(t,o.name[-28:],ct,lo.round(3).tolist(),hi.round(3).tolist())
