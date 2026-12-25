import bpy,sys,math
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index('--')+1:]; D,B=A[:2]
#: steer +-28 deg with +-25 mm travel; rear +-25 mm
bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); fix=[o for o in bpy.context.scene.objects if o.type=="MESH" and o.name.split("_")[0] not in("Wheels","Rims","Brakes","Calipers")]
bv=[(o.name,BVHTree.FromPolygons([tuple(o.matrix_world@v.co) for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons])) for o in fix]
prof=[(.327,-.090),(.327,0),(.327,.090),(.3245,.106),(.3185,.1185),(.308,.1265),(.290,.129),(.3245,-.106),(.3185,-.1185),(.290,-.129)]
for y,steers in ((-1.36,tuple(range(-24,25,4))),(1.36,(0,))):
    lo={}
    for s in steers:
        for dz in (0,):
            M=Matrix.Translation((.78,y,.327+dz))@Matrix.Rotation(math.radians(s),4,"Z")
            vs=[];fs=[];n=48
            for r,x in sorted(prof,key=lambda q:q[1]): vs+=[tuple(M@Vector((x,r*math.cos(2*math.pi*i/n),r*math.sin(2*math.pi*i/n)))) for i in range(n)]
            for k in range(len(prof)-1): fs+=[(k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i) for i in range(n)]
            t=BVHTree.FromPolygons(vs,fs)
            for nm,b in bv:
                ov=len(b.overlap(t)); mn=min(b.find_nearest(Vector(v),.06)[3] or 1 for v in vs)
                if ov: lo.setdefault(nm,[]).append((s,dz,"HIT",ov))
                elif mn<.004: lo.setdefault(nm,[]).append((s,dz,f"{mn*1000:.0f}mm"))
    print("tyre",y,"clear" if not lo else {k:v[:6] for k,v in lo.items()})

