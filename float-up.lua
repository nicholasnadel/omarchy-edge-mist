
-- Edge Mist float up (begin)
hl.gesture({ fingers = 4, direction = "up", action = function()
  hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
end })
-- Edge Mist float up (end)
