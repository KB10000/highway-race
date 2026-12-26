# unsliver.py (Mersedez C3): takes away the 4 mm strip of bumper skin (and its dark backing) left in front of the lip under the middle intake
import bpy,bmesh,numpy as np
from mathutils import Vector
bpy.ops.wm.open_mainfile(filepath="m44_test.blend")
ly=lambda x: float(np.interp(abs(x),[0,.15,.30,.42,.47],[-2.124,-2.123,-2.107,-2.083,-2.068]))
for n in ("Body","Shadow"):
    o=bpy.data.objects[n]; M=o.matrix_world; bm=bmesh.new(); bm.from_mesh(o.data)
    D=[]
    for f in bm.faces:
        c=M@f.calc_center_median(); P=[M@v.co for v in f.verts]
        if abs(c.x)<.47 and all(.219<p.z<.2365 for p in P) and c.y<ly(c.x)-.008: D.append(f)
    if n=="Body":      # outer fog opening: the bumper's loose corner follows the edge down to the lip
        K=0
        for v in bm.verts:
            p=M@v.co
            if abs(abs(p.x)-.804)<.0025 and abs(p.y+1.892)<.004 and abs(p.z-.259)<.002: v.co=M.inverted()@Vector((.822 if p.x>0 else -.822,-1.861,.260)); K+=1
        print("UNSLIVER corner",K)
    bmesh.ops.delete(bm,geom=D,context="FACES"); print("UNSLIVER",n,len(D)); bm.to_mesh(o.data); bm.free()
bpy.ops.wm.save_mainfile()
