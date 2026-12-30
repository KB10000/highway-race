# cedge.py D : open edge points of the paint near the front bonnet corner (x>0)
import bpy,sys,collections
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_test.blend"); T=list(bpy.context.scene["tags"]); o=bpy.data.objects["Body"]; t=o.data.attributes["tag"].data; V=o.data.vertices
for n in ("p_hood","p_fender","p_bumper_F"):
    C=collections.Counter(); K=lambda i:tuple(round(c,4) for c in V[i].co)
    for p in o.data.polygons:
        if T[t[p.index].value]!=n: continue
        for a,b in p.edge_keys: C[tuple(sorted((K(a),K(b))))]+=1
    P=sorted({q for e,c in C.items() if c==1 for q in e if .29<q[0]<.45 and q[1]<-2.03 and q[2]>.545}); print("CE",n,P)
