-- DMZ Searchable Container Engine (Phase 3 / Q3, Q7):
--   - Supports 5 outdoor/shipping container types (toolbox, chem_crate, med_case, elec_cabinet, mil_safe)
--     AND seamlessly integrates existing Airship fixtures (ship_cache, ship_safe_lv1, ship_safe, ship_safe_lv3).
--   - Per-player local persistence in `state.lootContainers` (auto-cleared on newRun/endRun; EW per-player independent!).
--   - MW4 DMZ sequential reveal timing scaled by rarity (0.25s -> 1.50s = 15..90 frames).
--   - Material slots auto-absorb into `state.fieldMaterials` upon reveal (clamping overflow safely in slot!).
local M = {
    proximity = 46,
    order = { "toolbox", "chem_crate", "med_case", "elec_cabinet", "mil_safe" },
    types = {},
}

local root = "mods/noita_hideout/files/loot_containers/"

local function define(id, zh, en, cols, rows, accent, profile)
    M.types[id] = {
        id = id,
        zh = zh,
        en = en,
        cols = cols,
        rows = rows,
        capacity = cols * rows,
        accent = accent,
        file = root .. id .. ".xml",
        profile = profile,
    }
end

define("toolbox", "工业工具箱", "Industrial toolbox", 3, 2, { 0.92, 0.56, 0.28 }, {
    matSlots = { 3, 4 },
    stdMats = { "mat_metal", "mat_resin", "mat_ceramic" },
    stdRange = { 18, 42 },
    metaChance = 15,
    metaMats = { "mat_metametal", "mat_metaceramic" },
    metaRange = { 1, 2 },
    indRarities = { 1, 1, 1, 2, 2, 3 },
    supplyChance = 20,
    supplies = { "bandage", "medkit", "flare_gun", "magic_tube" },
})
define("chem_crate", "化工材料箱", "Chemical crate", 3, 2, { 0.38, 0.84, 0.78 }, {
    matSlots = { 3, 4 },
    stdMats = { "mat_ceramic", "mat_bioactive", "mat_resin" },
    stdRange = { 18, 44 },
    metaChance = 28,
    metaMats = { "container_scrap", "mat_metaceramic" },
    metaRange = { 1, 3 },
    indRarities = { 1, 2, 2, 2, 3, 3 },
    supplyChance = 18,
    supplies = { "bandage", "medkit", "field_surgery_kit" },
    injectorChance = 12,
    injectors = { "fire", "frost", "healing", "haste" },
})
define("med_case", "医疗应急箱", "Medical case", 3, 2, { 0.94, 0.38, 0.44 }, {
    matSlots = { 2, 3 },
    stdMats = { "mat_bioactive", "mat_resin" },
    stdRange = { 20, 44 },
    metaChance = 18,
    metaMats = { "container_scrap" },
    metaRange = { 1, 2 },
    indRarities = { 1, 2, 2, 3 },
    supplyChance = 55,
    supplies = { "medkit", "tactical_medkit", "field_surgery_kit", "tactical_surgery_kit", "bandage" },
    injectorChance = 32,
    injectors = { "healing", "quick_heal", "healing_2", "regen_mana", "shield" },
    vitalChance = 14,
    vitals = { "vital_heart", "vital_heart_fullhp" },
})
define("elec_cabinet", "电子机柜", "Electronics cabinet", 4, 2, { 0.36, 0.78, 1.00 }, {
    matSlots = { 3, 4 },
    stdMats = { "mat_metal", "mat_ceramic", "mat_resin" },
    stdRange = { 22, 46 },
    metaChance = 55,
    metaMats = { "mat_metametal", "mat_metaceramic", "arcane_scrap" },
    metaRange = { 2, 5 },
    indRarities = { 2, 3, 3, 3, 4, 4, 5 },
    supplyChance = 15,
    supplies = { "shield_charger", "improved_shield_charger", "ammo_pack", "improved_ammo_pack" },
    tarotChance = 12,
    vitalChance = 12,
    vitals = { "vital_spell_refresh" },
})
define("mil_safe", "军用保险箱", "Military safe", 4, 2, { 1.00, 0.82, 0.32 }, {
    matSlots = { 3, 4 },
    stdMats = { "mat_metal", "mat_ceramic", "mat_bioactive", "mat_resin" },
    stdRange = { 25, 55 },
    metaChance = 72,
    metaMats = { "mat_metametal", "mat_metaceramic", "arcane_scrap", "container_scrap" },
    metaRange = { 3, 7 },
    indRarities = { 3, 3, 4, 4, 4, 5, 5 },
    supplyChance = 24,
    supplies = { "improved_shield_charger", "advanced_shield_charger", "improved_ammo_pack", "advanced_ammo_pack", "tactical_medkit", "advanced_medkit" },
    tarotChance = 10,
    cardChance = 8,
    vitalChance = 8,
    vitals = { "vital_heart_better", "vital_spell_refresh" },
    redChance = 4,
    primaryChance = 8,
    primaryBoostChance = 4,
    primaryTier = "military",
    primaryBoostTier = "classified",
})

-- Airship holds & safes integrated natively into the exact same DMZ search system
define("ship_cache", "货舱补给箱", "Hold supplies", 3, 2, { 0.90, 0.72, 0.36 }, {
    matSlots = { 2, 3 },
    stdMats = { "mat_metal", "mat_ceramic", "mat_resin", "mat_bioactive" },
    stdRange = { 22, 46 },
    metaChance = 25,
    metaMats = { "mat_metametal", "container_scrap" },
    metaRange = { 1, 3 },
    indRarities = { 2, 2, 3, 3, 4 },
    supplyChance = 42,
    supplies = { "supply_pack", "improved_supply_pack", "shield_charger", "ammo_pack", "medkit" },
})
define("ship_safe_lv1", "轻型货舱保险柜", "Light cargo safe", 3, 2, { 0.44, 0.88, 0.60 }, {
    matSlots = { 2, 3 },
    stdMats = { "mat_metal", "mat_ceramic", "mat_resin" },
    stdRange = { 24, 48 },
    metaChance = 45,
    metaMats = { "mat_metametal", "mat_metaceramic", "arcane_scrap" },
    metaRange = { 2, 4 },
    indRarities = { 2, 3, 3, 4 },
    supplyChance = 34,
    supplies = { "supply_pack", "improved_supply_pack", "tactical_medkit", "improved_shield_charger" },
    primaryChance = 6,
    primaryTier = "military",
})
define("ship_safe", "运输艇保险柜", "Cargo safe", 4, 2, { 0.98, 0.80, 0.34 }, {
    matSlots = { 3, 3 },
    stdMats = { "mat_metal", "mat_ceramic", "mat_bioactive", "mat_resin" },
    stdRange = { 25, 50 },
    metaChance = 65,
    metaMats = { "mat_metametal", "mat_metaceramic", "arcane_scrap", "container_scrap" },
    metaRange = { 2, 6 },
    indRarities = { 3, 3, 4, 4, 5 },
    supplyChance = 32,
    supplies = { "improved_supply_pack", "advanced_supply_pack", "tactical_medkit", "loot_case" },
    tarotChance = 12,
    redChance = 3,
    primaryChance = 10,
    primaryTier = "airship",
})
define("ship_safe_lv3", "重型金库保险柜", "Heavy vault safe", 3, 3, { 1.00, 0.46, 0.38 }, {
    matSlots = { 3, 4 },
    stdMats = { "mat_metal", "mat_ceramic", "mat_bioactive", "mat_resin" },
    stdRange = { 30, 60 },
    metaChance = 88,
    metaMats = { "mat_metametal", "mat_metaceramic", "arcane_scrap", "container_scrap" },
    metaRange = { 4, 8 },
    indRarities = { 4, 4, 4, 5, 5 },
    supplyChance = 28,
    supplies = { "advanced_supply_pack", "advanced_medkit", "advanced_surgery_kit", "loot_case" },
    tarotChance = 18,
    cardChance = 12,
    vitalChance = 14,
    vitals = { "vital_heart_better", "vital_heart_fullhp", "vital_spell_refresh" },
    redChance = 8,
    primaryChance = 12,
    primaryTier = "classified",
})

local function revealFramesFor(rarity)
    local r = NHIndustrialGoods and NHIndustrialGoods.rarities[rarity]
    return r and r.revealFrames or 15
end

local function makeSupplyItem(kind)
    if NHMedkits and NHMedkits.types[kind] then
        local d = NHMedkits.types[kind]
        return { kind = kind, count = 1, remaining = d.uses, name = "$nh_hideout_" .. kind, icon = d.icon }
    end
    if NHSurgeryKits and NHSurgeryKits.types[kind] then
        local d = NHSurgeryKits.types[kind]
        return { kind = kind, count = 1, remaining = d.uses, name = "$nh_hideout_" .. kind, icon = d.icon }
    end
    if kind == "bandage" then
        return { kind = "bandage", count = 3, remaining = 3, name = "$nh_hideout_bandage", icon = "mods/noita_hideout/files/items/bandage.png" }
    end
    if NHShields and NHShields.chargers[kind] then
        local d = NHShields.chargers[kind]
        return { kind = kind, count = 1, remaining = d.uses, name = "$nh_hideout_" .. kind, icon = d.icon }
    end
    if NHFirearms and NHFirearms.packs[kind] then
        local d = NHFirearms.packs[kind]
        return { kind = kind, count = 1, remaining = d.uses, name = "$nh_hideout_" .. kind, icon = d.icon }
    end
    if NHGuns and NHGuns.types[kind] then
        local d = NHGuns.types[kind]
        return { kind = kind, count = 1, remaining = d.capacity, name = "$nh_hideout_" .. kind, icon = d.icon }
    end
    if NHLootBags and NHLootBags.types[kind] then
        return NHLootBags.item(kind, 1)
    end
    return nil
end

local function makeItemRarity(item)
    if not item then return 1 end
    if NHPrimaryWeapons and NHPrimaryWeapons.chassis[item.kind] then
        return NHPrimaryWeapons.qualityTierNumber(item.build)
    end
    if NHIndustrialGoods and NHIndustrialGoods.types[item.kind] then
        return NHIndustrialGoods.types[item.kind].rarity
    end
    if NHRedRelics and NHRedRelics.types[item.kind] then return 6 end
    if NHVitalPickups and NHVitalPickups.types[item.kind] then return 5 end
    if item.kind == "summon_card" then return 4 end
    if item.kind == "loot_case" or item.kind == "advanced_supply_pack" or item.kind == "advanced_medkit" or item.kind == "advanced_surgery_kit" then return 4 end
    if item.kind == "improved_supply_pack" or item.kind == "tactical_medkit" or item.kind == "tactical_surgery_kit" or item.kind == "dose" then return 3 end
    return 2
end

-- Deterministic per-player PRNG roll so EW teammates get independent rolls from the same world container.
local function makeRoller(seedBase)
    local s = math.abs(math.floor(seedBase or 1)) % 2147483646 + 1
    return function(lo, hi)
        s = (s * 48271) % 2147483647
        if not hi then lo, hi = 1, lo end
        if hi <= lo then return lo end
        return lo + (s % (hi - lo + 1))
    end
end

function M.generate(kind, seedBase, qualityBoost)
    local def = M.types[kind] or M.types.toolbox
    local p = def.profile
    local roll = makeRoller(seedBase)
    local boost = qualityBoost or 0
    local slots = {}

    local matCount = roll(p.matSlots[1], p.matSlots[2])
    local itemCount = math.max(1, def.capacity - matCount)

    -- 1) Material package slots (physical inside container, auto-absorbed into fieldMaterials on reveal!)
    for _ = 1, matCount do
        local isMeta = roll(1, 100) <= math.min(95, (p.metaChance or 0) + boost * 15)
        if isMeta and p.metaMats and #p.metaMats > 0 then
            local matKey = p.metaMats[roll(1, #p.metaMats)]
            local amt = roll(p.metaRange[1], p.metaRange[2]) + boost
            slots[#slots + 1] = {
                type = "material",
                matKey = matKey,
                amount = amt,
                remaining = amt,
                rarity = 3,
                revealFrames = revealFramesFor(3),
                revealed = false,
                taken = false,
            }
        else
            local matKey = p.stdMats[roll(1, #p.stdMats)]
            local amt = roll(p.stdRange[1], p.stdRange[2]) + boost * 8
            slots[#slots + 1] = {
                type = "material",
                matKey = matKey,
                amount = amt,
                remaining = amt,
                rarity = 1,
                revealFrames = revealFramesFor(1),
                revealed = false,
                taken = false,
            }
        end
    end

    -- 2) Physical Loot / Supply / Collectible item slots
    local redSpawned = false
    local primaryQueued = false
    if p.primaryChance and NHPrimaryWeapons and NHPrimaryWeapons.generateLoot then
        local pChance = math.min(20, p.primaryChance + (boost > 0 and (p.primaryBoostChance or 0) or 0))
        primaryQueued = roll(1, 100) <= pChance
    end
    local function primaryRng() return (roll(1, 1000000) - 1) / 1000000 end
    for _ = 1, itemCount do
        local item, rarity
        if primaryQueued then
            primaryQueued = false
            local pTier = (boost > 0 and p.primaryBoostTier) or p.primaryTier or "military"
            item = NHPrimaryWeapons.generateLoot(pTier, primaryRng)
            if item then
                rarity = NHPrimaryWeapons.qualityTierNumber(item.build)
            end
        end
        if not item and not redSpawned and p.redChance and roll(1, 100) <= (p.redChance + boost * 3) and NHRedRelics then
            local reds = NHRedRelics.order
            local rk = reds and reds[roll(1, #reds)]
            local rdef = rk and NHRedRelics.types[rk]
            if rdef and not rdef.katana then
                item = { kind = rdef.id, remaining = rdef.item.remaining, name = "$nh_hideout_" .. rdef.id, icon = rdef.item.icon }
                rarity = 6
                redSpawned = true
            end
        end
        if not item and p.vitalChance and roll(1, 100) <= (p.vitalChance + boost * 4) and NHVitalPickups then
            local vk = p.vitals[roll(1, #p.vitals)]
            item = NHVitalPickups.itemRecord(vk)
            rarity = 5
        end
        if not item and p.tarotChance and roll(1, 100) <= p.tarotChance and NHTarot and NHCompanions then
            local sp = NHTarot.order[roll(1, #NHTarot.order)]
            item = NHCompanions.withCount({ species = sp, remaining = NHCompanions.cardCapacity(sp) }, 1)
            rarity = 4
        end
        if not item and p.cardChance and roll(1, 100) <= p.cardChance and NHCompanions then
            local sp = NHCompanions.order[roll(1, #NHCompanions.order)]
            item = NHCompanions.withCount({ species = sp, remaining = NHCompanions.cardCapacity(sp) }, 1)
            rarity = 4
        end
        if not item and p.injectorChance and roll(1, 100) <= p.injectorChance and NHInjectors then
            local sub = p.injectors[roll(1, #p.injectors)]
            local idef = NHInjectors.get(sub)
            if idef then
                item = { kind = "dose", subtype = sub, remaining = NHStore.doseDurability, count = 1, icon = idef.icon }
                rarity = 3
            end
        end
        if not item and p.supplyChance and roll(1, 100) <= p.supplyChance and p.supplies and #p.supplies > 0 then
            local sk = p.supplies[roll(1, #p.supplies)]
            item = makeSupplyItem(sk)
            rarity = makeItemRarity(item)
        end
        if not item and NHIndustrialGoods then
            local tier = p.indRarities[roll(1, #p.indRarities)]
            tier = math.min(5, tier + (boost > 0 and roll(1, 100) <= 35 and 1 or 0))
            local pool = NHIndustrialGoods.byRarity[tier]
            if pool and #pool > 0 then
                local ik = pool[roll(1, #pool)]
                local qty = tier <= 2 and roll(1, 3) or (tier == 3 and roll(1, 2) or 1)
                item = NHIndustrialGoods.itemRecord(ik, qty)
                rarity = tier
            end
        end
        if item then
            rarity = rarity or makeItemRarity(item)
            slots[#slots + 1] = {
                type = "item",
                item = item,
                rarity = rarity,
                revealFrames = revealFramesFor(rarity),
                revealed = false,
                taken = false,
            }
        end
    end

    -- Shuffle slot positions so materials and high-value items interleave naturally
    for i = #slots, 2, -1 do
        local j = roll(1, i)
        slots[i], slots[j] = slots[j], slots[i]
    end

    return {
        kind = def.id,
        slots = slots,
        opened = false,
    }
end

function M.validate(s, whole)
    if s.lootContainers == nil then return end
    assert(type(s.lootContainers) == "table", "Invalid loot container records")
    for cid, rec in pairs(s.lootContainers) do
        assert(type(cid) == "string" and cid ~= "" and #cid <= 96, "Invalid loot container ID")
        assert(type(rec) == "table" and M.types[rec.kind] ~= nil and type(rec.slots) == "table", "Invalid loot container record")
        for _, slot in ipairs(rec.slots) do
            assert(type(slot) == "table" and (slot.type == "material" or slot.type == "item"), "Invalid loot container slot")
            assert(whole(slot.rarity or 1) and (slot.rarity or 1) >= 1 and (slot.rarity or 1) <= 6, "Invalid loot rarity")
            assert(whole(slot.revealFrames or 15) and (slot.revealFrames or 15) >= 1, "Invalid loot reveal duration")
            if slot.type == "material" then
                assert(NHMaterials and NHMaterials.types[slot.matKey] ~= nil and whole(slot.amount) and whole(slot.remaining), "Invalid material loot slot")
            else
                assert(type(slot.item) == "table" and type(slot.item.kind) == "string", "Invalid item loot slot")
            end
        end
    end
end

function M.isEmptied(rec)
    if not rec or not rec.slots then return true end
    for _, slot in ipairs(rec.slots) do
        if not slot.taken then return false end
    end
    return true
end

function M.nextUnrevealed(rec)
    if not rec or not rec.slots then return nil end
    for i, slot in ipairs(rec.slots) do
        if not slot.revealed and not slot.taken then return i, slot end
    end
    return nil
end

function M.entityInfo(entity)
    if not entity or entity == 0 or not EntityGetIsAlive(entity) then return nil end
    local ex, ey = EntityGetTransform(entity)
    local rx, ry = math.floor(ex + 0.5), math.floor(ey + 0.5)
    if EntityHasTag(entity, "nh_loot_container") then
        local meta = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_container_meta")
        local kind = meta and ComponentGetValue2(meta, "name") or "toolbox"
        if not M.types[kind] then kind = "toolbox" end
        local cid = meta and ComponentGetValue2(meta, "value_string")
        if not cid or cid == "" then
            cid = ("c_%s_%d_%d"):format(kind, rx, ry)
            if meta then ComponentSetValue2(meta, "value_string", cid) end
        end
        local boost = meta and (tonumber(ComponentGetValue2(meta, "value_int")) or 0) or 0
        return { entity = entity, cid = cid, kind = kind, x = rx, y = ry, boost = boost, isShip = false }
    end
    if EntityHasTag(entity, "nh_ship_cache") or EntityHasTag(entity, "nh_ship_safe") then
        local fn = EntityGetFilename and EntityGetFilename(entity) or ""
        local kind = "ship_safe"
        if EntityHasTag(entity, "nh_ship_cache") then kind = "ship_cache"
        elseif fn:find("ship_safe_lv3", 1, true) then kind = "ship_safe_lv3"
        elseif fn:find("ship_safe_lv1", 1, true) then kind = "ship_safe_lv1" end
        local cid = ("ship_%s_%d_%d"):format(kind, rx, ry)
        return { entity = entity, cid = cid, kind = kind, x = rx, y = ry, boost = kind == "ship_safe_lv3" and 1 or 0, isShip = true }
    end
    return nil
end

function M.ensureRecord(draft, info)
    draft.lootContainers = draft.lootContainers or {}
    local rec = draft.lootContainers[info.cid]
    if rec then return rec, false end
    local seed = (draft.profile or 1) * 9973 + (draft.runSerial or 1) * 131071 + info.x * 7919 + info.y * 104729
    rec = M.generate(info.kind, seed, info.boost)
    draft.lootContainers[info.cid] = rec
    return rec, true
end

-- Scans near the player for the closest searchable DMZ loot container or airship fixture.
function M.observe(state, player)
    if not state or not player or player == 0 then return nil end
    local px, py = EntityGetTransform(player)
    local bestInfo, bestDist
    local function consider(list)
        for _, id in ipairs(list or {}) do
            if EntityGetIsAlive(id) and EntityGetRootEntity(id) == id then
                local ix, iy = EntityGetTransform(id)
                local d2 = (ix - px)^2 + (iy - py)^2
                if d2 <= M.proximity * M.proximity and (not bestDist or d2 < bestDist) then
                    local info = M.entityInfo(id)
                    if info then
                        local existing = state.lootContainers and state.lootContainers[info.cid]
                        -- Keep showing opened-but-unemptied or freshly searchable containers; still allow
                        -- peeking if not completely emptied yet (or show "已搜空" only if standing right on it?
                        -- Skip completely emptied containers so player doesn't get stuck re-opening empty boxes!)
                        if not existing or not M.isEmptied(existing) then
                            bestInfo, bestDist = info, d2
                        end
                    end
                end
            end
        end
    end
    consider(EntityGetInRadiusWithTag(px, py, M.proximity, "nh_loot_container"))
    consider(EntityGetInRadiusWithTag(px, py, M.proximity, "nh_ship_cache"))
    consider(EntityGetInRadiusWithTag(px, py, M.proximity, "nh_ship_safe"))
    return bestInfo
end

function M.syncEntityVisual(entity, rec, isShip)
    if not entity or entity == 0 or not EntityGetIsAlive(entity) then return end
    if not M.isEmptied(rec) then return end
    local sprite = EntityGetFirstComponentIncludingDisabled(entity, "SpriteComponent")
    if sprite then
        ComponentSetValue2(sprite, "rect_animation", "open")
        ComponentSetValue2(sprite, "next_rect_animation", "open")
        if EntityRefreshSprite then EntityRefreshSprite(entity, sprite) end
    end
    if isShip then
        local ok, airship = pcall(dofile_once, "mods/noita_hideout/files/storm/sites/airship.lua")
        if ok and airship and airship.markClaimed then
            airship.markClaimed(entity)
        end
    end
end

-- Commits revealing slot `slotIndex` of container `cid`. Material slots immediately auto-absorb into fieldMaterials.
function M.commitReveal(draft, info, slotIndex)
    local rec = M.ensureRecord(draft, info)
    rec.opened = true
    local slot = rec.slots[slotIndex]
    if not slot or slot.taken then return false end
    slot.revealed = true
    if slot.type == "material" then
        local accepted, overflow = NHMaterials.addField(draft, slot.matKey, slot.remaining)
        slot.remaining = overflow
        slot.taken = overflow <= 0
        return true, {
            kind = "material",
            matKey = slot.matKey,
            accepted = accepted,
            overflow = overflow,
            rarity = slot.rarity,
            emptied = M.isEmptied(rec),
        }
    end
    return true, {
        kind = "item",
        item = slot.item,
        rarity = slot.rarity,
        emptied = M.isEmptied(rec),
    }
end

local function copyItem(item)
    local out = {}
    for k, v in pairs(item) do
        if type(v) == "table" then
            local sub = {}
            for sk, sv in pairs(v) do sub[sk] = sv end
            out[k] = sub
        else
            out[k] = v
        end
    end
    return out
end

-- Stores a revealed item from a loot container into empty [1] Primary Bay (for primary weapons),
-- or `backpack` -> `safe` (or explicit `preferredDest`/`preferredSlot`).
local function storeLootItem(draft, item, preferredDest, preferredSlot)
    -- Auto-equip looted primary weapons directly into empty [1] Primary Weapon bay when no explicit dest forced!
    if not preferredDest and NHPrimaryWeapons and NHPrimaryWeapons.chassis[item.kind] and not draft.weaponPrimary then
        local newId = draft.nextItemId
        if newId >= NHStore.maxResourceAmount then return false, "Item ID limit reached." end
        draft.nextItemId = newId + 1
        draft.weaponPrimary = { id = newId, epoch = (draft.revision or 0) + 1, item = copyItem(item) }
        return true, "weaponPrimary", 1
    end
    local targets
    if preferredDest == "safe" or preferredDest == "backpack" then
        targets = { preferredDest }
    else
        targets = NHBackpacks and NHBackpacks.capacity(draft) > 0 and { "backpack", "safe" } or { "safe" }
    end
    for _, dest in ipairs(targets) do
        if not (dest == "backpack" and NHBackpacks and NHBackpacks.types[item.kind]) then
            local slot, stack, putCapped = NHTransfers.storageSlot(draft, dest, item, preferredSlot)
            if slot then
                local newId = draft.nextItemId
                if newId >= NHStore.maxResourceAmount then return false, "Item ID limit reached." end
                if item.kind == "summon_card" then
                    if NHCompanions.put(draft, dest, slot, stack, copyItem(item)) then
                        return true, dest, slot
                    end
                elseif putCapped then
                    draft.nextItemId = newId + 1
                    putCapped(draft[dest], { id = newId, item = copyItem(item) })
                    return true, dest, slot
                elseif stack then
                    local target = draft[dest][stack].item
                    if item.kind == "dose" then
                        target.count = (target.count or 1) + (item.count or 1)
                    else
                        NHStore.mergeStack(target, item)
                    end
                    return true, dest, slot
                else
                    draft.nextItemId = newId + 1
                    table.insert(draft[dest], { id = newId, slot = slot, item = copyItem(item) })
                    return true, dest, slot
                end
            end
        end
    end
    return false, "No free destination slot."
end

function M.takeSlot(draft, info, slotIndex, preferredDest, preferredSlot)
    local rec = draft.lootContainers and draft.lootContainers[info.cid]
    local slot = rec and rec.slots[slotIndex]
    if not slot or not slot.revealed or slot.taken then return false, "Slot unavailable." end
    if slot.type == "material" then
        local accepted, overflow = NHMaterials.addField(draft, slot.matKey, slot.remaining)
        if accepted <= 0 then return false, "Carried material capacity full." end
        slot.remaining = overflow
        slot.taken = overflow <= 0
        return true, { kind = "material", matKey = slot.matKey, accepted = accepted, overflow = overflow, emptied = M.isEmptied(rec) }
    end
    local ok, destOrErr, destSlot = storeLootItem(draft, slot.item, preferredDest, preferredSlot)
    if not ok then return false, destOrErr end
    slot.taken = true
    return true, { kind = "item", dest = destOrErr, slot = destSlot, emptied = M.isEmptied(rec) }
end

function M.lootAll(draft, info)
    local rec = draft.lootContainers and draft.lootContainers[info.cid]
    if not rec then return false, "Slot unavailable." end
    local movedItems, matTotals = 0, {}
    for _, slot in ipairs(rec.slots) do
        if slot.revealed and not slot.taken then
            if slot.type == "material" then
                local accepted, overflow = NHMaterials.addField(draft, slot.matKey, slot.remaining)
                if accepted > 0 then
                    slot.remaining = overflow
                    slot.taken = overflow <= 0
                    matTotals[slot.matKey] = (matTotals[slot.matKey] or 0) + accepted
                    movedItems = movedItems + 1
                end
            else
                local ok = storeLootItem(draft, slot.item)
                if ok then
                    slot.taken = true
                    movedItems = movedItems + 1
                end
            end
        end
    end
    if movedItems == 0 then return false, "No free destination slot." end
    return true, movedItems, matTotals, M.isEmptied(rec)
end

-- Client-side sequential reveal timer state (ephemeral, never serialized).
local scanState = { cid = nil, slotIndex = nil, elapsed = 0, flashes = {} }

function M.resetScan()
    scanState.cid = nil
    scanState.slotIndex = nil
    scanState.elapsed = 0
end

function M.addFlash(cid, slotIndex, text, isFull)
    scanState.flashes[#scanState.flashes + 1] = {
        cid = cid,
        slotIndex = slotIndex,
        text = text,
        isFull = isFull,
        ttl = 45,
    }
end

-- Advances MW4 reveal animation by 1 frame when the DMZ container panel is open.
-- Returns `readySlotIndex` when the active slot finishes revealing, plus live UI progress info.
function M.tickScan(rec, cid)
    for i = #scanState.flashes, 1, -1 do
        scanState.flashes[i].ttl = scanState.flashes[i].ttl - 1
        if scanState.flashes[i].ttl <= 0 then table.remove(scanState.flashes, i) end
    end
    if not rec or not cid then
        M.resetScan()
        return nil, nil
    end
    local idx, slot = M.nextUnrevealed(rec)
    if not idx then
        scanState.cid, scanState.slotIndex, scanState.elapsed = cid, nil, 0
        return nil, { scanning = false, flashes = scanState.flashes }
    end
    if scanState.cid ~= cid or scanState.slotIndex ~= idx then
        scanState.cid = cid
        scanState.slotIndex = idx
        scanState.elapsed = 0
    end
    scanState.elapsed = scanState.elapsed + 1
    local total = math.max(1, slot.revealFrames or 15)
    local ready = scanState.elapsed >= total and idx or nil
    if ready then
        scanState.elapsed = 0
        scanState.slotIndex = nil
    end
    return ready, {
        scanning = true,
        slotIndex = idx,
        progress = math.min(1, scanState.elapsed / total),
        totalFrames = total,
        flashes = scanState.flashes,
    }
end

return M
