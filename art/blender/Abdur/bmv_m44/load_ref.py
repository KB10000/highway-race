import bpy, sys, json, traceback
import numpy as np
import xml.etree.ElementTree as ET
from mathutils import Matrix
A=sys.argv[sys.argv.index("--")+1:]; DAE,OUT=A[0],A[1]
N="{http://www.collada.org/2005/11/COLLADASchema}"
log=open(OUT+"/load.log","w")
try:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    root=ET.parse(DAE).getroot()
    mats={}
    for m in root.iter(N+"material"): mats[m.get("id")]=m.get("name")
    meshes={}
    for g in root.iter(N+"geometry"):
        me=g.find(N+"mesh")
        if me is None: continue
        src={}
        for s in me.findall(N+"source"):
            fa=s.find(N+"float_array")
            if fa is not None and fa.text: src[s.get("id")]=np.array(fa.text.split(),dtype=np.float64)
        v=me.find(N+"vertices"); vid=v.get("id")
        pos=None
        for i in v.findall(N+"input"):
            if i.get("semantic")=="POSITION": pos=src.get(i.get("source")[1:])
        if pos is None: continue
        pos=pos.reshape(-1,3); faces=[]; fm=[]; mn=[]
        for t in list(me.findall(N+"triangles"))+list(me.findall(N+"polylist")):
            p=t.find(N+"p")
            if p is None or not p.text: continue
            ins=t.findall(N+"input"); st=max(int(i.get("offset")) for i in ins)+1
            vo=[int(i.get("offset")) for i in ins if i.get("semantic")=="VERTEX"][0]
            idx=np.array(p.text.split(),dtype=np.int64).reshape(-1,st)[:,vo]
            mat=mats.get(t.get("material"),t.get("material") or "none")
            if mat not in mn: mn.append(mat)
            k=mn.index(mat)
            if t.tag==N+"triangles": fs=idx.reshape(-1,3).tolist()
            else:
                vc=[int(x) for x in t.find(N+"vcount").text.split()]; fs=[]; o=0
                for c in vc: fs.append(idx[o:o+c].tolist()); o+=c
            faces+=fs; fm+=[k]*len(fs)
        meshes[g.get("id")]=(pos,faces,fm,mn)
    info=[]
    def walk(node,M):
        mt=node.find(N+"matrix")
        if mt is not None: M=M@Matrix(np.array(mt.text.split(),dtype=float).reshape(4,4).tolist())
        for ig in node.findall(N+"instance_geometry"):
            d=meshes.get(ig.get("url")[1:])
            if not d: continue
            pos,faces,fm,mn=d; bd={i.get("symbol"):mats.get(i.get("target")[1:]) for i in ig.iter(N+"instance_material")}; mn=[(bd.get(m) or m).replace("_2022_BMW_M440i_XDrive_Gran_Coupe_","") for m in mn]; me=bpy.data.meshes.new(node.get("name"))
            me.from_pydata(pos.tolist(),[],faces)
            ix=len(info)
            for m in mn: me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
            if len(me.polygons)==len(fm): me.polygons.foreach_set("material_index",fm)
            me.update(); ob=bpy.data.objects.new("p%04d"%ix,me); ob.matrix_world=M
            bpy.context.scene.collection.objects.link(ob)
            w=np.c_[pos,np.ones(len(pos))]@np.array(M).T
            info.append(dict(name="p%04d"%ix,f=len(faces),lo=w[:,:3].min(0).round(3).tolist(),hi=w[:,:3].max(0).round(3).tolist(),mats=mn))
        for c in node.findall(N+"node"): walk(c,M)
    for vs in root.iter(N+"visual_scene"):
        for n in vs.findall(N+"node"): walk(n,Matrix())
    json.dump(info,open(OUT+"/parts.json","w"))
    with open(OUT+"/parts.txt","w") as f:
        for i in sorted(info,key=lambda i:-i["f"]): f.write(f'{i["name"][:34]:35}{i["f"]:7} {i["lo"]} {i["hi"]} {",".join(i["mats"])[:70]}\n')
    bpy.ops.wm.save_as_mainfile(filepath=OUT+"/ref.blend"); log.write("ok %d objects"%len(info))
except Exception: log.write(traceback.format_exc())
log.close()
