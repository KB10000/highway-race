# centrefix.py (exec'd by asm.py after handledish.py): one corner of the rear bumper crease on the centre line pointed halfway between the two faces; use each triangle's other corners
def centrefix(d,zc):
    V=d["v"]; N=[tuple(q) for q in d["n"]]; o=0; k_=0
    for t in d["f"][:2*d["nsurf"]]:
        for i in range(3):
            p=V[t[i]]
            if abs(p[0])<1e-4 and abs(p[2]-zc)<1e-3 and p[1]>2.3: m=np.array(N[o+(i+1)%3])+N[o+(i+2)%3]; m[0]=0; N[o+i]=tuple(m/np.linalg.norm(m)); k_+=1
        o+=3
    d["n"]=N; say("centrefix",k_)
centrefix(PD["bumperR"],.4825)
