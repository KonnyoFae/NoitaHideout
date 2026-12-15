-- Center Quick-Use Radial Wheel ("NHQuickWheel") bound to Rig Quick-Slots (state.rig).
-- Works seamlessly in both Tactical Mode and Casting Mode:
--   * Hold configurable wheel hotkey (default G; Alt/V/C/X/T in settings) to open at screen center.
--   * Captures the player's pre-wheel aim vector on open so throwables/turrets deploy accurately.
--   * Move cursor toward a sector and release key (or Left-Click) to trigger immediately;
--     center deadzone or Right-Click cancels cleanly without firing any weapon or wand.
local W = {}
local pixel = "mods/noita_hideout/files/support_card_pixel.png"
local rayTex = "mods/noita_hideout/files/ui_spread_ray.png"
local numFont = "data/fonts/font_small_numbers.xml"

local cBg      = { 0.05, 0.08, 0.12 }
local cBgHov   = { 0.09, 0.16, 0.23 }
local cShadow  = { 0.02, 0.03, 0.05 }
local cMuted   = { 0.56, 0.63, 0.70 }
local cWhite   = { 0.96, 0.98, 1.00 }
local cEmerald = { 0.30, 0.94, 0.60 }
local cCyan    = { 0.28, 0.88, 1.00 }
local cGold    = { 1.00, 0.82, 0.36 }
local cOrange  = { 1.00, 0.54, 0.20 }
local cCrimson = { 1.00, 0.30, 0.30 }
local cViolet  = { 0.78, 0.50, 1.00 }

local open = false
local prevKeyDown = false
local prevLeftDown = false
local prevRightDown = false
local hoveredSlot = nil
local prevHovered = nil
local savedAim = { x = 1, y = 0 }
local dxNorm, dyNorm = 0, 0
local pendingTrigger = nil
local lastCancelUntilRelease = false

local DEADZONE_NORM = 0.065

function W.reset()
    open = false
    prevKeyDown = false
    prevLeftDown = false
    prevRightDown = false
    hoveredSlot = nil
    prevHovered = nil
    savedAim = { x = 1, y = 0 }
    dxNorm, dyNorm = 0, 0
    pendingTrigger = nil
    lastCancelUntilRelease = false
end

function W.isOpen()
    return open == true
end

function W.popTrigger()
    local trig = pendingTrigger
    pendingTrigger = nil
    return trig
end

-- Deterministic radial angles (radians) for 2 / 4 / 6 / 8 slots.
function W.sectorAngles(count)
    count = math.max(1, math.floor(tonumber(count) or 2))
    local angles = {}
    if count == 2 then
        -- Horizontal Left / Right split feels effortless for 2 base pockets.
        angles[1] = math.pi
        angles[2] = 0
        return angles
    end
    local start = -math.pi * 0.5 -- Top = Slot 1, proceeding clockwise
    local step = (math.pi * 2) / count
    for i = 1, count do
        angles[i] = start + (i - 1) * step
    end
    return angles
end

local function angleDiff(a, b)
    local d = (a - b) % (math.pi * 2)
    if d > math.pi then d = d - math.pi * 2 end
    return math.abs(d)
end

-- Picks the closest sector 1..count given offset (dx, dy) from center, or nil inside deadzone.
function W.pickSector(count, dx, dy, deadzone)
    deadzone = deadzone or DEADZONE_NORM
    if not dx or not dy or (dx * dx + dy * dy) < (deadzone * deadzone) then
        return nil
    end
    local target = math.atan2(dy, dx)
    local angles = W.sectorAngles(count)
    local bestIdx, bestDiff = nil, 999
    for i = 1, #angles do
        local diff = angleDiff(target, angles[i])
        if diff < bestDiff then
            bestDiff = diff
            bestIdx = i
        end
    end
    return bestIdx
end

local function readCursorNorm(player)
    if not DEBUG_GetMouseWorld or not GameGetCameraBounds then return 0, 0 end
    local wx, wy = DEBUG_GetMouseWorld()
    local cx, cy, cw, ch = GameGetCameraBounds()
    if not wx or not wy or not cw or cw <= 0 or ch <= 0 then return 0, 0 end
    local nx = (wx - (cx + cw * 0.5)) / (cw * 0.5)
    local ny = (wy - (cy + ch * 0.5)) / (ch * 0.5)
    return nx, ny
end

local function capturePlayerAim(player)
    if NHProducts and NHProducts.aim and player then
        local ax, ay = NHProducts.aim(player)
        if ax and ay then return { x = ax, y = ay } end
    end
    if player and EntityGetFirstComponentIncludingDisabled then
        local ctrl = EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
        if ctrl then
            local ax, ay = ComponentGetValue2(ctrl, "mAimingVectorNormalized")
            if type(ax) == "number" and type(ay) == "number" and ax * ax + ay * ay > 0.0001 then
                local len = math.sqrt(ax * ax + ay * ay)
                return { x = ax / len, y = ay / len }
            end
        end
    end
    return { x = 1, y = 0 }
end

local function findRigRow(state, slotNum)
    if not state or not slotNum then return nil end
    for _, row in ipairs(state.rig or {}) do
        if (row.slot or 1) == slotNum then return row end
    end
    return nil
end

local function buildTrigger(row, slotNum, aim)
    if not row or not row.item then return nil end
    local item = row.item
    return {
        container = "rig",
        slot = slotNum,
        storedId = row.id,
        kind = item.kind,
        remaining = item.remaining,
        count = item.count,
        subtype = item.subtype,
        species = item.species,
        fromWheel = true,
        aim = { x = aim.x, y = aim.y },
    }
end

local function playUiCue(player, eventName)
    if not GamePlaySound or not player or player == 0 then return end
    local px, py = EntityGetTransform(player)
    GamePlaySound("data/audio/Desktop/ui.bank", eventName, px or 0, py or 0)
end

-- Called in OnWorldPreUpdate before weapon/wand capture so holding the wheel cleanly owns input.
-- opts (optional, for unit tests): { keyDown, leftDown, rightDown, dx, dy }
-- Returns: active (bool), clickedClose (bool)
function W.preUpdate(state, player, blocked, opts)
    opts = opts or {}
    local keyCode = NHRigPockets and NHRigPockets.quickWheelKeyCode() or 10
    local keyDown = (opts.keyDown ~= nil) and (opts.keyDown == true)
        or (InputIsKeyDown ~= nil and InputIsKeyDown(keyCode) == true)
    local leftDown = (opts.leftDown ~= nil) and (opts.leftDown == true)
        or (InputIsMouseButtonDown ~= nil and InputIsMouseButtonDown(1) == true)
    local rightDown = (opts.rightDown ~= nil) and (opts.rightDown == true)
        or (InputIsMouseButtonDown ~= nil and InputIsMouseButtonDown(2) == true)

    local keyJustDown = keyDown and not prevKeyDown
    local keyJustUp = (not keyDown) and prevKeyDown
    local leftJustDown = leftDown and not prevLeftDown
    local rightJustDown = rightDown and not prevRightDown
    prevKeyDown, prevLeftDown, prevRightDown = keyDown, leftDown, rightDown

    if not keyDown then
        lastCancelUntilRelease = false
    end

    if blocked or not state or not player or (EntityGetIsAlive and not EntityGetIsAlive(player)) then
        open = false
        hoveredSlot = nil
        prevHovered = nil
        return false, false
    end

    local cap = NHRigPockets and NHRigPockets.capacity(state) or 2
    if cap <= 0 then
        open = false
        hoveredSlot = nil
        return false, false
    end

    if not open then
        if keyJustDown and not lastCancelUntilRelease then
            open = true
            savedAim = capturePlayerAim(player)
            hoveredSlot = nil
            prevHovered = nil
            playUiCue(player, "ui/button_click")
        else
            return false, false
        end
    end

    -- Wheel is active: sample cursor relative to screen center
    if opts.dx ~= nil and opts.dy ~= nil then
        dxNorm, dyNorm = opts.dx, opts.dy
    else
        dxNorm, dyNorm = readCursorNorm(player)
    end
    hoveredSlot = W.pickSector(cap, dxNorm, dyNorm, DEADZONE_NORM)
    if hoveredSlot ~= prevHovered then
        if hoveredSlot ~= nil then
            playUiCue(player, "ui/item_move_over_slot")
        end
        prevHovered = hoveredSlot
    end

    -- Right-click cancels immediately without triggering
    if rightJustDown then
        open = false
        hoveredSlot = nil
        prevHovered = nil
        lastCancelUntilRelease = true
        return true, true
    end

    -- Left-click inside wheel OR releasing wheel key confirms hovered slot
    if leftJustDown or keyJustUp then
        local chosen = hoveredSlot
        open = false
        hoveredSlot = nil
        prevHovered = nil
        if leftJustDown then lastCancelUntilRelease = true end
        local row = chosen and findRigRow(state, chosen) or nil
        if row then
            pendingTrigger = buildTrigger(row, chosen, savedAim)
            return true, leftJustDown
        end
        return true, leftJustDown
    end

    return true, false
end

local function categoryStyle(kind, subtype, tr)
    if kind == "dose" then
        local d = NHInjectors and NHInjectors.get(subtype)
        local col = (d and d.color) or cCyan
        return col, tr("注射", "Inject")
    end
    if NHSurgeryKits and NHSurgeryKits.types[kind] then
        return cCyan, tr("手术治疗", "Operate")
    end
    if NHMedkits and NHMedkits.types[kind] then
        return cEmerald, tr("包扎治疗", "Heal")
    end
    if NHFoods and NHFoods.byId and NHFoods.byId[kind] then
        return cGold, tr("进食", "Eat")
    end
    if NHThrowables and NHThrowables.types[kind] then
        return cOrange, tr("投掷", "Throw")
    end
    if NHTurrets and NHTurrets.types[kind] then
        return cOrange, tr("部署", "Deploy")
    end
    if NHFirearms and NHFirearms.packs and NHFirearms.packs[kind] then
        return cGold, tr("补充备弹", "Resupply")
    end
    if NHShields and NHShields.chargers and NHShields.chargers[kind] then
        return cCyan, tr("护盾修复", "Repair")
    end
    if NHEquipment and NHEquipment.links and NHEquipment.links[kind] then
        return cCyan, tr("部署终端", "Terminal")
    end
    if kind == "summon_card" then
        return cViolet, tr("激活卡片", "Activate")
    end
    if NHRedRelics and NHRedRelics.types[kind] then
        return cCrimson, tr("启动遗物", "Activate")
    end
    if NHVitalPickups and NHVitalPickups.types[kind] then
        return cCrimson, tr("立即生效", "Consume")
    end
    return cWhite, tr("使用", "Use")
end

local function itemBadgeAndRatio(item)
    if not item then return "", nil end
    local kind = item.kind
    local cnt = item.count or 1
    if kind == "dose" then
        local maxDur = NHStore and NHStore.doseDurability or 5
        local rem = item.remaining or maxDur
        if maxDur == 100 then
            local badge = cnt > 1 and (cnt .. "x") or (rem .. "%")
            return badge, math.max(0, math.min(1, rem / 100))
        end
        local badge = cnt > 1 and (cnt .. "x") or (rem .. "/" .. maxDur)
        return badge, math.max(0, math.min(1, rem / math.max(1, maxDur)))
    end
    local medCap = NHMedkits and NHMedkits.capacity(kind)
    if medCap then
        local rem = item.remaining or medCap
        if medCap == 100 then
            local badge = cnt > 1 and (cnt .. "x" .. rem .. "%") or (rem .. "%")
            return badge, math.max(0, math.min(1, rem / 100))
        end
        local total = (cnt - 1) * medCap + rem
        return tostring(total), math.max(0, math.min(1, rem / math.max(1, medCap)))
    end
    if NHFoods and NHFoods.byId and NHFoods.byId[kind] then
        local uses = NHFoods.byId[kind].uses or 2
        local rem = item.remaining or uses
        local total = (cnt - 1) * uses + rem
        return tostring(total), math.max(0, math.min(1, rem / math.max(1, uses)))
    end
    if NHEquipment and NHEquipment.links and NHEquipment.links[kind] then
        local maxU = NHEquipment.links[kind].uses or 20
        local rem = item.remaining or maxU
        return tostring(rem), math.max(0, math.min(1, rem / math.max(1, maxU)))
    end
    if NHRedRelics and NHRedRelics.types[kind] then
        local maxU = NHRedRelics.types[kind].uses or 1
        local rem = item.remaining or maxU
        return tostring(rem), math.max(0, math.min(1, rem / math.max(1, maxU)))
    end
    if cnt > 1 then
        return "x" .. tostring(cnt), nil
    end
    return "", nil
end

function W.view(state, storedViewFn, lang)
    if not open or not state then return nil end
    local cap = NHRigPockets and NHRigPockets.capacity(state) or 2
    local _, keyName = NHRigPockets and NHRigPockets.quickWheelKeyCode()
    local isZh = lang == "zh"
    local function tr(zh, en) return isZh and zh or en end
    local slots = {}
    local bySlot = {}
    for _, row in ipairs(state.rig or {}) do
        bySlot[row.slot or 1] = row
    end
    for i = 1, cap do
        local row = bySlot[i]
        if row and row.item then
            local sv = storedViewFn and storedViewFn(row) or {}
            local col, actionHint = categoryStyle(row.item.kind, row.item.subtype, tr)
            local badge, ratio = itemBadgeAndRatio(row.item)
            slots[i] = {
                slot = i,
                kind = row.item.kind,
                name = sv.name or row.item.kind,
                icon = sv.icon or row.item.icon,
                badge = badge,
                ratio = ratio,
                color = col,
                actionHint = actionHint,
                count = row.item.count or 1,
                remaining = row.item.remaining,
            }
        else
            slots[i] = { slot = i, empty = true }
        end
    end
    return {
        capacity = cap,
        keyName = keyName or "G",
        hovered = hoveredSlot,
        dxNorm = dxNorm,
        dyNorm = dyNorm,
        slots = slots,
    }
end

local function nonInt(gui, z)
    GuiOptionsAddForNextWidget(gui, GUI_OPTION.NonInteractive)
    GuiOptionsAddForNextWidget(gui, GUI_OPTION.NoPositionTween)
    GuiZSetForNextWidget(gui, z)
end

local function rect(gui, id, x, y, w, h, col, alpha, z)
    if w <= 0 or h <= 0 then return end
    nonInt(gui, z)
    GuiColorSetForNextWidget(gui, col[1], col[2], col[3], 1)
    GuiImage(gui, id, x, y, pixel, alpha, w, h)
end

local function measureW(gui, text, scale, isZh)
    if not text or text == "" then return 0 end
    local ws = GuiGetTextDimensions(gui, text, scale or 1)
    if isZh then
        local wf = GuiGetTextDimensions(gui, text, 1)
        if wf > ws then return wf end
    end
    return ws
end

local function fitText(gui, text, maxW, scale, isZh)
    if measureW(gui, text, scale, isZh) <= maxW then return text end
    local out = text
    while #out > 1 and measureW(gui, out .. "..", scale, isZh) > maxW do
        local i = #out
        while i > 1 and out:byte(i) >= 128 and out:byte(i) < 192 do i = i - 1 end
        out = out:sub(1, i - 1)
    end
    return out .. ".."
end

function W.draw(gui, view, sw, sh, tr)
    if not view or not sw or not sh or sw <= 0 or sh <= 0 then return end
    local isZh = tr("zh", "en") == "zh"
    local z = -9580
    local cx = math.floor(sw * 0.5)
    local cy = math.floor(sh * 0.5)
    local cap = view.capacity or 2
    local ringR = cap >= 8 and 62 or (cap >= 6 and 56 or 52)
    local nodeW, nodeH = 38, 30
    local angles = W.sectorAngles(cap)

    -- 1) Subtle radial guide spokes + highlighted pointer ray
    for i = 1, cap do
        local ang = angles[i]
        local isHov = (view.hovered == i)
        local s = view.slots[i]
        local col = (isHov and s and not s.empty and s.color) or (isHov and cCyan) or cMuted
        local rayAlpha = isHov and 0.80 or 0.18
        local rayLen = ringR - 14
        local sx0 = cx + math.cos(ang) * 14
        local sy0 = cy + math.sin(ang) * 14
        nonInt(gui, z + 2)
        GuiColorSetForNextWidget(gui, col[1], col[2], col[3], 1)
        GuiImage(gui, 8400 + i, sx0, sy0, rayTex, rayAlpha, rayLen / 64, isHov and 2 or 1, ang)
    end

    -- 2) Sector nodes arranged evenly around screen center
    for i = 1, cap do
        local ang = angles[i]
        local s = view.slots[i] or { slot = i, empty = true }
        local isHov = (view.hovered == i)
        local push = isHov and 3 or 0
        local nx = math.floor(cx + math.cos(ang) * (ringR + push) - nodeW * 0.5 + 0.5)
        local ny = math.floor(cy + math.sin(ang) * (ringR + push) - nodeH * 0.5 + 0.5)
        local idBase = 8420 + i * 12
        local accent = (not s.empty and s.color) or cMuted
        local fillCol = isHov and cBgHov or cBg
        local fillAlpha = isHov and 0.94 or (s.empty and 0.62 or 0.84)
        local borderAlpha = isHov and 0.98 or (s.empty and 0.30 or 0.62)

        -- Card backing + crisp border
        rect(gui, idBase, nx, ny, nodeW, nodeH, fillCol, fillAlpha, z)
        rect(gui, idBase + 1, nx, ny, nodeW, isHov and 2 or 1, accent, borderAlpha, z - 1)
        rect(gui, idBase + 2, nx, ny + nodeH - 1, nodeW, 1, accent, borderAlpha * 0.75, z - 1)
        rect(gui, idBase + 3, nx, ny, 1, nodeH, accent, borderAlpha * 0.80, z - 1)
        rect(gui, idBase + 4, nx + nodeW - 1, ny, 1, nodeH, accent, borderAlpha * 0.80, z - 1)

        -- Slot index pip top-left
        local idxStr = tostring(i)
        nonInt(gui, z - 3)
        GuiColorSetForNextWidget(gui, isHov and accent[1] or cMuted[1], isHov and accent[2] or cMuted[2], isHov and accent[3] or cMuted[3], isHov and 1 or 0.78)
        GuiText(gui, nx + 3, ny + 2, idxStr, 1, numFont, true)

        if not s.empty then
            -- Centered item icon
            if type(s.icon) == "string" and s.icon:match("%.png$") then
                local iw, ih = GuiGetImageDimensions(gui, s.icon)
                if iw and ih and iw > 0 and ih > 0 then
                    local zoom = math.min(18 / iw, 16 / ih, 1.0)
                    nonInt(gui, z - 2)
                    GuiImage(gui, idBase + 5, nx + (nodeW - iw * zoom) * 0.5, ny + 3 + (16 - ih * zoom) * 0.5,
                        s.icon, isHov and 1.0 or 0.90, zoom)
                end
            end
            -- Durability / count badge centered at bottom
            if s.badge and s.badge ~= "" then
                local bw = GuiGetTextDimensions(gui, s.badge, 1, 2, numFont, true)
                local bx = nx + math.floor((nodeW - bw) * 0.5)
                local by = ny + nodeH - 9
                nonInt(gui, z - 3)
                GuiColorSetForNextWidget(gui, cShadow[1], cShadow[2], cShadow[3], 0.90)
                GuiText(gui, bx + 1, by + 1, s.badge, 1, numFont, true)
                nonInt(gui, z - 4)
                GuiColorSetForNextWidget(gui, cWhite[1], cWhite[2], cWhite[3], 1)
                GuiText(gui, bx, by, s.badge, 1, numFont, true)
            end
            -- 1px durability hairline along bottom edge
            if s.ratio ~= nil then
                local trackW = nodeW - 4
                local fillW = math.max(1, math.floor(trackW * s.ratio + 0.5))
                rect(gui, idBase + 6, nx + 2, ny + nodeH - 2, trackW, 1, cShadow, 0.72, z - 3)
                rect(gui, idBase + 7, nx + 2, ny + nodeH - 2, fillW, 1, accent, isHov and 1.0 or 0.78, z - 4)
            end
        else
            local emptyTxt = tr("空", "-")
            local ew = measureW(gui, emptyTxt, 1, isZh)
            nonInt(gui, z - 3)
            GuiColorSetForNextWidget(gui, cMuted[1], cMuted[2], cMuted[3], 0.52)
            GuiText(gui, nx + math.floor((nodeW - ew) * 0.5), ny + 10, emptyTxt, 1)
        end
    end

    -- 3) Center Hub Info Pill (exact hovered telemetry or safe cancel hint)
    local hubW, hubH = 74, 30
    local hx = cx - math.floor(hubW * 0.5)
    local hy = cy - math.floor(hubH * 0.5)
    local hovSlot = view.hovered and view.slots[view.hovered]
    local hubAccent = (hovSlot and not hovSlot.empty and hovSlot.color) or cEmerald
    rect(gui, 8530, hx, hy, hubW, hubH, cBg, 0.90, z - 1)
    rect(gui, 8531, hx, hy, hubW, 1, hubAccent, 0.88, z - 2)
    rect(gui, 8532, hx, hy + hubH - 1, hubW, 1, hubAccent, 0.55, z - 2)
    rect(gui, 8533, hx, hy, 1, hubH, hubAccent, 0.55, z - 2)
    rect(gui, 8534, hx + hubW - 1, hy, 1, hubH, hubAccent, 0.55, z - 2)

    local tScale = isZh and 1.0 or 0.72
    if hovSlot and not hovSlot.empty then
        local title = fitText(gui, hovSlot.name or "", hubW - 6, tScale, isZh)
        local tw = measureW(gui, title, tScale, isZh)
        nonInt(gui, z - 4)
        GuiColorSetForNextWidget(gui, hubAccent[1], hubAccent[2], hubAccent[3], 1)
        GuiText(gui, cx - math.floor(tw * 0.5), hy + 4, title, tScale)

        local sub = (hovSlot.actionHint or tr("使用", "Use"))
            .. ((hovSlot.badge and hovSlot.badge ~= "") and (" " .. hovSlot.badge) or "")
        local subFit = fitText(gui, sub, hubW - 6, tScale, isZh)
        local swt = measureW(gui, subFit, tScale, isZh)
        nonInt(gui, z - 4)
        GuiColorSetForNextWidget(gui, cWhite[1], cWhite[2], cWhite[3], 0.92)
        GuiText(gui, cx - math.floor(swt * 0.5), hy + 16, subFit, tScale)
    elseif hovSlot and hovSlot.empty then
        local t1 = tr("空快捷槽", "Empty slot")
        local w1 = measureW(gui, t1, tScale, isZh)
        nonInt(gui, z - 4)
        GuiColorSetForNextWidget(gui, cMuted[1], cMuted[2], cMuted[3], 0.90)
        GuiText(gui, cx - math.floor(w1 * 0.5), hy + 4, t1, tScale)

        local t2 = tr("按Tab放入", "Tab to slot")
        local w2 = measureW(gui, t2, tScale, isZh)
        nonInt(gui, z - 4)
        GuiColorSetForNextWidget(gui, cMuted[1], cMuted[2], cMuted[3], 0.72)
        GuiText(gui, cx - math.floor(w2 * 0.5), hy + 16, t2, tScale)
    else
        local t1 = ("[%s]%s"):format(view.keyName or "G", tr("轮盘", "Wheel"))
        local w1 = measureW(gui, t1, tScale, isZh)
        nonInt(gui, z - 4)
        GuiColorSetForNextWidget(gui, cEmerald[1], cEmerald[2], cEmerald[3], 0.95)
        GuiText(gui, cx - math.floor(w1 * 0.5), hy + 4, t1, tScale)

        local t2 = tr("松开取消", "Release cancel")
        local w2 = measureW(gui, t2, tScale, isZh)
        nonInt(gui, z - 4)
        GuiColorSetForNextWidget(gui, cMuted[1], cMuted[2], cMuted[3], 0.80)
        GuiText(gui, cx - math.floor(w2 * 0.5), hy + 16, t2, tScale)
    end
end

NHQuickWheel = W
return W
