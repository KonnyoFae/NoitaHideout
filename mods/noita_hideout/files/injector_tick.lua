-- Unified 4 Hz tick & execute_on_removed cleanup for all 14 reworked injectors.
-- Keeps reversible platforming speed scaling (Iron Flesh / Haste / Quick Heal / Camo escape)
-- and temporary +25% MaxHP bonus (Cellular Overdrive) 100% algebraically safe across save/reload/death.
local entity = GetUpdatedEntityID()
local player = EntityGetParent(entity)
local cfg = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_inj_state")
if not cfg then
    if EntityGetIsAlive(entity) then EntityKill(entity) end
    return
end

local subtype = ComponentGetValue2(cfg, "name") or ""
local left = ComponentGetValue2(cfg, "value_int") or 0
local primary = ComponentGetValue2(cfg, "value_float") or 0
local secondary = ComponentGetValue2(cfg, "value_string") or ""
local alive = player and player ~= 0 and EntityGetIsAlive(player)

-- === Safe Reversible Tagged Platforming Scaling ===
local function releaseScale(target, recTag, platTag)
    if not target or target == 0 or not EntityGetIsAlive(target) then return end
    local rec = EntityGetFirstComponentIncludingDisabled(target, "VariableStorageComponent", recTag)
    if rec then
        local spec = ComponentGetValue2(rec, "value_string") or ""
        for _, plat in ipairs(EntityGetComponentIncludingDisabled(target, "CharacterPlatformingComponent", platTag) or {}) do
            for pair in spec:gmatch("[^,]+") do
                local field, fStr = pair:match("^([^=]+)=([%d%.]+)$")
                local factor = tonumber(fStr)
                if field and factor and factor > 0.001 then
                    local cur = ComponentGetValue2(plat, field)
                    if type(cur) == "number" then
                        ComponentSetValue2(plat, field, cur / factor)
                    end
                end
            end
            if ComponentRemoveTag then ComponentRemoveTag(plat, platTag) end
        end
        if EntityRemoveComponent then EntityRemoveComponent(target, rec) end
    end
    if EntityRemoveTag then EntityRemoveTag(target, recTag) end
end

local function applyScale(target, recTag, platTag, fieldMap)
    if not target or target == 0 or not EntityGetIsAlive(target) then return end
    local plat = EntityGetFirstComponentIncludingDisabled(target, "CharacterPlatformingComponent")
    if not plat then releaseScale(target, recTag, platTag); return end
    local parts = {}
    for field, factor in pairs(fieldMap) do
        if type(ComponentGetValue2(plat, field)) == "number" then
            parts[#parts + 1] = field .. "=" .. string.format("%.4f", factor)
        end
    end
    table.sort(parts)
    if #parts == 0 then return end
    local encoded = table.concat(parts, ",")
    local rec = EntityGetFirstComponentIncludingDisabled(target, "VariableStorageComponent", recTag)
    if rec then
        local tagged = ComponentHasTag and ComponentHasTag(plat, platTag)
        if tagged and ComponentGetValue2(rec, "value_string") == encoded then return end
        releaseScale(target, recTag, platTag)
    end
    local created = EntityAddComponent2 and EntityAddComponent2(target, "VariableStorageComponent", {
        _tags = recTag, value_string = encoded,
    })
    if not created or created == 0 then return end
    for field, factor in pairs(fieldMap) do
        local cur = ComponentGetValue2(plat, field)
        if type(cur) == "number" then ComponentSetValue2(plat, field, cur * factor) end
    end
    if ComponentAddTag then ComponentAddTag(plat, platTag) end
    if EntityAddTag then EntityAddTag(target, recTag) end
end

local function clearSlowEffects(target)
    if not target or target == 0 then return end
    local getComp = EntityGetComponent or EntityGetComponentIncludingDisabled
    if not getComp then return end
    local function expire(e)
        for _, ge in ipairs(getComp(e, "GameEffectComponent") or {}) do
            local eff = ComponentGetValue2(ge, "effect")
            if (eff == "MOVEMENT_SLOWER" or eff == "MOVEMENT_SLOWER_2X" or eff == "SLIMY")
                and (ComponentGetValue2(ge, "frames") or 0) > 1 then
                ComponentSetValue2(ge, "frames", 1)
            end
        end
    end
    expire(target)
    for _, ch in ipairs(EntityGetAllChildren(target) or {}) do
        if not EntityGetFirstComponentIncludingDisabled(ch, "ItemComponent")
            and not EntityGetFirstComponentIncludingDisabled(ch, "DamageModelComponent") then
            expire(ch)
        end
    end
end

local function clearPoisonEffects(target)
    if not target or target == 0 or not GameGetGameEffectCount or GameGetGameEffectCount(target, "POISON") == 0 then return end
    local getComp = EntityGetComponent or EntityGetComponentIncludingDisabled
    if not getComp then return end
    local function expire(e)
        for _, ge in ipairs(getComp(e, "GameEffectComponent") or {}) do
            if ComponentGetValue2(ge, "effect") == "POISON" and (ComponentGetValue2(ge, "frames") or 0) > 1 then
                ComponentSetValue2(ge, "frames", 1)
            end
        end
    end
    expire(target)
    for _, ch in ipairs(EntityGetAllChildren(target) or {}) do
        if not EntityGetFirstComponentIncludingDisabled(ch, "ItemComponent")
            and not EntityGetFirstComponentIncludingDisabled(ch, "DamageModelComponent") then
            expire(ch)
        end
    end
end

local function cleanup(target)
    if not target or target == 0 or not EntityGetIsAlive(target) then return end
    if subtype == "shield" then
        releaseScale(target, "nh_iron_flesh_rec", "nh_iron_flesh_plat")
    elseif subtype == "haste" then
        releaseScale(target, "nh_inj_haste_rec", "nh_inj_haste_plat")
    elseif subtype == "quick_heal" then
        releaseScale(target, "nh_inj_quick_rec", "nh_inj_quick_plat")
    elseif subtype == "invisible" then
        releaseScale(target, "nh_inj_camo_rec", "nh_inj_camo_plat")
    elseif subtype == "rage" then
        releaseScale(target, "nh_inj_rage_rec", "nh_inj_rage_plat")
    elseif subtype == "healing_2" then
        local bonus = ComponentGetValue2(cfg, "value_float") or 0
        if bonus > 0 then
            ComponentSetValue2(cfg, "value_float", 0)
            local dm = EntityGetFirstComponentIncludingDisabled(target, "DamageModelComponent")
            if dm then
                local curMax = ComponentGetValue2(dm, "max_hp") or 4
                local curHp = ComponentGetValue2(dm, "hp") or 0
                local newMax = math.max(1 / 25, curMax - bonus)
                ComponentSetValue2(dm, "max_hp", newMax)
                if curHp > newMax then
                    ComponentSetValue2(dm, "hp", math.max(curHp > 0 and (1 / 25) or 0, newMax))
                end
            end
        end
    end
end

-- Handle execute_on_removed cleanly (when killed externally, expired, or consumed by Extra Life)
if not EntityGetIsAlive(entity) or not alive then
    if alive then cleanup(player) end
    if EntityGetIsAlive(entity) then EntityKill(entity) end
    return
end

-- Advance timer by 15 frames (0.25s per tick)
left = left - 15
if left <= 0 then
    cleanup(player)
    EntityKill(entity)
    return
end
ComponentSetValue2(cfg, "value_int", left)

local function healFraction(frac)
    local dm = EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
    if not dm then return end
    local hp = ComponentGetValue2(dm, "hp") or 0
    local maxHp = ComponentGetValue2(dm, "max_hp") or 0
    if hp > 0 and hp < maxHp then
        ComponentSetValue2(dm, "hp", math.min(maxHp, hp + maxHp * frac))
    end
end

-- === Subtype-Specific 4Hz Active Mechanics ===
if subtype == "quick_heal" then
    local burstTicks = tonumber(secondary) or 0
    if burstTicks > 0 then
        healFraction(0.011) -- 20 ticks * 1.1% = +22% HP over 5s (+18% instant = +40% total)
        ComponentSetValue2(cfg, "value_string", tostring(burstTicks - 1))
    end
    applyScale(player, "nh_inj_quick_rec", "nh_inj_quick_plat", {
        run_velocity = 1.10, velocity_min_x = 1.10, velocity_max_x = 1.10, fly_velocity_x = 1.08,
    })
elseif subtype == "healing" then
    healFraction(0.0020) -- 0.8%/sec steady regeneration
    clearSlowEffects(player)
elseif subtype == "healing_2" then
    healFraction(0.00375) -- 1.5%/sec high-output cellular regeneration
elseif subtype == "haste" then
    applyScale(player, "nh_inj_haste_rec", "nh_inj_haste_plat", {
        run_velocity = 1.16, velocity_min_x = 1.16, velocity_max_x = 1.16, fly_velocity_x = 1.14, jump_velocity_y = 1.10,
    })
    clearSlowEffects(player)
elseif subtype == "lightning" then
    -- Thruster Overdrive: +12% max jetpack fuel/sec passive recovery (+dash/sprint bonuses in tactical_mobility.lua)
    local motion = EntityGetFirstComponentIncludingDisabled(player, "CharacterDataComponent")
    if motion then
        local fuel = tonumber(ComponentGetValue2(motion, "mFlyingTimeLeft")) or 0
        local maxFuel = tonumber(ComponentGetValue2(motion, "fly_time_max")) or 3.0
        if maxFuel > 0 and fuel < maxFuel then
            ComponentSetValue2(motion, "mFlyingTimeLeft", math.min(maxFuel, fuel + maxFuel * 0.03))
        end
    end
elseif subtype == "poison" then
    clearPoisonEffects(player)
elseif subtype == "shield" then
    -- Dark Souls Iron Flesh: heavy -45% speed in exchange for massive 65% DR (applied in shield_damage.lua)
    applyScale(player, "nh_iron_flesh_rec", "nh_iron_flesh_plat", {
        run_velocity = 0.55, velocity_min_x = 0.55, velocity_max_x = 0.55, fly_velocity_x = 0.55,
    })
elseif subtype == "invisible" then
    local stateStr, burstStr = secondary:match("^([^:]+):?(%d*)$")
    local burstTicks = tonumber(burstStr) or 0
    local isInvis = GameGetGameEffectCount and GameGetGameEffectCount(player, "INVISIBILITY") > 0
    if stateStr == "armed" and not isInvis then
        -- Invisibility broken! Trigger 3s (12 ticks) emergency escape burst!
        burstTicks = 12
        ComponentSetValue2(cfg, "value_string", "burst:12")
    elseif burstTicks > 0 then
        burstTicks = burstTicks - 1
        ComponentSetValue2(cfg, "value_string", "burst:" .. tostring(burstTicks))
    end
    if burstTicks > 0 then
        applyScale(player, "nh_inj_camo_rec", "nh_inj_camo_plat", {
            run_velocity = 1.35, velocity_min_x = 1.35, velocity_max_x = 1.35, fly_velocity_x = 1.25,
        })
    else
        applyScale(player, "nh_inj_camo_rec", "nh_inj_camo_plat", {
            run_velocity = 1.10, velocity_min_x = 1.10, velocity_max_x = 1.10, fly_velocity_x = 1.08,
        })
    end
elseif subtype == "rage" then
    applyScale(player, "nh_inj_rage_rec", "nh_inj_rage_plat", {
        run_velocity = 1.12, velocity_min_x = 1.12, velocity_max_x = 1.12, fly_velocity_x = 1.10,
    })
end

-- Low-density ambient aura cosmetic spark (every ~0.75s, never clutters vision)
if GameCreateCosmeticParticle and (left % 45 == 0) then
    local x, y = EntityGetTransform(player)
    if x and y then
        local mat = (subtype == "quick_heal" or subtype == "rage") and "spark_red"
            or (subtype == "healing" or subtype == "healing_2" or subtype == "poison") and "spark_green"
            or (subtype == "fire" or subtype == "lightning") and "spark_blue"
            or (subtype == "frost" or subtype == "invisible") and "spark_purple"
            or (subtype == "shield") and "spark_white"
            or "spark_yellow"
        GameCreateCosmeticParticle(mat, x + ((left % 3) - 1) * 3, y - 5, 1, 0, -16, 0,
            0.16, 0.28, false, true, false, false, 0, -8)
    end
end
