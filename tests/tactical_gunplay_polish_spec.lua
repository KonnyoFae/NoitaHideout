-- Comprehensive verification spec for:
--   1. Gradient Spread Preview Lines (fire + fade-out + ADS + Stabilizer)
--   2. Tactical Hitmarkers (4-tier X + verified vanilla audio + throttling), Bottom-Right Killfeed & BF1/HD2 Kill Skull Counter
--   3. Player Shield Independent Hit / Cell Break / Full Break (+ spill) / Recharge AV & Red/Blue Flash Separation
--   4. Tactical Mobility System (Tactical Mode only, Shift Option B: 0ms Dash w/ Backstep neutral + i-frames -> Seamless Sprint, 15% jetpack floor)

local function assertEq(a, b, msg)
    if a ~= b then error((msg or "assertEq failed") .. ": got " .. tostring(a) .. ", expected " .. tostring(b), 2) end
end
local function assertNear(a, b, eps, msg)
    if type(a) ~= "number" or math.abs(a - b) > (eps or 1e-4) then
        error((msg or "assertNear failed") .. ": got " .. tostring(a) .. ", expected " .. tostring(b), 2)
    end
end
local function assertTrue(v, msg)
    if not v then error(msg or "assertTrue failed", 2) end
end

local frame = 100
local globals = {}
local sounds = {}
local particles = {}
local guiImages = {}
local guiTexts = {}
local nextEntId = 200
local entities = {}
local worldStateId = 1

local function makeEntity(tags, comps, name)
    local id = nextEntId
    nextEntId = nextEntId + 1
    local tset = {}
    for _, t in ipairs(tags or {}) do tset[t] = true end
    entities[id] = {
        id = id, alive = true, name = name or "", x = 100, y = 200, rot = 0, sx = 1, sy = 1,
        tags = tset, comps = comps or {}, children = {},
    }
    return id
end

local function addComp(eid, ctype, fields, ctags)
    local ent = entities[eid]
    local c = { _type = ctype, _tags = {}, _fields = {}, _meta = {}, _objects = {} }
    if type(ctags) == "string" then
        for t in ctags:gmatch("[^,]+") do c._tags[t] = true end
    end
    for k, v in pairs(fields or {}) do
        if k == "_tags" then
            for t in tostring(v):gmatch("[^,]+") do c._tags[t] = true end
        else
            c._fields[k] = v
        end
    end
    ent.comps[#ent.comps + 1] = c
    return c
end

local function resetWorld()
    frame = 100
    globals = {}
    sounds = {}
    particles = {}
    guiImages = {}
    guiTexts = {}
    entities = {}
    nextEntId = 200
    entities[worldStateId] = {
        id = worldStateId, alive = true, name = "world", x = 0, y = 0, tags = {}, comps = {}, children = {},
    }
    local ws = addComp(worldStateId, "WorldStateComponent", {})
    ws._meta.damage_flash_multiplier = "1"
end

-- Install lightweight Noita engine mock
_G.GameGetFrameNum = function() return frame end
_G.GlobalsGetValue = function(k, def) local v = globals[k]; return v ~= nil and v or def end
_G.GlobalsSetValue = function(k, v) globals[k] = tostring(v) end
_G.GamePlaySound = function(bank, ev, x, y) sounds[#sounds + 1] = { bank = bank, event = ev, frame = frame, x = x, y = y } end
_G.GameCreateCosmeticParticle = function(mat, x, y) particles[#particles + 1] = { mat = mat, x = x, y = y, frame = frame } end
_G.GameScreenshake = function() end
_G.GameGetWorldStateEntity = function() return worldStateId end
_G.GameTextGetTranslatedOrNot = function(s)
    if s == "$animal_shotgunner" then return "霰弹枪席西" end
    if s == "$animal_robot" then return "钢铁卫兵" end
    return s
end
_G.GameGetCameraBounds = function() return 0, 0, 320, 180 end
_G.DEBUG_GetMouseWorld = function() return 180, 100 end
_G.RaytraceSurfaces = function(x1, y1, x2, y2) return false, x2, y2 end
_G.EntityGetIsAlive = function(id) return entities[id] ~= nil and entities[id].alive end
_G.EntityGetName = function(id) return entities[id] and entities[id].name or "" end
_G.EntityGetTransform = function(id) local e = entities[id]; if not e then return nil end return e.x, e.y, e.rot, e.sx, e.sy end
_G.EntitySetTransform = function(id, x, y, r, sx, sy) local e = entities[id]; if e then e.x, e.y, e.rot, e.sx, e.sy = x, y, r or 0, sx or 1, sy or 1 end end
_G.EntityHasTag = function(id, tag) return entities[id] and entities[id].tags[tag] == true or false end
_G.EntityAddTag = function(id, tag) if entities[id] then entities[id].tags[tag] = true end end
_G.EntityRemoveTag = function(id, tag) if entities[id] then entities[id].tags[tag] = nil end end
_G.EntityGetWithTag = function(tag)
    local out = {}
    for id, e in pairs(entities) do if e.alive and e.tags[tag] then out[#out + 1] = id end end
    return out
end
_G.EntityGetAllChildren = function(id) return entities[id] and entities[id].children or {} end
_G.EntityGetFirstComponentIncludingDisabled = function(id, ctype, tag)
    local e = entities[id]
    if not e then return nil end
    for _, c in ipairs(e.comps) do
        if c._type == ctype and (not tag or c._tags[tag]) then return c end
    end
    return nil
end
_G.EntityGetComponentIncludingDisabled = function(id, ctype, tag)
    local e = entities[id]
    if not e then return {} end
    local out = {}
    for _, c in ipairs(e.comps) do
        if c._type == ctype and (not tag or c._tags[tag]) then out[#out + 1] = c end
    end
    return out
end
_G.EntityAddComponent2 = function(id, ctype, fields)
    if not entities[id] then return nil end
    return addComp(id, ctype, fields)
end
_G.EntityRemoveComponent = function(id, comp)
    local e = entities[id]
    if not e then return end
    for i = #e.comps, 1, -1 do if e.comps[i] == comp then table.remove(e.comps, i); break end end
end
_G.ComponentGetValue2 = function(c, k)
    if not c then return nil end
    local v = c._fields[k]
    if k == "mVelocity" and type(v) == "table" then return v[1], v[2] end
    return v
end
_G.ComponentSetValue2 = function(c, k, v1, v2)
    if not c then return end
    if k == "mVelocity" then c._fields[k] = { v1, v2 } else c._fields[k] = v1 end
end
_G.ComponentObjectGetValue2 = function(c, obj, k)
    return c and c._objects[obj] and c._objects[obj][k]
end
_G.ComponentObjectSetValue2 = function(c, obj, k, v)
    if not c then return end
    c._objects[obj] = c._objects[obj] or {}
    c._objects[obj][k] = v
end
_G.ComponentGetMetaCustom = function(c, k) return c and c._meta[k] end
_G.ComponentSetMetaCustom = function(c, k, v) if c then c._meta[k] = tostring(v) end end
_G.ComponentAddTag = function(c, t) if c then c._tags[t] = true end end
_G.ComponentRemoveTag = function(c, t) if c then c._tags[t] = nil end end
_G.ComponentHasTag = function(c, t) return c and c._tags[t] == true or false end

-- GUI mocks for HUD draw verification
_G.GUI_OPTION = { NonInteractive = 1, NoPositionTween = 2 }
_G.GuiOptionsAddForNextWidget = function() end
_G.GuiZSetForNextWidget = function() end
_G.GuiColorSetForNextWidget = function() end
_G.GuiImage = function(gui, id, x, y, tex, alpha, sx, sy, rot)
    guiImages[#guiImages + 1] = { id = id, x = x, y = y, tex = tex, alpha = alpha, sx = sx, sy = sy, rot = rot }
end
_G.GuiText = function(gui, x, y, text, scale)
    guiTexts[#guiTexts + 1] = { x = x, y = y, text = text, scale = scale }
end
_G.GuiGetTextDimensions = function(gui, text, scale)
    return #(tostring(text or "")) * 5 * (scale or 1), 8 * (scale or 1)
end
_G.GuiGetImageDimensions = function() return 16, 16 end
_G.dofile_once = dofile

local fb = dofile("mods/noita_hideout/files/combat_feedback.lua")
local shfb = dofile("mods/noita_hideout/files/shield_feedback.lua")
local mob = dofile("mods/noita_hideout/files/tactical_mobility.lua")
local hud = dofile("mods/noita_hideout/files/tactical_hud.lua")

local function tr(zh, en) return zh end

-- =========================================================================
-- TEST 1: Spread Preview Lines (2 rays on fire/ADS, 1 ray on Stabilizer, hidden when idle)
-- =========================================================================
do
    resetWorld()
    local player = makeEntity({ "player_unit" })
    local tactical = {
        active = true, family = "firearm",
        primary = {
            spreadDeg = 4.0, spreadPreviewAlpha = 0, previewMaxRange = 200,
            aimAngle = 0, climbRad = 0, climbDeg = 0, aimDist = 100,
            muzzleX = 110, muzzleY = 100, impactWorldX = 210, impactWorldY = 100,
            ads = false, stabilizer = false,
        },
    }
    hud.drawReticle({}, player, tactical, nil, nil, nil, 640, 360, tr, nil)
    local rayCount = 0
    for _, im in ipairs(guiImages) do if im.tex == "mods/noita_hideout/files/ui_spread_ray.png" then rayCount = rayCount + 1 end end
    assertEq(rayCount, 0, "Idle primary weapon must NOT draw spread preview rays")

    guiImages = {}
    tactical.primary.spreadPreviewAlpha = 0.85
    hud.drawReticle({}, player, tactical, nil, nil, nil, 640, 360, tr, nil)
    rayCount = 0
    for _, im in ipairs(guiImages) do if im.tex == "mods/noita_hideout/files/ui_spread_ray.png" then rayCount = rayCount + 1 end end
    assertEq(rayCount, 2, "Firing/ADS primary weapon must draw exactly 2 spread preview boundary rays")

    guiImages = {}
    tactical.primary.stabilizer = true
    hud.drawReticle({}, player, tactical, nil, nil, nil, 640, 360, tr, nil)
    rayCount = 0
    for _, im in ipairs(guiImages) do if im.tex == "mods/noita_hideout/files/ui_spread_ray.png" then rayCount = rayCount + 1 end end
    assertEq(rayCount, 1, "Active Stabilizer collapses spread preview into 1 crisp ray")
end

-- =========================================================================
-- TEST 2: Combat Feedback (Hitmarker, Audio Throttling, Casting Mode Isolation,
--         Bottom-Right Killfeed Collapse, BF1/HD2 Center-Lower Skull Counter)
-- =========================================================================
do
    resetWorld()
    fb.resetHud()
    local player = makeEntity({ "player_unit" })
    local enemy1 = makeEntity({ "enemy", "mortal" }, {}, "$animal_shotgunner")
    addComp(enemy1, "DamageModelComponent", { hp = 2.0, max_hp = 2.0 })
    local robot = makeEntity({ "enemy", "mortal", "robot" }, {}, "$animal_robot")
    addComp(robot, "DamageModelComponent", { hp = 4.0, max_hp = 4.0 })
    local vanillaWandProj = makeEntity({}) -- NO nh_fb_src tag!
    local tacBullet = makeEntity({})
    fb.tagProjectile(tacBullet, fb.encodeSource({ kind = "primary_ar", zh = "突击步枪", en = "AR", color = "40b8ff" }))

    -- 2a) Casting mode vanilla wand damage & kill MUST be ignored!
    assertEq(fb.onEnemyDamage(enemy1, 1.0, "$damage_projectile", player, true, vanillaWandProj), false,
        "Casting Mode vanilla wand kill must NOT trigger Tactical Killfeed/Hitmarker")
    local view = fb.poll(frame)
    assertEq(view.hitmarker, nil, "No hitmarker on vanilla wand hit")
    assertEq(view.killfeed, nil, "No killfeed on vanilla wand kill")
    assertEq(view.streak, nil, "No streak counter on vanilla wand kill")

    -- 2b) Tactical bullet flesh hit + shotgun same-frame sound throttling
    assertTrue(fb.onEnemyDamage(enemy1, 0.5, "$damage_projectile", player, false, tacBullet), "Tactical flesh hit recorded")
    local sfxAfter1 = #sounds
    assertTrue(sfxAfter1 >= 1, "First flesh hit plays verified vanilla audio")
    -- 5 more pellets on same frame must be throttled (no ear-blasting!)
    for _ = 1, 5 do fb.onEnemyDamage(enemy1, 0.2, "$damage_projectile", player, false, tacBullet) end
    assertEq(#sounds, sfxAfter1, "Same-frame shotgun pellets must be throttled")

    -- 2c) Armor hit on robot after cooldown
    frame = frame + 4
    local sfxBeforeArmor = #sounds
    assertTrue(fb.onEnemyDamage(robot, 0.5, "$damage_projectile", player, false, tacBullet), "Armor hit recorded")
    assertTrue(#sounds > sfxBeforeArmor, "Armor hit plays metalhollow sound after 3-frame cooldown")
    view = fb.poll(frame)
    assertEq(view.hitmarker.tier, "armor", "Robot target classified as armor hitmarker")

    -- 2d) Fatal kill bypasses normal cooldown & deduplicates same entity ID!
    local sfxBeforeKill = #sounds
    assertTrue(fb.onEnemyDamage(enemy1, 2.0, "$damage_projectile", player, true, tacBullet), "Fatal tactical hit emits kill")
    assertTrue(#sounds > sfxBeforeKill, "Kill confirmation sound bypasses normal hit cooldown")
    assertEq(fb.onEnemyDamage(enemy1, 1.0, "$nh_hideout_shrapnel", player, true, tacBullet), false,
        "Duplicate fatal tick on already-counted enemy must be deduplicated")

    -- 2e) Second identical kill within 1.5s folds into x2 in Killfeed AND advances BF1/HD2 streak to 2!
    frame = frame + 12
    local enemy2 = makeEntity({ "enemy", "mortal" }, {}, "$animal_shotgunner")
    addComp(enemy2, "DamageModelComponent", { hp = 0, max_hp = 2.0 })
    assertTrue(fb.onEnemyDamage(enemy2, 2.0, "$damage_projectile", player, true, tacBullet), "Second kill emitted")

    -- 2f) Fire Support bombardment kill also appears in Killfeed & advances streak to 3!
    frame = frame + 10
    local enemy3 = makeEntity({ "enemy", "mortal" }, {}, "$animal_robot")
    addComp(enemy3, "DamageModelComponent", { hp = 0, max_hp = 4.0 })
    assertTrue(fb.onEnemyDamage(enemy3, 10.0, "$nh_hideout_strike_artillery", player, true, 0), "Bombardment kill emitted")

    view = fb.poll(frame)
    assertEq(view.hitmarker.tier, "kill", "Kill hitmarker stays highest priority")
    assertEq(view.streak.count, 3, "BF1/HD2 Kill Streak Counter must be 3")
    assertEq(#view.killfeed, 2, "Identical kills folded into 1 row + bombardment row = 2 rows")
    assertEq(view.killfeed[1].count, 2, "Folded shotgunner row shows x2")
    assertEq(view.killfeed[2].weaponZh, "炮击支援", "Bombardment row resolves localized strike name")

    -- 2g) Verify HUD rendering places Killfeed Bottom-Right above stormInset & Skull Center-Lower
    guiImages, guiTexts = {}, {}
    local stormInset = 34
    hud.drawCombatFeedback({}, player, view, 640, 360, tr, stormInset, true, false)
    local skullImg = nil
    for _, im in ipairs(guiImages) do
        if im.tex == "mods/noita_hideout/files/ui_kill_skull.png" then skullImg = im end
    end
    assertTrue(skullImg ~= nil, "BF1/HD2 skull icon must render when kill streak > 0")
    assertTrue(skullImg.y > 180 and skullImg.y < 360 - stormInset, "Skull counter sits cleanly center-lower above bottom bar")
    local foundStreakText, foundFeedAboveStorm = false, false
    for _, t in ipairs(guiTexts) do
        if t.text == "x3" then foundStreakText = true end
        if t.text:find("炮击支援", 1, true) and t.y < (360 - stormInset) and t.x > 400 then
            foundFeedAboveStorm = true
        end
    end
    assertTrue(foundStreakText, "Kill streak counter displays x3")
    assertTrue(foundFeedAboveStorm, "Killfeed sits bottom-right strictly above storm timer bar")

    -- 2h) Streak expires cleanly after 4.5s (270 frames)
    frame = frame + 280
    view = fb.poll(frame)
    assertEq(view.streak, nil, "Kill streak resets after 4.5s window")
end

-- =========================================================================
-- TEST 3: Player Shield Independent AV & Red/Blue Damage Flash Separation
-- =========================================================================
do
    resetWorld()
    shfb.resetHud()
    local player = makeEntity({ "player_unit" })
    local ws = EntityGetFirstComponentIncludingDisabled(worldStateId, "WorldStateComponent")

    -- 3a) Active shield suppresses vanilla red damage_flash_multiplier to 0; restore brings back 1
    shfb.syncDamageFlash(true)
    assertEq(ComponentGetMetaCustom(ws, "damage_flash_multiplier"), "0", "Active shield suppresses vanilla red flash")
    shfb.syncDamageFlash(false)
    assertEq(ComponentGetMetaCustom(ws, "damage_flash_multiplier"), "1", "Disabling suppression restores exact original flash multiplier")

    -- 3b) Shield hit -> blue vignette + drain ghost + shield/block sound + zero crimson spill
    shfb.syncDamageFlash(true)
    sounds = {}
    shfb.emit(player, "hit", { before = 120000, after = 90000, maxCharge = 120000, spill = 0 })
    assertEq(sounds[1].event, "player_projectiles/shield/block", "Shield hit plays vanilla shield/block")
    local sv = shfb.poll(frame)
    assertEq(sv.overlay.kind, "hit", "Overlay shows shield hit blue vignette")
    assertEq(sv.spillAlpha, 0, "Pure shield absorb produces zero red spill pulse")
    assertTrue(sv.ghost ~= nil and sv.ghost.charge == 120000, "Drain ghost tracks pre-hit shield charge")

    -- 3c) Full shield break with HP spill -> deactivate + glass shatter + corner cracks + crimson spill + restores red flash!
    frame = frame + 5
    sounds = {}
    shfb.emit(player, "full_break", { before = 30000, after = 0, maxCharge = 120000, spill = 1.5 })
    assertEq(ComponentGetMetaCustom(ws, "damage_flash_multiplier"), "1", "Full break immediately restores vanilla red flash")
    assertEq(#sounds, 2, "Full break plays layered deactivate + glass shatter cues")
    assertEq(sounds[1].event, "player_projectiles/shield/deactivate", "Layer 1 is shield deactivate")
    assertEq(sounds[2].event, "collision/glass_potion/destroy", "Layer 2 is glass shatter")
    sv = shfb.poll(frame)
    assertEq(sv.overlay.kind, "full_break", "Overlay enters full_break shatter mode")
    assertTrue(sv.overlay.crackAlpha > 0.5, "Full break draws corner shatter cracks")
    assertTrue(sv.spillAlpha > 0.3, "Spill damage adds crimson edge warning")

    guiImages = {}
    shfb.drawOverlay({}, sv, 640, 360)
    local crackCount = 0
    for _, im in ipairs(guiImages) do
        if im.tex and im.tex:find("ui_shield_crack_", 1, true) then crackCount = crackCount + 1 end
    end
    assertEq(crackCount, 4, "Full break renders all 4 corner crack overlays")

    -- 3d) Recharge start & full charge cues
    frame = frame + 40
    sounds = {}
    shfb.emit(player, "recharge_start", { before = 0, after = 500, maxCharge = 120000 })
    assertEq(sounds[1].event, "player_projectiles/shield/activate", "Recharge start plays shield/activate")
    frame = frame + 40
    sounds = {}
    shfb.emit(player, "full_charge", { before = 119500, after = 120000, maxCharge = 120000 })
    assertEq(sounds[1].event, "player_projectiles/shield/enable", "Full charge plays shield/enable")
end

-- =========================================================================
-- TEST 4: Tactical Mobility (Tactical Mode only, Shift Option B, Backstep,
--         i-frames, Seamless Sprint, 15% Fuel Safety Floor, Reversible Speed)
-- =========================================================================
do
    resetWorld()
    mob.reset()
    local player = makeEntity({ "player_unit" })
    local plat = addComp(player, "CharacterPlatformingComponent", {
        run_velocity = 154, velocity_min_x = -60, velocity_max_x = 60, fly_velocity_x = 52,
    })
    local motion = addComp(player, "CharacterDataComponent", {
        mFlyingTimeLeft = 3.0, fly_time_max = 3.0, is_on_ground = true, mVelocity = { 0, 0 },
    })

    -- 4a) Casting Mode (tacticalActive = false): Shift does NOTHING
    local mv = mob.update(player, { tacticalActive = false, shiftOverride = true, moveDir = 1 })
    assertEq(mv, nil, "Mobility strictly disabled outside Tactical Mode")
    assertNear(ComponentGetValue2(plat, "run_velocity"), 154, 0.01, "Base run_velocity untouched in Casting Mode")

    -- 4b) Neutral Shift press (moveDir = 0, aiming right -> facingX = +1) => 0ms BACKSTEP LEFT (-1)!
    sounds = {}
    mv = mob.update(player, { tacticalActive = true, shiftOverride = true, moveDir = 0, facingX = 1 })
    assertTrue(mv.dashing and mv.justDashed, "Shift Option B triggers 0ms instant dash on rising edge")
    assertEq(mv.dashDir, -1, "Neutral dash without A/D must backstep opposite aim/facing (+1 -> -1)")
    assertNear(ComponentGetValue2(motion, "mFlyingTimeLeft"), 3.0 * (1 - mob.DASH_FUEL_FRAC), 0.01, "Dash spends 24% jetpack fuel")
    assertEq(sounds[1].event, "player/air_whoosh", "Dash plays air_whoosh sound")
    local guard = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", "nh_tactical_dash_guard")
    assertTrue(guard ~= nil and ComponentGetValue2(guard, "value_int") == frame + mob.IFRAME_FRAMES, "Dash arms i-frame guard")

    -- 4c) Continue holding Shift + pressing Right (moveDir = +1) => finishes dash, seamlessly enters Tactical Sprint!
    for i = 1, mob.DASH_FRAMES do
        frame = frame + 1
        mv = mob.update(player, { tacticalActive = true, shiftOverride = true, moveDir = 1, facingX = 1 })
    end
    assertEq(mv.dashing, false, "Dash ends after DASH_FRAMES")
    assertEq(mv.sprinting, true, "Holding Shift + A/D seamlessly transitions from Dash into Tactical Sprint")
    assertNear(ComponentGetValue2(plat, "run_velocity"), 154 * 1.42, 0.1, "Tactical sprint scales run_velocity by 1.42x")
    assertTrue(mv.sprintPose > 0, "Sprint begins raising weapon barrel pose")
    assertTrue(mob.weaponPosePitchRad(1) < 0 and mob.weaponPosePitchRad(-1) > 0, "High-port barrel pitch tilts upward on both facings")

    -- 4d) Sprint drains fuel down to 15% safety floor and stops automatically (never drains to 0!)
    ComponentSetValue2(motion, "mFlyingTimeLeft", 3.0 * 0.16)
    for _ = 1, 20 do
        frame = frame + 1
        mv = mob.update(player, { tacticalActive = true, shiftOverride = true, moveDir = 1, facingX = 1 })
    end
    assertEq(mv.sprinting, false, "Sprint stops cleanly at 15% fuel safety floor")
    assertTrue(ComponentGetValue2(motion, "mFlyingTimeLeft") >= 3.0 * mob.SPRINT_FLOOR_FRAC - 0.005, "Fuel never drops below 15% safety floor from sprinting")
    assertNear(ComponentGetValue2(plat, "run_velocity"), 154, 0.05, "Exiting sprint restores EXACT original run_velocity")

    -- 4e) Katana passive sprint caps tactical sprint multiplier cleanly & unwinds losslessly
    EntityAddTag(player, "nh_katana_sprint")
    ComponentSetValue2(motion, "mFlyingTimeLeft", 3.0)
    frame = frame + 40
    -- Release shift first, then test sprint directly during dash cooldown or post-dash
    mob.update(player, { tacticalActive = true, shiftOverride = false, moveDir = 0, facingX = 1 })
    frame = frame + 1
    mob.update(player, { tacticalActive = true, shiftOverride = true, moveDir = 1, facingX = 1 })
    for _ = 1, mob.DASH_FRAMES do
        frame = frame + 1
        mv = mob.update(player, { tacticalActive = true, shiftOverride = true, moveDir = 1, facingX = 1 })
    end
    assertEq(mv.sprinting, true, "Sprint activates with katana tag")
    assertNear(ComponentGetValue2(plat, "run_velocity"), 154 * 1.15, 0.1, "Katana sprint caps tactical sprint boost to 1.15x")
    mob.reset(player)
    assertNear(ComponentGetValue2(plat, "run_velocity"), 154, 0.05, "mob.reset() unwinds speed with zero drift")
end

-- =========================================================================
-- TEST 5: Top-Left Tactical Weapon & Ammo Rig Panel (Covers Vanilla Quickbar)
-- =========================================================================
do
    resetWorld()
    _G.MagicNumbersGetValue = function(k)
        if k == "UI_BARS_POS_X" then return "20" end
        if k == "UI_BARS_POS_Y" then return "20" end
        return "0"
    end
    guiImages, guiTexts = {}, {}
    local tactical = {
        active = true, family = "firearm", keyName = "Q", quickSlots = 8,
        reserve = 180, rigMax = 240, ammoPackUses = 4,
        mobility = { sprinting = true, dashing = false },
        slots = {
            { bay = "weaponPrimary", key = "1", active = true, kind = "primary_ar", rounds = 28, max = 30, zh = "主武器", en = "Primary", shortZh = "主", shortEn = "P" },
            { bay = "weaponMulti",   key = "2", active = false, kind = nil, zh = "多功能", en = "Multi", shortZh = "多", shortEn = "M" },
            { bay = "weaponSupport", key = "3", active = false, kind = nil, zh = "支援", en = "Support", shortZh = "支", shortEn = "S" },
        },
    }
    local ammo = {
        rounds = 28, max = 30, reserve = 180, powered = false,
        primary = { kind = "primary_ar", ammoRatio = 3, ads = true },
    }
    hud.drawWeaponBar({}, tactical, ammo, nil, 640, 360, tr, 34)
    local cover = nil
    for _, im in ipairs(guiImages) do if im.id == 7895 then cover = im end end
    assertTrue(cover ~= nil, "Top-Left cover plate must render over vanilla 8-slot quickbar")
    assertTrue(cover.x <= 20 and cover.y <= 20 and cover.sx >= 176 and cover.alpha >= 0.95,
        "Cover plate must solidly cover vanilla 8-slot quickbar starting at (20,20)")
    local sawStatus, sawRig, sawBackpack = false, false, false
    for _, t in ipairs(guiTexts) do
        if t.text:find("ADS", 1, true) and t.text:find("冲刺", 1, true) then sawStatus = true end
        if t.text:find("备弹 180/240 +4", 1, true) then sawRig = true end
        if t.text:find("背包", 1, true) or t.text:find("保险", 1, true) or t.text:find("护盾", 1, true) then sawBackpack = true end
    end
    assertTrue(sawStatus, "Top-Left panel shows active weapon mode and sprint status")
    assertTrue(sawRig, "Top-Left panel shows ammo rig reserve and ammo pack uses")
    assertEq(sawBackpack, false, "Top-Left combat bar must NOT contain backpack/shield/insurance info")
end

print("PASS: tactical_gunplay_polish_spec")
