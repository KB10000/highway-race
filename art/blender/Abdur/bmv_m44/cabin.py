# cabin.py (BMV M44): four-door cabin at measured places, own shapes. Driver on +x, nose -y.
exec(open(D+"/cabkit.py").read())
XS=.3835; UPV=lambda c:Vector((0,0,1)); BKV=lambda c:Vector((0,1,.1)); DN=lambda c:Vector((0,0,-1)); FLZ=.2790
exec(open(D+"/cab_util.py").read())
def beltz(y): return float(np.interp(y,[-.70,-.4,-.1,.2,.45,.8,1.1,1.27],[.925,.944,.955,.966,.980,.996,1.007,1.013]))
def treeof(n): d=PD[n]; return BVHTree.FromPolygons([tuple(p) for p in d["v"]],d["f"][:2*d["nsurf"]])
WST,RGT=treeof("windshield"),treeof("rearglass")
def under_(T,x,y,z,g=.016): h=T.ray_cast(Vector((x,y,2)),Vector((0,0,-1)))[0]; return min(z,h.z-g) if h else z
def wh_(x,y,z,lim=.552,rad=.432): return math.copysign(min(abs(x),lim),x) if (abs(y)-1.428)**2+(z-.3356)**2<rad*rad else x      # keeps clear of the wheel wells
for f_c in ("cab_wheel","cab_pedal","cab_seat","cab_bench","cab_dash","cab_console","cab_card","cab_shell"): exec(open(f"{D}/{f_c}.py").read())
tag()
