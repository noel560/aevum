.pragma library
// Arranging screens. A rect is { name, x, y, width, height } in the logical pixels of KWin.

function overlaps(a, b) {
    return a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height
}

// Side by side or one above the other, sharing a part of an edge.
function touches(a, b) {
    const beside = (a.x + a.width === b.x || b.x + b.width === a.x)
        && a.y < b.y + b.height && b.y < a.y + a.height
    const stacked = (a.y + a.height === b.y || b.y + b.height === a.y)
        && a.x < b.x + b.width && b.x < a.x + a.width
    return beside || stacked
}

function clamp(value, low, high) { return Math.min(Math.max(value, low), high) }

function distance(a, b) { return Math.hypot(a.x - b.x, a.y - b.y) }

// Where r can go against p: on each side, as close to where it is as they still share an edge.
function beside(r, p) {
    const share = Math.min(64, r.width, r.height, p.width, p.height)
    const x = clamp(r.x, p.x - r.width + share, p.x + p.width - share)
    const y = clamp(r.y, p.y - r.height + share, p.y + p.height - share)
    return [{ x: p.x - r.width, y: y }, { x: p.x + p.width, y: y },
            { x: x, y: p.y - r.height }, { x: x, y: p.y + p.height }]
}

// Places the screens so that none overlap and every one touches another: the pointer can get
// everywhere. The first one stays; the one named "moved" (dragged, resized) gives way to the
// others. Edges closer than "snap" are made level. Returns new rects, starting at 0, 0.
function settle(rects, moved, snap) {
    const list = rects.map(r => Object.assign({}, r))
    if (!list.length)
        return list
    const anchor = list.find(r => r.name !== moved) || list[0]
    const rest = list.filter(r => r !== anchor)
        .sort((a, b) => (a.name === moved) - (b.name === moved) || distance(a, anchor) - distance(b, anchor))
    const placed = [anchor]
    for (const r of rest) {
        for (const p of placed) {
            if (Math.abs(r.y - p.y) <= snap)
                r.y = p.y
            else if (Math.abs(r.y + r.height - p.y - p.height) <= snap)
                r.y = p.y + p.height - r.height
            if (Math.abs(r.x - p.x) <= snap)
                r.x = p.x
            else if (Math.abs(r.x + r.width - p.x - p.width) <= snap)
                r.x = p.x + p.width - r.width
        }
        const fits = at => !placed.some(p => overlaps(Object.assign({}, r, at), p))
        if (!fits(r) || !placed.some(p => touches(r, p))) {
            // At least the right side of the rightmost one is free.
            const places = [].concat(...placed.map(p => beside(r, p))).filter(fits)
            places.sort((a, b) => distance(a, r) - distance(b, r))
            r.x = places[0].x
            r.y = places[0].y
        }
        placed.push(r)
    }
    const left = Math.min(...list.map(r => r.x))
    const top = Math.min(...list.map(r => r.y))
    for (const r of list) {
        r.x -= left
        r.y -= top
    }
    return list
}
