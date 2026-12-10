import sys, re, glob, collections
PRE = re.compile(r"^(\d\d):(\d\d):(\d\d) \[Nykle\.win\] ")
kinds = collections.Counter(); dur = collections.Counter(); reasons = collections.Counter(); after = collections.Counter()
ex = []
for p in sorted(glob.glob(sys.argv[1] + "/*.txt")):
    rows = []
    for l in open(p, encoding="utf-8", errors="replace"):
        m = PRE.match(l)
        if not m: continue
        t = int(m.group(1)) * 3600 + int(m.group(2)) * 60 + int(m.group(3))
        rows.append((t, l[m.end():].rstrip("\n")))
    for i, (t, s) in enumerate(rows):
        if not s.startswith("ai peek"): continue
        if re.match(r"ai peek( \(kendiliginden\))?: (sol|sag)", s):
            kinds["start"] += 1
            # find the end of this peek: next "ai peek" line that is sonucu / atis olmadi / iptal / vuruldun, or a death
            end = None
            for t2, s2 in rows[i + 1:i + 40]:
                if s2.startswith("ai peek sonucu") or s2.startswith("ai peek: atis olmadi") or s2.startswith("ai peek: iptal"):
                    end = (t2, s2); break
                if re.match(r"ai peek( \(kendiliginden\))?: (sol|sag)", s2):
                    end = (t2, "NEXT START"); break
            if end is None: dur["no end"] += 1; continue
            d = end[0] - t
            if d < 0: d += 86400
            dur[">=3s" if d >= 3 else "%ds" % d] += 1
            if d >= 3: ex.append((p.split("/")[-1], s[:90], end[1][:90], d))
            k = "sonucu" if end[1].startswith("ai peek sonucu") else "atis olmadi" if "atis olmadi" in end[1] else "iptal" if "iptal" in end[1] else end[1]
            after[k] += 1
        elif s.startswith("ai peek: atis olmadi"):
            m = re.search(r"atis olmadi, ([^(]+?)(?: \(|$)", s); reasons[m.group(1).strip() if m else s[:40]] += 1
        elif s.startswith("ai peek: iptal"):
            reasons["iptal: " + s.split("iptal, ")[-1]] += 1
        elif "2 bos peek" in s:
            kinds["2 bos lock"] += 1
        elif s.startswith("ai peek sonucu"):
            kinds["sonucu " + ("isabet" if "isabet" in s else "iska")] += 1
        elif s.startswith("ai peek: peek yok"):
            kinds["peek yok"] += 1
        elif s.startswith("ai peek: peek sirasinda vuruldun"):
            kinds["hurt"] += 1
        elif s.startswith("ai peek olcum"):
            kinds["olcum"] += 1
        else:
            kinds["other: " + s[:30]] += 1
print("kinds", dict(kinds)); print("start->end seconds", sorted(dur.items())); print("end kind", dict(after))
print("give-up reasons", reasons.most_common(12))
for e in ex[:8]: print("LONG", e)
