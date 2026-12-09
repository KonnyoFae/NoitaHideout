-- Support weapon tandem mini-nuke impact dispatcher.
-- Scales with Support weapon mastery; 0 direct/thermal self-damage; spawns 10s fission contamination cloud.
local root = "mods/noita_hideout/files/"
local entity = GetUpdatedEntityID()
local shot = EntityGetFirstComponentIncludingDisabled(entity, "ProjectileComponent")
-- Rolled-back shot removes ProjectileComponent before EntityKill.
if not shot then return end

local x, y = EntityGetTransform(entity)
if not x or not DoesWorldExistAt(math.floor(x) - 1, math.floor(y) - 1, math.ceil(x) + 1, math.ceil(y) + 1) then return end

local masteryEffects = dofile_once(root .. "mastery_effects.lua")
local factor = masteryEffects.read(entity)
local payloads = dofile_once(root .. "strike_payloads.lua")
local payload = payloads.mini_nuke
if not payload or not payload.nuke then return end

local owner = ComponentGetValue2(shot, "mWhoShot")
local nukeImpact = dofile_once(root .. "nuke_impact.lua")
nukeImpact.detonate(x, y, owner, payload.nuke, factor)
