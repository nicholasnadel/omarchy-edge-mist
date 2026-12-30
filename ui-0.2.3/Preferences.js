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
    const limits = {style:3, colors:3, strength:100, horizontal:1, vertical:1, edges:15}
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
