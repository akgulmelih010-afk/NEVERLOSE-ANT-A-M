import sys, re, glob, collections
PRE = re.compile(r"^\d\d:\d\d:\d\d \[Nykle\.win\] ")
SK = re.compile(r"dbg sikmadi: (.+?) ([\d.]+)s vurulabilir \(kafa (\d+), govde (\d+) hasar\)")
tot = 0; dmg = 0; body = collections.Counter(); hp = collections.Counter(); after = collections.Counter()
for p in sorted(glob.glob(sys.argv[1] + "/*.txt")):
    L = [PRE.sub("", l.rstrip("\n")) for l in open(p, encoding="utf-8", errors="replace")]
    for i, s in enumerate(L):
        m = SK.match(s)
        if not s.startswith("dbg sikmadi:"): continue
        tot += 1
        if not m: print("UNPARSED", s[:120]); continue
        name, k, g = m.group(1), int(m.group(3)), int(m.group(4))
        if re.search(r"hasar \d+ < MD", s) or "< MD" in s:
            dmg += 1
            body["70-92" if 70 <= g <= 92 else "1-69" if 1 <= g < 70 else "0" if g == 0 else ">92"] += 1
            mh = re.search(r" hp(\d+) ", s); hp[mh.group(1) if mh else "?"] += 1
            # next shot at this enemy within the next 40 lines: head-aimed lethal?
            nxt = None
            for t in L[i + 1:i + 60]:
                if t.startswith("atis: " + name + " |"):
                    mt = re.search(r"hedef (\S+) (\d+)", t); nxt = (mt.group(1), int(mt.group(2))) if mt else ("?", 0); break
            after["no shot" if nxt is None else ("head>=100" if nxt[0] == "head" and nxt[1] >= 100 else "other " + nxt[0])] += 1
print("sikmadi", tot, "damage<min", dmg, dict(body), "hp", dict(hp))
print("next shot at same enemy (within 60 lines):", dict(after))
