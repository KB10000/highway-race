# phase.py D blend : every place where two parts cross, grouped, with how much of it can be seen (outside / from the seats)
import bpy,sys,math,json
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import intersect_tri_tri_2d
a=sys.argv[sys.argv.index("--")+1:]; D=a[0]
bpy.ops.wm.open_mainfile(filepath=D+"/"+a[1])
O=[o for o in bpy.data.objects if o.type=="MESH" and not o.hide_render]
M={}; allV=[];allF=[]; own=[]
for o in O:
    me=o.data; me.calc_loop_triangles(); V=[o.matrix_world@v.co for v in me.vertices]; F=[tuple(t.vertices) for t in me.loop_triangles]
    M[o.name]=(V,F,BVHTree.FromPolygons(V,F)); b=len(allV); allV+=V; allF+=[tuple(i+b for i in f) for f in F]; own+=[o.name]*len(F)
T=BVHTree.FromPolygons(allV,allF)
def seg(A,B):
    # points where edges of one triangle go through the other
    P=[]
    for X,Y in((A,B),(B,A)):
        n=(Y[1]-Y[0]).cross(Y[2]-Y[0])
        if n.length<1e-12: continue
        n.normalize()
        for i in range(3):
            p,q=X[i],X[(i+1)%3]; dp=n.dot(p-Y[0]); dq=n.dot(q-Y[0])
            if dp*dq>=0: continue
            r=p.lerp(q,dp/(dp-dq))
            ok=all((Y[(k+1)%3]-Y[k]).cross(r-Y[k]).dot(n)>=-1e-9 for k in range(3))
            if ok: P.append(r)
    return P
eyes=[Vector((x*5,y*5,z)) for x,y in [(math.cos(t*math.pi/8),math.sin(t*math.pi/8)) for t in range(16)] for z in(.5,1.5,3.5)]+[Vector((0,0,7)),Vector((0,-4,5)),Vector((0,4,5))]
seat=[Vector((x,y,z)) for x in(-.36,0,.36) for y in(.0,.25,.9) for z in(1.05,1.2)]
sol={"Glass","RearGlass","LampCover"}
def vis(p,E):
    n=0
    for e in E:
        d=p-e; L=d.length; d/=L; o=e.copy(); left=L-.004; ok=True
        for _ in range(8):
            h=T.ray_cast(o,d,left)
            if h[0] is None: break
            if own[h[2]] in sol: s=h[3]+.0005; o=o+d*s; left-=s; 
            else: ok=False;break
            if left<=0: break
        n+=ok
    return n
N=sorted(M); out=[]
for i,x in enumerate(N):
    for y in N[i+1:]:
        pr=M[x][2].overlap(M[y][2])
        if not pr: continue
        pts=[]
        for f,g in pr:
            A=[M[x][0][k] for k in M[x][1][f]]; B=[M[y][0][k] for k in M[y][1][g]]
            P=seg(A,B)
            if len(P)>=2: pts.append((P[0]+P[1])/2)
            elif P: pts.append(P[0])
        # clusters on a 4 cm grid
        G={}
        for p in pts: G.setdefault((round(abs(p.x)/.04),round(p.y/.04),round(p.z/.04)),[]).append(p)
        seen=set()
        for k0 in list(G):
            if k0 in seen: continue
            st=[k0]; seen.add(k0); C=[]
            while st:
                k=st.pop(); C+=G[k]
                for dx in(-1,0,1):
                    for dy in(-1,0,1):
                        for dz in(-1,0,1):
                            q=(k[0]+dx,k[1]+dy,k[2]+dz)
                            if q in G and q not in seen: seen.add(q); st.append(q)
            S=C[::max(1,len(C)//40)]
            vo=[(vis(p,eyes),p) for p in S]; vi=[(vis(p,seat),p) for p in S]
            so=sum(v>0 for v,_ in vo)/len(S); si=sum(v>0 for v,_ in vi)/len(S)
            best=max(vo+vi,key=lambda t:t[0])[1]
            lo=[min(abs(p.x) if t==0 else p[t] for p in C) for t in range(3)]; hi=[max(abs(p.x) if t==0 else p[t] for p in C) for t in range(3)]
            out.append(dict(a=x,b=y,n=len(C),out=round(so,2),ins=round(si,2),lo=[round(v,3) for v in lo],hi=[round(v,3) for v in hi],at=[round(v,3) for v in best],pts=[[round(v,4) for v in p] for p in C]))
json.dump(out,open(D+"/cache/phase.json","w"))
out.sort(key=lambda c:-max(c["out"],c["ins"]))
for c in out:
    if max(c["out"],c["ins"])>0: print(c["a"],"x",c["b"],"n",c["n"],"seen out",c["out"],"in",c["ins"],"box",c["lo"],c["hi"],"at",c["at"])
print("hidden groups",sum(max(c["out"],c["ins"])==0 for c in out))
