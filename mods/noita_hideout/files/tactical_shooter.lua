-- Pure-Lua tactical firearm controller & hand posing for Tactical Mode.
-- Handles scatter_revolver, marksman_rifle, and any future firearm registered
-- in NHFirearms.modes.guns without touching vanilla inventory_quick or GunSystem.
local S = {}
local root = "mods/noita_hideout/files/"
local mastery = dofile(root .. "weapon_mastery.lua")

local statusEffects = {
    fire = "apply_on_fire",
    frost = "frozen",
    shock = "electricity",
    toxin = "apply_poison",
}

local defaultTips = {
    scatter_revolver = {6, -2},
    marksman_rifle = {17, -3},
    hunting_bow = {8, 0},
    battle_staff = {8, 0},
}

local lastGun
local readyFrame = 0
local wasDown = false
local bloom = 0

function S.reset()
    lastGun = nil
    readyFrame = 0
    wasDown = false
    bloom = 0
end

function S.bloom()
    return bloom
end

function S.decayBloom()
    if bloom > 0 then bloom = math.max(0, bloom - 0.08) end
    return bloom
end

-- Poses a tactical firearm / bow / battle_staff / primary weapon at player_arm_r "hand" hotspot
-- and returns aim vector + exact world muzzle coordinates (+ optional recoil pitch & axial kick).
function S.poseFirearm(player, gun, kind, poseOpts)
    if not player or not gun or not EntityGetIsAlive(gun) then return end
    if NHFirearms and not (NHPrimaryWeapons and NHPrimaryWeapons.chassis[kind]) then
        if kind == "battle_staff" then
            NHFirearms.repairStaff(gun, player)
        else
            NHFirearms.repairGunSprite(gun, kind)
        end
    end
    local arm = (EntityGetAllChildren(player, "player_arm_r") or {})[1]
    local hx, hy
    if arm and EntityGetIsAlive(arm) then
        hx, hy = EntityGetHotspot(arm, "hand", true)
    end
    if not hx then
        local px, py = EntityGetTransform(player)
        hx, hy = px, py - 4
    end
    local dx, dy, distance
    if NHProducts and NHProducts.aim then
        dx, dy, distance = NHProducts.aim(player, hx, hy)
    end
    if type(dx) ~= "number" or type(dy) ~= "number" then
        local _, _, _, facing = EntityGetTransform(player)
        dx, dy = (facing and facing < 0) and -1 or 1, 0
    end
    local flip = dx < 0 and -1 or 1
    local baseAngle = math.atan2(dy, dx)
    local pitchRad = poseOpts and poseOpts.pitchRad or 0
    local kickPx = poseOpts and poseOpts.kickPx or 0
    if not poseOpts and NHTacticalMobility and NHTacticalMobility.weaponPosePitchRad and not (NHPrimaryWeapons and NHPrimaryWeapons.chassis[kind]) then
        pitchRad = NHTacticalMobility.weaponPosePitchRad(dx)
        kickPx = (NHTacticalMobility.sprintPose and NHTacticalMobility.sprintPose() or 0) * 1.4
    end
    local angle = baseAngle + pitchRad
    local pdx, pdy = math.cos(angle), math.sin(angle)
    local gx = hx - pdx * kickPx
    local gy = hy - pdy * kickPx

    local sprites
    if EntityGetComponentIncludingDisabled then
        sprites = EntityGetComponentIncludingDisabled(gun, "SpriteComponent", "enabled_in_hand")
    end
    if not sprites or #sprites == 0 then
        local one = EntityGetFirstComponentIncludingDisabled(gun, "SpriteComponent", "enabled_in_hand")
        sprites = one and { one } or {}
    end
    if EntityHasTag(gun, "nh_tactical_held") then
        local isPrimary = EntityHasTag(gun, "nh_primary_weapon")
        local armZ, bodyZ
        if isPrimary then
            if arm and EntityGetIsAlive(arm) then
                local armSp = EntityGetFirstComponentIncludingDisabled(arm, "SpriteComponent")
                armZ = armSp and ComponentGetValue2(armSp, "z_index")
            end
            local bodySp = EntityGetFirstComponentIncludingDisabled(player, "SpriteComponent", "character")
            bodyZ = bodySp and ComponentGetValue2(bodySp, "z_index")
        end
        local primaryIdx, primaryCount = 0, 0
        if isPrimary then
            for _, sprite in ipairs(sprites) do
                if ComponentHasTag and ComponentHasTag(sprite, "nh_primary_layer") then
                    primaryCount = primaryCount + 1
                end
            end
        end
        for _, sprite in ipairs(sprites) do
            ComponentSetValue2(sprite, "update_transform", true)
            ComponentSetValue2(sprite, "update_transform_rotation", true)
            if not ComponentGetValue2(sprite, "has_special_scale") then
                ComponentSetValue2(sprite, "has_special_scale", true)
                ComponentSetValue2(sprite, "special_scale_x", 1)
                ComponentSetValue2(sprite, "special_scale_y", 1)
            end
            local absY = math.abs(ComponentGetValue2(sprite, "special_scale_y") or 1)
            if absY < 0.001 then absY = 1 end
            ComponentSetValue2(sprite, "special_scale_y", absY * flip)
            if isPrimary and primaryCount > 0 and ComponentHasTag and ComponentHasTag(sprite, "nh_primary_layer") then
                primaryIdx = primaryIdx + 1
                -- Keep all layered weapon sprites strictly BEHIND player_arm_r (hand in front!)
                -- and strictly IN FRONT OF player body, preserving exact back-to-front layer order.
                local baseArm = type(armZ) == "number" and armZ or 0.59
                local rawGap = (type(bodyZ) == "number" and bodyZ > baseArm) and (bodyZ - baseArm) or 0.01
                local gap = math.min(0.02, rawGap)
                local step = (gap * 0.70) / math.max(1, primaryCount)
                local layerZ = baseArm + gap * 0.85 - (primaryIdx - 1) * step
                ComponentSetValue2(sprite, "z_index", layerZ)
            end
        end
        EntitySetTransform(gun, gx, gy, angle, 1, 1)
        EntityApplyTransform(gun, gx, gy, angle, 1, 1)
    else
        EntityApplyTransform(gun, gx, gy, angle, 1, flip)
        for _, sprite in ipairs(sprites) do
            if ComponentGetValue2(sprite, "has_special_scale") then
                local sy = ComponentGetValue2(sprite, "special_scale_y")
                if sy and sy * flip < 0 then
                    ComponentSetValue2(sprite, "special_scale_y", -sy)
                end
            end
        end
    end
    local tipOffset = defaultTips[kind] or {8, -2}
    local forward, side = tipOffset[1], tipOffset[2]
    local hotspot = EntityGetFirstComponentIncludingDisabled(gun, "HotspotComponent", "shoot_pos")
    if hotspot then
        local ox, oy = ComponentGetValue2(hotspot, "offset")
        if type(ox) == "number" and type(oy) == "number" and (ox ~= 0 or oy ~= 0) then
            forward, side = ox, oy
        end
    end
    local tipX = gx + pdx * forward - pdy * (side * flip)
    local tipY = gy + pdy * forward + pdx * (side * flip)
    return dx, dy, tipX, tipY, distance, hx, hy
end

local function attachGuidance(proj, trajectory, mode)
    if trajectory == "cursor" then
        if EntityLoadToEntity then
            EntityLoadToEntity("data/entities/misc/homing_cursor.xml", proj)
        else
            EntityAddComponent2(proj, "HomingComponent", {
                target_tag = "",
                homing_targeting_coeff = 120,
                homing_velocity_multiplier = 0.99,
            })
        end
    elseif trajectory == "homing" and mode.behavior ~= "missile" then
        if EntityLoadToEntity then
            EntityLoadToEntity("data/entities/misc/homing.xml", proj)
        else
            EntityAddComponent2(proj, "HomingComponent", {
                target_tag = "homing_target",
                detect_distance = 180,
                homing_targeting_coeff = 100,
                homing_velocity_multiplier = 0.99,
            })
        end
    end
end

function S.updateHeld(ctx)
    local player, gun, mag, kind, mode = ctx.player, ctx.gun, ctx.mag, ctx.kind, ctx.mode
    if not player or not gun or not mag or not mode then return end
    if gun ~= lastGun then
        lastGun = gun
        readyFrame = 0
        wasDown = false
    end
    S.decayBloom()
    local dx, dy, tipX, tipY = S.poseFirearm(player, gun, kind)
    if not dx then return end

    local down = ctx.fireDown == true
    local pressed = ctx.firePressed ~= nil and (ctx.firePressed == true) or (down and not wasDown)
    wasDown = down

    if ctx.blocked or not down then return end
    if ctx.frame < readyFrame then return end
    if mode.semi and not pressed then return end

    local powered = ctx.powered == true
    local points = ctx.points or 0
    if not powered and points < mode.cost then
        ctx.needsReload = true
        return
    end

    local profile = EntityGetFirstComponentIncludingDisabled(gun, "VariableStorageComponent", "nh_gun_profile")
    local impact, flight = NHFirearms.mods.parse(profile and ComponentGetValue2(profile, "name"))
    local core = impact and impact.id or nil
    local trajectory = flight and flight.id or nil
    local rank = mastery.localShooter(player) and mastery.rank(kind) or 0
    local path = NHFirearms.modes.path(mode, core, trajectory, rank)

    local px, py = EntityGetTransform(player)
    local spawnX, spawnY = tipX, tipY
    local hitWall, hx, hy = RaytraceSurfaces(px, py - 4, tipX, tipY)
    if hitWall then
        local bx, by = px - hx, (py - 4) - hy
        local dist = math.max(1, math.sqrt(bx * bx + by * by))
        spawnX, spawnY = hx + bx / dist, hy + by / dist
    end

    local genome = EntityGetFirstComponentIncludingDisabled(player, "GenomeDataComponent")
    local herd = genome and ComponentGetValue2(genome, "herd_id") or 0
    local baseAngle = math.atan2(dy, dx)
    local pellets = mode.pellets or 1
    local spreadRad = math.rad(mode.spread or 0)
    local speed = (mode.speed or 600) * (trajectory == "speed" and 1.5 or 1)
    local effect = statusEffects[core or (mode.behavior == "spray" and "fire" or "")]
    local impactXml = core and NHFirearms.modes.impactPath(core, rank) or nil

    local fired = 0
    for i = 1, pellets do
        local offset = 0
        if spreadRad > 0 then
            if pellets > 1 then
                local slot = ((i - 1) / (pellets - 1) - 0.5) * 1.6
                local jitter = (math.random() - 0.5) * 0.4
                offset = (slot + jitter) * spreadRad
            else
                offset = (math.random() * 2 - 1) * spreadRad
            end
        end
        local heading = baseAngle + offset
        local nx, ny = math.cos(heading), math.sin(heading)
        local proj = EntityLoad(path, spawnX, spawnY)
        if proj and proj ~= 0 then
            fired = fired + 1
            local vx, vy = nx * speed, ny * speed
            GameShootProjectile(player, spawnX, spawnY, spawnX + vx, spawnY + vy, proj)
            local shot = EntityGetFirstComponentIncludingDisabled(proj, "ProjectileComponent")
            local vel = EntityGetFirstComponentIncludingDisabled(proj, "VelocityComponent")
            local fb = NHCombatFeedback or (dofile_once or dofile)(root .. "combat_feedback.lua")
            if fb and fb.tagProjectile then fb.tagProjectile(proj, kind) end
            if shot then
                ComponentSetValue2(shot, "mWhoShot", player)
                ComponentSetValue2(shot, "mShooterHerdId", herd)
                if effect then
                    local existing = ComponentGetValue2(shot, "damage_game_effect_entities") or ""
                    local effectPath = "data/entities/misc/effect_" .. effect .. ".xml,"
                    if not existing:find(effectPath, 1, true) then
                        ComponentSetValue2(shot, "damage_game_effect_entities", existing .. effectPath)
                    end
                end
            end
            if vel then
                ComponentSetValue2(vel, "mVelocity", vx, vy)
            end
            if trajectory then
                attachGuidance(proj, trajectory, mode)
            end
            if impactXml then
                EntityAddComponent2(proj, "VariableStorageComponent", {
                    _tags = "nh_ammo_impact",
                    name = ("%.4f,%.4f"):format(nx, ny),
                    value_string = impactXml,
                    value_int = player,
                    value_float = herd,
                })
                EntityAddComponent2(proj, "LuaComponent", {
                    execute_every_n_frame = -1,
                    execute_on_removed = true,
                    script_source_file = root .. "projectiles/ammo_impact_spawn.lua",
                })
            end
        end
    end

    if fired == 0 then return end
    if not powered then
        ComponentSetValue2(mag, "value_int", points - mode.cost)
    end
    readyFrame = ctx.frame + math.max(1, mode.wait or 1)
    if mode.pellets then
        GamePlaySound(NHFirearms.modes.soundBank, mode.sound .. "/create", spawnX, spawnY)
    end
    local flash = EntityLoad("data/entities/particles/muzzle_flashes/muzzle_flash_small.xml", spawnX, spawnY)
    if flash and flash ~= 0 then
        EntitySetTransform(flash, spawnX, spawnY, baseAngle, 1, 1)
    end
    if mode.shake and mode.shake > 0 and GameScreenshake then
        GameScreenshake(mode.shake, spawnX, spawnY)
    end
    bloom = math.min(1, bloom + (mode.pellets and 0.65 or mode.semi and 0.52 or 0.26))
    ctx.fired = true
end

return S
