#!/usr/bin/env bash
# Exportiert den Web-Build nach docs/ und hängt eine Versionsnummer an index.pck,
# damit Browser nach einem Update nicht die alte Version aus dem Cache laden.
set -e
GODOT="${GODOT:-godot}"
BUILD_ID="$(date +%Y%m%d%H%M%S)"
sed -i "s|^html/head_include=.*|html/head_include=\"<script src='https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/dist/umd/supabase.js'></script><script src='lumora_net.js?v=${BUILD_ID}'></script><script>(function(){var v='${BUILD_ID}';var f=window.fetch;window.fetch=function(u,o){if(typeof u==='string'\&\&/\\\\.pck\$/.test(u)){u+='?v='+v;}return f.call(this,u,o);};})();</script>\"|" export_presets.cfg
# Musik liegt im Web neben dem Spiel (music/<name>.<hash>.ogg) statt im Paket – der Hash im
# Dateinamen sorgt dafür, dass Browser sie dauerhaft zwischenspeichern und nur Neues laden.
python3 - <<'PY'
import hashlib, json, os, glob, shutil
os.makedirs('docs/music', exist_ok=True)
man = {}
for f in sorted(glob.glob('assets/audio/music/*.ogg')):
    name = os.path.basename(f)[:-4]
    h = hashlib.md5(open(f, 'rb').read()).hexdigest()[:10]
    man[name] = h
    dst = 'docs/music/%s.%s.ogg' % (name, h)
    if not os.path.exists(dst):
        shutil.copyfile(f, dst)
keep = {'%s.%s.ogg' % (n, h) for n, h in man.items()}
for f in glob.glob('docs/music/*.ogg'):
    if os.path.basename(f) not in keep:
        os.remove(f)
json.dump(man, open('assets/audio/music_manifest.json', 'w'), indent=0, sort_keys=True)
print('Musik:', len(man), 'Stücke ausgelagert')
PY
"$GODOT" --headless --path . --export-release "Web" docs/index.html
cp web/lumora_net.js docs/lumora_net.js
echo "Build $BUILD_ID exportiert."
# Beschreibung für Vorschauen/Suche einfügen
sed -i 's|</title>|</title>\n<meta name="claude:search" content="Lumora Saga ist ein klassisches 2D-Fantasy-Rollenspiel im Browser mit Pixelgrafik. Man erstellt einen Novizen, levelt durch Monsterkämpfe, wählt Berufe wie Schwertkämpfer, Magier oder Bogenschütze und erkundet Stadt, Wiesen, Wald, Wüste und Kristallhöhlen. Ähnlich klassischen MMORPGs mit Job-System, Statuspunkten, Skills, Karten und Verfeinern.">|' docs/index.html
rm -f docs/*.import
touch docs/.gdignore
