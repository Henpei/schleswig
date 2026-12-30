#!/usr/bin/env python3
"""Generates the 22 new campaign maps and re-rosters the five citadel maps (geometry untouched).
Deterministic: fixed seed per map. The OUTPUT files in maps/ are the canon; this never runs in the game.
Usage: generate.py [mapsdir] [name ...]
The citadel step re-rosters the maps it finds; feed it the shipped geometry."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from spec import *
import validate as V

N = 64; SX, SY = START

def dbg(*a):
    if os.environ.get("GENDBG"): print(*a, file=sys.stderr, flush=True)

class Map:
    def __init__(s, name, seed, fill="."):
        s.name = name; s.act = PROFILE[name]; s.r = random.Random(f"{name}/{seed}")
        s.g = [[("#" if x in (0, N-1) or y in (0, N-1) else fill) for x in range(N)] for y in range(N)]
        s.bones = set(); s.keep = set()                    # cells the repair passes must not change
        s.box(SX-2, SY-2, SX+2, SY+2, ".", keep=True); s.g[SY][SX] = "S"
    def inb(s, x, y): return 1 <= x < N-1 and 1 <= y < N-1
    def put(s, x, y, c, keep=False, force=False):
        x, y = int(x), int(y)
        if s.inb(x, y) and (force or (x, y) not in s.keep):
            s.g[y][x] = c
            if keep: s.keep.add((x, y))
    def box(s, x0, y0, x1, y1, c, **k):
        for y in range(int(y0), int(y1)+1):
            for x in range(int(x0), int(x1)+1): s.put(x, y, c, **k)
    def rect(s, x0, y0, x1, y1, **k):     # outline
        for x in range(x0, x1+1): s.put(x, y0, "#", **k); s.put(x, y1, "#", **k)
        for y in range(y0, y1+1): s.put(x0, y, "#", **k); s.put(x1, y, "#", **k)
    def disc(s, cx, cy, r, c, **k):
        for y in range(int(cy-r)-1, int(cy+r)+2):
            for x in range(int(cx-r)-1, int(cx+r)+2):
                if (x-cx)**2 + (y-cy)**2 <= r*r: s.put(x, y, c, **k)
    def ring(s, cx, cy, r, gaps, th=1.0):  # circular wall with angular gaps (radians)
        for y in range(int(cy-r)-2, int(cy+r)+3):
            for x in range(int(cx-r)-2, int(cx+r)+3):
                d = math.hypot(x-cx, y-cy)
                if abs(d-r) < th*0.62:
                    a = math.atan2(y-cy, x-cx)
                    if all(abs((a-ga+math.pi) % (2*math.pi) - math.pi) * r > 1.6 for ga in gaps): s.put(x, y, "#")
    def blob(s, x, y, w, h):               # tree stand / rubble with ragged corners
        for j in range(h):
            for i in range(w):
                if (i in (0, w-1) and j in (0, h-1)) and s.r.random() < 0.6: continue
                s.put(x+i, y+j, "#")
    def carve(s, pts, w, keep=False):      # polyline corridor of half-width w
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = max(1, int(2*math.hypot(x1-x0, y1-y0)))
            for i in range(n+1): s.disc(x0+(x1-x0)*i/n, y0+(y1-y0)*i/n, w, ".", keep=keep)

    # ---- repair passes -------------------------------------------------
    def comps(s):
        left = set(V.cells(s.g, ".S1w")); out = []
        while left:
            c = V.bfs(s.g, [next(iter(sorted(left)))]); out.append(set(c)); left -= set(c)
        return out
    def connect(s):
        for _ in range(300):
            cs = s.comps(); main = next(c for c in cs if START in c)
            rest = [c for c in cs if c is not main]
            if not rest: return
            c = min(rest, key=len)
            if len(c) < 9 and not c & s.keep:
                for x, y in c: s.g[y][x] = "#"
                continue
            # shortest dig from c to any other component, straight through walls (never through keep/border)
            q = list(sorted(c)); par = {p: None for p in q}; hit = None
            for p in q:
                for dx, dy in V.DIRS:
                    n = (p[0]+dx, p[1]+dy)
                    if n in par or not s.inb(*n): continue
                    if s.g[n[1]][n[0]] == "#" and n in s.keep: continue
                    par[n] = p
                    if s.g[n[1]][n[0]] != "#": hit = n; break
                    q.append(n)
                if hit: break
            if not hit: raise RuntimeError("cannot connect")
            while hit: 
                if s.g[hit[1]][hit[0]] == "#": s.g[hit[1]][hit[0]] = "."
                hit = par[hit]
    def ok_block(s, cells):
        """may these cells become wall without cutting off any open cell?"""
        cells = [c for c in cells if s.g[c[1]][c[0]] == "."]
        if not cells or any(c in s.keep or not s.inb(*c) for c in cells): return False
        ring = {(x+dx, y+dy) for x, y in cells for dx in (-1, 0, 1) for dy in (-1, 0, 1)} - set(cells)
        opn = {c for c in ring if s.g[c[1]][c[0]] not in "#t"}
        if not opn: return False
        seen = {next(iter(opn))}; q = list(seen)      # local test: open ring cells stay connected locally
        for x, y in q:
            for dx, dy in V.DIRS:
                c = (x+dx, y+dy)
                if c in opn and c not in seen: seen.add(c); q.append(c)
        side = {(x+dx, y+dy) for x, y in cells for dx, dy in V.DIRS} & opn
        return side <= seen
    def whole(s):
        n = sum(c not in "#t" for r in s.g for c in r); return len(V.bfs(s.g, [START])) == n
    def jog(s, bad, order):
        """no harmless block exists: block one cell and, if that cuts the passage, dig a bend around it"""
        horiz = bad[0][1] == bad[1][1]
        for i in order:
            x, y = bad[i]
            if (x, y) in s.keep: continue
            old = [r[:] for r in s.g]; s.g[y][x] = "#"
            if s.whole(): return True
            for sg in s.r.sample((-1, 1), 2):
                cs = [(x+k, y+sg) if horiz else (x+sg, y+k) for k in (-1, 0, 1)]
                if any(not s.inb(*c) or c in s.keep for c in cs): continue
                for a, b in cs:
                    if s.g[b][a] == "#": s.g[b][a] = "."
                if s.whole(): return True
                s.g = [r[:] for r in old]; s.g[y][x] = "#"
            s.g = old
        return False
    def fixruns(s):
        for _ in range(3000):
            bad = None
            for y in range(1, N-1):
                for horiz in (True, False):
                    run = []
                    for i in range(N):
                        c = (i, y) if horiz else (y, i)
                        if s.g[c[1]][c[0]] in "#t1": 
                            if len(run) > RUN_MAX: bad = run; break
                            run = []
                        else: run.append(c)
                    if bad: break
                if bad: break
            if not bad: return
            mid = len(bad) // 2; order = sorted(range(1, len(bad)-1), key=lambda i: abs(i-mid) + s.r.random()*3)
            for i in order:
                if (len(bad) <= 21) and not (i <= RUN_MAX and len(bad)-1-i <= RUN_MAX): continue
                x, y = bad[i]
                for shape in ([(0,0),(1,0),(0,1),(1,1)], [(0,0),(1,0)], [(0,0),(0,1)], [(0,0)]):
                    cs = [(x+a, y+b) for a, b in shape]
                    if s.ok_block(cs):
                        for a, b in cs: s.g[b][a] = "#"
                        break
                else: continue
                break
            else:
                # no safe spot in the ideal window: any single cell of the run
                for i in order:
                    if s.ok_block([bad[i]]): x, y = bad[i]; s.g[y][x] = "#"; break
                else:
                    if not s.jog(bad, order): raise RuntimeError(f"run {bad[0]}..{bad[-1]}")
        raise RuntimeError("fixruns")
    def dens(s): return sum(c in "#t1" for r in s.g for c in r) / (N*N)
    def density(s, shapes):
        lo, hi = DENSITY[s.act]; tgt = lo + (hi-lo)*s.r.uniform(0.4, 0.75)
        for _ in range(20000):
            if s.dens() >= tgt: break
            w, h = s.r.choice(shapes); x, y = s.r.randrange(2, N-2-w), s.r.randrange(2, N-2-h)
            hood = [(i, j) for i in range(x-1, x+w+1) for j in range(y-1, y+h+1)]
            if all(s.g[j][i] == "." and (i, j) not in s.keep for i, j in hood): s.blob(x, y, w, h)
            elif s.r.random() < 0.05:                       # crowded map: thicken an existing wall instead
                c = (x, y)
                if s.ok_block([c]) and any(s.g[y+b][x+a] == "#" for a, b in V.DIRS): s.g[y][x] = "#"
        for t in range(30000):                   # too dense: thin the filler first, the themed structure last
            if s.dens() <= hi - 0.004: break
            x, y = s.r.randrange(1, N-1), s.r.randrange(1, N-1)
            if s.g[y][x] == "#" and (x, y) not in s.keep and (t > 15000 or (x, y) not in s.bones) and any(s.g[y+b][x+a] == "." for a, b in V.DIRS):
                s.g[y][x] = "."
                if V.longest_run(s.g) > RUN_MAX: s.g[y][x] = "#"
    def finish(s, shapes):
        s.bones = {(x, y) for y in range(N) for x in range(N) if s.g[y][x] == "#"} if not s.bones else s.bones
        s.connect(); s.fixruns(); s.density(shapes); s.connect(); s.fixruns()

    # ---- content ---------------------------------------------------------
    def place(s, ammo_total=None, groups=(), boss_xy=None, fixed=()):
        """groups = [(enemy string, where)] where: None anywhere outside the zone, 'zone' behind the door."""
        g = s.g; d = V.bfs(g, [START]); dc = V.bfs(g, [START], "1")
        zone = {c for c in d if c not in dc and g[c[1]][c[0]] == "."}
        free = lambda c: g[c[1]][c[0]] == "."
        ros = dict(ROSTER[s.name])
        for c, x, y in fixed: g[y][x] = c; ros[c] -= 1
        centres = []
        for en, where in sorted(groups, key=lambda t: t[1] is None):
            pool = [c for c in (zone if where else dc) if free(c) and d[c] > SAFE_BFS + 5]
            for t in range(4000):
                if where and boss_xy: c = boss_xy
                elif s.name in ANCHORS and t < 3000 and not (s.name == "forest05" and not where):
                    a = s.r.choice(ANCHORS[s.name]); c = s.r.choice(pool)
                    if max(abs(c[0]-a[0]), abs(c[1]-a[1])) > 4: continue
                else: c = s.r.choice(pool)
                near = V.bfs(g, [c], "1", 3)
                spots = [p for p in near if free(p) and d[p] > SAFE_BFS + 1 and (p in zone) == bool(where)]
                room = sum(1 for p in near)
                if len(spots) < len(en) + 2 or (not where and room < 15): continue
                gap = (12 if s.name == 'forest05' and where else 22) - t // 250
                if any(V.bfs(g, [o], "").get(c, 99) < max(gap, 12) for o in centres): continue
                break
            else: raise RuntimeError("no room for " + en)
            centres.append(c)
            spots.sort(key=lambda p: (near[p] * 1.0 + s.r.random() * 1.5)); 
            if where and boss_xy: spots.sort(key=lambda p: near[p] if near[p] == 0 else near[p] + s.r.random())
            for ch, p in zip(en, spots): g[p[1]][p[0]] = ch
        s.centres = centres
        if "b" in ros and ros["b"]:            # key: far from S, near an outside pack, never next to the door
            door = V.cells(g, "1")[0]; dd = V.bfs(g, [door])
            c = max((c for c in dc if free(c) and 24 <= d[c] <= 70 and dd.get(c, 0) > 14), key=lambda c: s.r.random()); g[c[1]][c[0]] = "b"
        s.pickups(ros, d, dc, zone)
    def pickups(s, ros, d, dc, zone):
        """ammo: one near S, richest share behind the door, the rest next to the encounters"""
        g = s.g; free = lambda c: g[c[1]][c[0]] == "."; r = s.r
        def drop(ch, pool):
            pool = [c for c in pool if free(c)]
            if not pool: raise RuntimeError("no spot for " + ch)
            c = r.choice(sorted(pool)); g[c[1]][c[0]] = ch
        zammo = min(3, max(0, ros.get("A", 0) - 1)) if zone and s.name != "forest05" else 0
        first = "A" if ros.get("A", 0) and s.act != "FOREST" else "q"
        drop(first, [c for c in d if 4 <= d[c] <= AMMO_NEAR_S - 1 and c not in zone]); ros[first] -= 1
        for _ in range(zammo): drop("A", zone); ros["A"] -= 1
        if ros.get("k"): 
            drop("k", [c for c in V.bfs(g, [s.centres[0]], "", 26) if d[c] < d[s.centres[0]] - 12 and d[c] > 20]); ros["k"] -= 1
        rest = [c for c in "pxAqM" for _ in range(ros.get(c, 0))]; out = [c for c in s.centres if c not in zone] or s.centres
        r.shuffle(rest)
        for i, ch in enumerate(rest):          # ring every encounter with something worth walking for
            c = out[i % len(out)]; near = V.bfs(g, [c], "1", 11)
            if ch == "x":
                main = [p for p in dc if 16 <= d[p] <= 28 and abs(p[0]-24) < 7 and abs(p[1]-47) < 5 and sum(g[p[1]+b][p[0]+a] not in "#t" for a in range(-2, 3) for b in range(-2, 3) if s.inb(p[0]+a, p[1]+b)) >= 16]
                drop(ch, main); continue
            drop(ch, [p for p in near if near[p] >= 4 and p not in zone and d[p] > 9])
    def cover(s, rounds):
        """torch set by greedy cover + ruin-and-recreate; returns (sites, dark cells)"""
        g = s.g; r = s.r; opens = [(x, y) for y in range(N) for x in range(N) if g[y][x] not in "#t"]; idx = {c: i for i, c in enumerate(opens)}
        door = V.cells(g, "123d"); cand = {}
        for y in range(1, N-1):
            for x in range(1, N-1):
                if g[y][x] != "#" or not any(g[y+b][x+a] not in "#t123d" for a, b in V.DIRS): continue
                if any(abs(x-a)+abs(y-b) == 1 for a, b in door): continue
                m = 0
                for c in V.bfs(g, [(x, y)], "", TORCH_BFS): 
                    if c in idx: m |= 1 << idx[c]
                cand[(x, y)] = m
        full = (1 << len(opens)) - 1
        far = lambda a, b: max(abs(a[0]-b[0]), abs(a[1]-b[1])) >= TORCH_MIN_CHEB
        def fill(sel, noise):
            left = full
            for c in sel: left &= ~cand[c]
            c2 = [(k, m) for k, m in cand.items() if all(far(k, c) for c in sel)]
            while left and len(sel) < TORCH_MAX and c2:
                k = max(c2, key=lambda t: (t[1] & left).bit_count() * (1 - noise * r.random()))[0]
                if not cand[k] & left: break
                sel.append(k); left &= ~cand[k]; c2 = [t for t in c2 if far(t[0], k)]
            return left
        best = []; left = fill(best, 0); score = (left.bit_count(), len(best))
        for t in range(rounds):
            if not left: break
            c = r.choice(best); near = sorted(best, key=lambda b: (b[0]-c[0])**2 + (b[1]-c[1])**2); drop = set(near[:r.randrange(2, 8)])
            sel = [b for b in best if b not in drop]; l2 = fill(sel, 0.25); sc = (l2.bit_count(), len(sel))
            if sc <= score: best, left, score = sel, l2, sc
        return best, [c for c in opens if left >> idx[c] & 1]
    def torches(s, tweak=True):
        """dark leftovers of a NEW map are repaired in the geometry: fill dead ends or knock a gap in a wall"""
        for t in range(25):
            sel, dark = s.cover(120)
            if not dark: break
            if not tweak: raise RuntimeError(f"{len(dark)} cells dark")
            g = s.g; ds = set(dark); did = False
            for c in sorted(dark, key=lambda c: s.r.random()):
                if g[c[1]][c[0]] == "." and s.dens() < DENSITY[s.act][1] - 0.002 and s.ok_block([c]): g[c[1]][c[0]] = "#"; did = True
            if s.dens() > DENSITY[s.act][0] + 0.004:
                walls = {(x+a*k, y+b*k) for x, y in ds for a, b in V.DIRS for k in (1, 2)}
                n = 0
                for x, y in sorted(walls, key=lambda c: s.r.random()):
                    if n >= 2 or not s.inb(x, y) or g[y][x] != "#" or (x, y) in s.keep: continue
                    if (s.inb(x-1, y) and s.inb(x+1, y) and g[y][x-1] != "#" != g[y][x+1]) or (s.inb(x, y-1) and s.inb(x, y+1) and g[y-1][x] != "#" != g[y+1][x]):
                        g[y][x] = "."
                        if V.longest_run(g) > RUN_MAX: g[y][x] = "#"
                        else: n += 1; did = True
            if not did: raise RuntimeError(f"{len(dark)} dark, stuck")
            s.connect(); s.fixruns()
        else: raise RuntimeError(f"{len(dark)} cells dark")
        for x, y in sel: s.g[y][x] = "t"
    def text(s): return "\n".join("".join(r) for r in s.g) + "\n"

# ======================= geometry per map =======================
TREES = [(3, 3), (3, 4), (4, 3), (4, 4), (5, 4), (2, 3), (3, 2), (2, 2)]
RUBBLE = [(2, 2), (3, 2), (2, 3), (1, 2), (2, 1), (1, 1)]
def scatter(m, n, shapes, gap=2):
    for _ in range(n):
        w, h = m.r.choice(shapes); x, y = m.r.randrange(1, N-1-w), m.r.randrange(1, N-1-h)
        if all(m.g[min(63, max(0, j))][min(63, max(0, i))] == "." for i in range(x-gap, x+w+gap) for j in range(y-gap, y+h+gap)): m.blob(x, y, w, h)

def forest(m, kind):
    r = m.r; path = []
    if kind == 1:                                # one winding path to a clearing in the north
        path = [(32, 59), (30, 50), (20, 44), (17, 35), (30, 31), (46, 27), (48, 17), (34, 10)]
        m.disc(33, 11, 5, ".", keep=False)
    if kind == 4:                                # the patrol road: a long double-bent road across the map
        path = [(32, 59), (46, 53), (53, 43), (40, 37), (20, 38), (9, 29), (18, 20), (38, 21), (54, 16), (50, 6)]
    road = Map.__new__(Map); road.__dict__ = {**m.__dict__, "g": [row[:] for row in m.g], "keep": set()}
    walk = set()
    if path:
        blank = [["#"]*N for _ in range(N)]; road.g = blank; road.carve(path, 1.6 if kind == 1 else 1.9)
        walk = {(x, y) for y in range(N) for x in range(N) if blank[y][x] == "."}
        edge = [(x+dx, y+dy) for x, y in walk for dx in (-2, 2) for dy in (-2, 0, 2)]
        for x, y in sorted(edge):                # trees line the path so that it reads as a path
            if (x, y) not in walk and r.random() < (0.5 if kind == 1 else 0.3): m.put(x, y, "#")
        for x, y in walk: m.put(x, y, ".")
    if kind == 2:                                # burned farms: roofless houses with broken walls
        for x, y, w, h in ((7, 38, 11, 8), (43, 39, 12, 9), (9, 12, 10, 9), (40, 9, 13, 9), (25, 25, 11, 8), (48, 25, 9, 8), (6, 26, 9, 7)):
            m.rect(x, y, x+w, y+h)
            for _ in range(5): 
                sx, sy = r.choice([(x+r.randrange(1, w-2), y), (x+r.randrange(1, w-2), y+h), (x, y+r.randrange(1, h-2)), (x+w, y+r.randrange(1, h-2))])
                m.box(sx, sy, sx+(2 if sy in (y, y+h) else 0), sy+(0 if sy in (y, y+h) else 2), ".")
            m.blob(x+w//2, y+h//2, 2, 1)
    if kind == 3:                                # wolf dens: thick C-shaped hollows
        for x, y, rad, a in ((14, 14, 6, 0.6), (47, 12, 7, 2.2), (12, 40, 6, -0.5), (50, 36, 7, 3.0), (31, 26, 6, 1.6), (28, 45, 5, -2.0), (50, 53, 4.5, -2.4)):
            m.ring(x, y, rad, [a], 1.9)
    if kind == 5:
        for x in range(1, N-1): m.put(x, 33, "#", keep=True)
        for x in (31, 32):
            m.put(x, 33, "1", keep=True, force=True)
            for y in (31, 32, 34, 35): m.put(x, y, ".", keep=True)
        m.box(26, 7, 36, 15, ".")
        for x in range(27, 36):
            for y in range(8, 15): m.put(x, y, "#" if x in (27, 35) or y in (8, 14) else ".", keep=True, force=True)
        m.put(31, 14, "w", keep=True, force=True)
    m.bones = {(x, y) for y in range(N) for x in range(N) if m.g[y][x] == "#"}
    scatter(m, {1: 22, 2: 10, 3: 16, 4: 22, 5: 34}[kind], [(4, 4), (5, 4), (4, 5), (3, 4), (4, 3)], 3)
    for x, y in walk: 
        if m.g[y][x] == "#": m.put(x, y, ".")
    m.finish(TREES)

def boss_room(m, x0, y0, x1, y1, door, pillars):
    """walled room, only entrance = a 2-cell '1' door in its south wall at door,door+1"""
    m.box(x0-1, y0-1, x1+1, y1+1, ".")
    m.box(x0, y0, x1, y1, "."); m.rect(x0, y0, x1, y1, keep=True, force=True)
    for x, y in pillars: m.put(x, y, "#", keep=True, force=True)
    for x in (door, door+1):
        m.put(x, y1, "1", keep=True, force=True); m.put(x, y1+1, ".", keep=True, force=True); m.put(x, y1+2, ".", keep=True, force=True)

def grid_rooms(m, xs, ys, doors, wobble=0):
    """rooms split by 1-thick walls at xs/ys with `doors` openings (2-3 wide) per wall segment"""
    r = m.r; bx = [0]+xs+[N-1]; by = [0]+ys+[N-1]
    for i, x in enumerate(xs):
        for a, b in zip(by, by[1:]):
            m.box(x, a, x, b, "#")
            for _ in range(doors):
                if b-a > 4: y = r.randrange(a+1, b-2); m.box(x, y, x, y+r.choice((1, 1, 2)), ".")
    for y in ys:
        for a, b in zip(bx, bx[1:]):
            m.box(a+1, y, b-1, y, "#")
            for _ in range(doors):
                if b-a > 4: x = r.randrange(a+1, b-2); m.box(x, y, x+r.choice((1, 1, 2)), y, ".")

def maze(m, px, py, loops, ox=0, oy=0):
    """perfect maze on a px*py cell pitch plus `loops` extra openings (fraction of remaining walls)"""
    r = m.r; xs = list(range(ox, N-2, px)); ys = list(range(oy, N-2, py)); W, H = len(xs), len(ys)
    for x in xs[1:]: m.box(x, 1, x, N-2, "#")
    for y in ys[1:]: m.box(1, y, N-2, y, "#")
    seen = {(0, 0)}; st = [(0, 0)]; rest = []
    def opening(a, b):
        (i, j), (k, l) = sorted((a, b)); x0, y0 = xs[i]+1, ys[j]+1; x1 = min(N-2, xs[i]+px-1); y1 = min(N-2, ys[j]+py-1)
        if k > i: m.box(xs[k], y0, xs[k], y1, ".")
        else: m.box(x0, ys[l], x1, ys[l], ".")
    while st:
        i, j = st[-1]; n = [(i+a, j+b) for a, b in V.DIRS if 0 <= i+a < W and 0 <= j+b < H and (i+a, j+b) not in seen]
        if not n: st.pop(); continue
        c = r.choice(n); opening((i, j), c); seen.add(c); st.append(c)
    for i in range(W):
        for j in range(H):
            for c in ((i+1, j), (i, j+1)):
                if c[0] < W and c[1] < H and r.random() < loops: opening((i, j), c)

def sewers(m, kind):
    r = m.r
    if kind == 1:                                # the outfall: channels fan out from the mouth at S
        for a in (-2.75, -2.3, -1.85, -1.35, -0.9, -0.42):
            for t in range(9, 62):
                x, y = 32 + math.cos(a)*t*1.05, 60 + math.sin(a)*t
                if t % 11 > 2: m.box(x, y, x+1, y, "#")
        for rad in (19, 34, 49): m.ring(32, 60, rad, [-2.9+0.47*k + r.uniform(-.1, .1) for k in range(7)], 1.2)
    if kind == 2:                                # the warren: many small round nests
        for j, y in enumerate(range(6, 62, 10)):
            for x in range(6 + 5*(j % 2), 62, 10):
                a = r.uniform(-3, 3); m.ring(x+r.randrange(-1, 2), y+r.randrange(-1, 1), r.choice((3, 3.6, 4)), [a, a+r.uniform(1.6, 3)], 1.2)
    if kind == 3:                                # silver pools: open basins inside double kerbs
        for x, y, rad in ((15, 13, 7), (45, 13, 9), (30, 30, 8), (11, 34, 6), (51, 36, 8), (13, 52, 6), (50, 54, 5.5)):
            a = r.uniform(-3, 3); m.ring(x, y, rad, [a, a+2.1, a+4.2], 1.2); m.disc(x, y, 1.6, "#")
        grid_rooms(m, [22, 42], [21, 44], 3)
    if kind == 4: maze(m, 5, 4, 0.30, 1, 1)      # the old drains: narrow tunnels
    if kind == 5:                                # the waste heap: rubble mounds around the throne room
        for _ in range(46):
            x, y = r.randrange(3, 60), r.randrange(22, 60); m.disc(x, y, r.choice((1, 1.5, 1.5, 2.3)), "#")
        maze_rows = [(6, 24, 20), (42, 24, 58), (4, 46, 24), (38, 47, 60)]
        for a, y, b in maze_rows: m.box(a, y, b, y, "#"); c = r.randrange(a+2, b-3); m.box(c, y, c+2, y, ".")
        boss_room(m, 21, 4, 43, 19, 31, [(27, 9), (37, 9), (27, 14), (37, 14), (31, 6), (32, 6), (33, 6), (24, 12), (40, 12), (32, 15), (29, 12), (35, 11), (24, 7), (40, 7), (24, 16), (40, 16)])
        for a in (10, 53): m.ring(a, 12, 6, [0.5, 2.5, -1.5], 1.2)
    m.finish(RUBBLE)

def labyrinth(m, kind):
    r = m.r
    if kind == 1:                                # foundations: heavy square piers in rows, tied by cross walls
        for y in range(4, 60, 7):
            for x in range(4 + (y//7 % 2)*3, 60, 7): m.box(x, y, x+2, y+2, "#")
        for _ in range(26): 
            x, y = r.randrange(4, 56), r.randrange(4, 56); (m.box(x, y, x+6, y, "#") if r.random() < .5 else m.box(x, y, x, y+6, "#"))
    if kind == 2:                                # the wells: round shafts with a solid throat
        for j, y in enumerate(range(8, 60, 12)):
            for x in range(8 + 6*(j % 2), 60, 12): 
                a = r.uniform(-3, 3); m.ring(x, y, 4.4, [a, a+2.6], 1.3); m.disc(x, y, 1.5, "#")
        for x in range(2, 60, 6): m.box(x, 14 + (x % 4)*11, x, 19 + (x % 4)*11, "#")
    if kind == 3: maze(m, 5, 5, 0.16, 2, 0)      # the long dark: true maze
    if kind == 4:                                # the drowned vault: nested rectangular halls
        for k, gapn in ((3, 7), (9, 6), (15, 5), (21, 4)):
            m.rect(k, k, N-1-k, N-1-k)
            for _ in range(gapn):
                e = r.randrange(4); p = r.randrange(k+2, N-5-k); q = k if e < 2 else N-1-k
                m.box(p, q, p+2, q, ".") if e % 2 else m.box(q, p, q, p+2, ".")
        for k in (6, 12, 18):
            for p in range(k, N-1-k, 6): 
                for a, b in ((p, k), (p, N-1-k), (k, p), (N-1-k, p)): m.box(a, b, a+1, b+1, "#")
        m.disc(31.5, 31.5, 3.2, "#")
    if kind == 5:                                # the lost standard: a maze that ends in the captain's hall
        maze(m, 6, 5, 0.26, 0, 3)
        boss_room(m, 23, 23, 41, 37, 31, [(27, 27), (37, 27), (27, 33), (37, 33), (32, 30), (32, 25), (29, 30), (35, 30), (25, 30), (39, 30), (32, 34)])
    m.finish(RUBBLE)

def benches(m, x0, y0, x1, y1, vertical, gap):
    if vertical:
        for x in range(x0, x1+1, gap): m.box(x, y0, x, y1, "#")
    else:
        for y in range(y0, y1+1, gap): m.box(x0, y, x1, y, "#")

def hattery(m):
    grid_rooms(m, [13, 27, 38, 51], [12, 34, 46], 1)
    m.box(28, 12, 37, 12, "."); 
    for x0, y0, v in ((2, 14, 0), (41, 14, 1), (53, 14, 0), (16, 48, 1), (41, 48, 0), (2, 48, 1), (53, 48, 0), (2, 3, 1), (53, 3, 0), (41, 3, 0)):
        benches(m, x0+1, y0+2, x0+7, y0+7, v, 3)     # workbench rows
    for x, y in ((20, 18), (20, 27), (45, 39), (7, 40), (58, 40), (20, 40)):   # silver baths
        m.rect(x-3, y-2, x+3, y+2); m.box(x-1, y-2, x+1, y-2, ".") ; m.box(x-1, y+2, x+1, y+2, ".")
    boss_room(m, 22, 14, 42, 29, 31, [(26, 18), (38, 18), (26, 24), (38, 24), (32, 17), (32, 21), (32, 25), (29, 21), (35, 21), (24, 21), (40, 21), (29, 27), (35, 16)])
    m.finish(RUBBLE)

def labs(m, kind):
    r = m.r
    if kind == 1:                                # undercroft: vaulted bays between paired columns
        for y in range(5, 60, 8):
            for x in range(5, 60, 8): m.box(x, y, x+1, y+1, "#")
        grid_rooms(m, [21, 42], [15, 30, 45], 2)
    if kind == 2:                                # still room: rows of long still-benches
        grid_rooms(m, [32], [20, 40], 3)
        for y in range(4, 58, 4):
            for x in (4, 18, 36, 50): 
                if (y//4 + x) % 3: m.box(x+r.randrange(0, 3), y, x+r.randrange(6, 9), y, "#")
    if kind == 3:                                # vivaria: caged pens along two galleries
        for y in (4, 13, 24, 33, 44, 53):
            for x in range(3, 58, 8):
                m.rect(x, y, x+5, y+5); e = r.randrange(4); p = r.randrange(1, 4)
                m.box(*{0: (x+p, y, x+p+1, y), 1: (x+p, y+5, x+p+1, y+5), 2: (x, y+p, x, y+p+1), 3: (x+5, y+p, x+5, y+p+1)}[e], ".")
    if kind == 4:                                # calcination: round furnaces in square halls
        grid_rooms(m, [16, 32, 47], [16, 31, 46], 2)
        for x in (8, 24, 40, 55):
            for y in (8, 24, 39, 54):
                if (x, y) != (24, 54): m.ring(x, y, 3.6, [r.uniform(-3, 3), r.uniform(-3, 3)], 1.1); m.disc(x, y, 0.8, "#")
    if kind == 5:                                # specimen chamber
        grid_rooms(m, [10, 21, 43, 53], [22, 33, 45], 2)
        for x, y in ((4, 5), (4, 13), (13, 5), (13, 13), (46, 5), (46, 13), (55, 5), (55, 13)): m.rect(x, y, x+4, y+4); m.box(x+1, y+4, x+2, y+4, ".")
        boss_room(m, 22, 3, 42, 19, 31, [(26, 7), (38, 7), (26, 15), (38, 15), (32, 6), (32, 11), (32, 16), (29, 11), (35, 11), (24, 11), (40, 11), (29, 5), (35, 17), (29, 14), (35, 8)])
        for y in (26, 37, 49, 56): benches(m, 13, y, 19, y+1, 0, 3); benches(m, 45, y, 51, y+1, 0, 3)
    m.finish(RUBBLE)

def tower(m):                                    # Uraniborg: concentric rings, the observatory at the top
    cx, cy = 31.5, 13
    for rad, n in ((11, 3), (20, 4), (29, 5), (38, 6), (47, 7)):
        gaps = [0.35 + (math.pi-0.7)*(k+0.5)/n + m.r.uniform(-.12, .12) for k in range(n)]
        if rad == 11: gaps += [-0.6, -2.5]
        m.ring(cx, cy, rad, gaps, 1.2)
    for k in range(9):                           # star-chart spokes
        a = 0.2 + k*(math.pi-0.4)/8
        for t in (15, 24, 33, 42): m.disc(cx+math.cos(a)*t, cy+math.sin(a)*t, 0.9, "#")
    m.disc(31.5, 6, 1.2, "#"); m.box(26, 12, 27, 13, "#"); m.box(36, 12, 37, 13, "#")
    m.finish(RUBBLE)

GROUPS = {
    "forest01": ["WWWW"], "forest02": ["RWWW", "WWWW", "PWWW"], "forest03": ["WWWWW", "WWWW", "PWWW"],
    "forest04": ["RWWW", "PWWW", "PWWWW"], "forest05": ["PWWW", "WWWW", "=RRW", "=PWWWW"],
    "sewers01": ["rrr", "rrr"], "sewers02": ["rrrr", "rrrr"], "sewers03": ["rrrr", "rrr", "rrr"],
    "sewers04": ["rrrr", "rrrr", "rrrr"], "sewers05": ["=Zrrr", "rrrrr", "rrrr"],
    "labyrinth01": ["CCC", "CCL", "LLL"], "labyrinth02": ["CCCC", "CCLL", "LLL"], "labyrinth03": ["CCCL", "CCCL", "LLLL"],
    "labyrinth04": ["CCCL", "CCLL", "LLLL"], "labyrinth05": ["=YLLL", "CCCL", "CCLL"],
    "hattery01": ["=Hhh", "hhh", "hhh"],
    "labs01": ["EEE", "EEE"], "labs02": ["EEEE", "EEEE"], "labs03": ["EEEE", "EEE", "EEE"], "labs04": ["EEEE", "EEEE", "EEEE"],
    "labs05": ["=VEE", "EEEE", "EEEE"], "tower01": ["TEEE", "EEE"],
}
# packs live at the landmarks of the map: clearing, ruins, dens, road bends, the way from gate to cabin
ANCHORS = {"forest01": [(33, 11)], "forest02": [(13, 42), (49, 43), (14, 16), (46, 13), (30, 29), (52, 29)],
           "forest03": [(14, 14), (47, 12), (12, 40), (50, 36), (31, 26), (50, 53)],
           "forest04": [(53, 43), (20, 38), (9, 29), (38, 21), (54, 16), (50, 6)], "forest05": [(31, 27), (31, 19), (29, 23), (34, 23)]}
BOSS_XY = {"sewers05": (32, 8), "labyrinth05": (32, 26), "hattery01": (32, 19), "labs05": (32, 8), "tower01": (31, 9)}

def build(name):
    act, k = name[:-2], int(name[-2:]); last = ""
    for seed in range(400):
        try:
            m = Map(name, seed)
            {"forest": forest, "sewers": sewers, "labyrinth": labyrinth, "labs": labs}.get(act, lambda m, k: (hattery if act == "hattery" else tower)(m))(m, k)
            if name == "tower01": m.box(30, 8, 32, 10, "."); m.connect(); m.fixruns()
            if m.act != "FOREST": m.torches()
            grp = [(g.lstrip("="), "zone" if g[0] == "=" else None) for g in GROUPS[name]]; b = BOSS_XY.get(name); fixed = ()
            if name == "forest05": fixed = (("m", 31, 11), ("A", 29, 10), ("A", 33, 10))
            if name == "tower01":
                tower_place(m, b)
            else: m.place(groups=grp, boss_xy=b, fixed=fixed)
            bad, _ = V.check(name, m.g)
            if not bad: return m, seed
            last = "; ".join(bad); dbg(name, seed, last)
        except RuntimeError as e: last = str(e); dbg(name, seed, last)
    raise SystemExit(f"{name}: no valid map, last: {last}")

def tower_place(m, b):                           # keyless: Tycho waits at the top, everyone else below
    g = m.g; d = V.bfs(g, [START]); free = lambda c: g[c[1]][c[0]] == "."
    if b not in d: raise RuntimeError("boss cut off")
    near = V.bfs(g, [b], "", 3); sp = sorted((c for c in near if free(c)), key=lambda c: near[c] + m.r.random())
    for ch, c in zip("TEEE", [b] + [c for c in sp if near[c] >= 2]): g[c[1]][c[0]] = ch
    pool = [c for c in d if free(c) and 28 < d[c] < d[b] - 24 and len(V.bfs(g, [c], "", 3)) > 15]
    if not pool: raise RuntimeError("tower pool")
    c = m.r.choice(pool); near = V.bfs(g, [c], "", 2)
    for ch, p in zip("EEE", [p for p in near if free(p)]): g[p[1]][p[0]] = ch
    m.centres = [b, c]; m.pickups(dict(ROSTER["tower01"]), d, d, set())

def citadel(name, src):
    """enemies and A/q re-rostered, torches added; walls, doors, keys, weapons, medkits, B/C/D stay"""
    base = V.load(src); keep_gk = {}
    for seed in range(400):
        m = Map(name, seed); m.g = [r[:] for r in base]; g = m.g; r = m.r
        boss = V.cells(g, "G"); kk = V.cells(g, "K") if boss else []
        for x, y in V.cells(g, "FOUKAqt"): g[y][x] = "#" if g[y][x] == "t" else "."
        d = V.bfs(g, [START]); dc = V.bfs(g, [START], "123"); free = lambda c: g[c[1]][c[0]] == "."
        try:
            en = dict(CITADEL_ENEMIES[name]); centres = []; packs = []
            if boss:
                for x, y in kk: g[y][x] = "K"
                en["K"] -= 2; en["G"] = 0; en["F"] -= 1; near = V.bfs(g, boss, "", 4); c = r.choice([c for c in near if free(c) and near[c] > 1]); g[c[1]][c[0]] = "F"
                centres.append(boss[0])
            left = [c for c in "KUOF" for _ in range(en.get(c, 0))]; n = max(1, round(len(left) / 4)); packs = [left[i::n] for i in range(n)]
            behind = [c for c in d if c not in dc and free(c)]; front = [c for c in dc if free(c)]
            for i, p in enumerate(packs):        # locked halves keep their garrison: at least half the packs behind doors
                pool = [c for c in (behind if behind and i % 2 == 0 and not boss else front if i % 2 else list(d)) if free(c) and d[c] > SAFE_BFS + 6]
                for t in range(3000):
                    c = r.choice(pool); near = V.bfs(g, [c], "123", 3); sp = [q for q in near if free(q)]
                    if len(sp) < len(p) + 3 or any(V.bfs(g, [o]).get(c, 99) < max(12, 26 - t//150) for o in centres): continue
                    break
                else: raise RuntimeError("pack")
                centres.append(c); r.shuffle(sp)
                for ch, q in zip(p, sp): g[q[1]][q[0]] = ch
            tot = CITADEL_AMMO[name]; ros = dict(A=tot-2, q=2); m.centres = centres
            m.pickups(ros, d, d, set()); m.torches(False); bad, _ = V.check(name, g)
            if not bad: return m, seed
            last = "; ".join(bad); dbg(name, seed, last)
        except RuntimeError as e: last = str(e); dbg(name, seed, last)
    raise SystemExit(f"{name}: {last}")

def main():
    here = os.path.dirname(os.path.abspath(__file__)); out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "..", "maps")
    only = sys.argv[2:]
    for name, _, act in LEVELS:
        if only and name not in only: continue
        p = os.path.join(out, name + ".map"); m, seed = citadel(name, p) if act == "CITADEL" else build(name)
        open(p, "w").write(m.text()); print(name, "seed", seed, f"dens {m.dens():.3f}", flush=True)

if __name__ == "__main__": main()
