import bpy,sys,numpy as np
D,ch,x0,y0,x1,y1,k,out=sys.argv[sys.argv.index("--")+1:]; x0,y0,x1,y1,k=map(int,(x0,y0,x1,y1,k))
z=np.load(f"{D}/cache/scan_{ch}.npz"); N=z["N"][::-1]; T=z["T"][::-1]; L=z["L"][::-1]
a=np.clip(N@np.array([.35,-.55 if ch=="front" else .55,.75]),0,1)[...,None]*.75+.2; r=np.random.RandomState(5).rand(400,3)*.6+.4; c=a*r[L%400]; c[L<0]=0
c=c[y0:y1,x0:x1].repeat(k,0).repeat(k,1); 
for v in range((x0//20+1)*20,x1,20): c[::3,(v-x0)*k]=(1,1,0) if v%100==0 else (0,0,0)
for v in range((y0//20+1)*20,y1,20): c[(v-y0)*k,::3]=(1,1,0) if v%100==0 else (0,0,0)
im=bpy.data.images.new("l",c.shape[1],c.shape[0]); q=np.ones((*c.shape[:2],4),np.float32); q[...,:3]=c[::-1]; im.pixels.foreach_set(q.ravel()); im.filepath_raw=f"{D}/compare/{out}.jpg"; im.file_format="JPEG"; im.save()
