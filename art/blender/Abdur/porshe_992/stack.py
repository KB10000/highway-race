import bpy,sys,numpy as np
D,o,*F=sys.argv[sys.argv.index("--")+1:]; I=[]
for f in F: i=bpy.data.images.load(D+"/"+f); I.append(np.array(i.pixels[:],np.float32).reshape(i.size[1],i.size[0],4))
w=max(i.shape[1] for i in I); m=np.concatenate([np.pad(i,((0,0),(0,w-i.shape[1]),(0,0)),constant_values=1) for i in I[::-1]],0)
i=bpy.data.images.new("o",m.shape[1],m.shape[0]); i.pixels.foreach_set(m.ravel()); i.filepath_raw=D+"/"+o; i.file_format="JPEG"; i.save()
