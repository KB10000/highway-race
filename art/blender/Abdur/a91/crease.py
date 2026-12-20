# crisp fold lines, found where the measured surface direction turns fastest. Runs after panelkit.
def zv(y,z,x=.90): return .7*math.atan2(z-.7,x-.2)
LEDGE=[(-.075,.245),(-.0625,.255),(.05,.347),(.095,.382),(.20,.400),(.35,.427),(.44,.463),(.575,.580),(.695,.685),(.80,.775)]
SHOULD=[(-.52,.702),(-.45,.706),(-.30,.7145),(-.15,.725),(0,.7375),(.15,.7486),(.30,.7612),(.43,.7698),(.60,.781),(.77,.7925),(.85,.797)]
_CR={}
def find_fold(s,pts,win,tag,deg=None):
    if (s.name,tag) in _CR: return _CR[(s.name,tag)]
    y=np.array([p[0] for p in pts]); z=np.array([p[1] for p in pts]); y0,y1=y[0],y[-1]; v0=np.array([zv(a,b) for a,b in pts]); out=np.full(len(s.u),np.nan); w=np.zeros(len(s.u))
    for i,u in enumerate(s.u):
        if not y0<=u<=y1: continue
        vc=np.interp(u,y,v0); a=int((vc-win-s.v[0])/s.h); b=int((vc+win-s.v[0])/s.h); n=s.N[a:b,i]; g=np.abs(n[3:]-n[:-3]).sum(1); g[(np.abs(n[3:]).sum(1)<.5)|(np.abs(n[:-3]).sum(1)<.5)]=0; k=int(g.argmax()); out[i]=s.v[a+k]+1.5*s.h; w[i]=g[k]
    ok=~np.isnan(out); idx=np.where(ok)[0]; raw=out.copy()
    if deg: 
        W_=w[idx]*(w[idx]>np.median(w[idx])*.5); X=s.u[idx]; hw=((X<.46)|(X>.76)).astype(float); c=np.polyfit(X,out[idx],deg,w=W_*hw+1e-6)
        for _ in range(6): e=np.abs(np.polyval(c,X)-out[idx]); c=np.polyfit(X,out[idx],deg,w=(W_*hw+1e-6)*(e<max(.004,np.median(e)*2)))
        out[idx]=np.polyval(c,X)
    else:
        m=np.array([np.median(raw[idx][max(0,k-7):k+8]) for k in range(len(idx))]); ker=np.exp(-.5*(np.arange(-8,9)/3.5)**2); ker/=ker.sum(); out[idx]=np.convolve(np.pad(m,8,mode="edge"),ker,"valid")
    _CR[(s.name,tag)]=(out,raw,w); return _CR[(s.name,tag)]
def ledge(s):
    c=find_fold(s,LEDGE,.016,"ledge")[0]; U,V=grid(s); return V-np.where(np.isnan(c),np.where(s.u<0,-9.,9.),c)[None,:]
def shoulder(s):
    c=find_fold(s,SHOULD,.007,"shoulder",4)[0]; U,V=grid(s); return V-np.where(np.isnan(c),9.,c)[None,:]
