import sys,traceback,os,json
a=sys.argv[sys.argv.index("--")+1:]; W=a[0]; R=open(W+"/repo.txt").read().strip(); log=open(f"{W}/final.log","w")
try:
    import bpy,bmesh
    KP=R+"/art/blender/Abdur/build_vehicle_batch_v5.py"; b={"__name__":"batch","__file__":KP}; src=open(KP,encoding="utf-8").read().rstrip(); assert src.endswith("\nmain()"); exec(compile(src[:-6],KP,"exec"),b)   # functions only
    ID="Porshe992"; out=R+"/art/export/Abdur/V5/"+ID; os.makedirs(out,exist_ok=True)
    b["CARS"][ID]=("p992","Porsche 911 Turbo S (992)",9)
    spec=dict(NAME="p992",L=4.535,W=1.900,H=1.303,WB=2.450,TRACK_F=1.583,TRACK_R=1.600,TYRE_R=.354)
    bpy.ops.wm.open_mainfile(filepath=W+"/p992.blend"); D=bpy.data.objects
    for o in list(D):
        if o.type!="MESH": D.remove(o,do_unlink=True)
    log.write(str([o.name for o in D])+"\n")
    bpy.ops.object.select_all(action="DESELECT"); D["Lining"].select_set(True); D["Interior"].select_set(True); bpy.context.view_layer.objects.active=D["Interior"]; bpy.ops.object.join()
    for o,n in (("LampCover","Lens"),("Accent","Accents")): D[o].name=n; D[n].data.name=n
    for o in D:
        bm=bmesh.new(); bm.from_mesh(o.data); bad=[f for f in bm.faces if f.calc_area()<3e-9]; bmesh.ops.delete(bm,geom=bad,context="FACES")
        bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS"); bm.to_mesh(o.data); bm.free()
    r=b["stage_validate"](ID,spec,out); log.write(json.dumps({k:r[k] for k in("lod0_tris","dimensions","issues")})+"\n")
    bpy.ops.wm.save_as_mainfile(filepath=W+"/porshe992_abdur.blend")
    # rear hatch glass = the islands behind the cabin that cross the centre line
    g=D["Glass"]; bm=bmesh.new(); bm.from_mesh(g.data); seen=set(); rear=set()
    for f0 in bm.faces:
        if f0 in seen: continue
        st=[f0]; isl=[]; seen.add(f0)
        while st:
            f=st.pop(); isl.append(f)
            for v in f.verts:
                for h in v.link_faces:
                    if h not in seen: seen.add(h); st.append(h)
        P=[v.co for f in isl for v in f.verts]; xs=[p.x for p in P]; ys=[p.y for p in P]; cy=sum(ys)/len(ys)
        isr=min(ys)>.80; log.write(f"glass {min(xs):.2f}..{max(xs):.2f} y {min(ys):.2f}..{max(ys):.2f} {isr}\n")
        if isr: rear|={f.index for f in isl}
    bm.free()
    if rear:
        q=g.copy(); q.data=g.data.copy(); q.name=q.data.name="RearGlass"; bpy.context.scene.collection.objects.link(q)
        for o,keep in ((g,False),(q,True)):
            bm=bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[f for f in bm.faces if (f.index in rear)!=keep],context="FACES"); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS"); bm.to_mesh(o.data); bm.free()
    b["split_glass"]=lambda y:None; b["prepare_export_copy"](ID)
    n=0
    for o in bpy.context.scene.objects: o.data.calc_loop_triangles(); n+=len(o.data.loop_triangles)
    assert n<=b["LOD0_MAX"],n
    S={}; exec(open(W+"/splitw.py",encoding="utf-8").read(),S); S["split_wheels"](log)
    p=f"{out}/{ID}_LOD0_split.fbx"; b["write_fbx"](p); log.write(f"tris {n} {os.path.getsize(p)//1024}KB {b['round_trip'](p,spec['L']*4)}\n")
    for o in bpy.data.objects:
        if o.type=="MESH":
            me=o.data; cn=me.corner_normals; c=0
            for f in me.polygons:
                m=[cn[l].vector for l in f.loop_indices]
                if any(all(m[j].dot(m[k])>.985 for j in range(len(m)) for k in range(len(m)) if i not in(j,k)) and max(m[j].dot(m[i]) for j in range(len(m)) if j!=i)<.92 for i in range(len(m))): c+=1
            if c: log.write(f"nrm {o.name} {c}/{len(me.polygons)}\n")
except Exception: log.write(traceback.format_exc())
log.write("done"); log.close()
