#!/usr/bin/env python3
"""tools/run_isolated.py — fail-closed isolated runner for ALL automated Schleswig executions.

TEST-ISOLATION-1 (captain card). Every automated selftest / replay / audit / probe
run MUST go through this runner. The runner refuses to launch the game unless it
has created and verified a PRIVATE display itself:

  --backend x11     private Xvfb server on a runner-selected display (1920x1080,
                    started with -extension RANDR so GLFW sees the true screen size)
  --backend wayland private headless kwin_wayland --virtual compositor with its own
                    XDG_RUNTIME_DIR (mode 0700) and socket. UNVERIFIED
                    (TEST-ISOLATION-1-CORRECT-1 target D): no on-system proof that
                    --virtual opens no physical seat/input devices — refused unless
                    --allow-wayland-unverified is passed as an explicit captain
                    decision.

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

Every run logs runner PID, game PID, display/compositor PID, backend and the
private socket/display path to stdout and to <workdir>/isolation-run.log.
Cleanup kills ONLY the process groups this runner started (game, compositor,
Xvfb), including on failure. No broad pkill-style matching anywhere.
"""

import argparse
import os
import shutil
import signal
import stat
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
    """Start a private headless kwin_wayland --virtual, verify it, return (socket, pid, rt)."""
    global current_rt
    compositor = args.compositor or shutil.which("kwin_wayland")
    if not compositor or not Path(compositor).exists():
        refuse("kwin_wayland not found (pass --compositor PATH)", log_path)
    dbus_run = args.dbus_run or shutil.which("dbus-run-session")
    if not dbus_run or not Path(dbus_run).exists():
        refuse("dbus-run-session not found (pass --dbus-run PATH)", log_path)

    rt = tempfile.mkdtemp(prefix="schleswig-iso-")
    os.chmod(rt, 0o700)
    current_rt = rt   # so cleanup() removes it even if verification refuses below
    if os.path.realpath(rt) == CAPTAIN_RUNTIME_DIR:
        refuse("private runtime dir resolved to the captain's XDG_RUNTIME_DIR", log_path)
    sock_name = f"schleswig-iso-{os.getpid()}"
    if sock_name in CAPTAIN_WAYLAND_SOCKETS:
        refuse(f"refusing captain wayland socket {sock_name}", log_path)

    kwin_log = open(Path(args.workdir) / "kwin.log", "wb")
    env = scrubbed_env()
    env["XDG_RUNTIME_DIR"] = rt
    cmd = [dbus_run, "--", compositor, "--virtual",
           "--width", "1920", "--height", "1080",
           "--no-lockscreen", "--xwayland", "--socket", sock_name]
    proc = subprocess.Popen(cmd, env=env, stdout=kwin_log, stderr=subprocess.STDOUT,
                            start_new_session=True)
    started_pgroups.append(proc.pid)
    log(f"ISO-START wayland compositor pid={proc.pid} socket={sock_name} rt={rt} cmd={' '.join(cmd)}")

    sock = Path(rt) / sock_name
    wait_for(lambda: sock.exists() and proc.poll() is None, 25,
             f"wayland socket {sock}", log_path)
    if proc.poll() is not None:
        refuse(f"compositor pid={proc.pid} exited early rc={proc.returncode} (see kwin.log)", log_path, code=3)

    # Socket proof: a unix socket inside the private 0700 runtime dir.
    st = os.stat(sock)
    if not stat.S_ISSOCK(st.st_mode):
        refuse(f"{sock} is not a unix socket", log_path, code=3)
    if os.path.realpath(sock.parent) != os.path.realpath(rt):
        refuse(f"socket {sock} is outside the private runtime dir {rt}", log_path, code=3)

    # Ownership + headless proof. /proc/<kwin_pid>/environ is NOT readable (kwin
    # is non-dumpable, root-only), so ownership is proven via readable sources:
    #  (a) kwin cmdline carries --virtual (headless, no physical seat) and our
    #      --socket name;
    #  (b) kwin's ppid is the dbus-run-session process this runner started;
    #  (c) the socket is a unix socket inside our private 0700 runtime dir, owned
    #      by our uid, and listed in /proc/net/unix (i.e. actually listening).
    kwin_pid = None
    children_file = Path(f"/proc/{proc.pid}/task/{proc.pid}/children")
    if children_file.exists():
        for child in children_file.read_text().split():
            cl = Path(f"/proc/{child}/cmdline")
            if cl.exists() and "kwin_wayland" in cl.read_bytes().decode(errors="replace"):
                kwin_pid = int(child)
                break
    if kwin_pid is None:
        refuse(f"no kwin_wayland child found under dbus-run-session pid={proc.pid}", log_path, code=3)
    try:
        kwin_cmdline = Path(f"/proc/{kwin_pid}/cmdline").read_bytes().decode().replace("\0", " ")
    except OSError as e:
        refuse(f"cannot read /proc/{kwin_pid}/cmdline: {e}", log_path, code=3)
    if "--virtual" not in kwin_cmdline:
        refuse(f"compositor pid={kwin_pid} lacks --virtual (not proven headless)", log_path, code=3)
    if sock_name not in kwin_cmdline:
        refuse(f"compositor pid={kwin_pid} cmdline does not name our socket {sock_name}", log_path, code=3)
    try:
        ppid = int(Path(f"/proc/{kwin_pid}/stat").read_text().split()[3])
    except (OSError, IndexError, ValueError) as e:
        refuse(f"cannot read /proc/{kwin_pid}/stat: {e}", log_path, code=3)
    if ppid != proc.pid:
        refuse(f"compositor pid={kwin_pid} ppid={ppid} != our dbus-run-session pid={proc.pid} (not owned by this run)", log_path, code=3)
    try:
        st = os.stat(sock)
    except OSError as e:
        refuse(f"cannot stat socket {sock}: {e}", log_path, code=3)
    if st.st_uid != os.getuid():
        refuse(f"socket {sock} owned by uid={st.st_uid}, not our uid={os.getuid()}", log_path, code=3)
    try:
        listening = any(line.rstrip().endswith(str(sock))
                        for line in Path("/proc/net/unix").read_text().splitlines())
    except OSError as e:
        refuse(f"cannot read /proc/net/unix: {e}", log_path, code=3)
    if not listening:
        refuse(f"socket {sock} not listed in /proc/net/unix (not listening)", log_path, code=3)
    log(f"ISO-VERIFY wayland ownership+headless ok kwin_pid={kwin_pid} ppid={ppid} socket={sock} rt={rt} cmdline='{kwin_cmdline.strip()}'")
    return sock_name, kwin_pid, rt


def main():
    ap = argparse.ArgumentParser(description="Fail-closed isolated runner for automated Schleswig runs (TEST-ISOLATION-1).")
    ap.add_argument("--backend", choices=["x11", "wayland"], required=True)
    ap.add_argument("--workdir", required=True, help="disposable copy outside the repo, no schleswig.sav")
    ap.add_argument("--display", type=int, default=None, help="x11: private display number (default: auto-scan 100+)")
    ap.add_argument("--xvfb", default=None, help="x11: Xvfb binary path override")
    ap.add_argument("--compositor", default=None, help="wayland: compositor binary path override")
    ap.add_argument("--dbus-run", default=None, help="wayland: dbus-run-session binary path override")
    ap.add_argument("--allow-wayland-unverified", action="store_true",
        help="wayland: explicit opt-in despite UNVERIFIED headless/input isolation "
             "(TEST-ISOLATION-1-CORRECT-1 target D: no on-system code or docs prove "
             "that kwin_wayland --virtual opens no physical seat/input devices; "
             "captain decision required)")
    ap.add_argument("--log", default=None, help="log file (default <workdir>/isolation-run.log)")
    ap.add_argument("cmd", nargs=argparse.REMAINDER, help="command after --")
    args = ap.parse_args()

    cmd = args.cmd
    if cmd and cmd[0] == "--":
        cmd = cmd[1:]
    if not cmd:
        print("ISO-REFUSE reason=empty command (usage: ... -- <command...>)", flush=True)
        sys.exit(2)

    # TEST-ISOLATION-1-CORRECT-1 target D: the wayland backend is UNVERIFIED.
    # Statically, on this system (kwin 6.8.4), nothing proves that
    # kwin_wayland --virtual opens no physical seat / input devices: --help
    # describes --virtual only as "Render to a virtual framebuffer" (an output
    # statement), kwin_wayland links libinput.so.10, and no kwin source or docs
    # are installed. The flag name alone is not proof. Fail closed unless the
    # captain explicitly opts in after reviewing the CORRECT-1 report.
    if args.backend == "wayland" and not args.allow_wayland_unverified:
        print("ISO-REFUSE reason=wayland backend UNVERIFIED (TEST-ISOLATION-1-CORRECT-1 target D): "
              "no static proof on this system that kwin_wayland --virtual opens no physical "
              "seat/input devices (kwin 6.8.4 links libinput; --help describes --virtual only as "
              "'Render to a virtual framebuffer'). Refusing to launch. Re-run with "
              "--allow-wayland-unverified only after an explicit captain decision.", flush=True)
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

        # Isolation marker: a REGULAR file the in-game guard (IsoGuardOK%) checks
        # with _FileExists (libqb requires S_ISREG, so unix sockets themselves
        # cannot be checked from BASIC — /proc/net/unix reading is also unusable
        # because EOF() is immediately true on procfs files with st_size=0,
        # probe-verified). Written only AFTER the display was created+verified.
        marker = Path(rt) / "schleswig-iso-ok"
        marker.write_text(f"backend={args.backend} display={display_id} "
                          f"display_pid={disp_pid} runner={os.getpid()}\n")
        os.chmod(marker, 0o600)
        log(f"ISO-MARKER {marker}")

        # ---- child environment: scrubbed, private endpoint only, runner identity ----
        child_env = scrubbed_env()
        child_env["XDG_RUNTIME_DIR"] = rt
        child_env["SDL_AUDIODRIVER"] = "dummy"          # best-effort audio isolation
        child_env["SCHLESWIG_TEST_ISOLATION"] = "1"
        child_env["SCHLESWIG_TEST_BACKEND"] = args.backend
        child_env["SCHLESWIG_TEST_DISPLAY"] = display_id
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
