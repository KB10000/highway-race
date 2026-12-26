# mirm.py : mirror + wheel measurements of the reference (looked at only)
import bpy,sys,numpy as np
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref_whole.blend"); P=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    M=np.array(o.matrix_world); v=np.array([x.co for x in o.data.vertices]); v=v@M[:3,:3].T+M[:3,3]; m=(v[:,0]>.80)&(v[:,1]>-.75)&(v[:,1]<-.25)&(v[:,2]>.86)&(v[:,2]<1.15)
    if m.sum()>20: print(o.name,m.sum(),v[m].min(0).round(3),v[m].max(0).round(3))
    P.append(v[m])
P=np.vstack(P)
for x in np.arange(.82,1.0,.02):
    q=P[abs(P[:,0]-x)<.012]
    if len(q): print(round(x,2),"y",q[:,1].min().round(3),q[:,1].max().round(3),"z",q[:,2].min().round(3),q[:,2].max().round(3))
