#!/usr/bin/env python3
"""What has happened to a disk image next to whose partitions Aevum was installed (run.sh). Only reads.

    written.py <image before> <image now> [--same] [--log <file>] [--sector 4096]

Every bit outside of the largest free space and the two copies of the partition table has to be what it was, and
every old entry of the table too. --same: also the table itself (the installation failed and was taken back).
--log: every write the machine made, in order (blklogwrites of QEMU). None of them may touch anything else, not even
with the same content; and wherever the power goes, a good copy of the table with all of the old partitions is left.
"""
import itertools, os, struct, sys, zlib

MIB = 1 << 20
args = sys.argv[1:]
def option(name, value=True):
    if name not in args: return None
    at = args.index(name); args.pop(at)
    return args.pop(at) if value else True
log, sector, same = option("--log"), int(option("--sector") or 512), option("--same", False)
before, now = (os.open(path, os.O_RDONLY) for path in args)
size = os.fstat(before).st_size
failed = False
def tell(good, text):
    global failed
    failed |= not good
    print(("OK    " if good else "FAIL  ") + text)

def copy(read, lba):
    """The entries of the copy of the table with its header there, or None."""
    h = read(lba * sector, sector)
    length, crc = struct.unpack_from("<II", h, 12)
    if h[:8] != b"EFI PART" or not 92 <= length <= sector or struct.unpack_from("<Q", h, 24)[0] != lba: return None
    if zlib.crc32(h[:16] + bytes(4) + h[20:length]) != crc: return None
    at, count, each, sums = struct.unpack_from("<QIII", h, 72)
    entries = read(at * sector, count * each)
    if zlib.crc32(entries) != sums: return None
    first, last = struct.unpack_from("<QQ", h, 40)
    return [entries[n * each:][:each] for n in range(count)], first * sector, (last + 1) * sector
last_lba = size // sector - 1
old, first, end = copy(lambda at, n: os.pread(before, n, at), 1)
used = {n: e for n, e in enumerate(old) if any(e[:16])}
ranges = sorted((s * sector, (l + 1) * sector) for s, l in (struct.unpack_from("<QQ", e, 32) for e in used.values()))
gaps, at = [], first
for s, e in ranges + [(end, end)]:
    gaps.append((-(-at // MIB) * MIB, s // MIB * MIB)); at = max(at, e)
space = max(gaps, key=lambda g: g[1] - g[0])
tables = [(sector, first), (end, size)]
print(f"      {len(used)} old partitions, the free space is {space[0] // MIB}..{space[1] // MIB} MiB")
def within(s, e, places): return any(a <= s and e <= b for a, b in places)

# The images, but for their holes.
def data(fd):
    at = 0
    while at < size:
        try: at = os.lseek(fd, at, os.SEEK_DATA)
        except OSError: return
        stop = os.lseek(fd, at, os.SEEK_HOLE)
        yield at // MIB, -(-stop // MIB)
        at = stop
blocks = sorted({n for fd in (before, now) for a, b in data(fd) for n in range(a, b)})
allowed = [space] + ([] if same else tables)
wrong = []
for n in blocks:
    a, b = os.pread(before, MIB, n * MIB), os.pread(now, MIB, n * MIB)
    if a == b: continue
    for piece in range(0, len(a), 512):
        if a[piece:piece + 512] != b[piece:piece + 512] and not within(n * MIB + piece, n * MIB + piece + 512, allowed):
            wrong.append(n * MIB + piece)
tell(not wrong, "not a bit has changed outside of the free space" + (", the partition table is the old one too" if same else " and the partition table")
     + (f": {len(wrong)} sectors, the first at {wrong[0]}" if wrong else ""))
copies = [copy(lambda at, n: os.pread(now, n, at), lba) for lba in (1, last_lba)]
tell(all(c and all(c[0][n] == e for n, e in used.items()) for c in copies) and copies[0] == copies[1], "both copies of the table are good, with every old entry as it was")
if not same:
    added = [e for n, e in enumerate(copies[0][0]) if any(e[:16]) and n not in used]
    tell(len(added) == 2 and all(within(s * sector, (l + 1) * sector, [space]) for s, l in (struct.unpack_from("<QQ", e, 32) for e in added)), "two new partitions, in the free space")

if log:
    f = open(log, "rb")
    head = f.read(28)
    # Empty until the first write.
    magic, _, count, unit = struct.unpack("<QQQI", head) if head else (0x6A736677736872, 1, 0, 512)
    assert magic == 0x6A736677736872
    # The two ends of the disk as they are at each moment.
    edge = MIB
    image = {0: bytearray(os.pread(before, edge, 0)), size - edge: bytearray(os.pread(before, edge, size - edge))}
    def read(at, n):
        base = 0 if at < edge else size - edge
        return bytes(image[base][at - base:][:n])
    def good():
        there = [c for c in (copy(read, 1), copy(read, last_lba)) if c]
        return bool(there) and all(c[0][n] == e for c in there for n, e in used.items())
    at, outside, writes, table_writes, moments, bad = unit, [], 0, 0, 0, 0
    lost_first = 0      # moments with only the copy at the end
    for _ in range(count):
        f.seek(at)
        where, sectors, flags, _ = struct.unpack("<QQQQ", f.read(32))
        # The last field is only for marks. A discard (4) has no data after it.
        length = 0 if flags & 4 else sectors * unit
        start, stop = where * unit, (where + sectors) * unit
        at += unit
        content = None
        if length:
            if start < edge or stop > size - edge: f.seek(at); content = f.read(length)
            at += length
        if not sectors or flags & 8: continue
        writes += 1
        if within(start, stop, [space]): continue
        # What is written around the changed sectors has to be the same: a page of memory may hold also the first sector.
        if content is None:
            outside.append((start, stop, flags)); continue
        pieces = []
        for n in range(0, len(content), sector):
            s, piece = start + n, content[n:n + sector]
            if not (s + sector <= edge or s >= size - edge) or piece == read(s, sector):
                if not (s + sector <= edge or s >= size - edge): outside.append((s, s + sector, flags))
                continue
            if not within(s, s + sector, tables): outside.append((s, s + sector, flags))
            pieces.append((s, piece))
        table_writes += bool(pieces)
        # Every combination of the sectors that reached the disk; with many, only cut in order.
        many = len(pieces) > 10
        for some in ([range(n) for n in range(len(pieces) + 1)] if many else itertools.chain.from_iterable(itertools.combinations(range(len(pieces)), n) for n in range(len(pieces) + 1))):
            keep = {base: bytearray(b) for base, b in image.items()}
            for n in some:
                s, piece = pieces[n]
                base = 0 if s < edge else size - edge
                image[base][s - base:s - base + sector] = piece
            moments += 1
            bad += not good()
            lost_first += copy(read, 1) is None
            image = keep
        for s, piece in pieces:
            base = 0 if s < edge else size - edge
            image[base][s - base:s - base + sector] = piece
    tell(not outside, f"{writes} writes, every one in the free space or the partition table" + (f"; but {len(outside)}, the first: {outside[0]}" if outside else ""))
    tell(table_writes > 0 and not bad, f"power cut at {moments} moments of {table_writes} writes of the table: the old partitions are always there" + (f"; but {bad}" if bad else ""))
    print(f"      in {lost_first} of these only the copy at the end of the disk is good")
sys.exit(failed)
