-- Run with plain Lua. No compositor or input configuration is required.
local actions, moves, events = {}, {}, {}
local focus = {address="one"}
hl = {
    plugin = {},
    gesture = function(g)
        assert(g.fingers == 4 and not actions[g.direction])
        actions[g.direction] = g.action
    end,
    get_active_window = function() return focus end,
    dispatch = function(d) table.insert(moves, d) end,
    dsp = {window = {move = function(t) return t.workspace end}}
}
dofile("gesture.lua")
local function swipe(dir, dx, cancel, hook)
    local action = actions[dir]
    action.start()
    for _, delta in ipairs(dx) do action.update({delta = {x = delta}}) end
    if hook then hook() end
    action.finish({cancelled = cancel})
end

swipe("left", {-160}, false)
swipe("right", {160}, false)
assert(table.concat(moves, ",") == "r+1,r-1")
swipe("left", {-135, 120}, false)
swipe("right", {155}, true)
swipe("left", {-150}, false, function() focus = {address="two"} end)
assert(#moves == 2)

local function carry(phase, value)
    table.insert(events, {phase, value})
    return true
end
hl.plugin.edge_mist = {carry = carry}
swipe("left", {-120, 80}, true)
swipe("right", {127}, false)
assert(events[1][1] == "start" and events[1][2] == 1)
assert(events[2][2] == 120 and events[3][2] == -80)
assert(events[4][1] == "finish" and events[4][2])
assert(events[5][2] == -1 and events[6][2] == 127 and events[7][2] == false)
swipe("left", {-140}, false, function() hl.plugin.edge_mist = nil end)
assert(#moves == 2)
print("Gesture routing and fallback tests passed")
