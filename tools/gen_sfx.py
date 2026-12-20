#!/usr/bin/env python3
"""Synthetisiert alle Soundeffekte und Umgebungsgeräusche von Lumora Saga."""
import os, sys, wave, subprocess
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
sys.path.insert(0, os.path.dirname(__file__))

SR = 44100
ROOT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
SFX = os.path.join(ROOT, "sfx")
AMB = os.path.join(ROOT, "amb")
os.makedirs(SFX, exist_ok=True)
os.makedirs(AMB, exist_ok=True)
rng = np.random.default_rng(42)


# ------------------------------------------------------------------ DSP-Grundbausteine
def T(d):
    return np.arange(int(d * SR)) / SR


def noise(d, color="white"):
    n = rng.standard_normal(int(d * SR)).astype(np.float32)
    if color == "pink":
        n = sosfilt(butter(1, 800, "low", fs=SR, output="sos"), n) * 3 + n * 0.3
    elif color == "brown":
        n = np.cumsum(n)
        n = n - sosfilt(butter(1, 20, "low", fs=SR, output="sos"), n)
        n /= np.abs(n).max() + 1e-9
    return n


def osc(freq, d, kind="sine", phase=0.0):
    n = int(d * SR)
    if np.isscalar(freq):
        f = np.full(n, freq, np.float64)
    else:
        f = np.asarray(freq, np.float64)[:n]
        if len(f) < n:
            f = np.concatenate([f, np.full(n - len(f), f[-1])])
    ph = 2 * np.pi * np.cumsum(f) / SR + phase
    if kind == "sine":
        return np.sin(ph)
    if kind == "saw":
        return 2 * ((ph / (2 * np.pi)) % 1.0) - 1
    if kind == "square":
        return np.sign(np.sin(ph))
    if kind == "tri":
        return 2 * np.abs(2 * ((ph / (2 * np.pi)) % 1.0) - 1) - 1


def glide(f0, f1, d, curve="exp"):
    t = np.linspace(0, 1, int(d * SR))
    if curve == "exp":
        return f0 * (f1 / f0) ** t
    return f0 + (f1 - f0) * t


def env(d, a=0.005, decay=0.2, kind="exp", sustain=0.0, release=None):
    t = T(d)
    e = np.minimum(1.0, t / max(a, 1e-4))
    if kind == "exp":
        e *= np.exp(-np.maximum(0, t - a) / max(decay, 1e-4))
    elif kind == "lin":
        e *= np.clip(1 - (t - a) / max(decay, 1e-4), 0, 1)
    elif kind == "bell":
        e = np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2
    if release:
        r = int(release * SR)
        e[-r:] *= np.linspace(1, 0, r)
    return e


def lp(x, f, order=2):
    return sosfilt(butter(order, min(f, SR / 2 - 100), "low", fs=SR, output="sos"), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, "high", fs=SR, output="sos"), x)


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, min(hi, SR / 2 - 100)], "band", fs=SR, output="sos"), x)


def sweep_bp(x, f0, f1, q=4.0):
    """Zeitvariabler Bandpass (State-Variable-Filter) – für Whooshes/Wind."""
    n = len(x)
    f = np.asarray(glide(f0, f1, n / SR)) if np.isscalar(f0) else f0
    out = np.zeros(n)
    low = band = 0.0
    damp = 1.0 / q
    for i in range(n):
        fc = 2 * np.sin(np.pi * min(f[i], SR / 6) / SR)
        high = x[i] - low - damp * band
        band += fc * high
        low += fc * band
        out[i] = band
    return out


def svf_bp_arr(x, farr, q=4.0):
    return sweep_bp(x, np.asarray(farr), None, q)


def pad(x, d):
    n = int(d * SR)
    if len(x) >= n:
        return x[:n]
    return np.concatenate([x, np.zeros(n - len(x))])


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def at(x, delay, total=None):
    z = np.zeros(int(delay * SR))
    y = np.concatenate([z, x])
    return pad(y, total) if total else y


def bell(f, d, partials=((1, 1), (2.76, 0.5), (5.4, 0.25), (8.93, 0.12)), decay=0.5):
    out = np.zeros(int(d * SR))
    for r, a in partials:
        out += a * osc(f * r, d) * env(d, 0.002, decay / (1 + r * 0.3))
    return out


def metal(f, d, decay=0.25, count=6, spread=1.0):
    out = np.zeros(int(d * SR))
    ratios = [1, 1.52, 2.17, 2.83, 3.61, 4.37, 5.2, 6.1][:count]
    for i, r in enumerate(ratios):
        out += (0.8 ** i) * osc(f * r * (1 + rng.uniform(-0.01, 0.01) * spread), d) * env(d, 0.001, decay * (1.2 - i * 0.1))
    return out


def room(x, rt=0.4, wet=0.25):
    n = int(SR * rt * 1.4)
    t = np.arange(n) / SR
    ir = rng.standard_normal(n) * np.exp(-6.9 * t / rt)
    ir = lp(ir, 5000)
    ir[0] = 0
    ir /= np.sqrt((ir ** 2).sum())
    y = fftconvolve(x, ir)[: len(x) + n]
    xp = np.concatenate([x, np.zeros(len(y) - len(x))])
    return xp + y * wet


def formant(src, f1, f2, f3=2600, bw=80):
    return bp(src, f1 - bw, f1 + bw) * 1.0 + bp(src, f2 - bw * 1.5, f2 + bw * 1.5) * 0.6 + bp(src, f3 - bw * 2, f3 + bw * 2) * 0.3


def karplus(f, d, damp=0.996):
    n = int(d * SR)
    p = int(SR / f)
    buf = rng.uniform(-1, 1, p)
    out = np.zeros(n)
    for i in range(n):
        out[i] = buf[i % p]
        buf[i % p] = damp * 0.5 * (buf[i % p] + buf[(i + 1) % p])
    return out


def norm(x, peak=0.89):
    m = np.abs(x).max() + 1e-9
    return x * (peak / m)


def fade(x, fin=0.002, fout=0.02):
    x = x.copy()
    a = int(fin * SR)
    b = int(fout * SR)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def write(name, x, peak=0.89, folder=SFX):
    x = fade(norm(np.asarray(x, np.float64), peak))
    pcm = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    path = os.path.join(folder, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    if folder == SFX:
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis", "-q:a", "5", path[:-4] + ".ogg"], check=True)
        os.remove(path)


# SoundFont-Töne für einige musikalische Effekte
def sf_notes(notes, prog, d, bank=0, vel=100, drums=False):
    import tinysoundfont
    from music_engine import SF2
    syn = tinysoundfont.Synth(samplerate=SR, gain=-3)
    sid = syn.sfload(SF2)
    syn.program_select(0, sid, 128 if drums else bank, prog, drums)
    n = int(d * SR)
    out = np.zeros((n, 2), np.float32)
    evs = sorted([(t0, 1, k, vel) for t0, k, dur in notes] + [(t0 + dur, 0, k, 0) for t0, k, dur in notes])
    pos = 0
    for tm, kind, k, v in evs:
        fr = min(n, int(tm * SR))
        if fr > pos:
            out[pos:fr] = np.frombuffer(syn.generate(fr - pos), np.float32).reshape(-1, 2)
            pos = fr
        syn.noteon(0, k, v) if kind else syn.noteoff(0, k)
    if pos < n:
        out[pos:] = np.frombuffer(syn.generate(n - pos), np.float32).reshape(-1, 2)
    return out.mean(axis=1).astype(np.float64)


# ================================================================== UI
def ui():
    write("ui_click", mix(osc(2200, 0.03) * env(0.03, 0.001, 0.008) * 0.6, hp(noise(0.02), 3000) * env(0.02, 0.0005, 0.004) * 0.5, osc(1100, 0.05) * env(0.05, 0.001, 0.015) * 0.3), 0.5)
    w = sweep_bp(noise(0.16), 400, 2200, 3) * env(0.16, 0.03, 0.1, "bell")
    write("ui_open", mix(w * 0.8, at(bell(1318, 0.4, decay=0.25) * 0.25, 0.06)), 0.55)
    w = sweep_bp(noise(0.16), 1800, 400, 3) * env(0.16, 0.03, 0.1, "bell")
    write("ui_close", mix(w * 0.8, at(bell(880, 0.3, decay=0.2) * 0.2, 0.05)), 0.5)
    e = mix(lp(osc(220, 0.09, "square"), 1800) * env(0.09, 0.002, 0.06), at(lp(osc(175, 0.12, "square"), 1500) * env(0.12, 0.002, 0.08), 0.1))
    write("ui_error", e, 0.45)
    coins = mix(*[at(metal(f, 0.35, 0.09) * a, dl) for f, a, dl in ((2600, 1, 0), (3150, 0.7, 0.07), (2850, 0.8, 0.13), (3400, 0.5, 0.2))])
    write("ui_coin", room(hp(coins, 1500), 0.3, 0.2), 0.6)
    write("ui_learn", mix(bell(1046, 0.5, decay=0.3), at(bell(1568, 0.7, decay=0.4), 0.08), at(bell(2093, 0.8, decay=0.45) * 0.6, 0.16)), 0.55)
    pop = osc(glide(420, 980, 0.06), 0.06) * env(0.06, 0.002, 0.03)
    write("chat_pop", mix(pop, at(osc(1400, 0.05) * env(0.05, 0.001, 0.02) * 0.3, 0.03)), 0.4)
    write("party_invite", mix(bell(784, 0.6), at(bell(988, 0.6), 0.12), at(bell(1175, 0.9, decay=0.6), 0.24)), 0.55)
    write("whisper", mix(bell(1318, 0.4, decay=0.2), at(bell(1046, 0.6, decay=0.35), 0.1)), 0.45)
    write("hotbar_empty", lp(osc(160, 0.08, "tri"), 900) * env(0.08, 0.002, 0.04), 0.35)


# ================================================================== Spieler / Kampf
def whoosh(d, f0, f1, q=2.5, level=1.0):
    return sweep_bp(noise(d, "pink"), f0, f1, q) * env(d, d * 0.35, d, "bell") * level


def combat():
    # Schritte
    for name, f0, f1, dec, extra in (("step_grass", 2500, 7000, 0.035, 0), ("step_stone", 900, 4000, 0.02, 1),
                                     ("step_sand", 600, 3000, 0.06, 0), ("step_cave", 700, 3500, 0.02, 2)):
        for v in range(2):
            x = bp(noise(0.12), f0, f1) * env(0.12, 0.004, dec)
            if extra >= 1:
                x = mix(x, osc(glide(140, 70, 0.06), 0.06) * env(0.06, 0.001, 0.02) * 0.6)
            if extra == 2:
                x = room(x, 0.6, 0.5)
            write(f"{name}{v}", x, 0.5)
    # Schwünge
    write("swing_light", whoosh(0.16, 1800, 4500, 3), 0.55)
    write("swing_med", whoosh(0.22, 900, 3200, 2.5), 0.6)
    write("swing_heavy", mix(whoosh(0.32, 350, 1600, 2), lp(noise(0.32), 300) * env(0.32, 0.1, 0.2, "bell") * 0.6), 0.65)
    write("punch", mix(lp(noise(0.08), 900) * env(0.08, 0.001, 0.02), osc(glide(160, 60, 0.08), 0.08) * env(0.08, 0.001, 0.03)), 0.7)
    write("miss", whoosh(0.18, 2500, 5500, 4, 0.8), 0.45)
    # Treffer
    def impact(low=110, bright=4000, ring=0.0, length=0.25):
        x = mix(osc(glide(low, low * 0.45, length), length) * env(length, 0.001, 0.06),
                bp(noise(length), 500, bright) * env(length, 0.0005, 0.025) * 0.9,
                hp(noise(length), 3000) * env(length, 0.0005, 0.008) * 0.5)
        if ring:
            x = mix(x, metal(ring, length, 0.12) * 0.25)
        return x
    write("hit_slash", mix(impact(120, 5000), at(hp(metal(3200, 0.3, 0.08), 2000) * 0.25, 0.005)), 0.75)
    write("hit_blunt", impact(80, 2000, 0, 0.3), 0.8)
    write("hit_pierce", mix(impact(150, 6000, 0, 0.18), hp(noise(0.05), 4000) * env(0.05, 0.0005, 0.01)), 0.7)
    write("hit_metal", mix(impact(140, 5000, 1800, 0.4)), 0.75)
    hitc = mix(impact(70, 6000, 0, 0.45), at(metal(2400, 0.6, 0.18) * 0.35, 0.01), osc(glide(900, 300, 0.2), 0.2) * env(0.2, 0.001, 0.05) * 0.3)
    orch = sf_notes([(0, 50, 0.5), (0, 62, 0.5), (0, 69, 0.5)], 55, 0.8, vel=120)
    write("hit_crit", mix(room(hitc, 0.4, 0.3), orch * 0.5), 0.9)
    write("arrow_hit", mix(lp(noise(0.12), 2500) * env(0.12, 0.0005, 0.02), osc(glide(300, 160, 0.08), 0.08) * env(0.08, 0.001, 0.03) * 0.8), 0.6)
    tw = karplus(98, 0.5, 0.993) * env(0.5, 0.001, 0.15)
    write("bow_shot", mix(tw * 0.9, at(whoosh(0.2, 1500, 5000, 3, 0.7), 0.02)), 0.6)
    # Spieler
    grunt = formant(osc(glide(190, 150, 0.18), 0.18, "saw"), 650, 1100) * env(0.18, 0.01, 0.08)
    write("player_hurt", mix(impact(90, 2500, 0, 0.25) * 0.8, grunt * 1.6), 0.75)
    die = mix(impact(60, 1500, 0, 0.6), at(osc(glide(400, 120, 0.9), 0.9, "tri") * env(0.9, 0.02, 0.4) * 0.4, 0.1))
    write("player_die", room(die, 1.0, 0.3), 0.75)
    write("sit", lp(noise(0.35, "pink"), 2500) * env(0.35, 0.08, 0.2, "bell"), 0.35)
    gulps = mix(*[at(lp(osc(glide(220 + 40 * i, 120, 0.09), 0.09, "sine") + noise(0.09) * 0.2, 900) * env(0.09, 0.005, 0.04), i * 0.13) for i in range(3)])
    spark = mix(*[at(bell(f, 0.5, decay=0.2) * 0.3, 0.4 + i * 0.06) for i, f in enumerate((1568, 2093, 2637))])
    write("potion", mix(gulps, spark), 0.6)
    heal = mix(*[at(bell(f, 0.9, decay=0.45) * (0.8 - i * 0.1), i * 0.07) for i, f in enumerate((1046, 1318, 1568, 2093, 2637))])
    heal = mix(heal, hp(noise(1.0), 6000) * env(1.0, 0.2, 0.5, "bell") * 0.15)
    write("heal", room(heal, 0.8, 0.35), 0.6)
    buff_tone = sf_notes([(0, 60, 0.8), (0, 64, 0.8), (0, 67, 0.8), (0.15, 72, 0.7)], 52, 1.2, vel=90)
    buff = mix(buff_tone * 0.6, *[at(bell(f, 0.6, decay=0.25) * 0.35, 0.1 + i * 0.05) for i, f in enumerate((1318, 1760, 2349, 2794, 3520))])
    write("buff", room(buff, 0.8, 0.3), 0.6)
    write("pickup", mix(osc(glide(500, 1200, 0.06), 0.06) * env(0.06, 0.002, 0.03) * 0.6, at(bell(1760, 0.3, decay=0.12) * 0.5, 0.04)), 0.5)
    write("item_drop", mix(lp(noise(0.06), 1200) * env(0.06, 0.001, 0.015), at(lp(noise(0.05), 1500) * env(0.05, 0.001, 0.012) * 0.5, 0.12)), 0.5)
    card = mix(*[at(bell(f, 0.8, decay=0.35) * 0.4, i * 0.07) for i, f in enumerate((2093, 2637, 3136, 3951, 4186, 5274))])
    card = mix(card, sf_notes([(0, 84, 1.0), (0.2, 91, 0.9)], 112, 1.6, vel=100) * 0.6)
    write("card_drop", room(card, 1.2, 0.4), 0.7)
    write("equip_metal", mix(metal(1100, 0.35, 0.1) * 0.6, lp(noise(0.1), 3000) * env(0.1, 0.001, 0.02)), 0.6)
    write("equip_cloth", bp(noise(0.25, "pink"), 800, 5000) * env(0.25, 0.04, 0.12, "bell"), 0.45)
    wv = sweep_bp(noise(1.3, "pink"), 200, 3000, 3) * env(1.3, 0.3, 0.6, "bell")
    rise = osc(glide(220, 880, 1.2) * (1 + 0.02 * np.sin(2 * np.pi * 7 * T(1.2))), 1.2) * env(1.2, 0.4, 0.5, "bell") * 0.3
    write("warp", room(mix(wv, rise, at(bell(1760, 0.6) * 0.3, 0.9)), 1.0, 0.4), 0.65)
    flut = bp(noise(0.5), 300, 2500) * (0.5 + 0.5 * np.sin(2 * np.pi * 22 * T(0.5))) * env(0.5, 0.05, 0.3, "bell")
    write("wing", mix(flut, at(rise[: int(0.8 * SR)] * 0.6, 0.3)), 0.6)
    clang = mix(metal(880, 1.2, 0.35, 8) * 0.8, impact(100, 4000, 0, 0.3))
    write("refine_hammer", room(clang, 0.6, 0.3), 0.75)
    write("refine_ok", room(mix(clang * 0.6, at(bell(1318, 1.2, decay=0.6), 0.25), at(bell(1976, 1.2, decay=0.6) * 0.7, 0.32)), 0.8, 0.3), 0.75)
    shards = mix(*[at(metal(rng.uniform(2500, 6000), 0.4, 0.06, 4) * rng.uniform(0.2, 0.5), rng.uniform(0, 0.25)) for _ in range(24)])
    write("refine_fail", room(mix(clang * 0.6, at(shards, 0.2), at(hp(noise(0.5), 2000) * env(0.5, 0.001, 0.12) * 0.5, 0.2)), 0.6, 0.3), 0.8)
    write("steal", mix(whoosh(0.15, 2000, 6000, 3), at(metal(2900, 0.3, 0.08) * 0.4, 0.1)), 0.55)
    # Statuseffekte
    chirp = mix(*[at(osc(glide(1800, 2600, 0.08), 0.08) * env(0.08, 0.005, 0.03) * 0.4, i * 0.11) for i in range(5)])
    write("stun", chirp, 0.45)
    crack = mix(hp(noise(0.3), 2500) * env(0.3, 0.001, 0.04), *[at(metal(rng.uniform(3000, 6000), 0.3, 0.05) * 0.3, rng.uniform(0, 0.1)) for _ in range(8)])
    write("freeze", room(crack, 0.5, 0.3), 0.6)
    bub = mix(*[at(osc(glide(rng.uniform(300, 700), rng.uniform(800, 1400), 0.05), 0.05) * env(0.05, 0.002, 0.02) * 0.4, rng.uniform(0, 0.5)) for _ in range(14)])
    write("poison", lp(bub, 3000), 0.45)


# ================================================================== Magie
def magic():
    d = 0.9
    crack = mix(*[at(hp(noise(0.02), 2000) * rng.uniform(0.2, 0.7), rng.uniform(0, d - 0.03)) for _ in range(40)])
    roar = lp(noise(d, "brown"), 600) * env(d, 0.5, 0.4, "bell")
    write("cast_fire", mix(crack * 0.6, roar), 0.55)
    chimes = mix(*[at(bell(rng.uniform(1800, 3600), 0.5, decay=0.2) * 0.25, rng.uniform(0, d - 0.2)) for _ in range(12)])
    write("cast_water", mix(chimes, sweep_bp(noise(d), 600, 3000, 4) * env(d, 0.4, 0.4, "bell") * 0.5), 0.5)
    buzz = osc(120, d, "saw") * (0.3 + 0.7 * (rng.random(int(d * SR)) > 0.85)) * env(d, 0.4, 0.4, "bell")
    write("cast_wind", mix(sweep_bp(noise(d), 500, 4000, 3) * env(d, 0.4, 0.4, "bell"), hp(buzz, 800) * 0.25), 0.5)
    write("cast_earth", mix(lp(noise(d, "brown"), 250) * env(d, 0.5, 0.4, "bell") * 1.2, bp(noise(d), 200, 900) * env(d, 0.5, 0.4, "bell") * 0.3), 0.6)
    holy = sf_notes([(0, 64, 0.9), (0, 67, 0.9), (0, 72, 0.9), (0.1, 76, 0.8)], 52, 1.1, vel=95)
    write("cast_holy", mix(holy, hp(noise(1.1), 5000) * env(1.1, 0.4, 0.4, "bell") * 0.1), 0.5)
    whisper = formant(noise(d), 500, 1500) * env(d, 0.4, 0.4, "bell") * (0.6 + 0.4 * np.sin(2 * np.pi * 5 * T(d)))
    write("cast_ghost", mix(whisper, osc(glide(300, 450, d), d) * env(d, 0.4, 0.4, "bell") * 0.15), 0.5)
    write("cast_neutral", mix(osc(glide(300, 600, d), d, "tri") * env(d, 0.4, 0.4, "bell") * 0.3, sweep_bp(noise(d), 800, 2500, 5) * env(d, 0.4, 0.4, "bell") * 0.5), 0.45)
    # Geschosse + Einschläge
    write("bolt_fire", mix(whoosh(0.3, 400, 1500, 2), crack[: int(0.3 * SR)] * 0.5), 0.55)
    boom = mix(lp(noise(0.8, "brown"), 400) * env(0.8, 0.002, 0.25) * 1.3, osc(glide(110, 40, 0.5), 0.5) * env(0.5, 0.001, 0.15), bp(noise(0.8), 800, 4000) * env(0.8, 0.001, 0.06) * 0.5, crack[: int(0.8 * SR)] * env(0.8, 0.05, 0.3) * 0.5)
    write("hit_fire", room(boom, 0.6, 0.25), 0.85)
    shatter = mix(*[at(metal(rng.uniform(2200, 6500), 0.5, 0.08, 5) * rng.uniform(0.2, 0.5), rng.uniform(0, 0.08)) for _ in range(18)])
    write("hit_water", room(mix(shatter, hp(noise(0.4), 3000) * env(0.4, 0.001, 0.05) * 0.6, osc(glide(200, 90, 0.2), 0.2) * env(0.2, 0.001, 0.05) * 0.5), 0.6, 0.35), 0.8)
    zap = hp(noise(0.5), 1500) * (rng.random(int(0.5 * SR)) > 0.6) * env(0.5, 0.001, 0.08)
    thunder = lp(noise(1.2, "brown"), 300) * env(1.2, 0.02, 0.5) * 0.9
    write("hit_wind", mix(zap * 1.2, hp(osc(glide(2000, 300, 0.15), 0.15, "square"), 500) * env(0.15, 0.001, 0.05) * 0.4, at(thunder, 0.05)), 0.85)
    gravel = mix(*[at(bp(noise(0.03), 300, 3000) * rng.uniform(0.2, 0.6), rng.uniform(0, 0.3)) for _ in range(40)])
    write("hit_earth", room(mix(osc(glide(90, 35, 0.4), 0.4) * env(0.4, 0.001, 0.12) * 1.2, gravel, lp(noise(0.5), 600) * env(0.5, 0.001, 0.1)), 0.5, 0.25), 0.85)
    write("hit_ghost", room(mix(osc(glide(700, 180, 0.25), 0.25) * env(0.25, 0.001, 0.08), whoosh(0.3, 3000, 600, 3, 0.8)), 0.9, 0.45), 0.7)
    hl = mix(bell(1318, 1.0, decay=0.5), bell(1661, 1.0, decay=0.5) * 0.7, bell(1976, 1.0, decay=0.5) * 0.6, hp(noise(0.6), 4000) * env(0.6, 0.001, 0.15) * 0.4)
    write("hit_holy", room(hl, 1.0, 0.35), 0.75)
    write("hit_poison", mix(lp(noise(0.3), 1500) * env(0.3, 0.001, 0.08), *[at(osc(glide(400, 900, 0.05), 0.05) * env(0.05, 0.002, 0.02) * 0.3, rng.uniform(0, 0.25)) for _ in range(6)]), 0.6)
    # Große Flächenzauber
    storm = mix(sweep_bp(noise(2.0, "pink"), 300, 2500, 2) * env(2.0, 0.3, 1.0, "bell"), *[at(metal(rng.uniform(2500, 6000), 0.4, 0.07, 4) * 0.25, rng.uniform(0.2, 1.7)) for _ in range(30)])
    write("aoe_storm", room(storm, 1.0, 0.3), 0.8)
    meteor = mix(whoosh(0.7, 200, 1500, 2), at(boom, 0.6), at(lp(noise(1.5, "brown"), 200) * env(1.5, 0.01, 0.6), 0.6))
    write("aoe_meteor", room(meteor, 1.0, 0.3), 0.9)
    magnus = sf_notes([(0, 60, 1.6), (0, 64, 1.6), (0, 67, 1.6), (0, 72, 1.6), (0, 76, 1.6)], 52, 2.0, vel=110)
    write("aoe_holy", room(mix(magnus, hl * 0.6), 1.2, 0.35), 0.8)
    write("aoe_earth", room(mix(gravel, at(gravel, 0.15), at(gravel, 0.3), osc(glide(80, 30, 0.8), 0.8) * env(0.8, 0.001, 0.3)), 0.6, 0.3), 0.85)
    write("aoe_fire", room(mix(boom, at(crack, 0.1) * 0.6), 0.8, 0.3), 0.85)


# ================================================================== Monster
def monsters():
    def yelp(f0, f1, d=0.25, kind="sine", noise_amt=0.2):
        f = np.concatenate([glide(f0, f1, d * 0.4), glide(f1, f0 * 0.8, d * 0.6)])
        return mix(osc(f, d, kind) * env(d, 0.01, d * 0.6, "bell"), bp(noise(d), f0, f1 * 2) * env(d, 0.01, d * 0.4) * noise_amt)

    def growl(base, d, f1=500, f2=1100, rough=0.5):
        am = 0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 28 * T(d)))
        src = osc(glide(base, base * 0.8, d), d, "saw") * am + noise(d) * rough
        return formant(src, f1, f2) * env(d, 0.03, d * 0.5, "bell")

    families = {}
    # Blob
    families["blob"] = {
        "attack": mix(osc(glide(200, 520, 0.15), 0.15) * env(0.15, 0.005, 0.08), lp(noise(0.15), 900) * env(0.15, 0.002, 0.04) * 0.5),
        "hurt": mix(osc(glide(380, 150, 0.18), 0.18) * (1 + 0.3 * np.sin(2 * np.pi * 30 * T(0.18))) * env(0.18, 0.003, 0.08), lp(noise(0.12), 1200) * env(0.12, 0.001, 0.03) * 0.6),
        "die": mix(lp(noise(0.4), 1500) * env(0.4, 0.001, 0.08), osc(glide(500, 80, 0.4), 0.4) * env(0.4, 0.002, 0.15) * 0.8),
    }
    families["beast"] = {
        "attack": mix(growl(90, 0.35), at(lp(noise(0.05), 3000) * env(0.05, 0.001, 0.01) * 0.6, 0.25)),
        "hurt": yelp(600, 950, 0.22, "tri", 0.3),
        "die": mix(yelp(700, 500, 0.6, "tri", 0.2), growl(70, 0.5) * 0.5),
    }
    families["insect"] = {
        "attack": hp(osc(230, 0.35, "saw") * (0.5 + 0.5 * np.sin(2 * np.pi * 35 * T(0.35))), 400) * env(0.35, 0.02, 0.2, "bell"),
        "hurt": mix(*[at(hp(noise(0.01), 3000) * 0.8, i * 0.025) for i in range(6)]),
        "die": mix(*[at(bp(noise(0.03), 1000, 5000) * rng.uniform(0.3, 0.8), rng.uniform(0, 0.25)) for _ in range(14)], hp(osc(glide(400, 150, 0.4), 0.4, "saw"), 300) * env(0.4, 0.01, 0.2) * 0.3),
    }
    families["plant"] = {
        "attack": mix(bp(noise(0.25, "pink"), 1200, 6000) * env(0.25, 0.02, 0.15), at(osc(glide(300, 700, 0.06), 0.06) * env(0.06, 0.002, 0.03) * 0.5, 0.15)),
        "hurt": bp(noise(0.18), 1500, 6000) * env(0.18, 0.002, 0.06),
        "die": mix(bp(noise(0.5, "pink"), 800, 5000) * env(0.5, 0.01, 0.2), osc(glide(600, 200, 0.3), 0.3) * env(0.3, 0.002, 0.1) * 0.4),
    }
    families["humanoid"] = {
        "attack": formant(osc(glide(170, 210, 0.2), 0.2, "saw"), 700, 1200) * env(0.2, 0.01, 0.1, "bell") * 1.5,
        "hurt": formant(osc(glide(230, 160, 0.2), 0.2, "saw"), 600, 1000) * env(0.2, 0.005, 0.08) * 1.5,
        "die": formant(osc(glide(220, 90, 0.6), 0.6, "saw"), 650, 1050) * env(0.6, 0.01, 0.3) * 1.5,
    }
    rattle = lambda n, span: mix(*[at(bp(noise(0.015), 1500, 6000) * rng.uniform(0.3, 0.9), rng.uniform(0, span)) for _ in range(n)])
    families["undead"] = {
        "attack": mix(rattle(8, 0.15), whoosh(0.2, 800, 2500, 3, 0.6)),
        "hurt": rattle(10, 0.12),
        "die": room(mix(rattle(40, 0.6), lp(noise(0.3), 800) * env(0.3, 0.001, 0.05)), 0.5, 0.3),
    }
    cackle = mix(*[at(formant(osc(380 + i * 20, 0.07, "saw"), 800, 1700) * env(0.07, 0.005, 0.03), i * 0.09) for i in range(4)])
    families["demon"] = {
        "attack": mix(cackle * 1.5, whoosh(0.3, 300, 1200, 2, 0.5)),
        "hurt": formant(osc(glide(500, 300, 0.2), 0.2, "saw"), 900, 1800) * env(0.2, 0.005, 0.08) * 1.5,
        "die": mix(whoosh(0.6, 2000, 200, 2), formant(osc(glide(500, 120, 0.6), 0.6, "saw"), 800, 1600) * env(0.6, 0.01, 0.3)),
    }
    wail = lambda d, f0, f1: osc(glide(f0, f1, d) * (1 + 0.04 * np.sin(2 * np.pi * 6 * T(d))), d) * env(d, d * 0.3, d, "bell")
    families["ghost"] = {
        "attack": room(mix(wail(0.6, 400, 700) * 0.7, formant(noise(0.6), 500, 1200) * env(0.6, 0.2, 0.3, "bell") * 0.5), 1.0, 0.5),
        "hurt": room(wail(0.3, 800, 500) * 0.8, 0.8, 0.5),
        "die": room(mix(wail(1.0, 700, 150), whoosh(1.0, 3000, 300, 3, 0.6)), 1.5, 0.5),
    }
    crumble = mix(*[at(bp(noise(0.04), 150, 2500) * rng.uniform(0.3, 0.9), rng.uniform(0, 0.7)) for _ in range(50)])
    families["golem"] = {
        "attack": mix(lp(noise(0.5, "brown"), 300) * env(0.5, 0.15, 0.2, "bell") * 1.2, at(osc(glide(80, 40, 0.3), 0.3) * env(0.3, 0.001, 0.1), 0.3)),
        "hurt": mix(lp(noise(0.25), 1500) * env(0.25, 0.001, 0.05), osc(glide(120, 60, 0.2), 0.2) * env(0.2, 0.001, 0.06)),
        "die": room(mix(crumble, osc(glide(70, 30, 0.8), 0.8) * env(0.8, 0.001, 0.3)), 0.8, 0.3),
    }
    families["bat"] = {
        "attack": mix(*[at(osc(glide(3200, 4800, 0.05), 0.05) * env(0.05, 0.002, 0.02) * 0.6, i * 0.07) for i in range(3)], bp(noise(0.25), 300, 1500) * (0.5 + 0.5 * np.sin(2 * np.pi * 18 * T(0.25))) * 0.5),
        "hurt": osc(glide(4200, 2800, 0.1), 0.1) * env(0.1, 0.002, 0.05),
        "die": osc(glide(4000, 900, 0.4), 0.4) * env(0.4, 0.005, 0.2),
    }
    def roar(d, base=55):
        vib = 1 + 0.06 * np.sin(2 * np.pi * 9 * T(d))
        src = osc(glide(base * 1.3, base, d) * vib, d, "saw") + osc(glide(base * 2.6, base * 2, d) * vib, d, "saw") * 0.5 + noise(d) * 0.8
        return room(mix(formant(src, 450, 900, 2200, 120) * env(d, 0.08, d * 0.5, "bell") * 1.5, lp(noise(d, "brown"), 200) * env(d, 0.05, d * 0.5, "bell")), 1.0, 0.35)
    families["dragon"] = {
        "attack": roar(0.9),
        "hurt": roar(0.4, 70),
        "die": roar(2.2, 45),
    }
    for fam, snd in families.items():
        for k, x in snd.items():
            write(f"mob_{fam}_{k}", x, 0.8)
    write("mob_dragon_spawn", families["dragon"]["die"], 0.9)


# ================================================================== Umgebung (Loops)
def loopify(x, xf=2.0):
    n = int(xf * SR)
    body = x[:-n].copy()
    tail = x[-n:]
    ramp = np.linspace(0, 1, n)
    body[:n] = body[:n] * ramp + tail * (1 - ramp)
    return body


def birds(d, count, f_lo=2500, f_hi=5500):
    out = np.zeros(int(d * SR))
    for _ in range(count):
        t0 = rng.uniform(0, d - 1.2)
        base = rng.uniform(f_lo, f_hi)
        notes = rng.integers(2, 7)
        style = rng.integers(0, 3)
        tt = t0
        for k in range(notes):
            nd = rng.uniform(0.04, 0.12)
            if style == 0:
                f = glide(base, base * rng.uniform(1.2, 1.6), nd)
            elif style == 1:
                f = glide(base * 1.4, base * 0.9, nd)
            else:
                f = base * (1 + 0.15 * np.sin(2 * np.pi * 40 * T(nd)))
            s = osc(f, nd) * env(nd, 0.005, nd * 0.4, "bell") * rng.uniform(0.15, 0.4)
            i = int(tt * SR)
            out[i:i + len(s)] += s[: len(out) - i]
            tt += nd + rng.uniform(0.02, 0.08)
    return out


def wind(d, lo=200, hi=900, gust=0.15):
    n = noise(d, "pink")
    t = T(d)
    mod = 0.55 + 0.25 * np.sin(2 * np.pi * gust * t) + 0.2 * np.sin(2 * np.pi * gust * 2.3 * t + 1)
    return bp(n, lo, hi) * mod


def drips(d, count, f_lo=900, f_hi=2200, echo=True):
    out = np.zeros(int(d * SR))
    for _ in range(count):
        t0 = rng.uniform(0, d - 1)
        f = rng.uniform(f_lo, f_hi)
        s = osc(glide(f, f * 1.8, 0.04), 0.06) * env(0.06, 0.001, 0.015) * rng.uniform(0.2, 0.5)
        i = int(t0 * SR)
        out[i:i + len(s)] += s
    if echo:
        out = room(out, 1.8, 0.7)[: len(out)]
    return out


def murmur(d, voices=10):
    out = np.zeros(int(d * SR))
    for v in range(voices):
        t = 0.0
        pitch = rng.uniform(110, 230)
        while t < d - 0.5:
            sd = rng.uniform(0.08, 0.2)
            src = osc(pitch * rng.uniform(0.9, 1.1), sd, "saw")
            f1, f2 = rng.choice([(700, 1200), (400, 2000), (500, 900), (300, 2300), (650, 1700)])
            s = formant(src, f1, f2) * env(sd, 0.02, sd * 0.5, "bell") * 0.12
            i = int(t * SR)
            out[i:i + len(s)] += s[: len(out) - i]
            t += sd + rng.uniform(0.02, 0.15) + (rng.uniform(0.5, 2.5) if rng.random() < 0.15 else 0)
    return lp(out, 1800) * 0.8


def ambience():
    D = 34.0
    def save_amb(name, x):
        x = loopify(norm(x, 0.6))
        write("_tmp_" + name, x, 0.6, AMB)
        src = os.path.join(AMB, "_tmp_" + name + ".wav")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", src, "-c:a", "libvorbis", "-q:a", "3", os.path.join(AMB, name + ".ogg")], check=True)
        os.remove(src)
    fountain = bp(noise(D), 600, 6000) * (0.7 + 0.3 * lp(noise(D), 3)) * 0.35
    save_amb("town", mix(murmur(D, 12) * 1.2, fountain, birds(D, 10) * 0.6, wind(D, 150, 600) * 0.2))
    save_amb("field", mix(wind(D, 200, 1000) * 0.5, birds(D, 26), bp(noise(D), 3000, 8000) * 0.04 * (0.5 + 0.5 * np.sin(2 * np.pi * 0.07 * T(D)))))
    owl = np.zeros(int(D * SR))
    for t0 in (7.0, 22.0):
        for k, dl in enumerate((0, 0.35, 0.55)):
            s = osc(380 - k * 20, 0.25) * env(0.25, 0.04, 0.12, "bell") * 0.3
            i = int((t0 + dl) * SR)
            owl[i:i + len(s)] += s
    leaves = bp(noise(D, "pink"), 1500, 7000) * (0.3 + 0.7 * np.clip(lp(noise(D), 0.6) * 4, 0, 1)) * 0.15
    save_amb("forest", mix(wind(D, 150, 700) * 0.35, birds(D, 40, 2000, 6500), room(owl, 1.5, 0.6)[: int(D * SR)], leaves))
    howl = sweep_bp(noise(D, "pink"), 300 + 250 * (1 + np.sin(2 * np.pi * 0.09 * T(D))), None, 6) if False else None
    t = T(D)
    howl_f = 350 + 220 * np.sin(2 * np.pi * 0.06 * t) + 90 * np.sin(2 * np.pi * 0.17 * t + 2)
    howl = svf_bp_arr(noise(D, "pink"), howl_f, 7.0) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.08 * t))
    save_amb("desert", mix(howl * 0.7, wind(D, 800, 4000) * 0.25, bp(noise(D), 4000, 9000) * 0.05))
    rumble = lp(noise(D, "brown"), 120) * 0.8
    save_amb("cave", mix(rumble, drips(D, 30), wind(D, 100, 400) * 0.15))
    shimmer = mix(*[at(bell(rng.uniform(2500, 5000), 2.0, decay=1.0) * rng.uniform(0.05, 0.15), rng.uniform(0, D - 2.5)) for _ in range(40)])
    save_amb("crystal", mix(rumble * 0.8, drips(D, 22, 1200, 2800), room(shimmer, 2.0, 0.6)[: int(D * SR)]))


# ================================================================== Haustiere
def pets():
    # Köder geworfen: kurzes Rascheln + Zauberfunkeln, Erfolg: fröhliches Arpeggio mit Glöckchen
    toss = sweep_bp(noise(0.25), 600, 3000, 3) * env(0.25, 0.01, 0.15, "bell")
    sparkle = mix(*[at(bell(f, 0.5, decay=0.25) * 0.35, dl) for f, dl in ((2093, 0.05), (2637, 0.11), (3136, 0.17))])
    write("pet_tame_try", room(mix(toss * 0.7, sparkle), 0.4, 0.25), 0.5)
    arp = mix(*[at(bell(f, 0.9, decay=0.5), i * 0.09) for i, f in enumerate((784, 988, 1175, 1568, 1976))])
    write("pet_tame_ok", room(mix(arp, at(bell(2637, 1.2, decay=0.8) * 0.5, 0.5)), 1.0, 0.35), 0.62)
    fail = mix(lp(osc(glide(520, 260, 0.35), 0.35, "tri"), 1600) * env(0.35, 0.005, 0.25), at(hp(noise(0.12), 2000) * env(0.12, 0.002, 0.05) * 0.3, 0.02))
    write("pet_tame_fail", room(fail, 0.3, 0.2), 0.5)
    # Ei schlüpft: Knacken + Ploppen + Glitzern
    cracks = mix(*[at(hp(noise(0.03), 2500) * env(0.03, 0.0005, 0.01) * a, dl) for a, dl in ((0.8, 0), (0.6, 0.12), (1.0, 0.22))])
    plop = osc(glide(300, 900, 0.08), 0.1) * env(0.1, 0.002, 0.05)
    write("pet_hatch", room(mix(cracks, at(plop, 0.32), at(sparkle, 0.36)), 0.6, 0.3), 0.6)
    # Fressen: drei Happen (Knuspern) + zufriedenes "Mmh"
    bites = mix(*[at(bp(noise(0.07), 1200, 5000) * env(0.07, 0.002, 0.03) * 0.8, dl) for dl in (0, 0.16, 0.32)])
    mmh = formant(osc(glide(330, 400, 0.3), 0.3, "saw"), 400, 900) * env(0.3, 0.03, 0.2, "bell") * 0.5
    write("pet_eat", room(mix(bites, at(mmh, 0.45)), 0.3, 0.2), 0.55)
    # Zurück ins Ei: umgekehrtes Ploppen
    write("pet_return", room(mix(osc(glide(900, 280, 0.12), 0.14) * env(0.14, 0.002, 0.08), at(bell(1318, 0.4, decay=0.25) * 0.3, 0.1)), 0.5, 0.3), 0.5)
    # Herz/Freude: zwei hohe Töne
    write("pet_happy", mix(bell(1568, 0.4, decay=0.2), at(bell(2093, 0.5, decay=0.3), 0.08)), 0.45)


if __name__ == "__main__":
    parts = sys.argv[1:] or ["ui", "combat", "magic", "monsters", "ambience"]
    for p in parts:
        globals()[p]()
        print("fertig:", p)
