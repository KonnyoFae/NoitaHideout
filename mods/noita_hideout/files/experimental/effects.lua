local root = "mods/noita_hideout/files/"
local targets = dofile_once(root .. "field_targets.lua")
local chargeTag = "nh_experimental_fusion_charge"
local hpScale = 25 -- One engine HP is 25 HP on the HUD.
local M = {}

local function damageModel(target, owner, load, neutral)
    if type(load) ~= "number" or not (load > 0 and load < math.huge)
        or not target or target == 0 or not EntityGetIsAlive(target) then return end
    local hasOwner = owner and owner ~= 0 and EntityGetIsAlive(owner)
    if not neutral and not hasOwner then return end
    if not (EntityHasTag(target, "enemy") or targets.livingBody(target))
        or (hasOwner and targets.friendly(owner, target))
        or (neutral and (EntityHasTag(target, "player_unit") or EntityHasTag(target, "nh_reinforcement") or EntityHasTag(target, "nh_companion")))
        or not targets.canAffect(target, ModIsEnabled("quant.ew"))
        or GameGetGameEffectCount(target, "PROTECTION_ALL") > 0 then return end
    local model = EntityGetFirstComponent(target, "DamageModelComponent")
    if model and ComponentGetValue2(model, "hp") > 0 then return model end
end

-- Spend one shared budget, in percentage points, in a stable order. A type
-- that is already neutral, vulnerable, or absorbs damage never consumes it.
local resistances = {
    "projectile", "explosion", "melee", "slice", "fire", "electricity",
    "ice", "drill", "radioactive", "poison", "holy", "physics_hit",
}

function M.fission(target, owner, load, opts)
    local neutral = opts and opts.neutral or false
    local model = damageModel(target, owner, load, neutral)
    if not model then return 0 end
    local stripped = 0
    for _, kind in ipairs(resistances) do
        local old = ComponentObjectGetValue2(model, "damage_multipliers", kind)
        if old and old >= 0 and old < 1 then
            local new = math.min(1, old + (load - stripped) / 100)
            ComponentObjectSetValue2(model, "damage_multipliers", kind, new)
            local actual = ComponentObjectGetValue2(model, "damage_multipliers", kind)
            stripped = stripped + (actual - old) * 100
            if stripped >= load - 0.00001 then break end
        end
    end

    local poison = GameGetGameEffect(target, "POISON")
    if poison and poison ~= 0 then
        local frames = ComponentGetValue2(poison, "frames")
        if frames >= 0 and frames < 180 then ComponentSetValue2(poison, "frames", 180) end
    else
        poison = GetGameEffectLoadTo(target, "POISON", false)
        if poison and poison ~= 0 then ComponentSetValue2(poison, "frames", 180) end
    end
    if stripped > 0 then
        local attacker = owner and owner ~= 0 and EntityGetIsAlive(owner) and owner or 0
        EntityInflictDamage(target, stripped * 2 / hpScale, "DAMAGE_CURSE", "$action_nh_fission_bolt", "NONE", 0, 0, attacker)
    end
    return stripped
end

function M.fusion(target, owner, load, opts)
    local model = damageModel(target, owner, load, opts and opts.neutral)
    if not model then return 0 end
    local capFraction = (opts and opts.capFraction) or 0.25
    local old = ComponentGetValue2(model, "max_hp")
    local remaining = math.max(1 / hpScale, old - math.min(load / hpScale, old * capFraction))
    if remaining >= old then return 0 end
    ComponentSetValue2(model, "max_hp", remaining)
    remaining = ComponentGetValue2(model, "max_hp")
    local held = old - remaining
    if held <= 0 then return 0 end

    local charge = EntityGetFirstComponentIncludingDisabled(target, "VariableStorageComponent", chargeTag)
    if not charge then
        charge = EntityAddComponent2(target, "VariableStorageComponent", {
            _tags = chargeTag, name = chargeTag, value_int = owner, value_float = 0,
        })
        local timer = charge and EntityAddComponent2(target, "LuaComponent", {
            _tags = chargeTag, execute_every_n_frame = 120,
            script_source_file = root .. "experimental/fusion_expire.lua",
            script_death = root .. "experimental/fusion_death.lua",
        })
        if not timer then
            if charge then EntityRemoveComponent(target, charge) end
            ComponentSetValue2(model, "max_hp", old)
            return 0
        end
        ComponentSetValue2(timer, "mNextExecutionTime", GameGetFrameNum() + 120)
    end
    ComponentSetValue2(charge, "value_float", ComponentGetValue2(charge, "value_float") + held)
    if ComponentGetValue2(model, "hp") > remaining then ComponentSetValue2(model, "hp", remaining) end
    local x, y = EntityGetTransform(target)
    GameCreateParticle("spark", x, y, 7, 0, -35, true, true)
    return held * hpScale
end

function M.detonate(target, died)
    local charge = EntityGetFirstComponentIncludingDisabled(target, "VariableStorageComponent", chargeTag)
    if not charge or not targets.canAffect(target, ModIsEnabled("quant.ew")) then return end
    local held = ComponentGetValue2(charge, "value_float")
    if held <= 0 then return end
    local owner = ComponentGetValue2(charge, "value_int")
    ComponentSetValue2(charge, "value_float", 0)
    EntityRemoveComponent(target, charge)
    local timer = EntityGetFirstComponentIncludingDisabled(target, "LuaComponent", chargeTag)
    if timer then EntityRemoveComponent(target, timer) end

    -- Restore only the capacity that this mark removed. Existing wounds and
    -- any other changes to maximum HP still apply after the blast.
    local model = EntityGetFirstComponent(target, "DamageModelComponent")
    if not died and model and ComponentGetValue2(model, "hp") > 0 then
        ComponentSetValue2(model, "max_hp", ComponentGetValue2(model, "max_hp") + held)
    end
    local x, y = EntityGetTransform(target)
    local blast = EntityLoad(root .. "experimental/fusion_blast.xml", x, y)
    if not blast or blast == 0 then return end
    local projectile = EntityGetFirstComponent(blast, "ProjectileComponent")
    ComponentObjectSetValue2(projectile, "config_explosion", "damage", held)
    if owner ~= 0 and EntityGetIsAlive(owner) then
        GameShootProjectile(owner, x, y, x + 1, y, blast, false)
    end
end

return M
