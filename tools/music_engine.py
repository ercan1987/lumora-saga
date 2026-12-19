"""Kleine Kompositions- und Render-Engine für Lumora Saga.
Noten/Akkorde als Text -> Ereignisse -> SoundFont-Rendering (GeneralUser GS) -> Mix mit Hall -> nahtloser Loop."""
import os, re, random
import numpy as np
import tinysoundfont
from scipy.signal import fftconvolve, butter, sosfilt

SR = 44100
SF2 = os.environ.get("LUMORA_SF2", "/home/claude/sf/GeneralUser-GS/GeneralUser-GS.sf2")
_SF_BYTES = None

NOTE_BASE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(n: str) -> int:
    m = re.fullmatch(r"([A-G])([#b]?)(-?\d)", n)
    if not m:
        raise ValueError(n)
    v = NOTE_BASE[m.group(1)] + (1 if m.group(2) == "#" else -1 if m.group(2) == "b" else 0)
    return v + (int(m.group(3)) + 1) * 12


QUALITY = {
    "": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "maj7": [0, 4, 7, 11], "m7": [0, 3, 7, 10],
    "sus4": [0, 5, 7], "sus2": [0, 2, 7], "dim": [0, 3, 6], "add9": [0, 4, 7, 14], "m9": [0, 3, 7, 10, 14],
    "6": [0, 4, 7, 9], "m6": [0, 3, 7, 9], "5": [0, 7], "aug": [0, 4, 8],
}


def chord(sym: str):
    """'Am7/G' -> (root_pc, intervals, bass_pc)"""
    bass = None
    if "/" in sym:
        sym, b = sym.split("/")
        bass = (NOTE_BASE[b[0]] + (1 if b[1:] == "#" else -1 if b[1:] == "b" else 0)) % 12
    m = re.fullmatch(r"([A-G])([#b]?)(.*)", sym)
    root = (NOTE_BASE[m.group(1)] + (1 if m.group(2) == "#" else -1 if m.group(2) == "b" else 0)) % 12
    ivs = QUALITY[m.group(3)]
    return root, ivs, root if bass is None else bass


class Song:
    def __init__(self, name, bpm, beats_per_bar=4, reverb=1.8, wet=0.22):
        self.name, self.bpm, self.bpb = name, bpm, beats_per_bar
        self.tracks = []  # dicts
        self.bars = 0
        self.reverb, self.wet = reverb, wet
        self.chords = []  # pro Takt: Liste (sym, start_beat, dur_beats)

    @property
    def spb(self):
        return 60.0 / self.bpm

    def track(self, name, prog, bank=0, gain=1.0, pan=0.0, send=1.0, drums=False, human=0.006):
        t = {"name": name, "prog": prog, "bank": bank, "gain": gain, "pan": pan, "send": send,
             "drums": drums, "ev": [], "human": human}
        self.tracks.append(t)
        return t

    def set_chords(self, bars):
        """bars: Liste von Strings 'G D/F#' -> gleichmäßig über den Takt verteilt"""
        self.chords = []
        for i, b in enumerate(bars):
            syms = b.split()
            d = self.bpb / len(syms)
            self.chords.append([(s, i * self.bpb + k * d, d) for k, s in enumerate(syms)])
        self.bars = len(bars)

    def chord_events(self):
        for bar in self.chords:
            for c in bar:
                yield c

    # ------------------------------------------------------------ Noten hinzufügen
    def add(self, t, beat, dur, key, vel):
        t["ev"].append((beat, dur, key, vel))

    def melody(self, t, text, start_bar=0, vel=90, octave_shift=0, legato=0.95, accent_first=True):
        beat = start_bar * self.bpb
        for tok in text.split():
            n, d = tok.split(":")
            d = float(d)
            if n != "R":
                v = vel + (6 if accent_first and abs((beat % self.bpb)) < 1e-6 else 0)
                self.add(t, beat, d * legato, midi(n) + 12 * octave_shift, v)
            beat += d
        return beat

    def pad(self, t, bars_range, octave=4, vel=60, top=None, spread=False):
        for bi in bars_range:
            for sym, sb, d in self.chords[bi]:
                root, ivs, bass = chord(sym)
                base = 12 * (octave + 1) + root
                notes = [base + iv for iv in ivs]
                if spread and len(notes) >= 3:
                    notes = [notes[0] - 12] + notes[1:]
                if top:
                    notes = [n for n in notes if n <= top] or notes
                for n in notes:
                    self.add(t, sb, d * 0.98, n, vel)

    def bass(self, t, bars_range, pattern, octave=2, vel=95):
        """pattern: Liste (beat_offset, Stufe 'r'|'5'|'8'|'3'|'b'(Basston), dauer) relativ zu jedem Akkord"""
        for bi in bars_range:
            for sym, sb, d in self.chords[bi]:
                root, ivs, bass = chord(sym)
                for off, deg, dur in pattern:
                    if off >= d:
                        continue
                    base = 12 * (octave + 1)
                    n = base + {"r": bass, "b": bass, "5": (root + 7) % 12 if True else 0, "8": bass + 12,
                                "3": (root + ivs[1]) % 12}[deg]
                    if deg == "5" and n < base + bass:
                        n += 12
                    self.add(t, sb + off, min(dur, d - off) * 0.95, n, vel - (0 if off == 0 else 8))

    def arp(self, t, bars_range, step=0.5, order=(0, 1, 2, 1), octave=4, vel=70, span=2, dur=None):
        for bi in bars_range:
            for sym, sb, d in self.chords[bi]:
                root, ivs, bass = chord(sym)
                tones = []
                for o in range(span):
                    for iv in ivs:
                        tones.append(12 * (octave + 1) + root + iv + 12 * o)
                k = 0
                b = 0.0
                while b < d - 1e-6:
                    idx = order[k % len(order)] % len(tones)
                    self.add(t, sb + b, dur or step * 1.6, tones[idx], vel + (8 if b == 0 else 0))
                    b += step
                    k += 1

    def strum(self, t, bars_range, rhythm, octave=3, vel=72):
        """rhythm: Liste (beat_offset, dauer, richtung) – Gitarrenanschlag"""
        for bi in bars_range:
            for sym, sb, d in self.chords[bi]:
                root, ivs, bass = chord(sym)
                low = 12 * (octave + 1) + bass
                notes = [low] + sorted({12 * (octave + 2) + ((root + iv) % 12) for iv in ivs})
                notes += [notes[1] + 12]
                for off, dur, dirn in rhythm:
                    if off >= d:
                        continue
                    seq = notes if dirn == "d" else list(reversed(notes[1:]))
                    for i, n in enumerate(seq):
                        self.add(t, sb + off + i * 0.012 / self.spb, dur, n, vel - (10 if dirn == "u" else 0) - i)

    def drums(self, t, bars_range, pattern, vel=95, steps=16):
        """pattern: dict midi_note -> string mit len == steps ('x' laut, 'o' leise, '.' nichts)"""
        for bi in bars_range:
            for key, s in pattern.items():
                for i, ch in enumerate(s):
                    if ch == ".":
                        continue
                    v = vel if ch == "x" else (vel - 30 if ch == "o" else vel - 50)
                    self.add(t, bi * self.bpb + i * self.bpb / steps, 0.2, key, v)

    def harmony_line(self, src_text, start_bar, below=True):
        """Erzeugt eine Terz-/Sext-Stimme unter einer Melodie passend zum Akkord."""
        out = []
        beat = start_bar * self.bpb
        for tok in src_text.split():
            n, d = tok.split(":")
            d = float(d)
            if n == "R":
                out.append(f"R:{d}")
            else:
                m = midi(n)
                bar = int(beat // self.bpb)
                sym = None
                for s, sb, dd in self.chords[bar % len(self.chords)]:
                    if sb <= beat < sb + dd + 1e-6:
                        sym = s
                root, ivs, _ = chord(sym)
                pcs = {(root + iv) % 12 for iv in ivs}
                cand = m - 3
                while cand % 12 not in pcs and cand > m - 10:
                    cand -= 1
                if cand % 12 not in pcs:
                    cand = m - 5
                out.append(f"{_name(cand)}:{d}")
            beat += d
        return " ".join(out)

    # ------------------------------------------------------------ Rendern
    def length_sec(self):
        return self.bars * self.bpb * self.spb

    def render(self, tail=6.0, loop=True):
        global _SF_BYTES
        if _SF_BYTES is None:
            with open(SF2, "rb") as f:
                _SF_BYTES = f.read()
        L = int(round(self.length_sec() * SR))
        total = L + int(tail * SR)
        dry = np.zeros((total, 2), np.float32)
        send = np.zeros((total, 2), np.float32)
        rnd = random.Random(hash(self.name) & 0xffff)
        for t in self.tracks:
            if not t["ev"]:
                continue
            syn = tinysoundfont.Synth(samplerate=SR, gain=-3)
            sid = syn.sfload(_SF_BYTES)
            if t["drums"]:
                syn.program_select(0, sid, 128, t["prog"], True)
            else:
                syn.program_select(0, sid, t["bank"], t["prog"])
            evs = []
            for beat, dur, key, vel in t["ev"]:
                j = rnd.uniform(-t["human"], t["human"])
                s0 = max(0.0, beat * self.spb + j)
                v = int(max(1, min(127, vel + rnd.randint(-5, 5))))
                evs.append((s0, 1, key, v))
                evs.append((s0 + max(0.03, dur * self.spb), 0, key, 0))
            evs.sort(key=lambda e: (e[0], e[1]))
            buf = np.zeros((total, 2), np.float32)
            pos = 0
            for tm, kind, key, v in evs:
                fr = min(total, int(tm * SR))
                if fr > pos:
                    a = np.frombuffer(syn.generate(fr - pos), dtype=np.float32).reshape(-1, 2)
                    buf[pos:fr] = a
                    pos = fr
                if kind == 1:
                    syn.noteon(0, key, v)
                else:
                    syn.noteoff(0, key)
            if pos < total:
                buf[pos:] = np.frombuffer(syn.generate(total - pos), dtype=np.float32).reshape(-1, 2)
            # Panorama (Balance) + Gain
            p = t["pan"]
            lg = np.cos((p + 1) * np.pi / 4) * np.sqrt(2)
            rg = np.sin((p + 1) * np.pi / 4) * np.sqrt(2)
            buf[:, 0] *= lg * t["gain"]
            buf[:, 1] *= rg * t["gain"]
            dry += buf
            send += buf * t["send"]
        wet = reverb(send, self.reverb)
        mix = dry + wet * self.wet
        if loop:
            out = mix[:L].copy()
            rest = mix[L:]
            n = min(len(rest), L)
            out[:n] += rest[:n]
        else:
            out = mix
            # Stille am Ende abschneiden
            mag = np.abs(out).max(axis=1)
            nz = np.nonzero(mag > 1e-4)[0]
            if len(nz):
                out = out[: nz[-1] + int(0.05 * SR)]
        return master(out)


def _name(m):
    names = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
    return f"{names[m % 12]}{m // 12 - 1}"


_IR_CACHE = {}


def reverb(x, rt60=1.8):
    if rt60 not in _IR_CACHE:
        rng = np.random.default_rng(7)
        n = int(SR * min(rt60 * 1.3, 6.0))
        t = np.arange(n) / SR
        env = np.exp(-6.9 * t / rt60)
        pre = int(0.022 * SR)
        ir = np.zeros((n + pre, 2), np.float32)
        for ch in range(2):
            noise = rng.standard_normal(n).astype(np.float32)
            # Höhen dämpfen über die Zeit: zwei Bänder mischen
            lo = sosfilt(butter(2, 3500, "low", fs=SR, output="sos"), noise)
            hi = noise - lo
            ir[pre:, ch] = (lo * env + hi * env ** 2.2) * 0.5
        # frühe Reflexionen
        for k, (d, g) in enumerate([(0.011, 0.5), (0.019, 0.35), (0.027, 0.3), (0.041, 0.22)]):
            ir[int(d * SR), k % 2] += g
        ir /= np.sqrt((ir ** 2).sum() / 2)
        _IR_CACHE[rt60] = ir
    ir = _IR_CACHE[rt60]
    out = np.zeros_like(x)
    for ch in range(2):
        out[:, ch] = fftconvolve(x[:, ch], ir[:, ch], mode="full")[: len(x)]
    return out * 0.35


def master(x, target=0.89):
    # sanfte Höhenanhebung + Tiefen aufräumen
    hp = butter(2, 30, "high", fs=SR, output="sos")
    x = sosfilt(hp, x, axis=0).astype(np.float32)
    rms = np.sqrt(np.mean(x ** 2)) + 1e-9
    x = x * (0.16 / rms)  # Lautheit angleichen (~ -16 dB RMS)
    x = np.tanh(x * 1.1) / np.tanh(1.1)  # weiche Begrenzung
    peak = np.abs(x).max()
    if peak > target:
        x = x * (target / peak)
    return x.astype(np.float32)


def save(x, path, q=4):
    """WAV schreiben und per ffmpeg nach OGG (Vorbis) wandeln."""
    import subprocess, wave
    tmp = path + ".tmp.wav"
    pcm = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(tmp, "wb") as w:
        w.setnchannels(pcm.shape[1] if pcm.ndim == 2 else 1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(q), path], check=True)
    os.remove(tmp)
