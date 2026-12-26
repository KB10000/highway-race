# zoom.py D blend out cols "dx,dy,dz,x,y,z,size" ... : free close-ups in one sheet, reading order, with what is hit at the centre of each tile
import sys,runpy
A=sys.argv[sys.argv.index("--")+1:]; D,B,OUT,C=A[:4]; V=[tuple(map(float,a.split(","))) for a in A[4:]]; C=int(C)
src=open(D+"/fullscan.py").read(); a=src.index("Y=["); b=src.index("W,H=420,300")
S="ends"; pre=src[:a].replace("D,B,S=A[:3]","S='z'")
exec(compile(pre,"pre","exec")); import os
for o_ in list(bpy.data.objects):
    if o_.name in os.environ.get("HIDE","").split(","): bpy.data.objects.remove(o_,do_unlink=True)
T=[((v[0],v[1],v[2]),(v[3],v[4],v[5]),v[6]) for v in V]
rest=src[b:].replace("W,H=420,300","W,H=640,440").replace("n=9 if S[:4]==\"side\" else 5 if S==\"ends\" else 8","n=C").replace('compare/scan_{S}.jpg','compare/'+OUT+'.jpg').replace("_scan_{S}","_zoom_"+OUT)
exec(compile(rest,"rest","exec"))
dg=bpy.context.evaluated_depsgraph_get()
for i,(d,c,sc) in enumerate(T):
    d=Vector(d).normalized(); h=s.ray_cast(dg,Vector(c)+d*6,-d); print("HIT",i+1,h[4].name if h[0] else None,tuple(round(v,3) for v in h[1]))
