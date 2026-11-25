"""Mix-engineer pass for one car's v3 takes, then its rpm ladder (plain Python: pedalboard,
pyloudnorm, scipy, numpy).

Input:  audio-raw/elevenlabs/v3/<Car>/<clip>__<n>.mp3
Output: audio-raw/elevenlabs/v3/<Car>/out/<clip>__<n>.mp3      every take, mixed
        audio-raw/elevenlabs/v3/<Car>/out/ladder/<point>.mp3    rpm points for the game
        audio-raw/elevenlabs/v3/<Car>/out/report.json           measurements, the chain applied, the pick
        audio-raw/elevenlabs/v3/<Car>/out/ladder/ladder.json

The chain follows the mix-engineer skill (Phantom's own processing library is Pedalboard; its
analysis library doesn't build on Windows, so the measuring is done here with scipy/pyloudnorm):
  1. Measure first: integrated / momentary loudness, true peak, crest factor, clipping, a
     smoothed spectrum, and narrow resonances standing out of it.
  2. Mono sum (3D emitters are points), DC out, high-pass per sound type (rumble below what the
     layer contributes).
  3. Cut before boost: up to 3 narrow peak cuts (Q 6-8, at most -6 dB) on measured resonances
     (narrow, 9+ dB above the 1/3-octave trend) that are not the engine's own firing orders; a wide -2..-4 dB cut at 2-5 kHz when the
     take is harsh against its 200 Hz-1 kHz body; a wide cut at ~300 Hz when 220-400 Hz bulges 4+ dB above its neighbours.
  4. Dynamics: loops whose crest factor is over 15 dB get gentle 2:1 compression (slow attack,
     transients kept); one-shots are never compressed.
  5. Depth by perspective: everything is dry (the game adds distance and space) except the
     perspective clips: cabin = low-pass + low shelf (boom), distant = band-limited + room
     reverb + 6 dB down.
  6. Loops get an equal-power seam; one-shots are trimmed to the first transient and faded.
  7. Loudness: loops -18 LUFS (off-load -4 dB, cruise -2 dB, detail layers -24 LUFS); one-shots
     -18 LUFS momentary max; everything under -1 dBTP (4x oversampled true peak).

rpm ladder: ElevenLabs ignores the rpm in a prompt (every Stallion take pulsed ~1,700 rpm), so each
rpm point chains the three steadiest takes of its family, each moved to the car's firing frequency
at that rpm, max 12 s. Pulse readings are octave-aligned per family. The firing rate is changed
mostly by TD-PSOLA (pulses closer together, resonances unchanged, as on a real engine) and a
35% share by resampling (the natural brightening with rpm), so idle doesn't turn into a ship's
diesel and redline doesn't turn into a chipmunk.

Run: python tools/audio/mix_v3.py <Car>
"""

import glob
import json
import os
import sys

import numpy as np
import pyloudnorm as pyln
from pedalboard import (Compressor, HighpassFilter, LowpassFilter, LowShelfFilter, Pedalboard,
                        PeakFilter, Reverb)
from pedalboard.io import AudioFile
from scipy.ndimage import median_filter, uniform_filter1d
from scipy.signal import find_peaks, istft, resample_poly, stft, welch

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import car_specs  # noqa: E402

LOOP_LUFS = -18.0
DETAIL_LUFS = -24.0
ONESHOT_LUFS = -18.0
TP_LIMIT = -1.0
FAMILY_TRIM = {"off": -4.0, "cruise": -2.0, "idle": -2.0}
DETAIL = {"valvetrain", "cooling_fan", "tick_down", "gear_whine", "reverse_whine", "boost_hiss",
          "sc_whine_low", "sc_whine_high", "motor_whine", "clutch", "throttle_snap"}
HPF = {"gear_whine": 120, "reverse_whine": 120, "boost_hiss": 150, "blowoff": 120, "flutter": 100,
       "spool": 150, "wastegate": 100, "sc_whine_low": 100, "sc_whine_high": 150, "valvetrain": 150,
       "cooling_fan": 60, "tick_down": 200, "clutch": 60, "throttle_snap": 80, "intake_roar": 40,
       "motor_whine": 80}
MAX_LADDER_SECS = 12
# Per-car voice, from review. Applied to the engine's own voice only (not whines, fans, ticks,
# turbo hardware). low = low shelf dB at 110 Hz (chest), growl = broad peak dB at 700 Hz (the
# bark / snarl), drive = parallel tanh saturation blend 0..1 (aggression without phase smear).
CHARACTER = {
    "Stallion": {"low": 2.5, "growl": 2.0, "drive": 0.20,
                 "why": "Nafis 2026-11-16: should sound like a real mustang horse / an aggressive lion"},
}
NOT_ENGINE_VOICE = {"starter_crank", "spool", "blowoff", "flutter", "wastegate", "intake_roar", "gear_whine",
                    "reverse_whine", "valvetrain", "cooling_fan", "tick_down", "clutch", "throttle_snap",
                    "boost_hiss", "sc_whine_low", "sc_whine_high", "motor_whine", "regen"}


def db(x):
    return 20 * np.log10(np.maximum(x, 1e-12))


def load(path):
    with AudioFile(path) as f:
        a = f.read(f.frames)
        rate = int(f.samplerate)
    return a.mean(axis=0).astype(np.float32), rate


def save(x, rate, path):
    with AudioFile(path, "w", rate, 1, quality=192) as f:
        f.write(x.reshape(1, -1).astype(np.float32))


def true_peak_db(x):
    return float(db(np.abs(resample_poly(x, 4, 1)).max()))


def momentary_max(meter, x, rate):
    win, hop = int(0.4 * rate), int(0.1 * rate)
    if len(x) < win:
        x = np.pad(x, (0, win - len(x)))
    best = -120.0
    for i in range(0, len(x) - win + 1, hop):
        seg = x[i : i + win]
        if np.abs(seg).max() < 1e-5:
            continue
        try:
            best = max(best, meter.integrated_loudness(seg))
        except ValueError:
            pass
    return best


def spectrum(x, rate):
    f, p = welch(x, rate, nperseg=min(4096, len(x)), noverlap=min(4096, len(x)) * 3 // 4)
    s = 10 * np.log10(np.maximum(p, 1e-20))
    # 1/3-octave smoothing in log frequency
    sm = np.empty_like(s)
    for i, fi in enumerate(f):
        lo, hi = fi / 2 ** (1 / 6), fi * 2 ** (1 / 6)
        m = (f >= lo) & (f <= hi)
        sm[i] = s[m].mean() if m.any() else s[i]
    return f, s, sm


def band(f, s, lo, hi):
    m = (f >= lo) & (f < hi)
    return float(10 * np.log10(np.mean(10 ** (s[m] / 10)) + 1e-20))


def pulse_hz(x, rate, cyl):
    """Firing (pulse) rate of an engine take: autocorrelation over the firing rates this engine
    has between 900 and 4,500 rpm, with an octave check (a period whose half also correlates
    almost as well is really the half), else the strongest spectral peak in that band."""
    lo_hz, hi_hz = 900 / 60 * cyl / 2, 4500 / 60 * cyl / 2
    seg = x[: rate * 3] - x[: rate * 3].mean()
    spec = np.fft.rfft(seg, 2 * len(seg))
    ac = np.fft.irfft(spec * np.conj(spec))[: len(seg)]
    ac /= ac[0] + 1e-9
    lo, hi = int(rate / hi_hz), int(rate / lo_hz)
    lag = lo + int(np.argmax(ac[lo:hi]))
    while lag // 2 >= lo:
        h = lag // 2
        h = h - 2 + int(np.argmax(ac[h - 2 : h + 3]))
        if ac[h] < 0.85 * ac[lag]:
            break
        lag = h
    if ac[lag] > 0.45:
        return rate / lag
    sp = np.abs(np.fft.rfft(seg * np.hanning(len(seg))))
    f = np.fft.rfftfreq(len(seg), 1 / rate)
    m = (f >= lo_hz) & (f <= hi_hz)
    return float(f[m][np.argmax(sp[m])])


def seamless(x, rate, fade=0.25):
    n = min(int(fade * rate), len(x) // 4)
    t = np.linspace(0, 1, n, dtype=np.float32)
    body = x[n:].copy()
    body[-n:] = body[-n:] * np.cos(t * np.pi / 2) + x[:n] * np.sin(t * np.pi / 2)
    return body


def oneshot_trim(x, rate):
    env = np.abs(x)
    idx = np.nonzero(env > 0.02 * env.max())[0]
    if len(idx) == 0:
        return x
    start = max(0, idx[0] - int(0.004 * rate))
    end = min(len(x), idx[-1] + int(0.05 * rate))
    y = x[start:end].copy()
    fi, fo = int(0.002 * rate), min(int(0.04 * rate), len(y) // 4)
    y[:fi] *= np.linspace(0, 1, fi)
    y[-fo:] *= np.linspace(1, 0, fo)
    return y


def frames(x, rate, frame=0.05):
    n = int(frame * rate)
    freqs = np.fft.rfftfreq(n, 1 / rate)
    win = np.hanning(n)
    rms, cent = [], []
    for i in range(len(x) // n):
        seg = x[i * n : (i + 1) * n]
        rms.append(float(np.sqrt(np.mean(seg**2))))
        mag = np.abs(np.fft.rfft(seg * win))
        cent.append(float((freqs * mag).sum() / (mag.sum() + 1e-9)))
    return np.array(rms), np.array(cent)


def level(x, rate, meter, loop, target):
    """Loudness-normalise, then hold true peak under TP_LIMIT."""
    try:
        cur = meter.integrated_loudness(x) if loop else momentary_max(meter, x, rate)
    except ValueError:
        cur = -120.0
    if cur > -70:
        x = x * 10 ** ((target - cur) / 20)
    tp = true_peak_db(x)
    if tp > TP_LIMIT:
        # soft-knee peak limiting: compress only the top, then a final trim
        x = Pedalboard([Compressor(threshold_db=TP_LIMIT - 4, ratio=8, attack_ms=0.5, release_ms=60)])(
            x.reshape(1, -1), rate)[0]
        tp = true_peak_db(x)
        if tp > TP_LIMIT:
            x = x * 10 ** ((TP_LIMIT - 0.1 - tp) / 20)
    return x.astype(np.float32)


DETONE_FMIN = 500.0
ENGINE_LOOPS = ("on", "off", "cruise", "idle")


def detone(x, rate, f0=None, fmin=DETONE_FMIN):
    """Remove synthetic whistles ("UFO" tones) from an engine take. Above `fmin`, a bin that
    stands 4+ dB over its neighbourhood for ~0.15 s is pulled down to the neighbourhood, unless
    (below 3 kHz, where the engine's orders are still separate lines) it sits on the engine's
    half-order grid (f0 / 2): those lines are the engine. Above 3 kHz a real engine is broadband,
    so any lasting tone goes. Returns the cleaned signal and the share of energy above fmin removed."""
    n = 2048
    f, _, z = stft(x, rate, nperseg=n, noverlap=n * 3 // 4)
    mag = np.abs(z)
    db_ = 20 * np.log10(mag + 1e-9)
    env = median_filter(db_, size=(25, 1), mode="nearest")  # ~0.5 kHz wide at 2048/44.1k
    excess = uniform_filter1d(db_ - env, size=7, axis=1)  # must persist ~0.15 s
    keep = np.zeros(len(f), bool)
    if f0:
        grid = f0 / 2
        keep = (np.abs(f - np.round(f / grid) * grid) < 15.0) & (f < 3000)
    hit = (excess > 4.0) & (f[:, None] >= fmin) & ~keep[:, None]
    gain = np.ones_like(mag)
    gain[hit] = 10 ** (-(db_[hit] - env[hit] - 1.0) / 20)
    gain = np.minimum(gain, 1.0)
    above = f >= fmin
    removed = 1 - float(np.sum((mag * gain)[above] ** 2) / (np.sum(mag[above] ** 2) + 1e-12))
    _, y = istft(z * gain, rate, nperseg=n, noverlap=n * 3 // 4)
    return y[: len(x)].astype(np.float32), removed


def mix_take(x, rate, clip, loop, spec, meter, surgical=True, native=False):
    """Returns the mixed signal and a dict of what was measured and done."""
    head = clip.split("_")[0]
    rpm_family = head in ("on", "off", "cruise", "idle") or clip in ("cold_idle", "idle_lope", "drone")
    m = {}
    x = x - x.mean()
    m["clip"] = round(float(np.mean(np.abs(x) > 0.99)), 4)
    detoned = None
    fund = pulse_hz(x, rate, spec["cyl"]) if rpm_family else None
    if native:
        surgical = False  # native band loop: its peaks are the engine's overtones
    elif loop and (head in ENGINE_LOOPS or clip in ("idle_lope", "cold_idle")):
        x, d1 = detone(x, rate, fund)
        x, d2 = detone(x, rate, fund)  # second pass: the neighbourhood is no longer lifted by the tones
        detoned = 1 - (1 - d1) * (1 - d2)
    rms = np.sqrt(np.mean(x**2)) + 1e-12
    m["crestIn"] = round(float(db(np.abs(x).max() / rms)), 1)
    chain = [HighpassFilter(cutoff_frequency_hz=HPF.get(clip, 25))]
    acts = [f"HPF {HPF.get(clip, 25)} Hz"]
    if detoned is not None and detoned > 0.005:
        acts.append(f"whistle removal {detoned * 100:.0f}% of energy above 500 Hz")

    f, s, sm = spectrum(x, rate)
    resid = s - sm
    lo, hi = 150, min(9000, rate / 2 - 500)
    sel = (f >= lo) & (f <= hi)
    idx = np.nonzero(sel)[0]
    peaks, props = find_peaks(resid[idx], height=9.0, prominence=7.0, width=(None, 6))
    if not surgical:  # band takes: their narrow peaks are the engine's own overtones
        peaks, props = peaks[:0], {"peak_heights": np.array([])}
    cuts = []
    for k in np.argsort(props["peak_heights"])[::-1]:
        fc = float(f[idx][peaks[k]])
        if fund:  # keep the engine's own firing harmonics; they are the note
            h = fc / (fund / 2)  # half orders too: they are part of the firing pattern
            if abs(h - round(h)) * fund / 2 < max(6.0, 0.02 * fc):
                continue
        if any(abs(np.log2(fc / c)) < 1 / 6 for c, _ in cuts):
            continue
        gain = -min(6.0, float(props["peak_heights"][k]) - 6.0)
        cuts.append((fc, gain))
        if len(cuts) == 3:
            break
    for fc, g in cuts:
        q = 8.0 if fc > 1000 else 6.0
        chain.append(PeakFilter(cutoff_frequency_hz=fc, gain_db=g, q=q))
        acts.append(f"{g:+.1f} dB @ {fc/1000:.2f} kHz Q{q:.0f}")
    body = band(f, s, 200, 1000)
    harsh = band(f, s, 2000, 5000) - body
    mud = band(f, s, 220, 400) - (band(f, s, 110, 220) + band(f, s, 400, 800)) / 2
    m["harsh"] = round(harsh, 1)
    m["mud"] = round(mud, 1)
    if harsh > -6 and clip not in ("boost_hiss", "blowoff", "flutter", "wastegate", "spool", "valvetrain", "tick_down"):
        g = -min(4.0, 2.0 + (harsh + 6) / 3)
        chain.append(PeakFilter(cutoff_frequency_hz=3500, gain_db=g, q=1.0))
        acts.append(f"de-harsh {g:+.1f} dB @ 3.5 kHz")
    if mud > 4:
        chain.append(PeakFilter(cutoff_frequency_hz=300, gain_db=-2.0, q=1.4))
        acts.append("de-mud -2 dB @ 300 Hz")
    if loop and m["crestIn"] > 15:
        chain.append(Compressor(threshold_db=float(db(rms)) + 6, ratio=2, attack_ms=30, release_ms=200))
        acts.append("comp 2:1")
    if clip == "interior_wot":
        chain += [LowpassFilter(cutoff_frequency_hz=2800), LowShelfFilter(cutoff_frequency_hz=110, gain_db=3.0, q=0.7)]
        acts.append("cabin: LPF 2.8 kHz, +3 dB shelf 110 Hz")
    if clip == "distant":
        chain += [HighpassFilter(cutoff_frequency_hz=180), LowpassFilter(cutoff_frequency_hz=4000),
                  Reverb(room_size=0.55, damping=0.6, wet_level=0.22, dry_level=0.85, width=0.0)]
        acts.append("far: band 180 Hz-4 kHz, room 22% wet")
    ch = CHARACTER.get(spec["id"])
    if ch and clip not in NOT_ENGINE_VOICE:
        chain += [LowShelfFilter(cutoff_frequency_hz=110, gain_db=ch["low"], q=0.7),
                  PeakFilter(cutoff_frequency_hz=700, gain_db=ch["growl"], q=0.9)]
        acts.append(f"character: +{ch['low']} dB chest, +{ch['growl']} dB snarl, {int(ch['drive'] * 100)}% drive")
    y = Pedalboard(chain)(x.reshape(1, -1), rate)[0]
    if ch and clip not in NOT_ENGINE_VOICE and ch["drive"] > 0:
        pk = np.abs(y).max() + 1e-9
        sat = np.tanh(4.0 * y / pk) / np.tanh(4.0) * pk
        y = ((1 - ch["drive"]) * y + ch["drive"] * sat).astype(np.float32)

    if loop:
        y = seamless(y, rate)
        target = DETAIL_LUFS if clip in DETAIL else LOOP_LUFS + FAMILY_TRIM.get(head, 0.0)
    else:
        y = oneshot_trim(y, rate)
        target = DETAIL_LUFS if clip in DETAIL else ONESHOT_LUFS
    if clip == "distant":
        target -= 6
    y = level(y, rate, meter, loop, target)
    m["lufsTarget"] = target
    m["truePeak"] = round(true_peak_db(y), 2)
    m["chain"] = acts
    if fund:
        m["pulseHz"] = round(fund, 1)
    return y, m


TIMBRE_SHARE = 0.35  # share of the rpm change (in log terms) done by resampling; the rest by PSOLA


def psola(x, period, ratio):
    """Change the firing rate of a quasi-periodic engine signal by `ratio` while keeping its
    length and its resonances (TD-PSOLA with a constant period: Hann grains two periods long
    taken every `period` samples, laid down every `period / ratio`)."""
    p0 = max(4, int(round(period)))
    p1 = p0 / ratio
    win = np.hanning(2 * p0).astype(np.float32)
    out = np.zeros(len(x) + 2 * p0, np.float32)
    norm = np.zeros_like(out)
    t = float(p0)
    while t < len(x) - p0:
        src = int(round(t / p0)) * p0  # nearest analysis mark
        src = min(max(src, p0), len(x) - p0)
        g = x[src - p0 : src + p0] * win
        d = int(round(t))
        out[d - p0 : d + p0] += g
        norm[d - p0 : d + p0] += win
        t += p1
    norm[norm < 1e-3] = 1.0
    return (out / norm)[: len(x)]


def repitch(x, rate, hz, ratio):
    """Firing rate x ratio: most of it by PSOLA (resonances stay put, as on a real engine), the
    rest by resampling (the natural brightening with rpm)."""
    rr = ratio**TIMBRE_SHARE
    y = psola(x, rate / hz, ratio / rr)
    return resample(y, rr)


def comb_f0(x, rate, lo, hi, fmax=3000.0):
    """Firing rate by harmonic comb: the f0 in [lo, hi) whose overtone series (k * f0 up to
    fmax) stands highest over the 1/3-octave-smoothed spectrum. Returns (f0, contrast in dB);
    contrast under ~7 dB means the take is mostly broadband roar with no reliable pitch."""
    f, p = welch(x, rate, nperseg=min(len(x), 32768))
    lvl = 10 * np.log10(p + 1e-20)
    sm = np.array([lvl[(f >= v / 2 ** (1 / 6)) & (f <= v * 2 ** (1 / 6))].mean() if v > 0 else lvl[0] for v in f])
    w = lvl - sm
    cands = np.arange(lo, hi, 0.5)
    scores = []
    for f0 in cands:
        idx = np.searchsorted(f, np.arange(1, int(fmax / f0) + 1) * f0)
        scores.append(w[idx[idx < len(f)]].mean())
    scores = np.array(scores)
    k = int(np.argmax(scores))
    return float(cands[k]), float(scores[k] - np.median(scores))


BAND_NUDGE = (0.83, 1.2)  # largest pitch correction a band take may get (no stretching)


def band_ladder(spec, out, meter_rate_cache):
    """rpm points from takes generated natively in each rpm band (docs/audio/bands/<Car>.json),
    instead of stretching low-rpm takes. A take's pitch is nudged toward the point only when
    its firing series is clear (contrast >= 7 dB) and the fix is small (BAND_NUDGE); broadband
    roar is left as recorded. Three takes per point, crossfaded, seamless, levelled."""
    car = spec["id"]
    cfg_path = os.path.join(ROOT, "docs", "audio", "bands", f"{car}.json")
    if not os.path.exists(cfg_path):
        return None
    cfg = json.load(open(cfg_path, encoding="utf-8"))
    if "points" not in cfg:  # a bands file with only "layers" (e.g. Ferrara812): no native ladder
        return None
    src = os.path.join(ROOT, "audio-raw", "elevenlabs", "v3", car, "band")
    lad = os.path.join(out, "ladder")
    per_rpm = spec["cyl"] / 2 / 60
    info = {}
    for name, pt in cfg["points"].items():
        target = pt["rpm"] * per_rpm
        lo, hi = target / 1.3, target * 1.3
        parts, used = [], []
        for take in pt["takes"]:
            x, rate = load(os.path.join(src, take + ".mp3"))
            meter = pyln.Meter(rate)
            y, m = mix_take(x, rate, "band", True, spec, meter, surgical=False)
            f0, contrast = comb_f0(y, rate, lo, hi)
            ratio = target / f0
            nudged = contrast >= 7 and BAND_NUDGE[0] <= ratio <= BAND_NUDGE[1]
            if nudged:
                y = resample(y, ratio)
            parts.append(y)
            used.append({"take": take, "f0": round(f0, 1), "contrast": round(contrast, 1),
                         "ratio": round(ratio, 2) if nudged else 1.0})
        z = xfade_chain(parts, rate)[: int(MAX_LADDER_SECS * rate)]
        z = seamless(z, rate, 0.12)
        fam = name.split("_")[0]
        z = level(z, rate, pyln.Meter(rate), True, LOOP_LUFS + FAMILY_TRIM.get(fam, 0.0))
        save(z, rate, os.path.join(lad, name + ".mp3"))
        info[name] = {"rpm": pt["rpm"], "firingHz": round(target, 1), "secs": round(len(z) / rate, 2),
                      "from": used, "native": True}
    return info


V4_BANDS = {k for k, _, _ in car_specs.ON_BANDS + car_specs.OFF_BANDS} | {"cruise", "idle"}
# Default v4 layers (same curves as the approved Fjord). "@clip" = the picked take of that clip,
# "clip*" = every take of it (picked first).
DEFAULT_LAYERS = {
    "A_on": {"mode": "on", "takes": ["on_low*"], "speed": [0.80, 1.60], "gain": [[0, 1.0], [0.5, 0.85], [1, 0.6]],
             "what": "deep foundation: growl and combustion pulses, under everything"},
    "B_on": {"mode": "on", "takes": ["@on_midlow", "@on_midhigh"], "speed": [0.80, 1.35],
             "gain": [[0, 0], [0.2, 0.35], [0.5, 1.0], [1, 0.85]], "what": "mid roar: raw exhaust texture"},
    "C_on": {"mode": "on", "takes": ["@on_high", "@on_redline"], "speed": [0.85, 1.20],
             "gain": [[0, 0], [0.35, 0], [0.65, 0.7], [1, 1.0]], "what": "high-rpm edge: sharp harmonics near redline"},
    "A_off": {"mode": "off", "takes": ["@off_low", "@off_mid"], "speed": [0.80, 1.50],
              "gain": [[0, 1.0], [0.6, 0.8], [1, 0.5]], "what": "coasting burble and engine braking"},
    "C_off": {"mode": "off", "takes": ["off_high*"], "speed": [0.85, 1.20],
              "gain": [[0, 0], [0.3, 0], [0.7, 0.7], [1, 1.0]], "what": "high-rpm overrun with light crackle"},
    "cruise": {"mode": "cruise", "takes": ["cruise*"], "speed": [0.80, 1.50],
               "gain": [[0, 1.0], [0.6, 1.0], [1, 0.7]], "what": "light-throttle drone"},
    "D_mech": {"mode": "all", "takes": ["@intake_roar", "@valvetrain"], "speed": [0.80, 1.30],
               "gain": [[0, 0.12], [1, 0.25]], "what": "intake and mechanical texture, very subtle"},
}


def build_layers(spec, report, cache, out):
    """Continuous engine layers (docs/audio/bands/<Car>.json "layers"): each layer is one loop
    of its takes (band takes, or "@clip" = the reviewed pick of that clip), crossfaded, made
    seamless and levelled to the same loudness; the curves in the file set its gain and
    PlaybackSpeed over the rev range in the game and on the review page."""
    cfg_path = os.path.join(ROOT, "docs", "audio", "bands", f"{spec['id']}.json")
    cfg = json.load(open(cfg_path, encoding="utf-8")) if os.path.exists(cfg_path) else {}
    if "layers" not in cfg:
        if spec["id"] in car_specs.V3_CARS:
            return None
        cfg = {"layers": DEFAULT_LAYERS}
    src = os.path.join(ROOT, "audio-raw", "elevenlabs", "v3", spec["id"], "band")
    dst = os.path.join(out, "layers")
    os.makedirs(dst, exist_ok=True)
    info = {}
    for name, ly in cfg["layers"].items():
        parts = []
        for take in ly["takes"]:
            if take.endswith("*"):  # every take of a clip, the picked one first
                e = report["clips"].get(take[:-1])
                if not e:
                    continue
                names = [e["pick"]] + [t["take"] for t in e["takes"] if t["take"] != e["pick"]]
                for nm in names:
                    y, rate, _ = cache[nm]
                    parts.append(y)
                continue
            if take.startswith("@"):
                e = report["clips"].get(take[1:])
                if not e:
                    continue
                y, rate, _ = cache[e["pick"]]
            elif take in cache:
                y, rate, _ = cache[take]
            else:
                x, rate = load(os.path.join(src, take + ".mp3"))
                y, _ = mix_take(x, rate, "band", True, spec, pyln.Meter(rate), surgical=False)
            parts.append(y)
        if not parts:
            continue
        # One take per layer (the pick, or the first listed): chaining different takes made each
        # loop swap recordings every few seconds, so the engine flipped back and forth as it revved
        # (Nafis, 2026-11-24). A single looped take keeps one steady character per layer.
        parts = parts[:1]
        z = seamless(xfade_chain(parts, rate, fade=0.4)[: int(MAX_LADDER_SECS * rate)], rate, 0.4)
        if ly.get("hpf"):  # a band that must lose its bass (812 valves open: the bass vanishes)
            z = Pedalboard([HighpassFilter(cutoff_frequency_hz=float(ly["hpf"]))])(z.astype(np.float32), rate)
        z = level(z, rate, pyln.Meter(rate), True, LOOP_LUFS)
        save(z, rate, os.path.join(dst, name + ".mp3"))
        info[name] = {k: ly[k] for k in ("mode", "speed", "gain", "what")}
        info[name]["secs"] = round(len(z) / rate, 2)
        info[name]["takes"] = ly["takes"]
    with open(os.path.join(dst, "layers.json"), "w", encoding="utf-8") as f:
        json.dump({"idle": spec["idle"], "red": spec["red"], "layers": info}, f, indent=1)
    return info


def resample(x, ratio):
    if ratio > 1:
        spec = np.fft.rfft(x)
        spec[int(len(spec) / ratio * 0.95) :] = 0
        x = np.fft.irfft(spec, len(x)).astype(np.float32)
    n = int(len(x) / ratio)
    return np.interp(np.arange(n) * ratio, np.arange(len(x)), x).astype(np.float32)


def xfade_chain(parts, rate, fade=0.12):
    out = parts[0]
    for p in parts[1:]:
        m = min(int(fade * rate), len(out) // 3, len(p) // 3)
        t = np.linspace(0, 1, m, dtype=np.float32)
        out = np.concatenate([out[:-m], out[-m:] * np.cos(t * np.pi / 2) + p[:m] * np.sin(t * np.pi / 2), p[m:]])
    return out


def main():
    car = sys.argv[1]
    spec = next(c for c in car_specs.CARS if c["id"] == car)
    clip_list, on, off, cruise = car_specs.car_clips(spec)
    clips = {key: (cat, prompt, secs, loop) for cat, key, prompt, secs, loop in clip_list}
    v4 = car not in car_specs.V3_CARS
    src = os.path.join(ROOT, "audio-raw", "elevenlabs", "v3", car)
    out = os.path.join(src, "out")
    lad = os.path.join(out, "ladder")
    os.makedirs(lad, exist_ok=True)
    report = {"car": car, "name": spec["name"], "real": spec["real"], "engine": spec["engine"], "clips": {}}
    cache = {}
    for path in sorted(glob.glob(os.path.join(src, "*.mp3")) + glob.glob(os.path.join(src, "*.wav"))):
        name = os.path.splitext(os.path.basename(path))[0]
        clip = name.split("__")[0]
        if clip not in clips:
            continue
        cat, prompt, secs, loop = clips[clip]
        x, rate = load(path)
        meter = pyln.Meter(rate)
        y, m = mix_take(x, rate, clip, loop, spec, meter, native=v4 and clip in V4_BANDS)
        m["take"] = name
        m["secs"] = round(len(y) / rate, 2)
        bad = m["clip"] * 200
        if loop:
            rms, cent = frames(y, rate)
            loud = rms > 0.05 * (rms.max() + 1e-9)
            c = cent[loud] if loud.any() else cent
            m["steady"] = round(float(np.std(rms) / (np.mean(rms) + 1e-9) + np.std(c) / (np.mean(c) + 1e-9)), 3)
            k = max(2, len(rms) // 10)
            m["seam"] = round(float(abs(rms[:k].mean() - rms[-k:].mean()) / (rms.mean() + 1e-9)), 3)
            bad += m["steady"] + m["seam"]
        m["score"] = round(float(bad), 3)
        save(y, rate, os.path.join(out, name + ".mp3"))
        cache[name] = (y, rate, m.get("pulseHz"))
        e = report["clips"].setdefault(clip, {"cat": cat, "loop": loop, "prompt": prompt, "takes": []})
        e["takes"].append(m)
    picks_path = os.path.join(ROOT, "docs", "audio", "picks", f"{car}.json")  # review decisions, in git
    chosen_by = json.load(open(picks_path, encoding="utf-8")) if os.path.exists(picks_path) else {"picks": {}}
    for key, e in report["clips"].items():
        e["takes"].sort(key=lambda t: t["take"])
        e["pick"] = min(e["takes"], key=lambda t: t["score"])["take"]
        want = chosen_by["picks"].get(key)
        if want and any(t["take"] == f"{key}__{want}" for t in e["takes"]):
            e["pick"], e["pickBy"] = f"{key}__{want}", chosen_by.get("by", "review")
    with open(os.path.join(out, "report.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=1)

    # rpm ladder
    def pool(prefix):
        keys = [k for k, e in report["clips"].items() if k.split("_")[0] == prefix and e["loop"]]
        if prefix == "idle":
            keys = [k for k in report["clips"] if k in ("idle_lope", "idle")]
        ts = [t for k in keys for t in report["clips"][k]["takes"]]
        # takes chosen in review lead the chains; the rest follow, steadiest first
        chosen = {report["clips"][k]["pick"] for k in keys if report["clips"][k].get("pickBy")}
        return sorted(ts, key=lambda t: (t["take"] not in chosen, t["steady"] + t["seam"]))

    points = [("idle", spec["idle"], "idle")] + [(f"on_{r}", r, "on") for r in on]
    points += [(f"off_{r}", r, "off") for r in off] + [(f"cruise_{r}", r, "cruise") for r in cruise]
    # one octave per family: ElevenLabs' pulse is octave-ambiguous (strong 2nd order), so every
    # take's reading is moved by octaves to sit within half an octave of its family's median
    fam_pulse = {}
    for fam in ("idle", "on", "off", "cruise"):
        hs = [cache[t["take"]][2] or pulse_hz(cache[t["take"]][0], cache[t["take"]][1], spec["cyl"]) for t in pool(fam)]
        if hs:
            fam_pulse[fam] = float(np.median(np.log2(hs)))

    def aligned(hz, fam):
        med = fam_pulse.get(fam)
        if med is None:
            return hz
        return hz * 2 ** round(med - np.log2(hz))

    info = {}
    for i, (name, rpm, fam) in enumerate(points):
        ts = pool(fam)
        if not ts:
            continue
        lead = [t for t in ts if report["clips"][t["take"].split("__")[0]].get("pickBy")
                and report["clips"][t["take"].split("__")[0]]["pick"] == t["take"]]
        pool_ = lead if len(lead) >= 3 else ts
        k = i % len(pool_)
        chosen = (pool_[k:] + pool_[:k])[:3]
        target = car_specs.firing_hz(rpm, spec["cyl"])
        parts, used = [], []
        for t in chosen:
            y, rate, hz = cache[t["take"]]
            hz = aligned(hz or pulse_hz(y, rate, spec["cyl"]), fam)
            ratio = 1.0 if v4 else target / hz  # v4: native recordings, never stretched
            parts.append(repitch(y, rate, hz, ratio))
            used.append({"take": t["take"], "pulseHz": round(hz, 1), "ratio": round(ratio, 2)})
        z = seamless(xfade_chain(parts, rate)[: int(MAX_LADDER_SECS * rate)], rate, 0.12)
        z = level(z, rate, pyln.Meter(rate), True, LOOP_LUFS + FAMILY_TRIM.get(fam, 0.0))
        save(z, rate, os.path.join(lad, name + ".mp3"))
        info[name] = {"rpm": rpm, "firingHz": round(target, 1), "secs": round(len(z) / rate, 2), "from": used}
    native = band_ladder(spec, out, None)
    if native:
        # points the band file defines replace the stretched ones; the rest are dropped so the
        # game only crossfades between natively recorded bands
        info = {k: v for k, v in info.items() if k == "idle"}
        info.update(native)
        for f in glob.glob(os.path.join(lad, "*.mp3")):
            if os.path.splitext(os.path.basename(f))[0] not in info:
                os.remove(f)
    with open(os.path.join(lad, "ladder.json"), "w", encoding="utf-8") as f:
        json.dump(info, f, indent=1)
    layers = build_layers(spec, report, cache, out)
    if layers:
        print(f"{car}: {len(layers)} engine layers built")
    n_eq = sum(1 for e in report["clips"].values() for t in e["takes"] if len(t["chain"]) > 1)
    total = sum(len(e["takes"]) for e in report["clips"].values())
    print(f"{car}: {total} takes mixed ({n_eq} needed EQ beyond the high-pass), {len(info)} rpm points")


main()
