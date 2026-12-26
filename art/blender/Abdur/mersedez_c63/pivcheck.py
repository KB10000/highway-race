# pivcheck.py : every At in the settings script against the box of the part it belongs to (game studs: x,y,z = -bx? , bz, by)
import re
B={}
for l in open("finalrig.log"):
    m=re.match(r"BOX (\S+) .*?at\s+(\S+)\s+(\S+)\s+(\S+)\s+size\s+(\S+)\s+(\S+)\s+(\S+)",l)
    if m: x,y,z,a,b,c=map(float,m.groups()[1:]); B[m.group(1)]=((-x,z,y),(a,c,b))
S=open("rig_scripts/MercK63Coupe.luau",encoding="utf-8").read()
def g(n,s=S): return tuple(map(float,re.search(r"\t%s = \{\s*At = v3\(([^)]*)\)"%n,s).group(1).split(",")))
def d(p,b): c,s=B[b]; return tuple(round(max(abs(p[i]-c[i])-s[i]/2,0),2) for i in range(3))
M={"Hinge_Door_L":"Door_L","Hinge_Door_R":"Door_R","Hinge_Hatch":"Hatch","PedalBrake":"PedalBrakeDark","PedalThrottle":"PedalThrottleDark","SteeringWheel":"SteeringWheel","Shifter":"ShifterDark","Needle1":"InteriorTrim","Low":"LowBeam","High":"HighBeam","Reverse":"HatchReverse","Brake":"BrakeLights",**{"Wheel_"+k:"Tyre_"+k for k in("FL","FR","RL","RR")}}
for n,b in M.items(): print("%-14s %-24s outside %s by %s"%(n,g(n),b,d(g(n),b)))
for k in("MirrorGlass_L","MirrorGlass_R"): p=tuple(map(float,re.search(r'Part = "%s",\s*At = v3\(([^)]*)\)'%k,S).group(1).split(","))); print(k,p,d(p,k),B[k])
for k in("Throttle","Brake","Rest","Shifter","Nitro"):
    m=re.search(r"\t%s = v3\(([^)]*)\)"%k,S); print("hand/foot",k,m and m.group(1))
for k in("NitroButton","PedalBrake","PedalThrottle"): print(k,B[k])
