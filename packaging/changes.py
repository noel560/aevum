#!/usr/bin/env python3
"""What Arch has changed since our last release, and whether that may go out without an approval.

  changes.py <last release> <new lists> [--missing <file>] [--output <file>]

Both are folders with core.db, extra.db and multilib.db; the first one also has our aevum.db. --missing: lines
of "<our package> <library>" for libraries that Arch no longer has (packaging/libraries.sh). Prints what has
changed; --output gets the decision for the workflow:

  decision=none|small|approval    small: goes out by itself after the test
  rebuild=<packages of ours to build again>
"""
import argparse
import re
import sys
import tarfile
from pathlib import Path

ARCH = ("core", "extra", "multilib")


def packages(path):
    """name -> fields of the package list, each a list of lines."""
    found = {}
    with tarfile.open(path) as archive:
        for member in archive:
            if member.name.rsplit("/", 1)[-1] != "desc":
                continue
            fields, field = {}, None
            for line in archive.extractfile(member).read().decode().splitlines():
                if re.fullmatch(r"%[A-Z0-9]+%", line):
                    field = fields.setdefault(line.strip("%"), [])
                elif line and field is not None:
                    field.append(line)
            found[fields["NAME"][0]] = fields
    return found


def arch(folder):
    return {f"{repository}/{name}": fields for repository in ARCH for name, fields in packages(folder / f"{repository}.db").items()}


def version(fields):
    return fields["VERSION"][0]


def by_name(lists):
    """The first repository having it, as pacman chooses."""
    found = {}
    for key, fields in lists.items():
        found.setdefault(key.split("/", 1)[1], fields)
    return found


def needs_approval(name, fields):
    """KWin, Qt and Plasma: what the look and the start of the desktop depend on."""
    return name.startswith("qt6-") or name in ("kwin", "kdecoration") or "plasma" in fields.get("GROUPS", [])


def satisfied(wanted, have):
    """name=version, where the version may be without the packager's number."""
    return have == wanted or ("-" not in wanted and have.rsplit("-", 1)[0].split(":")[-1] == wanted.split(":")[-1])


def rebuilds(ours, new, old, missing):
    """our package -> why it has to be built again."""
    reasons = {}
    for name, fields in ours.items():
        for dependency in fields.get("DEPENDS", []):
            wanted, exact, number = dependency.partition("=")
            if not exact or wanted[-1:] in "<>" or wanted in ours or wanted not in new:
                continue
            if not satisfied(number, version(new[wanted])):
                reasons.setdefault(name, []).append(f"{wanted} {number} → {version(new[wanted])}")
    # Ours stands in for Arch's, so a new one there would otherwise never get to the machines.
    if "quickshell" in ours and "quickshell" in new and version(new["quickshell"]) != version(old.get("quickshell", new["quickshell"])):
        reasons.setdefault("quickshell", []).append(f"Arch: {version(new['quickshell'])}")
    for name, library in missing:
        reasons.setdefault(name, []).append(f"{library}: nincs már ilyen könyvtár")
    return reasons


def decide(old_lists, new_lists, ours, missing=()):
    old, new = by_name(old_lists), by_name(new_lists)
    newest = lambda lists: max((int(f["BUILDDATE"][0]) for f in lists.values()), default=0)
    if newest(new_lists) < newest(old_lists):
        return "none", {}, ["Az Arch tükre régebbi listát adott, mint ami már kint van."]
    changed = {k for k in old_lists.keys() | new_lists.keys() if k not in old_lists or k not in new_lists
               or version(old_lists[k]) != version(new_lists[k])
               # Rebuilt under the same version: pacman would find another checksum.
               or old_lists[k].get("SHA256SUM") != new_lists[k].get("SHA256SUM")}
    reasons = rebuilds(ours, new, old, missing)
    if not changed and not reasons:
        return "none", {}, ["Az Archban nem változott semmi."]
    important = []
    for key in sorted(changed):
        name = key.split("/", 1)[1]
        if needs_approval(name, new_lists.get(key) or old_lists[key]):
            before = version(old_lists[key]) if key in old_lists else "nem volt"
            after = version(new_lists[key]) if key in new_lists else "megszűnt"
            important.append(f"- `{name}` {before} → {after}")
    lines = [f"Változott csomagok az Archban: {len(changed)}"]
    if important:
        lines += ["", "**KWin, Qt, Plasma:**", *important]
    if reasons:
        lines += ["", "**Újra kell fordítani:**", *(f"- `{name}` ({', '.join(why)})" for name, why in sorted(reasons.items()))]
    return "approval" if important or reasons else "small", reasons, lines


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("last", type=Path)
    parser.add_argument("lists", type=Path)
    parser.add_argument("--missing", type=Path)
    parser.add_argument("--output", type=Path)
    options = parser.parse_args()
    missing = [tuple(line.split()) for line in options.missing.read_text().splitlines() if line.strip()] if options.missing else []
    decision, reasons, lines = decide(arch(options.last), arch(options.lists), packages(options.last / "aevum.db"), missing)
    print("\n".join(lines))
    if options.output:
        with options.output.open("a") as output:
            output.write(f"decision={decision}\nrebuild={' '.join(sorted(reasons))}\n")


if __name__ == "__main__":
    sys.exit(main())
