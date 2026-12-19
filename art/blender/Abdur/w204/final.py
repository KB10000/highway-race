import sys,traceback,os,json
a=sys.argv[sys.argv.index("--")+1:]; W,LODN=a[0],int(a[1]); SPLIT=len(a)>2; R=open(W+"/repo.txt").read().strip(); log=open(f"{W}/final{LODN}{"s" if SPLIT else ""}.log","w")
try:
    import bpy
    KP=R+"/art/blender/Abdur/build_vehicle_batch_v5.py"; b={"__name__":"batch","__file__":KP}; src=open(KP,encoding="utf-8").read().rstrip(); assert src.endswith("\nmain()"); exec(compile(src[:-6],KP,"exec"),b)   # functions only: never start the whole batch
    out=R+"/art/export/Abdur/V5/MercC3_W204"; os.makedirs(out,exist_ok=True); ID="MercC3_W204"
    b["CARS"][ID]=("w204","Mercedes-Benz C-Class W204 sedan, AMG body kit",.76)
    spec=dict(NAME="c3",L=4.596,W=1.770,H=1.447,WB=2.760,TRACK_F=1.499,TRACK_R=1.499,TYRE_R=.3175)
    bpy.ops.wm.open_mainfile(filepath=W+"/c3.blend")
    for o in list(bpy.data.objects):
        if o.type!="MESH": bpy.data.objects.remove(o,do_unlink=True)
    I=bpy.data.objects["Interior"]; bpy.ops.object.select_all(action="DESELECT"); bpy.data.objects["Lining"].select_set(True); I.select_set(True); bpy.context.view_layer.objects.active=I; bpy.ops.object.join()
    import bmesh
    from mathutils import Vector
    for o in bpy.data.objects:   # weld the open seams of each part, drop slivers
        bm=bmesh.new(); bm.from_mesh(o.data); bad=[f for f in bm.faces if f.calc_area()<2e-10]; bmesh.ops.delete(bm,geom=bad,context="FACES")
        loose=[v for v in bm.verts if not v.link_faces]; bmesh.ops.delete(bm,geom=loose,context="VERTS"); bm.to_mesh(o.data); bm.free()
    RG=json.load(open(W+"/rings.json")); SEG={1:16,2:12,3:10}.get(LODN,0)
    if LODN:   # badge rings are rebuilt clean per detail level; the general reducer tears thin rings apart
        o=bpy.data.objects["Chrome"]; bm=bmesh.new(); bm.from_mesh(o.data); kill=set()
        for c,z,r0,r1,d in RG:
            c,z=Vector(c),Vector(z)
            def on(v):
                q=v.co-c; h=q.dot(z); r=(q-z*h).length; return -.0025<h<d+.0005 and min(abs(r-k) for k in (r0,(r0+r1)/2,r1))<2e-5
            F=[f for f in bm.faces if all(on(v) for v in f.verts)]; kill|=set(F); log.write(f"ring r{r1}: {len(F)} faces replaced\n")
        bmesh.ops.delete(bm,geom=list(kill),context="FACES"); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS"); bm.to_mesh(o.data); bm.free()
    if LODN==0:
        r=b["stage_validate"](ID,spec,out); log.write(json.dumps({k:r[k] for k in("lod0_tris","dimensions","issues")})+"\n")
        bpy.ops.wm.save_as_mainfile(filepath=W+"/merc_c3_v2_w204_abdur.blend")
    def full_lod0():   # LOD0 ships untrimmed: even a 2% trim tears the hand-set shading normals
        n=0
        for o in bpy.context.scene.objects: o.data.calc_loop_triangles(); n+=len(o.data.loop_triangles)
        assert n<=b["LOD0_MAX"],n
        return n
    b["prepare_export_copy"](ID); extra=len(RG)*SEG*4; t=b["decimate_to"](b["LOD_MAX"][LODN]-extra) if LODN else full_lod0()
    if LODN:
        import math
        o=bpy.data.objects["Chrome"]; bm=bmesh.new(); bm.from_mesh(o.data)
        for c,z,r0,r1,d in RG:
            c,z=Vector(c)*4,Vector(z); x=z.orthogonal().normalized(); y=z.cross(x); rr=[[bm.verts.new(c+z*h*4+(x*math.cos(2*math.pi*i/SEG)+y*math.sin(2*math.pi*i/SEG))*r*4) for i in range(SEG)] for r,h in ((r0,-.001),((r0+r1)/2,d),(r1,-.001))]
            for j in (0,1):
                for i in range(SEG):
                    k=(i+1)%SEG; f=bm.faces.new((rr[j][i],rr[j+1][i],rr[j+1][k],rr[j][k])); f.smooth=False; f.normal_update()
                    if f.normal.dot(z)<0: f.normal_flip()
        bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>3]); bm.to_mesh(o.data); bm.free(); t+=extra
    if SPLIT:   # per-corner wheels, so they can steer and roll in game
        S={}; exec(open(W+"/splitw.py",encoding="utf-8").read(),S); S["split_wheels"](log)
    p=f"{out}/{ID}_LOD{LODN}{"_split" if SPLIT else ""}.fbx"; b["write_fbx"](p); rt=b["round_trip"](p,spec["L"]*4); log.write(f"LOD{LODN} tris {t} {os.path.getsize(p)//1024}KB {rt}\n")
except Exception: log.write(traceback.format_exc())
log.write("done"); log.close()
