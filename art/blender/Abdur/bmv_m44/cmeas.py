import bpy,sys,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref_whole.blend")
def tree(f):
    V=[];F=[]
    for o in bpy.data.objects:
        if o.type=="MESH" and f(o.name):
            b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]; F+=[[i+b for i in p.vertices] for p in o.data.polygons]
    return BVHTree.FromPolygons(V,F)
gl=lambda n:"lass" in n
IN=tree(lambda n:n.startswith("Interior") or n.startswith("D_Body")); DR=tree(lambda n:n.startswith("Door_L") and not gl(n)); AL=tree(lambda n:not gl(n) and not n.startswith("Steer")); 
def r(T,p,d,a): h=T.ray_cast(Vector(p),Vector(d)); return round(h[0][a],3) if h[0] else None
print("DASH y(z) from rear"); zs=[.52,.56,.60,.64,.68,.70,.72,.74,.76,.78,.80,.82,.84,.86,.88,.90,.92,.94]
print("z",zs)
for x in(.0,.08,.14,.17,.22,.345,.47,.55,.62,.68,-.14,-.17,-.22,-.35,-.50,-.62,-.68): print("x",x,[r(IN,(x,-.12 if x>-.05 and x<.6 and False else -.05,z),(0,-1,0),1) for z in zs])
ys=[-.80,-.72,-.66,-.60,-.56,-.52,-.48,-.44,-.42,-.40,-.38,-.36,-.34]
print("DASH top z(y)",ys)
for x in(0,.10,.22,.345,.50,.62,-.3,-.62): print("x",x,[r(IN,(x,y,1.02),(0,0,-1),2) for y in ys])
ys=[-.42,-.36,-.30,-.25,-.20,-.15,-.10,-.05,0,.05,.1,.2,.3,.4,.5,.6]; print("CONSOLE z(y)",ys)
for x in(0,.05,.09,.11,.13,.15,.20): print("x",x,[r(IN,(x,y,.80),(0,0,-1),2) for y in ys])
ys=[-.70,-.60,-.50,-.40,-.30,-.20,-.10,0,.10,.20,.30,.40,.50,.60]; zs=[.30,.36,.42,.48,.54,.58,.62,.66,.70,.74,.78,.82,.86,.90,.94]
print("CARD x(z)",zs)
for y in ys: print("y",y,[r(DR,(.45,y,z),(1,0,0),0) for z in zs])
print("SEAT cushion z(y) x .345",[(y,r(IN,(.345,y,.75),(0,0,-1),2)) for y in(-.10,-.05,0,.1,.2,.3,.4)],"x .52",[(y,r(IN,(.53,y,.75),(0,0,-1),2)) for y in(-.05,.1,.2,.3)])
print("BACK y(z) x .345",[(z,r(IN,(.345,0.0,z),(0,1,0),1)) for z in(.55,.6,.7,.8,.9,1.0,1.1,1.2)],"halfw",[(z,r(IN,(.345,.30+.5*(z-.5),z),(1,0,0),0)) for z in(.6,.7,.8,.9,1.0,1.1)])
print("BENCH y(z) x .35",[(z,r(IN,(.35,.80,z),(0,1,0),1)) for z in(.45,.5,.55,.6,.65,.7,.8,.9,.95,1.0,1.05)],"x0",[(z,r(IN,(0,.80,z),(0,1,0),1)) for z in(.4,.5,.6,.7,.8,.9,1.0)])
print("BENCH z(y) x .35",[(y,r(IN,(.35,y,.80),(0,0,-1),2)) for y in(.6,.65,.7,.8,.9,1.0,1.1)],"x0",[(y,r(IN,(0,y,.80),(0,0,-1),2)) for y in(.6,.7,.8,.9,1.0)])
print("SHELF",[(y,r(IN,(.2,y,1.10),(0,0,-1),2)) for y in(1.15,1.25,1.35,1.45,1.55,1.65,1.75)],"side",[(y,r(AL,(0.3,y,1.0),(1,0,0),0)) for y in(1.0,1.2,1.4,1.6)])
print("FLOOR",[(x,y,r(IN,(x,y,.45),(0,0,-1),2)) for x,y in((.35,-.7),(.35,-.5),(.35,-.3),(.35,.70),(.62,-.4),(0.0,.65))],"toe",[(z,r(IN,(.4,-.4,z),(0,-1,0),1)) for z in(.25,.35,.45,.55)])
print("ROOF",[(y,r(AL,(.0,y,.98),(0,0,1),2),r(AL,(.35,y,1.0),(0,0,1),2)) for y in(-.2,-.1,0,.2,.4,.6,.8,1.0)])
print("REARSIDE x",[(y,[r(AL,(.45,y,z),(1,0,0),0) for z in(.35,.5,.6,.7,.8,.9,1.0)]) for y in(.7,.8,.9,1.0,1.1)])
print("PEDAL",[l.strip() for l in open(D+"/reference/pieces.txt") if "Interior.c63Base" in l][:6])
