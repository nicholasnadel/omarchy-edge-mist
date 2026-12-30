// Saved colors are indices. Append new entries to keep existing choices stable.
var palettes = ["theme", "accent", "amber", "iridescent", "odyssey", "stargate", "rally", "studio79"]
var fixed = {
    amber: ["#d86522", "#ffab36", "#ffe29a"],
    iridescent: ["#80fdda", "#8cbaff", "#c18bfe", "#ff99c0"],
    odyssey: ["#8dade0", "#ec1443", "#ff3514", "#fff1ac"],
    stargate: ["#23f4ff", "#5444ff", "#ff21be", "#fff9ee"],
    rally: ["#ffce29", "#ff7814", "#ef2927", "#fff1d5"],
    studio79: ["#ff4341", "#ffda47", "#ff87b9", "#468aff"]
}
function swatches(index, colors, four) {
    if (index === 1) return [colors.accent || "#55bbcc"]
    if (index > 1) return fixed[palettes[index]]
    const first = colors.accent || colors.blue || "#7d61e0"
    return four ? [colors.magenta || colors.red || "#e0578f", colors.orange || colors.red || "#eb927b",
                   colors.yellow || colors.orange || "#ffc77d"]
                : [first, colors.bright_blue || colors.blue || first, colors.cyan || colors.green || "#52e5d4"]
}
function defaults() {
    return { active:true, style:0, feedback:2, colors:0, strength:85, natural:true,
             horizontal:1, vertical:0, edges:15, three:true, four:true }
}
function normalize(raw) {
    const out = defaults()
    if (!raw || typeof raw !== "object") return out
    for (const key of Object.keys(out)) {
        if (typeof out[key] === "boolean" && typeof raw[key] === "boolean") out[key] = raw[key]
    }
    const limits = {feedback:3, style:3, colors:palettes.length-1, strength:100, horizontal:1, vertical:1, edges:15}
    for (const key of Object.keys(limits)) {
        if (Number.isInteger(raw[key]) && raw[key] >= (key==="strength"?10:0) && raw[key] <= limits[key])
            out[key] = raw[key]
    }
    return out
}
function displayEdge(p, edge) {
    return edge < 0 ? -1 : edge ^ (edge < 2 ? p.horizontal : p.vertical)
}
function allowed(p, edge, four, floatUp) {
    return p.active && (four ? p.four : p.three) && edge >= 0 && !(four && edge===2 && !floatUp)
        && !!(p.edges & (1 << displayEdge(p, edge)))
}
// Coordinates reported by Hyprland are global logical pixels. Clip floating
// windows to their visible portion before converting to panel-local bounds.
function frame(win, monitor, screen) {
    if (!win || !win.at || !win.size || win.monitor !== monitor || win.hidden || win.mapped === false) return null
    const x = win.at[0] - screen.x, y = win.at[1] - screen.y
    const l = Math.max(x,0), t = Math.max(y,0)
    const w = Math.min(screen.width,x+win.size[0])-l, h = Math.min(screen.height,y+win.size[1])-t
    if (!(w >= 60 && h >= 48)) return null
    return {x:l,y:t,w:w,h:h,full:!!(Number(win.fullscreen) & 2),floating:!!win.floating}
}

// Only predict numbered destinations on a single output.
// An output boundary, named workspace or extra monitor needs compositor rules.
function destination(current, edge, natural) {
    if (edge < 0 || edge > 1 || !Number.isInteger(current) || current < 1 || current >= 2147483647) return 0
    const next = current + ((edge === 0) === natural ? 1 : -1)
    return next
}

// Travel to the display boundary, ordered left, right, top, bottom.
// Normalize to the longest journey, even for an almost full-size tile.
function emphasis(box, width, height, zoom, side) {
    const travel = [0,0,0,0]
    if (!zoom) {
        if (side >= 0 && side < 4) travel[side] = 1
        return travel
    }
    if (box.full) return [1,1,1,1]
    const gaps = [box.x, width-box.x-box.w, box.y, height-box.y-box.h]
    const maxGap = Math.max(...gaps)
    if (maxGap <= 0) return [1,1,1,1]
    return gaps.map(d => Math.max(0,d/maxGap))
}

// Resolve gestures from their physical direction. The display edge may be flipped.
function hintKey(four, edge, destination, box, consoleOpen) {
    if (edge === 0 || edge === 1) {
        if (four) return destination ? "moveTo" : "move"
        return destination ? "switchTo" : "switchSpace"
    }
    if (edge === 2) {
        if (!four) return consoleOpen ? "hideConsole" : "console"
        return !box ? "toggleFloat" : box.floating ? "tileWindow" : "floatWindow"
    }
    if (edge === 3) {
        if (!four) return "menu"
        return !box ? "toggleFull" : box.full ? "restore" : "expand"
    }
    return ""
}

// A narrow tile can have less room than its label. Allow the label to
// straddle the tile, keeping it within the overlay's visible area.
function hintOffset(start, span, size, limit, direction, padding) {
    const space = span - size
    const inset = Math.min(padding,space/2)
    const offset = direction < 0 ? inset : direction > 0 ? space-inset : space/2
    return Math.max(6, Math.min(limit-size-6, start+offset)) - start
}
