import sys,pickle,numpy as np
D=sys.argv[sys.argv.index("--")+1]; W=D+"/cache"
def L(n): return [np.array(l) for l in pickle.load(open(f"{W}/{n}.pkl","rb"))["loops"]]
for l in L("quarter"):
    for i,p in enumerate(l):
        if p[1]>1.70 and p[2]>.70 : print(i,np.round(p,3).tolist(),end=" ")
print("\nS")
for l in L("bumper_S"):
    if len(l)>12: print([np.round(p,3).tolist() for p in l if p[1]>1.6])
print("duck",[np.round(p,3).tolist() for l in L("duck") for p in l if p[0]>.5 and p[2]<.9])
print("lamp",[np.round(p,3).tolist() for l in L("lamp_R") for p in l][::3])
