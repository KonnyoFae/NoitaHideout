-- Independent Component-VM Damage Interceptor for Mech Chassis Entity.
-- Filters self-damage & allied friendly-fire, then routes real enemy damage into
-- the cross-VM nh_mech_vitals bus on this mech entity and returns (0, 0) so the
-- dummy DamageModelComponent buffer never dies or ragdolls.

local vitals = dofile_once("mods/noita_hideout/files/mech_vitals.lua")

local function isFriendlySource(mechId, responsible)
    if not responsible or responsible == 0 then return false end
    if responsible == mechId then return true end
    if EntityHasTag then
        if EntityHasTag(responsible, "player_unit")
            or EntityHasTag(responsible, "nh_mech_chassis")
            or EntityHasTag(responsible, "nh_ally")
            or EntityHasTag(responsible, "nh_turret")
            or EntityHasTag(responsible, "nh_companion") then
            return true
        end
    end
    return false
end

function damage_about_to_be_received(damage, x, y, responsible, critical)
    local mechId = GetUpdatedEntityID()
    if type(damage) ~= "number" or damage <= 0 then return 0, 0 end
    if isFriendlySource(mechId, responsible) then return 0, 0 end
    vitals.applyDamage(mechId, damage, "chassis")
    return 0, 0
end
