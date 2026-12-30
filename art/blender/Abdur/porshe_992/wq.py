import pickle,numpy as np
d=pickle.load(open("cache/sill1.pkl","rb")); V=np.array(d["v"],float); print(d["part"],V.min(0).round(3),V.max(0).round(3),len(d["f"]),d["nsurf"])
V=V[V[:,0]>0]
for y in (-.95,-.6,-.2,.2,.6,.95,1.0):
    q=V[np.abs(V[:,1]-y)<.03]; q=q[np.argsort(-q[:,2])]; print(y,[(round(float(a),3),round(float(b),3)) for a,_,b in q[::max(1,len(q)//9)]])
