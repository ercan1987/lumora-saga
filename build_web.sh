#!/usr/bin/env bash
# Exportiert den Web-Build nach docs/ und hängt eine Versionsnummer an index.pck,
# damit Browser nach einem Update nicht die alte Version aus dem Cache laden.
set -e
GODOT="${GODOT:-godot}"
BUILD_ID="$(date +%Y%m%d%H%M%S)"
sed -i "s|^html/head_include=.*|html/head_include=\"<script src='https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/dist/umd/supabase.js'></script><script src='lumora_net.js?v=${BUILD_ID}'></script><script>(function(){var v='${BUILD_ID}';var f=window.fetch;window.fetch=function(u,o){if(typeof u==='string'\&\&/\\\\.pck\$/.test(u)){u+='?v='+v;}return f.call(this,u,o);};})();</script>\"|" export_presets.cfg
"$GODOT" --headless --path . --export-release "Web" docs/index.html
cp web/lumora_net.js docs/lumora_net.js
echo "Build $BUILD_ID exportiert."
# Beschreibung für Vorschauen/Suche einfügen
sed -i 's|</title>|</title>\n<meta name="claude:search" content="Lumora Saga ist ein klassisches 2D-Fantasy-Rollenspiel im Browser mit Pixelgrafik. Man erstellt einen Novizen, levelt durch Monsterkämpfe, wählt Berufe wie Schwertkämpfer, Magier oder Bogenschütze und erkundet Stadt, Wiesen, Wald, Wüste und Kristallhöhlen. Ähnlich klassischen MMORPGs mit Job-System, Statuspunkten, Skills, Karten und Verfeinern.">|' docs/index.html
rm -f docs/*.import
touch docs/.gdignore
