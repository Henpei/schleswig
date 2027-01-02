#!/usr/bin/env python3
"""Generates all 27 campaign maps (MAPS V2). Deterministic: fixed seeds per map name; the first seed
that passes validate.check wins. The OUTPUT files in maps/ are the canon; this never runs in the game.
Usage: generate.py [mapsdir] [name ...]

Structure: the map starts solid. One self-avoiding MAIN PATH is carved from S to the exit, room by
room, in the style of the act; 2-5 SIDE BRANCHES (dead ends, narrower) hold optional pickups. Unused
space stays solid. Then: material zones, encounters on the path, items, light."""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from spec import *
import validate as V

N = 64; SX, SY = START
PITCH = 12; COL = [8, 20, 32, 44, 56]; ROW = [8, 20, 32, 44, 56]     # node centres of the room graph

class Retry(Exception): pass

class Map:
    def __init__(s, name, seed):
        s.name = name; s.act = PROFILE[name]; s.k = int(name[-2:]); s.r = random.Random(f"v2/{name}/{seed}")
        s.g = [["#"]*N for _ in range(N)]; s.zones = []; s.vaults = []; s.branch = []; s.rooms = []; s.cabin = None
    def put(s, x, y, c):
        if 1 <= x < N-1 and 1 <= y < N-1: s.g[int(y)][int(x)] = c
    def box(s, x0, y0, x1, y1, c="."):
        for y in range(min(y0, y1), max(y0, y1)+1):
            for x in range(min(x0, x1), max(x0, x1)+1): s.put(x, y, c)
    def disc(s, cx, cy, r, c="."):
        for y in range(int(cy-r)-1, int(cy+r)+2):
            for x in range(int(cx-r)-1, int(cx+r)+2):
                if (x-cx)**2 + (y-cy)**2 <= r*r + .3: s.put(x, y, c)
    def solid(s, x0, y0, x1, y1): return all(1 <= x < N-1 and 1 <= y < N-1 and s.g[y][x] == "#" for x in range(x0, x1+1) for y in range(y0, y1+1))
    def hall(s, x0, y0, x1, y1, w):                      # axis-aligned corridor of width w
        a, b = (w-1)//2, w//2; s.box(min(x0, x1)-a, min(y0, y1)-a, max(x0, x1)+b, max(y0, y1)+b)
    def link(s, a, b, w):                                # corridor with one bend in the middle
        (x0, y0), (x1, y1) = a, b
        if abs(x1-x0) > abs(y1-y0): m = (x0+x1)//2; pts = [(x0, y0), (m, y0), (m, y1), (x1, y1)]
        else: m = (y0+y1)//2; pts = [(x0, y0), (x0, m), (x1, m), (x1, y1)]
        for p, q in zip(pts, pts[1:]): s.hall(*p, *q, w)
        return pts
    def zone(s, z, x0, y0, x1, y1): s.zones.append((z, max(0, x0), max(0, y0), min(N-1, x1), min(N-1, y1)))
    def whole(s): return len(V.bfs(s.g, [START])) == len(V.open_set(s.g))
    def pillar(s, x0, y0, x1, y1):                       # solid block inside a room; undone if it cuts anything off
        old = [r[:] for r in s.g]
        if any(s.g[y][x] != "." for x in range(x0, x1+1) for y in range(y0, y1+1)): return
        s.box(x0, y0, x1, y1, "#")
        if not s.whole(): s.g = old
    def text(s):
        out = "\n".join("".join(r) for r in s.g) + f"\n@default {DEFAULT_ZONE[s.act]}\n"
        return out + "".join("@zone %s %d %d %d %d\n" % z for z in s.zones)

    # ---- room graph ----------------------------------------------------
    def walk(s, length):
        """self-avoiding node walk from the S node, ending in the far half of the map"""
        r = s.r; start = (2, 4)
        for _ in range(4000):
            p = [start]
            while len(p) < length:
                x, y = p[-1]; n = [(x+a, y+b) for a, b in V.DIRS if 0 <= x+a < 5 and 0 <= y+b < 5 and (x+a, y+b) not in p]
                if not n: break
                p.append(r.choice(n))
            if len(p) == length and p[-1][1] <= 2 and p[1] != (2, 3) or len(p) == length and p[-1][1] <= 1: return p
        raise Retry("walk")
    def layout(s, length, branches, jit=2):
        r = s.r; s.path = s.walk(length); used = set(s.path); s.c = {}
        for n in s.path: s.c[n] = (COL[n[0]] + r.randint(-jit, jit), ROW[n[1]] + r.randint(-jit, jit))
        s.c[(2, 4)] = (32, 56)
        cand = [(i, (p[0]+a, p[1]+b)) for i, p in enumerate(s.path[1:-1], 1) for a, b in V.DIRS if 0 <= p[0]+a < 5 and 0 <= p[1]+b < 5]
        cand = [(i, n) for i, n in cand if n not in used]; r.shuffle(cand); s.side = []
        need = branches
        for i, n in cand:
            if len(s.side) < need and n not in used and all(abs(i-j) >= 1 for j, _ in s.side):
                used.add(n); s.side.append((i, n)); s.c[n] = (COL[n[0]] + r.randint(-1, 1), ROW[n[1]] + r.randint(-1, 1))
        if len(s.side) < 2: raise Retry("branches")
        s.side.sort()
    def exit_niche(s, near, rad=7):
        """X = a one-cell doorway in the wall of the last room, as far down the path as possible"""
        d = V.bfs(s.g, [START]); best = []
        for y in range(2, N-2):
            for x in range(2, N-2):
                if s.g[y][x] != "#" or abs(x-near[0]) > rad or abs(y-near[1]) > rad: continue
                o = [(a, b) for a, b in V.DIRS if s.g[y+b][x+a] != "#"]
                if len(o) != 1 or (x+o[0][0], y+o[0][1]) not in d: continue
                a, b = o[0]; back = s.g[y-b][x-a] == "#" and s.g[y+a][x+b] == s.g[y-a][x-b] == "#"
                depth = 0
                while depth < 9 and s.g[y+b*(depth+1)][x+a*(depth+1)] == ".": depth += 1
                if back and depth >= 3: best.append((d[(x+a, y+b)] + min(depth, 6) + s.r.random(), (x, y)))
        if not best: raise Retry("exit")
        x, y = max(best)[1]; s.g[y][x] = "X"
    def lock(s, door, centre, rad, inner):
        """2-cell door across the corridor mouth of the side room at `centre`; zone = the room"""
        for c in sorted(V.open_set(s.g), key=lambda c: abs(c[0]-centre[0]) + abs(c[1]-centre[1])):
            if s.g[c[1]][c[0]] != "." or max(abs(c[0]-centre[0]), abs(c[1]-centre[1])) <= inner: continue
            if max(abs(c[0]-centre[0]), abs(c[1]-centre[1])) > rad: break
            for a, b in ((1, 0), (0, 1)):
                e = (c[0]+a, c[1]+b)
                if s.g[e[1]][e[0]] != "." or s.g[c[1]-b][c[0]-a] != "#" or s.g[e[1]+b][e[0]+a] != "#": continue
                s.g[c[1]][c[0]] = s.g[e[1]][e[0]] = door; cut = V.open_set(s.g) - set(V.bfs(s.g, [START], V.LOCKS)) - {c, e}
                if centre in cut and 6 <= len(cut) <= 90: return
                s.g[c[1]][c[0]] = s.g[e[1]][e[0]] = "."
        raise Retry("lock")

    # ---- content -------------------------------------------------------
    def content(s):
        g, r = s.g, s.r; ros = dict(ROSTER[s.name]); free = lambda c: g[c[1]][c[0]] == "."
        path = V.main_path(g)
        if len(path) <= ROUTE_MIN: raise Retry(f"path {len(path)}")
        L = len(path) - 1; ds = V.bfs(g, [START]); dp = V.bfs(g, path); at = V.along(path); s.pathc = path
        if max(dp.values()) > BRANCH_MAX: raise Retry("deep branch")
        if V.longest_run(g) > RUN_MAX[s.act]: raise Retry("open run")
        if any(b - a > LOOP_MAX for _, a, b in V.side_areas(g, path)): raise Retry("second route")
        def near(c, k): return [p for p in V.bfs(g, [c], V.SHUT, k) if free(p)]
        def put(ch, c): g[c[1]][c[0]] = ch; ros[ch] -= 1
        # packs: evenly along the path, in places wide enough to slip past
        ps = PACKS[s.name]; n = len(ps); lo = SAFE_BFS + 6; spots = []; boss = ps[-1][0] in BOSS.get(s.act, "")
        for i, p in enumerate(ps):
            t = L - 5 if boss and i == n-1 else lo + (L - 7 - lo) * (i + .75) / n
            pool = [j for j in range(lo, L-2) if abs(j-t) <= (3 if boss and i == n-1 else 7) and len(near(path[j], 3)) >= 9 + len(p) and (not spots or j - spots[-1] >= 11)
                    and not (s.cabin and abs(j - s.cabin) < 7)]
            if s.name == "forest05" and "P" in p: pool = [j for j in pool if j > s.cabin]
            if not pool: raise Retry(f"pack {p}")
            spots.append(min(pool, key=lambda j: abs(j-t) - .4*len(near(path[j], 3)) + r.random()))
        for j, p in zip(spots, ps):
            c = path[j]; put(p[0], c); q = sorted((x for x in near(c, 3) if dp[x] <= PATH_ENEMY and ds[x] > SAFE_BFS+1), key=lambda x: abs(x[0]-c[0]) + abs(x[1]-c[1]) + 1.7*r.random())
            q = [x for x in q if x not in path] + [x for x in q if x in path]     # the others stand beside the path: room to slip past
            if len(q) < len(p) - 1: raise Retry("pack room")
            for ch, x in zip(p[1:], q): put(ch, x)
        # weapons on the path, before the first pack that needs them; keys on the path between the packs
        first = spots[0]; step = 6
        for w in "xfmkc":
            if not ros.get(w): continue
            if s.cabin: c = s.porch
            else:
                foes = [j for j, p in zip(spots, ps) if set(p) & set(WEAPON_BEFORE[w])]; hi = min(foes, default=L) - 6
                j = max(step, first - 5) if w in "kc" and s.name != "tower01" else step
                if s.name == "tower01": j = spots[-1] - 14
                pool = [i for i in range(j, min(hi, j+14)) if free(path[i])]
                if not pool: raise Retry("weapon")
                c = path[pool[0]]; step = pool[0] + 5
            put(w, c)
        ks = [k for k in "bsg" if ros.get(k)]
        for i, k in enumerate(ks):
            a, b = spots[min(i, n-2)] + 4, spots[min(i, n-2)+1] - 3; pool = [path[j] for j in range(a, b) if free(path[j])]
            if not pool: raise Retry("key")
            put(k, pool[len(pool)//2])
        # pickups: first ammo near S, every side area pays, the rest lies along the path
        def drop(ch, pool):
            pool = sorted(c for c in pool if free(c))
            if not pool: raise Retry("no spot for " + ch)
            put(ch, r.choice(pool))
        drop("q" if s.act == "FOREST" else "A", [c for c in ds if 4 <= ds[c] <= AMMO_NEAR_S - 1])
        rest = [c for c in "AqBCD" for _ in range(ros.get(c, 0))]; med = ["M"] * ros.get("M", 0); r.shuffle(rest)
        def take(): return rest.pop() if rest else med.pop() if med else None
        for room in s.vaults:                             # locked room: a medkit when there are two, else ammo, plus ammo
            for ch in ([med.pop()] if len(med) > 1 else []) + [take(), take()]:
                if ch: drop(ch, room)
        if s.cabin:
            for ch in ("A", "M"):
                (rest if ch == "A" else med).remove(ch) if ch in (rest if ch == "A" else med) else None
                if ros.get(ch): drop(ch, s.inside)
        for c in s.branch:
            ch = med.pop() if len(med) > 1 else take()
            if ch: drop(ch, [p for p in near(c, 3)])
        line = [c for c in dp if dp[c] <= 1 and at(c) > 10 and free(c)]; todo = rest + med; r.shuffle(todo)
        for i, ch in enumerate(todo):
            t = 12 + (L-16) * (i+.5) / max(1, len(todo)); drop(ch, [c for c in line if abs(at(c) - t) <= 6])
        if s.act == "FOREST": s.fires(path, spots, dp)
        else: s.torches()
    def extras(s, dz):
        """ARSENAL-9-1-R2: the EXTRAS of spec.py on free floor, from their own random stream; the finished map
        stays as it is. Skeletons stand alone beside the path in a place wide enough to slip past."""
        ex = EXTRAS.get(s.name)
        if not ex: return
        g = s.g; r = random.Random(f"arsenal9/{s.name}"); path = V.main_path(g); L = len(path) - 1
        dp = V.bfs(g, path); ds = V.bfs(g, [START]); at = V.along(path); free = lambda c: g[c[1]][c[0]] == "."
        foes = V.cells(g, ENEMIES[s.act]); first = min(at(e) for e in foes)
        for _ in range(400):
            put = []
            def drop(ch, pool):
                pool = sorted(c for c in pool if free(c))
                if pool: c = r.choice(pool); g[c[1]][c[0]] = ch; put.append(c)
            for ch, n in ex.items():
                if ch in "ne": drop(ch, path[6:first - 5])
                elif ch == "N":
                    near = V.bfs(g, foes, limit=CLUSTER_LINK + 1)
                    drop(ch, [c for c in dp if dp[c] == 1 and c not in near and ds[c] > SAFE_BFS + 4 and .35 < at(c) / L < .9 and len(V.bfs(g, [c], V.SHUT, 3)) >= 16])
                    if n > 1 and put: drop(ch, [c for c in V.bfs(g, [put[-1]], limit=2) if dp[c] <= 2 and c not in path])
                else:
                    for i in range(n):
                        t = L * (i + .2 + .6 * r.random()) / n; drop(ch, [c for c in dp if dp[c] <= 2 and ds[c] > 8 and abs(at(c) - t) <= 8])
            if not V.check(s.name, g, dz, s.zones, 1)[0]: return
            for c in put: g[c[1]][c[0]] = "."
        raise SystemExit(f"{s.name}: no place for the EXTRAS")

    def gate_pass(s, dz):
        """KEY-PROGRESSION-1: the finished map gets its required gates. The layout's vault KEYS come off (the
        required keys replace them) but the vault DOORS stay locked (KEY-PROGRESSION-1-CORRECT-1, captain's
        ruling: optional vaults locked again with their parent key types; the required keys are permanent flags
        in the game and open the vaults of the same type too). Every gate closes a narrow place of the main path
        between two packs: two door cells, the rest of the width walled up. Key n lies beside the path between
        gate n-1 and gate n, after a pack where there is one. No random numbers: the first combination that
        passes every rule wins, best score first. Nothing else on the map moves."""
        need = gates(s.name); g = s.g
        if not need: return
        for c in V.cells(g, "bsg"): g[c[1]][c[0]] = "."
        path = V.main_path(g); L = len(path) - 1; at = V.along(path); ex = path[-1]; foes = [at(e) for e in V.cells(g, ENEMIES[s.act])]
        groups = [sorted(at(e) for e in p) for p in V.packs(g, V.cells(g, ENEMIES[s.act]))]; cand = []; whole = len(V.open_set(g))
        for i in range(GATE_LEAD + 6, L - 3):
            x, y = path[i]; dx, dy = path[i+1][0] - x, path[i+1][1] - y
            if (x - path[i-1][0], y - path[i-1][1]) != (dx, dy): continue            # a straight step: the gate stands square in the way
            if any(abs(f - i) <= GATE_PACK for f in foes) or any(p[0] < i < p[-1] for p in groups): continue
            a, b = abs(dy), abs(dx); run = [(x, y)]
            while g[run[-1][1]+b][run[-1][0]+a] not in V.SOLID: run.append((run[-1][0]+a, run[-1][1]+b))
            while g[run[0][1]-b][run[0][0]-a] not in V.SOLID: run.insert(0, (run[0][0]-a, run[0][1]-b))
            if not 2 <= len(run) <= GATE_WIDTH or any(g[q[1]][q[0]] != "." for q in run): continue
            k = run.index((x, y))
            for pair in ((k, k+1), (k-1, k)):
                if pair[0] < 0 or pair[1] >= len(run): continue
                door = [run[q] for q in pair]
                if any(g[q[1]+t*dy][q[0]+t*dx] not in ".p" for q in door for t in (-1, 1)): continue    # free floor (or a campfire) before and behind both halves
                if any(g[q[1]+f][q[0]+e] == "t" for q in run for e, f in V.DIRS): continue            # no torch in the frame
                old = [r[:] for r in g]
                for q in run: g[q[1]][q[0]] = "#"
                for q in door: g[q[1]][q[0]] = "1"
                ok = ex not in V.bfs(g, [START], "1") and len(V.bfs(g, [START])) == len(V.open_set(g)) == whole - len(run) + 2
                for y2 in range(N): g[y2][:] = old[y2]
                if ok: cand.append((i, len(run), run, door)); break
        want = GATE_AT[len(need)]; import itertools
        cols = [sorted(cand, key=lambda c: abs(c[0]/L - w) * 100 + 2 * c[1])[:14] for w in want]
        combos = sorted(itertools.product(*cols), key=lambda t: sum(abs(c[0]/L - w) * 100 + 2 * c[1] for c, w in zip(t, want))); base = [r[:] for r in g]; why = {}
        for t in combos:
            pos = [c[0] for c in t]
            if any(b - a < GATE_LEAD + 6 for a, b in zip(pos, pos[1:])): continue
            for (_, _, run, door), ch in zip(t, need):
                for q in run: g[q[1]][q[0]] = "#"
                for q in door: g[q[1]][q[0]] = ch
            p2 = V.main_path(g, need); dp = V.bfs(g, p2, V.SHUT); a2 = V.along(p2); gi = [next((i for i, q in enumerate(p2) if g[q[1]][q[0]] == ch), -1) for ch in need]; prev = 4; ok = bool(p2) and min(gi) > 0
            for ch, j in zip(need, gi) if ok else ():
                seg = [c for c, d in dp.items() if d == KEY_BESIDE and g[c[1]][c[0]] == "." and prev + 3 <= a2(c) <= j - GATE_LEAD and not any(g[c[1]+f][c[0]+e] in "pX" + V.LOCKS for e, f in V.DIRS)]
                after = [a2(e) for e in V.cells(g, ENEMIES[s.act]) if prev < a2(e) < j - GATE_LEAD - 3]; t0 = max(after) + 3 if after else (prev + j) / 2
                if not seg: ok = False; break
                k = min(sorted(seg), key=lambda c: abs(a2(c) - t0)); g[k[1]][k[0]] = DOORS[ch]; prev = j
            bad = V.check(s.name, g, dz, s.zones, 2)[0] if ok else ["no place for a key"]
            if not bad: return
            w = "".join(c for c in bad[0] if not c.isdigit()); why[w] = why.get(w, 0) + 1
            for y in range(N): g[y][:] = base[y]
        raise SystemExit(f"{s.name}: no place for the gates, {len(cand)} sites, {why}")

    def carry_pass(s, dz):
        """KEY-PROGRESSION-1-CORRECT-5: the CARRIED keys (iron, platinum) and their optional vaults, on the otherwise
        finished map. A key lies KEY_BESIDE the path between the last gate and the exit. A vault is a room cut into
        solid rock beside the path, behind two door cells, its loot along the back wall. No random numbers: the best
        place that passes every rule wins. Only '#' of the new room and the '.' under the key change."""
        g = s.g; need = gates(s.name); path = V.main_path(g, need); L = len(path) - 1; at = V.along(path)
        if not carry(s.name) and not any(d in CARRIED for d in vaults(s.name)): return
        dp = V.bfs(g, path, V.SHUT); foes = V.cells(g, ENEMIES[s.act]); stops = [i for i, (x, y) in enumerate(path) if g[y][x] in V.LOCKS]
        for k in carry(s.name):
            a = stops[-1]; free = [c for c, d in dp.items() if d == KEY_BESIDE and g[c[1]][c[0]] == "." and a + 4 <= at(c) <= L - 4
                                   and not any(g[c[1]+f][c[0]+e] in "pX" + V.LOCKS for e, f in V.DIRS) and all(abs(c[0]-x) + abs(c[1]-y) > 1 for x, y in foes)]
            x, y = min(free, key=lambda c: (abs(at(c) - (a + (L - a) * .4)), c)); g[y][x] = k
        zoned = {(x, y) for _, x0, y0, x1, y1 in s.zones for x in range(x0, x1+1) for y in range(y0, y1+1)}; lit = V.bfs(g, V.cells(g, "t"), limit=TORCH_BFS - 4); cand = []
        for (x, y), d in dp.items():
            i = at((x, y))
            if d > VAULT_OFF or (x, y) not in lit or g[y][x] != "." or i < 12 or any(abs(i - q) <= GATE_PACK for q in stops): continue
            for dx, dy in V.DIRS:
                a, b = abs(dy), abs(dx)                                        # along the door wall
                if (x+a, y+b) not in dp or g[y+b][x+a] != ".": continue
                for n, (w, h) in enumerate(VAULT_ROOMS):
                    for o in range(1, w - 2):
                        door = [(x+dx, y+dy), (x+dx+a, y+dy+b)]
                        room = [(x + dx*(2+v) + a*(u-o), y + dy*(2+v) + b*(u-o)) for v in range(h) for u in range(w)]; body = set(room) | set(door)
                        rim = {(p+e, q+f) for p, q in body for e in (-1, 0, 1) for f in (-1, 0, 1)} - body - {(p-dx, q-dy) for p, q in door}
                        rim = {c for c in rim if (c[0]-x)*dx + (c[1]-y)*dy > 0}        # the corridor side is the corridor's business
                        if body & zoned or not all(0 <= p < N and 0 <= q < N and g[q][p] == "#" for p, q in body | rim) or any(p in (0, N-1) or q in (0, N-1) for p, q in body): continue
                        cand.append((round(abs(i/L - VAULT_AT) + .05*n, 4), i, (x, y), (dx, dy), o, door, room, w)); break
        for d, loot in vaults(s.name).items():
            if d not in CARRIED: continue
            old = [r[:] for r in g]
            for _, _, _, _, _, door, room, w in sorted(cand):
                for x, y in room: g[y][x] = "."
                for x, y in door: g[y][x] = d
                back = room[-w:]
                for c, q in zip(loot, (back[0], back[-1], back[w//2])): g[q[1]][q[0]] = c
                bad = V.check(s.name, g, dz, s.zones)[0]
                if not bad: break
                for y in range(N): g[y][:] = old[y]
            else: raise SystemExit(f"{s.name}: no place for vault {d}, {len(cand)} sites")

    def fires(s, path, spots, dp):
        """campfire chain: from every fire the next one is in sight; one follows every pack (rest point);
        from the last one the exit is in sight"""
        g, r = s.g, s.r; L = len(path) - 1; at = V.along(path)
        cand = {}
        for c in dp:
            if g[c[1]][c[0]] == "." and 1 <= dp[c] <= FIRE_ROUTE and not (s.cabin and s.incabin(c)): cand.setdefault(at(c), []).append(c)
        def sees(i, c): return any(V.los(g, p, c) for p in path[max(0, i-3):i+4])
        ends = [max(at(e) for e in V.cells(g, ENEMIES["FOREST"]) if abs(at(e)-j) <= 5) for j in spots]
        # shortest chain that satisfies every rule = BFS over (fire position, fire cell)
        import heapq
        q = [(0, 0, -1, None)]; best = {}; prev = {}
        while q:
            cost, i, _, c = heapq.heappop(q)
            if (i, c) in best: continue
            best[(i, c)] = cost
            if c and L - i <= 14 and L - i >= 3 and sees(i, path[-1]) and all(any(0 < f <= FIRE_AFTER_PACK for f in (i - e,)) or e < i for e in ends):
                out = []; k = (i, c)
                while k[1]: out.append(k[1]); k = prev[k]
                for x, y in out: g[y][x] = "p"
                return
            for j in range(i + (6 if not c else 9), min(L, i + (20 if not c else FIRE_GAP - 2))):
                if any(abs(j - e) < 4 or i <= e < j - FIRE_AFTER_PACK for e in ends): continue       # rest point: right after the pack, never among it
                for d in cand.get(j, []):
                    ok = any(V.los(g, p, d) for p in path[:3]) if not c else sees(i, d)
                    if ok and (j, d) not in best and ((j, d) not in prev or r.random() < .3):
                        prev[(j, d)] = (i, c); heapq.heappush(q, (cost + 1 + .02*r.random(), j, r.random(), d))
        raise Retry("campfire chain")
    def torches(s):
        """wall lights: greedy cover + ruin-and-recreate until every open cell is within TORCH_BFS"""
        g, r = s.g, s.r; opens = sorted(V.open_set(g)); idx = {c: i for i, c in enumerate(opens)}
        door = V.cells(g, "123dX"); cand = {}
        for y in range(1, N-1):
            for x in range(1, N-1):
                if g[y][x] != "#" or not any(g[y+b][x+a] not in "#123dX" for a, b in V.DIRS): continue
                if any(abs(x-a)+abs(y-b) == 1 for a, b in door): continue
                m = 0
                for c in V.bfs(g, [(x, y)], "", TORCH_BFS):
                    if c in idx: m |= 1 << idx[c]
                cand[(x, y)] = m
        full = (1 << len(opens)) - 1; far = lambda a, b: max(abs(a[0]-b[0]), abs(a[1]-b[1])) >= TORCH_MIN_CHEB
        def fill(sel, noise):
            left = full
            for c in sel: left &= ~cand[c]
            c2 = [(k, m) for k, m in cand.items() if all(far(k, c) for c in sel)]
            while left and len(sel) < TORCH_MAX and c2:
                k = max(c2, key=lambda t: (t[1] & left).bit_count() * (1 - noise * r.random()))[0]
                if not cand[k] & left: break
                sel.append(k); left &= ~cand[k]; c2 = [t for t in c2 if far(t[0], k)]
            return left, c2
        best = []; left, more = fill(best, 0)
        for t in range(60):
            if not left: break
            c = r.choice(best); near = sorted(best, key=lambda b: (b[0]-c[0])**2 + (b[1]-c[1])**2); cut = set(near[:r.randrange(2, 8)])
            sel = [b for b in best if b not in cut]; l2, m2 = fill(sel, .25)
            if (l2.bit_count(), len(sel)) <= (left.bit_count(), len(best)): best, left, more = sel, l2, m2
        if left: raise Retry(f"{left.bit_count()} cells dark")
        # spare torches go to the main path: the lit way is the way on
        near = V.bfs(g, s.pathc, limit=3); gap = 7
        for c in sorted(cand, key=lambda c: r.random()):
            if len(best) >= TORCH_MAX - 2: break
            if any((c[0]+a, c[1]+b) in near for a, b in V.DIRS) and all(max(abs(c[0]-b[0]), abs(c[1]-b[1])) >= gap for b in best): best.append(c)
        for x, y in best: g[y][x] = "t"

# ======================= act templates =======================
def forest(m):
    """a beaten path through dense wood: 4-5 cells wide, clearings at the nodes, a ragged fringe of single
    trees on both sides, side trails half as wide. Per map: 2 = farm ruins, 3 = rock dens, 4 = road, 5 = cabin"""
    r, k = m.r, m.k; m.layout({1: 7, 2: 8, 3: 8, 4: 9, 5: 9}[k], 2 if k < 3 else 3, 2 if k != 5 else 1)
    w = 1.6 if k != 4 else 2.0; pts = [m.c[n] for n in m.path]; line = []
    def trail(a, b, w):
        mx, my = (a[0]+b[0])/2 + r.uniform(-1.6, 1.6), (a[1]+b[1])/2 + r.uniform(-1.6, 1.6); out = []
        for i in range(25):
            t = i/24; x = (1-t)**2*a[0] + 2*t*(1-t)*mx + t*t*b[0]; y = (1-t)**2*a[1] + 2*t*(1-t)*my + t*t*b[1]; out.append((x, y)); m.disc(x, y, w)
        return out
    for a, b in zip(pts, pts[1:]): line += trail(a, b, w)
    glades = [(c, r.uniform(2.8, 3.8)) for c in pts[1:]]
    for c, rad in glades: m.disc(*c, rad)
    path = V.open_set(m.g)
    fr = {(x+a, y+b) for x, y in path for a in (-1, 0, 1) for b in (-1, 0, 1)} - path     # fringe: light undergrowth, still walkable
    for x, y in sorted(fr):
        if r.random() < .42 and not m.near_other((x, y), line): m.put(x, y, ".")
    m.box(30, 57, 34, 61)
    for j, (i, n) in enumerate(m.side):
        a, b = m.c[m.path[i]], m.c[n]
        if k == 5 and j == len(m.side)-1: m.link(a, b, 2); m.box(b[0]-2, b[1]-2, b[0]+2, b[1]+2); shed = b; m.zone("R", b[0]-3, b[1]-3, b[0]+3, b[1]+3); continue
        trail(a, b, .9); m.disc(*b, r.uniform(2.2, 2.9)); m.branch.append(b)
    if k == 5: cabin(m)
    drop_islands(m)
    for c, rad in glades[:-1]:                                    # a lone tree or two in the clearings
        if m.cabin and math.dist(c, m.yard) < 6: continue
        x, y = int(c[0] + r.choice((-2, 2))), int(c[1] + r.choice((-2, 2))); m.pillar(x, y, x, y)
    if k == 2:                                                    # the burned farms: charred walls at the clearings
        for c, rad in glades[1:-1:2] + [(b, 2) for b in m.branch]:
            x, y = c; m.zone("R", x-5, y-5, x+5, y+5)
            for q in ((x-2, y-2, x-1, y-2), (x+2, y+1, x+2, y+2)): m.pillar(*q)
    if k == 3:                                                    # the wolf dens: rock hollows
        for b in m.branch: m.zone("K", b[0]-4, b[1]-4, b[0]+4, b[1]+4)
        for c, rad in glades[2::2]: m.zone("K", c[0]-5, c[1]-5, c[0]+5, c[1]+5)
    m.exit_niche(pts[-1])
    if k == 5: m.lock("1", shed, 9, 2); m.vaults.append([p for p in V.bfs(m.g, [shed], V.LOCKS) if m.g[p[1]][p[0]] == "."])   # the hunters' store shed

def near_other(m, c, line):
    """would opening c touch another stretch of the path? (keeps the walls between two bends closed)"""
    i = min(range(len(line)), key=lambda i: math.dist(line[i], c))
    return any(math.dist(line[j], c) < 4.2 and abs(j-i) > 26 for j in range(len(line)))
Map.near_other = near_other

def drop_islands(m):
    d = V.bfs(m.g, [START])
    for x, y in V.open_set(m.g) - set(d): m.g[y][x] = "#"

def cabin(m):
    """the hunting cabin: a free-standing 9x7 log house beside a clearing of the path. Door ('d') toward the
    path, windows, a fire inside. The musket lies on the doorstep. Its rectangle is material zone H."""
    r = m.r; used = set(m.path) | {n for _, n in m.side}; opt = []
    for i, n in enumerate(m.path[2:-2], 2):
        for a, b in V.DIRS:
            q = (n[0]+a, n[1]+b)
            if 0 <= q[0] < 5 and 0 <= q[1] < 5 and q not in used: opt.append((i, n, a, b))
    opt = [o for o in opt if o[0] <= 4]
    if not opt: raise Retry("cabin site")
    i, n, a, b = r.choice(opt); cx, cy = m.c[n]; hx, hy = (4, 3); x, y = cx + a*(hx+4), cy + b*(hy+4)
    if not (hx+2 < x < N-3-hx and hy+2 < y < N-3-hy): raise Retry("cabin edge")
    m.box(x-hx-1, y-hy-1, x+hx+1, y+hy+1); m.disc(cx, cy, 3.6); m.box(x-hx, y-hy, x+hx, y+hy, "#"); m.box(x-hx+1, y-hy+1, x+hx-1, y+hy-1)
    dx, dy = x - a*hx, y - b*hy; m.g[dy][dx] = "d"; m.box(min(dx-a, cx), min(dy-b, cy), max(dx-a, cx), max(dy-b, cy))
    m.box(dx-a-abs(b), dy-b-abs(a), dx-a+abs(b), dy-b+abs(a))
    m.g[y+b*2 if b else y][x+a*3 if a else x] = "p"                  # hearth at the back wall, opposite the door
    m.zone("H", x-hx, y-hy, x+hx, y+hy); win = [(dx+2*b, dy+2*a), (dx-2*b, dy-2*a), (x+b*hx+a*0, y+a*hy) if a else (x+hx, y), (x-hx, y) if b else (x, y-hy)]
    for q in win: m.zone("V", *q, *q)
    m.rect = (x-hx, y-hy, x+hx, y+hy); m.incabin = lambda c: m.rect[0] <= c[0] <= m.rect[2] and m.rect[1] <= c[1] <= m.rect[3]
    m.yard = (cx, cy); m.door = (dx, dy); m.step = (dx-a, dy-b)
    m.inside = [(p, q) for p in range(x-hx+1, x+hx) for q in range(y-hy+1, y+hy) if m.g[q][p] == "."]; m.cabin = 1

def cabin_step(m):
    """path position of the cabin + the doorstep item cell (on or directly beside the path)"""
    path = V.main_path(m.g); d = V.bfs(m.g, path)
    if not path or m.step not in d: raise Retry("cabin path")
    c = min((p for p in V.bfs(m.g, [m.step], V.SHUT, 5) if d[p] <= PATH_ITEM and p not in path), key=lambda p: abs(p[0]-m.step[0]) + abs(p[1]-m.step[1]), default=None)
    if not c: raise Retry("doorstep")
    m.porch = c; m.cabin = min(range(len(path)), key=lambda i: abs(path[i][0]-c[0]) + abs(path[i][1]-c[1]))

def rooms(m, length, branches, main_w, side_w, room, jit=2):
    """shared frame of the indoor acts: rooms at the nodes, corridors with one bend, dead-end side rooms.
    Locked side rooms (keys of the roster) come first."""
    r = m.r; doors = [d for d, k in DOORS.items() if ROSTER[m.name].get(k)]; m.layout(length, branches + len(doors), jit)
    if len(m.side) < len(doors) + 2: raise Retry("side rooms")
    m.box(30, 57, 34, 61)
    for i, n in enumerate(m.path): room(m, *m.c[n], i, False)
    for i, (a, b) in enumerate(zip(m.path, m.path[1:])): m.link(m.c[a], m.c[b], main_w(i) if callable(main_w) else main_w)
    late = sorted(r.sample(range(len(m.side)), len(doors))); todo = []
    for j, (i, n) in enumerate(m.side):
        c = m.c[n]; room(m, *c, i, True); m.link(m.c[m.path[i]], c, 2 if j in late else side_w)
        if j in late: todo.append((doors[late.index(j)], c))
        else: m.branch.append(c)
    return todo

def close(m, todo, inner=3):
    drop_islands(m); m.exit_niche(m.c[m.path[-1]])
    for d, c in todo:
        m.lock(d, c, 9, inner); m.vaults.append([p for p in V.bfs(m.g, [c], V.LOCKS) if m.g[p[1]][p[0]] == "."])

def sewers(m):
    """narrow 2-cell tunnels between round junction chambers; 1: outfall, 2: nests, 3: silver pools (basin in
    the middle), 4: square drains, 5: heap + the Rat King's hall. Chamber floors are zone G (silver water)"""
    r, k = m.r, m.k
    def room(m, x, y, i, side):
        if i == len(m.path)-1 and not side: m.disc(x, y, 5 if k == 5 else 4)
        elif side: m.disc(x, y, 2.3)
        elif k == 4: m.box(x-2, y-2, x+3, y+2)
        elif i: m.disc(x, y, r.choice((3, 3.4)) if k != 3 else 4)
    todo = rooms(m, {1: 8, 2: 9, 3: 9, 4: 10, 5: 10}[k], 3, 2, 1, room); close(m, todo, 2)
    for i, n in enumerate(m.path[1:], 1):
        x, y = m.c[n]
        if k == 3 or (k in (1, 5) and i % 3 == 2): m.pillar(x, y, x+(k == 3), y+(k == 3)); m.zone("G", x-3, y-3, x+3, y+3)
        if k == 5 and i % 2: m.pillar(x-2, y+1, x-2, y+1)

def labyrinth(m):
    """straight walls, NARROW 2-cell passages that open into LARGE pillared corridors (5 wide) and pillar rooms.
    1: square piers, 2: wells, 3: mostly narrow, 4: mostly halls, 5: the captain's hall"""
    r, k = m.r, m.k; big = {1: 3, 2: 4, 3: 5, 4: 2, 5: 3}[k]
    def room(m, x, y, i, side):
        h = 2 if side else 4
        if i or side: m.box(x-h, y-h+(not side and k == 3), x+h, y+h-(not side and k == 3))
    todo = rooms(m, {1: 9, 2: 9, 3: 11, 4: 10, 5: 10}[k], 3, lambda i: 5 if i % big == big-1 else 2, 1, room, 1); close(m, todo, 2)
    for i, n in enumerate(m.path[1:], 1):
        x, y = m.c[n]
        if k == 2 and i % 2: m.pillar(x-1, y-1, x+1, y+1); continue
        s = 1 if k in (1, 4) and i % 2 else 0
        for a in (-2, 2):
            for b in (-2, 2): m.pillar(x+a-s*(a > 0), y+b-s*(b > 0), x+a+s*(a < 0), y+b+s*(b < 0))
    for i in range(big-1, len(m.path)-1, big):                  # pillar row down the middle of the large corridors
        (x0, y0), (x1, y1) = m.c[m.path[i]], m.c[m.path[i+1]]; mx, my = (x0+x1)//2, (y0+y1)//2; m.pillar(mx, my, mx, my)

def citadel(m):
    """barracks and guard rooms joined by 3-cell corridors; every third room is a long rampart hall with
    columns; banners (zone B) hang along the path"""
    r, k = m.r, m.k
    def room(m, x, y, i, side):
        if side: m.box(x-3, y-2, x+3, y+2)
        elif i == len(m.path)-1: m.box(x-4, y-4, x+4, y+4)
        elif i % 3 == k % 3 and i: m.box(x-5, y-2, x+5, y+2)
        elif i: m.box(x-4, y-3, x+4, y+3)
    todo = rooms(m, 9 + (k > 2), 3 if k == 4 else 2, 3, 2, room, 1); close(m, todo)
    for i, n in enumerate(m.path[1:], 1):
        x, y = m.c[n]
        if i % 3 == k % 3: m.pillar(x-3, y, x-3, y); m.pillar(x+3, y, x+3, y)
        elif i % 2: 
            for a in (-2, 2): m.pillar(x+a, y-2, x+a, y-2); m.pillar(x+a, y+2, x+a, y+2)
    accents(m, "B", 6, 14)

def accents(m, zone, gap, most):
    """single wall cells beside the main path get an accent material"""
    m.g[SY][SX] = "S"; path = V.main_path(m.g); near = V.bfs(m.g, path, limit=3); done = []
    for c in sorted(near, key=lambda c: m.r.random()):
        for a, b in V.DIRS:
            q = (c[0]+a, c[1]+b)
            if len(done) < most and m.g[q[1]][q[0]] == "#" and all(max(abs(q[0]-d[0]), abs(q[1]-d[1])) >= gap for d in done) and not any(m.g[q[1]+d][q[0]+e] in "X123" for e, d in V.DIRS):
                done.append(q); m.zone(zone, *q, *q)

def hattery(m):
    """timber-framed workshops: benches stand against the long walls and leave the middle open; drying lofts
    (zone D) as side rooms; the Hatter's hall at the end"""
    def room(m, x, y, i, side):
        if side: m.box(x-3, y-2, x+3, y+2); m.zone("D", x-4, y-3, x+4, y+3)
        elif i: m.box(x-4, y-4, x+4, y+4) if i == len(m.path)-1 else m.box(x-4, y-3, x+4, y+3)
    todo = rooms(m, 10, 3, 3, 2, room, 1); close(m, todo)
    for i, n in enumerate(m.path[1:-1], 1):
        x, y = m.c[n]; m.pillar(x-3, y-2, x-2, y-2); m.pillar(x+2, y+2, x+3, y+2)

LEGS = {   # long straight laboratory corridors
    1: [(32, 59), (32, 50), (8, 50), (8, 35), (54, 35), (54, 19), (14, 19), (14, 8)],
    2: [(32, 59), (32, 47), (54, 47), (54, 11), (37, 11), (37, 30), (9, 30), (9, 9)],
    3: [(32, 59), (32, 53), (56, 53), (56, 38), (8, 38), (8, 22), (55, 22), (55, 8), (32, 8)],
    4: [(32, 59), (32, 52), (9, 52), (9, 9), (24, 9), (24, 36), (42, 36), (42, 9), (56, 9), (56, 30)],
    5: [(32, 59), (32, 48), (9, 48), (9, 31), (55, 31), (55, 14), (28, 14)],
}
def labs(m):
    """LONG 3-cell corridors (zone P, metal panels) with MANY plain tiled rooms (zone T) off both sides, one
    2-cell opening each, nothing standing in the way"""
    r, k = m.r, m.k; pts = LEGS[k]; m.box(30, 57, 34, 61)
    for a, b in zip(pts, pts[1:]): m.hall(*a, *b, 3)
    ex, ey = pts[-1]
    if k == 5: m.box(ex-9, ey-8, ex+4, ey+4); m.zone("T", ex-10, ey-9, ex+5, ey+5)
    else: m.box(ex-3, ey-3, ex+3, ey+3)
    if not m.whole(): raise Retry("legs")
    m.exit_niche((ex, ey), 11); sites = []; hall = V.open_set(m.g)
    for (x0, y0), (x1, y1) in zip(pts[1:], pts[2:]):
        hor = y0 == y1; a, b = sorted((x0, x1) if hor else (y0, y1))
        for sg in (-1, 1):
            t = a + r.randint(2, 4)
            while t < b - 4: sites.append((hor, x0, y0, t, sg)); t += r.randint(1, 3)
    r.shuffle(sites); n = 0; doors = [d for d in DOORS if ROSTER[m.name].get(d)]
    for hor, x0, y0, t, sg in sites:
        w, h = r.choice(((6, 5), (7, 5), (6, 6), (5, 5), (5, 4))); off = r.randint(1, w-3)
        u0, u1 = t - off, t - off + w - 1; v = (y0 if hor else x0) + sg*3; v0, v1 = sorted((v, v + sg*(h-1)))
        q = (u0, v0, u1, v1) if hor else (v0, u0, v1, u1)
        if q[0] < 2 or q[1] < 2 or q[2] > N-3 or q[3] > N-3 or n >= 14: continue
        if any((x, y) != (0, 0) and m.g[y][x] != "#" for x in range(q[0]-1, q[2]+2) for y in range(q[1]-1, q[3]+2)): continue
        op = [(t, v-sg), (t+1, v-sg)] if hor else [(v-sg, t), (v-sg, t+1)]
        if any((x+(0 if hor else -sg), y+(-sg if hor else 0)) not in hall or m.g[y][x] != "#" for x, y in op): continue
        m.box(*q); n += 1; m.zone("T", q[0]-1, q[1]-1, q[2]+1, q[3]+1); c = ((q[0]+q[2])//2, (q[1]+q[3])//2); ch = "."
        if doors: ch = doors.pop(); m.vaults.append([(x, y) for x in range(q[0], q[2]+1) for y in range(q[1], q[3]+1)])
        else: m.branch.append(c)
        for x, y in op: m.g[y][x] = ch
    if n < 10 or doors: raise Retry(f"{n} rooms")
    r.shuffle(m.branch); m.branch = m.branch[:7]

def tower(m):
    """Uraniborg: one spiral. Half ring outside, half ring in the middle, half ring inside, then the observatory
    (zone O, timber) with Tycho and the exit. Alcoves on the rings are the side rooms"""
    r = m.r; cx, cy = 32, 32; mir = r.choice((-1, 1)); turn = r.uniform(-.25, .25)
    def arc(rad, a0, a1, w):
        n = int(abs(a1-a0)*rad*2)
        for i in range(n+1): a = a0 + (a1-a0)*i/n; m.disc(cx + mir*math.cos(a)*rad, cy + math.sin(a)*rad, w)
    def ray(a, r0, r1, w):
        for i in range(41): t = r0 + (r1-r0)*i/40; m.disc(cx + mir*math.cos(a)*t, cy + math.sin(a)*t, w)
    pi = math.pi; a1, a2, a3 = 1.5*pi+turn, 2.5*pi+turn, 3.5*pi
    m.box(30, 56, 34, 61); arc(25, pi/2, a1, 1.6); ray(a1, 25, 16, 1.3); arc(16, a1, a2, 1.5); ray(a2, 16, 8.5, 1.3); arc(8.5, a2, a3-.6, 1.2)
    ray(a3-.6, 8.5, 0, 1.2); m.disc(cx, cy, 4.2)
    for rad, a in ((20.5, pi*.8), (20.5, pi*1.2), (20.5, pi*1.9), (20.5, pi*2.25)):
        rr = 25 if a < a1 else 16; a += r.uniform(-.1, .1); ray(a, rr, rr + (-4.6 if a < a1 else 4.6), .8); x, y = cx + mir*math.cos(a)*(rr + (-4 if a < a1 else 4)), cy + math.sin(a)*(rr + (-4 if a < a1 else 4))
        m.disc(x, y, 1.2); m.branch.append((round(x), round(y)))
    drop_islands(m); m.exit_niche((cx, cy), 6); m.zone("O", cx-7, cy-7, cx+7, cy+7); accents(m, "O", 6, 10)

TEMPLATE = {"FOREST": forest, "SEWERS": sewers, "LABYRINTH": labyrinth, "CITADEL": citadel, "HATTERY": hattery, "LABS": labs, "TOWER": tower}

def build(name, others):
    last = {}
    for seed in range(1500):
        m = Map(name, seed)
        try:
            TEMPLATE[m.act](m); m.g[SY][SX] = "S"
            if not m.whole(): raise Retry("not whole")
            if m.cabin: cabin_step(m)
            opn = V.open_set(m.g)
            if any(len(opn & o) / min(len(opn), len(o)) > OVERLAP_MAX - .01 for o in others): raise Retry("overlap")
            m.content(); bad, _ = V.check(name, m.g, DEFAULT_ZONE[m.act], m.zones, 0)
            if not bad: m.extras(DEFAULT_ZONE[m.act]); m.gate_pass(DEFAULT_ZONE[m.act]); m.carry_pass(DEFAULT_ZONE[m.act]); return m, seed
            why = bad[0]
        except Retry as e: why = str(e)
        why = "".join(c for c in why if not c.isdigit()); last[why] = last.get(why, 0) + 1
    raise SystemExit(f"{name}: no valid map: {sorted(last.items(), key=lambda t: -t[1])[:8]}")

def act_maps(job):
    """all maps of one act, in order (later maps must differ from earlier ones)"""
    out, names = job; done = []; log = []
    for name in names:
        m, seed = build(name, done); done.append(V.open_set(m.g)); open(os.path.join(out, name + ".map"), "w").write(m.text()); log.append(f"{name} seed {seed}")
    return log

def main():
    here = os.path.dirname(os.path.abspath(__file__)); out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "..", "maps")
    only = sys.argv[2:]; jobs = {}
    for name, _, act in LEVELS:
        if not only or name in only: jobs.setdefault(act, []).append(name)
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(max_workers=6) as ex:
        for f in [ex.submit(act_maps, (out, v)) for v in jobs.values()]:
            try: print("\n".join(f.result()), flush=True)
            except SystemExit as e: print("FAILED", e, flush=True)

if __name__ == "__main__": main()
