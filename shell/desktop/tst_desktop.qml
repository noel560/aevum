import QtQuick
import QtTest
import "desktop.js" as Desk

TestCase {
    name: "desktop"

    function test_auto_columns() {
        const p = Desk.arrange(["a", "b", "c"], { c: [3, 0] }, 4, 2, true, true, null)
        compare(p.a, [0, 0]); compare(p.b, [0, 1]); compare(p.c, [1, 0])
    }
    function test_saved_stay_new_fill_gaps() {
        const p = Desk.arrange(["a", "new"], { a: [0, 0] }, 4, 3, false, true, null)
        compare(p.a, [0, 0]); compare(p.new, [0, 1])
    }
    function test_hint() {
        const p = Desk.arrange(["new"], {}, 4, 3, false, true, [2.2, 0.9])
        compare(p.new, [2, 1])
    }
    function test_snap_never_overlaps() {
        const p = Desk.arrange(["a", "b"], { a: [1.1, 0], b: [0.9, 0] }, 4, 3, false, true, null)
        compare(p.a, [1, 0]); verify(p.b[0] !== 1 || p.b[1] !== 0)
    }
    function test_free_positions_kept() {
        const p = Desk.arrange(["a"], { a: [1.4, 0.3] }, 4, 3, false, false, null)
        compare(p.a, [1.4, 0.3])
    }
    function test_smaller_screen() {
        const p = Desk.arrange(["a"], { a: [9, 9] }, 4, 3, false, true, null)
        compare(p.a, [3, 2])
    }
    function test_move_group_onto_taken() {
        const shown = { a: [0, 0], b: [0, 1], c: [1, 0] }
        const p = Desk.move(shown, ["a", "b"], 1, 0, 4, 3, true)
        compare(p.c, [1, 0]); compare(p.b, [1, 1])
        verify(!(p.a[0] === 1 && p.a[1] === 0))
    }
}
