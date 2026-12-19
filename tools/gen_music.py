#!/usr/bin/env python3
"""Komponiert und rendert die gesamte Musik von Lumora Saga (Originalkompositionen)."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from music_engine import Song, save, midi

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "music")
os.makedirs(OUT, exist_ok=True)

# GM-Programme
PIANO, EPIANO, CELESTA, GLOCK, MUSICBOX, VIBES, MARIMBA = 0, 4, 8, 9, 10, 11, 12
ACCORDION, NYLON, STEEL, DISTGTR = 21, 24, 25, 30
ACBASS, FINGERBASS, SYNBASS = 32, 33, 38
VIOLIN, CELLO, PIZZ, HARP, TIMPANI, STRINGS, SLOWSTR, CHOIR, OOHS, ORCHHIT = 40, 42, 45, 46, 47, 48, 49, 52, 53, 55
TRUMPET, TROMBONE, HORN, BRASS = 56, 57, 60, 61
OBOE, BASSOON, CLARINET, PICCOLO, FLUTE, PANFLUTE, WHISTLE, OCARINA = 68, 70, 71, 72, 73, 75, 78, 79
PAD_NEWAGE, PAD_WARM, PAD_CHOIR, PAD_BOWED, PAD_HALO, PAD_SWEEP, FX_CRYSTAL = 88, 89, 91, 92, 94, 95, 98
SITAR, KOTO, KALIMBA, TAIKO = 104, 107, 108, 116
# Drums
KICK, SNARE, CLAP, HAT, PHAT, OHAT, CRASH, RIDE, TAMB, BONGO_H, BONGO_L, CONGA_M, CONGA_O, CONGA_L = 36, 38, 39, 42, 44, 46, 49, 51, 54, 60, 61, 62, 63, 64
MARACA, CLAVES, TRIANGLE, TOM_L, TOM_M, TOM_H, SHAKER = 70, 75, 81, 45, 47, 50, 82


def check(end, song, start_bar, bars):
    exp = (start_bar + bars) * song.bpb
    assert abs(end - exp) < 1e-6, f"{song.name}: Melodie endet bei Schlag {end}, erwartet {exp}"


# ================================================================== Titel
def title():
    s = Song("title", 80, 4, reverb=2.8, wet=0.32)
    s.set_chords(["D", "A/C#", "Bm", "G", "D/F#", "G", "Em7", "A",
                  "D", "F#m", "G", "D/F#", "Em", "A", "G A", "D"])
    m1 = "A4:1 D5:1 F#5:2 E5:2 A4:2 B4:1 D5:1 F#5:1 B5:1 A5:3 G5:1 F#5:1.5 E5:0.5 D5:2 B4:1 D5:1 G5:2 F#5:1 G5:1 A5:1 B5:1 A5:4"
    m2 = "D6:2 A5:2 C#6:2 A5:2 B5:1.5 A5:0.5 G5:1 B5:1 A5:3 F#5:1 G5:1 F#5:1 E5:1 G5:1 F#5:2 E5:2 D5:1 E5:1 F#5:1 G5:0.5 E5:0.5 D5:4"
    horn = s.track("horn", HORN, gain=0.95, pan=-0.15, send=1.0)
    check(s.melody(horn, m1, 0, vel=92), s, 0, 8)
    vio = s.track("violins", STRINGS, gain=0.95, pan=0.1)
    check(s.melody(vio, m2, 8, vel=96, legato=1.0), s, 8, 8)
    fl = s.track("flute", FLUTE, gain=0.55, pan=0.3)
    s.melody(fl, m2, 8, vel=78, octave_shift=1)
    pad = s.track("strings", SLOWSTR, gain=0.75, send=1.2)
    s.pad(pad, range(16), octave=3, vel=62, spread=True)
    ch = s.track("choir", CHOIR, gain=0.55, send=1.4)
    s.pad(ch, range(8, 16), octave=4, vel=58)
    harp = s.track("harp", HARP, gain=0.75, pan=-0.35)
    s.arp(harp, range(16), step=0.5, order=(0, 1, 2, 3, 4, 5, 4, 3), octave=3, vel=70, span=2)
    vc = s.track("cello", CELLO, gain=0.8, pan=0.2)
    s.bass(vc, range(16), [(0, "r", 2), (2, "5", 2)], octave=2, vel=84)
    tp = s.track("timpani", TIMPANI, gain=0.8)
    for b in (0, 4, 8, 12):
        s.add(tp, b * 4, 1, midi("D3"), 100)
    for b in (7, 15):
        for i in range(8):
            s.add(tp, b * 4 + 2 + i * 0.25, 0.25, midi("A2"), 60 + i * 6)
    dr = s.track("cymbal", 0, drums=True, gain=0.5)
    for b in (8,):
        s.add(dr, b * 4, 1, CRASH, 80)
    return s


# ================================================================== Stadt (Walzer)
def town():
    s = Song("town", 132, 3, reverb=1.6, wet=0.22)
    A = ["G", "D/F#", "Em", "C", "G", "Em", "A7", "D"]
    A2 = ["G", "D/F#", "Em", "C", "Am", "D", "G", "G"]
    B = ["C", "D", "Bm", "Em", "C", "D", "Em", "D"]
    C = ["Em", "C", "G", "D", "Em", "C", "Am", "D7"]
    s.set_chords(A + A2 + B + A2 + C + A2)
    mC = "E5:2 G5:1 E5:2 C5:1 D5:1 G5:1 B5:1 A5:3 B5:2 G5:1 E5:2 C6:1 C6:1 B5:1 A5:1 F#5:2 D5:1"
    mA = "B4:1 D5:1 G5:1 F#5:2 A5:1 G5:1.5 F#5:0.5 E5:1 E5:2 D5:1 D5:1 G5:1 B5:1 B5:2 A5:0.5 G5:0.5 A5:1.5 G5:0.5 E5:1 F#5:2 R:1"
    mA2 = "B4:1 D5:1 G5:1 F#5:2 A5:1 G5:1.5 F#5:0.5 E5:1 E5:2 C6:1 B5:1 A5:1 G5:1 A5:1.5 G5:0.5 F#5:1 G5:3 R:1 D5:1 E5:1"
    mB = "G5:2 E5:1 F#5:2 A5:1 D6:2 B5:1 G5:2 B5:1 C6:1.5 B5:0.5 A5:1 A5:1 F#5:1 D5:1 E5:1 G5:1 B5:1 A5:2 R:1"
    fl = s.track("flute", FLUTE, gain=1.0, pan=-0.1)
    check(s.melody(fl, mA, 0, vel=90), s, 0, 8)
    acc = s.track("accordion", ACCORDION, gain=0.7, pan=0.25)
    check(s.melody(acc, mA2, 8, vel=86), s, 8, 8)
    vio = s.track("violin", VIOLIN, gain=0.85, pan=0.15, send=1.2)
    check(s.melody(vio, mB, 16, vel=92, legato=1.0), s, 16, 8)
    s.melody(fl, mA2, 24, vel=92)
    s.melody(acc, s.harmony_line(mA2, 24), 24, vel=74)
    glock = s.track("glock", GLOCK, gain=0.35, pan=0.4)
    s.melody(glock, mA2, 24, vel=70, octave_shift=1, legato=0.5)
    # Walzer-Begleitung: Bass auf 1, Pizzicato auf 2+3
    bass = s.track("bass", ACBASS, gain=0.9)
    s.bass(bass, range(48), [(0, "r", 1)], octave=2, vel=96)
    piz = s.track("pizz", PIZZ, gain=0.75, pan=0.3)
    for bi in range(48):
        for sym, sb, d in s.chords[bi]:
            from music_engine import chord
            root, ivs, _ = chord(sym)
            for off in (1, 2):
                for iv in ivs[:3]:
                    s.add(piz, sb + off, 0.4, 12 * 5 + ((root + iv) % 12) + (12 if (root + iv) % 12 < 5 else 0), 66)
    cl = s.track("clarinet", CLARINET, gain=0.85, pan=-0.2, send=1.3)
    check(s.melody(cl, mC, 32, vel=88, legato=1.0), s, 32, 8)
    s.melody(vio, s.harmony_line(mC, 32), 32, vel=70, legato=1.0)
    ob = s.track("oboe", OBOE, gain=0.8, pan=0.2)
    s.melody(ob, mA2, 40, vel=88)
    s.melody(fl, mA2, 40, vel=80, octave_shift=1, legato=0.8)
    gtr = s.track("guitar", NYLON, gain=0.6, pan=-0.3)
    s.strum(gtr, range(8, 16), [(0, 1, "d"), (1, 0.5, "d"), (1.5, 0.5, "u"), (2, 1, "d")], octave=3, vel=66)
    s.strum(gtr, range(24, 32), [(0, 1, "d"), (1, 0.5, "d"), (1.5, 0.5, "u"), (2, 1, "d")], octave=3, vel=70)
    harp = s.track("harp", HARP, gain=0.7, pan=-0.35)
    s.arp(harp, list(range(16, 24)) + list(range(32, 40)), step=0.5, order=(0, 1, 2, 3, 4, 5), octave=3, vel=68, span=2)
    s.strum(gtr, range(40, 48), [(0, 1, "d"), (1, 0.5, "d"), (1.5, 0.5, "u"), (2, 1, "d")], octave=3, vel=64)
    strs = s.track("strings", SLOWSTR, gain=0.55, send=1.3)
    s.pad(strs, range(16, 48), octave=4, vel=56)
    dr = s.track("perc", 0, drums=True, gain=0.55, human=0.004)
    s.drums(dr, range(48), {TAMB: "..o.o.", TRIANGLE: "x....."}, vel=70, steps=6)
    return s


# ================================================================== Wiesen (Abenteuer)
def field():
    s = Song("field", 136, 4, reverb=1.4, wet=0.18)
    A = ["F", "C", "Dm", "Bb", "F", "C", "Bb", "C"]
    B = ["Dm", "Bb", "F", "C", "Dm", "Bb", "Gm", "C"]
    C = ["Bb", "C", "Am", "Dm", "Bb", "C", "Bb", "Csus4 C"]
    D = ["Dm", "Am", "Bb", "F", "Gm", "Dm", "Bb", "C"]
    s.set_chords(A + A + B + C + D)
    mD = "F5:3 E5:1 E5:2 C5:2 D5:1 F5:1 Bb5:2 A5:4 G5:1 Bb5:1 D6:2 C6:2 A5:2 Bb5:1 A5:1 G5:1 F5:1 G5:2 E5:2"
    mA = "C5:0.5 F5:0.5 A5:1 G5:0.5 F5:0.5 G5:1 E5:1.5 C5:0.5 G5:2 F5:0.5 A5:0.5 D6:1 C6:0.5 A5:0.5 F5:1 D5:1.5 F5:0.5 Bb5:1 A5:1 " \
         "A5:1 C6:1 A5:0.5 G5:0.5 F5:1 G5:1.5 E5:0.5 C5:1 E5:1 F5:1 D5:1 Bb5:1 A5:0.5 G5:0.5 G5:3 R:1"
    mA2 = mA.rsplit(" F5:1 D5:1 Bb5:1 A5:0.5 G5:0.5 G5:3 R:1", 1)[0] + " D6:1 C6:1 Bb5:1 G5:1 C6:3 R:1"
    mB = "A5:2 F5:1 D5:1 F5:1.5 D5:0.5 Bb4:2 C5:1 F5:1 A5:1 C6:1 Bb5:1.5 A5:0.5 G5:2 A5:1 D6:1 C6:1 A5:1 Bb5:1.5 A5:0.5 F5:2 G5:1 Bb5:1 D6:1 C6:0.5 Bb5:0.5 C6:2 Bb5:1 G5:1"
    mC = "D6:4 E6:2 C6:2 C6:3 A5:1 D6:2 A5:2 Bb5:2 D6:2 C6:2 G5:2 F5:1 G5:1 A5:1 Bb5:1 C6:2 R:2"
    lead = s.track("whistle", PANFLUTE, gain=0.95, pan=-0.05)
    check(s.melody(lead, mA, 0, vel=92), s, 0, 8)
    fl = s.track("flute", FLUTE, gain=0.9, pan=0.05)
    check(s.melody(fl, mA2, 8, vel=94), s, 8, 8)
    s.melody(fl, s.harmony_line(mA2, 8), 8, vel=70)
    vio = s.track("violin", STRINGS, gain=0.95, pan=0.1, send=1.2)
    check(s.melody(vio, mB, 16, vel=98), s, 16, 8)
    br = s.track("horns", HORN, gain=0.85, pan=-0.2)
    check(s.melody(br, mC, 24, vel=96, legato=1.0), s, 24, 8)
    s.melody(vio, mC, 24, vel=84, octave_shift=-1, legato=1.0)
    cel = s.track("piano2", PIANO, gain=0.75, pan=-0.1, send=1.3)
    check(s.melody(cel, mD, 32, vel=84, legato=1.0), s, 32, 8)
    s.melody(vio, s.harmony_line(mD, 32), 32, vel=66, octave_shift=-1, legato=1.0)
    gtr = s.track("guitar", STEEL, gain=0.65, pan=-0.35)
    s.strum(gtr, range(32), [(0, 0.5, "d"), (1, 0.5, "d"), (1.5, 0.5, "u"), (2.5, 0.5, "u"), (3, 0.5, "d"), (3.5, 0.5, "u")], octave=3, vel=68)
    bass = s.track("bass", FINGERBASS, gain=0.9)
    s.bass(bass, range(32, 40), [(0, "r", 2), (2, "5", 2)], octave=2, vel=80)
    s.bass(bass, range(32), [(0, "r", 0.5), (0.5, "r", 0.5), (1, "8", 0.5), (1.5, "r", 0.5), (2, "5", 0.5), (2.5, "r", 0.5), (3, "8", 0.5), (3.5, "5", 0.5)], octave=2, vel=92)
    pno = s.track("piano", PIANO, gain=0.5, pan=0.35)
    s.arp(pno, range(16, 32), step=0.5, order=(0, 2, 4, 2, 1, 3, 5, 3), octave=4, vel=62, span=2)
    strs = s.track("strings", SLOWSTR, gain=0.5, send=1.3)
    s.pad(strs, range(8, 40), octave=4, vel=54)
    s.arp(pno, range(32, 40), step=1.0, order=(0, 1, 2, 3), octave=3, vel=56, span=2, dur=3)
    dr = s.track("drums", 0, drums=True, gain=0.75, human=0.003)
    s.drums(dr, range(32, 39), {SHAKER: "o.o.o.o.o.o.o.o.", KICK: "x.......x......."}, vel=70)
    s.drums(dr, [39], {SNARE: "........x.x.xxxx", KICK: "x.......x......."}, vel=86)
    groove = {KICK: "x.....x.x.......", SNARE: "....x.......x...", HAT: "o.o.o.o.o.o.o.o.", TAMB: "........o......."}
    s.drums(dr, range(0, 31), groove, vel=92)
    s.drums(dr, [31], {KICK: "x.....x.x.......", SNARE: "....x...x.x.xxxx", HAT: "o.o.o.o........."}, vel=92)
    for b in (0, 8, 16, 24):
        s.add(dr, b * 4, 1, CRASH, 90)
    return s


# ================================================================== Flüsterwald
def forest():
    s = Song("forest", 92, 4, reverb=2.4, wet=0.3)
    A = ["Dm9", "C", "Bbmaj7", "C", "Dm9", "Am7", "Bbmaj7", "Asus4 A"]
    B = ["Gm7", "Am7", "Bbmaj7", "C", "Gm7", "Am7", "Bbmaj7", "Asus4 A"]
    s.set_chords(A + B + A + B)
    mA = "A4:1 D5:1 E5:1 F5:1 E5:2 G5:1 E5:1 D5:3 F5:1 E5:2 C5:2 A4:1 D5:1 F5:1 A5:1 G5:2 E5:1 C5:1 D5:1.5 E5:0.5 F5:1 D5:1 E5:2 C#5:2"
    mB = "Bb4:1 D5:1 F5:2 E5:1 G5:1 A5:2 A5:1.5 G5:0.5 F5:1 D5:1 E5:3 G5:1 F5:2 D5:1 Bb4:1 C5:1 E5:1 A5:2 F5:1 E5:1 D5:1 F5:1 E5:4"
    ob = s.track("oboe", OBOE, gain=0.85, pan=-0.15, send=1.2)
    check(s.melody(ob, mA, 0, vel=86, legato=1.0), s, 0, 8)
    cl = s.track("clarinet", CLARINET, gain=0.85, pan=0.15, send=1.2)
    check(s.melody(cl, mB, 8, vel=86, legato=1.0), s, 8, 8)
    pf = s.track("panflute", PANFLUTE, gain=0.8, pan=-0.1, send=1.3)
    check(s.melody(pf, mA, 16, vel=88, legato=1.0), s, 16, 8)
    s.melody(cl, s.harmony_line(mA, 16), 16, vel=66, legato=1.0)
    s.melody(ob, mB, 24, vel=84, legato=1.0)
    s.melody(pf, mB, 24, vel=62, octave_shift=1, legato=1.0)
    kal = s.track("kalimba", KALIMBA, gain=0.6, pan=0.35)
    s.arp(kal, range(32), step=0.5, order=(0, 2, 4, 1, 3, 5, 2, 4), octave=4, vel=66, span=2)
    cel = s.track("celesta", CELESTA, gain=0.4, pan=-0.4, send=1.5)
    s.arp(cel, range(16, 32), step=1.0, order=(4, 2, 5, 3), octave=5, vel=55, span=2, dur=2.5)
    harp = s.track("harp", HARP, gain=0.6, pan=-0.3)
    s.arp(harp, range(32), step=2.0, order=(0, 1), octave=2, vel=72, span=2, dur=4)
    pad = s.track("pad", PAD_WARM, gain=0.55, send=1.4)
    s.pad(pad, range(32), octave=3, vel=58)
    bass = s.track("bass", FINGERBASS, gain=0.75)
    s.bass(bass, range(32), [(0, "r", 1.5), (1.5, "5", 0.5), (2, "r", 2)], octave=2, vel=84)
    dr = s.track("perc", 0, drums=True, gain=0.5, human=0.005)
    s.drums(dr, range(32), {SHAKER: "o.o.o.o.o.o.o.o.", CLAVES: "x.......x..x....", TOM_L: "......x........."}, vel=74)
    return s


# ================================================================== Wüste
def desert():
    s = Song("desert", 100, 4, reverb=1.9, wet=0.24)
    A = ["E", "F", "E", "Dm", "E", "F", "Dm", "E"]
    B = ["Am", "G", "F", "E", "Am", "G", "F", "E"]
    s.set_chords(A + B + A + B)
    mA = "E5:0.5 F5:0.5 G#5:1 F5:0.5 E5:0.5 E5:1 A5:1 G#5:0.5 F5:0.5 E5:1 F5:1 G#5:1.5 A5:0.5 B5:1 A5:0.5 G#5:0.5 F5:1 E5:0.5 D5:0.5 E5:2 " \
         "B4:0.5 E5:0.5 F5:0.5 G#5:0.5 A5:1 B5:1 C6:1.5 B5:0.5 A5:1 G#5:1 A5:1 F5:1 D5:1 F5:1 E5:3 R:1"
    mB = "C6:2 B5:1 A5:1 B5:2 A5:1 G5:1 A5:1.5 G#5:0.5 F5:1 E5:1 G#5:3 R:1 E5:1 A5:1 C6:1 E6:1 D6:2 B5:1 G5:1 C6:1 B5:0.5 A5:0.5 G#5:1 F5:1 E5:4"
    sit = s.track("sitar", SITAR, gain=0.85, pan=-0.1)
    check(s.melody(sit, mA, 0, vel=94), s, 0, 8)
    ob = s.track("oboe", OBOE, gain=0.8, pan=0.15, send=1.2)
    check(s.melody(ob, mB, 8, vel=90, legato=1.0), s, 8, 8)
    s.melody(sit, mA, 16, vel=96)
    fl = s.track("flute", FLUTE, gain=0.5, pan=0.3)
    s.melody(fl, mA, 16, vel=74, octave_shift=1)
    vio = s.track("strings", STRINGS, gain=0.9, pan=0.05, send=1.2)
    s.melody(vio, mB, 24, vel=92, legato=1.0)
    s.melody(ob, s.harmony_line(mB, 24), 24, vel=70, legato=1.0)
    drone = s.track("drone", CELLO, gain=0.6, send=1.3)
    for b in range(0, 32, 2):
        s.add(drone, b * 4, 8, midi("E2"), 70)
        s.add(drone, b * 4, 8, midi("B2"), 62)
    koto = s.track("koto", KOTO, gain=0.55, pan=0.35)
    for b in range(32):
        for i, n in enumerate(["E4", "F4", "E4", "G#4", "E4", "F4", "A4", "G#4"]):
            if (b // 8) % 2 == 0 or i % 2 == 0:
                s.add(koto, b * 4 + i * 0.5, 0.4, midi(n), 64 + (8 if i == 0 else 0))
    bass = s.track("bass", ACBASS, gain=0.85)
    s.bass(bass, range(32), [(0, "r", 1), (1.5, "r", 0.5), (2, "5", 1), (3, "r", 0.5)], octave=2, vel=90)
    pad = s.track("pad", PAD_BOWED, gain=0.4, send=1.4)
    s.pad(pad, range(8, 16), octave=4, vel=52)
    s.pad(pad, range(24, 32), octave=4, vel=52)
    dr = s.track("darbuka", 0, drums=True, gain=0.75, human=0.004)
    s.drums(dr, range(32), {CONGA_L: "x.....x...x.....", CONGA_M: "..o.o...o...o.oo", BONGO_H: ".......o.......o", TAMB: "x...x...x...x...", TRIANGLE: "x..............."}, vel=88)
    return s


# ================================================================== Kristallhöhle
def cave():
    s = Song("cave", 70, 4, reverb=4.2, wet=0.42)
    A = ["Cm", "Cm", "Abmaj7", "Abmaj7", "Fm", "Fm", "G", "G"]
    B = ["Ebmaj7", "Bb", "Cm", "Ab", "Fm", "Db", "G", "G"]
    s.set_chords(A + B + A)
    mA = "R:4 G5:1.5 Eb5:0.5 D5:1 C5:1 Eb5:3 R:1 C5:1 Eb5:1 G5:1 Ab5:1 G5:2 F5:1 Ab5:1 C6:3 R:1 B5:2 D6:1 B5:1 G5:4"
    mB = "G4:2 Bb4:2 D5:2 F5:2 Eb5:3 D5:1 C5:4 Ab4:2 C5:2 F5:2 Ab5:2 G5:2 F5:1 D5:1 B4:4"
    mb = s.track("musicbox", MUSICBOX, gain=0.7, pan=-0.2, send=1.6)
    check(s.melody(mb, mA, 0, vel=80), s, 0, 8)
    vc = s.track("cello", CELLO, gain=0.9, pan=0.1, send=1.3)
    check(s.melody(vc, mB, 8, vel=86, octave_shift=-1, legato=1.0), s, 8, 8)
    ch = s.track("choirlead", OOHS, gain=0.6, send=1.6)
    s.melody(ch, mB, 8, vel=70, legato=1.0)
    cel = s.track("celesta", CELESTA, gain=0.75, pan=0.25, send=1.6)
    check(s.melody(cel, mA, 16, vel=84), s, 16, 8)
    s.melody(mb, s.harmony_line(mA, 16), 16, vel=60)
    choir = s.track("choir", PAD_CHOIR, gain=0.6, send=1.5)
    s.pad(choir, range(24), octave=4, vel=56)
    low = s.track("lowstrings", SLOWSTR, gain=0.6, send=1.2)
    s.bass(low, range(24), [(0, "r", 4)], octave=2, vel=72)
    crys = s.track("crystal", FX_CRYSTAL, gain=0.35, pan=0.4, send=2.0)
    s.arp(crys, range(24), step=2.0, order=(4, 2), octave=5, vel=58, span=2, dur=2)
    tp = s.track("timpani", TIMPANI, gain=0.6, send=1.2)
    for b in (7, 15, 23):
        for i in range(12):
            s.add(tp, b * 4 + 1 + i * 0.25, 0.25, midi("G2"), 45 + i * 4)
    for b in (0, 8, 16):
        s.add(tp, b * 4, 2, midi("C2"), 90)
    return s


# ================================================================== Boss
def boss():
    s = Song("boss", 158, 4, reverb=1.6, wet=0.2)
    A = ["Dm", "Dm", "Bb", "C", "Dm", "Dm", "Bb", "A"]
    B = ["Gm", "Dm", "Bb", "A", "Gm", "Dm", "Bb", "A"]
    C = ["F", "C", "Dm", "Bb", "F", "C", "Bb", "A"]
    s.set_chords(A + A + B + C)
    mA = "D5:1.5 F5:0.5 A5:2 G5:1 F5:1 E5:1 D5:1 F5:1.5 D5:0.5 Bb4:2 C5:1 E5:1 G5:2 A5:1.5 G5:0.5 F5:1 A5:1 D6:3 C6:0.5 A5:0.5 Bb5:1.5 A5:0.5 G5:1 F5:1 E5:2 C#5:2"
    mB = "D6:2 Bb5:2 A5:2 F5:2 G5:1 A5:1 Bb5:1 D6:1 C#6:4 G5:2 Bb5:2 A5:1 F5:1 D5:2 F5:1 G5:1 A5:1 Bb5:1 A5:2 E5:1 C#5:1"
    mC = "C5:1 F5:1 A5:2 G5:1.5 E5:0.5 C5:2 D5:1 F5:1 A5:1 D6:1 C6:2 Bb5:2 A5:1.5 C6:0.5 F6:2 E6:2 C6:2 D6:1 C6:1 Bb5:1 A5:1 A5:2 C#6:2"
    hn = s.track("horns", BRASS, gain=0.85, pan=-0.15)
    check(s.melody(hn, mA, 8, vel=100, legato=0.9), s, 8, 8)
    tr = s.track("trumpet", TRUMPET, gain=0.7, pan=0.15)
    s.melody(tr, mA, 8, vel=94, legato=0.85)
    vio = s.track("violins", STRINGS, gain=1.0, pan=0.1)
    check(s.melody(vio, mB, 16, vel=104, legato=1.0), s, 16, 8)
    s.melody(vio, mB, 16, vel=86, octave_shift=-1, legato=1.0)
    check(s.melody(hn, mC, 24, vel=104, legato=0.95), s, 24, 8)
    s.melody(tr, mC, 24, vel=98, legato=0.9)
    s.melody(vio, mC, 24, vel=90, octave_shift=1, legato=1.0)
    # Streicher-Ostinato
    ost = s.track("ostinato", STRINGS, gain=0.65, pan=-0.3)
    from music_engine import chord
    for bi in range(32):
        sym = s.chords[bi][0][0]
        root, ivs, _ = chord(sym)
        r = 12 * 4 + root
        seq = [r, r, r + 7, r, r + ivs[1], r, r + 7, r]
        for i, n in enumerate(seq):
            s.add(ost, bi * 4 + i * 0.5, 0.35, n, 82 + (10 if i % 4 == 0 else 0))
    choir = s.track("choir", CHOIR, gain=0.7, send=1.4)
    s.pad(choir, range(8, 32), octave=4, vel=72)
    gt = s.track("guitar", DISTGTR, gain=0.38, pan=0.35)
    for bi in range(32):
        root = chord(s.chords[bi][0][0])[0]
        for off in (0, 0.5, 1.5, 2, 3, 3.5):
            for iv in (0, 7, 12):
                s.add(gt, bi * 4 + off, 0.4, 12 * 3 + root + iv + (12 if root < 4 else 0), 90)
    bass = s.track("bass", FINGERBASS, gain=0.85)
    s.bass(bass, range(32), [(i * 0.5, "r", 0.5) for i in range(8)], octave=1, vel=96)
    hit = s.track("hits", BRASS, gain=0.6)
    s.pad(hit, [0, 1, 4, 5], octave=4, vel=100)
    tp = s.track("timpani", TIMPANI, gain=0.85)
    for bi in range(32):
        root = chord(s.chords[bi][0][0])[0]
        s.add(tp, bi * 4, 1, 12 * 3 + root - (12 if root > 6 else 0), 104)
        s.add(tp, bi * 4 + 2.5, 0.5, 12 * 3 + root - (12 if root > 6 else 0), 80)
    dr = s.track("drums", 0, drums=True, gain=0.85, human=0.002)
    beat = {KICK: "x.x...x.x.x...x.", SNARE: "....x.......x...", HAT: "x.x.x.x.x.x.x.x.", TOM_L: "..............o."}
    s.drums(dr, [b for b in range(32) if b % 8 != 7], beat, vel=100)
    s.drums(dr, [b for b in range(32) if b % 8 == 7], {KICK: "x.x...x.x.......", SNARE: "....x...x.x.xxxx", TOM_M: "............x...", TOM_L: ".............x.x"}, vel=100)
    for b in (0, 8, 16, 24):
        s.add(dr, b * 4, 1, CRASH, 100)
    return s


# ================================================================== Jingles
def jingle_levelup():
    s = Song("levelup", 150, 4, reverb=1.6, wet=0.25)
    s.set_chords(["Bb", "Bb"])
    tr = s.track("trumpet", TRUMPET, gain=0.9)
    s.melody(tr, "F5:0.5 Bb5:0.5 D6:0.5 F6:2.5", 0, vel=104)
    gl = s.track("glock", GLOCK, gain=0.6)
    s.melody(gl, "F6:0.5 Bb6:0.5 D7:0.5 F7:2.5", 0, vel=96)
    st = s.track("strings", STRINGS, gain=0.7)
    for n in ("Bb3", "F4", "D5", "F5"):
        s.add(st, 1.5, 3, midi(n), 92)
    hp = s.track("harp", HARP, gain=0.6)
    for i, n in enumerate(["Bb4", "D5", "F5", "Bb5", "D6", "F6", "Bb6"]):
        s.add(hp, 1.5 + i * 0.12, 2, midi(n), 80)
    dr = s.track("cym", 0, drums=True, gain=0.6)
    s.add(dr, 1.5, 1, CRASH, 90)
    return s


def jingle_jobchange():
    s = Song("jobchange", 112, 4, reverb=2.2, wet=0.3)
    s.set_chords(["C", "C", "F G", "C"])
    br = s.track("brass", BRASS, gain=0.9)
    s.melody(br, "G4:0.33 G4:0.33 G4:0.34 C5:1 E5:1 G5:1.33 E5:0.67 G5:1 C6:4", 0, vel=104)
    tr = s.track("trumpet", TRUMPET, gain=0.7)
    s.melody(tr, "R:2 G5:1 C6:1.33 G5:0.67 C6:1 E6:4", 0, vel=100)
    ch = s.track("choir", CHOIR, gain=0.7)
    for n in ("C4", "E4", "G4", "C5"):
        s.add(ch, 5, 4, midi(n), 90)
    st = s.track("strings", STRINGS, gain=0.8)
    s.pad(st, range(4), octave=3, vel=80)
    tp = s.track("timpani", TIMPANI, gain=0.9)
    for i in range(16):
        s.add(tp, 3 + i * 0.125, 0.125, midi("G2"), 60 + i * 3)
    s.add(tp, 5, 2, midi("C3"), 115)
    dr = s.track("cym", 0, drums=True, gain=0.7)
    s.add(dr, 5, 1, CRASH, 110)
    s.set_chords(["C", "C", "F G", "C", "C"])
    return s


def jingle_death():
    s = Song("death", 60, 4, reverb=3.0, wet=0.4)
    s.set_chords(["Am", "F E"])
    st = s.track("strings", SLOWSTR, gain=0.9)
    s.melody(st, "E5:1 D5:1 C5:1 B4:1 C5:1 B4:0.5 A4:0.5 G#4:2", 0, vel=86, legato=1.05)
    pad = s.track("pad", SLOWSTR, gain=0.6)
    s.pad(pad, range(2), octave=3, vel=70)
    pn = s.track("piano", PIANO, gain=0.6)
    s.melody(pn, "A3:4 F3:2 E3:2", 0, vel=70)
    return s


def jingle_mvp():
    s = Song("mvp", 140, 4, reverb=2.0, wet=0.28)
    s.set_chords(["C", "Ab Bb", "C", "C"])
    tr = s.track("trumpet", TRUMPET, gain=0.9)
    s.melody(tr, "C5:0.33 C5:0.33 C5:0.34 C5:1 Ab4:1 Bb4:1 C5:0.67 Bb4:0.33 C5:4", 0, vel=108)
    br = s.track("brass", BRASS, gain=0.8)
    s.melody(br, "E4:0.33 E4:0.33 E4:0.34 E4:1 C4:1 D4:1 E4:0.67 D4:0.33 E4:4", 0, vel=100)
    st = s.track("strings", STRINGS, gain=0.7)
    s.pad(st, range(4), octave=3, vel=84)
    tp = s.track("timpani", TIMPANI, gain=0.9)
    for b in (0, 1, 2, 3.33, 4):
        s.add(tp, b, 0.5, midi("C3"), 108)
    dr = s.track("cym", 0, drums=True, gain=0.7)
    s.add(dr, 4, 1, CRASH, 110)
    s.add(dr, 0, 1, CRASH, 90)
    return s


def jingle_jobup():
    s = Song("jobup", 160, 4, reverb=1.8, wet=0.3)
    s.set_chords(["C"])
    gl = s.track("glock", GLOCK, gain=0.8)
    s.melody(gl, "C6:0.5 E6:0.5 G6:0.5 C7:2", 0, vel=96)
    cel = s.track("celesta", CELESTA, gain=0.6)
    s.melody(cel, "G5:0.5 C6:0.5 E6:0.5 G6:2", 0, vel=90)
    return s


SONGS = {"title": title, "town": town, "field": field, "forest": forest, "desert": desert, "cave": cave, "boss": boss}
JINGLES = {"levelup": jingle_levelup, "jobchange": jingle_jobchange, "death": jingle_death, "mvp": jingle_mvp, "jobup": jingle_jobup}

if __name__ == "__main__":
    which = sys.argv[1:] or list(SONGS) + list(JINGLES)
    for name in which:
        if name in SONGS:
            s = SONGS[name]()
            x = s.render(tail=6.0, loop=True)
            save(x, os.path.join(OUT, f"{name}.ogg"), q=4)
        else:
            s = JINGLES[name]()
            x = s.render(tail=4.0, loop=False)
            save(x, os.path.join(OUT, f"j_{name}.ogg"), q=5)
        print(f"{name}: {len(x) / 44100:.1f}s")
