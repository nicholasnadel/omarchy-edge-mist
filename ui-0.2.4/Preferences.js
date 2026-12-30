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
    return { active:true, style:0, colors:0, strength:85, natural:true,
             horizontal:1, vertical:0, edges:15, three:true, four:true }
}
function normalize(raw) {
    const out = defaults()
    if (!raw || typeof raw !== "object") return out
    for (const key of Object.keys(out)) {
        if (typeof out[key] === "boolean" && typeof raw[key] === "boolean") out[key] = raw[key]
    }
    const limits = {style:3, colors:palettes.length-1, strength:100, horizontal:1, vertical:1, edges:15}
    for (const key of Object.keys(limits)) {
        if (Number.isInteger(raw[key]) && raw[key] >= (key==="strength"?10:0) && raw[key] <= limits[key])
            out[key] = raw[key]
    }
    return out
}
function displayEdge(p, edge) {
    return edge < 0 ? -1 : edge ^ (edge < 2 ? p.horizontal : p.vertical)
}
function allowed(p, edge, four) {
    return p.active && (four ? p.four : p.three) && edge >= 0 && !(four && edge===2)
        && !!(p.edges & (1 << displayEdge(p, edge)))
}
