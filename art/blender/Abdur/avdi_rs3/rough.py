# rough.py blend : finds shading faults on the painted panels: (a) one point with several shadings 4-28 deg apart on faces that lie flat to each other, (b) shading that leans away from its face more than 14 deg. Clusters within 5 cm.
import bpy,sys,numpy as np
D,B=sys.argv[sys.argv.index("--")+1:][:2]; bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); TG=list(bpy.context.scene["tags"]); H=[]
for o in bpy.data.objects:
    if o.type!="MESH" or not o.name.startswith(("Body","Roof")) or "tag" not in o.data.attributes: continue
    m=o.data; t=m.attributes["tag"].data; cn=m.corner_normals; S={}
    for p in m.polygons:
        g=TG[t[p.index].value]
        if p.center.x<-.02 or p.area<2e-6: continue
        for l in p.loop_indices:
            c=m.vertices[m.loops[l].vertex_index].co; S.setdefault((g,round(c.x,4),round(c.y,4),round(c.z,4)),[]).append((np.array(cn[l].vector),np.array(p.normal),p.area))
    for k,L in S.items():
        for i,(a,fa,A) in enumerate(L):
            e=np.degrees(np.arccos(min(1,a@fa)))
            if e>14 and A>2e-5: H.append((e*A**.5*20,"lean",e,k))
            for b,fb,Bb in L[:i]:
                d=np.degrees(np.arccos(min(1,a@b))); f=np.degrees(np.arccos(min(1,fa@fb)))
                if 4<d<28 and f<d*1.0+3 and min(A,Bb)>8e-6: H.append((d*min(A,Bb)**.5*20,"split",d,k))
H.sort(key=lambda h:-h[0]); C=[]
for h in H:
    p=np.array(h[3][1:])
    for c in C:
        if c[0]==h[3][0] and np.linalg.norm(c[1]-p)<.05: c[2]+=h[0]; c[3]+=1; break
    else: C.append([h[3][0],p,h[0],1,h[1],h[2]])
C.sort(key=lambda c:-c[2]); print("ROUGH",len(H),"clusters",len(C))
for c in C[:70]: print("R",c[0],c[1].tolist(),"score",round(c[2],1),"n",c[3],c[4],round(c[5]))
