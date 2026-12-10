import sys, re, glob, collections, statistics
# Independent re-count of L4 F1/F3/F5/F6 from the raw logs (duello + vurulma-detay + atis-detay lines).
PRE = re.compile(r"^\d\d:\d\d:\d\d \[Nykle\.win\] ")
DU = re.compile(r"dbg duello: (.+?) @\S+ (\d+)u .*?\| ([\d.]+)s \| ilk goren: ([^|]+)\| def (\d+) kez (\d+)t \(%(\d+)\) \|.*?\| o: (\d+) ates (\d+) isabet -?(\d+) \| sen: (\d+) ates (\d+) isabet \| ([^|]+?)(?: \| oneri (\S+) %(\d+), son (\S+) %(\d+))?\s*$")
ST = re.compile(r"\| ben @\S+ [^|]*\| ([^|]+?) \|")
def load(p):
    out = []
    for line in open(p, encoding="utf-8", errors="replace"):
        line = line.rstrip("\n")
        m = PRE.match(line)
        out.append(line[m.end():] if m else line)
    return out
duels = []
for p in sorted(glob.glob(sys.argv[1] + "/*.txt")):
    L = load(p)
    for i, s in enumerate(L):
        if not s.startswith("dbg duello: "):
            continue
        m = DU.match(s)
        if not m:
            print("UNPARSED", p, i + 1, s[:160]); continue
        name = m.group(1)
        d = dict(f=p.split("/")[-1], ln=i + 1, name=name, dist=int(m.group(2)), dur=float(m.group(3)),
                 first=m.group(4).strip(), defn=int(m.group(5)), deft=int(m.group(6)), defp=int(m.group(7)),
                 o_sh=int(m.group(8)), o_hit=int(m.group(9)), sh=int(m.group(11)), hit=int(m.group(12)),
                 out=m.group(13).strip(), adv=m.group(14), advp=m.group(15), afk=("AFK" in s))
        # killing-hit detail and our state: nearest earlier line about this enemy within 12 lines
        d["vis"] = None; d["wall"] = None; d["state"] = None
        order = list(range(i - 1, max(-1, i - 13), -1)) + list(range(i + 1, min(len(L), i + 13)))
        for j in order:
            t = L[j]
            if j > i and not t.startswith("dbg atis-detay: " + name + " "):
                continue
            if d["state"] is None and (t.startswith("dbg vurulma-detay: " + name + " ") or t.startswith("dbg atis-detay: " + name + " ") or t.startswith("dbg olum-detay: " + name + " ")):
                ms = ST.search(t)
                if ms: d["state"] = ms.group(1).strip()
            if d["vis"] is None and t.startswith("dbg vurulma-detay: " + name + " "):
                mv = re.search(r"sen onu ([\d.]+)s vurulabilir gordun", t)
                d["vis"] = float(mv.group(1)) if mv else ("cannot" if "sen onu vuramiyordun" in t else "?")
                d["wall"] = ("iz duvardan" in t)
        duels.append(d)
act = [d for d in duels if not d["afk"]]
print("duels", len(duels), "active", len(act))
W = lambda ds: sum(1 for d in ds if d["out"] == "oldurdun")
Lo = lambda ds: sum(1 for d in ds if d["out"] == "oldun")
def rate(ds):
    w, l = W(ds), Lo(ds)
    return "%d W / %d L = %.1f%% (n_dec %d)" % (w, l, 100.0 * w / max(1, w + l), w + l)
print("ALL active:", rate(act))
loss = [d for d in duels if d["out"] == "oldun"]
la = [d for d in loss if not d["afk"]]
z = [d for d in loss if d["sh"] == 0]
za = [d for d in z if not d["afk"]]
print("F1 deaths (all) %d, zero-shot %d (%.0f%%); active deaths %d, active zero-shot %d" % (len(loss), len(z), 100.0 * len(z) / len(loss), len(la), len(za)))
c = collections.Counter()
vis = []
for d in z:
    v = d["vis"]
    if v == "cannot": c["cannot"] += 1
    elif v is None or v == "?": c["nodetail"] += 1
    else:
        vis.append(v)
        c["<0.1" if v < 0.1 else "0.1-0.4" if v < 0.4 else ">=0.4"] += 1
print("  killing-hit visibility:", dict(c), "median %.2f" % statistics.median(vis) if vis else "")
wz = sum(1 for d in za if d["wall"]); wf = sum(1 for d in la if d["sh"] > 0 and d["wall"])
nf = sum(1 for d in la if d["sh"] > 0)
print("  wall: zero-shot active %d/%d (%.0f%%), fired deaths %d/%d (%.0f%%)" % (wz, len(za), 100.0 * wz / max(1, len(za)), wf, nf, 100.0 * wf / max(1, nf)))
# F3 state
bys = collections.defaultdict(list)
for d in act:
    bys[d["state"] or "?"].append(d)
print("F3 by our state:")
for k, ds in sorted(bys.items(), key=lambda kv: -len(kv[1])):
    if len(ds) >= 10: print("   %-16s duels %4d  %s" % (k, len(ds), rate(ds)))
air = [d for d in act if d["state"] in ("Air", "Air crouch")]
print("   Air+Air crouch: %s" % rate(air))
# F5 losses by our shots/hits
c5 = collections.Counter((min(d["sh"], 3), min(d["hit"], 2)) for d in la)
print("F5 active losses by (shots,hits):", sorted(c5.items()))
# F6 advisor + defensive
for a in ("SALDIR", "DENK", "SAVUN", None):
    print("F6 oneri %-6s %s" % (a, rate([d for d in act if d["adv"] == a])))
print("F6 def used   ", rate([d for d in act if d["defn"] > 0]))
print("F6 def unused ", rate([d for d in act if d["defn"] == 0]))
fst = collections.defaultdict(list)
for d in act:
    f = d["first"]
    k = "tie" if f.startswith("ayni") else "only he" if f.startswith("sadece o") else "only we" if f.startswith("sadece sen") else ("he first" if f.startswith("o ") else "we first" if f.startswith("sen ") else f)
    if k in ("he first", "we first"):
        mt = re.search(r"([\d.]+)s", f)
        if mt and float(mt.group(1)) <= 0.07: k = "tie"
    fst[k].append(d)
for k, ds in fst.items():
    print("F6 ilk goren %-9s duels %4d %s" % (k, len(ds), rate(ds)))
