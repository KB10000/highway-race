# one 72 degree arm of the rim as flat, sharp facets. Corner points (mm) read off cache/sector.png, heights measured per facet.
import sys,pickle,math,numpy as np
from mathutils import Vector
from mathutils.geometry import tessellate_polygon
D=sys.argv[sys.argv.index("--")+1]; W=D+"/cache"; z=np.load(W+"/sector.npz"); r=z["r"]; u=z["u"]*1000; v=z["v"]*1000; U,V=np.meshgrid(u,v)
arc=lambda x,y,R=252.6:(x*R/math.hypot(x,y),y*R/math.hypot(x,y))
P=dict(a0=arc(-120,220),a1=(-102,190),a2=(-77,163),a3=(-50,129),a4=(-38,117),a5=(-30.5,104),a6=(-27.6,83),a7=(-22.4,30.8),c1=(-18.3,25.2),c2=(-9.6,29.7),c3=(0,31.2),c4=(9.6,29.7),c5=(18.3,25.2),
 b0=(22.4,30.8),b1=(24.5,45),b2=(29,85),b3=(31,103),b4=(39,119),b5=(58,153),b6=(72,179),b7=(86,188),b8=arc(128,217),s1=arc(-22,251),s2=(-14.5,119),s3=(18,121),s4=arc(23,251),C=(15,80),
 p1=arc(-109,225),p2=(-93,210),p3=(-30,132),p4=arc(-32,250),q1=arc(32,250),q2=(33,185),q3=arc(112,225),q4=(34,171),q5=(74,191),q7=(30.5,109),m1=arc(-72,242),m2=arc(73,242))
F=dict(rib1="a0 a1 a2 a3 a4 p3 p2 p1",pock1="p2 p3 p4",ramp1="p1 p2 p4 m1",rib2="p4 p3 s2 s1",mid="p3 a4 a5 a6 a7 c1 c2 c3 c4 c5 b0 b1 b2 b3 q7 C s2",rib3="C q7 q4 q2 q1 s4 s3",slot="s2 C s3",pock2="q2 q3 m2 q1",rib4="q4 q5 b8 q3 q2",low="q7 b3 b4 b5 b6 b7 b8 q5 q4")
F={k:f.split() for k,f in F.items()}
def poly(pts):
    I=np.zeros(U.shape,bool)
    for (x0,y0),(x1,y1) in zip(pts,pts[1:]+pts[:1]):
        if y0==y1: continue
        I^=((y0>V)!=(y1>V))&(U<(x1-x0)*(V-y0)/(y1-y0)+x0)
    return I
def edged(pts,d):
    m=np.full(U.shape,9e9)
    for (x0,y0),(x1,y1) in zip(pts,pts[1:]+pts[:1]):
        dx,dy=x1-x0,y1-y0; t=np.clip(((U-x0)*dx+(V-y0)*dy)/(dx*dx+dy*dy),0,1); m=np.minimum(m,np.hypot(U-x0-t*dx,V-y0-t*dy))
    return m>d
lug=np.hypot(U,V-58.5)<15.5; Hh={}
for k,f in F.items():
    pts=[P[n] for n in f]; I=poly(pts)&~lug&(r>.04)&(np.hypot(U,V)<250); 
    for d in (4,3,2,1.2):
        m=I&edged(pts,d)
        if m.sum()>60: break
    X,Y,Z=U[m],V[m],r[m]*1000; med_=np.median(Z); res=[]
    for n in f:
        x,y=P[n]; w=np.exp(-((X-x)**2+(Y-y)**2)/(2*16**2))+1e-4
        for _ in range(4): A=np.stack([X-x,Y-y,np.ones_like(X)],1); c=np.linalg.lstsq(A*np.sqrt(w)[:,None],Z*np.sqrt(w),rcond=None)[0]; e=Z-A@c; w=w/(1+(e/.8)**2)
        Hh[k,n]=float(c[2]); res.append(c[2])
    print(k,"px",int(m.sum()),"h",[round(x,1) for x in res])
VV=[];FF=[];Hv={}
for n in P:
    ks=[k for k in F if n in F[k]]; hs=sorted((Hh[k,n],k) for k in ks); g=[[hs[0]]]
    for h in hs[1:]:
        if h[0]-g[-1][-1][0]<.9: g[-1].append(h)
        else: g.append([h])
    for G in g:
        i=len(VV); VV.append((sum(a for a,_ in G)/len(G)/1000,P[n][0]/1000,P[n][1]/1000))
        for _,k in G: Hv[k,n]=i
E={}
for k,f in F.items():
    ids=[Hv[k,n] for n in f]
    for t in tessellate_polygon([[Vector((P[n][0],P[n][1],0)) for n in f]]):
        a,b,c=(ids[i] for i in t); n=(Vector(VV[b])-Vector(VV[a])).cross(Vector(VV[c])-Vector(VV[a])); FF.append((a,b,c) if n.x>0 else (a,c,b))
    for a,b in zip(f,f[1:]+f[:1]): E.setdefault(frozenset((a,b)),[]).append((k,a,b))
cen=lambda k:np.mean([P[n] for n in F[k]],0)
def wall(q,out):
    q=[x for i,x in enumerate(q) if x!=q[i-1]]
    if len(q)<3: return
    p=[Vector(VV[i]) for i in q]; n=(p[1]-p[0]).cross(p[2]-p[0]); 
    if n.length<1e-12 and len(p)>3: n=(p[2]-p[0]).cross(p[3]-p[0])
    FF.append(tuple(q) if n.y*out[0]+n.z*out[1]>0 else tuple(q[::-1]))
low={}
def lowv(n,k):
    if n not in low: x=min(VV[Hv[j,n]][0] for j in F if n in F[j])-.034; low[n]=len(VV); VV.append((x,P[n][0]/1000*(.985 if n[0]!="c" else 1),P[n][1]/1000*(.985 if n[0]!="c" else 1)))
    return low[n]
skip={"a0","p1","m1","p4","s1","s4","q1","m2","q3","b8"}; cap={"c1","c2","c3","c4","c5","a7","b0"}
for e,ks in E.items():
    k,a,b=ks[0]; d=np.array(P[b])-np.array(P[a]); nn=np.array([d[1],-d[0]]); mid=(np.array(P[a])+P[b])/2
    if len(ks)==2:
        j=ks[1][0]; A,B,A2,B2=Hv[k,a],Hv[k,b],Hv[j,a],Hv[j,b]
        if A==A2 and B==B2: continue
        hi,lo=(k,j) if VV[A][0]+VV[B][0]>VV[A2][0]+VV[B2][0] else (j,k); o=nn if nn@(cen(lo)-mid)>0 else -nn; wall([Hv[hi,a],Hv[hi,b],Hv[lo,b],Hv[lo,a]],o)
    elif not (e<=skip or e<=cap):
        o=nn if nn@(cen(k)-mid)<0 else -nn
        I=poly([P[n] for n in F[k]]); t=mid+o/np.linalg.norm(o)*.8; i_,j_=int(round(t[0]+170)),int(round(t[1])); o=-o if (0<=j_<I.shape[0] and 0<=i_<I.shape[1] and I[j_,i_]) else o; wall([Hv[k,a],Hv[k,b],lowv(b,k),lowv(a,k)],o)
print("arm tris",sum(len(f)-2 for f in FF),"verts",len(VV)); pickle.dump(dict(v=VV,f=FF),open(W+"/rim.pkl","wb"))
