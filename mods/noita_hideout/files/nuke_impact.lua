-- Unified 3-layer nuclear detonation engine:
-- 1) Blast terrain destruction (configured in projectile XML config_explosion, 0 direct self-damage)
-- 2) Line-of-sight Thermal Radiation (blocked by solid walls, 0 self-damage)
-- 3) Through-wall Ionizing Radiation (Fission resistance strip OR Fusion delayed detonation, ignores walls, 0 self-damage)
-- 4) Optional Fission Contamination Zone (indiscriminate enemy + unprotected player hazard, countered by Tier 2/3 shields)
-- 5) Rising Nuclear Fireball visual + shockwave ring + verified one-shot audio
local root = "mods/noita_hideout/files/"
local targets = dofile_once(root .. "field_targets.lua")
local effects = dofile_once(root .. "experimental/effects.lua")
local fissionZone = dofile_once(root .. "fission_zone.lua")
local M = {}

local function enemyCenter(id)
    local ex, ey
    if EntityGetFirstHitboxCenter then ex, ey = EntityGetFirstHitboxCenter(id) end
    if not ex then ex, ey = EntityGetTransform(id) end
    return ex, ey
end

local function drainShields(target, amount)
    if not amount or amount <= 0 then return end
    local function strip(entity)
        for _, comp in ipairs(EntityGetComponentIncludingDisabled(entity, "EnergyShieldComponent") or {}) do
            local energy = ComponentGetValue2(comp, "energy") or 0
            local maxEnergy = ComponentGetValue2(comp, "max_energy") or 1
            ComponentSetValue2(comp, "energy", math.max(0, energy - maxEnergy * amount))
            ComponentSetValue2(comp, "mRechargeDelayFrames", 90)
        end
    end
    strip(target)
    for _, child in ipairs(EntityGetAllChildren(target) or {}) do
        strip(child)
    end
end

local function drainNearbyEnergyShields(x, y, radius, amount, owner, ownerAlive)
    if not amount or amount <= 0 or not EntityGetInRadiusWithTag then return end
    for _, sid in ipairs(EntityGetInRadiusWithTag(x, y, radius, "energy_shield") or {}) do
        local host = EntityGetRootEntity(sid)
        local shield = EntityGetFirstComponent(sid, "EnergyShieldComponent")
        if shield and host ~= owner and not EntityHasTag(host, "player_unit")
            and not EntityHasTag(host, "nh_reinforcement") and not EntityHasTag(host, "nh_companion")
            and (not ownerAlive or not targets.friendly(owner, host)) then
            local energy = ComponentGetValue2(shield, "energy") or 0
            local maxEnergy = ComponentGetValue2(shield, "max_energy") or 1
            if energy > 0 then
                ComponentSetValue2(shield, "energy", math.max(0, energy - maxEnergy * amount))
                ComponentSetValue2(shield, "mRechargeDelayFrames", 90)
            end
        end
    end
end

local function setOnFire(target, frames)
    if not GetGameEffectLoadTo then return end
    local existing = GameGetGameEffect and GameGetGameEffect(target, "ON_FIRE")
    if existing and existing ~= 0 then
        local cur = ComponentGetValue2(existing, "frames") or 0
        if cur >= 0 and cur < frames then ComponentSetValue2(existing, "frames", frames) end
    else
        local eff = GetGameEffectLoadTo(target, "ON_FIRE", false)
        if eff and eff ~= 0 then ComponentSetValue2(eff, "frames", frames) end
    end
end

local function isHostileTarget(target, owner, ewActive)
    if not target or target == 0 or not EntityGetIsAlive(target) then return false end
    if target == owner or EntityHasTag(target, "player_unit") then return false end
    if EntityHasTag(target, "nh_reinforcement") or EntityHasTag(target, "nh_companion") then return false end
    if not (EntityHasTag(target, "enemy") or targets.livingBody(target)) then return false end
    local ownerAlive = owner and owner ~= 0 and EntityGetIsAlive(owner)
    if ownerAlive and targets.friendly(owner, target) then return false end
    if not targets.canAffect(target, ewActive) then return false end
    local dm = EntityGetFirstComponentIncludingDisabled(target, "DamageModelComponent")
    return dm and (ComponentGetValue2(dm, "hp") or 0) > 0
end

local function collectHostiles(x, y, radius, owner, ewActive)
    local list, seen = {}, {}
    if not EntityGetInRadiusWithTag or not radius or radius <= 0 then return list end
    for _, tag in ipairs({"enemy", "hittable"}) do
        for _, id in ipairs(EntityGetInRadiusWithTag(x, y, radius, tag) or {}) do
            if not seen[id] then
                seen[id] = true
                if isHostileTarget(id, owner, ewActive) then
                    list[#list + 1] = id
                end
            end
        end
    end
    return list
end

local fireballAssets = {
    fission = {img = root .. "projectiles/nuke_fireball_fission.png", r = 170, g = 255, b = 225, ring = "fission"},
    fusion  = {img = root .. "projectiles/nuke_fireball_fusion.png",  r = 255, g = 220, b = 135, ring = "fire"},
    dust    = {img = root .. "projectiles/nuke_fireball_dust.png",    r = 125, g = 255, b = 145, ring = "fission"},
    mini    = {img = root .. "projectiles/nuke_fireball_fission.png", r = 190, g = 255, b = 210, ring = "fission"},
}

function M.spawnFireball(x, y, style, radius, duration, riseDist)
    if not EntityLoad then return nil end
    local id = EntityLoad(root .. "projectiles/nuke_fireball.xml", x, y)
    if not id or id == 0 then return nil end
    local asset = fireballAssets[style] or fireballAssets.fission
    local sprite = EntityGetFirstComponentIncludingDisabled(id, "SpriteComponent", "nh_fireball_sprite")
    if sprite then
        ComponentSetValue2(sprite, "image_file", asset.img)
        if EntityRefreshSprite then EntityRefreshSprite(id, sprite) end
    end
    local light = EntityGetFirstComponentIncludingDisabled(id, "LightComponent", "nh_fireball_light")
    if light then
        ComponentSetValue2(light, "r", asset.r)
        ComponentSetValue2(light, "g", asset.g)
        ComponentSetValue2(light, "b", asset.b)
        ComponentSetValue2(light, "radius", math.floor((radius or 125) * 3.1 + 0.5))
    end
    local cfg = EntityGetFirstComponentIncludingDisabled(id, "VariableStorageComponent", "nh_fireball_cfg")
    if cfg then
        ComponentSetValue2(cfg, "name", style or "fission")
        ComponentSetValue2(cfg, "value_int", duration or 135)
        ComponentSetValue2(cfg, "value_float", radius or 125)
        ComponentSetValue2(cfg, "value_string", string.format("%.2f:0", riseDist or 95))
    end
    return id
end

local function spawnRing(x, y, style, radius)
    if not EntityLoad then return end
    local fx = EntityLoad(root .. "projectiles/strike_fx.xml", x, y)
    if not fx or fx == 0 then return end
    local cfg = EntityGetFirstComponentIncludingDisabled(fx, "VariableStorageComponent", "nh_strike_fx")
    if cfg then
        ComponentSetValue2(cfg, "name", style or "fire")
        ComponentSetValue2(cfg, "value_int", 0)
        ComponentSetValue2(cfg, "value_float", radius or 180)
        ComponentSetValue2(cfg, "value_string", "0")
    end
end

function M.detonate(x, y, owner, spec, enemyFactor)
    if not spec then return {} end
    enemyFactor = enemyFactor or 1
    local ewActive = ModIsEnabled and ModIsEnabled("quant.ew") or false
    local ownerAlive = owner and owner ~= 0 and EntityGetIsAlive(owner)
    local attacker = ownerAlive and owner or 0
    local neutral = not ownerAlive
    local result = {thermalHits = 0, radHits = 0, zoneId = nil, fireballId = nil}

    -- 2) Line-of-sight Thermal Radiation (blocked by surviving solid walls; 0 self-damage).
    local thermalRadius = spec.thermalRadius or 0
    if thermalRadius > 0 then
        local fireDmg = (spec.thermalFire or 0) * enemyFactor
        local curseDmg = (spec.thermalCurse or 0) * enemyFactor
        local shieldDrain = spec.shieldDrain or 1.5
        drainNearbyEnergyShields(x, y, thermalRadius + 16, shieldDrain, owner, ownerAlive)
        for _, target in ipairs(collectHostiles(x, y, thermalRadius, owner, ewActive)) do
            local ex, ey = enemyCenter(target)
            local blocked = RaytraceSurfaces and ex and RaytraceSurfaces(x, y, ex, ey) or false
            if not blocked then
                local dist = ex and math.sqrt((ex - x) ^ 2 + (ey - y) ^ 2) or 0
                local falloff
                if dist <= thermalRadius * 0.35 then
                    falloff = 1.0
                else
                    local ratio = math.min(1, (dist - thermalRadius * 0.35) / math.max(1, thermalRadius * 0.65))
                    falloff = 1.0 - 0.60 * ratio
                end
                drainShields(target, shieldDrain)
                local fb = NHCombatFeedback or (dofile_once or dofile)(root .. "combat_feedback.lua")
                if fb and fb.watch then fb.watch(target) end
                if fireDmg > 0 then
                    EntityInflictDamage(target, fireDmg * falloff, "DAMAGE_FIRE", "$nh_hideout_nuke_thermal", "NONE", 0, 0, attacker)
                end
                if curseDmg > 0 and EntityGetIsAlive(target) then
                    EntityInflictDamage(target, curseDmg * falloff, "DAMAGE_CURSE", "$nh_hideout_nuke_thermal", "NONE", 0, 0, attacker)
                end
                if EntityGetIsAlive(target) then setOnFire(target, 300) end
                result.thermalHits = result.thermalHits + 1
            end
        end
    end

    -- 3) Through-wall Penetrating Radiation (ignores walls completely; 0 self-damage).
    local radRadius = spec.radRadius or 0
    if radRadius > 0 and spec.radType then
        local radLoad = (spec.radLoad or 80) * enemyFactor
        local radBase = (spec.radBaseDamage or 0) * enemyFactor
        for _, target in ipairs(collectHostiles(x, y, radRadius, owner, ewActive)) do
            local ex, ey = enemyCenter(target)
            local dist = ex and math.sqrt((ex - x) ^ 2 + (ey - y) ^ 2) or 0
            local falloff
            if dist <= radRadius * 0.45 then
                falloff = 1.0
            else
                local ratio = math.min(1, (dist - radRadius * 0.45) / math.max(1, radRadius * 0.55))
                falloff = 1.0 - 0.50 * ratio
            end
            local fb = NHCombatFeedback or (dofile_once or dofile)(root .. "combat_feedback.lua")
            if fb and fb.watch then fb.watch(target) end
            if spec.radType == "fission" then
                effects.fission(target, owner, radLoad * falloff, {neutral = neutral})
                if radBase > 0 and EntityGetIsAlive(target) then
                    EntityInflictDamage(target, radBase * falloff, "DAMAGE_CURSE", "$nh_hideout_fission_contamination", "NONE", 0, 0, attacker)
                end
                result.radHits = result.radHits + 1
            elseif spec.radType == "fusion" then
                effects.fusion(target, owner, radLoad * falloff, {
                    neutral = neutral,
                    capFraction = spec.fusionCap or 0.45,
                })
                result.radHits = result.radHits + 1
            end
        end
    end

    -- 4) Optional Fission Contamination Zone (indiscriminate enemy + unprotected player).
    if spec.zone then
        result.zoneId = fissionZone.spawn(x, y, {
            radius = spec.zone.radius,
            duration = spec.zone.duration,
            intensity = spec.zone.intensity or 2,
            tickFrames = spec.zone.tickFrames or 30,
            enemyLoad = spec.zone.enemyLoad or 30,
            enemyBaseDamage = spec.zone.enemyBaseDamage or 0.9,
            owner = owner or 0,
            enemyFactor = enemyFactor,
            affectPlayer = true,
            affectAllies = false,
        })
    end

    -- 5) Rising Nuclear Fireball + Shockwave Ring + Audio + Screenshake.
    local style = spec.fireballStyle or "fission"
    result.fireballId = M.spawnFireball(x, y, style, spec.fireballRadius or 125, spec.fireballDuration or 135, spec.riseDist or 95)
    local asset = fireballAssets[style] or fireballAssets.fission
    spawnRing(x, y, asset.ring, math.max(spec.thermalRadius or 140, spec.fireballRadius or 125))
    if GamePlaySound and spec.impactSounds then
        for _, cue in ipairs(spec.impactSounds) do
            GamePlaySound(cue[1], cue[2], x, y)
        end
    end
    if GameScreenshake and (spec.shake or 0) > 0 then
        GameScreenshake(spec.shake)
    end
    return result
end

return M
