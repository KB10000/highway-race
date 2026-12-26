# slc.py D out "file" ... -- "axis,val,u0,u1,v0,v1" : cross-section lines of each file overlaid (first red = reference, second white = mine)
import bpy,sys,numpy as np
A=sys.argv[sys.argv.index("--")+1:]; D,OUT=A[:2]; k=A.index("::"); FS=A[2:k]; VS=[ [float(x) for x in q.split(",")] for q in A[k+1:]]
S=520; img=[np.zeros((S,S,3),np.float32)+.04 for _ in VS]; COL=[(1,.25,.2),(.9,.9,.9)]
for fi,f in enumerate(FS):
    bpy.ops.wm.open_mainfile(filepath=f"{D}/{f}"); V=[];T=[];b=0;M=[]
    for o in bpy.data.objects:
        if o.type!="MESH": continue
        m=o.data; m.calc_loop_triangles(); v=np.array([o.matrix_world@p.co for p in m.vertices]); t=np.array([q.vertices[:] for q in m.loop_triangles])
        if len(t): V.append(v);T.append(t+b);b+=len(v);M+=[o.name]*len(t)
    V=np.concatenate(V);T=np.concatenate(T); M=np.array(M)
    for im,(ax,val,u0,u1,v0,v1) in zip(img,VS):
        ax=int(ax); ot=[i for i in range(3) if i!=ax]; d=V[T][:,:,ax]-val; idx=np.where((d.min(1)<0)&(d.max(1)>0))[0]; X=V[T[idx]]; d=d[idx]; sc=S/max(u1-u0,v1-v0)
        for x,dd,mm in zip(X,d,M[idx]):
            P=[]
            for a,c in ((0,1),(1,2),(2,0)):
                if dd[a]*dd[c]<0: s=dd[a]/(dd[a]-dd[c]); P.append(x[a]+(x[c]-x[a])*s)
            if len(P)<2: continue
            p,q=np.array(P[0])[ot],np.array(P[1])[ot]; n=int(np.linalg.norm(p-q)*sc)+2; L=p+(q-p)*np.linspace(0,1,n)[:,None]; i=((L[:,0]-u0)*sc).astype(int); j=((L[:,1]-v0)*sc).astype(int); ok=(i>=0)&(j>=0)&(i<S)&(j<S)
            c=COL[fi]; c=(.3,.6,1) if fi and mm in("Shadow","Trim","HatchDark","HatchInner","Interior") else c
            im[j[ok],i[ok]]=np.maximum(im[j[ok],i[ok]]*.5,c)
m=np.concatenate([np.pad(i,((0,3),(0,3),(0,0)),constant_values=1) for i in img],1); m=np.concatenate([m,np.ones(m.shape[:2]+(1,),np.float32)],2); i=bpy.data.images.new("o",m.shape[1],m.shape[0]); i.pixels.foreach_set(m.astype(np.float32).ravel()); i.filepath_raw=f"{D}/compare/{OUT}.jpg"; i.file_format="JPEG"; i.save()
