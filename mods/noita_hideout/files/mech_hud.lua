-- Top-Left Compact ACV Tactical Mech HUD & Field Embark Prompt (Stage 4).
-- Anchored directly over Noita's vanilla 8-slot quickbar with a 100% solid opaque top cover
-- (z = -9500) so vanilla quickbar icons never bleed through while piloting.
-- Displays Shield, Armor (with Doomed [E] Eject / [C] Nuclear Eject alarm), EN Reactor,
-- Dash pips, Cruise / Core Active badges, Hand Weapon Mag/Reserve + Reload bar, Shoulder Weapon
-- (incl. CIWS [ON] / CD), and live Arms (RMB) / Body (Q) / Core (C) telemetry.

local dmz = dofile("mods/noita_hideout/files/ui_dmz.lua")
local spreadRayTex = "mods/noita_hideout/files/ui_spread_ray.png"
local H = {}

local function drawSpreadRay(gui, id, sx0, sy0, sx1, sy1, r, g, b, alpha, z)
    local ddx, ddy = sx1 - sx0, sy1 - sy0
    local lenPx = math.sqrt(ddx * ddx + ddy * ddy)
    if lenPx < 4 or alpha <= 0.01 then return end
    local ang = math.atan2(ddy, ddx)
    local ox = sx0 + math.sin(ang) * 0.5
    local oy = sy0 - math.cos(ang) * 0.5
    if GuiOptionsAddForNextWidget and GUI_OPTION then
        GuiOptionsAddForNextWidget(gui, GUI_OPTION.NonInteractive)
        GuiOptionsAddForNextWidget(gui, GUI_OPTION.NoPositionTween)
    end
    GuiZSetForNextWidget(gui, z)
    GuiColorSetForNextWidget(gui, r, g, b, 1)
    GuiImage(gui, id, ox, oy, spreadRayTex, alpha, lenPx / 64, 1, ang)
end

local function drawMechSpreadLines(gui, sp, sw, sh)
    if not sp or (sp.alpha or 0) <= 0.015 or not GameGetCameraBounds then return end
    if type(sp.muzzleX) ~= "number" or type(sp.muzzleY) ~= "number" then return end
    local cx, cy, cw, ch = GameGetCameraBounds()
    if not cw or cw <= 0 or not ch or ch <= 0 then return end
    local baseAng = sp.aimAngle or 0
    local halfRad = math.rad(math.max(0, sp.spreadDeg or 0))
    local maxWorldLen = math.max(95, math.min(sp.maxRange or 230, math.max(sp.aimDist or 140, 120) * 1.18))
    local r, g, b = 0.28, 0.90, 1.00
    if sp.fireControl then r, g, b = 0.88, 1.00, 0.94
    elseif sp.overdrive then r, g, b = 1.00, 0.84, 0.34
    elseif sp.energy then r, g, b = 0.42, 0.92, 1.00 end
    local rayAlpha = (sp.fireControl and 0.64 or 0.54) * sp.alpha
    local sx0 = (sp.muzzleX - cx) * sw / cw
    local sy0 = (sp.muzzleY - cy) * sh / ch
    local z = -55
    if halfRad < math.rad(0.18) then
        local ex = sp.muzzleX + math.cos(baseAng) * maxWorldLen
        local ey = sp.muzzleY + math.sin(baseAng) * maxWorldLen
        if RaytraceSurfaces then
            local hit, hx, hy = RaytraceSurfaces(sp.muzzleX, sp.muzzleY, ex, ey)
            if hit then ex, ey = hx, hy end
        end
        drawSpreadRay(gui, 9645, sx0, sy0, (ex - cx) * sw / cw, (ey - cy) * sh / ch, r, g, b, math.min(0.76, rayAlpha * 1.15), z)
    else
        for idx, sign in ipairs({ -1, 1 }) do
            local ang = baseAng + sign * halfRad
            local ex = sp.muzzleX + math.cos(ang) * maxWorldLen
            local ey = sp.muzzleY + math.sin(ang) * maxWorldLen
            if RaytraceSurfaces then
                local hit, hx, hy = RaytraceSurfaces(sp.muzzleX, sp.muzzleY, ex, ey)
                if hit then ex, ey = hx, hy end
            end
            drawSpreadRay(gui, 9645 + idx, sx0, sy0, (ex - cx) * sw / cw, (ey - cy) * sh / ch, r, g, b, rayAlpha, z)
        end
    end
end

local function drawBar(gui, baseId, x, y, w, h, ratio, r, g, b, z)
    ratio = math.max(0, math.min(1, ratio or 0))
    dmz.rect(gui, baseId, x, y, w, h, 0.08, 0.10, 0.14, 0.90, z)
    if ratio > 0 then
        dmz.rect(gui, baseId + 1, x + 1, y + 1, math.max(1, (w - 2) * ratio), math.max(1, h - 2), r, g, b, 0.95, z - 1)
    end
end

local function fmtCd(cd, activeSec, activeLabel, tr)
    if (activeSec or 0) > 0.05 then
        return activeLabel .. string.format(" %.1fs", activeSec)
    elseif (cd or 0) > 0.1 then
        return string.format("%.1fs", cd)
    end
    return tr("就绪", "RDY")
end

local function drawAutoTargetLaser(gui, v, sw, sh)
    local t = v.autoTarget
    if not t or not GameGetCameraBounds then return end
    if type(v.autoMuzzleX) ~= "number" or type(v.autoMuzzleY) ~= "number" then return end
    local cx, cy, cw, ch = GameGetCameraBounds()
    if not cw or cw <= 0 or not ch or ch <= 0 then return end
    local sx0 = (v.autoMuzzleX - cx) * sw / cw
    local sy0 = (v.autoMuzzleY - cy) * sh / ch
    local sx1 = (t.x - cx) * sw / cw
    local sy1 = (t.y - cy) * sh / ch
    local guard = v.autoStance == "guard"
    drawSpreadRay(gui, 9648, sx0, sy0, sx1, sy1, guard and 1.0 or 0.34, guard and 0.72 or 0.90, guard and 0.24 or 1.0, guard and 0.42 or 0.28, -56)
end

function H.draw(gui, v, sw, sh, tr)
    if not v then return end
    local scale = sw < 520 and 0.85 or 1.0

    -- On-foot Auto-Titan status badge, targeting laser & nearby [E] Embark prompt
    if not v.piloting then
        drawAutoTargetLaser(gui, v, sw, sh)
        if v.parked then
            local stLbl = v.autoStance == "guard" and tr("驻守", "GUARD") or tr("跟随", "FOLLOW")
            local armPct = (v.maxArmor or 1) > 0 and math.floor((v.armor or 0) * 100 / v.maxArmor + 0.5) or 0
            local statusMsg = string.format(tr("自动泰坦[%s] 甲%d%% %dm  [X]切换", "Auto-Titan[%s] ARM %d%% %dm [X]"),
                stLbl, armPct, math.floor((v.distance or 0) / 10))
            if v.domeActive then statusMsg = statusMsg .. tr(" (穹顶)", " (Dome)") end
            local swT, shT = GuiGetTextDimensions(gui, statusMsg, scale * 0.82)
            local sx = (sw - swT) * 0.5 - 5 * scale
            local sy = sh * 0.76
            dmz.rect(gui, 9604, sx, sy, swT + 10 * scale, shT + 4 * scale, 0.05, 0.08, 0.13, 0.78, -85)
            local isG = v.autoStance == "guard"
            dmz.border(gui, 9605, sx, sy, swT + 10 * scale, shT + 4 * scale, isG and 0.96 or 0.30, isG and 0.74 or 0.84, isG and 0.26 or 0.96, 0.86, -86)
            GuiZSetForNextWidget(gui, -87)
            GuiColorSetForNextWidget(gui, isG and 1.0 or 0.78, isG and 0.88 or 0.96, isG and 0.55 or 1.0, 1)
            GuiText(gui, sx + 5 * scale, sy + 2 * scale, statusMsg, scale * 0.82)
        end
        if v.canEmbark then
            local msg = tr("[E] 登机驾驶机甲", "[E] Embark Mech")
            if v.domeActive then msg = msg .. tr(" (穹顶护盾)", " (Dome Shield)") end
            local tw, th = GuiGetTextDimensions(gui, msg, scale)
            local bx = (sw - tw) * 0.5 - 6 * scale
            local by = sh * 0.70
            dmz.rect(gui, 9600, bx, by, tw + 12 * scale, th + 6 * scale, 0.05, 0.09, 0.14, 0.88, -85)
            dmz.border(gui, 9601, bx, by, tw + 12 * scale, th + 6 * scale, 0.30, 0.86, 0.96, 0.92, -86)
            GuiZSetForNextWidget(gui, -87)
            GuiColorSetForNextWidget(gui, 0.85, 0.97, 1.0, 1)
            GuiText(gui, bx + 6 * scale, by + 3 * scale, msg, scale)
        end
        return
    end

    -- Top-Left Compact ACV Pilot HUD: 100% solid opaque top band covering vanilla 8-slot quickbar
    local nativeX = (MagicNumbersGetValue and tonumber(MagicNumbersGetValue("UI_BARS_POS_X"))) or 20
    local nativeY = (MagicNumbersGetValue and tonumber(MagicNumbersGetValue("UI_BARS_POS_Y"))) or 20
    local ox = math.max(2, math.floor(nativeX - 2))
    local oy = math.max(2, math.floor(nativeY - 1))
    local pw = math.max(196, math.floor(210 * scale))
    local ph = math.floor(72 * scale)
    local z = -9500
    local frame = GameGetFrameNum and GameGetFrameNum() or 0
    local flashRed = v.doomed and ((math.floor(frame / 8) % 2) == 0)
    local topSolidH = math.max(24, math.floor(24 * scale))

    dmz.rect(gui, 9609, ox, oy, pw, topSolidH, flashRed and 0.28 or 0.05, 0.07, 0.10, 1.0, z + 1)
    dmz.rect(gui, 9610, ox, oy + topSolidH, pw, ph - topSolidH, flashRed and 0.26 or 0.05, 0.07, 0.10, 0.88, z + 1)
    dmz.border(gui, 9611, ox, oy, pw, ph,
        flashRed and 1.0 or (v.coreActiveKind and 0.98 or (v.cruise and 0.32 or 0.36)),
        flashRed and 0.25 or (v.coreActiveKind and 0.80 or (v.cruise and 0.90 or 0.72)),
        flashRed and 0.20 or (v.coreActiveKind and 0.25 or (v.cruise and 1.0 or 0.82)), 0.92, z - 1)

    local pad = 5 * scale
    local x = ox + pad
    local y = oy + 4 * scale
    local innerW = pw - pad * 2

    -- Row 1: Shield + Armor Bars
    local halfW = (innerW - 4 * scale) * 0.5
    local shRatio = (v.maxShield or 0) > 0 and (v.shield / v.maxShield) or 0
    local armRatio = (v.maxArmor or 1) > 0 and (v.armor / v.maxArmor) or 0
    drawBar(gui, 9620, x, y + 9 * scale, halfW, 4 * scale, shRatio, 0.28, 0.82, 0.98, z - 2)
    drawBar(gui, 9622, x + halfW + 4 * scale, y + 9 * scale, halfW, 4 * scale, armRatio,
        v.doomed and 0.96 or (armRatio < 0.30 and 0.95 or 0.92),
        v.doomed and 0.22 or (armRatio < 0.30 and 0.42 or 0.78),
        v.doomed and 0.20 or 0.30, z - 2)

    GuiZSetForNextWidget(gui, z - 4)
    GuiColorSetForNextWidget(gui, 0.58, 0.92, 1.0, 1)
    GuiText(gui, x, y, string.format(tr("盾 %d/%d", "SHD %d/%d"), v.shield, v.maxShield), scale * 0.84)
    GuiZSetForNextWidget(gui, z - 4)
    if v.doomed then
        GuiColorSetForNextWidget(gui, 1.0, 0.32, 0.25, 1)
        GuiText(gui, x + halfW + 4 * scale, y, string.format(tr("濒毁 %.1fs [E弹/C核]", "DOOM %.1fs E/C"), v.doomedSec), scale * 0.80)
    else
        GuiColorSetForNextWidget(gui, 0.98, 0.88, 0.54, 1)
        GuiText(gui, x + halfW + 4 * scale, y, string.format(tr("甲 %d/%d", "ARM %d/%d"), v.armor, v.maxArmor), scale * 0.84)
    end
    y = y + 15 * scale

    -- Row 2: EN Bar + Dash Pips + Cruise / Active Core Badge
    local enW = innerW * 0.52
    local enRatio = (v.enMax or 1) > 0 and (v.en / v.enMax) or 0
    drawBar(gui, 9624, x, y + 8 * scale, enW, 4 * scale, enRatio, v.cruise and 0.35 or 0.30, v.cruise and 0.95 or 0.68, 1.0, z - 2)
    GuiZSetForNextWidget(gui, z - 4)
    GuiColorSetForNextWidget(gui, 0.72, 0.88, 1.0, 1)
    GuiText(gui, x, y, string.format("EN %d/%d", v.en, v.enMax), scale * 0.82)

    local pipX = x + enW + 5 * scale
    for i = 1, math.max(1, v.dashMax or 1) do
        local full = i <= (v.dashCharges or 0)
        dmz.rect(gui, 9630 + i, pipX + (i - 1) * 10 * scale, y + 5 * scale, 8 * scale, 6 * scale,
            full and 0.95 or 0.16, full and 0.78 or 0.20, full and 0.30 or 0.26, 0.92, z - 3)
    end
    if v.coreActiveKind then
        local cBadge = string.format(tr("[核心 %.1fs]", "[CORE %.1fs]"), v.coreActiveSec or 0)
        local cw = GuiGetTextDimensions(gui, cBadge, scale * 0.82)
        GuiZSetForNextWidget(gui, z - 4)
        GuiColorSetForNextWidget(gui, 1.0, 0.82, 0.28, 1)
        GuiText(gui, ox + pw - pad - cw, y + 1 * scale, cBadge, scale * 0.82)
    elseif v.cruise then
        local cLbl = tr("[巡航]", "[CRUISE]")
        local cw = GuiGetTextDimensions(gui, cLbl, scale * 0.84)
        GuiZSetForNextWidget(gui, z - 4)
        GuiColorSetForNextWidget(gui, 0.38, 0.96, 1.0, 1)
        GuiText(gui, ox + pw - pad - cw, y + 1 * scale, cLbl, scale * 0.84)
    end
    y = y + 15 * scale

    -- Row 3: Active Hand (Mag/Reserve or Reload) + Shoulder Weapon (Ammo / CIWS [ON] / CD) + Core %
    local hp = v.parts and v.parts.handPrimary
    local hb = v.parts and v.parts.handBay
    local shPart = v.parts and v.parts.shoulder
    local curHand = (v.activeHand == "bay" and hb) or hp
    local handName = curHand and tr(curHand.shortZh, curHand.shortEn) or "-"
    local handAmmo = ""
    if curHand then
        if curHand.ammoType == "energy" then
            handAmmo = "EN"
        elseif v.reloading then
            handAmmo = tr("装填", "RLD")
        else
            local magN = v.mag and (v.activeHand == "bay" and v.mag.bay or v.mag.primary)
            local resN = v.ammo and (v.activeHand == "bay" and v.ammo.bay or v.ammo.primary) or 0
            local regPlus = (v.ammoRegening and (v.activeHand == "bay" and v.ammoRegening.bay or v.ammoRegening.primary)) and "+" or ""
            if magN ~= nil and (curHand.magSize or 0) > 0 then
                handAmmo = string.format("%d/%d%s", magN, resN, regPlus)
            else
                handAmmo = tostring(resN) .. regPlus
            end
        end
    end
    local shTxt = "-"
    if shPart then
        local shPlus = (v.ammoRegening and v.ammoRegening.shoulder) and "+" or ""
        local shAmmo = tostring((v.ammo and v.ammo.shoulder) or 0) .. shPlus
        if shPart.id == "sw_ciws" then
            shTxt = tr(shPart.shortZh, shPart.shortEn) .. " " .. shAmmo .. (v.ciwsActive and "[ON]" or "")
        elseif (v.shoulderCd or 0) > 0.1 then
            shTxt = string.format("%s %.0fs", tr(shPart.shortZh, shPart.shortEn), v.shoulderCd)
        else
            shTxt = tr(shPart.shortZh, shPart.shortEn) .. " " .. shAmmo
        end
    end
    local coreTxt = v.coreActiveKind and tr("C:超载!", "C:ON!")
        or ((v.coreCharge or 0) >= 100 and tr("C:就绪!", "C:READY!") or string.format("C:%d%%", v.coreCharge or 0))

    GuiZSetForNextWidget(gui, z - 4)
    GuiColorSetForNextWidget(gui, 0.96, 0.94, 0.86, 1)
    GuiText(gui, x, y, string.format("[%s]%s %s  B:%s", v.activeHand == "bay" and "2" or "1", handName, handAmmo, shTxt), scale * 0.78)
    local cw = GuiGetTextDimensions(gui, coreTxt, scale * 0.78)
    GuiZSetForNextWidget(gui, z - 4)
    GuiColorSetForNextWidget(gui, (v.coreCharge or 0) >= 100 and 1.0 or 0.82, (v.coreCharge or 0) >= 100 and 0.85 or 0.86, (v.coreCharge or 0) >= 100 and 0.30 or 0.88, 1)
    GuiText(gui, ox + pw - pad - cw, y, coreTxt, scale * 0.78)
    y = y + 12 * scale

    -- Row 4: Live Arms (RMB) & Body (Q) Cooldowns / Active Badges (or Reload Progress Bar)
    if v.reloading then
        drawBar(gui, 9638, x, y + 1 * scale, innerW, 6 * scale, v.reloadFrac or 0, 0.95, 0.82, 0.30, z - 3)
        GuiZSetForNextWidget(gui, z - 5)
        GuiColorSetForNextWidget(gui, 1, 1, 1, 1)
        GuiText(gui, x + 4 * scale, y - 1 * scale, tr("弹舱装填中...", "Reloading..."), scale * 0.74)
    else
        local armTag = v.armsActiveKind == "vortex_shield"
            and string.format(tr("漩涡x%d", "VTXx%d"), v.vortexCaught or 0)
            or fmtCd(v.armsActiveCd, v.armsActiveSec, tr("锁稳", "LOCK"), tr)
        local bodyLbl = v.bodyActiveKind == "optical_camo" and tr("隐身", "CLK")
            or (v.bodyActiveKind == "electric_smoke" and tr("烟雾", "SMK") or tr("过载", "OVR"))
        local bodyTag = fmtCd(v.bodyActiveCd, v.bodyActiveSec, bodyLbl, tr)
        GuiZSetForNextWidget(gui, z - 4)
        GuiColorSetForNextWidget(gui, 0.74, 0.92, 0.98, 1)
        GuiText(gui, x, y, string.format(tr("右键:%s  Q:%s  %s巡航  长按E下机", "RMB:%s  Q:%s  %s:CRS  HoldE"), armTag, bodyTag, v.cruiseKey or "V"), scale * 0.74)
    end
    y = y + 11 * scale

    -- Row 5: Disembark Hold Progress Bar (only drawn while holding E)
    if (v.holdDisembarkFrac or 0) > 0.05 then
        drawBar(gui, 9640, x, y + 1 * scale, innerW, 7 * scale, v.holdDisembarkFrac, 0.95, 0.72, 0.28, z - 3)
        GuiZSetForNextWidget(gui, z - 5)
        GuiColorSetForNextWidget(gui, 1, 1, 1, 1)
        GuiText(gui, x + 4 * scale, y - 1 * scale, tr("正在脱离驾驶舱...", "Disembarking..."), scale * 0.76)
    end

    -- World-Space Dynamic Fading Spread Preview Lines (visible during fire + fade-out / lock)
    if v.spreadPreview then
        drawMechSpreadLines(gui, v.spreadPreview, sw, sh)
    end
end

return H
