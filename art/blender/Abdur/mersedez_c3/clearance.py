# clearance.py D in.blend out.blend : doors and boot swing without touching anything (only hidden rubber and lining move), and a calm paint edge round the boot
import bpy,sys,math
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
D,B,OUT=sys.argv[sys.argv.index("--")+1:][:3]; bpy.ops.wm.open_mainfile(filepath=D+"/"+B); O={o.name:o for o in bpy.data.objects if o.type=="MESH"}
key=lambda v:tuple(round(c,5) for c in v)
def same(o):
    d={}
    for v in o.data.vertices: d.setdefault(key(v.co),[]).append(v.index)
    return d
def comps(o):
    par=list(range(len(o.data.polygons)))
    def fd(a):
        while par[a]!=a: par[a]=par[par[a]]; a=par[a]
        return a
    d={}
    for p in o.data.polygons:
        for i in p.vertices: d.setdefault(key(o.data.vertices[i].co),[]).append(p.index)
    for L in d.values():
        for b in L[1:]: par[fd(b)]=fd(L[0])
    return [fd(i) for i in range(len(par))]
def tr(o,M=None): return BVHTree.FromPolygons([(M@v.co if M else v.co.copy()) for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons])
def shift(o,faces,d):
    s=same(o); K={key(o.data.vertices[i].co) for f in faces for i in o.data.polygons[f].vertices}
    for k in K:
        for i in s[k]: o.data.vertices[i].co+=d
# 1. paint edge of the boot opening: relax along the edge, on both sides of the gap alike, stay on the panel
def relax(name):
    o=O[name]; me=o.data; s=same(o); E={}
    for p in me.polygons:
        for a,b in p.edge_keys: k=frozenset((key(me.vertices[a].co),key(me.vertices[b].co))); E[k]=E.get(k,0)+1
    N={}
    for k,c in E.items():
        if c==1 and len(k)==2:
            a,b=k; N.setdefault(a,[]).append(b); N.setdefault(b,[]).append(a)
    T=tr(o); P={k:Vector(k) for k in N}
    S=[k for k in N if len(N[k])==2 and .36<abs(k[0])<.72 and 1.72<k[1]<2.24 and .83<k[2]<1.09]; mv=0
    for it in range(14):
        Q={}
        for k in S:
            a,b=(P[q] for q in N[k])
            if (a-P[k]).length<1e-6 or (b-P[k]).length<1e-6: continue
            if (P[k]-a).angle(b-P[k])>math.radians(50): continue      # a real corner stays
            u=(b-a); t=max(.25,min(.75,(P[k]-a).dot(u)/u.length_squared)); Q[k]=P[k].lerp(a+u*t,.5)
        for k,v in Q.items():
            d=v-Vector(k)
            if d.length>.0045: v=Vector(k)+d*(.0045/d.length)
            P[k]=v
    for k in S:
        h=T.find_nearest(P[k])[0]; mv=max(mv,(h-Vector(k)).length)
        for i in s[k]: me.vertices[i].co=h
    print("CL edge",name,len(S),"moved up to %.1f mm"%(mv*1000))

# 2. what still touches: hidden rubber gives way a millimetre at a time
SETS=[("Door_"+s,(g*.872,-.748,.60),(0,0,1),("DoorDark_"+s,"DoorTrim_"+s,"DoorCards_"+s,"Door_"+s,"MirrorShell_"+s),[-g*a for a in(.5,1,2,3,5,8,12,18,25,32,40,50,58)],Vector((-g*.002,0,0))) for s,g in(("L",1),("R",-1))]
SETS.append(("Hatch",(0,1.735,1.095),(1,0,0),("Hatch","HatchDark"),[.5,1,2,3,5,8,12,18,32,46,60],Vector((0,0,-.0015))))
CS={}
DARK=("Trim","Shadow","Interior","InteriorTrim","TrimFront")
for g,p,ax,mv,A,d in SETS:
    tot={}
    for it in range(34):
        F={}; H={}; n=0; TS={s:tr(O[s]) for s in DARK+("Body",)}
        for m in mv:
            if m not in O: continue
            for a in A:
                M=Matrix.Translation(p)@Matrix.Rotation(math.radians(a),4,ax)@Matrix.Translation(-Vector(p)); t=tr(O[m],M)
                for s,b in TS.items():
                    for i,j in t.overlap(b):
                        n+=1
                        if s=="Body":
                            if "Dark" in m: H.setdefault(m,set()).add(i)
                        else: F.setdefault(s,set()).add(j)
        print("CL",g,"round",it,"touching",n,{k:len(v) for k,v in F.items()},{k:len(v) for k,v in H.items()})
        if not n: break
        for s,f in F.items():
            rear={j for j in f if g!="Hatch" and s=="Shadow" and O[s].data.polygons[j].center.y>.4}
            if rear: C=CS.setdefault(s,comps(O[s])); W={C[j] for j in rear}; rear={j for j,q in enumerate(C) if q in W and C.count(q)<=30} or rear
            shift(O[s],f-rear,d)
            if rear: shift(O[s],rear,Vector((0,.0015,0)))
        for m,f in H.items():
            for i in f:
                c=O[m].data.polygons[i].center; shift(O[m],[i],Vector((-math.copysign(.001,c.x),0,-.0005 if g=="Hatch" else 0)))
# 3. hidden lining out of the pieces it runs into: the end that pokes through is drawn back to the surface
def poke(P,Q):
    n=(Q[1]-Q[0]).cross(Q[2]-Q[0])
    if n.length<1e-9: return None
    n.normalize(); d=[(p-Q[0]).dot(n) for p in P]; hi=max(max(d),0); lo=max(-min(d),0); return (hi,n,d,1) if hi<=lo else (lo,n,d,-1)
I=O["Interior"]
for it in range(22):
    ti=tr(I); mvs={}; cnt=0; deep=0; V=I.data.vertices
    for on in("Interior","Trim","Shadow"):
        o=O[on]; to=ti if o is I else tr(o)
        for i,j in ti.overlap(to):
            if o is I and i>=j: continue
            P=[V[k].co for k in I.data.polygons[i].vertices]
            if o is I and {key(p) for p in P}&{key(V[k].co) for k in I.data.polygons[j].vertices}: continue
            Q=[o.data.vertices[k].co for k in o.data.polygons[j].vertices][:3]; r=poke(P,Q); q=poke(Q,P[:3])
            if not r or not q or min(r[0],q[0])<.0045 or r[0]>.07: continue
            c=sum(P,Vector())/len(P)
            if abs(c.x)<.55: continue
            cnt+=1; deep=max(deep,min(r[0],q[0]))
            for p,d in zip(P,r[2]):
                if d*r[3]>0:
                    k=key(p); m=r[1]*(-d-r[3]*.0005)*.5
                    if k not in mvs or m.length>mvs[k].length: mvs[k]=m
    print("CL lining round",it,"deep",cnt,"%.1f mm"%(deep*1000))
    if not cnt: break
    S=same(I)
    for k,m in mvs.items():
        for x in S[k]: V[x].co+=m if m.length<.006 else m*(.006/m.length)
bpy.ops.wm.save_as_mainfile(filepath=D+"/"+OUT); print("CL saved")
