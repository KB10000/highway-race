# gen_rig.py : writes rig_scripts/MercC3.luau and replace_c3_rig.luau from the measured places (metres -> studs x=-4X y=4Z z=4Y)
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
S=S[S.index("local rgb"):]; S="-- Mersedez C3 rig: settings only, same layout as NissonZed. Pivots and the suspension table come from\n-- the Blender export (C3_rig_work/rigsplit.py, insets.py). Studs, car facing -Z, origin on the road\n-- under the model's centre. No Drive table on purpose: the car drives exactly as it did before.\n-- The front doors and the boot open; the rear doors are their own mesh (RearDoors) and stay shut, as on the RS3.\n"+S
at("Hinge_Door_L",v(.872,-.748,.60)); at("Hinge_Door_R",v(-.872,-.748,.60)); at("Hinge_Hatch",v(0,1.735,1.095))
at("PedalClutch",v(.48,-.742,.575)); at("PedalBrake",v(.370,-.740,.568)); at("PedalThrottle",v(.245,-.746,.587))
for i in "123": at("Needle"+i,v(.377,-.598,.926))
at("SteeringWheel",v(.377,-.286,.923)); at("Shifter",v(0,-.105,.585)); at("Handbrake",v(.052,.02,.62))
for n in ("FL","FR","RL","RR"): b=BX["Tyre_"+n]; at("Wheel_"+n,v(b[0],b[1],b[2]))
S=re.sub(r"Row = \{[^}]*\}","Row = { 0, 0, 0, 0, 0, 0 }",S)
sub(r'(Anchor = \{ Part = "Body", At = )v3\([^)]*\)',r"\g<1>"+v(*BX["Body"][:3])); one("TyreRadius","1.268","\t"); one("WheelBase","11.04","\t"); sub(r"a firm track car","a firm road car")
for s in "LR": sub('\t\t\t"DoorInner_%s",\n'%s,'\t\t\t"DoorInner_%s",\n\t\t\t"DoorAccent_%s",\n'%(s,s))
sub(r'\t\tHatch = \{.*?\n\t\t\},','\t\tHatch = { "Hatch", "HatchDark", "HatchInner", "HatchChrome", "HatchMetal" },'); sub('\t\t\t"SteeringWheelAccent",\n',"")
sub(r'"RunningLights", "HatchLight"','"RunningLights"'); sub(r'"BrakeLights", "HatchBrake"','"BrakeLights"'); sub(r'"HatchReverse"','"ReverseLights"'); sub('"HatchSignal_L", ',""); sub('"HatchSignal_R", ',"")
sub(r"(\tLow = \{\s*At = )v3\([^)]*\)",r"\g<1>"+v(.655,-1.905,.644)); sub(r"(\tHigh = \{\s*At = )v3\([^)]*\)",r"\g<1>"+v(.525,-1.93,.6215)); sub(r"(\tBrake = \{\s*At = )v3\([^)]*\)",r"\g<1>"+v(.65,2.25,.80)); sub(r"(\tReverse = \{\s*At = )v3\([^)]*\)",r"\g<1>"+v(.62,2.30,.787))
sub('\t\t\t"Body",\n\t\t\t"Trim",','\t\t\t"Body",\n\t\t\t"RearDoors",\n\t\t\t"Trim",')
vec("Hip","v3(-1.508, 2.15, 0.42)"); one("HeadY","4.37"); one("RoofY","5.5"); one("BackZ","1.48"); sub(r"Radius = 0.655","Radius = 0.688"); vec("Shifter",v(0,-.095,.690)); vec("Nitro","v3(-1.116, 3.558, -1.05)"); vec("Lap","v3(-1.508, 2.62, -0.15)")
vec("Throttle","v3(-0.98, 1.73, -2.26)"); vec("Brake","v3(-1.48, 1.8, -2.31)"); vec("Rest","v3(-2.42, 1.66, -2.46)")
sub(r"(Main = true,\s*At = )v3\([^)]*\)",r"\g<1>"+v(0,-.2785,1.2125)); sub(r"Vector2.new\(0.88, 0.19\)","Vector2.new(0.86, 0.18)")
for s,g in (("L",-1),("R",1)): sub(r'(Part = "MirrorGlass_%s",\s*At = )v3\([^)]*\)(,\s*Normal = )v3\([^)]*\)(,\s*Size = )Vector2.new\([^)]*\)'%s,r"\g<1>v3(%s, 4.078, -1.682)\g<2>v3(%s, 0, 0.941)\g<3>Vector2.new(0.84, 0.46)"%(3.715*g,-.339*g))
sub(r"Tips = \{[^}]*\}","Tips = { "+v(.548,2.390,.308)+", "+v(-.548,2.390,.308)+" }"); sub(r"Radius = 0.14","Radius = 0.18")
vec("Eye","v3(-1.508, 4.66, 0.56)"); vec("Dash","v3(0, 4.5, -0.9)")
for a,b in (("v3(-1.38, 4.9, 0.7)","v3(-1.5, 5, 0.3)"),("v3(0.28, 3.95, -0.5)","v3(0.28, 3.95, -0.8)"),("v3(1.6, 3.8, -0.5)","v3(1.6, 3.8, -0.8)")): assert a in S,a; S=S.replace(a,b)
open("rig_scripts/MercC3.luau","w",encoding="utf-8",newline="\n").write(S)
R=open(C+"checkpoints/import_ready/replace_k63_rig.luau",encoding="utf-8").read()
def r(a,b):
    global R; assert a in R,a; R=R.replace(a,b)
r("MercK63Coupe-v2rig-20261226","MercC3-v1rig-20261226"); r("MercK63Coupe","MercC3"); r("Mersedez C63","Mersedez C3")
R=re.sub(r"meshes == \d+, \"expected \d+",'meshes == %d, "expected %d'%(len(BX),len(BX)),R)
pl=lambda X,Y,Z:v(X,Y,Z).replace("v3","Vector3.new")
R,k=re.subn(r"for name, d in \{ ClusterDisplay = .*? do\n","for name, d in { ClusterDisplay = { %s, Vector3.new(0, 0.158, 0.987), Vector3.new(1.04, 0.345, 0.01) }, CentreScreen = { %s, Vector3.new(0, 0.6, 0.8), Vector3.new(0.82, 0.21, 0.01) } } do\n"%(pl(.377,-.6020-(.9243-.915)*.16+.0060,.9243+.001),pl(0,-.4712+.0008,.9165+.0006)),R,count=1,flags=re.S); assert k
R,k=re.subn(r'extra\("Roof".*','extra("Roof", Vector3.one * 0.05, CFrame.new(0, 4.9, 0.4), 1)',R); assert k
open("replace_c3_rig.luau","w",encoding="utf-8",newline="\n").write(R)
print("GEN ok",len(BX))
