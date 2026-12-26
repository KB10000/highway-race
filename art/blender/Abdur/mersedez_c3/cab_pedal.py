def pedal(x,w,h,z,part="InteriorTrim"):
    c=Vector((x,-.840+(z-.44)*-.25,z)); M=Matrix.Rotation(.32,4,"X"); f=lambda a,b,d: tuple(c+(M@Vector((a,d,b))))
    Q=rcorner([(-w/2,-h/2),(w/2,-h/2),(w/2*.92,h/2),(-w/2*.92,h/2)],.007,3); add_bm(part,loft([[f(a,b,-.006) for a,b in Q],[f(a,b,.003) for a,b in Q],[f(a*.94,b*.96,.005) for a,b in Q]]),False,35)
    n=max(2,int(h/.020))
    for i in range(n): b=-h/2+h*(i+.5)/n; Q=rcorner([(-w*.34,b-.0035),(w*.34,b-.0035),(w*.34,b+.0035),(-w*.34,b+.0035)],.003,2); add_bm("Trim",loft([[f(a,q,.004) for a,q in Q],[f(a,q,.0072) for a,q in Q]]),False,35)
    tube_("Trim",[f(0,h*.2,-.006),f(0,h*.45,-.022),f(.0,h/2+.045,-.045),f(.0,h/2+.085,-.050)],.0070,8)
tag('pedalB'); pedal(.340,.092,.060,.430); tag('pedalT'); pedal(.215,.050,.120,.420); tag('floor')
c=Vector((.585,-.890,.375)); M=Matrix.Rotation(.56,4,"X"); f=lambda a,b,d: tuple(c+(M@Vector((a,d,b)))); Q=rcorner([(-.038,-.120),(.038,-.120),(.038,.105),(-.038,.105)],.012,3); add_bm("InteriorTrim",loft([[f(a,b,-.010) for a,b in Q],[f(a,b,.004) for a,b in Q],[f(a*.95,b*.98,.006) for a,b in Q]]),False,35)
for i in range(6): b=-.098+i*.036; Q=rcorner([(-.027,b-.005),(.027,b-.005),(.027,b+.005),(-.027,b+.005)],.004,2); add_bm("Trim",loft([[f(a,q,.005) for a,q in Q],[f(a,q,.0085) for a,q in Q]]),False,35)
