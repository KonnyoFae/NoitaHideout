-- Primary Weapon & Gunsmith System Phase 2 Spec:
-- Validates ballistic projectile firing across all 5 chassis, Display HP + mastery scaling,
-- normalized mastery XP accrual, ammoRatio + ammoCarry reload buffer (zero loss/exploit),
-- Shotgun interruptible shell-by-shell reload, 3-layer recoil (dynamic spread + vertical climb
-- + visual pose pitch/kick + airborne pushback), LMG sustained-fire inertia (0.55x after 4 shots),
-- default RMB ADS (safe reversible movement scaling + 0.4x fuel airborne auto-hover + gravity
-- commutativity + clean unwind on pause/exit/switch + Slot C override guard), SR 0.5s ADS charge
-- (+25% dmg, +1 pierce), SG ADS choke, and Tactical HUD geometric crosshair + climb dot + laser.

local settings, flags, globals = {}, {}, {}
local frame = 100
local nextEntityId = 200
local entities = {}
local spawnedProjs = {}
local sounds = {}
local shakes = {}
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
function GamePlaySound(bank, ev, x, y) sounds[#sounds + 1] = { bank = bank, ev = ev, x = x, y = y } end
function GameScreenshake(amt, x, y) shakes[#shakes + 1] = { amt = amt, x = x, y = y } end
function RaytraceSurfaces() return false, 0, 0 end
function CellFactory_GetType() return 1 end
function GameCreateCosmeticParticle(mat)
    assert(type(mat) == "string" and #mat > 0, "GameCreateCosmeticParticle arg #1 must be a material name string, got " .. type(mat) .. " (" .. tostring(mat) .. ")")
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
    }
    if kind then
        e.tags.wand = true
        e.tags.nh_primary_weapon = true
        e.tags["noita_hideout_" .. kind] = true
        e.comps[#e.comps + 1] = { type = "ItemComponent", tags = {}, vals = { is_pickable = true, ui_sprite = "mods/noita_hideout/files/items/" .. kind .. ".png" } }
        e.comps[#e.comps + 1] = { type = "SpriteComponent", tags = { enabled_in_hand = true }, vals = { visible = true, image_file = "mods/noita_hideout/files/items/" .. kind .. ".png", has_special_scale = true, special_scale_x = 0.25, special_scale_y = 0.25, offset_x = 36, offset_y = 34 } }
        e.comps[#e.comps + 1] = { type = "VariableStorageComponent", tags = { nh_magazine = true }, vals = { name = kind, value_int = 30, value_float = 0, value_bool = false } }
        e.comps[#e.comps + 1] = { type = "VariableStorageComponent", tags = { nh_primary_gene = true }, vals = { name = "nh_primary_gene", value_string = "0|0|0|0|||", value_bool = false } }
        e.comps[#e.comps + 1] = { type = "AbilityComponent", tags = {}, vals = { mana = 30, mana_max = 30 } }
        e.comps[#e.comps + 1] = { type = "HotspotComponent", tags = { shoot_pos = true }, vals = { offset = { 14, -3.5 } } }
    elseif tostring(file):find("primary_bullet%.xml$") then
        e.tags.projectile = true
        e.comps[#e.comps + 1] = { type = "ProjectileComponent", tags = {}, vals = {
            damage = 0.4, lifetime = 46, speed_min = 900, speed_max = 900,
            penetrate_entities = false, ground_penetration_coeff = 0,
            ground_penetration_max_durability_to_destroy = 0,
            knockback_force = 0.4, shoot_light_flash_radius = 34,
        } }
        e.comps[#e.comps + 1] = { type = "VelocityComponent", tags = {}, vals = { mVelocity = { 0, 0 } } }
        spawnedProjs[#spawnedProjs + 1] = id
    end
    entities[id] = e
    return id
end

local function makePlayer(x, y)
    local p = makeEntity("player.xml", x or 100, y or 100)
    local e = entities[p]
    e.tags.player_unit = true
    e.comps[#e.comps + 1] = { type = "GenomeDataComponent", tags = {}, vals = { herd_id = 0 } }
    e.comps[#e.comps + 1] = { type = "ControlsComponent", tags = {}, vals = {
        mButtonDownFly = false, mButtonDownUp = false,
        mButtonDownFire = false, mButtonDownFire2 = false, mButtonDownThrow = false,
    } }
    e.comps[#e.comps + 1] = { type = "CharacterDataComponent", tags = {}, vals = {
        is_on_ground = true,
        mVelocity = { 0, 0 },
        mFlyingTimeLeft = 3.0,
        fly_time_max = 3.0,
    } }
    e.comps[#e.comps + 1] = { type = "CharacterPlatformingComponent", tags = {}, vals = {
        run_velocity = 150,
        fly_velocity_x = 120,
        velocity_min_x = -150,
        velocity_max_x = 150,
        pixel_gravity = 350,
    } }
    return p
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
function EntityGetTransform(id) local e = entities[id]; return e.x, e.y, e.rot, e.sx, e.sy end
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
function EntityAddComponent2(id, ctype, vals)
    local e = entities[id]
    local c = { type = ctype, tags = parseTags(vals and vals._tags), vals = {} }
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
function GameShootProjectile(who, sx, sy, tx, ty, proj)
    if entities[proj] then
        entities[proj].shotBy = who
        entities[proj].shotFrom = { sx, sy }
        entities[proj].shotTo = { tx, ty }
    end
end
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

local function freshState(gunKind, build, reserve)
    settings, flags, globals = {}, {}, {}
    spawnedProjs, sounds, shakes = {}, {}, {}
    frame = 100
    local s = assert(NHStore.load())
    NHStore.newRun(s)
    local item = NHPrimaryWeapons.item(gunKind, build)
    s.weaponPrimary = { id = s.nextItemId, item = item, epoch = 1 }
    s.nextItemId = s.nextItemId + 1
    s.gearRig = { id = s.nextItemId, item = { kind = "ammo_rig", name = "$nh_hideout_ammo_rig", icon = NHFirearms.rigs.ammo_rig.icon, reserve = reserve or 60 } }
    s.nextItemId = s.nextItemId + 1
    assert(NHStore.commit(s))
    s = assert(NHStore.load())
    NHStore.mastery.bind(s)
    GlobalsSetValue("noita_hideout_run_v1", s.profile .. "/" .. s.runSerial)
    return s
end

local function makeCommit(s)
    return function(edit)
        local ok, err = edit(s)
        if not ok then return false, err end
        s.revision = (s.revision or 0) + 1
        return true
    end
end

-- === 1. Exact ammoRatio + ammoCarry Reload Buffer Math ===
do
    -- AR (ratio=3): partial reload of 1 bullet spends 1 reserve -> leaves carry=2; next 2-round reload spends 0!
    local a1, sp1, c1 = combat.computeReload(1, 3, 10, 0)
    assert(a1 == 1 and sp1 == 1 and c1 == 2, "Expected 1 added, 1 spent, carry=2")
    local a2, sp2, c2 = combat.computeReload(2, 3, 9, c1)
    assert(a2 == 2 and sp2 == 0 and c2 == 0, "Expected 2 added from carry, 0 spent, carry=0")

    -- Fractional ratio=1.5 (SR/SG Mag Lv4): reload 1 -> spend 1, carry=0.5; reload 2 -> spend 1, carry=0!
    local fa1, fsp1, fc1 = combat.computeReload(1, 1.5, 5, 0)
    assert(fa1 == 1 and fsp1 == 1 and math.abs(fc1 - 0.5) < 0.001)
    local fa2, fsp2, fc2 = combat.computeReload(2, 1.5, 4, fc1)
    assert(fa2 == 2 and fsp2 == 1 and fc2 == 0)

    -- Partial low reserve: need 10, ratio=3, reserve=1, carry=2 -> pool=5 -> adds 5, spend=1, carry=0
    local la, lsp, lc = combat.computeReload(10, 3, 1, 2)
    assert(la == 5 and lsp == 1 and lc == 0)
end
print("1. ammoRatio + ammoCarry reload buffer (integer & fractional) passed.")

-- === 2. Ballistic Firing, Mastery Scaling, Normalized XP & Climb/Pose Recoil ===
do
    local s = freshState("primary_smg", { p = 0, a = 0, b = 0, m = 0 }, 50)
    local player = makePlayer(100, 100)
    local commit = makeCommit(s)
    assert(tactical.forceDraw(s, player, "weaponPrimary"))
    local held = assert(tactical.activeWeapon(player))
    aimDir = { x = 1, y = 0, dist = 120 }

    local earned = {}
    local function onSpend(k, pts) earned[k] = (earned[k] or 0) + pts end

    -- SMG has ratio=4, wait=4: fire 4 rounds -> must earn EXACTLY 1 mastery XP (fair vs SR!)
    for shot = 1, 4 do
        local view = ammo.update(s, player, commit, {
            enabled = true, fireDown = true, firePressed = (shot == 1), onSpend = onSpend,
        })
        assert(view and view.primary and view.primary.fired == true, "Shot " .. shot .. " should fire")
        frame = frame + 4
    end
    assert(#spawnedProjs == 4, "SMG should spawn 4 bullets")
    assert(earned.primary_smg == 1, "SMG (ratio=4) must award exactly 1 mastery XP per 4 rounds, got " .. tostring(earned.primary_smg))
    -- Verify facing-right climb pitches muzzle upward (-Y = negative angle) AND visual kick is active!
    local stAfter = combat.state()
    assert(stAfter.climbDeg > 0 and stAfter.spreadDeg > 2.6 and stAfter.kickPx > 0)
    local _, _, heldRot = EntityGetTransform(held)
    assert(heldRot < -0.001, "Facing right climb must tilt weapon upward (negative angle), got " .. tostring(heldRot))

    -- Verify facing-left climb pitches upward (+angle in Noita coords!)
    assert(combat.climbRadians(-1, 0, 5, 1) > 0)
    assert(combat.climbRadians(1, 0, 5, 1) < 0)
    -- Near-vertical aim (<18 deg from vertical) attenuates climb to 0.45x sway
    assert(math.abs(combat.climbRadians(0.05, -0.998, 10, 2) - math.rad(4.5)) < 0.001)

    -- Idle recovery after 4+ frames smoothly reduces climb & spread back toward floor
    local prevClimb, prevSpread = stAfter.climbDeg, stAfter.spreadDeg
    for _ = 1, 16 do
        frame = frame + 1
        ammo.update(s, player, commit, { enabled = true, fireDown = false })
    end
    assert(combat.state().climbDeg < prevClimb and combat.state().spreadDeg < prevSpread)
    tactical.exitMode(s, player)
end
print("2. Ballistic firing, normalized mastery XP, directional climb, pose kick & recovery passed.")

-- === 3. Shotgun Stratified Pellets, ADS Choke & Interruptible Shell-by-Shell Reload ===
do
    local s = freshState("primary_sg", { p = 0, a = 0, b = 0, m = 0 }, 20)
    local player = makePlayer(100, 100)
    local commit = makeCommit(s)
    assert(tactical.forceDraw(s, player, "weaponPrimary"))
    aimDir = { x = 1, y = 0, dist = 80 }

    -- Fire 2 shells (6 -> 4) and verify 7 stratified pellets per shot!
    spawnedProjs = {}
    local v1 = ammo.update(s, player, commit, { enabled = true, fireDown = true, firePressed = true })
    assert(v1.rounds == 5 and #spawnedProjs == 7, "SG Lv0 must spawn 7 pellets")
    -- Verify stratified spread covers both upper and lower halves (no hollow cluster)
    local negY, posY = 0, 0
    for _, pid in ipairs(spawnedProjs) do
        local vc = EntityGetFirstComponentIncludingDisabled(pid, "VelocityComponent")
        local _, vy = ComponentGetValue2(vc, "mVelocity")
        if vy < 0 then negY = negY + 1 else posY = posY + 1 end
    end
    assert(negY >= 2 and posY >= 2, "Stratified shotgun fan must populate both halves")

    frame = frame + 36
    local v2 = ammo.update(s, player, commit, { enabled = true, fireDown = true, firePressed = true })
    assert(v2.rounds == 4)

    -- Advance 20 frames after shot 2 (frame 156), press R -> 1st shell completes at 174 (> readyFrame=170)!
    frame = frame + 20
    local vr0 = ammo.update(s, player, commit, { enabled = true, reload = true })
    assert(vr0.loading and vr0.loading > 0 and vr0.rounds == 4)

    -- Advance 18 frames -> 1st shell loads (4 -> 5), reserve 20 -> 19, and auto-chains 2nd shell!
    frame = frame + 18
    local vr1 = ammo.update(s, player, commit, { enabled = true })
    assert(vr1.rounds == 5 and s.gearRig.item.reserve == 19, "1st shell must commit 4->5")
    assert(vr1.loading and vr1.loading > 0, "SG must auto-chain next shell until full")

    -- Mid-reload of 6th shell: click LMB -> IMMEDIATELY cancels shell reload AND fires on the SAME frame!
    frame = frame + 5
    spawnedProjs = {}
    local vint = ammo.update(s, player, commit, { enabled = true, fireDown = true, firePressed = true })
    assert(vint.loading == nil, "Fire must immediately cancel SG shell reload")
    assert(vint.primary.fired == true and vint.rounds == 4 and #spawnedProjs == 7, "SG must fire immediately on interrupt frame")

    -- Verify SG ADS choke tightens spread to ~0.45x
    frame = frame + 40
    local vHip = ammo.update(s, player, commit, { enabled = true, rightDown = false })
    local hipSpread = vHip.primary.spreadDeg
    for _ = 1, 20 do
        frame = frame + 1
        ammo.update(s, player, commit, { enabled = true, rightDown = true })
    end
    local vAds = ammo.update(s, player, commit, { enabled = true, rightDown = true })
    assert(vAds.primary.ads == true and vAds.primary.spreadDeg < hipSpread * 0.55, "SG ADS must choke spread tightly")
    tactical.exitMode(s, player)
end
print("3. Shotgun stratified pellets, interruptible shell reload & ADS choke passed.")

-- === 4. LMG Sustained-Fire Inertia (0.55x After 4 Shots) ===
do
    local s = freshState("primary_lmg", { p = 0, a = 0, b = 0, m = 0 }, 80)
    local player = makePlayer(100, 100)
    local commit = makeCommit(s)
    assert(tactical.forceDraw(s, player, "weaponPrimary"))
    aimDir = { x = 1, y = 0, dist = 100 }

    -- Shot 1..3: normal recoil
    local climb1, climb5Delta
    for shot = 1, 6 do
        local before = combat.state().climbDeg
        local v = ammo.update(s, player, commit, { enabled = true, fireDown = true, firePressed = (shot == 1) })
        local delta = combat.state().climbDeg - before
        if shot == 1 then climb1 = delta end
        if shot == 5 then
            assert(v.primary.sustained == true, "LMG shot 5+ must engage sustained-fire inertia")
            climb5Delta = delta
        end
        frame = frame + 6
    end
    assert(climb5Delta < climb1 * 0.62, "LMG sustained inertia must cut per-shot climb to ~0.55x")
    tactical.exitMode(s, player)
end
print("4. LMG sustained-fire inertia (0.55x recoil after 4 shots) passed.")

-- === 5. Default RMB ADS Move Slow, 0.4x Airborne Hover, Gravity Commutativity, Fuel Exhaustion & Clean Unwind ===
do
    local s = freshState("primary_ar", { p = 0, a = 0, b = 0, m = 0 }, 60)
    local player = makePlayer(100, 100)
    local commit = makeCommit(s)
    local plat = EntityGetFirstComponentIncludingDisabled(player, "CharacterPlatformingComponent")
    local motion = EntityGetFirstComponentIncludingDisabled(player, "CharacterDataComponent")
    assert(tactical.forceDraw(s, player, "weaponPrimary"))

    -- Ground ADS: slows run_velocity by 0.58x, does NOT engage hover or drain fuel
    local vGnd = ammo.update(s, player, commit, { enabled = true, rightDown = true })
    assert(vGnd.primary.ads == true and vGnd.primary.hover == false)
    assert(math.abs(ComponentGetValue2(plat, "run_velocity") - 150 * 0.58) < 0.01)
    assert(math.abs(ComponentGetValue2(motion, "mFlyingTimeLeft") - 3.0) < 0.0001)

    -- Lift off ground with downward fall velocity -> Airborne ADS engages Hover!
    ComponentSetValue2(motion, "is_on_ground", false)
    ComponentSetValue2(motion, "mVelocity", 40, 120)
    frame = frame + 1
    local vAir = ammo.update(s, player, commit, { enabled = true, rightDown = true })
    assert(vAir.primary.hover == true)
    assert(math.abs(ComponentGetValue2(plat, "pixel_gravity") - 350 * 0.02) < 0.01)
    local _, vy1 = ComponentGetValue2(motion, "mVelocity")
    assert(vy1 < 120, "Hover must actively damp downward falling speed")
    -- Fuel drains at EXACT 0.4x vanilla rate (0.4 / 60 per frame)
    assert(math.abs(ComponentGetValue2(motion, "mFlyingTimeLeft") - (3.0 - 0.4 / 60)) < 0.0001)

    -- Algebraic commutativity test: external Tarot Moon (x0.6 gravity) applied during hover!
    ComponentSetValue2(plat, "pixel_gravity", ComponentGetValue2(plat, "pixel_gravity") * 0.6)
    -- Release ADS -> hover & move slow unwind cleanly, leaving exact 350 * 0.6 = 210 gravity & 150 run_velocity!
    frame = frame + 1
    ammo.update(s, player, commit, { enabled = true, rightDown = false })
    assert(math.abs(ComponentGetValue2(plat, "pixel_gravity") - 210) < 0.01, "Hover unwind must preserve external gravity multiplier!")
    assert(math.abs(ComponentGetValue2(plat, "run_velocity") - 150) < 0.01, "ADS release must restore exact run_velocity")
    -- Remove Tarot Moon -> back to exact 350!
    ComponentSetValue2(plat, "pixel_gravity", ComponentGetValue2(plat, "pixel_gravity") / 0.6)
    assert(math.abs(ComponentGetValue2(plat, "pixel_gravity") - 350) < 0.01)

    -- Fuel exhaustion automatically releases hover & restores gravity!
    ComponentSetValue2(motion, "mFlyingTimeLeft", 0.005)
    frame = frame + 1
    local vDry = ammo.update(s, player, commit, { enabled = true, rightDown = true })
    assert(vDry.primary.hover == false and ComponentGetValue2(motion, "mFlyingTimeLeft") == 0)
    assert(math.abs(ComponentGetValue2(plat, "pixel_gravity") - 350) < 0.01)

    -- ESC Pause / Exit Tactical Mode immediately unwinds ADS speed scaling too!
    tactical.suspendForPause(s, player)
    assert(math.abs(ComponentGetValue2(plat, "run_velocity") - 150) < 0.01)
    assert(not EntityHasTag(player, "nh_primary_ads_move") and not EntityHasTag(player, "nh_primary_ads_hover"))
    tactical.exitMode(s, player)
end
print("5. Default RMB ADS move scaling, 0.4x hover, gravity commutativity, fuel exhaustion & clean unwind passed.")

-- === 6. SR 0.5s Steady-Aim Charge (+25% Dmg, +1 Pierce) & Slot C Default ADS Guard ===
do
    local s = freshState("primary_sr", { p = 0, a = 0, b = 0, m = 0 }, 30)
    local player = makePlayer(100, 100)
    local commit = makeCommit(s)
    assert(tactical.forceDraw(s, player, "weaponPrimary"))
    aimDir = { x = 1, y = 0, dist = 160 }

    -- Charge SR ADS for 30 frames (0.5s)
    local vLast
    for _ = 1, 30 do
        frame = frame + 1
        vLast = ammo.update(s, player, commit, { enabled = true, rightDown = true })
    end
    assert(vLast.primary.adsChargeRatio >= 0.999, "SR ADS must reach full charge at 30 frames")

    -- Fire charged SR shot: dmg = 42 * 1.25 / 25 = 2.10, pierce = 1 + 1 = 2 -> ground_penetration_coeff = 2!
    spawnedProjs = {}
    frame = frame + 1
    ammo.update(s, player, commit, { enabled = true, rightDown = true, fireDown = true, firePressed = true })
    assert(#spawnedProjs == 1)
    local pc = EntityGetFirstComponentIncludingDisabled(spawnedProjs[1], "ProjectileComponent")
    assert(math.abs(ComponentGetValue2(pc, "damage") - (42 * 1.25 / 25)) < 0.001, "Charged SR shot must deal +25% damage")
    assert(ComponentGetValue2(pc, "penetrate_entities") == true and ComponentGetValue2(pc, "ground_penetration_coeff") == 2)
    assert(combat.state().adsChargeFrames == 0, "Firing must consume SR steady-aim charge")
    tactical.exitMode(s, player)

    -- Slot C module equipped suppresses default RMB ADS!
    local sC = freshState("primary_ar", { p = 0, a = 0, b = 0, m = 0, slotC = "tactical_ub_grenade" }, 30)
    local playerC = makePlayer(100, 100)
    assert(tactical.forceDraw(sC, playerC, "weaponPrimary"))
    local vC = ammo.update(sC, playerC, makeCommit(sC), { enabled = true, rightDown = true })
    assert(vC.primary.ads == false and vC.primary.hover == false, "Slot C module must override/suppress default RMB ADS")
    tactical.exitMode(sC, playerC)
end
print("6. SR 0.5s steady-aim charge (+25% dmg, +1 pierce) & Slot C default ADS guard passed.")

-- === 7. Tactical HUD True Geometric Crosshair, Climbed Impact Dot, SR Laser & Hover Gauge ===
do
    local hud = dofile("mods/noita_hideout/files/tactical_hud.lua")
    local rects, texts = {}, {}
    GUI_OPTION = { NonInteractive = 1, NoPositionTween = 2 }
    function GameGetIsGamepadConnected() return false end
    function DEBUG_GetMouseWorld() return 220, 96 end
    function GameGetCameraBounds() return 0, 0, 427, 240 end
    function GuiOptionsAddForNextWidget() end
    function GuiZSetForNextWidget() end
    function GuiColorSetForNextWidget() end
    function GuiGetTextDimensions(_, txt) return #tostring(txt or "") * 5, 7 end
    function GuiImage(_, id, x, y, _, a, w, h) rects[id] = { x = x, y = y, w = w, h = h, a = a } end
    function GuiText(_, x, y, txt) texts[#texts + 1] = { x = x, y = y, txt = txt } end

    local player = makePlayer(100, 100)
    local tacView = {
        active = true, family = "firearm",
        primary = {
            kind = "primary_sr",
            spreadDeg = 4.0,
            climbDeg = 3.5,
            climbRad = -math.rad(3.5),
            aimDist = 120,
            muzzleX = 116, muzzleY = 96,
            impactWorldX = 220, impactWorldY = 84,
            ads = true,
            hover = true,
            hoverFuelRatio = 0.65,
            adsChargeRatio = 1.0,
            sustained = true,
        },
    }
    hud.drawReticle(1, player, tacView, { rounds = 5, max = 5 }, nil, nil, 640, 360, function(zh) return zh end)

    -- Verify 4 geometric arms (7850..7853), raw cursor pip (7854), climb dot (7855), LMG pips (7856..7857),
    -- SR laser dots (7801..7814), SR charge bar (7862), and hover fuel bar (7875)!
    assert(rects[7850] and rects[7851] and rects[7852] and rects[7853], "4 geometric reticle arms must render")
    assert(rects[7854] and rects[7855], "Cursor anchor pip and climbed impact calibration dot must render")
    assert(rects[7856] and rects[7857], "Sustained-fire side lock pips must render")
    assert(rects[7801] and rects[7814], "SR steady-aim laser segments must render")
    assert(rects[7862], "SR charge bar must render")
    assert(rects[7875], "Air-hover fuel micro-gauge must render")
    -- Verify arms expand wider when spreadDeg increases!
    local gapSmall = rects[7851].y - rects[7850].y
    tacView.primary.spreadDeg = 12.0
    rects = {}
    hud.drawReticle(1, player, tacView, { rounds = 5, max = 5 }, nil, nil, 640, 360, function(zh) return zh end)
    local gapLarge = rects[7851].y - rects[7850].y
    assert(gapLarge > gapSmall + 8, "Geometric crosshair arms must visibly widen with spreadDeg")
    -- Verify ui.lua renders primary ammo HUD cleanly without requiring legacy ammo.modes!
    do
        NHPerks = { enabled = false, panelSpace = function() return 0 end, draw = function() end }
        NHSpells = NHSpells or {}
        function GuiCreate() return 1 end
        function GuiStartFrame() end
        function GuiOptionsAdd() end
        function GuiIdPush() end
        function GuiIdPop() end
        function GuiZSet() end
        function GuiImageNinePiece() end
        function GuiTooltip() end
        function GuiButton() return false end
        function GuiGetScreenDimensions() return 640, 360 end
        function GuiGetImageDimensions() return 16, 16 end
        function GuiGetPreviousWidgetInfo() return false, false, false, 0, 0, 0, 0, 0, 0, 0, 0 end
        function InputIsMouseButtonDown() return false end
        function InputIsMouseButtonJustDown() return false end
        function InputIsMouseButtonJustUp() return false end
        function InputIsKeyDown() return false end
        function InputGetMousePosOnScreen() return 0, 0 end
        function GameIsInventoryOpen() return false end
        dofile("mods/noita_hideout/files/ui.lua")
        local drawnPrimaryHud = false
        local prevText = GuiText
        function GuiText(_, x, y, txt)
            if tostring(txt):find("SR%-0", 1, false) then drawnPrimaryHud = true end
            prevText(_, x, y, txt)
        end
        NHUI.draw({
            open = false, lang = "zh",
            reticlePlayer = player,
            tactical = tacView,
            ammo = { kind = "primary_sr", rounds = 5, max = 5, reserve = 30, primary = tacView.primary },
        }, function() end)
        GuiText = prevText
        assert(drawnPrimaryHud, "ui.lua must draw primary ammo HUD without crashing on nil ammo.modes")
    end
end
print("7. Tactical HUD geometric crosshair, climb dot, SR laser, hover gauge & primary ammo HUD passed.")
print("ALL PRIMARY GUNSMITH PHASE 2 SPECS PASSED!")
