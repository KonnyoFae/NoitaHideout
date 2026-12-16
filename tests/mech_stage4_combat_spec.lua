-- Mech System Stage 4 Combat Engine + 20-28px High-Step Obstacle Climbing Spec:
-- Verifies:
--   1) All 5 Hand Weapons (LMB): Vulcan, Anvil, Furnace (6 pellets), Arclight (EN drain, infinite),
--      Railgun (pierce + core charge), ballistic mag/reserve + R reload + lossless totalAmmoSnapshot
--   2) All 3 Shoulder Fixed Weapons (B, concurrent with hand fire): Swarm (6 staggered missiles),
--      CIWS (toggle ON/OFF, intercepts hostile projectiles while sparing friendly, auto-bursts close enemies),
--      Hammer (heavy breaching shell)
--   3) All 3 Arms Actives (RMB): Fire-Control Lock (0 recoil + pierce), Vortex Shield (hold catch & release reflect),
--      Piledriver Strike (lunge + melee + terrain breach)
--   4) All 3 Body Actives (Q): Optical Camo (alpha 0.24 + aggro drop + breaks on fire),
--      Electric Smoke (0.55 cross-VM mitigation + projectile clear + enemy zap),
--      Reactive Overdrive (0.40 cross-VM mitigation + damage store + early/expiry shockwave)
--   5) All 3 Core Ultimates (C at 100%): Overdrive Core (infinite EN + 2x CD), Salvo Core (24 missiles),
--      Laser Core (continuous piercing beam stream)
--   6) Titanfall Doomed Nuclear Eject (C while Doomed -> proj_nuclear_eject.xml + vy=-440 + destroyed w/ blueprints kept)
--   7) Procedural 20-28px High-Step Climbing: climbs 24px step cleanly on biped & tank, rejects 40px sheer cliff & low ceiling
--   8) Stage 4 Top-Left ACV Mech HUD rendering across reload/CIWS/vortex/core/doomed states.

-- === Mock Noita Environment ===
local settings, flags, globalsMap = {}, {}, {}
local frame = 200
local keys = {}
local mouseDown, mouseJustDown = {}, {}
local mouseX, mouseY = 180, 100
local nextEid = 200
local entities = {}
local loadedXmls = {}
local shotCalls = {}
local inflicted = {}
local worldExists = true
local customRayFn = nil

function ModSettingGet(k) return settings[k] end
function ModSettingSet(k, v) settings[k] = v end
function ModSettingRemove(k) settings[k] = nil end
function HasFlagPersistent(k) return flags[k] == true end
function AddFlagPersistent(k) flags[k] = true end
function GlobalsGetValue(k, def) return globalsMap[k] ~= nil and globalsMap[k] or def end
function GlobalsSetValue(k, v) globalsMap[k] = tostring(v) end
function GameGetFrameNum() return frame end
function ModIsEnabled() return false end
function InputIsKeyDown(c) return keys[c] == true end
function InputIsKeyJustDown(c) return keys["just:" .. tostring(c)] == true end
function InputIsMouseButtonDown(b) return mouseDown[b] == true end
function InputIsMouseButtonJustDown(b) return mouseJustDown[b] == true end
function DEBUG_GetMouseWorld() return mouseX, mouseY end
function GameTextGet() return "zh" end
function GamePrint() end
function GamePrintImportant() end
function GameScreenshake() end
function GamePlaySound() end
function GamePlayAnimation() end
function GameCreateCosmeticParticle() end
function GameShootProjectile(who, x, y, tx, ty, id, notify)
    shotCalls[#shotCalls + 1] = { who = who, x = x, y = y, tx = tx, ty = ty, id = id }
end
function GameGetCameraBounds() return 0, 0, 427, 240 end
function GenomeStringToHerdID() return 1 end
function DoesWorldExistAt() return worldExists end
function RaytracePlatforms(x1, y1, x2, y2) return true, x2, y1 + 10 end
function RaytraceSurfaces(x1, y1, x2, y2)
    if customRayFn then return customRayFn(x1, y1, x2, y2) end
    return false, x2, y2
end
function RaytraceSurfacesAndLiquiform(x1, y1, x2, y2) return RaytraceSurfaces(x1, y1, x2, y2) end

local nextComp = 2000
local comps = {}

local function makeEntity(name, x, y, tags)
    nextEid = nextEid + 1
    local id = nextEid
    local tset = {}
    for _, t in ipairs(tags or {}) do tset[t] = true end
    entities[id] = { id = id, name = name or "", alive = true, x = x or 0, y = y or 0, rot = 0, sx = 1, sy = 1, tags = tset, comps = {}, children = {} }
    return id
end

function EntityAddComponent2(id, ctype, fields)
    nextComp = nextComp + 1
    local cid = nextComp
    local tags = {}
    if fields and fields._tags then
        for t in tostring(fields._tags):gmatch("[^,]+") do tags[t] = true end
    end
    local rec = { id = cid, entity = id, type = ctype, enabled = true, tags = tags, values = {}, objs = {} }
    for k, v in pairs(fields or {}) do
        if k ~= "_tags" then rec.values[k] = v end
    end
    comps[cid] = rec
    table.insert(entities[id].comps, cid)
    return cid
end

function EntityCreateNew(name) return makeEntity(name, 0, 0) end
function EntityLoad(file, x, y)
    local rec = { file = file, x = x, y = y }
    loadedXmls[#loadedXmls + 1] = rec
    if file:find("mech_chassis.xml", 1, true) then
        local id = makeEntity("nh_mech_chassis", x, y, { "nh_mech_chassis", "hittable", "mortal" })
        EntityAddComponent2(id, "CharacterDataComponent", {
            is_on_ground = true, mVelocity = { 0, 0, _pair = true }, mFlyingTimeLeft = 3.0,
            collision_aabb_max_y = 2.0, mCollidedHorizontally = false,
        })
        EntityAddComponent2(id, "CharacterCollisionComponent", {})
        EntityAddComponent2(id, "CharacterPlatformingComponent", {
            run_velocity = 150, velocity_min_x = -150, velocity_max_x = 150,
            fly_velocity_x = 145, jump_velocity_y = -205, fly_speed_max_up = 95, pixel_gravity = 600,
        })
        EntityAddComponent2(id, "ControlsComponent", {
            enabled = false, mButtonDownLeft = false, mButtonDownRight = false,
            mButtonDownUp = false, mButtonDownDown = false, mButtonDownJump = false, mButtonDownFly = false,
        })
        EntityAddComponent2(id, "HitboxComponent", { aabb_min_x = -10, aabb_max_x = 10, aabb_min_y = -40, aabb_max_y = 2 })
        EntityAddComponent2(id, "DamageModelComponent", { hp = 9999, max_hp = 9999, materials_damage = true })
        EntityAddComponent2(id, "VariableStorageComponent", { _tags = "nh_mech_vitals", name = "nh_mech_vitals", value_string = "", value_int = -1 })
        rec.id = id
        return id
    elseif file:find("mech_dome_shield.xml", 1, true) then
        local id = makeEntity("nh_mech_dome_shield", x, y, { "nh_mech_dome" })
        rec.id = id
        return id
    elseif file:find("proj_", 1, true) then
        local id = makeEntity(file, x, y, { "projectile", "nh_mech_proj" })
        local speedDef = file:find("railgun") and 1700 or (file:find("nuclear") and 0 or 1000)
        EntityAddComponent2(id, "ProjectileComponent", {
            speed_min = speedDef, speed_max = speedDef, damage = 1.0,
            penetrate_entities = file:find("railgun") ~= nil or file:find("core_laser") ~= nil,
            friendly_fire = false, never_hit_player = true, explosion_dont_damage_shooter = true, mWhoShot = 0,
        })
        EntityAddComponent2(id, "VelocityComponent", { mVelocity = { 0, 0, _pair = true } })
        rec.id = id
        return id
    end
    local id = makeEntity(file, x, y)
    rec.id = id
    return id
end

function EntityKill(id) if entities[id] then entities[id].alive = false end end
function EntityGetIsAlive(id) return entities[id] ~= nil and entities[id].alive == true end
function EntityGetName(id) return entities[id] and entities[id].name or "" end
function EntityGetTransform(id) local e = entities[id]; return e.x, e.y, e.rot, e.sx or 1, e.sy or 1 end
function EntitySetTransform(id, x, y, rot, sx, sy)
    local e = entities[id]; if not e then return end
    e.x, e.y = x, y
    if rot ~= nil then e.rot = rot end
    if sx ~= nil then e.sx = sx end
    if sy ~= nil then e.sy = sy end
end
function EntityApplyTransform(id, x, y, rot, sx, sy) EntitySetTransform(id, x, y, rot, sx, sy) end
function EntityAddTag(id, t) if entities[id] then entities[id].tags[t] = true end end
function EntityRemoveTag(id, t) if entities[id] then entities[id].tags[t] = nil end end
function EntityHasTag(id, t) return entities[id] ~= nil and entities[id].tags[t] == true end
function EntityGetAllChildren(id) return entities[id] and entities[id].children or {} end
function EntityGetRootEntity(id) return entities[id] and entities[id].root or id end
function EntityRemoveStainStatusEffect() end
function GameGetAllInventoryItems() return {} end
function EntitySetComponentsWithTagEnabled(id, tag, en)
    for _, cid in ipairs(entities[id] and entities[id].comps or {}) do
        local c = comps[cid]
        if c and c.tags[tag] then c.enabled = en == true end
    end
end
function EntityRefreshSprite() end
function EntityRemoveComponent(id, cid)
    comps[cid] = nil
    local list = entities[id] and entities[id].comps or {}
    for i = #list, 1, -1 do if list[i] == cid then table.remove(list, i) end end
end
function EntityGetComponent(id, ctype, tag)
    local out = {}
    for _, cid in ipairs(entities[id] and entities[id].comps or {}) do
        local c = comps[cid]
        if c and c.enabled and c.type == ctype and (not tag or c.tags[tag]) then out[#out + 1] = cid end
    end
    return out
end
function EntityGetComponentIncludingDisabled(id, ctype, tag)
    local out = {}
    for _, cid in ipairs(entities[id] and entities[id].comps or {}) do
        local c = comps[cid]
        if c and c.type == ctype and (not tag or c.tags[tag]) then out[#out + 1] = cid end
    end
    return out
end
function EntityGetFirstComponentIncludingDisabled(id, ctype, tag)
    return EntityGetComponentIncludingDisabled(id, ctype, tag)[1]
end
function EntitySetComponentIsEnabled(id, cid, en) if comps[cid] then comps[cid].enabled = en == true end end
function ComponentGetIsEnabled(cid) return comps[cid] and comps[cid].enabled == true end
function ComponentAddTag(cid, t) if comps[cid] then comps[cid].tags[t] = true end end
function ComponentRemoveTag(cid, t) if comps[cid] then comps[cid].tags[t] = nil end end
function ComponentGetValue2(cid, field)
    local v = comps[cid] and comps[cid].values[field]
    if type(v) == "table" and v._pair then return v[1], v[2] end
    return v
end
function ComponentSetValue2(cid, field, a, b)
    if not comps[cid] then return end
    if b ~= nil then comps[cid].values[field] = { a, b, _pair = true }
    else comps[cid].values[field] = a end
end
function ComponentObjectSetValue2(cid, obj, field, val)
    if not comps[cid] then return end
    comps[cid].objs[obj .. "." .. field] = val
end
function EntityGetWithTag(tag)
    local out = {}
    for id, e in pairs(entities) do if e.alive and e.tags[tag] then out[#out + 1] = id end end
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
    return out
end
function EntityInflictDamage(target, dmg, dtype, msg, ragdoll, fx, fy, responsible)
    inflicted[#inflicted + 1] = { target = target, dmg = dmg, dtype = dtype, msg = msg, responsible = responsible }
end

-- Minimal GUI mock for Stage 4 HUD verification
local guiTexts = {}
local guiImages = {}
GUI_OPTION = { NonInteractive = 1, NoPositionTween = 2 }
function GuiOptionsAddForNextWidget() end
function GuiZSetForNextWidget() end
function GuiColorSetForNextWidget() end
function GuiText(gui, x, y, txt) guiTexts[#guiTexts + 1] = txt end
function GuiGetTextDimensions(gui, txt, sc) return #tostring(txt) * 5 * (sc or 1), 10 * (sc or 1) end
function GuiImageNinePiece() end
function GuiImage(gui, id, x, y, img, alpha, sx, sy, rot)
    guiImages[#guiImages + 1] = { id = id, x = x, y = y, img = img, alpha = alpha, sx = sx, sy = sy, rot = rot }
end
function MagicNumbersGetValue() return "20" end

function dofile_once(p) return dofile(p) end

-- Load real modules
local catalog = dofile("mods/noita_hideout/files/mech_catalog.lua")
local mechState = dofile("mods/noita_hideout/files/mech_state.lua")
local vitals = dofile("mods/noita_hideout/files/mech_vitals.lua")
local rigMod = dofile("mods/noita_hideout/files/mech_rig.lua")
local cockpit = dofile("mods/noita_hideout/files/mech_cockpit.lua")
local weapons = dofile("mods/noita_hideout/files/mech_weapons.lua")
local runtime = dofile("mods/noita_hideout/files/mech_runtime.lua")
local hud = dofile("mods/noita_hideout/files/mech_hud.lua")

local function assertEq(a, b, label)
    if a ~= b then error((label or "assertEq") .. ": expected " .. tostring(b) .. ", got " .. tostring(a)) end
end
local function assertTrue(cond, label)
    if not cond then error((label or "assertTrue") .. " failed") end
end

local function makePlayer(x, y)
    local pid = makeEntity("player", x, y, { "player_unit" })
    EntityAddComponent2(pid, "ControlsComponent", { enabled = true, mButtonDownInteract = false })
    EntityAddComponent2(pid, "CharacterDataComponent", { is_on_ground = true, mVelocity = { 0, 0, _pair = true } })
    EntityAddComponent2(pid, "DamageModelComponent", { hp = 4, max_hp = 4, invulnerability_frames = 0 })
    return pid
end

local function makeState(loadout)
    local st = {
        resources = { metal = 9999, ceramic = 9999, resin = 9999, active = 9999, supermetal = 9999, superceramic = 9999, alchemy = 9999, arcane = 9999 },
        levels = { mech_hangar = 3 },
        mech = nil,
    }
    mechState.adopt(st)
    for pid, _ in pairs(catalog.parts) do
        st.mech.unlocked[pid] = true
        st.mech.stock[pid] = 5
    end
    st.mech.draft = loadout
    local ok, err = mechState.assembleActive(st)
    assertTrue(ok, "assemble failed: " .. tostring(err))
    return st
end

local function spawnPiloted(loadout, x, y)
    runtime.reset()
    loadedXmls = {}
    shotCalls = {}
    inflicted = {}
    keys = {}
    mouseDown = {}
    mouseJustDown = {}
    customRayFn = nil
    local st = makeState(loadout)
    local p = makePlayer(x or 100, y or 100)
    assertTrue(runtime.dropAt(st, p, x or 100, y or 100), "dropAt")
    assertTrue(runtime.embark(st, p), "embark")
    return st, p, runtime.activeUnit()
end

local function countXml(substr)
    local n = 0
    for _, rec in ipairs(loadedXmls) do
        if rec.file:find(substr, 1, true) then n = n + 1 end
    end
    return n
end

local function tick(st, p, steps)
    for _ = 1, (steps or 1) do
        frame = frame + 1
        runtime.preUpdate(st, p, false)
    end
end

-- =========================================================================
-- 1. Hand Weapons (Vulcan, Anvil, Furnace 6 pellets, Arclight EN, Railgun)
--    + Ballistic Mag/Reserve Split + R Reload + Lossless totalAmmoSnapshot
-- =========================================================================
do
    local st, p, u = spawnPiloted({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = "hw_furnace", shoulder = "sw_swarm",
    })
    local vDef = catalog.get("hw_vulcan")
    local initTotal = vDef.reserveMax
    local initReserve = initTotal - vDef.magSize
    assertEq(u.mag.primary, vDef.magSize, "vulcan initial mag")
    assertEq(u.ammo.primary, initReserve, "vulcan initial reserve")
    assertEq(weapons.totalAmmoSnapshot(u).primary, initTotal, "totalAmmoSnapshot lossless")

    -- Fire vulcan shots
    mouseDown[1] = true
    tick(st, p, 12)
    mouseDown[1] = false
    local firedVulcan = countXml("proj_vulcan.xml")
    assertTrue(firedVulcan >= 2, "vulcan fires rapid rounds")
    assertTrue(#shotCalls >= firedVulcan, "GameShootProjectile invoked for mech rounds")
    assertTrue(countXml("muzzle_flashes/mg.xml") >= firedVulcan, "vulcan spawns muzzle flash per shot")
    -- Confirm projectile cleanup flags enforced in Lua (prevents stuck impact sprites!)
    for _, rec in ipairs(loadedXmls) do
        if rec.file:find("proj_vulcan.xml", 1, true) then
            local pc = EntityGetFirstComponentIncludingDisabled(rec.id, "ProjectileComponent")
            assertEq(ComponentGetValue2(pc, "on_death_gfx_leave_sprite"), false, "on_death_gfx_leave_sprite disabled")
            assertEq(ComponentGetValue2(pc, "on_collision_remove_projectile"), false, "on_collision_remove_projectile disabled")
            break
        end
    end
    -- Confirm dynamic spread preview telemetry is live right after firing, then fades out after 45 frames
    local vLive = runtime.view(st, p)
    assertTrue(vLive.spreadPreview ~= nil and vLive.spreadPreview.alpha > 0.9, "spreadPreview active right after firing")
    assertTrue(vLive.spreadPreview.spreadDeg > 0, "spreadPreview exposes positive spreadDeg")
    guiImages = {}
    hud.draw({}, vLive, 640, 360, function(zh) return zh end)
    local rayCount = 0
    for _, im in ipairs(guiImages) do
        if im.img == "mods/noita_hideout/files/ui_spread_ray.png" then rayCount = rayCount + 1 end
    end
    assertEq(rayCount, 2, "mech HUD draws 2 gradient spread preview lines")
    assertEq(u.mag.primary, vDef.magSize - firedVulcan, "vulcan decrements mag")
    assertEq(weapons.totalAmmoSnapshot(u).primary, initTotal - firedVulcan, "snapshot tracks exact remaining")

    -- Let fade-out finish (45 frames) -> spread preview cleanly disappears!
    tick(st, p, 45)
    assertEq(runtime.view(st, p).spreadPreview, nil, "spreadPreview fades cleanly to nil when idle")

    -- Manual R reload restores mag from reserve (completes in 96f, before 180f Battlefield reserve regen kicks in)
    keys[21] = true
    tick(st, p, 1)
    keys[21] = false
    assertTrue(u.reloadTimer > 0, "R triggers reload")
    tick(st, p, 100)
    assertEq(u.reloadTimer, 0, "reload completes")
    assertEq(u.mag.primary, vDef.magSize, "mag refilled to magSize")
    assertEq(u.ammo.primary, initReserve - firedVulcan, "reserve deducted accurately")

    -- Swap to Bay (hw_furnace) with key [2] and fire 1 shotgun blast (6 pellets, 1 shell)
    keys[31] = true
    tick(st, p, 1)
    keys[31] = false
    assertEq(u.activeHand, "bay", "swapped to handBay")
    local magBefore = u.mag.bay
    loadedXmls = {}
    mouseDown[1] = true
    tick(st, p, 1)
    mouseDown[1] = false
    assertEq(countXml("proj_furnace.xml"), 6, "furnace fires 6 pellets per blast")
    assertEq(u.mag.bay, magBefore - 1, "furnace consumes 1 shell per blast")
end

-- Arclight (Energy, infinite ammo, EN drain) & Railgun (pierce + core charge) & Anvil
do
    local st, p, u = spawnPiloted({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_quad",
        booster = "boost_gale", core = "core_titan",
        handPrimary = "hw_arclight", handBay = "hw_railgun", shoulder = "sw_hammer",
    })
    local en0 = u.en
    mouseDown[1] = true
    tick(st, p, 1)
    mouseDown[1] = false
    assertEq(countXml("proj_arclight.xml"), 1, "arclight fires plasma bolt")
    assertTrue(u.en < en0, "arclight consumes EN")

    -- Swap to railgun & let arclight fireCd expire, then verify pierce + extra core charge
    keys[31] = true; tick(st, p, 1); keys[31] = false
    tick(st, p, 24)
    loadedXmls = {}
    local cc0 = vitals.read(u.chassis).coreCharge
    mouseDown[1] = true; tick(st, p, 1); mouseDown[1] = false
    assertEq(countXml("proj_railgun.xml"), 1, "railgun fires slug")
    assertEq(countXml("muzzle_flashes/rail.xml"), 1, "railgun spawns electric muzzle flash")
    local railRec = nil
    for _, rec in ipairs(loadedXmls) do
        if rec.file:find("proj_railgun.xml", 1, true) then railRec = rec; break end
    end
    local pc = EntityGetFirstComponentIncludingDisabled(railRec.id, "ProjectileComponent")
    assertEq(ComponentGetValue2(pc, "penetrate_entities"), true, "railgun pierces entities")
    assertTrue(vitals.read(u.chassis).coreCharge > cc0 + 1.5, "railgun grants boosted core charge")
end

do
    local st, p, u = spawnPiloted({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_anvil", handBay = nil, shoulder = "sw_hammer",
    })
    mouseDown[1] = true; tick(st, p, 1); mouseDown[1] = false
    assertEq(countXml("proj_anvil.xml"), 1, "anvil fires autocannon shell")
end

-- =========================================================================
-- 2. All 3 Shoulder Fixed Weapons (B Key — Concurrent with Hand Weapon!)
-- =========================================================================
-- 2a. sw_swarm (6 staggered homing missiles)
do
    local st, p, u = spawnPiloted({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_swarm",
    })
    local sh0 = u.ammo.shoulder
    keys[5] = true; mouseDown[1] = true
    tick(st, p, 1)
    keys[5] = false; mouseDown[1] = false
    tick(st, p, 22)
    assertEq(countXml("proj_swarm_missile.xml"), 6, "sw_swarm fires 6 staggered missiles")
    assertTrue(countXml("proj_vulcan.xml") >= 1, "hand weapon fires concurrently with B shoulder")
    assertEq(u.ammo.shoulder, sh0 - 1, "sw_swarm consumes 1 salvo charge")
end

-- 2b. sw_ciws (toggle ON/OFF, intercepts hostile projectile, spares friendly, shoots close enemy)
do
    local st, p, u = spawnPiloted({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_ciws",
    })
    -- Toggle CIWS ON with B
    keys[5] = true; tick(st, p, 1); keys[5] = false
    assertEq(u.ciwsActive, true, "CIWS toggled ON")

    -- Spawn hostile projectile + friendly projectile within 88px
    local hostileProj = makeEntity("enemy_bolt", u.x + 25, u.y - 20, { "projectile" })
    EntityAddComponent2(hostileProj, "ProjectileComponent", { mWhoShot = 99999, damage = 2.0 })
    local friendlyProj = makeEntity("ally_bolt", u.x + 20, u.y - 20, { "projectile", "projectile_player" })
    EntityAddComponent2(friendlyProj, "ProjectileComponent", { mWhoShot = p, damage = 1.0 })
    local enemy = makeEntity("hiisi", u.x + 60, u.y - 18, { "enemy" })

    tick(st, p, 14)
    assertEq(EntityGetIsAlive(hostileProj), false, "CIWS intercepts hostile projectile")
    assertEq(EntityGetIsAlive(friendlyProj), true, "CIWS spares friendly projectile")
    assertTrue(countXml("proj_ciws.xml") >= 1, "CIWS auto-bursts close enemy")
    assertTrue(EntityGetIsAlive(enemy), "enemy still tracked")

    -- Toggle OFF with B
    keys[5] = true; tick(st, p, 1); keys[5] = false
    assertEq(u.ciwsActive, false, "CIWS toggled OFF")
end

-- 2c. sw_hammer (heavy breaching shell)
do
    local st, p, u = spawnPiloted({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_hammer",
    })
    keys[5] = true; tick(st, p, 1); keys[5] = false
    assertEq(countXml("proj_hammer_shell.xml"), 1, "sw_hammer fires heavy breaching shell")
    assertTrue(u.shoulderCd > 5, "sw_hammer enters cooldown")
end

-- =========================================================================
-- 3. All 3 Arms Actives (RMB): Fire-Control Lock, Vortex Shield, Piledriver
-- =========================================================================
-- 3a. arms_marksman (Fire-Control Lock: 0 recoil + forced pierce)
do
    local st, p, u = spawnPiloted({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_swarm",
    })
    mouseDown[2] = true; tick(st, p, 1); mouseDown[2] = false
    assertEq(u.armsActiveKind, "fire_control_lock", "marksman activates fire_control_lock")
    loadedXmls = {}
    mouseDown[1] = true; tick(st, p, 1); mouseDown[1] = false
    assertEq(u.recoilPx, 0, "fire_control_lock zeroes hand recoil")
    local rec = nil
    for _, r in ipairs(loadedXmls) do
        if r.file:find("proj_vulcan.xml", 1, true) then rec = r; break end
    end
    local pc = EntityGetFirstComponentIncludingDisabled(rec.id, "ProjectileComponent")
    assertEq(ComponentGetValue2(pc, "penetrate_entities"), true, "fire_control_lock adds +1 pierce to vulcan")
end

-- 3b. arms_vortex (Hold RMB catches hostile projectiles, release reflects proj_vortex_return.xml)
do
    local st, p, u = spawnPiloted({
        body = "body_vanguard", arms = "arms_vortex", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_swarm",
    })
    mouseX, mouseY = u.x + 80, u.y - 26
    local hp1 = makeEntity("e_proj1", u.x + 28, u.y - 26, { "projectile" })
    EntityAddComponent2(hp1, "ProjectileComponent", { mWhoShot = 8888, damage = 2.0 })
    local hp2 = makeEntity("e_proj2", u.x + 30, u.y - 24, { "projectile" })
    EntityAddComponent2(hp2, "ProjectileComponent", { mWhoShot = 8888, damage = 2.5 })

    mouseDown[2] = true
    tick(st, p, 3)
    assertEq(u.vortexHeld, true, "vortex shield active while holding RMB")
    assertEq(u.vortexCaught, 2, "vortex caught 2 hostile projectiles")
    assertEq(EntityGetIsAlive(hp1), false, "hp1 caught and removed")
    assertEq(EntityGetIsAlive(hp2), false, "hp2 caught and removed")

    -- Release RMB -> launches reflected barrage
    mouseDown[2] = false
    tick(st, p, 1)
    assertEq(u.vortexHeld, false, "vortex released")
    assertEq(countXml("proj_vortex_return.xml"), 2, "vortex reflects 2 caught projectiles")
end

-- 3c. arms_piledriver (Lunge + heavy melee hit + rock-shattering breach)
do
    local st, p, u = spawnPiloted({
        body = "body_bastion", arms = "arms_piledriver", legs = "legs_tank",
        booster = "boost_breaker", core = "core_titan",
        handPrimary = "hw_anvil", handBay = nil, shoulder = "sw_hammer",
    })
    mouseX, mouseY = u.x + 80, u.y - 22
    local enemy = makeEntity("tank_enemy", u.x + 26, u.y - 22, { "enemy" })
    mouseDown[2] = true; tick(st, p, 1); mouseDown[2] = false
    assertEq(countXml("mech_breach_tank.xml"), 1, "piledriver triggers safe rock breach")
    assertTrue(#inflicted >= 1 and inflicted[1].msg == "mech_piledriver", "piledriver deals heavy melee damage")
    assertTrue(inflicted[1].dmg >= 10, "piledriver damage >= 250 hp (10 Noita units)")
    assertTrue(EntityGetIsAlive(enemy), "target entity tracked")
end

-- =========================================================================
-- 4. All 3 Body Actives (Q Key): Optical Camo, Electric Smoke, Reactive Overdrive
-- =========================================================================
-- 4a. body_recon (Optical Camo: alpha=0.24, aggro clear, breaks when firing)
do
    local st, p, u = spawnPiloted({
        body = "body_recon", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_swarm",
    })
    local enemy = makeEntity("scout_foe", u.x + 60, u.y - 16, { "enemy" })
    local aiComp = EntityAddComponent2(enemy, "AnimalAIComponent", { mGreatestPrey = p })
    keys[20] = true; tick(st, p, 1); keys[20] = false
    assertEq(u.bodyActiveKind, "optical_camo", "recon activates optical_camo")
    assertEq(u.rig.meta.lastPose.alpha, 0.24, "rig alpha drops to 0.24 cloaked")
    tick(st, p, 12)
    assertEq(ComponentGetValue2(aiComp, "mGreatestPrey"), 0, "optical camo drops enemy aggro")
    -- Firing breaks cloak immediately!
    mouseDown[1] = true; tick(st, p, 1); mouseDown[1] = false
    assertEq(u.bodyActiveKind, nil, "firing breaks optical camo")
    assertEq(u.rig.meta.lastPose.alpha, 1.0, "rig returns to full opacity")
end

-- 4b. body_vanguard (Electric Smoke: 0.55 mitigation, clears hostile proj, zaps enemies)
do
    local st, p, u = spawnPiloted({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_swarm",
    })
    local enemy = makeEntity("smoke_foe", u.x + 25, u.y - 14, { "enemy" })
    local hp = makeEntity("smoke_proj", u.x + 20, u.y - 14, { "projectile" })
    EntityAddComponent2(hp, "ProjectileComponent", { mWhoShot = 7777, damage = 1.0 })

    keys[20] = true; tick(st, p, 1); keys[20] = false
    assertEq(u.bodyActiveKind, "electric_smoke", "vanguard deploys electric smoke")
    assertEq(vitals.read(u.chassis).mitMult, 0.55, "cross-VM mitigation = 0.55 inside smoke")

    -- Verify cross-VM damage reduction (4.0 engine = 100 raw -> 55 actual!)
    local sh0 = vitals.read(u.chassis).shield
    vitals.applyDamage(u.chassis, 4.0, "test_smoke")
    assertEq(vitals.read(u.chassis).shield, sh0 - 55, "electric smoke reduces incoming damage by 45%")

    tick(st, p, 16)
    assertEq(EntityGetIsAlive(hp), false, "electric smoke clears hostile projectile")
    assertTrue(#inflicted >= 1 and inflicted[1].msg == "mech_electric_smoke", "electric smoke zaps nearby enemy")
    assertTrue(EntityGetIsAlive(enemy), "enemy tracked")
end

-- 4c. body_bastion (Reactive Overdrive: 0.40 mitigation, stores dmg, Q early detonation blast!)
do
    local st, p, u = spawnPiloted({
        body = "body_bastion", arms = "arms_piledriver", legs = "legs_tank",
        booster = "boost_breaker", core = "core_titan",
        handPrimary = "hw_anvil", handBay = nil, shoulder = "sw_hammer",
    })
    local enemy = makeEntity("blast_foe", u.x + 35, u.y - 14, { "enemy" })
    keys[20] = true; tick(st, p, 1); keys[20] = false; tick(st, p, 1)
    assertEq(u.bodyActiveKind, "reactive_armor", "bastion activates reactive_armor")
    assertEq(vitals.read(u.chassis).mitMult, 0.40, "cross-VM mitigation = 0.40")

    vitals.applyDamage(u.chassis, 8.0, "test_reactive") -- 8.0 engine = 200 raw stored, only 80 taken (40%)
    assertEq(vitals.read(u.chassis).reactiveStored, 200, "reactive overdrive stores incoming raw damage")

    -- Press Q again for early detonation shockwave!
    keys[20] = true; tick(st, p, 1); keys[20] = false
    assertEq(u.bodyActiveKind, nil, "early Q detonates reactive overdrive")
    assertTrue(#inflicted >= 1 and inflicted[1].msg == "mech_reactive_blast", "reactive blast damages enemy")
    assertTrue(inflicted[1].dmg > 10, "reactive blast scales with stored damage")
    assertTrue(EntityGetIsAlive(enemy), "enemy tracked")
end

-- =========================================================================
-- 5. All 3 Core Ultimates (C at 100% Core Charge)
-- =========================================================================
-- 5a. core_pulse (Overdrive Core: infinite EN + 2x cooldowns)
do
    local st, p, u = spawnPiloted({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_arclight", handBay = nil, shoulder = "sw_swarm",
    })
    vitals.addCoreCharge(u.chassis, 100)
    u.en = 10
    u.shoulderCd = 10.0
    keys[6] = true; tick(st, p, 1); keys[6] = false
    assertEq(u.coreActiveKind, "overdrive_core", "core_pulse activates overdrive_core")
    assertEq(vitals.read(u.chassis).coreCharge, 0, "core charge consumed")
    assertEq(u.en, u.enMax, "overdrive core refills & locks EN to max")
    tick(st, p, 60)
    assertTrue(u.shoulderCd < 8.1, "overdrive core accelerates cooldown >= 2x speed")
end

-- 5b. core_ares (Salvo Core: 24 homing missiles)
do
    local st, p, u = spawnPiloted({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_ares",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_swarm",
    })
    vitals.addCoreCharge(u.chassis, 100)
    loadedXmls = {}
    keys[6] = true; tick(st, p, 1); keys[6] = false
    assertEq(u.coreActiveKind, "salvo_core", "core_ares activates salvo_core")
    tick(st, p, 220)
    assertEq(countXml("proj_swarm_missile.xml"), 24, "salvo_core fires 24 homing missiles")
end

-- 5c. core_titan (Laser Core: continuous piercing laser beam stream)
do
    local st, p, u = spawnPiloted({
        body = "body_bastion", arms = "arms_piledriver", legs = "legs_tank",
        booster = "boost_breaker", core = "core_titan",
        handPrimary = "hw_anvil", handBay = nil, shoulder = "sw_hammer",
    })
    vitals.addCoreCharge(u.chassis, 100)
    loadedXmls = {}
    keys[6] = true; tick(st, p, 1); keys[6] = false
    assertEq(u.coreActiveKind, "laser_core", "core_titan activates laser_core")
    tick(st, p, 30)
    assertTrue(countXml("proj_core_laser.xml") >= 14, "laser_core fires continuous piercing beams")
end

-- =========================================================================
-- 6. Titanfall Doomed Nuclear Eject (C while Doomed!)
-- =========================================================================
do
    local st, p, u = spawnPiloted({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_swarm",
    })
    vitals.applyDamage(u.chassis, 99999, "lethal_hit")
    assertEq(vitals.read(u.chassis).doomed, true, "mech enters doomed state")

    loadedXmls = {}
    keys[6] = true; tick(st, p, 1); keys[6] = false
    assertEq(countXml("proj_nuclear_eject.xml"), 1, "C while Doomed spawns nuclear eject blast")
    assertEq(runtime.isPiloting(p), false, "pilot ejected from mech")
    assertEq(st.mech.active, false, "mech marked destroyed after nuclear eject")
    assertEq(st.mech.unlocked.body_vanguard, true, "all blueprints preserved after nuclear eject")
    local pCd = EntityGetFirstComponentIncludingDisabled(p, "CharacterDataComponent")
    local _, pvy = ComponentGetValue2(pCd, "mVelocity")
    assertEq(pvy, -440, "nuclear eject launches pilot skyward at vy=-440")
    local guard = EntityGetFirstComponentIncludingDisabled(p, "VariableStorageComponent", "nh_tactical_dash_guard")
    assertTrue(guard ~= nil and ComponentGetValue2(guard, "value_int") == frame + 75, "nuclear eject grants 75 iframes via nh_tactical_dash_guard")
end

-- =========================================================================
-- 7. Automatic 20-28px High-Step Obstacle Climbing (tryMechStepUp)
-- =========================================================================
do
    local function setStepWall(stepX, stepTopY, ceilY)
        customRayFn = function(x1, y1, x2, y2)
            if ceilY and math.min(y1, y2) <= ceilY then return true, x1, ceilY end
            if x1 == x2 then
                if x1 >= stepX and y2 >= stepTopY then return true, x1, math.max(y1, stepTopY) end
                return false, x2, y2
            else
                if y1 >= stepTopY and math.max(x1, x2) >= stepX then return true, stepX, y1 end
                return false, x2, y2
            end
        end
    end

    -- 7a. Biped climbs a 24px solid step cleanly over 3-4 frames
    local st, p, u = spawnPiloted({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_swarm",
    }, 100, 100)
    local stepTopY = (u.y + 2) - 24
    setStepWall(106, stepTopY)
    keys[7] = true -- D (walk right)
    tick(st, p, 4)
    keys[7] = false
    assertTrue(u.y <= stepTopY - 2, "biped climbed 24px step smoothly (u.y=" .. tostring(u.y) .. ", top=" .. tostring(stepTopY) .. ")")
    assertTrue(u.x > 100, "biped advanced onto ledge")

    -- 7b. Tank treads also climb a 24px step smoothly
    local stT, pT, uT = spawnPiloted({
        body = "body_bastion", arms = "arms_piledriver", legs = "legs_tank",
        booster = "boost_breaker", core = "core_titan",
        handPrimary = "hw_anvil", handBay = nil, shoulder = "sw_hammer",
    }, 100, 100)
    stepTopY = (uT.y + 2) - 24
    setStepWall(106, stepTopY)
    keys[7] = true; tick(stT, pT, 4); keys[7] = false
    assertTrue(uT.y <= stepTopY - 2, "tank treads climbed 24px step smoothly")

    -- 7c. 40px sheer cliff is REJECTED (no wall climbing!)
    local stC, pC, uC = spawnPiloted({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_swarm",
    }, 100, 100)
    local cliffStartY = uC.y
    setStepWall(106, (cliffStartY + 2) - 40) -- 40px sheer cliff > 28px maxStep!
    keys[7] = true; tick(stC, pC, 3); keys[7] = false
    assertEq(uC.y, cliffStartY, "40px sheer cliff rejected by step climber")

    -- 7d. 20px step with low ceiling overhead is REJECTED (no ceiling clip!)
    local stH, pH, uH = spawnPiloted({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_swarm",
    }, 100, 100)
    local ceilStartY = uH.y
    setStepWall(106, (ceilStartY + 2) - 20, ceilStartY - 18) -- ceiling blocks headroom!
    keys[7] = true; tick(stH, pH, 3); keys[7] = false
    assertEq(uH.y, ceilStartY, "low ceiling blocks step climb safely")
end

-- =========================================================================
-- 8. Stage 4 HUD Rendering Verification
-- =========================================================================
do
    local st, p, u = spawnPiloted({
        body = "body_vanguard", arms = "arms_vortex", legs = "legs_biped",
        booster = "boost_gale", core = "core_titan",
        handPrimary = "hw_vulcan", handBay = "hw_railgun", shoulder = "sw_ciws",
    })
    u.ciwsActive = true
    u.armsActiveKind = "vortex_shield"
    u.vortexCaught = 3
    u.coreActiveKind = "overdrive_core"
    u.coreActiveTimer = 300
    local v = runtime.view(st, p)
    assertEq(v.ciwsActive, true, "view exposes ciwsActive")
    assertEq(v.vortexCaught, 3, "view exposes vortexCaught")
    assertEq(v.coreActiveKind, "overdrive_core", "view exposes coreActiveKind")
    guiTexts = {}
    hud.draw({}, v, 640, 360, function(zh) return zh end)
    local joined = table.concat(guiTexts, " | ")
    assertTrue(joined:find("[ON]", 1, true) ~= nil, "HUD renders CIWS [ON]")
    assertTrue(joined:find("漩涡x3", 1, true) ~= nil, "HUD renders Vortex caught count")
    assertTrue(joined:find("[核心", 1, true) ~= nil, "HUD renders active Core badge")

    -- Reloading state & Doomed state
    u.reloadTimer = 45; u.reloadMax = 90
    vitals.applyDamage(u.chassis, 99999, "doom_hud")
    v = runtime.view(st, p)
    guiTexts = {}
    hud.draw({}, v, 640, 360, function(zh) return zh end)
    joined = table.concat(guiTexts, " | ")
    assertTrue(joined:find("装填", 1, true) ~= nil, "HUD renders reload bar")
    assertTrue(joined:find("[E弹/C核]", 1, true) ~= nil, "HUD renders Doomed [E弹/C核] alarm")
end

print("mech_stage4_combat_spec PASS")
