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
- Speichern im Browser (automatisch)

## Bauen
```
python3 tools/gen_art.py      # Pixelgrafik neu erzeugen
GODOT=godot bash build_web.sh # Web-Export nach docs/
```
