-- Comprehensive spec for Enemy Loot Container Packs (3 tiers + half-physics settle-and-freeze),
-- Loose Ammo & Used Battery (cross-cell broken shield repair + overflow-to-materials scrap),
-- Save-bloat protection (delete on empty + 32-pack LRU + multi-pack chaining),
-- Removal of gold-to-ammo, and Hideout/Station/Terminal One-Click Restock (1.0x vs 1.2x, atomic refusal).

local root = "mods/noita_hideout/files/"
local function fileExists(path)
    local f = io.open(path, "rb")
    if not f then return false end
    local sz = f:seek("end")
    f:close()
    return sz and sz > 0
end

-- 1) Verify all required new assets, XMLs, scripts, and gold_pickup hook removal
for _, rel in ipairs({
    "loot_containers/enemy_pack_1.xml",
    "loot_containers/enemy_pack_1_sprite.xml",
    "loot_containers/enemy_pack_1.png",
    "loot_containers/enemy_pack_2.xml",
    "loot_containers/enemy_pack_2_sprite.xml",
    "loot_containers/enemy_pack_2.png",
    "loot_containers/enemy_pack_3.xml",
    "loot_containers/enemy_pack_3_sprite.xml",
    "loot_containers/enemy_pack_3.png",
    "loot_containers/enemy_pack_settle.lua",
    "items/loose_ammo.png",
    "items/used_battery.png",
    "hideout_restock.lua",
}) do
    assert(fileExists(root .. rel), "Missing required file: " .. root .. rel)
end
do
    local f = assert(io.open("mods/noita_hideout/init.lua", "rb"))
    local src = f:read("*a")
    f:close()
    assert(not src:find("ammo_gold.lua", 1, true), "init.lua must no longer hook ammo_gold.lua")
end
print("1. Assets, XMLs, sprite sheets, and gold-to-ammo hook removal verified.")

-- 2) Half-Physics Settle-and-Freeze (enemy_pack_settle.lua)
do
    local alive = true
    local enabled = { phys = true, vel = true }
    local removed = {}
    local comps = {
        nh_ep_settle = { value_int = 0, value_float = 0 },
        nh_ep_vel    = { mVelocity = { 24, -30 } },
        nh_ep_phys   = { can_go_up = false },
        nh_ep_settle_tick = {},
    }
    function GetUpdatedEntityID() return 501 end
    function GetUpdatedComponentID() return "nh_ep_settle_tick" end
    function EntityGetIsAlive(id) return id == 501 and alive end
    function EntityGetFirstComponentIncludingDisabled(id, kind, tag)
        if id ~= 501 then return nil end
        if removed[tag] then return nil end
        return comps[tag] and tag or nil
    end
    function ComponentGetValue2(c, field)
        local v = comps[c] and comps[c][field]
        if field == "mVelocity" then return v[1], v[2] end
        return v
    end
    function ComponentSetValue2(c, field, a, b)
        if field == "mVelocity" then comps[c][field] = { a, b } else comps[c][field] = a end
    end
    function EntitySetComponentIsEnabled(id, c, flag)
        if c == "nh_ep_phys" then enabled.phys = flag end
        if c == "nh_ep_vel" then enabled.vel = flag end
    end
    function EntityRemoveComponent(id, c) removed[c] = true end

    local function step(vx, vy)
        comps.nh_ep_vel.mVelocity = { vx, vy }
        dofile(root .. "loot_containers/enemy_pack_settle.lua")
    end
    -- Falling fast: stays active
    step(12, 85)
    assert(enabled.phys and enabled.vel and not removed.nh_ep_settle_tick)
    -- 1 calm check, then bumped: must NOT freeze yet
    step(1, 2)
    assert(enabled.phys and enabled.vel and comps.nh_ep_settle.value_float == 1)
    step(0, 18)
    assert(enabled.phys and enabled.vel and comps.nh_ep_settle.value_float == 0)
    -- 2 consecutive calm checks: freezes immediately and removes tick script!
    step(2, -1)
    assert(enabled.phys and enabled.vel)
    step(-1.5, 0.5)
    assert(not enabled.phys and not enabled.vel, "Physics and velocity must be disabled after settling")
    assert(removed.nh_ep_settle and removed.nh_ep_settle_tick, "Settle state and tick script must be removed")
    assert(comps.nh_ep_vel.mVelocity[1] == 0 and comps.nh_ep_vel.mVelocity[2] == 0)

    -- Timeout fallback (25 ticks = 150 frames): freezes even if continuously bobbing in liquid
    enabled = { phys = true, vel = true }
    removed = {}
    comps.nh_ep_settle = { value_int = 0, value_float = 0 }
    for i = 1, 24 do
        step(0, 22)
        assert(enabled.phys and not removed.nh_ep_settle_tick, "Should stay active before tick 25")
    end
    step(0, 22)
    assert(not enabled.phys and not enabled.vel and removed.nh_ep_settle_tick, "Must freeze cleanly on timeout tick 25")
end
print("2. Half-physics settle-and-freeze (2-sample rest + 150f timeout + zero ongoing CPU) passed.")

-- 3) 3-tier Enemy Drops & Faction Detection
do
    local drops = dofile(root .. "enemy_drops.lua")
    local mockTags, mockFile = {}, ""
    function EntityHasTag(_, t) return mockTags[t] == true end
    function EntityGetFilename() return mockFile end

    -- Faction classifier
    mockTags, mockFile = {}, "data/entities/animals/shotgunner.xml"
    assert(drops.detectFaction(1) == "hiisi")
    mockTags, mockFile = { robot = true }, "data/entities/animals/tank.xml"
    assert(drops.detectFaction(1) == "robot")
    mockTags, mockFile = {}, "data/entities/animals/wizard_tele.xml"
    assert(drops.detectFaction(1) == "mage")
    mockTags, mockFile = {}, "data/entities/animals/slimeshooter.xml"
    assert(drops.detectFaction(1) == "bio")
    mockTags, mockFile = {}, "data/entities/animals/unknown_critter.xml"
    assert(drops.detectFaction(1) == "generic")

    -- Boss 100% T3 guarantee (by tag or by HP >= 1500)
    mockTags = { boss_alchemist = true }
    assert(drops.isBoss(1, 2))
    for i = 1, 20 do
        local p = drops.rollPack(2, true, false, function() return (i - 0.5) / 20 end)
        assert(p == "enemy_pack_3", "Boss must ALWAYS drop enemy_pack_3")
    end
    mockTags = {}
    assert(drops.isBoss(1, 60)) -- 60 * 25 = 1500 HP
    assert(drops.rollPack(60, true, false, function() return 0.9999 end) == "enemy_pack_3")

    -- Regular mob (50 HP = maxHp 2): ~40% drop rate, mostly T1
    local t1, t2, empty = 0, 0, 0
    for i = 1, 200 do
        local p = drops.rollPack(2, false, false, function() return (i - 0.5) / 200 end)
        if p == "enemy_pack_1" then t1 = t1 + 1 elseif p == "enemy_pack_2" then t2 = t2 + 1 else empty = empty + 1 end
    end
    assert(t1 > 60 and t1 < 100 and t2 == 0 and empty > 100, "50 HP mob should drop ~40% T1 packs")

    -- Elite (400 HP = maxHp 16): 100% drop rate, heavily weighted to T2
    local e1, e2, e3 = 0, 0, 0
    for i = 1, 200 do
        local p = drops.rollPack(16, false, false, function() return (i - 0.5) / 200 end)
        assert(p ~= nil, "400 HP elite must always drop a pack")
        if p == "enemy_pack_1" then e1 = e1 + 1 elseif p == "enemy_pack_2" then e2 = e2 + 1 elseif p == "enemy_pack_3" then e3 = e3 + 1 end
    end
    assert(e2 > 130, "400 HP elite should predominantly drop Tier 2 packs (got " .. e2 .. "/200)")
end
print("3. 3-tier enemy drop curve, boss 100% T3 guarantee, and faction metadata hook passed.")

-- 4) Container Engine: loose_ammo, used_battery (cross-cell repair + scrap), delete-on-empty, 32-pack LRU & chaining
do
    local modules = {}
    function dofile_once(p)
        if not modules[p] then modules[p] = dofile(p) end
        return modules[p]
    end
    function GameGetFrameNum() return 1000 end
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
    NHLootContainers = dofile_once(root .. "loot_containers.lua")
    NHStore = { doseDurability = 3, maxResourceAmount = 999999, mergeStack = function() end }
    NHTransfers = { storageSlot = function(draft, dest)
        local used = {}
        for _, r in ipairs(draft[dest] or {}) do used[r.slot] = true end
        local cap = dest == "backpack" and NHBackpacks.capacity(draft) or 6
        for i = 1, cap do if not used[i] then return i end end
    end }

    local function whole(v) return type(v) == "number" and v >= 0 and math.floor(v) == v end

    -- Generate & validate all 3 enemy pack tiers across 30 seeds
    local sawAmmo, sawBat = {0,0,0}, {0,0,0}
    for tier = 1, 3 do
        local kind = "enemy_pack_" .. tier
        local def = NHLootContainers.types[kind]
        assert(def and def.isEnemyPack)
        for seed = 1, 30 do
            local rec = NHLootContainers.generate(kind, seed * 997 + tier * 31, 0, "hiisi")
            assert(#rec.slots <= def.capacity and #rec.slots >= 2)
            assert(rec.faction == "hiisi")
            NHLootContainers.validate({ lootContainers = { ["ep_test_" .. seed] = rec } }, whole)
            for _, sl in ipairs(rec.slots) do
                if sl.type == "loose_ammo" then
                    sawAmmo[tier] = sawAmmo[tier] + 1
                    assert(sl.revealFrames == 9)
                elseif sl.type == "used_battery" then
                    sawBat[tier] = sawBat[tier] + 1
                    assert(sl.revealFrames == 9)
                end
            end
        end
    end
    assert(sawAmmo[1] > 15 and sawAmmo[2] == 30 and sawAmmo[3] >= 30, "Loose ammo spawn rates match tier guarantees")
    assert(sawBat[1] > 5 and sawBat[2] > 15 and sawBat[3] == 30, "Used battery spawn rates match tier guarantees")

    -- Test loose_ammo auto-absorb, overflow, and scrap-to-materials
    local C = NHShields.cell -- 60000 units per cell
    local draft = {
        profile = 1, runSerial = 7, revision = 10, nextItemId = 100,
        safe = {}, backpack = {}, safeCapacity = 6,
        gearBackpack = { id = 1, item = { kind = "backpack_2" } },
        gearRig = { id = 2, epoch = 1, item = { kind = "ammo_rig", reserve = 225 } }, -- cap 240 -> 15 free!
        gearShield = { id = 3, epoch = 1, item = { kind = "shield_basic", charge = C, repair = 50, delay = 10 } }, -- 2 cells = 2*C; cell 2 broken at 1.0 cell!
        fieldMaterials = {},
        lootContainers = {},
    }
    local info = { entity = 900, cid = "ep_7_1", kind = "enemy_pack_1", x = 10, y = 20, boost = 0, isShip = false, isEnemyPack = true }
    draft.lootContainers[info.cid] = {
        kind = "enemy_pack_1", opened = false, seq = 1,
        slots = {
            { type = "loose_ammo", amount = 35, remaining = 35, rarity = 1, revealFrames = 9, revealed = false, taken = false },
            { type = "used_battery", amount = math.floor(0.45 * C), remaining = math.floor(0.45 * C), rarity = 2, revealFrames = 9, revealed = false, taken = false },
            { type = "used_battery", amount = math.floor(0.80 * C), remaining = math.floor(0.80 * C), rarity = 2, revealFrames = 9, revealed = false, taken = false },
        },
    }
    -- Slot 1: 35 ammo -> 15 absorbed to hit cap 240, 20 stays as overflow!
    local ok1, r1 = NHLootContainers.commitReveal(draft, info, 1)
    assert(ok1 and r1.kind == "loose_ammo" and r1.accepted == 15 and r1.overflow == 20 and not r1.emptied)
    assert(draft.gearRig.item.reserve == 240 and draft.gearRig.epoch == 11)
    assert(not draft.lootContainers[info.cid].slots[1].taken and draft.lootContainers[info.cid].slots[1].remaining == 20)
    -- Click overflow loose_ammo -> scraps into mat_metal & mat_bioactive and clears slot!
    local ok1s, r1s = NHLootContainers.takeSlot(draft, info, 1)
    assert(ok1s and r1s.kind == "loose_ammo_scrap" and r1s.metal >= 1 and r1s.bio >= 1)
    assert(draft.lootContainers[info.cid].slots[1].taken)
    assert((draft.fieldMaterials.mat_metal or 0) >= 2)

    -- Slot 2: 0.45-cell battery on broken shield at 1.0 cell -> crosses into cell 2 (1.0 -> 1.45!), clears repair, bumps epoch!
    local ok2, r2 = NHLootContainers.commitReveal(draft, info, 2)
    assert(ok2 and r2.kind == "used_battery" and r2.accepted == math.floor(0.45 * C) and r2.overflow == 0)
    assert(draft.gearShield.item.charge == math.floor(1.45 * C) and draft.gearShield.item.repair == 0 and draft.gearShield.epoch == 11)
    assert(r2.shield and r2.shield.before == C and r2.shield.after == math.floor(1.45 * C) and r2.shield.maxCharge == 2 * C and not r2.shield.full)
    assert(draft.lootContainers[info.cid].slots[2].taken)

    -- Slot 3: 0.80-cell battery -> 0.55 fills shield to 2.0 cells (full = true, crossedCell = true), 0.25 overflow stays!
    local ok3, r3 = NHLootContainers.commitReveal(draft, info, 3)
    assert(ok3 and r3.kind == "used_battery" and r3.accepted == math.floor(0.55 * C) and r3.overflow == math.floor(0.25 * C))
    assert(draft.gearShield.item.charge == 2 * C and r3.shield.full and r3.shield.crossedCell)
    assert(not r3.emptied and draft.lootContainers[info.cid] ~= nil)
    -- Click overflow battery -> scraps into ceramic + metal AND empties enemy pack -> IMMEDIATELY DELETED from state!
    local ok3s, r3s = NHLootContainers.takeSlot(draft, info, 3)
    assert(ok3s and r3s.kind == "used_battery_scrap" and r3s.ceramic >= 1 and r3s.metal >= 1 and r3s.emptied)
    assert(draft.lootContainers[info.cid] == nil, "Emptied enemy pack record must be immediately deleted to prevent save bloat!")

    -- Test 0.0 -> 0.40 emergency shield wake-up from totally shattered shield!
    draft.gearShield.item.charge = 0
    local infoWake = { entity = 901, cid = "ep_7_wake", kind = "enemy_pack_1", x = 10, y = 20, isEnemyPack = true }
    draft.lootContainers[infoWake.cid] = {
        kind = "enemy_pack_1", opened = false, seq = 2,
        slots = { { type = "used_battery", amount = math.floor(0.40 * C), remaining = math.floor(0.40 * C), rarity = 2, revealFrames = 9, revealed = false, taken = false } },
    }
    local okW, rW = NHLootContainers.commitReveal(draft, infoWake, 1)
    assert(okW and rW.accepted == math.floor(0.40 * C) and draft.gearShield.item.charge == math.floor(0.40 * C) and rW.shield.crossedCell and rW.emptied)
    assert(draft.lootContainers[infoWake.cid] == nil)

    -- Test 32-pack LRU eviction cap (while keeping static world containers untouched!)
    draft.lootContainers["c_toolbox_100_200"] = NHLootContainers.generate("toolbox", 1, 0)
    for k = 1, 40 do
        draft.revision = 100 + k
        NHLootContainers.ensureRecord(draft, { entity = 1000 + k, cid = "ep_7_lru_" .. k, kind = "enemy_pack_1", x = k, y = 0, isEnemyPack = true })
    end
    local epCount = 0
    for cid, rec in pairs(draft.lootContainers) do
        if NHLootContainers.types[rec.kind].isEnemyPack then epCount = epCount + 1 end
    end
    assert(epCount == 32, "Enemy pack records must be capped at 32 LRU, got " .. epCount)
    assert(draft.lootContainers["c_toolbox_100_200"] ~= nil, "Static world containers must never be evicted by enemy pack LRU")
    assert(draft.lootContainers["ep_7_lru_1"] == nil and draft.lootContainers["ep_7_lru_40"] ~= nil, "Oldest enemy packs evicted first")

    -- Test syncEntityVisual despawn + seamless multi-pack chaining in M.observe!
    local ents = {
        [801] = { x = 10, y = 0, tags = { nh_loot_container = true, nh_enemy_pack = true }, meta = { name = "enemy_pack_1", value_string = "ep_chain_1", value_int = 0 }, anim = "closed" },
        [802] = { x = 16, y = 0, tags = { nh_loot_container = true, nh_enemy_pack = true }, meta = { name = "enemy_pack_2", value_string = "ep_chain_2", value_int = 0 }, anim = "closed" },
        [999] = { x = 0,  y = 0, tags = { player_unit = true } },
    }
    function EntityGetIsAlive(id) return ents[id] ~= nil end
    function EntityGetRootEntity(id) return id end
    function EntityGetTransform(id) return ents[id].x, ents[id].y end
    function EntityHasTag(id, t) return ents[id] and ents[id].tags[t] == true end
    function EntityAddTag(id, t) if ents[id] then ents[id].tags[t] = true end end
    function EntityGetInRadiusWithTag(px, py, r, tag)
        local out = {}
        for id, e in pairs(ents) do
            if e.tags[tag] and ((e.x - px)^2 + (e.y - py)^2) <= r * r then out[#out + 1] = id end
        end
        return out
    end
    function EntityGetFirstComponentIncludingDisabled(id, kind, tag)
        local e = ents[id]
        if not e then return nil end
        if kind == "VariableStorageComponent" and tag == "nh_container_meta" then return e.meta end
        if kind == "SpriteComponent" then return e end
        if kind == "LifetimeComponent" then return e.life end
        return nil
    end
    function ComponentGetValue2(c, f) return c[f] end
    function ComponentSetValue2(c, f, v)
        if f == "rect_animation" then c.anim = v else c[f] = v end
    end
    function EntityRefreshSprite() end
    function EntityAddComponent2(id, kind, props)
        if kind == "LifetimeComponent" then ents[id].life = props; return props end
    end

    local obs1 = NHLootContainers.observe(draft, 999)
    assert(obs1 and obs1.cid == "ep_chain_1" and obs1.nearbyCount == 2)
    -- Empty pack 1 visually -> switches to open, adds 180f fade lifetime, tags nh_loot_emptied
    NHLootContainers.syncEntityVisual(801, nil, false, true)
    assert(ents[801].anim == "open" and ents[801].tags.nh_loot_emptied and ents[801].life and ents[801].life.lifetime == 180)
    -- Next frame observe immediately chains straight to pack 2 with nearbyCount == 1!
    local obs2 = NHLootContainers.observe(draft, 999)
    assert(obs2 and obs2.cid == "ep_chain_2" and obs2.nearbyCount == 1, "Observe must seamlessly chain to next nearby pack")
end
print("4. Loose ammo, used battery cross-cell repair/scrap, empty delete, 32-LRU cap & chaining passed.")

-- 5) Hideout & Field Access-Point One-Click Restock (1.0x vs 1.2x, atomic refusal, full restore)
do
    NHPrimaryWeapons = dofile(root .. "primary_weapons.lua")
    NHShields = dofile(root .. "shields.lua")
    NHFirearms = dofile(root .. "firearms.lua")
    local restock = dofile(root .. "hideout_restock.lua")

    local C = NHShields.cell
    local sounds, fbEvents, cleansed = {}, {}, false
    local pState = {
        hp = 2.0, max_hp = 4.0, -- 50% missing (50/100 display HP) -> hpBase = 60
        money = 100, inf = false,
        shieldKind = "shield_basic", shieldCharge = math.floor(0.5 * C), -- 1.5 cells missing -> shieldBase = 60
        dirty = true,
        heldMag = 10,
    }
    NHSurgeryCleanse = {
        has = function() return pState.dirty end,
        cleanse = function() pState.dirty = false; cleansed = true; return true end,
    }
    NHShieldFeedback = {
        emit = function(_, ev, data) fbEvents[#fbEvents + 1] = { ev = ev, data = data } end,
    }
    NHTactical = {
        activeWeapon = function() return 777 end,
        activeBay = function() return "weaponPrimary" end,
        syncEpoch = function() end,
    }
    function MagicNumbersGetValue(k) return k == "GUI_HP_MULTIPLIER" and "25" or nil end
    function EntityGetIsAlive(id) return id == 1 or id == 777 end
    function EntityGetTransform() return 10, 20 end
    function GamePlaySound(bank, ev) sounds[#sounds + 1] = ev end
    function GameCreateCosmeticParticle() end
    function EntityGetFirstComponentIncludingDisabled(id, kind, tag)
        if id == 1 and kind == "DamageModelComponent" then return "dm" end
        if id == 1 and kind == "WalletComponent" then return "wallet" end
        if id == 1 and kind == "VariableStorageComponent" and tag == "nh_equipped_shield" then return "sh" end
        if id == 777 and kind == "VariableStorageComponent" and tag == "nh_magazine" then return "mag" end
        return nil
    end
    function ComponentGetValue2(c, f)
        if c == "dm" then return pState[f] end
        if c == "wallet" then return f == "mHasReachedInf" and pState.inf or pState.money end
        if c == "sh" then return f == "name" and pState.shieldKind or pState.shieldCharge end
        if c == "mag" then return pState.heldMag end
    end
    function ComponentSetValue2(c, f, v)
        if c == "dm" then pState[f] = v
        elseif c == "wallet" and f == "money" then pState.money = v
        elseif c == "mag" and f == "value_int" then pState.heldMag = v end
    end

    local state = {
        revision = 5, bankGold = 50,
        gearShield = { id = 1, epoch = 1, item = { kind = "shield_basic", charge = math.floor(0.5 * C), repair = 40, delay = 90 } },
        gearRig = { id = 2, epoch = 1, item = { kind = "ammo_rig", reserve = 140 } }, -- missing 100 -> ammoBase = 20
        weaponPrimary = { id = 3, epoch = 1, item = { kind = "primary_ar", build = { p = 0, a = 0, b = 0, m = 0 }, rounds = 10 } },
        weaponMulti = { id = 4, epoch = 1, item = { kind = "scatter_revolver", rounds = 12 } },
    }
    local function commit(fn)
        local ok, err = fn(state)
        if ok then state.revision = state.revision + 1 end
        return ok, err
    end
    local shieldSynced = false
    local shieldRt = { sync = function(s) shieldSynced = true; pState.shieldCharge = s.gearShield.item.charge end }

    -- Quote at Hideout Home (1.0x): hp 60 + cleanse 40 + shield 60 + ammo 20 = 180g
    local qHome = restock.quote(state, 1, 1.0)
    assert(qHome.needed and qHome.hpCost == 60 and qHome.cleanseCost == 40 and qHome.shieldCost == 60 and qHome.ammoCost == 20)
    assert(qHome.total == 180)
    assert(not qHome.canAfford, "100 wallet + 50 bank = 150 < 180 -> must NOT be affordable")

    -- Quote at Holy Mountain / Portable Terminal (1.2x): 72 + 48 + 72 + 24 = 216g
    local qField = restock.quote(state, 1, 1.2)
    assert(qField.total == 216 and qField.hpCost == 72 and qField.cleanseCost == 48 and qField.shieldCost == 72 and qField.ammoCost == 24)

    -- Strict atomic refusal when insufficient gold! Zero state mutation!
    local okFail, errFail = restock.execute(state, 1, commit, 1.0, shieldRt)
    assert(not okFail and errFail == "Insufficient gold.")
    assert(pState.money == 100 and state.bankGold == 50 and pState.hp == 2.0 and pState.dirty and state.gearRig.item.reserve == 140)
    assert(not cleansed and not shieldSynced)

    -- Top up bankGold to 150 (total 250 >= 216) and execute at 1.2x Field Access Point!
    state.bankGold = 150
    local okField, resField = restock.execute(state, 1, commit, 1.2, shieldRt)
    assert(okField and resField.total == 216 and resField.walletSpend == 100 and resField.bankSpend == 116)
    assert(pState.money == 0 and state.bankGold == 34, "Wallet drains first (100), bank covers remainder (116 -> 34 left)")
    assert(pState.hp == 4.0, "HP restored to full")
    assert(cleansed and not pState.dirty, "Debuffs and fission residue cleansed")
    assert(state.gearShield.item.charge == 2 * C and state.gearShield.item.repair == 0 and shieldSynced, "Shield repaired to full")
    assert(state.gearRig.item.reserve == 240, "Ammo rig refilled to capacity")
    local arMax = NHPrimaryWeapons.stats("primary_ar", state.weaponPrimary.item.build).magazine
    assert(state.weaponPrimary.item.rounds == arMax and pState.heldMag == arMax, "Primary gun mag topped off + live synced")
    assert(state.weaponMulti.item.rounds == NHFirearms.items.scatter_revolver.magazine, "Multi gun mag topped off")
    assert(#fbEvents == 1 and fbEvents[1].ev == "full_charge", "Shield full_charge AV emitted")
    assert(#sounds >= 2, "Layered restock audio played")

    -- Re-quoting after full restock must show needed == false, total == 0
    local qAfter = restock.quote(state, 1, 1.2)
    assert(not qAfter.needed and qAfter.total == 0)
    local okDup, errDup = restock.execute(state, 1, commit, 1.2, shieldRt)
    assert(not okDup and errDup == "Already at full condition.")
end
print("5. Hideout (1.0x) and Field/Terminal (1.2x) one-click restock, atomic refusal, and full restore passed.")

-- 6) UI Smoke Test for _drawRestockButton and _drawLootContainer (loose_ammo, used_battery, nearbyCount)
do
    local texts, buttons = {}, {}
    function GuiCreate() return 1 end
    function GuiStartFrame() end
    function GuiZSet() end
    function GuiZSetForNextWidget() end
    function GuiColorSetForNextWidget() end
    function GuiOptionsAdd() end
    function GuiIdPush() end
    function GuiIdPop() end
    function GuiImage() end
    function GuiImageNinePiece() end
    function GuiTooltip() end
    function GuiGetTextDimensions(_, s, sc) return #tostring(s) * 5 * (sc or 1), 10 * (sc or 1) end
    function GuiGetScreenDimensions() return 640, 360 end
    function GuiGetImageDimensions() return 20, 20 end
    function GuiGetPreviousWidgetInfo() return false, false, false, 0, 0, 0, 0, 0, 0, 0, 0 end
    function GuiText(_, x, y, txt) texts[#texts + 1] = tostring(txt) end
    function GuiButton(_, id, x, y, txt)
        buttons[#buttons + 1] = { id = id, text = tostring(txt) }
        return id == 7084
    end
    function InputIsMouseButtonDown() return false end
    function InputIsMouseButtonJustDown() return false end
    function InputIsMouseButtonJustUp() return false end
    function InputIsKeyDown() return false end
    function GameIsInventoryOpen() return true end
    local origDofileOnce = dofile_once
    function dofile_once(p)
        if p == "data/scripts/lib/utilities.lua" then return end
        return origDofileOnce(p)
    end
    NHPerks = { enabled = false, panelSpace = function() return 0 end, draw = function() end }
    NHSpells = NHSpells or {}
    NHDragonLoot = NHDragonLoot or {}
    NHGelPool = NHGelPool or { bonusChance = 15 }
    dofile(root .. "ui.lua")
    -- Trigger _drawRestockButton via NHUI.draw or direct call after gui init
    local dispatched
    NHUI.draw({ open = false, lang = "zh" }, function() end)
    NHUI._drawRestockButton({
        restock = { needed = true, rateMult = 1.2, total = 144, canAfford = true, hpCost = 60, hpMissing = 50, cleanseCost = 0, shieldCost = 60, shieldMissingCells = 1.25, ammoCost = 24, ammoMissing = 100 },
    }, 10, 100, 240, 1, function(zh) return zh end, false, function(act) dispatched = act end)
    assert(dispatched == "hideout_restock", "Clicking restock button must dispatch hideout_restock")
    local sawFieldBtn = false
    for _, b in ipairs(buttons) do if b.id == 7084 and b.text:find("野外整备", 1, true) then sawFieldBtn = true end end
    assert(sawFieldBtn, "Field 1.2x restock button caption must render cleanly")

    texts = {}
    NHUI._drawLootContainer({
        near = false,
        nearLoot = {
            cid = "ep_ui_1", kind = "enemy_pack_2", name = "战术战利品背囊",
            cols = 3, rows = 2, nearbyCount = 3, remainingCount = 2,
            slots = {
                { slotIndex = 1, type = "loose_ammo", revealed = true, taken = false, remaining = 25, capFull = true, name = "散装弹药", icon = root .. "items/loose_ammo.png", rarityColor = { 0.8, 0.8, 0.8 } },
                { slotIndex = 2, type = "used_battery", revealed = true, taken = false, remaining = 450, cellsText = "0.45", capFull = true, name = "废旧电池", icon = root .. "items/used_battery.png", rarityColor = { 0.3, 0.8, 1.0 } },
            },
        },
    }, 300, 100, 180, 160, 1, 640, 360, function(zh) return zh end, 0, 0, 0, 0, false, nil, function() end,
        function() end, function() end, function() return nil, nil end, function() return {} end)
    local sawExtraBadge = false
    for _, t in ipairs(texts) do if t:find("余2包", 1, true) then sawExtraBadge = true end end
    assert(sawExtraBadge, "Container header must render nearby remaining packs badge")
end
print("6. UI restock button and enemy pack loose_ammo/used_battery/multi-pack badge smoke test passed.")
print("ALL ENEMY PACKS & HIDEOUT RESTOCK SPECS PASSED!")
