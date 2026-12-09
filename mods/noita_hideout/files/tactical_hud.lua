-- Dedicated Tactical Mode HUD & Dynamic Crosshair.
-- Rendered ONLY while Tactical Mode is active so Casting Mode stays clean and
-- the two modes are visually unmistakable at a glance.
local H = {}
local pixel = "data/ui_gfx/1px_white.png"
local numFont = "data/fonts/font_small_numbers.xml"

local cCyan    = {0.28, 0.90, 1.00}
local cAmber   = {1.00, 0.68, 0.22}
local cEmerald = {0.32, 0.96, 0.62}
local cGold    = {1.00, 0.86, 0.40}
local cCrimson = {1.00, 0.34, 0.30}
local cMuted   = {0.58, 0.65, 0.72}
local cWhite   = {0.94, 0.97, 1.00}
local cBg      = {0.06, 0.09, 0.13}
local cShadow  = {0.03, 0.04, 0.06}

local function cursorWorld(player)
    if GameGetIsGamepadConnected and GameGetIsGamepadConnected() then
        local shooter = EntityGetFirstComponentIncludingDisabled(player, "PlatformShooterPlayerComponent")
        if shooter and ComponentGetValue2(shooter, "mHasGamepadControlsPrev") then
            local controls = EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
            if controls then return ComponentGetValue2(controls, "mGamePadCursorInWorld") end
        end
    end
    return DEBUG_GetMouseWorld()
end

local function nonInteractive(gui, z)
    GuiOptionsAddForNextWidget(gui, GUI_OPTION.NonInteractive)
    GuiOptionsAddForNextWidget(gui, GUI_OPTION.NoPositionTween)
    GuiZSetForNextWidget(gui, z)
end

local function rect(gui, id, x, y, w, h, color, alpha, z)
    if w <= 0 or h <= 0 then return end
    nonInteractive(gui, z)
    GuiColorSetForNextWidget(gui, color[1], color[2], color[3], 1)
    GuiImage(gui, id, x, y, pixel, alpha, w, h)
end

-- Draws a 1px dark shadow behind a reticle stroke so it reads crisply over snow & fire.
local function tick(gui, id, x, y, w, h, color, alpha, z)
    rect(gui, id + 40, x + 1, y + 1, w, h, cShadow, alpha * 0.65, z + 1)
    rect(gui, id, x, y, w, h, color, alpha, z)
end

local function fitText(gui, text, maxW, scale)
    local w = GuiGetTextDimensions(gui, text, scale)
    if w <= maxW then return text end
    local out = text
    while #out > 1 and GuiGetTextDimensions(gui, out .. "..", scale) > maxW do
        -- Trim UTF-8 safe character from end
        local i = #out
        while i > 1 and out:byte(i) >= 128 and out:byte(i) < 192 do i = i - 1 end
        out = out:sub(1, i - 1)
    end
    return out .. ".."
end

-- Dynamic weapon-specific Tactical Crosshair framed outward around (mx, my).
function H.drawReticle(gui, player, tactical, ammo, katana, support, sw, sh, tr)
    if not tactical or not tactical.active or not player then return end
    if ammo and ammo.menu then return end
    if support and (support.menu or (support.call and support.call.phase == "aim")) then return end

    local wx, wy = cursorWorld(player)
    local cx, cy, cw, ch = GameGetCameraBounds()
    if not wx or not wy or not cw or cw <= 0 or ch <= 0 then return end
    local mx, my = math.floor((wx - cx) * sw / cw + 0.5), math.floor((wy - cy) * sh / ch + 0.5)
    if mx < 0 or mx > sw or my < 0 or my > sh then return end

    local family = tactical.family or "firearm"
    local z = -9030
    local badgeLabel, reloadProgress, badgeColor

    if family == "support" then
        -- Heavy Support Ordnance: bold amber fire-control L-brackets
        local r = 8
        local arm = 4
        local low = (tactical.supportRemaining or 0) <= 1
        local col = low and ((GameGetFrameNum() % 18 < 9) and cCrimson or cAmber) or cAmber
        -- Top-left bracket
        tick(gui, 7850, mx - r, my - r, arm, 1, col, 0.95, z)
        tick(gui, 7851, mx - r, my - r, 1, arm, col, 0.95, z)
        -- Top-right bracket
        tick(gui, 7852, mx + r - arm + 1, my - r, arm, 1, col, 0.95, z)
        tick(gui, 7853, mx + r, my - r, 1, arm, col, 0.95, z)
        -- Bottom-left bracket
        tick(gui, 7854, mx - r, my + r, arm, 1, col, 0.95, z)
        tick(gui, 7855, mx - r, my + r - arm + 1, 1, arm, col, 0.95, z)
        -- Bottom-right bracket
        tick(gui, 7856, mx + r - arm + 1, my + r, arm, 1, col, 0.95, z)
        tick(gui, 7857, mx + r, my + r - arm + 1, 1, arm, col, 0.95, z)
        -- Side rangefinder pips
        tick(gui, 7858, mx - r - 3, my, 2, 1, col, 0.78, z)
        tick(gui, 7859, mx + r + 2, my, 2, 1, col, 0.78, z)
        if tactical.supportRemaining then
            badgeLabel = tostring(tactical.supportRemaining)
            badgeColor = low and cCrimson or cAmber
        end
    elseif family == "katana" then
        -- Katana: sharp emerald/gold/crimson tactical blade framing chevrons
        local charge = katana and katana.charge or 0
        local col = (katana and katana.plunder and cEmerald)
            or (katana and katana.stasis and cCyan)
            or (katana and katana.preparing and cGold)
            or (charge >= 1 and cCrimson)
            or cEmerald
        local r = math.max(5, math.floor(8 - charge * 2 + 0.5))
        -- 4 diagonal corner blade ticks
        tick(gui, 7850, mx - r, my - r + 1, 2, 1, col, 0.92, z)
        tick(gui, 7851, mx - r + 1, my - r, 1, 2, col, 0.92, z)
        tick(gui, 7852, mx + r - 1, my - r + 1, 2, 1, col, 0.92, z)
        tick(gui, 7853, mx + r - 1, my - r, 1, 2, col, 0.92, z)
        tick(gui, 7854, mx - r, my + r - 1, 2, 1, col, 0.92, z)
        tick(gui, 7855, mx - r + 1, my + r - 1, 1, 2, col, 0.92, z)
        tick(gui, 7856, mx + r - 1, my + r - 1, 2, 1, col, 0.92, z)
        tick(gui, 7857, mx + r - 1, my + r - 1, 1, 2, col, 0.92, z)
        -- Charge bar below reticle while holding slash/Blade Mode
        if charge > 0.08 then
            local barW = 18
            local bx, by = mx - 9, my + r + 4
            rect(gui, 7860, bx - 1, by - 1, barW + 2, 4, cShadow, 0.80, z + 1)
            rect(gui, 7861, bx, by, barW, 2, cMuted, 0.45, z)
            local fill = math.max(1, math.floor(barW * math.min(1, charge) + 0.5))
            rect(gui, 7862, bx, by, fill, 2, col, 0.96, z - 1)
        end
        if ammo then
            badgeLabel = ammo.powered and "∞" or tostring(ammo.rounds)
            reloadProgress = ammo.reloadProgress
            badgeColor = cEmerald
        elseif katana and katana.remaining then
            badgeLabel = tostring(katana.remaining)
            badgeColor = cGold
        end
    elseif family == "charge" then
        -- Hunting Bow / Battle Staff: tightening cyan->gold brackets + 3-segment charge gauge
        local level = ammo and ammo.charge or 0
        local r = math.max(5, 8 - level)
        local col = level >= 3 and cGold or level >= 1 and cEmerald or cCyan
        tick(gui, 7850, mx - r, my - 3, 1, 7, col, 0.92, z)
        tick(gui, 7851, mx + r, my - 3, 1, 7, col, 0.92, z)
        tick(gui, 7852, mx - r, my - 3, 3, 1, col, 0.92, z)
        tick(gui, 7853, mx - r, my + 3, 3, 1, col, 0.92, z)
        tick(gui, 7854, mx + r - 2, my - 3, 3, 1, col, 0.92, z)
        tick(gui, 7855, mx + r - 2, my + 3, 3, 1, col, 0.92, z)
        -- 3-tier charge segments underneath
        if ammo and ammo.charge ~= nil then
            local segW, segGap = 5, 2
            local startX = mx - math.floor((3 * segW + 2 * segGap) / 2)
            local segY = my + r + 3
            for s = 1, 3 do
                local lit = level >= s
                rect(gui, 7860 + s, startX + (s - 1) * (segW + segGap), segY, segW, 2,
                    lit and (s == 3 and cGold or cCyan) or cMuted, lit and 0.95 or 0.40, z)
            end
        end
        if ammo then
            badgeLabel = ammo.powered and "∞" or tostring(ammo.rounds)
            reloadProgress = ammo.reloadProgress
            badgeColor = col
        end
    else
        -- Firearms (Revolver / Marksman Rifle / future Primary): cyan 4-way split reticle with dynamic bloom
        local gap = 5 + math.floor((tactical.bloom or 0) * 6 + 0.5)
        local len = 4
        local col = (ammo and ammo.loading) and cAmber or cCyan
        tick(gui, 7850, mx, my - gap - len, 1, len, col, 0.95, z) -- Top
        tick(gui, 7851, mx, my + gap + 1,   1, len, col, 0.95, z) -- Bottom
        tick(gui, 7852, mx - gap - len, my, len, 1, col, 0.95, z) -- Left
        tick(gui, 7853, mx + gap + 1,   my, len, 1, col, 0.95, z) -- Right
        if ammo then
            badgeLabel = ammo.powered and "∞" or tostring(ammo.rounds)
            reloadProgress = ammo.reloadProgress
            badgeColor = col
        end
    end

    -- Compact ammo & reload pill cleanly offset bottom-right of reticle
    if badgeLabel or reloadProgress then
        local text = badgeLabel or ""
        local tw, th = 0, 7
        if text ~= "" then tw, th = GuiGetTextDimensions(gui, text, 1, 2, numFont, true) end
        local w = math.max(tw + 6, reloadProgress and 22 or 0)
        local h = th + 3 + (reloadProgress and 3 or 0)
        local bx = math.floor(mx + 10 + w <= sw and mx + 10 or mx - 10 - w)
        local by = math.floor(my + 8 + h <= sh and my + 8 or my - 8 - h)
        rect(gui, 7870, bx, by, w, h, cBg, 0.80, z + 1)
        rect(gui, 7871, bx, by, 1, h, badgeColor or cCyan, 0.90, z)
        if text ~= "" then
            nonInteractive(gui, z - 1)
            local col = badgeColor or cWhite
            GuiColorSetForNextWidget(gui, col[1], col[2], col[3], 1)
            GuiText(gui, bx + 3, by + 1, text, 1, numFont, true)
        end
        if reloadProgress then
            local trackW = w - 5
            rect(gui, 7872, bx + 3, by + h - 3, trackW, 2, cMuted, 0.45, z - 1)
            local fillW = math.floor(trackW * math.max(0, math.min(1, reloadProgress)) + 0.5)
            if fillW > 0 then
                rect(gui, 7873, bx + 3, by + h - 3, fillW, 2, cAmber, 0.96, z - 2)
            end
        end
    end
end

local function weaponShortName(kind, tr)
    if not kind then return "" end
    local d = (NHFirearms and NHFirearms.items[kind])
        or (NHKatanas and NHKatanas.types[kind])
        or (NHGuns and NHGuns.types[kind])
    if d and d.zh and d.en then return tr(d.zh, d.en) end
    return kind
end

-- Bottom-center 3-slot DMZ Tactical Weapon Bar + Tactical Mode Badge (ONLY in Tactical Mode).
function H.drawWeaponBar(gui, tactical, ammo, katana, sw, sh, tr, stormInset)
    if not tactical or not tactical.active then return end

    local z = -9015
    local cardW, cardH, cardGap = 64, 20, 4
    local totalW = 3 * cardW + 2 * cardGap
    local leftX = math.floor((sw - totalW) * 0.5)
    local bottomMargin = (stormInset and stormInset > 0) and (stormInset + 6) or 8
    local barY = sh - bottomMargin - cardH
    local badgeH = 10
    local badgeY = barY - badgeH - 2

    -- 1) Tactical Mode Top Badge ("TACTICAL // 战术模式  [Q] 切回施法")
    local badgeText = tr(
        ("战术模式  //  [%s] 切回施法"):format(tactical.keyName or "Q"),
        ("TACTICAL MODE  //  [%s] Casting"):format(tactical.keyName or "Q")
    )
    local bScale = 0.72
    local bw = math.min(totalW, GuiGetTextDimensions(gui, badgeText, bScale) + 12)
    local bx = math.floor((sw - bw) * 0.5)
    local activeAccent = tactical.family == "support" and cAmber
        or tactical.family == "katana" and cEmerald or cCyan
    rect(gui, 7900, bx, badgeY, bw, badgeH, cBg, 0.84, z)
    rect(gui, 7901, bx, badgeY, bw, 1, activeAccent, 0.92, z - 1)
    rect(gui, 7902, bx, badgeY, 2, badgeH, activeAccent, 0.95, z - 1)
    rect(gui, 7903, bx + bw - 2, badgeY, 2, badgeH, activeAccent, 0.95, z - 1)
    nonInteractive(gui, z - 2)
    GuiColorSetForNextWidget(gui, activeAccent[1], activeAccent[2], activeAccent[3], 1)
    local btw = GuiGetTextDimensions(gui, badgeText, bScale)
    GuiText(gui, bx + (bw - btw) * 0.5, badgeY + 1, badgeText, bScale)

    -- 2) 3 Horizontal Translucent Weapon Bay Cards
    for idx, slot in ipairs(tactical.slots or {}) do
        local cx = leftX + (idx - 1) * (cardW + cardGap)
        local cy = barY
        local idBase = 7910 + idx * 12
        local isAct = slot.active
        local hasItem = slot.kind ~= nil
        local accent = slot.bay == "weaponSupport" and cAmber
            or slot.family == "katana" and cEmerald or cCyan
        local borderCol = isAct and accent or hasItem and cMuted or cShadow
        local borderAlpha = isAct and 0.95 or hasItem and 0.55 or 0.35
        local bgAlpha = isAct and 0.88 or hasItem and 0.68 or 0.48

        -- Glass background + 1px tactical hairline border
        rect(gui, idBase, cx, cy, cardW, cardH, cBg, bgAlpha, z)
        rect(gui, idBase + 1, cx, cy, cardW, 1, borderCol, borderAlpha, z - 1)
        rect(gui, idBase + 2, cx, cy + cardH - 1, cardW, 1, borderCol, borderAlpha, z - 1)
        rect(gui, idBase + 3, cx, cy, 1, cardH, borderCol, borderAlpha, z - 1)
        rect(gui, idBase + 4, cx + cardW - 1, cy, 1, cardH, borderCol, borderAlpha, z - 1)
        if isAct then
            -- Active top-left power bar highlight
            rect(gui, idBase + 5, cx + 1, cy + 1, 2, cardH - 2, accent, 0.96, z - 1)
        end

        -- Keycap index "[1]" / "[2]" / "[3]"
        local keyLabel = "[" .. slot.key .. "]"
        nonInteractive(gui, z - 2)
        local kCol = isAct and accent or hasItem and cWhite or cMuted
        GuiColorSetForNextWidget(gui, kCol[1], kCol[2], kCol[3], 1)
        GuiText(gui, cx + 4, cy + 1, keyLabel, 0.68)

        if hasItem then
            -- Icon at left below/next to keycap
            if type(slot.icon) == "string" and slot.icon:match("%.png$") then
                local iw, ih = GuiGetImageDimensions(gui, slot.icon)
                if iw and ih and iw > 0 and ih > 0 then
                    local zoom = math.min(13 / iw, 11 / ih, 1)
                    nonInteractive(gui, z - 2)
                    GuiImage(gui, idBase + 6, cx + 4 + (13 - iw * zoom) * 0.5, cy + 9 + (10 - ih * zoom) * 0.5,
                        slot.icon, isAct and 1 or 0.72, zoom)
                end
            end
            -- Weapon name (top-right next to keycap)
            local nameText = fitText(gui, weaponShortName(slot.kind, tr), cardW - 18, 0.66)
            nonInteractive(gui, z - 2)
            local nCol = isAct and cWhite or cMuted
            GuiColorSetForNextWidget(gui, nCol[1], nCol[2], nCol[3], 1)
            GuiText(gui, cx + 16, cy + 1, nameText, 0.66)

            -- Ammo / durability readout (bottom-right)
            local statText = ""
            if isAct and ammo and ammo.powered then
                statText = "∞"
            elseif slot.rounds ~= nil and slot.max then
                statText = ("%d/%d"):format(slot.rounds, slot.max)
            elseif slot.remaining ~= nil and slot.max then
                statText = ("%d/%d"):format(slot.remaining, slot.max)
            else
                statText = tr(slot.shortZh, slot.shortEn)
            end
            local statScale = 0.68
            local stW = GuiGetTextDimensions(gui, statText, statScale)
            nonInteractive(gui, z - 2)
            local stCol = isAct and accent or cMuted
            GuiColorSetForNextWidget(gui, stCol[1], stCol[2], stCol[3], 1)
            GuiText(gui, cx + cardW - 3 - stW, cy + 10, statText, statScale)
        else
            local emptyLabel = slot.reserved
                and tr("主武器·预留", "Primary·Rsv")
                or tr(slot.zh, slot.en)
            local eScale = 0.66
            local eText = fitText(gui, emptyLabel, cardW - 18, eScale)
            nonInteractive(gui, z - 2)
            GuiColorSetForNextWidget(gui, cMuted[1], cMuted[2], cMuted[3], 0.65)
            GuiText(gui, cx + 16, cy + 6, eText, eScale)
        end
    end
end

return H
