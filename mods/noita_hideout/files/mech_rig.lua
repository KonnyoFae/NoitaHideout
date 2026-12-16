-- 8-Layer Decoupled Armored Core V Visual Rig & Procedural Leg Kinematics.
-- Strict architectural separation:
--   rig.parts = { booster, bay, legs, body, shoulder, arms, hand } (ONLY entity IDs!)
--   rig.meta  = { curLegFrame, stridePhase, lastStrideFrame, landSquat, wasGrounded, prevX, prevVy, lastPose }
-- All 7 visual layers render at z_index 0.26..0.44 (cleanly in front of player 0.6 & cape 1.0),
-- physically occluding the pilot seated inside the armored chest without touching player sprites.
-- Reusable 1:1 by Parked Mech, Piloted Mech, and Stage 5 Auto-Titan AI!

local catalog = NHMechCatalog or dofile("mods/noita_hideout/files/mech_catalog.lua")

local R = {
    WORLD_SCALE = 0.52,
    PART_KEYS = { "booster", "bay", "legs", "body", "shoulder", "arms", "hand" },
}

-- Strict Z-order: lower z_index draws IN FRONT in Noita!
-- Player sprite is 0.6, cape is 1.0 -> 0.26..0.44 guarantees complete chest occlusion.
local PART_Z = {
    booster = 0.44,
    bay = 0.42,
    legs = 0.40,
    body = 0.36,
    shoulder = 0.33,
    arms = 0.30,
    hand = 0.26,
}

local function alive(id)
    return id and id ~= 0 and (not EntityGetIsAlive or EntityGetIsAlive(id))
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function applyPartPose(eid, x, y, rot, sx, sy, alpha)
    if not alive(eid) then return end
    local sp = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(eid, "SpriteComponent")
    if sp then
        ComponentSetValue2(sp, "update_transform", true)
        ComponentSetValue2(sp, "update_transform_rotation", true)
        if alpha ~= nil then ComponentSetValue2(sp, "alpha", alpha) end
    end
    local r = rot or 0
    local scaleX = sx or R.WORLD_SCALE
    local scaleY = sy or R.WORLD_SCALE
    if EntitySetTransform then EntitySetTransform(eid, x, y, r, scaleX, scaleY) end
    if EntityApplyTransform then EntityApplyTransform(eid, x, y, r, scaleX, scaleY) end
end

local function spawnPart(spritePath, x, y, zIndex, isXml, offX, offY)
    if not EntityCreateNew or not EntityAddComponent2 or not spritePath then return nil end
    local eid = EntityCreateNew("nh_mech_part")
    if not eid or eid == 0 then return nil end
    if EntityAddTag then EntityAddTag(eid, "nh_mech_part") end
    local cfg = {
        image_file = spritePath,
        z_index = zIndex,
        has_special_scale = false,
        smooth_filtering = false,
        update_transform = true,
        update_transform_rotation = true,
        alpha = 1,
    }
    if isXml then
        cfg.rect_animation = "f1"
        cfg.next_rect_animation = "f1"
    else
        cfg.offset_x = offX or 0
        cfg.offset_y = offY or 0
    end
    local sp = EntityAddComponent2(eid, "SpriteComponent", cfg)
    if isXml and sp and EntityRefreshSprite then EntityRefreshSprite(eid, sp) end
    applyPartPose(eid, x, y, 0, R.WORLD_SCALE, R.WORLD_SCALE, 1)
    return eid
end

local function setLegFrame(rig, frameIdx)
    if not rig or not rig.parts or not alive(rig.parts.legs) then return end
    frameIdx = clamp(math.floor(frameIdx or 1), 1, 6)
    if rig.meta.curLegFrame == frameIdx then return end
    rig.meta.curLegFrame = frameIdx
    local sp = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(rig.parts.legs, "SpriteComponent")
    if not sp then return end
    local anim = "f" .. tostring(frameIdx)
    ComponentSetValue2(sp, "rect_animation", anim)
    ComponentSetValue2(sp, "next_rect_animation", anim)
    if EntityRefreshSprite then EntityRefreshSprite(rig.parts.legs, sp) end
end

function R.build(loadout, x, y)
    local rig = {
        parts = {},
        meta = {
            curLegFrame = 1,
            stridePhase = 0,
            lastStrideFrame = 1,
            landSquat = 0,
            wasGrounded = true,
            prevX = x,
            prevVy = 0,
            lastPose = { footOffset = 2.0, legFrame = 1, activeHand = "primary" },
        },
    }
    if not EntityCreateNew or not EntityAddComponent2 or type(loadout) ~= "table" then return rig end

    local body = loadout.body and catalog.get(loadout.body)
    local legs = loadout.legs and catalog.get(loadout.legs)
    local arms = loadout.arms and catalog.get(loadout.arms)
    local boost = loadout.booster and catalog.get(loadout.booster)
    local sh = loadout.shoulder and catalog.get(loadout.shoulder)
    local hp = loadout.handPrimary and catalog.get(loadout.handPrimary)
    local hb = loadout.handBay and catalog.get(loadout.handBay)

    if boost and boost.sprite then
        rig.parts.booster = spawnPart(boost.sprite, x, y, PART_Z.booster, false, boost.anchors.mount[1], boost.anchors.mount[2])
    end
    if hb and hb.sprite then
        rig.parts.bay = spawnPart(hb.sprite, x, y, PART_Z.bay, false, hb.anchors.grip[1], hb.anchors.grip[2])
    end
    if legs and (legs.animXml or legs.sprite) then
        local useXml = legs.animXml ~= nil
        rig.parts.legs = spawnPart(legs.animXml or legs.sprite, x, y, PART_Z.legs, useXml, legs.anchors.waist[1], legs.anchors.waist[2])
    end
    if body and body.sprite then
        rig.parts.body = spawnPart(body.sprite, x, y, PART_Z.body, false, body.anchors.waist[1], body.anchors.waist[2])
    end
    if sh and sh.sprite then
        rig.parts.shoulder = spawnPart(sh.sprite, x, y, PART_Z.shoulder, false, sh.anchors.mount[1], sh.anchors.mount[2])
    end
    if arms and arms.sprite then
        rig.parts.arms = spawnPart(arms.sprite, x, y, PART_Z.arms, false, arms.anchors.shoulderPivot[1], arms.anchors.shoulderPivot[2])
    end
    if hp and hp.sprite then
        rig.parts.hand = spawnPart(hp.sprite, x, y, PART_Z.hand, false, hp.anchors.grip[1], hp.anchors.grip[2])
    end
    return rig
end

-- Safely destroys ONLY whitelisted rig.parts entities verified with tag "nh_mech_part".
function R.destroy(rig)
    if type(rig) ~= "table" or type(rig.parts) ~= "table" then return end
    for _, key in ipairs(R.PART_KEYS) do
        local eid = rig.parts[key]
        if alive(eid) and (not EntityHasTag or EntityHasTag(eid, "nh_mech_part")) and EntityKill then
            EntityKill(eid)
        end
        rig.parts[key] = nil
    end
end

function R.setAlpha(rig, alpha)
    if type(rig) ~= "table" or type(rig.parts) ~= "table" then return end
    for _, key in ipairs(R.PART_KEYS) do
        local eid = rig.parts[key]
        if alive(eid) and EntityGetFirstComponentIncludingDisabled then
            local sp = EntityGetFirstComponentIncludingDisabled(eid, "SpriteComponent")
            if sp then ComponentSetValue2(sp, "alpha", alpha) end
        end
    end
end

function R.partIdSet(rig)
    local set = {}
    if type(rig) == "table" and type(rig.parts) == "table" then
        for _, key in ipairs(R.PART_KEYS) do
            local eid = rig.parts[key]
            if eid then set[eid] = true end
        end
    end
    return set
end

-- Pure geometry: computes exact ground-flush waistY, armored chest seat center (seatX, seatY),
-- and shoulder aim pivot (aimOriginY) for any mech loadout & leg compression factor.
function R.computeGeometry(loadout, x, y, footOffset, legScaleY, bobPx)
    local s = R.WORLD_SCALE
    local legs = loadout and loadout.legs and catalog.get(loadout.legs)
    local body = loadout and loadout.body and catalog.get(loadout.body)
    local groundY = y + (footOffset or 2.0)
    local waistAnchorY = legs and legs.anchors and legs.anchors.waist and legs.anchors.waist[2] or 12
    local feetY = legs and legs.anchors and legs.anchors.feetY or 62
    local legWorldH = (feetY - waistAnchorY) * s * (legScaleY or 1.0)
    local waistY = groundY - legWorldH
    local bodyWaistY = waistY + (bobPx or 0)
    local bwY = body and body.anchors and body.anchors.waist and body.anchors.waist[2] or 54
    local spY = body and body.anchors and body.anchors.shoulderPivot and body.anchors.shoulderPivot[2] or 25
    local aimOriginY = bodyWaistY + (spY - bwY) * s
    -- Player sprite spans [playerY - 12, playerY + 2]; placing playerY at bodyWaistY - 6 puts
    -- the pilot strictly inside the solid opaque armored chest [bodyWaistY - 22, bodyWaistY].
    local seatX = x
    local seatY = bodyWaistY - 6
    return {
        groundY = groundY,
        waistX = x,
        waistY = waistY,
        bodyWaistY = bodyWaistY,
        seatX = seatX,
        seatY = seatY,
        aimOriginY = aimOriginY,
    }
end

-- Advances procedural distance-driven leg gait, hydraulic landing squat, airborne pitch & idle micro-breath.
function R.stepKinematics(rig, eval, x, y, vx, vy, facing, grounded, collidedH, flags, frame)
    flags = flags or {}
    local meta = rig.meta
    local legsDef = eval and eval.parts and eval.parts.legs
    local legType = legsDef and legsDef.legType or "biped"
    local isTank = legType == "tank"

    local rawDx = (meta.prevX ~= nil) and (x - meta.prevX) or 0
    local moveDx = (math.abs(rawDx) > 0.01) and rawDx or ((not collidedH) and (vx / 60) or 0)
    meta.prevX = x

    -- Detect touchdown for hydraulic landing squat spring & heavy mechanical stomp SFX
    if not meta.wasGrounded and grounded and (meta.prevVy or 0) > 15 then
        meta.landSquat = clamp((meta.prevVy or 0) / 220, 0.35, 1.0)
        if GamePlaySound then
            GamePlaySound("data/audio/Desktop/animals.bank", "animals/robot/land", x, y + 2)
            if (meta.prevVy or 0) > 125 then
                GamePlaySound("data/audio/Desktop/player.bank", "player/land_metal", x, y + 2)
            end
        end
        if (meta.prevVy or 0) > 150 and GameScreenshake then GameScreenshake(4, x, y) end
    end
    meta.wasGrounded = grounded
    meta.prevVy = vy
    if (meta.landSquat or 0) > 0.01 then
        meta.landSquat = meta.landSquat * 0.80
    else
        meta.landSquat = 0
    end

    local legFrame = 1
    local bobPx = 0
    local legScaleY = 1.0 - 0.16 * (meta.landSquat or 0)
    local legTilt = 0
    local bodyTilt = 0
    local f = (facing and facing < 0) and -1 or 1

    if flags.cruise then
        legFrame = isTank and 1 or 4
        legTilt = 0.58 * f
        legScaleY = 0.92
        bodyTilt = 0.24 * f
    elseif flags.dashing then
        legFrame = isTank and ((math.floor(frame / 2) % 6) + 1) or 4
        legTilt = 0.42 * f
        bodyTilt = 0.18 * f
    elseif not grounded then
        legFrame = isTank and 1 or (vy > 35 and 3 or 4)
        legTilt = clamp(vy * 0.0012, -0.18, 0.22) * f + 0.22 * f
        bodyTilt = clamp(vx * 0.0006, -0.14, 0.14)
        if vy < -20 then legScaleY = 1.06 end
    else
        local speed = math.abs(moveDx)
        local moving = speed > 0.18 or (not collidedH and math.abs(vx) > 12)
        if moving then
            local stridePerFrame = isTank and 5.0 or (legType == "quad" and 8.5 or 9.5)
            local signedStep = (moveDx * f >= 0) and (speed / stridePerFrame) or -(speed / stridePerFrame)
            meta.stridePhase = ((meta.stridePhase or 0) + signedStep) % 6
            legFrame = clamp(math.floor(meta.stridePhase) + 1, 1, 6)
            local phaseRad = meta.stridePhase * (math.pi / 3)
            if isTank then
                bobPx = math.sin(phaseRad * 2) * 0.55
            else
                bobPx = -math.abs(math.sin(phaseRad)) * 2.0
                legTilt = math.sin(phaseRad) * 0.07 * f
                bodyTilt = 0.06 * f * (moveDx * f >= 0 and 1 or -1)
            end
            local stepHit = (legType == "quad")
                and (legFrame == 2 or legFrame == 4 or legFrame == 6)
                or (legFrame == 2 or legFrame == 5)
            if not isTank and legFrame ~= meta.lastStrideFrame and stepHit then
                if GamePlaySound then
                    local ev = (legType == "quad") and "animals/spearbot/step" or "animals/robot/step"
                    GamePlaySound("data/audio/Desktop/animals.bank", ev, x, y + 2)
                    GamePlaySound("data/audio/Desktop/player.bank", "player/step_metal", x, y + 2)
                end
            end
        else
            meta.stridePhase = 0
            legFrame = 1
            bobPx = math.sin(frame * 0.05) * 0.45
        end
    end
    meta.lastStrideFrame = legFrame

    meta.lastPose = {
        footOffset = flags.footOffset or 2.0,
        legFrame = legFrame,
        legScaleY = legScaleY,
        legTilt = legTilt,
        bodyTilt = bodyTilt,
        bobPx = bobPx,
        cruise = flags.cruise == true,
        activeHand = flags.activeHand or "primary",
    }
    return meta.lastPose
end

-- Synchronizes all 7 decoupled mech layers and returns geometry ({ seatX, seatY, aimOriginY, muzzleX, muzzleY }).
function R.sync(rig, loadout, x, y, facing, aimAngle, pose)
    if type(rig) ~= "table" or type(rig.parts) ~= "table" then return nil end
    pose = pose or rig.meta.lastPose or {}
    local parts = rig.parts
    local s = R.WORLD_SCALE
    local f = (facing and facing < 0) and -1 or 1

    local body = loadout.body and catalog.get(loadout.body)
    local legs = loadout.legs and catalog.get(loadout.legs)
    local arms = loadout.arms and catalog.get(loadout.arms)
    local sh = loadout.shoulder and catalog.get(loadout.shoulder)
    local activeHand = pose.activeHand or "primary"
    local curHandId = (activeHand == "bay" and loadout.handBay) or loadout.handPrimary
    local bayId = (activeHand == "bay" and loadout.handPrimary) or loadout.handBay
    local hw = curHandId and catalog.get(curHandId)
    local bwPart = bayId and catalog.get(bayId)
    local cruise = pose.cruise == true

    local legScaleY = pose.legScaleY or 1.0
    local geo = R.computeGeometry(loadout, x, y, pose.footOffset or 2.0, legScaleY, pose.bobPx or 0)
    local waistX, waistY, bodyWaistY = geo.waistX, geo.waistY, geo.bodyWaistY
    local bodyTilt = pose.bodyTilt or (cruise and (0.24 * f) or 0)
    local legTilt = pose.legTilt or (cruise and (0.58 * f) or 0)
    local baseAlpha = pose.alpha ~= nil and pose.alpha or 1.0
    local recoilPx = pose.recoilPx or 0

    local bw = body and body.anchors and body.anchors.waist or { 32, 54 }
    local cosB, sinB = math.cos(bodyTilt), math.sin(bodyTilt)
    local function fromBody(anchor)
        local lx = (anchor[1] - bw[1]) * s * f
        local ly = (anchor[2] - bw[2]) * s
        return waistX + lx * cosB - ly * sinB, bodyWaistY + lx * sinB + ly * cosB
    end

    if parts.legs and alive(parts.legs) then
        if legs and legs.animXml then setLegFrame(rig, pose.legFrame or 1) end
        applyPartPose(parts.legs, waistX, waistY, legTilt, s * f, s * legScaleY, baseAlpha)
    end
    if parts.body and alive(parts.body) then
        applyPartPose(parts.body, waistX, bodyWaistY, bodyTilt, s * f, s, baseAlpha)
    end
    if parts.booster and alive(parts.booster) and body and body.anchors.boosterMount then
        local bx, by = fromBody(body.anchors.boosterMount)
        applyPartPose(parts.booster, bx, by, bodyTilt + (cruise and (0.08 * f) or 0), s * f, s, baseAlpha)
        geo.boosterX, geo.boosterY = bx, by
    end
    if parts.bay and alive(parts.bay) and body and body.anchors.bayMount then
        local bx, by = fromBody(body.anchors.bayMount)
        if bwPart and bwPart.sprite then
            local sp = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(parts.bay, "SpriteComponent")
            if sp and ComponentGetValue2(sp, "image_file") ~= bwPart.sprite then
                ComponentSetValue2(sp, "image_file", bwPart.sprite)
                ComponentSetValue2(sp, "offset_x", bwPart.anchors.grip[1])
                ComponentSetValue2(sp, "offset_y", bwPart.anchors.grip[2])
                if EntityRefreshSprite then EntityRefreshSprite(parts.bay, sp) end
            end
            local bayRot = (f < 0 and math.pi or 0) + bodyTilt - 0.78 * f
            applyPartPose(parts.bay, bx, by, bayRot, s * 0.72, s * 0.72 * f, baseAlpha)
        else
            applyPartPose(parts.bay, bx, by, 0, s * 0.72, s * 0.72, 0)
        end
    end
    if parts.shoulder and alive(parts.shoulder) and body and body.anchors.shoulderMount and sh then
        local sx, sy = fromBody(body.anchors.shoulderMount)
        local shSc = s * (sh.shoulderScale or 0.88)
        local shRot = bodyTilt + (cruise and (-0.22 * f) or 0)
        applyPartPose(parts.shoulder, sx, sy, shRot, shSc * f, shSc, baseAlpha)
        geo.shoulderX, geo.shoulderY = sx, sy
        if sh.anchors and sh.anchors.muzzle and sh.anchors.mount then
            local smx = (sh.anchors.muzzle[1] - sh.anchors.mount[1]) * shSc * f
            local smy = (sh.anchors.muzzle[2] - sh.anchors.mount[2]) * shSc
            local cs, sn = math.cos(shRot), math.sin(shRot)
            geo.shoulderMuzzleX = sx + smx * cs - smy * sn
            geo.shoulderMuzzleY = sy + smx * sn + smy * cs
        else
            geo.shoulderMuzzleX, geo.shoulderMuzzleY = sx + f * 6, sy - 6
        end
    end
    if parts.arms and alive(parts.arms) and body and body.anchors.shoulderPivot and arms then
        local px, py = fromBody(body.anchors.shoulderPivot)
        local armSc = s * (arms.armScale or 0.88)
        local rot = cruise and ((f < 0 and math.pi or 0) + bodyTilt + 0.55 * f) or (aimAngle or (f < 0 and math.pi or 0))
        local flipY = (not cruise and math.cos(rot) < 0) and -1 or (cruise and f or 1)
        applyPartPose(parts.arms, px, py, rot, armSc, armSc * flipY, baseAlpha)
        if parts.hand and alive(parts.hand) and hw then
            local sp = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(parts.hand, "SpriteComponent")
            if sp and hw.sprite and ComponentGetValue2(sp, "image_file") ~= hw.sprite then
                ComponentSetValue2(sp, "image_file", hw.sprite)
                ComponentSetValue2(sp, "offset_x", hw.anchors.grip[1])
                ComponentSetValue2(sp, "offset_y", hw.anchors.grip[2])
                if EntityRefreshSprite then EntityRefreshSprite(parts.hand, sp) end
            end
            if cruise then
                applyPartPose(parts.hand, px, py, 0, s * 0.88, s * 0.88, 0)
            else
                local ap = arms.anchors.shoulderPivot
                local hg = arms.anchors.handGrip
                local lx = (hg[1] - ap[1]) * armSc
                local ly = (hg[2] - ap[2]) * armSc * flipY
                local ca, sa = math.cos(rot), math.sin(rot)
                local gx = px + lx * ca - ly * sa - ca * recoilPx
                local gy = py + lx * sa + ly * ca - sa * recoilPx
                local wSc = s * (hw.weaponScale or 0.88)
                applyPartPose(parts.hand, gx, gy, rot, wSc, wSc * flipY, baseAlpha)
                if hw.anchors and hw.anchors.muzzle then
                    local mx = (hw.anchors.muzzle[1] - hw.anchors.grip[1]) * wSc
                    local my = (hw.anchors.muzzle[2] - hw.anchors.grip[2]) * wSc * flipY
                    geo.muzzleX = gx + mx * ca - my * sa
                    geo.muzzleY = gy + mx * sa + my * ca
                else
                    geo.muzzleX, geo.muzzleY = gx + ca * 14, gy + sa * 14
                end
            end
        end
    end
    return geo
end

NHMechRig = R
return R
