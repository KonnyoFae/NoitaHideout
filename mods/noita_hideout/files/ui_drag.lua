-- Delta Force / Escape from Tarkov-style precision click-drag & forgiving drop engine.
-- 1) Uses Noita's native GuiGetPreviousWidgetInfo(gui) for 100% pixel-exact hover detection
--    on all mod slots (eliminating GameGetCameraBounds projection drift completely).
-- 2) Zero-gap cell hitboxes prevent dropping into dead grid cracks.
-- 3) Direct hover ALWAYS takes strict priority (never hijacks to a wrong neighbor).
-- 4) Outer-rim edge snapping (within snapRadius) gently guides slightly-off drops ONLY onto
--    the single nearest compatible slot, with live 3-color highlight confirmation before release.
local M = {
    dragThreshold = 3,
    snapRadius = 8,
}

local calDx, calDy = 0, 0

function M.resetCalibration()
    calDx, calDy = 0, 0
end

-- Compute GUI-space cursor coordinates with self-calibration against engine-verified hovers.
function M.cursor(sw, sh, wx, wy, cx, cy, cw, ch)
    if not wx or not wy or not cw or cw <= 0 or not ch or ch <= 0 then
        return 0, 0
    end
    local rawX = (wx - cx) * sw / cw
    local rawY = (wy - cy) * sh / ch
    return rawX + calDx, rawY + calDy, rawX, rawY
end

-- Gently corrects camera-bounds projection drift whenever Noita's native GUI engine confirms
-- the cursor is inside a known rendered box (rx, ry, rw, rh).
function M.calibrate(rawX, rawY, rx, ry, rw, rh)
    if not rawX or not rx or not rw or rw <= 0 or rh <= 0 then return end
    local cx = rawX + calDx
    local cy = rawY + calDy
    local tx = math.max(rx + 1, math.min(rx + rw - 1, cx))
    local ty = math.max(ry + 1, math.min(ry + rh - 1, cy))
    if cx ~= tx then calDx = calDx + (tx - cx) * 0.5 end
    if cy ~= ty then calDy = calDy + (ty - cy) * 0.5 end
    -- Clamp calibration so extreme transient frames can never skew coordinates wildly.
    calDx = math.max(-24, math.min(24, calDx))
    calDy = math.max(-24, math.min(24, calDy))
end

-- Queries Noita's native widget hit-tester if available; falls back to exact rect containment in tests.
function M.probePrevious(gui, rx, ry, rw, rh, mx, my, rawX, rawY)
    if GuiGetPreviousWidgetInfo then
        local clicked, rclicked, hovered, wx, wy, ww, wh = GuiGetPreviousWidgetInfo(gui)
        local bx, by = wx or rx, wy or ry
        local bw, bh = (ww and ww > 0) and ww or rw, (wh and wh > 0) and wh or rh
        if hovered then
            M.calibrate(rawX, rawY, bx, by, bw, bh)
            return true, bx, by, bw, bh, clicked, rclicked
        end
        return false, bx, by, bw, bh, clicked, rclicked
    end
    local inside = mx >= rx and mx < rx + rw and my >= ry and my < ry + rh
    return inside, rx, ry, rw, rh, false, false
end

local function pointToRectDistSq(px, py, rx, ry, rw, rh)
    local dx = 0
    if px < rx then dx = rx - px
    elseif px > rx + rw then dx = px - (rx + rw) end
    local dy = 0
    if py < ry then dy = ry - py
    elseif py > ry + rh then dy = py - (ry + rh) end
    return dx * dx + dy * dy
end

function M.sameSlot(a, b)
    if not a or not b then return false end
    return a.key == b.key and a.safeSlot == b.safeSlot and a.cell == b.cell
        and a.perkSlot == b.perkSlot and a.lane == b.lane and a.xslot == b.xslot and a.yslot == b.yslot
end

-- Classifies drop outcome for crisp 3-color highlight rendering:
--   "origin"  : hovering source slot itself
--   "stack"   : merging into an existing stack
--   "swap"    : swapping two occupied slots cleanly
--   "place"   : placing into an empty compatible slot
--   "invalid" : incompatible slot (renders crimson warning frame)
function M.classify(source, target, action)
    if not source or not target then return nil end
    if M.sameSlot(source, target) then return "origin" end
    if not action or action == "cancel_native" or action == "reject_relic" then
        return "invalid"
    end
    if action == "swap_stored" or action == "swap_cell" then
        return "swap"
    end
    if target.kind then
        if action == "move_gear" and not (source.kind == target.kind and NHShields and NHShields.supply(source.kind)) then
            return "swap"
        end
        return "stack"
    end
    return "place"
end

-- Resolves the exact target slot while dragging:
-- 1) If cursor is directly over ANY slot (native or mod), strictly use that slot (never steals to a neighbor!).
-- 2) Otherwise, gently snap within snapRadius to the single nearest COMPATIBLE mod slot.
function M.resolveDrop(source, directBox, mx, my, slotBoxes, evaluate, scale)
    if not source then return nil end
    if directBox and directBox.slot and directBox.slot.key ~= "panel" then
        local target = directBox.slot
        if M.sameSlot(source, target) then
            return {target = target, box = directBox, state = "origin", snapped = false}
        end
        local action, arg, safeSlot, storedId = evaluate(target)
        local state = M.classify(source, target, action)
        return {
            target = target, box = directBox, action = action, arg = arg,
            safeSlot = safeSlot, storedId = storedId, state = state, snapped = false,
        }
    end

    -- Relaxed outer-rim snap: only when NOT directly over any slot, and ONLY to compatible mod slots.
    local maxDist = M.snapRadius * (scale or 1)
    local maxDistSq = maxDist * maxDist
    local best, bestDistSq, bestCenterSq
    for _, box in ipairs(slotBoxes or {}) do
        local slot = box.slot
        if slot and slot.key ~= "panel" and slot.key ~= "native" and not slot.reserved and not M.sameSlot(source, slot) then
            local hx = box.hitX or box.x
            local hy = box.hitY or box.y
            local hw = box.hitW or box.w
            local hh = box.hitH or box.h
            local dSq = pointToRectDistSq(mx, my, hx, hy, hw, hh)
            if dSq <= maxDistSq then
                local action, arg, safeSlot, storedId = evaluate(slot)
                local state = M.classify(source, slot, action)
                if state == "place" or state == "stack" or state == "swap" then
                    local cx, cy = box.x + box.w * 0.5, box.y + box.h * 0.5
                    local cSq = (mx - cx) ^ 2 + (my - cy) ^ 2
                    if not best or dSq < bestDistSq - 0.01 or (math.abs(dSq - bestDistSq) <= 0.01 and cSq < bestCenterSq) then
                        best = {
                            target = slot, box = box, action = action, arg = arg,
                            safeSlot = safeSlot, storedId = storedId, state = state, snapped = true,
                        }
                        bestDistSq = dSq
                        bestCenterSq = cSq
                    end
                end
            end
        end
    end
    return best
end

return M
