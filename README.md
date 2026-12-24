# Lumora Saga

Klassisches 2D-Abenteuer-RPG im Browser (Godot 4.8, HTML5) – inspiriert von den Systemen alter Online-RPGs,
mit eigenen Namen, eigener Welt und eigener Pixelgrafik.

## Features
- Charaktererstellung mit Stat-Paaren (STR/INT, AGI/LUK, VIT/DEX) und Hexagon-Anzeige
- 6 Stats, Base-Level 99, Job-Level, Statuspunkt-Kosten steigen mit dem Wert
- Novize → 6 erste Berufe → 6 zweite Berufe → Wiedergeburt → 6 transzendente Berufe (bei Jobmeisterin Elva)
- über 110 Skills (Passiv, Nahkampf, Fernkampf, Bolts, Flächenzauber, Heilung, Buffs, Stehlen)
- Kampf: HIT/FLEE, Krit, perfektes Ausweichen, ASPD, Element- und Größentabellen, DEF/MDEF, Statuseffekte
- 18 Monster inkl. MVP-Boss, Drops, Karten mit Effekten, Verfeinern (+1 bis +10, Bruchgefahr)
- Stadt mit Händlerin, Schmied, Reisedienst (Speichern/Teleport), Heilerin, Wache
- 6 Karten: Stadt, Wiesen, Wald, Wüste, 2 Höhlenebenen; Minimap, Chat-Log, Hotbar 1–9, Sitzen
- **Haustiere** wie in RO: 9 zähmbare Monster, Zähmungsköder (Chance steigt bei wenig HP), Eier, Hunger & Treue, Lieblingsfutter, Treue-Bonus, Kunststück, Umbenennen (Fenster: J)
- **Handel** zwischen Spielern (Angebot, OK-Sperre, Bestätigung, Gold), **Händler-Handwagen** (100 Plätze, bei Lia mieten, folgt sichtbar) und **Verkaufsstand** mit Ladenschild
- Sichtbare Kopfbedeckungen, Umhänge und Schilde
- **Wiedergeburt** bei Base 99 / Job 50 (100 Statuspunkte, +25% HP/SP) und 6 **transzendente Berufe** (Lordritter, Hochzauberer, Scharfschütze, Hohepriester, Assassinenkreuz, Weißschmied, Job-Level 70)
- **Kopfgeld-Aufträge** bei Wache Tomas (Jagen/Sammeln, Auftragsbuch L, Tracker), **Peco-Reiten** für Ritter, sichtbarer **Jägerfalke**, **Duelle** zwischen Spielern
- Speichern im Browser (automatisch) + Cloud-Speicherstand, Konto-Code für andere Geräte
- **Online-Mehrspieler** (Supabase Realtime): andere Spieler sehen, gemeinsame Monster (Karten-Host), Chat (Lokal/Gruppe/Gilde/Alle/Flüstern),
  Gruppen mit EXP-Teilung, Gilden, Online-Liste, Rangliste
- **Audio**: 7 orchestrale Originalstücke (GeneralUser-GS-Soundfont), dynamische Bossmusik, 5 Jingles, 104 synthetisierte Soundeffekte,
  Umgebungsgeräusche je Gebiet, Höhlenhall, Lautstärkeregler

## Grafik (2.5D-Pixelart)

- Pixelart-Renderer: Die 3D-Welt wird in niedriger Auflösung gerendert (1 Bildpunkt = 1 Sprite-Pixel), ganzzahlig ohne Glättung hochskaliert und die Kamera rastet aufs Pixelraster ein. Zoom in ganzen Pixelstufen.
- Pixelart-Texturen `tools/gen_pixtex.py`, Toon-Licht mit warmer Sonne und violetten Schatten, Pixel-Wasser mit Uferschaum
- Dorfleben: Bewohner, Hühner, Schmetterlinge, Schornsteinrauch (`tools/gen_critters.py`)
- Berufs-Kostüme als eigene Ebene (`tools/gen_costumes.py`): Hüte, Helme, Kapuzen, Roben, Umhänge, Rüstung, Schürzen, Köcher

- 3D-Umgebung mit Pixel-Sprites (HD-2D-Stil): Gelände mit Texturen, Gras, Wasser, Licht, Schatten, Nebel, Tilt-Shift
- Kamera: rechte/mittlere Maustaste ziehen = drehen und neigen, Mausrad = Zoom, Tasten `,` `.` drehen, `Bild↑/↓` neigen, `Pos1` zurücksetzen; Handy: zwei Finger zum Zoomen, Knöpfe unter der Minikarte
- Figuren: Sprites schauen wie in Ragnarok immer zur Kamera und sind unbeleuchtet (keine „Pappfiguren“)
- Monster `tools/gen_mobs2.py`, Texturen `tools/gen_tex.py`, Titelbild `--shot_title`

### Eigene Charakter-Sheets

`python3 tools/import_sheet.py <sheet.jpg> build` liest ein Sheet im Layout von
`tools/import/novice_sheet.jpg` (Idle 8, Laufen vorne/Seite/hinten je 6, Angriff 6), entfernt den
Hintergrund, löst die Waffe heraus und speichert ihre Griffposition als Hand-Anker
(`assets/chars_hd/base*.png`, `base.json`). Haare und Kleidung werden als eigene Ebenen getrennt,
damit Haarfarbe und Berufsfarben frei wählbar sind. Ein eigenes Sheet je Beruf kann als
`assets/chars_hd/<beruf>.png` (+ `_hair`, `_cloth`) abgelegt werden.

### Neue Figuren mit 8 Richtungen (chars8)
Stand 24.12.2026: Testfiguren der Sonnenklinge (weiblich/männlich) aus PixelLab, dazu Wache Tomas (PixelLab) und Fechtmeister Rado (SpriteCook).
Alle anderen Berufe nutzen noch die alten Figuren (`Chars.set8()` fällt automatisch zurück).

- Rohdaten: `tools/chars8/raw/<set>/{rotations,walk,attack}` (PixelLab: Export → ZIP, Ordner umbenennen)
- Bauen: `python3 tools/chars8/build.py` → `assets/chars8/<set>.png` (21 Spalten × 8 Richtungen) + `sets.json`
- Handpunkte je Bild und die führende Hand stehen in `tools/chars8/anchors.py` (alte Figuren: `assets/chars_hd/base.json` und `SIDE_ATK` in `char_sprites.gd`)
- Fehlt ein gezeichneter Angriff (Mann), wird ein Ersatz aus dem Standbild erzeugt; fehlende Westrichtungen werden gespiegelt
- Set-Namen: `<beruf>_f` / `<beruf>_m`, z. B. `knight_f`; ein neues Set wird ohne Codeänderung benutzt
- Test: `-- --autotest_chars8 --sex=f|m [--wpn=wp_glaive]` (Bilder in /tmp); im Spiel: Menü → Cheats → „Neue Figuren“
- Offen: Haarfarbe und Kopfschmuck wirken auf neue Figuren noch nicht; Figuren 64 px (Gratis-Grenze), Ziel 80 px

### Waffen (gelten für alle Berufe, Mitspieler und NPCs)
- **Bilder:** `python3 tools/weapons/draw.py [vorschau.png]` zeichnet alle 70 Waffen (8 Texturpixel je Spielpixel, ohne Kontur) nach `assets/weapons_hd/` + `weapons.json` (Griffpunkt, Länge, Schweiffarbe). Neue Waffe: eine Zeile in `W` ergänzen, Name = Item-ID.
- **Symbole:** danach `python3 tools/weapons/icons.py` → `assets/icons/weapons/`
- **Bewegung:** `scripts/weapon_rig.gd` – Waffe als räumlicher Vektor an einer gedämpften Feder. `STYLE` = Gewicht, Haltung, Biegung je Waffenart; `PATHS` = Hiebwege (slash, chop, thrust, jab, tap, aim, shoot, strum, lash). Schaden fällt auf `CONTACT` (40 % der Schlagdauer).
- **Zeichnen:** `scripts/weapon_draw.gd` – Shader tastet das Bild flächig ab, setzt eine 1 Pixel breite Kontur, biegt Peitschen und spannt Bogensehnen. Die Faust liegt als kleines Bild über dem Griff (`Chars._make_fists`).
- **Prüfen:** `godot --path . --fixed-fps 60 … -- --autotest_wpgame --job=knight --wpn=wp_runesword --act=idle,run,hit` legt Bildfolgen aus dem echten Spiel in /tmp/wg_*.png ab.

## Bauen
```
python3 tools/gen_art.py      # Pixelgrafik neu erzeugen
python3 tools/gen_music.py    # Musik komponieren/rendern (braucht tinysoundfont + GeneralUser-GS.sf2)
python3 tools/gen_sfx.py      # Soundeffekte + Umgebung synthetisieren
GODOT=godot bash build_web.sh # Web-Export nach docs/
```

## Online-Backend
Schema und Funktionen: `backend/lumora_online.sql` (im Supabase-SQL-Editor ausführen).
Datenbank: Supabase-Projekt **„games“** (Organisation „Games“, früher „concrete-combo“). Seit 24.12.2026 hat jedes Spiel dort einen eigenen Bereich:
Tabellen von Lumora Saga liegen im Schema `lumora_saga`, in `public` stehen nur die `lumora_*`-Funktionen, die das Spiel aufruft. Neue Tabellen deshalb nie in `public` anlegen.
Lokaler Mehrspieler-Test ohne Supabase: `node tools/relay.js 8790` und das Spiel mit `-- --relay=ws://127.0.0.1:8790 --slot=a` starten.


## Steam-Vorbereitung

- Desktop-Presets **Windows (Steam)** und **Linux (Steam)** (Feature `steam_release` blendet Cheats aus)
- GitHub Actions baut beide Versionen automatisch (`.github/workflows/desktop.yml`, Ergebnisse unter „Actions → Artifacts“)
- Einstellungen: Vollbild (F11 / Alt+Enter), VSync, FPS-Anzeige, Bildschirmwackeln, Lautstärken
- Controller: linker Stick laufen, A angreifen/sprechen/aufheben, B abbrechen, X sitzen, Y/Start Menü,
  Select Inventar, Steuerkreuz + LB/RB/LT/RT Schnellleiste, rechter Stick Kamera
- Errungenschaften (lokal + Steam über GodotSteam), Anleitung in `steam/README.md`

## Mechanik wie Ragnarok (Pre-Renewal)

- `scripts/ro_tables.gd`: Basis-ASPD je Beruf und Waffe, HP/SP-Wachstum, Tragkraft, Job-Bonusstatus je Job-Level
  und die Elementtabelle mit Stufen 1–4 – Zahlenwerte aus den offenen rAthena-Datenbanken (Pre-Renewal)
- Schaden: (Status-ATK + Waffen-ATK × Größe) × Skill% → DEF → + Verfeinerung + Meisterschaft → × Element;
  Kritische Treffer = maximaler Waffenschaden ohne DEF/FLEE; Magie mit MDEF und INT+VIT/2
- Monster mit Elementstufe (z. B. Wasser 3 ist immun gegen Feuer) und eigenem Statusprofil (flink, gepanzert, Zauberer …)
- Pfeile als Munition mit Elementen (Feuer, Wasser, Wind, Erde, Silber, Schatten)
- Zielanzeige: Element mit Stufe, Rasse, Größe, HP
- Karten wie in RO: Waffe (Rasse/Größe/Element, Zustand beim Angriff), Schild (Rassen-Abwehr), Umhang (Element-Abwehr),
  Kopf (Immunität), Rüstung (Rüstungselement); gleiche Kategorie addiert, verschiedene multipliziert
- Zustände: Gift, Betäubung, Frost, Blindheit, Stille, Schlaf, Fluch – mit RO-Widerständen (VIT/INT/MDEF/LUK)
- Verfeinern mit RO-Chancen je Waffenstufe, Überverfeinerung, Rüstung +0,7 DEF je Stufe

## Berufe (komplett wie RO 1)

- 1. Berufe: Schwertkämpfer, Magier, Bogenschütze, Akolyth, Dieb, Händler
- 2. Berufe: Ritter/Kreuzritter, Zauberer/Weiser, Jäger/Barde/Tänzerin, Priester/Mönch, Assassine/Schurke, Schmied/Alchemist
- Wiedergeburt: Lordritter, Paladin, Hochzauberer, Professor, Scharfschütze, Clown, Zigeunerin, Hohepriester, Champion,
  Assassinenkreuz, Pirscher, Weißschmied, Kreator
- Neue Waffentypen: Schlagring, Buch, Instrument, Peitsche (Basis-ASPD je Beruf aus rAthena, `tools/gen_ro_tables.py`)
- Mönch mit Geistkugeln, Dreifachschlag und Asura-Schlag; Weiser mit Waffenverzauberung; Schurke mit Entwaffnen und
  Gelegenheitsdieb; Kreuzritter mit Blocken und Schildskills; Barde/Tänzerin mit Liedern

## Monster-KI

- Monster zaubern mit Zauberzeit (Balken über dem Kopf), stampfen, heilen sich, werden wütend, panzern sich, teleportieren,
  springen hinter dich oder rufen Verstärkung (Kristallwyrm)
- Rudeltiere helfen einander, Sammler (Gelblob, Kobold, Fledermaus) heben Items auf und lassen sie beim Tod fallen

## Ausrüstung, Schmieden, Brauen

- Drei Kopfplätze (oben, Mitte, unten) mit Brillen, Masken, Pfeife, Rose …; Kopfkarten passen in alle drei
- Kartensets: bestimmte Kartenkombinationen geben Zusatzboni
- Schmied: Eisen und Stahl härten, Waffen schmieden – mit Elementherz und Sternenstaub, Name des Schmieds auf der Klinge
- Alchemist: Tränke, Säure- und Brandflaschen brauen (Mischschale, Kräuter, leere Flaschen)

## Oberfläche

- Charakterfenster mit Reitern (Status · Ausrüstung · Inventar · Skills · Haustier), Tab bzw. LB/RB blättert
- Inventar mit Detailansicht und Kartenslots, Ausrüstung mit Figurenvorschau, Zustands- und Buffanzeige unter der Info-Box
- Menü mit Reitern (Spiel · Klang · Grafik · Steuerung); Cheats (Testmodus) mit Reitern Charakter · Items · Kampf · Welt,
  u. a. Berufswechsel, Skills/Status zurücksetzen, Karten einzeln, Monster rufen, Ein-Schlag, Schadensrechnung im Chat, Kartenchance

## Balance (Ragnarok Pre-Renewal als Vorbild)

HIT = Lv + DEX, FLEE = Lv + AGI, Krit = 1 + LUK×0,3, ASPD nach RO-Formel, Waffenstufen 1–4 mit
DEX-abhängiger Schadensstreuung und Verfeinerungsbonus 2/3/5/7, VIT/MDEF/LUK als Statuswiderstand.
`--balance` druckt eine Simulation (Treffer bis zum Kill, Zeit bis zum Tod) für typische Builds.

## Grafik

- Handgemalte Pixeltexturen (128 px, `tools/gen_tex2.py`): Grasbüschel, Pflaster mit Lichtkante, Dachziegel, Blattwerk …
- Boden-Shader mit Schattenkante an Wegen, großflächiger Farbvariation, ziehenden Wolkenschatten und Sonnenflecken im Wald
- Waldkulisse bzw. Felsen rund um jede Karte, Zinnen auf der Stadtmauer, Marktstände mit Markise, Wimpelketten
- HD-2D-Nachbearbeitung: Tilt-Shift, Farbabstimmung (kühle Schatten, warme Lichter), Leuchten, Vignette je Gebiet
- Atmosphäre: Blütenblätter, Blätter, Pusteblumensamen, Lichtstrahlen im Wald
- Oberfläche: verzierte Goldrahmen (`tools/gen_ui_frames.py`), Schriften Nunito und Cinzel (SIL Open Font License, `assets/fonts/OFL.txt`)
