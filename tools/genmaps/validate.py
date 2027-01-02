#!/usr/bin/env python3
"""Validates all 27 campaign maps + levels.lst against spec.py (MAPS V2 rules).
Usage: validate.py [mapsdir] [name ...]   exit 0 = every rule holds.
       validate.py --table [mapsdir]      prints the MapTable lines for the selftest.
MAIN PATH = the shortest walk S -> X with the required gates open and every optional door shut (KEY-PROGRESSION-1:
spec.PROGRESSION; KEY-PROGRESSION-1-CORRECT-1: a vault door may share its char with a required gate - vaults are
then told apart by their cells, and "shut" means those cells blocked). Everything else is an optional side area."""
import sys, os
from collections import Counter, deque
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from spec import *

DIRS = ((1, 0), (-1, 0), (0, 1), (0, -1))
N = 64
SOLID = "#t"
LOCKS = "12345"
SHUT = LOCKS + "d"

def load(path):
    """-> (grid, default zone, [(zone, x0, y0, x1, y1)])"""
    rows = [r for r in open(path).read().split("\n") if r]; dz = None; zs = []
    for r in rows:
        if r.startswith("@default "): dz = r.split()[1]
        elif r.startswith("@zone "): t = r.split(); zs.append((t[1], *map(int, t[2:])))
    return [list(r) for r in rows if r[0] != "@"], dz, zs

def cells(g, chars):
    return [(x, y) for y in range(N) for x in range(N) if g[y][x] in chars]

def bfs(g, srcs, closed="", limit=None, block=()):
    """BFS over open cells; `closed` = door chars that block, `block` = single cells that block (vault doors,
    KEY-PROGRESSION-1-CORRECT-1: a vault door can share its char with a required gate, so cells, not chars,
    must be able to stay shut). Sources may be solid (torches)."""
    d = {s: 0 for s in srcs}; q = deque(srcs)
    while q:
        x, y = q.popleft(); v = d[(x, y)] + 1
        if limit is not None and v > limit: continue
        for dx, dy in DIRS:
            c = (x + dx, y + dy)
            if 0 <= c[0] < N and 0 <= c[1] < N and c not in d and c not in block and g[c[1]][c[0]] not in SOLID + closed:
                d[c] = v; q.append(c)
    return d

def main_path(g, gates=""):
    """cells from S to X, `gates` = the required doors, open; [] = the exit cannot be reached. Straight on where possible, like a player walks."""
    s = cells(g, "S")[0]; xs = cells(g, EXIT); d = bfs(g, xs, "".join(c for c in SHUT if c not in gates))
    if s not in d: return []
    out = [s]; last = (0, -1)
    while d[out[-1]]:
        x, y = out[-1]; opt = [k for k in DIRS if d.get((x+k[0], y+k[1]), 1e9) == d[(x, y)] - 1]
        last = last if last in opt else opt[0]; out.append((x+last[0], y+last[1]))
    return out

def los(g, a, b):
    """clear line between two cell centres (every touched cell open)"""
    n = 4 * max(abs(a[0]-b[0]), abs(a[1]-b[1]), 1)
    return all(g[int(a[1]+.5+(b[1]-a[1])*i/n)][int(a[0]+.5+(b[0]-a[0])*i/n)] not in SOLID + SHUT for i in range(n+1))

def packs(g, en):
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
                n = 0 if c in SOLID + SHUT else n + 1
                best = max(best, n)
    return best

def open_set(g):
    return {(x, y) for y in range(N) for x in range(N) if g[y][x] not in SOLID}

def along(path):
    """cell -> its position on the path (index of the nearest path cell)"""
    memo = {}
    def at(c):
        if c not in memo: memo[c] = min((abs(c[0]-x)+abs(c[1]-y), i) for i, (x, y) in enumerate(path))[1]
        return memo[c]
    return at

def side_areas(g, path):
    """components of the map outside a 2-cell band around the path -> [(size, first, last path index touched)]"""
    band = bfs(g, path, limit=2); at = along(path)
    left = open_set(g) - set(band); out = []
    while left:
        q = [left.pop()]; hit = []
        for x, y in q:
            for dx, dy in DIRS:
                c = (x+dx, y+dy)
                if c in left: left.discard(c); q.append(c)
                elif c in band: hit.append(at(c))
        out.append((len(q), min(hit, default=0), max(hit, default=0)))
    return out

def progression(g, want, held=""):
    """staged walk: from S with no keys but those of the doors in `held`; every reachable key of a door in `want` opens its doors, until nothing
    new opens -> [(door, steps from S to its key, steps from S to the door)] in pick-up order, final BFS"""
    got = []; S = cells(g, "S")
    while True:
        shut = "".join(c for c in LOCKS if c not in held and c not in [o[0] for o in got]); d = bfs(g, S, shut)
        new = [(min(d[k] for k in cells(g, DOORS[c]) if k in d), c) for c in want if c in shut and any(k in d for k in cells(g, DOORS[c]))]
        if not new: return got, d
        k, c = min(new); d2 = bfs(g, S, shut.replace(c, "")); got.append((c, k, min((d2[q] for q in cells(g, c) if q in d2), default=-1)))

def check_keys(name, g, path, req, info, stage=3):
    """KEY-PROGRESSION-1 + CORRECT-1: required gates are all necessary and solvable in order; optional vaults
    stay locked side rooms. Gate cells = the lock cells the main path crosses; vault cells = every other lock
    cell. A key type may serve both a gate and a vault on one map (captain's ruling, CORRECT-1): the doors are
    told apart by their CELLS, not by their char."""
    need = gates(name); opt = vaults(name, stage); S = cells(g, "S"); ex = cells(g, EXIT)[0]; at = along(path); dp = bfs(g, path)
    keys = PROGRESSION.get(name, {}).get("keys", "")
    req(keys == "".join(DOORS[c] for c in need), "PROGRESSION entry: keys and gates do not match")
    req({c for c in LOCKS if cells(g, c)} == set(need) | set(opt), "doors on the map are not those of PROGRESSION")
    onpath = [p for p in path if g[p[1]][p[0]] in LOCKS]
    req("".join(g[y][x] for x, y in onpath) == need, "main path does not cross each gate once, in order")
    gate = set(onpath)
    for p in onpath:                                   # the other half of a gate stands beside the crossed half
        for a, b in DIRS:
            q = (p[0]+a, p[1]+b)
            if q not in gate and g[q[1]][q[0]] == g[p[1]][p[0]]: gate.add(q)
    vault = [c for c in cells(g, LOCKS) if c not in gate]
    for c in set(need) | set(opt):
        if c in CARRIED: req(not cells(g, DOORS[c]), f"key {DOORS[c]} lies on the map of its own vault"); continue
        req(bool(cells(g, c)) == bool(cells(g, DOORS[c])), f"door {c} without key or key without door")
    for c in need:
        gc = [q for q in gate if g[q[1]][q[0]] == c]
        req(len(gc) == 2 and abs(gc[0][0]-gc[1][0]) + abs(gc[0][1]-gc[1][1]) == 1, f"gate {c} is not 2 adjacent cells")
    shut = bfs(g, S, LOCKS)
    req((ex in shut) == (not need), "exit open without the required keys" if need else "exit not reachable on a keyless map")
    order, d = progression(g, need); info["order"] = order
    req("".join(o[0] for o in order) == need, f"required keys are picked up in the order {[o[0] for o in order]}, gates stand in the order {need}")
    req(ex in d, "exit not reachable with all required keys")
    dv = bfs(g, S, "".join(c for c in LOCKS if c not in need), block=set(vault))   # CORRECT-1: required gates open, every vault door cell blocked
    req(ex in dv, "exit reachable only through an optional vault")
    info["leave"] = {}
    for c in need:                                       # leave one key out: all other required keys in hand, this one not
        r = bfs(g, S, c + "".join(ch for ch in LOCKS if ch not in set(need) | set(opt)))
        info["leave"][c] = len(r); req(ex not in r, f"gate {c} can be bypassed: exit reachable without key {DOORS[c]}")
        k = cells(g, DOORS[c])
        if len(k) != 1: req(False, f"{len(k)} keys for gate {c}"); continue
        later = need[need.index(c):]; req(k[0] in bfs(g, S, later + "".join(ch for ch in opt if ch not in need), block=set(vault)), f"key {DOORS[c]} lies behind its own or a later gate")
        gi = min(i for i, p in enumerate(path) if g[p[1]][p[0]] == c) if any(g[y][x] == c for x, y in path) else -1
        req(dp[k[0]] == KEY_BESIDE, f"key {DOORS[c]} is {dp[k[0]]} steps from the main path"); req(gi - at(k[0]) >= GATE_LEAD, f"key {DOORS[c]} only {gi - at(k[0])} steps before its gate")
        foes = [at(e) for e in cells(g, ENEMIES[PROFILE[name]])]; req(all(abs(f - gi) > GATE_PACK for f in foes), f"enemy at gate {c}")
        info.setdefault("gate", {})[c] = (gi, at(k[0]), k[0])
        for x, y in [q for q in gate if g[q[1]][q[0]] == c]: req(sum(g[y+b][x+a] not in SOLID + LOCKS for a, b in DIRS) == 2, f"gate {c}: a half of it leads nowhere")
    for k in carry(name) if stage > 2 else "":           # CORRECT-5: a carried key lies beside the path behind the last gate
        kc = cells(g, k); req(len(kc) == 1, f"{len(kc)} keys {k}")
        if len(kc) != 1: continue
        req(dp[kc[0]] == KEY_BESIDE, f"key {k} is {dp[kc[0]]} steps from the main path"); req(kc[0] in dv, f"key {k} lies behind a vault")
        req(all(kc[0] not in bfs(g, S, c) for c in need), f"key {k} can be taken before the last gate"); info.setdefault("carry", {})[k] = (kc[0], at(kc[0]))
    for c, loot in opt.items():                          # CORRECT-1: every optional vault, by its door cells
        vc = [q for q in vault if g[q[1]][q[0]] == c]
        req(len(vc) == 2 and abs(vc[0][0]-vc[1][0]) + abs(vc[0][1]-vc[1][1]) == 1, f"vault {c} door is not 2 adjacent cells")
        if len(vc) != 2: continue
        r = bfs(g, S, "", block=set(vc))                  # every other door open: only the area behind vc stays out
        room = [q for q in open_set(g) if q not in r and q not in set(vc)]
        req(bool(room), f"vault {c} has no room behind it")
        rs = set(room) | set(vc)
        req(all((x+a, y+b) in rs or g[y+b][x+a] in SOLID for x, y in room for a, b in DIRS), f"vault {c} has a second entrance")
        have = "".join(sorted(g[y][x] for x, y in room if g[y][x] in "AqBCDMoiuzv"))
        req(have == loot and len(loot) >= 2, f"vault {c} holds {have}, PROGRESSION says {loot}")
        if c not in need:                               # a vault-only key type must lie free on the map;
            req(all(k in shut for k in cells(g, DOORS[c])), f"vault key {DOORS[c]} is locked in")
        # a shared key type is a required key: the required-key checks above already prove it is collectable
        # before its own gate (leave-one-out + the later-gate check, with every vault cell blocked)
        req(not (set(room) & set(bfs(g, S, c))), f"vault {c} stands open without its key")   # char c shut, everything else open
        ro = bfs(g, S, "".join(ch for ch in LOCKS if ch not in set(need) | {c}))   # its own key + every required key in hand
        req(set(room) <= set(ro), f"vault {c} stays shut with its own key")
    req(open_set(g) == set(bfs(g, S)) and set(progression(g, need + "".join(c for c in opt if c not in CARRIED), CARRIED)[1]) == open_set(g), "an area stays closed for good")

def check(name, g, dz, zs, stage=3):
    """stage 0 / 1 / 2: the generator checks the carved layout (its locked side rooms, exit open) before the EXTRAS / before the
    gates / before the carried keys and their vaults; 3 = the finished map"""
    act = PROFILE[name]; bad = []; info = {}
    def req(ok, msg):
        if not ok: bad.append(msg)
    if len(g) != N or any(len(r) != N for r in g): return ["not 64x64"], info
    req(all(g[y][x] == "#" for y in range(N) for x in range(N) if x in (0, N-1) or y in (0, N-1)), "border not sealed")
    req(cells(g, "S") == [START], f"S at {cells(g, 'S')}")
    cnt = Counter(c for r in g for c in r)
    req(not set(cnt) - set(WHITELIST[act]), f"illegal chars {set(cnt) - set(WHITELIST[act])}")
    info["solid"] = sum(c in SOLID + SHUT for r in g for c in r); info["torch"] = cnt["t"]; info["fire"] = cnt["p"]
    want = wanted(name, stage); need = gates(name) if stage >= 2 else ""
    for c in set(cnt) | set(want):
        if c not in "#.StXp": req(cnt[c] == want.get(c, 0), f"roster {c}={cnt[c]} want {want.get(c, 0)}")
    req(cnt["A"] + cnt["q"] <= AMMO_CAP, "q+A over cap")
    enemies = cells(g, ENEMIES[act]); req(len(enemies) <= EN_MAX, "over EN_MAX")
    # exit and main path
    req(cnt[EXIT] == 1, f"{cnt[EXIT]} exits")
    if cnt[EXIT] != 1: return bad, info
    path = main_path(g, need); req(path, "exit not reachable" + (" with the gates open" if need else " with the doors shut"))
    if not path: return bad, info
    ex = path[-1]; req(sum(g[ex[1]+b][ex[0]+a] in SOLID for a, b in DIRS) == 3, "exit is not a doorway niche")
    info["path"] = len(path) - 1; req(len(path) > ROUTE_MIN, f"main path {len(path)-1}")
    dp = bfs(g, path); at = along(path)
    opens = open_set(g); req(opens <= set(dp), f"{len(opens - set(dp))} unreachable cells")
    info["deep"] = max(dp.values()); req(info["deep"] <= BRANCH_MAX, f"side branch {info['deep']} deep")
    sides = side_areas(g, path); info["sides"] = sum(n >= 6 for n, _, _ in sides)
    req(all(b - a <= LOOP_MAX for _, a, b in sides), f"second route: side area joins the path at {max(((b-a, a, b) for _, a, b in sides))}")
    req(info["sides"] >= 2, "fewer than two side branches")
    info["run"] = longest_run(g); req(info["run"] <= RUN_MAX[act], f"open run {info['run']}")
    # enemies on the path
    ds = bfs(g, [START]); info["enemy_s"] = min((ds.get(e, 999) for e in enemies), default=999)
    req(info["enemy_s"] > SAFE_BFS, f"enemy at BFS {info['enemy_s']} from S")
    far = max(dp.get(e, 999) for e in enemies); req(far <= PATH_ENEMY, f"enemy {far} from the main path")
    pk = packs(g, enemies); info["packs"] = [len(p) for p in sorted(pk, key=lambda p: min(map(at, p)))]
    req(max(info["packs"]) <= CLUSTER_MAX, f"pack sizes {info['packs']}")
    req(all(any(dp[e] <= 1 for e in p) for p in pk), "a pack does not stand on the path")
    for b in cells(g, BOSS.get(act, "")): req(at(b) > len(path) * 0.75, "boss not in front of the exit")
    # items
    req(min((ds.get(a, 999) for a in cells(g, "Aq")), default=999) <= AMMO_NEAR_S, "no ammo near S")
    for c in cells(g, "xmfkcnebsgja"): req(dp[c] <= PATH_ITEM, f"{g[c[1]][c[0]]} is {dp[c]} from the main path")
    for w, foes in WEAPON_BEFORE.items():
        for c in cells(g, w):
            first = min((at(e) for e in enemies if g[e[1]][e[0]] in foes), default=999)
            info[w] = (c, at(c), first); req(at(c) < first - 4, f"{w} at path step {at(c)}, first of {foes} at {first}")
    # keys, gates, vaults
    if stage >= 2: check_keys(name, g, path, req, info, stage)
    shut = bfs(g, [START], "".join(c for c in LOCKS if c not in need))
    for door, key in DOORS.items() if stage < 2 else ():
        dc = cells(g, door); req(bool(dc) == bool(cells(g, key)), f"door {door} without key or key without door")
        if dc:
            req(len(dc) == 2 and abs(dc[0][0]-dc[1][0]) + abs(dc[0][1]-dc[1][1]) == 1, f"door {door} is not 2 adjacent cells")
            req(all(c in shut for c in cells(g, key)), f"key {key} is locked in")
    vault = [c for c in opens if c not in shut and g[c[1]][c[0]] not in LOCKS]; info["vault"] = len(vault)
    if any(cells(g, k) for k in LOCKS if k not in need): req(sum(g[y][x] in "AqBCDMoiuzv" for x, y in vault) >= 2, "locked room holds no reward")
    # light
    if act == "FOREST":
        cab = [z for z in zs if z[0] == "H"]
        inside = lambda c: any(z[1] <= c[0] <= z[3] and z[2] <= c[1] <= z[4] for z in cab)
        fires = sorted((c for c in cells(g, "p") if not inside(c)), key=at); fi = [at(c) for c in fires]; info["fires_at"] = fi
        req(all(dp[c] <= FIRE_ROUTE for c in fires), "campfire off the main path")
        req(fires and fi[0] >= 5 and any(los(g, c, fires[0]) for c in path[:3]), "first campfire not visible from the start")
        for a, b, i, j in zip(fires, fires[1:], fi, fi[1:]):
            req(8 <= j - i <= FIRE_GAP, f"campfires {j-i} steps apart")
            req(any(los(g, c, b) for c in path[max(0, i-3):i+4]), f"no line of sight from campfire {i} to the next one {j}")
        req(len(path) - 1 - fi[-1] <= 14 and any(los(g, c, ex) for c in path[max(0, fi[-1]-3):fi[-1]+4]), "exit not visible from the last campfire")
        for p in pk: req(any(0 < f - max(map(at, p)) <= FIRE_AFTER_PACK for f in fi), f"no campfire after the pack at {min(map(at, p))}")
        if name == CABIN_MAP:
            req(len(cab) == 1, "no hunting cabin")
            if len(cab) == 1:
                _, x0, y0, x1, y1 = cab[0]; wall = [(x, y) for x in range(x0, x1+1) for y in range(y0, y1+1) if x in (x0, x1) or y in (y0, y1)]
                req(sum(g[y][x] == "d" for x, y in wall) == 1 and sum(g[y][x] == "#" for x, y in wall) == len(wall) - 1, "cabin walls")
                win = [z for z in zs if z[0] == "V"]; req(len(win) >= 3 and all((z[1], z[2]) in wall for z in win), "cabin windows")
                req(sum(inside(c) for c in cells(g, "p")) == 1, "no fire inside the cabin")
                dr = next(c for c in wall if g[c[1]][c[0]] == "d"); info["cabin"] = (cab[0][1:], "door", dr, "path distance", dp[dr], "step", at(dr))
                req(dp[dr] <= 5, "cabin not beside the main path")
    else:
        tor = cells(g, "t"); req(len(tor) <= TORCH_MAX, f"{len(tor)} torches")
        cheb = min((max(abs(a[0]-b[0]), abs(a[1]-b[1])) for i, a in enumerate(tor) for b in tor[:i]), default=99)
        req(cheb >= TORCH_MIN_CHEB, f"torches {cheb} apart")
        lit = bfs(g, tor, limit=TORCH_BFS); dark = [c for c in opens if c not in lit]
        req(not dark, f"{len(dark)} cells beyond torch BFS {TORCH_BFS}, e.g. {dark[:4]}")
    # materials
    req(dz == DEFAULT_ZONE[act], f"default material zone {dz}")
    for z in zs: req(len(z) == 5 and ZONES.get(z[0]) == act and 0 <= z[1] <= z[3] < N and 0 <= z[2] <= z[4] < N, f"material zone {z}")
    return bad, info

def table(d):
    """the locked map table of the selftest (MapTable in Schleswig.bas), one DATA line per map"""
    for n, name, act in LEVELS:
        g, dz, zs = load(os.path.join(d, n + ".map")); c = Counter(ch for r in g for ch in r)
        ros = "".join(f"{k}{c[k]:02d}" for k in sorted(c) if k not in "#.St")
        print(f"DATA {n},{name},{act},{ros},{len(main_path(g, gates(n)))-1},{c['A']+c['q']},{sum(c[k] for k in '#t12345d')},{c['t']},{gates(n) or '-'}")

def check_carried(maps):
    """KEY-PROGRESSION-1-CORRECT-5, over the whole campaign: every CARRIED key has one pickup and opens exactly two
    vaults, both on later maps. check_keys has already proven on each map that the pickup is obtainable with the
    map's own keys, and that exit and required keys are reachable with every vault door blocked."""
    order = [n for n, _, _ in LEVELS]; bad = []
    for d in CARRIED:
        k = DOORS[d]; src = [n for n in order for _ in cells(maps[n], k)]; dst = [n for n in order for _ in range(len(cells(maps[n], d)) // 2)]
        if src != [n for n in order if k in carry(n)] or len(src) != 1: bad.append(f"key {k} lies on {src}"); continue
        if len(dst) != 2 or len(set(dst)) != 2 or any(d not in vaults(n) for n in dst): bad.append(f"door {d}: vaults on {dst}, two wanted")
        if any(order.index(n) <= order.index(src[0]) for n in dst): bad.append(f"key {k} on {src[0]} comes after one of its vaults on {dst}")
        print(f"carried key {k}: {src[0]} (level {order.index(src[0])+1}) -> optional vaults {d} on " + " and ".join(f"{n} (level {order.index(n)+1})" for n in dst))
    for b in bad: print("FAIL", b)
    return len(bad)

def main():
    if "--table" in sys.argv:
        sys.argv.remove("--table"); table(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "maps")); return
    here = os.path.dirname(os.path.abspath(__file__))
    d = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "..", "maps")
    only = sys.argv[2:]; fails = 0; opn = {}; maps = {}
    for name, _, act in LEVELS:
        if only and name not in only: continue
        p = os.path.join(d, name + ".map")
        if not os.path.exists(p): print(f"FAIL {name}: missing"); fails += 1; continue
        g, dz, zs = load(p); bad, i = check(name, g, dz, zs); opn[name] = open_set(g); maps[name] = g
        print(f"{'FAIL' if bad else 'ok  '} {name:12s} solid={i.get('solid')} path={i.get('path')} sides={i.get('sides')} deep={i.get('deep')} run={i.get('run')} "
              f"t={i.get('torch')} p={i.get('fire')} packs={i.get('packs')} S-dist={i.get('enemy_s')} vault={i.get('vault')} zones={len(zs)}")
        for w in "xmfkcne":
            if w in i: print(f"       weapon {w} at {i[w][0]}: path step {i[w][1]}, first enemy that needs it at step {i[w][2]}")
        if gates(name) and "gate" in i:
            print("       required: " + " -> ".join(f"key {DOORS[c]} at {i['gate'][c][2]} step {i['gate'][c][1]} -> gate {c} step {i['gate'][c][0]}" for c in i["gate"]) + f" -> exit step {i['path']}")
            print("       leave one out: " + ", ".join(f"without {DOORS[c]}: {n} cells reachable, exit NOT" for c, n in i["leave"].items()) if not bad else "       leave one out: see the failures")
        for c, loot in vaults(name).items(): print(f"       optional vault {c} (key {DOORS[c]}): {loot}")
        for k, (c, st) in i.get("carry", {}).items(): print(f"       carried key {k} at {c} step {st}, behind every gate of the map")
        if not PROGRESSION.get(name): print("       keyless, exit open")
        if "fires_at" in i: print("       campfires at path steps", i["fires_at"])
        if "cabin" in i: print("       hunting cabin", *i["cabin"])
        for b in bad: print("       -", b)
        fails += bool(bad)
    names = list(opn)
    for k, a in enumerate(names):
        for b in names[:k]:
            if PROFILE[a] == PROFILE[b]:
                o = len(opn[a] & opn[b]) / min(len(opn[a]), len(opn[b]))
                if o > OVERLAP_MAX: print(f"FAIL {a}/{b}: share {o:.0%} of open cells"); fails += 1
    if not only:
        if len(maps) == len(LEVELS): fails += check_carried(maps)
        want = "".join(f"{n}.map|{t}|{p}\n" for n, t, p in LEVELS)
        if open(os.path.join(d, "levels.lst")).read() != want: print("FAIL levels.lst"); fails += 1
    print("VALIDATOR " + ("OK" if not fails else f"FAIL ({fails})")); return 1 if fails else 0

if __name__ == "__main__": sys.exit(main())
