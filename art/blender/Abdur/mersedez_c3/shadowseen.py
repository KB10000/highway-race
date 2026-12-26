# black liner (Shadow) seen from inside the cabin with back faces hidden, like in the game. args: work blend
import bpy,sys,math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from collections import Counter
a=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=a[0]+"/"+a[1])
DBL={"RearGlass","Hatch","HatchDark","TrimFront"}
V=[];F=[];N=[]
for o in bpy.data.objects:
    if o.type!="MESH" or "Glass" in o.name or o.name in("Lens",): continue
    b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]
    for p in o.data.polygons: F.append(tuple(i+b for i in p.vertices)); N.append(o.name)
t=BVHTree.FromPolygons(V,F)
def see(o,d):
    p=o.copy(); 
    for _ in range(40):
        h,n,i,_d=t.ray_cast(p,d)
        if h is None: return None
        if n.dot(d)<0 or N[i] in DBL: return h,n,i
        p=h+d*1e-4
C=Counter(); G=Counter(); tot=0; faces=set()
for ex,ey,ez in((.345,.265,1.145),(.345,.36,1.10),(-.345,.265,1.145),(0,.9,1.12)):
    e=Vector((ex,ey,ez))
    for i in range(240):
        for j in range(120):
            th=2*math.pi*i/240; ph=-1.2+2.4*j/120
            d=Vector((math.cos(th)*math.cos(ph),math.sin(th)*math.cos(ph),math.sin(ph))); r=see(e,d); tot+=1
            if r and N[r[2]]=="Shadow":
                faces.add(r[2]); h,n,_=r; r2=see(h+d*1e-4,d); k=(N[r2[2]],round((r2[0]-h).length*1000/5)*5) if r2 else ("none",0)
                C[k[0]]+=1; G[(round(h.x*5)/5,round(h.y*5)/5,round(h.z*5)/5)]+=1
print("SS rays",tot,"shadow",sum(C.values()),"faces",len(faces)); print("SS behind",C.most_common(8)); print("SS where",G.most_common(24))
