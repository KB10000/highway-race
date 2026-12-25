# one half arm averaged over 5 arms x 2 mirrored sides -> cache/sector.npz + enlarged picture + depth table
import bpy,sys,math,numpy as np
D=sys.argv[sys.argv.index("--")+1]; W=D+"/cache"; z=np.load(W+"/wheel.npz"); T=z["T"]; g=z["g"]; S0=g[1]-g[0]; h=.001; u=np.arange(-.07,.1701,h); v=np.arange(0,.2781,h); U,V=np.meshgrid(u,v)
def s(k,m):
    a=2*math.pi*k/5; x,y=(m*U)*math.cos(a)-V*math.sin(a),(m*U)*math.sin(a)+V*math.cos(a); I=np.round((x-g[0])/S0).astype(int).clip(0,len(g)-1); J=np.round((y-g[0])/S0).astype(int).clip(0,len(g)-1); return np.nan_to_num(T[J,I],nan=-.2)
r=np.median(np.stack([s(k,m) for k in range(5) for m in (1,-1)]),0); np.savez(W+"/sector.npz",r=r,u=u,v=v)
a=np.where(r>-.12,r,np.nan); gy,gx=np.gradient(np.nan_to_num(a,nan=0)); k=4; im=np.where(np.isnan(a),0,np.clip(.55+(gx-gy)*70,.05,1)).repeat(k,0).repeat(k,1); I=np.ones((*im.shape,4),np.float32); I[...,:3]=im[...,None]
for i in range(0,240,10): I[::(3 if (i-70)%50==0 else 10),i*k,:3]=(1,.8,0)
for i in range(0,278,10): I[i*k,::(3 if i%50==0 else 10),:3]=(1,.8,0)
b=bpy.data.images.new("s",I.shape[1],I.shape[0]); b.pixels.foreach_set(I.ravel()); b.filepath_raw=W+"/sector.png"; b.file_format="PNG"; b.save()
print("depth mm from hub plane; columns u=0,4,..72"); 
for j in range(20,278,8): print(f"v{j:3}"," ".join(f"{r[j,70+i]*1000:4.0f}" if r[j,70+i]>-.15 else "   ." for i in range(0,92,4)))
