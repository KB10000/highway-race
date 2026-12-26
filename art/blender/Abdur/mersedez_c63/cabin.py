# cabin.py (Mersedez C63): four-seat cabin at measured places, own shapes. Driver on +x, nose -y.
exec(open(D+"/cabkit.py").read()); exec(open(D+"/cab_util.py").read()) if 0 else None
XS=.345; UPV=lambda c:Vector((0,0,1)); BKV=lambda c:Vector((0,1,.1)); DN=lambda c:Vector((0,0,-1))
exec(open(D+"/cab_util.py").read())
def beltz(y): return float(np.interp(y,[-.66,-.46,-.33,0,.35,.55,.84,1.14,1.32],[.950,.962,.967,.985,.997,1.003,1.006,1.016,1.040]))
def moved(name,d):      # shared own shape, set down at this car's place
    n0={k:len(m.v) for k,m in ms.items()}; exec(open(f"{D}/{name}.py").read(),globals())
    for k,m in ms.items(): m.v[n0.get(k,0):]=[(p[0]+d[0],p[1]+d[1],p[2]+d[2]) for p in m.v[n0.get(k,0):]]
moved("cab_wheel",(0,0,0)); moved("cab_seat",(0,.190,.035)); moved("cab_bench",(0,.092,0)); tag("floor"); moved("cab_pedal",(0,.195,.040))
for f_ in ("cab_dash","cab_console","cab_card","cab_shell"): exec(open(f"{D}/{f_}.py").read())
tag()
