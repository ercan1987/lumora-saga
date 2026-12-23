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
# Skills (tools/skills/build.py) und eigene Berufsnamen (tools/i18n/job_names.py)
sk = os.path.join(here, 'skills_en.tsv')
if os.path.exists(sk):
    for line in open(sk, encoding='utf-8').read().split('\n'):
        if line.strip() and '\t' in line:
            de, en = line.split('\t', 1)
            out[unesc(de)] = unesc(en)
sys.path.insert(0, here)
import job_names  # noqa: E402
for de, en, dde, den in job_names.JOBS.values():
    out[de] = en
    out[dde] = den
out[job_names.MOUNT[0]] = job_names.MOUNT[1]
# Texte, in denen das Reittier umbenannt wurde: alte Übersetzung übernehmen
for de, en in list(out.items()):
    if 'Peco' in de:
        out[de.replace('Peco', job_names.MOUNT[0])] = en.replace('Peco', job_names.MOUNT[1])
out['Sana heilt dich und schenkt dir Kerzenwärme und flinkes Licht.'] = 'Sana heals you and grants you Candle Warmth and Swift Light.'
# Platzhalter-Prüfung: gleiche Anzahl Formatangaben
ph = re.compile(r'%[-+0-9.]*[dsf]')
bad = [(k, v) for k, v in out.items() if len(ph.findall(k)) != len(ph.findall(v))]
for k, v in bad:
    print('PLATZHALTER?', repr(k), '->', repr(v))
os.makedirs('assets/i18n', exist_ok=True)
json.dump(out, open('assets/i18n/en.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
print(len(out), 'Einträge')
sys.exit(1 if bad else 0)
