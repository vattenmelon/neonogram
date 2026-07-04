#!/usr/bin/env python3
"""Interactive VICE test driver: injects keys / takes screenshots
via the remote text monitor (port 6510).

Usage: drive.py [plan]   where plan = full | persist
"""
import socket, subprocess, sys, time, os

D64 = "build/neonogram.d64"

def mon(cmds, timeout=5.0):
    out = b""
    s = socket.create_connection(("127.0.0.1", 6510), timeout=timeout)
    s.settimeout(0.6)
    try:
        for c in cmds:
            s.sendall((c + "\n").encode())
            time.sleep(0.25)
            try:
                while True:
                    d = s.recv(4096)
                    if not d:
                        break
                    out += d
            except socket.timeout:
                pass
        s.sendall(b"x\n")
        time.sleep(0.1)
    finally:
        s.close()
    return out.decode(errors="replace")

def run_plan(plan, warp=True):
    os.makedirs("tmp", exist_ok=True)
    args = ["x64sc", "-default", "-remotemonitor",
            "-logfile", os.path.abspath("tmp/vice.log"),
            "-autostart", os.path.abspath(D64)]
    if warp:
        args.insert(1, "-warp")
    proc = subprocess.Popen(
        args,
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        for delay, act, arg in plan:
            if delay:
                time.sleep(delay)
            if act == "key":
                mon([f'keybuf "{arg}"'])
                print(f"keys: {arg!r}")
            elif act == "shot":
                path = os.path.abspath(f"tmp/{arg}.png")
                mon([f'screenshot "{path}" 2'])
                print(f"shot: tmp/{arg}.png")
        mon(["quit"])
        time.sleep(1.0)
    finally:
        if proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(3)
            except subprocess.TimeoutExpired:
                proc.kill()

FULL = [
    (12.0, None, None),            # boot + autostart
    (0, "shot", "t1_title"),
    (0, "key", " "),               # start
    (4.0, "shot", "t2_level1"),
    (0, "key", "@"),               # auto-solve level 1
    (0.7, "shot", "t3_tally"),     # bonus tally screen
    (2.5, "shot", "t4_level2"),    # tally auto-advances
    (0, "key", "@"),               # auto-solve level 2 (score ~500)
    (3.0, "shot", "t5_level3"),
    (0, "key", "*"),               # drain timer to 6s
    (0.8, "shot", "t6_lowtime"),
    (3.5, "shot", "t7_entry"),     # game over + entry UI
    (0, "key", "zap"),             # initials
    (1.0, "shot", "t8_entered"),
    (3.0, "shot", "t9_title_zap"),
]

PERSIST = [
    (12.0, None, None),
    (0, "shot", "p1_title"),       # should show saved ZAP entry
]

PLAY = [  # realtime (no warp): manual play mechanics
    (15.0, None, None),
    (0, "key", " "),                    # start
    (5.0, "shot", "m1_start"),
    (0, "key", "\\x1d\\x1d\\x11 "),    # right,right,down,fill
    (1.5, "shot", "m2_fill"),
    (0, "key", "\\x1dx"),               # right, mark
    (1.5, "shot", "m3_mark"),
    (0, "key", "s"),                    # pulse scan
    (1.2, "shot", "m4_scan"),
    (4.0, "shot", "m5_decay"),          # ghost gone
    (0, "key", "q"),                    # quit run
    (2.0, "shot", "m6_abort"),
]

if __name__ == "__main__":
    which = sys.argv[1] if len(sys.argv) > 1 else "full"
    plans = {"full": (FULL, True), "persist": (PERSIST, True),
             "play": (PLAY, False)}
    plan, warp = plans[which]
    run_plan(plan, warp)
