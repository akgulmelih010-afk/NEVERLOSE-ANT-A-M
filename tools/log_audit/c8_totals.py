import sys, re, glob, collections
PRE = re.compile(r"^(\d\d):(\d\d):(\d\d) \[Nykle\.win\] ")
for p in sorted(glob.glob(sys.argv[1] + "/*.txt")):
    rows = []
    for l in open(p, encoding="utf-8", errors="replace"):
        m = PRE.match(l)
        if m: rows.append((int(m.group(1)) * 3600 + int(m.group(2)) * 60 + int(m.group(3)), l[m.end():].rstrip("\n")))
    c = collections.Counter()
    last_close = {}
    gaps = collections.Counter()
    for t, s in rows:
        if s.startswith("deney can sonu:"):
            m = re.search(r"\| kill (\d+) \| (\S+)", s)
            if m:
                c["life_kills"] += int(m.group(1)); c["lives"] += 1
                if m.group(2) == "oldun": c["life_deaths"] += 1
        elif s.startswith("dbg kill-detay:"): c["kill-detay"] += 1
        elif s.startswith("dbg olum-detay:"): c["olum-detay"] += 1
        elif s.startswith("vuruldun:"): c["vuruldun"] += 1
        elif s.startswith("dbg vurulma-detay:"): c["vurulma-detay"] += 1
        elif s.startswith("atis:"): c["atis"] += 1
        elif s.startswith("dbg atis-detay:"): c["atis-detay"] += 1
        elif s.startswith("dbg duello:"):
            m = re.match(r"dbg duello: (.+?) @\S+ .*?\| ([\d.]+)s \|.*\| (oldurdun|oldun|ayrildi|baskasi oldurdu|sen oldun|round bitti)", s)
            if not m: c["duel?"] += 1; continue
            name, dur, out = m.group(1), float(m.group(2)), m.group(3)
            c["duel " + out] += 1
            opened = t - dur
            if name in last_close:
                t0, out0 = last_close[name]
                g = opened - t0
                if out0 == "ayrildi" and -1.5 <= g < 1.0: gaps["reopen <1s after ayrildi"] += 1
                elif out0 == "ayrildi": gaps["reopen later"] += 1
            last_close[name] = (t, out)
    print(p.split("/")[-1], "kills: life %d / kill-detay %d / duel %d | deaths: life %d / olum-detay %d / duel %d | hit %d/%d | atis %d/%d | %s" % (
        c["life_kills"], c["kill-detay"], c["duel oldurdun"], c["life_deaths"], c["olum-detay"], c["duel oldun"],
        c["vuruldun"], c["vurulma-detay"], c["atis"], c["atis-detay"], dict(gaps)))
