# corner2.py (exec'd by asm.py after lampfold.py): the small wing corner between tail lamp, lid and shoulder as a real curved panel. Depths measured on the reference (rays.py).
CX=[.590,.604,.612,.622,.630,.640,.655,.670,.685,.700,.715,.730,.745,.760,.775]
CZ=[.900,.908,.915,.923,.930,.938,.945,.953,.960,.968,.975,.983,.990]
CY=np.array([[2.231,2.225,2.219,2.212,2.206,2.196,2.183,2.170,2.155,2.140,2.122,2.101,2.082,2.059,2.001],
[2.229,2.222,2.216,2.209,2.203,2.196,2.183,2.169,2.154,2.138,2.121,2.102,2.082,2.050,1.974],[2.227,2.219,2.213,2.207,2.201,2.193,2.181,2.168,2.153,2.137,2.122,2.103,2.078,2.007,1.943],[2.226,2.217,2.211,2.204,2.199,2.192,2.180,2.167,2.153,2.138,2.123,2.100,2.052,1.978,1.909],
[2.224,2.216,2.210,2.204,2.199,2.192,2.180,2.168,2.154,2.139,2.120,2.089,2.012,1.943,1.876],[2.224,2.215,2.211,2.205,2.199,2.193,2.181,2.169,2.155,2.137,2.114,2.051,1.978,1.910,1.835],[2.224,2.215,2.211,2.205,2.200,2.193,2.182,2.170,2.153,2.130,2.079,2.013,1.944,1.870,1.790],
[2.223,2.215,2.212,2.206,2.201,2.195,2.183,2.167,2.147,2.097,2.035,1.971,1.904,1.826,1.732],[2.224,2.216,2.213,2.207,2.201,2.194,2.179,2.161,2.112,2.051,1.984,1.920,1.845,1.756,1.646],[2.223,2.215,2.212,2.204,2.197,2.190,2.171,2.123,2.066,2.000,1.935,1.860,1.773,1.661,1.412],
[2.222,2.214,2.209,2.200,2.190,2.173,2.126,2.076,2.014,1.949,1.873,1.791,1.676,1.506,1.057],[2.212,2.204,2.190,2.175,2.158,2.135,2.085,2.026,1.959,1.888,1.806,1.697,1.553,1.262,.90],[2.200,2.185,2.170,2.145,2.125,2.097,2.047,1.979,1.906,1.823,1.723,1.596,1.375,1.026,.60]])
def ctab(x,z): r=[float(np.interp(x,CX,q)) for q in CY]; return float(np.interp(z,CZ,r))
def corner2(d,fr):
    V=np.array(d["v"],float); ns=2*d["nsurf"]; S_=sorted({i for t in d["f"][:ns] for i in t if V[i][0]>0}); fk={tuple(np.round(p,4)) for p in fr["v"] if p[0]>0}
    top_=sorted([V[i] for i in S_ if min(np.linalg.norm(np.array(k)-V[i]) for k in fk)<4e-4 and V[i][2]>.8885],key=lambda p:p[0]); bot_=sorted([V[i] for i in S_ if V[i][2]<.9035 and not any(V[i] is q for q in top_)],key=lambda p:p[0])
    T_=np.array(top_); B_=np.array([p for p in bot_ if not any(0<q[0]-p[0]<.0105 and q[1]>p[1]+.003 for q in bot_)]); say("corner2 top",len(T_),T_[0].round(4),T_[-1].round(4),"bottom",len(B_),B_[0].round(4),B_[-1].round(4))
    B_=B_[(B_[:,0]<T_[-1][0]+.002)]; tt=[0.]
    for a,b in zip(T_,T_[1:]): n=max(1,int(round((b[0]-a[0])/.020))); tt+=[len_ for len_ in np.linspace(0,1,n+1)[1:]*(b[0]-a[0])+a[0]-T_[0][0]]
    Xt=T_[0][0]+np.array(tt); q=(Xt-Xt[0])/(Xt[-1]-Xt[0]); Xb=B_[0][0]+q*(B_[-1][0]-B_[0][0]); xe=lambda z:float(np.interp(z,[.9026,.9558,.9655,.9798],[.5898,.6006,.6036,.6088]))+.0036
    J_=[]; rows=[0,.22,.45,.66,.82,.92,.97,1.]; G=np.zeros((len(Xt),len(rows),3))
    for i,(a,b) in enumerate(zip(Xb,Xt)):
        zt=float(np.interp(b,T_[:,0],T_[:,2])); yt=float(np.interp(b,T_[:,0],T_[:,1])); zb=float(np.interp(a,B_[:,0],B_[:,2])); yb=float(np.interp(a,B_[:,0],B_[:,1]))
        for j,t in enumerate(rows):
            z=zb+(zt-zb)*t; x=a+(b-a)*t; k=max(0,1-q[i]/.18); x+=(xe(z)-(a+(b-a)*t if i==0 else Xb[0]+(Xt[0]-Xb[0])*t))*k*(1 if 0<t<1 else 0) if q[i]<.18 else 0
            zk=lambda x_,z_:min(z_,max(.900,float(np.interp(x_,T_[:,0],T_[:,2]))-.016)); f_=lambda x_,z_:ctab(x_,zk(x_,z_))      # only the flat rear face counts, not the round-over at the shoulder
            y=f_(x,z)+(yt-f_(b,zt))*t**4+(yb-f_(a,zb))*(1-t)**4; y_=ctab(x,z)+(yt-ctab(b,zt))*t**10+(yb-ctab(a,zb))*(1-t)**6; h_=float(np.interp(q[i],[.12,.38],[0,1])); h_=h_*h_*(3-2*h_); y=y_*(1-h_)+y*h_; J_.append(yt-f_(b,zt)); e=min(1,max(0,(q[i]-.80)/.2)); y=y*(1-e)+(yb+(yt-yb)*t)*e; G[i,j]=(x,y,z)
    N=np.cross(np.gradient(G,axis=0),np.gradient(G,axis=1)); N/=np.linalg.norm(N,axis=2)[...,None]+1e-12; N*=np.sign(N[...,1:2]+1e-9); N[-1]=N[-2]
    v=[];f=[];nn=[];ff=[];fn=[]; m=len(rows)
    for s in (1,-1):
        b0=len(v); v+=[(s*p[0],p[1],p[2]) for r in G for p in r]; vn=[(s*p[0],p[1],p[2]) for r in N for p in r]
        def tri(ids,ns_,want,F,M):
            P=[np.array(v[i]) for i in ids]; w=np.cross(P[1]-P[0],P[2]-P[0])
            if np.linalg.norm(w)<1e-9: return
            if w@np.array(want)<0: ids=ids[::-1]; ns_=ns_[::-1]
            F.append(tuple(ids)); M.extend(ns_)
        for i in range(len(Xt)-1):
            for j in range(m-1):
                c=[i*m+j,(i+1)*m+j,(i+1)*m+j+1,i*m+j+1]
                for t in ((0,1,2),(0,2,3)): ids=[b0+c[k] for k in t]; tri(ids,[vn[c[k]] for k in t],np.mean([vn[c[k]] for k in t],0),f,nn)
        for chain,off,want in (([j for j in range(m)],(-.0010,-.0100,0),(-1,0,0)),([i*m for i in range(len(Xt))],(-.0035,-.0070,.0030),(0,0,-1))):      # folds into the gap towards the lid and the lamp
            o_=len(v); v+=[tuple(np.array(v[b0+c])+[s*off[0],off[1],off[2]]) for c in chain]; w=(s*want[0],want[1],want[2])
            for k in range(len(chain)-1):
                c=[b0+chain[k],b0+chain[k+1],o_+k+1,o_+k]
                for t in ((0,1,2),(0,2,3)): tri([c[a] for a in t],[w]*3,w,ff,fn)
    d["v"]=v; d["f"]=f+ff; d["n"]=nn+fn; d["nsurf"]=len(f)//2; say("corner2 edge step mm",round(min(J_)*1000,1),round(max(J_)*1000,1)); say("corner2",len(f),"+",len(ff))
corner2(PD["cornR"],PD["frame"])
