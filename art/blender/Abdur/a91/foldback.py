SLP=np.vstack([x for q in("sill","fender","quarter") for x in PD[q]["loops"]])
def foldback():
    bm=BM(); D=PD["door"]
    for A,N in zip(D["loops"],D["ln"]):
        k=len(A)
        for i in range(k):
            a,b=A[i],A[(i+1)%k]; m=(a+b)/2; e=b-a; L_=np.linalg.norm(e)
            if L_<1e-5 or min(np.linalg.norm(DL_[q]-m,axis=1).min() for q in("door_L","door_T"))>.030 or np.linalg.norm(SLP-m,axis=1).min()<.030: continue
            na,nb=N[i],N[(i+1)%k]; nm=na+nb; nm/=np.linalg.norm(nm); s=np.cross(e/L_,nm)*.009
            f=bm.faces.new([bm.verts.new(x) for x in (a+s-na*.0035,b+s-nb*.0035,b-s-nb*.0035,a-s-na*.0035)]); f.normal_update()
            if f.normal.dot(Vector(nm))<0: f.normal_flip()
    bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=2e-5); say("foldback",len(bm.faces)); add_bm("Body",bm,True,60)
foldback()
