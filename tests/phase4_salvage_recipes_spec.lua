-- Phase 4 Spec: Attribute-based 8-material Wand Salvage, Dual-track Empty Bottle/Pouch
-- Salvage (immediate ceramic/resin + 10-step Alchemical Matrix progress), and Workshop
-- Mixed 4+4 Material Recipe Migration.
local settings, flags, globals = {}, {}, {}
local frame = 100

function ModSettingGet(k) return settings[k] end
function ModSettingSet(k, v) settings[k] = v end
function HasFlagPersistent(k) return flags[k] == true end
function AddFlagPersistent(k) flags[k] = true end
function GlobalsGetValue(k, d) return globals[k] or d end
function GlobalsSetValue(k, v) globals[k] = v end
function GameGetFrameNum() return frame end
function SessionNumbersGetValue() return "0" end
function ModIsEnabled() return false end
function GameHasFlagRun() return false end
function GameTextGet() return "English" end
function GameTextGetTranslatedOrNot(k) return k end
function CellFactory_GetType(name)
    if name == "water" then return 1 end
    if name == "slime" then return 2 end
    if name == "midas" then return 3 end
    return -1
end
function CellFactory_GetAllLiquids() return { "water", "slime", "midas" } end
function CellFactory_GetAllSands() return { "sand", "gunpowder" } end
function MagicNumbersGetValue() return "25" end
function ModDoesFileExist() return false end
function ModTextFileGetContent() return nil end

local root = "mods/noita_hideout/files/"
dofile(root .. "potion.lua")
NHSpellCompat = {
    ready = function() return true end,
    present = function(id) return id ~= "MISSING_MOD_SPELL" end,
    inspect = function() return nil end,
}
dofile(root .. "store.lua")

local function freshState()
    settings, flags, globals = {}, {}, {}
    local s = assert(NHStore.load())
    s.runSerial = 1
    s.levels.salvage = 1
    s.levels.medical = 1
    s.levels.grenade = 1
    s.levels.injector = 1
    s.levels.farmland = 1
    assert(NHStore.commit(s))
    return assert(NHStore.load())
end

local function makeWand(opts)
    opts = opts or {}
    return {
        kind = "wand",
        name = opts.name or "$item_wand",
        template = opts.template or "data/entities/items/wand_level_03.xml",
        ability = {
            mana_max = opts.mana_max or 300,
            mana_charge_speed = opts.mana_charge_speed or 100,
        },
        gun_config = {
            shuffle_deck_when_empty = opts.shuffle == nil and true or opts.shuffle,
            actions_per_round = opts.apr or 1,
            deck_capacity = opts.capacity or 6,
            reload_time = opts.reload_time or 40,
        },
        gunaction_config = {
            fire_rate_wait = opts.cast_delay or 12,
            spread_degrees = opts.spread or 2,
            speed_multiplier = opts.speed_mult or 1.0,
        },
        cards = opts.cards or {},
    }
end

-- === 1. Attribute-Based 8-Material Wand Salvage ===
do
    -- 1a. Starter wands locked to low standard-only floor (anti-restart farming)
    for _, starter in ipairs({
        makeWand({ template = "data/entities/items/starting_wand.xml", mana_max = 1000, capacity = 20, shuffle = false }),
        makeWand({ template = "data/entities/items/starting_bomb_wand_rng.xml", mana_max = 1000 }),
        makeWand({ template = "data/entities/items/wand_level_01.xml", name = "default_gun", mana_max = 999 }),
        makeWand({ template = "data/entities/items/wand_level_01.xml", name = "bomb_wand", mana_max = 999 }),
    }) do
        assert(NHWandSalvage.isStarterWand(starter), "Must recognize starter wand")
        local y = assert(NHStore.wandSalvageYields(starter))
        assert(y.mat_metal == 2 and y.mat_ceramic == 2 and y.mat_resin == 1 and y.mat_bioactive == 1)
        assert(not y.mat_metametal and not y.mat_metaceramic and not y.arcane_scrap and not y.container_scrap,
            "Starter wands must NEVER yield metamaterials")
    end

    -- 1b. Slow-reload free-multicast suppression (reload >= 60 caps effective apr at 2 & blocks multicast metametal)
    local slowFree = makeWand({ mana_max = 500, mana_charge_speed = 200, reload_time = 70, apr = 8, cast_delay = 20 })
    local fastTrue = makeWand({ mana_max = 500, mana_charge_speed = 200, reload_time = 25, apr = 4, cast_delay = 6 })
    local ySlow = assert(NHStore.wandSalvageYields(slowFree))
    local yFast = assert(NHStore.wandSalvageYields(fastTrue))
    assert(yFast.mat_metal > ySlow.mat_metal, "True fast multicast must yield more Metal than slow-reload free multicast")
    assert((ySlow.mat_metametal or 0) == 0, "Slow-reload free multicast must not grant Metametal")
    assert((yFast.mat_metametal or 0) >= 2, "Mid-tier fast true-multicast wand must yield Metametal")

    -- 1c. All 4 Metamaterial triggers & Easter eggs
    local godWand = makeWand({
        mana_max = 1400, mana_charge_speed = 500, capacity = 18, shuffle = false,
        cast_delay = 2, reload_time = 12, apr = 3, spread = -6, speed_mult = 1.25,
        cards = {
            { id = "LIGHT_BULLET", item = { permanently_attached = true } },
            { id = "BOMB", item = { permanently_attached = false } },
            { id = "MISSING_MOD_SPELL", stack = 2, item = {} },
        },
    })
    local yGod = assert(NHStore.wandSalvageYields(godWand))
    assert(yGod.mat_metal >= 15 and yGod.mat_ceramic >= 15 and yGod.mat_resin >= 15 and yGod.mat_bioactive >= 15)
    assert(yGod.mat_metametal >= 2 and yGod.mat_metaceramic >= 2 and yGod.arcane_scrap >= 5 and yGod.container_scrap >= 3,
        "High-tier unshuffle always-cast wand must yield all 4 metamaterials")
    assert(yGod[NHEssences.byAction.LIGHT_BULLET] == NHEssences.values.LIGHT_BULLET, "Loaded deck spell must yield essence")
    assert(yGod[NHEssences.byAction.BOMB] == NHEssences.values.BOMB, "Loaded bomb must yield high-energy essence")
    -- Missing mod spell stack of 2 adds +2 arcane_scrap on top of mana_max(3) + always_cast(1) = 6
    assert(yGod.arcane_scrap == 6, "Expected mana(3)+alwaysCast(1)+missing(2)=6 arcane_scrap, got " .. tostring(yGod.arcane_scrap))

    -- Negative-delay & precision easter eggs even on low-energy wands
    local negDelayWand = makeWand({ mana_max = 150, mana_charge_speed = 40, cast_delay = -10 })
    assert((NHStore.wandSalvageYields(negDelayWand).mat_metametal or 0) >= 1, "Extreme negative delay easter egg")
    local sniperWand = makeWand({ mana_max = 150, mana_charge_speed = 40, spread = -18 })
    assert((NHStore.wandSalvageYields(sniperWand).mat_metaceramic or 0) >= 1, "Extreme precision easter egg")
    local giantShuffle = makeWand({ mana_max = 200, mana_charge_speed = 50, shuffle = true, capacity = 20 })
    assert((NHStore.wandSalvageYields(giantShuffle).container_scrap or 0) >= 1, "Giant shuffle deck (>=18) yields Alchemical matrix")

    -- 1d. Atomic salvage + persistence + overflow rollback
    local s = freshState()
    s.warehouse[#s.warehouse + 1] = { id = s.nextItemId, slot = 1, item = godWand }
    s.nextItemId = s.nextItemId + 1
    local wandId = s.warehouse[1].id
    assert(NHStore.commit(s))
    s = assert(NHStore.load())
    -- Overflow guard: maxing any output material blocks entire salvage atomically
    s.resources.mat_metametal = NHStore.maxResourceAmount
    assert(not NHStore.salvage(s, { kind = "wand", id = wandId, slot = 1, mode = "wand_contents", revision = s.revision }))
    assert(#s.warehouse == 1 and not s.resources.mat_metal, "Overflow must leave wand and other stocks untouched")
    s.resources.mat_metametal = nil
    assert(NHStore.salvage(s, { kind = "wand", id = wandId, slot = 1, mode = "wand_contents", revision = s.revision }))
    assert(#s.warehouse == 0 and NHStore.commit(s))
    local reloaded = assert(NHStore.load())
    for k, amt in pairs(yGod) do
        assert(reloaded.resources[k] == amt, "Persisted resource mismatch for " .. k)
    end

    -- 1e. Monte Carlo zero-arbitrage sanity check across Tiers 1..6 (500 samples/tier)
    local seed = 4242
    local function rnd(lo, hi)
        seed = (seed * 1103515245 + 12345) % 2147483648
        return lo + (seed / 2147483648) * (hi - lo)
    end
    local tiers = {
        { lv = 1, shop = 260,  mm = {90,220},  mc = {18,110},  cap = {2,6},   del = {6,28},  rel = {26,75}, apr = {1,2}, spr = {-2,8},  unsh = 0.25, ac = 0.05 },
        { lv = 3, shop = 1310, mm = {280,680}, mc = {75,320},  cap = {5,13},  del = {1,22},  rel = {16,60}, apr = {1,3}, spr = {-5,6},  unsh = 0.40, ac = 0.10 },
        { lv = 6, shop = 4460, mm = {720,1450},mc = {220,700}, cap = {10,22}, del = {-6,16}, rel = {10,45}, apr = {1,5}, spr = {-10,3}, unsh = 0.55, ac = 0.18 },
    }
    for _, t in ipairs(tiers) do
        local totSell = 0
        for _ = 1, 500 do
            local w = makeWand({
                mana_max = rnd(t.mm[1], t.mm[2]),
                mana_charge_speed = rnd(t.mc[1], t.mc[2]),
                capacity = math.floor(rnd(t.cap[1], t.cap[2] + 0.99)),
                cast_delay = rnd(t.del[1], t.del[2]),
                reload_time = rnd(t.rel[1], t.rel[2]),
                apr = math.floor(rnd(t.apr[1], t.apr[2] + 0.99)),
                spread = rnd(t.spr[1], t.spr[2]),
                shuffle = rnd(0, 1) > t.unsh,
                speed_mult = rnd(0.9, 1.25),
                cards = rnd(0, 1) < t.ac and { { id = "LIGHT_BULLET", item = { permanently_attached = true } } } or {},
            })
            totSell = totSell + NHWandSalvage.estimateSellValue(NHWandSalvage.bodyYields(w))
        end
        local avgSell = totSell / 500
        assert(avgSell < t.shop * 0.85, ("Tier %d average sell %.0fg must stay below shop price %dg"):format(t.lv, avgSell, t.shop))
        assert(avgSell * 4 > t.shop * 1.3, ("Tier %d equivalent buy %.0fg must reward self-use salvaging"):format(t.lv, avgSell * 4))
    end
end
print("1. Attribute-based 8-material wand salvage & zero-arbitrage calibration passed.")

-- === 2. Dual-Track Empty Bottle / Powder Pouch Salvage ===
do
    local s = freshState()
    local function pushContainer(variant, mats)
        local id = s.nextItemId
        s.nextItemId = id + 1
        local slot = assert(NHStore.freeSlot(s, "warehouse", nil, "potion"))
        s.warehouse[#s.warehouse + 1] = {
            id = id, slot = slot,
            item = {
                kind = "potion",
                variant = variant,
                materials = mats or {},
                capacity = variant == "powder_stash" and 1500 or 1000,
                icon = variant == "powder_stash" and "data/ui_gfx/items/material_pouch.png" or "data/ui_gfx/items/potion.png",
            },
        }
        return id, slot
    end

    -- 1..9: alternate bottles (ceramic +2) and pouches (resin +2), including store_contents on a filled bottle
    local id1, slot1 = pushContainer(nil, {})
    local ok, info = NHStore.salvage(s, { kind = "potion", id = id1, slot = slot1 })
    assert(ok and info == nil and s.resources.mat_ceramic == 2 and (s.resources.container_scrap or 0) == 0 and s.containerSalvageProgress == 1)

    local id2, slot2 = pushContainer("powder_stash", {})
    ok, info = NHStore.salvage(s, { kind = "potion", id = id2, slot = slot2 })
    assert(ok and info == nil and s.resources.mat_resin == 2 and (s.resources.container_scrap or 0) == 0 and s.containerSalvageProgress == 2)

    local id3, slot3 = pushContainer(nil, { water = 120 })
    ok, info = NHStore.salvage(s, { kind = "potion", id = id3, slot = slot3, mode = "store_contents" })
    assert(ok and info == nil and s.materials.water == 120 and s.resources.mat_ceramic == 4 and s.containerSalvageProgress == 3)

    -- Commit & reload preserves containerSalvageProgress
    assert(NHStore.commit(s))
    s = assert(NHStore.load())
    assert(s.containerSalvageProgress == 3)

    -- Advance 4..9 (6 more containers: 3 bottles + 3 pouches)
    for i = 4, 9 do
        local isPouch = (i % 2 == 0)
        local cid, cslot = pushContainer(isPouch and "powder_stash" or nil, {})
        ok, info = NHStore.salvage(s, { kind = "potion", id = cid, slot = cslot })
        assert(ok and info == nil and s.containerSalvageProgress == i)
    end
    assert(s.resources.mat_ceramic == 10 and s.resources.mat_resin == 8 and (s.resources.container_scrap or 0) == 0)

    -- Container #10: overflow guard on container_scrap rejects atomically!
    local id10, slot10 = pushContainer("powder_stash", {})
    s.resources.container_scrap = NHStore.maxResourceAmount
    assert(not NHStore.salvage(s, { kind = "potion", id = id10, slot = slot10 }))
    assert(s.containerSalvageProgress == 9 and s.resources.mat_resin == 8 and #s.warehouse == 1)
    s.resources.container_scrap = nil

    -- Container #10 succeeds -> +2 resin AND +1 container_scrap ("matrix_bonus"), progress resets cleanly to nil/0!
    ok, info = NHStore.salvage(s, { kind = "potion", id = id10, slot = slot10 })
    assert(ok and info == "matrix_bonus", "10th container must grant matrix_bonus")
    assert(s.resources.mat_resin == 10 and s.resources.container_scrap == 1 and s.containerSalvageProgress == nil)
    assert(NHStore.commit(s))

    -- Validation rejects corrupt containerSalvageProgress >= 10
    local bad = assert(NHStore.load())
    bad.containerSalvageProgress = 10
    assert(not NHStore.commit(bad), "Validation must reject containerSalvageProgress >= 10")
end
print("2. Dual-track empty bottle/pouch salvage (+2 ceramic/resin + 10-step Alchemical Matrix) passed.")

-- === 3. Workshop Recipe Migration to Mixed 4+4 Materials ===
do
    local byId = {}
    for _, r in ipairs(NHStore.recipes) do byId[r.id] = r end

    -- Verify all migrated recipe groups use new 4+4 materials & craft cleanly end-to-end
    local migrated = {
        "medical", "grenade", "grenade_essence", "fire_grenade", "frost_grenade", "shock_grenade",
        "derringer", "flare_gun", "sedative_launcher",
        "pouch", "pouch_2", "pouch_3",
        "backpack_1", "backpack_2", "backpack_3",
        "shield_basic", "shield_fire", "shield_electric", "shield_storm", "shield_frost",
        "shield_charger", "improved_shield_charger", "advanced_shield_charger",
        "ammo_rig", "improved_ammo_rig", "advanced_ammo_rig",
        "ammo_pack", "improved_ammo_pack", "advanced_ammo_pack",
        "remote_terminal", "data_link_2", "data_link_3",
        "turret_pack", "rocket_turret_pack", "shield_turret_pack",
        "scatter_revolver", "marksman_rifle", "hunting_bow", "battle_staff",
        "hf_blade", "hf_murasama",
        "strike_logistics",
    }
    local newMatKeys = {
        mat_metal = true, mat_ceramic = true, mat_resin = true, mat_bioactive = true,
        mat_metametal = true, mat_metaceramic = true,
    }
    for _, id in ipairs(migrated) do
        local r = assert(byId[id], "Missing recipe: " .. id)
        local usesNewMat = false
        for k, amt in pairs(r.resources or {}) do
            assert(NHStore.alchemyResources[k] or NHEssences.types[k] or NHFarm.crops[k] or NHLivestock.resources[k],
                "Unknown resource key " .. k .. " in recipe " .. id)
            assert(amt > 0, "Non-positive resource amount in " .. id)
            if newMatKeys[k] then usesNewMat = true end
        end
        assert(usesNewMat, "Migrated recipe " .. id .. " must consume at least one new 4+4 mod material")

        -- End-to-end craft test in a fresh state stocked with exact costs
        local s = freshState()
        s.bankGold = r.goldCost or 0
        for _, inp in ipairs(r.inputs or {}) do s.materials[inp.name] = inp.amount end
        for k, amt in pairs(r.resources or {}) do s.resources[k] = amt end
        assert(NHStore.craft(s, id), "Failed to craft migrated recipe: " .. id)
        assert(NHStore.commit(s), "Failed to commit crafted migrated recipe: " .. id)
        for k in pairs(r.resources or {}) do
            if not (r.resourceYield and r.resourceYield[k]) then
                assert((s.resources[k] or 0) == 0, "Expected exact deduction of " .. k .. " in " .. id)
            end
        end
    end

    -- Verify preserved vanilla domains remain intact
    assert(byId.field_medkit and byId.field_medkit.storedIngredient == "bandage" and byId.field_medkit.resources.herb == 2,
        "Farm/herb field_medkit route must remain intact")
    assert(byId.stable and #byId.stable.inputs == 2 and not byId.stable.resources,
        "Vanilla alchemy recipes must remain untouched")
    assert(byId.strike_logistics and #byId.strike_logistics.inputs == 1 and byId.strike_logistics.inputs[1].name == "midas"
        and byId.strike_logistics.resources.mat_metal == 20 and byId.strike_logistics.resources.mat_bioactive == 15
        and byId.strike_logistics.resources.fiber == 200,
        "Strike logistics must swap sand/slime for metal+bioactive while keeping midas+fiber")
    assert(byId.ammo_pack and not byId.ammo_pack.resources.arcane_scrap and byId.ammo_pack.resources.mat_metal == 10,
        "Basic ammo box should use standard metal+bioactive rather than metamaterial arcane_scrap")
end
print("3. Workshop mixed 4+4 material recipe migration & preserved vanilla routes passed.")
