"""Exhaust sound spec v3 (Nafis 2026-11-16): one master category list plus one spec file per car,
for building every car's sound from scratch so it matches its real counterpart.

    python tools/audio/car_specs.py

Writes docs/audio/exhaust-categories.md and docs/audio/cars/<Tier>-<Id>.md. The per-car files are
what Nafis reviews before any generation; each clip line carries the ElevenLabs prompt that will
be used, and each car carries its mix targets (mix-engineer method: measured, cut before boost,
level-matched, mono for 3D sources).
"""

import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "docs", "audio")

# ---------------------------------------------------------------------------------------------
# Cars. cyl = cylinders (firing pulses per two revolutions), idle / redline rpm, the engine as it
# should be described to the generator (no brand names), and the character notes Nafis reviews.
# ---------------------------------------------------------------------------------------------
CARS = [
    # tier, id, game name, real car, engine, cyl, aspiration, idle, redline, gearbox, exhaust, describe, character, tone
    dict(tier=1, id="TLS", name="Akura TLS A-Spec", real="Acura TLX A-Spec (2021+)",
         engine="2.0 L turbocharged inline-4 (K20C4), 272 hp", cyl=4, asp="single turbo", idle=700, red=6800,
         gearbox="10-speed automatic", exhaust="dual-tip sport exhaust, resonated",
         gen="2.0 litre turbocharged inline-four sport sedan, refined resonated sport exhaust",
         character="Refined and smooth at cruise, a clean firm growl under load, light turbo whoosh, very few pops.",
         tone="warm low-mids, little rasp, soft top end"),
    dict(tier=1, id="ElantisN", name="Hyundra Elantis N", real="Hyundai Elantra N",
         engine="2.0 L turbocharged inline-4 (Smartstream G2.0 T-GDi), 276 hp, N Grin Shift", cyl=4, asp="single turbo", idle=750, red=6750,
         gearbox="8-speed wet DCT (or 6MT)", exhaust="active variable exhaust valve, factory pops and bangs",
         gen="2.0 litre turbocharged inline-four hot sedan, active valved sport exhaust",
         character="Loud for a four, aggressive rasp, the most pops and bangs of the starter cars (factory overrun crackle), DCT farts on upshift.",
         tone="bright raspy mids 1.5-3 kHz, crackly top end"),
    dict(tier=1, id="CivixR", name="Hondo Civix Type-RS", real="Honda Civic Type R (FL5)",
         engine="2.0 L turbocharged inline-4 (K20C1), 315 hp", cyl=4, asp="single turbo", idle=750, red=7000,
         gearbox="6-speed manual", exhaust="centre triple exhaust (middle pipe is a resonator)",
         gen="2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust",
         character="Muted, mechanical, lots of turbo whoosh and intake noise; a clean rising wail near redline, rev-matched manual downshifts.",
         tone="tight low end, induction-heavy mids, turbo hiss on top"),
    dict(tier=1, id="MercC3", name="Mersedez C3", real="Mercedes-Benz C300 (W206)",
         engine="2.0 L turbocharged inline-4 (M254) with 48 V mild hybrid, 255 hp", cyl=4, asp="single turbo + mild hybrid", idle=650, red=6200,
         gearbox="9-speed automatic", exhaust="quiet luxury exhaust",
         gen="2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust",
         character="Quiet and refined, a soft hum; smooth automatic shifts, faint mild-hybrid electric whine on pull-away.",
         tone="soft, muffled, low rasp"),
    dict(tier=2, id="AvdiS5", name="Avdi S5", real="Audi S5 (B8.5)",
         engine="3.0 L supercharged V6 (3.0 TFSI, roots-type blower), 333 hp", cyl=6, asp="supercharger", idle=700, red=6800,
         gearbox="7-speed S tronic DCT", exhaust="dual-branch quad exhaust with flaps",
         gen="3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust",
         character="Raspy V6 with a constant supercharger whine that climbs with revs; crisp DCT shifts, some lift-off burble.",
         tone="raspy mids, supercharger whine 4-8 kHz"),
    dict(tier=2, id="BmvM44", name="BMV M44 Gran", real="BMW M440i Gran Coupe",
         engine="3.0 L single twin-scroll turbo inline-6 (B58), 382 hp", cyl=6, asp="single twin-scroll turbo", idle=650, red=7000,
         gearbox="8-speed automatic", exhaust="sport exhaust with flaps, pops in Sport+",
         gen="3.0 litre turbocharged inline-six sport coupe, valved sport exhaust",
         character="Silky inline-6 howl, smooth and even, crackles on lift in Sport+; fast clean auto shifts.",
         tone="smooth even mids, silky top, modest bass"),
    dict(tier=2, id="KamriTRS", name="Toyoda Kamri TRS", real="Toyota Camry TRD",
         engine="3.5 L naturally aspirated V6 (2GR-FKS), 301 hp", cyl=6, asp="naturally aspirated", idle=700, red=6800,
         gearbox="8-speed automatic", exhaust="TRD cat-back dual exhaust",
         gen="3.5 litre naturally aspirated V6 sport sedan, cat-back dual exhaust",
         character="Surprisingly raspy NA V6, rises to a loud high-rpm snarl; little burble.",
         tone="nasal raspy mids 1-2.5 kHz"),
    dict(tier=2, id="NissonZed", name="Nisson Zed", real="Nissan Z (RZ34)",
         engine="3.0 L twin-turbo V6 (VR30DDTT), 400 hp", cyl=6, asp="twin turbo", idle=700, red=7000,
         gearbox="6-speed manual / 9AT", exhaust="dual exhaust",
         gen="3.0 litre twin-turbocharged V6 sports car, dual exhaust",
         character="Gruff turbo V6, boost whoosh and blow-off, moderate pops; rev-match downshifts.",
         tone="gruff low-mids, turbo hiss"),
    dict(tier=3, id="Stallion", name="Fjord Stallion 5.0", real="Ford Mustang GT 5.0",
         engine="5.0 L naturally aspirated cross-plane V8 (Coyote), 480 hp", cyl=8, asp="naturally aspirated", idle=650, red=7500,
         gearbox="6-speed manual / 10AT", exhaust="active valve quad exhaust",
         gen="5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust",
         character="Classic American muscle: deep loping burble at idle, thunder under load, crackles on overrun, big cold-start flare.",
         tone="heavy bass 60-150 Hz, chesty burble 200-400 Hz, open top"),
    dict(tier=3, id="BmvM3", name="BMV M3 Comp", real="BMW M3 Competition (G80)",
         engine="3.0 L twin-turbo inline-6 (S58), 503 hp", cyl=6, asp="twin turbo", idle=750, red=7200,
         gearbox="8-speed automatic / 6MT", exhaust="M sport exhaust with flaps",
         gen="3.0 litre twin-turbocharged inline-six performance sedan, M sport valved exhaust",
         character="Metallic, raspy, hard-edged inline-6; crackles and pops on downshifts, sharp upshift cracks.",
         tone="metallic rasp 2-4 kHz, tight bass"),
    dict(tier=3, id="Suprema", name="Toyoda Suprema Mk4", real="Toyota Supra Mk4 (A80)",
         engine="3.0 L sequential twin-turbo inline-6 (2JZ-GTE), 320 hp", cyl=6, asp="sequential twin turbo", idle=750, red=6800,
         gearbox="6-speed manual", exhaust="aftermarket-style big-bore single exhaust (tuner icon)",
         gen="3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust",
         character="Iconic tuner inline-6: smooth howl, loud turbo spool, big blow-off and flutter, raspy at the top.",
         tone="smooth howl, strong turbo whistle 3-6 kHz"),
    dict(tier=3, id="MercC63", name="Mersedez C63 AMV", real="Mercedes-AMG C63 (W205)",
         engine="4.0 L twin-turbo hot-vee V8 (M177), 503 hp", cyl=8, asp="twin turbo (hot-V)", idle=650, red=7000,
         gearbox="7/9-speed MCT", exhaust="AMG performance exhaust with flaps",
         gen="4.0 litre twin-turbocharged hot-vee V8 muscle sedan, performance valved exhaust",
         character="Thunderous and angry; huge crackle and gunshot bangs on lift, deep rumble at idle.",
         tone="deep bass, aggressive crackle, very high impact"),
    dict(tier=3, id="AvdiRS3", name="Avdi RS3", real="Audi RS3 (8Y)",
         engine="2.5 L turbocharged inline-5 (TFSI, firing order 1-2-4-5-3), 401 hp", cyl=5, asp="single turbo", idle=750, red=7000,
         gearbox="7-speed S tronic DCT", exhaust="RS sport exhaust with flaps",
         gen="2.5 litre turbocharged inline-five performance hatch, valved sport exhaust with the flaps open, deep loud off-beat five-cylinder note",
         character="The five-cylinder warble: off-beat, half V10 half rally car; crackles, DCT upshift barks.",
         tone="off-beat warble, hollow mids 300-800 Hz"),
    dict(tier=4, id="Porshe991", name="Porshe 991 S", real="Porsche 911 Carrera S (991.1)",
         engine="3.8 L naturally aspirated flat-6, 400 hp", cyl=6, asp="naturally aspirated", idle=750, red=7800,
         gearbox="7-speed PDK", exhaust="sport exhaust (PSE) with flaps, rear engine",
         gen="3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust",
         character="Flat-6 metallic growl that turns into a hard-edged wail at the top; PDK cracks.",
         tone="metallic flat-six bark, clean high-rpm wail"),
    dict(tier=4, id="CorvettZR1", name="Corvett Z06", real="Chevrolet Corvette C8 Z06",
         engine="5.5 L naturally aspirated flat-plane V8 (LT6), 670 hp", cyl=8, asp="naturally aspirated", idle=1000, red=8600,
         gearbox="8-speed DCT", exhaust="mid-engine, quad centre exhaust",
         gen="5.5 litre naturally aspirated flat-plane crank V8 mid-engine supercar, centre quad exhaust",
         character="Flat-plane scream, not muscle burble: a high, even, race-car shriek to 8,600 rpm.",
         tone="high shrieking mids-highs, less bass than a cross-plane V8"),
    dict(tier=4, id="NissonGTX", name="Nisson GT-X", real="Nissan GT-R (R35)",
         engine="3.8 L twin-turbo V6 (VR38DETT), 565 hp", cyl=6, asp="twin turbo", idle=750, red=7100,
         gearbox="6-speed DCT", exhaust="titanium quad exhaust",
         gen="3.8 litre twin-turbocharged V6 supercar, titanium quad exhaust",
         character="Mechanical and turbo-heavy: whooshing boost, gearbox clunks and whine, metallic titanium howl.",
         tone="turbo whoosh, gear whine, metallic top"),
    dict(tier=4, id="AvdiR8", name="Avdi R8 V10", real="Audi R8 V10",
         engine="5.2 L naturally aspirated V10 (FSI), 602 hp", cyl=10, asp="naturally aspirated", idle=800, red=8700,
         gearbox="7-speed S tronic DCT", exhaust="sport exhaust with flaps, mid-engine",
         gen="5.2 litre naturally aspirated V10 mid-engine supercar, valved sport exhaust",
         character="Smooth V10 wail climbing to a howl, crackles on downshift, clean and musical.",
         tone="dense mids, singing top end"),
    dict(tier=5, id="Hurricane", name="Lamborgo Hurricane STO", real="Lamborghini Huracan STO",
         engine="5.2 L naturally aspirated V10, 631 hp", cyl=10, asp="naturally aspirated", idle=900, red=8500,
         gearbox="7-speed DCT", exhaust="high-mounted race exhaust",
         gen="5.2 litre naturally aspirated V10 track supercar, high-mounted race exhaust",
         character="Rawer than the R8: screaming, harsh, loud crackles and bangs, race-car shifts.",
         tone="harsh raspy highs, big impact"),
    dict(tier=5, id="Ferrara812", name="Ferrara 812 Superveloce", real="Ferrari 812 Superfast",
         engine="6.5 L naturally aspirated V12 (F140GA), 789 hp", cyl=12, asp="naturally aspirated", idle=900, red=8900,
         gearbox="7-speed DCT", exhaust="front-mid engine quad exhaust",
         gen="6.5 litre naturally aspirated V12 grand tourer, valved quad exhaust, revs to 8900 rpm, sharp very high-pitched note at the top",
         character="Operatic V12 scream to 8,900 rpm, silky and dense, metallic shriek at the top.",
         tone="very dense harmonics, soaring 1-5 kHz"),
    dict(tier=5, id="McLaronP1", name="McLaron P-1", real="McLaren P1",
         engine="3.8 L twin-turbo flat-plane V8 (M838TQ) + electric motor, 903 hp", cyl=8, asp="twin turbo + hybrid", idle=900, red=8500,
         gearbox="7-speed DCT", exhaust="centre exit Inconel exhaust",
         gen="3.8 litre twin-turbocharged flat-plane V8 hybrid hypercar, centre-exit exhaust",
         character="Harsh flat-plane V8 snarl, wastegate chatter, electric motor whine, turbo whoosh; EV-mode silence at low speed.",
         tone="harsh highs, wastegate flutter, electric whine 2-6 kHz"),
    dict(tier=5, id="Chyron", name="Bugatto Chyron", real="Bugatti Chiron",
         engine="8.0 L quad-turbo W16, 1,479 hp", cyl=16, asp="quad turbo", idle=800, red=6700,
         gearbox="7-speed DCT", exhaust="large titanium exhaust",
         gen="8.0 litre quad-turbocharged W16 hypercar, large titanium exhaust",
         character="Deep, smooth, jet-like roar more than a scream; huge turbo whoosh and air-intake rush, very little rasp.",
         tone="massive smooth bass, jet-like air on top"),
    dict(tier=5, id="Bastion", name="Bastion Armoured SUV", real="armoured luxury SUV (armoured Cadillac Escalade class)",
         engine="6.2 L naturally aspirated cross-plane V8, 420 hp, very heavy armoured body", cyl=8, asp="naturally aspirated", idle=600, red=6000,
         gearbox="10-speed automatic", exhaust="dual exhaust under a heavy armoured body",
         gen="6.2 litre naturally aspirated V8 heavy armoured SUV, dual exhaust",
         character="Heavy, deep and slow-revving; body creaks and rattles from the armour, big bass, little rasp.",
         tone="deep sub-bass, muffled top, body rattles"),
    # Calamity cars: Abdur's original designs, no real car. Sound design follows their perk.
    dict(tier=6, id="Terrorizer", name="Terrorizer", real="(original) monster demolition machine",
         engine="giant supercharged V16-style monster engine (fictional)", cyl=16, asp="twin superchargers", idle=500, red=6000,
         gearbox="sequential", exhaust="huge upright stacks",
         gen="monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks",
         character="Earth-shaking idle, supercharger howl, flame-throwing bangs; sounds like it eats cars (Nitro Demolition perk).",
         tone="extreme sub-bass, distorted grind"),
    dict(tier=6, id="Riftwalker", name="Riftwalker", real="(original) teleporting sci-fi car",
         engine="fictional hybrid: high-revving engine layered with a humming rift core", cyl=6, asp="fictional rift core", idle=800, red=9000,
         gearbox="seamless", exhaust="glowing rift vents",
         gen="futuristic high-revving sports engine layered with a pulsing energy core hum",
         character="A real-sounding engine with an unstable energy hum under it; teleport whooshes and crackles (Teleport perk).",
         tone="engine plus phasing synth hum"),
    dict(tier=6, id="Skybreaker", name="Skybreaker", real="(original) flying car",
         engine="fictional jet-turbine hybrid", cyl=8, asp="turbine", idle=1000, red=9000,
         gearbox="seamless", exhaust="turbine thrust nozzles",
         gen="futuristic sports car with a jet turbine and thrust nozzles",
         character="Turbine spool and thrust roar mixed with an engine note; lift-off whoosh (Flight perk).",
         tone="turbine whine 3-8 kHz, thrust roar"),
    dict(tier=6, id="Prism", name="Prism", real="(original) laser car",
         engine="fictional electric crystal drive", cyl=4, asp="electric", idle=0, red=12000,
         gearbox="single speed", exhaust="none (light vents)",
         gen="futuristic electric hypercar with a crystalline high-voltage hum",
         character="Electric whine with glassy crystal shimmer; laser charge and fire (Laser perk).",
         tone="clean electric whine, glassy highs"),
    dict(tier=6, id="Wraith", name="Wraith", real="(original) phasing ghost car",
         engine="fictional phantom engine", cyl=8, asp="fictional", idle=600, red=7000,
         gearbox="seamless", exhaust="spectral vents",
         gen="ghostly dark muscle car engine with eerie spectral whooshes",
         character="Low muffled V8 heard through a haze, eerie whooshes when it phases (Phase perk).",
         tone="dark, filtered, wide reverb tail"),
]

TIER_NAMES = {1: "Tier 1 Starter", 2: "Tier 2 Entry", 3: "Tier 3 Performance", 4: "Tier 4 Super", 5: "Tier 5 Hyper", 6: "Calamity"}


def rpm_points(idle, red):
    """Idle, six on-load points spread to redline, three off-load and three cruise points."""
    lo = max(idle + 800, 1500)
    step = (red - lo) / 5
    on = [int(round((lo + step * i) / 100) * 100) for i in range(5)] + [red]
    off = [on[0], on[2], on[4]]
    cruise = [on[0], on[1], on[2]]
    return on, off, cruise


def firing_hz(rpm, cyl):
    # four-stroke: each cylinder fires once every two revolutions
    return rpm / 60 * cyl / 2


def car_clips_v3(c):
    g = c["gen"]
    on, off, cruise = rpm_points(c["idle"], c["red"])
    turbo = "turbo" in c["asp"]
    sc = "supercharger" in c["asp"]
    hybrid = "hybrid" in c["asp"] or c["id"] in ("MercC3",)
    electric = c["asp"] == "electric"
    clips = []

    def add(cat, key, prompt, secs, loop):
        clips.append((cat, key, prompt, secs, loop))

    # A. Ignition and state
    if not electric:
        add("A Ignition", "starter_crank", f"{g}, starter motor cranking two seconds before the engine catches, exterior", 3, False)
        add("A Ignition", "start_catch_flare", f"{g}, engine fires and flares to high rpm then settles to fast idle, cold start, exterior rear", 5, False)
        add("A Ignition", "cold_idle", f"{g}, cold-start fast idle around {c['idle'] + 500} rpm, steady, exterior rear", 6, True)
        add("A Ignition", "shutdown", f"{g}, key off, engine dies with a short shudder, exterior", 3, False)
        add("A Ignition", "stall", f"{g}, engine stalls on a bad clutch release, cough and shudder", 2, False)
    else:
        add("A Ignition", "power_on", f"{g}, power-on chime and rising high-voltage hum", 3, False)
        add("A Ignition", "power_off", f"{g}, power-down falling hum and relay click", 3, False)
    # B. Idle
    add("B Idle", "idle", f"{g}, warm idle at {c['idle']} rpm, steady seamless loop, exterior rear" if not electric else f"{g}, standing still, quiet steady high-voltage hum, seamless loop", 6, True)
    if c["cyl"] >= 6 and not electric:
        add("B Idle", "idle_lope", f"{g}, idle with uneven cam lope and exhaust burble, seamless loop", 6, True)
    # C. On-load revs
    for r in on:
        add("C On-load revs", f"on_{r}", f"{g}, full throttle under load holding steady {r} rpm, seamless loop, exterior rear, no gear changes", 6, True)
    # D. Off-load revs
    for r in off:
        add("D Off-load revs", f"off_{r}", f"{g}, off throttle coasting at {r} rpm, engine braking overrun, seamless loop, exterior rear", 6, True)
    # E. Cruise
    for r in cruise:
        add("E Cruise (part throttle)", f"cruise_{r}", f"{g}, light throttle cruising at {r} rpm, exhaust drone and resonance, seamless loop, interior cabin", 6, True)
    # F. Throttle transients
    add("F Throttle transients", "blip", f"{g}, single sharp throttle blip in neutral, rev up and fall", 3, False)
    add("F Throttle transients", "rev_hang", f"{g}, revs fall slowly after a blip, rev hang decay", 3, False)
    add("F Throttle transients", "tip_in", f"{g}, stab the throttle from coasting, sudden load and bark", 2, False)
    add("F Throttle transients", "lift_off", f"{g}, sudden lift off the throttle at high rpm, chop", 2, False)
    add("F Throttle transients", "limiter", f"{g}, bouncing off the rev limiter at {c['red']} rpm, rapid brap brap", 3, False)
    add("F Throttle transients", "launch", f"{g}, launch control two-step holding revs then launching", 4, False)
    add("F Throttle transients", "full_sweep", f"{g}, single full throttle pull from idle to {c['red']} rpm redline in one gear, exterior rear", 6, False)
    # G. Exhaust character
    add("G Exhaust character", "pops_light", f"{g}, light exhaust crackles and pops on overrun, a few small pops", 3, False)
    add("G Exhaust character", "pops_heavy", f"{g}, heavy aggressive overrun crackle and popping, many pops", 3, False)
    add("G Exhaust character", "backfire_single", f"{g}, single loud exhaust backfire bang", 1.5, False)
    add("G Exhaust character", "backfire_double", f"{g}, two loud exhaust backfire bangs in a row with flame", 2, False)
    add("G Exhaust character", "burble", f"{g}, lift-off exhaust burble and gurgle at low rpm, seamless loop", 5, True)
    add("G Exhaust character", "rasp", f"{g}, high rpm raspy exhaust edge layer, seamless loop", 5, True)
    add("G Exhaust character", "drone", f"{g}, exhaust drone resonance at highway cruise, low hum, seamless loop", 6, True)
    add("G Exhaust character", "valve_closed", f"{g}, exhaust valves closed, quiet muffled pass under light throttle", 4, False)
    add("G Exhaust character", "valve_open", f"{g}, exhaust valves open, loud pass under light throttle", 4, False)
    # H. Forced induction
    if turbo:
        add("H Forced induction", "spool", f"{g}, turbo spooling up under full throttle, rising whistle, no engine", 4, False)
        add("H Forced induction", "boost_hiss", f"{g}, turbo boost hiss at full boost, seamless loop", 5, True)
        add("H Forced induction", "blowoff", f"{g}, blow-off valve release on lift, sharp pssh", 1.5, False)
        add("H Forced induction", "flutter", f"{g}, compressor surge flutter on lift, stututu", 1.5, False)
        add("H Forced induction", "wastegate", f"{g}, external wastegate chatter and hiss at full boost", 2, False)
    if sc:
        add("H Forced induction", "sc_whine_low", f"{g}, supercharger whine at low rpm, seamless loop", 5, True)
        add("H Forced induction", "sc_whine_high", f"{g}, loud supercharger whine at high rpm, seamless loop", 5, True)
    # I. Transmission
    gb = c["gearbox"].lower()
    kind = "dual-clutch paddle" if "dct" in gb or "pdk" in gb or "tronic" in gb or "mct" in gb else ("manual" if "manual" in gb else ("sequential race" if "sequential" in gb else "automatic"))
    add("I Transmission", "upshift", f"{g}, {kind} gearbox upshift at high rpm, ignition cut and the next gear catching", 2, False)
    add("I Transmission", "upshift_crack", f"{g}, fast upshift with exhaust crack from the ignition cut", 1.5, False)
    add("I Transmission", "downshift_blip", f"{g}, {kind} downshift with rev-match throttle blip", 2, False)
    add("I Transmission", "gear_whine", f"{g}, drivetrain gear whine rising with speed, seamless loop", 5, True)
    add("I Transmission", "reverse_whine", f"{g}, reverse gear whine while backing up, seamless loop", 4, True)
    if "manual" in gb:
        add("I Transmission", "clutch", f"{g}, clutch pedal in and out, mechanical clunk", 1.5, False)
    # J. Intake and mechanical
    add("J Intake & mechanical", "intake_roar", f"{g}, intake roar at full throttle heard from the engine bay, seamless loop", 5, True)
    add("J Intake & mechanical", "throttle_snap", f"{g}, throttle body snapping open, intake gulp", 1, False)
    add("J Intake & mechanical", "valvetrain", f"{g}, valvetrain and injector ticking at idle, close mic, seamless loop", 4, True)
    add("J Intake & mechanical", "tick_down", f"{g}, hot exhaust and engine ticking and pinging while cooling after shutdown", 5, False)
    add("J Intake & mechanical", "cooling_fan", f"{g}, radiator cooling fan running after shutdown, seamless loop", 5, True)
    # K. Electric / hybrid
    if hybrid or electric:
        add("K Electric & hybrid", "motor_whine", f"{g}, electric motor whine rising with speed, seamless loop", 5, True)
        add("K Electric & hybrid", "regen", f"{g}, regenerative braking whine falling", 3, False)
    # L. Perspectives
    add("L Perspective", "interior_wot", f"{g}, heard from inside the cabin at full throttle, muffled, boomy, structural resonance", 5, True)
    add("L Perspective", "exterior_front", f"{g}, heard from the front of the car at full throttle, intake and engine", 5, True)
    add("L Perspective", "flyby", f"{g}, high speed flyby past a stationary listener, doppler", 4, False)
    add("L Perspective", "distant", f"{g}, distant engine at full throttle far away, thin and echoing", 5, True)
    # M. Calamity perk sounds
    perk = {
        "Terrorizer": [("ram_smash", "monstrous demolition engine roaring as it smashes through cars, metal crunch", 3)],
        "Riftwalker": [("teleport_out", "sci-fi teleport, energy rift tearing open with a whoosh and crackle", 2), ("teleport_in", "sci-fi teleport arrival, rift snapping shut with a thump", 2)],
        "Skybreaker": [("liftoff", "jet thrusters igniting and a car lifting off the ground", 3), ("hover", "jet thrust hover hum, seamless loop", 5)],
        "Prism": [("laser_charge", "laser weapon charging up, rising crystalline whine", 2), ("laser_fire", "powerful laser beam firing, sizzling blast", 2)],
        "Wraith": [("phase_out", "ghostly phase-out whoosh, car fading into a spirit", 2), ("phase_in", "ghostly phase-in, spectral rush materialising", 2)],
    }.get(c["id"], [])
    for key, prompt, secs in perk:
        add("M Perk sounds", key, prompt, secs, "loop" in prompt)
    return clips, on, off, cruise


# Cars built and approved under spec v3 keep it (their takes, picks and review pages use v3 keys).
V3_CARS = {"Stallion", "TLS", "ElantisN"}

# Spec v4 rpm bands as a share of the range from idle to redline: (band key, share, prompt).
# No rpm numbers (the generator ignores them) and no animal words (they summon animals).
ON_BANDS = [
    ("on_low", 0.12, "full throttle at low rpm right after a gear change, deep heavy exhaust note with strong distinct combustion pulses"),
    ("on_midlow", 0.35, "hard acceleration at mid-low rpm, thick exhaust note with strong combustion pulses and some rasp"),
    ("on_midhigh", 0.58, "hard acceleration at mid-high rpm, loud raw exhaust note with gritty rasp, engine working hard"),
    ("on_high", 0.80, "flat out at high rpm on a race track, high-revving exhaust note with harsh rasp"),
    ("on_redline", 0.97, "wide open throttle at very high rpm near the rev limiter, loud raw mechanical exhaust note with metallic rasp"),
]
OFF_BANDS = [
    ("off_low", 0.12, "off throttle at low rpm, coasting, engine braking with deep exhaust burble"),
    ("off_mid", 0.45, "coasting off throttle at mid rpm, engine braking with exhaust burble"),
    ("off_high", 0.80, "off throttle at high rpm, engine braking on overrun, crackling exhaust note"),
]
CAR_WORDS = "car engine, recorded behind the car, steady engine speed"
FRONT_WORDS = "car engine, recorded in front of the car"
NO = "no animals"


def band_rpms(c):
    """rpm each v4 band key stands for (from idle to redline), for the game's crossfade curves."""
    span = c["red"] - c["idle"]
    out = {k: int(round((c["idle"] + share * span) / 50) * 50) for k, share, _ in ON_BANDS + OFF_BANDS}
    out["idle"] = c["idle"]
    out["cruise"] = int(round((c["idle"] + 0.3 * span) / 50) * 50)
    return out


def car_clips_v4(c):
    """Spec v4 (Nafis 2026-11-16, ten sections). Engine loops are generated natively per rpm band
    and played back as continuous layers; nothing is stretched across the rev range."""
    g = c["gen"]
    turbo = "turbo" in c["asp"]
    sc = "supercharger" in c["asp"]
    hybrid = "hybrid" in c["asp"] or c["id"] in ("MercC3",)
    electric = c["asp"] == "electric"
    valved = any(w in c["exhaust"].lower() for w in ("valve", "flap"))
    clips = []

    def add(cat, key, prompt, secs, loop):
        clips.append((cat, key, prompt + ", " + NO, secs, loop))

    # 1. Ignition and state changes
    if not electric:
        add("1 Ignition", "starter_crank", g + ", starter motor cranking before the engine catches, exterior", 3, False)
        add("1 Ignition", "engine_catch", g + ", the engine fires and catches on the first try, exterior rear", 2, False)
        add("1 Ignition", "start_flare", g + ", revs flare up right after starting then settle to idle, exterior rear", 4, False)
        add("1 Ignition", "shutdown", g + ", key off, the engine dies with a little shudder, exterior", 3, False)
        add("1 Ignition", "stall", g + ", engine stalls on a bad clutch release, cough and shudder", 2, False)
    else:
        add("1 Ignition", "power_on", g + ", power-on chime and rising high-voltage hum", 3, False)
        add("1 Ignition", "power_off", g + ", power-down falling hum and relay click", 3, False)
    # 2. Core engine loops, on-load
    if not electric:
        add("2 On-load loops", "idle", g + ", " + CAR_WORDS + ", warm steady idle, seamless loop", 6, True)
    else:
        add("2 On-load loops", "idle", g + ", standing still, quiet steady high-voltage hum, seamless loop", 6, True)
    for key, _, words in ON_BANDS:
        add("2 On-load loops", key, g + ", " + CAR_WORDS + ", " + words + ", seamless loop", 6, True)
    add("2 On-load loops", "cruise", g + ", " + CAR_WORDS + ", light throttle cruising, steady exhaust drone, seamless loop", 6, True)
    # 3. Off-load loops
    for key, _, words in OFF_BANDS:
        add("3 Off-load loops", key, g + ", " + CAR_WORDS + ", " + words + ", seamless loop", 6, True)
    # 4. Throttle response one-shots
    add("4 Throttle response", "blip", g + ", quick throttle stab in neutral, revs up and fall", 3, False)
    add("4 Throttle response", "lift_off", g + ", sudden lift off the throttle at high rpm, throttle chop", 2, False)
    add("4 Throttle response", "rev_hang", g + ", revs falling slowly after a throttle blip", 3, False)
    add("4 Throttle response", "limiter", g + ", bouncing off the rev limiter, rapid brap brap brap", 3, False)
    add("4 Throttle response", "launch", g + ", launch control two-step holding revs before launching", 4, False)
    # 5. Exhaust character
    add("5 Exhaust character", "pops_light", g + ", small random exhaust pops and crackles on deceleration", 3, False)
    add("5 Exhaust character", "backfire_single", g + ", single loud exhaust backfire bang", 1.5, False)
    add("5 Exhaust character", "flames_antilag", g + ", tuned rally-style anti-lag exhaust bangs with flames", 3, False)
    add("5 Exhaust character", "burble", g + ", low rpm exhaust burble and gurgle texture, seamless loop", 5, True)
    add("5 Exhaust character", "drone", g + ", low exhaust drone resonance at cruising speed, seamless loop", 6, True)
    if valved:
        add("5 Exhaust character", "valve_closed", g + ", active exhaust valves closed, quiet muffled drive-by under light throttle", 4, False)
        add("5 Exhaust character", "valve_open", g + ", active exhaust valves open, loud drive-by under light throttle", 4, False)
    add("5 Exhaust character", "rasp", g + ", straight-pipe high-frequency exhaust rasp layer, seamless loop", 5, True)
    # 6. Forced induction
    if turbo:
        add("6 Forced induction", "spool", g + ", turbo spool whistle rising with boost, seamless loop", 4, True)
        add("6 Forced induction", "flutter", g + ", turbo compressor surge flutter on lift, stututu", 1.5, False)
        add("6 Forced induction", "blowoff", g + ", blow-off valve release on throttle lift, sharp pssh", 1.5, False)
        add("6 Forced induction", "wastegate", g + ", external wastegate chatter and hiss at full boost", 2, False)
        add("6 Forced induction", "boost_hiss", g + ", subtle turbo boost air hiss, seamless loop", 5, True)
    if sc:
        add("6 Forced induction", "sc_whine", g + ", supercharger whine rising with engine speed, seamless loop", 5, True)
        add("6 Forced induction", "boost_hiss", g + ", subtle supercharger boost air hiss, seamless loop", 5, True)
    # 7. Transmission and drivetrain
    add("7 Transmission", "upshift_manual", g + ", manual gearbox upshift, clutch in, revs drop, next gear engages", 2, False)
    add("7 Transmission", "upshift_seq", g + ", sequential race gearbox upshift, hard clack with ignition cut", 1.5, False)
    add("7 Transmission", "upshift_dct", g + ", dual-clutch paddle upshift, fast with a short brap from the ignition cut", 1.5, False)
    add("7 Transmission", "upshift_auto", g + ", automatic gearbox upshift, soft smooth slur, almost silent", 2, False)
    add("7 Transmission", "downshift_blip", g + ", downshift with rev-match throttle blip", 2, False)
    add("7 Transmission", "downshift_noblip", g + ", downshift without blip, driveline clunk and engine braking", 2, False)
    add("7 Transmission", "shift_pop", g + ", small exhaust pop from the ignition cut on a fast upshift", 1, False)
    add("7 Transmission", "gear_engage", g + ", shifting into first gear, mechanical gear engage clunk", 1.5, False)
    add("7 Transmission", "clutch", g + ", clutch pedal in and out, mechanical clutch sound", 1.5, False)
    add("7 Transmission", "gear_whine", g + ", straight-cut gear whine rising with speed, seamless loop", 5, True)
    add("7 Transmission", "reverse_whine", g + ", reverse gear whine while backing up, seamless loop", 4, True)
    add("7 Transmission", "diff_hum", g + ", differential and drivetrain hum while driving, seamless loop", 5, True)
    add("7 Transmission", "grind", g + ", missed shift, gears grinding briefly", 1.5, False)
    # 8. Intake
    add("8 Intake", "intake_roar", g + ", intake roar under heavy throttle heard from the engine bay, seamless loop", 5, True)
    add("8 Intake", "intake_high", g + ", high rpm intake induction noise from the engine bay, seamless loop", 5, True)
    add("8 Intake", "throttle_snap", g + ", throttle body snapping open, quick intake air gulp", 1, False)
    # 9. Mechanical texture
    add("9 Mechanical", "valvetrain", g + ", valvetrain ticking and mechanical clatter at idle, close mic, seamless loop", 4, True)
    add("9 Mechanical", "rattle", g + ", engine rattle and vibration at idle, close mic, seamless loop", 4, True)
    add("9 Mechanical", "cooling_fan", g + ", radiator cooling fan running after shutdown, seamless loop", 5, True)
    add("9 Mechanical", "tick_down", g + ", hot metal ticking and pinging while cooling after shutdown", 5, False)
    # 10. Listening perspectives (exterior rear is every loop above)
    add("10 Perspective", "exterior_front", g + ", " + FRONT_WORDS + ", heard from the front at full throttle, intake and engine", 5, True)
    add("10 Perspective", "interior_wot", g + ", heard from inside the cabin at full throttle, muffled, boomy, more drone", 5, True)
    add("10 Perspective", "distant", g + ", the engine at full throttle far away, distant and thin", 5, True)
    add("10 Perspective", "flyby", g + ", high speed pass-by of a stationary listener, doppler", 4, False)
    # Electric / hybrid and Calamity perks (as in v3)
    if hybrid or electric:
        add("2 On-load loops", "motor_whine", g + ", electric motor whine rising with speed, seamless loop", 5, True)
        add("4 Throttle response", "regen", g + ", regenerative braking whine falling", 3, False)
    perk = {
        "Terrorizer": [("ram_smash", "huge demolition engine roaring as it smashes through cars, metal crunch", 3)],
        "Riftwalker": [("teleport_out", "sci-fi teleport, energy rift tearing open with a whoosh and crackle", 2), ("teleport_in", "sci-fi teleport arrival, rift snapping shut with a thump", 2)],
        "Skybreaker": [("liftoff", "jet thrusters igniting and a car lifting off the ground", 3), ("hover", "jet thrust hover hum, seamless loop", 5)],
        "Prism": [("laser_charge", "laser weapon charging up, rising crystalline whine", 2), ("laser_fire", "powerful laser beam firing, sizzling blast", 2)],
        "Wraith": [("phase_out", "ghostly phase-out whoosh, car fading into a spirit", 2), ("phase_in", "ghostly phase-in, spectral rush materialising", 2)],
    }.get(c["id"], [])
    for key, prompt, secs in perk:
        add("11 Perk sounds", key, prompt, secs, "loop" in prompt)
    return clips, [], [], []


def car_clips(c):
    return car_clips_v3(c) if c["id"] in V3_CARS else car_clips_v4(c)


CATEGORY_DOC = """# Exhaust sound categories (spec v3, Nafis 2026-11-16)

The full list of sound types needed to rebuild every car's exhaust from scratch so it matches its
real counterpart in Roblox. Each car's file in `docs/audio/cars/` lists exactly which of these it
gets, with the generation prompt for every clip and that car's mix targets. Nothing is generated
until Nafis approves the car files.

## How the engine note changes smoothly with rpm (the core of realism)
- The note is built from **seamless loops recorded at fixed rpm points** (on-load and off-load).
  The game crossfades the two nearest points with equal-power curves and nudges pitch between them
  (Sound.PlaybackSpeed, never more than about ±12%, or it sounds chipmunked).
- More rpm points = smoother. v3 uses **6 on-load + 3 off-load + 3 cruise** points per car
  (v2 had 5 + 3 + 0).
- Each point's pitch is pinned by the real **firing frequency**: rpm / 60 x cylinders / 2. Every
  car file has the table; generated loops are checked against it with a spectrum.
- **Load** (how hard you press) blends on-load and off-load layers; **cruise** loops fill light
  throttle so the car isn't always either flat out or coasting.

## A. Ignition and state (one-shots)
Starter crank, catch and start-up flare, cold-start fast idle (loop), shut-down, stall.

## B. Idle
Warm idle loop; idle lope (cam / burble texture) for 6+ cylinders.

## C. On-load revs (loops)
Six rpm points from just above idle to redline, full throttle, exterior rear.

## D. Off-load revs (loops)
Three points, off throttle (overrun / engine braking): thinner, burblier, more crackle.

## E. Cruise, part throttle (loops)
Three low points at light load: the drone and resonance you hear holding a speed.

## F. Throttle transients (one-shots)
Throttle blip, rev hang (slow fall), tip-in bark, lift-off chop, rev limiter bounce, launch control,
full sweep idle to redline (reference for checking the loop set and for showroom revs).

## G. Exhaust character (the personality layer)
Light pops, heavy crackle, single backfire, double backfire with flame, burble (loop), rasp (loop),
drone (loop), valves closed pass, valves open pass.

## H. Forced induction (only where fitted)
Turbo: spool, boost hiss (loop), blow-off, flutter, wastegate. Supercharger: whine low and high
(loops).

## I. Transmission and drivetrain
Upshift (per gearbox type: manual, DCT, automatic, sequential), upshift crack (ignition-cut pop),
rev-matched downshift, gear whine (loop), reverse whine (loop), clutch (manuals).

## J. Intake and mechanical
Intake roar (loop), throttle-body snap, valvetrain / injector tick (loop), tick-down after
shut-down, cooling fan (loop).

## K. Electric and hybrid (where fitted)
Motor whine (loop), regenerative braking.

## L. Perspectives
Interior cabin at full throttle, exterior front, high-speed flyby, distant. The game uses these
for the driver's own car (interior) and for what other players hear (exterior / distant).

## M. Perk sounds (Calamity cars only)
Each Calamity car's ability: ram smash, teleport out / in, lift-off and hover, laser charge / fire,
phase out / in.

## Engineering every clip (mix-engineer method)
Every take is measured and processed before it reaches the game. The targets per car are in its
file; the method is the same for all:

| Property | What it means here | How it's set |
|---|---|---|
| **Tone** | the car's tonal balance | static EQ, cut before boost: high-pass under the car's lowest firing frequency minus an octave, narrow cuts on resonances (generator artefacts), wide gentle boosts only for the car's signature band |
| **Bass / depth** | chest punch and weight | firing fundamental and its 2nd harmonic kept intact (no HPF above 0.5 x fundamental); sub kept mono |
| **Rasp** | the high-rpm edge | 2-5 kHz presence on the rasp and on-load loops; de-harsh with a dynamic cut where it whistles |
| **Texture** | grit, crackle, flutter | transient shaping on pops / bangs; saturation (not EQ) to add harmonics on thin takes |
| **Impact** | how hard bangs and shifts hit | backfires and upshift cracks: attack kept, peak at -1 dBTP, short tails |
| **Ambience** | the space around the car | recorded DRY; the game adds space (tunnel / city reverb by zone). Takes with baked reverb are rejected or de-reverbed |
| **Surround / stereo** | where the sound sits | every 3D layer exported MONO (Roblox positions it); interior and UI-style layers may stay stereo |
| **Loudness** | consistent levels | every loop levelled to the same loudness so game volume = mix; one-shots peak-normalised to -1 dBTP |
| **Loop quality** | no clicks or pumping | seamless loop points (zero-crossing, equal-power crossfade), steady pitch (checked against the firing frequency) |
| **Consistency** | one car, one voice | all of a car's loops share the same mic / perspective character; off-load sits about 3-6 dB under on-load |

Rejected automatically: clipped takes, wrong pitch for the rpm, music or voices in the take,
non-steady loops (pitch or level drifting), baked reverb, wrong engine character.
"""


CATEGORY_DOC_V4 = """# Exhaust sound categories (spec v4, Nafis 2026-11-16)

Nafis's ten-section list. Every car except the three finished on spec v3 (Fjord Stallion, Akura
TL-S, Hyundra Elantis N) is built to it. Each car's file in `docs/audio/cars/` lists its clips
with the exact generation prompt.

## How it is built (what fixed the Fjord)
- **No rpm numbers in prompts.** The generator ignores them; it makes everything at ~1,700 rpm.
  Each rpm band is described in words (low rpm after a gear change ... near the rev limiter) and
  generated natively.
- **No animal words.** Engine names like Coyote and verbs like howl / scream made the generator
  add real animals. Prompts use plain car and exhaust words and end with "no animals".
- **Layers, not stretching.** The game plays continuous layers whose volume and pitch follow
  smooth rpm curves (foundation from the low band, mid roar from the mid bands, high scream from
  the high and redline bands, coasting and cruise sets picked by the throttle). Pitch moves at
  most 0.8-1.6x, so nothing warbles.
- **Mix-engineer pass on every clip** (measured: high-pass, cuts only on measured resonances,
  cabin / distant depth, -18 LUFS loops, -1 dBTP), three takes per clip, best one picked by
  measurement unless Nafis picks.

## 1. Ignition and state changes (one-shots)
Starter crank; engine catch / first fire; startup flare; shutdown / key-off with shudder; stall.

## 2. Core engine loops, on-load
Idle; low (~1,500-2,500); mid-low (~3,000-4,000); mid-high (~4,500-5,500); high (~6,000-7,000);
redline (7,000+), scaled to each car's idle and redline. Plus a light-throttle cruise loop.

## 3. Off-load loops (coasting)
Idle-to-low, mid, high: thinner and burblier; what keeps the engine from sounding fake.

## 4. Throttle response one-shots
Throttle blip; throttle chop / lift-off; rev hang; rev limiter bounce; launch control / two-step.

## 5. Exhaust character
Pops and crackles on decel; backfire / bang; flames / anti-lag bangs; burble / gurgle (loop);
drone / resonance (loop); valved exhaust open / closed (cars with active valves or flaps);
straight-pipe rasp (loop).

## 6. Forced induction (cars that have it)
Turbo spool (loop); compressor surge flutter; blow-off valve; wastegate chatter; supercharger whine
(loop); boost hiss (loop).

## 7. Transmission and drivetrain
Upshift manual / sequential / dual-clutch / automatic (all four, for gearbox swaps); downshift with
rev-match blip; downshift without blip; shift ignition-cut pop; gear engage clunk; clutch; gear
whine (loop); reverse whine (loop); differential / drivetrain hum (loop); missed shift / grind.

## 8. Intake (under the exhaust)
Intake roar (loop); high-rpm intake induction (loop); throttle body snap.

## 9. Mechanical texture
Valvetrain tick (loop); engine rattle / vibration (loop); cooling fan after shutdown (loop);
tick-down after shutdown.

## 10. Listening perspectives
Exterior rear (every engine loop above); exterior front; interior / cabin; distant; doppler
pass-by.
"""


def write():
    os.makedirs(os.path.join(OUT, "cars"), exist_ok=True)
    open(os.path.join(OUT, "exhaust-categories.md"), "w", encoding="utf-8", newline="\n").write(CATEGORY_DOC_V4)
    index = ["# Car sound specs (v4; Fjord, Akura and Elantis stay on v3)", "",
             "Open a car, read its character and mix targets, and say keep / change for anything.", "",
             "| Tier | Car | Real counterpart | Engine | Clips |", "|---|---|---|---|---|"]
    total = 0
    for c in CARS:
        clips, on, off, cruise = car_clips(c)
        total += len(clips)
        fname = f"T{c['tier']}-{c['id']}.md"
        index.append(f"| {TIER_NAMES[c['tier']]} | [{c['name']}](cars/{fname}) | {c['real']} | {c['engine']} | {len(clips)} |")
        L = [f"# {c['name']} — sound spec", "",
             f"- **Real counterpart:** {c['real']}",
             f"- **Engine:** {c['engine']}",
             f"- **Aspiration:** {c['asp']}  |  **Gearbox:** {c['gearbox']}  |  **Exhaust:** {c['exhaust']}",
             f"- **Idle / redline:** {c['idle']} / {c['red']} rpm",
             f"- **Character (what it must sound like):** {c['character']}",
             f"- **Tone target:** {c['tone']}", ""]
        if c["asp"] != "electric" and c["id"] not in V3_CARS:
            L += ["## rpm bands (generated natively, played as layers)", "",
                  "| Band | rpm | Firing frequency |", "|---|---|---|"]
            for k, r in band_rpms(c).items():
                L.append(f"| {k} | {r} | {firing_hz(r, c['cyl']):.0f} Hz |")
            low = firing_hz(c["idle"], c["cyl"])
            L += ["", "## Mix targets", "",
                  f"- **High-pass:** {max(20, int(low / 2))} Hz; sub kept mono.",
                  f"- **Tone:** {c['tone']}.",
                  "- Measured mix-engineer pass on every clip (see `docs/audio/exhaust-categories.md`).", ""]
        elif c["asp"] != "electric":
            L += ["## Firing frequency at each rpm point", "",
                  "Loops are checked against this (rpm / 60 x cylinders / 2).", "",
                  "| Layer | rpm | Firing frequency |", "|---|---|---|"]
            L.append(f"| idle | {c['idle']} | {firing_hz(c['idle'], c['cyl']):.0f} Hz |")
            for r in on:
                L.append(f"| on-load | {r} | {firing_hz(r, c['cyl']):.0f} Hz |")
            for r in off:
                L.append(f"| off-load | {r} | {firing_hz(r, c['cyl']):.0f} Hz |")
            for r in cruise:
                L.append(f"| cruise | {r} | {firing_hz(r, c['cyl']):.0f} Hz |")
            low = firing_hz(c["idle"], c["cyl"])
            L += ["", "## Mix targets", "",
                  f"- **High-pass:** {max(20, int(low / 2))} Hz (half the idle firing frequency); sub kept mono.",
                  f"- **Bass / depth:** keep {int(low)}-{int(firing_hz(c['red'], c['cyl']))} Hz fundamentals and their 2nd harmonics intact.",
                  f"- **Tone:** {c['tone']}.",
                  "- **Rasp / texture / impact / ambience / stereo / loudness:** as in the category list "
                  "(`docs/audio/exhaust-categories.md`, Engineering table).", ""]
        else:
            L += ["## Mix targets", "", f"- **Tone:** {c['tone']}.", "- Electric: no firing frequency; whine pitch follows speed.", ""]
        L += ["## Clips to generate", "",
              "| # | Category | Clip | Loop | Length | Prompt |", "|---|---|---|---|---|---|"]
        for i, (cat, key, prompt, secs, loop) in enumerate(clips, 1):
            L.append(f"| {i} | {cat} | `{key}` | {'loop' if loop else 'one-shot'} | {secs} s | {prompt} |")
        notes = "(keep / change)\n"
        old = os.path.join(OUT, "cars", fname)
        if os.path.exists(old):  # keep whatever Nafis wrote
            txt = open(old, encoding="utf-8").read()
            if "## Nafis's notes" in txt:
                notes = txt.split("## Nafis's notes", 1)[1].strip("\n") + "\n"
        L += ["", "## Nafis's notes", "", notes]
        open(old, "w", encoding="utf-8", newline="\n").write("\n".join(L))
    index += ["", f"**{len(CARS)} cars, {total} clips in total.**", ""]
    open(os.path.join(OUT, "README.md"), "w", encoding="utf-8", newline="\n").write("\n".join(index))
    print(len(CARS), "cars,", total, "clips")


if __name__ == "__main__":
    write()
