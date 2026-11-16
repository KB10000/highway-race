"""Bundle every Rojo-mapped script into one .rbxmx in Studio's content folder, so Studio can
load it with game:GetObjects("rbxasset://claude_sync.rbxmx") and update stale scripts.
Used when Rojo can't overwrite scripts (Team Create with Collaborative Editing on).

    python tools/sync/make_bundle.py <studio content folder>
"""
import json
import os
import sys
from xml.sax.saxutils import escape

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
project = json.load(open(os.path.join(ROOT, "default.project.json"), encoding="utf-8"))


def walk(node, path):
    for key, child in node.items():
        if key.startswith("$") or not isinstance(child, dict):
            continue
        if "$path" in child:
            yield ".".join(path + [key]), child["$path"]
        yield from walk(child, path + [key])


entries = []
for studio_path, fs_path in walk(project["tree"], []):
    base = os.path.join(ROOT, fs_path)
    for dirpath, _, files in os.walk(base):
        for f in files:
            if not f.endswith(".luau"):
                continue
            name = f[: -len(".luau")]
            kind = "ModuleScript"
            for suffix, k in ((".server", "Script"), (".client", "LocalScript")):
                if name.endswith(suffix):
                    name, kind = name[: -len(suffix)], k
            rel = os.path.relpath(dirpath, base).replace("\\", "/")
            parts = [] if rel == "." else rel.split("/")
            if name == "init":
                if not parts:
                    continue
                name = parts.pop()
            full = ".".join([studio_path] + parts + [name])
            src = open(os.path.join(dirpath, f), encoding="utf-8").read().replace("\r\n", "\n")
            entries.append((full, kind, src))

items = []
for i, (full, kind, src) in enumerate(entries):
    items.append(
        f'<Item class="StringValue" referent="R{i}"><Properties>'
        f"<string name=\"Name\">{escape(full)}</string>"
        f'<string name="Value">{escape(kind)}</string></Properties>'
        f'<Item class="ModuleScript" referent="S{i}"><Properties><string name="Name">Src</string>'
        f'<ProtectedString name="Source"><![CDATA[{src.replace("]]>", "]]]]><![CDATA[>")}]]></ProtectedString>'
        f"</Properties></Item></Item>"
    )
xml = '<roblox version="4"><Item class="Folder" referent="ROOT"><Properties><string name="Name">ClaudeSync</string></Properties>' + "".join(items) + "</Item></roblox>"
out = os.path.join(sys.argv[1], "claude_sync.rbxmx")
open(out, "w", encoding="utf-8", newline="\n").write(xml)
print(len(entries), "scripts ->", out, os.path.getsize(out), "bytes")
