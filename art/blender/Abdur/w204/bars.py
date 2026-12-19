# Grille: three chrome bars, each a clean rounded blade fitted to the measured height and depth.
def gbar(us,z0,z1,r,part="Chrome",back=.030,nose=.006):
    rings=[]
    for u in us:
        a,b,rr=z0(u),z1(u),r(u); h=b-a
        pr=[(a,-back),(a,-nose),(a+.22*h,-.001),(a+.5*h,0.),(a+.78*h,-.001),(b,-nose),(b,-back)]
        rings.append([tuple(S_.pos(np.array(u),np.array(z),np.array(rr+d))) for z,d in pr])
    add_bm(part,loft(rings,False,True),True,40)
pts=lambda xs,ys,k:(lambda c:(lambda u:float(np.polyval(c,u))))(np.polyfit(xs,ys,k))
U=[0,.04,.08,.12,.16,.2,.24,.28,.32,.36,.40,.44]
rlow=pts(U,[.813,.807,.801,.797,.794,.792,.791,.792,.794,.796,.800,.804],3)
gbar(np.linspace(0,.425,13),lambda u:.530+.078*u,lambda u:.563+.068*u,rlow)
rmid=pts(U[2:],[.793,.787,.784,.782,.782,.783,.785,.789,.793,.799],3)
gbar(np.linspace(.070,.470,12),lambda u:.6255,lambda u:.6655-.008*(u/.47)**3,rmid)
rtop=pts([0.,.04,.08,.12,.16,.2,.24,.28,.32,.36,.40,.44,.48,.52],[.767,.765,.758,.756,.754,.754,.755,.757,.760,.764,.769,.775,.784,.792],4)
gbar(np.linspace(0,.515,15),lambda u:.6935,lambda u:.755-.045*u,rtop,nose=.010)
ug=list(np.linspace(0,.535,15)); fsheet("GrilleMesh",ug,[rmid(max(u,.05))-.080 for u in ug],.505,.752,0)
for k in range(7):     # thin vertical mesh ribs between the bars
    pass
