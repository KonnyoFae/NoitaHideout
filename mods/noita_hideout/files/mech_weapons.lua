-- Armored Core V x Titanfall Mech Combat System (Stage 4).
-- Implements all 5 Hand Weapons (LMB + R reload + Scroll/1-2 swap),
-- all 3 Shoulder Fixed Weapons (B key concurrent fire + CIWS point defense),
-- all 3 Arms Actives (RMB: Fire-Control Lock, Vortex Shield, Piledriver Strike),
-- all 3 Body Actives (Q: Optical Camo, Electric Smoke, Reactive Overdrive),
-- all 3 Core Ultimates (C at 100%: Overdrive Core, Salvo Core 24x, Laser Core),
-- and Titanfall Doomed Nuclear Eject (C while Doomed).

local catalog = NHMechCatalog or dofile("mods/noita_hideout/files/mech_catalog.lua")
local vitals = NHMechVitals or dofile_once("mods/noita_hideout/files/mech_vitals.lua")

local W = {}
local mechRoot = "mods/noita_hideout/files/mech/"

local HAND_PROJ_XML = {
    hw_vulcan = "proj_vulcan.xml",
    hw_anvil = "proj_anvil.xml",
    hw_furnace = "proj_furnace.xml",
    hw_arclight = "proj_arclight.xml",
    hw_railgun = "proj_railgun.xml",
}

local HAND_SFX = {
    hw_vulcan = { "data/audio/Desktop/projectiles.bank", "player_projectiles/bullet_heavy_fast/create" },
    hw_anvil = { "data/audio/Desktop/projectiles.bank", "player_projectiles/bullet_veryheavy_slow/create" },
    hw_furnace = { "data/audio/Desktop/projectiles.bank", "player_projectiles/shotgun/create" },
    hw_arclight = { "data/audio/Desktop/projectiles.bank", "player_projectiles/bullet_laser/create" },
    hw_railgun = { "data/audio/Desktop/projectiles.bank", "projectiles/megalaser_blue/launch" },
}

local flashRoot = "mods/noita_hideout/files/muzzle_flashes/"
local HAND_FLASH = {
    hw_vulcan   = { xml = flashRoot .. "mg.xml",      spark = "spark_yellow", count = 2, speed = 130 },
    hw_anvil    = { xml = flashRoot .. "grenade.xml", spark = "spark_yellow", count = 4, speed = 155 },
    hw_furnace  = { xml = flashRoot .. "missile.xml", spark = "spark",        count = 7, speed = 175 },
    hw_arclight = { xml = flashRoot .. "plasma.xml",  spark = "spark_blue",   count = 4, speed = 165 },
    hw_railgun  = { xml = flashRoot .. "rail.xml",    spark = "spark_blue",   count = 8, speed = 220 },
}

local function spawnMuzzleFlash(xmlPath, x, y, angle, sparkMat, sparkCount, sparkSpd)
    if EntityLoad and xmlPath then
        local fid = EntityLoad(xmlPath, x, y)
        if fid and fid ~= 0 and (not EntityGetIsAlive or EntityGetIsAlive(fid)) then
            if EntitySetTransform then EntitySetTransform(fid, x, y, angle or 0, 1, 1) end
            if EntityApplyTransform then EntityApplyTransform(fid, x, y, angle or 0, 1, 1) end
        end
    end
    if GameCreateCosmeticParticle and sparkMat and (sparkCount or 0) > 0 then
        local ca, sa = math.cos(angle or 0), math.sin(angle or 0)
        local sp = sparkSpd or 140
        GameCreateCosmeticParticle(sparkMat, x + ca * 2, y + sa * 2, sparkCount,
            ca * sp, sa * sp, 0, 0.06, 0.16, true, true, false, false, 0, 45)
    end
end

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

local function playerHerdId()
    if GenomeStringToHerdID then return GenomeStringToHerdID("player") end
    return 0
end

local function isHostileProjectile(projId, player, chassis)
    if not alive(projId) then return false end
    if EntityHasTag and (EntityHasTag(projId, "nh_mech_proj") or EntityHasTag(projId, "projectile_player")) then
        return false
    end
    local pc = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(projId, "ProjectileComponent")
    if not pc then return false end
    local who = ComponentGetValue2(pc, "mWhoShot")
    if who == player or who == chassis then return false end
    if who and who ~= 0 and EntityHasTag then
        if EntityHasTag(who, "player_unit") or EntityHasTag(who, "nh_mech_chassis")
            or EntityHasTag(who, "nh_ally") or EntityHasTag(who, "nh_turret") or EntityHasTag(who, "nh_companion") then
            return false
        end
    end
    return true
end

local function fireProj(xmlName, x, y, angle, shooter, opts)
    opts = opts or {}
    if not EntityLoad then return nil end
    local id = EntityLoad(mechRoot .. xmlName, x, y)
    if not alive(id) then return nil end
    local pc = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(id, "ProjectileComponent")
    local speed = opts.speed
    if not speed and pc then
        local sMin = tonumber(ComponentGetValue2(pc, "speed_min")) or 900
        local sMax = tonumber(ComponentGetValue2(pc, "speed_max")) or sMin
        speed = (sMin + sMax) * 0.5
    end
    speed = speed or 900
    local vx, vy = math.cos(angle) * speed, math.sin(angle) * speed
    if GameShootProjectile and alive(shooter) then
        local tx = speed > 0 and (x + vx) or (x + 1)
        local ty = speed > 0 and (y + vy) or y
        GameShootProjectile(shooter, x, y, tx, ty, id, false)
    end
    if pc then
        if shooter and shooter ~= 0 then ComponentSetValue2(pc, "mWhoShot", shooter) end
        ComponentSetValue2(pc, "mShooterHerdId", playerHerdId())
        ComponentSetValue2(pc, "friendly_fire", false)
        ComponentSetValue2(pc, "never_hit_player", true)
        ComponentSetValue2(pc, "explosion_dont_damage_shooter", true)
        ComponentSetValue2(pc, "on_death_gfx_leave_sprite", false)
        ComponentSetValue2(pc, "on_collision_remove_projectile", false)
        if opts.damage ~= nil then ComponentSetValue2(pc, "damage", opts.damage) end
        if opts.pierce ~= nil then
            ComponentSetValue2(pc, "penetrate_entities", opts.pierce == true or (type(opts.pierce) == "number" and opts.pierce > 0))
        end
    end
    local vc = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(id, "VelocityComponent")
    if vc then ComponentSetValue2(vc, "mVelocity", vx, vy) end
    if EntitySetTransform then EntitySetTransform(id, x, y, angle, 1, 1) end
    if EntityApplyTransform then EntityApplyTransform(id, x, y, angle, 1, 1) end
    return id
end

-- Initializes per-unit Stage 4 magazine & ability timers cleanly from active ammo pool.
function W.initCombatState(u)
    if not u then return end
    u.mag = { primary = 0, bay = 0 }
    for _, pair in ipairs({ { "primary", u.loadout.handPrimary }, { "bay", u.loadout.handBay } }) do
        local slot, partId = pair[1], pair[2]
        local hw = partId and catalog.get(partId)
        if hw and hw.ammoType == "ballistic" and (hw.magSize or 0) > 0 then
            local pool = math.max(0, math.floor(u.ammo[slot] or 0))
            local load = math.min(hw.magSize, pool)
            u.mag[slot] = load
            u.ammo[slot] = pool - load
        end
    end
    u.fireCd = 0
    u.lastShotFrame = -999
    u.lastGrounded = true
    u.lastSlotFire = { primary = -999, bay = -999, shoulder = -999 }
    u.ammoRegenAcc = { primary = 0, bay = 0, shoulder = 0 }
    u.ammoRegening = { primary = false, bay = false, shoulder = false }
    u.reloadTimer = 0
    u.reloadMax = 0
    u.reloadSlot = nil
    u.recoilPx = 0
    u.ciwsActive = false
    u.ciwsTick = 0
    u.swarmQueue = 0
    u.swarmTick = 0
    u.armsActiveTimer = 0
    u.armsActiveKind = nil
    u.vortexHeld = false
    u.vortexCaught = 0
    u.vortexDmgPool = 0
    u.bodyActiveTimer = 0
    u.bodyActiveKind = nil
    u.smokeX = 0
    u.smokeY = 0
    u.smokeTimer = 0
    u.coreActiveTimer = 0
    u.coreActiveKind = nil
    u.salvoLeft = 0
    u.salvoTick = 0
    u.laserTick = 0
end

-- Combines magazine + reserve back into total remaining counts for state.mech.active persistence.
function W.totalAmmoSnapshot(u)
    local magP = (u.mag and u.mag.primary) or 0
    local magB = (u.mag and u.mag.bay) or 0
    return {
        primary = math.max(0, math.floor((u.ammo and u.ammo.primary or 0) + magP)),
        bay = math.max(0, math.floor((u.ammo and u.ammo.bay or 0) + magB)),
        shoulder = math.max(0, math.floor(u.ammo and u.ammo.shoulder or 0)),
    }
end

local function startReload(u, slot, hw)
    if not hw or hw.ammoType ~= "ballistic" or (hw.magSize or 0) <= 0 then return false end
    local curMag = u.mag[slot] or 0
    local reserve = u.ammo[slot] or 0
    if curMag >= hw.magSize or reserve <= 0 then return false end
    local mult = (u.eval and u.eval.reloadMult) or 1.0
    local dur = math.max(15, math.floor((hw.reloadFrames or 75) * mult))
    u.reloadSlot = slot
    u.reloadTimer = dur
    u.reloadMax = dur
    if GamePlaySound then GamePlaySound("data/audio/Desktop/animals.bank", "animals/shotgun_cock", u.x or 0, u.y or 0) end
    return true
end

local function finishReload(u)
    local slot = u.reloadSlot
    if not slot then return end
    local partId = (slot == "bay") and u.loadout.handBay or u.loadout.handPrimary
    local hw = partId and catalog.get(partId)
    if hw and hw.ammoType == "ballistic" and (hw.magSize or 0) > 0 then
        local curMag = u.mag[slot] or 0
        local reserve = u.ammo[slot] or 0
        local need = math.max(0, hw.magSize - curMag)
        local take = math.min(need, reserve)
        u.mag[slot] = curMag + take
        u.ammo[slot] = reserve - take
        if take > 0 and GamePlaySound then
            GamePlaySound("mods/noita_hideout/files/reload_audio/nh_reload.bank", "nh_reload/complete", u.x or 0, u.y or 0)
        end
    end
    u.reloadSlot = nil
    u.reloadTimer = 0
    u.reloadMax = 0
end

local function breakOpticalCamo(u)
    if u.bodyActiveKind == "optical_camo" and (u.bodyActiveTimer or 0) > 0 then
        u.bodyActiveTimer = 0
        u.bodyActiveKind = nil
    end
end

local function triggerReactiveBlast(u, mx, my, shooter)
    local stored = vitals.popReactiveStored(u.chassis)
    vitals.setMitigation(u.chassis, 1.0, true)
    local blastDmg = (160 + stored * 0.65) / 25
    if EntityGetInRadiusWithTag and EntityInflictDamage then
        for _, enemy in ipairs(EntityGetInRadiusWithTag(mx, my - 12, 78, "enemy") or {}) do
            if alive(enemy) and enemy ~= u.owner and enemy ~= u.chassis then
                local ex, ey = EntityGetTransform(enemy)
                local ang = math.atan2((ey or my) - (my - 12), (ex or mx) - mx)
                EntityInflictDamage(enemy, blastDmg, "DAMAGE_EXPLOSION", "mech_reactive_blast", "NORMAL",
                    math.cos(ang) * 240, math.sin(ang) * 180 - 90, shooter)
            end
        end
    end
    if GameScreenshake then GameScreenshake(18, mx, my) end
    if GamePlaySound then GamePlaySound("data/audio/Desktop/explosion.bank", "explosions/electric", mx, my) end
    if GameCreateCosmeticParticle then
        for i = 1, 16 do
            local a = (i / 16) * math.pi * 2
            GameCreateCosmeticParticle("spark_yellow", mx, my - 12, 2, math.cos(a) * 180, math.sin(a) * 180, 0, 0.15, 0.35, true, true, false, false, 0, 10)
        end
    end
end

local function releaseVortexBarrage(u, shooter, muzzleX, muzzleY)
    local caught = u.vortexCaught or 0
    local pool = u.vortexDmgPool or 0
    u.vortexHeld = false
    u.vortexCaught = 0
    u.vortexDmgPool = 0
    u.armsActiveTimer = 0
    u.armsActiveKind = nil
    local armsDef = u.eval.parts and u.eval.parts.arms
    u.armsActiveCd = (armsDef and armsDef.active and armsDef.active.cooldown) or 12.0

    if caught > 0 then
        local bolts = clamp(caught, 1, 12)
        local perBoltDmg = math.max(2.6, (pool * 1.35) / bolts)
        for i = 1, bolts do
            local fan = (bolts == 1) and 0 or (((i - 1) / (bolts - 1)) - 0.5) * 0.22
            fireProj("proj_vortex_return.xml", muzzleX, muzzleY, u.aimAngle + fan, shooter, { damage = perBoltDmg })
        end
        spawnMuzzleFlash(flashRoot .. "plasma.xml", muzzleX, muzzleY, u.aimAngle, "spark_blue", 6, 190)
        vitals.addCoreCharge(u.chassis, math.min(12, caught * 1.2))
        if GameScreenshake then GameScreenshake(math.min(12, 4 + caught * 0.6), muzzleX, muzzleY) end
        if GamePlaySound then GamePlaySound("data/audio/Desktop/projectiles.bank", "player_projectiles/bullet_laser/create", muzzleX, muzzleY) end
    end
end

function W.computeSpreadDeg(u, hw, grounded)
    if not u or not hw then return 0 end
    local fireControl = (u.armsActiveKind == "fire_control_lock" and (u.armsActiveTimer or 0) > 0)
    return (hw.spread or 1.5)
        * ((u.eval and u.eval.spreadMult) or 1.0)
        * (grounded and 1.0 or ((u.eval and u.eval.airSpreadMult) or 1.0))
        * (fireControl and 0.35 or 1.0)
end

-- Returns dynamic fading spread preview telemetry for mech_hud (matches handheld primary spread lines).
function W.spreadPreview(u, frame)
    if not u or u.cruise or (u.cruiseTransition or 0) > 0 or u.vortexHeld or (u.reloadTimer or 0) > 0 then
        return nil
    end
    local curHandId = (u.activeHand == "bay" and u.loadout.handBay) or u.loadout.handPrimary
    local hw = curHandId and catalog.get(curHandId)
    if not hw then return nil end
    local geo = u.lastGeo
    if not geo or type(geo.muzzleX) ~= "number" or type(geo.muzzleY) ~= "number" then return nil end

    local fireControl = (u.armsActiveKind == "fire_control_lock" and (u.armsActiveTimer or 0) > 0)
    local overdrive = (u.coreActiveKind == "overdrive_core" and (u.coreActiveTimer or 0) > 0)
    local sinceShot = (frame or 0) - (u.lastShotFrame or -999)
    local fireAlpha = 0
    if sinceShot >= 0 and sinceShot <= 42 then
        if sinceShot <= 16 then
            fireAlpha = 1.0
        else
            local t = (sinceShot - 16) / 26
            fireAlpha = (1 - t) * (1 - t)
        end
    end
    local alpha = clamp(math.max(fireAlpha, fireControl and 0.85 or 0), 0, 1)
    if alpha <= 0.015 then return nil end
    local maxRange = hw.id == "hw_railgun" and 280 or (hw.id == "hw_furnace" and 145 or 230)
    return {
        alpha = alpha,
        spreadDeg = W.computeSpreadDeg(u, hw, u.lastGrounded ~= false),
        muzzleX = geo.muzzleX,
        muzzleY = geo.muzzleY,
        aimAngle = u.aimAngle or 0,
        aimDist = u.aimDist or 140,
        maxRange = maxRange,
        fireControl = fireControl,
        overdrive = overdrive,
        energy = hw.ammoType == "energy",
    }
end

-- Battlefield-style onboard reserve ammo auto-replenishment (ticks in both Piloted & Auto-Titan states).
function W.tickAmmoRegen(u, frame)
    if not u or not u.loadout then return end
    if not u.ammoRegenAcc then u.ammoRegenAcc = { primary = 0, bay = 0, shoulder = 0 } end
    if not u.lastSlotFire then u.lastSlotFire = { primary = -999, bay = -999, shoulder = -999 } end
    if not u.ammoRegening then u.ammoRegening = { primary = false, bay = false, shoulder = false } end
    local rateMult = 1.0 + math.max(0, ((u.eval and u.eval.cooldownSpeedMult) or 1.0) - 1.0) * 0.5
    local now = frame or 0

    for _, pair in ipairs({ { "primary", u.loadout.handPrimary }, { "bay", u.loadout.handBay } }) do
        local slot, partId = pair[1], pair[2]
        local hw = partId and catalog.get(partId)
        if hw and hw.ammoType == "ballistic" and (hw.ammoRegenPerSec or 0) > 0 then
            local maxTotal = hw.reserveMax or 0
            local curMag = (u.mag and u.mag[slot]) or 0
            local curRes = (u.ammo and u.ammo[slot]) or 0
            local curTotal = curMag + curRes
            if curTotal < maxTotal and (now - (u.lastSlotFire[slot] or -999)) >= 180 then
                u.ammoRegening[slot] = true
                local acc = (u.ammoRegenAcc[slot] or 0) + (hw.ammoRegenPerSec * rateMult) / 60
                if acc >= 1.0 then
                    local add = math.min(math.floor(acc), maxTotal - curTotal)
                    u.ammo[slot] = curRes + add
                    curTotal = curTotal + add
                    acc = (curTotal >= maxTotal) and 0 or (acc - add)
                end
                u.ammoRegenAcc[slot] = acc
            else
                u.ammoRegening[slot] = false
                if curTotal >= maxTotal then u.ammoRegenAcc[slot] = 0 end
            end
        else
            u.ammoRegening[slot] = false
        end
    end

    local sh = u.loadout.shoulder and catalog.get(u.loadout.shoulder)
    if sh and (sh.ammoRegenPerSec or 0) > 0 and (sh.ammoMax or 0) > 0 then
        local curSh = (u.ammo and u.ammo.shoulder) or 0
        local delay = (sh.id == "sw_ciws") and 150 or 240
        if curSh < sh.ammoMax and (now - (u.lastSlotFire.shoulder or -999)) >= delay then
            u.ammoRegening.shoulder = true
            local acc = (u.ammoRegenAcc.shoulder or 0) + (sh.ammoRegenPerSec * rateMult) / 60
            if acc >= 1.0 then
                local add = math.min(math.floor(acc), sh.ammoMax - curSh)
                u.ammo.shoulder = curSh + add
                curSh = curSh + add
                acc = (curSh >= sh.ammoMax) and 0 or (acc - add)
            end
            u.ammoRegenAcc.shoulder = acc
        else
            u.ammoRegening.shoulder = false
            if curSh >= sh.ammoMax then u.ammoRegenAcc.shoulder = 0 end
        end
    else
        u.ammoRegening.shoulder = false
    end
end

local function fireSingleHandShot(u, slot, hw, shooter, muzzleX, muzzleY, grounded, frame, autoScale)
    local fireControl = (not autoScale) and (u.armsActiveKind == "fire_control_lock" and (u.armsActiveTimer or 0) > 0)
    local overdrive = (not autoScale) and (u.coreActiveKind == "overdrive_core" and (u.coreActiveTimer or 0) > 0)

    if hw.ammoType == "energy" then
        local cost = hw.enPerShot or 7
        if not overdrive then
            if (u.en or 0) < cost then return false end
            u.en = math.max(0, u.en - cost)
        end
    else
        local curMag = u.mag[slot] or 0
        if curMag <= 0 then
            startReload(u, slot, hw)
            return false
        end
        u.mag[slot] = curMag - 1
    end

    breakOpticalCamo(u)
    u.lastShotFrame = frame
    if u.lastSlotFire then u.lastSlotFire[slot] = frame end

    local spreadDeg = W.computeSpreadDeg(u, hw, grounded) * (autoScale and 1.20 or 1.0)
    local spreadRad = spreadDeg * (math.pi / 180)
    local pellets = hw.pellets or 1
    local pierce = (hw.pierce or 0) + (fireControl and 1 or 0)
    local xml = HAND_PROJ_XML[hw.id] or "proj_anvil.xml"
    local engDmg = (hw.damage or 50) / 25

    for i = 1, pellets do
        local jitter = 0
        if spreadRad > 0.0001 then
            local seed = ((frame * 37 + i * 131 + (u.mag[slot] or 0) * 17) % 1000) / 500 - 1.0
            jitter = seed * spreadRad
        end
        fireProj(xml, muzzleX, muzzleY, u.aimAngle + jitter, shooter, {
            damage = engDmg,
            pierce = pierce,
        })
    end

    local fl = HAND_FLASH[hw.id]
    if fl then
        spawnMuzzleFlash(fl.xml, muzzleX, muzzleY, u.aimAngle, fl.spark, fl.count, fl.speed)
    end

    local baseInterval = 3600 / math.max(15, hw.rpm or 180)
    local cdMult = autoScale and 1.54 or (overdrive and 0.74 or 1.0)
    u.fireCd = math.max(2, math.floor(baseInterval * cdMult + 0.5))
    u.recoilPx = fireControl and 0 or clamp((hw.damage or 40) * 0.025, 1.5, 4.5)

    -- Charge Core steadily through active weapon fire (Auto-Titan builds modest 0.45x charge)
    local coreGain = clamp(32 / math.max(20, hw.rpm or 180) * 2.5, 0.35, 3.0) * (autoScale and 0.45 or 1.0)
    vitals.addCoreCharge(u.chassis, coreGain)

    local sfx = HAND_SFX[hw.id]
    if sfx and GamePlaySound then GamePlaySound(sfx[1], sfx[2], muzzleX, muzzleY) end
    if not autoScale then
        if hw.id == "hw_railgun" and GameScreenshake then GameScreenshake(7, muzzleX, muzzleY)
        elseif hw.id == "hw_furnace" and GameScreenshake then GameScreenshake(4, muzzleX, muzzleY) end
    end

    if hw.ammoType == "ballistic" and (u.mag[slot] or 0) <= 0 and (u.ammo[slot] or 0) > 0 then
        startReload(u, slot, hw)
    end
    return true
end

-- Auto-Titan helper: ticks reload/cooldowns, fires hand weapon at ~65% manual ROF, handles CIWS/shoulder support fire.
function W.tickAutoCombat(u, player, grounded, targetId, targetDist, frame)
    if not u or not alive(u.chassis) then return end
    if not u.mag then W.initCombatState(u) end
    u.lastGrounded = grounded == true
    W.tickAmmoRegen(u, frame)

    if (u.recoilPx or 0) > 0.05 then u.recoilPx = u.recoilPx * 0.72 else u.recoilPx = 0 end
    if (u.fireCd or 0) > 0 then u.fireCd = u.fireCd - 1 end
    local cdStep = ((u.eval and u.eval.cooldownSpeedMult) or 1.0) / 60
    if (u.shoulderCd or 0) > 0 then u.shoulderCd = math.max(0, u.shoulderCd - cdStep) end
    if (u.reloadTimer or 0) > 0 then
        u.reloadTimer = u.reloadTimer - 1
        if u.reloadTimer <= 0 then finishReload(u) end
    end

    local mx, my = u.x or 0, u.y or 0
    local geo = u.lastGeo or {}
    local muzzleX = geo.muzzleX or (mx + math.cos(u.aimAngle or 0) * 14)
    local muzzleY = geo.muzzleY or (my - 28 + math.sin(u.aimAngle or 0) * 14)
    local shX = geo.shoulderMuzzleX or (mx + (u.facing or 1) * 4)
    local shY = geo.shoulderMuzzleY or (my - 38)
    local shooter = alive(player) and player or u.chassis
    local shDef = u.eval and u.eval.parts and u.eval.parts.shoulder

    -- Staggered swarm missiles already in flight queue
    if (u.swarmQueue or 0) > 0 then
        u.swarmTick = (u.swarmTick or 0) + 1
        if u.swarmTick % 3 == 1 then
            u.swarmQueue = u.swarmQueue - 1
            local fan = ((u.swarmQueue - 2.5) * 0.16) - 0.35 * (u.facing or 1)
            fireProj("proj_swarm_missile.xml", shX, shY, u.aimAngle + fan, shooter)
            spawnMuzzleFlash(flashRoot .. "mg.xml", shX, shY, u.aimAngle + fan, "smoke", 2, 40)
            if GamePlaySound then GamePlaySound("data/audio/Desktop/projectiles.bank", "player_projectiles/rocket/create", shX, shY) end
        end
    end

    -- Auto-Titan CIWS protects both mech and nearby player automatically
    if shDef and shDef.id == "sw_ciws" and (u.ammo.shoulder or 0) > 0 then
        u.ciwsTick = (u.ciwsTick or 0) + 1
        if u.ciwsTick % 5 == 0 and EntityGetInRadiusWithTag and EntityKill then
            for _, pid in ipairs(EntityGetInRadiusWithTag(mx, my - 22, 92, "projectile") or {}) do
                if isHostileProjectile(pid, player, u.chassis) then
                    local px, py = EntityGetTransform(pid)
                    EntityKill(pid)
                    u.ammo.shoulder = math.max(0, u.ammo.shoulder - 1)
                    if u.lastSlotFire then u.lastSlotFire.shoulder = frame end
                    if GameCreateCosmeticParticle then
                        GameCreateCosmeticParticle("spark_blue", px, py, 4, 0, 0, 0, 0.08, 0.16, true, true, false, false, 6, 6)
                    end
                    if GamePlaySound then GamePlaySound("data/audio/Desktop/materials.bank", "materials/electric_spark", px, py) end
                    break
                end
            end
        end
    end

    if not alive(targetId) then return end

    -- Hand weapon fire (switches to bay if primary empty & bay ready!)
    local curHandId = (u.activeHand == "bay" and u.loadout.handBay) or u.loadout.handPrimary
    local hw = curHandId and catalog.get(curHandId)
    if hw and (u.fireCd or 0) <= 0 and (u.reloadTimer or 0) <= 0 then
        local fired = fireSingleHandShot(u, u.activeHand, hw, shooter, muzzleX, muzzleY, grounded, frame, true)
        if not fired and u.loadout.handBay then
            local altSlot = (u.activeHand == "primary") and "bay" or "primary"
            local altId = (altSlot == "bay") and u.loadout.handBay or u.loadout.handPrimary
            local altHw = altId and catalog.get(altId)
            if altHw and (altHw.ammoType == "energy" or ((u.mag[altSlot] or 0) + (u.ammo[altSlot] or 0) > 0)) then
                u.activeHand = altSlot
            end
        end
    end

    -- Shoulder fire at safe range (never fires explosive hammer right on top of pilot)
    if shDef and (u.shoulderCd or 0) <= 0 and (u.ammo.shoulder or 0) > 0 then
        if shDef.id == "sw_swarm" and (u.swarmQueue or 0) <= 0 and (targetDist or 0) >= 85 then
            u.ammo.shoulder = u.ammo.shoulder - 1
            if u.lastSlotFire then u.lastSlotFire.shoulder = frame end
            u.swarmQueue = shDef.burstCount or 6
            u.swarmTick = 0
            u.shoulderCd = (shDef.cooldown or 10.0) * 1.35
        elseif shDef.id == "sw_hammer" and (targetDist or 0) >= 115 then
            u.ammo.shoulder = u.ammo.shoulder - 1
            if u.lastSlotFire then u.lastSlotFire.shoulder = frame end
            u.shoulderCd = (shDef.cooldown or 14.0) * 1.35
            fireProj("proj_hammer_shell.xml", shX, shY, u.aimAngle, shooter)
            spawnMuzzleFlash(flashRoot .. "missile.xml", shX, shY, u.aimAngle, "spark_yellow", 8, 175)
            if GamePlaySound then GamePlaySound("data/audio/Desktop/explosion.bank", "explosions/machine_small", shX, shY) end
        end
    end
end

-- Main per-frame Stage 4 Combat Tick (called from mech_runtime.preUpdate while piloted).
-- Returns: { alpha = rigAlpha, recoilPx = recoilKick, nuclearEject = bool }
function W.tick(u, player, inputs, grounded, frame)
    if not u or not alive(u.chassis) then return { alpha = 1.0, recoilPx = 0 } end
    if not u.mag then W.initCombatState(u) end
    u.lastGrounded = grounded == true
    W.tickAmmoRegen(u, frame)

    local eval = u.eval
    local mx, my = u.x or 0, u.y or 0
    local geo = u.lastGeo or {}
    local muzzleX = geo.muzzleX or (mx + math.cos(u.aimAngle or 0) * 14)
    local muzzleY = geo.muzzleY or (my - 28 + math.sin(u.aimAngle or 0) * 14)
    local shX = geo.shoulderMuzzleX or (mx + (u.facing or 1) * 4)
    local shY = geo.shoulderMuzzleY or (my - 38)
    local shooter = alive(player) and player or u.chassis
    local v = vitals.read(u.chassis)

    -- Decay recoil & fire cooldown
    if (u.recoilPx or 0) > 0.05 then u.recoilPx = u.recoilPx * 0.72 else u.recoilPx = 0 end
    if (u.fireCd or 0) > 0 then u.fireCd = u.fireCd - 1 end

    -- Cancel reload if player swapped to another hand slot
    if u.reloadSlot and u.reloadSlot ~= u.activeHand then
        u.reloadSlot = nil
        u.reloadTimer = 0
        u.reloadMax = 0
    end
    if (u.reloadTimer or 0) > 0 then
        u.reloadTimer = u.reloadTimer - 1
        if u.reloadTimer <= 0 then finishReload(u) end
    end

    -- Cooldown acceleration: Surplus EN Output + Overdrive Core (2x speed!)
    local overdrive = (u.coreActiveKind == "overdrive_core" and (u.coreActiveTimer or 0) > 0)
    local cdMult = (eval.cooldownSpeedMult or 1.0) * (overdrive and 2.0 or 1.0)
    local cdStep = cdMult / 60
    if (u.bodyActiveCd or 0) > 0 then u.bodyActiveCd = math.max(0, u.bodyActiveCd - cdStep) end
    if (u.armsActiveCd or 0) > 0 then u.armsActiveCd = math.max(0, u.armsActiveCd - cdStep) end
    if (u.shoulderCd or 0) > 0 then u.shoulderCd = math.max(0, u.shoulderCd - cdStep) end
    if overdrive then
        u.en = u.enMax
        if u.dashCharges < u.dashMax then u.dashRegenTimer = u.dashRegenTimer + 1 end
    end

    -- === 1. Nuclear Eject (Press C while Doomed!) ===
    if not inputs.blocked and v and v.doomed and inputs.coreEdge then
        fireProj("proj_nuclear_eject.xml", mx, my - 12, 0, shooter, { speed = 0 })
        if GameScreenshake then GameScreenshake(28, mx, my) end
        if GamePlaySound then GamePlaySound("data/audio/Desktop/explosion.bank", "explosions/nuke", mx, my) end
        return { alpha = 1.0, recoilPx = 0, nuclearEject = true }
    end

    -- Cruise Mode & transition lockout: stow weapons, keep ongoing passive clouds/timers ticking safely
    local combatLocked = inputs.blocked or u.cruise or (u.cruiseTransition or 0) > 0

    -- === 2. Core Ultimates (C at 100% Core Charge) ===
    local coreDef = eval.parts and eval.parts.core
    if not combatLocked and inputs.coreEdge and coreDef and coreDef.coreAbility and v and (v.coreCharge or 0) >= 100 and (u.coreActiveTimer or 0) <= 0 then
        local cId = coreDef.coreAbility.id
        local durFrames = math.floor((coreDef.coreAbility.duration or 3.5) * 60)
        u.coreActiveKind = cId
        u.coreActiveTimer = durFrames
        v.coreCharge = 0
        vitals.write(u.chassis, v)
        if cId == "overdrive_core" then
            u.en = u.enMax
        elseif cId == "salvo_core" then
            u.salvoLeft = 24
            u.salvoTick = 0
        elseif cId == "laser_core" then
            u.laserTick = 0
        end
        if GameScreenshake then GameScreenshake(12, mx, my) end
        if GamePlaySound then GamePlaySound("data/audio/Desktop/misc.bank", "misc/beam_from_sky_kick", mx, my) end
        if GamePrintImportant then
            if isZh() then GamePrintImportant("核心过载启动!", coreDef.coreAbility.zh)
            else GamePrintImportant("CORE ONLINE!", coreDef.coreAbility.en) end
        end
    end

    if (u.coreActiveTimer or 0) > 0 then
        u.coreActiveTimer = u.coreActiveTimer - 1
        if u.coreActiveKind == "overdrive_core" then
            if GameCreateCosmeticParticle and frame % 3 == 0 then
                GameCreateCosmeticParticle("spark_blue", mx, my - 24, 3, 0, -45, 0, 0.12, 0.25, true, true, false, false, 14, 14)
            end
        elseif u.coreActiveKind == "salvo_core" and (u.salvoLeft or 0) > 0 then
            u.salvoTick = (u.salvoTick or 0) + 1
            if u.salvoTick % 8 == 1 then
                u.salvoLeft = u.salvoLeft - 1
                local side = (u.salvoLeft % 2 == 0) and 1 or -1
                local launchAng = u.aimAngle + side * (0.28 + ((u.salvoLeft % 3) * 0.12)) - 0.15
                fireProj("proj_swarm_missile.xml", shX + side * 6, shY - 2, launchAng, shooter, { damage = 3.4 })
                spawnMuzzleFlash(flashRoot .. "mg.xml", shX + side * 6, shY - 2, launchAng, "smoke", 2, 40)
                if GamePlaySound then GamePlaySound("data/audio/Desktop/projectiles.bank", "player_projectiles/rocket/create", shX, shY) end
            end
        elseif u.coreActiveKind == "laser_core" then
            u.laserTick = (u.laserTick or 0) + 1
            if u.laserTick % 2 == 1 then
                local chestX, chestY = mx + math.cos(u.aimAngle) * 10, (my - 30) + math.sin(u.aimAngle) * 10
                fireProj("proj_core_laser.xml", chestX, chestY, u.aimAngle, shooter)
                if u.laserTick % 4 == 1 then
                    spawnMuzzleFlash(flashRoot .. "plasma.xml", chestX, chestY, u.aimAngle, "spark_blue", 4, 180)
                    if GameScreenshake then GameScreenshake(3.5, chestX, chestY) end
                end
                if GameCreateCosmeticParticle then
                    GameCreateCosmeticParticle("spark_blue", chestX, chestY, 3, math.cos(u.aimAngle) * 120, math.sin(u.aimAngle) * 120, 0, 0.08, 0.16, true, true, false, false, 4, 4)
                end
            end
        end
        if u.coreActiveTimer <= 0 then
            u.coreActiveKind = nil
            u.salvoLeft = 0
        end
    end

    -- === 3. Hand Weapons (LMB Fire + R Manual Reload) ===
    local curHandId = (u.activeHand == "bay" and u.loadout.handBay) or u.loadout.handPrimary
    local hw = curHandId and catalog.get(curHandId)
    if not combatLocked and hw and not u.vortexHeld then
        if inputs.reloadEdge and (u.reloadTimer or 0) <= 0 then
            startReload(u, u.activeHand, hw)
        end
        if inputs.fireDown and (u.fireCd or 0) <= 0 and (u.reloadTimer or 0) <= 0 then
            fireSingleHandShot(u, u.activeHand, hw, shooter, muzzleX, muzzleY, grounded, frame)
        end
    end

    -- === 4. Shoulder Fixed Weapons (B Key - Concurrent with Hand Weapon!) ===
    local shDef = eval.parts and eval.parts.shoulder
    if not combatLocked and shDef and inputs.shoulderEdge then
        if shDef.id == "sw_ciws" then
            if u.ciwsActive then
                u.ciwsActive = false
            elseif (u.ammo.shoulder or 0) > 0 then
                u.ciwsActive = true
                if GamePlaySound then GamePlaySound("data/audio/Desktop/animals.bank", "animals/drone_lasership/open", shX, shY) end
            end
        elseif shDef.id == "sw_swarm" then
            if (u.shoulderCd or 0) <= 0 and (u.ammo.shoulder or 0) > 0 and (u.swarmQueue or 0) <= 0 then
                u.ammo.shoulder = u.ammo.shoulder - 1
                if u.lastSlotFire then u.lastSlotFire.shoulder = frame end
                u.swarmQueue = shDef.burstCount or 6
                u.swarmTick = 0
                u.shoulderCd = shDef.cooldown or 10.0
                breakOpticalCamo(u)
            end
        elseif shDef.id == "sw_hammer" then
            if (u.shoulderCd or 0) <= 0 and (u.ammo.shoulder or 0) > 0 then
                u.ammo.shoulder = u.ammo.shoulder - 1
                if u.lastSlotFire then u.lastSlotFire.shoulder = frame end
                u.shoulderCd = shDef.cooldown or 14.0
                breakOpticalCamo(u)
                fireProj("proj_hammer_shell.xml", shX, shY, u.aimAngle, shooter)
                spawnMuzzleFlash(flashRoot .. "missile.xml", shX, shY, u.aimAngle, "spark_yellow", 8, 175)
                vitals.addCoreCharge(u.chassis, 4.0)
                if GameScreenshake then GameScreenshake(10, shX, shY) end
                if GamePlaySound then GamePlaySound("data/audio/Desktop/explosion.bank", "explosions/machine_small", shX, shY) end
            end
        end
    end

    -- Staggered Swarm Missile Salvo launch
    if (u.swarmQueue or 0) > 0 then
        u.swarmTick = (u.swarmTick or 0) + 1
        if u.swarmTick % 3 == 1 then
            u.swarmQueue = u.swarmQueue - 1
            local fan = ((u.swarmQueue - 2.5) * 0.16) - 0.35 * (u.facing or 1)
            fireProj("proj_swarm_missile.xml", shX, shY, u.aimAngle + fan, shooter)
            spawnMuzzleFlash(flashRoot .. "mg.xml", shX, shY, u.aimAngle + fan, "smoke", 2, 40)
            if GamePlaySound then GamePlaySound("data/audio/Desktop/projectiles.bank", "player_projectiles/rocket/create", shX, shY) end
        end
    end

    -- Sentinel CIWS Point-Defense (auto-intercepts hostile projectiles & close-range threats)
    if u.ciwsActive and shDef and shDef.id == "sw_ciws" and not u.cruise then
        if (u.ammo.shoulder or 0) <= 0 then
            u.ciwsActive = false
        else
            u.ciwsTick = (u.ciwsTick or 0) + 1
            local intercepted = false
            if u.ciwsTick % 4 == 0 and EntityGetInRadiusWithTag and EntityKill then
                for _, pid in ipairs(EntityGetInRadiusWithTag(mx, my - 22, 88, "projectile") or {}) do
                    if isHostileProjectile(pid, player, u.chassis) then
                        local px, py = EntityGetTransform(pid)
                        EntityKill(pid)
                        u.ammo.shoulder = math.max(0, u.ammo.shoulder - 1)
                        if u.lastSlotFire then u.lastSlotFire.shoulder = frame end
                        intercepted = true
                        if GameCreateCosmeticParticle then
                            GameCreateCosmeticParticle("spark_blue", px, py, 4, 0, 0, 0, 0.08, 0.16, true, true, false, false, 6, 6)
                        end
                        if GamePlaySound then GamePlaySound("data/audio/Desktop/materials.bank", "materials/electric_spark", px, py) end
                        break
                    end
                end
            end
            if not intercepted and u.ciwsTick % 7 == 0 and u.ammo.shoulder > 0 and EntityGetInRadiusWithTag then
                local best, bestD2 = nil, 135 * 135
                for _, eid in ipairs(EntityGetInRadiusWithTag(mx, my - 22, 135, "enemy") or {}) do
                    if alive(eid) then
                        local ex, ey = EntityGetTransform(eid)
                        local d2 = (ex - shX) ^ 2 + (ey - shY) ^ 2
                        if d2 < bestD2 and (not RaytraceSurfaces or not RaytraceSurfaces(shX, shY, ex, ey)) then
                            best, bestD2 = eid, d2
                        end
                    end
                end
                if best then
                    local ex, ey = EntityGetTransform(best)
                    local ang = math.atan2(ey - shY, ex - shX)
                    fireProj("proj_ciws.xml", shX, shY, ang, shooter)
                    spawnMuzzleFlash(flashRoot .. "mg.xml", shX, shY, ang, "spark_blue", 2, 140)
                    u.ammo.shoulder = math.max(0, u.ammo.shoulder - 1)
                    if u.lastSlotFire then u.lastSlotFire.shoulder = frame end
                end
            end
        end
    end

    -- === 5. Arms Active Abilities (RMB) ===
    local armsDef = eval.parts and eval.parts.arms
    local armAct = armsDef and armsDef.active
    local armDown = inputs.armDown or inputs.rmbDown or false
    local armEdge = inputs.armEdge or inputs.rmbEdge or false
    if not combatLocked and armAct then
        if armAct.id == "fire_control_lock" and armEdge and (u.armsActiveCd or 0) <= 0 and (u.armsActiveTimer or 0) <= 0 then
            u.armsActiveKind = "fire_control_lock"
            u.armsActiveTimer = math.floor((armAct.duration or 5.0) * 60)
            u.armsActiveCd = armAct.cooldown or 14.0
            if GamePlaySound then GamePlaySound("data/audio/Desktop/animals.bank", "animals/drone_lasership/open", mx, my) end
        elseif armAct.id == "vortex_shield" then
            if armDown and not u.vortexHeld and (u.armsActiveCd or 0) <= 0 then
                u.vortexHeld = true
                u.vortexCaught = 0
                u.vortexDmgPool = 0
                u.armsActiveKind = "vortex_shield"
                u.armsActiveTimer = math.floor((armAct.duration or 3.5) * 60)
            elseif u.vortexHeld and not armDown then
                releaseVortexBarrage(u, shooter, muzzleX, muzzleY)
            end
        elseif armAct.id == "piledriver_strike" and armEdge and (u.armsActiveCd or 0) <= 0 then
            u.armsActiveCd = armAct.cooldown or 8.0
            breakOpticalCamo(u)
            local ca, sa = math.cos(u.aimAngle), math.sin(u.aimAngle)
            local cd = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(u.chassis, "CharacterDataComponent")
            if cd then ComponentSetValue2(cd, "mVelocity", ca * 285, sa * 210 - 35) end
            local hitX, hitY = mx + ca * 28, (my - 22) + sa * 28
            if EntityLoad then EntityLoad(mechRoot .. "mech_breach_tank.xml", hitX, hitY) end
            local meleeDmg = (260 * (armsDef.meleeMult or 1.75)) / 25
            if EntityGetInRadiusWithTag and EntityInflictDamage then
                for _, eid in ipairs(EntityGetInRadiusWithTag(hitX, hitY, 34, "enemy") or {}) do
                    if alive(eid) and eid ~= u.owner and eid ~= u.chassis then
                        EntityInflictDamage(eid, meleeDmg, "DAMAGE_MELEE", "mech_piledriver", "NORMAL", ca * 320, sa * 200 - 110, shooter)
                        local ev = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(eid, "VelocityComponent")
                        if ev then ComponentSetValue2(ev, "mVelocity", ca * 360, -140) end
                    end
                end
            end
            vitals.addCoreCharge(u.chassis, 6.0)
            if GameScreenshake then GameScreenshake(14, hitX, hitY) end
            if GamePlaySound then
                GamePlaySound("data/audio/Desktop/animals.bank", "animals/generic/attack_stomp", hitX, hitY)
                GamePlaySound("data/audio/Desktop/materials.bank", "collision/metalwall", hitX, hitY)
            end
        end
    elseif u.vortexHeld then
        releaseVortexBarrage(u, shooter, muzzleX, muzzleY)
    end

    if (u.armsActiveTimer or 0) > 0 then
        u.armsActiveTimer = u.armsActiveTimer - 1
        if u.armsActiveKind == "vortex_shield" and u.vortexHeld then
            local vx, vy = mx + math.cos(u.aimAngle) * 26, (my - 26) + math.sin(u.aimAngle) * 26
            if EntityGetInRadiusWithTag and EntityKill then
                for _, pid in ipairs(EntityGetInRadiusWithTag(vx, vy, 34, "projectile") or {}) do
                    if isHostileProjectile(pid, player, u.chassis) and (u.vortexCaught or 0) < 24 then
                        local pc = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(pid, "ProjectileComponent")
                        local pd = pc and tonumber(ComponentGetValue2(pc, "damage")) or 1.0
                        EntityKill(pid)
                        u.vortexCaught = (u.vortexCaught or 0) + 1
                        u.vortexDmgPool = (u.vortexDmgPool or 0) + math.max(1.2, pd)
                    end
                end
            end
            if GameCreateCosmeticParticle and frame % 2 == 0 then
                GameCreateCosmeticParticle("spark_blue", vx, vy, 4, 0, 0, 0, 0.10, 0.22, true, true, false, false, 16, 16)
            end
            if u.armsActiveTimer <= 0 then
                releaseVortexBarrage(u, shooter, muzzleX, muzzleY)
            end
        elseif u.armsActiveKind == "fire_control_lock" then
            if GameCreateCosmeticParticle and frame % 4 == 0 then
                GameCreateCosmeticParticle("spark_blue", muzzleX + math.cos(u.aimAngle) * 18, muzzleY + math.sin(u.aimAngle) * 18,
                    1, 0, 0, 0, 0.05, 0.10, true, true, false, false, 1, 1)
            end
            if u.armsActiveTimer <= 0 then u.armsActiveKind = nil end
        elseif u.armsActiveTimer <= 0 then
            u.armsActiveKind = nil
        end
    end

    -- === 6. Body Active Abilities (Q Key) ===
    local bodyDef = eval.parts and eval.parts.body
    local bodyAct = bodyDef and bodyDef.active
    if not combatLocked and bodyAct and inputs.bodyEdge then
        if bodyAct.id == "reactive_armor" and u.bodyActiveKind == "reactive_armor" and (u.bodyActiveTimer or 0) > 0 then
            -- Early manual detonation of Reactive Overdrive shockwave!
            u.bodyActiveTimer = 0
            u.bodyActiveKind = nil
            triggerReactiveBlast(u, mx, my, shooter)
        elseif (u.bodyActiveCd or 0) <= 0 and (u.bodyActiveTimer or 0) <= 0 then
            u.bodyActiveKind = bodyAct.id
            u.bodyActiveTimer = math.floor((bodyAct.duration or 6.0) * 60)
            u.bodyActiveCd = bodyAct.cooldown or 22.0
            if bodyAct.id == "electric_smoke" then
                u.smokeX, u.smokeY = mx, my - 14
                u.smokeTimer = u.bodyActiveTimer
            elseif bodyAct.id == "reactive_armor" then
                vitals.setMitigation(u.chassis, 0.40, true)
            end
            if GamePlaySound then GamePlaySound("data/audio/Desktop/misc.bank", "misc/beam_from_sky_kick", mx, my) end
        end
    end

    local rigAlpha = 1.0
    local desiredMit = 1.0

    if (u.bodyActiveTimer or 0) > 0 then
        u.bodyActiveTimer = u.bodyActiveTimer - 1
        if u.bodyActiveKind == "optical_camo" then
            rigAlpha = 0.24
            if frame % 12 == 0 and EntityGetInRadiusWithTag then
                for _, eid in ipairs(EntityGetInRadiusWithTag(mx, my - 16, 260, "enemy") or {}) do
                    if alive(eid) then
                        local ai = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(eid, "AnimalAIComponent")
                        if ai then ComponentSetValue2(ai, "mGreatestPrey", 0) end
                        if GameCreateCosmeticParticle and frame % 24 == 0 then
                            local ex, ey = EntityGetTransform(eid)
                            GameCreateCosmeticParticle("spark_blue", ex, ey - 8, 2, 0, -25, 0, 0.14, 0.28, true, true, false, false, 4, 4)
                        end
                    end
                end
            end
            if u.bodyActiveTimer <= 0 then u.bodyActiveKind = nil end
        elseif u.bodyActiveKind == "reactive_armor" then
            desiredMit = math.min(desiredMit, 0.40)
            if GameCreateCosmeticParticle and frame % 3 == 0 then
                GameCreateCosmeticParticle("spark_yellow", mx, my - 20, 2, 0, -20, 0, 0.10, 0.20, true, true, false, false, 16, 16)
            end
            if u.bodyActiveTimer <= 0 then
                u.bodyActiveKind = nil
                triggerReactiveBlast(u, mx, my, shooter)
            end
        elseif u.bodyActiveTimer <= 0 then
            u.bodyActiveKind = nil
        end
    end

    -- Electric Smoke cloud ticks independently at anchored world coordinates
    if (u.smokeTimer or 0) > 0 then
        u.smokeTimer = u.smokeTimer - 1
        local sx, sy = u.smokeX or mx, u.smokeY or my
        if ((mx - sx) ^ 2 + ((my - 14) - sy) ^ 2) <= 78 * 78 then
            desiredMit = math.min(desiredMit, 0.55)
        end
        if frame % 3 == 0 and EntityGetInRadiusWithTag and EntityKill then
            for _, pid in ipairs(EntityGetInRadiusWithTag(sx, sy, 78, "projectile") or {}) do
                if isHostileProjectile(pid, player, u.chassis) then EntityKill(pid) end
            end
        end
        if frame % 15 == 0 and EntityGetInRadiusWithTag and EntityInflictDamage then
            for _, eid in ipairs(EntityGetInRadiusWithTag(sx, sy, 78, "enemy") or {}) do
                if alive(eid) and eid ~= u.owner and eid ~= u.chassis then
                    EntityInflictDamage(eid, 26 / 25, "DAMAGE_ELECTRICITY", "mech_electric_smoke", "NORMAL", 0, -20, shooter)
                end
            end
        end
        if GameCreateCosmeticParticle and frame % 2 == 0 then
            GameCreateCosmeticParticle("smoke", sx, sy, 4, 0, -10, 0, 0.20, 0.45, true, true, false, false, 58, 36)
            GameCreateCosmeticParticle("spark_blue", sx, sy, 2, 0, 0, 0, 0.08, 0.18, true, true, false, false, 54, 34)
        end
    end

    vitals.setMitigation(u.chassis, desiredMit, false)
    return {
        alpha = rigAlpha,
        recoilPx = u.recoilPx or 0,
        nuclearEject = false,
    }
end

NHMechWeapons = W
return W
