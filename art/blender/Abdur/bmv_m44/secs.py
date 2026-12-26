# secs.py D "p1,p2,.." axis val [tol]... : print cross sections of reference pieces: points where edges cross a plane, sorted
import bpy,sys,numpy as np
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref_n.blend")
for q in A[1:]:
    ps,ax,val=q.split(":"); ax="xyz".index(ax); O=[k for k in range(3) if k!=ax]
    for p in ps.split(","):
        o=bpy.data.objects[p]; v=np.empty(len(o.data.vertices)*3); o.data.vertices.foreach_get("co",v); v=v.reshape(-1,3); e=np.empty(len(o.data.edges)*2,int); o.data.edges.foreach_get("vertices",e); e=e.reshape(-1,2)
        for w in val.split("/"):
            w=float(w); a,b=v[e[:,0]],v[e[:,1]]; m=(a[:,ax]-w)*(b[:,ax]-w)<0; a,b=a[m],b[m]
            if not len(a): continue
            P=a+(b-a)*((w-a[:,ax])/(b[:,ax]-a[:,ax]))[:,None]; P=np.unique(np.round(P[:,O],3),axis=0); c=P.mean(0); print(p,"xyz"[ax],w,len(P)," ".join(f"{x:.3f},{y:.3f}" for x,y in P[:46]))
