#!/usr/bin/env python3
"""6G/6L/6L-B ammo real-flow proof: runs the NORMAL binary (arg "replay <fixture-map>")
headless (SDL dummy drivers) through the REAL app flow menu -> StartRun ->
fade -> playing, walks the player over ammo pickups and asserts from the game's
own telemetry log (/tmp/schleswig_replay.log, "ammo=n1,n2,n3,n4 ... msg=<hpMsg$>"
per frame) that every pool behaves exactly per spec when the player passes over
the pickup cell.

ARSENAL-9-1-R2: the bag has NO cap. Every pickup gives its full amount, however
much is carried already; no "FULL" message exists any more. From the fresh-run
pools 15/0/0/0/0/0/0 (StartRun: ammoN(1)=startAmmo=15) the EXACT event sequence
is asserted per pickup: "+10 MUSKET AMMO", "+20 FIRE SIPHON AMMO",
"+12 MACHINE MUSKET AMMO", "+2 HAND CANNON AMMO", "+6 HUNTING CROSSBOW AMMO",
"+4 STORM GLOBE AMMO", "+2 KRUTAL AMMO". The old caps 40/16/48/12/20 are all
crossed on the way.

  main      A B C D, then A up to 55 (old cap 40) and B up to 80 (old cap 16)
  pastcapBC B x5 -> 100, C x5 -> 60 (old cap 48)
  pastcapD  D x7 -> 14 (old cap 12)
  newtypes  q x4 -> 24 (old cap 20), z x3 -> 12, v x3 -> 6

Fixture maps are generated in /tmp (the real maps/*.map are NOT touched).
Layout per fixture: 32x32, S=(2,2), one melee F=(29,29) far away (never detects),
pickups in COLUMN 2 starting at row 3; the 0.2.0-b start-facing rule (S row < 32
-> angle=+pi/2 = south) makes holding W walk straight down the column over all of them.

Every scenario runs TWICE (deterministic) — both runs must be green.

Usage: python3 tools/ammo_replay_test.py [path-to-schleswig-binary]
Exit 0 = all ammo pickup behaviour proven in real flow.
"""
import os, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
BIN = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "schleswig")
SCR = "/tmp/schleswig_replay.scr"
LOG = "/tmp/schleswig_replay.log"

OLDCAP = {1: 40, 2: 16, 3: 48, 4: 12, 5: 20}   # the caps before ARSENAL-9-1-R2; every one must be passable
PICKUP = {1: 10, 2: 20, 3: 12, 4: 2, 5: 6, 6: 4, 7: 2}   # amPickup per ammo type
CHARS = {1: "A", 2: "B", 3: "C", 4: "D", 5: "q", 6: "z", 7: "v"}   # map char per ammo type
WPNAME = {1: "MUSKET", 2: "FIRE SIPHON", 3: "MACHINE MUSKET", 4: "HAND CANNON",
          5: "HUNTING CROSSBOW", 6: "STORM GLOBE", 7: "KRUTAL"}
START = {1: 15}                                 # pools at StartRun, the rest 0
NAME2T = {v: k for k, v in WPNAME.items()}


def expect(pickups):
    """(type, before, after, expected hpMsg$) per pickup, in walk order (row 3,4,5,...)"""
    pool, out = dict(START), []
    for c in pickups:
        t = [k for k, v in CHARS.items() if v == c][0]
        b = pool.get(t, 0)
        pool[t] = b + PICKUP[t]
        out.append((t, b, pool[t], "+%d %s AMMO" % (PICKUP[t], WPNAME[t])))
    return out


SCENARIOS = {n: {"pickups": list(p), "expected": expect(p)} for n, p in (
    ("main", "ABCDAAABBB"), ("pastcapBC", "BBBBBCCCCC"), ("pastcapD", "DDDDDDD"), ("newtypes", "qqqqzzzvvv"))}

HOLD_FRAMES = 2600   # W held this many frames after playing starts (headless ~130fps -> 10 cells needs ~1500 frames)
RUNS = 2


def write_fixture(pickups):
    map_path = "/tmp/schleswig_ammo_map.map"
    rows = ["#" * 32]
    for y in range(1, 31):
        row = ["#"] + ["."] * 30 + ["#"]
        if y == 2:
            row[2] = "S"      # S row 2 < 32 -> 0.2.0-b rule faces SOUTH
        if y == 29:
            row[29] = "F"     # far away, stays PATROLL (undetected never fires)
        rows.append("".join(row))
    for i, c in enumerate(pickups):
        rows[3 + i] = rows[3 + i][:2] + c + rows[3 + i][3:]   # column 2, rows 3..
    rows.append("#" * 32)
    with open(map_path, "w") as f:
        f.write("\n".join(rows) + "\n")
    return map_path


def write_script():
    with open(SCR, "w") as f:
        f.write("5 e\n")                       # tap "e" = START GAME in the real menu
        f.write("p40 W+\n")                    # after playing starts: hold W
        f.write("p%d W-\n" % HOLD_FRAMES)


def run_once(map_path):
    write_script()
    if os.path.exists(LOG):
        os.remove(LOG)
    env = dict(os.environ)
    env["SDL_VIDEODRIVER"] = "dummy"
    env["SDL_AUDIODRIVER"] = "dummy"
    proc = subprocess.Popen([BIN, "replay", map_path], cwd=os.path.dirname(os.path.abspath(BIN)) or ".",
                            env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    deadline = time.time() + 120
    lines = []
    first_playing = None
    while time.time() < deadline:
        if os.path.exists(LOG):
            with open(LOG) as f:
                lines = f.read().splitlines()
            if first_playing is None:
                for l in lines:
                    if "st=playing" in l:
                        first_playing = int(l.split()[0][3:])
                        break
            if first_playing is not None and lines:
                try:
                    if int(lines[-1].split()[0][3:]) >= first_playing + HOLD_FRAMES + 20:
                        break
                except Exception:
                    pass
        if proc.poll() is not None:
            break
        time.sleep(0.3)
    proc.terminate()
    try:
        proc.wait(timeout=5)
    except Exception:
        proc.kill()
    return lines, first_playing


def parse(l):
    d = {}
    for part in l.split():
        if "=" in part:
            k, v = part.split("=", 1)
            d[k] = v
    return d


fails = []
def check(name, cond, detail=""):
    print(("PASS " if cond else "FAIL ") + name + ("  " + detail if detail else ""))
    if not cond:
        fails.append(name)


for run_no in range(1, RUNS + 1):
    for sc_name, sc in SCENARIOS.items():
        tag = "run%d/%s" % (run_no, sc_name)
        print("=== %s ===" % tag)
        map_path = write_fixture(sc["pickups"])
        lines, first_playing = run_once(map_path)
        check("%s: menu->playing reached" % tag, first_playing is not None)

        # collect events: a pickup event = any pool changed OR hpMsg$ changed to a
        # new "... AMMO..." message
        events = []
        prev_pools = None
        prev_msg = ""
        P = first_playing if first_playing is not None else 0
        for l in lines:
            d = parse(l)
            if "fr" not in d or "ammo" not in d:
                continue
            fr = int(d["fr"])
            if fr < P or d.get("st") != "playing":
                continue
            pools = [int(x) for x in (d["ammo"] + "," + d["am57"]).split(",")]
            msg = l.split(" msg=", 1)[1].strip() if " msg=" in l else ""
            if prev_pools is not None:
                changed = [t + 1 for t in range(7) if pools[t] != prev_pools[t]]
                msg_new_ammo = (msg != prev_msg) and ("AMMO" in msg)
                if changed or msg_new_ammo:
                    if changed:
                        t = changed[0]
                    else:
                        t = 0
                        for w in sorted(WPNAME.values(), key=len, reverse=True):  # longest first: MACHINE MUSKET before MUSKET
                            if msg.startswith(w + " "):
                                t = NAME2T[w]
                                break
                    events.append({"fr": fr, "pools_before": prev_pools, "pools_after": pools,
                                   "msg": msg, "px": float(d["px"]), "py": float(d["py"]), "type": t})
            prev_pools = pools
            prev_msg = msg

        exp = sc["expected"]
        check("%s: %d pickup events seen (expected %d)" % (tag, len(events), len(exp)),
              len(events) == len(exp), "got %d" % len(events))

        n_ok = 0
        for i, ev in enumerate(events):
            if i >= len(exp):
                break
            et, eb, ea, emsg = exp[i]
            ok = (ev["type"] == et and ev["pools_before"][et - 1] == eb
                  and ev["pools_after"][et - 1] == ea and ev["msg"] == emsg)
            n_ok += 1 if ok else 0
            print("  %-3d %-2s %2d->%-2d @x=%-5s %-38s %s" % (
                i + 1, CHARS[et], ev["pools_before"][et - 1], ev["pools_after"][et - 1],
                "%.1f" % ev["px"], "%s | got '%s'" % (emsg, ev["msg"]),
                "PASS" if ok else "FAIL"))
        check("%s: exact event sequence (%d events, full amounts, no cap)" % (tag, len(exp)),
              n_ok == len(exp), "%d/%d match" % (n_ok, len(exp)))

        check("%s: no FULL message anywhere" % tag, not any("FULL" in ev["msg"] for ev in events))
        last = events[-1]["pools_after"] if events else [0] * 7
        for c in sorted(set(sc["pickups"])):
            t = [k for k, v in CHARS.items() if v == c][0]
            if t in OLDCAP and sc["pickups"].count(c) >= 4:
                check("%s: %s pool %d is past the old cap %d" % (tag, WPNAME[t], last[t - 1], OLDCAP[t]), last[t - 1] > OLDCAP[t])
        print()

if fails:
    print("AMMO REPLAY TEST FAIL:", fails)
    sys.exit(1)
print("AMMO REPLAY TEST OK x%d — ammo pickups PROVEN in real flow (menu->playing, walked over):" % RUNS)
print("  all seven ammo types give their full amount, past every old cap, without a FULL message.")
