-- Comprehensive spec for Phase 3 Faction-Differentiated Loot Pools:
--   1) Official GenomeDataComponent herd_id + tag/filename classification (spiders/longleg/lukki -> bio, etc.)
--   2) Zero cross-faction immersion leaks (spiders NEVER drop gears/capacitors/rifles; robots NEVER drop bio trophies/bandages)
--   3) Faction-themed auto-absorb supply variants (bio_ammo/bio_battery, mage_ammo/mage_battery, robot_ammo/robot_battery)
--      + faction-accurate overflow scrap material yields
--   4) 14 new bio/arcane valuables (zero-arbitrage, pool isolation, XML+PNG on disk)
--   5) 20 multi-variant faction ground container entities (XML + sprite XML + 2-frame PNG on disk)
--   6) UI Loot category rename ("战利品" / "Loot") & faction container titles

local root = "mods/noita_hideout/files/"
local function exists(path)
    local f = io.open(path, "rb")
    if not f then return false end
    local sz = f:seek("end")
    f:close()
    return sz and sz > 0
end

local modules = {}
function dofile_once(p)
    if not modules[p] then modules[p] = dofile(p) end
    return modules[p]
end
function GameGetFrameNum() return 500 end
function ModSettingGet() return nil end
function GlobalsGetValue() return "" end
function GlobalsSetValue() end

NHMaterials = dofile_once(root .. "materials_catalog.lua")
NHIndustrialGoods = dofile_once(root .. "industrial_goods.lua")
NHBackpacks = dofile_once(root .. "backpacks.lua")
NHShields = dofile_once(root .. "shields.lua")
NHFirearms = dofile_once(root .. "firearms.lua")
NHLootBags = dofile_once(root .. "loot_bags.lua")
NHMedkits = dofile_once(root .. "medkits.lua")
NHSurgeryKits = dofile_once(root .. "surgery_kits.lua")
NHGuns = dofile_once(root .. "guns.lua")
NHInjectors = dofile_once(root .. "injectors.lua")
NHPrimaryWeapons = dofile_once(root .. "primary_weapons.lua")
NHLootContainers = dofile_once(root .. "loot_containers.lua")
NHStore = { doseDurability = 3, maxResourceAmount = 999999, mergeStack = function() end }
local drops = dofile_once(root .. "enemy_drops.lua")

-- 1) Verify all 20 ground container visuals, 6 supply variant icons, and 14 new bio/arcane valuables exist on disk!
for _, id in ipairs({
    "enemy_pack_1", "enemy_pack_2", "enemy_pack_3",
    "ep_hiisi_1b", "ep_hiisi_2b",
    "ep_bio_1a", "ep_bio_1b", "ep_bio_2a", "ep_bio_2b", "ep_bio_3",
    "ep_robot_1a", "ep_robot_1b", "ep_robot_2a", "ep_robot_2b", "ep_robot_3",
    "ep_mage_1a", "ep_mage_1b", "ep_mage_2a", "ep_mage_2b", "ep_mage_3",
}) do
    assert(exists(root .. "loot_containers/" .. id .. ".xml"), "Missing XML: " .. id)
    assert(exists(root .. "loot_containers/" .. id .. "_sprite.xml"), "Missing sprite XML: " .. id)
    assert(exists(root .. "loot_containers/" .. id .. ".png"), "Missing PNG: " .. id)
end
for _, icon in ipairs({
    "loose_ammo.png", "used_battery.png",
    "bio_ammo.png", "bio_battery.png",
    "mage_ammo.png", "mage_battery.png",
    "robot_ammo.png", "robot_battery.png",
}) do
    assert(exists(root .. "items/" .. icon), "Missing supply icon: " .. icon)
end
assert(#NHIndustrialGoods.order == 32, "Expected 32 total valuables (18 industrial + 8 bio + 6 arcane)")
for _, id in ipairs(NHIndustrialGoods.order) do
    local def = NHIndustrialGoods.types[id]
    assert(exists(def.file), "Missing valuable XML: " .. def.file)
    assert(exists(def.icon), "Missing valuable PNG: " .. def.icon)
    local dismantleVal = 0
    for mk, qty in pairs(def.dismantle) do
        dismantleVal = dismantleVal + NHMaterials.types[mk].sellPrice * qty
    end
    assert(dismantleVal > 0 and dismantleVal <= def.sellPrice, "Zero-arbitrage failed on " .. id)
end
print("1. All 20 faction containers, 8 supply icons, and 32 valuables verified on disk with zero arbitrage.")

-- 2) Verify GenomeDataComponent herd_id + fallback faction detection & multi-variant entity selection
do
    local mockHerd, mockTags, mockFile = nil, {}, ""
    function HerdIdToString(id) return id end
    function EntityHasTag(_, t) return mockTags[t] == true end
    function EntityGetFilename() return mockFile end
    function EntityGetFirstComponentIncludingDisabled(_, kind)
        if kind == "GenomeDataComponent" and mockHerd then return { herd_id = mockHerd } end
    end
    function ComponentGetValue2(c, f) return c[f] end

    -- Spiders (Hamis = longleg.xml, Lukki = lukki.xml) via herd_id = "spider" AND filename fallback!
    mockHerd, mockTags, mockFile = "spider", {}, "data/entities/animals/longleg.xml"
    assert(drops.detectFaction(1) == "bio")
    mockHerd, mockTags, mockFile = nil, {}, "data/entities/animals/lukki/lukki_longleg.xml"
    assert(drops.detectFaction(1) == "bio")
    mockHerd, mockTags, mockFile = "slimes", {}, "data/entities/animals/acidshooter.xml"
    assert(drops.detectFaction(1) == "bio")
    mockHerd, mockTags, mockFile = "orcs", {}, "data/entities/animals/scavenger_smg.xml"
    assert(drops.detectFaction(1) == "hiisi")
    mockHerd, mockTags, mockFile = "robot", { robot = true }, "data/entities/animals/roboguard.xml"
    assert(drops.detectFaction(1) == "robot")
    mockHerd, mockTags, mockFile = "mage", {}, "data/entities/animals/wizard_poly.xml"
    assert(drops.detectFaction(1) == "mage")
    mockHerd, mockTags, mockFile = "ghost", {}, "data/entities/animals/phantom_a.xml"
    assert(drops.detectFaction(1) == "mage")
    mockHerd, mockTags, mockFile = "boss_dragon", {}, "data/entities/animals/boss_dragon.xml"
    assert(drops.detectFaction(1) == "bio")
    mockHerd, mockTags, mockFile = nil, { robot = true }, "data/entities/animals/boss_robot/boss_robot.xml"
    assert(drops.detectFaction(1) == "robot")

    -- Verify A/B multi-variant selection rotates cleanly
    assert(drops.packEntityFile("enemy_pack_1", "bio", 0):find("ep_bio_1a.xml", 1, true))
    assert(drops.packEntityFile("enemy_pack_1", "bio", 1):find("ep_bio_1b.xml", 1, true))
    assert(drops.packEntityFile("enemy_pack_2", "robot", 0):find("ep_robot_2a.xml", 1, true))
    assert(drops.packEntityFile("enemy_pack_2", "robot", 1):find("ep_robot_2b.xml", 1, true))
    assert(drops.packEntityFile("enemy_pack_3", "mage", 0):find("ep_mage_3.xml", 1, true))
    assert(drops.packEntityFile("enemy_pack_3", "bio", 0):find("ep_bio_3.xml", 1, true))
    assert(drops.packEntityFile("enemy_pack_1", "hiisi", 1):find("ep_hiisi_1b.xml", 1, true))
end
print("2. HerdIdToString faction classification and 20-variant ground container routing passed.")

-- 3) Stress-test faction pool purity across 60 rolls per faction x tier!
do
    local function whole(v) return type(v) == "number" and v >= 0 and math.floor(v) == v end
    local forbiddenBio = { ind_gears = true, ind_ceramic_tube = true, ind_capacitor_bank = true, ind_hydraulic_pump = true, ind_gyroscope = true, ind_data_disc = true, ammo_pack = true, shield_charger = true }
    local forbiddenRobot = { bio_chitin = true, bio_venom_sac = true, bio_silk_gland = true, bandage = true, medkit = true, tactical_medkit = true }
    local forbiddenMage = { ind_gears = true, ind_hydraulic_pump = true, bio_chitin = true, bio_silk_gland = true }

    local bioAmmoCount, bioBatCount, bioTrophyCount = 0, 0, 0
    local robotBatTotal, hiisiAmmoTotal = 0, 0
    local mageArcaneCount = 0

    for seed = 1, 60 do
        for _, tier in ipairs({ "enemy_pack_1", "enemy_pack_2", "enemy_pack_3" }) do
            -- BIO
            local bRec = NHLootContainers.generate(tier, seed * 131 + 1, 0, "bio")
            NHLootContainers.validate({ lootContainers = { ep_b = bRec } }, whole)
            for _, sl in ipairs(bRec.slots) do
                if sl.type == "loose_ammo" then
                    assert(sl.variant == "bio_ammo", "Bio ammo must use bio_ammo variant (Volatile ichor)")
                    bioAmmoCount = bioAmmoCount + 1
                elseif sl.type == "used_battery" then
                    assert(sl.variant == "bio_battery", "Bio shield must use bio_battery variant (Living carapace)")
                    bioBatCount = bioBatCount + 1
                elseif sl.type == "material" then
                    assert(sl.matKey == "mat_bioactive" or sl.matKey == "mat_resin" or sl.matKey == "container_scrap" or sl.matKey == "arcane_scrap",
                        "Bio pack must never drop metal/ceramic: got " .. tostring(sl.matKey))
                elseif sl.type == "item" then
                    assert(not forbiddenBio[sl.item.kind], "Bio pack dropped forbidden tech item: " .. tostring(sl.item.kind))
                    assert(not NHPrimaryWeapons.chassis[sl.item.kind], "Bio pack must never drop crafted rifle")
                    if sl.item.kind:sub(1, 4) == "bio_" then bioTrophyCount = bioTrophyCount + 1 end
                end
            end

            -- ROBOT
            local rRec = NHLootContainers.generate(tier, seed * 131 + 2, 0, "robot")
            NHLootContainers.validate({ lootContainers = { ep_r = rRec } }, whole)
            for _, sl in ipairs(rRec.slots) do
                if sl.type == "loose_ammo" then assert(sl.variant == "robot_ammo") end
                if sl.type == "used_battery" then
                    assert(sl.variant == "robot_battery")
                    robotBatTotal = robotBatTotal + sl.amount
                end
                if sl.type == "material" then
                    assert(sl.matKey == "mat_metal" or sl.matKey == "mat_ceramic" or sl.matKey == "mat_metametal" or sl.matKey == "mat_metaceramic")
                end
                if sl.type == "item" then
                    assert(not forbiddenRobot[sl.item.kind], "Robot pack dropped forbidden bio/med item: " .. tostring(sl.item.kind))
                end
            end

            -- MAGE
            local mRec = NHLootContainers.generate(tier, seed * 131 + 3, 0, "mage")
            NHLootContainers.validate({ lootContainers = { ep_m = mRec } }, whole)
            for _, sl in ipairs(mRec.slots) do
                if sl.type == "loose_ammo" then assert(sl.variant == "mage_ammo") end
                if sl.type == "used_battery" then assert(sl.variant == "mage_battery") end
                if sl.type == "material" then
                    assert(sl.matKey == "mat_ceramic" or sl.matKey == "mat_resin" or sl.matKey == "arcane_scrap" or sl.matKey == "container_scrap")
                end
                if sl.type == "item" then
                    assert(not forbiddenMage[sl.item.kind], "Mage pack dropped forbidden item: " .. tostring(sl.item.kind))
                    assert(not NHPrimaryWeapons.chassis[sl.item.kind], "Mage pack must never drop crafted rifle")
                    if sl.item.kind:sub(1, 4) == "arc_" or sl.item.kind == "ind_dark_relic_shard" or sl.item.kind == "ind_alchemical_astrolabe" then
                        mageArcaneCount = mageArcaneCount + 1
                    end
                end
            end

            -- HIISI
            local hRec = NHLootContainers.generate(tier, seed * 131 + 4, 0, "hiisi")
            NHLootContainers.validate({ lootContainers = { ep_h = hRec } }, whole)
            for _, sl in ipairs(hRec.slots) do
                if sl.type == "loose_ammo" then
                    assert(sl.variant == nil, "Hiisi uses default loose ammo")
                    hiisiAmmoTotal = hiisiAmmoTotal + sl.amount
                end
                if sl.type == "item" then
                    assert(sl.item.kind:sub(1, 4) ~= "bio_" and sl.item.kind:sub(1, 4) ~= "arc_",
                        "Hiisi pack should not drop bio/arcane exclusive trophies: " .. tostring(sl.item.kind))
                end
            end
        end
    end
    assert(bioAmmoCount > 100 and bioBatCount > 100 and bioTrophyCount > 30, "Bio packs must yield Volatile Ichor, Living Carapace & bio trophies")
    assert(mageArcaneCount > 25, "Mage packs must yield arcane trophies")
    assert(hiisiAmmoTotal > 0 and robotBatTotal > 0)
end
print("3. 720-roll 4-faction pool purity audit (zero immersion leaks) passed.")

-- 4) Verify bio_ammo (烈性体液) & bio_battery (活性甲壳) auto-absorb + faction-specific overflow scrap yields!
do
    local C = NHShields.cell
    local draft = {
        profile = 1, runSerial = 2, revision = 5, nextItemId = 10,
        safe = {}, backpack = {}, safeCapacity = 6,
        gearBackpack = { id = 1, item = { kind = "backpack_2" } },
        gearRig = { id = 2, epoch = 1, item = { kind = "ammo_rig", reserve = 240 } }, -- FULL
        gearShield = { id = 3, epoch = 1, item = { kind = "shield_basic", charge = 2 * C, repair = 0 } }, -- FULL
        fieldMaterials = {},
        lootContainers = {
            ep_bio_scrap = {
                kind = "enemy_pack_1", opened = true, faction = "bio", seq = 1,
                slots = {
                    { type = "loose_ammo", variant = "bio_ammo", amount = 24, remaining = 24, rarity = 1, revealFrames = 9, revealed = true, taken = false },
                    { type = "used_battery", variant = "bio_battery", amount = math.floor(0.45 * C), remaining = math.floor(0.45 * C), rarity = 2, revealFrames = 9, revealed = true, taken = false },
                },
            },
        },
    }
    local info = { entity = 1, cid = "ep_bio_scrap", kind = "enemy_pack_1", isEnemyPack = true, faction = "bio" }
    local ok1, r1 = NHLootContainers.takeSlot(draft, info, 1)
    assert(ok1 and r1.kind == "loose_ammo_scrap" and r1.variant == "bio_ammo" and r1.mat1 == "mat_bioactive" and r1.mat2 == "mat_resin")
    assert((draft.fieldMaterials.mat_bioactive or 0) >= 2 and (draft.fieldMaterials.mat_resin or 0) >= 2)
    assert((draft.fieldMaterials.mat_metal or 0) == 0, "Scrapping Volatile Ichor must NEVER yield metal!")

    local ok2, r2 = NHLootContainers.takeSlot(draft, info, 2)
    assert(ok2 and r2.kind == "used_battery_scrap" and r2.variant == "bio_battery" and r2.mat1 == "mat_resin" and r2.mat2 == "mat_bioactive" and r2.emptied)
    assert((draft.fieldMaterials.mat_ceramic or 0) == 0 and (draft.fieldMaterials.mat_metal or 0) == 0, "Scrapping Living Carapace must NEVER yield ceramic/metal!")
    assert(draft.lootContainers.ep_bio_scrap == nil)

    -- Verify displayMeta localized titles
    local bZh, bEn = NHLootContainers.displayMeta("enemy_pack_1", "bio")
    assert(bZh == "生物遗骸" and bEn == "Creature remains")
    local mZh = NHLootContainers.displayMeta("enemy_pack_3", "mage")
    assert(mZh == "大法师奥术金匣")
    local rZh = NHLootContainers.displayMeta("enemy_pack_2", "robot")
    assert(rZh == "军用机兵核心箱")
end
print("4. Faction supply variants (bio_ammo/bio_battery scrap -> bio/resin) and localized displayMeta passed.")
print("ALL FACTION LOOT POOL SPECS PASSED!")
