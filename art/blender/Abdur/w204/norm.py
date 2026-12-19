# reference -> published W204 size: L 4.596 (AMG bumpers), W 1.770, H 1.447, WB 2.760, tyre r .317
YF,YR=-1.415,1.420; SY=2.76/(YR-YF); YM=(YF+YR)/2
SX=.885/.9035; ZH=.296; 
_roof=max((bpy.data.objects["w204_roof_sedan"].matrix_world@v.co).z for v in bpy.data.objects["w204_roof_sedan"].data.vertices if not any(False for _ in ()) and abs(v.co.x)>.05)
SZ=.9765  # same scale as width and length: the body keeps its true proportions
NOSE,TAIL=-2.249,2.546   # reference bumper ends
def _over(d,dmax,target): # d: distance past the axle in real scale
    k=(dmax-target)/dmax**1.5
    return d-k*d**1.5
FO,RO=.800,1.036
def NORM(p):
    y=(p.y-YM)*SY; a=1.38
    if y<-a: y=-a-_over(-a-y,-a-(NOSE-YM)*SY,FO)
    elif y>a: y=a+_over(y-a,(TAIL-YM)*SY-a,RO)
    return Vector((p.x*SX-.0015,y,(p.z-_roof)*SZ+1.447))
