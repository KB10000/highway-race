import numpy as np,json
z=np.load("cache/scan_trunk.npz"); n=json.load(open("cache/labels.json")); L=z["L"]; u,v=z["u"],z["v"]
T=z["T"]
for j in range(len(v)-1,0,-4):
    if .24<v[j]<.42: print(f"{v[j]:.3f}"," ".join(n[L[j,i]][:5] if L[j,i]>=0 else "-" for i in range(150,250,6)))
print([n[i] for i in L[:, 0][::8]])
