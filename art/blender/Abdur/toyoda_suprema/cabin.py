# cabin.py (Suprema): two-seat cabin at measured places. Driver on +x, nose -y. Seats, wheel and pedals use the shared own shapes; dash, console, cards are this car's
exec(open(D+"/cabkit.py").read())
OFFC=Vector((0,0,0)); _abc=add_bm
def add_bm(part,bm,mirror=False,angle=32):
    if OFFC.length: bmesh.ops.translate(bm,vec=OFFC,verts=bm.verts[:])
    _abc(part,bm,mirror,angle)
XS=.362; UPV=lambda c:Vector((0,0,1)); BKV=lambda c:Vector((0,1,.1)); DN=lambda c:Vector((0,0,-1))
_pl=max(PD["pillar"]["loops"],key=len); _gd=np.array(max(PD["glass_D"]["loops"],key=len),float)
def beltz(y): return float(np.interp(y,[-.50,-.40,-.30,-.20,0,.40,.80],[.872,.866,.858,.856,.859,.872,.893]))
def inner(y,z=None): y=min(max(y,-.60),1.0); return (outx(y,beltz(y)-.05 if z is None else z) or .80)
exec(open(D+"/cab_wheel.py").read())
OFFC=Vector((0,.372,-.086)); exec(open(D+"/cab_seat.py").read())
tag("floor"); OFFC=Vector((0,.300,-.012)); exec(open(D+"/cab_pedal.py").read()); OFFC=Vector((0,0,0)); tag("floor")
exec(open(D+"/cab_dash.py").read()); exec(open(D+"/cab_console.py").read()); exec(open(D+"/cab_card.py").read()); exec(open(D+"/cab_shell.py").read())
OFFC=Vector((0,0,0)); tag()
