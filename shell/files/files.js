.pragma library
// Pure functions of the Files app: paths, sorting and the drives from lsblk.
// Tests: qmltestrunner -input shell/files/tst_files.qml

// Icon theme lookups by name, shared by every icon of the window (FileIcon.qml).
var iconCache = {}
// $XDG_RUNTIME_DIR, set by the window: the folder of kio-fuse is in it (remoteOf).
var runtime = ""


function nameOf(path) {
    return path === "/" ? "/" : path.slice(path.lastIndexOf("/") + 1)
}
function parentOf(path) {
    if (!path || path === "/")
        return ""
    return path.slice(0, path.lastIndexOf("/")) || "/"
}
function join(dir, name) {
    return (dir === "/" ? "" : dir) + "/" + name
}
// Whether path is folder or inside it.
function within(path, folder) {
    return path === folder || path.startsWith(folder === "/" ? "/" : folder + "/")
}

// The name without its extension, as the helper splits it (ops.rs split_name): "photo.jpg" →
// "photo", "backup.tar.gz" → "backup"; folders and ".bashrc" keep their whole name.
function stemOf(name, folder) {
    if (folder)
        return name
    const dot = name.lastIndexOf(".")
    if (dot <= 0)
        return name
    const stem = name.slice(0, dot)
    return stem.endsWith(".tar") && stem.length > 4 ? stem.slice(0, -4) : stem
}

// What "Extract here" and a double click unpack (the helper's unpack.rs: libarchive's ZIP and
// tar, with the compressions it reads itself).
var unpackable = [
    "application/zip", "application/x-tar", "application/x-gtar", "application/x-ustar",
    "application/x-compressed-tar", "application/x-bzip-compressed-tar", "application/x-bzip2-compressed-tar",
    "application/x-xz-compressed-tar", "application/x-lzma-compressed-tar", "application/x-lzip-compressed-tar",
    "application/x-zstd-compressed-tar", "application/x-lz4-compressed-tar", "application/x-tarz"
]
function canUnpack(entry) {
    return !!entry && !entry.d && unpackable.indexOf(entry.t) !== -1
}

// file:// URIs of the clipboard (text/uri-list). Every byte outside the plain ones is
// %-encoded, as other programs expect.
function toUri(path) {
    return "file://" + encodeURI(path).replace(/[?#]/g, c => "%" + c.charCodeAt(0).toString(16).toUpperCase())
}
// The local path of a file:// URI; "" for anything else (or a broken one).
function fromUri(uri) {
    const match = /^file:\/\/(localhost)?(\/.*)$/.exec(String(uri).trim())
    if (!match)
        return ""
    try {
        return decodeURIComponent(match[2])
    } catch (e) {
        return ""
    }
}

// Lower case without accents, for comparing what is typed.
function fold(text) {
    return String(text || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "")
}

// "kép 2" before "kép 10": runs of digits compare as numbers, the rest by the locale.
function compareNames(a, b) {
    const x = String(a).match(/\d+|\D+/g) || []
    const y = String(b).match(/\d+|\D+/g) || []
    for (let i = 0; i < Math.min(x.length, y.length); i++) {
        const p = x[i], q = y[i]
        if (/^\d/.test(p) && /^\d/.test(q)) {
            const u = p.replace(/^0+/, ""), v = q.replace(/^0+/, "")
            if (u.length !== v.length)
                return u.length - v.length
            if (u !== v)
                return u < v ? -1 : 1
        } else {
            // Case only decides when nothing else does.
            const c = p.toLowerCase().localeCompare(q.toLowerCase())
            if (c)
                return c
        }
    }
    return x.length - y.length || String(a).localeCompare(String(b))
}

// key: "name", "modified", "kind" or "size". Folders always come first; ties go by name.
// The newest first and the largest first when not ascending… as people expect: ascending
// means A to Z, oldest to newest, smallest to largest.
function sorted(entries, key, ascending) {
    const sign = ascending ? 1 : -1
    const value = {
        modified: e => e.del ? Date.parse(e.del) || 0 : e.m,
        kind: e => e.k,
        size: e => e.d ? (e.c ?? 0) : e.s
    }[key]
    return entries.slice().sort((a, b) => {
        if (a.d !== b.d)
            return a.d ? -1 : 1
        let c = 0
        if (key === "kind")
            c = String(a.k).localeCompare(String(b.k))
        else if (value)
            c = value(a) - value(b)
        if (!c)
            c = compareNames(a.n, b.n)
        return c * sign
    })
}

// File systems that hold files of the user.
const skippedTypes = ["swap", "LVM2_member", "linux_raid_member", "squashfs", "erofs", "zfs_member"]
const skippedParts = ["EFI System", "BIOS boot", "Microsoft reserved", "Windows recovery environment", "Linux swap"]
// Encrypted containers: shown locked, or as what is inside once unlocked.
const encryptedTypes = ["crypto_LUKS", "BitLocker"]
// Parts of the system itself, not drives of their own.
const systemMounts = ["/boot", "/efi", "/boot/efi", "/home", "/var", "/usr", "/opt", "/srv", "/tmp", "[SWAP]"]

// The drives of `lsblk -J -b -o NAME,PATH,PKNAME,LABEL,PARTLABEL,MODEL,SIZE,FSTYPE,FSSIZE,FSAVAIL,
// MOUNTPOINTS,RM,HOTPLUG,TYPE,PARTTYPENAME,UUID`: the system drive first, then the others.
// Each: { device, disk, label, model, size, mount ("" when not mounted), system, removable,
// free, total, locked, encryption, container, uuid } (free and total only when mounted; uuid of
// the encrypted container, for its saved password). An encrypted drive is
// one entry: while locked the container itself (locked: true, "BitLocker" in encryption), once
// unlocked what is in it, with the container to lock again when it is removed.
function drives(data) {
    const found = []
    const visit = (node, disk, container) => {
        const top = disk ?? node
        const mounts = (node.mountpoints || []).filter(m => m)
        // A disk image set up with udisksctl loop-setup comes off like a stick.
        const removable = !!(top.rm || top.hotplug || node.rm || node.hotplug || top.type === "loop")
        const kind = node.type
        const children = node.children || []
        if (encryptedTypes.indexOf(node.fstype) !== -1) {
            // Unlocked: what is inside stands for it (nothing, if that is swap or the system).
            if (children.length) {
                for (const child of children)
                    visit(child, top, node)
            } else if (kind === "part" || kind === "disk" || kind === "loop") {
                found.push({
                    device: node.path,
                    disk: top.path,
                    label: node.label || node.partlabel || "",
                    model: (top.model || "").trim(),
                    size: Number(node.size) || 0,
                    mount: "",
                    system: false,
                    removable: removable,
                    free: 0,
                    total: 0,
                    locked: true,
                    encryption: node.fstype === "BitLocker" ? "BitLocker" : "LUKS",
                    container: "",
                    uuid: node.uuid || ""
                })
            }
            return
        }
        const usable = node.fstype && skippedTypes.indexOf(node.fstype) === -1
            && skippedParts.indexOf(node.parttypename) === -1
            && (kind === "part" || kind === "disk" || kind === "crypt" || kind === "rom"
                || (kind === "loop" && mounts.some(m => /^\/(run\/media|media)\//.test(m))))
        const partOfSystem = mounts.indexOf("/") === -1
            && mounts.some(m => systemMounts.indexOf(m) !== -1 || m.startsWith("/var/") || m.startsWith("/usr/"))
        if (usable && !partOfSystem) {
            const mount = mounts.indexOf("/") !== -1 ? "/"
                : mounts.find(m => /^\/(run\/media|media|mnt)\//.test(m)) ?? mounts[0] ?? ""
            found.push({
                device: node.path,
                disk: top.path,
                label: node.label || node.partlabel || (container ? container.label || container.partlabel || "" : ""),
                model: (top.model || "").trim(),
                size: Number(node.size) || 0,
                mount: mount,
                system: mount === "/",
                removable: removable,
                free: mount ? Number(node.fsavail) || 0 : 0,
                total: mount ? Number(node.fssize) || 0 : 0,
                locked: false,
                encryption: container ? (container.fstype === "BitLocker" ? "BitLocker" : "LUKS") : "",
                container: container && kind === "crypt" ? container.path : "",
                uuid: container ? container.uuid || "" : ""
            })
        }
        for (const child of children)
            visit(child, top, null)
    }
    for (const node of (data && data.blockdevices) || [])
        visit(node, null, null)
    // The system first, then the fixed ones, then the removable ones; by name within.
    const rank = d => d.system ? 0 : d.removable ? 2 : 1
    return found.sort((a, b) => rank(a) - rank(b) || compareNames(a.label || a.device, b.label || b.device))
}

// Network places and phones are folders of kio-fuse ($XDG_RUNTIME_DIR/kio-fuse-XXXXXX), laid out
// as scheme/authority/path (mtp:/ has no authority). What such a path is, or null:
// { mount, scheme, authority, host, base (the local folder of the server or phone), rest (the
// folders below base), url (as KIO knows it) }.
function remoteOf(path, runtime) {
    if (!runtime || !path.startsWith(runtime + "/kio-fuse-"))
        return null
    const parts = path.slice(runtime.length + 1).split("/").filter(p => p)
    if (parts.length < 2)
        return null
    const mount = runtime + "/" + parts[0]
    const scheme = parts[1]
    const mtp = scheme === "mtp"
    // smb/ alone is the network; mtp/ alone the list of phones.
    const authority = parts.length > 2 ? parts[2] : ""
    const base = mount + "/" + scheme + (authority ? "/" + authority : "")
    const rest = parts.slice(authority ? 3 : 2)
    const host = mtp ? authority : authority.replace(/^[^@]*@/, "").replace(/:\d+$/, "")
    const encoded = rest.map(encodeURIComponent).join("/")
    const url = mtp ? "mtp:/" + [authority].concat(rest).map(encodeURIComponent).join("/")
        : scheme + "://" + authority + (encoded ? "/" + encoded : "")
    return { mount: mount, scheme: scheme, authority: authority, host: host, base: base, rest: rest, url: url }
}

// Whether text typed into the path (or given to the window) is a server's address.
function isAddress(text) {
    return /^(smb|sftp|ssh|webdavs?|davs?|mtp):\//i.test(text.trim()) || text.trim().startsWith("\\\\")
}

// A saved place's address without the name: "smb://anna@nas/Képek" → "smb://nas/Képek", for
// comparing with remoteOf().url, which has the name in it only where kio-fuse put it.
function withoutUser(url) {
    return url.replace(/^([a-z]+:\/\/)[^@/]*@/i, "$1")
}
