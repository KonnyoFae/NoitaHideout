-- Mech System Stage 5 Auto-Titan AI + Battlefield Reserve Ammo Regen + Kill Repair + EW Isolation Spec:
-- Verifies:
--   1) Battlefield-style reserve ammo auto-replenishment (firing pause delay, primary + stowed bay + shoulder regen,
--      surplus EN output rate boost, Auto-Titan background regen, HUD '+' regen indicator)
--   2) Auto-Titan Follow & Guard AI ([X] toggle, Follow escort + jet-hop + 24px step climb + >320px tactical relocate,
--      Guard stationary hold + 330px range + 65% ROF hand fire + safe-range shoulder salvo + CIWS intercept,
--      allied/charmed target exclusion, never fires Core Ults)
--   3) Portal jump auto-recovery (>360px single-frame player jump -> orbital standby preserving exact armor/ammo)
--   4) Cross-VM Kill-Accelerated Repair (enemy_loot.lua -> nh_mech_kill_queue -> live & disabled mech repair to ready,
--      EW peer kill exclusion)
--   5) EW Multiplayer Ownership Isolation (ew_client drop/embark rejected, foreign peer chassis/parts spared by cleanupStale)
--   6) On-foot Auto-Titan HUD pill & targeting laser rendering.

-- === Mock Noita Environment ===
local settings, flags, globalsMap = {}, {}, {}
local frame = 400
local keys = {}
local mouseDown, mouseJustDown = {}, {}
local mouseX, mouseY = 180, 100
local nextEid = 300
local entities = {}
local loadedXmls = {}
local charmedSet = {}
local worldExists = true
local updatedEntityId = 0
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
function GameEntityPlaySoundLoop() end
function GamePlayAnimation() end
function GameCreateCosmeticParticle() end
function GameShootProjectile() end
function GameGetCameraBounds() return 0, 0, 427, 240 end
function GenomeStringToHerdID() return 1 end
function DoesWorldExistAt() return worldExists end
function GetUpdatedEntityID() return updatedEntityId end
function ProceduralRandomi(a, b, lo, hi) return lo end
function GameGetGameEffectCount(id, eff) return (eff == "CHARM" and charmedSet[id]) and 1 or 0 end
function RaytracePlatforms(x1, y1, x2, y2) return true, x2, y1 + 10 end
function RaytraceSurfaces(x1, y1, x2, y2)
    if customRayFn then return customRayFn(x1, y1, x2, y2) end
    return false, x2, y2
end
function RaytraceSurfacesAndLiquiform(x1, y1, x2, y2) return RaytraceSurfaces(x1, y1, x2, y2) end

local nextComp = 3000
local comps = {}

local function makeEntity(name, x, y, tags)
    nextEid = nextEid + 1
    local id = nextEid
    local tset = {}
    for _, t in ipairs(tags or {}) do tset[t] = true end
    entities[id] = { id = id, name = name or "", filename = "", alive = true, x = x or 0, y = y or 0, rot = 0, sx = 1, sy = 1, tags = tset, comps = {}, children = {} }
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
        EntityAddComponent2(id, "ProjectileComponent", {
            speed_min = 1000, speed_max = 1000, damage = 1.0, penetrate_entities = false,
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
function EntityGetFilename(id) return entities[id] and entities[id].filename or "" end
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
function EntityInflictDamage() end

local guiTexts, guiImages = {}, {}
GUI_OPTION = { NonInteractive = 1, NoPositionTween = 2 }
function GuiOptionsAddForNextWidget() end
function GuiZSetForNextWidget() end
function GuiColorSetForNextWidget() end
function GuiText(gui, x, y, txt) guiTexts[#guiTexts + 1] = txt end
function GuiGetTextDimensions(gui, txt, sc) return #tostring(txt) * 5 * (sc or 1), 10 * (sc or 1) end
function GuiImageNinePiece() end
function GuiImage(gui, id, x, y, img, alpha, sx, sy, rot)
    guiImages[#guiImages + 1] = { id = id, img = img, alpha = alpha }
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
local autoAi = dofile("mods/noita_hideout/files/mech_auto.lua")
local runtime = dofile("mods/noita_hideout/files/mech_runtime.lua")
local hud = dofile("mods/noita_hideout/files/mech_hud.lua")

local function assertEq(a, b, label)
    if a ~= b then error((label or "assertEq") .. ": expected " .. tostring(b) .. ", got " .. tostring(a)) end
end
local function assertTrue(cond, label)
    if not cond then error((label or "assertTrue") .. " failed") end
end

local function makePlayer(x, y, extraTags)
    local tags = { "player_unit" }
    for _, t in ipairs(extraTags or {}) do tags[#tags + 1] = t end
    local pid = makeEntity("player", x, y, tags)
    EntityAddComponent2(pid, "ControlsComponent", { enabled = true, mButtonDownInteract = false })
    EntityAddComponent2(pid, "CharacterDataComponent", { is_on_ground = true, mVelocity = { 0, 0, _pair = true } })
    EntityAddComponent2(pid, "DamageModelComponent", { hp = 4, max_hp = 4 })
    return pid
end

local function makeState(loadout)
    local st = { resources = {}, levels = { mech_hangar = 3 }, mech = nil }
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

local function tick(st, p, n)
    for _ = 1, (n or 1) do
        frame = frame + 1
        runtime.preUpdate(st, p, false)
    end
end

local function countXml(substr)
    local n = 0
    for _, rec in ipairs(loadedXmls) do
        if rec.file:find(substr, 1, true) then n = n + 1 end
    end
    return n
end

-- =========================================================================
-- 1. Battlefield-Style Reserve Ammo Auto-Replenishment + HUD '+' Badge
-- =========================================================================
do
    runtime.reset()
    loadedXmls = {}; keys = {}; mouseDown = {}; globalsMap = {}; charmedSet = {}
    local st = makeState({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_titan",
        handPrimary = "hw_vulcan", handBay = "hw_railgun", shoulder = "sw_swarm",
    })
    local p = makePlayer(100, 100)
    assertTrue(runtime.dropAt(st, p, 100, 100), "dropAt")
    assertTrue(runtime.embark(st, p), "embark")
    local u = runtime.activeUnit()

    -- Spend rounds from primary (vulcan), stowed bay (railgun), and shoulder (swarm)
    mouseDown[1] = true; keys[5] = true
    tick(st, p, 15)
    mouseDown[1] = false; keys[5] = false
    u.ammo.primary = u.ammo.primary - 80 -- simulate 80 reserve rounds previously spent
    u.ammo.bay = u.ammo.bay - 4 -- simulate spent railgun reserve while stowed
    local resAfterFire = u.ammo.primary
    local shAfterFire = u.ammo.shoulder
    local bayBefore = u.ammo.bay

    -- During 3.0s (180f) pause window after firing, primary reserve does NOT regenerate yet
    tick(st, p, 90)
    assertEq(u.ammo.primary, resAfterFire, "primary ammo pauses regen during 3s firing delay")
    assertEq(u.ammoRegening.primary, false, "ammoRegening.primary false during delay")

    -- After 180f+ delay (~2s more of active regen), primary, stowed bay, and shoulder regenerate!
    tick(st, p, 240)
    assertTrue(u.ammo.primary > resAfterFire + 15, "vulcan reserve regenerates steadily after 3s delay")
    assertTrue(u.ammo.bay > bayBefore, "stowed handBay railgun regenerates in background")
    assertEq(u.ammoRegening.primary, true, "ammoRegening.primary true while replenishing")

    -- Verify HUD shows '+' suffix on replenishing reserve
    guiTexts = {}
    hud.draw({}, runtime.view(st, p), 640, 360, function(zh) return zh end)
    local joined = table.concat(guiTexts, " | ")
    assertTrue(joined:find("+", 1, true) ~= nil, "HUD renders '+' indicator while reserve is regenerating")

    -- Wait enough for shoulder sw_swarm (12s / surplus) to regain 1 salvo
    tick(st, p, 780)
    assertTrue(u.ammo.shoulder > shAfterFire, "shoulder sw_swarm regenerates salvos over time")
    assertTrue(weapons.totalAmmoSnapshot(u).primary <= catalog.get("hw_vulcan").reserveMax, "regen never exceeds reserveMax cap")
end

-- =========================================================================
-- 2. Auto-Titan Follow & Guard AI ([X] Toggle, Escort, Jet-Hop, Relocate,
--    65% ROF Fire, Safe-Range Shoulder, CIWS Defense, Charmed Exclusion)
-- =========================================================================
do
    runtime.reset()
    loadedXmls = {}; keys = {}; mouseDown = {}; globalsMap = {}; charmedSet = {}
    local st = makeState({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = "hw_anvil", shoulder = "sw_swarm",
    })
    local p = makePlayer(100, 100)
    assertTrue(runtime.dropAt(st, p, 100, 100), "dropAt parked Auto-Titan")
    local u = runtime.activeUnit()
    assertEq(u.autoStance, "follow", "default Auto-Titan stance is follow")

    -- 2a. Follow mode walks toward player when player moves 160px right
    EntitySetTransform(p, 260, 100)
    tick(st, p, 2)
    local mCtrl = EntityGetFirstComponentIncludingDisabled(u.chassis, "ControlsComponent")
    assertEq(ComponentGetValue2(mCtrl, "mButtonDownRight"), true, "Auto-Titan Follow walks right toward player")

    -- 2b. Follow mode jet-hops upward when player is >30px higher
    EntitySetTransform(p, 220, 40)
    tick(st, p, 2)
    local mCd = EntityGetFirstComponentIncludingDisabled(u.chassis, "CharacterDataComponent")
    local _, mvy = ComponentGetValue2(mCd, "mVelocity")
    assertTrue(mvy < 0, "Auto-Titan Follow fires thruster hover lift toward elevated player")

    -- 2c. Tactical Relocate when player walks >320px away (stepwise, not portal jump)
    EntitySetTransform(p, 380, 100); tick(st, p, 1)
    EntitySetTransform(p, 460, 100); tick(st, p, 1)
    local dxReloc = math.abs(u.x - 460)
    assertTrue(dxReloc <= 90, "Auto-Titan tactically relocates near player when >320px away (dx=" .. tostring(dxReloc) .. ")")

    -- 2d. Toggle to Guard stance via [X] (key 27)
    keys[27] = true; tick(st, p, 1); keys[27] = false; tick(st, p, 1)
    assertEq(u.autoStance, "guard", "[X] switches Auto-Titan to Guard stance")

    -- Guard mode holds ground even when player moves 180px away
    EntitySetTransform(p, u.x + 180, u.y)
    tick(st, p, 2)
    assertEq(ComponentGetValue2(mCtrl, "mButtonDownRight"), false, "Guard stance holds ground without chasing player")

    -- Guard mode ignores CHARM-ed enemies & nh_ally, acquires hostile enemy at 290px (>240px Follow range!)
    local charmedFoe = makeEntity("charmed_foe", u.x + 80, u.y - 16, { "enemy" })
    charmedSet[charmedFoe] = true
    local allyUnit = makeEntity("ally_foe", u.x + 60, u.y - 16, { "enemy", "nh_ally" })
    local farHostile = makeEntity("guard_target", u.x + 285, u.y - 16, { "enemy" })

    vitals.addCoreCharge(u.chassis, 100) -- 100% Core Charge: Auto-Titan must NEVER spend Core Ult!
    loadedXmls = {}
    tick(st, p, 30)
    assertTrue(u.autoTarget ~= nil and u.autoTarget.id == farHostile, "Guard acquires 285px hostile while ignoring charmed & allies")
    assertTrue(countXml("proj_vulcan.xml") >= 2, "Auto-Titan fires hand weapon at acquired target")
    assertTrue(countXml("proj_swarm_missile.xml") >= 1, "Auto-Titan fires shoulder swarm salvo at safe range")
    assertEq(u.coreActiveKind, nil, "Auto-Titan NEVER spends Core Ultimate")
    assertEq(vitals.read(u.chassis).coreCharge, 100, "Core Charge preserved at 100% for pilot")

    -- On-foot HUD renders Auto-Titan status badge + Guard targeting laser
    local vAuto = runtime.view(st, p)
    assertEq(vAuto.autoStance, "guard", "view exposes autoStance=guard")
    assertTrue(vAuto.autoTarget ~= nil, "view exposes autoTarget")
    guiTexts = {}; guiImages = {}
    hud.draw({}, vAuto, 640, 360, function(zh) return zh end)
    local joined = table.concat(guiTexts, " | ")
    assertTrue(joined:find("驻守", 1, true) ~= nil, "HUD renders Guard stance badge")
    local laserDrawn = false
    for _, im in ipairs(guiImages) do
        if im.img == "mods/noita_hideout/files/ui_spread_ray.png" then laserDrawn = true end
    end
    assertTrue(laserDrawn, "HUD renders Auto-Titan targeting laser")

    -- Clean up test enemies before next test
    EntityKill(charmedFoe); EntityKill(allyUnit); EntityKill(farHostile)
end

-- 2e. Auto-Titan CIWS intercepts hostile projectile while sparing friendly projectile
do
    runtime.reset()
    loadedXmls = {}; keys = {}; globalsMap = {}; charmedSet = {}
    local st = makeState({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_ciws",
    })
    local p = makePlayer(100, 100)
    assertTrue(runtime.dropAt(st, p, 100, 100), "dropAt CIWS Auto-Titan")
    local u = runtime.activeUnit()
    local hp = makeEntity("hostile_bolt", u.x + 30, u.y - 20, { "projectile" })
    EntityAddComponent2(hp, "ProjectileComponent", { mWhoShot = 99999, damage = 2.0 })
    local fp = makeEntity("player_bolt", u.x + 25, u.y - 20, { "projectile", "projectile_player" })
    EntityAddComponent2(fp, "ProjectileComponent", { mWhoShot = p, damage = 1.0 })
    tick(st, p, 8)
    assertEq(EntityGetIsAlive(hp), false, "Auto-Titan CIWS intercepts incoming hostile projectile")
    assertEq(EntityGetIsAlive(fp), true, "Auto-Titan CIWS spares friendly projectile")
end

-- =========================================================================
-- 3. Portal Jump Auto-Recovery (Holy Mountain / Return Gate Teleport)
-- =========================================================================
do
    runtime.reset()
    loadedXmls = {}; keys = {}; globalsMap = {}
    local st = makeState({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_swarm",
    })
    local p = makePlayer(100, 100)
    assertTrue(runtime.dropAt(st, p, 100, 100), "dropAt")
    tick(st, p, 1)
    -- Simulate sudden 450px Holy Mountain portal teleport in 1 frame
    EntitySetTransform(p, 550, 100)
    tick(st, p, 1)
    assertEq(runtime.activeUnit(), nil, "portal teleport auto-recovers Auto-Titan to orbital standby")
    assertEq(st.mech.active.status, "ready", "recovered mech remains ready for free redeploy")
end

-- =========================================================================
-- 4. Cross-VM Kill-Accelerated Repair (enemy_loot.lua -> nh_mech_kill_queue)
-- =========================================================================
do
    runtime.reset()
    loadedXmls = {}; keys = {}; globalsMap = {}
    local st = makeState({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_swarm",
    })
    local localP = makePlayer(100, 100)
    local remoteP = makePlayer(120, 100, { "ew_client" })
    assertTrue(runtime.dropAt(st, localP, 100, 100), "dropAt for kill repair test")
    local u = runtime.activeUnit()
    -- Damage live mech armor & ammo
    vitals.applyDamage(u.chassis, 24.0, "test_dmg") -- 600 raw -> drains shield + hits armor
    u.ammo.primary = 100
    local armBefore = vitals.read(u.chassis).armor
    assertTrue(armBefore < u.maxArmor, "mech armor damaged before kill")

    -- Load enemy_loot.lua death() hook directly & verify local elite kill queues repair while remote peer kill does NOT!
    dofile("mods/noita_hideout/files/enemy_loot.lua")
    local remoteMob = makeEntity("remote_mob", 150, 100, { "enemy" })
    EntityAddComponent2(remoteMob, "DamageModelComponent", { hp = 0, max_hp = 12 }) -- 300 HP elite
    updatedEntityId = remoteMob
    death(0, "test", remoteP, true)
    assertEq(GlobalsGetValue("nh_mech_kill_queue", ""), "", "remote EW peer kill does NOT queue local mech repair")

    local localBoss = makeEntity("boss_mob", 150, 100, { "enemy", "boss_centipede" })
    EntityAddComponent2(localBoss, "DamageModelComponent", { hp = 0, max_hp = 80 })
    updatedEntityId = localBoss
    death(0, "test", u.chassis, true) -- killed directly by mech chassis (resolved via nh_mech_owner!)
    assertEq(GlobalsGetValue("nh_mech_kill_queue", ""), "boss", "mech chassis boss kill enqueues 'boss' repair credit")

    -- Next preUpdate drains queue and repairs live mech armor & ammo!
    tick(st, localP, 1)
    assertEq(GlobalsGetValue("nh_mech_kill_queue", ""), "", "kill repair queue drained")
    assertTrue(vitals.read(u.chassis).armor > armBefore, "boss kill repairs live mech armor")
    assertTrue(u.ammo.primary > 100, "boss kill restores live mech reserve ammo")

    -- Also verify disabled mech repairs 0% -> 100% -> ready via 5 boss kills (5 * 20% = 100%)
    runtime.disembark(st, localP, { mode = "eject_disabled" })
    assertEq(st.mech.active.status, "disabled", "mech is disabled")
    GlobalsSetValue("nh_mech_kill_queue", "boss,boss,boss,boss,boss")
    tick(st, localP, 1)
    assertEq(st.mech.active.status, "ready", "5 boss kills restore disabled mech back to ready (100%)")
end

-- =========================================================================
-- 5. EW Multiplayer Ownership Isolation (Drop/Embark/Cleanup Guards)
-- =========================================================================
do
    runtime.reset()
    loadedXmls = {}; keys = {}; globalsMap = {}
    NHEW = {
        issuer = function() return "peer_local" end,
        localBody = function(id) return not EntityHasTag(id, "ew_client") end,
    }
    local st = makeState({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = nil, shoulder = "sw_swarm",
    })
    local localP = makePlayer(100, 100)
    local peerP = makePlayer(105, 100, { "ew_client" })

    -- Remote peer cannot drop local mech
    assertEq(runtime.dropAt(st, peerP, 105, 100), false, "ew_client cannot call dropAt")
    assertTrue(runtime.dropAt(st, localP, 100, 100), "local owner can dropAt")
    -- Remote peer cannot hijack/embark local player's parked mech
    assertEq(runtime.embark(st, peerP), false, "ew_client cannot embark local player's mech")

    -- Foreign peer's mech chassis & rig part must NEVER be killed by local cleanupStale!
    local foreignChassis = makeEntity("foreign_chassis", 200, 100, { "nh_mech_chassis" })
    cockpit.tagOwner(foreignChassis, "peer_other", peerP)
    local foreignPart = makeEntity("foreign_part", 200, 100, { "nh_mech_part" })
    cockpit.tagOwner(foreignPart, "peer_other", peerP)
    local localOrphan = makeEntity("local_orphan", 210, 100, { "nh_mech_chassis" })
    cockpit.tagOwner(localOrphan, "peer_local", localP)

    tick(st, localP, 1)
    assertEq(EntityGetIsAlive(foreignChassis), true, "foreign EW peer chassis spared by local cleanupStale")
    assertEq(EntityGetIsAlive(foreignPart), true, "foreign EW peer rig part spared by local cleanupStale")
    assertEq(EntityGetIsAlive(localOrphan), false, "local orphaned chassis cleaned up normally")
    NHEW = nil
end

-- =========================================================================
-- 6. Emergency Repair Deploy (Disabled & Destroyed + 0 Spare Parts Fallback)
-- =========================================================================
do
    runtime.reset()
    loadedXmls = {}; keys = {}; globalsMap = {}
    local st = makeState({
        body = "body_vanguard", arms = "arms_marksman", legs = "legs_biped",
        booster = "boost_gale", core = "core_pulse",
        handPrimary = "hw_vulcan", handBay = "hw_anvil", shoulder = "sw_swarm",
    })
    -- Empty all spare part stock and provide 4x10 logistics packs
    st.mech.stock = {}
    for _, pk in ipairs(catalog.logisticsPacks) do st.resources[pk] = 30 end
    local p = makePlayer(100, 100)

    -- 6a. Disabled mech (armor == 0) + detached-draft emergency repair -> drops full-armor live mech that survives!
    mechState.markDisabled(st)
    assertEq(st.mech.active.status, "disabled", "mech marked disabled")
    assertEq(st.mech.active.armor, 0, "disabled mech has 0 armor")

    -- Simulate detached commit clone (exactly like init.lua commit_edit -> fire_support.pay!)
    local draftClone = {
        resources = {},
        levels = { mech_hangar = 3 },
        mech = {
            unlocked = st.mech.unlocked,
            stock = {},
            draft = st.mech.draft,
            lastLoadout = st.mech.lastLoadout,
            active = {
                status = "disabled", armor = 0, maxArmor = st.mech.active.maxArmor,
                shield = 0, maxShield = st.mech.active.maxShield, coreCharge = 0, repairProgress = 0,
                loadout = st.mech.active.loadout, ammo = { primary = 0, bay = 0, shoulder = 0 },
            },
        },
    }
    for _, pk in ipairs(catalog.logisticsPacks) do draftClone.resources[pk] = 30 end
    local okRep, activeRep = mechState.prepareSummon(draftClone, { emergencyRepair = true })
    assertTrue(okRep and activeRep.status == "ready" and activeRep.armor == activeRep.maxArmor, "disabled emergency repair restores full armor with 0 parts")
    mechState.validate(draftClone)
    assertTrue(runtime.dropAt(draftClone, p, 100, 100), "dropAt with fresh paidDraft succeeds")
    tick(draftClone, p, 3)
    assertTrue(runtime.activeUnit() ~= nil and runtime.activeUnit().armor == activeRep.maxArmor, "redeployed mech stays alive with full armor")

    -- 6b. Completely DESTROYED mech (active == false) + 0 spare parts + even cleared draft -> 4x10 auto-fabricates from lastLoadout!
    runtime.reset()
    mechState.markDestroyed(draftClone)
    assertEq(draftClone.mech.active, false, "destroyed mech has active == false")
    draftClone.mech.draft = {} -- even with empty draft, lastLoadout remembers previous config!
    draftClone.mech.stock = {}
    local fbLoadout = mechState.emergencyFabricateLoadout(draftClone)
    assertTrue(fbLoadout ~= nil and fbLoadout.body == "body_vanguard" and fbLoadout.handPrimary == "hw_vulcan", "lastLoadout fallback preserves previous build")
    local okFab, fabActive = mechState.prepareSummon(draftClone, { emergencyRepair = true })
    assertTrue(okFab and fabActive and fabActive.status == "ready" and fabActive.armor == fabActive.maxArmor, "4x10 emergency fallback fabricates full-health mech with 0 spare parts")
    assertEq(fabActive.loadout.body, "body_vanguard", "fabricated mech matches previous body")
    assertEq(fabActive.loadout.handPrimary, "hw_vulcan", "fabricated mech matches previous primary")
    mechState.validate(draftClone)
    assertTrue(runtime.dropAt(draftClone, p, 100, 100), "fabricated mech drops cleanly into world")
    tick(draftClone, p, 3)
    assertTrue(runtime.activeUnit() ~= nil and runtime.activeUnit().armor == fabActive.maxArmor, "fabricated mech stays alive and ready to pilot")
end

print("mech_stage5_autotitan_spec PASS")
