# TEST-ISOLATION-1-CORRECT-1 — static safety audit and targeted corrections

Corrective audit of the TEST-ISOLATION-1 isolation work (commit 1a5d7d8).
Parent: 1a5d7d8564f364bf67cf4c2dfa55330e22d76825 on main. Static audit came
before every build and graphical probe. No full selftest, replay suites, EXIT
tests, 8g or 15e@97 were run. Schleswig.bas was NOT modified, so strBuild$
remains "a1012b4" (decision reported below) and no build was needed; the
existing binary (MD5 dad4fa8af8681c23e69c559bb07cb9b3, built from the committed
source content) was used for the targeted probes.

STEP 0 state (verified): branch main; HEAD 1a5d7d8564f364bf67cf4c2dfa55330e22d76825;
git status --short = only the four expected untracked files (docs/cards/AMMO-FULLBC-1.md,
end, fel.png, schleswig.sav); git diff --stat empty. schleswig.sav MD5 before:
6c650d6c72e30894007c4942b2c85d9b (/tmp/correct1-sav-md5-before.txt).

## Target A — evidence matrix for the original probes A–F

Legend: VERIFIED = file/line/log reference exists; VERIFIED-RECORDED = result
recorded in the committed card/report but the raw log was not preserved;
UNVERIFIED = missing evidence. Exact previous commands that were not saved to a
file are marked "command not recorded (in a file)".

| Probe | Item | Status | Evidence |
|---|---|---|---|
| A | workdir inside repo refused (rc=2) | VERIFIED-RECORDED | card "Probe evidence" A1; exact command not recorded (in a file); preflight refusals print to stdout only, no log file written by design |
| A | workdir with schleswig.sav refused (rc=2) | VERIFIED-RECORDED | card A2; setup artifact still exists: /tmp/testiso/A2/schleswig.sav; command not recorded (in a file) |
| A | `--display 0` (captain display) refused | VERIFIED | /tmp/testiso/A3/isolation-run.log lines pid=436029: ISO-PREFLIGHT then ISO-REFUSE "refusing captain display :0" with NO ISO-START — refused pre-launch, no real display contacted (see Target B) |
| A | occupied display :99 refused | VERIFIED | /tmp/testiso/A3/isolation-run.log pid=436030 "display :99 socket already exists" |
| A | missing Xvfb tool refused | VERIFIED | /tmp/testiso/A3/isolation-run.log pid=436031 "Xvfb not found" |
| A | dead compositor (/bin/false) refused rc=3 + cleanup | VERIFIED | /tmp/testiso/A6/isolation-run.log, A6b, A6c (re-run after cleanup fix); no /tmp/schleswig-iso-* dirs remain (re-verified this pass) |
| B | negative in-game: missing identity refused with guard marker, no window | VERIFIED-RECORDED | card "Probe evidence" B1–B4; raw /tmp/schleswig_isolation.log was overwritten by later runs (current content holds only gate-F OK markers) — markers not preserved in a file; commands not recorded (in a file). Re-proven fresh this pass (Probe 3 below) |
| C | positive private x11 + wayland, guard OK, phase 33 scripted input PASS | VERIFIED (runner logs) / VERIFIED-RECORDED (selftest log) | /tmp/testiso/C1/isolation-run.log (ISO-VERIFY/ISO-MARKER/ISO-RUN/ISO-EXIT for both backends); phase-33 PASS raw selftest log overwritten by later runs — recorded in card/report. Re-proven fresh on X11 this pass (Probe 4) |
| C | game window present on private display only | VERIFIED-RECORDED | XQueryTree output "win ... name=Schleswig v0.2.0-beta - FPS:63" on private :100 recorded in pass transcript/report; command not recorded (in a file) |
| D | input-leak: 240-warp storm, 1116 frames zero influence | VERIFIED-RECORDED | analysis recorded in committed card + report; raw /tmp/schleswig_replay.log was overwritten by later suite runs — raw log NOT preserved. Fresh minimal probe run this pass (Probe 5) |
| E | save MD5 unchanged; no owned process/rt dir left | VERIFIED | /tmp/testiso-sav-md5-before.txt (6c650d6c…); hygiene re-verified this pass (Probe 6) |
| F | regression gate through runner | VERIFIED (raw logs) | /tmp/testiso/gateF/: full-run-aborted-at-8g-phase52.log, G1–G7 .log/.runner.out, progress.txt, suite-*.out, suites-progress.txt. Interpretation corrected (Target G): the ordered single full gate was NOT passed |

## Target B — previous safety deviations (documented from existing evidence; not reproduced)

1. **Inherited-WAYLAND_DISPLAY diagnostic probes (two).** During the previous
   pass's RANDR investigation, two tiny probe binaries (p7) were launched
   manually from a shell that still carried the captain's inherited
   WAYLAND_DISPLAY=wayland-1 and XDG_SESSION_TYPE=wayland. GLFW platform
   selection (platform.c, read this pass: with both Wayland and X11 compiled in,
   GLFW_ANY_PLATFORM follows XDG_SESSION_TYPE=wayland + WAYLAND_DISPLAY, else
   tries Wayland first) means those probes could connect to the captain's
   Wayland session; a sub-second probe window may have flashed on his desktop.
   Evidence: pass transcript + platform.c lines 86–99 (read this pass); the
   runner was fixed in the same pass to set XDG_SESSION_TYPE explicitly and
   scrub WAYLAND_DISPLAY. Not reproduced this pass; all executions used the
   runner or env -i with nonexistent endpoints.
2. **Raw nohup& background launches (two).** The D1 probe run and the first p8
   diagnostic run were launched via `nohup ... &` inside a tool call; the runtime
   kills the tree when the call ends, orphaning the display. Evidence:
   /tmp/testiso/D1-run.out (ISO-RUN logged, NO ISO-EXIT — runner killed
   mid-run; Xvfb :100 PID 441306 orphaned, found and killed later) and
   /tmp/testiso/p8-run.out (ISO-EXIT logged but the private rt dir
   /tmp/schleswig-iso-71cmrdit leaked — cleanup interrupted; found and removed).
   Both leftovers were cleaned manually in the previous pass; AGENTS.md now
   forbids nohup& launches. Not reproduced this pass (managed process starts only).
3. **The "captain :0" negative case did NOT use a real display.**
   /tmp/testiso/A3/isolation-run.log shows ISO-PREFLIGHT immediately followed by
   ISO-REFUSE "refusing captain display :0" with no ISO-START line: the runner
   refused the request before starting Xvfb or launching anything. It was a
   refused (simulated) request, not a connection to :0. VERIFIED.
   Re-proven fresh this pass (Probe 2, P2.3): same refusal, and the probe-2 log
   contains zero ISO-RUN lines (no game ever launched).

## Target C — runner static audit (tools/run_isolated.py, read in full)

| Check | Result |
|---|---|
| Environment scrubbing before every child launch | OK — scrubbed_env() used for Xvfb, compositor and game child |
| No fallback to an inherited display | OK — DISPLAY/WAYLAND_DISPLAY only ever set to the private values |
| Private Xvfb ownership + display verification | OK — socket appearance + proc alive + xdpyinfo handshake (or raw connect) + /proc cmdline names the display; captain displays and occupied numbers refused pre-launch |
| Private 0700 XDG_RUNTIME_DIR + Wayland socket ownership | OK — mkdtemp+chmod 0700; socket S_ISSOCK, inside rt, owned by our uid, listening in /proc/net/unix; kwin cmdline (--virtual, our socket) + ppid == our dbus-run-session |
| Marker creation only after successful verification | OK — marker written in main() only after start_private_* returns post-verification |
| Runner-issued identity variables | OK — SCHLESWIG_TEST_ISOLATION/BACKEND/DISPLAY set only in child_env |
| Cleanup of only runner-owned process groups on every exit path | OK — try/finally + refuse()→cleanup(); preflight exits occur before anything is started; KeyboardInterrupt still hits finally |
| No raw nohup / untracked background launch | OK — all Popen use start_new_session=True and are tracked in started_pgroups |
| **Inherited session paths in child env** | **CONFIRMED DEFECT — FIXED** — child env inherited the captain's DBUS_SESSION_BUS_ADDRESS, SESSION_MANAGER (XSMP), XAUTHORITY and desktop-session vars. Fixed forward: SCRUB_KEYS now also scrubs DBUS_SESSION_BUS_ADDRESS, SESSION_MANAGER, XAUTHORITY, DESKTOP_SESSION, XDG_CURRENT_DESKTOP, GDMSESSION, XDG_SEAT, XDG_VTNR. (dbus-run-session sets its own private bus for the wayland compositor, so this is safe there.) |

Open hardening note (not fixed — no confirmed accidental path): the in-game
guard checks marker *existence*, not marker *content*; forging a marker inside a
private 0700 runtime dir requires deliberate malice, outside the
accidental-inheritance threat model. Listed for captain decision.

Observation (not fixed, outside this card's targets): miniaudio ignores
SDL_AUDIODRIVER=dummy and probes ALSA directly (ALSA errors in run logs); game
audio during automated runs could reach the default sound device on a machine
with working ALSA. Listed for captain decision.

## Target D — Wayland isolation: UNVERIFIED, backend now fail-closed

Static proof attempt (all read-only, under env -i so nothing could resolve to
the captain's session):
- `kwin_wayland --help` (kwin 6.8.4): `--virtual` is described only as
  "Render to a virtual framebuffer" — an OUTPUT statement; nothing about input
  devices or seats. The help also lists `--inputmethod <path>` (KWin can start
  an input method server).
- `ldd /usr/bin/kwin_wayland`: **libinput.so.10 is linked** — kwin has libinput
  integration compiled in; nothing on the system shows whether the virtual
  backend uses it.
- No kwin source or documentation is installed (no libkwin at the expected path,
  no kwin docs in /usr/share/doc); strings on the binary yield no platform
  metadata proving input behavior. Strings cannot prove a negative anyway.

Conclusion: the flag name is not proof (as the card warns) and no on-system code
or existing evidence proves the virtual backend opens no physical seat/input
devices. Per the card: **the Wayland backend is now FAIL-CLOSED** — the runner
refuses `--backend wayland` unless `--allow-wayland-unverified` is passed as an
explicit captain decision (implemented this pass; refusal proven in Probe 2
P2.5). **Wayland is marked UNVERIFIED and was NOT executed this pass.** The
previous pass's wayland executions are historical evidence only.

**X11 isolation IS statically proven** (Probe 4 allowed):
- Xvfb man page (on-system): "Xvfb is an X server that can run on machines with
  no display hardware and **no physical input devices**" — physical input cannot
  reach a private Xvfb; input arrives only via the X protocol from connected
  clients.
- The runner verifies the display number is free, starts the Xvfb itself, and
  proves ownership (socket + handshake + /proc cmdline); the game child gets only
  the private DISPLAY with WAYLAND_DISPLAY unset and XDG_SESSION_TYPE=x11 (GLFW
  platform choice deterministic — platform.c read this pass).
- Runtime confirmation this pass (Probe 4.2): XListInputDevices on the private
  display listed 6 devices, ALL virtual (Virtual core pointer/keyboard, Virtual
  core XTEST pointer/keyboard, Xvfb mouse, Xvfb keyboard) — zero physical devices.
- Honest caveat: /tmp/.X11-unix is world-writable, so a deliberately malicious
  local process could connect to the private display and inject events — a risk
  common to all X displays, not an accidental-inheritance path. The wayland
  backend's 0700 private runtime dir is strictly stronger on this axis (one more
  reason its verification matters).

## Target E — automated entry points and physical-input inventory

Automated entry points (cmdline parsing, Schleswig.bas lines 780–822; the
earlyAuto% sniff at lines 45–47 was checked token-by-token against the real
parse and matches exactly, including case/trim and the "selftest --phases …"
form):
- `selftest` / `selftest --phases …` / `selftest phases:…` → selftest=1
- `replay [map]` → replayMode=1
- `audit` → auditMode=1
- External launchers: the five tools/* replay suites all spawn the game with the
  `replay` arg (grep-verified: replay_test.py:57, combat_replay_test.py:129,
  pickup_zorder_replay.py:46, ammo_replay_test.py:124, reload_replay_test.py:66);
  through the runner they inherit the identity env; without it the in-game guard
  refuses them (fail-closed). No tool launches selftest/audit args.
- Manual (not automated, guard not required): no-arg menu, `campaign`,
  `--level N`, `<file.map>`.

Physical-input reads in automated modes (full grep inventory; every site
verified in context this pass):
- Wrapped: all direct `_KeyDown(` sites → PhysKeyDown% (returns 0 without reading
  when AutoMode%); `_MouseButton(` → PhysMouseButton%; mouse queue drains →
  Sub DrainMouseQueue (exits before reading when AutoMode%).
- Gated blocks (reads inside, never executed in automated modes): loop-top
  `_KeyHit` drain (line 1014 `If AutoMode% = 0 Then`); keylog block (line 1029
  `If keyLogOn And AutoMode% = 0 Then`); menu mx/my (line 1172); digit scan
  (line 1982 inline gate; phase 50 injects after); KeyDown2% real reads (line
  5753 gate; keySim% scripted path preserved — phase 33 sets replayMode=1 to
  reach it); KeyUseHit% (line 5958 nested If — And does not short-circuit); dev
  menu open (line 6222) and hover block (line 6252 `And AutoMode% = 0`); playing
  input manual Else branch (line 2177 — preceded by `ElseIf AutoMode% Then`
  sealed branch, so reached only in manual play); result/victory mb gates.
- Post-guard reads on the verified private display (safe by construction):
  lines 290/293 pre-loop `dummy = _MouseMovementX` — they sit AFTER the
  pre-fullscreen guard (line 49) and _ScreenShow (line 51); an automated run
  without runner identity is refused at line 49 before reaching them, and a
  runner run is on the private display.
- InKey$ (k$) is the scripted injection channel (not in the card's read list);
  selftest/replay overwrite it from scripts.
- Confirmed bypasses: NONE found. No rewrite of individual tests was needed.

## Target F — guard placement audit (verified in context)

- Line 1: `$SCREENHIDE` (defers the runtime startup window — libqb
  main-thread-gui.cpp initialize_glut otherwise creates a 640x400 window before
  any BASIC code; probe-verified in the previous pass).
- Lines 34–50: earlyAuto% cmdline sniff + `IsoGuardOK%("pre-fullscreen")` at
  line 49 → STExit on refusal.
- Line 51: `_ScreenShow` (window created here, only after the guard).
- Lines 52–54: `display& = _NewImage(...)`, `Screen display&`, `_FullScreen`.
- Loop-top guard line 1001, before `k$ = InKey$` (before any input read).
- `_MOUSEHIDE _DISABLE` sites: line 1384 (fadeout, inside `If lockEngaged = 0`,
  guarded at line 1382) and line 5932 (Sub EngageLock, guarded at line 5930).
  Both pointer-lock sites are guarded; no unguarded site exists (grep-verified).
- Conclusion: automated mode cannot reach fullscreen, pointer lock or physical
  mouse reads without a valid runner identity. No defect found; no change made.

## Target G — gate documentation corrections (applied)

- AGENTS.md Working-on row: now states the accurate gate state — the ordered
  single full gate was NOT passed (full run aborted at 8g@52; filtered groups
  followed; full-gate debt OPEN); wayland UNVERIFIED/fail-closed noted; the
  historical TEST-ISOLATION-1 gate record is labeled as such with an explicit
  CORRECTION paragraph. 8g was NOT reverted, reclassified or changed.
- AGENTS.md Run & selftest: wayland command now shows --allow-wayland-unverified
  with the UNVERIFIED explanation; X11 needs no flag.
- docs/cards/TEST-ISOLATION-1.md: CORRECTION section appended (ordered gate not
  passed; wayland UNVERIFIED/fail-closed; historical executions only).
- This card records the same accurate state. No documentation claims isolation
  or the full gate is approved.

## Targeted probes this pass (exact commands; all outputs saved under /tmp/correct1/)

Static audit completed before any execution. Wayland not executed (UNVERIFIED).
No full selftest, replay suites, EXIT tests, 8g or 15e@97 run.

Probe 2 — negative runner controls (all refuse before a game PID exists;
probe2.log contains ZERO ISO-RUN lines; no GUI executed):
1. `python3 tools/run_isolated.py --backend x11 --workdir /home/andre/Dokument/Projekt/schleswig -- ./schleswig selftest` → rc=2 (workdir inside repo)
2. `python3 tools/run_isolated.py --backend x11 --workdir /tmp/correct1/A2 -- ./schleswig selftest` (A2 contains a schleswig.sav copy) → rc=2
3. `python3 tools/run_isolated.py --backend x11 --workdir /tmp/correct1/A3 --display 0 -- ./schleswig selftest` → rc=2 "refusing captain display :0" (refused pre-launch; no ISO-START; real :0 never contacted)
4. `python3 tools/run_isolated.py --backend x11 --workdir /tmp/correct1/A3 --xvfb /bin/false -- ./schleswig selftest` → rc=3 timeout (the only ISO-START in the log is the /bin/false placeholder; no game)
5. `python3 tools/run_isolated.py --backend wayland --workdir /tmp/correct1/A3 -- ./schleswig selftest` → rc=2 NEW fail-closed UNVERIFIED refusal (proves the new control)
6. `python3 tools/run_isolated.py --backend x11 --workdir /tmp/correct1/A3 --` → rc=2 empty command
Result: 6/6 PASS. Log: /tmp/correct1/probe2.log.

Probe 3 — negative in-game control (direct binary launch, env -i, nonexistent
private endpoints only; required by design since the identity must be
missing/forged — with env -i + $SCREENHIDE nothing graphical can occur; the
grammar line "binary only through the runner" is honored for all positive runs,
this negative control is the documented exception):
1. `env -i PATH=/usr/bin:/bin HOME=/tmp/correct1 ./schleswig selftest` (cwd /tmp/correct1/work, no sav) → rc=0, guard marker `ISOLATION-GUARD-REFUSE checkpoint=pre-fullscreen reason=missing SCHLESWIG_TEST_ISOLATION=1`
2. `env -i … SCHLESWIG_TEST_ISOLATION=1 SCHLESWIG_TEST_BACKEND=x11 SCHLESWIG_TEST_DISPLAY=:199 DISPLAY=:199 XDG_RUNTIME_DIR=/tmp/correct1/bogusrt ./schleswig selftest` → rc=0, marker `isolation marker /tmp/correct1/bogusrt/schleswig-iso-ok missing…`
3. same with SCHLESWIG_TEST_DISPLAY=:198 vs DISPLAY=:199 → rc=0, marker `DISPLAY=':199' != identity ':198'`
Result: 3/3 PASS; all markers at checkpoint=pre-fullscreen; ZERO
"Failed to initialize window" errors (no window created — $SCREENHIDE holds).
Logs: /tmp/correct1/probe3.log, /tmp/correct1/probe3-guardlog.txt.

Probe 4 — positive targeted control, X11 only (isolation proven per Target D):
1. `python3 tools/run_isolated.py --backend x11 --workdir /tmp/correct1/C1 -- ./schleswig selftest --phases 33,170` → runner rc=0; ISO-VERIFY handshake+ownership (cmdline shows `-extension RANDR`); ISO-MARKER; guard `ISOLATION-GUARD-OK checkpoint=pre-fullscreen backend=x11 display=:100`; selftest `PASS 6g-a-keydown2-polling` + `SELFTEST OK (phase filter: 33,170)` — scripted input arrived exactly as scripted.
2. `python3 tools/run_isolated.py --backend x11 --workdir /tmp/correct1/C1 -- python3 listinputs.py` → private display input inventory: 6 devices, ALL virtual (Virtual core pointer/keyboard, Virtual core XTEST pointer/keyboard, Xvfb mouse, Xvfb keyboard) — zero physical input devices.
Result: 2/2 PASS. Logs: /tmp/correct1/probe4-phase33.out, probe4-inputdevices.txt.

Probe 5 — input-leak control, X11, zero scripted mouse (fresh raw evidence; the
previous pass's raw storm log was overwritten, its analysis remains recorded in
the TEST-ISOLATION-1 card):
- Script /tmp/schleswig_replay.scr = `1500 e` (late menu tap; zero scripted mouse
  anywhere). Command: `python3 tools/run_isolated.py --backend x11 --workdir
  /tmp/correct1/D1 -- timeout 90 ./schleswig replay maps/default.map` (managed
  background start), while pollpointer.py polled XQueryPointer on the private
  display every 30 ms.
- Result: 574 pointer polls over ~95 s — exactly ONE distinct position
  (1279,1023), mask=0 throughout: zero unscripted pointer motion, zero button
  events at the X level. Telemetry: 2861 lines (menu=1499, playing=910); px, py,
  ang, ammo, shots, mv each single-valued in BOTH phases — zero game-observed
  unscripted input. Run self-terminated via REPLAY DIED (arena enemies killed
  the idle player — expected game logic). No leftover process or rt dir.
Result: PASS. Logs: /tmp/correct1/probe5-run.out, probe5-pointer.txt,
probe5-poller.out, /tmp/schleswig_replay.log (preserved copy: probe5-replay.log).
(First attempt lost the poller buffer on display shutdown — fixed with a flush
and re-run; the re-run is the evidence above.)

Probe 6 — hygiene: save MD5 after = 6c650d6c72e30894007c4942b2c85d9b (unchanged);
no runner-owned process or /tmp/schleswig-iso-* dir remains; pre-existing
processes (wl77 kwin PIDs 18351/18354, Xvfb :99 PID 208544) untouched.

## Confirmed fixes this pass

1. tools/run_isolated.py SCRUB_KEYS: added DBUS_SESSION_BUS_ADDRESS,
   SESSION_MANAGER, XAUTHORITY, DESKTOP_SESSION, XDG_CURRENT_DESKTOP, GDMSESSION,
   XDG_SEAT, XDG_VTNR (Target C confirmed defect: inherited session paths).
2. tools/run_isolated.py: wayland backend fail-closed behind
   --allow-wayland-unverified with a clear ISO-REFUSE reason (Target D).
3. Documentation corrections (Target G): AGENTS.md Working-on + Run & selftest;
   CORRECTION section appended to docs/cards/TEST-ISOLATION-1.md; this card.

No Schleswig.bas change → strBuild$ left unchanged at "a1012b4" (card rule:
only set to "1a5d7d8" if Schleswig.bas is modified) and NO build was performed
(runner/doc-only changes; the existing binary matches the committed source).

## Unresolved items / captain decisions needed

1. Wayland backend UNVERIFIED: decide whether to accept kwin --virtual based on
   upstream knowledge/source review, or provide on-system proof (e.g. a runtime
   /proc/<kwin>/fd audit for /dev/input under a captain-approved probe), then
   lift or keep the --allow-wayland-unverified gate.
2. Full-gate debt: the ordered single full gate has not been passed (8g@52
   abort + filtered groups). A later captain-ordered gate should re-run it
   (X11 backend is proven; wayland pending decision 1).
3. Marker content vs existence check in IsoGuardOK% (hardening note, Target C).
4. miniaudio/ALSA audio device access during automated runs (observation,
   Target C) — decide whether audio isolation needs a real fix.
5. Final isolation approval itself remains the captain's decision; this pass
   does not grant it.

## Deviations this pass

- Probe 3 launches the game binary directly (not through the runner) with
  env -i and nonexistent private endpoints — required by the negative in-game
  control design (missing/forged identity); nothing graphical can occur
  ($SCREENHIDE + nonexistent endpoints + guard refusal before _ScreenShow;
  zero window-init errors observed). All positive runs went through the runner.
- Probe 5 first attempt lost the poller's buffered output when the runner shut
  the display down (libX11 fatal IO error kills the process); fixed with a
  per-poll flush and re-run — the re-run is the evidence.
- /tmp/correct1/rt and /tmp/correct1/bogusrt are private 0700 temp dirs created
  for env -i queries and forged-identity probes; they contain no sockets.
