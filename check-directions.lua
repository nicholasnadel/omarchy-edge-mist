local bindings, result, json = {}, nil, ""
io.open = function() return {read = function() return json end, close = function() end} end
local function target(action) return function(x) return action .. x.workspace end end
hl = {
  gesture = function(g)
    local key = g.fingers .. g.direction
    if g.action == 'unset' then assert(bindings[key]); bindings[key] = nil
    else assert(not bindings[key]); bindings[key] = g.action end
  end,
  dispatch = function(t) result = t end,
  dsp = { focus = target("focus"), window = { move = target("move") } }
}
dofile("/usr/share/omarchy/default/hypr/gestures.lua")
local down=bindings["3down"]
dofile("natural.lua")
assert(bindings["3down"]==down and bindings["3up"]=="special" and not bindings["4up"] and bindings["4down"]=="fullscreen")
for _,natural in ipairs({true,false}) do
  json = '{"natural":' .. tostring(natural) .. '}'
  for key,action in pairs({["3left"]="focus",["3right"]="focus",["4left"]="move",["4right"]="move"}) do
    bindings[key]()
    assert(result == action .. ((key:sub(2) == "left") == natural and "r+1" or "r-1"))
  end
end
print("Direction tests passed")
hl.dsp.window.float = function(opts) return "float:" .. opts.action end
dofile("float-up.lua")
assert(bindings["3down"]==down and bindings["3up"]=="special" and bindings["4down"]=="fullscreen")
bindings["4up"]()
assert(result=="float:toggle")
bindings["4up"]()
assert(result=="float:toggle")
print("Four-finger up toggle passed")
