import sys,numpy as np
z=np.load(sys.argv[1]+"/cache/field_side.npz"); print({k:z[k].shape for k in z.files}); F=z["F"]; N=z["F2"]
for px in (650,760,860,960,1060,1160,1260,1360,1420):
    print(px," ".join(f"{F[j,px]:.3f}/{np.asarray(N[j,px]).ravel()[0]:+.2f}" for j in range(270,345,5)))
