# Ferrara 812 (Ferrari 812 Superfast) clip research, per sound type

Researched 2026-11-25 by the Haiku helper session for the exhaust work. Builds on `docs/audio/research/Ferrara812.md` (not repeated here). Web searches, FerrariChat threads (search snippets, mostly not opened in full), evo/Top Gear/Motor1 snippets, and existing notes. No measured audio or dB data was found for the stock car.

HARD RULE kept: no animal words anywhere in this file, including the prompt phrases.

## Car basics (for every clip)

- Engine: F140GA, 6.5 L naturally aspirated V12, no turbo. Peak torque 718 Nm at 7,000 rpm (existing notes). Peak power 8,500 rpm (evo, via search snippet).
- Gearbox: 7-speed dual-clutch, built by Getrag on the 458 gearbox (search snippet). **No manual mode with a clutch pedal, no sequential-only mode sourced for the stock car. Shift-sound specifics: NOT FOUND.**
- Idle rpm: **NOT FOUND** in any source. Inferred typical NA V12 idle of roughly 700-800 rpm (inferred, not sourced).
- Redline / rev limiter: **8,900 rpm** (Top Gear 2017, Chris Harris: "to its 8,900rpm limiter in third gear"; evo agrees). Motor1 says 9,000. A FerrariChat owner reports a soft limiter starting to intrude around **8,600 rpm** (forum anecdote, unverified). The 9,500 rpm figure belongs to the 812 Competizione, not the Superfast.
- Valves (stock, quad valved exhaust):
  - Closed at low rpm, open higher up. Owner reports: valves open around **4,500 rpm** on a Superfast vs **2,500 rpm** on a GTS (one FerrariChat search snippet; exact post not confirmed). Another owner reports valves opening just above **3,000 rpm** in wet/comfort mode.
  - Control: a FerrariChat thread says the solenoids closing the valves are energised at 12 V (closed) and the valves open when unpowered. Aftermarket controllers can pin valves open or closed.
  - Effect: valves open = louder, brighter, more open V12 note and a fuller, deeper note on the way up. Valves closed = quieter, more muted cabin and exterior sound, especially low rpm.
- Intake: owners say much of the cabin sound is intake, not exhaust. A FerrariChat owner says the Superfast's induction noise outside the car is much louder than the GTS's (anecdote, not measured).

---

## Entries

### starter_crank
- Real: electric starter spinning the V12 over before it fires; a short electric whirr and dry mechanical cranking. Goodwood's video of a Novitec 812 GTS start is described as loud enough to wake a street (no measurement).
- Prompt: "High-performance V12 starter motor cranking over, quick electric whirr, dry rhythmic mechanical turnover, engine not yet firing, short and firm."
- Status: partly found (start described as loud; cranking character inferred). Stock car does it: yes.

### engine_catch
- Real: first firing of the V12; sharp burst that climbs in pitch, then settles. Supercar Comparisons describes the cold start as a sharp, immediate burst (existing notes).
- Prompt: "Twelve-cylinder engine catching and firing, sharp deep exhaust bang, quick rising pitch burst, then steadying into a smooth rumble."
- Status: found (qualitative, Supercar Comparisons). Stock car does it: yes.

### start_flare
- Real: cold-start flare, a sharp loud burst of high-revving exhaust before the engine settles. Straight-piped cars are described as very loud (Supercar Blog). Stock is loud but not harsh.
- Prompt: "Cold start flare, loud sharp burst of high-revving V12 exhaust climbing in pitch, then settling into a smooth steady tone."
- Status: found (qualitative). Stock car does it: yes.

### shutdown
- Real: NOT FOUND for the 812. Inferred: fading rumble, then a few small exhaust ticks and crackles as the engine stops.
- Prompt: "Engine shutting off, rumble fading quickly, a few small exhaust ticks and crackles, then a dying mechanical tick into silence."
- Status: NOT FOUND - inferred from typical NA V12 behaviour. Stock car does it: yes (mild).

### stall
- Real: NOT FOUND. The DCT has no torque-converter stall. Inferred: engine dies with a short sputter and a clunk.
- Prompt: "Engine stalling, loud rumble cutting out abruptly to a weak sputter and short mechanical clunk, then silence."
- Status: NOT FOUND - inferred. Stock car does it: no (the DCT stops the engine by a stop/start design, not stall-like behaviour).

### idle
- Real: smooth and quiet, a low monotone idle with the exhaust barely audible (Top Gear, GTS; the Superfast is described as calmer at low speed by a FerrariChat owner). Idle rpm: NOT FOUND.
- Prompt: "Smooth steady V12 idle, low even burble, quiet refined exhaust, faint valvetrain ticking, no drama at low revs."
- Status: partly found (character); idle rpm NOT FOUND. Stock car does it: yes.

### on_low
- Real: low rpm under light throttle; valves closed (no valve-open note yet). Deep, muffled, smooth rumble. Owners say the valves opening low improves cabin sound, applied to Superfast by analogy (existing notes).
- Prompt: "Low rpm V12 under light throttle, deep muffled rumble, valves closed, smooth even tone building gently, refined and quiet."
- Status: partly found (valve timing from owner reports). Stock car does it: yes.

### on_midlow
- Real: roughly 2,500-4,500 rpm depending on mode and car; valves starting to open, fuller deeper tone rising. Owner reports for valve timing (anecdotal).
- Prompt: "Mid-low V12 throttle, fuller deeper tone as exhaust valves begin to open, smooth rising rumble with richer timbre."
- Status: partly found (valve timing anecdote). Stock car does it: yes.

### on_midhigh
- Real: above about 4,800 rpm the note brightens and gains a buzzing overtone; a FerrariChat thread is titled "812SF buzzing sound at ~4800rpm" (title only, not opened). evo: the sound improves the higher it revs.
- Prompt: "Mid-high V12 throttle, brighter open exhaust tone climbing, buzzing overtone near five thousand rpm, metallic and urgent."
- Status: partly found (title and evo qualitative). Stock car does it: yes.

### on_high
- Real: sharper, higher-pitched top end with the exhaust open. Novitec (vendor) says a sharper high note above about 5,000 rpm; evo says the note gets better toward 8,900. Motor1 describes a quad-tip exhaust note at 206 mph on the autobahn.
- Prompt: "High-rpm V12 pull, loud crisp metallic exhaust rising quickly, sharp higher-pitched top end, intense and urgent."
- Status: found (vendor and press qualitative). Stock car does it: yes.

### on_redline
- Real: at about 8,900 rpm: a very high-pitched, hard, metallic top end. Top Gear: the car climbs to the 8,900 limiter in third and the sound becomes the character of the car. Soft limiter intrusion around 8,600 rpm (owner anecdote).
- Prompt: "Redline V12 at nine thousand rpm, very high-pitched rising metallic tone, hard tight top end, intense and sharp."
- Status: found (limiter rpm from Top Gear; tone from evo qualitative). Stock car does it: yes.

### cruise
- Real: steady throttle at highway speed: a low even hum from exhaust and intake, quiet and refined. A FerrariChat owner says the sound is not overbearing at low speed and mostly heard at high revs on the highway.
- Prompt: "Steady cruising V12 at highway speed, even low exhaust hum, faint intake rush, refined and quiet, occasional soft burble."
- Status: partly found (owner qualitative). Stock car does it: yes.

### off_low
- Real: NOT FOUND for the 812 at low rpm. Inferred: quiet, smooth deceleration tone with no pops (stock makes no pops from the factory, one owner says).
- Prompt: "Light lift-off at low rpm, V12 note fading gently, soft quiet rumble, smooth deceleration, no pops or crackle."
- Status: NOT FOUND - inferred (no pops from factory is an owner claim). Stock car does it: yes, quiet.

### off_mid
- Real: NOT FOUND. Inferred: fading deep tone with light crackle and soft burble when valves are open. Owner with valves open reports a burble on downshift (Fabio exhaust, aftermarket).
- Prompt: "Mid rpm lift-off, deep exhaust tone fading, light crackle and soft burble as the throttle closes, smooth and low."
- Status: NOT FOUND - inferred from aftermarket owner report. Stock car does it: mild only.

### off_high
- Real: NOT FOUND for stock. Inferred: sharp exhaust tone dropping quickly with a brief crackle and a hard metallic overrun rush. Owner says overrun noises are a positive trait.
- Prompt: "High rpm lift-off, sharp exhaust tone dropping fast, brief crackle, hard metallic overrun rush, intense and quick."
- Status: NOT FOUND - inferred. Stock car does it: mild.

### blip
- Real: throttle blip, a sharp rising burst and immediate drop. No source for the 812's blip specifically; fits the NA V12 throttle response.
- Prompt: "Quick throttle blip, sharp rising V12 burst and immediate drop, crisp metallic exhaust snap, fast and punchy."
- Status: NOT FOUND - inferred from typical NA V12 behaviour. Stock car does it: yes (throttle response).

### lift_off
- Real: sudden throttle release, tone dropping fast with a short crackle. Same source gap as off_high; no direct recording found.
- Prompt: "Sudden throttle lift, V12 tone dropping fast, short sharp crackle and hard metallic release, quick and crisp."
- Status: NOT FOUND - inferred. Stock car does it: mild.

### rev_hang
- Real: NOT FOUND. The DCT and NA V12 spin down quickly; inferred slow falling tone with a soft tail. Not a known 812 trait.
- Prompt: "Engine revs hanging briefly after lift-off, slow falling V12 tone, fading mechanical spin-down, soft exhaust tail."
- Status: NOT FOUND - inferred. Stock car does it: not documented; assume no.

### limiter
- Real: at 8,900 rpm: the limiter cuts fuel and spark, bouncing the revs in rapid cut-outs. A soft limiter intrusion from about 8,600 rpm is described by an owner (anecdote). Top Gear describes the limiter as the car's peak.
- Prompt: "Rev limiter bouncing at nine thousand rpm, rapid stuttering cut-outs, hard metallic chatter, V12 held at the top of the range."
- Status: found (rpm); cut-out character inferred. Stock car does it: yes.

### launch
- Real: NOT FOUND for the 812 launch. Inferred: hard launch from standstill, V12 at high revs with a loud rising metallic surge and tyre bite. Launch control on the 812 not sourced.
- Prompt: "Hard launch from standstill, twelve-cylinder at high revs, loud rising metallic surge, sharp tyre bite, intense and fast."
- Status: NOT FOUND - inferred. Stock car does it: yes (performance), launch-control specifics not sourced.

### pops_light
- Real: stock 812 makes no pops from the factory, one owner says. Pops can be added by a tune; a forum post says pops come from fuel igniting in the exhaust (right mixture). Light, mild pops only.
- Prompt: "Light overrun pops, a few crisp mild crackles from the exhaust on throttle lift, subtle and short."
- Status: partly found (owner: none from factory; tune adds them). Stock car does it: no (or very mild).

### backfire_single
- Real: NOT FOUND for the 812 stock. A single loud pop comes from the same fuel-in-exhaust mechanism when over-tuned; forum warns pops can blow catalytic converters or mufflers apart if overdone.
- Prompt: "Single loud exhaust backfire bang on overrun, sharp deep thud, one isolated pop, metallic and punchy."
- Status: NOT FOUND - inferred from forum mechanism comment. Stock car does it: no.

### flames_antilag
- Real: NOT FOUND. The 812 has no anti-lag. Anti-lag on race cars gives flame bursts and crackle in the exhaust.
- Prompt: "Anti-lag flame bursts, loud crackle and bang in the exhaust, rapid stuttering pops, aggressive race-car sound."
- Status: NOT FOUND - inferred. Stock car does it: no.

### burble
- Real: soft gurgling burble on throttle release, with valves open (Sport mode) and aftermarket exhausts. A Fabio-exhaust owner says a nice burble on downshifts with valves open. Stock burble is mild.
- Prompt: "Soft burble from the quad exhaust on throttle release, steady gurgling tone at idle and overrun, low and smooth."
- Status: partly found (aftermarket owner report; stock mild). Stock car does it: mild.

### drone
- Real: NOT FOUND for the 812. Inferred: low steady cabin drone at cruising revs from exhaust and intake resonance, slight vibration.
- Prompt: "Low steady cabin drone at cruising revs, constant low hum from exhaust resonance, slight vibration, even tone."
- Status: NOT FOUND - inferred. Stock car does it: likely mild; not confirmed.

### rasp
- Real: a sharper, harsher note at the top of the range with the central muffler removed (Novitec, vendor claim). Not a stock trait. Hard metallic rasp at high revs is the aftermarket character.
- Prompt: "Hard metallic rasp from the top of the V12 range, sharp abrasive edge over the exhaust tone, harsh bright high revs."
- Status: partly found (vendor claim, aftermarket). Stock car does it: no (aftermarket only).

### upshift_manual
- Real: NOT FOUND for the 812 manual shift. The DCT has paddles; the stock car does not have a clutch pedal. Inferred: short exhaust pop on the shift, clean and crisp.
- Prompt: "Manual upshift on the dual-clutch, short sharp exhaust pop with a clean crisp shift burst, quick and precise."
- Status: NOT FOUND - inferred. Stock car does it: paddle upshift yes; pop on stock not sourced.

### upshift_seq
- Real: NOT FOUND. Sequential upshift as a clip type; no direct source. Inferred: fast crisp gear change with a brief exhaust bang.
- Prompt: "Sequential upshift, fast crisp gear change with a brief exhaust bang, sharp clean mechanical snap."
- Status: NOT FOUND - inferred. Stock car does it: paddle shift yes.

### upshift_dct
- Real: DCT upshift with almost no torque interruption. The Superfast's DCT is Getrag-built (search snippet). Shift character not described in sources; inferred: instant, clean, minimal clunk.
- Prompt: "Dual-clutch upshift, instant clean shift with a short exhaust blip, smooth quick rev drop, minimal clunk."
- Status: NOT FOUND for the 812 shift character - inferred. Stock car does it: yes.

### upshift_auto
- Real: NOT FOUND. Auto upshift softer than a paddle shift. Inferred: soft smooth gear change, brief drop in engine tone, quiet and refined.
- Prompt: "Automatic upshift, soft smooth gear change, brief drop in engine tone, quiet and refined, minimal exhaust crackle."
- Status: NOT FOUND - inferred. Stock car does it: yes.

### downshift_blip
- Real: NOT FOUND for the 812 blip. A FerrariChat owner notes a burble on downshift with valves open; a blip gives a sharp rising burst on the gear change.
- Prompt: "Downshift throttle blip, sharp rising V12 burst on the gear change, crisp exhaust bang and quick rev match."
- Status: partly found (burble on downshift, aftermarket). Stock car does it: yes (auto blip).

### downshift_noblip
- Real: downshift without a blip. The DCT clunk on downshift is reported on other Ferraris (F12, anecdote); owners say a normal downshift should not clunk.
- Prompt: "Downshift with no throttle blip, steady engine tone, mild exhaust burble on the gear change, smooth and quiet."
- Status: NOT FOUND for the 812 - inferred; F12 clunk anecdote not transferred. Stock car does it: yes.

### shift_pop
- Real: an exhaust pop on the shift with the valves open in Sport (Fabio exhaust owner). Stock 812 pop on shift not sourced.
- Prompt: "Sharp exhaust pop on upshift, crisp bang as the gear changes at high revs, short and loud."
- Status: partly found (aftermarket owner report). Stock car does it: not documented.

### gear_engage
- Real: NOT FOUND for the 812. A DCT engagement is a short mechanical clunk and clutch lock. The F12 owner clunk anecdote is not the 812.
- Prompt: "Gear engaging with a short firm mechanical clunk and clutch lock, quick thunk, dual-clutch precision."
- Status: NOT FOUND - inferred. Stock car does it: yes (softly).

### clutch
- Real: NOT FOUND for the 812. Inferred: light clicking slip and lock of the dual clutches, soft hydraulic whirr.
- Prompt: "Dual-clutch engagement, brief clicking slip and lock, soft hydraulic whirr, clean and light."
- Status: NOT FOUND - inferred. Stock car does it: yes.

### gear_whine
- Real: NOT FOUND. Inferred: faint high-pitched gearbox whine at cruising speed.
- Prompt: "Light gearbox whine at cruising speed, faint high-pitched mechanical hum, even and steady, quiet."
- Status: NOT FOUND - inferred. Stock car does it: likely faint.

### reverse_whine
- Real: NOT FOUND. Inferred: faint high-pitched whirr in reverse.
- Prompt: "Reverse gear whine, faint high-pitched mechanical whirr from the gearbox, quiet steady tone."
- Status: NOT FOUND - inferred. Stock car does it: likely faint.

### diff_hum
- Real: NOT FOUND. Inferred: low steady differential hum at cruising speed, rising slightly with road speed.
- Prompt: "Differential hum at cruising speed, low steady mechanical drone, soft and even, rising slightly with speed."
- Status: NOT FOUND - inferred. Stock car does it: likely faint.

### grind
- Real: NOT FOUND. Inferred: harsh mechanical scrape from gears, only in a fault. Not a normal stock sound.
- Prompt: "Harsh grinding mechanical scrape from gears, rough metallic grind, short and unpleasant, fault sound."
- Status: NOT FOUND - inferred. Stock car does it: no (fault only).

### intake_roar
- Real: the induction rush is the sound best heard inside the car. Owners say much of the cabin sound is intake; a FerrariChat owner says the Superfast's intake noise outside the car is louder than the GTS (anecdote). Intake rises with revs.
- Prompt: "Loud intake induction rush, V12 breathing noise rising with revs, sharp airy whoosh and metallic resonance, cabin-audible."
- Status: partly found (owner qualitative). Stock car does it: yes.

### intake_high
- Real: at high rpm the intake note sharpens toward the top of the range; evo says the intake changes maximised breathing with power peaking at 8,500 rpm, and the sound over the last 3,000 rpm is the highlight.
- Prompt: "High-rpm intake induction, sharp airy metallic rush rising to the top of the range, bright and intense."
- Status: partly found (evo qualitative). Stock car does it: yes.

### throttle_snap
- Real: NOT FOUND for the 812. Inferred: an instant sharp V12 burst from idle with a fast crisp rise.
- Prompt: "Sudden throttle snap, instant sharp V12 burst from idle, fast crisp rise, short and punchy."
- Status: NOT FOUND - inferred. Stock car does it: yes (throttle response).

### valvetrain
- Real: NOT FOUND for the 812. Inferred: light rapid metallic ticking from the valve train at idle and low revs.
- Prompt: "Valvetrain ticking at idle, light rapid metallic tick from camshafts and valves, faint and even."
- Status: NOT FOUND - inferred. Stock car does it: faint, likely.

### rattle
- Real: NOT FOUND. A rattle is not a documented stock trait; inferred as a fault or cold-start sound only.
- Prompt: "Light mechanical rattle at idle, soft metallic clatter from the engine top, quiet and brief."
- Status: NOT FOUND - inferred. Stock car does it: no (fault only).

### cooling_fan
- Real: NOT FOUND. Inferred: fan spin-up as a steady low whirr with rising airflow hum.
- Prompt: "Cooling fan spinning up, steady low whirr with rising airflow hum, soft and even."
- Status: NOT FOUND - inferred. Stock car does it: yes (electric fan).

### tick_down
- Real: NOT FOUND. Inferred: soft fading metallic ticks as the V12 cools after a drive.
- Prompt: "Engine tick down as the V12 cools, soft fading metallic ticks, slow and sparse."
- Status: NOT FOUND - inferred. Stock car does it: yes (faint).

### exterior_front
- Real: outside the car, the quad-tip exhaust and induction sound are loud and bright at high revs; the stock note is described as rich and full (Ferrari, via The Manual). The straight-piped version is very loud (Supercar Blog); stock is much quieter.
- Prompt: "Exterior front view V12 exhaust sound, loud crisp high-revving tone from the quad tips, metallic and bright."
- Status: partly found (qualitative; no dB for stock). Stock car does it: yes.

### interior_wot
- Real: cabin at wide-open throttle: induction rush is the loudest part; the exhaust is less loud inside. Owners say valves open at low rpm improve cabin sound.
- Prompt: "Interior wide-open throttle V12, cabin-filtered induction rush and intake whoosh, loud high-revving metallic pull."
- Status: partly found (owner qualitative). Stock car does it: yes.

### distant
- Real: NOT FOUND for the 812 distant sound. Inferred: muffled, low-passed high-revving tone from afar; the stock note is less loud than aftermarket setups.
- Prompt: "Distant V12 sound fading, muffled high-revving exhaust tone from afar, softened and low-passed."
- Status: NOT FOUND - inferred. Stock car does it: yes.

### flyby
- Real: a fly-by gives the loudest high-rpm note as it passes: rising, then fading. A video of a 812 GTS at 214 mph is described by Supercars.net; the Superfast's Autobahn run is covered by Motor1 (206 mph). No dB for the stock car.
- Prompt: "Fast flyby V12 at high revs, loud crisp exhaust rising then fading as it passes, metallic and sharp."
- Status: partly found (video descriptions only). Stock car does it: yes.

---

## What makes the F140GA sound uniquely Ferrari

Added 2026-11-25 at Nafis's request (via the Exhaust Modification session). Sourcing is thin: most of this is reviewer and owner impression, plus Ferrari marketing. No harmonic analysis or measured comparison was found.

Tone and build
- Reviewers agree the character is the top end: evo says the sound over the last 3,000 rpm has to be heard to be believed, and it gets better the higher the car revs toward 8,900 rpm (evo, Top Gear 2017). The V12 is naturally aspirated, so there is no turbo layer over the note.
- Ferrari's own line is that the exhaust was engineered to amplify the V12's sound, and the open-top GTS and Competizione get more volume (Ferrari materials, marketing).
- SlashGear and a Ferrari-adjacent blog credit the crankshaft, the high-rpm operation, symmetrical banking and equal-length exhaust tuning. These are general engineering explanations, not measured on the 812 (not authoritative).
- Harmonics and the intake resonator: NOT FOUND for the Superfast. Inferred: a clean, high, even tone with a bright overtone rising with rpm, rather than a deep low thump.

How it builds to 8,900 rpm
- Valves closed low, then open at mid rpm; owner reports put the opening between about 2,500-4,500 rpm, so the note brightens in steps (anecdote).
- Peak power at 8,500 rpm (evo); the limiter at 8,900 rpm (Top Gear). A soft limiter intrusion around 8,600 rpm is an owner report (anecdote).
- Owners describe a buzzing overtone around 4,800 rpm (FerrariChat thread title only).

Intake vs exhaust balance
- Inside the cabin the intake is the louder source; owners say much of the cabin sound is induction, not exhaust.
- A FerrariChat owner says the Superfast's induction noise outside the car is louder than the GTS's, which fits a stronger intake voice on the 812 (anecdote).
- Outside, the exhaust leads, with the quad tips and open valves shaping the note.

Comparison with other V12s
- Ferrari F12 (predecessor): owners and press treat the 812 as the sharper, higher-revving of the two. No sound-level comparison was found, so this is a qualitative judgement only.
- Ferrari 12Cilindri (successor, not the same car): Ferrari tuned it for a more mellifluous tone, per a Goodwood review. A FerrariChat post cites 72 dB for the Cilindri vs 91 dB for the Superfast; these figures are unverified forum claims.
- Lamborghini Aventador SVJ V12: NOT FOUND. No sound comparison was located in this session.
- Aston Martin V12: NOT FOUND for sound. One forum commenter says Ferrari V12s beat Aston V12s in past comparison tests, with no sound data (anecdote).
- Mercedes or Pagani V12: NOT FOUND. Not searched in this pass.

Prompt phrases for the unique Ferrari character
1. "Naturally aspirated Ferrari V12 climbing smoothly, clean high metallic tone brightening steadily toward the top of the range, refined and urgent."
2. "Italian twelve-cylinder top end, sharp high-pitched exhaust layered over a bright induction rush, rising to a hard metallic redline."
3. "Ferrari V12 pulling from mid revs, valves opening with a fuller richer tone, then a crisp high-revving climb to nine thousand rpm."
4. "Cabin-filtered V12 intake rush dominating the note, airy metallic breathing rising with revs, distinct from a deep exhaust thump."
5. "Refined but intense Ferrari V12 at highway cruise, smooth even hum with a bright overtone waiting for the throttle to open up."

## Open gaps

- Idle rpm NOT FOUND in any source. Next step: a measured test, or a dealer/owner who has checked the tach at idle.
- Valve opening rpm is anecdote only (2,500 vs 4,500 vs about 3,000). Next step: Ferrari service data or a logged owner test.
- No measured audio or dB data for the stock Superfast. Next step: YouTube onboard and start-up videos (not opened here; titles and descriptions only).
- Most shift, gearbox, mechanical and intake clips: NOT FOUND for the 812. Use the inferred prompts with care and check against any real recording.

## Sources

- evo, engine, transmission and technical highlights (power 8,500 rpm, intake, sound over last 3,000 rpm): https://www.evo.co.uk/ferrari/812-superfast/engine-transmission-and-technical-highlights
- evo, Superfast review: https://evo.co.uk/ferrari/19541/ferrari-812-superfast-review-can-the-car-deliver-what-the-name-promises (search result, snippet only)
- Top Gear, 812 Superfast review (2017, Chris Harris; 8,900 rpm limiter in third): https://www.topgear.com/car-news/big-reads/ferrari-812-superfast-review-789bhp-gt-driven (search snippet)
- Top Gear, 812 GTS idle description: https://www.topgear.com/car-news/supercars/loud-noises-a-night-ferrari-812-gts (search snippet)
- Motor1, Superfast 206 mph autobahn run: https://www.motor1.com/news/698373/ferrari-812-superfast-autobhan/ (search snippet)
- Goodwood, Novitec 812 GTS video (start-up loudness): https://www.goodwood.com/grr/road/news/video-novitecs-812-gts-is-extreme-v12-surround-sound/ (search snippet)
- ANA&CARS, Superfast POV drive on YouTube (not opened): https://www.supercars.net/blog/?p=889784
- Carscoops, Fabspeed X-pipe and sport catalytic converters: https://www.carscoops.com/?p=2234447 (search snippet)
- The Manual, Ferrari stock description: https://themanual.com/auto/ferrari-812-superfast-review (search snippet)
- Parkers, 812 engine page: https://parkers.co.uk/ferrari/812-superfast/review/engines (search snippet)
- FerrariChat, valve opening 4,500 vs 2,500 rpm and intake louder than GTS: https://www.ferrarichat.com/forum/posts/150035959 (search snippet; exact post not confirmed)
- FerrariChat, valve opening above 3,000 rpm in wet mode and solenoid 12 V logic: https://www.ferrarichat.com/forum/posts/148493072 (search snippet)
- FerrariChat, "812SF buzzing sound at ~4800rpm" (title only): https://www.ferrarichat.com/forum/posts/147201030
- FerrariChat, stock makes no pops; tune adds pops; Fabio exhaust valves-open pop and burble: https://www.ferrarichat.com/forum/posts/150220205 and https://www.ferrarichat.com/forum/threads/fabio-exhaust-owners-thread.636546/page-19 (search snippets)
- FerrariChat, overrun pops mechanism and catalytic converter warning: https://www.ferrarichat.com/forum/threads/812-exhaust-valve-controller.596868 (search snippet)
- FerrariChat, DCT clunk on downshift (F12 owner, not 812): https://www.ferrarichat.com/forum/threads/for-those-with-f12-experiance.576842 (search snippet)
- FerrariChat, Superfast vs GPF-equipped GTS sound comparison: https://www.ferrarichat.com/forum/threads/options-to-improve-812-gts-sound.700687 (search snippet)
- FerrariChat, cabin V12 noise (F12 example): https://www.ferrarichat.com/forum/posts/147131456 (search snippet)
- Supercar Comparisons, 812 vs SVJ cold start: https://supercarcomparisons.com/ferrari-812-vs-svj-cold-start/ (from existing notes)
- Supercar Blog, straight-piped 812: https://www.thesupercarblog.com/straight-piped-ferrari-812-superfast-exhaust-sound/ (from existing notes)
- Scuderia Car Parts, Novitec 812 (vendor): https://www.scuderiacarparts.com/blog/novitec-ferrari-812-superfast/ (from existing notes)
- Existing research: docs/audio/research/Ferrara812.md (not repeated here)
- Motor1, 812 Superfast vs F12tdf comparison: https://www.motor1.com/news/136408/ferrari-812-superfast-f12tdf-comparison/ (search snippet)
- FerrariChat, 12Cilindri vs 812 noise figures (forum claims, unverified): https://www.ferrarichat.com/forum/posts/149636033 (search snippet)
- Goodwood, 12Cilindri 2024 first drive (tone tuned to be more mellifluous): https://www.goodwood.com/grr/car-reviews/ferrari/ferrari-12cilindri-2024-review--first-drive/ (search snippet)
- SlashGear, what makes Ferrari engines sound good (general engineering): https://www.slashgear.com/1730862/ferrari-sound-engine-design-explained (search snippet)
