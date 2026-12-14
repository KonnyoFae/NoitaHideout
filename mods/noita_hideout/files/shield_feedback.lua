-- Player Shield Independent Visual & Audio Feedback Engine:
--   1. Separates Shield-Hit (electric blue screen edge flash) from HP-Loss (vanilla red flash)
--      by cleanly suppressing WorldStateComponent.damage_flash_multiplier while active shield
--      charge > 0, and restoring it immediately on shield break / unequip / bypass / unload.
--   2. Five distinct shield lifecycle events with verified vanilla FMOD cues:
--      hit / cell_break / full_break (+ optional HP-spill crimson pulse) / recharge_start / cell_full / full_charge.
--   3. Smooth screen-edge gradient vignette + 4-corner geometric shatter cracks + HUD bar ghost/sweep state.
local M = {}

local G_SEQ       = "nh_shfb_seq"
local G_DATA      = "nh_shfb_data"
local G_SFX_FRAME = "nh_shfb_sfx_frame"
local G_SAVED_FL  = "nh_shfb_saved_flash"

local texTop   = "mods/noita_hideout/files/ui_edge_grad_top.png"
local texBot   = "mods/noita_hideout/files/ui_edge_grad_bottom.png"
local texLeft  = "mods/noita_hideout/files/ui_edge_grad_left.png"
local texRight = "mods/noita_hideout/files/ui_edge_grad_right.png"
local texCrTL  = "mods/noita_hideout/files/ui_shield_crack_tl.png"
local texCrTR  = "mods/noita_hideout/files/ui_shield_crack_tr.png"
local texCrBL  = "mods/noita_hideout/files/ui_shield_crack_bl.png"
local texCrBR  = "mods/noita_hideout/files/ui_shield_crack_br.png"

local eventPriority = {
    recharge_start = 1,
    cell_full      = 2,
    full_charge    = 3,
    hit            = 4,
    cell_break     = 5,
    full_break     = 6,
}

local eventDuration = {
    recharge_start = 20,
    cell_full      = 14,
    full_charge    = 18,
    hit            = 16,
    cell_break     = 20,
    full_break     = 30,
}

M.sounds = {
    hit = {
        { "data/audio/Desktop/projectiles.bank", "player_projectiles/shield/block" },
    },
    cell_break = {
        { "data/audio/Desktop/projectiles.bank", "player_projectiles/shield/deactivate" },
    },
    full_break = {
        { "data/audio/Desktop/projectiles.bank", "player_projectiles/shield/deactivate" },
        { "data/audio/Desktop/materials.bank",   "collision/glass_potion/destroy" },
    },
    recharge_start = {
        { "data/audio/Desktop/projectiles.bank", "player_projectiles/shield/activate" },
    },
    cell_full = {
        { "data/audio/Desktop/projectiles.bank", "player_projectiles/shield/enable" },
    },
    full_charge = {
        { "data/audio/Desktop/projectiles.bank", "player_projectiles/shield/enable" },
        { "data/audio/Desktop/ui.bank",          "ui/item_equipped" },
    },
}

local function nowFrame()
    return GameGetFrameNum and GameGetFrameNum() or 0
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function getWorldStateComp()
    if not GameGetWorldStateEntity or not EntityGetFirstComponentIncludingDisabled then return nil end
    local world = GameGetWorldStateEntity()
    if not world or world == 0 then return nil end
    return EntityGetFirstComponentIncludingDisabled(world, "WorldStateComponent")
end

local function readFlashMult(ws)
    if not ws then return nil end
    if ComponentGetMetaCustom then
        local v = tonumber(ComponentGetMetaCustom(ws, "damage_flash_multiplier"))
        if v ~= nil then return v end
    end
    if ComponentGetValue2 then
        local ok, v = pcall(ComponentGetValue2, ws, "damage_flash_multiplier")
        if ok and type(v) == "number" then return v end
    end
    return nil
end

local function writeFlashMult(ws, val)
    if not ws then return false end
    local wrote = false
    if ComponentSetMetaCustom then
        local ok = pcall(ComponentSetMetaCustom, ws, "damage_flash_multiplier", tostring(val))
        if ok then wrote = true end
    end
    if not wrote and ComponentSetValue2 then
        local ok = pcall(ComponentSetValue2, ws, "damage_flash_multiplier", val)
        if ok then wrote = true end
    end
    return wrote
end

-- Cleanly suppresses vanilla red screen flash ONLY while active shield can absorb incoming hits.
-- Restores the exact prior value as soon as shield reaches 0, is unequipped, bypassed, or unloaded.
function M.syncDamageFlash(suppressRed)
    local ws = getWorldStateComp()
    if not ws then return false end
    local savedStr = GlobalsGetValue and GlobalsGetValue(G_SAVED_FL, "") or ""
    if suppressRed then
        if savedStr == "" then
            local cur = readFlashMult(ws)
            local base = (cur and cur > 0.01) and cur or 1
            if GlobalsSetValue then GlobalsSetValue(G_SAVED_FL, tostring(base)) end
        end
        return writeFlashMult(ws, 0)
    else
        if savedStr ~= "" then
            local restore = tonumber(savedStr) or 1
            if restore <= 0.01 then restore = 1 end
            writeFlashMult(ws, restore)
            if GlobalsSetValue then GlobalsSetValue(G_SAVED_FL, "") end
            return true
        end
        return false
    end
end

function M.restoreDamageFlash()
    return M.syncDamageFlash(false)
end

local function emitSparks(kind, x, y)
    if not GameCreateCosmeticParticle or not x or not y then return end
    if kind == "full_break" then
        for i = 1, 14 do
            local ang = (i / 14) * math.pi * 2 + ((i % 3) - 1) * 0.08
            local spd = 85 + (i % 4) * 28
            local mat = (i % 3 == 0) and "spark_white" or "spark_blue"
            GameCreateCosmeticParticle(mat, x, y - 4, 1, math.cos(ang) * spd, math.sin(ang) * spd, 0,
                0.20, 0.36, false, true, false, false, 0, 120)
        end
    elseif kind == "cell_break" then
        for i = 1, 8 do
            local ang = (i / 8) * math.pi * 2
            local spd = 65 + (i % 3) * 22
            local mat = (i % 2 == 0) and "spark_white" or "spark_blue"
            GameCreateCosmeticParticle(mat, x, y - 4, 1, math.cos(ang) * spd, math.sin(ang) * spd, 0,
                0.16, 0.28, false, true, false, false, 0, 110)
        end
    elseif kind == "hit" then
        for i = 1, 5 do
            local ang = (i / 5) * math.pi * 2 + 0.3
            local spd = 45 + (i % 2) * 25
            GameCreateCosmeticParticle("spark_blue", x, y - 4, 1, math.cos(ang) * spd, math.sin(ang) * spd, 0,
                0.12, 0.22, false, true, false, false, 0, 90)
        end
    elseif kind == "recharge_start" then
        for i = 1, 4 do
            local ox = (i - 2.5) * 4
            GameCreateCosmeticParticle("spark_blue", x + ox, y, 1, 0, -28 - i * 4, 0,
                0.16, 0.26, false, true, false, false, 0, -30)
        end
    elseif kind == "cell_full" or kind == "full_charge" then
        local count = kind == "full_charge" and 8 or 5
        for i = 1, count do
            local ang = (i / count) * math.pi * 2
            local spd = 42 + (i % 2) * 18
            local mat = (i % 2 == 0) and "spark_white" or "spark_blue"
            GameCreateCosmeticParticle(mat, x, y - 4, 1, math.cos(ang) * spd, math.sin(ang) * spd, 0,
                0.14, 0.24, false, true, false, false, 0, 60)
        end
    end
end

-- Emits a cross-VM shield lifecycle event (audio + world sparks + HUD/vignette pulse)
function M.emit(player, kind, opts)
    if not eventPriority[kind] then return false end
    opts = opts or {}
    local frame = nowFrame()
    local prio = eventPriority[kind]
    local px, py
    if player and player ~= 0 and EntityGetTransform then
        px, py = EntityGetTransform(player)
    end

    -- 1) Verified vanilla shield audio with anti-spam throttling on rapid multi-tick hits
    if GamePlaySound then
        local canPlay = true
        if kind == "hit" and GlobalsGetValue and GlobalsSetValue then
            local lastF = tonumber(GlobalsGetValue(G_SFX_FRAME, "-999")) or -999
            if frame - lastF < 3 and frame >= lastF then
                canPlay = false
            else
                GlobalsSetValue(G_SFX_FRAME, tostring(frame))
            end
        elseif GlobalsSetValue then
            GlobalsSetValue(G_SFX_FRAME, tostring(frame))
        end
        if canPlay then
            for _, cue in ipairs(M.sounds[kind] or {}) do
                GamePlaySound(cue[1], cue[2], px or 0, py or 0)
            end
        end
    end

    -- 2) World sparks + subtle screenshake on breaks
    emitSparks(kind, px, py)
    if GameScreenshake then
        if kind == "full_break" then GameScreenshake(6, px, py)
        elseif kind == "cell_break" then GameScreenshake(3, px, py) end
    end

    -- 3) Immediately restore vanilla red flash when shield shatters to 0
    if kind == "full_break" then
        M.syncDamageFlash(false)
    end

    -- 4) Publish to main-VM HUD state via Globals
    if GlobalsGetValue and GlobalsSetValue then
        local prevData = GlobalsGetValue(G_DATA, "")
        local prevF, _, prevP = prevData:match("^(%-?%d+)|([^|]+)|(%d+)")
        if tonumber(prevF) == frame and (tonumber(prevP) or 0) > prio then
            return true
        end
        local before = math.floor(tonumber(opts.before) or 0)
        local after  = math.floor(tonumber(opts.after) or 0)
        local maxC   = math.max(1, math.floor(tonumber(opts.maxCharge) or 120000))
        local spill  = (opts.spill and opts.spill > 0) and 1 or 0
        local brokenCell = math.floor(tonumber(opts.brokenCell) or 0)
        local seq = (tonumber(GlobalsGetValue(G_SEQ, "0")) or 0) + 1
        GlobalsSetValue(G_DATA, ("%d|%s|%d|%d|%d|%d|%d|%d"):format(
            frame, kind, prio, before, after, maxC, spill, brokenCell))
        GlobalsSetValue(G_SEQ, tostring(seq))
    end
    return true
end

-- === Main-VM HUD Animation State ===
local lastSeq = 0
local activeOverlay = nil    -- { kind, frame, maxFrames, intensity, spill }
local spillPulse = nil       -- { frame, maxFrames }
local drainGhost = nil       -- { fromCharge, toCharge, frame, maxFrames }
local barSweep = nil         -- { kind, frame, maxFrames, brokenCell }

function M.resetHud()
    lastSeq = (GlobalsGetValue and tonumber(GlobalsGetValue(G_SEQ, "0"))) or 0
    activeOverlay = nil
    spillPulse = nil
    drainGhost = nil
    barSweep = nil
end

function M.poll(frame)
    frame = frame or nowFrame()
    if GlobalsGetValue then
        local seq = tonumber(GlobalsGetValue(G_SEQ, "0")) or 0
        if seq ~= lastSeq then
            lastSeq = seq
            local raw = GlobalsGetValue(G_DATA, "")
            local fStr, kind, prioStr, bStr, aStr, mStr, spStr, bcStr =
                raw:match("^(%-?%d+)|([^|]+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)$")
            local evFrame = tonumber(fStr) or frame
            local evPrio = tonumber(prioStr) or (eventPriority[kind] or 1)
            local before = tonumber(bStr) or 0
            local after  = tonumber(aStr) or 0
            local maxC   = math.max(1, tonumber(mStr) or 120000)
            local spill  = (tonumber(spStr) or 0) > 0
            local brokenCell = tonumber(bcStr) or 0

            if kind and eventDuration[kind] then
                local deltaFrac = clamp(math.abs(before - after) / maxC, 0, 1)
                local intensity = kind == "full_break" and 0.80
                    or kind == "cell_break" and 0.58
                    or kind == "hit" and clamp(0.24 + deltaFrac * 0.95, 0.24, 0.52)
                    or kind == "full_charge" and 0.20
                    or kind == "cell_full" and 0.16
                    or 0.13 -- recharge_start
                local keepCurrent = activeOverlay
                    and (frame - activeOverlay.frame) < activeOverlay.maxFrames
                    and (activeOverlay.prio or 1) > evPrio
                if not keepCurrent then
                    activeOverlay = {
                        kind = kind,
                        prio = evPrio,
                        frame = evFrame,
                        maxFrames = eventDuration[kind],
                        intensity = intensity,
                    }
                end
                if spill then
                    spillPulse = { frame = evFrame, maxFrames = 18 }
                end
                if before > after then
                    local startCharge = before
                    if drainGhost and (frame - drainGhost.frame) < drainGhost.maxFrames and drainGhost.fromCharge > startCharge then
                        startCharge = drainGhost.fromCharge
                    end
                    drainGhost = {
                        fromCharge = startCharge,
                        toCharge = after,
                        frame = evFrame,
                        maxFrames = 22,
                    }
                end
                if kind == "full_break" or kind == "cell_break" or kind == "full_charge" or kind == "cell_full" or kind == "hit" then
                    barSweep = {
                        kind = kind,
                        frame = evFrame,
                        maxFrames = kind == "full_break" and 36 or (kind == "full_charge" and 20 or 16),
                        brokenCell = brokenCell,
                    }
                end
            end
        end
    end

    local ovView = nil
    if activeOverlay then
        local age = frame - activeOverlay.frame
        if age >= 0 and age < activeOverlay.maxFrames then
            local t = age / activeOverlay.maxFrames
            ovView = {
                kind = activeOverlay.kind,
                age = age,
                maxFrames = activeOverlay.maxFrames,
                alpha = activeOverlay.intensity * ((1 - t) ^ 1.45),
                crackAlpha = activeOverlay.kind == "full_break" and (0.82 * ((1 - t) ^ 1.25)) or 0,
            }
        else
            activeOverlay = nil
        end
    end

    local spillAlpha = 0
    if spillPulse then
        local age = frame - spillPulse.frame
        if age >= 0 and age < spillPulse.maxFrames then
            spillAlpha = 0.48 * ((1 - age / spillPulse.maxFrames) ^ 1.5)
        else
            spillPulse = nil
        end
    end

    local ghostView = nil
    if drainGhost then
        local age = frame - drainGhost.frame
        if age >= 0 and age < drainGhost.maxFrames then
            local t = age / drainGhost.maxFrames
            local eased = t * t
            ghostView = {
                charge = drainGhost.fromCharge + (drainGhost.toCharge - drainGhost.fromCharge) * eased,
                alpha = 0.88 * (1 - t * 0.75),
            }
        else
            drainGhost = nil
        end
    end

    local sweepView = nil
    if barSweep then
        local age = frame - barSweep.frame
        if age >= 0 and age < barSweep.maxFrames then
            sweepView = {
                kind = barSweep.kind,
                age = age,
                progress = age / barSweep.maxFrames,
                brokenCell = barSweep.brokenCell,
            }
        else
            barSweep = nil
        end
    end

    if not ovView and spillAlpha <= 0 and not ghostView and not sweepView then
        return nil
    end
    return {
        overlay = ovView,
        spillAlpha = spillAlpha,
        ghost = ghostView,
        bar = sweepView,
    }
end

local function nonInt(gui, z)
    GuiOptionsAddForNextWidget(gui, GUI_OPTION.NonInteractive)
    GuiOptionsAddForNextWidget(gui, GUI_OPTION.NoPositionTween)
    GuiZSetForNextWidget(gui, z)
end

local function drawEdges(gui, idBase, sw, sh, depth, r, g, b, alpha, z)
    if alpha <= 0.01 or sw <= 0 or sh <= 0 then return end
    local scaleY = depth / 32
    local scaleX = depth / 32
    -- Top edge
    nonInt(gui, z)
    GuiColorSetForNextWidget(gui, r, g, b, 1)
    GuiImage(gui, idBase, 0, 0, texTop, alpha, sw, scaleY)
    -- Bottom edge
    nonInt(gui, z)
    GuiColorSetForNextWidget(gui, r, g, b, 1)
    GuiImage(gui, idBase + 1, 0, sh - depth, texBot, alpha, sw, scaleY)
    -- Left edge
    nonInt(gui, z)
    GuiColorSetForNextWidget(gui, r, g, b, 1)
    GuiImage(gui, idBase + 2, 0, 0, texLeft, alpha, scaleX, sh)
    -- Right edge
    nonInt(gui, z)
    GuiColorSetForNextWidget(gui, r, g, b, 1)
    GuiImage(gui, idBase + 3, sw - depth, 0, texRight, alpha, scaleX, sh)
end

-- Renders smooth blue shield screen-edge vignette, full-break corner shatter cracks, and optional crimson spill flash.
function M.drawOverlay(gui, fb, sw, sh)
    if not fb or not sw or not sh or sw <= 0 or sh <= 0 then return end
    local z = -9004

    -- 1) Optional crimson HP spill edge pulse (triggered ONLY when damage shattered shield & spilled onto HP)
    if (fb.spillAlpha or 0) > 0.01 then
        drawEdges(gui, 8240, sw, sh, math.floor(math.min(sw, sh) * 0.14), 0.96, 0.16, 0.16, fb.spillAlpha, z + 1)
    end

    local ov = fb.overlay
    if not ov or (ov.alpha or 0) <= 0.01 then return end

    local kind = ov.kind
    local r, g, b = 0.22, 0.72, 1.00
    local depthFrac = 0.12
    if kind == "full_break" then
        -- First 4 frames blaze electric white-blue, then decay to rich electric cobalt blue
        if (ov.age or 0) < 4 then
            r, g, b = 0.72, 0.94, 1.00
        else
            r, g, b = 0.18, 0.66, 1.00
        end
        depthFrac = 0.19
    elseif kind == "cell_break" then
        r, g, b = ((ov.age or 0) < 3) and 0.62 or 0.24, 0.80, 1.00
        depthFrac = 0.15
    elseif kind == "hit" then
        r, g, b = 0.20, 0.72, 1.00
        depthFrac = 0.12
    elseif kind == "full_charge" or kind == "cell_full" then
        r, g, b = 0.48, 0.94, 1.00
        depthFrac = 0.09
    elseif kind == "recharge_start" then
        r, g, b = 0.30, 0.86, 1.00
        depthFrac = 0.07
    end

    local depth = math.max(18, math.floor(math.min(sw, sh) * depthFrac))
    drawEdges(gui, 8250, sw, sh, depth, r, g, b, ov.alpha, z)

    -- 2) Four-corner geometric energy crack accents on full shield break!
    if (ov.crackAlpha or 0) > 0.02 then
        local ca = ov.crackAlpha
        local scale = math.max(1, math.min(2.2, math.min(sw, sh) / 260))
        local cw, ch = math.floor(32 * scale + 0.5), math.floor(24 * scale + 0.5)
        local cr, cg, cb = ((ov.age or 0) < 5) and 0.88 or 0.44, ((ov.age or 0) < 5) and 0.98 or 0.86, 1.00
        nonInt(gui, z - 1); GuiColorSetForNextWidget(gui, cr, cg, cb, 1)
        GuiImage(gui, 8255, 0, 0, texCrTL, ca, scale, scale)
        nonInt(gui, z - 1); GuiColorSetForNextWidget(gui, cr, cg, cb, 1)
        GuiImage(gui, 8256, sw - cw, 0, texCrTR, ca, scale, scale)
        nonInt(gui, z - 1); GuiColorSetForNextWidget(gui, cr, cg, cb, 1)
        GuiImage(gui, 8257, 0, sh - ch, texCrBL, ca, scale, scale)
        nonInt(gui, z - 1); GuiColorSetForNextWidget(gui, cr, cg, cb, 1)
        GuiImage(gui, 8258, sw - cw, sh - ch, texCrBR, ca, scale, scale)
    end
end

NHShieldFeedback = M
return M
