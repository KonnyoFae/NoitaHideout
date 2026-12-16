-- Mech System Stage 3 Independent Vehicle Entity Runtime Spec:
-- Verifies:
--   1) Center default Support Call Menu category == 3 (Mech: mech_drop & mech_emergency_drop)
--   2) Titanfall drop -> independent physical mech_chassis.xml + 6s Dome Shield + 7-layer z_index 0.26..0.44 rig
--   3) [E] Embark -> True Seat-in-Chest occlusion (ZERO player SpriteComponent edits, native player ControlsComponent
--      disabled, cape resting_distance=0.1 without disabling VerletPhysics, vanilla enabled_in_hand hidden, same chassis kept)
--   4) WASD+Space control forwarding to chassis (arrow keys ignored), Scroll/1-2 hand swap, Boost Charge breach/ram,
--      Biped Wall-Kick, and weightless V-key Cruise Flight (pixel_gravity == 0)
--   5) True Cross-VM Vitals Bus: mech_damage.lua friendly-fire filter + chassis hit + same-frame AoE deduplication +
--      Doomed -> Emergency Eject (disabled) vs Timeout Destruction (destroyed)
--   6) Ground-flush placement across biped/quad/tank, procedural f1..f6 stride, reverse-walk, landing squat & postSync
--   7) Auto-recovery on chunk unload, far walk (>850px), portal teleport (>160px), ESC pause/resume, Save&Quit reload
--      cleanup, accidental cosmetic recovery, and WorldStateEntity (id=1) safety guard
--   8) Top-Left ACV Mech HUD & Field Embark prompt rendering.

-- === Mock Noita Environment ===
local settings, flags, globalsMap = {}, {}, {}
local frame = 100
local keys = {}
local mouseDown, mouseJustDown = {}, {}
local mouseX, mouseY = 120, 40
local nextEid = 100
local entities = {}
local loadedXmls = {}
local inflicted = {}
local refreshedSprites = {}
local appliedTransforms = 0
local worldExists = true
local updatedEntityId = 0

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
function DoesWorldExistAt() return worldExists end
function GetUpdatedEntityID() return updatedEntityId end
function RaytracePlatforms(x1, y1, x2, y2) return true, x2, y1 + 12 end
local wallHitL, wallHitR = false, false
function RaytraceSurfaces(x1, y1, x2, y2)
    if x2 < x1 then return wallHitL, x2, y2 end
    if x2 > x1 then return wallHitR, x2, y2 end
    return false, x2, y2
end
function RaytraceSurfacesAndLiquiform() return false end

local nextComp = 1000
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
    loadedXmls[#loadedXmls + 1] = { file = file, x = x, y = y }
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
            mButtonFrameJump = -1,
        })
        EntityAddComponent2(id, "HitboxComponent", { aabb_min_x = -10, aabb_max_x = 10, aabb_min_y = -40, aabb_max_y = 2 })
        EntityAddComponent2(id, "DamageModelComponent", { hp = 9999, max_hp = 9999, materials_damage = true })
        EntityAddComponent2(id, "VariableStorageComponent", { _tags = "nh_mech_vitals", name = "nh_mech_vitals", value_string = "", value_int = -1 })
        return id
    elseif file:find("mech_dome_shield.xml", 1, true) then
        return makeEntity("nh_mech_dome_shield", x, y, { "nh_mech_dome" })
    end
    return makeEntity(file, x, y)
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
function EntityApplyTransform(id, x, y, rot, sx, sy)
    appliedTransforms = appliedTransforms + 1
    EntitySetTransform(id, x, y, rot, sx, sy)
end
function EntityAddTag(id, t) if entities[id] then entities[id].tags[t] = true end end
function EntityRemoveTag(id, t) if entities[id] then entities[id].tags[t] = nil end end
function EntityHasTag(id, t) return entities[id] ~= nil and entities[id].tags[t] == true end
function EntityGetAllChildren(id) return entities[id] and entities[id].children or {} end
function EntityGetRootEntity(id) return entities[id] and entities[id].root or id end
function EntityRemoveStainStatusEffect() end
local inventoryItemsByPlayer = {}
function GameGetAllInventoryItems(id) return inventoryItemsByPlayer[id] or {} end

function EntitySetComponentsWithTagEnabled(id, tag, en)
    for _, cid in ipairs(entities[id] and entities[id].comps or {}) do
        local c = comps[cid]
        if c and c.tags[tag] then c.enabled = en == true end
    end
end
function EntityRefreshSprite(id, cid)
    refreshedSprites[#refreshedSprites + 1] = { id = id, cid = cid, anim = comps[cid] and comps[cid].values.rect_animation }
end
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
    local list = EntityGetComponentIncludingDisabled(id, ctype, tag)
    return list[1]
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
function ComponentObjectSetValue2(cid, obj, field, v)
    if not comps[cid] then return end
    comps[cid].objs[obj] = comps[cid].objs[obj] or {}
    comps[cid].objs[obj][field] = v
end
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
        if e.alive and e.tags[tag] and ((e.x - x) ^ 2 + (e.y - y) ^ 2) <= r * r then out[#out + 1] = id end
    end
    return out
end
function EntityInflictDamage(target, amount, dtype, msg, ragdoll, fx, fy, resp)
    inflicted[#inflicted + 1] = { target = target, amount = amount, dtype = dtype, msg = msg, resp = resp }
end
local loadedOnce = {}
function dofile_once(path)
    if not loadedOnce[path] then loadedOnce[path] = dofile(path) end
    return loadedOnce[path]
end

-- Guard WorldStateEntity (id=1) throughout the entire test!
entities[1] = { id = 1, name = "world_state", alive = true, x = 0, y = 0, rot = 0, tags = {}, comps = {}, children = {} }

-- Load core modules
dofile("mods/noita_hideout/files/store.lua")
NHMechRuntime = dofile("mods/noita_hideout/files/mech_runtime.lua")
local fireSupport = dofile("mods/noita_hideout/files/fire_support.lua")

-- Prepare a fully stocked Lv3 active mech profile
local s = assert(NHStore.load())
s.runSerial = 1
s.levels.mech_hangar = 3
s.gearLink = { id = 77, item = { kind = "data_link_3" } }
s.resources.mat_metal = 500; s.resources.mat_ceramic = 500; s.resources.mat_resin = 500; s.resources.mat_bioactive = 500
s.resources.mat_metametal = 100; s.resources.mat_metaceramic = 100; s.resources.arcane_scrap = 100; s.resources.container_scrap = 100
s.resources.essence_force = 500; s.resources.essence_high_energy = 500; s.resources.essence_creation = 500
for _, pid in ipairs({ "body_recon", "arms_marksman", "legs_biped", "boost_gale", "core_pulse", "hw_anvil", "hw_vulcan", "sw_swarm" }) do
    assert(NHStore.mechUnlock(s, pid))
    assert(NHStore.mechCraft(s, pid, 1))
end
assert(NHStore.mechSetDraft(s, "body", "body_recon"))
assert(NHStore.mechSetDraft(s, "arms", "arms_marksman"))
assert(NHStore.mechSetDraft(s, "legs", "legs_biped"))
assert(NHStore.mechSetDraft(s, "booster", "boost_gale"))
assert(NHStore.mechSetDraft(s, "core", "core_pulse"))
assert(NHStore.mechSetDraft(s, "handPrimary", "hw_anvil"))
assert(NHStore.mechSetDraft(s, "handBay", "hw_vulcan"))
assert(NHStore.mechSetDraft(s, "shoulder", "sw_swarm"))

-- Build player entity with realistic components (skin sprite, cape Verlet, wand, controls, collision, damage model)
local player = makeEntity("player", 50, 50, { "player_unit" })
local pCtrl = EntityAddComponent2(player, "ControlsComponent", { enabled = true, mButtonDownInteract = false })
local pCd = EntityAddComponent2(player, "CharacterDataComponent", {
    is_on_ground = true, mVelocity = { 0, 0, _pair = true }, dont_update_velocity_and_xform = false,
})
local pCol = EntityAddComponent2(player, "CharacterCollisionComponent", {})
local pDm = EntityAddComponent2(player, "DamageModelComponent", { hp = 4.0, max_hp = 4.0, materials_damage = true, air_in_lungs = 5.0, air_in_lungs_max = 5.0 })
local pSprite = EntityAddComponent2(player, "SpriteComponent", { _tags = "character", image_file = "mods/custom_skin/player.xml", visible = true })
local pInv = EntityAddComponent2(player, "Inventory2Component", { mActiveItem = 0, mActualActiveItem = 0, mForceRefresh = false })

local capeChild = makeEntity("cape", 50, 50, { "cape" })
local capeVp = EntityAddComponent2(capeChild, "VerletPhysicsComponent", { resting_distance = 2.0 })
entities[player].children = { capeChild }

local wand = makeEntity("vanilla_wand", 50, 50)
entities[wand].root = player
local wandSp = EntityAddComponent2(wand, "SpriteComponent", { _tags = "enabled_in_hand", image_file = "data/items_gfx/wands/wand_0001.png" })
inventoryItemsByPlayer[player] = { wand }
ComponentSetValue2(pInv, "mActiveItem", wand)
ComponentSetValue2(pInv, "mActualActiveItem", wand)

-- === 1. Support Call Menu Center Default (Category 3 = Mech!) ===
do
    keys[224] = true; keys["just:224"] = true
    assert(fireSupport.input(s, player, false))
    keys["just:224"] = nil
    local v = fireSupport.view(s, player)
    assert(v and v.menu and v.menu.category == 3 and v.menu.level == 1,
        "Opening Support Call Menu MUST default to dead-center category 3 (Mech)")
    keys[22] = true; fireSupport.input(s, player, false); keys[22] = false
    v = fireSupport.view(s, player)
    assert(v.menu.level == 2 and v.projects[1] == "mech_drop" and v.projects[2] == "mech_emergency_drop")
    assert(v.projectStatus == nil and v.payment and v.payment.resource == "mech_free" and v.payment.noDigits == true)
    keys[224] = false; fireSupport.input(s, player, false)
end
print("1. Support Call Menu dead-center default (category 3 = Mech) & payment card passed.")

-- === 2. Titanfall Drop (Independent Chassis) & [E] Seat-in-Chest Embark (ZERO Player Sprite Edits!) ===
local chassisId
do
    assert(fireSupport.pay(s, s.gearLink.id, "mech_drop"))
    assert(s.mech.active and s.mech.active.status == "ready")
    local okDrop, u = NHMechRuntime.dropAt(s, player, 60, 50)
    assert(okDrop and u and u.chassis and EntityGetIsAlive(u.chassis), "Drop must spawn independent mech_chassis entity")
    assert(u.domeId and EntityGetIsAlive(u.domeId), "Drop must spawn 6s Titanfall Dome Shield")
    chassisId = u.chassis

    -- Verify ALL 7 rig layers have z_index strictly in front of player (0.6) & cape (1.0)!
    for _, key in ipairs(NHMechRig.PART_KEYS) do
        local peid = u.rig.parts[key]
        if peid then
            local sp = EntityGetFirstComponentIncludingDisabled(peid, "SpriteComponent")
            local z = ComponentGetValue2(sp, "z_index")
            assert(z and z < 0.5, "Mech rig layer " .. key .. " must render in front of player (z<0.5), got " .. tostring(z))
        end
    end

    local hudNearby = NHMechRuntime.view(s, player)
    assert(hudNearby and not hudNearby.piloting and hudNearby.canEmbark and hudNearby.domeActive)

    -- Tap E near parked mech -> Embark into the EXACT SAME chassis!
    keys[8] = true
    assert(NHMechRuntime.preUpdate(s, player, false))
    keys[8] = false
    assert(NHMechRuntime.isPiloting(player) and EntityHasTag(player, "nh_mech_pilot"))
    assert(NHMechRuntime.pilotState().chassis == chassisId, "Embark MUST keep the exact same live physical chassis entity")
    assert(NHMechRuntime.parkedState() == nil)

    -- Verify True Seat-in-Chest invariants:
    assert(ComponentGetIsEnabled(pSprite) and ComponentGetValue2(pSprite, "visible") == true,
        "Seat-in-Chest MUST NEVER disable or hide player SpriteComponent (100% skin-mod safe!)")
    assert(ComponentGetValue2(pCtrl, "enabled") == false, "Player ControlsComponent MUST be disabled natively while piloting")
    assert(ComponentGetValue2(pCd, "dont_update_velocity_and_xform") == true, "Player physics must suspend while seated")
    assert(not ComponentGetIsEnabled(pCol), "Player CharacterCollisionComponent must disable while seated in chest")
    assert(ComponentGetValue2(pDm, "materials_damage") == false, "Sealed cockpit must shield pilot from material ticks")
    assert(ComponentGetIsEnabled(capeVp) and math.abs(ComponentGetValue2(capeVp, "resting_distance") - 0.1) < 0.01,
        "Cape VerletPhysics must remain enabled and tuck resting_distance=0.1 inside chest armor")
    assert(not ComponentGetIsEnabled(wandSp), "Vanilla held wand must hide enabled_in_hand so barrel never pokes out")
    local _, py = EntityGetTransform(player)
    local _, my = EntityGetTransform(chassisId)
    assert(py < my - 20, "Seated pilot must be positioned up inside the armored chest cockpit, got py=" .. tostring(py) .. " vs my=" .. tostring(my))
    assert(EntityGetIsAlive(1), "WorldStateEntity (id=1) must remain alive!")
end
print("2. Independent chassis drop, z_index 0.26..0.44 occlusion & Seat-in-Chest embark passed.")

-- === 3. WASD Forwarding (No Arrows!), Hand Swap, Boost Charge, Biped Wall-Kick & Weightless Cruise ===
do
    local u = NHMechRuntime.pilotState()
    local mCd = EntityGetFirstComponentIncludingDisabled(u.chassis, "CharacterDataComponent")
    local mCtrl = EntityGetFirstComponentIncludingDisabled(u.chassis, "ControlsComponent")
    local mPlat = EntityGetFirstComponentIncludingDisabled(u.chassis, "CharacterPlatformingComponent")

    -- 3a) Arrow keys (79=Right, 80=Left) MUST NOT drive mech; D (7) MUST drive chassis mButtonDownRight!
    keys[79] = true; frame = frame + 1; NHMechRuntime.preUpdate(s, player, false); keys[79] = false
    assert(ComponentGetValue2(mCtrl, "mButtonDownRight") == false, "Arrow keys must NOT move mech per user spec")
    keys[7] = true; frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)
    assert(ComponentGetValue2(mCtrl, "mButtonDownRight") == true, "D key must forward to chassis ControlsComponent")
    keys[7] = false

    -- 3b) 360-degree arm & hand weapon rotation (both right-up and left-down aiming!)
    local mx0, my0 = EntityGetTransform(u.chassis)
    mouseX, mouseY = mx0 + 60, my0 - 90 -- aim sharply up-right
    frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)
    local _, _, armRotR, armSxR, armSyR = EntityGetTransform(u.rig.parts.arms)
    local _, _, handRotR, handSxR, handSyR = EntityGetTransform(u.rig.parts.hand)
    assert(armRotR < -0.5 and math.abs(armRotR - handRotR) < 0.001 and armSxR > 0 and armSyR > 0 and handSxR > 0 and handSyR > 0,
        "Arm and hand weapon must rotate together toward up-right cursor")
    mouseX, mouseY = mx0 - 80, my0 - 10 -- aim left -> flips Y cleanly while rotating!
    frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)
    local _, _, armRotL, armSxL, armSyL = EntityGetTransform(u.rig.parts.arms)
    local _, _, handRotL, handSxL, handSyL = EntityGetTransform(u.rig.parts.hand)
    assert(math.abs(armRotL) > 2.0 and math.abs(armRotL - handRotL) < 0.001 and armSxL > 0 and armSyL < 0 and handSxL > 0 and handSyL < 0,
        "Arm and hand weapon must rotate & flip-Y cleanly when aiming left")

    -- 3b2) Direct Ground Jump & Continuous Thruster Hover Flight (W / Space!)
    ComponentSetValue2(mCd, "is_on_ground", true)
    ComponentSetValue2(mCd, "mVelocity", 0, 0)
    keys[26] = true -- W press -> jump!
    frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)
    local _, jvy = ComponentGetValue2(mCd, "mVelocity")
    assert(jvy <= -180, "Pressing W on ground must launch mech jump, got vy=" .. tostring(jvy))
    -- Holding W while airborne -> continuous thruster lift + EN drain!
    ComponentSetValue2(mCd, "is_on_ground", false)
    ComponentSetValue2(mCd, "mVelocity", 0, 20)
    local enPreHover = u.en
    for _ = 1, 8 do frame = frame + 1; NHMechRuntime.preUpdate(s, player, false) end
    local _, hvy = ComponentGetValue2(mCd, "mVelocity")
    assert(hvy < -100 and u.en < enPreHover, "Holding W/Space in air must fire thrusters upward and drain EN, got vy=" .. tostring(hvy))
    keys[26] = false
    ComponentSetValue2(mCd, "is_on_ground", true)
    frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)

    -- 3b3) Scroll wheel & 1/2 swap Primary <-> Shoulder Bay hand weapons
    mouseJustDown[5] = true; frame = frame + 2; NHMechRuntime.preUpdate(s, player, false); mouseJustDown[5] = false
    assert(u.activeHand == "bay", "Mouse wheel must switch to shoulder bay weapon")
    keys[30] = true; frame = frame + 1; NHMechRuntime.preUpdate(s, player, false); keys[30] = false
    assert(u.activeHand == "primary", "Pressing 1 must switch back to primary weapon")

    -- 3c) Shift Boost Charge Dash -> high momentum on chassis, gravity=0, safe breach XML & enemy ram
    local mx, my = EntityGetTransform(u.chassis)
    local enemy = makeEntity("hiisi", mx + 12, my - 6, { "enemy" })
    EntityAddComponent2(enemy, "VelocityComponent", { mVelocity = { 0, 0, _pair = true } })
    loadedXmls = {}; inflicted = {}
    local dashesBefore = u.dashCharges
    keys[7] = true; keys[225] = true -- D + Shift
    frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)
    keys[225] = false
    assert(u.dashCharges == dashesBefore - 1 and u.dashFrames > 0)
    local vx = ComponentGetValue2(mCd, "mVelocity")
    assert(vx > 350 and ComponentGetValue2(mPlat, "pixel_gravity") == 0, "Boost Charge must apply zero-gravity dash momentum on chassis")
    for _ = 1, 13 do frame = frame + 1; NHMechRuntime.preUpdate(s, player, false) end
    keys[7] = false
    local sawBreach = false
    for _, x in ipairs(loadedXmls) do if x.file:find("mech_breach_dash.xml", 1, true) then sawBreach = true end end
    assert(sawBreach, "Boost Charge must spawn safe terrain breach XML")
    assert(#inflicted >= 1 and inflicted[1].target == enemy and inflicted[1].dtype == "DAMAGE_MELEE")

    -- 3d) ACV Biped Wall-Kick (Boost Drive) on chassis
    ComponentSetValue2(mCd, "is_on_ground", false)
    wallHitL = true
    keys[26] = true -- W
    frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)
    keys[26] = false; wallHitL = false
    local kvx, kvy = ComponentGetValue2(mCd, "mVelocity")
    assert(kvx > 150 and kvy < -200, "Biped chassis must execute Boost Drive wall-kick off adjacent wall")

    -- 3e) V-key Cruise Mode: disables CharacterPlatformingComponent so horizontal vx flies freely,
    -- sweeps legs BACKWARD (+0.58 * facing), low EN drain, combat exits Cruise cleanly & restores platforming!
    local enBefore = u.en
    keys[25] = true; frame = frame + 1; NHMechRuntime.preUpdate(s, player, false); keys[25] = false
    assert(u.cruise == true and not ComponentGetIsEnabled(mPlat), "Cruise Mode must disable CharacterPlatformingComponent so horizontal velocity is never braked")
    keys[7] = true; keys[26] = true -- D + W (up-right)
    for _ = 1, 30 do frame = frame + 1; NHMechRuntime.preUpdate(s, player, false) end
    local cvx, cvy = ComponentGetValue2(mCd, "mVelocity")
    local _, _, cLegRotR = EntityGetTransform(u.rig.parts.legs)
    assert(cvx > 250 and cvy < -200, "Cruise Mode must sustain high horizontal & vertical velocity, got " .. tostring(cvx) .. "," .. tostring(cvy))
    assert(cLegRotR > 0.4, "Cruise Mode facing right must sweep legs BACKWARD (+rot), got " .. tostring(cLegRotR))
    keys[7] = false; keys[26] = false
    keys[4] = true -- A (left)
    for _ = 1, 10 do frame = frame + 1; NHMechRuntime.preUpdate(s, player, false) end
    local cvxL = ComponentGetValue2(mCd, "mVelocity")
    local _, _, cLegRotL = EntityGetTransform(u.rig.parts.legs)
    assert(cvxL < -200 and cLegRotL < -0.4, "Cruise Mode facing left must accelerate left & sweep legs BACKWARD (-rot)")
    keys[4] = false
    assert(u.en < enBefore and (enBefore - u.en) < 10)
    mouseJustDown[1] = true; frame = frame + 1; NHMechRuntime.preUpdate(s, player, false); mouseJustDown[1] = false
    assert(u.cruise == false and ComponentGetIsEnabled(mPlat) and ComponentGetValue2(mPlat, "pixel_gravity") == 600,
        "Combat input must exit Cruise & re-enable CharacterPlatformingComponent")
end
print("3. WASD chassis control forwarding, hand swap, Boost Charge, Biped Wall-Kick & weightless Cruise passed.")

-- === 4. Cross-VM Damage Bus (mech_damage.lua + Same-Frame AoE Dedup + Eject vs Destruction) ===
do
    -- Load mech_damage.lua as an independent damage callback script
    dofile("mods/noita_hideout/files/mech/mech_damage.lua")
    local u = NHMechRuntime.pilotState()
    updatedEntityId = u.chassis

    -- 4a) Friendly fire from player or allied turret MUST be ignored!
    local turret = makeEntity("turret", 60, 50, { "nh_turret" })
    damage_about_to_be_received(10.0, 60, 50, player, false)
    damage_about_to_be_received(10.0, 60, 50, turret, false)
    local v0 = NHMechVitals.read(u.chassis)
    assert(v0.shield == 250 and v0.armor == 600, "Friendly fire from player/turret must deal 0 mech damage")

    -- 4b) Enemy hits chassis for 4.0 engine dmg (= 100 display) -> Shield 250 -> 150
    local foe = makeEntity("enemy_sniper", 120, 50, { "enemy" })
    local r1, r2 = damage_about_to_be_received(4.0, 60, 50, foe, false)
    assert(r1 == 0 and r2 == 0, "mech_damage.lua must return 0,0 so dummy DamageModel never dies")
    local v1 = NHMechVitals.read(u.chassis)
    assert(v1.shield == 150 and v1.armor == 600)

    -- 4c) Same-frame AoE splash also hits seated pilot -> MUST deduplicate (0 extra damage)!
    assert(NHMechRuntime.onPilotHit(player, 4.0))
    local v1b = NHMechVitals.read(u.chassis)
    assert(v1b.shield == 150 and v1b.armor == 600, "Same-frame AoE splash on seated pilot MUST be deduplicated!")

    -- 4d) Next frame heavy hit for 20.0 (= 500 display) breaks remaining 150 shield + 350 armor -> 250 armor
    frame = frame + 1
    damage_about_to_be_received(20.0, 60, 50, foe, false)
    local v2 = NHMechVitals.read(u.chassis)
    assert(v2.shield == 0 and v2.armor == 250 and v2.coreCharge > 0)

    -- 4e) Lethal hit on next frame -> Doomed state!
    frame = frame + 1
    damage_about_to_be_received(20.0, 60, 50, foe, false)
    local v3 = NHMechVitals.read(u.chassis)
    assert(v3.armor == 0 and v3.doomed == true and v3.doomedTimer == NHMechRuntime.DOOMED_DURATION_FRAMES)

    -- 4f) Tap E while Doomed -> Emergency Eject saves parts (disabled) & restores pilot cleanly!
    keys[8] = true; frame = frame + 1; NHMechRuntime.preUpdate(s, player, false); keys[8] = false
    assert(not NHMechRuntime.isPiloting(player) and not EntityHasTag(player, "nh_mech_pilot"))
    assert(ComponentGetValue2(pCtrl, "enabled") == true and ComponentGetIsEnabled(pCol)
        and ComponentGetValue2(pCd, "dont_update_velocity_and_xform") == false
        and ComponentGetValue2(pDm, "materials_damage") == true
        and math.abs(ComponentGetValue2(capeVp, "resting_distance") - 2.0) < 0.01
        and ComponentGetIsEnabled(wandSp),
        "Emergency eject MUST cleanly restore player controls, collision, physics, materials_damage, cape & wand")
    assert(s.mech.active and s.mech.active.status == "disabled")

    -- 4g) 4x10 emergency drop -> embark -> Doomed timeout -> Destroyed (blueprints kept!)
    s.resources.supply_logistics = 10; s.resources.strike_logistics = 10
    s.resources.reinforcement_logistics = 10; s.resources.intel_logistics = 10
    assert(fireSupport.pay(s, s.gearLink.id, "mech_emergency_drop"))
    assert(NHMechRuntime.dropAt(s, player, 60, 50))
    assert(NHMechRuntime.embark(s, player))
    local u2 = NHMechRuntime.pilotState()
    updatedEntityId = u2.chassis
    frame = frame + 1
    damage_about_to_be_received(50.0, 60, 50, foe, false)
    local vd = NHMechVitals.read(u2.chassis)
    vd.doomedTimer = 1
    NHMechVitals.write(u2.chassis, vd)
    frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)
    assert(not NHMechRuntime.isPiloting(player) and s.mech.active == false)
    assert(NHMechState.isUnlocked(s, "body_recon"), "Blueprints must remain unlocked after destruction")
end
print("4. Cross-VM mech_damage.lua, friendly-fire guard, AoE dedup, Eject & Destruction passed.")

-- === 5. Ground-Flush Placement, Procedural f1..f6 Stride, Landing Squat & 0-Frame postSync ===
do
    local function approx(a, b, eps) return math.abs(a - b) <= (eps or 0.02) end
    for _, lid in ipairs({ "legs_quad", "legs_tank" }) do
        assert(NHStore.mechUnlock(s, lid))
        assert(NHStore.mechCraft(s, lid, 1))
    end
    for _, pid in ipairs({ "body_recon", "arms_marksman", "legs_biped", "boost_gale", "core_pulse", "hw_anvil", "hw_vulcan", "sw_swarm" }) do
        assert(NHStore.mechCraft(s, pid, 1))
    end
    assert(NHStore.mechSetDraft(s, "legs", "legs_biped"))
    assert(fireSupport.pay(s, s.gearLink.id, "mech_drop"))

    local scale = NHMechRuntime.WORLD_SCALE
    for _, legId in ipairs({ "legs_biped", "legs_quad", "legs_tank" }) do
        s.mech.active.loadout.legs = legId
        local legDef = NHMechCatalog.get(legId)
        local okD, u = NHMechRuntime.dropAt(s, player, 100, 80)
        assert(okD and u and u.rig and u.rig.parts.legs)
        local _, parkedWaistY = EntityGetTransform(u.rig.parts.legs)
        local parkedBottomY = parkedWaistY + (legDef.anchors.feetY - legDef.anchors.waist[2]) * scale
        assert(approx(parkedBottomY, u.y + 2.0, 0.02), legId .. " parked boot must sit dead-flush on floor")

        assert(NHMechRuntime.embark(s, player))
        local mx, my = EntityGetTransform(u.chassis)
        local _, pilotWaistY = EntityGetTransform(u.rig.parts.legs)
        local pilotBottomY = pilotWaistY + (legDef.anchors.feetY - legDef.anchors.waist[2]) * scale
        assert(approx(pilotBottomY, my + 2.0, 0.02), legId .. " piloted boot must sit dead-flush on floor")

        if legId == "legs_biped" then
            local mCd = EntityGetFirstComponentIncludingDisabled(u.chassis, "CharacterDataComponent")
            local legSp = EntityGetFirstComponentIncludingDisabled(u.rig.parts.legs, "SpriteComponent")
            ComponentSetValue2(mCd, "is_on_ground", true)
            ComponentSetValue2(mCd, "mCollidedHorizontally", false)
            ComponentSetValue2(mCd, "mVelocity", 150, 0)
            mouseX, mouseY = mx + 100, my - 25
            local seenFrames = {}
            refreshedSprites = {}
            for step = 1, 28 do
                frame = frame + 1
                EntitySetTransform(u.chassis, mx + step * 2.5, my)
                NHMechRuntime.preUpdate(s, player, false)
                seenFrames[ComponentGetValue2(legSp, "rect_animation")] = true
            end
            assert(seenFrames["f1"] and seenFrames["f2"] and seenFrames["f3"] and seenFrames["f4"] and seenFrames["f5"] and seenFrames["f6"],
                "Walking full stride must cycle through all 6 procedural leg frames f1..f6")
            assert(#refreshedSprites >= 5)

            -- Reverse-walk steps stridePhase backward
            local curX = EntityGetTransform(u.chassis)
            local phaseBefore = u.rig.meta.stridePhase
            ComponentSetValue2(mCd, "mVelocity", -150, 0)
            mouseX, mouseY = curX + 100, my - 25
            frame = frame + 1
            EntitySetTransform(u.chassis, curX - 3.0, my)
            NHMechRuntime.preUpdate(s, player, false)
            assert(u.rig.meta.stridePhase ~= phaseBefore, "Reverse-walk must step stridePhase backward")

            -- Touchdown hydraulic landing squat keeps boots glued to groundY
            ComponentSetValue2(mCd, "is_on_ground", false)
            ComponentSetValue2(mCd, "mVelocity", 0, 180)
            frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)
            ComponentSetValue2(mCd, "is_on_ground", true)
            ComponentSetValue2(mCd, "mVelocity", 0, 0)
            frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)
            assert(u.rig.meta.landSquat > 0.3)
            local _, squatWaistY, _, _, squatSy = EntityGetTransform(u.rig.parts.legs)
            local squatBottomY = squatWaistY + (legDef.anchors.feetY - legDef.anchors.waist[2]) * math.abs(squatSy)
            assert(approx(squatBottomY, my + 2.0, 0.02), "Boots MUST stay glued to floor during hydraulic landing squat")

            -- 0-frame postSync snaps both rig AND seated player directly to post-physics chassis position
            local beforeApply = appliedTransforms
            local postX, postY = curX + 14, my - 3
            EntitySetTransform(u.chassis, postX, postY)
            NHMechRuntime.postSync(player)
            assert(appliedTransforms > beforeApply)
            local rigX = EntityGetTransform(u.rig.parts.legs)
            local seatPX = EntityGetTransform(player)
            assert(approx(rigX, postX, 0.01) and approx(seatPX, postX, 0.01), "postSync must lock rig & seated pilot to chassis X")
        end
        NHMechRuntime.disembark(s, player, { mode = "normal", noPark = true })
    end
end
print("5. Ground-flush boot placement, procedural f1..f6 stride, landing squat & 0-frame postSync passed.")

-- === 6. Auto-Recovery: Chunk Unload, Far Walk, Portal Teleport, ESC Pause/Reload & Cosmetic Recovery ===
do
    -- 6a) Chunk unload auto-recovery when parked
    assert(NHMechRuntime.dropAt(s, player, 100, 80))
    local pk1 = NHMechRuntime.parkedState()
    worldExists = false
    frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)
    worldExists = true
    assert(NHMechRuntime.parkedState() == nil and not EntityGetIsAlive(pk1.chassis),
        "Chunk unload (DoesWorldExistAt=false) must auto-recover parked mech cleanly")
    assert(s.mech.active and s.mech.active.status == "ready", "Auto-recovered mech must stay ready in orbital standby")

    -- 6b) Far walk (>850px) auto-recovery when parked
    assert(NHMechRuntime.dropAt(s, player, 100, 80))
    EntitySetTransform(player, 1200, 80)
    frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)
    assert(NHMechRuntime.parkedState() == nil and s.mech.active.status == "ready",
        "Walking >850px away from parked mech must auto-recover to orbital standby")
    EntitySetTransform(player, 100, 80)

    -- 6c) External portal teleport while piloting -> auto-recover mech, keep player at destination!
    assert(NHMechRuntime.dropAt(s, player, 100, 80))
    assert(NHMechRuntime.embark(s, player))
    EntitySetTransform(player, 500, 900) -- Holy Mountain teleport!
    frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)
    local destX, destY = EntityGetTransform(player)
    assert(not NHMechRuntime.isPiloting(player) and NHMechRuntime.activeUnit() == nil,
        "Portal teleport while piloting must cleanly disembark & auto-recover mech")
    assert(destX == 500 and destY == 900, "Portal auto-recovery MUST keep player at portal destination")
    assert(ComponentGetValue2(pCtrl, "enabled") == true and s.mech.active.status == "ready")

    -- 6d) ESC Pause unseats safely & saves vitals; Resume re-seats seamlessly; Save&Quit reload cleans orphans + cosmetics!
    EntitySetTransform(player, 100, 80)
    assert(NHMechRuntime.dropAt(s, player, 100, 80))
    assert(NHMechRuntime.embark(s, player))
    local u3 = NHMechRuntime.pilotState()
    local vMod = NHMechVitals.read(u3.chassis)
    vMod.armor = 432
    NHMechVitals.write(u3.chassis, vMod)
    NHMechRuntime.suspendForPause(player, s)
    assert(ComponentGetValue2(pCtrl, "enabled") == true and s.mech.active.armor == 432,
        "suspendForPause must unseat player cleanly & save live mech armor to state")
    frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)
    assert(NHMechRuntime.isPiloting(player) and ComponentGetValue2(pCtrl, "enabled") == false,
        "Resuming after ESC pause must seamlessly re-seat pilot")
    NHMechRuntime.disembark(s, player, { mode = "normal", noPark = true })

    -- Simulate Save & Quit reload with orphaned serialized chassis/part/dome & accidental vanilla cosmetics
    local lukkiSp = EntityAddComponent2(player, "SpriteComponent", { _tags = "character,lukki_enable", image_file = "data/enemies_gfx/player_lukki.xml" })
    local amuletSp = EntityAddComponent2(player, "SpriteComponent", { _tags = "character,player_amulet", image_file = "data/enemies_gfx/player_amulet.xml" })
    local orphanChassis = makeEntity("nh_mech_chassis", 200, 200, { "nh_mech_chassis" })
    local orphanPart = makeEntity("nh_mech_part", 200, 200, { "nh_mech_part" })
    local orphanDome = makeEntity("nh_mech_dome_shield", 200, 200, { "nh_mech_dome" })
    frame = frame + 1; NHMechRuntime.preUpdate(s, player, false)
    assert(not ComponentGetIsEnabled(lukkiSp) and not ComponentGetIsEnabled(amuletSp),
        "Cosmetic recovery must disable accidentally-enabled lukki_enable / player_amulet")
    assert(not EntityGetIsAlive(orphanChassis) and not EntityGetIsAlive(orphanPart) and not EntityGetIsAlive(orphanDome),
        "Reload cleanup must remove orphaned serialized mech chassis/part/dome entities")
    assert(EntityGetIsAlive(1), "WorldStateEntity (id=1) MUST NEVER be killed!")
end
print("6. Chunk unload, far walk, portal teleport, ESC pause/reload cleanup & cosmetic recovery passed.")

-- === 7. Top-Left ACV Mech HUD & Field Embark Prompt ===
do
    local hud = dofile("mods/noita_hideout/files/mech_hud.lua")
    local drawn = {}
    function GuiZSetForNextWidget() end
    function GuiColorSetForNextWidget() end
    function GuiOptionsAddForNextWidget() end
    function GuiImage() end
    function GuiGetTextDimensions(_, v) return #(v or "") * 5, 9 end
    function GuiText(_, x, y, v) drawn[v] = { x = x, y = y } end
    local tr = function(zh) return zh end
    hud.draw({}, { piloting = false, canEmbark = true, domeActive = true }, 640, 360, tr)
    assert(drawn["[E] 登机驾驶机甲 (穹顶护盾)"])
    drawn = {}
    hud.draw({}, {
        piloting = true, armor = 420, maxArmor = 600, shield = 180, maxShield = 250,
        en = 88, enMax = 100, dashCharges = 2, dashMax = 2, cruise = true, cruiseKey = "V",
        doomed = false, doomedSec = 0, holdDisembarkFrac = 0, activeHand = "primary",
        ammo = { primary = 95, bay = 400, shoulder = 6 }, coreCharge = 64,
        parts = {
            handPrimary = NHMechCatalog.get("hw_anvil"),
            handBay = NHMechCatalog.get("hw_vulcan"),
            shoulder = NHMechCatalog.get("sw_swarm"),
        },
    }, 640, 360, tr)
    assert(drawn["盾 180/250"] and drawn["甲 420/600"] and drawn["EN 88/100"] and drawn["[巡航]"] and drawn["C:64%"])
end
print("7. Top-Left ACV Mech HUD & Field Embark prompt passed.")
print("ALL MECH STAGE 3 INDEPENDENT VEHICLE RUNTIME SPECS PASSED!")
