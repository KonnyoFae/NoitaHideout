-- DMZ Searchable Container Engine (Phase 3 / Q3, Q7):
--   - Supports 5 outdoor/shipping container types (toolbox, chem_crate, med_case, elec_cabinet, mil_safe)
--     AND seamlessly integrates existing Airship fixtures (ship_cache, ship_safe_lv1, ship_safe, ship_safe_lv3).
--   - Per-player local persistence in `state.lootContainers` (auto-cleared on newRun/endRun; EW per-player independent!).
--   - MW4 DMZ sequential reveal timing scaled by rarity (0.25s -> 1.50s = 15..90 frames).
--   - Material slots auto-absorb into `state.fieldMaterials` upon reveal (clamping overflow safely in slot!).
local M = {
    proximity = 46,
    MAX_ENEMY_PACK_RECORDS = 32,
    order = { "toolbox", "chem_crate", "med_case", "elec_cabinet", "mil_safe" },
    enemyPackOrder = { "enemy_pack_1", "enemy_pack_2", "enemy_pack_3" },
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
        isEnemyPack = profile and profile.isEnemyPack == true or false,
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
    lootPool = "industrial",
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
    lootPool = "chem",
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
    lootPool = "med",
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
    lootPool = "industrial",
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
    lootPool = "industrial",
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

-- Three generic enemy-dropped searchable loot container tiers (Phase 1; faction field reserved for Phase 3)
define("enemy_pack_1", "轻型战利品包", "Light loot pack", 2, 2, { 0.68, 0.78, 0.48 }, {
    isEnemyPack = true,
    looseAmmo = { chance = 85, slots = { 1, 1 }, range = { 15, 30 } },
    usedBattery = { chance = 55, slots = { 1, 1 }, range = { 30, 45 } },
    matSlots = { 1, 2 },
    stdMats = { "mat_metal", "mat_ceramic", "mat_resin", "mat_bioactive" },
    stdRange = { 8, 20 },
    metaChance = 6,
    metaMats = { "mat_metametal", "mat_metaceramic", "arcane_scrap", "container_scrap" },
    metaRange = { 1, 1 },
    lootBagChance = 10,
    lootBags = { "travel_satchel" },
    tarotChance = 2,
    supplyChance = 28,
    supplies = { "bandage", "medkit", "shield_charger", "ammo_pack" },
    indRarities = { 1, 1, 1, 2, 2 },
    minItems = 1,
})
define("enemy_pack_2", "战术战利品背囊", "Tactical loot rucksack", 3, 2, { 0.36, 0.80, 0.88 }, {
    isEnemyPack = true,
    looseAmmo = { chance = 100, slots = { 1, 1 }, range = { 35, 65 } },
    usedBattery = { chance = 80, slots = { 1, 1 }, range = { 55, 85 } },
    matSlots = { 2, 2 },
    stdMats = { "mat_metal", "mat_ceramic", "mat_resin", "mat_bioactive" },
    stdRange = { 18, 38 },
    metaChance = 35,
    metaMats = { "mat_metametal", "mat_metaceramic", "arcane_scrap", "container_scrap" },
    metaRange = { 1, 3 },
    lootBagChance = 14,
    lootBags = { "travel_pack", "travel_satchel" },
    tarotChance = 6,
    primaryChance = 3,
    primaryTier = "military",
    injectorChance = 16,
    injectors = { "healing", "quick_heal", "shield", "haste", "fire", "frost" },
    supplyChance = 34,
    supplies = { "tactical_medkit", "field_surgery_kit", "improved_shield_charger", "improved_ammo_pack", "supply_pack" },
    indRarities = { 2, 2, 3, 3, 3, 4 },
    minItems = 1,
})
define("enemy_pack_3", "首领战备箱", "Boss tactical chest", 4, 2, { 1.00, 0.80, 0.30 }, {
    isEnemyPack = true,
    looseAmmo = { chance = 100, slots = { 1, 2 }, range = { 80, 140 } },
    usedBattery = { chance = 100, slots = { 1, 1 }, range = { 100, 150 } },
    matSlots = { 2, 3 },
    stdMats = { "mat_metal", "mat_ceramic", "mat_resin", "mat_bioactive" },
    stdRange = { 30, 60 },
    metaChance = 85,
    metaMats = { "mat_metametal", "mat_metaceramic", "arcane_scrap", "container_scrap" },
    metaRange = { 3, 6 },
    lootBagChance = 28,
    lootBags = { "loot_case", "travel_pack" },
    tarotChance = 18,
    cardChance = 14,
    vitalChance = 14,
    vitals = { "vital_heart_better", "vital_heart_fullhp", "vital_spell_refresh" },
    redChance = 8,
    primaryChance = 10,
    primaryTier = "classified",
    supplyChance = 30,
    supplies = { "advanced_medkit", "tactical_surgery_kit", "advanced_shield_charger", "advanced_ammo_pack", "advanced_supply_pack" },
    indRarities = { 3, 3, 4, 4, 4, 5, 5 },
    minItems = 2,
})

-- Faction-themed auto-absorb combat supply variants (ammo rig refill & cross-cell shield repair).
M.supplyVariants = {
    default = {
        zh = "散装弹药", en = "Loose ammo", flashZh = "弹", flashEn = "Am",
        icon = "mods/noita_hideout/files/items/loose_ammo.png",
        scrap = { "mat_metal", "mat_bioactive" },
    },
    robot_ammo = {
        zh = "充能弹芯", en = "Power-cell ammo", flashZh = "芯", flashEn = "Cl",
        icon = "mods/noita_hideout/files/items/robot_ammo.png",
        scrap = { "mat_metal", "mat_ceramic" },
    },
    bio_ammo = {
        zh = "烈性体液", en = "Volatile ichor", flashZh = "液", flashEn = "Ic",
        icon = "mods/noita_hideout/files/items/bio_ammo.png",
        scrap = { "mat_bioactive", "mat_resin" },
    },
    mage_ammo = {
        zh = "浓缩魔尘", en = "Arcane dust", flashZh = "尘", flashEn = "Du",
        icon = "mods/noita_hideout/files/items/mage_ammo.png",
        scrap = { "mat_resin", "mat_ceramic" },
    },
    battery_default = {
        zh = "废旧电池", en = "Used battery", flashZh = "盾", flashEn = "Sh",
        icon = "mods/noita_hideout/files/items/used_battery.png",
        scrap = { "mat_ceramic", "mat_metal" },
    },
    robot_battery = {
        zh = "高能电容芯", en = "Capacitor core", flashZh = "盾", flashEn = "Sh",
        icon = "mods/noita_hideout/files/items/robot_battery.png",
        scrap = { "mat_ceramic", "mat_metal" },
    },
    bio_battery = {
        zh = "活性甲壳", en = "Living carapace", flashZh = "甲", flashEn = "Cp",
        icon = "mods/noita_hideout/files/items/bio_battery.png",
        scrap = { "mat_resin", "mat_bioactive" },
    },
    mage_battery = {
        zh = "残余魔晶", en = "Mana crystal", flashZh = "晶", flashEn = "Cr",
        icon = "mods/noita_hideout/files/items/mage_battery.png",
        scrap = { "mat_ceramic", "mat_resin" },
    },
}

function M.supplyVariantInfo(slotType, variant)
    local key = variant
    if not key or not M.supplyVariants[key] then
        key = (slotType == "used_battery") and "battery_default" or "default"
    end
    return M.supplyVariants[key]
end

-- Phase 3 Faction Loot Pool Overrides for enemy_pack_1 / 2 / 3.
M.factions = {
    bio = {
        accent = { 0.42, 0.90, 0.46 },
        titles = {
            enemy_pack_1 = { "生物遗骸", "Creature remains" },
            enemy_pack_2 = { "异兽甲壳囊", "Elite carapace pod" },
            enemy_pack_3 = { "巨兽生机核", "Leviathan bio-core" },
        },
        ammoVariant = "bio_ammo", ammoMult = 1.0,
        batteryVariant = "bio_battery", batteryMult = 1.0,
        stdMats = { "mat_bioactive", "mat_resin" },
        metaMats = { "container_scrap", "arcane_scrap" },
        supplies = { "bandage", "medkit", "tactical_medkit", "field_surgery_kit" },
        injectors = { "healing", "quick_heal", "haste" },
        lootPool = "bio",
        primaryChance = 0,
    },
    hiisi = {
        accent = { 0.80, 0.84, 0.48 },
        titles = {
            enemy_pack_1 = { "席西战备包", "Hiisi field pack" },
            enemy_pack_2 = { "席西突击背囊", "Hiisi assault rucksack" },
            enemy_pack_3 = { "席西首领战备箱", "Hiisi commander chest" },
        },
        ammoVariant = "default", ammoMult = 1.35,
        batteryVariant = "battery_default", batteryMult = 0.85,
        stdMats = { "mat_metal", "mat_bioactive", "mat_resin" },
        metaMats = { "mat_metametal", "arcane_scrap" },
        supplies = { "ammo_pack", "improved_ammo_pack", "bandage", "medkit", "tactical_medkit", "flare_gun", "supply_pack" },
        lootPool = "hiisi",
        primaryBonus = 3,
    },
    robot = {
        accent = { 0.34, 0.82, 1.00 },
        titles = {
            enemy_pack_1 = { "机械残骸", "Automaton salvage" },
            enemy_pack_2 = { "军用机兵核心箱", "Automaton core crate" },
            enemy_pack_3 = { "首领反应堆舱", "Boss reactor vault" },
        },
        ammoVariant = "robot_ammo", ammoMult = 1.0,
        batteryVariant = "robot_battery", batteryMult = 1.35, batteryChanceBonus = 20,
        stdMats = { "mat_metal", "mat_ceramic" },
        metaMats = { "mat_metametal", "mat_metaceramic" },
        supplies = { "shield_charger", "improved_shield_charger", "advanced_shield_charger", "ammo_pack", "improved_ammo_pack" },
        injectors = { "shield", "regen_mana" },
        lootPool = "robot",
    },
    mage = {
        accent = { 0.78, 0.52, 1.00 },
        titles = {
            enemy_pack_1 = { "奥术法囊", "Arcane satchel" },
            enemy_pack_2 = { "秘法典籍匣", "Arcane reliquary" },
            enemy_pack_3 = { "大法师奥术金匣", "Archmage vault chest" },
        },
        ammoVariant = "mage_ammo", ammoMult = 0.90,
        batteryVariant = "mage_battery", batteryMult = 1.10,
        stdMats = { "mat_ceramic", "mat_resin" },
        metaMats = { "arcane_scrap", "container_scrap" },
        metaChanceBonus = 15,
        supplies = { "magic_tube", "shield_charger", "improved_shield_charger", "field_surgery_kit" },
        injectors = { "healing", "regen_mana", "shield", "fire", "frost", "haste" },
        injectorChanceBonus = 14,
        tarotChanceBonus = 8,
        lootPool = "mage",
        primaryChance = 0,
    },
}

function M.displayMeta(kind, faction)
    local def = M.types[kind] or M.types.toolbox
    local f = def.isEnemyPack and faction and M.factions[faction]
    if f and f.titles and f.titles[def.id] then
        return f.titles[def.id][1], f.titles[def.id][2], f.accent or def.accent
    end
    return def.zh, def.en, def.accent
end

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

function M.generate(kind, seedBase, qualityBoost, faction)
    local def = M.types[kind] or M.types.toolbox
    local p = def.profile
    local fOv = (def.isEnemyPack and faction and M.factions[faction]) or nil
    local roll = makeRoller(seedBase)
    local boost = qualityBoost or 0
    local slots = {}

    local stdMats = (fOv and fOv.stdMats) or p.stdMats
    local metaMats = (fOv and fOv.metaMats) or p.metaMats
    local metaChance = (p.metaChance or 0) + ((fOv and fOv.metaChanceBonus) or 0)
    local supplies = (fOv and fOv.supplies) or p.supplies
    local injectors = (fOv and fOv.injectors) or p.injectors
    local injectorChance = (p.injectorChance or 0) + ((fOv and fOv.injectorChanceBonus) or 0)
    local tarotChance = (p.tarotChance or 0) + ((fOv and fOv.tarotChanceBonus) or 0)
    local lootPool = (fOv and fOv.lootPool) or p.lootPool

    -- 0) Rapid auto-absorb combat supplies (faction-themed loose_ammo & used_battery)
    if p.looseAmmo then
        local aChance = math.min(100, p.looseAmmo.chance + ((fOv and fOv.ammoChanceBonus) or 0))
        if roll(1, 100) <= aChance then
            local count = roll(p.looseAmmo.slots[1], p.looseAmmo.slots[2])
            local rawPts = roll(p.looseAmmo.range[1], p.looseAmmo.range[2]) + boost * 10
            local totalPts = math.max(1, math.floor(rawPts * ((fOv and fOv.ammoMult) or 1.0) + 0.5))
            local aVariant = (fOv and fOv.ammoVariant) or "default"
            local left = totalPts
            for si = 1, count do
                if #slots >= def.capacity or left <= 0 then break end
                local amt = (si == count) and left or math.max(1, math.floor(left / (count - si + 1)))
                left = left - amt
                slots[#slots + 1] = {
                    type = "loose_ammo",
                    variant = aVariant ~= "default" and aVariant or nil,
                    amount = amt,
                    remaining = amt,
                    rarity = 1,
                    revealFrames = 9,
                    revealed = false,
                    taken = false,
                }
            end
        end
    end
    if p.usedBattery then
        local bChance = math.min(100, p.usedBattery.chance + ((fOv and fOv.batteryChanceBonus) or 0))
        if roll(1, 100) <= bChance then
            local count = roll(p.usedBattery.slots[1], p.usedBattery.slots[2])
            local cellUnits = (NHShields and NHShields.cell) or 60000
            local bVariant = (fOv and fOv.batteryVariant) or "battery_default"
            local bMult = (fOv and fOv.batteryMult) or 1.0
            for _ = 1, count do
                if #slots >= def.capacity then break end
                local centi = roll(p.usedBattery.range[1], p.usedBattery.range[2]) + boost * 15
                local units = math.max(1, math.floor(centi * bMult * cellUnits / 100 + 0.5))
                slots[#slots + 1] = {
                    type = "used_battery",
                    variant = bVariant ~= "battery_default" and bVariant or nil,
                    amount = units,
                    remaining = units,
                    rarity = 2,
                    revealFrames = 9,
                    revealed = false,
                    taken = false,
                }
            end
        end
    end

    local remainingCap = math.max(0, def.capacity - #slots)
    local minItems = p.minItems or 1
    if def.isEnemyPack and remainingCap <= minItems then
        minItems = math.max(0, remainingCap - 1)
    end
    local maxMats = math.max(0, remainingCap - minItems)
    local matCount = math.min(maxMats, roll(p.matSlots[1], p.matSlots[2]))
    local itemCount = math.max(0, def.capacity - #slots - matCount)
    if not def.isEnemyPack then
        itemCount = math.max(1, def.capacity - matCount)
    end

    -- 1) Material package slots (physical inside container, auto-absorbed into fieldMaterials on reveal!)
    for _ = 1, matCount do
        local isMeta = roll(1, 100) <= math.min(95, metaChance + boost * 15)
        if isMeta and metaMats and #metaMats > 0 then
            local matKey = metaMats[roll(1, #metaMats)]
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
            local matKey = stdMats[roll(1, #stdMats)]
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
    local basePrimary = (fOv and fOv.primaryChance ~= nil) and fOv.primaryChance or (p.primaryChance or 0)
    if basePrimary > 0 and NHPrimaryWeapons and NHPrimaryWeapons.generateLoot then
        local pChance = math.min(20, basePrimary + ((fOv and fOv.primaryBonus) or 0) + (boost > 0 and (p.primaryBoostChance or 0) or 0))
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
        if not item and tarotChance > 0 and roll(1, 100) <= tarotChance and NHTarot and NHCompanions then
            local sp = NHTarot.order[roll(1, #NHTarot.order)]
            item = NHCompanions.withCount({ species = sp, remaining = NHCompanions.cardCapacity(sp) }, 1)
            rarity = 4
        end
        if not item and p.cardChance and roll(1, 100) <= p.cardChance and NHCompanions then
            local sp = NHCompanions.order[roll(1, #NHCompanions.order)]
            item = NHCompanions.withCount({ species = sp, remaining = NHCompanions.cardCapacity(sp) }, 1)
            rarity = 4
        end
        if not item and p.lootBagChance and roll(1, 100) <= p.lootBagChance and p.lootBags and #p.lootBags > 0 then
            local bk = p.lootBags[roll(1, #p.lootBags)]
            item = makeSupplyItem(bk)
            rarity = makeItemRarity(item)
        end
        if not item and injectorChance > 0 and injectors and #injectors > 0 and roll(1, 100) <= injectorChance and NHInjectors then
            local sub = injectors[roll(1, #injectors)]
            local idef = NHInjectors.get(sub)
            if idef then
                item = { kind = "dose", subtype = sub, remaining = NHStore.doseDurability, count = 1, icon = idef.icon }
                rarity = 3
            end
        end
        if not item and p.supplyChance and roll(1, 100) <= p.supplyChance and supplies and #supplies > 0 then
            local sk = supplies[roll(1, #supplies)]
            item = makeSupplyItem(sk)
            rarity = makeItemRarity(item)
        end
        if not item and NHIndustrialGoods then
            local tier = p.indRarities[roll(1, #p.indRarities)]
            tier = math.min(5, tier + (boost > 0 and roll(1, 100) <= 35 and 1 or 0))
            local pool = (NHIndustrialGoods.poolFor and lootPool)
                and NHIndustrialGoods.poolFor(lootPool, tier)
                or NHIndustrialGoods.byRarity[tier]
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

    -- Shuffle slot positions so supplies, materials, and high-value items interleave naturally
    for i = #slots, 2, -1 do
        local j = roll(1, i)
        slots[i], slots[j] = slots[j], slots[i]
    end

    return {
        kind = def.id,
        slots = slots,
        opened = false,
        faction = (type(faction) == "string" and faction ~= "") and faction or nil,
    }
end

function M.validate(s, whole)
    if s.lootContainers == nil then return end
    assert(type(s.lootContainers) == "table", "Invalid loot container records")
    for cid, rec in pairs(s.lootContainers) do
        assert(type(cid) == "string" and cid ~= "" and #cid <= 96, "Invalid loot container ID")
        assert(type(rec) == "table" and M.types[rec.kind] ~= nil and type(rec.slots) == "table", "Invalid loot container record")
        if rec.seq ~= nil then assert(whole(rec.seq), "Invalid loot container sequence") end
        if rec.faction ~= nil then assert(type(rec.faction) == "string" and #rec.faction <= 32, "Invalid loot container faction") end
        for _, slot in ipairs(rec.slots) do
            assert(type(slot) == "table" and (slot.type == "material" or slot.type == "item" or slot.type == "loose_ammo" or slot.type == "used_battery"), "Invalid loot container slot")
            assert(whole(slot.rarity or 1) and (slot.rarity or 1) >= 1 and (slot.rarity or 1) <= 6, "Invalid loot rarity")
            assert(whole(slot.revealFrames or 15) and (slot.revealFrames or 15) >= 1, "Invalid loot reveal duration")
            if slot.variant ~= nil then
                assert(type(slot.variant) == "string" and M.supplyVariants[slot.variant] ~= nil, "Invalid supply slot variant")
            end
            if slot.type == "material" then
                assert(NHMaterials and NHMaterials.types[slot.matKey] ~= nil and whole(slot.amount) and whole(slot.remaining), "Invalid material loot slot")
            elseif slot.type == "loose_ammo" or slot.type == "used_battery" then
                assert(whole(slot.amount) and slot.amount >= 1 and whole(slot.remaining) and slot.remaining <= slot.amount, "Invalid supply loot slot")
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
        local isEnemyPack = EntityHasTag(entity, "nh_enemy_pack") or (M.types[kind] and M.types[kind].isEnemyPack == true)
        local cid = meta and ComponentGetValue2(meta, "value_string")
        if not cid or cid == "" then
            cid = isEnemyPack and ("ep_%s_%d_%d_%d"):format(kind, rx, ry, entity)
                or ("c_%s_%d_%d"):format(kind, rx, ry)
            if meta then ComponentSetValue2(meta, "value_string", cid) end
        end
        local boost = meta and (tonumber(ComponentGetValue2(meta, "value_int")) or 0) or 0
        local fComp = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_ep_faction")
        local faction = fComp and ComponentGetValue2(fComp, "value_string") or nil
        if faction == "" then faction = nil end
        return { entity = entity, cid = cid, kind = kind, x = rx, y = ry, boost = boost, isShip = false, isEnemyPack = isEnemyPack, faction = faction }
    end
    if EntityHasTag(entity, "nh_ship_cache") or EntityHasTag(entity, "nh_ship_safe") then
        local fn = EntityGetFilename and EntityGetFilename(entity) or ""
        local kind = "ship_safe"
        if EntityHasTag(entity, "nh_ship_cache") then kind = "ship_cache"
        elseif fn:find("ship_safe_lv3", 1, true) then kind = "ship_safe_lv3"
        elseif fn:find("ship_safe_lv1", 1, true) then kind = "ship_safe_lv1" end
        local cid = ("ship_%s_%d_%d"):format(kind, rx, ry)
        return { entity = entity, cid = cid, kind = kind, x = rx, y = ry, boost = kind == "ship_safe_lv3" and 1 or 0, isShip = true, isEnemyPack = false }
    end
    return nil
end

local function hashCid(cid)
    local h = 0
    for i = 1, #(cid or "") do
        h = (h * 31 + cid:byte(i)) % 1000003
    end
    return h
end

local function pruneEnemyPackRecords(draft, keepCid)
    if not draft or not draft.lootContainers then return end
    local packs = {}
    for cid, rec in pairs(draft.lootContainers) do
        local def = rec and M.types[rec.kind]
        if def and def.isEnemyPack then
            packs[#packs + 1] = { cid = cid, seq = rec.seq or 0 }
        end
    end
    local maxKeep = M.MAX_ENEMY_PACK_RECORDS or 32
    if #packs <= maxKeep then return end
    table.sort(packs, function(a, b) return a.seq < b.seq end)
    local excess = #packs - maxKeep
    for _, p in ipairs(packs) do
        if excess <= 0 then break end
        if p.cid ~= keepCid then
            draft.lootContainers[p.cid] = nil
            excess = excess - 1
        end
    end
end

local function finalizeIfEmptied(draft, info, rec)
    local emptied = M.isEmptied(rec)
    if emptied and info and (info.isEnemyPack or (rec and M.types[rec.kind] and M.types[rec.kind].isEnemyPack)) then
        if draft and draft.lootContainers then
            draft.lootContainers[info.cid] = nil
        end
    end
    return emptied
end

function M.ensureRecord(draft, info)
    draft.lootContainers = draft.lootContainers or {}
    local rec = draft.lootContainers[info.cid]
    if rec then return rec, false end
    local seed = (draft.profile or 1) * 9973 + (draft.runSerial or 1) * 131071
    if info.isEnemyPack then
        seed = seed + hashCid(info.cid) * 7919 + (info.boost or 0) * 104729
    else
        seed = seed + info.x * 7919 + info.y * 104729
    end
    rec = M.generate(info.kind, seed, info.boost, info.faction)
    if info.isEnemyPack then
        rec.seq = (draft.revision or 0) + 1
    end
    draft.lootContainers[info.cid] = rec
    if info.isEnemyPack then
        pruneEnemyPackRecords(draft, info.cid)
    end
    return rec, true
end

-- Scans near the player for the closest searchable DMZ loot container or airship fixture.
-- Also reports `nearbyCount` so UI can indicate chained nearby enemy packs.
function M.observe(state, player)
    if not state or not player or player == 0 then return nil end
    local px, py = EntityGetTransform(player)
    local bestInfo, bestDist
    local nearbyCount = 0
    local seen = {}
    local function consider(list)
        for _, id in ipairs(list or {}) do
            if not seen[id] and EntityGetIsAlive(id) and EntityGetRootEntity(id) == id and not EntityHasTag(id, "nh_loot_emptied") then
                seen[id] = true
                local ix, iy = EntityGetTransform(id)
                local d2 = (ix - px)^2 + (iy - py)^2
                if d2 <= M.proximity * M.proximity then
                    local info = M.entityInfo(id)
                    if info then
                        local existing = state.lootContainers and state.lootContainers[info.cid]
                        if not existing or not M.isEmptied(existing) then
                            nearbyCount = nearbyCount + 1
                            if not bestDist or d2 < bestDist then
                                bestInfo, bestDist = info, d2
                            end
                        end
                    end
                end
            end
        end
    end
    consider(EntityGetInRadiusWithTag(px, py, M.proximity, "nh_loot_container"))
    consider(EntityGetInRadiusWithTag(px, py, M.proximity, "nh_ship_cache"))
    consider(EntityGetInRadiusWithTag(px, py, M.proximity, "nh_ship_safe"))
    if bestInfo then bestInfo.nearbyCount = nearbyCount end
    return bestInfo
end

function M.syncEntityVisual(entity, rec, isShip, forceEmptied)
    if not entity or entity == 0 or not EntityGetIsAlive(entity) then return end
    if not forceEmptied and not M.isEmptied(rec) then return end
    if EntityAddTag then EntityAddTag(entity, "nh_loot_emptied") end
    local sprite = EntityGetFirstComponentIncludingDisabled(entity, "SpriteComponent")
    if sprite then
        ComponentSetValue2(sprite, "rect_animation", "open")
        ComponentSetValue2(sprite, "next_rect_animation", "open")
        if EntityRefreshSprite then EntityRefreshSprite(entity, sprite) end
    end
    if EntityHasTag and EntityHasTag(entity, "nh_enemy_pack") then
        if EntityGetFirstComponentIncludingDisabled and EntityAddComponent2 then
            local life = EntityGetFirstComponentIncludingDisabled(entity, "LifetimeComponent")
            if not life then
                EntityAddComponent2(entity, "LifetimeComponent", { lifetime = 180, fade_sprites = true })
            end
        end
    end
    if isShip then
        local ok, airship = pcall(dofile_once, "mods/noita_hideout/files/storm/sites/airship.lua")
        if ok and airship and airship.markClaimed then
            airship.markClaimed(entity)
        end
    end
end

local function absorbLooseAmmo(draft, slot)
    local row = draft and draft.gearRig
    local def = row and row.item and NHFirearms and NHFirearms.rigs[row.item.kind]
    if not def then return 0, slot.remaining end
    local cur = row.item.reserve or 0
    local space = math.max(0, (def.capacity or 0) - cur)
    local accepted = math.min(slot.remaining, space)
    if accepted > 0 then
        row.item.reserve = cur + accepted
        row.epoch = (draft.revision or 0) + 1
        slot.remaining = slot.remaining - accepted
        slot.taken = slot.remaining <= 0
    end
    return accepted, slot.remaining
end

local function scrapLooseAmmo(draft, slot)
    local orig = slot.remaining or 0
    local vInfo = M.supplyVariantInfo("loose_ammo", slot.variant)
    local m1, m2 = vInfo.scrap[1] or "mat_metal", vInfo.scrap[2] or "mat_bioactive"
    if orig <= 0 then slot.taken = true; return 0, 0, 0, m1, m2 end
    local need1 = math.max(1, math.floor(orig / 10))
    local need2 = math.max(1, math.floor(orig / 12))
    local acc1, acc2 = 0, 0
    if NHMaterials and NHMaterials.addField then
        acc1 = NHMaterials.addField(draft, m1, need1)
        acc2 = NHMaterials.addField(draft, m2, need2)
    end
    slot.remaining = 0
    slot.taken = true
    return orig, acc1, acc2, m1, m2
end

local function absorbUsedBattery(draft, slot)
    local row = draft and draft.gearShield
    local def = row and row.item and NHShields and NHShields.types[row.item.kind]
    if not def then return 0, slot.remaining, nil end
    local cell = NHShields.cell or 60000
    local maxCharge = def.cells * cell
    local before = math.max(0, math.min(maxCharge, row.item.charge or 0))
    local space = math.max(0, maxCharge - before)
    local accepted = math.min(slot.remaining, space)
    if accepted <= 0 then return 0, slot.remaining, nil end
    local after = before + accepted
    row.item.charge = after
    row.item.repair = 0
    row.epoch = (draft.revision or 0) + 1
    slot.remaining = slot.remaining - accepted
    slot.taken = slot.remaining <= 0
    local crossedCell = (math.floor(after / cell) > math.floor(before / cell)) or (before == 0 and after > 0)
    return accepted, slot.remaining, {
        before = before,
        after = after,
        maxCharge = maxCharge,
        crossedCell = crossedCell,
        full = after >= maxCharge,
    }
end

local function scrapUsedBattery(draft, slot)
    local orig = slot.remaining or 0
    local vInfo = M.supplyVariantInfo("used_battery", slot.variant)
    local m1, m2 = vInfo.scrap[1] or "mat_ceramic", vInfo.scrap[2] or "mat_metal"
    if orig <= 0 then slot.taken = true; return 0, 0, 0, m1, m2 end
    local cell = (NHShields and NHShields.cell) or 60000
    local need1 = math.max(1, math.floor(orig / (cell * 0.25) + 0.5))
    local need2 = math.max(1, math.floor(orig / (cell * 0.35) + 0.5))
    local acc1, acc2 = 0, 0
    if NHMaterials and NHMaterials.addField then
        acc1 = NHMaterials.addField(draft, m1, need1)
        acc2 = NHMaterials.addField(draft, m2, need2)
    end
    slot.remaining = 0
    slot.taken = true
    return orig, acc1, acc2, m1, m2
end

-- Commits revealing slot `slotIndex` of container `cid`.
-- Material, loose_ammo, and used_battery slots auto-absorb on reveal!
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
            emptied = finalizeIfEmptied(draft, info, rec),
        }
    elseif slot.type == "loose_ammo" then
        local accepted, overflow = absorbLooseAmmo(draft, slot)
        return true, {
            kind = "loose_ammo",
            variant = slot.variant,
            accepted = accepted,
            overflow = overflow,
            hasRig = draft.gearRig ~= nil,
            rarity = slot.rarity,
            emptied = finalizeIfEmptied(draft, info, rec),
        }
    elseif slot.type == "used_battery" then
        local accepted, overflow, sh = absorbUsedBattery(draft, slot)
        return true, {
            kind = "used_battery",
            variant = slot.variant,
            accepted = accepted,
            overflow = overflow,
            hasShield = draft.gearShield ~= nil,
            shield = sh,
            rarity = slot.rarity,
            emptied = finalizeIfEmptied(draft, info, rec),
        }
    end
    return true, {
        kind = "item",
        item = slot.item,
        rarity = slot.rarity,
        emptied = finalizeIfEmptied(draft, info, rec),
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
    if preferredDest == "safe" or preferredDest == "backpack" or preferredDest == "rig" then
        targets = { preferredDest }
    else
        targets = NHBackpacks and NHBackpacks.capacity(draft) > 0 and { "backpack", "safe" } or { "safe" }
        if NHRigPockets and NHRigPockets.accepts(item.kind)
            and not (NHVitalPickups and NHVitalPickups.types[item.kind])
            and not (NHLootBags and NHLootBags.types[item.kind]) then
            table.insert(targets, 1, "rig")
        end
    end
    for _, dest in ipairs(targets) do
        local blocked = (dest == "backpack" and NHBackpacks and NHBackpacks.types[item.kind])
            or (dest == "rig" and not (NHRigPockets and NHRigPockets.accepts(item.kind)))
        if not blocked then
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
        return true, { kind = "material", matKey = slot.matKey, accepted = accepted, overflow = overflow, emptied = finalizeIfEmptied(draft, info, rec) }
    elseif slot.type == "loose_ammo" then
        local accepted, overflow = absorbLooseAmmo(draft, slot)
        if accepted > 0 then
            return true, { kind = "loose_ammo", variant = slot.variant, accepted = accepted, overflow = overflow, emptied = finalizeIfEmptied(draft, info, rec) }
        end
        local scrapped, acc1, acc2, m1, m2 = scrapLooseAmmo(draft, slot)
        return true, { kind = "loose_ammo_scrap", variant = slot.variant, scrapped = scrapped, metal = acc1, bio = acc2, mat1 = m1, qty1 = acc1, mat2 = m2, qty2 = acc2, emptied = finalizeIfEmptied(draft, info, rec) }
    elseif slot.type == "used_battery" then
        local accepted, overflow, sh = absorbUsedBattery(draft, slot)
        if accepted > 0 then
            return true, { kind = "used_battery", variant = slot.variant, accepted = accepted, overflow = overflow, shield = sh, emptied = finalizeIfEmptied(draft, info, rec) }
        end
        local scrapped, acc1, acc2, m1, m2 = scrapUsedBattery(draft, slot)
        return true, { kind = "used_battery_scrap", variant = slot.variant, scrapped = scrapped, ceramic = acc1, metal = acc2, mat1 = m1, qty1 = acc1, mat2 = m2, qty2 = acc2, emptied = finalizeIfEmptied(draft, info, rec) }
    end
    local ok, destOrErr, destSlot = storeLootItem(draft, slot.item, preferredDest, preferredSlot)
    if not ok then return false, destOrErr end
    slot.taken = true
    return true, { kind = "item", dest = destOrErr, slot = destSlot, emptied = finalizeIfEmptied(draft, info, rec) }
end

function M.lootAll(draft, info)
    local rec = draft.lootContainers and draft.lootContainers[info.cid]
    if not rec then return false, "Slot unavailable." end
    local movedItems, matTotals = 0, {}
    local shieldEv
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
            elseif slot.type == "loose_ammo" then
                local accepted = absorbLooseAmmo(draft, slot)
                if accepted > 0 then
                    movedItems = movedItems + 1
                end
                if not slot.taken and slot.remaining > 0 then
                    local _, acc1, acc2, m1, m2 = scrapLooseAmmo(draft, slot)
                    if acc1 > 0 then matTotals[m1] = (matTotals[m1] or 0) + acc1 end
                    if acc2 > 0 then matTotals[m2] = (matTotals[m2] or 0) + acc2 end
                    movedItems = movedItems + 1
                end
            elseif slot.type == "used_battery" then
                local accepted, _, sh = absorbUsedBattery(draft, slot)
                if accepted > 0 then
                    movedItems = movedItems + 1
                    if sh then shieldEv = sh end
                end
                if not slot.taken and slot.remaining > 0 then
                    local _, acc1, acc2, m1, m2 = scrapUsedBattery(draft, slot)
                    if acc1 > 0 then matTotals[m1] = (matTotals[m1] or 0) + acc1 end
                    if acc2 > 0 then matTotals[m2] = (matTotals[m2] or 0) + acc2 end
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
    return true, movedItems, matTotals, finalizeIfEmptied(draft, info, rec), shieldEv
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

-- Advances MW4 reveal animation by 1 frame (2.5x faster when Field Perception injector is active!)
-- Returns `readySlotIndex` when the active slot finishes revealing, plus live UI progress info.
function M.tickScan(rec, cid, player)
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
    local perception = player and player ~= 0 and EntityGetAllChildren
        and #(EntityGetAllChildren(player, "noita_hideout_stimulant_frost") or {}) > 0
    scanState.elapsed = scanState.elapsed + (perception and 2.5 or 1)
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
        boosted = perception == true,
    }
end

-- Returns nearby unsearched containers & storm crates when Field Perception injector is active.
function M.nearbyUnsearched(state, player, radius)
    if not player or player == 0 or not EntityGetInRadiusWithTag then return nil end
    if not EntityGetAllChildren or #(EntityGetAllChildren(player, "noita_hideout_stimulant_frost") or {}) == 0 then
        return nil
    end
    local px, py = EntityGetTransform(player)
    if not px then return nil end
    radius = radius or 420
    local found, seen = {}, {}
    local function scanTag(tag, isSupply)
        for _, eid in ipairs(EntityGetInRadiusWithTag(px, py, radius, tag) or {}) do
            if not seen[eid] and EntityGetIsAlive(eid) then
                seen[eid] = true
                local ex, ey = EntityGetTransform(eid)
                local dx, dy = ex - px, ey - py
                local dist = math.floor(math.sqrt(dx * dx + dy * dy) + 0.5)
                if dist >= 34 then
                    local info = M.entityInfo(eid)
                    local cid = info and info.cid
                    local rec = cid and state and state.lootContainers and state.lootContainers[cid]
                    local hasLeft = (not rec) or (M.nextUnrevealed(rec) ~= nil)
                    if not hasLeft and rec then
                        for _, sl in ipairs(rec.slots or {}) do
                            if not sl.taken then hasLeft = true; break end
                        end
                    end
                    if hasLeft then
                        found[#found + 1] = { x = ex, y = ey, dx = dx, dy = dy, dist = dist, supply = isSupply }
                    end
                end
            end
        end
    end
    scanTag("nh_loot_container", false)
    scanTag("nh_supply_container", true)
    if #found == 0 then return nil end
    table.sort(found, function(a, b) return a.dist < b.dist end)
    while #found > 5 do table.remove(found) end
    return found
end

return M
