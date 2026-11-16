"""Builds the engine-audio review page (one section per engine family, every clip labelled).
Usage: python tools/audio/review_page.py <out.html> [urls.json]
urls.json maps family -> uploaded asset url; without it the players point at nothing yet."""
import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "audio-raw", "elevenlabs", "v2", "out")

FAMILIES = [
    ("I4T", "Turbo inline-4", ["Akura TLS A-Spec", "Hyundra Elantis N", "Hondo Civix Type-RS", "Mersedez C3"]),
    ("I5T", "Turbo inline-5", ["Avdi RS3"]),
    ("I6T", "Turbo inline-6", ["BMV M44 Gran", "BMV M3 Comp", "Toyoda Suprema Mk4"]),
    ("V6", "Naturally aspirated V6", ["Toyoda Kamri TRS"]),
    ("V6TT", "Twin-turbo V6", ["Nisson Zed", "Nisson GT-X"]),
    ("V6SC", "Supercharged V6", ["Avdi S5"]),
    ("V8", "Naturally aspirated V8", ["Fjord Stallion 5.0", "Mersedez C63 AMV", "Bastion Armoured SUV"]),
    ("V8TT", "Twin-turbo V8", ["Corvett Z06", "McLaron P-1"]),
    ("F6", "Flat-6", ["Porshe 991 S"]),
    ("V10", "Naturally aspirated V10", ["Avdi R8 V10", "Lamborgo Hurricane STO"]),
    ("V12", "Naturally aspirated V12", ["Ferrara 812 Superveloce"]),
    ("W16", "Quad-turbo W16", ["Bugatto Chyron"]),
    ("SH", "Shared sounds (every car)", ["Turbo, supercharger, gearbox, intake and mechanical layers used on top of each engine"]),
]

LABELS = {
    "idle": ("Idle", "Character"),
    "offLow": ("Off throttle, low rpm", "Off throttle"),
    "offMid": ("Off throttle, mid rpm", "Off throttle"),
    "offHigh": ("Off throttle, high rpm", "Off throttle"),
    "rasp": ("Rasp (high-rpm edge)", "Character"),
    "burble": ("Burble (lift-off crackle)", "Character"),
    "drone": ("Cruise drone", "Character"),
    "start": ("Start-up", "Events"),
    "shutdown": ("Shut-down", "Events"),
    "blip": ("Throttle blip", "Events"),
    "limiter": ("Rev limiter", "Events"),
    "pops": ("Pops", "Events"),
    "backfire": ("Backfire bang", "Events"),
    "launch": ("Launch", "Events"),
    "onRedline": ("On throttle, redline", "On throttle"),
    "boostHiss": ("Boost hiss", "Turbo & supercharger"),
    "bov": ("Blow-off valve", "Turbo & supercharger"),
    "flutter": ("Turbo flutter", "Turbo & supercharger"),
    "spool": ("Turbo spool (single)", "Turbo & supercharger"),
    "spoolTwin": ("Turbo spool (twin)", "Turbo & supercharger"),
    "wastegate": ("Wastegate", "Turbo & supercharger"),
    "scWhine": ("Supercharger whine", "Turbo & supercharger"),
    "shiftAuto": ("Shift, automatic", "Gearbox"),
    "shiftDct": ("Shift, dual-clutch", "Gearbox"),
    "shiftManual": ("Shift, manual", "Gearbox"),
    "shiftSeq": ("Shift, sequential", "Gearbox"),
    "gearEngage": ("Gear engage", "Gearbox"),
    "gearWhine": ("Gear whine", "Gearbox"),
    "reverseWhine": ("Reverse whine", "Gearbox"),
    "grind": ("Gear grind", "Gearbox"),
    "downClunk": ("Downshift clunk", "Gearbox"),
    "clutch": ("Clutch", "Gearbox"),
    "intakeHowl": ("Intake howl", "Intake & mechanical"),
    "intakeRoar": ("Intake roar", "Intake & mechanical"),
    "throttleSnap": ("Throttle snap", "Intake & mechanical"),
    "cutPop": ("Ignition-cut pop", "Intake & mechanical"),
    "valveTick": ("Valve tick", "Intake & mechanical"),
    "rattle": ("Rattle", "Intake & mechanical"),
    "diffHum": ("Diff hum", "Intake & mechanical"),
    "coolingFan": ("Cooling fan", "Intake & mechanical"),
    "tickDown": ("Cool-down tick", "Intake & mechanical"),
}
GROUP_ORDER = ["On throttle", "Off throttle", "Character", "Events", "Turbo & supercharger", "Gearbox", "Intake & mechanical"]
LOOPS = {"idle", "offLow", "offMid", "offHigh", "rasp", "burble", "drone", "onRedline", "boostHiss", "spool", "spoolTwin",
         "scWhine", "gearWhine", "reverseWhine", "intakeHowl", "intakeRoar", "valveTick", "rattle", "diffHum", "coolingFan"}

urls = json.load(open(sys.argv[2])) if len(sys.argv) > 2 else {}
data = []
for fam, title, cars in FAMILIES:
    clips = []
    for line in open(os.path.join(OUT, f"{fam}_sheet.txt"), encoding="utf-8"):
        parts = line.split()
        if len(parts) != 3:
            continue
        key, a, b = parts[0], float(parts[1]), float(parts[2])
        if key.startswith("on") and key != "onRedline":
            label, group = f"On throttle, {int(key[2:]):,} rpm", "On throttle"
        else:
            label, group = LABELS.get(key, (key, "Other"))
        clips.append({"key": key, "label": label, "group": group, "start": a, "end": b, "loop": key in LOOPS or key.startswith("on")})
    data.append({"id": fam, "title": title, "cars": cars, "url": urls.get(fam, ""), "clips": clips})

tpl = open(os.path.join(os.path.dirname(__file__), "review_page.template.html"), encoding="utf-8").read()
html = tpl.replace("/*DATA*/null", json.dumps(data)).replace("/*GROUPS*/null", json.dumps(GROUP_ORDER))
open(sys.argv[1], "w", encoding="utf-8", newline="\n").write(html)
print("wrote", sys.argv[1], sum(len(f["clips"]) for f in data), "clips")
