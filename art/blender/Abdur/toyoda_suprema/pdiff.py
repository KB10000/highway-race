import re
def L(f):
    d={}
    for l in open(f):
        m=re.match(r"P\s+([\d.]+)mm n\s+(\d+)/\s*(\d+)\s+(.+?)\s+x\s+(\S+)",l)
        if m: d[frozenset((m[4],m[5]))]=(float(m[1]),l.strip()[:150])
    return d
a,b=L("cache/p.log"),L("cache/p_s5.log")
for k,(v,l) in a.items():
    if any("wheels" in q for q in k): pass
    if k not in b or v>b[k][0]+1.2: print("NEW" if k not in b else f"S5 {b[k][0]}",l)
