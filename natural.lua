
-- Edge Mist horizontal bindings (begin)
-- The overlay can be off while the chosen swipe direction remains in use.
local function edgeMistNatural()
  local prefs = io.open(os.getenv("HOME") .. "/.config/omarchy/edge-mist.json", "r")
  if not prefs then return true end
  local text = prefs:read(2048) or ""
  prefs:close()
  return not text:match('"natural"%s*:%s*false')
end
for _, count in ipairs({ 3, 4 }) do
  for _, dir in ipairs({ "left", "right" }) do
    hl.gesture({ fingers = count, direction = dir, action = "unset" })
    local left, move = dir == "left", count == 4
    hl.gesture({ fingers = count, direction = dir, action = function()
      local target = { workspace = (left == edgeMistNatural()) and "r+1" or "r-1" }
      hl.dispatch(move and hl.dsp.window.move(target) or hl.dsp.focus(target))
    end })
  end
end
-- Edge Mist horizontal bindings (end)
