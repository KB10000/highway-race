import bpy,sys
# join2.py D out a.jpg b.jpg : stacks sheets
import numpy as np
D,out,*F=sys.argv[sys.argv.index("--")+1:]; I=[bpy.data.images.load(D+"/compare/"+f) for f in F]; A=[np.array(i.pixels[:]).reshape(i.size[1],i.size[0],4) for i in I]; w=max(a.shape[1] for a in A); A=[np.pad(a,((0,0),(0,w-a.shape[1]),(0,0))) for a in A]; a=np.vstack(A[::-1]); im=bpy.data.images.new("o",w,a.shape[0]); im.pixels=a.ravel().tolist(); im.filepath_raw=D+"/compare/"+out; im.file_format="JPEG"; im.save()
