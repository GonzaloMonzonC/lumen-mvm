import sqlite3, collections, sys

db = sys.argv[1]
c = sqlite3.connect(db)
n = c.execute("select count(*) from _globals").fetchone()[0]
print("db:", db, "· filas:", n)

pref = collections.Counter()
for ns, sk in c.execute("select ns, subkey from _globals"):
    if isinstance(sk, str):
        sk = sk.encode()
    t = "num" if sk[0:1] == b"\x01" else ("str" if sk[0:1] == b"\x02" else "?" + repr(sk[0:1]))
    pref[(ns, t)] += 1
print("\n-- tipos por namespace:")
for k, v in sorted(pref.items()):
    print("  %-14s %-6s %d" % (k[0], k[1], v))

# Cuantos subkeys tienen ALGUN componente string que sea numero canonico
def parse_sk(sk):
    i = 0
    out = []
    while i < len(sk):
        b = sk[i]
        if b == 0x01:
            out.append(("num", sk[i+1:i+9]))
            i += 9
        elif b == 0x02:
            j = sk.find(b"\xff", i+1)
            if j < 0:
                break
            out.append(("str", sk[i+1:j]))
            i = j + 1
        else:
            i += 1
    return out

import re
NUM = re.compile(r"^[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?$")
afect = collections.Counter()
ej = {}
for ns, sk in c.execute("select ns, subkey from _globals"):
    if isinstance(sk, str):
        sk = sk.encode()
    comps = parse_sk(sk)
    for idx, (t, v) in enumerate(comps):
        if t == "str":
            try:
                txt = v.decode()
            except UnicodeDecodeError:
                continue
            if NUM.match(txt) and ("*" not in txt):
                afect[ns] += 1
                ej.setdefault(ns, []).append((idx, txt, sk[:34]))
                break
print("\n-- filas con algun subindice TEXTO numerico (afectadas por la migracion):")
for ns, k in sorted(afect.items()):
    print("  %-14s %d  ej: idx=%d %r" % (ns, k, ej[ns][0][0], ej[ns][0][1]))
print("  TOTAL:", sum(afect.values()))
