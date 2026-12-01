local root = "mods/noita_hideout/files/experimental/"
local entities, bursts, damages = {}, {}, {}
local frame, updated, failTimer = 100, 0, false
local modules = {}
function dofile_once(path)
    if not modules[path] then modules[path] = dofile(path) or true end
    return modules[path]
end
local function entity(tags)
    local id = #entities + 1
    entities[id] = {tags = tags or {}, components = {}, effects = {}, x = id * 3, y = id * -5}
    return id
end
function EntityGetIsAlive(e) return entities[e] and not entities[e].dead end
function EntityHasTag(e, tag) return entities[e].tags[tag] end
function EntityGetRootEntity(e) return e end
function EntityGetHerdRelationSafe(owner, target) return entities[target].relation or 0 end
function EntityGetTransform(e) return entities[e].x, entities[e].y end
function GameGetGameEffectCount(e, effect) return entities[e].effects[effect] and 1 or 0 end
function GameGetGameEffect(e, effect) return entities[e].effects[effect] or 0 end
function GetGameEffectLoadTo(e, effect, forceNew)
    assert(not forceNew and not entities[e].effects[effect])
    local c = {frames = 600}
    entities[e].effects[effect] = c
    return c
end
function ModIsEnabled() return false end
function GameGetFrameNum() return frame end
function GetUpdatedEntityID() return updated end
function EntityAddComponent2(e, kind, data)
    if failTimer and kind == "LuaComponent" then return end
    data.kind = kind
    table.insert(entities[e].components, data)
    return data
end
function EntityGetFirstComponentIncludingDisabled(e, kind, tag)
    for _, c in ipairs(entities[e].components) do
        if c.kind == kind and (not tag or c._tags == tag) then return c end
    end
end
EntityGetFirstComponent = EntityGetFirstComponentIncludingDisabled
function EntityRemoveComponent(e, c)
    for i, current in ipairs(entities[e].components) do
        if c == current then table.remove(entities[e].components, i) return end
    end
end
function ComponentGetValue2(c, k) return c[k] end
function ComponentSetValue2(c, k, v) c[k] = v end
function ComponentObjectGetValue2(c, group, k) return c[group][k] end
function ComponentObjectSetValue2(c, group, k, v) c[group][k] = v end
function EntityInflictDamage(e, amount, kind, name, ragdoll, vx, vy, owner)
    table.insert(damages, {target = e, amount = amount, kind = kind, owner = owner})
end
function GameCreateParticle() end
function EntityLoad(path, x, y)
    assert(path == root .. "fusion_blast.xml")
    local e = entity()
    local c = EntityAddComponent2(e, "ProjectileComponent", {config_explosion = {}})
    table.insert(bursts, {entity = e, x = x, y = y, projectile = c})
    return e
end
function GameShootProjectile(owner, x, y, tx, ty, blast, notify)
    assert(bursts[#bursts].entity == blast and not notify)
    bursts[#bursts].owner = owner
end
local function mob(hp, maximum)
    local e = entity({enemy = true})
    local c = EntityAddComponent2(e, "DamageModelComponent", {hp = hp, max_hp = maximum, damage_multipliers = {}})
    return e, c
end
local function close(a, b) assert(math.abs(a - b) < 0.00001, tostring(a) .. " != " .. tostring(b)) end
local function timer(e) return EntityGetFirstComponent(e, "LuaComponent", "nh_experimental_fusion_charge") end
local effects = dofile_once(root .. "effects.lua")
local player = entity({player_unit = true})
local creature, dm = mob(12, 12)
dm.damage_multipliers = {projectile = 0.9, explosion = 0.5, melee = -0.5, fire = 1.5}
close(effects.fission(creature, player, 25), 25)
close(dm.damage_multipliers.projectile, 1)
close(dm.damage_multipliers.explosion, 0.65)
assert(dm.damage_multipliers.melee == -0.5 and dm.damage_multipliers.fire == 1.5)
assert(#damages == 1 and damages[1].owner == player and damages[1].kind == "DAMAGE_CURSE")
close(damages[1].amount, 2)
local poison = GameGetGameEffect(creature, "POISON")
assert(poison.frames == 180)
poison.frames = 80
close(effects.fission(creature, player, 100), 35)
close(damages[2].amount, 2.8)
assert(poison.frames == 180)
for _, frames in ipairs({-1, 500}) do
    poison.frames = frames
    assert(effects.fission(creature, player, 25) == 0 and poison.frames == frames and #damages == 2)
end
dm.damage_multipliers.ice = 0
close(effects.fission(creature, player, 25), 25)
close(dm.damage_multipliers.ice, 0.25)

for _, tag in ipairs({"player_unit", "noita_hideout_companion", "ew_client"}) do
    local target, model = mob(10, 10)
    entities[target].tags[tag] = true
    assert(effects.fission(target, player, 25) == 0 and not entities[target].effects.POISON)
    assert(effects.fusion(target, player, 75) == 0 and model.max_hp == 10)
end
local protected, protectedModel = mob(10, 10)
entities[protected].effects.PROTECTION_ALL = {}
assert(effects.fusion(protected, player, 75) == 0 and protectedModel.max_hp == 10)
assert(effects.fission(protected, player, 25) == 0 and not entities[protected].effects.POISON)
assert(effects.fusion(creature, player, -1) == 0 and effects.fission(creature, player, 0/0) == 0)

-- First hit clamps current HP. Another caster adds to this charge without
-- moving its deadline or changing credit. A separate max-HP buff survives.
close(effects.fusion(creature, player, 75), 75)
assert(dm.max_hp == 9 and dm.hp == 9)
local hook = timer(creature)
assert(hook.mNextExecutionTime == 220)
frame = 180
dm.hp = 4
local otherPlayer = entity({player_unit = true})
close(effects.fusion(creature, otherPlayer, 75), 56.25)
assert(dm.max_hp == 6.75 and dm.hp == 4 and timer(creature) == hook and hook.mNextExecutionTime == 220)
dm.max_hp = dm.max_hp + 2
frame, updated = 220, creature
dofile(hook.script_source_file)
assert(dm.max_hp == 14 and dm.hp == 4 and not timer(creature))
assert(#bursts == 1 and bursts[1].owner == player)
close(bursts[1].projectile.config_explosion.damage, 5.25)
assert(bursts[1].x == entities[creature].x and bursts[1].y == entities[creature].y)
dofile(hook.script_death)
death()
assert(#bursts == 1)

local dying, dyingModel = mob(1, 8)
close(effects.fusion(dying, player, 25), 25)
local deathHook = timer(dying)
updated, dyingModel.hp = dying, 0
dofile(deathHook.script_death)
death()
dofile(deathHook.script_source_file)
assert(#bursts == 2 and dyingModel.max_hp == 7 and dyingModel.hp == 0 and not timer(dying))
close(bursts[2].projectile.config_explosion.damage, 1)

local tiny, tinyModel = mob(0.05, 0.05)
close(effects.fusion(tiny, player, 1000), 0.25)
close(tinyModel.hp, 1 / 25)
assert(effects.fusion(tiny, player, 1000) == 0)
failTimer = true
assert(effects.fusion(creature, player, 75) == 0 and dm.max_hp == 14 and dm.hp == 4)
assert(not EntityGetFirstComponent(creature, "VariableStorageComponent", "nh_experimental_fusion_charge"))
