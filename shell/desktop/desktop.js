.pragma library
// Where the desktop icons stand. A position is [column, row] in cells of the grid; fractions
// when "Snap to grid" is off. Cells scale with the icon size, so the places survive a change
// of size. Tests: qmltestrunner -input shell/desktop/tst_desktop.qml

function inside(p, cols, rows) {
    return [Math.max(0, Math.min(cols - 1, p[0])), Math.max(0, Math.min(rows - 1, p[1]))]
}

// Columns from the left, each from the top (as in Windows).
function cellAt(index, cols, rows) {
    const i = Math.min(index, cols * rows - 1)
    return [Math.floor(i / rows), i % rows]
}

// The first free cell from `from` on, then from the start; a full screen: the last cell.
function freeCell(taken, cols, rows, from) {
    const total = cols * rows
    const start = from ? Math.round(from[0]) * rows + Math.round(from[1]) : 0
    for (let k = 0; k < total; k++) {
        const c = cellAt((start + k) % total, cols, rows)
        if (!taken[c[0] + "," + c[1]])
            return c
    }
    return cellAt(total - 1, cols, rows)
}

// names: the entries in order. saved: name → position. Returns name → position for every name.
// auto: in order, whatever is saved. hint: where new ones should go (a drop, a click).
// What is saved but does not fit the screen is only moved for showing, not forgotten.
function arrange(names, saved, cols, rows, auto, snap, hint) {
    const out = {}
    if (auto) {
        names.forEach((n, i) => out[n] = cellAt(i, cols, rows))
        return out
    }
    const taken = {}
    const rest = []
    for (const n of names) {
        const s = saved[n]
        if (!s) {
            rest.push(n)
            continue
        }
        let p = inside(s, cols, rows)
        if (snap) {
            p = [Math.round(p[0]), Math.round(p[1])]
            if (taken[p[0] + "," + p[1]])
                p = freeCell(taken, cols, rows, p)
        }
        taken[Math.round(p[0]) + "," + Math.round(p[1])] = true
        out[n] = p
    }
    for (const n of rest) {
        const p = freeCell(taken, cols, rows, hint ? inside(hint, cols, rows) : null)
        taken[p[0] + "," + p[1]] = true
        out[n] = p
    }
    return out
}

// The icons `moved` shifted by (dx, dy) cells: their new positions. With snap, onto free
// cells; the group keeps its shape where it can.
function move(shown, moved, dx, dy, cols, rows, snap) {
    const next = Object.assign({}, shown)
    const taken = {}
    for (const n in shown)
        if (moved.indexOf(n) === -1)
            taken[Math.round(shown[n][0]) + "," + Math.round(shown[n][1])] = true
    // First those whose target is free, so the others do not push them out of shape.
    const blocked = []
    for (const n of moved) {
        if (!shown[n])
            continue
        let p = inside([shown[n][0] + dx, shown[n][1] + dy], cols, rows)
        if (snap) {
            p = [Math.round(p[0]), Math.round(p[1])]
            if (taken[p[0] + "," + p[1]]) {
                blocked.push([n, p])
                continue
            }
            taken[p[0] + "," + p[1]] = true
        }
        next[n] = p
    }
    for (const [n, target] of blocked) {
        const p = freeCell(taken, cols, rows, target)
        taken[p[0] + "," + p[1]] = true
        next[n] = p
    }
    return next
}
