#!/usr/bin/python3
"""Runs QEMU and does the steps on stdin, one in a line. Used by run.sh.

    machine.py <folder for pictures> <file of the serial port> <seconds at most> -- <qemu> <arguments>...

    drawn [n]         waits until the screen has at least n colors (300: the menu with its look)
    say <text>        waits until the text is on the serial port (again: only what came since the last one)
    key <name>...     presses keys, as QEMU calls them
    type <text>       types it on a US keyboard, and Enter
    sleep <seconds>   shot <name>   picture into <folder>/<name>.ppm
    resets <n>        fails if the machine did not restart exactly this many times so far
    freeze            stops the machine at once, like a power cut
Prints nothing if all went well; without "freeze" the machine has to switch itself off.
"""
import json, os, socket, subprocess, sys, time

folder, serial, limit = sys.argv[1], sys.argv[2], time.time() + int(sys.argv[3])
command = sys.argv[sys.argv.index("--") + 1:]
address = os.path.join(folder, "qmp")
for old in (address, serial):
    if os.path.exists(old):
        os.unlink(old)
qemu = subprocess.Popen(command + ["-qmp", "unix:%s,server=on,wait=off" % address, "-serial", "file:" + serial])
resets = 0


def fail(why):
    qmp and picture("failed")
    qemu.kill()
    qemu.wait()
    print("  " + why)
    sys.exit(1)


def connect():
    while time.time() < limit and qemu.poll() is None:
        s = socket.socket(socket.AF_UNIX)
        try:
            s.connect(address)
            return s
        except OSError:
            time.sleep(0.2)
    print("  QEMU does not start")
    sys.exit(1)


qmp = None
qmp = connect()
stream = qmp.makefile("rw")


def ask(what, **arguments):
    """Sends a command; the events read meanwhile are counted. None: the machine is off."""
    global resets
    try:
        stream.write(json.dumps({"execute": what, "arguments": arguments}) + "\n")
        stream.flush()
        for line in stream:
            answer = json.loads(line)
            # The firmware's own first reset is by the host.
            if answer.get("event") == "RESET" and answer["data"].get("guest"):
                resets += 1
            if "return" in answer or "error" in answer:
                return answer
    except (OSError, ValueError):
        pass
    return None


def picture(name):
    path = os.path.join(folder, name + ".ppm")
    ask("screendump", filename=path)
    return path


def colors(path):
    data = open(path, "rb").read()
    return len({data[i:i + 3] for i in range(20, len(data) - 3, 3 * 97)})


stream.readline()
ask("qmp_capabilities")
seen = 0
for step in sys.stdin:
    word, _, rest = step.strip().partition(" ")
    if not word or word.startswith("#"):
        continue
    if word == "drawn":
        while colors(picture("now")) < int(rest or 300):
            if time.time() > limit or qemu.poll() is not None:
                fail("nothing is drawn")
            time.sleep(0.3)
        time.sleep(0.5)
    elif word == "say":
        while True:
            text = open(serial, "rb").read() if os.path.exists(serial) else b""
            at = text.find(rest.encode(), seen)
            if at >= 0:
                seen = at + len(rest.encode())
                break
            if time.time() > limit or qemu.poll() is not None:
                fail("not on the serial port: " + rest)
            time.sleep(0.3)
    elif word == "key":
        for key in rest.split():
            ask("send-key", keys=[{"type": "qcode", "data": key}])
            time.sleep(0.5)
    elif word == "type":
        names = {" ": "spc", "/": "slash", ".": "dot", "-": "minus", "=": "equal", ",": "comma", "$": "shift 4", "_": "shift minus",
                 "(": "shift 9", ")": "shift 0"}
        for key in [names.get(c, c) for c in rest] + ["ret"]:
            ask("send-key", keys=[{"type": "qcode", "data": k} for k in key.split()])
            time.sleep(0.25)
    elif word == "sleep":
        time.sleep(float(rest))
    elif word == "shot":
        picture(rest)
    elif word == "resets":
        ask("query-status")
        if resets != int(rest):
            fail("restarts: %d, not %s" % (resets, rest))
    elif word == "freeze":
        qemu.kill()
        qemu.wait()
        sys.exit(0)
    else:
        fail("unknown step: " + step)
while qemu.poll() is None:
    if time.time() > limit:
        fail("the machine did not switch itself off")
    ask("query-status")
    time.sleep(0.3)
