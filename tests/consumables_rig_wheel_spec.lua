-- Comprehensive Unit Test Suite for the Consumables Overhaul & Rig Quick-Wheel:
--   1. Compact 176px Top-Left Tactical Weapon Bar + Quick Wheel reticle yield
--   2. Rig Quick-Slots (2/4/6/8 capacity, item filter, downsize compaction, risk value, rescue crate, true death)
--   3. Center Quick-Use Radial Wheel (sector geometry, deadzone, aim lock, RMB cancel, trigger, dual-lang draw)
--   4. 100% Durability, Independent Dual Mastery (Injector & Medical Lv0-30), Proportional Medkits & Post-Op Ward
--   5. All 14 Reworked Injectors (Lv1-3 gating, Iron Flesh, Extra Life vs Rescue priority, Thruster, Bio-Purge, Field Perception, Camo, Cellular Overdrive)
--   6. Unified Consumable VFX/SFX Engine (cosmetic particles, FMOD cues, screen-edge pulse overlay, perception pips)

local settings, flags, globals = {}, {}, {}
local frame = 100
local entities, nextId = {}, 10
local sounds, particles, prints, shakes = {}, {}, {}, {}
local guiRects, guiImages, guiTexts = {}, {}, {}
local keysDown, mouseDown = {}, {}
local mouseWorldX, mouseWorldY = 320, 180
local camX, camY, camW, camH = 0, 0, 640, 360
local gameEffectsCount = {}
local updatingEntity = nil

function ModSettingGet(k) return settings[k] end
function ModSettingSet(k, v) settings[k] = v end
function HasFlagPersistent(k) return flags[k] == true end
function AddFlagPersistent(k) flags[k] = true end
function GlobalsGetValue(k, d) return globals[k] or d end
function GlobalsSetValue(k, v) globals[k] = tostring(v) end
function GameGetFrameNum() return frame end
function GameGetCameraBounds() return camX, camY, camW, camH end
function DEBUG_GetMouseWorld() return mouseWorldX, mouseWorldY end
function GameGetIsGamepadConnected() return false end
function InputIsKeyDown(k) return keysDown[k] == true end
function InputIsMouseButtonDown(b) return mouseDown[b] == true end
function GamePlaySound(bank, event, x, y)
    sounds[#sounds + 1] = { bank = bank, event = event, x = x, y = y }
end
function GameCreateCosmeticParticle(mat, x, y, count, vx, vy, z, lmin, lmax, forceCreate)
    assert(type(mat) == "string" and forceCreate == false, "Cosmetic particles must pass material string & force_create=false")
    particles[#particles + 1] = { mat = mat, x = x, y = y }
end
function GamePrint(msg) prints[#prints + 1] = msg end
function GameScreenshake(strength) shakes[#shakes + 1] = strength end
function GameTextGet() return "简体中文" end
function GameTextGetTranslatedOrNot(s) return s end
function CellFactory_GetType() return -1 end
function MagicNumbersGetValue(k)
    local t = { UI_BARS_POS_X = 20, UI_BARS_POS_Y = 20, UI_BARS_SCALE = 1 }
    return tostring(t[k] or 20)
end

local function makeEntity(tagsStr, x, y)
    nextId = nextId + 1
    local tagSet = {}
    for t in tostring(tagsStr or ""):gmatch("[^,]+") do tagSet[t] = true end
    entities[nextId] = { alive = true, x = x or 0, y = y or 0, parent = 0, tags = tagSet, comps = {}, children = {} }
    return nextId
end

local function addComp(id, kind, fields)
    fields = fields or {}
    fields._tagSet = {}
    for t in tostring(fields._tags or ""):gmatch("[^,]+") do fields._tagSet[t] = true end
    entities[id].comps[kind] = entities[id].comps[kind] or {}
    table.insert(entities[id].comps[kind], fields)
    return fields
end

local function readFile(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

function EntityLoad(path, x, y)
    local xml = readFile(path)
    local tags = xml:match('<Entity [^>]*tags="([^"]*)"') or ""
    local id = makeEntity(tags, x, y)
    for kind, attrs in xml:gmatch("<(%w+Component)%s+([^>]+)/>") do
        local fields = {}
        for k, v in attrs:gmatch('([%w_]+)="([^"]*)"') do fields[k] = tonumber(v) or v end
        addComp(id, kind, fields)
    end
    return id
end
function EntityKill(id) if entities[id] then entities[id].alive = false end end
function EntityGetIsAlive(id) return entities[id] ~= nil and entities[id].alive == true end
function EntityGetParent(id) return entities[id] and entities[id].parent or 0 end
function EntityGetRootEntity(id)
    local p = EntityGetParent(id)
    return (p and p ~= 0) and EntityGetRootEntity(p) or id
end
function EntityGetTransform(id) local e = entities[id]; return e.x, e.y, 0, e.sx or 1, 1 end
function EntityHasTag(id, tag) return entities[id] ~= nil and entities[id].tags[tag] == true end
function EntityAddTag(id, tag) if entities[id] then entities[id].tags[tag] = true end end
function EntityRemoveTag(id, tag) if entities[id] then entities[id].tags[tag] = nil end end
function EntityAddChild(owner, child)
    entities[child].parent = owner
    table.insert(entities[owner].children, child)
end
function EntityGetAllChildren(id, tag)
    local out = {}
    for _, ch in ipairs(entities[id] and entities[id].children or {}) do
        if entities[ch] and entities[ch].alive and (not tag or entities[ch].tags[tag]) then
            out[#out + 1] = ch
        end
    end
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
function EntityGetComponent(id, kind, tag)
    local list = entities[id] and entities[id].comps[kind]
    if not list or not tag then return list end
    local out = {}
    for _, c in ipairs(list) do if c._tagSet[tag] then out[#out + 1] = c end end
    return out
end
function EntityGetComponentIncludingDisabled(id, kind, tag) return EntityGetComponent(id, kind, tag) end
function EntityGetFirstComponentIncludingDisabled(id, kind, tag)
    local list = EntityGetComponent(id, kind, tag)
    return list and list[1] or nil
end
function EntityGetFirstComponent(id, kind, tag) return EntityGetFirstComponentIncludingDisabled(id, kind, tag) end
function EntityAddComponent2(id, kind, fields) return addComp(id, kind, fields) end
function EntityRemoveComponent(id, comp)
    for _, list in pairs(entities[id].comps) do
        for i = #list, 1, -1 do if list[i] == comp then table.remove(list, i) end end
    end
end
function ComponentHasTag(c, tag) return c._tagSet and c._tagSet[tag] == true end
function ComponentAddTag(c, tag) c._tagSet = c._tagSet or {}; c._tagSet[tag] = true end
function ComponentRemoveTag(c, tag) if c._tagSet then c._tagSet[tag] = nil end end
function ComponentGetValue2(c, k)
    local v = c[k]
    if type(v) == "table" then return unpack(v) end
    return v
end
function ComponentSetValue2(c, k, a, b) c[k] = b ~= nil and { a, b } or a end
function GetUpdatedEntityID() return updatingEntity end
function GameGetGameEffectCount(id, eff) return gameEffectsCount[eff] or 0 end
function GetGameEffectLoadTo(target, eff)
    local c = addComp(target, "GameEffectComponent", { effect = eff, frames = 1 })
    return c
end
function dofile_once(path)
    if path == "data/scripts/lib/utilities.lua" then
        GUI_OPTION = { NonInteractive = 1, NoPositionTween = 6 }
        return
    end
    return dofile(path)
end

-- Lightweight GUI mock for tactical_hud, quick_wheel, and consumable_fx draw tests
GUI_OPTION = { NonInteractive = 1, NoPositionTween = 6 }
function GuiOptionsAddForNextWidget() end
function GuiZSetForNextWidget() end
local nextCol
function GuiColorSetForNextWidget(_, r, g, b, a) nextCol = { r, g, b, a } end
function GuiGetImageDimensions(_, path) return 16, 16 end
function GuiGetTextDimensions(_, txt, scale) return #(tostring(txt or "")) * 5 * (scale or 1), 9 * (scale or 1) end
function GuiImage(_, id, x, y, sprite, alpha, sx, sy)
    local rec = { id = id, x = x, y = y, sprite = sprite, alpha = alpha, sx = sx, sy = sy, color = nextCol }
    guiImages[id] = rec
    if sprite and sprite:find("support_card_pixel", 1, true) then guiRects[id] = rec end
    nextCol = nil
end
function GuiText(_, x, y, text, scale)
    guiTexts[#guiTexts + 1] = { x = x, y = y, text = tostring(text), scale = scale, color = nextCol }
    nextCol = nil
end
local function clearGui() guiRects, guiImages, guiTexts = {}, {}, {} end

-- Load real mod modules
dofile("mods/noita_hideout/files/store.lua")
dofile("mods/noita_hideout/files/rig_pockets.lua")
dofile("mods/noita_hideout/files/quick_wheel.lua")
dofile("mods/noita_hideout/files/consumable_fx.lua")
dofile("mods/noita_hideout/files/death_drop.lua")
local tacticalHud = dofile("mods/noita_hideout/files/tactical_hud.lua")
local mobility = dofile("mods/noita_hideout/files/tactical_mobility.lua")
local fission = dofile("mods/noita_hideout/files/fission_zone.lua")
local containers = dofile("mods/noita_hideout/files/loot_containers.lua")
NHSurgeryCleanse = {
    cleansed = 0,
    has = function() return true end,
    cleanse = function() NHSurgeryCleanse.cleansed = NHSurgeryCleanse.cleansed + 1; return true end,
}

-- ============================================================================
-- 1. Settings Defaults (G = Quick Wheel, H = Return Gate) & Compact 176px Weapon Bar
-- ============================================================================
do
    local ok, modSettings = pcall(function()
        local env = setmetatable({
            MOD_SETTING_SCOPE_RUNTIME = 2,
            MOD_SETTING_SCOPE_NEW_GAME = 1,
            dofile = function(p) if p == "data/scripts/lib/mod_settings.lua" then return end; return dofile(p) end,
            mod_setting_change_callback = function() end,
            mod_settings_gui_count = function() return 0 end,
            mod_settings_gui = function() end,
            mod_settings_update = function() end,
        }, { __index = _G })
        local fn = assert(loadfile("mods/noita_hideout/settings.lua"))
        setfenv(fn, env)
        fn()
        return env.mod_settings
    end)
    assert(ok and type(modSettings) == "table")
    local byId = {}
    for _, entry in ipairs(modSettings) do
        if entry.id then byId[entry.id] = entry end
        for _, sub in ipairs(entry.settings or {}) do
            if sub.id then byId[sub.id] = sub end
        end
    end
    assert(byId.quick_wheel_key and byId.quick_wheel_key.value_default == "10", "Default Quick Wheel hotkey must be G (10)")
    assert(byId.return_key and byId.return_key.value_default == "11", "Terminal recall hotkey must move to H (11)")

    local kCode, kName = NHRigPockets.quickWheelKeyCode()
    assert(kCode == 10 and kName == "G")
    settings["noita_hideout.quick_wheel_key"] = "226"
    kCode, kName = NHRigPockets.quickWheelKeyCode()
    assert(kCode == 226 and kName == "Alt")
    settings["noita_hideout.quick_wheel_key"] = nil

    -- Compact 176px Top-Left Tactical Weapon Bar (3 x 56x20px cards) + Row 2 [G]轮盘 [Q]施法
    clearGui()
    local trZh = function(zh) return zh end
    tacticalHud.drawWeaponBar({}, {
        active = true, family = "primary_ar", keyName = "Q", quickWheelKeyName = "G",
        reserve = 180, reserveCap = 360, ammoPackUses = 2,
        slots = {
            { key = 1, bay = "weaponPrimary", active = true, kind = "primary_ar", rounds = 24, max = 30 },
            { key = 2, bay = "weaponMulti", active = false, kind = "hf_blade", rounds = 12, max = 12 },
            { key = 3, bay = "weaponSupport", active = false, kind = "railgun", remaining = 4, max = 20 },
        },
    }, { rounds = 24, max = 30 }, nil, 640, 360, trZh, 20)
    local cover = assert(guiRects[7895], "Opaque Row 1 quickbar cover plate must render")
    assert(cover.sx == 176 and cover.sy == 22 and cover.alpha == 1.0, "Row 1 cover must be 176x22px solid opaque")
    assert(guiRects[7924].sx == 56 and guiRects[7924].sy == 20, "Slot 1 card must be 56x20px")
    assert(guiRects[7938].sx == 56 and guiRects[7952].sx == 56, "Slots 2 & 3 cards must be 56x20px")
    local sawWheelHint, sawCastHint = false, false
    for _, t in ipairs(guiTexts) do
        if t.text:find("[G]轮盘", 1, true) then sawWheelHint = true end
        if t.text:find("[Q]施法", 1, true) then sawCastHint = true end
    end
    assert(sawWheelHint and sawCastHint, "Row 2 must display compact [G]轮盘 and [Q]施法 hints")
end
print("1. Settings defaults (G=Wheel, H=Recall) & compact 176px Top-Left Weapon Bar passed.")

-- ============================================================================
-- 2. Rig Quick-Slots (2/4/6/8 Capacity, Item Filter, Compaction, Risk & Death)
-- ============================================================================
do
    settings, flags, globals = {}, {}, {}
    local s = assert(NHStore.load())
    NHStore.newRun(s)

    assert(NHRigPockets.capacity(s) == 2, "Unequipped rig grants 2 base tactical pockets")
    s.gearRig = { id = 900, item = { kind = "ammo_rig", reserve = 120 } }
    assert(NHRigPockets.capacity(s) == 4)
    s.gearRig.item.kind = "improved_ammo_rig"
    assert(NHRigPockets.capacity(s) == 6)
    s.gearRig.item.kind = "advanced_ammo_rig"
    assert(NHRigPockets.capacity(s) == 8)

    -- Item acceptance filter: usable consumables/tools YES, weapons/gear/pouches/valuables NO
    for _, good in ipairs({ "dose", "bandage", "medkit", "tactical_medkit", "field_surgery_kit", "bread",
        "fire_grenade", NHTurrets.order[1], "ammo_pack", "shield_charger", "summon_card", "salvage_bell", "data_link" }) do
        assert(NHRigPockets.accepts(good), "Rig quick-slot must accept " .. good)
    end
    for _, bad in ipairs({ "wand", "potion", "spell", "primary_ar", "hf_blade", "heavy_mg",
        "backpack_1", "ammo_rig", "shield_basic", "pouch", "card_wallet", "ind_circuit_board" }) do
        assert(not NHRigPockets.accepts(bad), "Rig quick-slot must reject " .. bad)
    end

    -- Compaction on rig downsize & unequip refusal
    s.rig = {
        { id = 101, slot = 1, item = { kind = "medkit", remaining = 100, count = 1 } },
        { id = 102, slot = 6, item = { kind = "dose", subtype = "quick_heal", remaining = 100, count = 1 } },
        { id = 103, slot = 8, item = { kind = "fire_grenade", count = 4 } },
    }
    assert(not NHRigPockets.canFit(s, 2), "3 items cannot fit in 2 base pockets")
    assert(NHRigPockets.canFit(s, 4) and NHRigPockets.compactForCapacity(s, 4))
    for _, r in ipairs(s.rig) do assert(r.slot >= 1 and r.slot <= 4, "Compacted rig slots must stay within 1..4") end

    -- Risk value, rescue crate pack, and true death wipe
    local riskVal = NHStore.backpackRiskValue(s)
    assert(riskVal > 0, "Rig quick-slot items must count toward backpack risk value")
    assert(NHDeathDrop.hasDroppableLoadout(s))
    local crateId = assert(NHDeathDrop.packRescueCrate(s, 120, -40))
    assert(#s.rig == 0 and #s.lostCrates[crateId].items == 3, "Rescue crate must pack all rig quick-slot items")
    -- True death clears rig quick-slots completely
    s.rig = { { id = 201, slot = 1, item = { kind = "medkit", remaining = 80, count = 1 } } }
    NHDeathDrop.clearOnEndRun(s)
    assert(#s.rig == 0 and next(s.lostCrates) == nil, "True death must wipe rig quick-slots and crates")
end
print("2. Rig Quick-Slots (2/4/6/8 scaling, filter, downsize compaction, risk value, rescue & death) passed.")

-- ============================================================================
-- 3. Center Quick-Use Radial Wheel (Geometry, Aim Lock, Cancel, Trigger, Draw)
-- ============================================================================
do
    NHQuickWheel.reset()
    local a2 = NHQuickWheel.sectorAngles(2)
    assert(#a2 == 2 and math.abs(a2[1] - math.pi) < 1e-6 and math.abs(a2[2]) < 1e-6)
    assert(NHQuickWheel.pickSector(2, 0.02, 0.01) == nil, "Center deadzone must return nil")
    assert(NHQuickWheel.pickSector(2, -0.5, 0) == 1 and NHQuickWheel.pickSector(2, 0.5, 0) == 2)
    assert(NHQuickWheel.pickSector(4, 0, -0.5) == 1 and NHQuickWheel.pickSector(4, 0.5, 0) == 2
        and NHQuickWheel.pickSector(4, 0, 0.5) == 3 and NHQuickWheel.pickSector(4, -0.5, 0) == 4)
    assert(#NHQuickWheel.sectorAngles(6) == 6 and #NHQuickWheel.sectorAngles(8) == 8)

    local player = makeEntity("player_unit", 100, 100)
    addComp(player, "ControlsComponent", { mAimingVectorNormalized = { 0.6, -0.8 } })
    local state = {
        gearRig = { id = 1, item = { kind = "ammo_rig" } },
        rig = {
            { id = 501, slot = 1, item = { kind = "dose", subtype = "quick_heal", remaining = 75, count = 1 } },
            { id = 502, slot = 2, item = { kind = "fire_grenade", count = 6 } },
        },
    }

    -- Open with G, snapshot aim vector, hover slot 2 (Right), release -> emits trigger with locked aim!
    assert(NHQuickWheel.preUpdate(state, player, false, { keyDown = true, dx = 0, dy = 0 }) == true)
    assert(NHQuickWheel.isOpen())
    -- While wheel is open, Tactical Crosshair yields cleanly!
    clearGui()
    tacticalHud.drawReticle({}, player, { active = true, family = "firearm" }, nil, nil, nil, 640, 360, function(z) return z end)
    assert(guiRects[7850] == nil, "Tactical reticle must suppress while Quick Wheel is open")

    assert(NHQuickWheel.preUpdate(state, player, false, { keyDown = true, dx = 0.5, dy = 0 }) == true)
    -- Render wheel view in both ZH and EN
    for _, lang in ipairs({ "zh", "en" }) do
        local view = assert(NHQuickWheel.view(state, function(r) return { name = r.item.kind, icon = "mods/noita_hideout/files/items/medkit.png" } end, lang))
        assert(view.capacity == 4 and view.hovered == 2 and view.slots[1].badge == "75%" and view.slots[2].badge == "x6")
        clearGui()
        NHQuickWheel.draw({}, view, 640, 360, function(z, e) return lang == "zh" and z or e end)
        assert(guiRects[8530], "Center Hub pill must render")
    end
    -- Release G -> triggers slot 2 with original locked aim {0.6, -0.8}!
    NHQuickWheel.preUpdate(state, player, false, { keyDown = false, dx = 0.5, dy = 0 })
    assert(not NHQuickWheel.isOpen())
    local trig = assert(NHQuickWheel.popTrigger())
    assert(trig.container == "rig" and trig.slot == 2 and trig.storedId == 502 and trig.fromWheel)
    assert(math.abs(trig.aim.x - 0.6) < 1e-6 and math.abs(trig.aim.y + 0.8) < 1e-6, "Pre-wheel aim vector must be preserved")

    -- Right-click cancels cleanly without firing and suppresses re-open until key released
    NHQuickWheel.preUpdate(state, player, false, { keyDown = true, dx = 0, dy = -0.6 })
    assert(NHQuickWheel.isOpen())
    NHQuickWheel.preUpdate(state, player, false, { keyDown = true, rightDown = true, dx = 0, dy = -0.6 })
    assert(not NHQuickWheel.isOpen() and NHQuickWheel.popTrigger() == nil, "Right-click must cancel cleanly")
    NHQuickWheel.preUpdate(state, player, false, { keyDown = true, rightDown = false, dx = 0, dy = -0.6 })
    assert(not NHQuickWheel.isOpen(), "Wheel must stay closed until key is released after cancel")
    NHQuickWheel.preUpdate(state, player, false, { keyDown = false })
end
print("3. Center Quick-Use Radial Wheel (2/4/6/8 geometry, deadzone, aim lock, RMB cancel & draw) passed.")

-- ============================================================================
-- 4. 100% Durability, Dual Mastery (Injector & Medical), Proportional Medkits & After-Tick
-- ============================================================================
do
    local M = NHStore.mastery
    assert(#M.order == 14 and M.groups.injector == "survival" and M.groups.medical == "survival")
    assert(M.threshold("injector", 1) == 60 and M.threshold("medical", 1) == 60)
    assert(math.abs(M.injectorCostScale(0) - 1.0) < 1e-6 and math.abs(M.injectorCostScale(30) - 0.55) < 1e-6)
    assert(math.abs(M.injectorTimeScale(30) - 0.50) < 1e-6 and math.abs(M.injectorDurationScale(30) - 1.90) < 1e-6)
    assert(math.abs(M.medicalCostScale(30) - 0.55) < 1e-6 and math.abs(M.medicalTimeScale(30) - 0.50) < 1e-6)
    assert(math.abs(M.medicalDurationScale(30) - 2.00) < 1e-6)

    -- Proportional missing-HP medkit cost + zero-waste tail + Lv30 savings
    local small = NHMedkits.computeUse("medkit", 5, false, 100, 0) -- 5% missing -> ceil(5 * 0.85) = 5% durability
    local full  = NHMedkits.computeUse("medkit", 80, false, 100, 0) -- capped at 20% -> ceil(20 * 0.85) = 17% durability
    local lv30  = NHMedkits.computeUse("medkit", 80, false, 100, 30) -- 0.55x cost -> ceil(17 * 0.55) = 10%, 2x recovery duration
    local tail  = NHMedkits.computeUse("medkit", 80, false, 8, 0) -- only 8% left (< 17%) -> spends all 8%, heals 20*(8/17)
    assert(small.spend == 5 and small.healPct == 5)
    assert(full.spend == 17 and full.healPct == 20 and full.afterSeconds == 20)
    assert(lv30.spend < full.spend and lv30.afterSeconds == 40)
    assert(tail.spend == 8 and math.abs(tail.healPct - 20 * 8 / 17) < 1e-6)
    assert(NHMedkits.castFramesFor("medkit", 0) == 60 and NHMedkits.castFramesFor("medkit", 30) == 30)

    -- Surgery cleanse base cost + medical_after_tick.lua 1Hz heal & cleanse ward
    local surgPlan = NHMedkits.computeUse("field_surgery_kit", 25, true, 100, 0)
    assert(surgPlan.spend == 28 and surgPlan.afterCleanseWard == true)
    local p = makeEntity("player_unit", 0, 0)
    local dm = addComp(p, "DamageModelComponent", { hp = 5, max_hp = 10 })
    local after = EntityLoad("mods/noita_hideout/files/medical_after.xml", 0, 0)
    EntityAddChild(p, after)
    local cfg = EntityGetFirstComponentIncludingDisabled(after, "VariableStorageComponent", "nh_med_after")
    ComponentSetValue2(cfg, "value_int", 2)
    ComponentSetValue2(cfg, "value_float", 8)
    ComponentSetValue2(cfg, "value_string", "0.50:1")
    local beforeCleanse = NHSurgeryCleanse.cleansed
    updatingEntity = after
    dofile("mods/noita_hideout/files/medical_after_tick.lua")
    assert(math.abs(dm.hp - 5.05) < 1e-6 and NHSurgeryCleanse.cleansed == beforeCleanse + 1 and EntityGetIsAlive(after))
    dofile("mods/noita_hideout/files/medical_after_tick.lua")
    assert(not EntityGetIsAlive(after), "Medical after-effect expires cleanly at 0")
end
print("4. Dual Survival Mastery (Lv0-30), proportional medkits, zero-waste tail & post-op ward passed.")

-- ============================================================================
-- 5. All 14 Reworked Injectors & Cross-System Hooks (Iron Flesh, Extra Life, Thruster, Bio-Purge, Perception, Camo)
-- ============================================================================
do
    local p = makeEntity("player_unit", 50, 50)
    local dm = addComp(p, "DamageModelComponent", { hp = 5, max_hp = 10 })
    local plat = addComp(p, "CharacterPlatformingComponent", { run_velocity = 154, velocity_min_x = -57, velocity_max_x = 57, fly_velocity_x = 52, jump_velocity_y = -95 })
    local motion = addComp(p, "CharacterDataComponent", { mFlyingTimeLeft = 1.5, fly_time_max = 3.0 })
    local ctrl = addComp(p, "ControlsComponent", { mButtonDownRight = true })
    addComp(p, "VelocityComponent", { mVelocity = { 0, 0 } })
    local injTick = assert(loadfile("mods/noita_hideout/files/injector_tick.lua"))
    local pay = function() return true, 75 end

    -- 5a. All 14 injectors >= 60s, Mastery scaling & zero-waste tail (>= 40% duration floor)
    assert(#NHInjectors.order == 14)
    for _, id in ipairs(NHInjectors.order) do
        local d = NHInjectors.get(id)
        assert(d.seconds >= 60 and d.tier >= 1 and d.tier <= 3)
        local p0 = NHInjectors.computeUse(id, 100, 0)
        local p30 = NHInjectors.computeUse(id, 100, 30)
        local tail = NHInjectors.computeUse(id, 1, 0)
        assert(p30.spend < p0.spend and p30.castFrames < p0.castFrames and p30.effectiveSeconds > p0.effectiveSeconds)
        assert(tail.spend == 1 and tail.ratio >= 0.40)
    end

    -- 5b. Iron Flesh (shield): -45% speed, 65% DR, sprint disabled, exact cleanup
    assert(NHInjectors.use(p, "shield", pay))
    local iron = EntityGetAllChildren(p, "noita_hideout_stimulant_shield")[1]
    updatingEntity = iron; injTick()
    assert(math.abs(plat.run_velocity - 154 * 0.55) < 0.1 and EntityHasTag(p, "nh_iron_flesh_rec"))
    assert(math.abs(NHInjectors.damageFactor(p) - 0.35) < 1e-6, "Iron Flesh grants exact 65% DR")
    -- Sprint must be blocked under Iron Flesh
    keysDown[225] = true; keysDown[7] = true
    local mobState = mobility.update(p, { tacticalActive = true })
    assert(not mobState.sprinting, "Iron Flesh must disable tactical sprint boost")
    keysDown[225] = false; keysDown[7] = false
    NHInjectors.cleanupStale(p)
    assert(math.abs(plat.run_velocity - 154) < 0.1 and not EntityHasTag(p, "nh_iron_flesh_rec"))
    EntityKill(iron)

    -- 5c. Thruster Overdrive (lightning): +12%/s jetpack fuel recovery + reduced dash fuel drain
    assert(NHInjectors.use(p, "lightning", pay))
    local thrust = EntityGetAllChildren(p, "noita_hideout_stimulant_lightning")[1]
    updatingEntity = thrust; injTick()
    assert(math.abs(motion.mFlyingTimeLeft - (1.5 + 3.0 * 0.03)) < 1e-6, "Thruster Overdrive restores 3% fuel per 0.25s tick (12%/s)")
    local beforeFuel = motion.mFlyingTimeLeft
    frame = frame + 100; keysDown[225] = true; keysDown[7] = true
    mobility.update(p, { tacticalActive = true })
    local spent = beforeFuel - motion.mFlyingTimeLeft
    assert(spent < 3.0 * mobility.DASH_FUEL_FRAC * 0.70, "Thruster Overdrive reduces tactical dash fuel drain by 45%")
    keysDown[225] = false; keysDown[7] = false
    mobility.update(p, { tacticalActive = false })
    EntityKill(thrust)

    -- 5d. Bio-Purge (poison): Fission Contamination Zone radiation immunity
    assert(NHInjectors.use(p, "poison", pay))
    local status = fission.applyPlayerTick(p, 3, 0, 30)
    assert(status == "immune", "Bio-Purge serum must grant full immunity inside Fission Contamination Zones")

    -- 5e. Field Perception (frost): 2.5x DMZ container reveal speed + nearby unsearched scanner
    assert(NHInjectors.use(p, "frost", pay))
    local rec = { slots = { { revealed = false, revealFrames = 15 } } }
    local ready, scan = containers.tickScan(rec, 999, p)
    assert(not ready and scan.boosted == true and math.abs(scan.progress - 2.5 / 15) < 1e-6, "Field Perception boosts DMZ scan speed to 2.5x")
    local crateEnt = makeEntity("nh_loot_container", 150, 50)
    addComp(crateEnt, "VariableStorageComponent", { _tags = "nh_lc_id", value_int = 777 })
    local nearby = containers.nearbyUnsearched({ lootContainers = {} }, p, 400)
    assert(nearby and #nearby == 1 and nearby[1].dist == 100, "Field Perception detects nearby unsearched containers")

    -- 5f. Optical Camo (invisible): breaking invisibility triggers 3s (+35%) escape burst!
    gameEffectsCount["INVISIBILITY"] = 1
    assert(NHInjectors.use(p, "invisible", pay))
    local camo = EntityGetAllChildren(p, "noita_hideout_stimulant_invisible")[1]
    updatingEntity = camo; injTick()
    assert(math.abs(plat.run_velocity - 154 * 1.10) < 0.1, "Active camo gives +10% stealth speed")
    gameEffectsCount["INVISIBILITY"] = 0
    injTick()
    assert(math.abs(plat.run_velocity - 154 * 1.35) < 0.1, "Breaking camo triggers +35% emergency escape burst")
    NHInjectors.cleanupStale(p); EntityKill(camo)

    -- 5g. Immortal Revival Serum (regen_mana) intercepts fatal hit in shield_damage.lua BEFORE rescue.intercept!
    assert(NHInjectors.use(p, "regen_mana", pay))
    local rescueCalled = false
    local oldDofile = dofile
    dofile = function(path)
        if path == "mods/noita_hideout/files/rescue.lua" then
            return { lifePriority = function() end, intercept = function() rescueCalled = true end }
        elseif path == "mods/noita_hideout/files/shield_runtime.lua" then
            return { hit = function(_, dmg) return dmg, 0, 0 end, activeShield = function() return nil end }
        end
        return oldDofile(path)
    end
    NHEW = { localBody = function() return true end }
    oldDofile("mods/noita_hideout/files/shield_damage.lua")
    dofile = oldDofile
    updatingEntity = p
    dm.hp = 0 -- fatal hit arrived
    damage_received(10)
    assert(not rescueCalled, "Immortal Revival Serum MUST intercept lethal damage BEFORE rescue.intercept!")
    assert(math.abs(dm.hp - 6.0) < 1e-6, "Extra Life revives player at 60% MaxHP")
    assert(#EntityGetAllChildren(p, "noita_hideout_stimulant_regen_mana") == 0, "Extra Life serum consumes itself on trigger")
    local hasInvuln = false
    for _, ge in ipairs(EntityGetComponent(p, "GameEffectComponent") or {}) do
        if ge.effect == "PROTECTION_ALL" and ge.frames == 150 then hasInvuln = true end
    end
    assert(hasInvuln, "Extra Life grants 2.5s (150f) PROTECTION_ALL")
    NHEW = nil
end
print("5. All 14 reworked injectors, Iron Flesh, Thruster, Bio-Purge, Field Perception, Camo & Extra Life priority passed.")

-- ============================================================================
-- 6. Unified Consumable VFX / SFX & Screen-Edge Pulse Overlay
-- ============================================================================
do
    sounds, particles, prints, shakes = {}, {}, {}, {}
    local p = makeEntity("player_unit", 20, 30)
    NHConsumableFx.resetHud()

    NHConsumableFx.onCastStart(p, "dose", "quick_heal")
    NHConsumableFx.onCastTick(p, "dose", "quick_heal", 18, 36)
    NHConsumableFx.onInjectorComplete(p, NHInjectors.get("quick_heal"))
    assert(#sounds >= 3 and #particles >= 20, "Injector cast & completion emit cosmetic particles and FMOD sounds")

    local pulse = assert(NHConsumableFx.poll(frame))
    assert(pulse.tag == "quick_heal" and pulse.alpha > 0.30)
    clearGui()
    NHConsumableFx.drawOverlay({}, pulse, 640, 360)
    assert(guiImages[8560] and guiImages[8561] and guiImages[8562] and guiImages[8563], "Screen-edge pulse renders all 4 vignette edges")
    assert(NHConsumableFx.poll(frame + 100) == nil, "Pulse expires cleanly after maxFrames")

    -- Medical, Food, Interrupt & Perception pips
    NHConsumableFx.onMedicalComplete(p, "tactical_surgery_kit", true, 40, true)
    assert(assert(NHConsumableFx.poll(frame)).tag == "+40%")
    NHConsumableFx.onFoodEat(p, { resources = { meat = 1 }, healPercent = 2 })
    assert(NHConsumableFx.poll(frame) ~= nil)
    NHConsumableFx.onCastInterrupt(p, "medkit")
    assert(NHConsumableFx.poll(frame) ~= nil)
    NHConsumableFx.onExtraLifeRevive(p)
    assert(#shakes >= 1 and assert(NHConsumableFx.poll(frame)).tag == "REVIVE")

    clearGui()
    NHConsumableFx.drawPerception({}, { { dx = 100, dy = 0, dist = 100, supply = true } }, 640, 360, function(z) return z end)
    assert(guiRects[8576] and guiRects[8577], "Field Perception directional compass pips render cleanly")
end
print("6. Unified Consumable VFX/SFX, 4-edge pulse overlay & Field Perception compass passed.")
print("ALL CONSUMABLES OVERHAUL & RIG QUICK-WHEEL SPECS PASSED!")
