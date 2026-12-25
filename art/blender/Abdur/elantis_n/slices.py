# plane cuts through single reference parts -> resampled outlines (our own sections are lofted from these numbers)
import bpy,sys,json,math,numpy as np
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref.blend"); out={}
def cut(names,ax,val,filt=None):
    S=[]
    for n in names:
        me=bpy.data.objects[n].data; V=np.array([v.co for v in me.vertices]); d=V[:,ax]-val; o=[i for i in range(3) if i!=ax]
        for p in me.polygons:
            vs=list(p.vertices); h=[]
            for a,b in zip(vs,vs[1:]+vs[:1]):
                if (d[a]<0)!=(d[b]<0): t=d[a]/(d[a]-d[b]); h.append((V[a]+(V[b]-V[a])*t)[o])
            for i in range(0,len(h)-1,2):
                if filt is None or (filt(h[i]) and filt(h[i+1])): S.append((h[i],h[i+1]))
    return S
def hull(P):
    P=sorted(set(map(lambda p:(round(float(p[0]),5),round(float(p[1]),5)),P)))
    def half(Q):
        H=[]
        for p in Q:
            while len(H)>1 and (H[-1][0]-H[-2][0])*(p[1]-H[-2][1])-(H[-1][1]-H[-2][1])*(p[0]-H[-2][0])<=0: H.pop()
            H.append(p)
        return H
    return half(P)[:-1]+half(P[::-1])[:-1]
def radial(S,n,c=None):
    """outer outline as seen from the middle: keeps hollows that a hull would bridge"""
    P=np.array([p for s in S for p in s]); c=(P.min(0)+P.max(0))/2 if c is None else np.array(c); R=[]
    for k in range(n):
        a=2*math.pi*k/n; d=np.array([math.cos(a),math.sin(a)]); best=0
        for p,q in S:
            e=q-p; D_=d[0]*-e[1]+d[1]*e[0]
            if abs(D_)<1e-12: continue
            w=p-c; t=(w[0]*-e[1]+w[1]*e[0])/D_; u=(d[0]*w[1]-d[1]*w[0])/D_
            if -1e-6<=u<=1+1e-6 and t>best: best=t
        R.append((c+d*best).round(4).tolist())
    return R
def show(k,ax,xs,names,n=None,filt=None,c=None):
    r=[]
    for x in xs:
        S=cut(names,ax,x,filt)
        if len(S)<2: continue
        P=[p for s in S for p in s]; H=radial(S,n,c) if n else [list(map(lambda q:round(q,4),h)) for h in hull(P)]; r.append((round(float(x),4),H)); a=np.array(H); print(k,round(float(x),3),"box",a.min(0).round(3).tolist(),a.max(0).round(3).tolist(),"n",len(H))
    out[k]=r
show("spoiler",0,[0,.1,.2,.3,.38,.42,.46,.48,.50,.54,.58,.62,.65,.668],["Coloured.0058"],None,lambda p:p[1]>1.07 or p[0]>2.2)
show("mirror",0,[.915,.93,.95,.97,.985,1.0,1.015,1.03,1.04,1.05,1.058,1.064,1.069],["Coloured.0056"],20)
show("mirrorin",0,[.862,.875,.888,.902],["Coloured.0056"],20,lambda p:-.76<p[0]<-.52 and .955<p[1]<1.08)
show("mfoot",0,[.80,.83,.86,.885,.90,.91],["Coloured.0056"],10,lambda p:-.80<p[0]<-.50 and .88<p[1]<1.03)
show("handleF",1,[-.108,-.095,-.07,-.03,.03,.09,.13,.155,.167],["Paint.1496"],8)
show("handleR",1,[.937,.95,.975,1.015,1.075,1.135,1.175,1.2,1.212],["Paint.1497"],8)
show("skirt",1,[-1.0,-.95,-.88,-.80,-.72,-.64,-.5,0,.5,.9,.99],["Coloured.0072","TexturedA.1632"],None)
show("skred",1,[-.99,-.9,-.82,-.78,-.74,-.70,-.5,0,.5,.96],["TexturedA.1632"])
show("split",0,[0,.2,.4,.6,.7,.75,.8,.84,.87],["Coloured.0065"])
show("spred",0,[0,.2,.4,.6,.7,.75,.8,.84,.87,.885],["TexturedA.1634"])
show("fin",2,[1.36,1.38,1.40,1.415,1.422],["Coloured.0076"],8)
show("post",2,[1.05,1.07,1.09],["Coloured.0058"],8,lambda p:.44<p[0]<.56)
json.dump(out,open(D+"/cache/slices.json","w"))
for n in ("Coloured.0064","Coloured.0060","Coloured.0078"): 
    v=np.array([x.co for x in bpy.data.objects[n].data.vertices]); m=v[v[:,1]>2.2]; print(n,m.min(0).round(3),m.max(0).round(3),"rearmost",v[v[:,1]>v[:,1].max()-.01].mean(0).round(3),np.ptp(v[v[:,1]>v[:,1].max()-.02],axis=0).round(3))
