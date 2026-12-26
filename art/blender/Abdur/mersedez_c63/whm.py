import bpy,sys,numpy as np,pickle
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref_whole.blend")
for o in bpy.data.objects:
    if o.type!="MESH": continue
    M=np.array(o.matrix_world); v=np.array([x.co for x in o.data.vertices]); v=v@M[:3,:3].T+M[:3,3]
    for w,cy in(("F",-1.42),("R",1.42)):
        r=np.hypot(v[:,1]-cy,v[:,2]-.349); m=(v[:,0]>.55)&(r<.352)&(v[:,2]<.72)
        if m.sum()>150 and ("heel" in o.name or "yre" in o.name or "ire" in o.name or "im" in o.name or "rake" in o.name or "alip" in o.name): print(w,o.name,m.sum(),"x",v[m][:,0].min().round(3),v[m][:,0].max().round(3),"r",r[m].min().round(3),r[m].max().round(3))
print([o.name for o in bpy.data.objects][:60])
for n in("fender","quarter"):
    d=pickle.load(open(D+f"/cache/{n}.pkl","rb")); L=np.vstack(d["loops"])
    for cy in(-1.42,1.42):
        r=np.hypot(L[:,1]-cy,L[:,2]-.349); a=np.degrees(np.arctan2(L[:,2]-.349,L[:,1]-cy)); m=r<.45
        if m.sum(): print(n,[(int(q),round(x,3),round(rr,3)) for q,x,rr in sorted(zip(a[m],L[m][:,0],r[m]))][::3])
