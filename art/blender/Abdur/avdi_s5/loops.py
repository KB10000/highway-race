import sys,pickle,numpy as np
W=sys.argv[1]+"/cache"
for n in sys.argv[2:]:
    d=pickle.load(open(f"{W}/{n}.pkl","rb")); V=np.array(d["v"]); print("==",n,"v",len(V),"loops",[len(l) for l in d["loops"]],"ln",type(d["ln"]),len(d["ln"]) if hasattr(d["ln"],"__len__") else "")
    ns=2*d["nsurf"]; from collections import Counter
    k=[tuple(np.round(p,4)) for p in V]; C=Counter(frozenset((k[f[a]],k[f[(a+1)%len(f)]])) for f in d["f"][:ns] for a in range(len(f)))
    A={}
    for e,q in C.items():
        if q==1 and len(e)==2: a,b=e; A.setdefault(a,[]).append(b); A.setdefault(b,[]).append(a)
    seen=set()
    for s in sorted(A):
        if s in seen or s[0]<-.01: continue
        L=[s]; seen.add(s)
        while True:
            x=[q for q in A[L[-1]] if q not in seen]
            if not x: break
            L.append(x[0]); seen.add(x[0])
        L=[p for p in L if p[0]>=-.001]
        if len(L)>6: print(len(L)," ".join("%.3f,%.3f,%.3f"%tuple(p) for p in L))
