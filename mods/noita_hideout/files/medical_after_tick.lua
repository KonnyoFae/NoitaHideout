-- Post-treatment medical recovery / post-op stabilization tick (1 Hz).
-- Restores gentle HP each second; surgery stabilization ward also clears newly reapplied harmful effects.
local entity = GetUpdatedEntityID()
local owner = EntityGetParent(entity)
local cfg = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_med_after")
if not owner or owner == 0 or not cfg then EntityKill(entity); return end

local left = (ComponentGetValue2(cfg, "value_int") or 0) - 1
local spec = ComponentGetValue2(cfg, "value_string") or "0.30:0"
local rateStr, wardStr = spec:match("^([^:]+):(%d+)$")
local healRate = tonumber(rateStr) or 0.30
local cleanseWard = (tonumber(wardStr) or 0) > 0

if healRate > 0 then
    local model = EntityGetFirstComponentIncludingDisabled(owner, "DamageModelComponent")
    if model then
        local hp = ComponentGetValue2(model, "hp")
        local maxHp = ComponentGetValue2(model, "max_hp")
        if hp and maxHp and hp > 0 and hp < maxHp then
            ComponentSetValue2(model, "hp", math.min(maxHp, hp + maxHp * healRate / 100))
        end
    end
end

if cleanseWard then
    local cleanse = NHSurgeryCleanse or dofile_once("mods/noita_hideout/files/surgery_cleanse.lua")
    if cleanse and cleanse.cleanse then
        cleanse.cleanse(owner)
    end
end

if GameCreateCosmeticParticle and left > 0 and left % 2 == 0 then
    local x, y = EntityGetTransform(owner)
    if x and y then
        GameCreateCosmeticParticle(cleanseWard and "spark_teal" or "spark_green", x, y - 5, 1, 0, -18, 0,
            0.18, 0.32, false, true, false, false, 0, -10)
    end
end

if left <= 0 then
    EntityKill(entity)
else
    ComponentSetValue2(cfg, "value_int", left)
end
