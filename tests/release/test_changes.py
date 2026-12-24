"""python3 -m unittest discover -s tests/release"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "packaging"))
from changes import decide  # noqa: E402


def package(version, date=1, groups=(), depends=(), checksum=None):
    return {"VERSION": [version], "BUILDDATE": [str(date)], "GROUPS": list(groups), "DEPENDS": list(depends), "SHA256SUM": [checksum or version]}


ARCH = {
    "extra/kwin": package("6.8.4-3", groups=["plasma"]), "extra/kdecoration": package("6.8.4-1", groups=["plasma"]),
    "extra/qt6-base": package("6.12.1-2"), "extra/quickshell": package("0.3.2-1"), "extra/firefox": package("1-1"),
    "extra/libplasma": package("6.8.4-1", groups=["plasma"]), "core/linux": package("7-1"),
}
OURS = {
    "aevum-effects": package("1", depends=["kwin=6.8.4-3", "kdecoration=6.8.4-1", "inter-font"]),
    "quickshell": package("1", depends=["qt6-base=6.12.1", "qt6-declarative=6.12.1"]),
    "aevum-shell": package("1", depends=["quickshell", "libssh"]),
}


class Decision(unittest.TestCase):
    def check(self, changes, decision, rebuild=(), missing=()):
        new = {k: v for k, v in {**ARCH, **changes}.items() if v}
        got, reasons, lines = decide(ARCH, new, OURS, missing)
        self.assertEqual((got, sorted(reasons)), (decision, sorted(rebuild)), lines)

    def test_nothing(self):
        self.check({}, "none")

    def test_small(self):
        self.check({"extra/firefox": package("2-1", 2), "core/linux": package("8-1", 2)}, "small")
        self.check({"extra/firefox": None}, "small")
        self.check({"extra/new": package("1-1")}, "small")

    def test_same_version_another_file(self):
        self.check({"extra/firefox": package("1-1", 2, checksum="other")}, "small")

    def test_kwin(self):
        self.check({"extra/kwin": package("6.8.5-1", 2, ["plasma"])}, "approval", ["aevum-effects"])
        self.check({"extra/kwin": package("6.8.4-4", 2, ["plasma"])}, "approval", ["aevum-effects"])

    def test_qt(self):
        self.check({"extra/qt6-base": package("6.12.2-1", 2)}, "approval", ["quickshell"])
        self.check({"extra/qt6-base": package("6.12.1-3", 2)}, "approval")
        self.check({"extra/qt6-svg": package("6.12.1-3", 2)}, "approval")

    def test_plasma(self):
        self.check({"extra/libplasma": package("6.8.5-1", 2, ["plasma"])}, "approval")

    def test_quickshell_of_arch(self):
        self.check({"extra/quickshell": package("0.3.3-1", 2)}, "approval", ["quickshell"])

    def test_library(self):
        self.check({"extra/libssh": package("2-1", 2)}, "approval", ["aevum-shell"], [("aevum-shell", "libssh.so.4")])

    def test_older_mirror(self):
        old = {**ARCH, "extra/firefox": package("2-1", 5)}
        self.assertEqual(decide(old, ARCH, OURS)[0], "none")


if __name__ == "__main__":
    unittest.main()
