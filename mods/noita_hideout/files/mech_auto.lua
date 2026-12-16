-- Armored Core V x Titanfall Auto-Titan AI Engine (Stage 5).
-- Drives the live physical Mech Chassis entity autonomously while the pilot is on foot:
--   * Follow Stance: escorts player within 48..96px, climbs 20-28px steps, jet-hops up ledges,
--     and tactically relocates if separated >320px or blocked by narrow cave geometry.
--   * Guard Stance: holds ground with expanded 330px threat envelope & laser target designator.
--   * Balanced 65% manual ROF hand fire + safe-range shoulder salvo/cannon + automatic CIWS defense,
--     while NEVER spending Core Ultimates or manual active skills.

local rigMod = NHMechRig or dofile("mods/noita_hideout/files/mech_rig.lua")
local weapons = NHMechWeapons or dofile("mods/noita_hideout/files/mech_weapons.lua")

local A = {
    FOLLOW_MIN_DIST = 48,
    FOLLOW_MAX_DIST = 96,
    RELOCATE_DIST = 320,
    STUCK_RELOCATE_FRAMES = 48,
    FOLLOW_ACQUIRE_RANGE = 240,
    GUARD_ACQUIRE_RANGE = 330,
}

local function alive(id)
    return id and id ~= 0 and (not EntityGetIsAlive or EntityGetIsAlive(id))
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function isZh()
    if GameTextGet then
        local loc = GameTextGet("$nh_hideout_locale")
        if loc == "zh" then return true end
        local cur = GameTextGet("$current_language")
        if cur == "简体中文" or cur == "完全汉化" then return true end
    end
    return false
end

local function stepAngle(cur, target, maxStep)
    local diff = (target - cur + math.pi) % (math.pi * 2) - math.pi
    if math.abs(diff) <= maxStep then return target end
    return cur + (diff > 0 and maxStep or -maxStep)
end

local function isHostileTarget(eid, player, chassis)
    if not alive(eid) or eid == player or eid == chassis then return false end
    if EntityHasTag then
        if EntityHasTag(eid, "player_unit") or EntityHasTag(eid, "nh_mech_chassis")
            or EntityHasTag(eid, "nh_ally") or EntityHasTag(eid, "nh_companion")
            or EntityHasTag(eid, "nh_turret") or EntityHasTag(eid, "ew_client")
            or EntityHasTag(eid, "ew_notplayer") or EntityHasTag(eid, "nh_reinforcement") then
            return false
        end
    end
    if GameGetGameEffectCount and GameGetGameEffectCount(eid, "CHARM") > 0 then return false end
    return true
end

function A.toggleStance(u)
    if not u then return nil end
    if u.autoStance == "guard" then
        u.autoStance = "follow"
    else
        u.autoStance = "guard"
        u.guardX, u.guardY = u.x, u.y
    end
    u.autoStuckTicks = 0
    if GamePlaySound then
        GamePlaySound("data/audio/Desktop/animals.bank", "animals/drone_lasership/open", u.x or 0, u.y or 0)
    end
    if GamePrint then
        if u.autoStance == "guard" then
            GamePrint(isZh() and "[机甲] 自动泰坦姿态: 驻守拦截 (Guard)" or "[Mech] Auto-Titan Stance: GUARD")
        else
            GamePrint(isZh() and "[机甲] 自动泰坦姿态: 跟随护卫 (Follow)" or "[Mech] Auto-Titan Stance: FOLLOW")
        end
    end
    return u.autoStance
end

local function acquireTarget(u, player, mx, my, px, py, muzzleX, muzzleY)
    if not EntityGetInRadiusWithTag then return nil end
    local range = (u.autoStance == "guard") and A.GUARD_ACQUIRE_RANGE or A.FOLLOW_ACQUIRE_RANGE
    local bestId, bestX, bestY, bestDist, bestScore = nil, nil, nil, nil, 1e9
    for _, eid in ipairs(EntityGetInRadiusWithTag(mx, my - 20, range, "enemy") or {}) do
        if isHostileTarget(eid, player, u.chassis) then
            local ex, ey = EntityGetTransform(eid)
            local ty = ey - 6
            local blocked = RaytraceSurfaces and RaytraceSurfaces(muzzleX, muzzleY, ex, ty)
            if not blocked then
                local dm = math.sqrt((ex - mx) ^ 2 + (ty - (my - 20)) ^ 2)
                local dp = (px and py) and math.sqrt((ex - px) ^ 2 + (ty - py) ^ 2) or dm
                -- Prioritize threats menacing the player closely
                local score = dm + (dp < 110 and -45 or 0)
                if score < bestScore then
                    bestId, bestX, bestY, bestDist, bestScore = eid, ex, ty, dm, score
                end
            end
        end
    end
    return bestId, bestX, bestY, bestDist
end

local function tryRelocateNearPlayer(u, px, py)
    if not EntitySetTransform then return false end
    local offsets = { -62, 62, -44, 44, -84, 84, 0 }
    local bestX, bestY = nil, nil
    for _, ox in ipairs(offsets) do
        local cx = px + ox
        local landY = py
        local hasFloor = true
        if RaytracePlatforms then
            local hit, _, fy = RaytracePlatforms(cx, py - 14, cx, py + 76)
            if hit and fy then landY = fy - 2 else hasFloor = false end
        end
        if hasFloor then
            local blocked = RaytraceSurfaces and RaytraceSurfaces(cx, landY - 3, cx, landY - 32)
            if not blocked then
                bestX, bestY = cx, landY
                break
            end
        end
    end
    if not bestX then bestX, bestY = px, py - 4 end

    EntitySetTransform(u.chassis, bestX, bestY)
    if EntityApplyTransform then EntityApplyTransform(u.chassis, bestX, bestY) end
    u.x, u.y = bestX, bestY
    u.autoStuckTicks = 0
    local cd = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(u.chassis, "CharacterDataComponent")
    if cd then ComponentSetValue2(cd, "mVelocity", 0, 0) end
    if GameCreateCosmeticParticle then
        GameCreateCosmeticParticle("spark_blue", bestX, bestY - 18, 12, 0, -55, 0, 0.14, 0.30, true, true, false, false, 0, 30)
    end
    if GamePlaySound then
        GamePlaySound("data/audio/Desktop/animals.bank", "animals/robot/land", bestX, bestY)
        GamePlaySound("data/audio/Desktop/player.bank", "player/air_whoosh", bestX, bestY)
    end
    return true
end

-- Main per-frame Auto-Titan update (called from mech_runtime.preUpdate when unit.mode == "parked").
function A.tick(u, player, px, py, footOff, tryStepUpFn, frame)
    if not u or not alive(u.chassis) then return end
    if not u.autoStance then u.autoStance = "follow" end
    local eval = u.eval
    local mx, my = u.x, u.y
    local cd = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(u.chassis, "CharacterDataComponent")
    local mCtrl = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(u.chassis, "ControlsComponent")
    local grounded = cd and ComponentGetValue2(cd, "is_on_ground") == true or false
    local collidedH = cd and ComponentGetValue2(cd, "mCollidedHorizontally") == true or false
    local vx, vy = 0, 0
    if cd then vx, vy = ComponentGetValue2(cd, "mVelocity") end

    local dx = px - mx
    local dy = py - my
    local dist = math.sqrt(dx * dx + dy * dy)
    local moveDir = 0
    local jetIntensity = 0
    local treadIntensity = 0
    local isTank = eval.parts and eval.parts.legs and eval.parts.legs.legType == "tank"

    if u.autoStance == "follow" then
        if dist > A.RELOCATE_DIST then
            tryRelocateNearPlayer(u, px, py)
            mx, my = u.x, u.y
            dx, dy = px - mx, py - my
            dist = math.sqrt(dx * dx + dy * dy)
            vx, vy = 0, 0
        else
            if dist > A.FOLLOW_MAX_DIST or math.abs(dx) > 74 then
                moveDir = dx >= 0 and 1 or -1
                if collidedH then
                    u.autoStuckTicks = (u.autoStuckTicks or 0) + 1
                    if u.autoStuckTicks >= A.STUCK_RELOCATE_FRAMES and dist > 110 then
                        tryRelocateNearPlayer(u, px, py)
                        mx, my = u.x, u.y
                        moveDir = 0
                    end
                else
                    u.autoStuckTicks = 0
                end
            else
                u.autoStuckTicks = 0
            end

            -- Jet-boost upward when following player up a high platform
            local needLift = (dy < -30) and (dist > 55) and (u.en or 0) > 8
            if needLift and cd then
                jetIntensity = 0.72
                u.en = math.max(0, u.en - (eval.hoverEnPerSec or 24) / 60)
                local flyMult = clamp(eval.hoverThrust or 1.0, 0.6, 2.2)
                local nextVy = math.max(-135 * flyMult, vy - 24 * flyMult)
                local nextVx = moveDir ~= 0 and clamp(vx + moveDir * 12, -145, 145) or vx
                ComponentSetValue2(cd, "mVelocity", nextVx, nextVy)
                vx, vy = nextVx, nextVy
                if GameCreateCosmeticParticle and frame % 3 == 0 then
                    local bx = (u.lastGeo and u.lastGeo.boosterX) or (mx - u.facing * 8)
                    local by = (u.lastGeo and u.lastGeo.boosterY) or (my - 22)
                    GameCreateCosmeticParticle("spark_blue", bx, by + 4, 2, -u.facing * 18, 70, 0, 0.08, 0.16, true, true, false, false, 0, 20)
                end
            else
                u.en = math.min(u.enMax, (u.en or 0) + (eval.enRegen or 24) / 60)
            end
        end
    else
        -- Guard mode: hold position & steadily recharge EN
        u.autoStuckTicks = 0
        u.en = math.min(u.enMax, (u.en or 0) + (eval.enRegen or 24) / 60)
    end

    if mCtrl then
        ComponentSetValue2(mCtrl, "mButtonDownLeft", moveDir < 0)
        ComponentSetValue2(mCtrl, "mButtonDownRight", moveDir > 0)
        ComponentSetValue2(mCtrl, "mButtonDownUp", false)
        ComponentSetValue2(mCtrl, "mButtonDownDown", false)
        ComponentSetValue2(mCtrl, "mButtonDownJump", false)
        ComponentSetValue2(mCtrl, "mButtonDownFly", false)
    end

    -- Auto-Titan uses the exact same 20-28px procedural step climber!
    if (u.stepClimbTimer or 0) > 0 then u.stepClimbTimer = u.stepClimbTimer - 1 end
    if moveDir ~= 0 and jetIntensity <= 0 and (grounded or (u.stepClimbTimer or 0) > 0) and tryStepUpFn then
        if tryStepUpFn(u, mx, my, moveDir, eval, cd, footOff) then
            mx, my = u.x, u.y
            if cd then vx, vy = ComponentGetValue2(cd, "mVelocity") end
        end
    end

    if isTank and grounded and (moveDir ~= 0 or math.abs(vx) > 20) then
        treadIntensity = 0.72
    end
    if GameEntityPlaySoundLoop then
        if jetIntensity > 0 then GameEntityPlaySoundLoop(u.chassis, "nh_mech_jet_loop", jetIntensity) end
        if treadIntensity > 0 then GameEntityPlaySoundLoop(u.chassis, "nh_mech_tread_loop", treadIntensity) end
    end

    -- Target Acquisition, Smooth Aim Tracking & Balanced Auto-Titan Combat
    local g0 = rigMod.computeGeometry(u.loadout, mx, my, footOff, 1.0, 0)
    local aimOriginY = g0 and g0.aimOriginY or (my - 28)
    local geo = u.lastGeo or {}
    local muzzleX = geo.muzzleX or (mx + u.facing * 14)
    local muzzleY = geo.muzzleY or aimOriginY
    local tid, tx, ty, tdist = acquireTarget(u, player, mx, my, px, py, muzzleX, muzzleY)
    if tid then
        local desiredAng = math.atan2(ty - aimOriginY, tx - mx)
        u.aimAngle = stepAngle(u.aimAngle or 0, desiredAng, 0.20)
        if math.abs(tx - mx) > 3 then u.facing = tx >= mx and 1 or -1 end
        u.autoTarget = { id = tid, x = tx, y = ty, dist = tdist }
    else
        u.autoTarget = nil
        if moveDir ~= 0 then u.facing = moveDir end
        local idleAng = (u.facing < 0) and math.pi or 0
        u.aimAngle = stepAngle(u.aimAngle or idleAng, idleAng, 0.14)
    end

    weapons.tickAutoCombat(u, player, grounded, tid, tdist, frame)

    -- Subtle optical visor scan spark indicating active AI stance
    if GameCreateCosmeticParticle and frame % 20 == 0 then
        local mat = (u.autoStance == "guard") and "spark_yellow" or "spark_blue"
        GameCreateCosmeticParticle(mat, mx + u.facing * 4, my - 35, 1, u.facing * 12, -4, 0, 0.08, 0.16, true, true, false, false, 0, 0)
    end

    local pose = rigMod.stepKinematics(u.rig, eval, mx, my, vx, vy, u.facing, grounded, collidedH, {
        footOffset = footOff,
        cruise = false,
        dashing = false,
        activeHand = u.activeHand,
    }, frame)
    if pose then pose.recoilPx = u.recoilPx or 0 end
    u.lastGeo = rigMod.sync(u.rig, u.loadout, mx, my, u.facing, u.aimAngle, pose)
end

NHMechAuto = A
return A
