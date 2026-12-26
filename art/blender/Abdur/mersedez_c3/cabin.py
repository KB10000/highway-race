# cabin.py (Mersedez C3): five-seat saloon cabin at measured places, own shapes. Driver on +x, nose -y.
exec(open(D+"/cabkit.py").read())
XS=.377; UPV=lambda c:Vector((0,0,1)); BKV=lambda c:Vector((0,1,.1)); DN=lambda c:Vector((0,0,-1)); FLZ=.2850
exec(open(D+"/cab_util.py").read())
def beltz(y): return float(np.interp(y,[-.70,-.4,-.1,.2,.45,.8,1.1,1.44],[.892,.912,.936,.956,.974,.988,.999,1.008]))
def moved(name,d,c=(0,0,0),k=1.):      # shared own shape, set down at this car's place
    n0={q:len(m.v) for q,m in ms.items()}; exec(open(f"{D}/{name}.py").read(),globals())
    for q,m in ms.items(): m.v[n0.get(q,0):]=[tuple(c[i]+(p[i]-c[i])*k+d[i] for i in range(3)) for p in m.v[n0.get(q,0):]]
def treeof(n): d=PD[n]; return BVHTree.FromPolygons([tuple(p) for p in d["v"]],d["f"][:2*d["nsurf"]])
WST,RGT=treeof("windshield"),treeof("rearglass")
def under_(T,x,y,z,g=.016): h=T.ray_cast(Vector((x,y,2)),Vector((0,0,-1)))[0]; return min(z,h.z-g) if h else min(z,1.052)
moved("cab_wheel",(0,.004,.030),(XS,-.290,.893),1.05); exec(open(D+"/cab_seat.py").read()); exec(open(D+"/cab_bench.py").read()); tag("floor"); moved("cab_pedal",(.030,.185,.045))
for f_ in ("cab_dash","cab_console","cab_card","cab_shell"): exec(open(f"{D}/{f_}.py").read())
tag()
