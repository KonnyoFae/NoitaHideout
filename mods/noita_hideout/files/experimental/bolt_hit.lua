-- LOAD_CHILD_ENTITY creates a separate child per hit and records its actual shooter.
local hit = GetUpdatedEntityID()
local target = EntityGetParent(hit)
local load = EntityGetFirstComponentIncludingDisabled(hit, "VariableStorageComponent", "nh_experimental_load")
if target ~= 0 and load then
    for _, component in ipairs(EntityGetComponentIncludingDisabled(hit, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(component, "name") == "projectile_who_shot" then
            local effects = dofile_once("mods/noita_hideout/files/experimental/effects.lua")
            local apply = effects[ComponentGetValue2(load, "name")]
            apply(target, ComponentGetValue2(component, "value_int"), ComponentGetValue2(load, "value_float"))
            break
        end
    end
end
EntityKill(hit)
