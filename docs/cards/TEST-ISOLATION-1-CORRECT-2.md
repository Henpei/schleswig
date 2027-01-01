# TEST-ISOLATION-1-CORRECT-2 — Remove Wayland bypass and harden runner identity

Pass card executed 2027-01-01 (repo local date). Agent: Vibe CLI. Type: LOGIK.
Parent: 262886aa1501452c54541a47d32e85f389c56dd3 (TEST-ISOLATION-1-CORRECT-1), branch main.
Baseline: 132 selftest phases (historical; no full selftest run this pass — see GATE).

## STEP 0 — verified local state (before any edit)

- branch: `main`
- HEAD: `262886aa1501452c54541a47d32e85f389c56dd3` (matches expected 262886a)
- HEAD^: `1a5d7d8564f364bf67cf4c2dfa55330e22d76825` (matches expected 1a5d7d8)
- git status --short: no modified tracked files; untracked exactly:
  `docs/cards/AMMO-FULLBC-1.md`, `end`, `fel.png`, `schleswig.sav`
- git diff --stat: empty
- schleswig.sav MD5 before: `6c650d6c72e30894007c4942b2c85d9b`
- pre-existing binary MD5: `dad4fa8af8681c23e69c559bb07cb9b3` (built from 1a5d7d8 content)
- State matched the card exactly → proceeded. No fetch/reset/rebase/clean/stash.

## Target A — Wayland bypass REMOVED (tools/run_isolated.py)

- Deleted the `--allow-wayland-unverified` argparse flag (argparse now rejects it:
  probe 2b, rc=2 "unrecognized arguments").
- `main()` now refuses `--backend wayland` UNCONDITIONALLY, before the workdir
  preflight and before any display/compositor start (no game PID can exist).
- `start_private_wayland()` gutted to an unconditional `refuse()` (defense in
  depth); the entire kwin_wayland --virtual implementation was deleted so no
  latent authorization path remains. `--compositor`/`--dbus-run` remain as
  argparse options but are unreachable (help text marks them unreachable).
- Static proof that no equivalent override path exists: the runner's only
  `os.environ` read is inside `scrubbed_env()` (scrubbing, not authorization);
  no getenv/config-file authorization anywhere (grep-verified, probe 1).
- Runtime proof (probe 2): plain wayland request refused rc=2; removed flag
  rejected by argparse rc=2; env-var override attempts
  (`SCHLESWIG_ALLOW_WAYLAND=1`, `ALLOW_WAYLAND_UNVERIFIED=1`,
  `SCHLESWIG_TEST_ALLOW_WAYLAND=1`) still refused rc=2; `--compositor /bin/false
  --dbus-run /bin/false` still refused at the backend check with no
  ISO-START/ISO-RUN. Wayland was NOT executed this pass.

## Target B — per-run unguessable content-validated identity token

Runner (tools/run_isolated.py):
- `import secrets`; after backend verification succeeds:
  `token = secrets.token_hex(32)` (64 hex chars, unguessable per run).
- Token file `<private rt>/schleswig-iso-ok` (rt = runner-owned mkdtemp, mode
  0700; file mode 0600), content:
  `token=<hex> backend=<b> display=<id> runner=<runner_pid> display_pid=<disp_pid>\n`
- Runner-side content validation: read-back + exact comparison; any mismatch
  refuses BEFORE the game Popen (before a game PID exists).
- Child env gains `SCHLESWIG_TEST_TOKEN=<token>` (inherited `SCHLESWIG_TEST_*`
  vars are scrubbed by `scrubbed_env()`, so a forged inherited token is replaced).
- The token value is NEVER written to any log — only the file path is logged
  (ISO-MARKER line; probe 2e asserts no `token=[0-9a-f]{64}` in runner logs).
- Cleanup already rmtrees the private rt (token file removed with it).

In-game guard (Schleswig.bas, IsoGuardOK% + new Function IsoField$):
- New `IsoField$(src$, kname$)` extracts space-separated `key=value` fields.
- After the existing env-match and marker-existence checks, the guard now
  validates the token file CONTENT at EVERY checkpoint (pre-fullscreen line 49,
  loop-top line 1001, pre-pointer-lock lines 1382/5972):
  - reads the file (LOF-guarded `Line Input`; empty file → empty line, no
    runtime error),
  - `token` field must be ≥32 chars and equal `Environ$("SCHLESWIG_TEST_TOKEN")`,
  - `backend`/`display` fields must equal the identity vars,
  - `runner` field must be a positive PID with `/proc/<pid>/stat` existing
    (stale tokens from dead runners refused),
  - any failure sets `reason$` → `ISOLATION-GUARD-REFUSE` marker in
    /tmp/schleswig_isolation.log + stdout, caller STExit (clean exit, no window).
- Manual play is untouched: the guard returns -1 immediately when
  `AutoMode%=0 And earlyAuto%=0`.
- `strBuild$` bumped `a1012b4` → `262886a` (Schleswig.bas modified this pass).

## Target C — environment scrubbing preserved and proven

SCRUB_KEYS untouched (DISPLAY, WAYLAND_DISPLAY, XDG_RUNTIME_DIR,
XDG_SESSION_TYPE, SDL_VIDEODRIVER, SDL_AUDIODRIVER, SCHLESWIG_KEYLOG,
DBUS_SESSION_BUS_ADDRESS, SESSION_MANAGER, XAUTHORITY, DESKTOP_SESSION,
XDG_CURRENT_DESKTOP, GDMSESSION, XDG_SEAT, XDG_VTNR + SCHLESWIG_TEST_* prefix).
Probe 2e launched `env` through the runner with a full fake captain session
(DISPLAY=:77, WAYLAND_DISPLAY=fake-sock, XDG_RUNTIME_DIR=/tmp/correct2/fakert,
DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/correct2/fakebus, SESSION_MANAGER,
XAUTHORITY, DESKTOP_SESSION, XDG_CURRENT_DESKTOP, GDMSESSION, XDG_SEAT,
XDG_VTNR=7, SDL_VIDEODRIVER=fake, SCHLESWIG_KEYLOG=1, forged
SCHLESWIG_TEST_*=…) — 26/26 checks PASS: no fake value reached the child,
child got the private DISPLAY=:1xx, private XDG_RUNTIME_DIR, XDG_SESSION_TYPE=x11,
runner-issued identity vars, and a fresh 64-hex token != the forged inherited one.
Synthetic nonexistent endpoints only; the real :0/wayland-1 were never used.

## Target D — documentation

- This card; AGENTS.md Working-on row rewritten to the accurate state;
  AGENTS.md automated-runs section updated (x11-only command, wayland always
  refused, token identity described, audio open item recorded).
- Accurate states recorded: targeted X11 isolation evidence EXISTS (this pass);
  Wayland UNVERIFIED and NOT executed; the ordered single full selftest gate was
  NOT passed (historical abort at 8g@52; filtered groups covered 53-132);
  full-gate debt OPEN; final isolation approval NOT granted (captain decides).
- 8g and 15e@97 NOT reverted/reclassified; 15h pin 105143926 untouched.

## Target E — audio open hardening item (recorded, not fixed)

miniaudio ignores `SDL_AUDIODRIVER=dummy`: automated runs still attempt ALSA
default-device opens (observed `ALSA lib pcm_dmix.c ... unable to open slave`
and jack connect errors in runner logs, e.g. /tmp/correct2/logs/p4a.out). On
this machine the opens fail harmlessly; on the captain's desktop they could
touch the real audio device. Recorded in this card + AGENTS.md as an OPEN item
requiring a separate captain decision. No audio behavior changed this pass.

## PROBES — exact commands and results (all X11; wayland never executed)

Evidence logs: /tmp/correct2/logs/ (p2*.log, p3-*.log/out, p4a*, p4b*),
scripts /tmp/correct2/probe2.sh, probe2b.sh, probe3.sh, probe4a.sh, probe4b.sh.
Disposable save-free copy: /tmp/correct2/wd (via /tmp/testiso/mkcopy.sh; never
contains schleswig.sav). All game executions went through
`python3 tools/run_isolated.py --backend x11 --workdir /tmp/correct2/wd -- <cmd>`.

### Probe 1 — static acceptance: PASS
- `python3 tools/run_isolated.py --help`: no `--allow-wayland-unverified`.
- grep: no wayland authorization env/config path; `os.environ` only in
  `scrubbed_env()`; guard content-validation block present in Schleswig.bas;
  SCRUB_KEYS intact; no SHARED-name collisions for new locals (case-insensitive
  grep); IsoField$ params renamed off QB64 keyword risk (line$/key$ → src$/kname$).

### Probe 2 — negative runner controls: PASS (2a-2g, 2e = 26 checks)
Commands (from repo root; `R="python3 tools/run_isolated.py"`):
- 2a `R --backend wayland --workdir /tmp/correct2/nonexistent -- ./schleswig selftest`
  → rc=2, ISO-REFUSE wayland, no ISO-RUN. PASS
- 2b same + `--allow-wayland-unverified` → rc=2 argparse "unrecognized
  arguments". PASS
- 2c env `SCHLESWIG_ALLOW_WAYLAND=1 ALLOW_WAYLAND_UNVERIFIED=1
  SCHLESWIG_TEST_ALLOW_WAYLAND=1` + wayland → still rc=2 refused. PASS
- 2d wayland + `--compositor /bin/false --dbus-run /bin/false` → rc=2 refused,
  no ISO-START/ISO-RUN. PASS
- 2e fake-captain-session env + `R --backend x11 --workdir /tmp/correct2/wd-env
  --log ... -- env` → 26/26 scrubbing/identity checks PASS (see Target C).
  The captured env output (contains the real token) was deleted after
  assertion; the token value appears in no retained log.
- 2f1 workdir=repo → rc=2 refused; 2f2 workdir containing schleswig.sav →
  rc=2 refused. PASS
- 2g `--xvfb /bin/false` → rc=3 refused, no game PID. PASS
All refusal cases show zero ISO-RUN (no game PID exists).

### Probe 3 — negative in-game controls through the verified private X11 runner: 6/6 PASS
Each case runs `R --backend x11 --workdir /tmp/correct2/wd --log <log> -- sh -c '<wrapper>'`
on the live private display; the wrapper corrupts/misses the identity, then
execs `./schleswig selftest --phases 33,170`. Assertions per case: guard
REFUSE marker at checkpoint=pre-fullscreen with the expected reason; no
"Failed to initialize window"; /tmp/schleswig_selftest.log NOT created; runner
ISO-EXIT rc=0 (clean STExit).
- 3a missing token (`unset SCHLESWIG_TEST_TOKEN`) → REFUSE "identity token
  mismatch (file content vs runner-issued SCHLESWIG_TEST_TOKEN)". PASS
- 3b empty token (`export SCHLESWIG_TEST_TOKEN=`) → REFUSE same reason. PASS
- 3c forged token file (wrapper overwrites <rt>/schleswig-iso-ok with a fake
  64-'a' token, real backend/display, runner=1) → REFUSE "identity token
  mismatch". PASS
- 3d incorrect env token (64-hex deadbeef… ≠ file token) → REFUSE "identity
  token mismatch". PASS
- 3e stale token (wrapper points XDG_RUNTIME_DIR at /tmp/correct2/stalert whose
  token file carries the REAL env token but runner=999999, verified dead) →
  REFUSE "stale identity token (runner pid 999999 not alive)". PASS
- 3f empty file + empty env (wrapper truncates the token file) → REFUSE
  "identity token missing/empty/too short". PASS
Example guard marker (3f): `ISOLATION-GUARD-REFUSE checkpoint=pre-fullscreen
reason=identity token missing/empty/too short in /tmp/schleswig-iso-…/schleswig-iso-ok
cmd=selftest --phases 33,170`.

### Probe 4 — positive targeted X11 control: PASS
- 4a `R --backend x11 --workdir /tmp/correct2/wd --log … -- ./schleswig selftest
  --phases 33,170` (valid identity, new binary): runner rc=0, ISO-EXIT rc=0,
  guard `ISOLATION-GUARD-OK checkpoint=pre-fullscreen backend=x11 display=:100`,
  no REFUSE; /tmp/schleswig_selftest.log contains
  `PASS 6g-a-keydown2-polling (W/A/S/D via KeyDown2% …)` and
  `SELFTEST OK (phase filter: 33,170)` — scripted input arrived exactly as
  scripted. ISO-MARKER log line contains no token value. PASS
- 4b input-leak control: script `/tmp/schleswig_replay.scr` = `300 e` (one
  scripted E tap), `R … -- timeout 45 ./schleswig replay maps/default.map`:
  1653 telemetry frames, 914 st=playing (the scripted tap drove the
  menu→playing transition); px, py, mv, ammo, shots constant across ALL frames;
  ang constant within each state (299 menu frames ang=0, 914 playing frames
  ang=-1.58) — the single angle change is the deterministic PlayerStartInit
  start-angle rule (default.map S row 37 ≥ 32 → faces up) at the scripted
  transition, NOT unscripted input. Guard OK, no REFUSE. Zero unscripted
  physical input. PASS

### Probe 5 — hygiene: PASS
- schleswig.sav MD5 after: `6c650d6c72e30894007c4942b2c85d9b` (identical to before).
- No /tmp/schleswig-iso-* runtime dirs remain; no Xvfb/game process started by
  this pass remains; /tmp/correct2/stalert removed.
- Pre-existing processes untouched: kwin wl77 PIDs 18351/18354 and Xvfb :99
  PID 208544 still alive; PID 94446 was already not running (not started and
  not killed by this pass).

## BUILD (one canonical build, as authorized)

- Command (repo root, display vars unset): 
  `env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR qb64pe -c Schleswig.bas -o schleswig -x`
- Result: exit 0, `Output: /home/andre/Dokument/Projekt/schleswig/schleswig`,
  BUILD_RC=0. Exactly ONE build this pass.
- New binary MD5: `9f51ed94c5008f5c4a4ba1114d933617` (was dad4fa8a…).
- strBuild$ = "262886a" (Schleswig.bas modified → bump required by card).
- Validator NOT run this pass (card gate = static audit + targeted X11
  isolation gate; no map/source content changed — maps untouched).

## GATE

STATIC AUDIT + TARGETED X11 ISOLATION GATE — PASSED (probes 1-5 above).
Not run (per card): full selftest, replay suites, EXIT tests, 8g, 15e@97,
ammo work, wayland execution. The previous full-gate debt remains OPEN.

## DEVIATIONS (honest record)

1. Probe-script bugs of the agent (not runner/game defects), fixed and rerun
   once: (a) probe 2d's first assertion wrongly forbade the string "kwin",
   which appears in the refusal message itself; (b) probe 2e's first invocation
   had a bare `XSMP` token that made `env` treat it as the command; (c) an
   inline multi-line command was mangled by the fish tool-shell (rc=127) —
   switched to script files with `#!/bin/bash`, which executed correctly.
   Final probe 2/2b results are all PASS; the buggy intermediate outputs are
   preserved in /tmp/correct2/logs/.
2. Probe 4b initially flagged `ang` with 2 distinct values; investigation
   showed the deterministic start-angle init at the scripted menu→playing
   transition (evidence above) — classified as expected behavior, zero
   unscripted input; no code change made.
3. No captain decisions were needed mid-pass; no ambiguity blocked the work.

## UNRESOLVED ITEMS / CAPTAIN DECISIONS NEEDED

1. FINAL ISOLATION APPROVAL — not granted; captain reviews this report.
2. Full-gate debt — the ordered single full selftest gate has never passed
   (8g@52 abort); needs a later captain-ordered gate.
3. Wayland enablement — requires a NEW captain-approved card with static proof
   of headless + input isolation (no runtime override exists anymore).
4. Audio isolation for automated runs (miniaudio/ALSA) — open hardening item.
5. Known-red unchanged: 15e@97, 8g@52 (journaled flake), 15h pin 105143926.

## FILES CHANGED THIS PASS

- tools/run_isolated.py (wayland bypass removed; token identity added)
- Schleswig.bas (IsoField$ + guard content validation; strBuild$ = "262886a")
- AGENTS.md (Working-on row + automated-runs instructions)
- docs/cards/TEST-ISOLATION-1-CORRECT-2.md (this card)

Protected untracked files untouched: docs/cards/AMMO-FULLBC-1.md, end,
fel.png, schleswig.sav (MD5 identical before/after).

Commit: one selective local commit containing exactly the four files above
(see git log for the hash). Pushed: NO.
