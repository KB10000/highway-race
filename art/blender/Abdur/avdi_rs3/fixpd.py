# fixpd.py (asm.py, before smoothn): small repairs on the fitted panels
def dropf(n,bad):
    d=PD[n]; f=[];nn=[];o=0;ns=0
    for k,q in enumerate(d["f"]):
        if not bad(np.mean([d["v"][i] for i in q],0)): f.append(q); nn+=list(d["n"][o:o+len(q)]); ns+=k<d["nsurf"]
        o+=len(q)
    d["f"]=f; d["n"]=nn; d["nsurf"]=ns
dropf("bezR",lambda c:abs(c[0])<.335 and c[2]>.496)        # stray splinter in the band by the rear sensor
PD["bezR"]["loops"]=[l for l in PD["bezR"]["loops"] if not (np.abs(np.array(l)[:,0]).max()<.335)]
for k,v in enumerate(PD["bandR"]["v"]):
    if .258<abs(v[0])<.275 and .492<v[2]<.506: PD["bandR"]["v"][k]=(v[0],v[1]-.0006,.5218)
PD["bandR"]["loops"]=[[(p[0],p[1],.5218) if .258<abs(p[0])<.275 and .492<p[2]<.506 else tuple(p) for p in l] for l in PD["bandR"]["loops"]]
# hairline slit under the chin: close the thin triangle left open between two rows
def _slit():
    d=PD["bumperF"]; V=np.array(d["v"],float); T=[(.651,-2.082,.181),(.681,-2.069,.179),(.668,-2.075,.180)]
    from collections import Counter
    E=Counter(); at={}; o=0
    for k,f in enumerate(d["f"][:d["nsurf"]]):
        for m,i in enumerate(f): E[(i,f[(m+1)%len(f)])]+=1; at[i]=d["n"][o+m]
        o+=len(f)
    add=[];nn=[]
    for s in (1,-1):
        c=[]
        for t in T:
            r=np.linalg.norm(V-np.array(t)*[s,1,1],axis=1); c.append([int(i) for i in np.where(r<.0016)[0]])
        import itertools
        best=max(itertools.product(*c),key=lambda q:sum((q[(m+1)%3],q[m]) in E or (q[m],q[(m+1)%3]) in E for m in range(3)),default=None)
        if not best: say("slit: no corner found",s,[len(x) for x in c]); continue
        fw=sum((best[m],best[(m+1)%3]) in E for m in range(3)); q=best[::-1] if fw else best
        add.append(tuple(q)); nn+=[at.get(i,at[best[0]]) if i in at else (0,-1,0) for i in q]
    d["f"]=add+list(d["f"]); d["n"]=nn+list(d["n"]); d["nsurf"]+=len(add); say("slit closed",len(add))
# _slit() not needed any more: fix2.py turns the one reversed triangle there
# black borders of front and rear glass: one even curve instead of the wavy scanned line. Glass and its surround move together, sliding along the glass
def evenline(gl,su,top,X1,deg=4,r=.075):
    G=PD[gl]; L=np.array(max(G["loops"],key=len),float); L=np.round(L,5); xs=np.linspace(0,X1,40); V=np.array(G["v"],float)
    seg=[(a,b) for a,b in zip(L,np.roll(L,-1,0)) if abs(a[0]-b[0])>1e-6]
    def yat(x,k): q=[a[1]+(b[1]-a[1])*(x-a[0])/(b[0]-a[0]) for a,b in seg if (a[0]-x)*(b[0]-x)<=0]; return (min(q) if k else max(q))
    y=np.array([yat(max(x,.004),top) for x in xs]); A_=np.stack([xs**(2*k) for k in range(deg-1)],1); w=np.ones(len(xs)); c=None
    for _ in range(6): c=np.linalg.lstsq(A_*w[:,None],y*w,rcond=None)[0]; e=np.abs(A_@c-y); w=1/(1+(e/.004)**2)
    fit=lambda x:float(sum(c[k]*x**(2*k) for k in range(deg-1))); X_=np.abs(V[:G.get("nv",len(V))]); m=np.abs(V[:,1]-y.mean())<.25; M_=np.c_[np.abs(V[m,0])**2,V[m,1],V[m,1]**2,np.ones(m.sum())]; sz=np.linalg.lstsq(M_,V[m,2],rcond=None)[0]
    def mv(p):
        x=abs(p[0]); 
        if x>X1+.06: return tuple(p)
        y0=yat(max(min(x,X1),.004),top); d=fit(min(x,X1))-y0; f=max(0,1-abs(p[1]-y0)/r); f=f*f*(3-2*f)*min(1,max(0,(X1+.06-x)/.06)); dy=d*f; return (p[0],p[1]+dy,p[2]+dy*(sz[1]+2*sz[2]*p[1]))
    for n in (gl,su): PD[n]["v"]=[mv(p) for p in PD[n]["v"]]; PD[n]["loops"]=[[mv(p) for p in l] for l in PD[n]["loops"]]
    say("even border",gl,"largest wave taken out %.1f mm"%(1000*np.abs(A_@c-y).max()))
evenline("glassW","surW",True,.50); evenline("glassB","surB",True,.40)
exec(open(D+"/fix2.py").read())
