import json,sys,glob
for f in ("ee50bbef-4dd9-4633-8010-291adc873ef8","2091bb3a-b607-4909-8098-8a03b222ab0c"):
    out=[]
    for l in open("~/.claude/projects/C--Projects-HIGHWAY-ROBLOX-game/"+f+".jsonl",encoding="utf-8"):
        try: d=json.loads(l)
        except: continue
        c=d.get("message",{}).get("content") if isinstance(d.get("message"),dict) else None
        if not isinstance(c,list): continue
        for b in c:
            if b.get("type")=="tool_use" and "Roblox_Studio" in b["name"]:
                i=b["input"]; out.append((d.get("timestamp","")[5:16],b["name"][22:],i.get("datamodel_type",""),i.get("code") or json.dumps({k:v for k,v in i.items() if k!="studio_id"})))
    open("cache/tests_%s.txt"%f[:4],"w",encoding="utf-8").write("\n=====\n".join(" | ".join(x) for x in out)); print(f[:4],len(out),out[0][0] if out else "",out[-1][0] if out else "",sum("MercC3" in x[3] for x in out))
