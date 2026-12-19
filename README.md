# Lumora Saga

Klassisches 2D-Abenteuer-RPG im Browser (Godot 4.8, HTML5) – inspiriert von den Systemen alter Online-RPGs,
mit eigenen Namen, eigener Welt und eigener Pixelgrafik.

## Features
- Charaktererstellung mit Stat-Paaren (STR/INT, AGI/LUK, VIT/DEX) und Hexagon-Anzeige
- 6 Stats, Base-Level 99, Job-Level, Statuspunkt-Kosten steigen mit dem Wert
- Novize → 6 erste Berufe → 6 zweite Berufe (Jobwechsel bei Jobmeisterin Elva)
- 45 Skills (Passiv, Nahkampf, Fernkampf, Bolts, Flächenzauber, Heilung, Buffs, Stehlen)
- Kampf: HIT/FLEE, Krit, perfektes Ausweichen, ASPD, Element- und Größentabellen, DEF/MDEF, Statuseffekte
- 18 Monster inkl. MVP-Boss, Drops, Karten mit Effekten, Verfeinern (+1 bis +10, Bruchgefahr)
- Stadt mit Händlerin, Schmied, Reisedienst (Speichern/Teleport), Heilerin, Wache
- 6 Karten: Stadt, Wiesen, Wald, Wüste, 2 Höhlenebenen; Minimap, Chat-Log, Hotbar 1–9, Sitzen
- Speichern im Browser (automatisch) + Cloud-Speicherstand, Konto-Code für andere Geräte
- **Online-Mehrspieler** (Supabase Realtime): andere Spieler sehen, gemeinsame Monster (Karten-Host), Chat (Lokal/Gruppe/Gilde/Alle/Flüstern),
  Gruppen mit EXP-Teilung, Gilden, Online-Liste, Rangliste
- **Audio**: 7 orchestrale Originalstücke (GeneralUser-GS-Soundfont), dynamische Bossmusik, 5 Jingles, 104 synthetisierte Soundeffekte,
  Umgebungsgeräusche je Gebiet, Höhlenhall, Lautstärkeregler

## Grafik (2.5D)

- 3D-Umgebung mit Pixel-Sprites (HD-2D-Stil): Gelände mit Texturen, Gras, Wasser, Licht, Schatten, Nebel, Tilt-Shift
- Kamera: rechte/mittlere Maustaste ziehen = drehen und neigen, Mausrad = Zoom, Tasten `,` `.` drehen, `Bild↑/↓` neigen, `Pos1` zurücksetzen; Handy: zwei Finger zum Zoomen, Knöpfe unter der Minikarte
- Sprites: `tools/gen_chars2.py` (Figuren), `tools/gen_mobs2.py` (Monster), Texturen `tools/gen_tex.py`, Titelbild `--shot_title`

## Bauen
```
python3 tools/gen_art.py      # Pixelgrafik neu erzeugen
python3 tools/gen_music.py    # Musik komponieren/rendern (braucht tinysoundfont + GeneralUser-GS.sf2)
python3 tools/gen_sfx.py      # Soundeffekte + Umgebung synthetisieren
GODOT=godot bash build_web.sh # Web-Export nach docs/
```

## Online-Backend
Schema und Funktionen: `backend/lumora_online.sql` (im Supabase-SQL-Editor ausführen).
Lokaler Mehrspieler-Test ohne Supabase: `node tools/relay.js 8790` und das Spiel mit `-- --relay=ws://127.0.0.1:8790 --slot=a` starten.
