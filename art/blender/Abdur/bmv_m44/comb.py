def comb(part,poly,Y,s,w,dep,mirror,x0=0.,z0=0.,dead=()):      # full honeycomb: every cell is a hole with a face, a rounded edge and walls; cells at the rim are cut to the opening
    H=s*3**.5; lo,hi=poly.min(0),poly.max(0); bm=BM(); VV={}; nc=0
    def vt(x,z,d):
        k=(round(x,5),round(z,5),round(d,5))
        if k not in VV: VV[k]=bm.verts.new((x,Y(x,z)+d,z))
        return VV[k]
    for i in range(-40,41):
        for j in range(-30,31):
            cx=x0+1.5*s*i; cz=z0+H*(j+(i%2)/2)
            if not(lo[0]-s<cx<hi[0]+s and lo[2]-s<cz<hi[2]+s): continue
            if mirror and cx<-1e-6 and lo[0]>=-1e-6: continue
            C=[(cx+s*math.cos(pi/3*q),cz+s*math.sin(pi/3*q)) for q in range(6)]
            if not any(inside(c,poly) for c in C): continue
            O=[clampin(c,poly) for c in C]; A_=sum(O[q][0]*O[(q+1)%6][1]-O[(q+1)%6][0]*O[q][1] for q in range(6))/2
            if A_<.18*2.598*s*s: # crumbs: plain face
                f=[vt(*p,0) for p in O]; f=[v for q,v in enumerate(f) if v is not f[q-1]]
                if len(set(f))>2: 
                    try: bm.faces.new(list(dict.fromkeys(f))[::1])
                    except ValueError: pass
                continue
            g=(sum(p[0] for p in O)/6,sum(p[1] for p in O)/6); ri=lambda p,k:(p[0]+(g[0]-p[0])*k,p[1]+(g[1]-p[1])*k); k1=w/s; rows=[[vt(*p,0) for p in O],[vt(*ri(p,k1),0) for p in O],[vt(*ri(p,k1*1.45),.0028) for p in O],[vt(*ri(p,k1*1.7),dep) for p in O]]; nc+=1
            for a,b in zip(rows,rows[1:]):
                for q in range(6):
                    r=(q+1)%6; f=list(dict.fromkeys([a[q],a[r],b[r],b[q]]))
                    if len(f)>2 and (Vector(f[0].co)-Vector(f[1].co)).length>1e-6:
                        try: bm.faces.new(f)
                        except ValueError: pass
    bmesh.ops.dissolve_degenerate(bm,dist=2e-5,edges=bm.edges[:]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.normal_update()
    for f in bm.faces:
        if f.normal.y>.05: f.normal_flip()
    # walls look into their own cell
    add_bm(part,bm,mirror,34); say("comb cells",nc)
