#!/usr/bin/env python3
"""tools/run_isolated.py — fail-closed isolated runner for ALL automated Schleswig executions.

TEST-ISOLATION-1 (captain card). Every automated selftest / replay / audit / probe
run MUST go through this runner. The runner refuses to launch the game unless it
has created and verified a PRIVATE display itself:

  --backend x11     private Xvfb server on a runner-selected display (1920x1080,
                    started with -extension RANDR so GLFW sees the true screen size)
  --backend wayland REFUSED, always (TEST-ISOLATION-1-CORRECT-2 target A): the
                    backend is UNVERIFIED — no on-system proof that kwin_wayland
                    --virtual opens no physical seat/input devices. The CORRECT-1
                    opt-in flag (--allow-wayland-unverified) was REMOVED; no CLI,
                    environment or configuration path can authorize unverified
                    wayland execution. Future enablement requires a NEW
                    captain-approved card containing static proof of headless and
                    input isolation — not a runtime override.

Missing tools, ambiguous environment, socket-verification failure or any other
uncertainty means NO GAME LAUNCH and a nonzero exit with a clear log reason.
The captain's active Plasma session (DISPLAY=:0, WAYLAND_DISPLAY=wayland-1,
XDG_RUNTIME_DIR=/run/user/1000) is never touched: the child environment is
scrubbed and rebuilt from scratch with only the private endpoint.

Usage (from the repository root):
  python3 tools/run_isolated.py --backend x11     --workdir <disposable-dir> -- ./schleswig selftest
  python3 tools/run_isolated.py --backend wayland --workdir <disposable-dir> -- ./schleswig selftest

The workdir must be a disposable copy OUTSIDE the repository and must NOT contain
a schleswig.sav — the captain's save is never read, moved or overwritten.

For automated runs the runner issues the identity env vars the in-game guard
(Schleswig.bas, IsoGuardOK%) verifies before _FullScreen, before pointer lock and
before any physical input read:
  SCHLESWIG_TEST_ISOLATION=1
  SCHLESWIG_TEST_BACKEND=x11|wayland
  SCHLESWIG_TEST_DISPLAY=<exact private display id / socket name>
  SCHLESWIG_TEST_TOKEN=<per-run unguessable token (TEST-ISOLATION-1-CORRECT-2
                       target B), validated BY CONTENT against the token file
                       <private XDG_RUNTIME_DIR>/schleswig-iso-ok — existence
                       alone is never sufficient; the token value is never logged>

Every run logs runner PID, game PID, display/compositor PID, backend and the
private socket/display path to stdout and to <workdir>/isolation-run.log.
Cleanup kills ONLY the process groups this runner started (game, compositor,
Xvfb), including on failure. No broad pkill-style matching anywhere.
"""

import argparse
import os
import secrets
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
CAPTAIN_RUNTIME_DIR = "/run/user/1000"
CAPTAIN_DISPLAYS = {":0", ":1", ":2", ":3"}
CAPTAIN_WAYLAND_SOCKETS = {"wayland-0", "wayland-1"}
SCRUB_KEYS = {
    "DISPLAY", "WAYLAND_DISPLAY", "XDG_RUNTIME_DIR", "XDG_SESSION_TYPE",
    "SDL_VIDEODRIVER", "SDL_AUDIODRIVER", "SCHLESWIG_KEYLOG",
    # TEST-ISOLATION-1-CORRECT-1 target C: inherited session paths must not let
    # a child reach the captain's session bus, XSMP session manager, X authority
    # file or desktop session through the environment. (dbus-run-session sets its
    # own private bus address for the wayland compositor, so scrubbing the
    # inherited value is safe there too.)
    "DBUS_SESSION_BUS_ADDRESS", "SESSION_MANAGER", "XAUTHORITY",
    "DESKTOP_SESSION", "XDG_CURRENT_DESKTOP", "GDMSESSION",
    "XDG_SEAT", "XDG_VTNR",
}

started_pgroups = []   # process-group ids this runner started (cleanup only these)
current_rt = None       # private runtime dir of the current run (removed on cleanup)
log_lines = []


def log(msg):
    line = f"[run_isolated pid={os.getpid()}] {msg}"
    print(line, flush=True)
    log_lines.append(line)


def flush_log(log_path):
    try:
        with open(log_path, "a") as f:
            for line in log_lines:
                f.write(line + "\n")
    except OSError:
        pass
    log_lines.clear()


def refuse(reason, log_path, code=2):
    log(f"ISO-REFUSE reason={reason}")
    flush_log(log_path)
    cleanup()
    sys.exit(code)


def cleanup():
    """Terminate only the process groups this runner started and remove the
    private runtime dir. Idempotent; runs on every exit path (finally)."""
    global current_rt
    for pgid in started_pgroups:
        try:
            os.killpg(pgid, signal.SIGTERM)
        except (ProcessLookupError, PermissionError):
            continue
    deadline = time.time() + 5
    for pgid in started_pgroups:
        while time.time() < deadline:
            try:
                os.killpg(pgid, 0)
            except (ProcessLookupError, PermissionError):
                break
            time.sleep(0.1)
        try:
            os.killpg(pgid, signal.SIGKILL)
        except (ProcessLookupError, PermissionError):
            pass
    started_pgroups.clear()
    if current_rt:
        shutil.rmtree(current_rt, ignore_errors=True)
        current_rt = None


def scrubbed_env():
    env = {k: v for k, v in os.environ.items()
           if k not in SCRUB_KEYS and not k.startswith("SCHLESWIG_TEST_")}
    return env


def wait_for(predicate, timeout_s, desc, log_path):
    deadline = time.time() + timeout_s
    while time.time() < deadline:
        if predicate():
            return True
        time.sleep(0.1)
    refuse(f"timeout waiting for {desc}", log_path, code=3)


def start_private_x11(args, log_path):
    """Start a private Xvfb, verify it, return (display_id, pid, runtime_dir)."""
    global current_rt
    xvfb = args.xvfb or shutil.which("Xvfb")
    if not xvfb or not Path(xvfb).exists():
        refuse("Xvfb not found (install xvfb or pass --xvfb PATH)", log_path)

    if args.display is not None:
        disp_num = args.display
        if f":{disp_num}" in CAPTAIN_DISPLAYS:
            refuse(f"refusing captain display :{disp_num}", log_path)
        if Path(f"/tmp/.X11-unix/X{disp_num}").exists():
            refuse(f"display :{disp_num} socket already exists (not owned by this runner)", log_path)
    else:
        disp_num = None
        for n in range(100, 300):
            if not Path(f"/tmp/.X11-unix/X{n}").exists():
                disp_num = n
                break
        if disp_num is None:
            refuse("no free private X display number in 100..299", log_path)

    display_id = f":{disp_num}"
    rt = tempfile.mkdtemp(prefix="schleswig-iso-")
    os.chmod(rt, 0o700)
    current_rt = rt   # so cleanup() removes it even if verification refuses below

    xvfb_log = open(Path(args.workdir) / "xvfb.log", "wb")
    env = scrubbed_env()
    env["XDG_RUNTIME_DIR"] = rt
    # -extension RANDR: Xvfb's RANDR reports the output mode as 1280x1024
    # regardless of -screen (probe-verified via xrandr), and GLFW trusts RANDR
    # for _DesktopWidth — without RANDR GLFW falls back to the true screen size
    # (DisplayWidth/Height), so the game sees the real 1920x1080.
    proc = subprocess.Popen(
        [xvfb, display_id, "-screen", "0", "1920x1080x24", "-ac", "-nolisten", "tcp",
         "-extension", "RANDR"],
        env=env, stdout=xvfb_log, stderr=subprocess.STDOUT,
        start_new_session=True)
    started_pgroups.append(proc.pid)
    log(f"ISO-START x11 Xvfb pid={proc.pid} display={display_id} rt={rt}")

    sock = Path(f"/tmp/.X11-unix/X{disp_num}")
    wait_for(lambda: sock.exists() and proc.poll() is None, 10,
             f"Xvfb socket {sock}", log_path)
    if proc.poll() is not None:
        refuse(f"Xvfb pid={proc.pid} exited early rc={proc.returncode} (see xvfb.log)", log_path, code=3)

    # X handshake proof: xdpyinfo if available, else a raw unix-socket connect.
    xdpyinfo = shutil.which("xdpyinfo")
    if xdpyinfo:
        r = subprocess.run([xdpyinfo, "-display", display_id],
                           capture_output=True, timeout=10, env=env)
        if r.returncode != 0:
            refuse(f"xdpyinfo handshake failed on {display_id}: {r.stderr.decode()[:200]}", log_path, code=3)
        log(f"ISO-VERIFY x11 handshake ok via xdpyinfo on {display_id}")
    else:
        import socket as _socket
        s = _socket.socket(_socket.AF_UNIX, _socket.SOCK_STREAM)
        s.settimeout(5)
        try:
            s.connect(str(sock))
        except OSError as e:
            refuse(f"x11 socket connect failed on {sock}: {e}", log_path, code=3)
        finally:
            s.close()
        log(f"ISO-VERIFY x11 socket connect ok on {sock}")

    # Ownership proof: the socket appeared only after we started this PID and the
    # process cmdline names our display.
    cmdline = Path(f"/proc/{proc.pid}/cmdline").read_bytes().decode().replace("\0", " ")
    if display_id not in cmdline:
        refuse(f"Xvfb pid={proc.pid} cmdline does not name {display_id}", log_path, code=3)
    log(f"ISO-VERIFY x11 ownership ok pid={proc.pid} cmdline='{cmdline.strip()}'")
    return display_id, proc.pid, rt


def start_private_wayland(args, log_path):
    """UNREACHABLE (TEST-ISOLATION-1-CORRECT-2 target A): main() refuses
    --backend wayland before dispatch, and this function refuses too (defense in
    depth) so no future reordering can silently re-enable unverified wayland
    execution. The previous kwin_wayland --virtual implementation was removed:
    keeping it would leave a latent authorization path. Future enablement
    requires a NEW captain-approved card with static proof of headless and input
    isolation — not a runtime override."""
    refuse("wayland backend refused unconditionally (TEST-ISOLATION-1-CORRECT-2 target A); "
           "future enablement requires a new captain-approved card with static proof",
           log_path)


def main():
    ap = argparse.ArgumentParser(description="Fail-closed isolated runner for automated Schleswig runs (TEST-ISOLATION-1).")
    ap.add_argument("--backend", choices=["x11", "wayland"], required=True)
    ap.add_argument("--workdir", required=True, help="disposable copy outside the repo, no schleswig.sav")
    ap.add_argument("--display", type=int, default=None, help="x11: private display number (default: auto-scan 100+)")
    ap.add_argument("--xvfb", default=None, help="x11: Xvfb binary path override")
    ap.add_argument("--compositor", default=None, help="wayland: compositor binary path override (unreachable: wayland is always refused)")
    ap.add_argument("--dbus-run", default=None, help="wayland: dbus-run-session binary path override (unreachable: wayland is always refused)")
    ap.add_argument("--log", default=None, help="log file (default <workdir>/isolation-run.log)")
    ap.add_argument("cmd", nargs=argparse.REMAINDER, help="command after --")
    args = ap.parse_args()

    cmd = args.cmd
    if cmd and cmd[0] == "--":
        cmd = cmd[1:]
    if not cmd:
        print("ISO-REFUSE reason=empty command (usage: ... -- <command...>)", flush=True)
        sys.exit(2)

    # TEST-ISOLATION-1-CORRECT-2 target A: the wayland backend is UNVERIFIED and
    # ALWAYS refused. The CORRECT-1 opt-in flag (--allow-wayland-unverified) is
    # removed; there is no CLI, environment or configuration path that can
    # authorize unverified wayland execution (verified by static grep: the runner
    # reads no authorization env var or config file). Statically, on this system
    # (kwin 6.8.4), nothing proves that kwin_wayland --virtual opens no physical
    # seat / input devices: --help describes --virtual only as "Render to a
    # virtual framebuffer" (an output statement), kwin_wayland links
    # libinput.so.10, and no kwin source or docs are installed. Future enablement
    # requires a NEW captain-approved card with static proof — not a runtime
    # override. This refusal sits before the workdir preflight and before any
    # display/compositor start, so no game PID can exist.
    if args.backend == "wayland":
        print("ISO-REFUSE reason=wayland backend UNVERIFIED and always refused "
              "(TEST-ISOLATION-1-CORRECT-2 target A): no static proof on this system that "
              "kwin_wayland --virtual opens no physical seat/input devices (kwin 6.8.4 links "
              "libinput; --help describes --virtual only as 'Render to a virtual framebuffer'). "
              "The CORRECT-1 opt-in flag was removed; no CLI/env/config override exists. Future "
              "enablement requires a new captain-approved card with static proof.", flush=True)
        sys.exit(2)

    workdir = Path(args.workdir).resolve()
    log_path = Path(args.log).resolve() if args.log else workdir / "isolation-run.log"

    # ---- fail-closed preflight ----
    if not workdir.is_dir():
        print(f"ISO-REFUSE reason=workdir {workdir} is not a directory", flush=True)
        sys.exit(2)
    if workdir == REPO_ROOT or REPO_ROOT in workdir.parents:
        print(f"ISO-REFUSE reason=workdir {workdir} is inside the repository {REPO_ROOT}", flush=True)
        sys.exit(2)
    if (workdir / "schleswig.sav").exists():
        print(f"ISO-REFUSE reason=workdir {workdir} contains schleswig.sav (captain save protection)", flush=True)
        sys.exit(2)

    log(f"ISO-PREFLIGHT backend={args.backend} workdir={workdir} cmd={' '.join(cmd)}")
    flush_log(log_path)

    # ---- private display, marker, launch, wait — all under try/finally so NO
    # exit path (refusal, exception, crash) can leak a display process or the
    # private runtime dir ----
    global current_rt
    try:
        if args.backend == "x11":
            display_id, disp_pid, rt = start_private_x11(args, log_path)
        else:
            display_id, disp_pid, rt = start_private_wayland(args, log_path)
        current_rt = rt

        # Per-run unguessable identity token (TEST-ISOLATION-1-CORRECT-2 target B).
        # Replaces the old existence-only marker: the token file is created only
        # AFTER the display was created+verified, lives in the runner-owned
        # private 0700 runtime dir with 0600 perms, is passed to the child via
        # SCHLESWIG_TEST_TOKEN, and is validated BY CONTENT by both the runner
        # (read-back comparison below, before the game PID exists) and the
        # in-game guard (IsoGuardOK% compares the file content against the
        # runner-issued identity vars and checks the runner PID is still alive,
        # refusing missing/empty/stale/forged/incorrect tokens). The token value
        # is NEVER written to any log — only the file path is logged.
        token = secrets.token_hex(32)   # 64 hex chars, unguessable per run
        marker = Path(rt) / "schleswig-iso-ok"
        marker_content = (f"token={token} backend={args.backend} display={display_id} "
                          f"runner={os.getpid()} display_pid={disp_pid}\n")
        marker.write_text(marker_content)
        os.chmod(marker, 0o600)
        # Runner-side content validation: read back and compare exactly. Any
        # mismatch refuses BEFORE the game PID exists.
        try:
            readback = marker.read_text()
        except OSError as e:
            refuse(f"cannot read back identity token file {marker}: {e}", log_path, code=3)
        if readback != marker_content:
            refuse(f"identity token file {marker} content mismatch after write "
                   "(refusing before game launch)", log_path, code=3)
        log(f"ISO-MARKER {marker} (per-run content-validated identity token; token value never logged)")

        # ---- child environment: scrubbed, private endpoint only, runner identity ----
        child_env = scrubbed_env()
        child_env["XDG_RUNTIME_DIR"] = rt
        child_env["SDL_AUDIODRIVER"] = "dummy"          # best-effort audio isolation
        child_env["SCHLESWIG_TEST_ISOLATION"] = "1"
        child_env["SCHLESWIG_TEST_BACKEND"] = args.backend
        child_env["SCHLESWIG_TEST_DISPLAY"] = display_id
        child_env["SCHLESWIG_TEST_TOKEN"] = token   # per-run identity token (CORRECT-2 target B)
        # GLFW (this QB64-PE build has both Wayland and X11 compiled in) prefers
        # Wayland when XDG_SESSION_TYPE=wayland and WAYLAND_DISPLAY is set, and
        # otherwise tries Wayland before X11 — set the session type explicitly so
        # the platform choice is deterministic and matches the private backend.
        child_env["XDG_SESSION_TYPE"] = "x11" if args.backend == "x11" else "wayland"
        if args.backend == "x11":
            child_env["DISPLAY"] = display_id           # WAYLAND_DISPLAY stays unset
        else:
            child_env["WAYLAND_DISPLAY"] = display_id   # DISPLAY stays unset

        # ---- launch ----
        try:
            game = subprocess.Popen(cmd, cwd=workdir, env=child_env, start_new_session=True)
        except OSError as e:
            refuse(f"failed to launch command: {e}", log_path, code=3)
        started_pgroups.append(game.pid)
        log(f"ISO-RUN runner_pid={os.getpid()} backend={args.backend} "
            f"display={display_id} display_pid={disp_pid} game_pid={game.pid} "
            f"rt={rt} cmd={' '.join(cmd)}")
        flush_log(log_path)

        rc = game.wait()
        log(f"ISO-EXIT game_pid={game.pid} rc={rc}")
        flush_log(log_path)
        sys.exit(rc if rc >= 0 else 1)
    except SystemExit:
        raise
    except Exception as e:
        log(f"ISO-REFUSE reason=internal error: {e!r}")
        flush_log(log_path)
        sys.exit(3)
    finally:
        cleanup()


if __name__ == "__main__":
    main()
