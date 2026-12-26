import sys,re
D=sys.argv[sys.argv.index("--")+1]; src=open(D+"/trace.py").read(); src=src[:src.index("def wh(")].replace("D,*CS=sys.argv[sys.argv.index(\"--\")+1:]","CS=[]"); exec(src)
for c,us in (("side",(1.4,1.5,1.6,1.7,1.8,1.9,2.0)),("front",(.3,.5,.6,.7,.9,1.0)),("rear",(.45,.5,.55,.6,.65,.7))):
    s=Scan(W,c,names); PN=[i for i,n in enumerate(names) if "paint" in n and "lajsna" not in n]; L=np.where(np.isin(s.L,PN),s.L,-1); J,_=jm(s.N,L)
    for u in us:
        i=int(round((u-s.u[0])/s.h)); q=[(round(float(s.v[j]),3),int(J[j,i])) for j in range(2,len(s.v)-2) if J[j,i]>4 and J[j,i]>=J[j-2:j+3,i].max()]; print("JQ",c,u,q)
