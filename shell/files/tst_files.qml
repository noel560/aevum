import QtQuick
import QtTest
import "files.js" as Files

// qmltestrunner -input shell/files/tst_files.qml
TestCase {
    name: "Files"

    function test_paths() {
        compare(Files.parentOf("/home/a"), "/home")
        compare(Files.parentOf("/home"), "/")
        compare(Files.parentOf("/"), "")
        compare(Files.join("/", "x"), "/x")
        compare(Files.nameOf("/home/a/Képek"), "Képek")
        verify(Files.within("/home/a/b", "/home/a"))
        verify(!Files.within("/home/ab", "/home/a"))
        verify(Files.within("/x", "/"))
    }

    function test_remote() {
        const run = "/run/user/1000"
        compare(Files.remoteOf("/home/a/x", run), null)
        const smb = Files.remoteOf(run + "/kio-fuse-AbC123/smb/nas/Közös/Képek", run)
        compare(smb.scheme, "smb")
        compare(smb.host, "nas")
        compare(smb.base, run + "/kio-fuse-AbC123/smb/nas")
        compare(smb.rest, ["Közös", "Képek"])
        compare(smb.url, "smb://nas/K%C3%B6z%C3%B6s/K%C3%A9pek")
        const sftp = Files.remoteOf(run + "/kio-fuse-AbC123/sftp/anna@host:2222/home", run)
        compare(sftp.host, "host")
        compare(sftp.url, "sftp://anna@host:2222/home")
        const phone = Files.remoteOf(run + "/kio-fuse-AbC123/mtp/Pixel 7/Belső tárhely", run)
        compare(phone.host, "Pixel 7")
        compare(phone.base, run + "/kio-fuse-AbC123/mtp/Pixel 7")
        compare(phone.url, "mtp:/Pixel%207/Bels%C5%91%20t%C3%A1rhely")
        const network = Files.remoteOf(run + "/kio-fuse-AbC123/smb", run)
        compare(network.authority, "")
        compare(network.rest, [])
        verify(Files.isAddress("smb://nas"))
        verify(Files.isAddress("\\\\nas\\share"))
        verify(Files.isAddress("SFTP://host"))
        verify(!Files.isAddress("/home/a"))
        compare(Files.withoutUser("sftp://anna@host/x"), "sftp://host/x")
        compare(Files.withoutUser("smb://nas/a@b"), "smb://nas/a@b")
    }

    function test_stems() {
        compare(Files.stemOf("photo.jpg", false), "photo")
        compare(Files.stemOf("backup.tar.gz", false), "backup")
        compare(Files.stemOf(".bashrc", false), ".bashrc")
        compare(Files.stemOf("v1.2", true), "v1.2")
        compare(Files.stemOf("notes", false), "notes")
    }

    function test_unpackable() {
        verify(Files.canUnpack({ d: false, t: "application/zip" }))
        verify(Files.canUnpack({ d: false, t: "application/x-zstd-compressed-tar" }))
        // A Java archive is a ZIP too, but it is opened, not unpacked.
        verify(!Files.canUnpack({ d: false, t: "application/x-java-archive" }))
        verify(!Files.canUnpack({ d: true, t: "application/zip" }))
        verify(!Files.canUnpack(null))
    }

    function test_uris() {
        compare(Files.toUri("/home/a/Képek/a b#1?.jpg"), "file:///home/a/K%C3%A9pek/a%20b%231%3F.jpg")
        compare(Files.fromUri("file:///home/a/K%C3%A9pek/a%20b%231%3F.jpg"), "/home/a/Képek/a b#1?.jpg")
        compare(Files.fromUri("file://localhost/tmp/x"), "/tmp/x")
        compare(Files.fromUri("https://example.com/x"), "")
        compare(Files.fromUri("file:///bad%E9"), "")
        const odd = "/tmp/100% [x] ;,&=+$'()!*@~.txt"
        compare(Files.fromUri(Files.toUri(odd)), odd)
    }

    function test_names() {
        const names = ["kép 10.jpg", "kép 2.jpg", "Alma", "kép 02b.jpg", "körte", "Kép 1.jpg"]
        compare(names.slice().sort(Files.compareNames), ["Alma", "Kép 1.jpg", "kép 2.jpg", "kép 02b.jpg", "kép 10.jpg", "körte"])
        compare(Files.fold("Árvíztűrő"), "arvizturo")
    }

    function test_sorting() {
        const e = [
            { n: "b.txt", d: false, s: 5, m: 3, k: "Text" },
            { n: "Zene", d: true, s: 0, m: 1, k: "Folder", c: 4 },
            { n: "a.png", d: false, s: 50, m: 2, k: "Image" },
            { n: "Asztal", d: true, s: 0, m: 9, k: "Folder", c: 0 }
        ]
        compare(Files.sorted(e, "name", true).map(x => x.n), ["Asztal", "Zene", "a.png", "b.txt"])
        compare(Files.sorted(e, "size", false).map(x => x.n), ["Zene", "Asztal", "a.png", "b.txt"])
        compare(Files.sorted(e, "modified", true).map(x => x.n), ["Zene", "Asztal", "a.png", "b.txt"])
        compare(Files.sorted(e, "kind", true).map(x => x.n), ["Asztal", "Zene", "a.png", "b.txt"])
    }

    function part(path, extra) {
        return Object.assign({ path: path, type: "part", fstype: "ext4", mountpoints: [], size: 1000,
                               fssize: 1000, fsavail: 250 }, extra)
    }

    function test_drives() {
        const data = { blockdevices: [
            { path: "/dev/sda", type: "disk", model: "Disk ", rm: false, hotplug: false, children: [
                part("/dev/sda1", { fstype: "vfat", mountpoints: ["/boot"], parttypename: "EFI System" }),
                part("/dev/sda2", { fstype: "btrfs", mountpoints: ["/home", "/"] }),
                part("/dev/sda3", { fstype: "swap", mountpoints: ["[SWAP]"] }),
                part("/dev/sda4", { fstype: "ntfs", label: "Windows", fssize: null, fsavail: null }),
                part("/dev/sda5", { fstype: "ntfs", parttypename: "Windows recovery environment" })
            ] },
            { path: "/dev/sdb", type: "disk", model: "SanDisk", rm: true, hotplug: true, children: [
                part("/dev/sdb1", { fstype: "vfat", label: "USB", mountpoints: ["/run/media/a/USB"] })
            ] },
            { path: "/dev/loop0", type: "loop", fstype: "squashfs", mountpoints: ["/var/lib/snapd/x"] },
            { path: "/dev/sdc", type: "disk", model: "Ext", rm: false, hotplug: true, fstype: "exfat", mountpoints: [], size: 64 }
        ] }
        const d = Files.drives(data)
        compare(d.map(x => x.device), ["/dev/sda2", "/dev/sda4", "/dev/sdc", "/dev/sdb1"])
        verify(d[0].system)
        compare(d[0].mount, "/")
        compare(d[0].free, 250)
        compare(d[1].mount, "")
        compare(d[1].free, 0)
        compare(d[1].label, "Windows")
        verify(d[3].removable)
        compare(d[3].disk, "/dev/sdb")
        compare(d[3].model, "SanDisk")
        compare(d[3].mount, "/run/media/a/USB")
    }

    function test_encrypted_drives() {
        const data = { blockdevices: [
            // The system on LUKS, with encrypted swap: neither is a drive of its own.
            { path: "/dev/nvme0n1", type: "disk", rm: false, hotplug: false, children: [
                part("/dev/nvme0n1p2", { fstype: "crypto_LUKS", children: [
                    { path: "/dev/mapper/root", type: "crypt", fstype: "btrfs", mountpoints: ["/"], fssize: 10, fsavail: 5 }
                ] }),
                part("/dev/nvme0n1p3", { fstype: "crypto_LUKS", children: [
                    { path: "/dev/mapper/swap", type: "crypt", fstype: "swap", mountpoints: ["[SWAP]"] }
                ] })
            ] },
            // Locked USB sticks.
            { path: "/dev/sdb", type: "disk", model: "Kingston", rm: true, hotplug: true, children: [
                part("/dev/sdb1", { fstype: "crypto_LUKS", label: "Titkos", size: 32, uuid: "u-sdb1" })
            ] },
            { path: "/dev/sdc", type: "disk", model: "SanDisk", rm: true, hotplug: true, children: [
                part("/dev/sdc1", { fstype: "BitLocker" })
            ] },
            // Unlocked and mounted: the file system inside, with the container to lock.
            { path: "/dev/sdd", type: "disk", model: "Ext", rm: true, hotplug: true, children: [
                part("/dev/sdd1", { fstype: "crypto_LUKS", label: "Mentés", uuid: "u-sdd1", children: [
                    { path: "/dev/dm-3", type: "crypt", fstype: "ext4", label: "", mountpoints: ["/run/media/a/x"], fssize: 100, fsavail: 40, size: 99 }
                ] })
            ] },
            // An image set up with udisksctl loop-setup.
            { path: "/dev/loop1", type: "loop", fstype: "crypto_LUKS", label: "Kép" }
        ] }
        const d = Files.drives(data)
        // Removable ones by label, those without one (their device) first.
        compare(d.map(x => x.device), ["/dev/mapper/root", "/dev/sdc1", "/dev/loop1", "/dev/dm-3", "/dev/sdb1"])
        verify(d[0].system)
        verify(!d[0].locked)
        verify(d[2].locked)
        verify(d[2].removable)
        compare(d[4].label, "Titkos")
        verify(d[4].locked)
        verify(d[4].removable)
        compare(d[4].mount, "")
        compare(d[4].encryption, "LUKS")
        compare(d[3].label, "Mentés")
        verify(!d[3].locked)
        compare(d[3].container, "/dev/sdd1")
        compare(d[3].uuid, "u-sdd1")
        compare(d[4].uuid, "u-sdb1")
        compare(d[3].disk, "/dev/sdd")
        compare(d[3].mount, "/run/media/a/x")
        compare(d[3].free, 40)
        verify(d[1].locked)
        compare(d[1].encryption, "BitLocker")
        compare(d[1].model, "SanDisk")
    }
}
