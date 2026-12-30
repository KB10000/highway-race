# cab_pedal.py (Porshe 992): hanging brake, long floor-hinged throttle, foot rest
def ped(x,y,z,w,h,t,arm):
    M=Matrix.Rotation(t,4,"X"); c=Vector((x,y,z)); f=lambda a,b,d:tuple(c+(M@Vector((a,d,b)))); Q=rcorner([(-w/2,-h/2),(w/2,-h/2),(w/2*.94,h/2),(-w/2*.94,h/2)],.008,3)
    add_bm("InteriorTrim",loft([[f(a,b,-.006) for a,b in Q],[f(a,b,.003) for a,b in Q],[f(a*.94,b*.96,.005) for a,b in Q]]),False,35); n=max(3,int(h/.018))
    for i in range(n): b=-h*.42+h*.84*i/(n-1); q=rcorner([(-w*.36,b-.0035),(w*.36,b-.0035),(w*.36,b+.0035),(-w*.36,b+.0035)],.003,2); add_bm("Trim",loft([[f(a,e,.004) for a,e in q],[f(a,e,.0072) for a,e in q]]),False,35)
    if arm: tube_("Trim",[f(0,h*.2,-.006),f(0,h*.45,-.022),f(0,h/2+.050,-.050),f(0,h/2+.110,-.060)],.0070,8)
    else: tube_("Trim",[f(-.018,-h/2+.004,-.010),f(.018,-h/2+.004,-.010)],.0060,8)
tag('pedalB'); ped(.300,-.700,.400,.080,.055,.34,True); tag('pedalT'); ped(.160,-.750,.330,.052,.165,.40,False); tag('floor'); ped(.500,-.800,.320,.075,.200,.52,False)
