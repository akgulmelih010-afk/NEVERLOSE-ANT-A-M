import sys, re, glob, collections
# Count "dbg atis-detay" lines: how many have "ates-hakki yok" vs "ates-hakki X.XXs" vs "vurulabilir yok".
tot = collections.Counter()
per = {}
for p in sorted(glob.glob(sys.argv[1] + "/*.txt")):
    c = collections.Counter()
    for line in open(p, encoding="utf-8", errors="replace"):
        if "dbg atis-detay" not in line:
            continue
        c["all"] += 1
        if "AFK" in line:
            c["afk"] += 1
        if "ates-hakki yok" in line:
            c["yok"] += 1
        elif re.search(r"ates-hakki \d", line):
            c["var"] += 1
        if "vurulabilir yok" in line:
            c["vis_yok"] += 1
        elif re.search(r"vurulabilir \d", line):
            c["vis_var"] += 1
    per[p.split("/")[-1]] = c
    tot.update(c)
for k, c in per.items():
    print(k, dict(c))
print("TOTAL", dict(tot))
v = tot["yok"] + tot["var"]
print("ates-hakki yok / (yok+var) = %d / %d = %.2f" % (tot["yok"], v, tot["yok"] / max(1, v)))
