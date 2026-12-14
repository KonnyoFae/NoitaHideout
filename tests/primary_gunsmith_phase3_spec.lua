-- Primary Weapon & Gunsmith System Phase 3 Spec:
-- Validates ALL 19 orthogonal functional modules:
--   * 8 Slot A payload cores (AP, Fire, Frost, Shock chain, Acid armor shred, HE-Frag 0-self-dmg,
--     Fission shred/curse, Fusion 5-stack detonation) + piercing hitSet deduplication.
--   * 6 Slot B ballistic mods (Suppressor, Ricochet 2-bounce + steer, Breacher drill/knockback,
--     HV zero-gravity rail, Micro-Guidance homing, Split-Shot mid-range & on-hit without recursion).
--   * 5 Slot C RMB tactical overrides (Overclock 2x RPM, Active Stabilizer ground+air fuel drain,
--     0-fuel dry-lock & recharge recovery, UB Micro-Grenade full Slot A+B combination matrix with
--     0 self-damage, UB Sedative Dart with mastery scaling, UB Loitering Munition with wall-safe
--     anchor and patrol_dive mastery forwarding).
--   * Tactical HUD overlays (overclock, stabilizer ground fuel bar, stabilizerDry, UB cooldown).

local settings, flags, globals = {}, {}, {}
local frame = 100
local nextEntityId = 200
local entities = {}
local spawnedProjs = {}
local sounds = {}
local shakes = {}
local damages = {}
local particles = {}
local rayBlocked = false
local currentUpdatedEntity = 0
local aimDir = { x = 1, y = 0, dist = 100 }

function ModSettingGet(k) return settings[k] end
function ModSettingSet(k, v) settings[k] = v end
function ModSettingRemove(k) settings[k] = nil end
function HasFlagPersistent(k) return flags[k] == true end
function AddFlagPersistent(k) flags[k] = true end
function GlobalsGetValue(k, d) return globals[k] ~= nil and globals[k] or d end
function GlobalsSetValue(k, v) globals[k] = tostring(v) end
function GameGetFrameNum() return frame end
function GamePrint() end
function GameTextGet(k) return k end
function GameTextGetTranslatedOrNot(k) return k end
function MagicNumbersGetValue() return "25" end
function ModIsEnabled() return false end
function ModDoesFileExist() return true end
function DoesWorldExistAt() return true end
function GamePlaySound(bank, ev, x, y) sounds[#sounds + 1] = { bank = bank, ev = ev, x = x, y = y } end
function GameScreenshake(amt, x, y) shakes[#shakes + 1] = { amt = amt, x = x, y = y } end
function RaytraceSurfaces() return rayBlocked, 140, 100 end
function RaytracePlatforms() return rayBlocked, 140, 100 end
function CellFactory_GetType() return 1 end
function GetUpdatedEntityID() return currentUpdatedEntity end
function GameCreateParticle(mat, x, y)
    assert(type(mat) == "string" and #mat > 0, "GameCreateParticle arg #1 must be material string")
    particles[#particles + 1] = { mat = mat, x = x, y = y }
end
function GameCreateCosmeticParticle(mat, x, y)
    assert(type(mat) == "string" and #mat > 0, "GameCreateCosmeticParticle arg #1 must be material string, got " .. tostring(mat))
    particles[#particles + 1] = { mat = mat, x = x, y = y }
end

local rawDofile = dofile
local loadedOnce = {}
function dofile_once(path)
    if path == "data/scripts/lib/utilities.lua" then return end
    if not loadedOnce[path] then loadedOnce[path] = rawDofile(path) or true end
    return loadedOnce[path]
end

local function parseTags(s)
    local t = {}
    for w in tostring(s or ""):gmatch("[^,%s]+") do t[w] = true end
    return t
end

local function makeEntity(file, x, y)
    local id = nextEntityId
    nextEntityId = nextEntityId + 1
    local kind = tostring(file or ""):match("items/(primary_[a-z]+)%.xml$")
    local e = {
        id = id, alive = true, file = file,
        x = x or 0, y = y or 0, rot = 0, sx = 1, sy = 1,
        parent = 0, children = {},
        tags = {},
        comps = {},
        effects = {},
    }
    if kind then
        e.tags.wand = true
        e.tags.nh_primary_weapon = true
        e.tags["noita_hideout_" .. kind] = true
        e.comps[#e.comps + 1] = { type = "ItemComponent", tags = {}, vals = { is_pickable = true } }
        e.comps[#e.comps + 1] = { type = "SpriteComponent", tags = { enabled_in_hand = true }, vals = { visible = true, image_file = "mods/noita_hideout/files/items/" .. kind .. ".png", has_special_scale = true, special_scale_x = 0.18, special_scale_y = 0.18, offset_x = 36, offset_y = 34 } }
        e.comps[#e.comps + 1] = { type = "VariableStorageComponent", tags = { nh_magazine = true }, vals = { name = kind, value_int = 30, value_float = 0, value_bool = false } }
        e.comps[#e.comps + 1] = { type = "VariableStorageComponent", tags = { nh_primary_gene = true }, vals = { name = "nh_primary_gene", value_string = "0|0|0|0|||", value_bool = false } }
        e.comps[#e.comps + 1] = { type = "AbilityComponent", tags = {}, vals = { mana = 30, mana_max = 30 } }
        e.comps[#e.comps + 1] = { type = "HotspotComponent", tags = { shoot_pos = true }, vals = { offset = { 10, -2.5 } } }
    elseif tostring(file):find("primary_bullet%.xml$") then
        e.tags.projectile = true
        e.comps[#e.comps + 1] = { type = "ProjectileComponent", tags = {}, vals = {
            damage = 0.4, lifetime = 46, speed_min = 900, speed_max = 900,
            penetrate_entities = false, ground_penetration_coeff = 0,
            ground_penetration_max_durability_to_destroy = 0,
            knockback_force = 0.4, shoot_light_flash_radius = 34,
            bounces_left = 0, bounce_always = false, bounce_at_any_angle = false, bounce_energy = 0.5,
            damage_game_effect_entities = "",
            on_death_explode = false, on_lifetime_out_explode = false,
        }, objs = { config_explosion = { damage = 0, explosion_radius = 0 } } }
        e.comps[#e.comps + 1] = { type = "VelocityComponent", tags = {}, vals = { mVelocity = { 0, 0 }, gravity_y = 55, air_friction = 0.05 } }
        spawnedProjs[#spawnedProjs + 1] = id
    elseif tostring(file):find("primary_ub_grenade%.xml$") then
        e.tags.projectile = true
        e.comps[#e.comps + 1] = { type = "ProjectileComponent", tags = {}, vals = {
            damage = 0.6, lifetime = 90, speed_min = 440, speed_max = 440,
            penetrate_entities = false, ground_penetration_coeff = 0,
            ground_penetration_max_durability_to_destroy = 0,
            knockback_force = 0.9, shoot_light_flash_radius = 30,
            bounces_left = 0, bounce_always = false, bounce_at_any_angle = false, bounce_energy = 0.5,
            damage_game_effect_entities = "",
            on_death_explode = true, on_lifetime_out_explode = true,
            never_hit_player = true,
        }, objs = { config_explosion = { damage = 1.4, explosion_radius = 22 } } }
        e.comps[#e.comps + 1] = { type = "VelocityComponent", tags = {}, vals = { mVelocity = { 0, 0 }, gravity_y = 260, air_friction = 0.25 } }
        spawnedProjs[#spawnedProjs + 1] = id
    elseif tostring(file):find("sedative_dart%.xml$") then
        e.tags.projectile = true
        e.comps[#e.comps + 1] = { type = "ProjectileComponent", tags = {}, vals = { damage = 0.2, speed_min = 720, speed_max = 720, lifetime = 50 }, objs = { config_explosion = { damage = 0 } } }
        e.comps[#e.comps + 1] = { type = "VelocityComponent", tags = {}, vals = { mVelocity = { 0, 0 } } }
        spawnedProjs[#spawnedProjs + 1] = id
    elseif tostring(file):find("patrol_drone%.xml$") then
        e.tags.projectile = true
        e.comps[#e.comps + 1] = { type = "ProjectileComponent", tags = {}, vals = { damage = 0, lifetime = 600 }, objs = { config_explosion = { damage = 0 } } }
        e.comps[#e.comps + 1] = { type = "VelocityComponent", tags = {}, vals = { mVelocity = { 0, 0 } } }
        spawnedProjs[#spawnedProjs + 1] = id
    elseif tostring(file):find("patrol_dive%.xml$") then
        e.tags.projectile = true
        e.comps[#e.comps + 1] = { type = "ProjectileComponent", tags = {}, vals = { damage = 1.0, lifetime = 60 }, objs = { config_explosion = { damage = 2.0, explosion_radius = 24 } } }
        e.comps[#e.comps + 1] = { type = "VelocityComponent", tags = {}, vals = { mVelocity = { 0, 0 } } }
        e.comps[#e.comps + 1] = { type = "VariableStorageComponent", tags = { nh_shrapnel = true }, vals = { name = "nh_shrapnel", value_float = 3.0 } }
        spawnedProjs[#spawnedProjs + 1] = id
    elseif tostring(file):find("fusion_blast%.xml$") then
        e.tags.projectile = true
        e.comps[#e.comps + 1] = { type = "ProjectileComponent", tags = {}, vals = { damage = 0 }, objs = { config_explosion = { damage = 0, explosion_radius = 36 } } }
        spawnedProjs[#spawnedProjs + 1] = id
    end
    entities[id] = e
    return id
end

local function makePlayer(x, y)
    local p = makeEntity("player.xml", x or 100, y or 100)
    local e = entities[p]
    e.tags.player_unit = true
    e.tags.mortal = true
    e.comps[#e.comps + 1] = { type = "GenomeDataComponent", tags = {}, vals = { herd_id = 0 } }
    e.comps[#e.comps + 1] = { type = "DamageModelComponent", tags = {}, vals = { hp = 4.0, max_hp = 4.0 }, objs = { damage_multipliers = { projectile = 1, slice = 1, drill = 1, fire = 1, ice = 1, electricity = 1, acid = 1, explosion = 1 } } }
    e.comps[#e.comps + 1] = { type = "ControlsComponent", tags = {}, vals = {
        mButtonDownFly = false, mButtonDownUp = false,
        mButtonDownFire = false, mButtonDownFire2 = false, mButtonDownThrow = false,
    } }
    e.comps[#e.comps + 1] = { type = "CharacterDataComponent", tags = {}, vals = {
        is_on_ground = true, mVelocity = { 0, 0 },
        mFlyingTimeLeft = 3.0, fly_time_max = 3.0,
    } }
    e.comps[#e.comps + 1] = { type = "CharacterPlatformingComponent", tags = {}, vals = {
        run_velocity = 150, fly_velocity_x = 120,
        velocity_min_x = -150, velocity_max_x = 150, pixel_gravity = 350,
    } }
    return p
end

local function makeEnemy(x, y, opts)
    opts = opts or {}
    local id = makeEntity("enemy.xml", x, y)
    local e = entities[id]
    e.tags.enemy = true
    e.tags.mortal = true
    e.tags.homing_target = true
    if opts.robot then e.tags.robot = true end
    if opts.friendly then e.tags.noita_hideout_companion = true; e.tags.enemy = nil; e.tags.homing_target = nil end
    local mults = {
        projectile = opts.projMult or 1.0,
        explosion = opts.expMult or 1.0,
        melee = 1.0,
        slice = opts.sliceMult or 1.0,
        fire = 1.0, electricity = 1.0, ice = 1.0, drill = 1.0,
        radioactive = 1.0, poison = 1.0, holy = 1.0, physics_hit = 1.0,
    }
    e.comps[#e.comps + 1] = { type = "GenomeDataComponent", tags = {}, vals = { herd_id = opts.friendly and 0 or 5 } }
    e.comps[#e.comps + 1] = { type = "DamageModelComponent", tags = {}, vals = { hp = opts.hp or 10.0, max_hp = opts.hp or 10.0 }, objs = { damage_multipliers = mults } }
    if opts.shield then
        e.comps[#e.comps + 1] = { type = "EnergyShieldComponent", tags = {}, vals = { energy = opts.shield } }
    end
    return id
end

function EntityLoad(file, x, y) return makeEntity(file, x, y) end
function EntityGetIsAlive(id) return entities[id] ~= nil and entities[id].alive end
function EntityKill(id) if entities[id] then entities[id].alive = false end end
function EntityHasTag(id, tag) return entities[id] and entities[id].tags[tag] == true or false end
function EntityAddTag(id, tag) if entities[id] then entities[id].tags[tag] = true end end
function EntityRemoveTag(id, tag) if entities[id] then entities[id].tags[tag] = nil end end
function EntityGetWithTag(tag)
    local out = {}
    for id, e in pairs(entities) do
        if e.alive and e.tags[tag] then out[#out + 1] = id end
    end
    return out
end
function EntityGetInRadiusWithTag(x, y, r, tag)
    local out = {}
    for id, e in pairs(entities) do
        if e.alive and (not tag or e.tags[tag]) then
            local dx, dy = e.x - x, e.y - y
            if dx * dx + dy * dy <= r * r then out[#out + 1] = id end
        end
    end
    table.sort(out)
    return out
end
function EntityGetInRadius(x, y, r) return EntityGetInRadiusWithTag(x, y, r, nil) end
function EntityGetTransform(id) local e = entities[id]; return e.x, e.y, e.rot, e.sx, e.sy end
function EntityGetFirstHitboxCenter(id) local e = entities[id]; return e.x, e.y end
function EntitySetTransform(id, x, y, r, sx, sy)
    local e = entities[id]
    if e then e.x, e.y, e.rot, e.sx, e.sy = x, y, r or 0, sx or 1, sy or 1 end
end
function EntityApplyTransform(id, x, y, r, sx, sy) EntitySetTransform(id, x, y, r, sx, sy) end
function EntityGetParent(id) return entities[id] and entities[id].parent or 0 end
function EntityGetRootEntity(id)
    local cur = id
    while entities[cur] and entities[cur].parent and entities[cur].parent ~= 0 do cur = entities[cur].parent end
    return cur
end
function EntityAddChild(p, c)
    if entities[p] and entities[c] then
        entities[c].parent = p
        table.insert(entities[p].children, c)
    end
end
function EntityRemoveFromParent(c) if entities[c] then entities[c].parent = 0 end end
function EntityGetAllChildren(p, tag)
    local out = {}
    for _, c in ipairs((entities[p] and entities[p].children) or {}) do
        if entities[c] and entities[c].alive and (not tag or entities[c].tags[tag]) then out[#out + 1] = c end
    end
    return out
end
function EntityGetComponentIncludingDisabled(id, ctype, tag)
    local e = entities[id]
    if not e then return nil end
    local out = {}
    for _, c in ipairs(e.comps) do
        if c.type == ctype and (not tag or c.tags[tag]) then out[#out + 1] = c end
    end
    return #out > 0 and out or nil
end
function EntityGetFirstComponentIncludingDisabled(id, ctype, tag)
    local list = EntityGetComponentIncludingDisabled(id, ctype, tag)
    return list and list[1] or nil
end
function EntityGetFirstComponent(id, ctype, tag)
    return EntityGetFirstComponentIncludingDisabled(id, ctype, tag)
end
function EntityGetComponent(id, ctype, tag)
    return EntityGetComponentIncludingDisabled(id, ctype, tag)
end
function EntityAddComponent2(id, ctype, vals)
    local e = entities[id]
    local c = { type = ctype, tags = parseTags(vals and vals._tags), vals = {}, objs = {} }
    for k, v in pairs(vals or {}) do if k ~= "_tags" then c.vals[k] = v end end
    e.comps[#e.comps + 1] = c
    return c
end
function EntityRemoveComponent(id, comp)
    local e = entities[id]
    for i, c in ipairs(e.comps) do if c == comp then table.remove(e.comps, i); return end end
end
function EntitySetComponentIsEnabled() end
function EntitySetComponentsWithTagEnabled() end
function ComponentHasTag(c, tag) return c and c.tags and c.tags[tag] == true end
function ComponentAddTag(c, tag) if c then c.tags[tag] = true end end
function ComponentRemoveTag(c, tag) if c then c.tags[tag] = nil end end
function ComponentGetValue2(c, k)
    local v = c and c.vals and c.vals[k]
    if type(v) == "table" then return v[1], v[2] end
    return v
end
function ComponentSetValue2(c, k, v1, v2)
    if not c then return end
    if v2 ~= nil then c.vals[k] = { v1, v2 } else c.vals[k] = v1 end
end
function ComponentObjectGetValue2(c, obj, k)
    return c and c.objs and c.objs[obj] and c.objs[obj][k]
end
function ComponentObjectGetMembers(c, obj)
    return (c and c.objs and c.objs[obj]) or {}
end
function ComponentObjectSetValue2(c, obj, k, v)
    if not c then return end
    c.objs = c.objs or {}
    c.objs[obj] = c.objs[obj] or {}
    c.objs[obj][k] = v
end
function GameShootProjectile(who, sx, sy, tx, ty, proj)
    if entities[proj] then
        entities[proj].shotBy = who
        entities[proj].shotFrom = { sx, sy }
        entities[proj].shotTo = { tx, ty }
    end
end
function EntityInflictDamage(target, amount, dmgType, msg, ragdoll, ix, iy, attacker, x, y)
    damages[#damages + 1] = { target = target, amount = amount, dmgType = dmgType, msg = msg, attacker = attacker, x = x, y = y }
    local dm = EntityGetFirstComponentIncludingDisabled(target, "DamageModelComponent")
    if dm then
        dm.vals.hp = math.max(0, (dm.vals.hp or 0) - amount)
    end
end
function GameGetGameEffect(target, name)
    local e = entities[target]
    return e and e.effects[name] or 0
end
function GetGameEffectLoadTo(target, name)
    local e = entities[target]
    if not e then return 0 end
    local comp = { type = "GameEffectComponent", tags = {}, vals = { frames = 60, name = name } }
    e.effects[name] = comp
    return comp
end
function GameGetGameEffectCount(target, name)
    local e = entities[target]
    return (e and e.effects[name] and (e.effects[name].vals.frames or 0) > 0) and 1 or 0
end
function EntityGetHerdRelation(a, b)
    local ga = EntityGetFirstComponentIncludingDisabled(a, "GenomeDataComponent")
    local gb = EntityGetFirstComponentIncludingDisabled(b, "GenomeDataComponent")
    if ga and gb and ga.vals.herd_id == gb.vals.herd_id then return 100 end
    return 0
end
EntityGetHerdRelationSafe = EntityGetHerdRelation
function GameGetAllInventoryItems() return {} end
function EntityGetName() return "" end

NHProducts = {
    icons = {},
    aim = function() return aimDir.x, aimDir.y, aimDir.dist end,
}

dofile("mods/noita_hideout/files/store.lua")
dofile("mods/noita_hideout/files/potion.lua")
dofile("mods/noita_hideout/files/transfers.lua")
NHPrimaryWeapons.registerItems()
local tactical = dofile("mods/noita_hideout/files/tactical_runtime.lua")
local ammo = dofile("mods/noita_hideout/files/ammo_runtime.lua")
local combat = NHPrimaryCombat
local modules = NHPrimaryModules

local function resetWorld()
    entities = {}
    spawnedProjs, sounds, shakes, damages, particles = {}, {}, {}, {}, {}
    rayBlocked = false
    currentUpdatedEntity = 0
    _nh_primary_flight = {}
    frame = 100
end

local function freshState(gunKind, build, reserve)
    settings, flags, globals = {}, {}, {}
    resetWorld()
    local s = assert(NHStore.load())
    NHStore.newRun(s)
    local item = NHPrimaryWeapons.item(gunKind, build)
    s.weaponPrimary = { id = s.nextItemId, item = item, epoch = 1 }
    s.nextItemId = s.nextItemId + 1
    s.gearRig = { id = s.nextItemId, item = { kind = "ammo_rig", name = "$nh_hideout_ammo_rig", icon = NHFirearms.rigs.ammo_rig.icon, reserve = reserve or 100 } }
    s.nextItemId = s.nextItemId + 1
    assert(NHStore.commit(s))
    s = assert(NHStore.load())
    NHStore.mastery.bind(s)
    GlobalsSetValue("noita_hideout_run_v1", s.profile .. "/" .. s.runSerial)
    local player = makePlayer(100, 100)
    assert(tactical.forceDraw(s, player, "weaponPrimary"))
    local gun = assert(tactical.activeWeapon(player))
    local commit = function(fn)
        local ok, err = fn(s)
        if not ok then return false, err end
        s.revision = (s.revision or 0) + 1
        return true
    end
    return s, player, gun, commit
end

local function runTick(proj)
    currentUpdatedEntity = proj
    rawDofile("mods/noita_hideout/files/projectiles/primary_shot_tick.lua")
end

local function runImpact(proj)
    currentUpdatedEntity = proj
    rawDofile("mods/noita_hideout/files/projectiles/primary_shot_impact.lua")
end

local function damageSum(target, dmgType)
    local sum = 0
    for _, d in ipairs(damages) do
        if d.target == target and (not dmgType or d.dmgType == dmgType) then
            sum = sum + d.amount
        end
    end
    return sum
end

-- ============================================================================
-- TEST 1: All 8 Slot A Payload Cores + Piercing HitSet Deduplication
-- ============================================================================
do
    -- 1a. payload_ap: strips EnergyShieldComponent + bonus +45% DAMAGE_DRILL vs shielded/armored ONLY
    resetWorld()
    local player = makePlayer(100, 100)
    local shielded = makeEnemy(150, 100, { shield = 2.0 })
    local armored = makeEnemy(170, 100, { projMult = 0.5 })
    local squishy = makeEnemy(190, 100, { projMult = 1.0 })
    assert(modules.applySlotAOnHit(shielded, player, "payload_ap", 1.0))
    local shComp = EntityGetFirstComponentIncludingDisabled(shielded, "EnergyShieldComponent")
    assert(shComp.vals.energy < 2.0, "AP should drain EnergyShieldComponent")
    assert(math.abs(damageSum(shielded, "DAMAGE_DRILL") - 0.45) < 1e-5, "AP should deal +45% drill vs shielded")
    assert(modules.applySlotAOnHit(armored, player, "payload_ap", 1.0))
    assert(math.abs(damageSum(armored, "DAMAGE_DRILL") - 0.45) < 1e-5, "AP should deal +45% drill vs armored")
    assert(modules.applySlotAOnHit(squishy, player, "payload_ap", 1.0))
    assert(damageSum(squishy, "DAMAGE_DRILL") == 0, "AP should not add bonus drill vs unarmored")

    -- 1b. payload_fire: native effect binding + +22% DAMAGE_FIRE + ON_FIRE
    local s, p2, g2, commit = freshState("primary_ar", { slotA = "payload_fire" }, 100)
    combat.update(s, p2, g2, commit, { enabled = true, fireDown = true, firePressed = true })
    local bFire = spawnedProjs[#spawnedProjs]
    local shotFire = EntityGetFirstComponentIncludingDisabled(bFire, "ProjectileComponent")
    assert(shotFire.vals.damage_game_effect_entities:find("effect_apply_on_fire.xml", 1, true), "Fire core must attach native fire effect")
    local eFire = makeEnemy(140, 100)
    assert(modules.applySlotAOnHit(eFire, p2, "payload_fire", 1.0))
    assert(math.abs(damageSum(eFire, "DAMAGE_FIRE") - 0.22) < 1e-5, "Fire core should deal +22% fire dmg")
    assert(GameGetGameEffectCount(eFire, "ON_FIRE") == 1, "Fire core should ignite enemy")

    -- 1c. payload_frost: native effect binding + +18% DAMAGE_ICE + 150-frame FROZEN
    s, p2, g2, commit = freshState("primary_ar", { slotA = "payload_frost" }, 100)
    combat.update(s, p2, g2, commit, { enabled = true, fireDown = true, firePressed = true })
    local bFrost = spawnedProjs[#spawnedProjs]
    local shotFrost = EntityGetFirstComponentIncludingDisabled(bFrost, "ProjectileComponent")
    assert(shotFrost.vals.damage_game_effect_entities:find("effect_frozen.xml", 1, true), "Frost core must attach native frozen effect")
    local eFrost = makeEnemy(140, 100)
    assert(modules.applySlotAOnHit(eFrost, p2, "payload_frost", 1.0))
    assert(math.abs(damageSum(eFrost, "DAMAGE_ICE") - 0.18) < 1e-5, "Frost core should deal +18% ice dmg")
    assert(entities[eFrost].effects.FROZEN and entities[eFrost].effects.FROZEN.vals.frames >= 150, "Frost core should apply 2.5s FROZEN")

    -- 1d. payload_shock: strips shield + chains up to 2 nearest hostiles within 48px (skipping friendlies & far)
    resetWorld()
    player = makePlayer(100, 100)
    local primaryTarget = makeEnemy(200, 100, { shield = 2.0 })
    local near1 = makeEnemy(220, 100, { shield = 1.5 })
    local near2 = makeEnemy(235, 110)
    local near3 = makeEnemy(242, 100) -- 3rd enemy in 48px: must NOT be chained (cap=2)
    local farEnemy = makeEnemy(260, 100) -- 60px away: out of 48px
    local ally = makeEnemy(210, 100, { friendly = true })
    local ok, chained = modules.applySlotAOnHit(primaryTarget, player, "payload_shock", 1.0)
    assert(ok and chained == 2, "Shock must chain to exactly 2 nearest hostiles, got " .. tostring(chained))
    assert(math.abs(damageSum(primaryTarget, "DAMAGE_ELECTRICITY") - 0.15) < 1e-5)
    assert(math.abs(damageSum(near1, "DAMAGE_ELECTRICITY") - 0.35) < 1e-5)
    assert(math.abs(damageSum(near2, "DAMAGE_ELECTRICITY") - 0.35) < 1e-5)
    assert(damageSum(near3) == 0 and damageSum(farEnemy) == 0 and damageSum(ally) == 0, "Shock must respect 2-target cap, 48px radius, and friendlies")
    assert(EntityGetFirstComponentIncludingDisabled(near1, "EnergyShieldComponent").vals.energy < 1.5, "Shock chain must strip secondary shield")

    -- 1e. payload_acid: +20% DAMAGE_ACID + armor shred (+0.12/hit capped at +0.45)
    resetWorld()
    player = makePlayer(100, 100)
    local eAcid = makeEnemy(150, 100, { projMult = 0.6, sliceMult = 0.6 })
    for _ = 1, 6 do modules.applySlotAOnHit(eAcid, player, "payload_acid", 1.0) end
    local dmAcid = EntityGetFirstComponentIncludingDisabled(eAcid, "DamageModelComponent")
    assert(math.abs(ComponentObjectGetValue2(dmAcid, "damage_multipliers", "projectile") - 1.05) < 1e-4, "Acid shred must cap at +0.45 (0.60 -> 1.05)")
    assert(math.abs(ComponentObjectGetValue2(dmAcid, "damage_multipliers", "slice") - 1.05) < 1e-4, "Acid shred must apply equally to slice")
    assert(math.abs(damageSum(eAcid, "DAMAGE_ACID") - 1.20) < 1e-4, "Acid must deal +20% acid dmg per hit")

    -- 1f. payload_he_frag: 28px geometric shrapnel on impact with STRICTLY 0 self-damage!
    s, p2, g2, commit = freshState("primary_ar", { slotA = "payload_he_frag" }, 100)
    combat.update(s, p2, g2, commit, { enabled = true, fireDown = true, firePressed = true })
    local bHe = spawnedProjs[#spawnedProjs]
    EntitySetTransform(bHe, 100, 100) -- detonate literally ON TOP of the player!
    local eNear = makeEnemy(118, 100)
    local eFar = makeEnemy(140, 100) -- 40px away > 28px
    runImpact(bHe)
    assert(damageSum(eNear, "DAMAGE_SLICE") > 0 and damageSum(eNear, "DAMAGE_DRILL") > 0, "HE-Frag must hit enemies inside 28px")
    assert(damageSum(eFar) == 0, "HE-Frag must stay inside 28px radius")
    assert(damageSum(p2) == 0, "HE-Frag must deal STRICTLY 0 self-damage to player")

    -- 1g. payload_fission: strips resistance + applies POISON + DAMAGE_CURSE
    resetWorld()
    player = makePlayer(100, 100)
    local eFis = makeEnemy(150, 100, { projMult = 0.4 })
    assert(modules.applySlotAOnHit(eFis, player, "payload_fission", 1.0))
    local dmFis = EntityGetFirstComponentIncludingDisabled(eFis, "DamageModelComponent")
    assert(ComponentObjectGetValue2(dmFis, "damage_multipliers", "projectile") > 0.4, "Fission must strip resistance")
    assert(GameGetGameEffectCount(eFis, "POISON") == 1, "Fission must apply POISON")
    assert(damageSum(eFis, "DAMAGE_CURSE") > 0, "Fission must inflict curse damage for stripped resistance")

    -- 1h. payload_fusion: 1..4 stacks hold max_hp; 5th stack triggers detonate() & resets stacks!
    resetWorld()
    player = makePlayer(100, 100)
    local eFus = makeEnemy(150, 100, { hp = 20.0 })
    for i = 1, 4 do
        local okF, det = modules.applySlotAOnHit(eFus, player, "payload_fusion", 1.0)
        assert(okF and not det, "Fusion stacks 1..4 must not prematurely detonate (stack " .. i .. ")")
    end
    assert(#spawnedProjs == 0, "No fusion_blast before 5th stack")
    local okF5, det5 = modules.applySlotAOnHit(eFus, player, "payload_fusion", 1.0)
    assert(okF5 and det5, "5th Fusion stack must trigger immediate detonation")
    assert(#spawnedProjs == 1 and entities[spawnedProjs[1]].file:find("fusion_blast.xml", 1, true), "5th stack must spawn fusion_blast.xml")
    local fRec = EntityGetFirstComponentIncludingDisabled(eFus, "VariableStorageComponent", "nh_primary_fusion_stacks")
    assert(fRec and fRec.vals.value_int == 0, "Fusion stack counter must reset to 0 after detonation")

    -- 1i. Piercing hitSet deduplication: bullet piercing enemy then impacting nearby applies Slot A ONLY ONCE!
    s, p2, g2, commit = freshState("primary_sr", { p = 2, slotA = "payload_fusion" }, 100)
    combat.update(s, p2, g2, commit, { enabled = true, fireDown = true, firePressed = true })
    local bPierce = spawnedProjs[#spawnedProjs]
    local ePierce = makeEnemy(150, 100, { hp = 20.0 })
    EntitySetTransform(bPierce, 150, 100)
    runTick(bPierce) -- pierces enemy -> marks hitSet[ePierce] = true -> 1 stack
    runTick(bPierce) -- still overlapping on next frame -> deduplicated!
    runImpact(bPierce) -- dies right behind enemy -> deduplicated via passed hitSet!
    local pRec = EntityGetFirstComponentIncludingDisabled(ePierce, "VariableStorageComponent", "nh_primary_fusion_stacks")
    assert(pRec and pRec.vals.value_int == 1, "Piercing bullet must apply Slot A exactly once per enemy, got " .. tostring(pRec and pRec.vals.value_int))
end

-- ============================================================================
-- TEST 2: All 6 Slot B Ballistic Modifiers
-- ============================================================================
do
    -- 2a. ballistics_suppressor: flash radius 0, no muzzle flash entity, no loud firing sound, -12% recoil
    local s, p, g, commit = freshState("primary_ar", { slotB = "ballistics_suppressor" }, 100)
    local stSup = NHPrimaryWeapons.stats("primary_ar", { slotB = "ballistics_suppressor" })
    local stRaw = NHPrimaryWeapons.stats("primary_ar", {})
    assert(stSup.suppressed == true and stSup.shotSpread < stRaw.shotSpread, "Suppressor must flag suppressed and cut recoil")
    combat.update(s, p, g, commit, { enabled = true, fireDown = true, firePressed = true })
    local bSup = spawnedProjs[#spawnedProjs]
    assert(EntityGetFirstComponentIncludingDisabled(bSup, "ProjectileComponent").vals.shoot_light_flash_radius == 0, "Suppressor must zero flash radius")
    assert(#sounds == 0, "Suppressor must mute loud firing sound")
    for _, ent in pairs(entities) do
        assert(not tostring(ent.file):find("muzzle_flash", 1, true), "Suppressor must not spawn muzzle flash")
    end

    -- 2b. ballistics_ricochet: bounces_left=2, bounce_always=true, bounce-steer bends velocity toward nearby hostile
    s, p, g, commit = freshState("primary_ar", { slotB = "ballistics_ricochet" }, 100)
    combat.update(s, p, g, commit, { enabled = true, fireDown = true, firePressed = true })
    local bRic = spawnedProjs[#spawnedProjs]
    local shotRic = EntityGetFirstComponentIncludingDisabled(bRic, "ProjectileComponent")
    local velRic = EntityGetFirstComponentIncludingDisabled(bRic, "VelocityComponent")
    assert(shotRic.vals.bounces_left == 2 and shotRic.vals.bounce_always == true and shotRic.vals.bounce_at_any_angle == true)
    EntitySetTransform(bRic, 200, 100)
    ComponentSetValue2(velRic, "mVelocity", 800, 0)
    runTick(bRic) -- initializes prevBounces = 2
    local eBounceTarget = makeEnemy(280, 130) -- ~20.5 deg below horizontal, well inside 38 deg cone
    shotRic.vals.bounces_left = 1 -- simulate engine bounce!
    runTick(bRic)
    local rvx, rvy = ComponentGetValue2(velRic, "mVelocity")
    assert(rvy > 100, "Ricochet bounce-steer must bend trajectory downward toward enemy, got vy=" .. tostring(rvy))
    assert(math.abs(math.sqrt(rvx * rvx + rvy * rvy) - 800) < 1e-3, "Ricochet bounce-steer must preserve speed")

    -- 2c. ballistics_drill: doubles knockback and sets soft-terrain breach coeff/durability
    s, p, g, commit = freshState("primary_ar", {}, 100)
    combat.update(s, p, g, commit, { enabled = true, fireDown = true, firePressed = true })
    local baseKb = EntityGetFirstComponentIncludingDisabled(spawnedProjs[#spawnedProjs], "ProjectileComponent").vals.knockback_force
    s, p, g, commit = freshState("primary_ar", { slotB = "ballistics_drill" }, 100)
    combat.update(s, p, g, commit, { enabled = true, fireDown = true, firePressed = true })
    local bDrill = spawnedProjs[#spawnedProjs]
    local shotDrill = EntityGetFirstComponentIncludingDisabled(bDrill, "ProjectileComponent")
    assert(math.abs(shotDrill.vals.knockback_force - baseKb * 2.0) < 1e-4, "Breacher must double knockback_force")
    assert(shotDrill.vals.ground_penetration_coeff >= 8 and shotDrill.vals.ground_penetration_max_durability_to_destroy >= 11, "Breacher must enable soft-terrain breaching")

    -- 2d. ballistics_hv: zero gravity/drag, +55% speed, +40% life, -25% baseSpread, blue trail
    local stHv = NHPrimaryWeapons.stats("primary_ar", { slotB = "ballistics_hv" })
    assert(stHv.speed > stRaw.speed * 1.50 and stHv.life > stRaw.life * 1.35 and stHv.baseSpread < stRaw.baseSpread * 0.78)
    s, p, g, commit = freshState("primary_ar", { slotB = "ballistics_hv" }, 100)
    combat.update(s, p, g, commit, { enabled = true, fireDown = true, firePressed = true })
    local bHv = spawnedProjs[#spawnedProjs]
    local velHv = EntityGetFirstComponentIncludingDisabled(bHv, "VelocityComponent")
    assert(velHv.vals.gravity_y == 0 and velHv.vals.air_friction == 0, "HV rail must eliminate gravity and drag")
    local peHv = EntityGetFirstComponentIncludingDisabled(bHv, "ParticleEmitterComponent")
    assert(peHv and peHv.vals.emitted_material_name == "spark_blue", "HV rail must attach cosmetic blue spark trail")

    -- 2e. ballistics_homing: gentle <=4.5 deg/frame forward guidance, ignores rear enemies and walls
    s, p, g, commit = freshState("primary_ar", { slotB = "ballistics_homing" }, 100)
    combat.update(s, p, g, commit, { enabled = true, fireDown = true, firePressed = true })
    local bHom = spawnedProjs[#spawnedProjs]
    local velHom = EntityGetFirstComponentIncludingDisabled(bHom, "VelocityComponent")
    EntitySetTransform(bHom, 200, 100)
    ComponentSetValue2(velHom, "mVelocity", 800, 0)
    makeEnemy(150, 100) -- behind bullet: must be ignored
    runTick(bHom) -- age 1
    runTick(bHom) -- age 2: only enemy is behind
    local hvx1, hvy1 = ComponentGetValue2(velHom, "mVelocity")
    assert(math.abs(hvy1) < 1e-6, "Micro-homing must ignore enemies behind the shot")
    makeEnemy(280, 145) -- ~29 deg off-axis in forward cone
    runTick(bHom) -- age 3: turns at most 4.5 deg!
    local hvx2, hvy2 = ComponentGetValue2(velHom, "mVelocity")
    local turnedDeg = math.deg(math.atan2(hvy2, hvx2))
    assert(turnedDeg > 4.0 and turnedDeg <= 4.55, "Micro-homing must steer gently at ~4.5 deg/frame, got " .. tostring(turnedDeg))
    assert(math.abs(math.sqrt(hvx2 * hvx2 + hvy2 * hvy2) - 800) < 1e-3, "Micro-homing must preserve speed")

    -- 2f. ballistics_split: mid-range split (2 children +/-11 deg, 40% dmg, inherits Slot A, NO recursion) + on-hit split
    s, p, g, commit = freshState("primary_ar", { slotA = "payload_frost", slotB = "ballistics_split" }, 100)
    combat.update(s, p, g, commit, { enabled = true, fireDown = true, firePressed = true })
    local bSplit = spawnedProjs[#spawnedProjs]
    local shotSplit = EntityGetFirstComponentIncludingDisabled(bSplit, "ProjectileComponent")
    local velSplit = EntityGetFirstComponentIncludingDisabled(bSplit, "VelocityComponent")
    local parentDmg = shotSplit.vals.damage
    EntitySetTransform(bSplit, 200, 100)
    ComponentSetValue2(velSplit, "mVelocity", 900, 0)
    local splitAt = math.max(6, math.floor(shotSplit.vals.lifetime * 0.45))
    local beforeCount = #spawnedProjs
    for _ = 1, splitAt do runTick(bSplit) end
    assert(#spawnedProjs == beforeCount + 2, "Mid-range split must spawn exactly 2 child sub-projectiles")
    local c1, c2 = spawnedProjs[beforeCount + 1], spawnedProjs[beforeCount + 2]
    local s1 = EntityGetFirstComponentIncludingDisabled(c1, "ProjectileComponent")
    local v1 = EntityGetFirstComponentIncludingDisabled(c1, "VelocityComponent")
    local v2 = EntityGetFirstComponentIncludingDisabled(c2, "VelocityComponent")
    assert(math.abs(s1.vals.damage - parentDmg * 0.40) < 1e-4, "Split children must have 40% damage")
    local a1 = math.deg(math.atan2(v1.vals.mVelocity[2], v1.vals.mVelocity[1]))
    local a2 = math.deg(math.atan2(v2.vals.mVelocity[2], v2.vals.mVelocity[1]))
    assert(math.abs(a1 + 11) < 0.2 and math.abs(a2 - 11) < 0.2, "Split children must fan at -11/+11 deg, got " .. a1 .. ", " .. a2)
    local m1 = EntityGetFirstComponentIncludingDisabled(c1, "VariableStorageComponent", "nh_primary_shot")
    local cSlotA, cSlotB, _, cIsChild = modules.decodeMeta(m1.vals.value_string)
    assert(cSlotA == "payload_frost" and cSlotB == nil and cIsChild == true, "Split children must inherit Slot A and disable recursive split")
    -- Impact split on first enemy hit before mid-range:
    frame = frame + 20
    combat.update(s, p, g, commit, { enabled = true, fireDown = true, firePressed = true })
    local bHitSplit = spawnedProjs[#spawnedProjs]
    EntitySetTransform(bHitSplit, 300, 100)
    ComponentSetValue2(EntityGetFirstComponentIncludingDisabled(bHitSplit, "VelocityComponent"), "mVelocity", 900, 0)
    makeEnemy(305, 100)
    local beforeHit = #spawnedProjs
    runImpact(bHitSplit)
    assert(#spawnedProjs == beforeHit + 2, "Split must also trigger on first enemy impact if mid-range wasn't reached")
end

-- ============================================================================
-- TEST 3: All 5 Slot C RMB Overrides + UB Micro-Grenade A+B Matrix
-- ============================================================================
do
    -- 3a. tactical_overclock: hold RMB -> 2x RPM (halved wait), +35% recoil, NO ADS move slow/hover
    local s, p, g, commit = freshState("primary_ar", { slotC = "tactical_overclock" }, 100)
    local stOc = NHPrimaryWeapons.stats("primary_ar", { slotC = "tactical_overclock" })
    local normalWait = stOc.wait
    local ocWait = math.max(2, math.floor(normalWait * 0.5 + 0.5))
    local res1 = combat.update(s, p, g, commit, { enabled = true, fireDown = true, firePressed = true, rightDown = true })
    assert(res1.primary.overclock == true and res1.primary.ads == false and res1.primary.hover == false)
    assert(EntityGetFirstComponentIncludingDisabled(p, "CharacterPlatformingComponent").vals.run_velocity == 150, "Overclock must NOT slow player movement like ADS")
    -- Advance by ocWait frames (< normalWait): must be able to fire 2nd shot!
    local shotCount1 = #spawnedProjs
    frame = frame + ocWait
    local res2 = combat.update(s, p, g, commit, { enabled = true, fireDown = true, rightDown = true })
    assert(#spawnedProjs == shotCount1 + 1 and res2.primary.fired == true, "Overclock must fire at 2x RPM (every " .. ocWait .. " frames instead of " .. normalWait .. ")")

    -- 3b. tactical_stabilizer: ground fuel drain (ignoring vanilla refill), laser-beam recoil, air hover+drain, 0-fuel dry-lock & recovery
    s, p, g, commit = freshState("primary_lmg", { p = 5, slotC = "tactical_stabilizer" }, 100)
    local charData = EntityGetFirstComponentIncludingDisabled(p, "CharacterDataComponent")
    charData.vals.is_on_ground = true
    charData.vals.mFlyingTimeLeft = 0.20 -- small fuel tank so we can watch it drain to 0 cleanly!
    local resStab = combat.update(s, p, g, commit, { enabled = true, fireDown = true, firePressed = true, rightDown = true })
    assert(resStab.primary.stabilizer == true and resStab.primary.hover == false, "Ground stabilizer should activate without air hover")
    -- Simulate 6 shots while vanilla tries to refill fuel on ground every frame:
    for _ = 1, 16 do
        frame = frame + 1
        charData.vals.mFlyingTimeLeft = 3.0 -- vanilla ground recharge attempt!
        resStab = combat.update(s, p, g, commit, { enabled = true, fireDown = true, rightDown = true })
    end
    assert(resStab.primary.spreadDeg < 0.75 and resStab.primary.climbDeg <= 0.41,
        "Active Stabilizer must hold Lv5 LMG to laser-beam near-zero spread/climb, got spread=" .. resStab.primary.spreadDeg .. ", climb=" .. resStab.primary.climbDeg)
    -- Continue draining until dry-lock triggers!
    for _ = 1, 10 do
        frame = frame + 1
        charData.vals.mFlyingTimeLeft = 3.0
        resStab = combat.update(s, p, g, commit, { enabled = true, fireDown = false, rightDown = true })
    end
    assert(resStab.primary.stabilizer == false and resStab.primary.stabilizerDry == true, "Active Stabilizer must shut off & dry-lock at 0 fuel")
    -- Release RMB and recharge to >= 0.25s -> must recover cleanly!
    frame = frame + 1
    charData.vals.mFlyingTimeLeft = 0.50
    combat.update(s, p, g, commit, { enabled = true, rightDown = false })
    frame = frame + 1
    charData.vals.is_on_ground = false -- test airborne stabilizer + hover!
    local resAir = combat.update(s, p, g, commit, { enabled = true, rightDown = true })
    assert(resAir.primary.stabilizer == true and resAir.primary.hover == true, "Stabilizer must recover after recharge and engage hover in air")
    assert(charData.vals.mFlyingTimeLeft < 0.50, "Airborne stabilizer must drain fuel")

    -- 3c. tactical_ub_grenade: reserve cost (5), cooldown (180), mastery XP, 0 self-dmg, AND full Slot A + Slot B matrix!
    local xpLog = {}
    s, p, g, commit = freshState("primary_ar", { p = 3, slotA = "payload_frost", slotB = "ballistics_ricochet", slotC = "tactical_ub_grenade" }, 50)
    local resUb = combat.update(s, p, g, commit, {
        enabled = true, rightDown = true, rightPressed = true,
        onSpend = function(k, pts) xpLog[#xpLog + 1] = { k = k, pts = pts } end,
    })
    assert(resUb.primary.ubFired == true and s.gearRig.item.reserve == 45, "UB Grenade must fire and deduct 5 reserve")
    assert(resUb.primary.tacticalCd == 180, "UB Grenade cooldown must be 180 frames")
    assert(#xpLog == 1 and xpLog[1].k == "primary_ar" and xpLog[1].pts == 5, "UB Grenade must grant 5 primary mastery XP")
    local g1 = spawnedProjs[#spawnedProjs]
    assert(entities[g1].file:find("primary_ub_grenade.xml", 1, true))
    -- Verify Slot B Ricochet inheritance on UB Grenade!
    local gShot = EntityGetFirstComponentIncludingDisabled(g1, "ProjectileComponent")
    assert(gShot.vals.bounces_left == 2 and gShot.vals.bounce_always == true, "UB Grenade must inherit Slot B Ricochet (2 bounces)")
    -- Verify cooldown blocks immediate second click:
    frame = frame + 10
    local resUbBlocked = combat.update(s, p, g, commit, { enabled = true, rightDown = true, rightPressed = true })
    assert(resUbBlocked.primary.ubFired == false and s.gearRig.item.reserve == 45, "UB Grenade must respect cooldown")
    -- Verify Slot A Frost AoE inheritance + ZERO self-damage!
    EntitySetTransform(g1, 100, 100) -- right on player!
    local gE1 = makeEnemy(120, 100)
    local gE2 = makeEnemy(100, 128)
    runImpact(g1)
    assert(damageSum(p) == 0, "UB Grenade must deal STRICTLY 0 self-damage")
    assert(damageSum(gE1) > 0 and damageSum(gE2) > 0, "UB Grenade must blast all enemies in 34px AoE")
    assert(GameGetGameEffectCount(gE1, "FROZEN") == 1 and GameGetGameEffectCount(gE2, "FROZEN") == 1, "UB Grenade must inherit Slot A Frost across entire AoE!")

    -- Matrix B: UB Grenade + payload_he_frag expands shrapnel radius to 46px (hits enemy at 40px)
    s, p, g, commit = freshState("primary_ar", { slotA = "payload_he_frag", slotB = "ballistics_hv", slotC = "tactical_ub_grenade" }, 50)
    combat.update(s, p, g, commit, { enabled = true, rightDown = true, rightPressed = true })
    local gHe = spawnedProjs[#spawnedProjs]
    local gHeVel = EntityGetFirstComponentIncludingDisabled(gHe, "VelocityComponent")
    assert(gHeVel.vals.gravity_y == 0 and math.abs(gHeVel.vals.mVelocity[1] - 680) < 1, "UB Grenade + HV must fly flat at 680 px/s with 0 gravity")
    EntitySetTransform(gHe, 200, 100)
    local e40 = makeEnemy(240, 100) -- 40px away: inside 46px HE-Frag boosted radius!
    runImpact(gHe)
    assert(damageSum(e40) > 0, "UB Grenade + HE-Frag must expand shrapnel radius to 46px")

    -- Matrix C: UB Grenade + payload_fission + ballistics_split -> mid-flight splits into 2 child grenades cleanly without phantom parent detonation!
    s, p, g, commit = freshState("primary_ar", { slotA = "payload_fission", slotB = "ballistics_split", slotC = "tactical_ub_grenade" }, 50)
    combat.update(s, p, g, commit, { enabled = true, rightDown = true, rightPressed = true })
    local gSplit = spawnedProjs[#spawnedProjs]
    local gSplitShot = EntityGetFirstComponentIncludingDisabled(gSplit, "ProjectileComponent")
    EntitySetTransform(gSplit, 200, 100)
    ComponentSetValue2(EntityGetFirstComponentIncludingDisabled(gSplit, "VelocityComponent"), "mVelocity", 440, 0)
    local splitAge = math.max(6, math.floor(gSplitShot.vals.lifetime * 0.45))
    local beforeSplit = #spawnedProjs
    for _ = 1, splitAge do runTick(gSplit) end
    assert(not EntityGetIsAlive(gSplit) and gSplitShot.vals.on_death_explode == false, "Split parent grenade must disarm on_death_explode and despawn cleanly")
    assert(#spawnedProjs == beforeSplit + 2, "Split UB Grenade must spawn 2 child micro-grenades")
    local gc1 = spawnedProjs[beforeSplit + 1]
    assert(entities[gc1].file:find("primary_ub_grenade.xml", 1, true), "Child of split grenade must be micro-grenade")
    local eFisUb = makeEnemy(250, 100, { projMult = 0.4 })
    EntitySetTransform(gc1, 250, 100)
    runImpact(gc1)
    assert(ComponentObjectGetValue2(EntityGetFirstComponentIncludingDisabled(eFisUb, "DamageModelComponent"), "damage_multipliers", "projectile") > 0.4,
        "Child split micro-grenade must STILL inherit Slot A Fission AoE strip!")

    -- 3d. tactical_ub_dart: deducts 3 reserve, 150-frame CD, spawns sedative_dart.xml stamped with primary mastery factor
    s, p, g, commit = freshState("primary_sr", { slotC = "tactical_ub_dart" }, 50)
    GlobalsSetValue("nh_weapon_mastery_sr", "500") -- high mastery rank (>0)
    local resDart = combat.update(s, p, g, commit, { enabled = true, rightDown = true, rightPressed = true })
    assert(resDart.primary.ubFired == true and s.gearRig.item.reserve == 47 and resDart.primary.tacticalCd == 150)
    local dartId = spawnedProjs[#spawnedProjs]
    assert(entities[dartId].file:find("sedative_dart.xml", 1, true))
    local meff = dofile_once("mods/noita_hideout/files/mastery_effects.lua")
    assert(meff.read(dartId) > 1.0, "UB Sedative Dart must carry primary weapon mastery factor")

    -- 3e. tactical_ub_loiter: deducts 8 reserve, 300-frame CD, spawns patrol_drone.xml with wall-safe anchor & forwards mastery to patrol_dive!
    s, p, g, commit = freshState("primary_lmg", { slotC = "tactical_ub_loiter" }, 50)
    GlobalsSetValue("nh_weapon_mastery_lmg", "500") -- high mastery rank (>0)
    rayBlocked = true -- wall at (140, 100): anchor must pull back wall-safely!
    local resLoit = combat.update(s, p, g, commit, { enabled = true, rightDown = true, rightPressed = true })
    assert(resLoit.primary.ubFired == true and s.gearRig.item.reserve == 42 and resLoit.primary.tacticalCd == 300)
    local droneId = spawnedProjs[#spawnedProjs]
    assert(entities[droneId].file:find("patrol_drone.xml", 1, true))
    local anchor = EntityGetFirstComponentIncludingDisabled(droneId, "VariableStorageComponent", "nh_patrol_anchor")
    assert(anchor and anchor.vals.value_int == 130, "Loitering munition anchor must pull back 10px from wall (140 -> 130), got " .. tostring(anchor and anchor.vals.value_int))
    assert(meff.read(droneId) > 1.0, "Loitering munition must carry primary mastery factor")
    -- Now let patrol_drone.lua acquire an enemy and launch patrol_dive.xml: mastery factor MUST forward to dive damage & shrapnel!
    rayBlocked = false
    EntitySetTransform(droneId, 130, 100)
    makeEnemy(160, 100)
    currentUpdatedEntity = droneId
    rawDofile("mods/noita_hideout/files/projectiles/patrol_drone.lua")
    local diveId = spawnedProjs[#spawnedProjs]
    assert(entities[diveId].file:find("patrol_dive.xml", 1, true), "Patrol drone should launch patrol_dive.xml at nearby enemy")
    local diveShot = EntityGetFirstComponentIncludingDisabled(diveId, "ProjectileComponent")
    local diveShrap = EntityGetFirstComponentIncludingDisabled(diveId, "VariableStorageComponent", "nh_shrapnel")
    assert(diveShot.vals.damage > 1.0 and diveShrap.vals.value_float > 3.0, "Patrol dive must inherit primary mastery scaling on damage & shrapnel")
end

-- ============================================================================
-- TEST 4: Tactical HUD Slot C Overlays (Overclock, Ground Stabilizer Fuel, UB Cooldown)
-- ============================================================================
do
    local hud = dofile("mods/noita_hideout/files/tactical_hud.lua")
    GUI_OPTION = { NonInteractive = 1, NoPositionTween = 2 }
    function DEBUG_GetMouseWorld() return 200, 100 end
    function GameGetCameraBounds() return 0, 0, 427, 240 end
    function GuiOptionsAddForNextWidget() end
    function GuiZSetForNextWidget() end
    function GuiColorSetForNextWidget() end
    local rectsDrawn = {}
    function GuiImage(_, id, x, y, _, _, w, h) rectsDrawn[id] = { x = x, y = y, w = w, h = h } end
    function GuiText() end
    function GuiGetTextDimensions(_, txt) return #(txt or "") * 5, 7 end

    local p = makePlayer(100, 100)
    -- Ground stabilizer must render jet fuel bar (id 7874/7875) even with hover=false!
    hud.drawReticle({}, p, {
        active = true, family = "primary_ar",
        primary = { spreadDeg = 0.25, climbDeg = 0, aimDist = 80, stabilizer = true, hover = false, hoverFuelRatio = 0.60, tacticalCd = 90, tacticalCdMax = 180 },
    }, { rounds = 20, max = 30 }, nil, nil, 427, 240, function(zh) return zh end)
    assert(rectsDrawn[7874] and rectsDrawn[7875], "Tactical HUD must draw jet fuel bar during ground Active Stabilizer")
    assert(rectsDrawn[7876] and rectsDrawn[7877], "Tactical HUD must draw UB cooldown progress bar when tacticalCd > 0")

    -- Overclock side pips (7856/7857)
    rectsDrawn = {}
    hud.drawReticle({}, p, {
        active = true, family = "primary_ar",
        primary = { spreadDeg = 3.0, climbDeg = 1.5, aimDist = 80, overclock = true, impactWorldX = 200, impactWorldY = 92 },
    }, { rounds = 18, max = 30 }, nil, nil, 427, 240, function(zh) return zh end)
    assert(rectsDrawn[7856] and rectsDrawn[7857], "Tactical HUD must draw overclock side indicator pips")
end

print("primary_gunsmith_phase3_spec: OK")
