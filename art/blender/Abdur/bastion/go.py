import sys,os,time; W=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,W); sys.dont_write_bytecode=True
import bpy; bpy.ops.wm.read_factory_settings(use_empty=True)
from tk import *; import body,view
a=sys.argv[sys.argv.index("--")+1:]; t=time.time(); views=a[0].split(","); out=a[1]; opt=a[2:]
body.body(); body.outside(); body.nose(); body.tailend(); body.wheels(); body.under(); body.extras()
try: import cabin; cabin.build(); cabin.speck()
except ModuleNotFoundError as e: print("no cabin",e)
if "gun" in opt: import gun; gun.build(at=(0,7.12,2.3))
O=finish(); T=0
for n,o in sorted(O.items()): k=len(o.data.polygons); T+=k; bb=[(min(v.co[i] for v in o.data.vertices),max(v.co[i] for v in o.data.vertices)) for i in(0,2,1)]; print("PARTX "[:5+(max(map(abs,bb[0]))>4.6)]+"%-18s %6d  x %.2f %.2f y %.2f %.2f z %.2f %.2f"%(n,k,*bb[0],*bb[1],-bb[2][1],-bb[2][0]))
print("TOTAL",T,"build %.0fs"%(time.time()-t)); view.look(O); bpy.ops.wm.save_as_mainfile(filepath=W+"/truck.blend",compress=True)
view.studio(); fs=[]
if "open" in opt:
    import re
    def swing(names,at,deg):
        m=M.Translation(V((at[0],-at[2],at[1])))@M.Rotation(math.radians(deg),4,"Z")@M.Translation(-V((at[0],-at[2],at[1])))
        for n in names: O[n].matrix_world=m@O[n].matrix_world
    dr=lambda s:[n for n in O if re.match(r"(Door\w*|GlassDoor|Mirror\w*)_"+s+"$",n)]
    swing(dr("L"),(-3.93,3,-3.36),-58); swing(["Hatch","HatchDark","HatchLining","HatchMetal","RearGlass","BrakeLight3"],(2.05,3,9.22),85)
big="big" in opt
for v in views: f=f"{W}/pics/_{v}.jpg"; view.shot(f,*view.VIEWS[v],**(dict(w=1400,h=860) if big else {}),lit="open" in opt or v in("eye","dash","back","cabl","seats","wall")); fs.append(f)
view.sheet(fs,f"{W}/pics/{out}.jpg"); os.rename(f"{W}/pics/{out}.jpg",f"{W}/pics/{out}.jpg"); print("done %.0fs"%(time.time()-t))
