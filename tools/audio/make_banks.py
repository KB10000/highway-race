"""Write EngineBanks.Banks (src/Nafis/Shared/EngineBanks.luau) from the uploaded bank takes.

Inputs (audio-raw/elevenlabs/v2/):
  ledger.txt    - "# <FAM> rpm: idle<N> onA onB ... onRedline=<N>" comment lines give the rpm points
  uploaded.txt  - "<FAM> <assetId>" per uploaded sheet (tools/audio/build_sheet.py)
  out/<FAM>_sheet.txt / out/<FAM>_report.txt - layer regions and loop measurements
Loops listed in SKIP failed the checks in out/<FAM>_report.txt (unsteady, or out of rpm order) and
are left out; CarSounds pitch-shifts the neighbouring loops across the gap.

Run: python tools/audio/make_banks.py
"""

import os
import re

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
V2 = os.path.join(ROOT, "audio-raw", "elevenlabs", "v2")
OUT = os.path.join(ROOT, "src", "Nafis", "Shared", "EngineBanks.luau")

# Off-load loop rpm per family (the prompts' coasting rpm).
OFF_RPM = {
    "default": {"offLow": 2000, "offMid": 3500, "offHigh": 5500},
    "V8TT": {"offLow": 2500, "offMid": 4500, "offHigh": 6500},
    "F6": {"offLow": 2500, "offMid": 5000, "offHigh": 7500},
    "V10": {"offLow": 2500, "offMid": 5000, "offHigh": 7500},
    "V12": {"offLow": 2500, "offMid": 5000, "offHigh": 7500},
}
ONE_SHOTS = {
    "rasp": "Rasp",
    "burble": "Burble",
    "drone": "Drone",
    "start": "Start",
    "shutdown": "Shutdown",
    "blip": "Blip",
    "limiter": "Limiter",
    "pops": "Pops",
    "backfire": "Backfire",
    "launch": "Launch",
}
SKIP = {
    ("I4T", "on3500"),  # unsteady twice (steady 0.86, seam 0.81)
    ("I4T", "onRedline"),  # darker than on6000
    ("I5T", "on5000"),  # far darker than on3500 (out of order)
    ("I5T", "onRedline"),  # unsteady (0.84)
}
ORDER = ["I4T", "I5T", "I6T", "V6", "V6TT", "V6SC", "V8", "V8TT", "F6", "V10", "V12", "W16"]


def rpm_points():
    points = {}
    for line in open(os.path.join(V2, "ledger.txt"), encoding="utf-8"):
        found = re.match(r"#\s*(\w+) rpm: (.*)", line)
        if found:
            fam, spec = found.group(1), found.group(2)
            entry = {}
            for tok in spec.split():
                m = re.match(r"idle(\d+)", tok)
                if m:
                    entry["idle"] = int(m.group(1))
                    continue
                m = re.match(r"onRedline=(\d+)", tok)
                if m:
                    entry["onRedline"] = int(m.group(1))
                    continue
                m = re.match(r"on(\d+)$", tok)
                if m:
                    entry[tok] = int(m.group(1))
            points[fam] = entry
    return points


def report(fam):
    """{layer: (brightness, steadiness)} from out/<FAM>_report.txt (tools/audio/build_bank.py)."""
    stats = {}
    path = os.path.join(V2, "out", f"{fam}_report.txt")
    if not os.path.exists(path):
        return stats
    for line in open(path, encoding="utf-8"):
        m = re.match(rf"{fam}_(\S+).*bright=\s*(\d+)(?:.*steady=([\d.]+))?", line)
        if m:
            stats[m.group(1)] = (float(m.group(2)), float(m.group(3) or 0))
    return stats


def pick_on(fam, on, stats):
    """Drop unsteady loops, then keep the longest run whose brightness climbs with rpm
    (10% tolerance; ties go to the run that starts lowest). Brightness tracks rpm in a real
    engine, so a loop that breaks the order would make the revs sound like they drop."""
    on = [(rpm, layer) for rpm, layer in on if stats.get(layer, (0, 0))[1] <= 0.6]
    if not stats:
        return on
    best = [[i] for i in range(len(on))]
    for j in range(len(on)):
        for i in range(j):
            bi, bj = stats[on[i][1]][0], stats[on[j][1]][0]
            if bj >= 0.9 * bi and len(best[i]) + 1 > len(best[j]):
                best[j] = best[i] + [j]
    chain = max(best, key=lambda c: (len(c), -c[0])) if best else []
    return [on[i] for i in chain]


def regions(fam):
    """{layer: (start, stop)} seconds inside the family's sheet (tools/audio/build_sheet.py)."""
    out = {}
    path = os.path.join(V2, "out", f"{fam}_sheet.txt")
    for line in open(path, encoding="utf-8"):
        layer, a, b = line.split()
        out[layer] = (float(a), float(b))
    return out


def region(r):
    return f"{{ {r[0]:.3f}, {r[1]:.3f} }}"


def main():
    points = rpm_points()
    sheets = {}
    for line in open(os.path.join(V2, "uploaded.txt"), encoding="utf-8"):
        parts = line.split()
        if len(parts) == 2:
            sheets[parts[0]] = parts[1]
    lines = []
    for fam in ORDER:
        if fam not in sheets or fam not in points:
            continue
        p, reg = points[fam], regions(fam)
        on = sorted(
            (rpm, layer)
            for layer, rpm in p.items()
            if layer.startswith("on") and layer in reg and (fam, layer) not in SKIP
        )
        on = pick_on(fam, on, report(fam))
        print(fam, "on-load loops:", " ".join(layer for _, layer in on))
        off_rpm = OFF_RPM.get(fam, OFF_RPM["default"])
        off = sorted((rpm, layer) for layer, rpm in off_rpm.items() if layer in reg)
        lines.append(f"	{fam} = {{")
        lines.append(f"		IdleRpm = {p['idle']},")
        lines.append(f"		RedlineRpm = {p['onRedline']},")
        lines.append(f'		Sheet = "rbxassetid://{sheets[fam]}",')
        lines.append(f"		Idle = {region(reg['idle'])},")
        lines.append("		On = {")
        for rpm, layer in on:
            lines.append(f"			{{ Rpm = {rpm}, Region = {region(reg[layer])} }},")
        lines.append("		},")
        lines.append("		Off = {")
        for rpm, layer in off:
            lines.append(f"			{{ Rpm = {rpm}, Region = {region(reg[layer])} }},")
        lines.append("		},")
        for layer, key in ONE_SHOTS.items():
            if layer in reg:
                lines.append(f"		{key} = {region(reg[layer])},")
        lines.append("\t},")
    src = open(OUT, encoding="utf-8").read()
    body = "EngineBanks.Banks = {\n" + "\n".join(lines) + "\n} :: { [string]: Bank }"
    src = re.sub(r"EngineBanks\.Banks = \{.*?\} :: \{ \[string\]: Bank \}", lambda _: body, src, flags=re.S)
    if "SH" in sheets:  # shared bank: every region by name (spool -> Spool, ...)
        shared = [f'\tSheet = "rbxassetid://{sheets["SH"]}",']
        shared += [f"\t{name[0].upper() + name[1:]} = {region(r)}," for name, r in sorted(regions("SH").items())]
        block = "EngineBanks.Shared = {\n" + "\n".join(shared) + "\n} :: { [string]: any }"
        src = re.sub(r"EngineBanks\.Shared = \{.*?\} :: \{ \[string\]: any \}", lambda _: block, src, flags=re.S)
    open(OUT, "w", encoding="utf-8", newline="\n").write(src)
    print(f"wrote {sum(1 for l in lines if l.endswith('= {') and l.count(chr(9)) == 1)} banks")


main()
