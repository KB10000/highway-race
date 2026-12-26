# gen_rig.py : writes rig_scripts/BmvM44.luau and replace_m44_rig.luau from the measured places (metres -> studs x=-4X y=4Z z=4Y)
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
S=S[S.index("local rgb"):]; S="-- BMV M44 Gran rig: settings only, same layout as NissonZed. Pivots and the suspension table come from\n-- the Blender export (M44_rig_work/rigsplit.py, insets.py). Studs, car facing -Z, origin on the road\n-- under the model's centre. No Drive table on purpose: the car drives exactly as it did before.\n-- The front doors and the boot open; the rear doors are their own mesh (RearDoors) and stay shut, as on the RS3.\n"+S
at("Hinge_Door_L",v(.880,-.735,.60)); at("Hinge_Door_R",v(-.880,-.735,.60)); at("Hinge_Hatch",v(0,1.327,1.334))
at("PedalClutch",v(.48,-.82,.555)); at("PedalBrake",v(.370,-.82,.555)); at("PedalThrottle",v(.245,-.81,.520))
for i in "123": at("Needle"+i,v(.390,-.505,.905))
at("SteeringWheel",v(.390,-.272,.837)); sub(r"(\tSteeringWheel = \{ At = v3\([^)]*\), Axis = )v3\([^)]*\)",r"\g<1>v3(0, 0.36, 0.933)"); at("Shifter",v(.023,-.156,.630)); at("Handbrake",v(0,-.02,.64))
for n in ("FL","FR","RL","RR"): b=BX["Tyre_"+n]; at("Wheel_"+n,v(b[0],b[1],b[2]))
S=re.sub(r"Row = \{[^}]*\}","Row = { 0, 0, 0, 0, 0, 0 }",S)
sub(r'(Anchor = \{ Part = "Body", At = )v3\([^)]*\)',r"\g<1>"+v(*BX["Body"][:3])); one("TyreRadius","1.342","\t"); one("WheelBase","11.424","\t"); sub(r"a firm track car","a firm road car")
for s in "LR": sub('\t\t\t"DoorInner_%s",\n'%s,'\t\t\t"DoorInner_%s",\n\t\t\t"DoorAccent_%s",\n'%(s,s))
sub(r'\t\tHatch = \{.*?\n\t\t\},','\t\tHatch = {\n'+"".join('\t\t\t"%s",\n'%n for n in ("Hatch","HatchDark","HatchInner","HatchChrome","HatchMetal","HatchLens","HatchLight","HatchBrake","HatchReverse","RearGlass","BrakeLight3"))+'\t\t},'); sub('\t\t\t"SteeringWheelAccent",\n',"")
sub('"HatchSignal_L", ',""); sub('"HatchSignal_R", ',"")
sub(r"(\tLow = \{\s*At = )v3\([^)]*\)",r"\g<1>"+v(.744,-1.90,.682)); sub(r"(\tHigh = \{\s*At = )v3\([^)]*\)",r"\g<1>"+v(.581,-2.01,.655)); sub(r"(\tBrake = \{\s*At = )v3\([^)]*\)",r"\g<1>"+v(.65,2.35,.84)); sub(r"(\tReverse = \{\s*At = )v3\([^)]*\)",r"\g<1>"+v(.51,2.39,.90))
sub('\t\t\t"Body",\n\t\t\t"Trim",','\t\t\t"Body",\n\t\t\t"RearDoors",\n\t\t\t"Trim",')
vec("Hip","v3(-1.534, 2.13, 0.44)"); one("HeadY","4.3"); one("RoofY","5.42"); one("BackZ","1.55"); one("Recline","11"); sub(r"Radius = 0.655","Radius = 0.688"); vec("Shifter","v3(-0.092, 2.8, -0.6)"); vec("Nitro","v3(-1.176, 3.19, -1.01)"); vec("Lap","v3(-1.534, 2.6, -0.1)")
vec("Throttle","v3(-0.98, 1.73, -2.6)"); vec("Brake","v3(-1.48, 1.85, -2.58)"); vec("Rest","v3(-2.4, 1.68, -3.06)")
sub(r"(Main = true,\s*At = )v3\([^)]*\)",r"\g<1>"+v(0,-.2460,1.2132)); sub(r"Vector2.new\(0.88, 0.19\)","Vector2.new(0.86, 0.19)")
for s,g in (("L",-1),("R",1)): sub(r'(Part = "MirrorGlass_%s",\s*At = )v3\([^)]*\)(,\s*Normal = )v3\([^)]*\)(,\s*Size = )Vector2.new\([^)]*\)'%s,r"\g<1>v3(%s, 4.134, -1.505)\g<2>v3(%s, 0, 0.942)\g<3>Vector2.new(0.81, 0.46)"%(3.735*g,-.335*g))
sub(r"Tips = \{[^}]*\}","Tips = { "+v(.545,2.462,.325)+", "+v(-.545,2.462,.325)+" }"); sub(r"Radius = 0.14","Radius = 0.2")
vec("Eye","v3(-1.534, 4.62, 0.6)"); vec("Dash","v3(0, 4.5, -0.9)")
for a,b in (("v3(-1.38, 4.9, 0.7)","v3(-1.5, 5, 0.3)"),("v3(0.28, 3.95, -0.5)","v3(0.28, 3.95, -0.8)"),("v3(1.6, 3.8, -0.5)","v3(1.6, 3.8, -0.8)")): assert a in S,a; S=S.replace(a,b)
S=S.replace('Shifter = { "ShifterDark"','Shifter = { "Shifter", "ShifterDark"')
S=S.replace("Hatch = 66","Hatch = 54")
open("rig_scripts/BmvM44.luau","w",encoding="utf-8",newline="\n").write(S)
R=open(C+"checkpoints/import_ready/replace_k63_rig.luau",encoding="utf-8").read()
def r(a,b):
    global R; assert a in R,a; R=R.replace(a,b)
r("MercK63Coupe-v1rig-20261226","BmvM44-v1rig-20261226"); r("MercK63Coupe","BmvM44"); r("Mersedez C63","BMV M44")
R=re.sub(r"meshes == \d+, \"expected \d+",'meshes == %d, "expected %d'%(len(BX),len(BX)),R)
pl=lambda X,Y,Z:v(X,Y,Z).replace("v3","Vector3.new")
R,k=re.subn(r"for name, d in \{ ClusterDisplay = .*? do\n","for name, d in { ClusterDisplay = { %s, Vector3.new(0, 0.3085, 0.951), Vector3.new(1.02, 0.25, 0.01) }, CentreScreen = { %s, Vector3.new(0, 0.709, 0.705), Vector3.new(1.46, 0.52, 0.01) } } do\n"%(pl(.390,-.4977,.9074),pl(.0035,-.4514,.9284)),R,count=1,flags=re.S); assert k
R,k=re.subn(r'extra\("Roof".*','extra("Roof", Vector3.one * 0.05, CFrame.new(0, 4.85, 0.4), 1)',R); assert k
open("replace_m44_rig.luau","w",encoding="utf-8",newline="\n").write(R)
print("GEN ok",len(BX))
