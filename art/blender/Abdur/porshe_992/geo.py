import sys,pickle,numpy as np
D=sys.argv[sys.argv.index("--")+1]; G=lambda n:pickle.load(open(D+f"/cache/{n}.pkl","rb"))
for n in("door","glass_D","glass_Q","frame","dframe","quarter","roof","hatch","windshield","surr"):
    d=G(n); 
    for l in d["loops"]:
        L=np.array(l); k=max(1,len(L)//16); print(n,len(L),"min",L.min(0).round(3).tolist(),"max",L.max(0).round(3).tolist()); 
        if n in("glass_D","glass_Q","hatch","windshield","dframe"): print("   ",[tuple(p) for p in L[::k].round(3).tolist()])
import bpy
from mathutils import Vector
bpy.ops.wm.open_mainfile(filepath=D+"/p992_test.blend"); dg=bpy.context.evaluated_depsgraph_get(); s=bpy.context.scene
for y in(-.7,-.5,-.3,0,.3,.55,.7,.9,1.1,1.3):
    r=[]
    for z in(.25,.30,.40,.6,.8,.9,.95,1.0,1.1,1.2):
        h=s.ray_cast(dg,Vector((1.5,y,z)),Vector((-1,0,0))); r.append(round(h[1].x,3) if h[0] else None)
    print("OUT x y",y,r)
print("ROOFz",[(y,[round(s.ray_cast(dg,Vector((x,y,2)),Vector((0,0,-1)))[1].z,3) for x in(0,.3,.5)]) for y in(-.6,-.4,-.2,0,.3,.6,.9,1.1,1.3,1.5,1.7,1.85)])
