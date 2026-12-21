"""Baut assets/i18n/en.json aus den Quelltext-Strings (tools/i18n/keys.json) und den Übersetzungen en_*.tsv.
Schlüssel und Texte werden wie GDScript-Literale entschlüsselt (\\n -> Zeilenumbruch)."""
import json, glob, os, re, sys
here = os.path.dirname(__file__)
keys = json.load(open(os.path.join(here, 'keys.json'), encoding='utf-8'))
def unesc(s):
    return s.replace('\\n', '\n').replace('\\t', '\t').replace('\\"', '"').replace('\\\\', '\\')
out = {}
for f in sorted(glob.glob(os.path.join(here, 'en_*.tsv'))):
    for line in open(f, encoding='utf-8').read().split('\n'):
        if not line.strip():
            continue
        i, en = line.split('\t', 1)
        de = keys[int(i)]
        if de == en:
            continue
        out[unesc(de)] = unesc(en)
# Zusätzliche Einträge direkt als „Deutsch<TAB>Englisch“ (lose Wörter in zusammengesetzten Texten)
ex = os.path.join(here, 'extra_en.tsv')
if os.path.exists(ex):
    for line in open(ex, encoding='utf-8').read().split('\n'):
        if line.strip() and '\t' in line:
            de, en = line.split('\t', 1)
            out[unesc(de)] = unesc(en)
# Platzhalter-Prüfung: gleiche Anzahl Formatangaben
ph = re.compile(r'%[-+0-9.]*[dsf]')
bad = [(k, v) for k, v in out.items() if len(ph.findall(k)) != len(ph.findall(v))]
for k, v in bad:
    print('PLATZHALTER?', repr(k), '->', repr(v))
os.makedirs('assets/i18n', exist_ok=True)
json.dump(out, open('assets/i18n/en.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
print(len(out), 'Einträge')
sys.exit(1 if bad else 0)
