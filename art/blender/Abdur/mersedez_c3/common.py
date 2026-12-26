def grid(s): return np.meshgrid(s.u,s.v)
def cut(u,pts): x,y=zip(*pts); return np.interp(u,x,y)
def wp(s):
    if not hasattr(s,"W"): U,V=grid(s); q=s.pos(U,V,np.nan_to_num(s.r)); s.W=(q[...,0],q[...,1],q[...,2])
    return s.W
def box(s,a,b,c,d): U,V=grid(s); return (U>=a)&(U<b)&(V>=c)&(V<d)
def anyl(s): return s.L>=0
def notm(*k): return lambda s: dil(~s.mask(*k),2)
P_=lambda **k:dict(dict(gap=.0016,line=2500,edge=2,flange=.014,minc=200),**k)
_v=dict(lu=60,lv=200,thr=.004,edge=2,steep=4,q=2)
