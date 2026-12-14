-- Per-frame flight controller for Primary Weapon shots needing Slot B flight mods
-- (Ricochet bounce-steer, Micro-Homing, Mid-Range Split) or piercing Slot A hits.
local proj = GetUpdatedEntityID()
if not proj or proj == 0 or not EntityGetIsAlive(proj) then return end
local meta = EntityGetFirstComponentIncludingDisabled(proj, "VariableStorageComponent", "nh_primary_shot")
if not meta then return end

local M = NHPrimaryModules or dofile_once("mods/noita_hideout/files/primary_modules.lua")
local kind = ComponentGetValue2(meta, "name") or "primary_ar"
local slotA, slotB, isGrenade, isChild, pellets = M.decodeMeta(ComponentGetValue2(meta, "value_string"))
local owner = ComponentGetValue2(meta, "value_int") or 0
local dmgEngine = tonumber(ComponentGetValue2(meta, "value_float")) or 0.4
local splitDone = ComponentGetValue2(meta, "value_bool") == true

local shot = EntityGetFirstComponentIncludingDisabled(proj, "ProjectileComponent")
local vel = EntityGetFirstComponentIncludingDisabled(proj, "VelocityComponent")
if not shot or not vel then return end

local x, y = EntityGetTransform(proj)
local vx, vy = ComponentGetValue2(vel, "mVelocity")
if type(vx) ~= "number" or type(vy) ~= "number" then return end

-- Persistent per-projectile flight state stored in a lightweight Lua global table keyed by entity ID
_nh_primary_flight = _nh_primary_flight or {}
local st = _nh_primary_flight[proj]
if not st then
    st = {
        age = 0,
        initLife = math.max(10, tonumber(ComponentGetValue2(shot, "lifetime")) or 46),
        prevBounces = tonumber(ComponentGetValue2(shot, "bounces_left")) or 0,
        hitSet = {},
    }
    _nh_primary_flight[proj] = st
end
st.age = st.age + 1

-- 1) Slot B Ricochet: on bounce, gently steer rebound vector toward nearby enemy (up to 38 deg)!
if slotB == "ballistics_ricochet" then
    local curBounces = tonumber(ComponentGetValue2(shot, "bounces_left")) or 0
    if curBounces < st.prevBounces then
        st.prevBounces = curBounces
        local nvx, nvy, steered = M.steerTowardNearest(x, y, vx, vy, owner, 160, 0.35, math.rad(38))
        if steered then
            vx, vy = nvx, nvy
            ComponentSetValue2(vel, "mVelocity", vx, vy)
        end
        if GameCreateCosmeticParticle then
            GameCreateCosmeticParticle("spark_yellow", x, y, 4, 0, -25, 0, 0.08, 0.16, false, true, false, true, 0, 60)
        end
    end
end

-- 2) Slot B Micro-Homing: gentle 4.5 deg/frame forward-cone guidance (preserves shooting feel!)
if slotB == "ballistics_homing" and st.age >= 2 then
    local nvx, nvy, steered = M.steerTowardNearest(x, y, vx, vy, owner, 140, 0.45, math.rad(4.5))
    if steered then
        vx, vy = nvx, nvy
        ComponentSetValue2(vel, "mVelocity", vx, vy)
    end
end

-- 3) Slot B Split: split into 2 child 40% sub-projectiles at mid-range (~45% lifetime)!
if slotB == "ballistics_split" and not isChild and not splitDone then
    local splitAt = math.max(6, math.floor(st.initLife * 0.45))
    if st.age >= splitAt then
        ComponentSetValue2(meta, "value_bool", true)
        local remLife = math.max(10, tonumber(ComponentGetValue2(shot, "lifetime")) or 20)
        M.spawnSplitChildren(proj, x, y, vx, vy, kind, slotA, isGrenade, owner, dmgEngine, remLife)
        if isGrenade then
            -- Split grenade breaks into 2 sub-grenades cleanly without double-detonating parent!
            _nh_primary_flight[proj] = nil
            ComponentSetValue2(meta, "value_string", "")
            ComponentSetValue2(shot, "on_death_explode", false)
            ComponentSetValue2(shot, "on_lifetime_out_explode", false)
            EntityKill(proj)
            return
        end
    end
end

-- 4) Piercing Slot A payload delivery (ensures pierced enemies also receive AP/Shock/Frost/Fission/Fusion!)
if slotA and slotA ~= "payload_he_frag" and ComponentGetValue2(shot, "penetrate_entities") == true and EntityGetInRadiusWithTag then
    for _, target in ipairs(EntityGetInRadiusWithTag(x, y, 12, "mortal") or {}) do
        if not st.hitSet[target] then
            if M.applySlotAOnHit(target, owner, slotA, dmgEngine, { scale = isChild and 0.55 or 1.0 }) then
                st.hitSet[target] = true
            end
        end
    end
end
