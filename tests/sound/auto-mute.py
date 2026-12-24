"""The helper of the rear jack (tools/auto-mute) on a real card that has no Auto-Mute setting: the controls
are added to it for the test, and removed after it. Nothing else of the card changes.
    tests/sound/auto-mute.py [number of the card]          needs tools/target/release/aevum-auto-mute"""
import ctypes, pathlib, subprocess, sys

card = sys.argv[1] if len(sys.argv) > 1 else "0"
helper = pathlib.Path(__file__).resolve().parents[2] / "tools/target/release/aevum-auto-mute"
a = ctypes.CDLL("libasound.so.2")
a.snd_strerror.restype = a.snd_ctl_elem_list_get_name.restype = ctypes.c_char_p
CARD, MIXER = 0, 2
SETTING = "Auto-Mute Mode"


def ok(result):
    if result < 0:
        raise OSError(a.snd_strerror(result).decode())
    return result


def new(kind):
    pointer = ctypes.c_void_p()
    ok(getattr(a, f"snd_ctl_elem_{kind}_malloc")(ctypes.byref(pointer)))
    return pointer


ctl = ctypes.c_void_p()
ok(a.snd_ctl_open(ctypes.byref(ctl), f"hw:{card}".encode(), 0))


def names():
    listing = new("list")
    ok(a.snd_ctl_elem_list(ctl, listing))
    ok(a.snd_ctl_elem_list_alloc_space(listing, a.snd_ctl_elem_list_get_count(listing)))
    ok(a.snd_ctl_elem_list(ctl, listing))
    return [a.snd_ctl_elem_list_get_name(listing, i).decode() for i in range(a.snd_ctl_elem_list_get_used(listing))]


def ident(interface, name):
    i = new("id")
    a.snd_ctl_elem_id_set_interface(i, interface)
    a.snd_ctl_elem_id_set_name(i, name.encode())
    return i


def setting(value=None):
    v = new("value")
    a.snd_ctl_elem_value_set_id(v, ident(MIXER, SETTING))
    ok(a.snd_ctl_elem_read(ctl, v))
    if value is None:
        return a.snd_ctl_elem_value_get_enumerated(v, 0)
    a.snd_ctl_elem_value_set_enumerated(v, 0, value)
    ok(a.snd_ctl_elem_write(ctl, v))


def run(title, choices, others, before, after):
    made = []
    try:
        labels = (ctypes.c_char_p * len(choices))(*(c.encode() for c in choices))
        ok(a.snd_ctl_elem_add_enumerated(ctl, ident(MIXER, SETTING), 1, len(choices), labels))
        made.append((MIXER, SETTING))
        for interface, name in others:
            ok(a.snd_ctl_elem_add_boolean(ctl, ident(interface, name), 1))
            made.append((interface, name))
        setting(before)
        # A new control belongs to the program that made it, no other may write it.
        ok(a.snd_ctl_elem_unlock(ctl, ident(MIXER, SETTING)))
        done = subprocess.run([helper, card], capture_output=True, text=True)
        got = setting()
        good = done.returncode == 0 and got == after and bool(done.stdout) == (before != after)
        print("ok  " if good else "FAIL", title, "->", choices[got], "|", (done.stdout + done.stderr).strip())
        return good
    finally:
        for interface, name in made:
            ok(a.snd_ctl_elem_remove(ctl, ident(interface, name)))


first = names()
if SETTING in first:
    sys.exit("This card has the setting itself, not touched.")
three, two = ["Disabled", "Speaker Only", "Line Out+Speaker"], ["Disabled", "Enabled"]
jack, speaker = (CARD, "Line Out Jack"), (MIXER, "Speaker Playback Switch")
results = [
    run("three choices", three, [jack, speaker], 2, 1),
    run("three choices, switched off by the user", three, [jack], 0, 0),
    run("two choices, line output", two, [jack], 1, 0),
    run("two choices, laptop", two, [speaker], 1, 1),
]
if names() != first:
    sys.exit("The controls of the card are not what they were.")
sys.exit(not all(results))
