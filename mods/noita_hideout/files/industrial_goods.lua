-- High-value Industrial Goods loot catalog (T1 White -> T5 Gold, uniform stack limit 20):
--   - Stored in the dedicated `industrial` warehouse category (capacity = 2x `collection`).
--   - Two outlets at Hideout: Sell for bankGold (single / stack / sell-all) OR Dismantle for 4+4 materials.
--   - Every dismantle yield's sell value stays <= item sellPrice (zero arbitrage; dismantling beats buying materials ~3.5x).
local M = {
    order = {},
    byRarity = { {}, {}, {}, {}, {} },
    types = {},
    stackLimit = 20,
    rarities = {
        [1] = { tier = 1, zh = "普通", en = "Common",    color = { 0.78, 0.82, 0.85 }, revealFrames = 15 },
        [2] = { tier = 2, zh = "精良", en = "Uncommon",  color = { 0.36, 0.88, 0.55 }, revealFrames = 21 },
        [3] = { tier = 3, zh = "稀有", en = "Rare",      color = { 0.32, 0.72, 1.00 }, revealFrames = 30 },
        [4] = { tier = 4, zh = "史诗", en = "Epic",      color = { 0.76, 0.49, 1.00 }, revealFrames = 45 },
        [5] = { tier = 5, zh = "传奇", en = "Legendary", color = { 1.00, 0.82, 0.29 }, revealFrames = 66 },
        [6] = { tier = 6, zh = "绝密", en = "Classified",color = { 1.00, 0.30, 0.30 }, revealFrames = 90 },
    },
}

local itemRoot = "mods/noita_hideout/files/items/"

local function define(id, rarity, zh, en, sellPrice, dismantle)
    local r = M.rarities[rarity]
    local def = {
        id = id,
        kind = id,
        rarity = rarity,
        rarityColor = r.color,
        revealFrames = r.revealFrames,
        zh = zh,
        en = en,
        sellPrice = sellPrice,
        dismantle = dismantle,
        icon = itemRoot .. id .. ".png",
        file = itemRoot .. id .. ".xml",
    }
    M.order[#M.order + 1] = id
    M.byRarity[rarity][#M.byRarity[rarity] + 1] = id
    M.types[id] = def
end

-- T1 Common (White): 50 ~ 70g
define("ind_gears",        1, "废旧齿轮组", "Scrap gear set",     50,  { mat_metal = 4 })
define("ind_ceramic_tube", 1, "绝缘瓷管",   "Ceramic insulator",  60,  { mat_ceramic = 5 })
define("ind_polymer_seal", 1, "密封聚合物", "Polymer seal",       60,  { mat_resin = 5 })
define("ind_bio_catalyst", 1, "工业催化剂", "Bio catalyst",       70,  { mat_bioactive = 6 })

-- T2 Uncommon (Green): 160 ~ 220g
define("ind_rangefinder",    2, "光学测距镜", "Optical rangefinder", 160, { mat_metal = 8, mat_ceramic = 6 })
define("ind_capacitor_bank", 2, "战术电容组", "Tactical capacitor",  180, { mat_metal = 8, mat_resin = 8 })
define("ind_cold_box",       2, "医用冷链盒", "Medical cold box",    200, { mat_bioactive = 10, mat_resin = 8 })
define("ind_hydraulic_pump", 2, "希西液压泵", "Hiisi hydraulic pump",220, { mat_metal = 12, mat_ceramic = 8 })

-- T3 Rare (Blue): 420 ~ 620g
define("ind_data_disc",    3, "加密数据碟", "Encrypted data disc",  420, { mat_metametal = 1, mat_metal = 18 })
define("ind_gyroscope",    3, "航空陀螺仪", "Aero gyroscope",       480, { mat_metaceramic = 1, mat_ceramic = 22 })
define("ind_spectrometer", 3, "炼金光谱仪", "Alchemy spectrometer", 560, { container_scrap = 1, mat_resin = 25 })
define("ind_mana_wafer",   3, "魔能微导片", "Mana micro-wafer",     620, { arcane_scrap = 1, mat_bioactive = 28 })

-- T4 Epic (Purple): 1,100 ~ 1,500g
define("ind_quantum_oscillator", 4, "量子稳定晶振", "Quantum oscillator", 1100, { mat_metametal = 3, mat_metaceramic = 2 })
define("ind_hiisi_cipher",       4, "希西机密密钥", "Hiisi cipher key",   1300, { mat_metametal = 3, arcane_scrap = 3 })
define("ind_dark_relic_shard",   4, "暗金法器残片", "Dark relic shard",   1500, { arcane_scrap = 4, container_scrap = 3 })

-- T5 Legendary (Gold): 2,800 ~ 4,600g
define("ind_magnet_core",          5, "军用核磁核心", "Military NMR core",  2800, { mat_metametal = 7, mat_metaceramic = 6 })
define("ind_alchemical_astrolabe", 5, "古代炼金星盘", "Ancient astrolabe",  3600, { arcane_scrap = 8, container_scrap = 8 })
define("ind_imperial_chalice",     5, "帝国黄金圣杯", "Imperial gold chalice", 4600, { mat_metametal = 5, mat_metaceramic = 5, arcane_scrap = 5, container_scrap = 5 })

function M.count(n)
    if n == nil then return 1 end
    if type(n) == "number" and n >= 1 and n <= M.stackLimit and n == math.floor(n) then return n end
end

function M.valid(item)
    return type(item) == "table" and M.types[item.kind] ~= nil and M.count(item.count) ~= nil
end

function M.worldCount(itemComp)
    if not itemComp then return nil end
    local n = ComponentGetValue2(itemComp, "uses_remaining")
    if n == -1 then return 1 end
    return M.count(n)
end

function M.itemRecord(kind, count)
    local def = M.types[kind]
    local c = M.count(count)
    if not def or not c then return nil end
    return { kind = kind, count = c, name = def.zh, icon = def.icon }
end

function M.sellValue(item)
    local def = item and M.types[item.kind]
    if not def then return 0 end
    return def.sellPrice * (M.count(item.count) or 1)
end

function M.dismantleYields(kind, quantity)
    local def = M.types[kind]
    local q = M.count(quantity)
    if not def or not q then return nil end
    local yields = {}
    for matKey, perUnit in pairs(def.dismantle) do
        yields[matKey] = perUnit * q
    end
    return yields
end

function M.totalWarehouseSellValue(state)
    local totalGold, totalItems = 0, 0
    for _, row in ipairs(state and state.warehouse or {}) do
        local def = M.types[row.item.kind]
        if def then
            local c = M.count(row.item.count) or 1
            totalGold = totalGold + def.sellPrice * c
            totalItems = totalItems + c
        end
    end
    return totalGold, totalItems
end

function M.sell(state, request)
    if type(request) ~= "table" then return false, "Invalid industrial trade." end
    local index = NHStore.slotIndex(state, "warehouse", request.slot, request.kind)
    local row = index and state.warehouse[index]
    local def = row and M.types[row.item.kind]
    if not row or not def or row.id ~= request.id or row.item.kind ~= request.kind then
        return false, "Inventory slot changed."
    end
    local count = M.count(row.item.count) or 1
    local qty = request.quantity == "all" and count or (request.quantity or 1)
    if type(qty) ~= "number" or qty < 1 or qty > count or qty ~= math.floor(qty) then
        return false, "Invalid quantity."
    end
    local gold = def.sellPrice * qty
    local ok, reason = NHStore.creditGold(state, gold)
    if not ok then return false, reason end
    if qty == count then
        table.remove(state.warehouse, index)
    else
        row.item.count = count - qty
    end
    return true, gold, qty
end

function M.dismantle(state, request)
    if type(request) ~= "table" then return false, "Invalid industrial trade." end
    local index = NHStore.slotIndex(state, "warehouse", request.slot, request.kind)
    local row = index and state.warehouse[index]
    local def = row and M.types[row.item.kind]
    if not row or not def or row.id ~= request.id or row.item.kind ~= request.kind then
        return false, "Inventory slot changed."
    end
    local count = M.count(row.item.count) or 1
    local qty = request.quantity == "all" and count or (request.quantity or 1)
    if type(qty) ~= "number" or qty < 1 or qty > count or qty ~= math.floor(qty) then
        return false, "Invalid quantity."
    end
    local yields = M.dismantleYields(row.item.kind, qty)
    if not NHStore.canReceiveSalvage(state, yields) then
        return false, "Resource storage is full."
    end
    state.resources = state.resources or {}
    for matKey, amount in pairs(yields) do
        state.resources[matKey] = (state.resources[matKey] or 0) + amount
    end
    if qty == count then
        table.remove(state.warehouse, index)
    else
        row.item.count = count - qty
    end
    return true, yields, qty
end

function M.sellAll(state)
    local totalGold, totalItems = M.totalWarehouseSellValue(state)
    if totalItems == 0 then return false, "No industrial goods to sell." end
    local ok, reason = NHStore.creditGold(state, totalGold)
    if not ok then return false, reason end
    for i = #state.warehouse, 1, -1 do
        if M.types[state.warehouse[i].item.kind] then
            table.remove(state.warehouse, i)
        end
    end
    return true, totalGold, totalItems
end

function M.register()
    for _, kind in ipairs(M.order) do
        local id, def = kind, M.types[kind]
        NHTransfers.registerItem(id, function(e) return EntityHasTag(e, "noita_hideout_" .. id) end, {
            warehouseCategory = "industrial",
            capture = function(e)
                if EntityGetFirstComponentIncludingDisabled(e, "ItemCostComponent") then return nil, "Item unavailable." end
                local count = M.worldCount(EntityGetFirstComponentIncludingDisabled(e, "ItemComponent"))
                if not count then return nil, "Invalid industrial stack." end
                return { kind = id, count = count, name = def.zh, icon = def.icon }
            end,
            restore = function(record, x, y)
                local count = M.count(record.count)
                if not count then return nil, "Invalid industrial stack." end
                local e = EntityLoad(def.file, x, y)
                if not e or e == 0 then return nil, "Item unavailable." end
                local item = EntityGetFirstComponentIncludingDisabled(e, "ItemComponent")
                if not item then EntityKill(e); return nil, "Item unavailable." end
                ComponentSetValue2(item, "uses_remaining", count)
                return e
            end,
        })
    end
end

return M
