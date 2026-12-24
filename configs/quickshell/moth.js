.pragma library

// The archive moth: its pixel frames, and the rule for what it's doing.
// Plain functions with no QML in them, so both can be tested on their own.

// ── What it's doing ─────────────────────────────────────────────────────────
// Busy-ness is the whole machine's cpu fraction, smoothed, so one spike
// doesn't startle it. Each threshold is a pair, with a gap between going in
// and coming out, or a load sitting on the line would flap it back and forth.
// On 20 threads an idle desktop is ~0.01 and one pegged core is 0.05.
const SMOOTH = 0.35                       // weight of the newest sample
const FLUTTER_IN = 0.35, FLUTTER_OUT = 0.25
const QUIET = 0.04, WAKE = 0.08
const NAP_AFTER = 60                      // seconds of quiet before it nods off

const START = { doing: "awake", load: 0, quiet: 0 }

// (state, cpu 0–1, seconds since the last sample) → state
function step(s, cpu, seconds) {
    const load = s.load + SMOOTH * (cpu - s.load)
    const quiet = load < QUIET ? s.quiet + seconds : 0
    let doing = s.doing
    if (load >= FLUTTER_IN) doing = "flutter"
    else if (doing === "flutter" && load < FLUTTER_OUT) doing = "awake"
    else if (doing === "nap" && load > WAKE) doing = "awake"
    else if (doing === "awake" && quiet >= NAP_AFTER) doing = "nap"
    return { doing: doing, load: load, quiet: quiet }
}

// ── Frames ──────────────────────────────────────────────────────────────────
// The left half and the middle column; runs() mirrors them to 15 × 10.
//   o w l  wing: edge, face, lit      y s  fluff: lit, shaded
//   e      eye                        a    antenna, shut eye
const COLS = 15, ROWS = 10

const FRAMES = {
    open: [
        "...a....",
        "....a...",
        "oo....yy",
        "owwo.yey",
        "owllwyyy",
        ".owylwss",
        "..owwoyy",
        ".owlwosy",
        ".owwo.ys",
        "..oo...s",
    ],
    up: [
        ".oo.a...",
        ".owo.a..",
        ".owwo.yy",
        "..owwyey",
        "..owlyyy",
        "..owywss",
        "...owoyy",
        "...owosy",
        "....o.ys",
        ".......s",
    ],
    blink: [
        "...a....",
        "....a...",
        "oo....yy",
        "owwo.yay",
        "owllwyyy",
        ".owylwss",
        "..owwoyy",
        ".owlwosy",
        ".owwo.ys",
        "..oo...s",
    ],
    // Wings folded over its back like a tent, eyes shut.
    nap: [
        "........",
        "........",
        "........",
        "..aa..yy",
        "....ayyy",
        "....oyay",
        "...owyyy",
        "..owlwss",
        ".owwywwo",
        ".ooooooo",
    ],
    // Antennae down, wings held low.
    worried: [
        "........",
        "........",
        "..aa..yy",
        ".a..ayey",
        ".....yey",
        "..oowyyy",
        ".owwlwss",
        "owlywoyy",
        "owwo.osy",
        ".oo....s",
    ],
}

// A frame as horizontal runs of one color: [{ x, y, n, c }]. A run is one
// Rectangle, and there are about half as many runs as pixels.
function runs(name) {
    const out = []
    FRAMES[name].forEach((half, y) => {
        const row = half + half.slice(0, -1).split("").reverse().join("")
        for (let x = 0; x < row.length;) {
            let n = 1
            while (row[x + n] === row[x]) n++
            if (row[x] !== ".") out.push({ x: x, y: y, n: n, c: row[x] })
            x += n
        }
    })
    return out
}
