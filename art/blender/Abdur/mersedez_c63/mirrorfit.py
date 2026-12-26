import re
for f in ("rig_scripts/MercK63Coupe.luau","checkpoints/import_ready/MercK63Coupe.luau"):
    s=open(f,newline="").read()
    for n,sg in(("L",-1),("R",1)):
        i=s.index('Part = "MirrorGlass_'+n); j=s.index("Look",i); b=s[i:j]
        b=re.sub(r"At = v3\([^)]*\)","At = v3(%s, 4.126, -1.43)"%(3.542*sg),b); b=re.sub(r"Normal = v3\([^)]*\)","Normal = v3(%s, 0, 0.932)"%(-.362*sg),b); b=re.sub(r"Size = Vector2.new\([^)]*\)","Size = Vector2.new(0.78, 0.39)",b); s=s[:i]+b+s[j:]
    open(f,"w",newline="").write(s)
