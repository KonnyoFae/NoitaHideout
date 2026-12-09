-- Tests modular fission contamination zones, Tier 1/2/3 shield protection & bypass,
-- surgery exposure cleansing, 3-layer nuclear detonation (blast/LOS thermal/through-wall rad),
-- rising fireball spawn, Bombardment/Intel nuke migration, and tandem 3-shot mini-nuke launcher.
local loadedModules = {}
function dofile_once(path)
    if loadedModules[path] == nil then loadedModules[path] = {dofile(path)} end
    return unpack(loadedModules[path])
end
function MagicNumbersGetValue() return "25" end

local frame = 100
local entities = {}
local nextId = 5000
local damages = {}
local sounds = {}
local particles = {}
local shakes = {}
local rayBlocked = {}

local function makeEntity(id, x, y, tags, name)
    local tagSet = {}
    for t in (tags or ""):gmatch("[^,]+") do tagSet[t] = true end
    local e = {
        id = id, alive = true, x = x or 0, y = y or 0, rot = 0, name = name or "",
        tags = tagSet, components = {}, children = {}, parent = nil, effects = {},
    }
    entities[id] = e
    return e
end

local function addComp(e, ctype, fields)
    local comp = {_type = ctype, _enabled = true, _tags = {}}
    for k, v in pairs(fields or {}) do
        if k == "_tags" then
            for t in v:gmatch("[^,]+") do comp._tags[t] = true end
        else
            comp[k] = v
        end
    end
    e.components[#e.components + 1] = comp
    return comp
end

function GameGetFrameNum() return frame end
function ModIsEnabled() return false end
function GlobalsGetValue(k, d) return d or "" end
function GlobalsSetValue() end
function EntityGetIsAlive(id) return entities[id] ~= nil and entities[id].alive end
function EntityKill(id) if entities[id] then entities[id].alive = false end end
function EntityGetTransform(id) local e = entities[id]; return e.x, e.y, e.rot or 0, 1, 1 end
function EntitySetTransform(id, x, y, rot) local e = entities[id]; e.x, e.y, e.rot = x, y, rot or 0 end
function EntityGetFirstHitboxCenter(id) local e = entities[id]; return e.x, e.y end
function EntityGetName(id) return entities[id] and entities[id].name or "" end
function EntityGetRootEntity(id) local e = entities[id]; return (e and e.parent) or id end
function EntityGetAllChildren(id, tag)
    local out = {}
    local e = entities[id]
    if not e then return out end
    for _, cid in ipairs(e.children) do
        local c = entities[cid]
        if c and c.alive and (not tag or c.tags[tag]) then out[#out + 1] = cid end
    end
    return out
end
function EntityAddChild(p, c)
    entities[p].children[#entities[p].children + 1] = c
    entities[c].parent = p
end
function EntityRemoveFromParent(c)
    local p = entities[c] and entities[c].parent
    if p and entities[p] then
        for i, cid in ipairs(entities[p].children) do
            if cid == c then table.remove(entities[p].children, i); break end
        end
    end
    if entities[c] then entities[c].parent = nil end
end
function EntityHasTag(id, tag) return entities[id] ~= nil and entities[id].tags[tag] == true end
function EntityAddTag(id, tag) if entities[id] then entities[id].tags[tag] = true end end
function EntityRemoveTag(id, tag) if entities[id] then entities[id].tags[tag] = nil end end
function EntityGetTags(id)
    local out = {}
    for t in pairs(entities[id] and entities[id].tags or {}) do out[#out + 1] = t end
    return table.concat(out, ",")
end
function EntityGetWithTag(tag)
    local out = {}
    for id, e in pairs(entities) do
        if e.alive and e.tags[tag] then out[#out + 1] = id end
    end
    table.sort(out)
    return out
end
function EntityGetInRadiusWithTag(x, y, r, tag)
    local out = {}
    for id, e in pairs(entities) do
        if e.alive and e.tags[tag] then
            local dx, dy = e.x - x, e.y - y
            if dx * dx + dy * dy <= r * r then out[#out + 1] = id end
        end
    end
    table.sort(out)
    return out
end
function EntityGetFirstComponentIncludingDisabled(id, ctype, tag)
    local e = entities[id]
    if not e then return nil end
    for _, c in ipairs(e.components) do
        if c._type == ctype and (not tag or c._tags[tag]) then return c end
    end
end
EntityGetFirstComponent = EntityGetFirstComponentIncludingDisabled
function EntityGetComponentIncludingDisabled(id, ctype, tag)
    local out = {}
    local e = entities[id]
    if not e then return out end
    for _, c in ipairs(e.components) do
        if c._type == ctype and (not tag or c._tags[tag]) then out[#out + 1] = c end
    end
    return out
end
EntityGetComponent = EntityGetComponentIncludingDisabled
function EntityAddComponent2(id, ctype, fields) return addComp(entities[id], ctype, fields) end
function EntityRemoveComponent(id, comp)
    local e = entities[id]
    if not e then return end
    for i, c in ipairs(e.components) do
        if c == comp then table.remove(e.components, i); break end
    end
end
function ComponentGetValue2(comp, field) return comp[field] end
function ComponentSetValue2(comp, field, value) comp[field] = value end
function ComponentObjectGetValue2(comp, obj, field) return comp[obj] and comp[obj][field] end
function ComponentObjectSetValue2(comp, obj, field, value)
    comp[obj] = comp[obj] or {}
    comp[obj][field] = value
end
function EntityRefreshSprite() end
function EntityGetFilename() return "" end
function EntityGetAllComponents(id) return entities[id] and entities[id].components or {} end
function ComponentGetTypeName(c) return c._type end
function ComponentGetIsEnabled(c) return c._enabled ~= false end
function ComponentGetTags() return "" end
function DoesWorldExistAt() return true end
function RaytraceSurfaces(x1, y1, x2, y2)
    for _, seg in ipairs(rayBlocked) do
        if seg(x1, y1, x2, y2) then return true, (x1 + x2) / 2, (y1 + y2) / 2 end
    end
    return false, x2, y2
end
function GameGetGameEffectCount(id, name) return (entities[id] and entities[id].effects[name]) and 1 or 0 end
function GameGetGameEffect(id, name) return entities[id] and entities[id].effects[name] or 0 end
function GetGameEffectLoadTo(id, name)
    local eff = {effect = name, frames = 0}
    entities[id].effects[name] = eff
    return eff
end
function GamePlaySound(bank, event, x, y) sounds[#sounds + 1] = {bank = bank, event = event, x = x, y = y} end
function GameScreenshake(amount) shakes[#shakes + 1] = amount end
function GameCreateParticle() end
function GameCreateCosmeticParticle(mat, x, y, howMany, vx, vy, col, lmin, lmax, force, front, collide, rand, gx, gy)
    assert(howMany == 1, "Expected budgeted how_many=1 cosmetic particles")
    assert(force == false, "Expected force_create=false for zone/fireball particles")
    particles[#particles + 1] = {mat = mat, x = x, y = y, col = col}
end
function EntityGetHerdRelation() return 0 end
function EntityGetHerdRelationSafe() return 0 end

function EntityLoad(path, x, y)
    nextId = nextId + 1
    local id = nextId
    if path:find("fission_zone%.xml$") then
        local e = makeEntity(id, x, y, "nh_fission_zone", "nh_fission_zone")
        addComp(e, "VariableStorageComponent", {_tags = "nh_fz_core", name = "", value_int = 900, value_float = 180, value_string = "2.00:30:28.00:0.9000:0"})
        addComp(e, "VariableStorageComponent", {_tags = "nh_fz_owner", name = "1", value_int = 0, value_float = 1, value_string = "0"})
        return id
    elseif path:find("nuke_fireball%.xml$") then
        local e = makeEntity(id, x, y, "nh_nuke_fireball", "nh_nuke_fireball")
        addComp(e, "SpriteComponent", {_tags = "nh_fireball_sprite", image_file = "", special_scale_x = 0.4, special_scale_y = 0.4, alpha = 1})
        addComp(e, "LightComponent", {_tags = "nh_fireball_light", r = 255, g = 255, b = 255, radius = 300})
        addComp(e, "VariableStorageComponent", {_tags = "nh_fireball_cfg", name = "fission", value_int = 135, value_float = 125, value_string = "95:0"})
        return id
    elseif path:find("strike_fx%.xml$") then
        local e = makeEntity(id, x, y, "ew_no_enemy_sync", "strike_fx")
        addComp(e, "VariableStorageComponent", {_tags = "nh_strike_fx", name = "fire", value_int = 0, value_float = 34, value_string = "14"})
        return id
    elseif path:find("fusion_blast%.xml$") then
        local e = makeEntity(id, x, y, "projectile", "fusion_blast")
        addComp(e, "ProjectileComponent", {config_explosion = {damage = 0}})
        return id
    end
    makeEntity(id, x, y, "", path)
    return id
end
function GameShootProjectile() end

-- Track shield_damage bypass accurately: when EntityInflictDamage hits player, simulate shield_damage.lua!
local shieldRuntime = dofile("mods/noita_hideout/files/shield_runtime.lua")
NHShields = dofile("mods/noita_hideout/files/shields.lua")
NHEW = {localBody = function() return true end}

function EntityInflictDamage(target, amount, dmgType, msg, ragdoll, ix, iy, attacker)
    local bypassed = EntityHasTag(target, "nh_fission_bypass_shield")
    damages[#damages + 1] = {
        target = target, amount = amount, dmgType = dmgType, msg = msg, attacker = attacker, bypassed = bypassed,
    }
    local dm = EntityGetFirstComponentIncludingDisabled(target, "DamageModelComponent")
    if dm then
        local spill = amount
        if EntityHasTag(target, "player_unit") and not bypassed then
            spill = shieldRuntime.hit(target, amount)
        end
        dm.hp = dm.hp - spill
    end
end

local fissionZone = dofile("mods/noita_hideout/files/fission_zone.lua")
local nukeImpact = dofile("mods/noita_hideout/files/nuke_impact.lua")
local payloads = dofile("mods/noita_hideout/files/strike_payloads.lua")
local patterns = dofile("mods/noita_hideout/files/strike_patterns.lua")
local guns = dofile("mods/noita_hideout/files/guns.lua")
local cleanse = dofile("mods/noita_hideout/files/surgery_cleanse.lua")

local function equipPlayerShield(player, kind, charge)
    local m = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", "nh_equipped_shield")
        or addComp(entities[player], "VariableStorageComponent", {_tags = "nh_equipped_shield"})
    local clk = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", "nh_shield_clock")
        or addComp(entities[player], "VariableStorageComponent", {_tags = "nh_shield_clock"})
    m.name = kind
    m.value_int = charge or (NHShields.types[kind].cells * NHShields.cell)
    m.value_float = 0
    m.value_string = "1/1/1/1"
    clk.value_int = frame
    clk.value_string = tostring(frame)
end

-- === 1) Modular Fission Contamination Zone & Shield Protection Matrix ===
local player = 1
local pe = makeEntity(player, 100, 100, "player_unit", "player")
addComp(pe, "DamageModelComponent", {hp = 10, max_hp = 10, damage_multipliers = {projectile = 1, explosion = 1}})

local enemy = 2
local ee = makeEntity(enemy, 140, 100, "enemy", "boss")
local edm = addComp(ee, "DamageModelComponent", {
    hp = 80, max_hp = 80,
    damage_multipliers = {projectile = 0.2, explosion = 0.2, fire = 0.5, slice = 1, drill = 1, curse = 1},
})

-- Persistent mission zone (durationFrames = -1, neutral owner = 0)
local missionZone = fissionZone.spawn(100, 100, {
    zoneId = "op_reactor_leak", durationFrames = -1, radius = 160, intensity = 2, tickFrames = 30, owner = 0,
})
assert(missionZone and #fissionZone.activeZones("op_reactor_leak") == 1)

-- 1a) Tier 3 shield: completely immune, 0 drain, 0 exposure, 0 damage.
equipPlayerShield(player, "shield_storm", 4 * NHShields.cell)
local t3Before = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", "nh_equipped_shield").value_int
fissionZone.tickZone(missionZone, 10)
assert(EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", "nh_equipped_shield").value_int == t3Before,
    "Tier 3 shield must not drain in fission zone")
local viewT3 = fissionZone.updatePlayer(player)
assert(viewT3 and viewT3.mode == "immune" and viewT3.exposure == 0, "Tier 3 should report immune status")
assert(edm.damage_multipliers.projectile > 0.2, "Neutral mission zone must still strip enemy resistances")
assert(edm.hp < 80, "Mission zone must deal fission + base curse damage to enemies")

-- 1b) Tier 2 shield: blocks exposure/HP damage, but drains shield charge & pushes recharge delay.
equipPlayerShield(player, "shield_fire", 3 * NHShields.cell)
local t2Before = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", "nh_equipped_shield").value_int
frame = frame + 35
fissionZone.tickZone(missionZone, 10)
local t2After = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", "nh_equipped_shield").value_int
assert(t2After < t2Before, "Tier 2 shield must drain charge while filtering fission zone")
assert(entities[player].components[1].hp == 10, "Tier 2 shield must prevent HP loss while charged")
local viewT2 = fissionZone.updatePlayer(player)
assert(viewT2 and viewT2.mode == "drain" and viewT2.exposure == 0)

-- 1c) Tier 1 shield: NO protection — fission damage MUST bypass Tier 1 shield directly onto HP!
equipPlayerShield(player, "shield_basic", 2 * NHShields.cell)
local t1Before = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", "nh_equipped_shield").value_int
local hpBefore = entities[player].components[1].hp
frame = frame + 35
fissionZone.tickZone(missionZone, 10)
local t1After = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", "nh_equipped_shield").value_int
assert(t1After == t1Before, "Tier 1 shield must NOT absorb fission contamination damage")
assert(entities[player].components[1].hp < hpBefore, "Unprotected player with Tier 1 shield must take contamination HP damage")
assert(not EntityHasTag(player, "nh_fission_bypass_shield"), "Bypass tag must be cleaned up immediately after damage")
local viewT1 = fissionZone.updatePlayer(player)
assert(viewT1 and viewT1.mode == "exposed" and viewT1.exposure > 0)

-- 1d) Surgery kit detects and cleanses fission exposure!
assert(cleanse.has(player) == true, "Surgery cleanse must detect fission exposure")
assert(cleanse.cleanse(player) == true, "Surgery cleanse must clear fission exposure")
assert(cleanse.has(player) == false, "Exposure should be gone after surgery cleanse")

-- 1e) Persistent mission zone stops cleanly via stopById!
assert(fissionZone.stopById("op_reactor_leak") == 1)
assert(#fissionZone.activeZones("op_reactor_leak") == 0)
EntityKill(enemy)

-- === 2) Three-Layer Nuclear Detonation (Blast / LOS Thermal / Through-Wall Rad) ===
local function resetCombat()
    damages, sounds, shakes, particles, rayBlocked = {}, {}, {}, {}, {}
    entities[player].components[1].hp = 10
    entities[player].x, entities[player].y = 0, 0
end

-- Place 2 enemies: openEnemy (LOS clear at 80px), walledEnemy (behind solid wall at 160px)
local openEnemy = 20
local oe = makeEntity(openEnemy, 80, 0, "enemy", "open_target")
local odm = addComp(oe, "DamageModelComponent", {hp = 500, max_hp = 500, damage_multipliers = {projectile = 0.1, explosion = 0.1}})

local walledEnemy = 21
local we = makeEntity(walledEnemy, 160, 0, "enemy", "walled_target")
local wdm = addComp(we, "DamageModelComponent", {hp = 500, max_hp = 500, damage_multipliers = {projectile = 0.1, explosion = 0.1}})

-- Block rays going past x = 120 (solid wall between x=80 and x=160)
local wallBlock = function(x1, y1, x2, y2) return x2 > 120 end

-- 2a) Fission Nuke: LOS thermal hits openEnemy ONLY; through-wall fission hits BOTH; 0 direct self-damage; spawns 15s zone + fireball.
resetCombat()
rayBlocked = {wallBlock}
local resFiss = nukeImpact.detonate(0, 0, player, payloads.fission_nuke.nuke, 2.0)
assert(resFiss.thermalHits == 1, "Thermal radiation must hit open enemy only (wall blocks walledEnemy)")
assert(resFiss.radHits == 2, "Through-wall fission radiation must penetrate wall and hit both enemies")
assert(resFiss.zoneId ~= nil, "Fission nuke must spawn short contamination cloud")
assert(resFiss.fireballId ~= nil, "Fission nuke must spawn rising fireball")
assert(fissionZone.readZone(resFiss.zoneId).remaining == 15 * 60, "Fission nuke zone must last 15 seconds")
assert(entities[player].components[1].hp == 10, "Fission nuke blast/thermal/rad must deal 0 direct self-damage")
assert(wdm.damage_multipliers.projectile > 0.1, "Walled enemy resistances must be stripped through walls")
EntityKill(resFiss.zoneId)

-- 2b) Fusion Nuke: through-wall fusion strips max_hp up to 45% cap; NO contamination zone!
resetCombat()
rayBlocked = {wallBlock}
odm.hp, odm.max_hp = 500, 500
wdm.hp, wdm.max_hp = 500, 500
local resFus = nukeImpact.detonate(0, 0, player, payloads.fusion_nuke.nuke, 1.0)
assert(resFus.thermalHits == 1 and resFus.radHits == 2)
assert(resFus.zoneId == nil, "Fusion nuke must NOT spawn a fission contamination zone")
assert(resFus.fireballId ~= nil, "Fusion nuke must spawn rising fireball")
assert(wdm.max_hp < 500, "Through-wall fusion must reduce walled enemy max_hp")
assert(EntityGetFirstComponentIncludingDisabled(walledEnemy, "VariableStorageComponent", "nh_experimental_fusion_charge") ~= nil,
    "Walled enemy must carry fusion detonation charge")
assert(entities[player].components[1].hp == 10, "Fusion nuke must deal 0 self-damage")

-- 2c) Dust Nuke: spawns 50s / 240px contamination zone!
resetCombat()
local resDust = nukeImpact.detonate(0, 0, player, payloads.dust_nuke.nuke, 1.0)
assert(resDust.zoneId ~= nil, "Dust nuke must spawn contamination zone")
local dz = fissionZone.readZone(resDust.zoneId)
assert(dz.radius == 240 and dz.remaining == 50 * 60, "Dust nuke zone must be 240px for 50s")
EntityKill(resDust.zoneId)

-- === 3) Bombardment vs Intel Nuke Migration ===
assert(patterns.fission_nuke and patterns.fusion_nuke and patterns.dust_nuke, "New mod nukes must exist in strike_patterns")
assert(not patterns.nuke and not patterns.nuke_giga, "Old vanilla intel nukes must be removed from strike_patterns")
assert(payloads.fission_nuke.nuke and payloads.fusion_nuke.nuke and payloads.dust_nuke.nuke and payloads.mini_nuke.nuke)

-- === 4) Tandem 3-Shot Mini-Nuke Launcher (Semi-Auto + Cooldown + Mini Nuke Impact) ===
assert(guns.types.mini_nuke_launcher, "mini_nuke_launcher must be defined in guns.lua")
assert(guns.types.mini_nuke_launcher.capacity == 3, "Tandem launcher must hold 3 rounds")
assert(guns.types.mini_nuke_launcher.semiCooldown == 24, "Tandem launcher must have semi-auto cooldown")

local tube = 30
makeEntity(tube, 0, 0, "nh_support_weapon,nh_loaded_gun,noita_hideout_mini_nuke_launcher", "$nh_hideout_mini_nuke_launcher")
assert(guns.trigger(tube, true, 500) == tube, "First click must fire round 1")
assert(guns.trigger(tube, false, 501) == nil, "Holding left click must NOT auto-fire semi-auto launcher")
assert(guns.trigger(tube, true, 510) == nil, "Click inside 24-frame cooldown must be ignored")
assert(guns.trigger(tube, true, 524) == tube, "Click at +24 frames must fire round 2")
assert(guns.trigger(tube, true, 548) == tube, "Click at +48 frames must fire round 3")

resetCombat()
local resMini = nukeImpact.detonate(0, 0, player, payloads.mini_nuke.nuke, 2.0)
assert(resMini.zoneId ~= nil and fissionZone.readZone(resMini.zoneId).remaining == 10 * 60,
    "Mini-nuke must spawn 10s contamination cloud")
assert(fissionZone.readZone(resMini.zoneId).radius == 100, "Mini-nuke cloud radius must be 100px")
assert(entities[player].components[1].hp == 10, "Mini-nuke blast/thermal must deal 0 direct self-damage")

print("Nuke and fission zone suite: zones, shield tiers, bypass, surgery cleanse, 3 nukes and tandem mini-nuke launcher passed.")
