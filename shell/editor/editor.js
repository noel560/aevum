.pragma library

// Pure parts of the text editor (test: qmltestrunner -input shell/editor/tst_editor.qml).

// The bytes the text takes as UTF-8, so that the helper can tell a cut-off input.
function utf8Length(text) {
    let n = 0
    for (let i = 0; i < text.length; i++) {
        const c = text.charCodeAt(i)
        if (c < 0x80)
            n += 1
        else if (c < 0x800)
            n += 2
        else if (c >= 0xd800 && c < 0xdc00 && (text.charCodeAt(i + 1) & 0xfc00) === 0xdc00) {
            n += 4
            i++
        } else
            n += 3
    }
    return n
}

// The content as written to the file, from what a TextEdit's selection gives: paragraphs end
// with U+2029 there, and pasted text may carry "\r".
function fromSelection(text) {
    return text.replace(/\u2029/g, "\n").replace(/\r\n?/g, "\n")
}

function words(text) {
    const found = text.match(/\S+/g)
    return found ? found.length : 0
}

// Where each line starts.
function lineStarts(text) {
    const starts = [0]
    for (let i = text.indexOf("\n"); i !== -1; i = text.indexOf("\n", i + 1))
        starts.push(i + 1)
    return starts
}

// The index of the line a position is on.
function lineAt(starts, position) {
    let low = 0, high = starts.length - 1
    while (low < high) {
        const mid = (low + high + 1) >> 1
        if (starts[mid] <= position)
            low = mid
        else
            high = mid - 1
    }
    return low
}

// The matches of a search as start positions, ignoring case.
function matches(text, query) {
    const found = []
    if (!query)
        return found
    const pattern = new RegExp(query.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), "gi")
    for (let m = pattern.exec(text); m && found.length < 20000; m = pattern.exec(text))
        found.push(m.index)
    return found
}

// text with the matches (start positions, each `length` long) replaced.
function replaced(text, starts, length, by) {
    let out = "", from = 0
    for (const at of starts) {
        out += text.slice(from, at) + by
        from = at + length
    }
    return out + text.slice(from)
}

// The word around a position, for spelling: [start, end], or null between words.
function wordAt(text, position) {
    const stop = /[\s.,;:!?()"'„”“‘’«»\[\]{}<>\/\\|0-9_+=*@#%&^~`…–—-]/
    let start = position, end = position
    while (start > 0 && !stop.test(text[start - 1]))
        start--
    while (end < text.length && !stop.test(text[end]))
        end++
    return start < end ? [start, end] : null
}

// The file name offered for a new text: its first line.
function suggestedName(text, fallback) {
    const line = text.split("\n").map(l => l.trim()).find(l => l) || ""
    const name = line.replace(/[\/\\:*?"<>|\x00-\x1f]/g, "").replace(/^\.+/, "").slice(0, 40).trim()
    return (name || fallback) + ".txt"
}

function validName(name) {
    return name !== "" && name !== "." && name !== ".." && name.indexOf("/") === -1
        && utf8Length(name) <= 255
}

// The syntax definition to guess from the first line of a script without an extension.
function shebang(text) {
    const m = text.match(/^#!.*?\b(bash|sh|zsh|python[0-9.]*|perl|ruby|node)\b/)
    if (!m)
        return ""
    if (m[1].startsWith("python"))
        return "Python"
    return { bash: "Bash", sh: "Bash", zsh: "Zsh", perl: "Perl", ruby: "Ruby", node: "JavaScript" }[m[1]]
}

// Whether the text is code or a settings file: typewriter font, colours and line numbers, no
// spelling. definition: the highlighter's name for the file ("None" or empty: none).
function isCode(path, definition, text) {
    if (definition && definition !== "None" && definition !== "Markdown")
        return true
    return path.startsWith("/etc/") || text.startsWith("#!")
}

// The spelling dictionary for a text: the language the text looks written in, told by its common
// words (else by Hungarian accents), and when neither shows, the system language. "" for none.
const englishWords = ["the", "and", "of", "to", "you", "that", "this", "with", "for", "are",
    "have", "it", "was", "not", "be"]
const hungarianWords = ["az", "és", "hogy", "nem", "egy", "meg", "van", "vagy", "ez", "volt",
    "már", "csak", "még", "kell", "ha"]
function dictionary(language, available, text) {
    const own = language.split(".")[0]
    const english = available.find(d => d === own && d.startsWith("en")) || available.find(d => d === "en_US")
        || available.find(d => d.startsWith("en")) || ""
    const hungarian = available.indexOf("hu_HU") !== -1 ? "hu_HU" : ""
    const sample = text.slice(0, 2000).toLowerCase()
    let en = 0, hu = 0
    for (const word of sample.split(/[^a-záéíóöőúüű]+/)) {
        if (englishWords.indexOf(word) !== -1)
            en++
        else if (hungarianWords.indexOf(word) !== -1)
            hu++
    }
    if (en > hu)
        return english
    if (hu > en || /[őűáéíóúöü]/.test(sample))
        return hungarian
    return own.startsWith("hu") ? hungarian : english
}
