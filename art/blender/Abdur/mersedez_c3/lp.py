import sys,pickle
D=sys.argv[sys.argv.index("--")+1]
for n,f in(("lamp_T",lambda p:1),("lamp_R",lambda p:1),("bumper_R",lambda p:p[2]>.62 and p[1]>1.9),("quarter",lambda p:p[1]>1.72 and p[2]>.70),("quarter",lambda p:p[1]<.70 and p[2]<1.03),("fender",lambda p:p[1]>-.80),("sill",lambda p:p[2]>.27 and p[1]<.65)):
    for L in pickle.load(open(D+f"/cache/{n}.pkl","rb"))["loops"]:
        L=[tuple(round(float(c),3) for c in p) for p in L if f(p)]; k=max(1,len(L)//26); L and print("LP",n,len(L),L[::k])
