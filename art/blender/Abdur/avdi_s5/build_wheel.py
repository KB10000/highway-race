# half arm of the S5 rim: corner points in mm (u across, v outwards, h towards the viewer) read off cache/sector.png and the depth table; mirrored -> cache/rim.pkl
import sys,pickle,numpy as np
D=sys.argv[sys.argv.index("--")+1]; W=D+"/cache"
P=dict(c0=(0,57.5,116),c1=(8.5,58.5,116.5),o0=(0,52,114.5),o1=(13.5,52,114.5),i2=(11,106,127.5),i3=(39,170,133.6),i4=(36,261.5,134.2),o2=(17,105,128.3),o3=(48,174,134),o4=(46,259.9,134.2),
 f0=(0,60,112),f1=(6,61,112),f2=(6,113,91),f3=(0,114,90.5),w0=(10.6,108,119),j3=(38.4,170.4,124.6),j5=(35.4,259.6,124),e2=(13,226,98.5),t0=(0,226.6,94),t1=(0,262,124),k1=(5.6,113.6,68),k0=(0,114.6,68),k2=(12,225,68),k3=(0,225.6,68),
 p1=(22,53,86),pb=(30,80,73),p2=(37,116,93),p3=(53,168,94),p4=(52.4,228,96),p5=(51,255,121),q0=(0,38,96),q1=(14.5,39,95.5),b1=(22.4,52.8,76),bb=(30.4,79.8,67),b2=(37.4,115.8,67),b3=(53.4,167.8,67),b4=(52.8,228.4,67))
F="c0 c1 o1 o0|c1 i2 o2 o1|i2 i3 o3 o2|i3 i4 o4 o3|f0 f1 f2 f3|c1 i2 f2 f1|c0 c1 f1 f0|i2 w0 f2|i2 i3 j3 w0|i3 i4 j5 j3|w0 j3 j5 e2|t0 e2 j5 t1|w0 e2 k2 k1 f2|t0 e2 k2 k3|f3 f2 k1 k0|o1 o2 pb p1|o2 p2 pb|o2 o3 p3 p2|o3 o4 p5 p4 p3|o0 o1 q1 q0|o1 p1 q1|p1 pb bb b1|pb p2 b2 bb|p2 p3 b3 b2|p3 p4 b4 b3"
V=[];ix={};FF=[]
def vid(n,s):
    u,v,h=P[n]; k=(n,s if u else 1)
    if k not in ix: ix[k]=len(V); V.append((h/1000,s*u/1000,v/1000))
    return ix[k]
for s in (1,-1):
    for f in F.split("|"):
        q=[vid(n,s) for n in f.split()]
        for a in range(1,len(q)-1):
            t=(q[0],q[a],q[a+1]); p=np.array([V[i] for i in t]); n=np.cross(p[1]-p[0],p[2]-p[0]); FF.append(t if n[0]>0 else t[::-1])
# check against the scan
z=np.load(W+"/sector.npz"); r,u,v=z["r"],z["u"],z["v"]; E=[]
A=np.array(V)
for t in FF:
    p=A[list(t)]
    for a in ((1/3,)*3,(.6,.2,.2),(.2,.6,.2),(.2,.2,.6)):
        q=np.dot(a,p); 
        if q[1]>=0: i,j=int(round((q[1]-u[0])*1000)),int(round(q[2]*1000)); E.append((r[j,i]-q[0])*1000)
E=np.abs(E); print("arm tris",len(FF),"verts",len(V),"dev from scan mm median %.2f p75 %.1f p90 %.1f"%tuple(np.percentile(E,(50,75,90)))); pickle.dump(dict(v=V,f=FF),open(W+"/rim.pkl","wb"))
for f in F.split("|"):
    q=np.array([P[n] for n in f.split()],float); m=q.mean(0); n=np.zeros(3)
    for a in range(1,len(q)-1): n+=np.cross(q[a]-q[0],q[a+1]-q[0])
    n/=np.linalg.norm(n)
    if abs(n[2])>.35: print(f"{f:20}", " ".join(f"{r[int(round(a[1])),int(round(a[0]+70))]*1000-a[2]:+.1f}" for a in [m]+[m*.45+x*.55 for x in q]))
