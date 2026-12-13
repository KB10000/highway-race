"""Pure-Python checks and derived numeric coordinates. No Blender installation required."""
import json, math
from pathlib import Path
p=Path(__file__).resolve().parent
D=json.loads((p/'geometry.json').read_text())
def tire(t):
    w,a,r=t; return (w/1000, r*.0254+2*w*a/100000)
def y_at(c,u): return -(c['wheelbase']/2+c['frontOverhang'])+c['length']*u
def derive(c):
    L,W,H,B,O=(c[k] for k in ['length','width','height','wheelbase','frontOverhang'])
    assert 0<O<L-B and max(s[1] for s in c['stations'])<=W/2+1e-9
    assert all(a[0]<b[0] for a,b in zip(c['stations'],c['stations'][1:]))
    assert all(a[0]<b[0] for a,b in zip(c['roof'],c['roof'][1:]))
    assert max(max(s[2],s[3]) for s in c['stations'])<=H
    assert max(s[2] for s in c['roof'])<=H
    wheels={}
    for axle, sign in [('front',-1),('rear',1)]:
        w,d=tire(c[axle+'Tire']); tr=c[axle+'Track']
        assert tr+w<=W+0.015, (axle,tr+w,W)
        for side,xsign in [('L',1),('R',-1)]:
            wheels[axle+side]=[xsign*tr/2,sign*B/2,d/2]
    return {'rearOverhang':round(L-B-O,4),'boundsStuds':[round(x*4,4) for x in (L,W,H,B)],'wheelCentersBlender':wheels,'stationY':[round(y_at(c,s[0]),4) for s in c['stations']], 'frontTireDiameter':tire(c['frontTire'])[1], 'rearTireDiameter':tire(c['rearTire'])[1]}
if __name__=='__main__':
    result={k:derive(v) for k,v in D['cars'].items()}
    (p/'derived_geometry.json').write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps(result,indent=2))
