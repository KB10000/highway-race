import pickle,numpy as np
for n,st in (("rearglass",.10),("lidT",.09),("lidB",.09),("lamp_I",.08),("doorF",.11),("glassF",.2)):
    d=pickle.load(open(f"cache/{n}.pkl","rb")); L=np.array(max(d["loops"],key=len),float); out=[]; last=None
    for p in L:
        if last is None or np.linalg.norm(p-last)>st: out.append(p); last=p
    print(n,len(L)," ".join("%.3f,%.3f,%.3f"%tuple(p) for p in out))
