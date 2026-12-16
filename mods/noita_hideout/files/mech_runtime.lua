-- Armored Core V x Titanfall Independent Vehicle Mech Runtime (Stage 5: Auto-Titan, Kill Repair, Ammo Regen & EW Isolation).
-- Orchestrates a single authoritative physical Mech Chassis entity (mech_chassis.xml) across
-- Auto-Titan (Follow/Guard) and Piloted states:
--   * mech_rig.lua     -> 8-layer z_index 0.26..0.44 visual rig + procedural leg gait & landing squat
--   * mech_cockpit.lua -> true Seat-in-Chest pilot occlusion + EW local-owner isolation
--   * mech_vitals.lua  -> cross-VM Shield / Armor / Doomed / Core Charge / Mitigation bus
--   * mech_weapons.lua -> all 5 Hand Weapons, 3 Shoulder Weapons (B), Battlefield reserve ammo regen, 3 Arms (RMB), 3 Body (Q), 3 Core (C) & Nuclear Eject
--   * mech_auto.lua    -> Auto-Titan Follow/Guard AI, anti-stuck tactical relocate & 65% ROF support fire
-- Auto-recovers to orbital standby ("ready") on Save & Quit reload, chunk unload, far walk, or portal jump.

local catalog = NHMechCatalog or dofile("mods/noita_hideout/files/mech_catalog.lua")
local mechState = NHMechState or dofile("mods/noita_hideout/files/mech_state.lua")
local rigMod = NHMechRig or dofile("mods/noita_hideout/files/mech_rig.lua")
local cockpit = NHMechCockpit or dofile("mods/noita_hideout/files/mech_cockpit.lua")
local vitals = NHMechVitals or dofile("mods/noita_hideout/files/mech_vitals.lua")
local weapons = NHMechWeapons or dofile("mods/noita_hideout/files/mech_weapons.lua")
local autoAi = NHMechAuto or dofile("mods/noita_hideout/files/mech_auto.lua")

local M = {
    WORLD_SCALE = rigMod.WORLD_SCALE,
    EMBARK_RADIUS = 42,
    DISEMBARK_HOLD_FRAMES = 27,
    DOOMED_DURATION_FRAMES = vitals.DOOMED_DURATION_FRAMES,
    DOME_DURATION_FRAMES = 360,
    SHIELD_REGEN_DELAY_FRAMES = vitals.SHIELD_REGEN_DELAY_FRAMES,
    CRUISE_TRANSITION_FRAMES = 15,
    DASH_FRAMES = 12,
    WALL_KICK_COOLDOWN = 18,
    DASH_BASE_SPEED = 330,
    CRUISE_BASE_SPEED = 220,
    UNLOAD_RECOVER_DIST = 850,
    TELEPORT_DETECT_DIST = 160,
}

local mechRoot = "mods/noita_hideout/files/mech/"

-- Single authoritative live mech vehicle in world (nil when in orbital standby)
local unit = nil
local prevKeys = {
    shift = false, cruise = false, interact = false, jump = false, slot1 = false, slot2 = false,
    rmb = false, reload = false, shoulder = false, body = false, core = false, stance = false,
}
local lastWheelFrame = -100
local prevFootX, prevFootY = nil, nil

local function alive(id)
    return id and id ~= 0 and (not EntityGetIsAlive or EntityGetIsAlive(id))
end

local function nowFrame()
    return GameGetFrameNum and GameGetFrameNum() or 0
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

local function keyDown(code)
    return InputIsKeyDown and InputIsKeyDown(code) == true or false
end

function M.cruiseKeyCode()
    local raw = ModSettingGet and ModSettingGet("noita_hideout.mech_cruise_key")
    local code = tonumber(raw)
    if not code or code < 1 then code = 25 end -- V
    local names = { [25] = "V", [27] = "X", [29] = "Z", [226] = "Alt" }
    return code, names[code] or "V"
end

function M.isPiloting(player)
    if not unit or unit.mode ~= "piloted" then return false end
    if not alive(unit.chassis) then return false end
    if player and unit.owner ~= player then return false end
    return alive(unit.owner)
end

function M.activeUnit()
    return unit
end

function M.pilotState()
    if unit and unit.mode == "piloted" then return unit end
    return nil
end

function M.parkedState()
    if unit and unit.mode == "parked" then return unit end
    return nil
end

function M.chassisFootOffset(chassis)
    if alive(chassis) and EntityGetFirstComponentIncludingDisabled then
        local cd = EntityGetFirstComponentIncludingDisabled(chassis, "CharacterDataComponent")
        if cd then
            local maxY = tonumber(ComponentGetValue2(cd, "collision_aabb_max_y"))
            if maxY and maxY > 0 and maxY < 16 then return maxY end
        end
    end
    return 2.0
end

local function destroyUnitEntities(u)
    if not u then return end
    if u.rig then rigMod.destroy(u.rig) end
    if alive(u.domeId) and EntityKill then EntityKill(u.domeId) end
    if alive(u.chassis) and EntityKill then EntityKill(u.chassis) end
end

local function clearChassisControls(chassis)
    if not alive(chassis) or not EntityGetFirstComponentIncludingDisabled then return end
    local ctrl = EntityGetFirstComponentIncludingDisabled(chassis, "ControlsComponent")
    if not ctrl then return end
    for _, action in ipairs({ "Left", "Right", "Up", "Down", "Jump", "Fly" }) do
        ComponentSetValue2(ctrl, "mButtonDown" .. action, false)
    end
end

local function setChassisPlatforming(chassis, enabled, grav)
    if not alive(chassis) or not EntityGetFirstComponentIncludingDisabled then return end
    local plat = EntityGetFirstComponentIncludingDisabled(chassis, "CharacterPlatformingComponent")
    if not plat then return end
    if EntitySetComponentIsEnabled and (not ComponentGetIsEnabled or ComponentGetIsEnabled(plat) ~= enabled) then
        EntitySetComponentIsEnabled(chassis, plat, enabled)
    end
    if grav ~= nil and ComponentGetValue2(plat, "pixel_gravity") ~= grav then
        ComponentSetValue2(plat, "pixel_gravity", grav)
    end
end

local function configureChassis(chassis, eval)
    if not alive(chassis) or not EntityGetFirstComponentIncludingDisabled then return end
    local plat = EntityGetFirstComponentIncludingDisabled(chassis, "CharacterPlatformingComponent")
    if plat then
        local spd = clamp(eval.moveSpeed or 1.0, 0.5, 2.0)
        local jmp = clamp(eval.jumpPower or 1.0, 0.5, 2.0)
        local fly = clamp(eval.hoverThrust or 1.0, 0.6, 2.2)
        ComponentSetValue2(plat, "run_velocity", 150 * spd)
        ComponentSetValue2(plat, "velocity_min_x", -150 * spd)
        ComponentSetValue2(plat, "velocity_max_x", 150 * spd)
        ComponentSetValue2(plat, "fly_velocity_x", 145 * spd)
        ComponentSetValue2(plat, "jump_velocity_y", -205 * jmp)
        ComponentSetValue2(plat, "fly_speed_max_up", 95 * fly)
    end
    local hb = EntityGetFirstComponentIncludingDisabled(chassis, "HitboxComponent")
    if hb then
        local isTank = eval.parts and eval.parts.legs and eval.parts.legs.legType == "tank"
        ComponentSetValue2(hb, "aabb_min_x", -10)
        ComponentSetValue2(hb, "aabb_max_x", 10)
        ComponentSetValue2(hb, "aabb_min_y", isTank and -30 or -40)
        ComponentSetValue2(hb, "aabb_max_y", 2)
    end
    local dm = EntityGetFirstComponentIncludingDisabled(chassis, "DamageModelComponent")
    if dm and eval.hazardImmune then
        ComponentSetValue2(dm, "materials_damage", false)
        if ComponentObjectSetValue2 then
            ComponentObjectSetValue2(dm, "damage_multipliers", "fire", 0)
            ComponentObjectSetValue2(dm, "damage_multipliers", "poison", 0)
            ComponentObjectSetValue2(dm, "damage_multipliers", "radioactive", 0)
        end
    end
end

local function buildStateSnapshot(u)
    local v = (u and alive(u.chassis)) and vitals.read(u.chassis) or nil
    return {
        armor = v and v.armor or (u and u.armor) or 0,
        shield = v and v.shield or (u and u.shield) or 0,
        coreCharge = v and v.coreCharge or (u and u.coreCharge) or 0,
        ammo = u and weapons.totalAmmoSnapshot(u) or nil,
    }
end

local function syncUnitFromVitals(u)
    if not u or not alive(u.chassis) then return nil end
    local v = vitals.read(u.chassis)
    if not v then return nil end
    u.armor = v.armor
    u.maxArmor = v.maxArmor
    u.shield = v.shield
    u.maxShield = v.maxShield
    u.doomed = v.doomed
    u.doomedTimer = v.doomedTimer
    u.coreCharge = v.coreCharge
    u.lastHitFrame = v.lastHitFrame
    return v
end

local function commitFieldSync(state, u, mode, commit)
    local snap = buildStateSnapshot(u)
    local function applyState(st)
        if not st or not st.mech or not st.mech.active or st.mech.active == false then return true end
        if mode == "eject_disabled" then
            mechState.syncFieldState(st, snap)
            mechState.markDisabled(st)
        elseif mode == "destroyed" or mode == "nuclear_eject" then
            mechState.markDestroyed(st)
        else
            mechState.syncFieldState(st, snap)
        end
        return true
    end
    if commit then commit(applyState)
    elseif state then applyState(state) end
end

-- === Procedural 20-28px High-Step Obstacle Climbing (matches mech scale without climbing sheer walls) ===
local function tryMechStepUp(u, mx, my, dir, eval, cd, footOff)
    if not RaytraceSurfaces or not EntitySetTransform or dir == 0 then return false end
    local isTank = eval and eval.parts and eval.parts.legs and eval.parts.legs.legType == "tank"
    local maxStep = isTank and 24 or 28
    local fOff = footOff or 2.0
    local footY = my + fOff
    local probeX = mx + dir * 10

    -- 1. Check for blocking step ahead at ankle or shin height
    local hitA, hxA = RaytraceSurfaces(mx, footY - 4, probeX, footY - 4)
    local hitB, hxB = false, nil
    if not hitA then
        hitB, hxB = RaytraceSurfaces(mx, footY - 11, probeX, footY - 11)
    end
    if not hitA and not hitB then return false end
    local rawHitX = hitA and hxA or hxB
    local sampleX = rawHitX and (rawHitX + dir * 2) or probeX
    if dir > 0 then sampleX = clamp(sampleX, mx + 5, mx + 12)
    else sampleX = clamp(sampleX, mx - 12, mx - 5) end

    -- 2. Scan downward from maxStep+2 above feet to locate exact ledge top (rejects sheer cliffs!)
    local scanTopY = footY - maxStep - 2
    local hitTop, _, topY = RaytraceSurfaces(sampleX, scanTopY, sampleX, footY - 2)
    if not hitTop or not topY then return false end
    if topY <= scanTopY + 1.5 then return false end
    local stepH = footY - topY
    local minStep = ((u.stepClimbTimer or 0) > 0) and 1 or 5
    if stepH < minStep or stepH > maxStep then return false end

    -- 3. Confirm unobstructed headroom above current body and across target ledge
    local targetY = topY - fOff - 1
    if RaytraceSurfaces(mx, my - 13, mx, targetY - 14) then return false end
    local clearEndX = sampleX + dir * 4
    if RaytraceSurfaces(mx, targetY - 13, clearEndX, targetY - 13) then return false end
    if RaytraceSurfaces(mx, targetY - 2, clearEndX, targetY - 2) then return false end

    -- 4. Smooth upward lift (max 8-9px/frame) and clean forward stride once clearing the lip
    local rem = my - targetY
    if rem <= 0 then return false end
    local finishing = rem <= 9
    local lift = finishing and rem or 8
    local newY = my - lift
    local newX = finishing and (mx + dir * 3) or mx
    EntitySetTransform(u.chassis, newX, newY)
    if EntityApplyTransform then EntityApplyTransform(u.chassis, newX, newY) end
    u.x, u.y = newX, newY
    u.stepClimbTimer = finishing and 0 or 6
    if cd then
        local spd = 145 * clamp((eval and eval.moveSpeed) or 1.0, 0.5, 2.0)
        ComponentSetValue2(cd, "mVelocity", dir * spd, finishing and -6 or -24)
    end
    return true
end
M.tryStepUp = tryMechStepUp

-- === Safe Terrain Crush & Boost Charge Ramming (max_durability_to_destroy <= 10!) ===
local function triggerTerrainCrush(x, y, facing, legsDef)
    if not EntityLoad then return end
    local dx = facing * 9
    EntityLoad(mechRoot .. "mech_crush_walk.xml", x + dx, y - 3)
    EntityLoad(mechRoot .. "mech_crush_walk.xml", x + dx, y - 14)
    if legsDef and (legsDef.terrainCrush or 1) >= 2 then
        EntityLoad(mechRoot .. "mech_crush_walk.xml", x + facing * 13, y - 7)
    end
end

local function triggerDashBreachAndRam(u, x, y, dirX, dirY)
    local eval = u.eval
    if EntityLoad then
        local xml = (eval.dashBreakPower or 2) >= 3 and "mech_breach_tank.xml" or "mech_breach_dash.xml"
        EntityLoad(mechRoot .. xml, x + dirX * 14, y - 10 + dirY * 8)
    end
    if not EntityGetInRadiusWithTag or not EntityInflictDamage then return end
    local isTank = eval.parts and eval.parts.legs and eval.parts.legs.legType == "tank"
    local radius = isTank and 28 or 20
    local ramEngineDmg = (isTank and 110 or 50) / 25
    local responsible = alive(u.owner) and u.owner or u.chassis
    for _, enemy in ipairs(EntityGetInRadiusWithTag(x + dirX * 10, y - 8, radius, "enemy") or {}) do
        if alive(enemy) and enemy ~= u.owner and enemy ~= u.chassis then
            EntityInflictDamage(enemy, ramEngineDmg, "DAMAGE_MELEE", "mech_boost_charge", "NORMAL", dirX * 180, -85, responsible)
            local vel = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(enemy, "VelocityComponent")
            if vel then
                ComponentSetValue2(vel, "mVelocity", dirX * (isTank and 340 or 230), -110)
            end
        end
    end
end

-- === Titanfall Drop -> Spawns Authoritative Physical Chassis Entity ===
function M.dropAt(state, player, x, y)
    if not state or not state.mech or not state.mech.active or state.mech.active == false then return false end
    if not cockpit.isLocalOwner(player) then return false end
    -- Recover any existing parked unit cleanly before dropping at new coordinates
    if unit then
        if unit.mode == "piloted" then return false end
        destroyUnitEntities(unit)
        unit = nil
    end

    local active = state.mech.active
    local eval = catalog.evaluate(active.loadout)
    local dropArmor = active.armor or eval.maxArmor
    local dropShield = active.shield or eval.maxShield
    if active.status == "ready" and dropArmor <= 0 then
        dropArmor = active.maxArmor or eval.maxArmor
        dropShield = active.maxShield or eval.maxShield
    end
    local landY = y
    if RaytracePlatforms then
        local hit, _, fy = RaytracePlatforms(x, y - 6, x, y + 48)
        if hit and fy then landY = fy - 2 end
    end

    local chassis = EntityLoad and EntityLoad(mechRoot .. "mech_chassis.xml", x, landY) or nil
    if not alive(chassis) then return false end
    local ownerKey = cockpit.localOwnerKey()
    cockpit.tagOwner(chassis, ownerKey, player)
    configureChassis(chassis, eval)
    vitals.init(chassis, {
        armor = dropArmor,
        maxArmor = active.maxArmor or eval.maxArmor,
        shield = dropShield,
        maxShield = active.maxShield or eval.maxShield,
        coreCharge = active.coreCharge or 0,
        pilotId = 0,
    })

    local domeId = EntityLoad and EntityLoad(mechRoot .. "mech_dome_shield.xml", x, landY - 22) or nil
    if domeId then cockpit.tagOwner(domeId, ownerKey, player) end
    local rig = rigMod.build(active.loadout, x, landY)
    for _, eid in pairs(rig and rig.parts or {}) do
        cockpit.tagOwner(eid, ownerKey, player)
    end
    local footOff = M.chassisFootOffset(chassis)
    local geo = rigMod.sync(rig, active.loadout, x, landY, 1, 0, { footOffset = footOff, legFrame = 1, activeHand = "primary" })

    unit = {
        mode = "parked",
        autoStance = "follow",
        autoStuckTicks = 0,
        autoTarget = nil,
        guardX = x,
        guardY = landY,
        ownerKey = ownerKey,
        chassis = chassis,
        rig = rig,
        domeId = domeId,
        domeUntil = nowFrame() + M.DOME_DURATION_FRAMES,
        owner = player,
        x = x,
        y = landY,
        facing = 1,
        aimAngle = 0,
        loadout = active.loadout,
        eval = eval,
        armor = dropArmor,
        maxArmor = active.maxArmor or eval.maxArmor,
        shield = dropShield,
        maxShield = active.maxShield or eval.maxShield,
        coreCharge = active.coreCharge or 0,
        doomed = false,
        doomedTimer = 0,
        lastHitFrame = -999,
        en = eval.enMax,
        enMax = eval.enMax,
        dashCharges = eval.dashCharges,
        dashMax = eval.dashCharges,
        dashRegenTimer = 0,
        dashFrames = 0,
        dashDirX = 1,
        dashDirY = 0,
        wallKickCd = 0,
        cruise = false,
        cruiseTransition = 0,
        activeHand = "primary",
        ammo = {
            primary = active.ammo.primary,
            bay = active.ammo.bay,
            shoulder = active.ammo.shoulder,
        },
        bodyActiveCd = 0,
        armsActiveCd = 0,
        shoulderCd = 0,
        holdDisembark = 0,
        stepTick = 0,
        stepClimbTimer = 0,
        seatX = geo and geo.seatX or x,
        seatY = geo and geo.seatY or (landY - 30),
        lastGeo = geo,
        pausedSuspended = false,
    }
    weapons.initCombatState(unit)

    if GameScreenshake then GameScreenshake(18, x, landY) end
    if GamePlaySound then
        GamePlaySound("data/audio/Desktop/explosion.bank", "explosions/magic_rocket_big", x, landY)
        GamePlaySound("data/audio/Desktop/animals.bank", "animals/robot/land", x, landY)
    end
    if GamePrintImportant then
        if isZh() then
            GamePrintImportant("泰坦已着陆", "靠近按 E 登机驾驶 · 穹顶护盾已展开")
        else
            GamePrintImportant("Titanfall Complete", "Press E near mech to embark - Dome Shield active")
        end
    end
    return true, unit
end

-- === Embark -> Seats Pilot Inside Armored Chest of the SAME Live Mech Entity ===
function M.embark(state, player)
    if not cockpit.isLocalOwner(player) or not unit or unit.mode ~= "parked" or not alive(unit.chassis) then return false end
    if unit.ownerKey and unit.ownerKey ~= cockpit.localOwnerKey() then return false end
    if not state or not state.mech or not state.mech.active or state.mech.active == false then return false end

    local mx, my = unit.x, unit.y
    if EntityGetTransform then mx, my = EntityGetTransform(unit.chassis) end
    unit.x, unit.y = mx, my
    unit.mode = "piloted"
    unit.owner = player
    unit.holdDisembark = 0
    unit.pausedSuspended = false
    syncUnitFromVitals(unit)

    local footOff = M.chassisFootOffset(unit.chassis)
    local pose = { footOffset = footOff, legFrame = 1, activeHand = unit.activeHand }
    local geo = rigMod.sync(unit.rig, unit.loadout, mx, my, unit.facing, unit.aimAngle, pose)
    unit.seatX = geo and geo.seatX or mx
    unit.seatY = geo and geo.seatY or (my - 30)
    unit.lastGeo = geo

    cockpit.seat(player, unit.chassis, unit.seatX, unit.seatY)
    if GamePlaySound then GamePlaySound("data/audio/Desktop/misc.bank", "misc/beam_from_sky_kick", mx, my) end
    return true, unit
end

-- === Disembark / Emergency Eject / Destruction / Orbital Auto-Recovery ===
function M.disembark(state, player, opts)
    opts = opts or {}
    if not unit then return false end
    local u = unit
    local target = player or u.owner
    local mx, my = u.x, u.y
    if alive(u.chassis) and EntityGetTransform then mx, my = EntityGetTransform(u.chassis) end
    u.x, u.y = mx, my

    clearChassisControls(u.chassis)
    setChassisPlatforming(u.chassis, true, 600)
    vitals.setMitigation(u.chassis, 1.0, false)
    u.vortexHeld = false
    syncUnitFromVitals(u)
    local mode = opts.mode or "normal"
    commitFieldSync(state, u, mode, opts.commit)

    local wasPiloted = (u.mode == "piloted")
    if wasPiloted then
        local ejectOpts = { keepPosition = opts.keepPosition == true }
        if mode == "nuclear_eject" then
            ejectOpts.ejectVy = -440
            ejectOpts.iframes = 75
        elseif mode == "eject_disabled" then
            ejectOpts.ejectVy = -340
            ejectOpts.iframes = 48
        elseif mode == "destroyed" then
            ejectOpts.ejectVy = -290
            ejectOpts.iframes = 48
        elseif mode == "normal" and not opts.keepPosition then
            ejectOpts.ejectVy = -110
            ejectOpts.iframes = 15
        end
        cockpit.unseat(target, u.chassis, mx, my - 8, ejectOpts)
    end

    if mode == "nuclear_eject" then
        destroyUnitEntities(u)
        unit = nil
        if GameScreenshake then GameScreenshake(38, mx, my) end
        if EntityLoad then EntityLoad("mods/noita_hideout/files/pod_open_fx.xml", mx, my) end
        if GamePrintImportant then
            if isZh() then GamePrintImportant("核能弹射成功", "核心自爆清场 · 已装部件消耗 · 全部蓝图保留")
            else GamePrintImportant("Nuclear Eject!", "Reactor core detonated - all unlocked blueprints retained") end
        end
    elseif mode == "eject_disabled" then
        destroyUnitEntities(u)
        unit = nil
        if GameScreenshake then GameScreenshake(20, mx, my) end
        if EntityLoad then EntityLoad("mods/noita_hideout/files/pod_open_fx.xml", mx, my) end
        if GamePrintImportant then
            if isZh() then GamePrintImportant("紧急弹射成功", "机甲大破已紧急回收 · 杀敌或回藏身处修复")
            else GamePrintImportant("Emergency Eject", "Mech disabled & recovered - repair via kills, gold or 4x10 packs") end
        end
    elseif mode == "destroyed" then
        destroyUnitEntities(u)
        unit = nil
        if GameScreenshake then GameScreenshake(32, mx, my) end
        if EntityLoad then EntityLoad("mods/noita_hideout/files/pod_open_fx.xml", mx, my) end
        if GamePrintImportant then
            if isZh() then GamePrintImportant("机甲已彻底损毁", "已装部件随战损消耗 · 全部已解锁蓝图完好保留")
            else GamePrintImportant("Mech Destroyed", "Mounted parts lost - all unlocked blueprints retained") end
        end
    elseif opts.noPark then
        destroyUnitEntities(u)
        unit = nil
    else
        -- Keep the SAME live physical mech chassis parked right on the floor!
        u.mode = "parked"
        u.cruise = false
        u.dashFrames = 0
        u.holdDisembark = 0
        u.stepClimbTimer = 0
        u.recoilPx = 0
        u.armsActiveKind = nil
        u.armsActiveTimer = 0
        u.bodyActiveKind = nil
        u.bodyActiveTimer = 0
        u.coreActiveKind = nil
        u.coreActiveTimer = 0
        u.pausedSuspended = false
        local footOff = M.chassisFootOffset(u.chassis)
        u.lastGeo = rigMod.sync(u.rig, u.loadout, mx, my, u.facing, 0, {
            footOffset = footOff, legFrame = 1, activeHand = u.activeHand,
        })
    end
    return true
end

-- Helper: auto-recovers a parked mech to orbital standby ("ready") when unloaded or walked far away.
local function recoverParkedToStandby(state, u, commit, reason)
    commitFieldSync(state, u, "normal", commit)
    destroyUnitEntities(u)
    unit = nil
    if GamePrint then
        if reason == "disabled" then
            GamePrint(isZh() and "[机甲] 停放机甲受损大破，已紧急回收至整备库。" or "[Mech] Parked mech disabled and recovered to hangar.")
        else
            GamePrint(isZh() and "[机甲] 停放机甲已自动回收至轨道待命，可随时免费重新呼叫。" or "[Mech] Parked mech auto-recovered to orbital standby (free redeploy).")
        end
    end
end

-- Cross-VM damage entry convenience wrapper (delegates directly to mech_vitals bus!).
function M.onPilotHit(player, damage)
    local chassisId = cockpit.findChassisForPilot(player)
    if not chassisId and unit and unit.mode == "piloted" and unit.owner == player and alive(unit.chassis) then
        chassisId = unit.chassis
    end
    if not chassisId then return false end
    local ok = vitals.applyDamage(chassisId, damage, "pilot_splash")
    if ok and unit and unit.chassis == chassisId then syncUnitFromVitals(unit) end
    return ok
end

-- Drains cross-VM kill repair queue (enemy_loot.lua -> nh_mech_kill_queue) and syncs both persistent state & live mech!
local function drainKillRepairs(state, player, commit)
    if not state or not cockpit.isLocalOwner(player) or not GlobalsGetValue or not GlobalsSetValue then return end
    local q = GlobalsGetValue("nh_mech_kill_queue", "")
    if not q or q == "" then return end
    GlobalsSetValue("nh_mech_kill_queue", "")
    local tiers = {}
    for t in q:gmatch("[^,]+") do
        if t == "normal" or t == "elite" or t == "boss" then tiers[#tiers + 1] = t end
    end
    if #tiers == 0 then return end

    local finishedDisabled = false
    local function applyKills(st)
        if not st or not st.mech or not st.mech.active or st.mech.active == false then return true end
        local wasDisabled = st.mech.active.status == "disabled"
        for _, tier in ipairs(tiers) do
            mechState.onEnemyKill(st, tier)
        end
        if wasDisabled and st.mech.active.status == "ready" then
            finishedDisabled = true
        end
        return true
    end
    if commit then commit(applyKills)
    else applyKills(state) end

    if finishedDisabled and GamePrintImportant then
        if isZh() then GamePrintImportant("机甲修复完成!", "大破机甲已完成战地整备，可随时免费重新呼叫")
        else GamePrintImportant("Mech Repaired!", "Disabled mech fully restored - ready for free Titanfall") end
    end

    -- Also reflect armor & reserve ammo repair directly onto live deployed mech!
    if unit and alive(unit.chassis) then
        local v = vitals.read(unit.chassis)
        local eval = unit.eval
        for _, tier in ipairs(tiers) do
            local armGain = math.max(1, math.floor((unit.maxArmor or 600) * (mechState.killArmorPct[tier] or 0.03) + 0.5))
            if v and not v.doomed and v.armor < v.maxArmor then
                v.armor = math.min(v.maxArmor, v.armor + armGain)
            end
            local ammoPct = mechState.killAmmoPct[tier] or 0.04
            for _, slot in ipairs({ "primary", "bay", "shoulder" }) do
                local cap = (eval and eval.ammoMax and eval.ammoMax[slot]) or 0
                if cap > 0 then
                    local curMag = (slot ~= "shoulder" and unit.mag and unit.mag[slot]) or 0
                    local curRes = (unit.ammo and unit.ammo[slot]) or 0
                    local missing = math.max(0, cap - (curMag + curRes))
                    if missing > 0 then
                        local gain = math.min(missing, math.max(1, math.floor(cap * ammoPct + 0.5)))
                        unit.ammo[slot] = curRes + gain
                    end
                end
            end
        end
        if v then
            vitals.write(unit.chassis, v)
            syncUnitFromVitals(unit)
        end
    end
end

-- === Main Pre-Update Loop (Lifecycle, Unload Recovery, Inputs, Physics, Rig Sync) ===
function M.preUpdate(state, player, blocked, commit)
    local frame = nowFrame()
    drainKillRepairs(state, player, commit)

    -- Expire Titanfall Dome Shield cleanly
    if unit and unit.domeId and frame >= (unit.domeUntil or 0) then
        if alive(unit.domeId) and EntityKill then EntityKill(unit.domeId) end
        unit.domeId = nil
    end

    -- Read raw WASD + Space + Mech & Stage 4/5 keys (arrow keys intentionally NOT bound per user preference)
    local shiftNow = keyDown(225) or keyDown(229)
    local cruiseCode = M.cruiseKeyCode()
    local cruiseNow = keyDown(cruiseCode)
    local slot1Now = keyDown(30)
    local slot2Now = keyDown(31)
    local interactNow = keyDown(8) -- E
    if not interactNow and (not unit or unit.mode ~= "piloted") and alive(player) and EntityGetFirstComponentIncludingDisabled then
        local pCtrl = EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
        if pCtrl and ComponentGetValue2(pCtrl, "mButtonDownInteract") == true then interactNow = true end
    end
    local jumpNow = keyDown(26) or keyDown(44) -- W or Space
    local fireNow = InputIsMouseButtonDown and InputIsMouseButtonDown(1) == true or false
    local rmbNow = InputIsMouseButtonDown and InputIsMouseButtonDown(2) == true or false
    local reloadNow = keyDown(21) -- R
    local shoulderNow = keyDown(5) -- B
    local bodyNow = keyDown(20) -- Q
    local coreNow = keyDown(6) -- C
    local stanceNow = keyDown(27) -- X (Auto-Titan Follow/Guard toggle when on foot)

    local shiftEdge = shiftNow and not prevKeys.shift
    local cruiseEdge = cruiseNow and not prevKeys.cruise
    local interactEdge = interactNow and not prevKeys.interact
    local jumpEdge = jumpNow and not prevKeys.jump
    local slot1Edge = slot1Now and not prevKeys.slot1
    local slot2Edge = slot2Now and not prevKeys.slot2
    local rmbEdge = rmbNow and not prevKeys.rmb
    local reloadEdge = reloadNow and not prevKeys.reload
    local shoulderEdge = shoulderNow and not prevKeys.shoulder
    local bodyEdge = bodyNow and not prevKeys.body
    local coreEdge = coreNow and not prevKeys.core
    local stanceEdge = stanceNow and not prevKeys.stance
    prevKeys.shift, prevKeys.cruise, prevKeys.interact, prevKeys.jump, prevKeys.slot1, prevKeys.slot2 =
        shiftNow, cruiseNow, interactNow, jumpNow, slot1Now, slot2Now
    prevKeys.rmb, prevKeys.reload, prevKeys.shoulder, prevKeys.body, prevKeys.core, prevKeys.stance =
        rmbNow, reloadNow, shoulderNow, bodyNow, coreNow, stanceNow

    -- === CASE 1: No Live Piloted Unit -> Cleanup Stale & Run Auto-Titan AI ===
    if not unit or unit.mode ~= "piloted" then
        local keepChassis = unit and unit.chassis or nil
        local keepParts = unit and rigMod.partIdSet(unit.rig) or nil
        local keepDome = unit and unit.domeId or nil
        cockpit.cleanupStale(player, keepChassis, keepParts, keepDome)

        if unit and unit.mode == "parked" then
            -- Auto-recover on chunk unload, entity loss, portal jump, or far distance!
            if not alive(unit.chassis) then
                prevFootX, prevFootY = nil, nil
                recoverParkedToStandby(state, unit, commit, "unloaded")
                return false
            end
            local mx, my = EntityGetTransform(unit.chassis)
            unit.x, unit.y = mx, my
            if DoesWorldExistAt and not DoesWorldExistAt(mx, my, mx, my) then
                prevFootX, prevFootY = nil, nil
                recoverParkedToStandby(state, unit, commit, "unloaded")
                return false
            end
            if alive(player) and EntityGetTransform then
                local px, py = EntityGetTransform(player)
                local jumpDist = (prevFootX and prevFootY) and math.sqrt((px - prevFootX) ^ 2 + (py - prevFootY) ^ 2) or 0
                prevFootX, prevFootY = px, py
                local dist = math.sqrt((px - mx) ^ 2 + (py - my) ^ 2)
                if dist > M.UNLOAD_RECOVER_DIST or (jumpDist > 360 and dist > 260) then
                    prevFootX, prevFootY = nil, nil
                    recoverParkedToStandby(state, unit, commit, "distance")
                    return false
                end
                -- Keep parked/Auto-Titan vitals synced
                local v = vitals.tick(unit.chassis, unit.eval.shieldRegen, M.SHIELD_REGEN_DELAY_FRAMES)
                syncUnitFromVitals(unit)
                if v and v.armor <= 0 then
                    commitFieldSync(state, unit, "eject_disabled", commit)
                    destroyUnitEntities(unit)
                    unit = nil
                    prevFootX, prevFootY = nil, nil
                    if GamePrint then
                        GamePrint(isZh() and "[机甲] 自动泰坦受损大破，已紧急回收至整备库。" or "[Mech] Auto-Titan disabled and recovered.")
                    end
                    return false
                end
                -- Toggle Auto-Titan Follow / Guard Stance with [X]
                if not blocked and stanceEdge and cockpit.isLocalOwner(player) then
                    autoAi.toggleStance(unit)
                end
                -- Run Auto-Titan Follow/Guard AI, targeting, 65% ROF fire & Battlefield ammo regen
                local footOff = M.chassisFootOffset(unit.chassis)
                autoAi.tick(unit, player, px, py, footOff, tryMechStepUp, frame)
                -- Recompute distance after Auto-Titan movement/relocate before checking [E] Embark
                mx, my = unit.x, unit.y
                dist = math.sqrt((px - mx) ^ 2 + (py - my) ^ 2)
                if not blocked and interactEdge and dist <= M.EMBARK_RADIUS and cockpit.isLocalOwner(player) then
                    local pCtrl = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
                    if pCtrl then
                        ComponentSetValue2(pCtrl, "mButtonDownInteract", false)
                        ComponentSetValue2(pCtrl, "mButtonFrameInteract", -1)
                    end
                    prevFootX, prevFootY = nil, nil
                    M.embark(state, player)
                    return true
                end
            end
        else
            prevFootX, prevFootY = nil, nil
        end
        return false
    end

    -- === CASE 2: Piloting Live Mech Vehicle ===
    local u = unit
    if not alive(u.owner) or u.owner ~= player or not alive(u.chassis) then
        M.disembark(state, u.owner, { mode = "normal", noPark = true, keepPosition = true, commit = commit })
        return false
    end

    -- Resume cleanly after ESC pause
    if u.pausedSuspended then
        u.pausedSuspended = false
        rigMod.setAlpha(u.rig, 1)
        cockpit.seat(player, u.chassis, u.seatX, u.seatY)
    end

    -- Detect external teleport (Holy Mountain portal / Return Gate) -> auto-recover mech safely!
    if EntityGetTransform then
        local px, py = EntityGetTransform(player)
        local tDist = math.sqrt((px - u.seatX) ^ 2 + (py - u.seatY) ^ 2)
        if tDist > M.TELEPORT_DETECT_DIST then
            M.disembark(state, player, { mode = "normal", noPark = true, keepPosition = true, commit = commit })
            if GamePrint then
                GamePrint(isZh() and "[机甲] 检测到空间传送，机甲已自动回收至轨道待命。" or "[Mech] Teleport detected - mech auto-recovered to orbital standby.")
            end
            return false
        end
    end

    local eval = u.eval
    local mx, my = EntityGetTransform(u.chassis)
    u.x, u.y = mx, my

    -- 1. Tick cross-VM Vitals (Shield Regen + Doomed Countdown)
    local v = vitals.tick(u.chassis, eval.shieldRegen, M.SHIELD_REGEN_DELAY_FRAMES)
    syncUnitFromVitals(u)
    if v and v.doomed then
        if interactEdge and not blocked then
            M.disembark(state, player, { mode = "eject_disabled", commit = commit })
            return true
        end
        if v.doomedTimer <= 0 then
            M.disembark(state, player, { mode = "destroyed", commit = commit })
            return true
        end
    elseif not blocked then
        if interactNow then
            u.holdDisembark = u.holdDisembark + 1
            if u.holdDisembark >= M.DISEMBARK_HOLD_FRAMES then
                M.disembark(state, player, { mode = "normal", commit = commit })
                return true
            end
        else
            u.holdDisembark = 0
        end
    else
        u.holdDisembark = 0
    end

    -- 2. Aiming Angle & Facing (origin anchored to exact shoulder pivot height)
    local footOff = M.chassisFootOffset(u.chassis)
    if DEBUG_GetMouseWorld and not blocked then
        local mouseX, mouseY = DEBUG_GetMouseWorld()
        if type(mouseX) == "number" and type(mouseY) == "number" then
            local g0 = rigMod.computeGeometry(u.loadout, mx, my, footOff, 1.0, 0)
            local adx, ady = mouseX - mx, mouseY - g0.aimOriginY
            u.aimAngle = math.atan2(ady, adx)
            u.aimDist = math.sqrt(adx * adx + ady * ady)
            if math.abs(adx) > 3 then
                u.facing = adx >= 0 and 1 or -1
            end
        end
    end

    -- 3. Mouse Wheel / 1-2 Swap between Primary Hand & Shoulder Bay Hand Weapon
    if not blocked and u.loadout.handBay then
        local wheelSwap = false
        if InputIsMouseButtonJustDown and (InputIsMouseButtonJustDown(4) or InputIsMouseButtonJustDown(5)) then
            if frame - lastWheelFrame > 1 then
                lastWheelFrame = frame
                wheelSwap = true
            end
        end
        if slot1Edge then
            u.activeHand = "primary"
        elseif slot2Edge then
            u.activeHand = "bay"
        elseif wheelSwap then
            u.activeHand = (u.activeHand == "primary") and "bay" or "primary"
        end
    end

    -- 4. Cruise Mode Toggle (V key; combat inputs smoothly exit Cruise Mode)
    if u.cruiseTransition > 0 then u.cruiseTransition = u.cruiseTransition - 1 end
    local combatPressed = not blocked and (
        fireNow or rmbEdge or shoulderEdge or bodyEdge or coreEdge
        or (InputIsMouseButtonJustDown and (InputIsMouseButtonJustDown(1) or InputIsMouseButtonJustDown(2)))
    )
    if not blocked and cruiseEdge then
        if not u.cruise and u.en >= 8 then
            u.cruise = true
            u.cruiseTransition = M.CRUISE_TRANSITION_FRAMES
            u.dashFrames = 0
        elseif u.cruise then
            u.cruise = false
            u.cruiseTransition = M.CRUISE_TRANSITION_FRAMES
        end
    elseif u.cruise and combatPressed then
        u.cruise = false
        u.cruiseTransition = M.CRUISE_TRANSITION_FRAMES
    end

    -- 5. Read Mech Chassis Physics & WASD Inputs
    local cd = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(u.chassis, "CharacterDataComponent")
    local mCtrl = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(u.chassis, "ControlsComponent")
    local grounded = cd and ComponentGetValue2(cd, "is_on_ground") == true or false
    local collidedH = cd and ComponentGetValue2(cd, "mCollidedHorizontally") == true or false
    local vx, vy = 0, 0
    if cd then vx, vy = ComponentGetValue2(cd, "mVelocity") end
    local inX = (keyDown(7) and 1 or 0) - (keyDown(4) and 1 or 0) -- D - A
    local inY = (keyDown(22) and 1 or 0) - ((keyDown(26) or keyDown(44)) and 1 or 0) -- S - (W/Space)
    if blocked then inX, inY = 0, 0 end

    -- 6. Boost Charge Dash (Shift) - High-Momentum Terrain Breach & Enemy Ram
    if u.dashCharges < u.dashMax then
        u.dashRegenTimer = u.dashRegenTimer + 1
        local cdFrames = math.max(30, math.floor((eval.dashCooldownEff or 3.2) * 60))
        if u.dashRegenTimer >= cdFrames then
            u.dashRegenTimer = 0
            u.dashCharges = u.dashCharges + 1
        end
    end
    if not blocked and not u.cruise and shiftEdge and u.dashCharges >= 1 and u.dashFrames <= 0 then
        u.dashCharges = u.dashCharges - 1
        u.dashFrames = M.DASH_FRAMES
        u.dashDirX = (inX ~= 0) and inX or u.facing
        u.dashDirY = (inY ~= 0) and (inY * 0.35) or 0
        u.facing = u.dashDirX >= 0 and 1 or -1
        if GamePlaySound then
            GamePlaySound("data/audio/Desktop/animals.bank", "animals/robot/attack_dash", mx, my)
            GamePlaySound("data/audio/Desktop/player.bank", "player/air_whoosh", mx, my)
        end
    end

    local jetLoopIntensity = 0
    local treadLoopIntensity = 0
    if u.dashFrames > 0 then
        clearChassisControls(u.chassis)
        setChassisPlatforming(u.chassis, false, 0)
        jetLoopIntensity = 1.0
        local spd = M.DASH_BASE_SPEED * (eval.dashSpeed or 1.0)
        if cd then ComponentSetValue2(cd, "mVelocity", u.dashDirX * spd, u.dashDirY * spd - 12) end
        if u.dashFrames % 3 == 0 then
            triggerDashBreachAndRam(u, mx, my, u.dashDirX, u.dashDirY)
        end
        u.dashFrames = u.dashFrames - 1
    elseif u.cruise then
        -- 7. Cruise Flight Mode: Weightless 8-Dir High-Speed Low-Drain Flight
        -- Disable CharacterPlatformingComponent during Cruise so horizontal braking/clamping never kills vx!
        clearChassisControls(u.chassis)
        setChassisPlatforming(u.chassis, false, 0)
        local drain = (eval.cruiseEnPerSec or 8) / 60
        u.en = math.max(0, u.en - drain)
        if u.en <= 0.01 then
            u.cruise = false
            u.cruiseTransition = M.CRUISE_TRANSITION_FRAMES
            setChassisPlatforming(u.chassis, true, 600)
        else
            jetLoopIntensity = 1.0
            local mag = math.sqrt(inX * inX + inY * inY)
            local cSpd = M.CRUISE_BASE_SPEED * (eval.cruiseSpeed or 1.8)
            local tvx = mag > 0 and (inX / mag) * cSpd or vx * 0.88
            local tvy = mag > 0 and (inY / mag) * cSpd or vy * 0.85
            if cd then
                ComponentSetValue2(cd, "mVelocity", vx + (tvx - vx) * 0.25, vy + (tvy - vy) * 0.25)
                ComponentSetValue2(cd, "mFlyingTimeLeft", 1.0)
            end
            if GameCreateCosmeticParticle and frame % 2 == 0 then
                local bx = (u.lastGeo and u.lastGeo.boosterX) or (mx - u.facing * 8)
                local by = (u.lastGeo and u.lastGeo.boosterY) or (my - 22)
                GameCreateCosmeticParticle("spark_blue", bx, by + 2, 3, -u.facing * 45, 25, 0, 0.10, 0.22, true, true, false, false, 0, 20)
            end
            if inX ~= 0 then u.facing = inX > 0 and 1 or -1 end
        end
    else
        -- 8. Native Ground Walk + Direct Mech Jump / Thruster Hover Flight + Biped Wall-Kick + EN Pool
        setChassisPlatforming(u.chassis, true, 600)
        if u.wallKickCd > 0 then u.wallKickCd = u.wallKickCd - 1 end
        local kicked = false
        if not grounded and eval.wallKick and jumpEdge and u.wallKickCd <= 0 and RaytraceSurfaces and cd then
            local hitL = RaytraceSurfaces(mx, my - 10, mx - 13, my - 10)
            local hitR = RaytraceSurfaces(mx, my - 10, mx + 13, my - 10)
            if hitL or hitR then
                local kickDir = hitL and 1 or -1
                ComponentSetValue2(cd, "mVelocity", kickDir * 190, -245)
                u.facing = kickDir
                u.wallKickCd = M.WALL_KICK_COOLDOWN
                kicked = true
                if GamePlaySound then
                    GamePlaySound("data/audio/Desktop/player.bank", "player/jump_metal", mx, my)
                    GamePlaySound("data/audio/Desktop/animals.bank", "animals/robot/jump", mx, my)
                end
            end
        end

        local jumped = false
        if grounded and jumpEdge and not kicked and cd then
            local jumpVy = -210 * clamp(eval.jumpPower or 1.0, 0.5, 2.0)
            ComponentSetValue2(cd, "mVelocity", vx, jumpVy)
            vy = jumpVy
            jumped = true
            if GamePlaySound then
                GamePlaySound("data/audio/Desktop/animals.bank", "animals/robot/jump", mx, my)
                GamePlaySound("data/audio/Desktop/player.bank", "player/jump_metal", mx, my)
            end
        end

        local hovering = not kicked and not jumped and (inY < 0) and (not grounded or not jumpEdge)
        if hovering and u.en > 0 and cd then
            jetLoopIntensity = 0.85
            if not u.wasHovering and GamePlaySound then
                GamePlaySound("data/audio/Desktop/player.bank", "player/air_whoosh", mx, my)
            end
            u.en = math.max(0, u.en - (eval.hoverEnPerSec or 24) / 60)
            local flyMult = clamp(eval.hoverThrust or 1.0, 0.6, 2.2)
            local maxUp = -145 * flyMult
            local thrustAccel = 26 * flyMult -- overcomes +10 px/frame gravity cleanly
            local nextVy = math.max(maxUp, vy - thrustAccel)
            local nextVx = vx
            if inX ~= 0 then
                local maxAirX = 165 * clamp(eval.moveSpeed or 1.0, 0.5, 2.0)
                nextVx = clamp(vx + inX * 14, -maxAirX, maxAirX)
            end
            ComponentSetValue2(cd, "mVelocity", nextVx, nextVy)
            ComponentSetValue2(cd, "mFlyingTimeLeft", math.max(0.15, u.en / math.max(1, u.enMax)))
            vy = nextVy
            if GameCreateCosmeticParticle and frame % 2 == 0 then
                local bx = (u.lastGeo and u.lastGeo.boosterX) or (mx - u.facing * 8)
                local by = (u.lastGeo and u.lastGeo.boosterY) or (my - 22)
                GameCreateCosmeticParticle("spark_blue", bx, by + 4, 2, -u.facing * 20, 75, 0, 0.08, 0.18, true, true, false, false, 0, 20)
            end
        else
            if cd and u.en <= 0.5 then ComponentSetValue2(cd, "mFlyingTimeLeft", 0) end
            if grounded or not hovering then
                u.en = math.min(u.enMax, u.en + (eval.enRegen or 24) / 60)
                if cd and u.en > 1 then ComponentSetValue2(cd, "mFlyingTimeLeft", math.max(0.15, u.en / math.max(1, u.enMax))) end
            end
        end
        u.wasHovering = (hovering and u.en > 0)

        -- Drive Mech Chassis horizontal ground movement via ControlsComponent
        -- (vertical jump & thruster hover are driven directly on mVelocity above so C++ fly limits never block lift!)
        if mCtrl then
            ComponentSetValue2(mCtrl, "mButtonDownLeft", inX < 0)
            ComponentSetValue2(mCtrl, "mButtonDownRight", inX > 0)
            ComponentSetValue2(mCtrl, "mButtonDownUp", false)
            ComponentSetValue2(mCtrl, "mButtonDownDown", inY > 0)
            ComponentSetValue2(mCtrl, "mButtonDownJump", false)
            ComponentSetValue2(mCtrl, "mButtonDownFly", false)
        end

        -- Procedural 20-28px automatic obstacle climbing (scaled to mech stride height)
        if (u.stepClimbTimer or 0) > 0 then u.stepClimbTimer = u.stepClimbTimer - 1 end
        if inX ~= 0 and inY >= 0 and not jumped and not kicked and (grounded or (u.stepClimbTimer or 0) > 0) then
            if tryMechStepUp(u, mx, my, inX > 0 and 1 or -1, eval, cd, footOff) then
                mx, my = u.x, u.y
                if cd then vx, vy = ComponentGetValue2(cd, "mVelocity") end
            end
        end

        -- Walk light terrain crush (clears 1px snags/snow/dirt; max_durability=6 never touches rock/temple)
        local isTank = eval.parts and eval.parts.legs and eval.parts.legs.legType == "tank"
        if grounded and (math.abs(vx) > 20 or (isTank and inX ~= 0)) then
            if isTank then treadLoopIntensity = 0.85 end
            u.stepTick = u.stepTick + 1
            if u.stepTick % 5 == 0 then
                triggerTerrainCrush(mx, my, (vx ~= 0 and (vx >= 0 and 1 or -1)) or u.facing, eval.parts and eval.parts.legs)
            end
        end
    end

    -- Drive continuous AudioLoopComponents (Jetpack Thruster + Tank Treads) via verified vanilla loops
    if GameEntityPlaySoundLoop then
        if jetLoopIntensity > 0 then GameEntityPlaySoundLoop(u.chassis, "nh_mech_jet_loop", jetLoopIntensity) end
        if treadLoopIntensity > 0 then GameEntityPlaySoundLoop(u.chassis, "nh_mech_tread_loop", treadLoopIntensity) end
    end

    -- 9. Stage 4 Combat Engine (Hand Weapons, Shoulder B, Arms RMB, Body Q, Core C, Nuclear Eject & Cooldowns)
    local combatFx = weapons.tick(u, player, {
        blocked = blocked,
        fireDown = fireNow,
        armDown = rmbNow,
        armEdge = rmbEdge,
        reloadEdge = reloadEdge,
        shoulderEdge = shoulderEdge,
        bodyEdge = bodyEdge,
        coreEdge = coreEdge,
    }, grounded, frame)
    if combatFx and combatFx.nuclearEject then
        M.disembark(state, player, { mode = "nuclear_eject", commit = commit })
        return true
    end
    syncUnitFromVitals(u)

    -- 10. Step Procedural Leg Kinematics, Sync 7-Layer Rig, and Lock Pilot Inside Armored Chest
    local pose = rigMod.stepKinematics(u.rig, eval, mx, my, vx, vy, u.facing, grounded, collidedH, {
        footOffset = footOff,
        cruise = u.cruise,
        dashing = u.dashFrames > 0,
        activeHand = u.activeHand,
    }, frame)
    if pose and combatFx then
        pose.alpha = combatFx.alpha
        pose.recoilPx = combatFx.recoilPx
    end
    local geo = rigMod.sync(u.rig, u.loadout, mx, my, u.facing, u.aimAngle, pose)
    if geo then
        u.seatX, u.seatY = geo.seatX, geo.seatY
        u.lastGeo = geo
    end
    cockpit.syncSeat(player, u.seatX, u.seatY)
    return true
end

-- Zero-frame-latency post-physics visual & seat sync called from OnWorldPostUpdate.
function M.postSync(player)
    if not unit or not alive(unit.chassis) or not EntityGetTransform then return end
    local mx, my = EntityGetTransform(unit.chassis)
    unit.x, unit.y = mx, my
    if unit.mode == "piloted" and unit.owner == player and alive(player) and not unit.pausedSuspended then
        local geo = rigMod.sync(unit.rig, unit.loadout, mx, my, unit.facing, unit.aimAngle, unit.rig.meta.lastPose)
        if geo then
            unit.seatX, unit.seatY = geo.seatX, geo.seatY
            unit.lastGeo = geo
        end
        cockpit.syncSeat(player, unit.seatX, unit.seatY)
    elseif unit.mode == "parked" then
        local footOff = M.chassisFootOffset(unit.chassis)
        local lastPose = (unit.rig and unit.rig.meta and unit.rig.meta.lastPose) or {
            footOffset = footOff, legFrame = 1, activeHand = unit.activeHand,
        }
        unit.lastGeo = rigMod.sync(unit.rig, unit.loadout, mx, my, unit.facing, unit.aimAngle or 0, lastPose)
    end
end

-- Re-enforces cockpit seat isolation after exiting Tactical Mode on the embark frame.
function M.enforceCockpitLock(player)
    if not unit or unit.mode ~= "piloted" or unit.owner ~= player or not alive(player) then return end
    cockpit.syncSeat(player, unit.seatX, unit.seatY)
end

-- Called on ESC pause so Save & Quit always serializes a clean on-foot player and latest mech vitals.
function M.suspendForPause(player, state, commit)
    if not unit then return end
    syncUnitFromVitals(unit)
    if state or commit then commitFieldSync(state, unit, "normal", commit) end
    if unit.mode ~= "piloted" then return end
    local target = player or unit.owner
    local mx, my = unit.x, unit.y
    if alive(unit.chassis) and EntityGetTransform then mx, my = EntityGetTransform(unit.chassis) end
    clearChassisControls(unit.chassis)
    setChassisPlatforming(unit.chassis, true, 600)
    unit.pausedSuspended = true
    cockpit.unseat(target, unit.chassis, mx, my - 4, { keepPosition = false })
    rigMod.setAlpha(unit.rig, 0)
end

-- === View Snapshot for Mech HUD & Field Embark Prompt ===
function M.view(state, player)
    if unit and unit.mode == "piloted" and unit.owner == player and alive(player) and alive(unit.chassis) then
        syncUnitFromVitals(unit)
        local eval = unit.eval
        local hpPart = unit.loadout.handPrimary and catalog.get(unit.loadout.handPrimary)
        local hbPart = unit.loadout.handBay and catalog.get(unit.loadout.handBay)
        local shPart = unit.loadout.shoulder and catalog.get(unit.loadout.shoulder)
        local bodyPart = unit.loadout.body and catalog.get(unit.loadout.body)
        local armsPart = unit.loadout.arms and catalog.get(unit.loadout.arms)
        local corePart = unit.loadout.core and catalog.get(unit.loadout.core)
        local _, cruiseKeyName = M.cruiseKeyCode()
        return {
            piloting = true,
            armor = math.ceil(unit.armor),
            maxArmor = unit.maxArmor,
            shield = math.ceil(unit.shield),
            maxShield = unit.maxShield,
            en = math.floor(unit.en),
            enMax = unit.enMax,
            dashCharges = unit.dashCharges,
            dashMax = unit.dashMax,
            cruise = unit.cruise,
            cruiseKey = cruiseKeyName,
            doomed = unit.doomed,
            doomedSec = unit.doomed and math.max(0, unit.doomedTimer / 60) or 0,
            holdDisembarkFrac = unit.holdDisembark / M.DISEMBARK_HOLD_FRAMES,
            activeHand = unit.activeHand,
            ammo = unit.ammo,
            mag = unit.mag,
            ammoMax = eval.ammoMax,
            ammoRegening = unit.ammoRegening,
            reloading = (unit.reloadTimer or 0) > 0,
            reloadFrac = (unit.reloadMax or 0) > 0 and clamp(1 - (unit.reloadTimer or 0) / unit.reloadMax, 0, 1) or 0,
            ciwsActive = unit.ciwsActive == true,
            coreCharge = math.floor(unit.coreCharge),
            coreActiveKind = unit.coreActiveKind,
            coreActiveSec = (unit.coreActiveTimer or 0) / 60,
            bodyActiveCd = unit.bodyActiveCd,
            bodyActiveKind = unit.bodyActiveKind,
            bodyActiveSec = (unit.bodyActiveTimer or 0) / 60,
            armsActiveCd = unit.armsActiveCd,
            armsActiveKind = unit.armsActiveKind,
            armsActiveSec = (unit.armsActiveTimer or 0) / 60,
            vortexCaught = unit.vortexCaught or 0,
            shoulderCd = unit.shoulderCd,
            spreadPreview = weapons.spreadPreview(unit, nowFrame()),
            parts = {
                handPrimary = hpPart,
                handBay = hbPart,
                shoulder = shPart,
                body = bodyPart,
                arms = armsPart,
                core = corePart,
            },
        }
    end
    if unit and unit.mode == "parked" and alive(unit.chassis) and alive(player) and EntityGetTransform then
        syncUnitFromVitals(unit)
        local px, py = EntityGetTransform(player)
        local mx, my = EntityGetTransform(unit.chassis)
        local dx, dy = mx - px, my - py
        local dist = math.sqrt(dx * dx + dy * dy)
        return {
            piloting = false,
            parked = true,
            canEmbark = dist <= M.EMBARK_RADIUS,
            distance = math.floor(dist),
            domeActive = unit.domeId ~= nil and nowFrame() < (unit.domeUntil or 0),
            armor = math.ceil(unit.armor or 0),
            maxArmor = unit.maxArmor or 1,
            shield = math.ceil(unit.shield or 0),
            maxShield = unit.maxShield or 0,
            autoStance = unit.autoStance or "follow",
            autoTarget = unit.autoTarget,
            autoMuzzleX = unit.lastGeo and unit.lastGeo.muzzleX,
            autoMuzzleY = unit.lastGeo and unit.lastGeo.muzzleY,
        }
    end
    return nil
end

function M.onReturnHome(state, player, commit)
    if unit then
        M.disembark(state, player, { mode = "normal", noPark = true, keepPosition = true, commit = commit })
    end
end

function M.reset()
    if unit then
        if unit.mode == "piloted" and alive(unit.owner) then
            local mx, my = unit.x, unit.y
            if alive(unit.chassis) and EntityGetTransform then mx, my = EntityGetTransform(unit.chassis) end
            cockpit.unseat(unit.owner, unit.chassis, mx, my - 6, { keepPosition = false })
        end
        destroyUnitEntities(unit)
        unit = nil
    end
    cockpit.resetState()
    lastWheelFrame = -100
    prevFootX, prevFootY = nil, nil
    prevKeys = {
        shift = false, cruise = false, interact = false, jump = false, slot1 = false, slot2 = false,
        rmb = false, reload = false, shoulder = false, body = false, core = false, stance = false,
    }
end

NHMechRuntime = M
return M
