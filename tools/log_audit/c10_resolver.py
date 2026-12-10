import sys, re, glob, collections
PRE = re.compile(r"^(\d\d):(\d\d):(\d\d) \[Nykle\.win\] ")
AT = re.compile(r"^atis: (.+?) \| ([^|]+) \| HP (\d+) \| hedef (\S+) (\d+) \| (isabet (\S+) -(\d+)|iska ([^|]+)) \| SP (\S+) \| BA (\S+) \| MD (\d+) \|.*?\| res (\S+)(.*)$")
grp = collections.defaultdict(lambda: [0, 0, 0])  # shots, hits(any), correction misses
waits = collections.Counter(); wait_n = collections.Counter(); wait_death = collections.Counter(); unparsed = 0
def add(k, hit, corr):
    g = grp[k]; g[0] += 1; g[1] += hit; g[2] += corr
for p in sorted(glob.glob(sys.argv[1] + "/*.txt")):
    rows = []
    for l in open(p, encoding="utf-8", errors="replace"):
        m = PRE.match(l)
        if m: rows.append((int(m.group(1)) * 3600 + int(m.group(2)) * 60 + int(m.group(3)), l[m.end():].rstrip("\n")))
    for i, (t, s) in enumerate(rows):
        if s.startswith("atis: "):
            m = AT.match(s)
            if not m: unparsed += 1; continue
            hit = 1 if m.group(7) else 0
            reason = (m.group(9) or "").strip()
            if reason == "death": continue  # we died first: not a resolver outcome
            corr = 1 if reason == "correction" else 0
            sp, ba, res, extra = m.group(10), m.group(11), m.group(13), m.group(14)
            sniper = int(m.group(12)) >= 100
            add("ALL", hit, corr)
            add("SP %s BA %s" % (sp, ba), hit, corr)
            add("res " + res, hit, corr)
            aa = s.split("| AA ")[1].split(" |")[0] if "| AA " in s else ""
            add("AA-def sahte kayit" if "(sahte kayit)" in aa else ("AA-def gercek" if ", def" in aa else "AA-def yok"), hit, corr)
            if "bekleme yok" in extra:
                add("bekleme yok: " + re.search(r"bekleme yok: ([^|]+)", extra).group(1).strip(), hit, corr)
        elif s.startswith("resolver: ") and "sahte kayitta (defensive)" in s:
            m = re.match(r"resolver: (.+?) sahte kayitta \(defensive\): (\d+) tick gercek kayit beklendi, (.+)$", s)
            if not m: continue
            name, n, label = m.group(1), int(m.group(2)), m.group(3)
            lab = label.split(" (")[0].split(",")[0]
            waits[lab] += 1
            wait_n["14" if n >= 14 else "4-13" if n >= 4 else "1-3"] += 1
            # died to this enemy within 2 s after the wait ended?
            for t2, s2 in rows[i + 1:i + 30]:
                d = t2 - t if t2 >= t else t2 - t + 86400
                if d > 2: break
                if s2.startswith("dbg olum-detay: " + name + " "):
                    wait_death[lab] += 1; break
print("unparsed atis", unparsed)
for k, (n, h, c) in sorted(grp.items(), key=lambda kv: -kv[1][0]):
    if n >= 8: print("%-40s shots %4d hit %5.1f%%  correction %5.1f%%" % (k, n, 100.0 * h / n, 100.0 * c / n))
print("wait end labels", dict(waits)); print("wait ticks", dict(wait_n)); print("died to same enemy within 2s after wait line", dict(wait_death))
