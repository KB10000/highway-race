# skyup.py D blend : straight rays from below that reach the sky inside the car's outline
import sys,bpy,numpy as np; from mathutils import Vector
D,B=sys.argv[sys.argv.index("--")+1:][:2]; bpy.ops.wm.open_mainfile(filepath=D+"/"+B); s=bpy.context.scene; dg=bpy.context.evaluated_depsgraph_get(); import collections
G=("Glass","LampCover"); C=collections.OrderedDict(); N=0
for y in np.arange(-2.30,2.36,.008):
    X=np.arange(0,.93,.004); hit=[]
    for x in X:
        h=s.ray_cast(dg,Vector((x+.0007,y,-.5)),Vector((0,0,1)),distance=5); hit.append(bool(h[0]))
    if not any(hit): continue
    m=max(i for i,q in enumerate(hit) if q)
    for i in range(m):
        if not hit[i]: k=(round(X[i],2),round(y,1)); C.setdefault(k,[0,y,y]); C[k][0]+=1; C[k][2]=y; N+=1
print("UP total",N)
for k,v in sorted(C.items(),key=lambda q:-q[1][0])[:14]: print("UP",k,v[0],"%.3f..%.3f"%(v[1],v[2]))
