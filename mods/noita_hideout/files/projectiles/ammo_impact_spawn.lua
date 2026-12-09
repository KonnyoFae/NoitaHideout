-- Spawns a firearm's impact core payload (blast/fire/frost/shock/toxin/plasma)
-- when a pure-Lua tactical projectile expires or impacts terrain/entities.
local entity = GetUpdatedEntityID()
if not entity or entity == 0 then return end
local storage = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_ammo_impact")
if not storage then return end

local impactPath = ComponentGetValue2(storage, "value_string")
if not impactPath or impactPath == "" then return end

local shooter = ComponentGetValue2(storage, "value_int")
local herd = ComponentGetValue2(storage, "value_float")
local dirStr = ComponentGetValue2(storage, "name") or ""
local dx, dy = dirStr:match("^([^,]+),([^,]+)$")
dx, dy = tonumber(dx) or 1, tonumber(dy) or 0

local x, y = EntityGetTransform(entity)
local impact = EntityLoad(impactPath, x, y)
if not impact or impact == 0 then return end

local shot = EntityGetFirstComponentIncludingDisabled(impact, "ProjectileComponent")
if shooter and shooter ~= 0 and EntityGetIsAlive(shooter) then
    GameShootProjectile(shooter, x, y, x + dx * 24, y + dy * 24, impact)
    if shot then
        ComponentSetValue2(shot, "mWhoShot", shooter)
        ComponentSetValue2(shot, "mShooterHerdId", herd)
    end
elseif shot then
    ComponentSetValue2(shot, "mShooterHerdId", herd)
end
EntitySetTransform(impact, x, y, math.atan2(dy, dx), 1, 1)
