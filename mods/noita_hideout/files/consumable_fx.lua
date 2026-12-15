-- Unified Visual & Audio Feedback Engine for Consumables (Injectors, Medical/Surgery Kits, Food)
-- plus Field Perception container compass renderer.
-- Uses 100% cosmetic particles (GameCreateCosmeticParticle, force_create=false), verified vanilla FMOD audio,
-- and existing ui_edge_grad_* screen-edge vignette textures (zero entity clutter, zero lag).
local F = {}

local G_SEQ  = "nh_cfx_seq"
local G_DATA = "nh_cfx_data"

local texTop   = "mods/noita_hideout/files/ui_edge_grad_top.png"
local texBot   = "mods/noita_hideout/files/ui_edge_grad_bottom.png"
local texLeft  = "mods/noita_hideout/files/ui_edge_grad_left.png"
local texRight = "mods/noita_hideout/files/ui_edge_grad_right.png"
local pixel    = "mods/noita_hideout/files/support_card_pixel.png"

local function nowFrame()
    return GameGetFrameNum and GameGetFrameNum() or 0
end

local function playerPos(player)
    if player and player ~= 0 and (not EntityGetIsAlive or EntityGetIsAlive(player)) and EntityGetTransform then
        return EntityGetTransform(player)
    end
end

local function playCue(bank, event, x, y)
    if GamePlaySound then
        GamePlaySound(bank, event, x or 0, y or 0)
    end
end

local function publishPulse(r, g, b, alpha, frames, tagText)
    if not GlobalsGetValue or not GlobalsSetValue then return end
    local seq = (tonumber(GlobalsGetValue(G_SEQ, "0")) or 0) + 1
    local frame = nowFrame()
    GlobalsSetValue(G_DATA, ("%d|%.3f|%.3f|%.3f|%.3f|%d|%s"):format(
        frame, r or 0.3, g or 0.9, b or 0.6, alpha or 0.30, frames or 24, tagText or ""))
    GlobalsSetValue(G_SEQ, tostring(seq))
end

local function emitRing(x, y, mat, count, speedMin, speedMax, yBias, lifeMin, lifeMax)
    if not GameCreateCosmeticParticle or not x or not y then return end
    for i = 1, count do
        local ang = (i / count) * math.pi * 2 + ((i % 3) - 1) * 0.12
        local spd = speedMin + ((i * 37) % 100) / 100 * (speedMax - speedMin)
        GameCreateCosmeticParticle(mat, x, y - 5, 1,
            math.cos(ang) * spd, math.sin(ang) * spd + (yBias or 0),
            0, lifeMin or 0.18, lifeMax or 0.38, false, true, false, false, 0, 28)
    end
end

local function emitRise(x, y, mat, count, spreadX, speedY)
    if not GameCreateCosmeticParticle or not x or not y then return end
    for i = 1, count do
        local ox = ((i - (count + 1) * 0.5) / math.max(1, count)) * spreadX * 2
        local vx = ((i % 3) - 1) * 14
        local vy = -(speedY + (i % 4) * 10)
        GameCreateCosmeticParticle(mat, x + ox, y - 3 - (i % 3) * 2, 1,
            vx, vy, 0, 0.22, 0.44, false, true, false, false, 0, -18)
    end
end

-- === 1) Cast Lifecycle (Injectors, Medkits, Bandages, Surgery Kits) ===
function F.onCastStart(player, kind, subtype)
    local x, y = playerPos(player)
    if not x then return end
    if kind == "dose" then
        local d = NHInjectors and NHInjectors.get(subtype)
        playCue("data/audio/Desktop/ui.bank", "ui/item_equipped", x, y)
        emitRise(x, y, (d and d.spark) or "spark_teal", 5, 6, 24)
    elseif (NHMedkits and NHMedkits.types[kind]) or (NHSurgeryKits and NHSurgeryKits.types[kind]) then
        playCue("data/audio/Desktop/ui.bank", "ui/button_click", x, y)
        local isSurg = NHSurgeryKits and NHSurgeryKits.types[kind] ~= nil
        emitRise(x, y, isSurg and "spark_teal" or "spark_green", 4, 6, 18)
    end
end

function F.onCastTick(player, kind, subtype, elapsed, total)
    if not elapsed or elapsed <= 0 or (elapsed % 18) ~= 0 then return end
    local x, y = playerPos(player)
    if not x then return end
    if kind == "dose" then
        local d = NHInjectors and NHInjectors.get(subtype)
        emitRise(x, y, (d and d.spark) or "spark_teal", 2, 5, 22)
    elseif NHSurgeryKits and NHSurgeryKits.types[kind] then
        emitRise(x, y, "spark_teal", 3, 7, 20)
        if elapsed % 36 == 0 then
            playCue("data/audio/Desktop/ui.bank", "ui/item_move_over_slot", x, y)
        end
    elseif NHMedkits and NHMedkits.types[kind] then
        local mat = kind == "bandage" and "spark_white" or "spark_green"
        emitRise(x, y, mat, 2, 6, 18)
        if elapsed % 36 == 0 then
            playCue("data/audio/Desktop/ui.bank", "ui/item_move_over_slot", x, y)
        end
    end
end

function F.onCastInterrupt(player, kind)
    local x, y = playerPos(player)
    if not x then return end
    playCue("data/audio/Desktop/ui.bank", "ui/button_denied", x, y)
    publishPulse(0.95, 0.24, 0.24, 0.20, 12, "")
end

-- === 2) Completion Events ===
function F.onInjectorComplete(player, def)
    local x, y = playerPos(player)
    if not x or not def then return end
    playCue("data/audio/Desktop/player.bank", "player/air_whoosh", x, y)
    playCue("data/audio/Desktop/event_cues.bank", "event_cues/pick_item_generic/create", x, y)
    local mat = def.spark or "spark_teal"
    emitRise(x, y, mat, 10, 9, 44)
    emitRing(x, y, mat, 8, 30, 62, -10, 0.16, 0.34)
    local c = def.color or { 0.30, 0.90, 1.00 }
    publishPulse(c[1], c[2], c[3], 0.34, 28, def.id or "")
end

function F.onMedicalComplete(player, kind, isSurgery, healedPct, didCleanse)
    local x, y = playerPos(player)
    if not x then return end
    playCue("data/audio/Desktop/event_cues.bank", "event_cues/heart_fullhp/create", x, y)
    if isSurgery then
        playCue("data/audio/Desktop/projectiles.bank", "player_projectiles/shield/enable", x, y)
        emitRing(x, y, "spark_teal", 14, 42, 84, -8, 0.22, 0.44)
        emitRise(x, y, "spark_white", 8, 8, 36)
        publishPulse(0.24, 0.92, 0.92, 0.30, 26, string.format("+%d%%", math.floor((healedPct or 0) + 0.5)))
    else
        local mat = kind == "bandage" and "spark_white" or "spark_green"
        emitRing(x, y, mat, 10, 32, 66, -12, 0.20, 0.38)
        emitRise(x, y, "spark_green", 6, 7, 30)
        publishPulse(0.24, 0.92, 0.50, 0.26, 22, string.format("+%d%%", math.floor((healedPct or 0) + 0.5)))
    end
end

function F.onFoodEat(player, food)
    local x, y = playerPos(player)
    if not x or not food then return end
    playCue("data/audio/Desktop/event_cues.bank", "event_cues/pick_item_generic/create", x, y)
    local res = food.resources or {}
    local mat = res.spice and "spark"
        or res.meat and "spark_red"
        or res.sugar and "spark_purple"
        or (res.milk or res.egg) and "spark_white"
        or "spark_yellow"
    -- Small warm crumbs + rising aroma wisps around mouth/head
    if GameCreateCosmeticParticle then
        for i = 1, 6 do
            local vx = ((i % 2 == 0) and 1 or -1) * (16 + i * 6)
            local vy = -24 - (i % 3) * 10
            GameCreateCosmeticParticle(mat, x + vx * 0.12, y - 7, 1,
                vx, vy, 0, 0.18, 0.36, false, true, false, false, 0, 95)
        end
        if food.healPercent and food.healPercent > 0 then
            emitRise(x, y, "spark_green", 4, 6, 26)
        end
    end
    publishPulse(0.96, 0.78, 0.34, 0.16, 16, "")
end

function F.onExtraLifeRevive(player)
    local x, y = playerPos(player)
    if not x then return end
    playCue("data/audio/Desktop/event_cues.bank", "event_cues/heart_fullhp/create", x, y)
    playCue("data/audio/Desktop/projectiles.bank", "player_projectiles/kantele/a/create", x, y)
    emitRing(x, y, "spark_yellow", 22, 55, 125, -10, 0.28, 0.62)
    emitRise(x, y, "spark_white", 12, 10, 52)
    if GameScreenshake then GameScreenshake(6, x, y) end
    publishPulse(1.00, 0.86, 0.32, 0.62, 48, "REVIVE")
    if GamePrint then
        local zh = NHNative and NHNative.language and NHNative.language() == "zh"
        GamePrint(zh and "[藏身处] 不灭复苏血清触发：已拦截致命伤并原地复活！"
            or "[Hideout] Immortal revival serum triggered: fatal hit intercepted!")
    end
end

-- === 3) Main-VM Screen-Edge Pulse Overlay ===
local lastSeq = 0
local activePulse = nil

function F.resetHud()
    lastSeq = (GlobalsGetValue and tonumber(GlobalsGetValue(G_SEQ, "0"))) or 0
    activePulse = nil
end

function F.poll(frame)
    frame = frame or nowFrame()
    if GlobalsGetValue then
        local seq = tonumber(GlobalsGetValue(G_SEQ, "0")) or 0
        if seq ~= lastSeq then
            lastSeq = seq
            local raw = GlobalsGetValue(G_DATA, "")
            local fStr, rStr, gStr, bStr, aStr, mStr, tag =
                raw:match("^(%-?%d+)|([%d%.]+)|([%d%.]+)|([%d%.]+)|([%d%.]+)|(%d+)|(.*)$")
            if fStr then
                activePulse = {
                    frame = tonumber(fStr) or frame,
                    r = tonumber(rStr) or 0.3,
                    g = tonumber(gStr) or 0.9,
                    b = tonumber(bStr) or 0.6,
                    alpha = tonumber(aStr) or 0.28,
                    maxFrames = math.max(1, tonumber(mStr) or 24),
                    tag = tag or "",
                }
            end
        end
    end
    if not activePulse then return nil end
    local age = frame - activePulse.frame
    if age < 0 or age >= activePulse.maxFrames then
        activePulse = nil
        return nil
    end
    local t = age / activePulse.maxFrames
    return {
        r = activePulse.r,
        g = activePulse.g,
        b = activePulse.b,
        alpha = activePulse.alpha * ((1 - t) ^ 1.5),
        tag = activePulse.tag,
        progress = t,
    }
end

local function nonInt(gui, z)
    GuiOptionsAddForNextWidget(gui, GUI_OPTION.NonInteractive)
    GuiOptionsAddForNextWidget(gui, GUI_OPTION.NoPositionTween)
    GuiZSetForNextWidget(gui, z)
end

function F.drawOverlay(gui, pulse, sw, sh)
    if not pulse or (pulse.alpha or 0) <= 0.01 or not sw or not sh or sw <= 0 or sh <= 0 then return end
    local z = -9003
    local depth = math.max(16, math.floor(math.min(sw, sh) * 0.11))
    local scaleY = depth / 32
    local scaleX = depth / 32
    local r, g, b, a = pulse.r, pulse.g, pulse.b, pulse.alpha

    nonInt(gui, z); GuiColorSetForNextWidget(gui, r, g, b, 1)
    GuiImage(gui, 8560, 0, 0, texTop, a, sw, scaleY)
    nonInt(gui, z); GuiColorSetForNextWidget(gui, r, g, b, 1)
    GuiImage(gui, 8561, 0, sh - depth, texBot, a, sw, scaleY)
    nonInt(gui, z); GuiColorSetForNextWidget(gui, r, g, b, 1)
    GuiImage(gui, 8562, 0, 0, texLeft, a, scaleX, sh)
    nonInt(gui, z); GuiColorSetForNextWidget(gui, r, g, b, 1)
    GuiImage(gui, 8563, sw - depth, 0, texRight, a, scaleX, sh)
end

-- === 4) Field Perception Container Direction Pips ===
function F.drawPerception(gui, items, sw, sh, tr)
    if not items or #items == 0 or not sw or not sh then return end
    local z = -9020
    local cx, cy = sw * 0.5, sh * 0.5
    local rx, ry = sw * 0.38, sh * 0.36
    for i, it in ipairs(items) do
        local ang = math.atan2(it.dy or 0, it.dx or 1)
        local px = math.floor(cx + math.cos(ang) * rx + 0.5)
        local py = math.floor(cy + math.sin(ang) * ry + 0.5)
        local col = it.supply and { 1.00, 0.78, 0.30 } or { 0.78, 0.54, 1.00 }
        local label = (it.supply and tr("集装箱 ", "Crate ") or tr("容器 ", "Loot ")) .. tostring(it.dist or 0) .. "m"
        local idBase = 8570 + i * 6
        nonInt(gui, z)
        GuiColorSetForNextWidget(gui, 0.05, 0.08, 0.12, 0.72)
        GuiImage(gui, idBase, px - 2, py - 2, pixel, 0.72, 5, 5)
        nonInt(gui, z - 1)
        GuiColorSetForNextWidget(gui, col[1], col[2], col[3], 0.94)
        GuiImage(gui, idBase + 1, px - 1, py - 1, pixel, 0.94, 3, 3)
        local tw = GuiGetTextDimensions(gui, label, 0.8)
        local tx = math.max(4, math.min(sw - tw - 4, px - math.floor(tw * 0.5)))
        local ty = math.max(4, math.min(sh - 12, py + 4))
        nonInt(gui, z - 2)
        GuiColorSetForNextWidget(gui, col[1], col[2], col[3], 0.90)
        GuiText(gui, tx, ty, label, 0.8)
    end
end

NHConsumableFx = F
return F
