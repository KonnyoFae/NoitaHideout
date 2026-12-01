local root = "mods/noita_hideout/files/experimental/"
local applied, sparks, sounds = {}, {}, {}
local effects = {}
for _, kind in ipairs({"fission", "fusion"}) do
    effects[kind] = function(target, owner, load)
        assert(not applied[target], "one impact applied multiple payloads to target " .. target)
        applied[target] = {kind, owner, load}
    end
end
function dofile_once(path)
    if path == root .. "effects.lua" then return effects end
    assert(path == root .. "area_impact.lua")
    return dofile(path)
end
function GameCreateCosmeticParticle(material, x, y, count, vx, vy, color)
    sparks[#sparks+1] = {material, x, y, color}
end
function GamePlaySound(bank, event, x, y)
    sounds[#sounds+1] = {bank, event, x, y}
end
local owner, direct, adjacent, wallShielded, outside, child = 1, 2, 3, 4, 5, 6
local directHp = 1
local edge = 18
function EntityGetIsAlive() return true end
function EntityGetInRadius() return {owner, direct, adjacent, wallShielded, outside, child} end
function EntityGetRootEntity(id) return id == child and direct or id end
function EntityGetFirstComponent() return 101 end
function ComponentGetValue2(_, key) assert(key == "hp"); return directHp end
function EntityGetFirstHitboxCenter(id)
    return ({[direct]=0, [adjacent]=edge, [wallShielded]=12, [outside]=edge+1})[id], 0
end
function RaytraceSurfaces(_, _, x2) return x2 == 12 end
local impact = dofile(root .. "sniper_impact.lua")
local function check(kind, directLoad, splashLoad, material, radius)
    applied, sparks = {}, {}
    edge = radius or 18
    sounds = {}
    impact(kind, 0, 0, owner, direct)
    local size = kind:find("_rocket_swarm") and "small" or kind:find("_missile") and "mid"
    if size then
        assert(#sounds == 1 and sounds[1][1] == "data/audio/Desktop/projectiles.bank")
        assert(sounds[1][2] == "explosions/magic_rocket_" .. size and sounds[1][3] == 0 and sounds[1][4] == 0)
    else
        assert(#sounds == 0)
    end
    assert(#sparks > 0 and sparks[1][1] == material)
    assert(applied[direct][1] == kind:match("^[^_]+") and applied[direct][2] == owner and applied[direct][3] == directLoad)
    assert(applied[adjacent][3] == splashLoad)
    assert(not applied[owner] and not applied[outside] and not applied[wallShielded] and not applied[child])
end
check("fission", 50, 12.5, "spark_teal")
check("fusion", 150, 37.5, "spark_yellow")
check("fission_rocket_swarm", 60/3, 15/3, "spark_teal", 24)
check("fusion_rocket_swarm", 180/3, 45/3, "spark_yellow", 24)
check("fission_missile", 75, 25, "spark_teal", 32)
check("fusion_missile", 225, 75, "spark_yellow", 32)

-- Fresh gore at the centre of a lethal hit can block the surface ray on its
-- first pixel. Solid terrain between the corpse and a neighbour still wins.
directHp = 0
function RaytraceSurfaces() return true, 0, 0 end
function RaytracePlatforms(_, _, x2) return x2 == 12 end
check("fission", 50, 12.5, "spark_teal")

-- The native wall path must leave direct hits to their hit child and must
-- not turn timeouts, removals in empty air, or unloaded regions into hits.
local frame, lifetime, lastDamaged = 150, 39, -1024
local onWall, loaded = false, true
local surfaceKey = "fission"
function GetUpdatedEntityID() return 90 end
function EntityGetFirstComponentIncludingDisabled(_, kind, tag)
    if kind == "ProjectileComponent" then return 102 end
    if kind == "VariableStorageComponent" and tag == "nh_sniper_family" then return 103 end
end
function ComponentGetValue2(_, key)
    return ({lifetime=lifetime, mLastFrameDamaged=lastDamaged, value_string=surfaceKey, mWhoShot=owner})[key]
end
function GameGetFrameNum() return frame end
function EntityGetTransform() return 0, 0, 0 end
function DoesWorldExistAt() return loaded end
function RaytraceSurfaces(x1, y1, x2)
    if x2 == 3 then return onWall, 1.5, 0 end
    return x2 == 12
end
applied, sparks = {}, {}
dofile(root .. "sniper_surface.lua")
assert(#sparks == 0)
onWall, lifetime = true, 0
dofile(root .. "sniper_surface.lua")
assert(#sparks == 0)
lifetime, lastDamaged = 39, frame
dofile(root .. "sniper_surface.lua")
assert(#sparks == 0)
lastDamaged, loaded = -1024, false
dofile(root .. "sniper_surface.lua")
assert(#sparks == 0)
loaded = true
dofile(root .. "sniper_surface.lua")
assert(#sparks > 0 and applied[direct][3] == 12.5 and applied[adjacent][3] == 12.5)

-- Wall contact plays the impact at the exposed face. Reaching the end of a
-- projectile's lifetime at that same position must stay silent.
surfaceKey, applied, sounds = "fission_rocket_swarm", {}, {}
dofile(root .. "area_surface.lua")
assert(#sounds == 1 and sounds[1][2] == "explosions/magic_rocket_small")
lifetime, sounds = 0, {}
dofile(root .. "area_surface.lua")
assert(#sounds == 0)

-- A saved 0.48 hit child and a current missile child both preserve their native shooter.
local payloadKey, payloadTag = "fusion", "nh_sniper_family"
local function noWall() return false end
RaytraceSurfaces = noWall
function EntityGetParent() return direct end
function EntityGetFirstComponentIncludingDisabled(_, kind, tag)
    if kind == "VariableStorageComponent" and tag == payloadTag then return 103 end
end
function EntityGetComponentIncludingDisabled() return {103,104} end
function ComponentGetValue2(id, key)
    if key == "hp" then return 1 end
    if id == 103 then return key == "name" and "" or payloadKey end
    if id == 104 then return key == "name" and "projectile_who_shot" or owner end
end
applied, sparks = {}, {}
dofile(root .. "sniper_contact.lua")
assert(applied[direct][2] == owner and applied[direct][3] == 150)
payloadKey, payloadTag = "fission_missile", "nh_area_payload"
applied, sparks = {}, {}
dofile(root .. "area_contact.lua")
assert(applied[direct][2] == owner and applied[direct][3] == 75 and applied[adjacent][3] == 25)
print("Experimental area impacts: direct and splash loads, radii, colours, walls, expiry and legacy sniper callbacks passed.")
