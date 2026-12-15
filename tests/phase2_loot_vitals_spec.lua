-- Phase 2 test suite:
-- 1) Industrial Goods catalog (18 items T1-T5, stackLimit=20, zero-arbitrage, disk assets)
-- 2) Industrial warehouse category (capacity = 2x collection at every upgrade level) & single/stack/sell-all/dismantle
-- 3) Partial stack merging (14 + 10 -> 20 + 4) & persistence round-trip
-- 4) Vanilla Heart & Spell Refresher XML patching (5 types, excludes heart_evil, temple no duplicate interactable)
-- 5) Ground E-collection -> Backpack -> Secure Case -> Full-bag immediate vanilla activation (+ EW direct collection)
-- 6) Stored right-click activation (all 5 types, perk multiplier, max_hp_cap, spell regen)
-- 7) Hideout decomposition (1/2 random Companion/Tarot cards + 100/10 or 200/20 materials, atomic failure when full)
-- 8) Risk-only Backpack Value calculation (excludes Safe Case & safeCap materials; includes Backpack & overflow materials)
-- 9) UI smoke tests: top-right HUD Backpack Value rolling + pop, Industrial warehouse tab + Sell All dispatch

local settings, flags, world, vfs = {}, {}, {}, {}
function ModSettingGet(k) return settings[k] end
function ModSettingSet(k, v) settings[k] = v end
function HasFlagPersistent(k) return flags[k] end
function AddFlagPersistent(k) flags[k] = true end
function ModIsEnabled() return false end
function GameTextGet(k) return k == "$nh_hideout_locale" and "zh" or k end
function GameTextGetTranslatedOrNot(k) return k end
function ModTextFileGetContent(p) return vfs[p] end
function ModTextFileSetContent(p, c) vfs[p] = c end
function GlobalsGetValue(k, d) return world[k] or d end
function GlobalsSetValue(k, v) world[k] = v end
local frame = 100
function GameGetFrameNum() return frame end
function MagicNumbersGetValue() return "0" end
function dofile_once(p)
    if p:sub(1, 5) == "data/" then return end
    return dofile(p)
end

-- Lightweight Noita entity/component mock for transfers, pickup, and vital activation tests
local entities, nextEid, nextCid = {}, 100, 1000
local regenCalls, spawnedParticles, musicCues, importantLogs = 0, {}, {}, {}

local function newEntity(opts)
    local id = nextEid
    nextEid = nextEid + 1
    local e = {
        id = id,
        alive = true,
        x = opts.x or 0,
        y = opts.y or 0,
        name = opts.name or "",
        filename = opts.filename or "",
        parent = opts.parent or 0,
        tags = {},
        comps = {},
    }
    for _, t in ipairs(opts.tags or {}) do e.tags[t] = true end
    for _, c in ipairs(opts.comps or {}) do
        local cid = nextCid
        nextCid = nextCid + 1
        local copy = { id = cid, type = c.type, tags = {}, enabled = c.enabled ~= false, fields = {} }
        for _, t in ipairs(c.tags or {}) do copy.tags[t] = true end
        for k, v in pairs(c.fields or {}) do copy.fields[k] = v end
        e.comps[#e.comps + 1] = copy
    end
    entities[id] = e
    return id
end

local function findComp(cid)
    for _, e in pairs(entities) do
        for _, c in ipairs(e.comps) do
            if c.id == cid then return c, e end
        end
    end
end

function EntityGetIsAlive(id) return entities[id] ~= nil and entities[id].alive end
function EntityKill(id) if entities[id] then entities[id].alive = false end end
function EntityGetTransform(id) local e = entities[id]; return e and e.x or 0, e and e.y or 0 end
function EntityGetParent(id) return entities[id] and entities[id].parent or 0 end
function EntityGetRootEntity(id)
    local cur = id
    while entities[cur] and entities[cur].parent and entities[cur].parent ~= 0 do cur = entities[cur].parent end
    return cur
end
function EntityGetName(id) return entities[id] and entities[id].name or "" end
function EntityGetFilename(id) return entities[id] and entities[id].filename or "" end
function EntityHasTag(id, tag) return entities[id] ~= nil and entities[id].tags[tag] == true end
function EntityAddTag(id, tag) if entities[id] then entities[id].tags[tag] = true end end
function EntityRemoveTag(id, tag) if entities[id] then entities[id].tags[tag] = nil end end
function EntityGetAllChildren(id)
    local res = {}
    for cid, e in pairs(entities) do if e.alive and e.parent == id then res[#res + 1] = cid end end
    return res
end
function GameGetAllInventoryItems() return {} end
function GameKillInventoryItem(_, id) EntityKill(id) end
function EntityGetInRadius(x, y, r)
    local res = {}
    for id, e in pairs(entities) do
        if e.alive and ((e.x - x)^2 + (e.y - y)^2) <= r * r then res[#res + 1] = id end
    end
    table.sort(res)
    return res
end
function EntityGetInRadiusWithTag(x, y, r, tag)
    local res = {}
    for _, id in ipairs(EntityGetInRadius(x, y, r)) do
        if EntityHasTag(id, tag) then res[#res + 1] = id end
    end
    return res
end
function EntityGetComponent(id, ctype, tag)
    local e = entities[id]
    if not e then return nil end
    local res = {}
    for _, c in ipairs(e.comps) do
        if c.enabled and c.type == ctype and (not tag or c.tags[tag]) then res[#res + 1] = c.id end
    end
    return #res > 0 and res or nil
end
function EntityGetComponentIncludingDisabled(id, ctype, tag)
    local e = entities[id]
    if not e then return nil end
    local res = {}
    for _, c in ipairs(e.comps) do
        if c.type == ctype and (not tag or c.tags[tag]) then res[#res + 1] = c.id end
    end
    return #res > 0 and res or nil
end
function EntityGetFirstComponent(id, ctype, tag)
    local list = EntityGetComponent(id, ctype, tag)
    return list and list[1] or nil
end
function EntityGetFirstComponentIncludingDisabled(id, ctype, tag)
    local list = EntityGetComponentIncludingDisabled(id, ctype, tag)
    return list and list[1] or nil
end
function EntitySetComponentIsEnabled(id, cid, enabled)
    local c = findComp(cid)
    if c then c.enabled = enabled end
end
function EntityAddComponent2(id, ctype, fields)
    local e = entities[id]
    if not e then return nil end
    local cid = nextCid
    nextCid = nextCid + 1
    local c = { id = cid, type = ctype, tags = {}, enabled = true, fields = {} }
    for k, v in pairs(fields or {}) do
        if k == "_tags" then
            for t in tostring(v):gmatch("[^,]+") do c.tags[t] = true end
        else
            c.fields[k] = v
        end
    end
    e.comps[#e.comps + 1] = c
    return cid
end
function ComponentGetValue2(cid, field)
    local c = findComp(cid)
    return c and c.fields[field]
end
function ComponentSetValue2(cid, field, val)
    local c = findComp(cid)
    if c then c.fields[field] = val end
end
function EntityLoad(file, x, y)
    if file:find("particles", 1, true) then
        spawnedParticles[#spawnedParticles + 1] = file
        return newEntity({ filename = file, x = x, y = y })
    end
    local indKind = file:match("files/items/(ind_[%w_]+)%.xml$")
    if indKind then
        return newEntity({
            filename = file, x = x, y = y,
            tags = { "noita_hideout_" .. indKind, "nh_industrial_good", "item_pickup" },
            comps = { { type = "ItemComponent", fields = { uses_remaining = 1, is_pickable = true, auto_pickup = false, item_pickup_radius = 14, next_frame_pickable = 0 } } },
        })
    end
    local vdef = NHVitalPickups and NHVitalPickups.byVanillaFile[file]
    if vdef then
        return newEntity({
            filename = file, x = x, y = y,
            tags = { "item_pickup", "nh_vital_pickup", vdef.tag },
            comps = { { type = "ItemComponent", fields = { auto_pickup = false, is_pickable = false, next_frame_pickable = 0 } } },
        })
    end
    return newEntity({ filename = file, x = x, y = y })
end
function GameRegenItemActionsInPlayer() regenCalls = regenCalls + 1 end
function GamePrintImportant(a, b) importantLogs[#importantLogs + 1] = { a, b } end
function GameTriggerMusicCue(c) musicCues[#musicCues + 1] = c end

local root = "mods/noita_hideout/files/"
dofile(root .. "store.lua")
dofile(root .. "potion.lua")
dofile(root .. "transfers.lua")
NHInventoryUse = dofile(root .. "inventory_use.lua")
dofile(root .. "native_items.lua")
local pickup = dofile(root .. "pickup.lua")

NHIndustrialGoods.register()
NHVitalPickups.register()

local function freshState()
    settings, flags, world = {}, {}, {}
    entities, nextEid, nextCid = {}, 100, 1000
    regenCalls, spawnedParticles, musicCues, importantLogs = 0, {}, {}, {}
    world["cycle_storm.schedule.v3"] = "100,12345"
    local s = assert(NHStore.load())
    NHStore.newRun(s)
    assert(NHStore.commit(s))
    return assert(NHStore.load())
end

local function makeBackpack(s, kind)
    local d = assert(NHBackpacks.types[kind])
    local id = s.nextItemId; s.nextItemId = id + 1
    return { id = id, item = { kind = kind, name = "$nh_hideout_" .. kind, icon = d.icon } }
end

local function makePlayer(x, y, hp, maxHp, maxHpCap)
    return newEntity({
        x = x or 0, y = y or 0, tags = { "player_unit" },
        comps = {
            { type = "DamageModelComponent", fields = { hp = hp or 4, max_hp = maxHp or 4, max_hp_old = maxHp or 4, max_hp_cap = maxHpCap or 0 } },
        },
    })
end

-- === 1. Industrial Goods Catalog, Zero-Arbitrage & Disk Assets ===
assert(#NHIndustrialGoods.order == 32, "Expected 32 loot/industrial goods")
assert(NHIndustrialGoods.stackLimit == 20, "Uniform stack limit must be 20")
for _, id in ipairs(NHIndustrialGoods.order) do
    local def = NHIndustrialGoods.types[id]
    assert(def and def.rarity >= 1 and def.rarity <= 5)
    assert(NHStore.category(id) == "industrial", "Industrial good must map to industrial category: " .. id)
    local dismantleSell = 0
    for matKey, qty in pairs(def.dismantle) do
        local mdef = assert(NHMaterials.types[matKey], "Unknown dismantle material: " .. tostring(matKey))
        dismantleSell = dismantleSell + mdef.sellPrice * qty
    end
    assert(dismantleSell > 0 and dismantleSell <= def.sellPrice,
        ("Zero-arbitrage violated on %s: dismantleSell=%d > sellPrice=%d"):format(id, dismantleSell, def.sellPrice))
    local fXml = io.open(def.file, "rb")
    assert(fXml, "Missing industrial XML on disk: " .. def.file); fXml:close()
    local fPng = io.open(def.icon, "rb")
    assert(fPng, "Missing industrial PNG on disk: " .. def.icon); fPng:close()
end
for _, kind in ipairs(NHVitalPickups.order) do
    local def = NHVitalPickups.types[kind]
    assert(NHStore.category(kind) == "collection", "Vital pickup must map to collection category: " .. kind)
    local fPng = io.open(def.icon, "rb")
    assert(fPng, "Missing vital PNG on disk: " .. def.icon); fPng:close()
end

-- === 2. Industrial Warehouse Capacity Sync (2x collection) & Trade Operations ===
do
    local s = freshState()
    for lvl = 0, 4 do
        s.levels.warehouse_collection = lvl
        local colCap = NHStore.warehouseCapacity(s, "collection")
        local indCap = NHStore.warehouseCapacity(s, "industrial")
        assert(colCap == 48 + 24 * lvl and indCap == colCap * 2,
            ("Level %d capacity mismatch: col=%d ind=%d"):format(lvl, colCap, indCap))
    end
    s.levels.warehouse_collection = 0
    local menu = NHStore.progressMenu(s, "zh")
    local colEntry
    for _, e in ipairs(menu.expansion) do if e.id == "warehouse_collection" then colEntry = e end end
    assert(colEntry and colEntry.current:find("96", 1, true), "Collection expansion must display synced industrial capacity 96")

    -- Add 2 industrial stacks + 1 non-industrial supply in warehouse
    local id1 = s.nextItemId; s.nextItemId = id1 + 1
    table.insert(s.warehouse, { id = id1, slot = 1, item = NHIndustrialGoods.itemRecord("ind_data_disc", 5) })
    local id2 = s.nextItemId; s.nextItemId = id2 + 1
    table.insert(s.warehouse, { id = id2, slot = 2, item = NHIndustrialGoods.itemRecord("ind_imperial_chalice", 2) })
    local id3 = s.nextItemId; s.nextItemId = id3 + 1
    table.insert(s.warehouse, { id = id3, slot = 1, item = { kind = "bandage", count = 3 } })

    local totGold, totItems = NHIndustrialGoods.totalWarehouseSellValue(s)
    assert(totGold == 5 * 420 + 2 * 4600 and totItems == 7)

    -- Sell 1 data disc -> 420g, count becomes 4
    local ok, g, qty = NHStore.tradeIndustrial(s, { mode = "sell", kind = "ind_data_disc", slot = 1, id = id1, quantity = 1 })
    assert(ok and g == 420 and qty == 1 and s.bankGold == 420)
    assert(s.warehouse[1].item.count == 4)

    -- Dismantle 2 data discs -> 2 metametal + 36 metal, count becomes 2
    local ok2, yields, dqty = NHStore.tradeIndustrial(s, { mode = "dismantle", kind = "ind_data_disc", slot = 1, id = id1, quantity = 2 })
    assert(ok2 and dqty == 2 and yields.mat_metametal == 2 and yields.mat_metal == 36)
    assert(s.resources.mat_metametal == 2 and s.resources.mat_metal == 36 and s.warehouse[1].item.count == 2)

    -- Sell All remaining industrial goods (2 data discs = 840g + 2 chalices = 9200g = 10040g); bandage untouched!
    local ok3, allGold, allItems = NHStore.tradeIndustrial(s, { mode = "sell_all" })
    assert(ok3 and allGold == 10040 and allItems == 4 and s.bankGold == 10460)
    assert(#s.warehouse == 1 and s.warehouse[1].item.kind == "bandage")

    -- Partial stack top-up via NHTransfers.storageSlot (14 + 10 -> slot 1 becomes 20, slot 2 gets 4)
    local id4 = s.nextItemId; s.nextItemId = id4 + 1
    table.insert(s.warehouse, { id = id4, slot = 1, item = NHIndustrialGoods.itemRecord("ind_gears", 14) })
    local slot, stack, putFn = NHTransfers.storageSlot(s, "warehouse", NHIndustrialGoods.itemRecord("ind_gears", 10))
    assert(slot == 2 and stack == nil and type(putFn) == "function")
    local id5 = s.nextItemId; s.nextItemId = id5 + 1
    putFn(s.warehouse, { id = id5, item = NHIndustrialGoods.itemRecord("ind_gears", 10) })
    local idx1 = NHStore.slotIndex(s, "warehouse", 1, "ind_gears")
    local idx2 = NHStore.slotIndex(s, "warehouse", 2, "ind_gears")
    assert(s.warehouse[idx1].item.count == 20 and s.warehouse[idx2].item.count == 4)

    -- Persistence round-trip
    assert(NHStore.commit(s))
    local reloaded = assert(NHStore.load())
    assert(reloaded.bankGold == 10460 and reloaded.resources.mat_metametal == 2)
    assert(reloaded.warehouse[NHStore.slotIndex(reloaded, "warehouse", 1, "ind_gears")].item.count == 20)
    assert(reloaded.warehouse[NHStore.slotIndex(reloaded, "warehouse", 2, "ind_gears")].item.count == 4)
end

-- === 3. Vanilla Heart & Spell Refresher XML Patching (excludes heart_evil) ===
do
    vfs["data/entities/items/pickup/heart.xml"] =
        '<Entity tags="drillable,item_pickup"><ItemComponent auto_pickup="1" /><LuaComponent script_item_picked_up="data/scripts/items/heart.lua" /></Entity>'
    vfs["data/entities/items/pickup/heart_better.xml"] =
        '<Entity tags="drillable,item_pickup"><ItemComponent auto_pickup="1" /><LuaComponent script_item_picked_up="data/scripts/items/heart_better.lua" /></Entity>'
    vfs["data/entities/items/pickup/heart_fullhp.xml"] =
        '<Entity tags="drillable,item_pickup"><ItemComponent auto_pickup="1" /><LuaComponent script_item_picked_up="data/scripts/items/heart_fullhp.lua" /></Entity>'
    vfs["data/entities/items/pickup/heart_fullhp_temple.xml"] =
        '<Entity tags="drillable"><Base file="data/entities/items/pickup/heart_fullhp.xml"><LuaComponent script_item_picked_up="data/scripts/items/heart_fullhp_temple.lua" /></Base><CollisionTriggerComponent radius="32" /><LuaComponent script_collision_trigger_hit="data/scripts/items/heart_fullhp_temple.lua" /></Entity>'
    vfs["data/entities/items/pickup/spell_refresh.xml"] =
        '<Entity tags="drillable,item_pickup"><ItemComponent auto_pickup="1" /><LuaComponent script_item_picked_up="data/scripts/items/spell_refresh.lua" /></Entity>'
    vfs["data/entities/items/pickup/heart_evil.xml"] =
        '<Entity tags="drillable,item_pickup"><ItemComponent auto_pickup="1" /><LuaComponent script_item_picked_up="data/scripts/items/heart_evil.lua" /></Entity>'

    NHVitalPickups.patchVanillaXmls()
    NHVitalPickups.patchVanillaXmls() -- idempotent check

    for _, kind in ipairs(NHVitalPickups.order) do
        local def = NHVitalPickups.types[kind]
        local xml = vfs[def.vanillaFile]
        assert(xml:find("nh_vital_pickup", 1, true), "Missing nh_vital_pickup tag in " .. def.vanillaFile)
        assert(xml:find(def.tag, 1, true), "Missing specific vital tag in " .. def.vanillaFile)
        assert(not xml:find('auto_pickup="1"', 1, true), "auto_pickup still enabled in " .. def.vanillaFile)
        assert(not xml:find("data/scripts/items/heart", 1, true) and not xml:find("data/scripts/items/spell_refresh", 1, true),
            "Vanilla pickup script not stripped in " .. def.vanillaFile)
    end
    -- heart_fullhp_temple must disable CollisionTriggerComponent and NOT add duplicate InteractableComponent
    local templeXml = vfs["data/entities/items/pickup/heart_fullhp_temple.xml"]
    assert(templeXml:find('CollisionTriggerComponent _enabled="0"', 1, true))
    assert(not templeXml:find("InteractableComponent", 1, true), "Temple heart should inherit InteractableComponent from heart_fullhp.xml")
    -- heart_evil must remain completely untouched
    assert(vfs["data/entities/items/pickup/heart_evil.xml"]:find('auto_pickup="1"', 1, true))
    local evilId = newEntity({ filename = "data/entities/items/pickup/heart_evil.xml", tags = { "item_pickup" } })
    assert(NHVitalPickups.detectEntity(evilId) == nil, "heart_evil must NEVER be itemized")
end

-- === 4. Ground E-Pickup -> Backpack -> Safe -> Full-Bag Immediate Activation ===
do
    local s = freshState()
    s.gearBackpack = makeBackpack(s, "backpack_1") -- 12 backpack slots, 2 safe slots (slot 2 has starter pouch)
    assert(NHStore.commit(s))
    s = assert(NHStore.load())
    local player = makePlayer(10, 10, 2, 4, 0) -- 50/100 HP (1 unit = 25 HP)

    -- 4a) With backpack space -> goes into backpack!
    local h1 = EntityLoad("data/entities/items/pickup/heart.xml", 12, 10)
    local claimed, err, ok, dest = pickup.interact(s, player, false, function() return {} end)
    assert(claimed and not err and ok and dest == "backpack", "Heart should itemize into backpack first")
    assert(not EntityGetIsAlive(h1) and #s.backpack == 1 and s.backpack[1].item.kind == "vital_heart")

    -- 4b) Fill remaining backpack slots -> next heart falls back to safe slot 1!
    for slot = 2, 12 do
        local id = s.nextItemId; s.nextItemId = id + 1
        table.insert(s.backpack, { id = id, slot = slot, item = NHIndustrialGoods.itemRecord("ind_gears", 1) })
    end
    assert(NHStore.commit(s))
    s = assert(NHStore.load())

    local h2 = EntityLoad("data/entities/items/pickup/spell_refresh.xml", 12, 10)
    claimed, err, ok, dest = pickup.interact(s, player, false, function() return {} end)
    assert(claimed and not err and ok and dest == "safe", "Full backpack should fall back to safe case")
    assert(not EntityGetIsAlive(h2) and s.safe[1].item.kind == "vital_spell_refresh")

    -- 4c) Now BOTH backpack (12/12) and safe (2/2: slot 1 vital + slot 2 starter pouch) are FULL!
    -- Pressing E near a ground heart MUST trigger exact vanilla +25 HP immediately on the spot!
    local dm = EntityGetFirstComponent(player, "DamageModelComponent")
    local h3 = EntityLoad("data/entities/items/pickup/heart.xml", 12, 10)
    claimed, err, ok, dest = pickup.interact(s, player, false, function() return {} end)
    assert(claimed and not err and ok and dest == "vital_used", "Full bag must activate heart immediately")
    assert(not EntityGetIsAlive(h3))
    assert(ComponentGetValue2(dm, "max_hp") == 5, "Expected +1 max_hp (+25 HP) from immediate heart activation")

    -- 4d) EW mode direct collection still works (items when room, activates when full)
    NHEWItems = { enabled = function() return true end }
    local h4 = EntityLoad("data/entities/items/pickup/heart_fullhp.xml", 12, 10)
    claimed, err, ok, dest = pickup.interact(s, player, false, function() return {} end)
    assert(claimed and not err and ok and dest == "vital_used")
    assert(ComponentGetValue2(dm, "hp") == 5, "Expected full HP heal in EW full-bag fallback")
    NHEWItems = nil
end

-- === 5. Stored Right-Click Activation (all 5 types + perks + cap) ===
do
    local s = freshState()
    local player = makePlayer(0, 0, 2, 4, 0)
    local dm = EntityGetFirstComponent(player, "DamageModelComponent")

    local function putAndUse(kind)
        local id = s.nextItemId; s.nextItemId = id + 1
        table.insert(s.safe, { id = id, slot = 1, item = NHVitalPickups.itemRecord(kind) })
        assert(NHStore.commit(s))
        s = assert(NHStore.load())
        local ref = { container = "safe", slot = 1, storedId = id, kind = kind, remaining = 1 }
        local item = assert(NHInventoryUse.peek(s, player, ref))
        local ok, reason = NHVitalPickups.activateStored(s, player, item, function()
            local draft = assert(NHStore.load())
            local spent, serr = NHInventoryUse.spend(draft, player, ref)
            if not spent then return false, serr end
            local saved = NHStore.commit(draft)
            if saved then s = assert(NHStore.load()) end
            return saved
        end)
        assert(ok, "Activation failed for " .. kind .. ": " .. tostring(reason))
        assert(NHStore.safeIndex(s, 1) == nil, "Item must be consumed after activation")
    end

    -- Small Heart with HEARTS_MORE_EXTRA_HP_MULTIPLIER = 2 -> +2.0 (+50 HP)
    world["HEARTS_MORE_EXTRA_HP_MULTIPLIER"] = "2"
    putAndUse("vital_heart")
    assert(ComponentGetValue2(dm, "max_hp") == 6)

    -- Big Heart with multiplier 1 -> +2.0 (+50 HP) => 8.0
    world["HEARTS_MORE_EXTRA_HP_MULTIPLIER"] = "1"
    putAndUse("vital_heart_better")
    assert(ComponentGetValue2(dm, "max_hp") == 8)

    -- Full Heal Heart -> hp becomes 8.0
    ComponentSetValue2(dm, "hp", 1.5)
    putAndUse("vital_heart_fullhp")
    assert(ComponentGetValue2(dm, "hp") == 8)

    -- Temple Heart -> +0.4 max_hp (8.4) AND hp = 8.4
    ComponentSetValue2(dm, "hp", 2)
    putAndUse("vital_heart_temple")
    assert(math.abs(ComponentGetValue2(dm, "max_hp") - 8.4) < 1e-6)
    assert(math.abs(ComponentGetValue2(dm, "hp") - 8.4) < 1e-6)

    -- Spell Refresher -> calls GameRegenItemActionsInPlayer
    local beforeRegen = regenCalls
    putAndUse("vital_spell_refresh")
    assert(regenCalls == beforeRegen + 1)
end

-- === 6. Hideout Decomposition (1/2 random Companion/Tarot cards + 100/10 & 200/20 + atomic full guard) ===
do
    local s = freshState()
    local function addCol(kind, slot)
        local id = s.nextItemId; s.nextItemId = id + 1
        table.insert(s.warehouse, { id = id, slot = slot, item = NHVitalPickups.itemRecord(kind) })
        return id
    end

    -- 6a) Small Heart: 1 Companion card + 100 each standard + 10 each meta
    local smallId = addCol("vital_heart", 1)
    local ok, cards, mats = NHVitalPickups.decompose(s, { kind = "vital_heart", slot = 1, id = smallId }, function(n, i) return i end)
    assert(ok and #cards == 1 and NHCompanions.species[cards[1]] ~= nil)
    for _, k in ipairs(NHMaterials.standardOrder) do assert(mats[k] == 100 and s.resources[k] == 100) end
    for _, k in ipairs(NHMaterials.metaOrder) do assert(mats[k] == 10 and s.resources[k] == 10) end

    -- 6b) Big Heart: 2 Companion cards + 200 each standard + 20 each meta
    local bigId = addCol("vital_heart_better", 5)
    local ok2, cards2 = NHVitalPickups.decompose(s, { kind = "vital_heart_better", slot = 5, id = bigId }, function(n, i) return i + 1 end)
    assert(ok2 and #cards2 == 2 and NHCompanions.species[cards2[1]] and NHCompanions.species[cards2[2]])
    for _, k in ipairs(NHMaterials.standardOrder) do assert(s.resources[k] == 300) end
    for _, k in ipairs(NHMaterials.metaOrder) do assert(s.resources[k] == 30) end

    -- 6c) Spell Refresher: 2 Tarot cards + 200 each standard + 20 each meta
    local refId = addCol("vital_spell_refresh", 10)
    local ok3, cards3 = NHVitalPickups.decompose(s, { kind = "vital_spell_refresh", slot = 10, id = refId }, function(n, i) return i end)
    assert(ok3 and #cards3 == 2 and NHTarot.types[cards3[1]] and NHTarot.types[cards3[2]])
    for _, k in ipairs(NHMaterials.standardOrder) do assert(s.resources[k] == 500) end
    for _, k in ipairs(NHMaterials.metaOrder) do assert(s.resources[k] == 50) end

    -- 6d) Atomicity when Collection is completely full (cannot fit 2 distinct new cards):
    local sFull = freshState()
    local cap = NHStore.warehouseCapacity(sFull, "collection")
    -- Fill slots 1..(cap-1) with non-stacking vital hearts, and slot `cap` with the target spell_refresh
    -- Removing slot `cap` frees only 1 slot, so 2 distinct Tarot cards MUST fail atomically!
    for slot = 1, cap - 1 do
        local id = sFull.nextItemId; sFull.nextItemId = id + 1
        table.insert(sFull.warehouse, { id = id, slot = slot, item = NHVitalPickups.itemRecord("vital_heart") })
    end
    local targetId = sFull.nextItemId; sFull.nextItemId = targetId + 1
    table.insert(sFull.warehouse, { id = targetId, slot = cap, item = NHVitalPickups.itemRecord("vital_spell_refresh") })
    local okFail, failErr = NHVitalPickups.decompose(sFull, { kind = "vital_spell_refresh", slot = cap, id = targetId }, function(n, i) return i end)
    assert(not okFail and failErr == "Collection needs room for the reward cards.")
    assert(#sFull.warehouse == cap and (sFull.resources.mat_metal or 0) == 0, "Failed decompose must not mutate state")
end

-- === 7. Top-Right HUD Live Risk-Only Backpack Value ===
do
    local s = freshState() -- safe level 0 => safeCap = 10
    s.gearBackpack = makeBackpack(s, "backpack_2") -- backpackCap = 300
    assert(NHMaterials.safeCap(s) == 10)
    assert(NHStore.backpackRiskValue(s) == 0)

    -- Put high-value items inside SAFE CASE + materials within safeCap (10) => risk value MUST stay 0!
    local idS1 = s.nextItemId; s.nextItemId = idS1 + 1
    table.insert(s.safe, { id = idS1, slot = 1, item = NHIndustrialGoods.itemRecord("ind_imperial_chalice", 3) })
    s.fieldMaterials.mat_metal = 10
    s.fieldMaterials.mat_metametal = 10
    assert(NHStore.backpackRiskValue(s) == 0, "Safe Case items and safeCap materials must NOT count toward risk backpack value")

    -- Push excess materials into backpack risk zone:
    -- mat_metal = 30 (20 risk * 10 = 200), mat_metametal = 15 (5 risk * 200 = 1000) => 1200
    s.fieldMaterials.mat_metal = 30
    s.fieldMaterials.mat_metametal = 15
    assert(NHStore.backpackRiskValue(s) == 1200)

    -- Add backpack items: 2x ind_data_disc (840) + 1x vital_heart (12000) + 1x storm_mana (4500) => +17340 => 18540
    local idB1 = s.nextItemId; s.nextItemId = idB1 + 1
    table.insert(s.backpack, { id = idB1, slot = 1, item = NHIndustrialGoods.itemRecord("ind_data_disc", 2) })
    local idB2 = s.nextItemId; s.nextItemId = idB2 + 1
    table.insert(s.backpack, { id = idB2, slot = 2, item = NHVitalPickups.itemRecord("vital_heart") })
    local idB3 = s.nextItemId; s.nextItemId = idB3 + 1
    table.insert(s.backpack, { id = idB3, slot = 3, item = { kind = "storm_mana", count = 1 } })
    assert(NHStore.backpackRiskValue(s) == 18540, "Expected 18540, got " .. tostring(NHStore.backpackRiskValue(s)))

    -- Removing the vital heart drops risk value by exact 12000
    table.remove(s.backpack, 2)
    assert(NHStore.backpackRiskValue(s) == 6540)
end

-- === 8. UI Smoke Test (HUD Backpack Value + Industrial Warehouse Tab & Sell All) ===
do
    local texts, buttons = {}, {}
    local clickIds = {}
    function GuiCreate() return 1 end
    function GuiStartFrame() texts, buttons = {}, {} end
    function GuiZSet() end
    function GuiZSetForNextWidget() end
    function GuiColorSetForNextWidget() end
    function GuiGetScreenDimensions() return 640, 360 end
    function GuiGetTextDimensions(_, text, scale) return #tostring(text) * 5 * (scale or 1), 8 * (scale or 1) end
    function GuiGetImageDimensions() return 16, 16 end
    function GuiText(_, x, y, text, scale) texts[#texts + 1] = { x = x, y = y, text = tostring(text), scale = scale } end
    function GuiImage() end
    function GuiImageNinePiece() end
    function GuiTooltip() end
    function GuiButton(_, id, x, y, text)
        buttons[id] = { x = x, y = y, text = tostring(text) }
        return clickIds[id] == true
    end
    function GameGetCameraBounds() return 0, 0, 640, 360 end
    function DEBUG_GetMouseWorld() return 0, 0 end
    function InputIsMouseButtonDown() return false end
    function InputIsMouseButtonJustDown() return false end
    function InputIsMouseButtonJustUp() return false end
    function InputIsKeyDown() return false end
    function InputIsKeyJustDown() return false end

    NHPerks = { enabled = false, panelSpace = function() return 0 end, draw = function() end }
    dofile(root .. "ui.lua")

    -- Test Bottom-Right Extraction Strip (Backpack Slots + Backpack Value + Insurance docked above Storm bar) + green +delta pop
    NHUI._bvState = { shown = 0, lastTarget = nil, popDelta = 0, popTimer = 0 }
    NHUI.draw({
        open = false, lang = "zh",
        backpackSlots = { used = 8, capacity = 24, equipped = true },
        backpackValue = 0,
        rescue = { insured = true, kept = 0, limit = 100 },
        stormInset = 32,
        stormBox = { x = 420, y = 328, width = 212, height = 28, yielded = false },
    }, function() end)
    local foundSlots, foundZero, foundRescue
    for _, t in ipairs(texts) do
        if t.text == "背包 8/24" then foundSlots = t end
        if t.text == "背包价值 0g" then foundZero = t end
        if t.text:find("保险", 1, true) then foundRescue = t end
    end
    assert(foundSlots and foundZero and foundRescue, "Expected backpack slots, value, and insurance grouped in Extraction Strip")
    assert(foundZero.y == foundRescue.y and foundSlots.y == foundZero.y and foundZero.y < 328,
        "Expected Extraction Strip docked horizontally cleanly above Storm bar (y < 328)")
    local wSlots = GuiGetTextDimensions(nil, foundSlots.text, 1)
    local wZero = GuiGetTextDimensions(nil, foundZero.text, 1)
    local wRescue = GuiGetTextDimensions(nil, foundRescue.text, 1)
    assert(foundSlots.x + wSlots + 4 <= foundZero.x, "Left backpack slots must NOT overlap centered backpack value")
    assert(foundZero.x + wZero + 4 <= foundRescue.x, "Centered backpack value must NOT overlap right insurance status")
    assert(foundRescue.x + wRescue <= 636, "Expected Extraction Strip strictly inside right screen margin")

    -- Loot pickup increases backpackValue to 4600 -> shows +4,600 pop!
    NHUI.draw({ open = false, lang = "zh", backpackValue = 4600 }, function() end)
    local foundPop
    for _, t in ipairs(texts) do
        if t.text == "+4,600" then foundPop = t end
    end
    assert(foundPop, "Expected green '+4,600' pop when backpack value increases")

    -- Open Industrial tab (id = 84) and click Sell All (id = 7082)
    local dispatched = {}
    local function dispatch(act, payload) dispatched[#dispatched + 1] = { action = act, payload = payload } end
    local uiModel = {
        open = true, near = true, mode = "case", lang = "zh", revision = 1, capacity = 2, backpackCapacity = 12,
        secure_loot = {}, backpack_loot = {}, native_slots = {},
        warehouse = {
            industrial = {
                [1] = { id = 11, kind = "ind_imperial_chalice", name = "帝国黄金圣杯", count = 2, icon = NHIndustrialGoods.types.ind_imperial_chalice.icon, rarity = 5, rarityColor = NHIndustrialGoods.rarities[5].color },
            },
        },
        warehouse_capacity = { wand = 48, spell = 48, containers = 48, supplies = 48, equipment = 48, collection = 48, industrial = 96, materials = 16 },
        industrialSummary = { totalGold = 9200, totalItems = 2 },
        essences = {}, materials = {}, docks = {}, recipes = {}, shopGoods = {}, progression = { expansion = {}, upgrade = {} },
        backpackValue = 0,
    }
    -- Frame 1: click Industrial warehouse tab (id = 84)
    clickIds = { [84] = true }
    NHUI.draw(uiModel, dispatch)
    -- Frame 2: verify Sell All button (7082) rendered and click it!
    clickIds = { [7082] = true }
    NHUI.draw(uiModel, dispatch)
    assert(buttons[7082] and buttons[7082].text:find("9,200", 1, true), "Expected Sell All button showing 9,200")
    assert(#dispatched == 1 and dispatched[1].action == "industrial_trade" and dispatched[1].payload.mode == "sell_all",
        "Expected Sell All button to dispatch industrial_trade { mode = 'sell_all' }")
end
