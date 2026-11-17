"""Assign blank ElevenLabs flow nodes to a car's v3 clips and print the node updates.

Blank nodes are copies of the Stallion pilot nodes (eleven_text_to_sound_v2); their ids wait in
audio-raw/elevenlabs/v3/pool.txt. `take` pops one per clip, records <Car>/nodes.txt
("<node_id> <clip>") and prints the update list for creative_update_flow_nodes, which sets each
node's label, prompt, duration and loop flag. `need` prints how many nodes a car needs.

  python tools/audio/v3_nodes.py need <Car>
  python tools/audio/v3_nodes.py take <Car>
  python tools/audio/v3_nodes.py ids <Car> [part]   -> up to 20 node ids per part, for run calls
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import car_specs  # noqa: E402

V3 = os.path.join(ROOT, "audio-raw", "elevenlabs", "v3")
POOL = os.path.join(V3, "pool.txt")

cmd, car = sys.argv[1], sys.argv[2]
spec = next(c for c in car_specs.CARS if c["id"] == car)
cl = car_specs.car_clips(spec)[0]
nodes_path = os.path.join(V3, car, "nodes.txt")
if cmd == "need":
    pool = open(POOL, encoding="utf-8").read().split()
    print(len(cl), "clips;", len(pool), "blank nodes in pool")
elif cmd == "take":
    os.makedirs(os.path.join(V3, car), exist_ok=True)
    if os.path.exists(nodes_path):
        ids = [ln.split()[0] for ln in open(nodes_path, encoding="utf-8")]
    else:
        pool = open(POOL, encoding="utf-8").read().split()
        if len(pool) < len(cl):
            sys.exit(f"pool has {len(pool)}, need {len(cl)}")
        ids, rest = pool[: len(cl)], pool[len(cl) :]
        open(POOL, "w", encoding="utf-8").write(" ".join(rest) + "\n")
        with open(nodes_path, "w", encoding="utf-8") as f:
            for nid, c in zip(ids, cl):
                f.write(f"{nid} {c[1]}\n")
    ups = [{"node_id": nid, "label": f"v3_{car}_{key}", "prompt": f"{prompt}, no music, no voices",
            "model_parameters": {"duration_seconds": secs, "prompt_influence": 0.75, "loop": bool(loop)}}
           for nid, (cat, key, prompt, secs, loop) in zip(ids, cl)]
    print(json.dumps(ups, separators=(",", ":")))
elif cmd == "ids":
    part = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    ids = [ln.split()[0] for ln in open(nodes_path, encoding="utf-8")]
    print(json.dumps(ids[(part - 1) * 20 : part * 20]))
