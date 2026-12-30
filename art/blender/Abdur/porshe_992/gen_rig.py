# gen_rig.py : writes rig_scripts/Porshe991.luau and replace_p992_rig.luau from the measured places (metres -> studs x=-4X y=4Z z=4Y)
import re
C="../C63_rig_work/"; S=open(C+"rig_scripts/MercK63Coupe.luau",encoding="utf-8").read()
f_=lambda a:("%.3f"%(round(a,3)+0.)).rstrip("0").rstrip(".")
def v(X,Y,Z): return "v3(%s, %s, %s)"%(f_(-4*X),f_(4*Z),f_(4*Y))
def sub(pat,rep,n=1):
    global S; S,k=re.subn(pat,lambda m:m.expand(rep) if "\\g" in rep else rep,S,count=n,flags=re.S); assert k,pat
def at(name,val): sub(r"(\t%s = \{ At = )v3\([^)]*\)"%name,r"\g<1>"+val)
def one(k,val,ind="\t\t"): sub(r"(\n%s%s = )[^\n]*?(,(?: --[^\n]*)?\n)"%(ind,k),r"\g<1>"+val+r"\g<2>")
def vec(k,val): sub(r"(\n\t\t%s = )v3\([^)]*\)"%k,r"\g<1>"+val)
BX={}
for l in open("finalrig.log"):
    m=re.match(r"BOX (\S+) .*?at\s+(\S+)\s+(\S+)\s+(\S+)\s+size\s+(\S+)\s+(\S+)\s+(\S+)",l)
    if m: BX[m[1]]=[float(q)/4 for q in m.groups()[1:]]
S=S[S.index("local rgb"):]; S="-- Porshe 992 rig: settings only, same layout as NissonZed. Pivots and the suspension table come from\n-- the Blender export (P992_rig_work/rigsplit.py, insets.py). Studs, car facing -Z, origin on the road\n-- under the model's centre. No Drive table on purpose: the car drives exactly as it did before.\n-- Both doors and the front boot open (group Hatch, hinge at the windscreen, so its angle is negative). The rear lid stays shut.\n"+S
at("Hinge_Door_L",v(.882,-.712,.60)); at("Hinge_Door_R",v(-.882,-.712,.60)); at("Hinge_Hatch",v(0,-.745,.885))
at("PedalClutch",v(.41,-.79,.510)); at("PedalBrake",v(.300,-.79,.510)); at("PedalThrottle",v(.160,-.82,.455))
for i in "123": at("Needle"+i,v(.3395,-.500,.826))
at("SteeringWheel",v(.3395,-.2285,.7625)); sub(r"(\tSteeringWheel = \{ At = v3\([^)]*\), Axis = )v3\([^)]*\)",r"\g<1>v3(0, 0.2623, 0.965)"); at("Shifter",v(0,-.250,.590)); at("Handbrake",v(0,-.02,.60))
for n in ("FL","FR","RL","RR"): b=BX["Tyre_"+n]; at("Wheel_"+n,v(b[0],b[1],b[2]))
S=re.sub(r"Row = \{[^}]*\}","Row = { 0, 0, 0, 0, 0, 0 }",S)
sub(r'(Anchor = \{ Part = "Body", At = )v3\([^)]*\)',r"\g<1>"+v(*BX["Body"][:3])); one("TyreRadius","1.415","\t"); one("WheelBase","9.8","\t"); sub(r"a firm track car","a firm road car")
for s in "LR": sub('\t\t\t"DoorShell_%s",\n'%s,"")
sub(r'\t\tHatch = \{.*?\n\t\t\},','\t\tHatch = {\n'+"".join('\t\t\t"%s",\n'%n for n in ("Hatch","HatchDark","HatchInner","HatchChrome","HatchMetal","HatchAccent"))+'\t\t},'); sub('\t\t\t"SteeringWheelAccent",\n',"")
sub('"HatchSignal_L", ',""); sub('"HatchSignal_R", ',"")
sub(r"(\tLow = \{\s*At = )v3\([^)]*\)",r"\g<1>"+v(.709,-1.80,.70)); sub(r"(\tHigh = \{\s*At = )v3\([^)]*\)",r"\g<1>"+v(.709,-1.82,.70)); sub(r"(\tBrake = \{\s*At = )v3\([^)]*\)",r"\g<1>"+v(.66,2.18,.74)); sub(r"(\tReverse = \{\s*At = )v3\([^)]*\)",r"\g<1>"+v(.516,2.20,.74))
sub('\t\t\t"Body",\n\t\t\t"Trim",','\t\t\t"Body",\n\t\t\t"RearDeck",\n\t\t\t"Trim",')
vec("Hip","v3(-1.358, 1.54, 0.46)"); one("HeadY","3.8"); one("RoofY","5.08"); one("BackZ","1.55"); one("Recline","11"); sub(r"Radius = 0.655","Radius = 0.66"); vec("Shifter","v3(0, 2.52, -1)"); vec("Nitro","v3(-1.598, 2.82, -0.84)"); vec("Lap","v3(-1.358, 2, -0.1)")
vec("Throttle","v3(-0.64, 1.47, -2.64)"); vec("Brake","v3(-1.2, 1.69, -2.45)"); vec("Rest","v3(-2.05, 1.35, -2.95)")
sub(r"(Main = true,\s*At = )v3\([^)]*\)",r"\g<1>"+v(0,-.2455,1.1245)); sub(r"Vector2.new\(0.88, 0.19\)","Vector2.new(0.75, 0.19)")
for s,g in (("L",-1),("R",1)): sub(r'(Part = "MirrorGlass_%s",\s*At = )v3\([^)]*\)(,\s*Normal = )v3\([^)]*\)(,\s*Size = )Vector2.new\([^)]*\)'%s,r"\g<1>v3(%s, 3.718, -1.042)\g<2>v3(%s, 0, 0.927)\g<3>Vector2.new(0.76, 0.44)"%(3.65*g,-.376*g))
sub(r"Tips = \{[^}]*\}","Tips = { "+v(.42,2.275,.33)+", "+v(-.42,2.275,.33)+" }"); sub(r"Radius = 0.14","Radius = 0.2")
vec("Eye","v3(-1.358, 4.56, 0.5)"); vec("Dash","v3(0, 4.15, -1)")
for a,b in (("v3(-1.38, 4.9, 0.7)","v3(-1.36, 4.7, 0.3)"),("v3(0.28, 3.95, -0.5)","v3(0.28, 3.4, -0.9)"),("v3(1.6, 3.8, -0.5)","v3(1.36, 3.3, -0.9)")): assert a in S,a; S=S.replace(a,b)
S=S.replace('Shifter = { "ShifterDark"','Shifter = { "Shifter", "ShifterDark"')
assert "Hatch = 66" in S; S=S.replace("Hatch = 66","Hatch = -50")
for a,b in (('"DoorCards", ',''),*[('"MirrorSignal_%s" }, Colour'%c,'"MirrorSignal_%s", "RearSignal_%s" }, Colour'%(c,c)) for c in "LR"],('Parts = { "RunningLights", "HatchLight" }','Parts = { "RunningLights" }'),('Parts = { "BrakeLights", "HatchBrake" }','Parts = { "BrakeLights" }'),('Parts = { "HatchReverse" }','Parts = { "ReverseLights" }'),('"GlassDoor_R", "RearGlass" }','"GlassDoor_R" }'),*[('Still = { "Caliper_%s" }'%c,'Still = { "Caliper_%s", "CaliperMetal_%s" }'%(c,c)) for c in ("FL","FR","RL","RR")]): assert a in S,a; S=S.replace(a,b)
open("rig_scripts/Porshe991.luau","w",encoding="utf-8",newline="\n").write(S)
R=open(C+"checkpoints/import_ready/replace_k63_rig.luau",encoding="utf-8").read()
def r(a,b):
    global R; assert a in R,a; R=R.replace(a,b)
r("MercK63Coupe-v1rig-20261226","Porshe991-v1rig-20261229"); r("MercK63Coupe","Porshe991"); r("Mersedez C63","Porshe 992")
r('Calipers = { R(190, 20, 24)','Calipers = { R(204, 148, 5)')
r('local LOOK = {','local LOOK = { RearSignal = "BrakeLights", RearDeck = "Body", CaliperMetal = "Trim",')
r('if base == "RearGlass" or base == "Hatch" or','if base == "Hatch" or')
R=re.sub(r"meshes == \d+, \"expected \d+",'meshes == %d, "expected %d'%(len(BX),len(BX)),R)
pl=lambda X,Y,Z:v(X,Y,Z).replace("v3","Vector3.new")
r("Position.Z - 11 and","Position.Z - 9 and")
R,k=re.subn(r"for name, d in \{ ClusterDisplay = .*? do\n","for name, d in { ClusterDisplay = { %s, Vector3.new(0, 0.0995, 0.995), Vector3.new(1.57, 0.44, 0.01) }, CentreScreen = { %s, Vector3.new(0, 0.05, 0.9987), Vector3.new(0.94, 0.29, 0.01) } } do\n"%(pl(.336,-.4995,.827),pl(-.0195,-.4391,.794)),R,count=1,flags=re.S); assert k
R,k=re.subn(r'extra\("Roof".*','extra("Roof", Vector3.one * 0.05, CFrame.new(0, 4.95, 0.7), 1)',R); assert k
open("replace_p992_rig.luau","w",encoding="utf-8",newline="\n").write(R)
print("GEN ok",len(BX))
