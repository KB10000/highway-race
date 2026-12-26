# extras.py (Mersedez C3): high brake light, roof fin
# high brake light behind the top of the rear window
tag("d_top"); HB_=np.array(max(PD["rearglass"]["loops"],key=len),float); GT=BVHTree.FromPolygons([tuple(p) for p in PD["rearglass"]["v"]],PD["rearglass"]["f"][:PD["rearglass"]["nsurf"]]); R=[]
yt=HB_[HB_[:,0]<.14][:,1].min()+.022
for x in np.linspace(-.130,.130,9): z=lambda y:GT.ray_cast(Vector((abs(x)+.001,y,3)),Vector((0,0,-1)))[0].z; R.append([(x,yt,z(yt)-.016),(x,yt,z(yt)-.0045),(x,yt+.016,z(yt+.016)-.0045),(x,yt+.016,z(yt+.016)-.016)])
add_bm("Taillights",loft(R),False,30)
tag("p_roof"); R=[]
for t,w,h in ((0,.0030,.003),(.06,.0110,.010),(.25,.0200,.024),(.55,.0225,.043),(.80,.0190,.056),(.95,.0100,.060),(1,.0025,.055)):
    y=1.060+.150*t; z=(SKIN.ray_cast(Vector((0,y,2)),Vector((0,0,-1)))[0]).z; R.append([(-w,y,z-.0030),(-w*.92,y+.004*t,z+h*.35),(-w*.45,y+.012*t,z+h*.85),(0,y+.014*t,z+h),(w*.45,y+.012*t,z+h*.85),(w*.92,y+.004*t,z+h*.35),(w,y,z-.0030)])
add_bm("Trim",loft(R),False,60)
tag()
tag()
