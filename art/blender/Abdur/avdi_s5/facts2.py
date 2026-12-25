import pickle,glob,os,sys,numpy as np
D=sys.argv[sys.argv.index("--")+1]
for f in sorted(glob.glob(D+"/cache/*.pkl")):
    d=pickle.load(open(f,"rb"))
    if isinstance(d,dict) and "nsurf" in d: v=np.array(d["v"]); print(os.path.basename(f)[:-4].ljust(10),str(d.get("part")).ljust(9),d["nsurf"],len(d["f"]),v.min(0).round(3),v.max(0).round(3))
d=pickle.load(open(D+"/cache/glassS.pkl","rb")) if os.path.exists(D+"/cache/glassS.pkl") else None
for n in ("glassF","glassR","dloT","sunroof","roof"):
    p=D+f"/cache/{n}.pkl"
    if os.path.exists(p):
        v=np.abs(np.array(pickle.load(open(p,"rb"))["v"])*[1,0,0])+np.array(pickle.load(open(p,"rb"))["v"])*[0,1,1]
        for z in (.96,1.0,1.05,1.1,1.15,1.2,1.25,1.28):
            q=v[np.abs(v[:,2]-z)<.015]
            if len(q): print(n,z,"y",q[:,1].min().round(3),q[:,1].max().round(3),"x",q[:,0].min().round(3),q[:,0].max().round(3))
