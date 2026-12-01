local hit = GetUpdatedEntityID()
local target = EntityGetParent(hit)
if target == 0 then return end
-- The one-frame child is removed early when the native direct hit kills the
-- target. Both removal paths retain the parent and the native shooter field.
local payload = EntityGetFirstComponentIncludingDisabled(hit, "VariableStorageComponent", "nh_area_payload")
    or EntityGetFirstComponentIncludingDisabled(hit, "VariableStorageComponent", "nh_sniper_family")
for _, component in ipairs(EntityGetComponentIncludingDisabled(hit, "VariableStorageComponent") or {}) do
    if ComponentGetValue2(component, "name") == "projectile_who_shot" then
        local x, y = EntityGetFirstHitboxCenter(target)
        if not x then x, y = EntityGetTransform(hit) end
        if not x or not y then return end
        local impact = dofile_once("mods/noita_hideout/files/experimental/area_impact.lua")
        impact(ComponentGetValue2(payload, "value_string"), x, y, ComponentGetValue2(component, "value_int"), target)
        return
    end
end
