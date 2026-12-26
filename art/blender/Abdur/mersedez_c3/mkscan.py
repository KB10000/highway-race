# makes scan.py for the C3 from the C63 one: labels are "object|material"
import sys
D=sys.argv[sys.argv.index("--")+1]; t=open(D+"/../C3_rig_work/scan.py").read()
a=t.index("KEY=None"); b=t.index("try:\n"); t=t[:a]+'''EXT="body_sedan door_FL door_RL_sedan bumper_F_amg headlight_L headlightglass_halogen_L bumper_RAMG trunk_sedan hood avant roof_sedan fender_L taillight_euro_L lajsnaFL lajsnaRL windshield rearglass_sedan doorglass_FL doorglass_RL_sedan".split()
'''+t[b:]
a=t.index("    bpy.ops.wm.open_mainfile"); b=t.index("    order=sorted(names)")
t=t[:a]+'''    bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref_n.blend"); V=[];F=[];lab=[];names=[];NN=[]
    for q in EXT:
        o=bpy.data.objects["w204_"+q]; n=len(o.data.vertices); v=np.empty(n*3); o.data.vertices.foreach_get("co",v); v=v.reshape(-1,3)
        cn=np.empty(len(o.data.loops)*3); o.data.corner_normals.foreach_get("vector",cn); cn=cn.reshape(-1,3); cn/=np.linalg.norm(cn,axis=1)[:,None]+1e-12; b=len(V); V+=[Vector(x) for x in v]; mn=[m.name.replace("w204_","") for m in o.data.materials]
        for p in o.data.polygons:
            t=q+"|"+mn[p.material_index]
            if t not in names: names.append(t)
            F.append([i+b for i in p.vertices]); NN.append(cn[p.loop_start:p.loop_start+p.loop_total]); lab.append(names.index(t))
'''+t[b:]
open(D+"/scan.py","w").write(t)
