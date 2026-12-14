-- On-removed impact hook for Primary Weapon shots & Underbarrel Micro-Grenades.
local proj = GetUpdatedEntityID()
if not proj or proj == 0 then return end
local hitSet = nil
if _nh_primary_flight and _nh_primary_flight[proj] then
    hitSet = _nh_primary_flight[proj].hitSet
    _nh_primary_flight[proj] = nil
end
local M = NHPrimaryModules or dofile_once("mods/noita_hideout/files/primary_modules.lua")
M.onProjectileImpact(proj, hitSet)
