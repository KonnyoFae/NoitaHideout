-- Generic execute_on_removed shrapnel hook for non-bombardment explosive projectiles.
-- Reads the last VariableStorageComponent tagged "nh_shrapnel" so child XMLs inheriting via
-- <Base> naturally override parent parameters. Bombardment projectiles carrying nh_strike_mastery
-- are skipped here because strike_impact.lua settles their blast and shrapnel together.
local root="mods/noita_hideout/files/"
local entity=GetUpdatedEntityID()
local shot=EntityGetFirstComponentIncludingDisabled(entity,"ProjectileComponent")
-- Rollback guard: cancelled projectiles strip ProjectileComponent before EntityKill.
if not shot then return end
if EntityGetFirstComponentIncludingDisabled(entity,"VariableStorageComponent","nh_strike_mastery") then return end

local life=ComponentGetValue2(shot,"lifetime")
local onTimeout=ComponentGetValue2(shot,"on_lifetime_out_explode")
if life and life<=0 and not onTimeout then return end

local cfg
if EntityGetComponentIncludingDisabled then
    local list=EntityGetComponentIncludingDisabled(entity,"VariableStorageComponent","nh_shrapnel")
    if list and #list>0 then cfg=list[#list] end
end
if not cfg then
    cfg=EntityGetFirstComponentIncludingDisabled(entity,"VariableStorageComponent","nh_shrapnel")
end
if not cfg then return end

local radius=ComponentGetValue2(cfg,"value_int")
local damage=ComponentGetValue2(cfg,"value_float")
if not radius or radius<=0 or not damage or damage<=0 then return end

local x,y=EntityGetTransform(entity)
if not x or not y then return end

local profile=ComponentGetValue2(cfg,"name")
local msg=ComponentGetValue2(cfg,"value_string")
local masteryEffects=dofile_once(root.."mastery_effects.lua")
local shrapnel=dofile_once(root.."shrapnel.lua")
shrapnel.detonate({
    x=x,y=y,
    owner=ComponentGetValue2(shot,"mWhoShot"),
    radius=radius,
    damage=damage,
    profile=profile and profile~="" and profile or "he",
    enemyFactor=masteryEffects.read(entity),
    selfFactor=0,
    message=msg and msg~="" and msg or "$nh_hideout_shrapnel",
})
