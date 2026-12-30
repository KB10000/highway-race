# cabin.py (Porshe 992): 2+2 cabin at measured places, own shapes. Driver on +x, nose -y.
exec(open(D+"/cabkit.py").read())
XS=.340; UPV=lambda c:Vector((0,0,1)); BKV=lambda c:Vector((0,1,.1)); DN=lambda c:Vector((0,0,-1)); FLZ=.2050
exec(open(D+"/cab_util.py").read())
def treeof(n): d=PD[n]; return BVHTree.FromPolygons([tuple(p) for p in d["v"]],d["f"][:2*d["nsurf"]])
WST,RGT=treeof("windshield"),treeof("hatch")
def under_(T,x,y,z,g=.016): h=T.ray_cast(Vector((x,y,2)),Vector((0,0,-1)))[0]; return min(z,h.z-g) if h else z
def wh_(x,y,z,lim=.532,rad=.462): return math.copysign(min(abs(x),lim),x) if (y-1.225)**2+(z-.363)**2<rad*rad else x      # keeps clear of the rear wheel wells
def strips(part,P,n,w,l=.0010,h=.0012): # thin raised line along points P on a face with normal n
    P=[np.array(p,float) for p in P]; n=np.array(n,float); n/=np.linalg.norm(n); Q=[]
    for i,p in enumerate(P):
        d=P[min(i+1,len(P)-1)]-P[max(i-1,0)]; d/=np.linalg.norm(d); s=np.cross(d,n); s/=np.linalg.norm(s); Q.append([tuple(p-s*w+n*l),tuple(p+n*(l+h)),tuple(p+s*w+n*l)])
    skin(part,Q,lambda c:Vector(n),70)
for f_c in ("cab_wheel","cab_pedal","cab_seat","cab_bench","cab_dash","cab_console","cab_card","cab_shell"): exec(open(f"{D}/{f_c}.py").read())
tag()
