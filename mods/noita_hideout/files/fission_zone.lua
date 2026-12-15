-- Modular Fission Contamination Zone engine.
-- Reusable by nuclear weapons (fission nuke, dust bomb, mini-nuke) and future
-- expedition/operation hazards (persistent zones controlled via zoneId).
local root = "mods/noita_hideout/files/"
local M = {
    zoneTag = "nh_fission_zone",
    exposureTag = "nh_fission_exposure",
    bypassTag = "nh_fission_bypass_shield",
    protectors = {},
}

local function getShields() return NHShields or dofile_once(root .. "shields.lua") end
local function getShieldRuntime() return dofile_once(root .. "shield_runtime.lua") end
local function getTargets() return dofile_once(root .. "field_targets.lua") end
local function getEffects() return dofile_once(root .. "experimental/effects.lua") end
local function getEW() return NHEW or dofile_once(root .. "ew.lua") end

local function getStorage(entity, tag)
    if not entity or entity == 0 or not EntityGetIsAlive(entity) then return nil end
    return EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", tag)
end

local function ensureStorage(entity, tag)
    local comp = getStorage(entity, tag)
    if comp then return comp end
    if not EntityAddComponent2 then return nil end
    return EntityAddComponent2(entity, "VariableStorageComponent", {
        _tags = tag, name = "", value_int = 0, value_float = 0, value_string = "",
    })
end

local function packParams(intensity, tickFrames, enemyLoad, enemyBaseDamage, affectAllies)
    return string.format("%.2f:%d:%.2f:%.4f:%d",
        intensity or 2, tickFrames or 30, enemyLoad or 28, enemyBaseDamage or 0.9, affectAllies and 1 or 0)
end

local function unpackParams(str)
    if type(str) ~= "string" then return 2, 30, 28, 0.9, false end
    local i, t, l, d, a = str:match("^([^:]+):([^:]+):([^:]+):([^:]+):([^:]+)$")
    return tonumber(i) or 2, math.max(1, math.floor(tonumber(t) or 30)),
        tonumber(l) or 28, tonumber(d) or 0.9, tonumber(a) == 1
end

function M.spawn(x, y, opts)
    if not EntityLoad then return nil end
    opts = opts or {}
    local id = EntityLoad(root .. "fission_zone.xml", x, y)
    if not id or id == 0 then return nil end
    M.configure(id, opts)
    return id
end

function M.configure(id, opts)
    if not id or id == 0 or not EntityGetIsAlive(id) then return false end
    opts = opts or {}
    local core = ensureStorage(id, "nh_fz_core")
    local ownerComp = ensureStorage(id, "nh_fz_owner")
    if not core or not ownerComp then return false end
    local durationFrames = opts.durationFrames
    if durationFrames == nil then
        durationFrames = opts.duration and math.floor(opts.duration * 60 + 0.5) or 900
    end
    local radius = opts.radius or 180
    local intensity = opts.intensity or 2
    local tickFrames = math.max(10, math.floor(opts.tickFrames or 30))
    local enemyLoad = opts.enemyLoad or (14 * intensity)
    local enemyBaseDamage = opts.enemyBaseDamage or (0.45 * intensity)
    local affectAllies = opts.affectAllies == true
    local zoneId = opts.zoneId or ""

    ComponentSetValue2(core, "name", zoneId)
    ComponentSetValue2(core, "value_int", durationFrames)
    ComponentSetValue2(core, "value_float", radius)
    ComponentSetValue2(core, "value_string", packParams(intensity, tickFrames, enemyLoad, enemyBaseDamage, affectAllies))

    ComponentSetValue2(ownerComp, "name", tostring(opts.affectPlayer == false and 0 or 1))
    ComponentSetValue2(ownerComp, "value_int", opts.owner or 0)
    ComponentSetValue2(ownerComp, "value_float", opts.enemyFactor or 1)
    ComponentSetValue2(ownerComp, "value_string", tostring((GameGetFrameNum and GameGetFrameNum() or 0)))
    return true
end

function M.readZone(id)
    local core = getStorage(id, "nh_fz_core")
    if not core then return nil end
    local ownerComp = getStorage(id, "nh_fz_owner")
    local x, y = EntityGetTransform(id)
    local intensity, tickFrames, enemyLoad, enemyBaseDamage, affectAllies = unpackParams(ComponentGetValue2(core, "value_string"))
    return {
        id = id,
        x = x,
        y = y,
        zoneId = ComponentGetValue2(core, "name") or "",
        remaining = ComponentGetValue2(core, "value_int") or 0,
        radius = ComponentGetValue2(core, "value_float") or 180,
        intensity = intensity,
        tickFrames = tickFrames,
        enemyLoad = enemyLoad,
        enemyBaseDamage = enemyBaseDamage,
        affectAllies = affectAllies,
        affectPlayer = not ownerComp or ComponentGetValue2(ownerComp, "name") ~= "0",
        owner = ownerComp and (ComponentGetValue2(ownerComp, "value_int") or 0) or 0,
        enemyFactor = ownerComp and (ComponentGetValue2(ownerComp, "value_float") or 1) or 1,
        nextBioTick = ownerComp and tonumber(ComponentGetValue2(ownerComp, "value_string")) or 0,
    }
end

function M.activeZones(zoneId)
    local list = {}
    if not EntityGetWithTag then return list end
    for _, id in ipairs(EntityGetWithTag(M.zoneTag) or {}) do
        if EntityGetIsAlive(id) then
            local z = M.readZone(id)
            if z and (not zoneId or z.zoneId == zoneId) then
                list[#list + 1] = z
            end
        end
    end
    return list
end

function M.stopById(zoneId)
    if not zoneId or zoneId == "" then return 0 end
    local removed = 0
    for _, z in ipairs(M.activeZones(zoneId)) do
        EntityKill(z.id)
        removed = removed + 1
    end
    return removed
end

-- Extensible player protection query.
-- Tier 3 shield (charged): "immune", 0
-- Tier 2 shield (charged): "drain", unitsPerTick
-- Tier 1 / broken / none:  "none", 0
function M.shieldProtection(player, intensity, tickFrames)
    if not player or player == 0 or not EntityGetIsAlive(player) then return "none", 0 end
    intensity = intensity or 2
    local scale = (tickFrames or 30) / 30
    for _, fn in ipairs(M.protectors) do
        local mode, drain = fn(player, intensity, tickFrames)
        if mode == "immune" then return "immune", 0 end
        if mode == "drain" then return "drain", (drain or 0) * scale end
    end
    local shieldRuntime = getShieldRuntime()
    local kind, charge = shieldRuntime.activeShield(player)
    if not kind or (charge or 0) <= 0 then return "none", 0 end
    local mode = getShields().fissionMode(kind)
    if mode == "immune" then
        return "immune", 0
    elseif mode == "drain" then
        -- 1 cell = 60,000 units. At intensity 2 (default), 1,875/0.5s = 3,750/s (~16s per cell).
        local perHalfSec = intensity <= 1 and 1200 or (intensity >= 3 and 3000 or 1875)
        return "drain", math.max(1, math.floor(perHalfSec * scale + 0.5))
    end
    return "none", 0
end

local function emitPlayerSparks(player)
    if not GameCreateCosmeticParticle then return end
    local px, py = EntityGetTransform(player)
    if not px then return end
    for i = 1, 2 do
        local ang = (GameGetFrameNum() * 0.7 + i * 3.1)
        GameCreateCosmeticParticle("spark_green", px + math.cos(ang) * 6, py + math.sin(ang) * 6 - 3, 1,
            math.cos(ang) * 14, -18 - i * 6, 0xff80ff78, 0.25, 0.45, false, true, false, true, 0, -12)
    end
end

function M.applyPlayerTick(player, intensity, owner, tickFrames)
    if not player or player == 0 or not EntityGetIsAlive(player) then return "none", 0 end
    local ew = getEW()
    if ew and ew.localBody and not ew.localBody(player) then return "remote", 0 end
    if GameGetGameEffectCount and GameGetGameEffectCount(player, "PROTECTION_ALL") > 0 then
        return "immune", 0
    end
    if EntityGetAllChildren and #(EntityGetAllChildren(player, "noita_hideout_stimulant_poison") or {}) > 0 then
        local exp = getStorage(player, M.exposureTag)
        if exp then
            ComponentSetValue2(exp, "value_float", 0)
            ComponentSetValue2(exp, "value_string", "immune")
        end
        return "immune", 0
    end
    local frame = GameGetFrameNum and GameGetFrameNum() or 0
    intensity = intensity or 2
    tickFrames = tickFrames or 30
    local storage = ensureStorage(player, M.exposureTag)
    local mode, drainUnits = M.shieldProtection(player, intensity, tickFrames)

    if mode == "immune" then
        if storage then
            ComponentSetValue2(storage, "name", tostring(intensity))
            ComponentSetValue2(storage, "value_int", frame)
            ComponentSetValue2(storage, "value_string", "immune")
        end
        return "immune", 0
    end

    if mode == "drain" then
        local shieldRuntime = getShieldRuntime()
        local drained = shieldRuntime.drainCharge(player, drainUnits, tickFrames + 45)
        if drained and drained > 0 then
            if storage then
                ComponentSetValue2(storage, "name", tostring(intensity))
                ComponentSetValue2(storage, "value_int", frame)
                ComponentSetValue2(storage, "value_string", "drain")
            end
            return "drain", drained
        end
    end

    -- Unprotected (no shield, broken shield, or Tier 1 shield): accumulate exposure & damage HP directly.
    local exposure = storage and (ComponentGetValue2(storage, "value_float") or 0) or 0
    local gain = 10 * (intensity / 2) * (tickFrames / 30)
    exposure = math.min(100, exposure + gain)
    if storage then
        ComponentSetValue2(storage, "name", tostring(intensity))
        ComponentSetValue2(storage, "value_int", frame)
        ComponentSetValue2(storage, "value_float", exposure)
        ComponentSetValue2(storage, "value_string", "exposed")
    end

    local dm = EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
    local maxHp = dm and ComponentGetValue2(dm, "max_hp") or 4
    local frac = (0.012 + 0.028 * (exposure / 100)) * (intensity / 2) * (tickFrames / 30)
    local dmg = math.max(0.08, maxHp * frac)
    local attacker = owner and owner ~= 0 and EntityGetIsAlive(owner) and owner or 0

    -- Bypass Tier 1 shield absorption so only Tier 2/3 shields protect against fission contamination.
    local shfb = NHShieldFeedback or (dofile_once or dofile)(root .. "shield_feedback.lua")
    if shfb and shfb.restoreDamageFlash then shfb.restoreDamageFlash() end
    EntityAddTag(player, M.bypassTag)
    EntityInflictDamage(player, dmg, "DAMAGE_CURSE", "$nh_hideout_fission_contamination", "NONE", 0, 0, attacker)
    EntityRemoveTag(player, M.bypassTag)
    emitPlayerSparks(player)
    return "exposed", dmg
end

function M.updatePlayer(player)
    local storage = getStorage(player, M.exposureTag)
    if not storage then return nil end
    local frame = GameGetFrameNum and GameGetFrameNum() or 0
    local lastFrame = ComponentGetValue2(storage, "value_int") or 0
    local exposure = ComponentGetValue2(storage, "value_float") or 0
    local mode = ComponentGetValue2(storage, "value_string") or ""
    local intensity = tonumber(ComponentGetValue2(storage, "name")) or 2
    local inZone = (frame - lastFrame) <= 45

    if not inZone then
        if exposure > 0 then
            exposure = math.max(0, exposure - (8 / 60))
            ComponentSetValue2(storage, "value_float", exposure)
            mode = "decay"
            ComponentSetValue2(storage, "value_string", mode)
        end
        if exposure <= 0.01 then
            EntityRemoveComponent(player, storage)
            return nil
        end
    elseif mode == "immune" or mode == "drain" then
        if exposure > 0 then
            exposure = math.max(0, exposure - (6 / 60))
            ComponentSetValue2(storage, "value_float", exposure)
        end
    end
    return {
        inZone = inZone,
        mode = mode,
        exposure = exposure,
        intensity = intensity,
    }
end

function M.cleanseExposure(player, apply)
    local storage = getStorage(player, M.exposureTag)
    if not storage then return false end
    local exposure = ComponentGetValue2(storage, "value_float") or 0
    if exposure <= 0.01 then return false end
    if apply then
        ComponentSetValue2(storage, "value_float", 0)
        local frame = GameGetFrameNum and GameGetFrameNum() or 0
        if (frame - (ComponentGetValue2(storage, "value_int") or 0)) > 45 then
            EntityRemoveComponent(player, storage)
        end
    end
    return true
end

local dustColors = {0xff6bff70, 0xff98ffd0, 0xff45d896}

function M.emitParticles(x, y, radius, intensity, fade)
    if not GameCreateCosmeticParticle then return end
    local frame = GameGetFrameNum and GameGetFrameNum() or 0
    local count = math.min(8, math.max(3, math.floor(radius / 38 + intensity)))
    for i = 1, count do
        local seed = frame * 0.19 + i * 2.39996
        local r = radius * math.sqrt(((seed * 1.618) % 1))
        local px = x + math.cos(seed) * r
        local py = y + math.sin(seed) * r
        local color = dustColors[(i + frame) % #dustColors + 1]
        GameCreateCosmeticParticle("spark_green", px, py, 1,
            math.cos(seed * 2) * 8, -10 - (i % 3) * 5, color,
            0.35 * fade, 0.75 * fade, false, true, false, true, 0, -6)
    end
    -- Subtle perimeter motes so players can visually read the zone boundary.
    local edgeCount = math.min(5, math.max(3, math.floor(radius / 55)))
    for i = 1, edgeCount do
        local ang = frame * 0.05 + i * (math.pi * 2 / edgeCount)
        local px = x + math.cos(ang) * radius
        local py = y + math.sin(ang) * radius
        GameCreateCosmeticParticle("spark_green", px, py, 1,
            -math.sin(ang) * 10, math.cos(ang) * 10 - 6, 0xffa8ffe0,
            0.28 * fade, 0.52 * fade, false, true, false, false, 0, -4)
    end
end

local function affectEnemies(z)
    if not EntityGetInRadiusWithTag then return 0 end
    local targets = getTargets()
    local effects = getEffects()
    local ewActive = ModIsEnabled and ModIsEnabled("quant.ew") or false
    local ownerAlive = z.owner and z.owner ~= 0 and EntityGetIsAlive(z.owner)
    local attacker = ownerAlive and z.owner or 0
    local neutral = not ownerAlive
    local load = z.enemyLoad * z.enemyFactor
    local baseDmg = z.enemyBaseDamage * z.enemyFactor
    local seen = {}
    local hitCount = 0

    for _, tag in ipairs({"enemy", "hittable"}) do
        for _, target in ipairs(EntityGetInRadiusWithTag(z.x, z.y, z.radius, tag) or {}) do
            if not seen[target] and target ~= z.id and EntityGetIsAlive(target) then
                seen[target] = true
                local isPlayer = EntityHasTag(target, "player_unit")
                local isAlly = EntityHasTag(target, "nh_reinforcement") or EntityHasTag(target, "nh_companion")
                if not isPlayer and (z.affectAllies or not isAlly)
                    and (EntityHasTag(target, "enemy") or targets.livingBody(target))
                    and (neutral or not targets.friendly(z.owner, target))
                    and targets.canAffect(target, ewActive) then
                    local dm = EntityGetFirstComponentIncludingDisabled(target, "DamageModelComponent")
                    if dm and ComponentGetValue2(dm, "hp") > 0 then
                        local fb = NHCombatFeedback or (dofile_once or dofile)(root .. "combat_feedback.lua")
                        if fb and fb.watch then fb.watch(target) end
                        effects.fission(target, z.owner, load, {neutral = neutral})
                        if baseDmg > 0 then
                            EntityInflictDamage(target, baseDmg, "DAMAGE_CURSE", "$nh_hideout_fission_contamination", "NONE", 0, 0, attacker)
                        end
                        hitCount = hitCount + 1
                    end
                end
            end
        end
    end
    return hitCount
end

function M.tickZone(id, stepFrames)
    local z = M.readZone(id)
    if not z then return false end
    stepFrames = stepFrames or 10
    local core = getStorage(id, "nh_fz_core")
    local ownerComp = getStorage(id, "nh_fz_owner")
    local fade = 1
    if z.remaining >= 0 then
        local left = z.remaining - stepFrames
        if left <= 0 then
            EntityKill(id)
            return false
        end
        ComponentSetValue2(core, "value_int", left)
        if left < 90 then fade = math.max(0.25, left / 90) end
    end

    M.emitParticles(z.x, z.y, z.radius, z.intensity, fade)

    local frame = GameGetFrameNum and GameGetFrameNum() or 0
    if frame >= z.nextBioTick then
        if ownerComp then ComponentSetValue2(ownerComp, "value_string", tostring(frame + z.tickFrames)) end
        affectEnemies(z)
        if z.affectPlayer and EntityGetInRadiusWithTag then
            for _, player in ipairs(EntityGetInRadiusWithTag(z.x, z.y, z.radius, "player_unit") or {}) do
                M.applyPlayerTick(player, z.intensity, z.owner, z.tickFrames)
            end
        end
    end
    return true
end

return M
