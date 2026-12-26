import bpy,sys,pickle,numpy as np
from mathutils import Vector
W=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=W+"/../A91_SUPRA_work/ref.blend"); dg=bpy.context.evaluated_depsgraph_get(); sc=bpy.context.scene
def at(n,x,pick):
    c=[]
    for l in pickle.load(open(W+"/cache/%s.pkl"%n,"rb"))["loops"]:
        l=np.array(l)
        for a,b in zip(l,np.roll(l,-1,0)):
            if (a[0]-x)*(b[0]-x)<0: t=(x-a[0])/(b[0]-a[0]); c.append(a+(b-a)*t)
    return pick(c,key=lambda p:p[2])
for nm,src,xs in (("lid","duck",np.r_[np.linspace(.296,.58,16),.588]),("corner","quarter",np.linspace(.600,.758,14))):
    G=[]
    for x in xs:
        a=at(src,x,min); b=at("lamp_R",x,max); row=[]
        d=b-a; n=Vector((0,-d[2],d[1])).normalized(); n=n if n.z>0 or n.y>0 else -n
        for t in np.linspace(0,1,9):
            p=Vector(a+d*t); h=sc.ray_cast(dg,p+n*.05,-n,distance=.1); row.append((*(h[1] if h[0] else p),h[4].name if h[0] else "-"))
        G.append(row)
        if len(G)%4==1: print("%s x%.3f"%(nm,x)," ".join("(%.0f %.0f %s)"%(r[1]*1e3,r[2]*1e3,r[3][-6:]) for r in row))
