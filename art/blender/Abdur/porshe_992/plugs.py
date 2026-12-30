# plugs.py : last step of asm.py. Paint whose back can be seen from the seats gets a dark lining 1.5 mm behind it (plugs.json from mkplugs.py), so no colour and no see-through edge shows inside
def plugs():
    W=collections.defaultdict(list); k=0
    if not os.path.exists(D+"/plugs.json"): return
    for a,b,x,y,z in json.load(open(D+"/plugs.json")): W[(a,b,round(y,2))].append((x,y,z))
    for part in ("Body","Roof"):      # the boot lid is left out: it has to swing past the glass and the lamps
        m=ms[part]; o=0
        for f,tg in list(zip(m.f,m.t)):
            nn=m.n[o:o+len(f)]; o+=len(f); P=np.array([m.v[i] for i in f],float); c=P.mean(0); t=TAGS[tg]
            if t.startswith("p_trunk"): continue
            if not any(abs(abs(c[0])-x)<.0012 and abs(c[1]-y)<.0012 and abs(c[2]-z)<.0012 for j in (-.01,0,.01) for x,y,z in W.get((part,t,round(round(c[1],2)+j,2)),())): continue
            g=np.cross(P[1]-P[0],P[2]-P[0]); L=np.linalg.norm(g)
            if L<1e-12: continue
            g/=L; tag(t); ms["Trim"].add([tuple(p-g*.0015) for p in P][::-1],[tuple(-g)]*len(P),[tuple(range(len(P)))],False); k+=1
    tag("under")      # beside the rear bench, down to the wheel arch
    for s in (1,-1):
        for z,n in ((.318,1),(.3165,-1)): q=[(s*x,y,z) for x,y in ((.600,.925),(.705,.925),(.705,1.015),(.600,1.015))]; ms["Trim"].add(q if s*n>0 else q[::-1],[(0,0,n)]*4,[(0,1,2,3)],False)
    tag("d_boot")
    # dark closing piece between the lower rim of the inner lamp and the lower lid panel (there was a hole under the lamp tip)
    eT=np.array(max(PD["tailIb"]["loops"],key=len),float); R=[]
    for x in np.linspace(.263,.334,8):
        t,b=edge_(eT,x,True),edge_(eP,x,False); y0=min(t[1],b[1]); R.append([(x,b[1]-.0045,max(t[2],b[2])+.0120),(x,b[1]-.0040,b[2]-.0060)])
    for sg in (1,-1): skin("Shadow",[[(sg*p[0],p[1],p[2]) for p in r] for r in R],lambda c:Vector((0,1,-.6)),60)
    tag("under")
    X=np.linspace(-.52,.52,15); top=[]      # curtain under the foot of the rear glass: no view from the seats into the lid
    for x in X: h=SKIN.ray_cast(Vector((abs(x),1.786-.10*(x/.52)**2,.95)),Vector((0,0,1)),.3); top.append((x,1.786-.10*(x/.52)**2,(h[0].z if h[0] else 1.03)-.0050))
    for sg in (1,-1): v=[q for t in top for q in (t,(t[0],t[1],.975))]; F=[(2*i,2*i+1,2*i+3,2*i+2) for i in range(14)]; F=F if sg>0 else [f[::-1] for f in F]; ms["Trim"].add([(a,b+(.0008 if sg<0 else 0),c) for a,b,c in v],[(0,sg,0)]*(4*14),F,False)
    tag(); say("plugs: lining",k)
import json,collections; plugs()
