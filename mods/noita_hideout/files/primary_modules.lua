-- Primary Weapon Phase 3 Modular Ballistics & Payload Engine (all 19 A/B/C modules).
-- Shared by primary_combat.lua, primary_shot_tick.lua, primary_shot_impact.lua, and unit tests.
local M = {}
local root = "mods/noita_hideout/files/"
local bulletXml = root .. "projectiles/primary_bullet.xml"
local ubGrenadeXml = root .. "projectiles/primary_ub_grenade.xml"
local tickScript = root .. "projectiles/primary_shot_tick.lua"
local impactScript = root .. "projectiles/primary_shot_impact.lua"
local acidTag = "nh_primary_acid_shred"
local fusionStackTag = "nh_primary_fusion_stacks"

local function alive(e)
    return e and e ~= 0 and (not EntityGetIsAlive or EntityGetIsAlive(e))
end

local function isHostileTarget(owner, target)
    if not alive(target) or target == owner then return false end
    if EntityHasTag(target, "player_unit") or EntityHasTag(target, "polymorphed_player")
        or EntityHasTag(target, "ew_peer") or EntityHasTag(target, "ew_client")
        or EntityHasTag(target, "ew_notplayer") or EntityHasTag(target, "noita_hideout_companion")
        or EntityHasTag(target, "nh_deployed_turret") or EntityHasTag(target, "nh_reinforcement")
        or EntityHasTag(target, "nh_decoy") or EntityHasTag(target, "summon_player") then
        return false
    end
    local targets = dofile_once(root .. "field_targets.lua")
    if not (EntityHasTag(target, "enemy") or (targets and targets.livingBody and targets.livingBody(target))) then
        return false
    end
    if alive(owner) and targets and targets.friendly and targets.friendly(owner, target) then
        return false
    end
    if targets and targets.canAffect and not targets.canAffect(target, ModIsEnabled and ModIsEnabled("quant.ew") or false) then
        return false
    end
    local dm = EntityGetFirstComponent and EntityGetFirstComponent(target, "DamageModelComponent")
        or EntityGetFirstComponentIncludingDisabled(target, "DamageModelComponent")
    return dm ~= nil and (tonumber(ComponentGetValue2(dm, "hp")) or 0) > 0
end

local function targetCenter(target)
    if EntityGetFirstHitboxCenter then
        local cx, cy = EntityGetFirstHitboxCenter(target)
        if cx and cy then return cx, cy end
    end
    return EntityGetTransform(target)
end

-- Strips energy from any EnergyShieldComponent carried by `target` (or its children).
function M.stripShields(target, amount)
    if not alive(target) or not amount or amount <= 0 then return 0 end
    local drained, broke = 0, false
    local function hitEntity(ent)
        local shield = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(ent, "EnergyShieldComponent")
        if shield then
            local energy = tonumber(ComponentGetValue2(shield, "energy")) or 0
            if energy > 0 then
                local nextE = math.max(0, energy - amount)
                ComponentSetValue2(shield, "energy", nextE)
                drained = drained + (energy - nextE)
                if nextE <= 0.001 then broke = true end
            end
        end
    end
    hitEntity(target)
    for _, child in ipairs(EntityGetAllChildren and (EntityGetAllChildren(target) or {}) or {}) do
        if alive(child) then hitEntity(child) end
    end
    if drained > 0 then
        local fb = NHCombatFeedback or (dofile_once or dofile)(root .. "combat_feedback.lua")
        if fb and fb.emitHit then
            local tx, ty = targetCenter(target)
            fb.emitHit(broke and "shield_break" or "shield", tx, ty)
        end
    end
    return drained
end

local function hasShieldOrArmor(target)
    if EntityGetFirstComponentIncludingDisabled then
        if EntityGetFirstComponentIncludingDisabled(target, "EnergyShieldComponent") then return true end
        for _, child in ipairs(EntityGetAllChildren and (EntityGetAllChildren(target) or {}) or {}) do
            if alive(child) and EntityGetFirstComponentIncludingDisabled(child, "EnergyShieldComponent") then return true end
        end
        local dm = EntityGetFirstComponentIncludingDisabled(target, "DamageModelComponent")
        if dm and ComponentObjectGetValue2 then
            local projMult = tonumber(ComponentObjectGetValue2(dm, "damage_multipliers", "projectile")) or 1
            if projMult < 0.75 then return true end
        end
    end
    return EntityHasTag(target, "robot") or EntityHasTag(target, "mechanical")
end

local function applyGameEffect(target, effectName, minFrames)
    if not alive(target) or not GameGetGameEffect then return end
    local eff = GameGetGameEffect(target, effectName)
    if eff and eff ~= 0 then
        local frames = tonumber(ComponentGetValue2(eff, "frames")) or 0
        if frames >= 0 and frames < minFrames then
            ComponentSetValue2(eff, "frames", minFrames)
        end
    elseif GetGameEffectLoadTo then
        local loaded = GetGameEffectLoadTo(target, effectName, false)
        if loaded and loaded ~= 0 then
            ComponentSetValue2(loaded, "frames", minFrames)
        end
    end
end

local function emitSparks(mat, x, y, count, speed)
    if not GameCreateCosmeticParticle or not x or not y then return end
    local n = count or 6
    local spd = speed or 65
    for i = 1, n do
        local ang = (i - 1) * (math.pi * 2 / n) + (math.random() * 0.4 - 0.2)
        GameCreateCosmeticParticle(mat, x, y, 1, math.cos(ang) * spd, math.sin(ang) * spd, 0,
            0.08, 0.16, false, true, false, false, 0, 40)
    end
end

-- === 1. Configure Projectile Entity at Spawn (Slot A + Slot B) ===
function M.encodeMeta(slotA, slotB, isGrenade, isChild, pellets)
    return table.concat({
        slotA or "",
        slotB or "",
        isGrenade and "1" or "0",
        isChild and "1" or "0",
        tostring(math.max(1, math.floor(pellets or 1))),
    }, "|")
end

function M.decodeMeta(raw)
    if type(raw) ~= "string" or raw == "" then return nil, nil, false, false, 1 end
    local parts = {}
    local idx = 1
    while true do
        local sep = raw:find("|", idx, true)
        if not sep then
            parts[#parts + 1] = raw:sub(idx)
            break
        end
        parts[#parts + 1] = raw:sub(idx, sep - 1)
        idx = sep + 1
    end
    local slotA = (parts[1] and parts[1] ~= "") and parts[1] or nil
    local slotB = (parts[2] and parts[2] ~= "") and parts[2] or nil
    local isGrenade = parts[3] == "1"
    local isChild = parts[4] == "1"
    local pellets = math.max(1, tonumber(parts[5]) or 1)
    return slotA, slotB, isGrenade, isChild, pellets
end

-- Configures projectile components & attaches lightweight flight/impact scripts ONLY when needed!
function M.configureProjectile(proj, opts)
    if not alive(proj) or not opts then return end
    local slotA = opts.slotA
    local slotB = opts.slotB
    local isGrenade = opts.isGrenade == true
    local isChild = opts.isChild == true
    local shot = EntityGetFirstComponentIncludingDisabled(proj, "ProjectileComponent")
    local vel = EntityGetFirstComponentIncludingDisabled(proj, "VelocityComponent")

    if shot then
        -- Slot A native status bindings on ProjectileComponent
        local existing = ComponentGetValue2(shot, "damage_game_effect_entities") or ""
        local function addEff(file)
            if not existing:find(file, 1, true) then
                existing = existing .. file .. ","
                ComponentSetValue2(shot, "damage_game_effect_entities", existing)
            end
        end
        if slotA == "payload_fire" then addEff("data/entities/misc/effect_apply_on_fire.xml")
        elseif slotA == "payload_frost" then addEff("data/entities/misc/effect_frozen.xml") end

        -- Slot B ballistic properties on ProjectileComponent / VelocityComponent
        if slotB == "ballistics_ricochet" then
            ComponentSetValue2(shot, "bounces_left", 2)
            ComponentSetValue2(shot, "bounce_always", true)
            ComponentSetValue2(shot, "bounce_at_any_angle", true)
            ComponentSetValue2(shot, "bounce_energy", 0.94)
        elseif slotB == "ballistics_drill" then
            local kb = tonumber(ComponentGetValue2(shot, "knockback_force")) or 0.5
            ComponentSetValue2(shot, "knockback_force", kb * 2.0)
            local gc = tonumber(ComponentGetValue2(shot, "ground_penetration_coeff")) or 0
            local gd = tonumber(ComponentGetValue2(shot, "ground_penetration_max_durability_to_destroy")) or 0
            ComponentSetValue2(shot, "ground_penetration_coeff", math.max(gc, 8))
            ComponentSetValue2(shot, "ground_penetration_max_durability_to_destroy", math.max(gd, 11))
        elseif slotB == "ballistics_hv" then
            if vel then
                ComponentSetValue2(vel, "gravity_y", 0)
                ComponentSetValue2(vel, "air_friction", 0)
            end
        elseif slotB == "ballistics_suppressor" then
            ComponentSetValue2(shot, "shoot_light_flash_radius", 0)
        end
    end

    -- Attach cosmetic colored trail for HV or elemental Slot A cores (zero physics particles!)
    if EntityAddComponent2 then
        local trailMat = (slotB == "ballistics_hv" and "spark_blue")
            or (slotA == "payload_fire" and "fire")
            or (slotA == "payload_frost" and "spark_white")
            or (slotA == "payload_shock" and "spark_electric")
            or (slotA == "payload_acid" and "spark_green")
            or (slotA == "payload_fission" and "spark_teal")
            or (slotA == "payload_fusion" and "spark_yellow")
            or nil
        if trailMat then
            EntityAddComponent2(proj, "ParticleEmitterComponent", {
                emitted_material_name = trailMat,
                is_trail = true,
                trail_gap = slotB == "ballistics_hv" and 1.4 or 2.8,
                count_min = 1,
                count_max = 1,
                lifetime_min = 0.04,
                lifetime_max = 0.09,
                fade_based_on_lifetime = true,
                create_real_particles = false,
                emit_cosmetic_particles = true,
                emission_interval_min_frames = 1,
                emission_interval_max_frames = 1,
            })
        end
    end

    local needsMeta = (slotA ~= nil) or (slotB ~= nil) or isGrenade or isChild
    if not needsMeta or not EntityAddComponent2 then return end

    local meta = EntityGetFirstComponentIncludingDisabled(proj, "VariableStorageComponent", "nh_primary_shot")
    local encoded = M.encodeMeta(slotA, slotB, isGrenade, isChild, opts.pellets)
    local dmgEngine = opts.dmgEngine or (shot and tonumber(ComponentGetValue2(shot, "damage")) or 0.4)
    if meta then
        ComponentSetValue2(meta, "name", opts.kind or "primary_ar")
        ComponentSetValue2(meta, "value_string", encoded)
        ComponentSetValue2(meta, "value_int", opts.owner or 0)
        ComponentSetValue2(meta, "value_float", dmgEngine)
        ComponentSetValue2(meta, "value_bool", false) -- splitDone flag
    else
        EntityAddComponent2(proj, "VariableStorageComponent", {
            _tags = "nh_primary_shot",
            name = opts.kind or "primary_ar",
            value_string = encoded,
            value_int = opts.owner or 0,
            value_float = dmgEngine,
            value_bool = false, -- splitDone flag
        })
    end

    -- Attach flight tick script ONLY when flight guidance / bounce-steer / split / piercing Slot A needs it!
    local needsTick = (slotB == "ballistics_ricochet")
        or (slotB == "ballistics_homing")
        or (slotB == "ballistics_split" and not isChild)
        or (slotA ~= nil and (opts.pierce or 0) > 0)
    if needsTick then
        EntityAddComponent2(proj, "LuaComponent", {
            _tags = "nh_primary_tick",
            execute_every_n_frame = 1,
            script_source_file = tickScript,
        })
    end

    -- Attach impact script whenever Slot A payload, split-on-hit, or UB Grenade AoE needs it!
    local needsImpact = (slotA ~= nil) or (slotB == "ballistics_split" and not isChild) or isGrenade
    if needsImpact then
        EntityAddComponent2(proj, "LuaComponent", {
            _tags = "nh_primary_impact",
            execute_every_n_frame = -1,
            execute_on_removed = true,
            script_source_file = impactScript,
        })
    end
end

-- === 2. All 8 Slot A Payload On-Hit Applications (Zero Self-Damage!) ===
function M.applySlotAOnHit(target, owner, slotA, dmgEngine, opts)
    if not slotA or not isHostileTarget(owner, target) then return false end
    local fb = NHCombatFeedback or (dofile_once or dofile)(root .. "combat_feedback.lua")
    if fb and fb.watch then fb.watch(target) end
    opts = opts or {}
    local scale = opts.scale or 1.0
    local tx, ty = targetCenter(target)
    local attacker = alive(owner) and owner or 0
    local base = math.max(0.02, (dmgEngine or 0.4) * scale)
    local displayDmg = base * 25

    if slotA == "payload_ap" then
        local drained = M.stripShields(target, 0.85 * scale)
        if drained > 0 or hasShieldOrArmor(target) then
            if EntityInflictDamage then
                EntityInflictDamage(target, base * 0.45, "DAMAGE_DRILL", "$nh_hideout_primary_ap", "NONE", 0, 0, attacker, tx, ty)
            end
            emitSparks("spark_white", tx, ty, 5, 70)
        end
        return true
    elseif slotA == "payload_fire" then
        if EntityInflictDamage then
            EntityInflictDamage(target, base * 0.22, "DAMAGE_FIRE", "$nh_hideout_primary_fire", "NONE", 0, 0, attacker, tx, ty)
        end
        applyGameEffect(target, "ON_FIRE", 150)
        emitSparks("fire", tx, ty, 5, 55)
        return true
    elseif slotA == "payload_frost" then
        if EntityInflictDamage then
            EntityInflictDamage(target, base * 0.18, "DAMAGE_ICE", "$nh_hideout_primary_frost", "NONE", 0, 0, attacker, tx, ty)
        end
        applyGameEffect(target, "FROZEN", 150) -- 2.5s freeze / slow control
        emitSparks("spark_white", tx, ty, 6, 50)
        return true
    elseif slotA == "payload_shock" then
        M.stripShields(target, 1.0 * scale)
        if EntityInflictDamage then
            EntityInflictDamage(target, base * 0.15, "DAMAGE_ELECTRICITY", "$nh_hideout_primary_shock", "NONE", 0, 0, attacker, tx, ty)
        end
        -- Chain lightning up to 2 nearby hostile enemies within 48 px!
        local chained = 0
        if EntityGetInRadiusWithTag and tx and ty then
            local candidates = {}
            for _, other in ipairs(EntityGetInRadiusWithTag(tx, ty, 48, "mortal") or {}) do
                if other ~= target and isHostileTarget(owner, other) then
                    local ox, oy = targetCenter(other)
                    if ox and oy then
                        local d2 = (ox - tx) * (ox - tx) + (oy - ty) * (oy - ty)
                        if d2 <= 48 * 48 and (not RaytraceSurfaces or not RaytraceSurfaces(tx, ty, ox, oy)) then
                            candidates[#candidates + 1] = { id = other, x = ox, y = oy, d2 = d2 }
                        end
                    end
                end
            end
            table.sort(candidates, function(a, b) return a.d2 < b.d2 end)
            for i = 1, math.min(2, #candidates) do
                local c = candidates[i]
                M.stripShields(c.id, 0.8 * scale)
                if EntityInflictDamage then
                    EntityInflictDamage(c.id, base * 0.35, "DAMAGE_ELECTRICITY", "$nh_hideout_primary_shock", "NONE", 0, 0, attacker, c.x, c.y)
                end
                if GameCreateCosmeticParticle then
                    for s = 1, 5 do
                        local t = s / 6
                        GameCreateCosmeticParticle("spark_electric", tx + (c.x - tx) * t, ty + (c.y - ty) * t, 1,
                            0, 0, 0, 0.06, 0.12, true, true, false, false, 0, 0)
                    end
                end
                chained = chained + 1
            end
        end
        emitSparks("spark_electric", tx, ty, 6, 75)
        return true, chained
    elseif slotA == "payload_acid" then
        if EntityInflictDamage then
            EntityInflictDamage(target, base * 0.20, "DAMAGE_ACID", "$nh_hideout_primary_acid", "NONE", 0, 0, attacker, tx, ty)
        end
        -- Erode projectile/slice armor resistance up to +0.45 total vulnerability
        local dm = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(target, "DamageModelComponent")
        if dm and ComponentObjectGetValue2 and ComponentObjectSetValue2 then
            local rec = EntityGetFirstComponentIncludingDisabled(target, "VariableStorageComponent", acidTag)
            local shredded = rec and (tonumber(ComponentGetValue2(rec, "value_float")) or 0) or 0
            local step = math.min(0.12 * scale, math.max(0, 0.45 - shredded))
            if step > 0.001 then
                for _, dmgType in ipairs({ "projectile", "slice" }) do
                    local cur = tonumber(ComponentObjectGetValue2(dm, "damage_multipliers", dmgType))
                    if cur and cur >= 0 then
                        ComponentObjectSetValue2(dm, "damage_multipliers", dmgType, cur + step)
                    end
                end
                if rec then
                    ComponentSetValue2(rec, "value_float", shredded + step)
                elseif EntityAddComponent2 then
                    EntityAddComponent2(target, "VariableStorageComponent", { _tags = acidTag, name = acidTag, value_float = step })
                end
            end
        end
        emitSparks("spark_green", tx, ty, 5, 55)
        return true
    elseif slotA == "payload_fission" then
        local effects = dofile_once(root .. "experimental/effects.lua")
        local load = math.min(25, math.max(5, displayDmg * 0.45))
        if effects and effects.fission then
            effects.fission(target, owner, load)
        end
        emitSparks("spark_teal", tx, ty, 6, 65)
        return true
    elseif slotA == "payload_fusion" then
        local effects = dofile_once(root .. "experimental/effects.lua")
        local load = math.min(60, math.max(12, displayDmg * 0.90))
        if effects and effects.fusion then
            effects.fusion(target, owner, load)
        end
        -- Track induction stacks: at 5 stacks, detonate immediately for big AoE fusion payoff!
        local rec = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(target, "VariableStorageComponent", fusionStackTag)
        local stacks = (rec and (tonumber(ComponentGetValue2(rec, "value_int")) or 0) or 0) + 1
        local detonated = false
        if stacks >= 5 then
            if rec then ComponentSetValue2(rec, "value_int", 0) end
            if effects and effects.detonate then
                effects.detonate(target, false)
            end
            detonated = true
        else
            if rec then
                ComponentSetValue2(rec, "value_int", stacks)
            elseif EntityAddComponent2 then
                EntityAddComponent2(target, "VariableStorageComponent", { _tags = fusionStackTag, name = fusionStackTag, value_int = stacks })
            end
        end
        emitSparks("spark_yellow", tx, ty, detonated and 12 or 5, detonated and 95 or 60)
        return true, detonated
    end
    return false
end

-- === 3. Slot B Split Spawner (2 child sub-projectiles at +/-11 deg, 40% dmg, inherits Slot A) ===
function M.spawnSplitChildren(proj, x, y, vx, vy, kind, slotA, isGrenade, owner, dmgEngine, remainingLife)
    local speed = math.sqrt(vx * vx + vy * vy)
    if speed < 10 then return 0 end
    local baseAngle = math.atan2(vy, vx)
    local childXml = isGrenade and ubGrenadeXml or bulletXml
    local childDmg = math.max(0.02, (dmgEngine or 0.4) * 0.40)
    local childLife = math.max(10, math.floor((remainingLife or 24) * 0.75))
    local genome = alive(owner) and EntityGetFirstComponentIncludingDisabled(owner, "GenomeDataComponent") or nil
    local herd = genome and ComponentGetValue2(genome, "herd_id") or 0

    local spawned = 0
    for _, sign in ipairs({ -1, 1 }) do
        local ang = baseAngle + sign * math.rad(11)
        local nx, ny = math.cos(ang), math.sin(ang)
        local child = EntityLoad(childXml, x + nx * 2, y + ny * 2)
        if alive(child) then
            spawned = spawned + 1
            local cvx, cvy = nx * speed, ny * speed
            if GameShootProjectile and alive(owner) then
                GameShootProjectile(owner, x + nx * 2, y + ny * 2, x + cvx, y + cvy, child)
            end
            local shot = EntityGetFirstComponentIncludingDisabled(child, "ProjectileComponent")
            local vel = EntityGetFirstComponentIncludingDisabled(child, "VelocityComponent")
            if shot then
                ComponentSetValue2(shot, "mWhoShot", alive(owner) and owner or 0)
                ComponentSetValue2(shot, "mShooterHerdId", herd)
                ComponentSetValue2(shot, "damage", childDmg)
                ComponentSetValue2(shot, "lifetime", childLife)
                ComponentSetValue2(shot, "speed_min", speed)
                ComponentSetValue2(shot, "speed_max", speed)
                if isGrenade and ComponentObjectSetValue2 then
                    ComponentObjectSetValue2(shot, "config_explosion", "damage", childDmg * 1.4)
                    ComponentObjectSetValue2(shot, "config_explosion", "explosion_radius", 18)
                end
            end
            if vel then
                ComponentSetValue2(vel, "mVelocity", cvx, cvy)
            end
            M.configureProjectile(child, {
                kind = kind,
                slotA = slotA,
                slotB = nil, -- children NEVER split recursively
                isGrenade = isGrenade,
                isChild = true,
                owner = owner,
                dmgEngine = childDmg,
                pellets = 2,
                pierce = 0,
            })
            local fb = NHCombatFeedback or (dofile_once or dofile)(root .. "combat_feedback.lua")
            if fb and fb.tagProjectile then
                local parentSrc = fb.readProjectileSource and fb.readProjectileSource(proj)
                fb.tagProjectile(child, parentSrc or kind)
            end
        end
    end
    emitSparks("spark_white", x, y, 6, 75)
    return spawned
end

-- === 4. Slot B Flight Guidance & Bounce-Steer Helpers ===
function M.steerTowardNearest(x, y, vx, vy, owner, maxRadius, minDot, maxTurnRad)
    local speed = math.sqrt(vx * vx + vy * vy)
    if speed < 5 or not EntityGetInRadiusWithTag then return vx, vy, false end
    local ux, uy = vx / speed, vy / speed
    local best, bestScore, bdx, bdy
    for _, e in ipairs(EntityGetInRadiusWithTag(x, y, maxRadius, "mortal") or {}) do
        if isHostileTarget(owner, e) then
            local tx, ty = targetCenter(e)
            if tx and ty then
                local dx, dy = tx - x, ty - y
                local dist = math.sqrt(dx * dx + dy * dy)
                if dist > 2 and dist <= maxRadius then
                    local dot = (dx * ux + dy * uy) / dist
                    if dot >= minDot and (not RaytraceSurfaces or not RaytraceSurfaces(x, y, tx, ty)) then
                        local score = dist * (1.4 - dot)
                        if not best or score < bestScore then
                            best, bestScore, bdx, bdy = e, score, dx / dist, dy / dist
                        end
                    end
                end
            end
        end
    end
    if not best then return vx, vy, false end
    local curAng = math.atan2(uy, ux)
    local tgtAng = math.atan2(bdy, bdx)
    local diff = tgtAng - curAng
    while diff > math.pi do diff = diff - math.pi * 2 end
    while diff < -math.pi do diff = diff + math.pi * 2 end
    local turn = math.max(-maxTurnRad, math.min(maxTurnRad, diff))
    local nextAng = curAng + turn
    return math.cos(nextAng) * speed, math.sin(nextAng) * speed, true
end

-- === 5. Slot A/B Impact Resolution (Shared by Bullets & UB Micro-Grenade) ===
function M.onProjectileImpact(proj, hitSet)
    if not alive(proj) then return end
    local meta = EntityGetFirstComponentIncludingDisabled(proj, "VariableStorageComponent", "nh_primary_shot")
    if not meta then return end
    local kind = ComponentGetValue2(meta, "name") or "primary_ar"
    local slotA, slotB, isGrenade, isChild, pellets = M.decodeMeta(ComponentGetValue2(meta, "value_string"))
    local owner = ComponentGetValue2(meta, "value_int") or 0
    local dmgEngine = tonumber(ComponentGetValue2(meta, "value_float")) or 0.4
    local splitDone = ComponentGetValue2(meta, "value_bool") == true
    local x, y = EntityGetTransform(proj)
    if not x or not y then return end

    local shrapnel = dofile_once(root .. "shrapnel.lua")

    -- 1) Underbarrel Micro-Grenade: full 34px 0-self-damage blast + shrapnel + AoE Slot A inheritance!
    if isGrenade then
        local blastR = isChild and 22 or 34
        local shrapR = slotA == "payload_he_frag" and (blastR + 12) or blastR
        local shrapDmg = dmgEngine * (slotA == "payload_he_frag" and 1.05 or 0.65)
        if shrapnel and shrapnel.detonate then
            shrapnel.detonate({
                x = x, y = y, radius = shrapR, damage = shrapDmg,
                profile = (slotA == "payload_fission" and "fission") or (slotA == "payload_ap" and "ap") or "he",
                owner = owner, selfFactor = 0, message = "$nh_hideout_primary_ub_grenade",
            })
        end
        -- Inherit Slot A across EVERY enemy caught in the micro-grenade blast radius!
        if slotA and slotA ~= "payload_he_frag" and EntityGetInRadiusWithTag then
            for _, target in ipairs(EntityGetInRadiusWithTag(x, y, blastR, "mortal") or {}) do
                if isHostileTarget(owner, target) then
                    local tx, ty = targetCenter(target)
                    if tx and ty and ((tx - x) * (tx - x) + (ty - y) * (ty - y) <= blastR * blastR) then
                        if not RaytraceSurfaces or not RaytraceSurfaces(x, y, tx, ty) then
                            M.applySlotAOnHit(target, owner, slotA, dmgEngine, { scale = isChild and 0.6 or 1.0 })
                        end
                    end
                end
            end
        end
        return
    end

    -- 2) Standard Bullet: HE Frag 28px lightweight geometric shrapnel (0 self-damage!)
    if slotA == "payload_he_frag" and shrapnel and shrapnel.detonate then
        local mult = pellets > 1 and 0.35 or 0.55
        shrapnel.detonate({
            x = x, y = y, radius = 28, damage = dmgEngine * mult,
            profile = "he", owner = owner, selfFactor = 0,
            message = "$nh_hideout_primary_he_frag",
            sparks = pellets > 1 and 5 or 10,
        })
    elseif slotA and EntityGetInRadiusWithTag then
        -- Apply single-target Slot A to closest hostile within 16px of impact (if not already hit during pierce tick)
        local best, bestD2
        for _, target in ipairs(EntityGetInRadiusWithTag(x, y, 16, "mortal") or {}) do
            if (not hitSet or not hitSet[target]) and isHostileTarget(owner, target) then
                local tx, ty = targetCenter(target)
                if tx and ty then
                    local d2 = (tx - x) * (tx - x) + (ty - y) * (ty - y)
                    if not best or d2 < bestD2 then best, bestD2 = target, d2 end
                end
            end
        end
        if best then
            M.applySlotAOnHit(best, owner, slotA, dmgEngine, { scale = isChild and 0.55 or 1.0 })
        end
    end

    -- 3) Slot B Split on first hit (if mid-range split hasn't happened yet and hit an enemy)
    if slotB == "ballistics_split" and not isChild and not splitDone and EntityGetInRadiusWithTag then
        local hitEnemy = false
        for _, target in ipairs(EntityGetInRadiusWithTag(x, y, 16, "mortal") or {}) do
            if isHostileTarget(owner, target) then hitEnemy = true; break end
        end
        if hitEnemy then
            local vel = EntityGetFirstComponentIncludingDisabled(proj, "VelocityComponent")
            if vel then
                local vx, vy = ComponentGetValue2(vel, "mVelocity")
                if type(vx) == "number" and type(vy) == "number" then
                    ComponentSetValue2(meta, "value_bool", true)
                    M.spawnSplitChildren(proj, x, y, vx, vy, kind, slotA, false, owner, dmgEngine, 24)
                end
            end
        end
    end
end

-- === 6. Slot C Underbarrel Ordnance Launchers (UB Grenade / UB Sedative Dart / UB Loiter) ===
function M.fireUnderbarrel(player, kind, st, build, spawnX, spawnY, dx, dy, rank)
    if not alive(player) or not st or not st.slotC then return nil end
    local slotC = st.slotC
    local genome = EntityGetFirstComponentIncludingDisabled(player, "GenomeDataComponent")
    local herd = genome and ComponentGetValue2(genome, "herd_id") or 0
    local masteryFactor = 1 + (rank or 0) / 10
    local P = NHPrimaryWeapons or dofile(root .. "primary_weapons.lua")

    if slotC == "tactical_ub_grenade" then
        local propMult = P.tracks.propellant.dmgMult[(build and build.p) or 0] or 1.0
        local speed = (st.slotB == "ballistics_hv") and 680 or 440
        local baseDisplay = 48 * propMult * masteryFactor
        local dmgEngine = baseDisplay / 25
        local proj = EntityLoad(ubGrenadeXml, spawnX, spawnY)
        if not alive(proj) then return nil end
        local vx, vy = dx * speed, dy * speed
        if GameShootProjectile then GameShootProjectile(player, spawnX, spawnY, spawnX + vx, spawnY + vy, proj) end
        local shot = EntityGetFirstComponentIncludingDisabled(proj, "ProjectileComponent")
        local vel = EntityGetFirstComponentIncludingDisabled(proj, "VelocityComponent")
        if shot then
            ComponentSetValue2(shot, "mWhoShot", player)
            ComponentSetValue2(shot, "mShooterHerdId", herd)
            ComponentSetValue2(shot, "damage", dmgEngine * 0.35)
            ComponentSetValue2(shot, "speed_min", speed)
            ComponentSetValue2(shot, "speed_max", speed)
            if ComponentObjectSetValue2 then
                ComponentObjectSetValue2(shot, "config_explosion", "damage", dmgEngine * 0.75)
            end
        end
        if vel then ComponentSetValue2(vel, "mVelocity", vx, vy) end
        -- Full Slot A + Slot B inheritance on UB Micro-Grenade!
        M.configureProjectile(proj, {
            kind = kind,
            slotA = st.slotA,
            slotB = st.slotB,
            isGrenade = true,
            isChild = false,
            owner = player,
            dmgEngine = dmgEngine,
            pellets = 1,
            pierce = 0,
        })
        local fb = NHCombatFeedback or (dofile_once or dofile)(root .. "combat_feedback.lua")
        if fb and fb.tagProjectile then
            fb.tagProjectile(proj, fb.primarySource(kind, build, "榴", "GL"))
        end
        if GamePlaySound and not st.suppressed then
            GamePlaySound("data/audio/Desktop/projectiles.bank", "projectiles/rocket_tiny/create", spawnX, spawnY)
        end
        return proj, "grenade"
    elseif slotC == "tactical_ub_dart" then
        local dart = EntityLoad(root .. "projectiles/sedative_dart.xml", spawnX, spawnY)
        if not alive(dart) then return nil end
        local speed = 720
        local vx, vy = dx * speed, dy * speed
        if GameShootProjectile then GameShootProjectile(player, spawnX, spawnY, spawnX + vx, spawnY + vy, dart) end
        local shot = EntityGetFirstComponentIncludingDisabled(dart, "ProjectileComponent")
        local vel = EntityGetFirstComponentIncludingDisabled(dart, "VelocityComponent")
        if shot then
            ComponentSetValue2(shot, "mWhoShot", player)
            ComponentSetValue2(shot, "mShooterHerdId", herd)
            ComponentSetValue2(shot, "speed_min", speed)
            ComponentSetValue2(shot, "speed_max", speed)
        end
        if vel then ComponentSetValue2(vel, "mVelocity", vx, vy) end
        local meff = dofile_once(root .. "mastery_effects.lua")
        if meff and meff.remember then meff.remember(dart, masteryFactor) end
        local fb = NHCombatFeedback or (dofile_once or dofile)(root .. "combat_feedback.lua")
        if fb and fb.tagProjectile then
            fb.tagProjectile(dart, fb.primarySource(kind, build, "镖", "DRT"))
        end
        if GamePlaySound then
            GamePlaySound("data/audio/Desktop/projectiles.bank", "projectiles/bullet_smg_enemy/create", spawnX, spawnY)
        end
        return dart, "dart"
    elseif slotC == "tactical_ub_loiter" then
        -- Anchor loitering patrol drone cleanly along aim ray (up to 92px ahead, wall-safe!)
        local anchorX, anchorY = spawnX + dx * 92, spawnY + dy * 92
        if RaytraceSurfaces then
            local hit, hx, hy = RaytraceSurfaces(spawnX, spawnY, anchorX, anchorY)
            if hit then
                anchorX = hx - dx * 10
                anchorY = hy - dy * 10
            end
        end
        local drone = EntityLoad(root .. "projectiles/patrol_drone.xml", spawnX, spawnY)
        if not alive(drone) then return nil end
        local shot = EntityGetFirstComponentIncludingDisabled(drone, "ProjectileComponent")
        if shot then
            ComponentSetValue2(shot, "mWhoShot", player)
            ComponentSetValue2(shot, "mShooterHerdId", herd)
        end
        if EntityAddComponent2 then
            EntityAddComponent2(drone, "VariableStorageComponent", {
                _tags = "nh_patrol_anchor",
                name = kind,
                value_int = math.floor(anchorX + 0.5),
                value_float = anchorY,
            })
        end
        local meff = dofile_once(root .. "mastery_effects.lua")
        if meff and meff.remember then meff.remember(drone, masteryFactor) end
        local fb = NHCombatFeedback or (dofile_once or dofile)(root .. "combat_feedback.lua")
        if fb and fb.tagProjectile then
            fb.tagProjectile(drone, fb.primarySource(kind, build, "机", "DRN"))
        end
        if GamePlaySound then
            GamePlaySound("data/audio/Desktop/projectiles.bank", "projectiles/rocket_tiny/create", spawnX, spawnY)
        end
        return drone, "loiter"
    end
    return nil
end

NHPrimaryModules = M
return M
