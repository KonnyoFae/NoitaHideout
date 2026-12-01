local entity = GetUpdatedEntityID()
local shot = EntityGetFirstComponentIncludingDisabled(entity, "ProjectileComponent")
if not shot or ComponentGetValue2(shot, "lifetime") <= 0
    or ComponentGetValue2(shot, "mLastFrameDamaged") == GameGetFrameNum() then return end
local x, y, angle = EntityGetTransform(entity)
if not x or not DoesWorldExistAt(math.floor(x)-3, math.floor(y)-3, math.ceil(x)+3, math.ceil(y)+3) then return end
local dx, dy = math.cos(angle), math.sin(angle)
local wall, wx, wy = RaytraceSurfaces(x-dx*3, y-dy*3, x+dx*3, y+dy*3)
if not wall then return end
-- The surface ray ends in solid material. Step back along the incoming path
-- so line-of-sight checks can reach neighbours on the exposed side.
local payload = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_area_payload")
    or EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_sniper_family")
local impact = dofile_once("mods/noita_hideout/files/experimental/area_impact.lua")
impact(ComponentGetValue2(payload, "value_string"), wx-dx*1.5, wy-dy*1.5, ComponentGetValue2(shot, "mWhoShot"))
