-- Dedicated Tactical Mode HUD & Dynamic Crosshair.
-- Rendered ONLY while Tactical Mode is active so Casting Mode stays clean and
-- the two modes are visually unmistakable at a glance.
local H = {}
local pixel = "mods/noita_hideout/files/support_card_pixel.png"
local spreadRayTex = "mods/noita_hideout/files/ui_spread_ray.png"
local skullTex = "mods/noita_hideout/files/ui_kill_skull.png"
local numFont = "data/fonts/font_small_numbers.xml"

local cCyan    = {0.28, 0.90, 1.00}
local cAds     = {0.46, 0.98, 0.84}
local cAmber   = {1.00, 0.68, 0.22}
local cOrange  = {1.00, 0.46, 0.18}
local cEmerald = {0.32, 0.96, 0.62}
local cGold    = {1.00, 0.86, 0.40}
local cCrimson = {1.00, 0.28, 0.26}
local cArmor   = {0.72, 0.86, 0.96}
local cShield  = {0.34, 0.78, 1.00}
local cMuted   = {0.58, 0.65, 0.72}
local cWhite   = {0.96, 0.98, 1.00}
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

-- Draws a smooth 1px gradient solid ray from (sx0, sy0) to (sx1, sy1) using ui_spread_ray.png (64x1).
local function drawSpreadRay(gui, id, sx0, sy0, sx1, sy1, color, alpha, z)
    local ddx, ddy = sx1 - sx0, sy1 - sy0
    local lenPx = math.sqrt(ddx * ddx + ddy * ddy)
    if lenPx < 4 or alpha <= 0.01 then return end
    local ang = math.atan2(ddy, ddx)
    local ox = sx0 + math.sin(ang) * 0.5
    local oy = sy0 - math.cos(ang) * 0.5
    nonInteractive(gui, z)
    GuiColorSetForNextWidget(gui, color[1], color[2], color[3], 1)
    GuiImage(gui, id, ox, oy, spreadRayTex, alpha, lenPx / 64, 1, ang)
end

-- Draws a 1px dark shadow behind a reticle stroke so it reads crisply over snow & fire.
local function tick(gui, id, x, y, w, h, color, alpha, z)
    rect(gui, id + 40, x + 1, y + 1, w, h, cShadow, alpha * 0.65, z + 1)
    rect(gui, id, x, y, w, h, color, alpha, z)
end

-- Measures real rendered width: Noita renders CJK (notosans_zhcn) at 1.0x even when scale < 1,
-- so measuring max(scaled, 1.0x) when Chinese is active prevents all CJK text overflow & overlap!
local function measureW(gui, text, scale, isZh)
    if not text or text == "" then return 0 end
    local wScaled = GuiGetTextDimensions(gui, text, scale or 1)
    if isZh then
        local wFull = GuiGetTextDimensions(gui, text, 1)
        if wFull > wScaled then return wFull end
    end
    return wScaled
end

local function fitText(gui, text, maxW, scale, isZh)
    local w = measureW(gui, text, scale, isZh)
    if w <= maxW then return text end
    local out = text
    while #out > 1 and measureW(gui, out .. "..", scale, isZh) > maxW do
        -- Trim UTF-8 safe character from end
        local i = #out
        while i > 1 and out:byte(i) >= 128 and out:byte(i) < 192 do i = i - 1 end
        out = out:sub(1, i - 1)
    end
    return out .. ".."
end

-- Draws a crisp 4-arm diagonal X hitmarker around (cx, cy) using pixel steps (zero font glyph issues!).
local function drawHitmarker(gui, cx, cy, hm, z)
    if not hm or (hm.alpha or 0) <= 0.02 then return end
    local tier = hm.tier or "flesh"
    local isKill = tier == "kill"
    local isBreak = tier == "shield_break"
    local col = isKill and cCrimson
        or isBreak and ((hm.age or 0) < 3 and cWhite or cShield)
        or tier == "shield" and cShield
        or tier == "armor" and cArmor
        or tier == "crit" and cGold
        or cWhite
    local kick = (hm.age or 0) < 3 and (isKill and 2 or 1) or 0
    local gap = (isKill and 3 or 2) + kick
    local arm = isKill and 5 or (isBreak and 4 or 3)
    local alpha = math.max(0.05, math.min(1, hm.alpha))
    local id = 7980
    local dirs = { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }
    for d = 1, 4 do
        local sx, sy = dirs[d][1], dirs[d][2]
        for k = 0, arm - 1 do
            local px = cx + sx * (gap + k)
            local py = cy + sy * (gap + k)
            -- Shadow + bright pixel
            rect(gui, id + 40, px + 1, py + 1, 1, 1, cShadow, alpha * 0.70, z + 1)
            rect(gui, id, px, py, 1, 1, col, alpha, z - 2)
            id = id + 1
            if isKill and k >= 1 and k <= arm - 2 then
                -- Extra punchy inner thickness for confirmed kill X!
                rect(gui, id, px - sx, py, 1, 1, col, alpha * 0.82, z - 2)
                id = id + 1
            end
        end
    end
    if isBreak and (hm.age or 0) < 4 then
        rect(gui, 8045, cx - 1, cy - 1, 3, 3, cWhite, alpha * 0.85, z - 3)
    end
end

-- Dynamic weapon-specific Tactical Crosshair framed outward around (mx, my).
function H.drawReticle(gui, player, tactical, ammo, katana, support, sw, sh, tr, combatFeedback)
    if not tactical or not tactical.active or not player then return end
    if ammo and ammo.menu then return end
    if NHQuickWheel and NHQuickWheel.isOpen and NHQuickWheel.isOpen() then return end
    if support and (support.menu or (support.call and support.call.phase == "aim")) then return end

    local wx, wy = cursorWorld(player)
    local cx, cy, cw, ch = GameGetCameraBounds()
    if not wx or not wy or not cw or cw <= 0 or ch <= 0 then return end
    local mx, my = math.floor((wx - cx) * sw / cw + 0.5), math.floor((wy - cy) * sh / ch + 0.5)
    if mx < 0 or mx > sw or my < 0 or my > sh then return end

    local family = tactical.family or "firearm"
    local z = -9600
    local badgeLabel, reloadProgress, badgeColor
    local hmX, hmY = mx, my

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
    elseif tactical.primary then
        -- Primary Weapons: true geometric spread radius + climbed impact dot + ADS / SR laser / LMG inertia!
        local p = tactical.primary
        local ix, iy = mx, my
        local climbed = (p.climbDeg or 0) > 0.25 and type(p.impactWorldX) == "number" and type(p.impactWorldY) == "number"
        if climbed then
            ix = math.max(4, math.min(sw - 4, math.floor((p.impactWorldX - cx) * sw / cw + 0.5)))
            iy = math.max(4, math.min(sh - 4, math.floor((p.impactWorldY - cy) * sh / ch + 0.5)))
        end
        hmX, hmY = ix, iy
        local distScreen = (p.aimDist or 80) * (sw / cw)
        local gap = math.max(4, math.min(48, math.floor(distScreen * math.tan(math.rad(p.spreadDeg or 1.5)) + 0.5)))
        local len = (p.ads or p.stabilizer) and 5 or 4
        local srCharged = (p.adsChargeRatio or 0) >= 0.999
        local col = (ammo and ammo.loading) and cAmber
            or (p.stabilizerDry and cCrimson)
            or (p.overclock and cCrimson)
            or (p.stabilizer and cWhite)
            or (srCharged and cGold)
            or (p.ads and cAds)
            or (p.sustained and cEmerald)
            or cCyan

        -- Dynamic gradient translucent spread preview cone (visible ONLY during fire + fade-out and ADS/Stabilizer)
        if (p.spreadPreviewAlpha or 0) > 0.015 and type(p.muzzleX) == "number" and type(p.muzzleY) == "number" then
            local baseAng = (p.aimAngle or 0) + (p.climbRad or 0)
            local halfRad = math.rad(math.max(0, p.spreadDeg or 0))
            local maxWorldLen = math.max(95, math.min(p.previewMaxRange or 210, math.max(p.aimDist or 120, 120) * 1.18))
            local rayCol = p.stabilizer and cWhite
                or p.overclock and cAmber
                or srCharged and cGold
                or p.ads and cAds
                or p.sustained and cEmerald
                or cCyan
            local rayAlpha = ((p.ads or p.stabilizer) and 0.62 or 0.54) * p.spreadPreviewAlpha
            local sx0 = (p.muzzleX - cx) * sw / cw
            local sy0 = (p.muzzleY - cy) * sh / ch
            if p.stabilizer or halfRad < math.rad(0.18) then
                local ex = p.muzzleX + math.cos(baseAng) * maxWorldLen
                local ey = p.muzzleY + math.sin(baseAng) * maxWorldLen
                if RaytraceSurfaces then
                    local hit, hx, hy = RaytraceSurfaces(p.muzzleX, p.muzzleY, ex, ey)
                    if hit then ex, ey = hx, hy end
                end
                local sx1 = (ex - cx) * sw / cw
                local sy1 = (ey - cy) * sh / ch
                drawSpreadRay(gui, 7820, sx0, sy0, sx1, sy1, rayCol, math.min(0.75, rayAlpha * 1.15), z + 3)
            else
                for idx, sign in ipairs({ -1, 1 }) do
                    local ang = baseAng + sign * halfRad
                    local ex = p.muzzleX + math.cos(ang) * maxWorldLen
                    local ey = p.muzzleY + math.sin(ang) * maxWorldLen
                    if RaytraceSurfaces then
                        local hit, hx, hy = RaytraceSurfaces(p.muzzleX, p.muzzleY, ex, ey)
                        if hit then ex, ey = hx, hy end
                    end
                    local sx1 = (ex - cx) * sw / cw
                    local sy1 = (ey - cy) * sh / ch
                    drawSpreadRay(gui, 7819 + idx, sx0, sy0, sx1, sy1, rayCol, rayAlpha, z + 3)
                end
            end
        end

        -- SR steady-aim laser sight line (clipped cleanly at walls)
        if p.ads and (p.adsChargeRatio or 0) > 0.01 and type(p.muzzleX) == "number" and type(p.muzzleY) == "number" then
            local tx, ty = p.impactWorldX or wx, p.impactWorldY or wy
            if RaytraceSurfaces then
                local hit, hx, hy = RaytraceSurfaces(p.muzzleX, p.muzzleY, tx, ty)
                if hit then tx, ty = hx, hy end
            end
            local sx0 = (p.muzzleX - cx) * sw / cw
            local sy0 = (p.muzzleY - cy) * sh / ch
            local sx1 = (tx - cx) * sw / cw
            local sy1 = (ty - cy) * sh / ch
            local laserCol = srCharged and cGold or cAds
            local laserAlpha = srCharged and 0.65 or (0.24 + 0.30 * p.adsChargeRatio)
            local steps = 14
            for s = 1, steps do
                local t = s / (steps + 1)
                local lx = math.floor(sx0 + (sx1 - sx0) * t + 0.5)
                local ly = math.floor(sy0 + (sy1 - sy0) * t + 0.5)
                if lx >= 0 and lx <= sw and ly >= 0 and ly <= sh then
                    rect(gui, 7800 + s, lx, ly, 1, 1, laserCol, laserAlpha, z + 2)
                end
            end
        end

        -- 4-way geometric spread arms centered on real impact point (ix, iy)
        tick(gui, 7850, ix, iy - gap - len, 1, len, col, 0.95, z) -- Top
        tick(gui, 7851, ix, iy + gap + 1,   1, len, col, 0.95, z) -- Bottom
        tick(gui, 7852, ix - gap - len, iy, len, 1, col, 0.95, z) -- Left
        tick(gui, 7853, ix + gap + 1,   iy, len, 1, col, 0.95, z) -- Right

        -- Precision center calibration dot (bright gold/amber when climbed, cyan-white in ADS/Stabilizer)
        if climbed then
            -- Subtle cursor reference pip at raw mouse position (mx, my) so player can pull down cleanly
            rect(gui, 7854, mx, my, 1, 1, cCyan, 0.50, z + 1)
            tick(gui, 7855, ix - 1, iy - 1, 2, 2, srCharged and cGold or cAmber, 0.94, z - 1)
        elseif p.stabilizer then
            tick(gui, 7855, ix, iy, 1, 1, cAds, 0.98, z - 1)
        elseif p.ads then
            tick(gui, 7855, ix, iy, 1, 1, srCharged and cGold or cAds, 0.95, z - 1)
        end

        -- LMG sustained-fire / Overclock / Stabilizer side indicator pips
        if p.overclock then
            tick(gui, 7856, ix - gap - len - 3, iy, 2, 1, cAmber, 0.94, z)
            tick(gui, 7857, ix + gap + len + 2, iy, 2, 1, cAmber, 0.94, z)
        elseif p.stabilizer then
            tick(gui, 7856, ix - gap - len - 3, iy, 2, 1, cAds, 0.92, z)
            tick(gui, 7857, ix + gap + len + 2, iy, 2, 1, cAds, 0.92, z)
        elseif p.sustained then
            tick(gui, 7856, ix - gap - len - 3, iy, 2, 1, cEmerald, 0.88, z)
            tick(gui, 7857, ix + gap + len + 2, iy, 2, 1, cEmerald, 0.88, z)
        end

        -- SR steady-aim charge gauge below reticle
        if p.ads and (p.adsChargeRatio or 0) > 0.01 then
            local barW = 20
            local bx, by = ix - 10, math.min(sh - 6, iy + gap + len + 4)
            rect(gui, 7860, bx - 1, by - 1, barW + 2, 4, cShadow, 0.80, z + 1)
            rect(gui, 7861, bx, by, barW, 2, cMuted, 0.40, z)
            local fill = math.max(1, math.floor(barW * math.min(1, p.adsChargeRatio) + 0.5))
            rect(gui, 7862, bx, by, fill, 2, srCharged and cGold or cAds, 0.96, z - 1)
        end

        if ammo then
            badgeLabel = ammo.powered and "∞" or tostring(ammo.rounds)
            reloadProgress = ammo.reloadProgress
            badgeColor = col
        end
    else
        -- Legacy Firearms (Revolver / Marksman Rifle): cyan 4-way split reticle with dynamic bloom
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

    if combatFeedback and combatFeedback.hitmarker then
        drawHitmarker(gui, hmX, hmY, combatFeedback.hitmarker, z)
    end

    -- Compact ammo, reload, jet fuel (ADS hover / Active Stabilizer / Tactical Mobility) & UB cooldown pill
    local mobFuel = tactical.mobility and tactical.mobility.showFuel and tactical.mobility.fuelRatio or nil
    local hoverFuel = (tactical.primary
        and (tactical.primary.hover or tactical.primary.stabilizer or tactical.primary.stabilizerDry)
        and tactical.primary.hoverFuelRatio) or mobFuel or nil
    local ubCdProgress = nil
    if tactical.primary and (tactical.primary.tacticalCd or 0) > 0 and (tactical.primary.tacticalCdMax or 0) > 0 then
        ubCdProgress = math.max(0, math.min(1, 1 - tactical.primary.tacticalCd / tactical.primary.tacticalCdMax))
    end
    if badgeLabel or reloadProgress or hoverFuel or ubCdProgress then
        local text = badgeLabel or ""
        local tw, th = 0, 7
        if text ~= "" then tw, th = GuiGetTextDimensions(gui, text, 1, 2, numFont, true) end
        local w = math.max(tw + 6, (reloadProgress or hoverFuel or ubCdProgress) and 22 or 0)
        local h = th + 3 + (reloadProgress and 3 or 0) + (hoverFuel and 3 or 0) + (ubCdProgress and 3 or 0)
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
        local barY = by + th + 3
        if reloadProgress then
            local trackW = w - 5
            rect(gui, 7872, bx + 3, barY, trackW, 2, cMuted, 0.45, z - 1)
            local fillW = math.floor(trackW * math.max(0, math.min(1, reloadProgress)) + 0.5)
            if fillW > 0 then
                rect(gui, 7873, bx + 3, barY, fillW, 2, cAmber, 0.96, z - 2)
            end
            barY = barY + 3
        end
        if hoverFuel then
            local trackW = w - 5
            rect(gui, 7874, bx + 3, barY, trackW, 2, cMuted, 0.40, z - 1)
            local fillW = math.floor(trackW * math.max(0, math.min(1, hoverFuel)) + 0.5)
            if fillW > 0 then
                rect(gui, 7875, bx + 3, barY, fillW, 2, hoverFuel < 0.22 and cCrimson or cAds, 0.96, z - 2)
            end
            barY = barY + 3
        end
        if ubCdProgress then
            local trackW = w - 5
            rect(gui, 7876, bx + 3, barY, trackW, 2, cMuted, 0.40, z - 1)
            local fillW = math.floor(trackW * ubCdProgress + 0.5)
            if fillW > 0 then
                rect(gui, 7877, bx + 3, barY, fillW, 2, cGold, 0.94, z - 2)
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

local compactClassLabels = {
    primary_ar         = { "步枪", "AR" },
    primary_smg        = { "冲锋", "SMG" },
    primary_sg         = { "霰弹", "SG" },
    primary_sr         = { "狙击", "SR" },
    primary_lmg        = { "机枪", "LMG" },
    scatter_revolver   = { "左轮", "REV" },
    marksman_rifle     = { "精确", "DMR" },
    hunting_bow        = { "猎弓", "BOW" },
    battle_staff       = { "战杖", "STF" },
    hf_blade           = { "太刀", "KAT" },
    hf_murasama        = { "村雨", "MRM" },
    dragon_king        = { "龙王", "DRG" },
    heavy_mg           = { "重机", "HMG" },
    auto_grenade       = { "榴弹", "AGL" },
    missile_launcher   = { "导弹", "MSL" },
    heavy_plasma       = { "裂解", "FIS" },
    railgun            = { "磁轨", "RAIL" },
    bfg                = { "BFG",  "BFG" },
    mini_nuke_launcher = { "微核", "NUKE" },
}

local function weaponClassTag(kind, tr)
    local pair = kind and compactClassLabels[kind]
    if pair then return tr(pair[1], pair[2]) end
    return weaponShortName(kind, tr)
end

-- Top-Left Compact Tactical Weapon & Ammo Rig Panel (ONLY in Tactical Mode when Tab is closed).
-- Width & Row 1 footprint match Noita's vanilla 8-slot quickbar (~172x20px) so surrounding terrain stays unobstructed:
--   * Row 1 (3 bays, 55x20px each): 100% solid dark card + weapon sprite as subtle background + high-contrast
--     foreground slot index, weapon class tag, and crisp pixel-number ammo/durability readout + 1px fill hairline.
--   * Row 2 (173x21px): Sleek translucent fire-control mode, ammo rig reserve, and [Wheel]/[Q]Casting hints.
function H.drawWeaponBar(gui, tactical, ammo, katana, sw, sh, tr, stormInset)
    if not tactical or not tactical.active then return end

    local isZh = tr("zh", "en") == "zh"
    local z = -9500
    local nativeX = (MagicNumbersGetValue and tonumber(MagicNumbersGetValue("UI_BARS_POS_X"))) or 20
    local nativeY = (MagicNumbersGetValue and tonumber(MagicNumbersGetValue("UI_BARS_POS_Y"))) or 20
    local cardW, cardH, cardGap = 56, 20, 2
    local cardsW = 3 * cardW + 2 * cardGap -- 172px
    local panelW = cardsW + 4              -- 176px: cleanly covers vanilla 8-slot quickbar (20..192) with 2px side margin
    local panelX = math.max(2, math.floor(nativeX - 2))
    local panelY = math.max(2, math.floor(nativeY - 1))
    local row1H = cardH + 2                -- 22px: exact vertical match to vanilla 20px slots + 1px border
    local row2H = 21
    local panelH = row1H + row2H
    local activeAccent = tactical.family == "support" and cAmber
        or tactical.family == "katana" and cEmerald or cCyan

    -- Row 1: 100% SOLID OPAQUE dark cover plate completely masking the vanilla 8-slot quickbar underneath
    rect(gui, 7895, panelX, panelY, panelW, row1H, cBg, 1.0, z + 1)
    -- Row 2: Light, airy translucent dark glass panel below the 3 opaque weapon cards
    rect(gui, 7894, panelX, panelY + row1H, panelW, row2H, cBg, 0.42, z + 1)
    -- Outer hairline borders
    rect(gui, 7896, panelX, panelY, panelW, 1, activeAccent, 0.90, z - 1)
    rect(gui, 7897, panelX, panelY + panelH - 1, panelW, 1, cMuted, 0.34, z - 1)
    rect(gui, 7898, panelX, panelY, 1, panelH, cMuted, 0.38, z - 1)
    rect(gui, 7899, panelX + panelW - 1, panelY, 1, panelH, cMuted, 0.32, z - 1)

    -- 1) Row 1: 3 Compact 55x20px Tactical Weapon Bays (Sprite Background + Foreground Class & Ammo)
    local leftX = panelX + 2
    local barY = panelY + 1
    local tagScale = isZh and 1.0 or 0.72
    for idx, slot in ipairs(tactical.slots or {}) do
        local cx = leftX + (idx - 1) * (cardW + cardGap)
        local cy = barY
        local idBase = 7910 + idx * 14
        local isAct = slot.active
        local hasItem = slot.kind ~= nil
        local isPrimary = hasItem and NHPrimaryWeapons and NHPrimaryWeapons.chassis[slot.kind] ~= nil
        local pQual = isPrimary and NHPrimaryWeapons.quality(slot.build) or nil
        local accent = (pQual and pQual.color)
            or (slot.bay == "weaponSupport" and cAmber)
            or (slot.family == "katana" and cEmerald) or cCyan
        local borderCol = isAct and accent or (pQual and pQual.color) or (hasItem and cMuted) or cShadow
        local borderAlpha = isAct and 0.98 or (pQual and 0.78) or (hasItem and 0.50) or 0.38
        local cardFill = isAct and { 0.08, 0.13, 0.20 } or hasItem and { 0.05, 0.08, 0.12 } or { 0.04, 0.06, 0.09 }

        -- 100% SOLID OPAQUE card fill so vanilla quickbar items NEVER bleed through
        rect(gui, idBase, cx, cy, cardW, cardH, cardFill, 1.0, z)
        rect(gui, idBase + 1, cx, cy, cardW, 1, borderCol, borderAlpha, z - 1)
        rect(gui, idBase + 2, cx, cy + cardH - 1, cardW, 1, borderCol, borderAlpha, z - 1)
        rect(gui, idBase + 3, cx, cy, 1, cardH, borderCol, borderAlpha, z - 1)
        rect(gui, idBase + 4, cx + cardW - 1, cy, 1, cardH, borderCol, borderAlpha, z - 1)
        if isAct then
            rect(gui, idBase + 5, cx + 1, cy + 1, 2, cardH - 2, accent, 0.98, z - 1)
        end

        if hasItem then
            -- Background Layer: weapon silhouette centered inside card at softened alpha
            local bgAlpha = isAct and 0.62 or 0.34
            if isPrimary and NHUI and NHUI._drawPrimaryLayers then
                NHUI._drawPrimaryLayers(gui, 55900 + idx * 10, cx + cardW * 0.5 + 1, cy + cardH * 0.5 + 0.5,
                    cardW - 8, cardH - 4, slot.kind, slot.build, bgAlpha, z - 2)
            elseif type(slot.icon) == "string" and slot.icon:match("%.png$") then
                local iw, ih = GuiGetImageDimensions(gui, slot.icon)
                if iw and ih and iw > 0 and ih > 0 then
                    local zoom = math.min((cardW - 10) / iw, (cardH - 4) / ih, 1.0)
                    nonInteractive(gui, z - 2)
                    GuiImage(gui, idBase + 6, cx + (cardW - iw * zoom) * 0.5, cy + (cardH - ih * zoom) * 0.5,
                        slot.icon, bgAlpha, zoom)
                end
            end
            -- Subtle dark scrim so foreground class label & pixel numbers pop crisply over bright sprites
            rect(gui, idBase + 7, cx + 3, cy + 1, cardW - 4, cardH - 3, cBg, isAct and 0.22 or 0.34, z - 3)

            -- Foreground Top-Left: Slot number + compact weapon class tag (with 1px shadow)
            local keyNum = tostring(slot.key or idx)
            local knW = GuiGetTextDimensions(gui, keyNum, 1, 2, numFont, true)
            local kCol = isAct and accent or cWhite
            nonInteractive(gui, z - 4)
            GuiColorSetForNextWidget(gui, cShadow[1], cShadow[2], cShadow[3], 0.85)
            GuiText(gui, cx + 5, cy + 3, keyNum, 1, numFont, true)
            nonInteractive(gui, z - 5)
            GuiColorSetForNextWidget(gui, kCol[1], kCol[2], kCol[3], 1)
            GuiText(gui, cx + 4, cy + 2, keyNum, 1, numFont, true)

            local clsX = cx + 4 + knW + 2
            local clsMaxW = math.max(12, (cx + cardW - 2) - clsX)
            local clsText = fitText(gui, weaponClassTag(slot.kind, tr), clsMaxW, tagScale, isZh)
            local nCol = (pQual and pQual.color) or (isAct and cWhite) or cMuted
            nonInteractive(gui, z - 4)
            GuiColorSetForNextWidget(gui, cShadow[1], cShadow[2], cShadow[3], 0.88)
            GuiText(gui, clsX + 1, cy + 2, clsText, tagScale)
            nonInteractive(gui, z - 5)
            GuiColorSetForNextWidget(gui, nCol[1], nCol[2], nCol[3], isAct and 1 or 0.88)
            GuiText(gui, clsX, cy + 1, clsText, tagScale)

            -- Foreground Bottom-Right: crisp pixel-number ammo / durability readout + 1px bottom fill bar
            local statText, fillRatio, isEmpty = "", nil, false
            if isAct and ammo and ammo.powered then
                statText, fillRatio = "∞", 1
            elseif slot.rounds ~= nil and slot.max and slot.max > 0 then
                statText = ("%d/%d"):format(slot.rounds, slot.max)
                fillRatio = math.max(0, math.min(1, slot.rounds / slot.max))
                isEmpty = slot.rounds <= 0
            elseif slot.remaining ~= nil and slot.max and slot.max > 0 then
                statText = ("%d/%d"):format(slot.remaining, slot.max)
                fillRatio = math.max(0, math.min(1, slot.remaining / slot.max))
                isEmpty = slot.remaining <= 0
            end
            if statText ~= "" then
                local stW = GuiGetTextDimensions(gui, statText, 1, 2, numFont, true)
                local stCol = isEmpty and cCrimson or (isAct and cWhite) or cArmor
                local stX = cx + cardW - 3 - stW
                local stY = cy + cardH - 8
                nonInteractive(gui, z - 4)
                GuiColorSetForNextWidget(gui, cShadow[1], cShadow[2], cShadow[3], 0.92)
                GuiText(gui, stX + 1, stY + 1, statText, 1, numFont, true)
                nonInteractive(gui, z - 5)
                GuiColorSetForNextWidget(gui, stCol[1], stCol[2], stCol[3], 1)
                GuiText(gui, stX, stY, statText, 1, numFont, true)
            end
            if fillRatio ~= nil then
                local trackW = cardW - 4
                local fillW = math.floor(trackW * fillRatio + 0.5)
                rect(gui, idBase + 8, cx + 2, cy + cardH - 2, trackW, 1, cShadow, 0.70, z - 4)
                if fillW > 0 then
                    rect(gui, idBase + 9, cx + 2, cy + cardH - 2, fillW, 1, isEmpty and cCrimson or accent, isAct and 0.95 or 0.55, z - 5)
                end
            end
        else
            local emptyTag = slot.bay == "weaponPrimary" and tr("1主武", "1 PRI")
                or slot.bay == "weaponMulti" and tr("2多功", "2 MLT")
                or tr("3支援", "3 SUP")
            local eW = measureW(gui, emptyTag, tagScale, isZh)
            nonInteractive(gui, z - 5)
            GuiColorSetForNextWidget(gui, cMuted[1], cMuted[2], cMuted[3], 0.65)
            GuiText(gui, cx + math.floor((cardW - eW) * 0.5), cy + 5, emptyTag, tagScale)
        end
    end

    -- Subtle divider between Row 1 (opaque weapon cards) and Row 2 (translucent fire-control & ammo rig strip)
    local infoY = panelY + row1H
    rect(gui, 7900, panelX + 2, infoY - 1, panelW - 4, 1, cMuted, 0.40, z - 1)

    -- 2) Row 2: Active Weapon Mode / Fire-Control Telemetry + Ammo Rig Reserve + Quick Wheel / Cast Hints
    local mob = tactical.mobility
    local mobTag = mob and mob.dashing and tr("垫步", "DASH")
        or mob and mob.sprinting and tr("冲刺", "SPRINT")
        or nil

    local statusText, statusCol = "", cWhite
    local hintText, hintCol = "", cGold

    if ammo and ammo.primary then
        local p = ammo.primary
        statusText = p.stabilizerDry and tr("制退耗尽", "Stab dry")
            or p.stabilizer and tr("主动制退", "Stabilizer")
            or p.overclock and tr("过载爆发", "Overclock")
            or ammo.powered and tr("堆芯供弹", "Reactor")
            or p.hover and tr("ADS悬停", "ADS Hover")
            or ((p.adsChargeRatio or 0) >= 0.999) and tr("稳瞄蓄满", "Charged")
            or p.sustained and tr("压制锁定", "Braced")
            or p.ads and tr("ADS瞄准", "ADS")
            or string.format(tr("1:%g", "1:%g"), p.ammoRatio or 1)
        statusCol = p.stabilizerDry and cCrimson or p.overclock and cAmber or p.stabilizer and cEmerald or cWhite

        if ammo.loading then
            hintText = tr("装填 %.1fs", "Rld %.1fs"):format(ammo.loading / 60)
            hintCol = cAmber
        elseif not p.slotC then
            hintText = tr("[右键]瞄准", "[RMB]ADS")
        elseif p.slotC == "tactical_overclock" then
            hintText = tr("[右键]过载", "[RMB]OC")
        elseif p.slotC == "tactical_stabilizer" then
            hintText = tr("[右键]稳枪", "[RMB]Stab")
        else
            local modC = NHPrimaryWeapons and NHPrimaryWeapons.modules.slotC[p.slotC]
            local modLabel = modC and tr(modC.tagZh, modC.tagEn) or tr("下挂", "UB")
            if (p.tacticalCd or 0) > 0 then
                hintText = tr("%s %.1fs", "%s %.1fs"):format(modLabel, p.tacticalCd / 60)
                hintCol = cMuted
            else
                hintText = tr("[右键]%s", "[RMB]%s"):format(modLabel)
            end
        end
        if not ammo.loading and not ammo.powered then
            hintText = hintText .. tr(" [R]换弹", " [R]")
        end
    elseif ammo and not ammo.katana and ammo.modes and ammo.modes[ammo.index] then
        local mode = ammo.modes[ammo.index]
        local modeStatus
        if ammo.powered then
            modeStatus = tr("堆芯", "Core")
        elseif mode.costs then
            local level = ammo.charge or 0
            modeStatus = tr("蓄%d/%d", "Ch%d/%d"):format(level, #mode.costs - 1)
        elseif mode.cost == 0 then
            modeStatus = ammo.charge and tr("蓄%d/3", "Ch%d/3"):format(ammo.charge) or tr("免费", "Free")
        else
            modeStatus = tr("%d发", "%d"):format(math.floor((ammo.rounds or 0) / mode.cost))
        end
        statusText = tr(mode.zh, mode.en) .. " " .. modeStatus
        if ammo.loading then
            hintText = tr("装填 %.1fs", "Rld %.1fs"):format(ammo.loading / 60)
            hintCol = cAmber
        else
            hintText = ("[%s]%s"):format(ammo.keyName or "B", tr("模式", "Mode"))
            if not ammo.powered then hintText = hintText .. tr(" [R]换弹", " [R]") end
        end
    elseif katana then
        local blade = NHKatanas and NHKatanas.types and NHKatanas.types[katana.kind]
        statusText = blade and tr(blade.zh, blade.en) or tr("太刀", "Katana")
        if katana.plunder then
            statusText = tr("斩夺就绪", "Zandatsu")
            statusCol = cEmerald
        elseif katana.stasis then
            statusText = tr("滞空", "Stasis")
            statusCol = cCyan
        elseif katana.slaying then
            statusText = tr("斩龙 %ds", "Slayer %ds"):format(math.ceil(katana.slaying / 60))
            statusCol = cGold
        end
        if ammo and ammo.modes and ammo.modes[ammo.index] then
            hintText = ("[%s]%s"):format(ammo.keyName or "B", tr(ammo.modes[ammo.index].zh, ammo.modes[ammo.index].en))
        else
            hintText = tr("近战架势", "Blade")
        end
        hintCol = katana.plunder and cEmerald or cGold
    elseif tactical.family == "support" then
        statusText = weaponShortName(tactical.kind, tr)
        statusCol = cAmber
        if tactical.supportRemaining and tactical.supportCapacity then
            hintText = tr("弹药 %d/%d", "Ord %d/%d"):format(tactical.supportRemaining, tactical.supportCapacity)
        else
            hintText = tr("支援就绪", "Ready")
        end
    else
        statusText = tr("未装备武器", "No weapon")
        statusCol = cMuted
        hintText = tr("[Tab]装配", "[Tab]Equip")
        hintCol = cMuted
    end

    if mobTag then
        statusText = mobTag .. " " .. statusText
        statusCol = mob.dashing and cCyan or cAds
    end

    -- Ammo Rig Reserve readout (flush right on Row 2a)
    local resVal = (ammo and ammo.reserve ~= nil) and ammo.reserve or (tactical.reserve or 0)
    local rigText
    local rigCol = (ammo and ammo.powered) and cCyan or (resVal > 0 and cGold or cMuted)
    if ammo and ammo.powered then
        rigText = tr("备弹 ∞", "Res INF")
    else
        rigText = tr("备弹 ", "Res ") .. tostring(resVal)
        if tactical.rigMax and tactical.rigMax > 0 then
            rigText = rigText .. "/" .. tostring(tactical.rigMax)
        end
        if (tactical.ammoPackUses or 0) > 0 then
            rigText = rigText .. (" +%d"):format(tactical.ammoPackUses)
        end
    end

    local lineScale = isZh and 1.0 or 0.70
    local hintScale = isZh and 1.0 or 0.68
    local rigW = measureW(gui, rigText, lineScale, isZh)
    local leftPad = panelX + 3
    local rightEdge = panelX + panelW - 3

    -- Sub-line 1: Active Weapon Status (flush left) + Ammo Rig Reserve (flush right)
    local maxStatusW = math.max(28, (rightEdge - rigW - 5) - leftPad)
    local stFitted = fitText(gui, statusText, maxStatusW, lineScale, isZh)
    nonInteractive(gui, z - 5)
    GuiColorSetForNextWidget(gui, statusCol[1], statusCol[2], statusCol[3], 1)
    GuiText(gui, leftPad, infoY + 1, stFitted, lineScale)

    nonInteractive(gui, z - 5)
    GuiColorSetForNextWidget(gui, rigCol[1], rigCol[2], rigCol[3], 1)
    GuiText(gui, rightEdge - rigW, infoY + 1, rigText, lineScale)

    -- Sub-line 2: Controls / Reload Hint (flush left) + [G]轮盘 [Q]施法 (flush right)
    local wKey = tactical.wheelKeyName or (NHRigPockets and select(2, NHRigPockets.quickWheelKeyCode())) or "G"
    local qText = ("[%s]%s"):format(tactical.keyName or "Q", tr("施法", "Cast"))
    local wText = ("[%s]%s"):format(wKey, tr("轮盘", "Whl"))
    local qW = measureW(gui, qText, hintScale, isZh)
    local wW = measureW(gui, wText, hintScale, isZh)
    local rightPillW = wW + 4 + qW
    local maxHintW = (rightEdge - rightPillW - 4) - leftPad
    if maxHintW >= 24 then
        local hFitted = fitText(gui, hintText, maxHintW, hintScale, isZh)
        nonInteractive(gui, z - 5)
        GuiColorSetForNextWidget(gui, hintCol[1], hintCol[2], hintCol[3], 0.95)
        GuiText(gui, leftPad, infoY + 11, hFitted, hintScale)
    end

    nonInteractive(gui, z - 5)
    GuiColorSetForNextWidget(gui, cEmerald[1], cEmerald[2], cEmerald[3], 0.92)
    GuiText(gui, rightEdge - rightPillW, infoY + 11, wText, hintScale)

    nonInteractive(gui, z - 5)
    GuiColorSetForNextWidget(gui, activeAccent[1], activeAccent[2], activeAccent[3], 0.90)
    GuiText(gui, rightEdge - qW, infoY + 11, qText, hintScale)
end

-- Bottom-Right Killfeed (strictly above Storm Cycle Timer bar) + Center-Lower BF1/HD2 Kill Streak Skull Counter.
function H.drawCombatFeedback(gui, player, fb, sw, sh, tr, stormInset, tacticalActive, open)
    if not fb then return end
    local z = -9024

    -- Fallback reticle hitmarker when a bombardment hits/kills while player is in Casting Mode
    if not open and not tacticalActive and player and fb.hitmarker then
        local wx, wy = cursorWorld(player)
        local cx, cy, cw, ch = GameGetCameraBounds()
        if wx and wy and cw and cw > 0 and ch > 0 then
            local mx = math.floor((wx - cx) * sw / cw + 0.5)
            local my = math.floor((wy - cy) * sh / ch + 0.5)
            if mx >= 0 and mx <= sw and my >= 0 and my <= sh then
                drawHitmarker(gui, mx, my, fb.hitmarker, -9030)
            end
        end
    end

    if open then return end

    -- 1) Bottom-Right Killfeed stacked upward cleanly ABOVE Storm Cycle Timer bar
    local feed = fb.killfeed
    if feed and #feed > 0 then
        local isZh = tr("zh", "en") == "zh"
        local stormH = (stormInset and stormInset > 0) and (stormInset + 5) or 10
        local baseY = sh - stormH
        local rightX = sw - 8
        local rowH, rowGap = 11, 2
        local textScale = isZh and 1.0 or 0.76
        local total = #feed
        for i = 1, total do
            local r = feed[i]
            local alpha = math.max(0.02, math.min(1, r.alpha or 1))
            local wName = tr(r.weaponZh, r.weaponEn)
            local tag = tr(r.tagZh or "", r.tagEn or "")
            if tag ~= "" then wName = wName .. " [" .. tag .. "]" end
            local vName = (r.victim == "$FALLBACK_HOSTILE") and tr("敌对目标", "Hostile") or (r.victim or tr("目标", "Hostile"))
            vName = fitText(gui, vName, 92, textScale, isZh)
            local multText = (r.count and r.count > 1) and (" x" .. tostring(r.count)) or ""

            local wW = measureW(gui, wName, textScale, isZh)
            local vW = measureW(gui, vName, textScale, isZh)
            local mW = multText ~= "" and measureW(gui, multText, textScale, isZh) or 0
            local sepW = 9
            local padL, padR = 5, 4
            local pillW = math.floor(padL + wW + sepW + vW + mW + padR + 0.5)
            local slideX = math.floor((1 - (r.slide or 1)) * 14 + 0.5)
            local px = rightX - pillW + slideX
            local rankFromBottom = total - i + 1
            local py = baseY - rankFromBottom * rowH - (rankFromBottom - 1) * rowGap
            local col = r.color or cCyan
            local idBase = 8100 + i * 10

            -- Translucent dark tactical glass pill + quality accent bars
            rect(gui, idBase, px, py, pillW, rowH, cBg, 0.76 * alpha, z + 1)
            rect(gui, idBase + 1, px, py, 2, rowH, col, 0.94 * alpha, z)
            rect(gui, idBase + 2, px + pillW - 1, py, 1, rowH, cCrimson, 0.78 * alpha, z)
            if (r.flash or 0) > 0.02 then
                rect(gui, idBase + 3, px, py, pillW, rowH, cWhite, 0.24 * r.flash * alpha, z - 1)
            end

            -- Weapon name (quality-colored)
            local curX = px + padL
            nonInteractive(gui, z - 2)
            GuiColorSetForNextWidget(gui, col[1], col[2], col[3], alpha)
            GuiText(gui, curX, py + 1, wName, textScale)
            curX = curX + wW

            -- Crisp red miniature kill divider mark (vector pixel, zero missing glyphs!)
            local sx = curX + 4
            local sy = py + 5
            rect(gui, idBase + 4, sx - 1, sy - 1, 1, 1, cCrimson, 0.92 * alpha, z - 2)
            rect(gui, idBase + 5, sx + 1, sy - 1, 1, 1, cCrimson, 0.92 * alpha, z - 2)
            rect(gui, idBase + 6, sx,     sy,     1, 1, cCrimson, 0.98 * alpha, z - 2)
            rect(gui, idBase + 7, sx - 1, sy + 1, 1, 1, cCrimson, 0.92 * alpha, z - 2)
            rect(gui, idBase + 8, sx + 1, sy + 1, 1, 1, cCrimson, 0.92 * alpha, z - 2)
            curX = curX + sepW

            -- Victim name (clean off-white)
            nonInteractive(gui, z - 2)
            GuiColorSetForNextWidget(gui, cWhite[1], cWhite[2], cWhite[3], 0.95 * alpha)
            GuiText(gui, curX, py + 1, vName, textScale)

            -- Multi-kill fold badge (" x2", " x3"...)
            if multText ~= "" then
                nonInteractive(gui, z - 2)
                GuiColorSetForNextWidget(gui, cGold[1], cGold[2], cGold[3], alpha)
                GuiText(gui, curX + vW, py + 1, multText, textScale)
            end
        end
    end

    -- 2) Center-Lower Battlefield 1 / Helldivers 2 Kill Streak Skull Counter
    local st = fb.streak
    if st and (st.count or 0) > 0 and (st.alpha or 0) > 0.02 then
        local count = st.count
        local alpha = math.max(0.02, math.min(1, st.alpha))
        local pop = st.pop or 0
        -- 4-tier escalating Helldivers 2 color progression (1-4 white -> 5-9 gold -> 10-19 orange-red -> 20+ crimson)
        local tierCol = count >= 20 and cCrimson
            or count >= 10 and cOrange
            or count >= 5 and cGold
            or cWhite
        local accentCol = count >= 20 and cCrimson
            or count >= 10 and cAmber
            or count >= 5 and cGold
            or cCyan

        local bottomSafe = 26
        local centerX = math.floor(sw * 0.5)
        local centerY = math.min(math.floor(sh * 0.68), sh - bottomSafe - 16)

        local numText = "x" .. tostring(count)
        local numScale = 1.05 + pop * 0.24
        local numW, numH = GuiGetTextDimensions(gui, numText, numScale)
        local skullScale = 1.0 + pop * 0.28
        local skullW = 14 * skullScale
        local skullH = 14 * skullScale
        local gap = 3
        local totalW = skullW + gap + numW
        local startX = math.floor(centerX - totalW * 0.5 + 0.5)

        -- Subtle sleek dark backdrop strip + bright pop halo
        local bgW = math.max(36, math.floor(totalW + 14))
        local bgH = 18
        local bgX = math.floor(centerX - bgW * 0.5)
        local bgY = math.floor(centerY - bgH * 0.5)
        rect(gui, 8180, bgX, bgY, bgW, bgH, cBg, 0.54 * alpha, z + 1)
        if pop > 0.05 then
            rect(gui, 8181, bgX, bgY, bgW, bgH, tierCol, 0.24 * pop * alpha, z)
        end
        -- Crisp thin bottom accent + shrinking combo window bar
        local timerFrac = math.max(0, math.min(1, 1 - (st.age or 0) / 270))
        rect(gui, 8182, bgX + 2, bgY + bgH - 2, bgW - 4, 1, cMuted, 0.30 * alpha, z)
        local fillW = math.max(1, math.floor((bgW - 4) * timerFrac + 0.5))
        rect(gui, 8183, math.floor(centerX - fillW * 0.5), bgY + bgH - 2, fillW, 1, accentCol, 0.92 * alpha, z - 1)

        -- Center-anchored popping Skull icon
        local sx = math.floor(startX + 0.5)
        local sy = math.floor(centerY - skullH * 0.5 - 1 + 0.5)
        nonInteractive(gui, z - 2)
        local rTint = pop > 0.45 and 1 or tierCol[1]
        local gTint = pop > 0.45 and 1 or tierCol[2]
        local bTint = pop > 0.45 and 1 or tierCol[3]
        GuiColorSetForNextWidget(gui, rTint, gTint, bTint, alpha)
        GuiImage(gui, 8184, sx, sy, skullTex, alpha, skullScale, skullScale)

        -- Bold drop-shadowed kill count ("x1", "x5", "x12"...)
        local tx = math.floor(startX + skullW + gap + 0.5)
        local ty = math.floor(centerY - numH * 0.5 - 1 + 0.5)
        nonInteractive(gui, z - 1)
        GuiColorSetForNextWidget(gui, cShadow[1], cShadow[2], cShadow[3], 0.85 * alpha)
        GuiText(gui, tx + 1, ty + 1, numText, numScale)
        nonInteractive(gui, z - 2)
        GuiColorSetForNextWidget(gui, rTint, gTint, bTint, alpha)
        GuiText(gui, tx, ty, numText, numScale)
    end
end

return H
