# pickv.py D blend W H "dx,dy,dz,x,y,z,size:x/y .." : like pick.py for the flat views of vs.py
import sys; D=sys.argv[sys.argv.index("--")+1]; s=open(D+"/pick.py").read()
s=s.replace('p=Vector(q[:3]); m=(Vector(q[3:6])-p).to_track_quat("-Z","Y")','dd=Vector(q[:3]).normalized(); p=Vector(q[3:6])+dd*8; m=(-dd).to_track_quat("-Z","Y")').replace("k=36/q[6]/W; d=m@Vector(((x-W/2)*k,-(y-H/2)*k,-1)).normalized(); o=p.copy()","k=q[6]/W; d=-dd; o=p+m@Vector(((x-W/2)*k,-(y-H/2)*k,0))")
exec(compile(s,"pick","exec"))
