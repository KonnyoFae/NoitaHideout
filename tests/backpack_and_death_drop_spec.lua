local settings, flags = {}, {}
function ModSettingGet(k) return settings[k] end
function ModSettingSet(k, v) settings[k] = v end
function HasFlagPersistent(k) return flags[k] end
function AddFlagPersistent(k) flags[k] = true end
function MagicNumbersGetValue(k)
    local vals = {GUI_HP_MULTIPLIER = "25", UI_BARS_POS_X = "20", UI_BARS_POS_Y = "20", UI_FULL_INVENTORY_OFFSET_X = "0", UI_BARS2_OFFSET_X = "-40", UI_BARS_SCALE = "1"}
    return vals[k] or "0"
end
function ModIsEnabled() return false end
function GameTextGet(k) return k == "$nh_hideout_locale" and "zh" or k end
function GameTextGetTranslatedOrNot(k) return k end
function ModTextFileGetContent() return nil end

local root = "mods/noita_hideout/files/"
local frame = 100
function GameGetFrameNum() return frame end
local world = {}
function GlobalsGetValue(k, default) return world[k] or default end
function GlobalsSetValue(k, v) world[k] = v end

local entities, seq = {}, 0
local function spawn(name, x, y)
    seq = seq + 1
    entities[seq] = {name = name, x = x or 0, y = y or 0, tags = {}, comps = {}}
    return seq
end
function EntityGetIsAlive(id) return entities[id] ~= nil end
function EntityCreateNew(name) return spawn(name) end
function EntityAddTag(id, tag) if entities[id] then entities[id].tags[tag] = true end end
function EntityRemoveTag(id, tag) if entities[id] then entities[id].tags[tag] = nil end end
function EntityHasTag(id, tag) return entities[id] and entities[id].tags[tag] or false end
function EntityGetWithTag(tag)
    local out = {}
    for id, e in pairs(entities) do if e.tags[tag] then out[#out + 1] = id end end
    table.sort(out)
    return out
end
function EntityGetInRadius(x, y, r)
    local out = {}
    for id, e in pairs(entities) do
        if (e.x - x) ^ 2 + (e.y - y) ^ 2 <= r * r then out[#out + 1] = id end
    end
    table.sort(out)
    return out
end
function EntityGetAllChildren(parent, tag)
    local out = {}
    for id, e in pairs(entities) do
        if e.parent == parent and (not tag or e.tags[tag]) then out[#out + 1] = id end
    end
    table.sort(out)
    return out
end
function EntityGetParent(id) return entities[id] and entities[id].parent or 0 end
function EntityGetRootEntity(id)
    local cur = id
    while entities[cur] and entities[cur].parent and entities[cur].parent ~= 0 do cur = entities[cur].parent end
    return cur
end
function EntityGetName(id) return entities[id] and entities[id].name or "" end
function EntityAddChild(parent, id) if entities[id] then entities[id].parent = parent end end
function EntityRemoveFromParent(id) if entities[id] then entities[id].parent = nil end end
function EntityKill(id) entities[id] = nil end
function GameKillInventoryItem(_, id) entities[id] = nil end
function GameGetAllInventoryItems(owner)
    local out = {}
    for id, e in pairs(entities) do
        if e.parent and EntityGetRootEntity(id) == owner then out[#out + 1] = id end
    end
    return out
end
function EntityGetTransform(id) local e = entities[id]; return e.x, e.y end
function EntitySetTransform(id, x, y) entities[id].x, entities[id].y = x, y end
function EntityAddComponent2(id, kind, fields)
    fields = fields or {}
    local key = kind .. (fields._tags or "")
    fields._key = key
    entities[id].comps[key] = fields
    return fields
end
function EntityRemoveComponent(id, c) if entities[id] and c then entities[id].comps[c._key] = nil end end
function EntityGetFirstComponent(id, kind, tag) return entities[id] and entities[id].comps[kind .. (tag or "")] end
function EntityGetFirstComponentIncludingDisabled(id, kind, tag) return entities[id] and entities[id].comps[kind .. (tag or "")] end
function EntityGetComponentIncludingDisabled(id, kind)
    local out = {}
    if not entities[id] then return out end
    for k, c in pairs(entities[id].comps) do if k:sub(1, #kind) == kind then out[#out + 1] = c end end
    return out
end
function ComponentGetValue2(c, key) return c and c[key] end
function ComponentSetValue2(c, key, v, v2)
    if not c then return end
    c[key] = v
    if key == "inventory_slot" then c.slotX, c.slotY = v, v2 end
end
function ComponentHasTag(c, tag) return c and c.tags and c.tags[tag] or false end
function ComponentAddTag(c, tag) c.tags = c.tags or {}; c.tags[tag] = true end
function ComponentRemoveTag(c, tag) if c.tags then c.tags[tag] = nil end end
function ComponentGetIsEnabled(c) return not c.disabled end
function EntitySetComponentIsEnabled(_, c, enabled) c.disabled = not enabled end
function ComponentObjectGetValue2(c, g, k) return c[g][k] end
function ComponentObjectSetValue2(c, g, k, v) c[g][k] = v end
function EntitySetComponentsWithTagEnabled() end
function EntityLoad(file, x, y)
    local id = spawn(file, x, y)
    if file:find("lost_loadout_crate.xml", 1, true) then
        EntityAddTag(id, "nh_lost_crate")
        EntityAddComponent2(id, "VariableStorageComponent", {_tags = "nh_crate_id", value_int = 0, value_string = ""})
    elseif file:find("lost_gold_case.xml", 1, true) then
        EntityAddTag(id, "noita_hideout_lost_gold_case")
        EntityAddComponent2(id, "VariableStorageComponent", {_tags = "nh_lost_gold", value_string = "", value_bool = false})
    elseif file:find("backpack_", 1, true) then
        local kind = file:match("(backpack_%d)%.xml$")
        EntityAddTag(id, "noita_hideout_" .. kind)
        EntityAddComponent2(id, "ItemComponent", {uses_remaining = -1, is_pickable = true, next_frame_pickable = 0, item_pickup_radius = 14})
    elseif file:find("medkit.xml", 1, true) then
        EntityAddTag(id, "noita_hideout_medkit")
        EntityAddComponent2(id, "ItemComponent", {uses_remaining = 8, is_pickable = true, next_frame_pickable = 0, item_pickup_radius = 14})
    elseif file:find("flare_gun.xml", 1, true) then
        EntityAddTag(id, "noita_hideout_flare_gun")
        EntityAddComponent2(id, "ItemComponent", {uses_remaining = 20, is_pickable = true, next_frame_pickable = 0, item_pickup_radius = 14})
    elseif file:find("pouch", 1, true) then
        EntityAddTag(id, "noita_hideout_pouch")
        EntityAddComponent2(id, "ItemComponent", {uses_remaining = -1, is_pickable = true, next_frame_pickable = 0, item_pickup_radius = 14})
    end
    return id
end

dofile(root .. "store.lua")
dofile(root .. "potion.lua")
dofile(root .. "transfers.lua")
NHInventoryUse = dofile(root .. "inventory_use.lua")
NHCompanions.registerItems()
NHCardWallets.registerItem()
NHRelics.registerItems()
NHRedRelics.register()
NHStormProducts.register()
dofile(root .. "products.lua")
NHFirearms.registerItems()
NHKatanas.registerItems()
dofile(root .. "native_items.lua")
dofile(root .. "doses.lua")
local pickup = dofile(root .. "pickup.lua")
local rescue = dofile(root .. "rescue.lua")

-- =========================================================================
-- 1. Crafting all 3 backpack tiers (12/18/24) + validation + save/load round-trip
-- =========================================================================
do
    local s = assert(NHStore.load())
    NHStore.newRun(s)
    local expectedCaps = {backpack_1 = 12, backpack_2 = 18, backpack_3 = 24}
    assert(#NHBackpacks.order == 3)
    for _, kind in ipairs(NHBackpacks.order) do
        local def = NHBackpacks.types[kind]
        assert(def.capacity == expectedCaps[kind])
        assert(NHStore.category(kind) == "equipment")
        for k, v in pairs(def.resources) do
            s.resources[k] = (s.resources[k] or 0) + v
        end
        s.bankGold = s.bankGold + def.gold
        assert(NHStore.craft(s, kind), "Failed to craft " .. kind)
        assert(NHStore.commit(s))
    end
    local loaded = assert(NHStore.load())
    local found = {}
    for _, row in ipairs(loaded.warehouse) do found[row.item.kind] = row end
    for _, kind in ipairs(NHBackpacks.order) do
        assert(found[kind], "Missing crafted " .. kind)
    end
    assert(NHBackpacks.capacity(loaded) == 0)

    -- 2. Equip backpack_3 (24 slots), store items at slots 1, 15, 24 and a pouch at slot 20
    local bp3 = found.backpack_3
    assert(NHShields.move(loaded, {source = "warehouse", destination = "gear", kind = "backpack_3", from = bp3.slot, entity = bp3.id}))
    assert(NHBackpacks.capacity(loaded) == 24)
    assert(NHStore.commit(loaded))
    loaded = assert(NHStore.load())
    assert(loaded.gearBackpack and loaded.gearBackpack.item.kind == "backpack_3")

    -- Anti-nesting: cannot store any backpack inside "backpack"
    assert(NHStore.freeSlot(loaded, "backpack", 1, "backpack_1") == nil)
    assert(NHTransfers.storageSlot(loaded, "backpack", {kind = "backpack_1"}) == nil)
    local bp1 = found.backpack_1
    local okNest, errNest = NHShields.move(loaded, {source = "gear", destination = "backpack", kind = "backpack_3", safeSlot = 1, entity = bp3.id})
    assert(not okNest and errNest == "Cannot store a backpack inside a backpack.")

    -- Populate backpack slots 1, 15, 24 + pouch in slot 20
    local function addMed(slot)
        local id = loaded.nextItemId
        loaded.nextItemId = id + 1
        table.insert(loaded.backpack, {id = id, slot = slot, item = NHMedkits.item("medkit", 1)})
        return id
    end
    local m1, m15, m24 = addMed(1), addMed(15), addMed(24)
    local pouchId = NHPouches.create(loaded, "backpack", 20, 2, 1)
    assert(NHBackpacks.usedCount(loaded) == 4)
    assert(NHStore.commit(loaded))
    loaded = assert(NHStore.load())
    assert(NHBackpacks.usedCount(loaded) == 4)

    -- Right-click use inside backpack via NHInventoryUse
    local useRef = {container = "backpack", slot = 1, storedId = m1, kind = "medkit", count = 1, remaining = 100}
    assert(NHInventoryUse.peek(loaded, 0, useRef) ~= nil)
    assert(NHInventoryUse.spend(loaded, 0, useRef, 17))
    assert(loaded.backpack[NHStore.backpackIndex(loaded, 1)].item.remaining == 83)

    -- Card wallet works inside backpack
    local walletId = loaded.nextItemId
    loaded.nextItemId = walletId + 1
    table.insert(loaded.backpack, {id = walletId, slot = 14, item = NHCardWallets.empty(1)})
    local wRef = {container = "backpack", slot = 14, id = walletId}
    assert(NHCardWallets.put(loaded, 0, wRef, 1, NHCompanions.withCount({species = "cat", remaining = 80}, 1)))
    assert(NHStore.commit(loaded))
    loaded = assert(NHStore.load())
    assert(NHBackpacks.usedCount(loaded) == 5)

    -- Downgrading backpack_3 (24) -> backpack_1 (12) with 5 items: succeeds and compacts overflow slots cleanly!
    local bp1Row = loaded.warehouse[NHStore.slotIndex(loaded, "warehouse", bp1.slot, "backpack_1")]
    assert(NHShields.move(loaded, {source = "warehouse", destination = "gear", kind = "backpack_1", from = bp1Row.slot, entity = bp1Row.id}))
    assert(NHBackpacks.capacity(loaded) == 12 and NHBackpacks.usedCount(loaded) == 5)
    assert(NHStore.commit(loaded))
    loaded = assert(NHStore.load())
    for _, row in ipairs(loaded.backpack) do assert(row.slot >= 1 and row.slot <= 12) end
    assert(loaded.pouches[pouchId].location == "backpack" and loaded.pouches[pouchId].slot >= 1 and loaded.pouches[pouchId].slot <= 12)

    -- Cannot unequip non-empty backpack
    local freeEq = NHStore.freeSlot(loaded, "warehouse", nil, "backpack_1")
    local okUn, errUn = NHShields.move(loaded, {source = "gear", destination = "warehouse", kind = "backpack_1", safeSlot = freeEq, entity = loaded.gearBackpack.id})
    assert(not okUn and errUn == "Empty the backpack before removing it.")

    -- Upgrade to backpack_2 (18), add 8 more items (total 13), then block downgrade back to backpack_1 (12)
    local bp2Row
    for _, row in ipairs(loaded.warehouse) do if row.item.kind == "backpack_2" then bp2Row = row; break end end
    assert(NHShields.move(loaded, {source = "warehouse", destination = "gear", kind = "backpack_2", from = bp2Row.slot, entity = bp2Row.id}))
    assert(NHBackpacks.capacity(loaded) == 18)
    for _ = 1, 8 do
        local freeS = NHStore.freeBackpackSlot(loaded)
        local id = loaded.nextItemId
        loaded.nextItemId = id + 1
        table.insert(loaded.backpack, {id = id, slot = freeS, item = NHMedkits.item("bandage", 1)})
    end
    assert(NHBackpacks.usedCount(loaded) == 13)
    local storedBp1
    for _, row in ipairs(loaded.warehouse) do if row.item.kind == "backpack_1" then storedBp1 = row; break end end
    local okShrink, errShrink = NHShields.move(loaded, {source = "warehouse", destination = "gear", kind = "backpack_1", from = storedBp1.slot, entity = storedBp1.id})
    assert(not okShrink and errShrink == "Empty some backpack slots before switching to a smaller pack.")
    assert(loaded.gearBackpack.item.kind == "backpack_2")
end
print("Backpack crafting (3 tiers: 12/18/24), capacity compaction, anti-nesting, shrink/unequip guards, and container parity passed.")

-- =========================================================================
-- 1b. Legacy 0.56.0 4-tier save automatic lossless migration
-- =========================================================================
do
    local function upvalue(fn, name)
        for i = 1, 60 do
            local k, v = debug.getupvalue(fn, i)
            if k == name then return v end
        end
        error("Missing upvalue " .. name)
    end
    settings, flags = {}, {}
    local s = assert(NHStore.load())
    NHStore.newRun(s)
    assert(NHStore.commit(s))
    s = assert(NHStore.load())
    s.threeTierBackpacks = nil
    local function nextId() local id = s.nextItemId; s.nextItemId = id + 1; return id end
    s.gearBackpack = {id = nextId(), item = {kind = "backpack_4", icon = root .. "items/backpack_4.png", name = "$nh_hideout_backpack_4"}}
    table.insert(s.backpack, {id = nextId(), slot = 24, item = NHMedkits.item("medkit", 1)})
    table.insert(s.warehouse, {id = nextId(), slot = 1, item = {kind = "backpack_3", icon = root .. "items/backpack_3.png", name = "$nh_hideout_backpack_3"}})
    table.insert(s.warehouse, {id = nextId(), slot = 2, item = {kind = "backpack_2", icon = root .. "items/backpack_2.png", name = "$nh_hideout_backpack_2"}})
    table.insert(s.safe, {id = nextId(), slot = 1, item = {kind = "backpack_1", icon = root .. "items/backpack_1.png", name = "$nh_hideout_backpack_1"}})
    local crateId = nextId()
    s.lostCrates[crateId] = {
        id = crateId, run = s.runSerial, x = 50, y = 60, items = {},
        gear = {gearBackpack = {id = nextId(), item = {kind = "backpack_4", icon = root .. "items/backpack_4.png", name = "$nh_hideout_backpack_4"}}},
    }
    local payload = upvalue(NHStore.commit, "encode")(s)
    local raw = "NH1:" .. upvalue(NHStore.commit, "checksum")(payload) .. ":" .. payload
    for k, v in pairs(settings) do
        if type(v) == "string" and v:match("^NH1:") then settings[k] = raw end
    end
    local migrated = assert(NHStore.load())
    assert(migrated.threeTierBackpacks == true)
    assert(migrated.gearBackpack.item.kind == "backpack_3" and NHBackpacks.capacity(migrated) == 24)
    assert(migrated.backpack[1].slot == 24)
    assert(migrated.warehouse[1].item.kind == "backpack_2")
    assert(migrated.warehouse[2].item.kind == "backpack_1")
    assert(migrated.safe[1].item.kind == "backpack_1")
    assert(migrated.lostCrates[crateId].gear.gearBackpack.item.kind == "backpack_3")
    assert(NHStore.commit(migrated))
    local reloaded = assert(NHStore.load())
    assert(reloaded.gearBackpack.item.kind == "backpack_3")
end
print("Legacy 4-tier backpack save migration (backpack_4->3, 3->2, 2->1, 1->1) passed.")

-- =========================================================================
-- 3. Auto-pickup classification & ground pickup routing priority
-- =========================================================================
do
    -- Verify mod vs vanilla/weapon classification
    for _, kind in ipairs({"medkit", "bandage", "field_surgery_kit", "hard_bread", "travel_pack", "grenade",
        "dose", "pouch", "summon_card", "card_wallet", "shield_basic", "shield_charger", "ammo_rig",
        "ammo_pack", "backpack_1", "backpack_3", "turret_pack", "relic_chain", "perk", "rewind_watch"}) do
        assert(NHBackpacks.isAutoPickupModItem(kind), "Expected auto-pickup mod item: " .. kind)
    end
    for _, kind in ipairs({"wand", "spell", "potion", "tablet", "native_valuable", "relic", "other",
        "derringer", "flare_gun", "sedative_launcher", "magic_tube", "fire_tube", "frost_tube", "shock_tube",
        "heavy_mg", "mini_nuke_launcher", "scatter_revolver", "marksman_rifle", "hunting_bow", "battle_staff",
        "basic_katana", "high_freq_blade"}) do
        assert(not NHBackpacks.isAutoPickupModItem(kind), "Expected quickbar/non-auto item: " .. kind)
    end

    settings, flags, entities, seq = {}, {}, {}, 0
    local s = assert(NHStore.load())
    NHStore.newRun(s)
    assert(NHStore.commit(s))
    local player = spawn("player", 100, 100)
    local quick = spawn("inventory_quick", 100, 100)
    EntityAddChild(player, quick)
    local function freeNativeSlots()
        local out = {}
        for x = 0, 3 do out[#out + 1] = {lane = "tool", xslot = x, yslot = 0} end
        return out
    end

    -- Ground backpack_1 with empty gearBackpack -> auto-equips into gear!
    local groundBp = EntityLoad(root .. "items/backpack_1.xml", 102, 100)
    local claimed, err, ok, dest = pickup.interact(s, player, false, freeNativeSlots)
    assert(claimed and not err and ok and dest == "gear")
    assert(s.gearBackpack and s.gearBackpack.item.kind == "backpack_1" and not EntityGetIsAlive(groundBp))

    -- Ground medkit -> routes to Rig Quick-Slots first (2 base tactical pockets), then Backpack, then Safe Case!
    local groundMedRig = EntityLoad(root .. "items/medkit.xml", 102, 100)
    claimed, err, ok, dest = pickup.interact(s, player, false, freeNativeSlots)
    assert(claimed and not err and ok and dest == "rig")
    assert(#s.rig == 1 and s.rig[1].item.kind == "medkit" and not EntityGetIsAlive(groundMedRig))
    -- Fill both base Rig Quick-Slots to full stacks so next ground medkit routes to Backpack!
    s.rig[1].item.count = 4
    table.insert(s.rig, {id = s.nextItemId, slot = 2, item = NHMedkits.item("bandage", 4)})
    s.nextItemId = s.nextItemId + 1
    assert(NHStore.commit(s))

    local groundMed = EntityLoad(root .. "items/medkit.xml", 102, 100)
    claimed, err, ok, dest = pickup.interact(s, player, false, freeNativeSlots)
    assert(claimed and not err and ok and dest == "backpack")
    assert(#s.backpack == 1 and s.backpack[1].item.kind == "medkit" and not EntityGetIsAlive(groundMed))

    -- Fill remaining 11 backpack slots (12-slot Tier 1), then next medkit routes to Safe Case!
    for slot = 2, 12 do
        local id = s.nextItemId; s.nextItemId = id + 1
        table.insert(s.backpack, {id = id, slot = slot, item = NHMedkits.item("bandage", 4)})
    end
    -- Make slot 1 medkit full stack (4 packs) so new medkit cannot stack into it
    s.backpack[1].item.count = 4
    assert(NHStore.commit(s))
    local groundMed2 = EntityLoad(root .. "items/medkit.xml", 102, 100)
    claimed, err, ok, dest = pickup.interact(s, player, false, freeNativeSlots)
    assert(claimed and not err and ok and dest == "safe")
    assert(#s.safe == 1 and s.safe[1].item.kind == "medkit" and not EntityGetIsAlive(groundMed2))

    -- Fill Safe Case (slot 1 has medkit x4, slot 2 has starter pouch) -> next medkit falls back to vanilla quickbar (returns false/nil)!
    s.safe[1].item.count = 4
    assert(NHStore.commit(s))
    local groundMed3 = EntityLoad(root .. "items/medkit.xml", 102, 100)
    claimed, err, ok, dest = pickup.interact(s, player, false, freeNativeSlots)
    assert(not claimed and EntityGetIsAlive(groundMed3))
    EntityKill(groundMed3)

    -- Tool launcher (flare_gun) with free quickbar stays in vanilla quickbar (not claimed!)
    local groundFlare = EntityLoad(root .. "items/flare_gun.xml", 102, 100)
    claimed = pickup.interact(s, player, false, freeNativeSlots)
    assert(not claimed and EntityGetIsAlive(groundFlare))
    EntityKill(groundFlare)
end
print("Mod item auto-pickup priority (auto-equip pack -> backpack -> safe -> quickbar, tool launchers excluded) passed.")

-- =========================================================================
-- 4. Rescue Drop into Lost Loadout Crate & Recovery + 5. True Death EndRun
-- =========================================================================
do
    settings, flags, entities, seq, world = {}, {}, {}, 0, {}
    local s = assert(NHStore.load())
    NHStore.newRun(s)
    s.bankGold = 500
    s.insuranceActive, s.insuranceSerial = true, 1
    local function nextId() local id = s.nextItemId; s.nextItemId = id + 1; return id end
    s.gearShield = {id = nextId(), item = {kind = "shield_fire", charge = NHShields.cell * 3, icon = NHShields.types.shield_fire.icon, name = "$nh_hideout_shield_fire"}}
    s.gearCharger = {id = nextId(), item = {kind = "shield_charger", count = 1, remaining = 8, icon = NHShields.chargers.shield_charger.icon, name = "$nh_hideout_shield_charger"}}
    s.gearRig = {id = nextId(), item = {kind = "ammo_rig", reserve = 120, icon = NHFirearms.items.ammo_rig.icon, name = "$nh_hideout_ammo_rig"}}
    s.gearAmmo = {id = nextId(), item = {kind = "ammo_pack", count = 1, remaining = 8, icon = NHFirearms.items.ammo_pack.icon, name = "$nh_hideout_ammo_pack"}}
    s.gearLink = {id = nextId(), item = NHEquipment.remoteItem("remote_terminal")}
    s.gearBackpack = {id = nextId(), item = {kind = "backpack_2", icon = NHBackpacks.types.backpack_2.icon, name = "$nh_hideout_backpack_2"}}
    table.insert(s.backpack, {id = nextId(), slot = 1, item = NHMedkits.item("medkit", 2)})
    table.insert(s.backpack, {id = nextId(), slot = 9, item = NHMedkits.item("bandage", 3)})
    local bpPouchId = NHPouches.create(s, "backpack", 5, 3, 1)
    table.insert(s.safe, {id = nextId(), slot = 1, item = NHMedkits.item("advanced_medkit", 1)})
    table.insert(s.warehouse, {id = nextId(), slot = 1, item = NHMedkits.item("medkit", 1)})
    assert(NHStore.commit(s))

    local player = spawn("player", 640, 220)
    local dm = EntityAddComponent2(player, "DamageModelComponent", {hp = 4, max_hp = 4})
    local wallet = EntityAddComponent2(player, "WalletComponent", {money = 250, mHasReachedInf = false})
    NHAffinity.bind(s)
    rescue.arm(s, player)
    dm.hp = -1
    rescue.intercept(player, dm)
    local function commitFn(edit)
        local draft = assert(NHStore.load())
        local ok, err = edit(draft)
        if not ok then return false, err end
        assert(NHStore.commit(draft))
        NHStore.adoptSnapshot(s, draft)
        return true
    end
    local source, kept, lost, crateId = rescue.settle(s, player, 10, 20, commitFn)
    assert(source == "policy" and kept == 0 and lost == 250 and crateId ~= nil)
    -- Data Link + Safe + Warehouse + Bank SURVIVE rescue!
    assert(s.gearLink ~= nil and s.gearLink.item.kind == "remote_terminal")
    assert(#s.safe == 1 and #s.warehouse == 1 and s.bankGold == 500)
    -- Droppable gear + backpack + backpack items/pouches moved into Lost Loadout Crate!
    assert(s.gearShield == nil and s.gearCharger == nil and s.gearRig == nil and s.gearAmmo == nil and s.gearBackpack == nil)
    assert(#s.backpack == 0)
    assert(s.pouches[bpPouchId].location == "crate" and s.pouches[bpPouchId].crateId == crateId)
    local crate = assert(s.lostCrates[crateId])
    assert(crate.x == 640 and crate.y == 220 and #crate.items == 2)
    assert(crate.gear.gearBackpack and crate.gear.gearShield and crate.gear.gearCharger and crate.gear.gearRig and crate.gear.gearAmmo)
    assert(not crate.gear.gearLink)
    assert(#EntityGetWithTag("nh_lost_crate") == 1)

    -- Observe from far away -> compass reports crate, nearCrate is nil
    local near, compass = NHDeathDrop.observe(s, player)
    assert(near == nil and #compass == 1 and compass[1].id == crateId and compass[1].dist > 500)

    -- Walk back to fatal spot -> nearCrate detected!
    EntitySetTransform(player, 645, 222)
    near, compass = NHDeathDrop.observe(s, player)
    assert(near and near.crate.id == crateId)

    -- Equip a backup shield before looting to verify duplicate shield routes into backpack!
    s.gearShield = {id = nextId(), item = {kind = "shield_basic", charge = NHShields.cell * 2, icon = NHShields.types.shield_basic.icon, name = "$nh_hideout_shield_basic"}}
    assert(NHStore.commit(s))

    -- Test single-item recovery (takeOne) then one-click lootAll!
    local firstItemId = s.lostCrates[crateId].items[1].id
    -- Recover gearBackpack first via takeOne
    local okTake, emptied = NHDeathDrop.takeOne(s, crateId, "gear", "gearBackpack")
    assert(okTake and not emptied and s.gearBackpack and s.gearBackpack.item.kind == "backpack_2")
    -- Recover single item into backpack
    okTake, emptied = NHDeathDrop.takeOne(s, crateId, "item", firstItemId)
    assert(okTake and not emptied and #s.backpack == 1)
    -- Loot remaining items + gear + pouch in one click!
    local okAll, emptiedAll, movedCount = NHDeathDrop.lootAll(s, crateId)
    assert(okAll and emptiedAll and movedCount == 6) -- charger, rig, ammo, backup->shield_fire into bp, pouch, 2nd item
    assert(s.lostCrates[crateId] == nil)
    assert(s.gearCharger and s.gearRig and s.gearAmmo and s.gearShield.item.kind == "shield_basic")
    assert(s.pouches[bpPouchId].location == "backpack")
    local hasDroppedFireShield = false
    for _, row in ipairs(s.backpack) do if row.item.kind == "shield_fire" then hasDroppedFireShield = true end end
    assert(hasDroppedFireShield, "Duplicate shield from crate should file into backpack")
    assert(NHStore.commit(s))
    NHDeathDrop.killCrateEntity(s, crateId)
    assert(#EntityGetWithTag("nh_lost_crate") == 0)

    -- True Death (endRun): permanently wipes droppable gear, backpack, backpack/crate pouches, crates; preserves Data Link, Safe, Warehouse, Bank!
    assert(NHStore.endRun(s, s.runSerial))
    assert(NHStore.commit(s))
    local afterDeath = assert(NHStore.load())
    assert(afterDeath.gearShield == nil and afterDeath.gearCharger == nil and afterDeath.gearRig == nil
        and afterDeath.gearAmmo == nil and afterDeath.gearBackpack == nil)
    assert(#afterDeath.backpack == 0)
    assert(afterDeath.pouches[bpPouchId] == nil)
    assert(next(afterDeath.lostCrates) == nil)
    assert(afterDeath.gearLink and afterDeath.gearLink.item.kind == "remote_terminal")
    assert(#afterDeath.safe == 1 and #afterDeath.warehouse == 1 and afterDeath.bankGold == 500)
end
print("Rescue drop crate creation, Data Link survival, compass, single/loot-all recovery, and true death loss passed.")

-- =========================================================================
-- 6. DMZ UI verification (dynamic 1~4 row backpack, live pack slot, anti-nest red, crate panel, compass)
-- =========================================================================
do
    local uiImages, uiTexts, uiButtons = {}, {}, {}
    local mouseX, mouseY, down1, justDown1, justUp1 = 0, 0, false, false, false
    local clickedButton
    function dofile_once() end
    function GuiCreate() return {} end
    function GuiStartFrame() uiImages, uiTexts, uiButtons = {}, {}, {} end
    function GuiZSet() end
    function GuiZSetForNextWidget() end
    function GuiColorSetForNextWidget() end
    function GuiTooltip() end
    function GuiIdPushString() end
    function GuiIdPop() end
    function GuiAnimateBegin() end
    function GuiAnimateAlphaFadeIn() end
    function GuiAnimateEnd() end
    GUI_OPTION = {NonInteractive = 2, NoPositionTween = 4}
    function GuiOptionsAddForNextWidget() end
    function GuiLayoutBeginHorizontal() end
    function GuiLayoutEnd() end
    function GuiBeginScrollContainer() end
    function GuiEndScrollContainer() end
    function GuiImageButton() return false end
    function InputIsKeyJustDown() return false end
    function GuiGetScreenDimensions() return 640, 360 end
    function GuiGetImageDimensions(_, path)
        if path and path:find("weapon_bay") then return 61, 13 end
        if path and path:find("1px_white") then return 1, 1 end
        return 20, 20
    end
    function GuiGetTextDimensions(_, text, scale) return #tostring(text or "") * 5 * (scale or 1), 9 * (scale or 1) end
    local lastWidget
    function GuiImage(_, id, x, y, path, alpha, sx, sy)
        local w, h = GuiGetImageDimensions(nil, path)
        lastWidget = {id = id, x = x, y = y, w = w * (sx or 1), h = h * (sy or sx or 1), path = path}
        uiImages[#uiImages + 1] = lastWidget
    end
    function GuiImageNinePiece() end
    function GuiGetPreviousWidgetInfo()
        if not lastWidget then return false, false, false, 0, 0, 0, 0, 0, 0, 0, 0 end
        local hov = mouseX >= lastWidget.x and mouseX < lastWidget.x + lastWidget.w
            and mouseY >= lastWidget.y and mouseY < lastWidget.y + lastWidget.h
        return false, false, hov, lastWidget.x, lastWidget.y, lastWidget.w, lastWidget.h, 0, 0, 0, 0
    end
    function GuiText(_, x, y, text) uiTexts[#uiTexts + 1] = {x = x, y = y, text = text} end
    function GuiButton(_, id, x, y, text)
        uiButtons[id] = {x = x, y = y, text = text}
        return clickedButton == id
    end
    function DEBUG_GetMouseWorld() return mouseX, mouseY end
    function GameGetCameraBounds() return 0, 0, 640, 360 end
    function InputIsMouseButtonDown(b) return b == 1 and down1 end
    function InputIsMouseButtonJustDown(b) return b == 1 and justDown1 end
    function InputIsMouseButtonJustUp(b) return b == 1 and justUp1 end
    function InputIsKeyDown() return false end

    NHPerks = {draw = function() return nil end, panelSpace = function() return 0 end}
    dofile(root .. "ui.lua")

    local actions = {}
    local function dispatch(act, arg) actions[#actions + 1] = {action = act, arg = arg} end

    -- 6a. Unequipped backpack shows slim hint text + live gear slot 6
    frame = 200
    NHUI.draw({
        open = true, mode = "case", lang = "zh", revision = 1, capacity = 6,
        backpackCapacity = 0, backpack_loot = {}, secure_loot = {}, native_slots = {},
        gear = {}, maxUses = 5,
    }, dispatch)
    local sawHint = false
    for _, t in ipairs(uiTexts) do
        if t.text:find("未装备背包", 1, true) then sawHint = true end
    end
    assert(sawHint, "Expected slim unequipped backpack hint")
    local slotTiles = {}
    for _, img in ipairs(uiImages) do
        if img.id >= 1001 and img.id < 1200 then slotTiles[#slotTiles + 1] = img end
    end
    assert(#slotTiles == 6 + 6 + 3, "Expected 6 safe + 6 gear + 3 live weapon bay tiles, got " .. #slotTiles)

    -- 6b. Equipped Tier 3 backpack (24 slots) renders 24 live backpack tiles + 6 safe + 6 gear = 36 tiles!
    frame = 201
    NHUI.draw({
        open = true, mode = "case", lang = "zh", revision = 2, capacity = 6,
        backpackCapacity = 24,
        backpack_loot = {[1] = {id = 50, kind = "medkit", name = "小医疗包", icon = NHProducts.icons.medkit, count = 1, remaining = 8}},
        secure_loot = {[1] = {id = 51, kind = "backpack_1", name = "一级战术背包", icon = NHBackpacks.types.backpack_1.icon}},
        native_slots = {},
        gear = {backpack = {id = 52, kind = "backpack_3", name = "三级重型行军包", icon = NHBackpacks.types.backpack_3.icon}},
        maxUses = 5,
    }, dispatch)
    slotTiles = {}
    for _, img in ipairs(uiImages) do
        if img.id >= 1001 and img.id < 1200 then slotTiles[#slotTiles + 1] = img end
    end
    assert(#slotTiles == 24 + 6 + 6 + 3, "Expected 24 backpack + 6 safe + 6 gear + 3 live weapon bay tiles, got " .. #slotTiles)

    -- Dragging backpack_1 from Safe (tile 25) onto Backpack slot 2 (tile 2) must NOT dispatch any drop action!
    local safe1Tile = slotTiles[25]
    local bp2Tile = slotTiles[2]
    local gearBpTile = slotTiles[31]
    mouseX, mouseY, down1, justDown1, justUp1 = safe1Tile.x + 5, safe1Tile.y + 5, true, true, false
    frame = 202
    NHUI.draw({
        open = true, mode = "case", lang = "zh", revision = 2, capacity = 6,
        backpackCapacity = 24, backpack_loot = {},
        secure_loot = {[1] = {id = 51, kind = "backpack_1", name = "一级战术背包", icon = NHBackpacks.types.backpack_1.icon}},
        native_slots = {}, gear = {backpack = {id = 52, kind = "backpack_3", name = "三级重型行军包", icon = NHBackpacks.types.backpack_3.icon}},
        maxUses = 5,
    }, dispatch)
    mouseX, mouseY, down1, justDown1, justUp1 = bp2Tile.x + 5, bp2Tile.y + 5, false, false, true
    frame = 203
    NHUI.draw({
        open = true, mode = "case", lang = "zh", revision = 2, capacity = 6,
        backpackCapacity = 24, backpack_loot = {},
        secure_loot = {[1] = {id = 51, kind = "backpack_1", name = "一级战术背包", icon = NHBackpacks.types.backpack_1.icon}},
        native_slots = {}, gear = {backpack = {id = 52, kind = "backpack_3", name = "三级重型行军包", icon = NHBackpacks.types.backpack_3.icon}},
        maxUses = 5,
    }, dispatch)
    assert(#actions == 0, "Dropping backpack into backpack must be rejected")

    -- Dragging backpack_1 from Safe (tile 25) onto Gear Backpack slot (tile 31) dispatches move_gear!
    mouseX, mouseY, down1, justDown1, justUp1 = safe1Tile.x + 5, safe1Tile.y + 5, true, true, false
    frame = 204
    NHUI.draw({
        open = true, mode = "case", lang = "zh", revision = 2, capacity = 6,
        backpackCapacity = 24, backpack_loot = {},
        secure_loot = {[1] = {id = 51, kind = "backpack_1", name = "一级战术背包", icon = NHBackpacks.types.backpack_1.icon}},
        native_slots = {}, gear = {backpack = {id = 52, kind = "backpack_3", name = "三级重型行军包", icon = NHBackpacks.types.backpack_3.icon}},
        maxUses = 5,
    }, dispatch)
    mouseX, mouseY, down1, justDown1, justUp1 = gearBpTile.x + 5, gearBpTile.y + 5, false, false, true
    frame = 205
    NHUI.draw({
        open = true, mode = "case", lang = "zh", revision = 2, capacity = 6,
        backpackCapacity = 24, backpack_loot = {},
        secure_loot = {[1] = {id = 51, kind = "backpack_1", name = "一级战术背包", icon = NHBackpacks.types.backpack_1.icon}},
        native_slots = {}, gear = {backpack = {id = 52, kind = "backpack_3", name = "三级重型行军包", icon = NHBackpacks.types.backpack_3.icon}},
        maxUses = 5,
    }, dispatch)
    assert(#actions == 1 and actions[1].action == "move_gear" and actions[1].arg.kind == "backpack_1" and actions[1].arg.safeSlot == 6)

    -- 6c. Lost Loadout Crate panel & one-click loot button
    actions = {}
    clickedButton = 7401
    mouseX, mouseY, down1, justDown1, justUp1 = 0, 0, false, false, false
    frame = 206
    NHUI.draw({
        open = true, mode = "case", lang = "zh", revision = 3, capacity = 6,
        backpackCapacity = 0, backpack_loot = {}, secure_loot = {}, native_slots = {}, gear = {}, maxUses = 5,
        nearCrate = {id = 77, count = 2, entries = {
            {id = 10, kind = "backpack_2", name = "二级战术背包", icon = NHBackpacks.types.backpack_2.icon, entryType = "gear", entryKey = "gearBackpack"},
            {id = 11, kind = "medkit", name = "小医疗包", icon = NHProducts.icons.medkit, count = 2, remaining = 8, entryType = "item", entryKey = 11},
        }},
    }, dispatch)
    assert(uiButtons[7401] ~= nil and #actions == 1 and actions[1].action == "loot_all_crate" and actions[1].arg.crateId == 77)
    clickedButton = nil

    -- 6d. Closed HUD shows nearby crate prompt and crate compass
    frame = 207
    NHUI.draw({
        open = false, lang = "zh",
        nearCrate = {id = 77},
        crateCompass = {{id = 77, dx = 300, dy = 300, dist = 424}},
    }, dispatch)
    local sawPrompt, sawCompass = false, false
    for _, t in ipairs(uiTexts) do
        if t.text:find("遗落战备箱 · 打开物品栏取回", 1, true) then sawPrompt = true end
        if t.text:find("遗落战备箱 · 右下 424px", 1, true) then sawCompass = true end
    end
    assert(sawPrompt and sawCompass, "Expected closed HUD crate prompt and compass")
end
print("DMZ backpack grid, live gear pack slot, anti-nest UI block, crate loot panel and compass passed.")
