-- 3-tier craftable tactical backpacks (12 / 18 / 24 slots = 6x2..6x4)
-- plus auto-pickup routing classification, capacity-safe migration, and legacy 4-tier save upgrade.
local B = {order = {}, types = {}}

local function define(kind, tier, capacity, materialCap, zh, en, resources, gold, seconds)
    local rows = math.ceil(capacity / 6)
    local d = {
        kind = kind,
        tier = tier,
        capacity = capacity,
        materialCap = materialCap,
        rows = rows,
        zh = zh,
        en = en,
        icon = "mods/noita_hideout/files/items/" .. kind .. ".png",
        resources = resources,
        fiber = resources.fiber or 0,
        scrap = resources.arcane_scrap or 0,
        containerScrap = resources.container_scrap or 0,
        gold = gold,
        seconds = seconds,
        noteZh = ("装备于战术装备区，展开 %d 格（6×%d）背包栏并额外提供每种材料 +%d 随身容量。救援或死亡时连同包内物资与超额材料掉落。"):format(capacity, rows, materialCap),
        noteEn = ("Equip in tactical gear for %d slots (6×%d) and +%d carried capacity per material. Dropped with contents and overflow materials on rescue or death."):format(capacity, rows, materialCap),
    }
    B.order[#B.order + 1] = kind
    B.types[kind] = d
end

define("backpack_1", 1, 12, 100, "一级战术背包",   "I · Tactical backpack",      {mat_resin = 20, mat_metal = 15, fiber = 12, container_scrap = 1},                      80, 12)
define("backpack_2", 2, 18, 300, "二级突击背包",   "II · Assault rucksack",      {mat_resin = 35, mat_ceramic = 25, fiber = 20, container_scrap = 2, mat_metaceramic = 1}, 180, 20)
define("backpack_3", 3, 24, 900, "三级重型行军包", "III · Heavy expedition pack", {mat_resin = 50, mat_ceramic = 40, fiber = 30, container_scrap = 4, mat_metaceramic = 3}, 360, 30)

local legacyMap = {
    backpack_1 = "backpack_1", -- former 6-slot upgrades cleanly to 12-slot Tier 1
    backpack_2 = "backpack_1", -- former 12-slot Tier 2 -> 12-slot Tier 1
    backpack_3 = "backpack_2", -- former 18-slot Tier 3 -> 18-slot Tier 2
    backpack_4 = "backpack_3", -- former 24-slot Tier 4 -> 24-slot Tier 3
}

-- One-time automatic migration for 0.56.0 4-tier saves: preserves every pack's capacity (or upgrades former 6-slot to 12).
function B.migrateThreeTiers(s)
    local function remapItem(item)
        if type(item) ~= "table" then return end
        local nextKind = legacyMap[item.kind]
        if not nextKind then return end
        local d = B.types[nextKind]
        item.kind = nextKind
        item.icon = d.icon
        item.name = "$nh_hideout_" .. nextKind
    end
    local function remapSlot(slot)
        if not slot then return end
        if slot.gearBackpack then remapItem(slot.gearBackpack.item) end
        for _, rows in ipairs({slot.warehouse or {}, slot.safe or {}}) do
            for _, row in ipairs(rows) do remapItem(row.item) end
        end
        for _, crate in pairs(slot.lostCrates or {}) do
            if crate.gear and crate.gear.gearBackpack then remapItem(crate.gear.gearBackpack.item) end
            for _, row in ipairs(crate.items or {}) do remapItem(row.item) end
        end
        if slot.transit then
            for _, release in pairs(slot.transit.issued or {}) do
                if release.row then remapItem(release.row.item) end
            end
            for ticket, kind in pairs(slot.transit.delivered or {}) do
                if legacyMap[kind] then slot.transit.delivered[ticket] = legacyMap[kind] end
            end
        end
        if slot.ewDepositPending then remapItem(slot.ewDepositPending.record) end
        if slot.order then
            if slot.order.recipe and legacyMap[slot.order.recipe] then slot.order.recipe = legacyMap[slot.order.recipe] end
            if slot.order.output then remapItem(slot.order.output.item) end
        end
    end
    remapSlot(s)
    for _, expedition in pairs(s.ewExpeditions or {}) do remapSlot(expedition) end
end

function B.recipe(d)
    local resources = {}
    for k, v in pairs(d.resources or {}) do resources[k] = v end
    local item = {kind = d.kind, icon = d.icon, name = "$nh_hideout_" .. d.kind}
    return {
        id = d.kind,
        category = "equipment",
        zh = d.zh,
        en = d.en,
        inputs = {},
        resources = resources,
        goldCost = d.gold,
        durationFrames = 60 * d.seconds,
        item = item,
        noteZh = d.noteZh,
        noteEn = d.noteEn,
    }
end

function B.valid(item)
    return type(item) == "table" and B.types[item.kind] ~= nil and (item.count == nil or item.count == 1)
end

function B.capacity(state)
    local row = state and state.gearBackpack
    local def = row and row.item and B.types[row.item.kind]
    return def and def.capacity or 0
end

function B.usedCount(state)
    local n = #(state and state.backpack or {})
    for _, p in pairs(state and state.pouches or {}) do
        if p.location == "backpack" then n = n + 1 end
    end
    return n
end

function B.canFit(state, newCapacity)
    return B.usedCount(state) <= (newCapacity or 0)
end

-- Moves any rows or pouches stored at slot > newCapacity down into the lowest free slots in 1..newCapacity.
-- Clones modified rows/pouches so shallow transaction drafts stay isolated until commit.
function B.compactForCapacity(state, newCapacity)
    if not B.canFit(state, newCapacity) then return false end
    local used = {}
    local overflowRows, overflowPouches = {}, {}
    local rows = state.backpack or {}
    for i, row in ipairs(rows) do
        local s = row.slot or 1
        if s >= 1 and s <= newCapacity and not used[s] then
            used[s] = true
        else
            overflowRows[#overflowRows + 1] = i
        end
    end
    for id, p in pairs(state.pouches or {}) do
        if p.location == "backpack" then
            local s = p.slot or 1
            if s >= 1 and s <= newCapacity and not used[s] then
                used[s] = true
            else
                overflowPouches[#overflowPouches + 1] = id
            end
        end
    end
    local cursor = 1
    local function nextFree()
        while used[cursor] do cursor = cursor + 1 end
        if cursor > newCapacity then return nil end
        local s = cursor
        used[s] = true
        return s
    end
    for _, i in ipairs(overflowRows) do
        local s = nextFree()
        if not s then return false end
        local copy = {}
        for k, v in pairs(rows[i]) do copy[k] = v end
        copy.slot = s
        rows[i] = copy
    end
    for _, id in ipairs(overflowPouches) do
        local s = nextFree()
        if not s then return false end
        local copy = {}
        for k, v in pairs(state.pouches[id]) do copy[k] = v end
        copy.slot = s
        state.pouches[id] = copy
    end
    return true
end

-- Returns true if a ground-picked item kind is a mod item that should auto-route
-- into Backpack first (then Secure Case) instead of cluttering the vanilla quickbar.
-- Excludes vanilla items (wand/spell/potion/tablet/native_valuable/other),
-- the 7 small tool launchers (kept in vanilla quickbar), and handheld weapons until Phase 2.
local excludedKinds = {
    wand = true,
    spell = true,
    potion = true,
    tablet = true,
    native_valuable = true,
    other = true,
}

function B.isAutoPickupModItem(kind)
    if not kind or excludedKinds[kind] then return false end
    -- Keep tool launchers and handheld weapons in vanilla quickbar until Three-Slot Weapons phase.
    if NHGuns and NHGuns.types and NHGuns.types[kind] then return false end
    if NHKatanas and NHKatanas.types and NHKatanas.types[kind] then return false end
    if NHFirearms and NHFirearms.items and NHFirearms.items[kind] and NHFirearms.items[kind].magazine then return false end
    -- All remaining recognized mod kinds route into Backpack -> Secure Case!
    if B.types[kind] then return true end
    if kind == "pouch" or kind == "dose" or kind == "summon_card" or kind == "card_wallet"
        or kind == "relic_chain" or kind == "perk" then
        return true
    end
    if NHShields and (NHShields.types[kind] or NHShields.chargers[kind]) then return true end
    if NHFirearms and (NHFirearms.rigs[kind] or NHFirearms.packs[kind]) then return true end
    if NHEquipment and NHEquipment.links and NHEquipment.links[kind] then return true end
    if NHMedkits and NHMedkits.capacity(kind) then return true end
    if NHFoods and NHFoods.byId and NHFoods.byId[kind] then return true end
    if NHLootBags and NHLootBags.types and NHLootBags.types[kind] then return true end
    if NHThrowables and NHThrowables.types and NHThrowables.types[kind] then return true end
    if NHTurrets and NHTurrets.types and NHTurrets.types[kind] then return true end
    if NHStormProducts and NHStormProducts.types and NHStormProducts.types[kind] then return true end
    if NHRedRelics and NHRedRelics.types and NHRedRelics.types[kind] and not NHRedRelics.types[kind].katana then return true end
    return false
end

return B
