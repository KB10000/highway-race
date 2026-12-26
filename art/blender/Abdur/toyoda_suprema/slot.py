import bpy,sys
from mathutils import Vector
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/suprema_rig.blend")
S={}
for o in bpy.data.objects:
    if o.type!="MESH" or o.name not in("Interior","Trim","InteriorTrim","Screens"): continue
    for x in (.352,.15,-.10,-.40):
        for p in o.data.polygons:
            q=[o.data.vertices[i].co for i in p.vertices]
            if min(v.x for v in q)<=x<=max(v.x for v in q):
                I=[]
                for a,b in zip(q,q[1:]+q[:1]):
                    if (a.x-x)*(b.x-x)<0: t=(x-a.x)/(b.x-a.x); I.append(a.lerp(b,t))
                if len(I)>=2 and all(-.80<v.y<-.44 and .70<v.z<.88 for v in I): S.setdefault(x,[]).append((o.name,[(round(v.y,3),round(v.z,3)) for v in I[:2]],tuple(round(c,1) for c in p.normal)))
for x in S:
    print("SL x",x)
    for r in sorted(S[x],key=lambda r:-r[1][0][1]): print("SL  ",*r)
