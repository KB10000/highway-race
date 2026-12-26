# plugs.py : runs after seam_back() in asm.py. Closes the last hairline sight lines (found with leakpos.py): dark lining on the back of paint seen from the seats, small dark plates behind gaps that showed daylight.
def plugs():
    W=json.load(open(D+"/plugs.json")); k=0; r=0
    for part in ("Body","Roof"):
        m=ms[part]; o=0; F=[];NN=[];TG=[]; keep=[]
        for f,tg in zip(m.f,m.t):
            nn=m.n[o:o+len(f)]; o+=len(f); P=np.array([m.v[i] for i in f],float); c=P.mean(0); g=np.cross(P[1]-P[0],P[2]-P[0]); L=np.linalg.norm(g); t=TAGS[tg]
            if L<1e-12: F.append(f); NN+=list(nn); TG.append(tg); continue
            g/=L; e=min(np.linalg.norm(P[i]-P[i-1]) for i in range(len(P)))
            lip=e<.0145 and ((t=="p_trunk" and c[1]<2.09 and c[2]>1.02 and g[1]<-.5) or (t=="p_roof" and c[1]<.692 and g[1]<-.9))
            if lip: tag(t); ms["Trim"].add([tuple(p) for p in P],list(nn),[tuple(range(len(P)))],False); r+=1; continue      # return lip inside a gap: dark
            F.append(f); NN+=list(nn); TG.append(tg)
            if any(a==part and b==t and abs(abs(c[0])-x)<.0015 and abs(c[1]-y)<.0015 and abs(c[2]-z)<.0015 for a,b,x,y,z in W):
                Q=[tuple(p-g*.0015) for p in P][::-1]; tag(t); ms["Trim"].add(Q,[tuple(-g)]*len(Q),[tuple(range(len(Q)))],False); k+=1
        m.f[:]=F; m.n[:]=NN; m.t[:]=TG
    m=ms["Body"]; o=0; q=0; N=list(m.n)      # lower front corner of the front door: 3 mm of chamfer with two opposite shadings flashed as a speck
    for f,tg in zip(m.f,m.t):
        P=np.array([m.v[i] for i in f],float); c=P.mean(0)
        if TAGS[tg]=="p_doorF" and abs(c[1]+.804)<.008 and .250<c[2]<.291:
            g=np.cross(P[1]-P[0],P[2]-P[0]); g/=np.linalg.norm(g)+1e-15
            if g[1]<-.6 and abs(g[0])>.3: N[o:o+len(f)]=[(math.copysign(.965,c[0]),.03,-.26)]*len(f); q+=1
        o+=len(f)
    m.n[:]=N; say("door corner shade",q)
    def plate(t,a,b,c,d): tag(t); [ms["Trim"].add([(s*p[0],p[1],p[2]) for p in q],[n]*4,[(0,1,2,3)],False) for s in (1,-1) for q,n in two(s,a,b,c,d)]
    def two(s,*q):
        g=np.cross(np.subtract([s*q[1][0],*q[1][1:]],[s*q[0][0],*q[0][1:]]),np.subtract([s*q[2][0],*q[2][1:]],[s*q[0][0],*q[0][1:]])); g=g/np.linalg.norm(g); return [(q,tuple(g)),(q[::-1],tuple(-g))]
    B=[(.299,.7642,.9812,.7666,.9738),(.320,.7630,.9838,.7664,.9738),(.360,.7614,.9868,.7650,.9746),(.387,.7605,.9887,.7646,.9758)]      # foot of the pillar cover carried down onto the window ledge (there was an open notch)
    for a,b in zip(B,B[1:]): plate("p_frame",(a[3],a[0],a[4]),(b[3],b[0],b[4]),(b[1],b[0],b[2]),(a[1],a[0],a[2]))
    plate("p_frame",(.728,.386,.962),(.7590,.386,.962),(.7590,.386,.983),(.728,.386,.983))
    for x0,y0,x1,y1 in ((0,2.084,.14,2.078),(.14,2.078,.27,2.062),(.27,2.062,.33,2.047),(.33,2.047,.40,2.027),(.40,2.027,.448,2.008),(.448,2.008,.50,1.985),(.50,1.985,.535,1.955),(.535,1.955,.574,1.915)): plate("p_trunk",(x0,y0-.030,1.022),(x1,y1-.030,1.022),(x1,y1+.022,1.022),(x0,y0+.022,1.022))     # front edge of the boot lid
    plate("d_doorside",(.7640,-.662,.9405),(.7630,-.600,.9430),(.7570,-.600,.9545),(.7600,-.662,.9465))     # belt gap by the mirror
    plate("under",(.615,.945,.318),(.680,.945,.318),(.680,1.010,.318),(.615,1.010,.318))       # beside the rear bench, down to the wheel arch
    plate("p_frame",(.575,1.902,1.012),(.634,1.870,1.012),(.634,1.950,1.012),(.604,1.950,1.012)); plate("p_frame",(.604,1.950,1.012),(.634,1.950,1.012),(.634,1.995,1.012),(.619,1.995,1.012))    # corner of the boot lid
    for x0,y0,x1,y1 in ((0,-1.108,.18,-1.098),(.18,-1.098,.34,-1.082),(.34,-1.082,.52,-1.052)): plate("under",(x0,y0-.03,.880),(x1,y1-.03,.880),(x1,y1+.03,.880),(x0,y0+.03,.880))     # under the rear edge of the bonnet
    tag(); say("plugs: lining",k,"dark lips",r)
import json; plugs()
