"""Fasst die BAL-Zeilen aus tools/autotest_balance.gd zusammen (python3 tools/skills/report.py /tmp/bal.log)."""
import re, sys, json
rows = []
for line in open(sys.argv[1]):
    if not line.startswith("BAL "):
        continue
    head, base, aa, dps, use, skills = [p.strip() for p in line[4:].split(" | ")]
    job, L = head.split()
    m = re.search(r"DPS1=(\d+) DPS3=(\d+) TTK=([\d.]+)s", dps)
    a = re.search(r"AA=(\d+)/([\d.]+)s", aa)
    hp = int(re.search(r"hp=(\d+)", base).group(1))
    sk = {}
    for tok in skills.split():
        sid, _, rest = tok.partition(":")
        kv = dict(x.split("=") for x in rest.split(",") if "=" in x)
        sk[sid] = kv if kv else rest
    u1 = json.loads(use.split(" use3=")[0][5:])
    rows.append(dict(job=job, L=int(L), d1=int(m.group(1)), d3=int(m.group(2)), ttk=float(m.group(3)),
                     aa=int(a.group(1)) / float(a.group(2)), hp=hp, sk=sk, u1=u1))
mode = sys.argv[2] if len(sys.argv) > 2 else "sum"
if mode == "sum":
    for L in sorted({r["L"] for r in rows}):
        rs = sorted([r for r in rows if r["L"] == L], key=lambda r: -r["d1"])
        med = sorted(r["d1"] for r in rs)[len(rs) // 2]
        print(f"--- Level {L}  (Median DPS1 {med})")
        for r in rs:
            top = sorted(((k, int(v.get("dps", 0))) for k, v in r["sk"].items() if isinstance(v, dict) and "dps" in v), key=lambda x: -x[1])[:3]
            print(f"  {r['job']:14} DPS1 {r['d1']:6} ({r['d1']/med:4.2f}x) DPS3 {r['d3']:6} TTK {r['ttk']:5.1f}s AA {r['aa']:6.0f} HP {r['hp']:6}  top {top}")
elif mode == "zero":
    for r in rows:
        z = [k for k, v in r["sk"].items() if isinstance(v, dict) and "d1" in v and int(v["d1"]) == 0 and int(v["d3"]) == 0]
        other = [f"{k}:{v}" for k, v in r["sk"].items() if isinstance(v, str)]
        if z or other:
            print(r["job"], r["L"], "ZERO:", z, "INFO:", other)
