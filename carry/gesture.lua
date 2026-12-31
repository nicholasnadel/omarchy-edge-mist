-- Experimental four-finger actions. Load only in a test session with no
-- existing four-finger horizontal bindings. Natural swipes go left for next.
local function action(sign)
    local moving, fallback, distance = false, nil, 0
    local function handler()
        return hl.plugin.edge_mist and hl.plugin.edge_mist.carry
    end
    return {
        start = function()
            local carry = handler()
            moving = carry and carry("start", sign)
            local focused = hl.get_active_window()
            fallback = not moving and focused and focused.address
            distance = 0
        end,
        update = function(e)
            local carry = handler()
            local delta = -sign * e.delta.x
            if carry and moving then carry("update", delta) end
            if fallback then distance = math.max(0, math.min(220, distance + delta)) end
        end,
        finish = function(e)
            local carry = handler()
            if moving then
                if carry then carry("finish", e.cancelled) end
            elseif fallback and not e.cancelled and distance >= 220 * .42 then
                local focused = hl.get_active_window()
                if focused and focused.address == fallback then
                    hl.dispatch(hl.dsp.window.move({workspace = sign == 1 and "r+1" or "r-1"}))
                end
            end
            moving, fallback = false, nil
        end
    }
end
for dir, sign in pairs({left = 1, right = -1}) do
    hl.gesture({fingers = 4, direction = dir, action = action(sign)})
end
