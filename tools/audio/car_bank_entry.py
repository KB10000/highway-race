"""Print an EngineBanks.CarBanks entry for a v4 (layered) car from its sheet regions.

Inputs: audio-raw/exhaust/<Car>_regions.txt (tools/audio/sheet.luau output) and
audio-raw/elevenlabs/v3/<Car>/out/layers/layers.json (mix_v3.py). Same format as the entries
Abdur's AI generated on 2026-11-17.
Run: python tools/audio/car_bank_entry.py <Car> [<sheet asset id>]
"""

import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ONE_SHOTS = ["Rasp", "Burble", "Drone", "Start", "Shutdown", "Blip", "Limiter", "Pops", "Backfire", "Launch"]


def num(x):
    return f"{x:g}"


def main():
    car = sys.argv[1]
    sheet = f"rbxassetid://{sys.argv[2]}" if len(sys.argv) > 2 else ""
    regions = {}
    for line in open(os.path.join(ROOT, "audio-raw", "exhaust", f"{car}_regions.txt"), encoding="utf-8"):
        p = line.split()
        if len(p) == 3 and not line.startswith("#"):
            regions[p[0]] = (p[1], p[2])
    cfg = json.load(open(os.path.join(ROOT, "audio-raw", "elevenlabs", "v3", car, "out", "layers", "layers.json"), encoding="utf-8"))
    reg = lambda k: f"{{ {regions[k][0]}, {regions[k][1]} }}"
    out = [f"\t{car} = {{", f"\t\tIdleRpm = {cfg['idle']},", f"\t\tRedlineRpm = {cfg['red']},", f'\t\tSheet = "{sheet}",',
           f"\t\tIdle = {reg('Idle')},", "\t\tOn = {},", "\t\tOff = {},",
           "\t\t-- v4 layered engine: every layer loops at once; Speed = pitch at idle / redline,",
           "\t\t-- Gain = volume curve over rpm (0 = idle, 1 = redline), Mode = on / off / all / cruise.",
           "\t\tLayers = {"]
    for name in sorted(cfg["layers"]):
        if name not in regions:
            continue
        ly = cfg["layers"][name]
        gain = ", ".join(f"{{ {num(u)}, {num(g)} }}" for u, g in ly["gain"])
        out += ["\t\t\t{", f'\t\t\t\tName = "{name}",', f'\t\t\t\tMode = "{ly["mode"]}",',
                f"\t\t\t\tSpeed = {{ {num(ly['speed'][0])}, {num(ly['speed'][1])} }},",
                f"\t\t\t\tGain = {{ {gain} }},", f"\t\t\t\tRegion = {reg(name)},", "\t\t\t},"]
    out.append("\t\t},")
    for k in ONE_SHOTS:
        if k in regions:
            out.append(f"\t\t{k} = {reg(k)},")
    out.append("\t},")
    print("\n".join(out))


main()
