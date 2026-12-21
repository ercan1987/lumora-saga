import re, glob, json, sys
files = sorted(glob.glob('scripts/*.gd'))
lit = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
out = {}
for f in files:
    if 'ro_tables' in f: continue
    src = open(f, encoding='utf-8').read()
    # strip shader code blocks
    src = re.sub(r'"""[\s\S]*?"""', '', src)
    for line in src.split('\n'):
        st = line.strip()
        if st.startswith('#') or st.startswith('##'): continue
        # drop comments at end (naive)
        for m in lit.finditer(line):
            s = m.group(1)
            if len(s) < 2: continue
            if not re.search(r'[A-Za-zÄÖÜäöüß]', s): continue
            if re.fullmatch(r'[a-z0-9_./:\-%]+', s): continue        # ids, paths, keys
            if s.startswith('res://') or s.startswith('user://') or s.startswith('--'): continue
            if re.fullmatch(r'[A-Z_0-9]+', s): continue
            if re.fullmatch(r'#?[0-9a-fA-F]{6,8}', s): continue
            if re.fullmatch(r'%[-0-9.]*[dsf]', s): continue
            if 'ui_' in s and ' ' not in s: continue
            # need a German-ish signal: space, umlaut, or Capitalised word
            if not (' ' in s or re.search(r'[ÄÖÜäöüß]', s) or re.match(r'[A-ZÄÖÜ][a-zäöüß]', s)): continue
            out.setdefault(s, f.split('/')[-1])
json.dump(out, open('/tmp/strings.json','w'), ensure_ascii=False, indent=0)
from collections import Counter
print(len(out), Counter(out.values()))
print(sum(len(k) for k in out))
