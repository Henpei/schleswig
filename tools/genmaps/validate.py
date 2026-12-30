#!/usr/bin/env python3
"""Validates all 27 campaign maps + levels.lst against spec.py (card Tables B/E/F/J/K).
Usage: validate.py [mapsdir] [name ...]   exit 0 = every rule holds."""
import sys, os
from collections import Counter, deque
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from spec import *

DIRS = ((1, 0), (-1, 0), (0, 1), (0, -1))
N = 64
SOLID = "#t"

def load(path):
    return [list(r) for r in open(path).read().split("\n") if r]

def cells(g, chars):
    return [(x, y) for y in range(N) for x in range(N) if g[y][x] in chars]

def bfs(g, srcs, closed="", limit=None):
    """BFS over open cells; `closed` = door chars that block. Sources may be solid (torches)."""
    d = {s: 0 for s in srcs}; q = deque(srcs)
    while q:
        x, y = q.popleft(); v = d[(x, y)] + 1
        if limit is not None and v > limit: continue
        for dx, dy in DIRS:
            c = (x + dx, y + dy)
            if 0 <= c[0] < N and 0 <= c[1] < N and c not in d and g[c[1]][c[0]] not in SOLID + closed:
                d[c] = v; q.append(c)
    return d

def path(d, dst):
    """shortest path back from dst to the BFS source"""
    out = [dst]; c = dst
    while d[c]:
        c = next(n for n in ((c[0]+a, c[1]+b) for a, b in DIRS) if d.get(n, -1) == d[c] - 1)
        out.append(c)
    return out

def walk_line(g, act):
    """The route a player walks: from S, always to the nearest remaining pickup/key/weapon, ending
    at the boss when the act has one. Doors open. Enemies do NOT shape the line (boss excepted)."""
    todo = set(cells(g, "MAqBCDbsgxmyfkc" if act != "LABYRINTH" else "MAqb"))
    cur = cells(g, "S")[0]; line = {cur}
    while todo:
        d = bfs(g, [cur])
        near = [c for c in todo if c in d]
        if not near: break
        nxt = min(near, key=lambda c: (d[c], c)); line.update(path(d, nxt)); cur = nxt; todo.discard(nxt)
    for b in cells(g, BOSS.get(act, "")):
        d = bfs(g, [cur])
        if b in d: line.update(path(d, b))
    return line

def clusters(g, en):
    left = set(en); out = []
    while left:
        q = [left.pop()]; comp = list(q)
        while q:
            d = bfs(g, [q.pop()], limit=CLUSTER_LINK)
            near = [e for e in left if e in d]
            left.difference_update(near); q += near; comp += near
        out.append(comp)
    return out

def longest_run(g):
    best = 0
    for lines in (g, list(zip(*g))):
        for ln in lines:
            n = 0
            for c in ln:
                n = 0 if c in "#td123" else n + 1
                best = max(best, n)
    return best

def solid_set(g):
    return {(x, y) for y in range(N) for x in range(N) if g[y][x] in "#td123"}

def key_progress(g):
    """cells reachable while picking up keys as they become reachable; returns (reach, doors never opened)"""
    pair = {"1": "b", "2": "s", "3": "g"}; have = set(); s = cells(g, "S")[0]
    while True:
        shut = "".join(d for d in pair if pair[d] not in have)
        r = bfs(g, [s], shut)
        new = {g[y][x] for x, y in r if g[y][x] in "bsg"} - have
        if not new: return r, [d for d in shut if cells(g, d)]
        have |= new

def check(name, g):
    act = PROFILE[name]; bad = []; info = {}; cit = act == "CITADEL"
    def req(ok, msg):
        if not ok: bad.append(msg)
    if len(g) != N or any(len(r) != N for r in g): return ["not 64x64"], info
    req(all(g[y][x] == "#" for y in range(N) for x in range(N) if x in (0, N-1) or y in (0, N-1)), "border not sealed")
    req(cells(g, "S") == [START], f"S at {cells(g, 'S')}")
    cnt = Counter(c for r in g for c in r)
    req(not set(cnt) - set(WHITELIST[act]), f"illegal chars {set(cnt) - set(WHITELIST[act])}")
    info["solid"] = len(solid_set(g)); info["torch"] = cnt["t"]
    # roster
    if cit:
        en = CITADEL_ENEMIES[name]
        for c in ENEMIES[act]: req(cnt[c] == en.get(c, 0), f"roster {c}={cnt[c]} want {en.get(c, 0)}")
        req(cnt["A"] + cnt["q"] == CITADEL_AMMO[name], f"ammo A+q={cnt['A'] + cnt['q']} want {CITADEL_AMMO[name]}")
    else:
        for c in set(cnt) | set(ROSTER[name]):
            if c not in "#.St": req(cnt[c] == ROSTER[name].get(c, 0), f"roster {c}={cnt[c]} want {ROSTER[name].get(c, 0)}")
        if name not in KEYCHAIN: req(not any(cnt[c] for c in "bsgd123"), "keyless map has key/door chars")
    req(cnt["A"] + cnt["q"] <= AMMO_CAP, "q+A over cap")
    enemies = cells(g, ENEMIES[act]); req(len(enemies) <= EN_MAX, "over EN_MAX")
    s = START; dopen = bfs(g, [s])
    opens = [(x, y) for y in range(N) for x in range(N) if g[y][x] not in SOLID]
    req(len([c for c in opens if c in dopen]) == len(opens), f"{len(opens) - len([c for c in opens if c in dopen])} unreachable cells (doors open)")
    info["run"] = longest_run(g)
    if not cit: req(info["run"] <= RUN_MAX, f"open run {info['run']}")
    dens = info["solid"] / (N * N); info["dens"] = dens
    if DENSITY[act]: req(DENSITY[act][0] <= dens <= DENSITY[act][1], f"density {dens:.3f}")
    # encounter rule
    ds = min((dopen.get(e, 999) for e in enemies), default=999); info["enemy_s"] = ds
    req(ds > SAFE_BFS, f"enemy at BFS {ds} from S")
    line = bfs(g, list(walk_line(g, act))); far = max((line.get(e, 999) for e in enemies), default=0)
    info["enemy_line"] = far; req(far <= ENC_BFS, f"enemy {far} from walk line")
    cl = sorted(len(c) for c in clusters(g, enemies)); info["clusters"] = cl
    req(all(CLUSTER_MIN <= n <= CLUSTER_MAX for n in cl), f"cluster sizes {cl}")
    req(min((dopen.get(a, 999) for a in cells(g, "Aq")), default=999) <= AMMO_NEAR_S, "no ammo near S")
    # keys and doors
    reach, stuck = key_progress(g)
    req(not stuck, f"softlock: doors {stuck}"); req(len(reach) == len(dopen), "key order leaves cells unreachable")
    if name in KEYCHAIN:
        dc = bfs(g, [s], "1"); doors = cells(g, "1"); zone = [c for c in opens if c not in dc and g[c[1]][c[0]] != "1"]
        info["zone"] = len(zone); inz = Counter(g[y][x] for x, y in zone)
        req(len(doors) == 2 and abs(doors[0][0]-doors[1][0]) + abs(doors[0][1]-doors[1][1]) == 1, "door is not 2 adjacent cells")
        req(all(c in dc for c in cells(g, "b")), "key not reachable with the door closed")
        req(zone, "door locks nothing")
        if name == "forest05":
            req(all((g[33][x] == "1") == (x in (31, 32)) and g[33][x] in "#1" for x in range(N)), "gate row y=33")
            req(all(y < 33 for _, y in zone) and not any(y < 33 for _, y in dc), "locked zone is not the north half")
            req(g[14][31] == "w" and g[11][31] == "m" and g[10][29] == "A" and g[10][33] == "A", "cabin contents")
            req(all(g[y][x] == "#" for y in range(8, 15) for x in range(27, 36) if (x in (27, 35) or y in (8, 14)) and (x, y) != (31, 14)), "cabin walls")
            req(cells(g, "b")[0][1] > 33, "key not south"); req(inz["R"] == 2, "bears not in the zone")
        else:
            req(inz[BOSS[act]] == 1, "boss not behind the door")
            req(inz["A"] + inz["q"] >= 2, "best ammo not behind the door")
    # torches
    if act != "FOREST":
        tor = cells(g, "t"); req(len(tor) <= TORCH_MAX, f"{len(tor)} torches")
        cheb = min((max(abs(a[0]-b[0]), abs(a[1]-b[1])) for i, a in enumerate(tor) for b in tor[:i]), default=99)
        req(cheb >= TORCH_MIN_CHEB, f"torches {cheb} apart")
        lit = bfs(g, tor, limit=TORCH_BFS); dark = [c for c in opens if c not in lit]
        info["dark"] = len(dark); req(not dark, f"{len(dark)} cells beyond torch BFS {TORCH_BFS}, e.g. {dark[:4]}")
    return bad, info

def main():
    here = os.path.dirname(os.path.abspath(__file__))
    d = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "..", "maps")
    only = sys.argv[2:]; fails = 0; sol = {}
    for name, _, act in LEVELS:
        if only and name not in only: continue
        p = os.path.join(d, name + ".map")
        if not os.path.exists(p): print(f"FAIL {name}: missing"); fails += 1; continue
        g = load(p); bad, i = check(name, g); sol[name] = solid_set(g)
        print(f"{'FAIL' if bad else 'ok  '} {name:12s} solid={i.get('solid')} ({i.get('dens', 0):.1%}) run={i.get('run')} t={i.get('torch')} "
              f"clusters={i.get('clusters')} S-dist={i.get('enemy_s')} line={i.get('enemy_line')} zone={i.get('zone', '-')}")
        for b in bad: print("       -", b)
        fails += bool(bad)
    names = list(sol)
    for k, a in enumerate(names):
        for b in names[:k]:
            if PROFILE[a] == PROFILE[b] and PROFILE[a] != "CITADEL":
                o = len(sol[a] & sol[b]) / min(len(sol[a]), len(sol[b]))
                if o > OVERLAP_MAX: print(f"FAIL {a}/{b}: share {o:.0%} of solid cells"); fails += 1
    if not only:
        want = "".join(f"{n}.map|{t}|{p}\n" for n, t, p in LEVELS)
        if open(os.path.join(d, "levels.lst")).read() != want: print("FAIL levels.lst"); fails += 1
    print("VALIDATOR " + ("OK" if not fails else f"FAIL ({fails})")); return 1 if fails else 0

if __name__ == "__main__": sys.exit(main())
