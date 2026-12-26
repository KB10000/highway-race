# seamleak.py D blend : looks at the whole car from many directions and reports narrow slits through which one sees more than 25 cm deeper than on both sides
import bpy,sys,math,collections
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; D,B,k,K=A[0],A[1],int(A[2]),int(A[3]); bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); V=[];F=[];S=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]
    for p in o.data.polygons: F.append([b+i for i in p.vertices]); S.append(o.name)
T=BVHTree.FromPolygons(V,F); H=.004; out=collections.defaultdict(list); dirs=[(az,el) for el in(-6,8,28,55) for az in range(0,181,20)]
for q,(az,el) in enumerate(dirs):
    if q%K!=k: continue
    d=Vector((math.sin(math.radians(az))*math.cos(math.radians(el)),-math.cos(math.radians(az))*math.cos(math.radians(el)),math.sin(math.radians(el)))); r=(-d).to_track_quat("-Z","Y"); X=r@Vector((1,0,0)); Y=r@Vector((0,1,0)); c=Vector((0,0,.72))
    U=[(v-c).dot(X) for v in V]; W=[(v-c).dot(Y) for v in V]; us=np.arange(min(U),max(U),H*1.5); ws=np.arange(min(W),max(W),H); G=np.full((len(us),len(ws)),9.); I=np.full(G.shape,-1)
    for i,u in enumerate(us):
        a=c+X*u+d*6
        for j,w in enumerate(ws):
            h=T.ray_cast(a+Y*w,-d)
            if h[0]: G[i,j]=h[3]-6; I[i,j]=h[2]
    for ax in(0,1):
        g=G if ax==0 else G.T; n=2
        for s in(1,2):
            m=(g[s*0+s:-s]>g[:-2*s]+.25)&(g[s:-s]>g[2*s:]+.25)&(abs(g[:-2*s]-g[2*s:])<.03)
            for i,j in zip(*np.where(m)):
                a,b=(i+s,j) if ax==0 else (j,i+s); p0=c+X*us[a if ax==0 else a]+Y*ws[b]+d*0; ib=I[a,b]; tn='SKY' if ib<0 else S[ib]
                if any(k_ in tn for k_ in('Interior','Shadow','Trim','Diffuser','Seats','Wheels','Tire','Underbody','Engine')): continue
                na=S[I[(i,j) if ax==0 else (j,i)]]; q0=(c+X*us[i if ax==0 else a]+Y*ws[b if ax==0 else i])-d*(G[(i,j) if ax==0 else (j,i)]); out[(na,tn,round(abs(q0.x)/.05)*.05,round(q0.y/.1)*.1,round(q0.z/.1)*.1)].append((az,el))
for key,v in sorted(out.items(),key=lambda x:-len(x[1]))[:40]: print("SLIT",len(v),key[0],"->",key[1],tuple(round(x,2) for x in key[2:]),"dirs",collections.Counter(v).most_common(2))
print("SLITDONE",k,sum(map(len,out.values())))
