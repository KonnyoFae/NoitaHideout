-- Half-physics settle-and-freeze controller for dropped enemy loot container packs.
-- Runs every 6 frames: once velocity stays near zero for 2 consecutive checks OR
-- after 25 ticks (150 frames / ~2.5s), disables physics/velocity and removes itself
-- so ground packs consume ZERO ongoing physics CPU.
local id = GetUpdatedEntityID()
if not id or id == 0 or not EntityGetIsAlive(id) then return end

local state = EntityGetFirstComponentIncludingDisabled(id, "VariableStorageComponent", "nh_ep_settle")
local vel = EntityGetFirstComponentIncludingDisabled(id, "VelocityComponent", "nh_ep_vel")
local phys = EntityGetFirstComponentIncludingDisabled(id, "SimplePhysicsComponent", "nh_ep_phys")

local ticks = (state and (tonumber(ComponentGetValue2(state, "value_int")) or 0) or 0) + 1
local stable = state and (tonumber(ComponentGetValue2(state, "value_float")) or 0) or 0

if vel then
    local vx, vy = ComponentGetValue2(vel, "mVelocity")
    if math.abs(vx or 0) < 4 and math.abs(vy or 0) < 4 then
        stable = stable + 1
    else
        stable = 0
    end
else
    stable = 2
end

if stable >= 2 or ticks >= 25 then
    if vel then
        ComponentSetValue2(vel, "mVelocity", 0, 0)
        EntitySetComponentIsEnabled(id, vel, false)
    end
    if phys then
        EntitySetComponentIsEnabled(id, phys, false)
    end
    if state then
        EntityRemoveComponent(id, state)
    end
    local selfComp = GetUpdatedComponentID and GetUpdatedComponentID()
    if selfComp and selfComp ~= 0 then
        EntityRemoveComponent(id, selfComp)
    else
        local tick = EntityGetFirstComponentIncludingDisabled(id, "LuaComponent", "nh_ep_settle_tick")
        if tick then EntityRemoveComponent(id, tick) end
    end
elseif state then
    ComponentSetValue2(state, "value_int", ticks)
    ComponentSetValue2(state, "value_float", stable)
end
