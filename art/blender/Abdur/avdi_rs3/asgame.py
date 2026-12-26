# asgame.py : draw like Roblox: back faces hidden, except on the parts that are DoubleSided in the game
def asgame_():
    import bpy,bmesh
    sh=bpy.context.scene.display.shading; sh.show_backface_culling=True
    for o in bpy.data.objects:
        if o.type!="MESH" or o.name not in("Interior","Trim","Shadow","RearGlass","Hatch","HatchDark","HatchInner"): continue
        bm=bmesh.new(); bm.from_mesh(o.data); g=bmesh.ops.duplicate(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:]); bmesh.ops.reverse_faces(bm,faces=[f for f in g["geom"] if isinstance(f,bmesh.types.BMFace)]); bm.to_mesh(o.data); bm.free()
asgame_()
