-- Primary Weapon & Gunsmith System Phase 1 Spec:
-- Validates 5 ballistic chassis (Display HP calibrated), 4 upgrade rails (4+4 material mirror),
-- 3-tier Weapon Station expansion, 19 functional modules & facility gating, procedural naming,
-- 112x56 layered visual assembly (0.25x world scale + ModImage virtual tinting), atomic forging,
-- 5% gold-fee lossless salvage (crafted + random looted), Bay 7 equip/rescue/true-death,
-- 4 new mastery categories, and Gunsmith Workshop UI + Warehouse salvage confirmation.

local settings, flags, globals = {}, {}, {}
local frame = 100
local nextEntityId = 100
local entities = {}

function ModSettingGet(k) return settings[k] end
function ModSettingSet(k, v) settings[k] = v end
function ModSettingRemove(k) settings[k] = nil end
function HasFlagPersistent(k) return flags[k] == true end
function AddFlagPersistent(k) flags[k] = true end
function GlobalsGetValue(k, d) return globals[k] ~= nil and globals[k] or d end
function GlobalsSetValue(k, v) globals[k] = tostring(v) end
function GameGetFrameNum() return frame end
function GamePrint() end
function GameTextGet(k) return k end
function GameTextGetTranslatedOrNot(k) return k end
function MagicNumbersGetValue() return "25" end
function ModIsEnabled() return false end
function ModDoesFileExist() return true end
local rawDofile = dofile
local loadedOnce = {}
function dofile_once(path)
    if path == "data/scripts/lib/utilities.lua" then return end
    if not loadedOnce[path] then loadedOnce[path] = rawDofile(path) or true end
    return loadedOnce[path]
end

local function makeEntity(file, x, y)
    local id = nextEntityId
    nextEntityId = nextEntityId + 1
    local kind = file:match("items/(primary_[a-z]+)%.xml$")
    local e = {
        id = id, alive = true, file = file,
        x = x or 0, y = y or 0, rot = 0, sx = 1, sy = 1,
        parent = 0, children = {},
        tags = { wand = true, nh_primary_weapon = true },
        comps = {},
    }
    if kind then
        e.tags["noita_hideout_" .. kind] = true
        e.comps[#e.comps + 1] = { type = "ItemComponent", tags = {}, vals = { is_pickable = true, ui_sprite = "mods/noita_hideout/files/items/" .. kind .. ".png" } }
        e.comps[#e.comps + 1] = { type = "SpriteComponent", tags = { enabled_in_hand = true }, vals = { visible = true, image_file = "mods/noita_hideout/files/items/" .. kind .. ".png", has_special_scale = true, special_scale_x = 0.25, special_scale_y = 0.25, offset_x = 36, offset_y = 34 } }
        e.comps[#e.comps + 1] = { type = "VariableStorageComponent", tags = { nh_magazine = true }, vals = { name = kind, value_int = 30, value_float = 0 } }
        e.comps[#e.comps + 1] = { type = "VariableStorageComponent", tags = { nh_primary_gene = true }, vals = { name = "nh_primary_gene", value_string = "0|0|0|0|||", value_bool = false } }
        e.comps[#e.comps + 1] = { type = "AbilityComponent", tags = {}, vals = { mana = 30, mana_max = 30 } }
        e.comps[#e.comps + 1] = { type = "HotspotComponent", tags = { shoot_pos = true }, vals = { offset = { 9.5, -2 } } }
    end
    entities[id] = e
    return id
end

local function parseTags(s)
    local t = {}
    for w in tostring(s or ""):gmatch("[^,%s]+") do t[w] = true end
    return t
end

function EntityLoad(file, x, y) return makeEntity(file, x, y) end
function EntityGetIsAlive(id) return entities[id] ~= nil and entities[id].alive end
function EntityKill(id) if entities[id] then entities[id].alive = false end end
function EntityHasTag(id, tag) return entities[id] and entities[id].tags[tag] == true or false end
function EntityAddTag(id, tag) if entities[id] then entities[id].tags[tag] = true end end
function EntityGetTransform(id) local e = entities[id]; return e.x, e.y, e.rot, e.sx, e.sy end
function EntitySetTransform(id, x, y, r, sx, sy)
    local e = entities[id]
    if e then e.x, e.y, e.rot, e.sx, e.sy = x, y, r or 0, sx or 1, sy or 1 end
end
function EntityApplyTransform(id, x, y, r, sx, sy) EntitySetTransform(id, x, y, r, sx, sy) end
function EntityGetParent(id) return entities[id] and entities[id].parent or 0 end
function EntityGetRootEntity(id)
    local cur = id
    while entities[cur] and entities[cur].parent and entities[cur].parent ~= 0 do cur = entities[cur].parent end
    return cur
end
function EntityAddChild(p, c)
    if entities[p] and entities[c] then
        entities[c].parent = p
        table.insert(entities[p].children, c)
    end
end
function EntityRemoveFromParent(c)
    if entities[c] then entities[c].parent = 0 end
end
function EntityGetAllChildren(p, tag)
    local out = {}
    for _, c in ipairs((entities[p] and entities[p].children) or {}) do
        if entities[c] and entities[c].alive and (not tag or entities[c].tags[tag]) then out[#out + 1] = c end
    end
    return out
end
function EntityGetComponentIncludingDisabled(id, ctype, tag)
    local e = entities[id]
    if not e then return nil end
    local out = {}
    for _, c in ipairs(e.comps) do
        if c.type == ctype and (not tag or c.tags[tag]) then out[#out + 1] = c end
    end
    return #out > 0 and out or nil
end
function EntityGetFirstComponentIncludingDisabled(id, ctype, tag)
    local list = EntityGetComponentIncludingDisabled(id, ctype, tag)
    return list and list[1] or nil
end
function EntityAddComponent2(id, ctype, vals)
    local e = entities[id]
    local c = { type = ctype, tags = parseTags(vals and vals._tags), vals = {} }
    for k, v in pairs(vals or {}) do if k ~= "_tags" then c.vals[k] = v end end
    e.comps[#e.comps + 1] = c
    return c
end
function EntityRemoveComponent(id, comp)
    local e = entities[id]
    for i, c in ipairs(e.comps) do if c == comp then table.remove(e.comps, i); return end end
end
function EntitySetComponentIsEnabled() end
function EntitySetComponentsWithTagEnabled() end
function ComponentHasTag(c, tag) return c and c.tags and c.tags[tag] == true end
function ComponentGetValue2(c, k)
    local v = c and c.vals and c.vals[k]
    if type(v) == "table" then return v[1], v[2] end
    return v
end
function ComponentSetValue2(c, k, v1, v2)
    if not c then return end
    if v2 ~= nil then c.vals[k] = { v1, v2 } else c.vals[k] = v1 end
end
function GameGetAllInventoryItems() return {} end
function EntityGetName() return "" end

-- Minimal ModImage mock to verify virtual in-memory sprite tinting!
local virtualImages = {}
local nextImgId = 1
function ModImageMakeEditable(path, w, h)
    if virtualImages[path] then
        local im = virtualImages[path]
        return im.id, im.w, im.h
    end
    local iw = (w and w > 0) and w or 112
    local ih = (h and h > 0) and h or 56
    local pixels = {}
    -- Seed 2 grayscale mask pixels on source action/glow masks
    if path:find("_action%.png$") or path:find("_glow%.png$") then
        pixels["32,18"] = 0xFFFFFFFF -- full white alpha=255
        pixels["49,11"] = 0xFFCCCCCC -- light gray alpha=255
    end
    local im = { id = nextImgId, path = path, w = iw, h = ih, pixels = pixels, writes = 0 }
    nextImgId = nextImgId + 1
    virtualImages[path] = im
    virtualImages[im.id] = im
    return im.id, iw, ih
end
function ModImageGetPixel(id, x, y)
    local im = virtualImages[id]
    return (im and im.pixels[x .. "," .. y]) or 0
end
function ModImageSetPixel(id, x, y, col)
    local im = virtualImages[id]
    if im then
        im.pixels[x .. "," .. y] = col
        im.writes = im.writes + 1
    end
end

dofile("mods/noita_hideout/files/store.lua")
dofile("mods/noita_hideout/files/potion.lua")
dofile("mods/noita_hideout/files/transfers.lua")
NHPrimaryWeapons.registerItems()

local function freshProfile()
    settings, flags, globals = {}, {}, {}
    local s = assert(NHStore.load())
    NHStore.newRun(s)
    assert(NHStore.commit(s))
    return assert(NHStore.load())
end

-- === 1. Five Ballistic Chassis, Display HP Calibration & 4-Rail 4+4 Material Symmetry ===
do
    assert(#NHPrimaryWeapons.order == 5)
    local expected = {
        primary_ar  = { dmg = 10, pellets = 1, ratio = 3, mastery = "rifle", reloadType = "mag" },
        primary_smg = { dmg = 6,  pellets = 1, ratio = 4, mastery = "smg",   reloadType = "mag" },
        primary_sg  = { dmg = 6,  pellets = 7, ratio = 1, mastery = "sg",    reloadType = "shell" },
        primary_sr  = { dmg = 42, pellets = 1, ratio = 1, mastery = "sr",    reloadType = "mag" },
        primary_lmg = { dmg = 9,  pellets = 1, ratio = 3, mastery = "lmg",   reloadType = "mag" },
    }
    for kind, ex in pairs(expected) do
        local def = assert(NHPrimaryWeapons.chassis[kind], "Missing chassis " .. kind)
        assert(def.canvasW == 112 and def.canvasH == 56 and def.worldScale == 0.18, "Expected 112x56 @ 0.18x for " .. kind)
        assert(def.damage == ex.dmg and def.pellets == ex.pellets and def.ammoRatio == ex.ratio)
        assert(def.mastery == ex.mastery and def.reloadType == ex.reloadType)
        local st0 = NHPrimaryWeapons.stats(kind, nil)
        assert(st0.damage == ex.dmg and st0.pellets == ex.pellets and st0.ammoRatio == ex.ratio)
    end

    -- Propellant increases damage/pierce AND recoil; Action increases RPM & lowers recoil;
    -- Barrel lowers spread/recoil & boosts speed; Magazine Lv4-5 boosts capacity & ammoRatio!
    local ar0 = NHPrimaryWeapons.stats("primary_ar", { p = 0, a = 0, b = 0, m = 0 })
    local arProp = NHPrimaryWeapons.stats("primary_ar", { p = 5, a = 0, b = 0, m = 0 })
    assert(arProp.damage > ar0.damage * 2.2 and arProp.pierce == 3 and arProp.shotClimb > ar0.shotClimb * 1.65)
    local arBalanced = NHPrimaryWeapons.stats("primary_ar", { p = 5, a = 5, b = 5, m = 5 })
    assert(arBalanced.wait < ar0.wait and arBalanced.rpm > ar0.rpm)
    assert(arBalanced.shotClimb < arProp.shotClimb, "Action + Barrel must tame Propellant recoil")
    assert(arBalanced.baseSpread < ar0.baseSpread and arBalanced.speed > ar0.speed)
    assert(arBalanced.magazine > ar0.magazine and arBalanced.ammoRatio > ar0.ammoRatio)

    -- Shotgun propellant Lv5 adds +2 pellets (7 -> 9)
    local sg5 = NHPrimaryWeapons.stats("primary_sg", { p = 5 })
    assert(sg5.pellets == 9, "Expected SG Lv5 propellant to add +2 pellets")

    -- Verify 1:1 mirror of all 8 mod materials across the 4 rails
    local seenStd, seenMeta = {}, {}
    for _, name in ipairs(NHPrimaryWeapons.trackOrder) do
        local trk = NHPrimaryWeapons.tracks[name]
        assert(NHMaterials.types[trk.stdMat] and not NHMaterials.types[trk.stdMat].isMeta)
        assert(NHMaterials.types[trk.metaMat] and NHMaterials.types[trk.metaMat].isMeta)
        seenStd[trk.stdMat] = true
        seenMeta[trk.metaMat] = true
    end
    local cStd, cMeta = 0, 0
    for _ in pairs(seenStd) do cStd = cStd + 1 end
    for _ in pairs(seenMeta) do cMeta = cMeta + 1 end
    assert(cStd == 4 and cMeta == 4, "4 tracks must mirror all 4 standard + 4 metamaterials 1:1")

    -- Verify 19 total modules: 8 Slot A (incl. 聚合诱发弹头), 6 Slot B (incl. 消音), 5 Slot C
    assert(#NHPrimaryWeapons.moduleOrder.slotA == 8)
    assert(#NHPrimaryWeapons.moduleOrder.slotB == 6)
    assert(#NHPrimaryWeapons.moduleOrder.slotC == 5)
    assert(NHPrimaryWeapons.modules.slotA.payload_fusion.zh == "聚合诱发弹头")
    assert(NHPrimaryWeapons.modules.slotB.ballistics_suppressor ~= nil)
end
print("1. Chassis specs, 112x56@0.18x dimensions, 4-rail 4+4 symmetry, and 19 modules passed.")

-- === 2. Weapon Station 3-Tier Expansion (progression.lua) & Facility Gating ===
do
    local s = freshProfile()
    -- Lv 0 -> 1: vanilla materials only (gunpowder 150 + oil 100)
    s.materials.gunpowder = 150
    s.materials.oil = 100
    assert(NHStore.buyUpgrade(s, { id = "grenade", level = 0 }))
    assert(NHStore.level(s, "grenade") == 1)
    assert(NHPrimaryWeapons.maxTrackLevel(1) == 2)

    -- Lv 1 -> 2: vanilla + 4 standard materials in s.resources
    local menu1 = NHStore.progressMenu(s, "zh")
    local gRow
    for _, r in ipairs(menu1.expansion) do if r.id == "grenade" then gRow = r; break end end
    assert(gRow and not gRow.maxed and not gRow.canBuy and #gRow.costs == 7)
    s.materials.gunpowder = 300; s.materials.oil = 200; s.materials.sand = 200
    s.resources.mat_metal = 30; s.resources.mat_ceramic = 30; s.resources.mat_resin = 20; s.resources.mat_bioactive = 20
    assert(NHStore.buyUpgrade(s, { id = "grenade", level = 1 }))
    assert(NHStore.level(s, "grenade") == 2)
    assert((s.resources.mat_metal or 0) == 0 and (s.resources.mat_bioactive or 0) == 0)
    assert(NHPrimaryWeapons.maxTrackLevel(2) == 3)

    -- Lv 2 -> 3: vanilla + 4 metamaterials in s.resources
    s.materials.gunpowder = 450; s.materials.oil = 300; s.materials.sand = 300
    s.resources.mat_metametal = 4; s.resources.mat_metaceramic = 4; s.resources.arcane_scrap = 4; s.resources.container_scrap = 4
    assert(NHStore.buyUpgrade(s, { id = "grenade", level = 2 }))
    assert(NHStore.level(s, "grenade") == 3)
    assert(NHPrimaryWeapons.maxTrackLevel(3) == 5)
    local menu3 = NHStore.progressMenu(s, "en")
    for _, r in ipairs(menu3.expansion) do
        if r.id == "grenade" then assert(r.maxed and not r.canBuy) end
    end
    assert(NHStore.commit(s))

    -- Verify strict build gating per Weapon Station level
    local ok0 = NHPrimaryWeapons.canBuildAtLevel({ p = 0 }, 0)
    assert(not ok0)
    assert(NHPrimaryWeapons.canBuildAtLevel({ p = 2, a = 2, slotA = "payload_fire" }, 1))
    assert(not NHPrimaryWeapons.canBuildAtLevel({ p = 3 }, 1))
    assert(not NHPrimaryWeapons.canBuildAtLevel({ slotB = "ballistics_suppressor" }, 1))
    assert(NHPrimaryWeapons.canBuildAtLevel({ p = 3, slotA = "payload_fission", slotB = "ballistics_suppressor" }, 2))
    assert(not NHPrimaryWeapons.canBuildAtLevel({ p = 4 }, 2))
    assert(not NHPrimaryWeapons.canBuildAtLevel({ slotC = "tactical_ub_grenade" }, 2))
    assert(NHPrimaryWeapons.canBuildAtLevel({ p = 5, a = 5, b = 5, m = 5, slotA = "payload_fusion", slotB = "ballistics_hv", slotC = "tactical_stabilizer" }, 3))
end
print("2. Weapon Station 3-tier expansion (vanilla -> std -> meta) and build gating passed.")

-- === 3. Procedural Naming, 112x56 Layered Assembly, Virtual Tint Baking & World Visuals ===
do
    local stockNameZh = NHPrimaryWeapons.displayName("primary_ar", nil, "zh")
    assert(stockNameZh == "AR-0 制式突击步枪", "Got: " .. stockNameZh)
    local customBuild = { p = 4, a = 2, b = 3, m = 2, slotA = "payload_fission", slotB = "ballistics_ricochet" }
    local nameZh = NHPrimaryWeapons.displayName("primary_ar", customBuild, "zh")
    local nameEn = NHPrimaryWeapons.displayName("primary_ar", customBuild, "en")
    assert(nameZh == "AR-4X 裂解跳弹步枪", "Got: " .. nameZh)
    assert(nameEn:find("^AR%-4X "), "Got: " .. nameEn)

    local maxBuild = { p = 5, a = 5, b = 5, m = 5, slotA = "payload_fusion", slotB = "ballistics_hv", slotC = "tactical_stabilizer" }
    local maxName = NHPrimaryWeapons.displayName("primary_lmg", maxBuild, "zh")
    local qMax = NHPrimaryWeapons.quality(maxBuild)
    assert(maxName:find("^MG%-5EX "), "Got: " .. maxName)
    assert(qMax.id == "masterwork")

    -- Bake in-memory virtual tinted action/glow sprites via ModImage API
    assert(NHPrimaryWeapons.bakeWorldSprites() == true)
    assert(virtualImages["mods/noita_hideout/files/items/primary/_tinted/ar_action_3.png"].writes == 2)
    assert(virtualImages["mods/noita_hideout/files/items/primary/_tinted/lmg_glow_payload_fusion.png"].writes == 2)

    local layers, tipX, muzzleY = NHPrimaryWeapons.layers("primary_sr", maxBuild)
    assert(#layers == 7, "Max build should produce all 7 layers (mag, barrel, base, action, glow, muzzle, tactical)")
    assert(layers[4].worldImage:find("_tinted/sr_action_3%.png$"))
    assert(layers[5].worldImage:find("_tinted/sr_glow_payload_fusion%.png$") and layers[5].emissive == true)
    assert(layers[6].w == 32 and layers[6].h == 16 and layers[6].ox == 104 and layers[6].oy == 14)
    assert(layers[7].w == 32 and layers[7].h == 20)
    assert(tipX == 104 + 29 and muzzleY == 22)

    -- Entity restore + layered world SpriteComponent mount + gene capture round-trip!
    local rec = NHPrimaryWeapons.item("primary_sr", maxBuild, { rounds = 6, ammoCarry = 0.5 })
    local ent = assert(NHPrimaryWeapons.restore(rec, 10, 20))
    local layerComps = EntityGetComponentIncludingDisabled(ent, "SpriteComponent", "nh_primary_layer")
    assert(layerComps and #layerComps == 7, "Expected 7 mounted world SpriteComponents")
    assert(ComponentGetValue2(layerComps[1], "special_scale_x") == 0.18)
    assert(ComponentGetValue2(layerComps[6], "offset_x") == 29 - 104, "Muzzle offset_x must align to grip - ox")
    local hs = EntityGetFirstComponentIncludingDisabled(ent, "HotspotComponent", "shoot_pos")
    local fx, fy = ComponentGetValue2(hs, "offset")
    assert(math.abs(fx - (tipX - 29) * 0.18) < 0.001 and math.abs(fy - (22 - 32) * 0.18) < 0.001)

    local captured = assert(NHPrimaryWeapons.capture(ent))
    assert(captured.kind == "primary_sr" and captured.rounds == 6 and math.abs(captured.ammoCarry - 0.5) < 0.001)
    assert(NHPrimaryWeapons.encodeGene(captured.build) == NHPrimaryWeapons.encodeGene(maxBuild))
end
print("3. Procedural naming, 112x56 layered descriptors, ModImage tint baking, and entity round-trip passed.")

-- === 4. Atomic Forge (craftPrimary) + 5% Gold-Fee Lossless Salvage (Crafted & Random Looted) ===
do
    local s = freshProfile()
    s.levels.grenade = 3
    local build = { p = 4, a = 3, b = 4, m = 4, slotA = "payload_fusion", slotB = "ballistics_suppressor", slotC = "tactical_ub_grenade" }
    local expectedCost, sellValue, expectedFee = NHPrimaryWeapons.buildCost("primary_ar", build)
    assert(sellValue > 0 and expectedFee == math.max(10, math.floor(sellValue * 0.05 + 0.5)))

    -- Reject when resources insufficient
    local okNoRes = NHStore.craftPrimary(s, { kind = "primary_ar", build = build })
    assert(not okNoRes)

    -- Fund exact resources + 50 extra each
    local initialStock = {}
    for k, amt in pairs(expectedCost) do
        s.resources[k] = amt + 50
        initialStock[k] = amt + 50
    end
    local okCraft, slot, forged = NHStore.craftPrimary(s, { kind = "primary_ar", build = build })
    assert(okCraft and slot == 1 and forged.kind == "primary_ar")
    assert(NHStore.commit(s))
    for k, amt in pairs(expectedCost) do
        assert(s.resources[k] == initialStock[k] - amt, "Exact deduction failed for " .. k)
    end
    local row = s.warehouse[assert(NHStore.slotIndex(s, "warehouse", slot, "primary_ar"))]

    -- Salvage rejected when Salvage Bench Lv 0
    local okNoBench, errNoBench = NHStore.salvagePrimary(s, { id = row.id, kind = "primary_ar", slot = slot })
    assert(not okNoBench and errNoBench == "Facility is locked.")

    -- Build Salvage Bench -> rejected when bankGold < fee
    s.levels.salvage = 1
    local okNoGold, errNoGold = NHStore.salvagePrimary(s, { id = row.id, kind = "primary_ar", slot = slot })
    assert(not okNoGold and errNoGold == "Not enough stored gold.")

    -- Pay exact 5% fee -> 100% lossless refund of every single material AND spell essence!
    s.bankGold = expectedFee + 100
    local okSalv, quote = NHStore.salvagePrimary(s, { id = row.id, kind = "primary_ar", slot = slot })
    assert(okSalv and quote.goldFee == expectedFee)
    assert(s.bankGold == 100, "Exact 5% gold fee must be deducted from bankGold")
    assert(#s.warehouse == 0)
    for k, beforeAmt in pairs(initialStock) do
        assert(s.resources[k] == beforeAmt, "100% lossless refund mismatch for " .. k)
    end
    assert(NHStore.commit(s))

    -- Random looted primary weapon also validates, adds to backpackRiskValue, and dismantles at 5% fee!
    local seq = 0
    local rng = function() seq = (seq * 37 + 13) % 97; return seq / 97 end
    local lootGun = NHPrimaryWeapons.generateLoot("classified", rng)
    assert(NHPrimaryWeapons.valid(lootGun) and lootGun.looted == true)
    s.gearBackpack = { id = s.nextItemId, item = { kind = "backpack_1", name = "$nh_hideout_backpack_1", icon = NHBackpacks.types.backpack_1.icon } }
    s.nextItemId = s.nextItemId + 1
    s.backpack[1] = { id = s.nextItemId, slot = 1, item = lootGun }
    s.nextItemId = s.nextItemId + 1
    local lootQ = NHPrimaryWeapons.salvageQuote(lootGun)
    assert(NHStore.backpackRiskValue(s) == math.max(0, lootQ.sellValue - lootQ.goldFee))

    -- Move looted gun into warehouse and dismantle for 5% gold fee
    s.warehouse[1] = { id = s.backpack[1].id, slot = 1, item = lootGun }
    s.backpack = {}
    s.bankGold = lootQ.goldFee + 50
    local okLootSalv = NHStore.salvage(s, { id = s.warehouse[1].id, kind = lootGun.kind, slot = 1, mode = "primary" })
    assert(okLootSalv and s.bankGold == 50 and #s.warehouse == 0)
    assert(NHStore.commit(s))
end
print("4. Atomic forging and 5% gold-fee lossless salvage (crafted + random looted) passed.")

-- === 5. Bay 7 Equip, Tactical Mode Layered Pose, Rescue Crate & True Death ===
do
    local s = freshProfile()
    local ar = NHPrimaryWeapons.item("primary_ar", { p = 3, b = 3, slotB = "ballistics_suppressor" })
    s.warehouse[1] = { id = s.nextItemId, slot = 1, item = ar }
    s.nextItemId = s.nextItemId + 1
    local arId = s.warehouse[1].id

    -- Equip from Warehouse into weaponPrimary (Bay 7)
    assert(NHShields.slot("primary_ar") == 7 and NHShields.field("primary_ar") == "weaponPrimary")
    assert(NHShields.move(s, { source = "warehouse", destination = "gear", kind = "primary_ar", from = 1, entity = arId }))
    assert(s.weaponPrimary and s.weaponPrimary.id == arId and #s.warehouse == 0)
    assert(NHStore.commit(s))

    -- Tactical Mode draw mounts all layered SpriteComponents & flips all layers cleanly on aim left!
    local tac = dofile("mods/noita_hideout/files/tactical_runtime.lua")
    local player = makeEntity("player.xml", 100, 100)
    entities[player].tags.player_unit = true
    EntityAddComponent2(player, "SpriteComponent", { _tags = "character", z_index = 0.60 })
    local arm = makeEntity("player_arm.xml", 100, 100)
    entities[arm].tags.player_arm_r = true
    EntityAddComponent2(arm, "SpriteComponent", { z_index = 0.59 })
    EntityAddChild(player, arm)
    function EntityGetHotspot() return 100, 96 end
    NHProducts = NHProducts or { icons = {}, aim = function() return -1, 0, 50 end }
    assert(tac.forceDraw(s, player, "weaponPrimary"))
    local held = assert(tac.activeWeapon(player))
    local heldLayers = EntityGetComponentIncludingDisabled(held, "SpriteComponent", "nh_primary_layer")
    assert(heldLayers and #heldLayers == 6, "Expected 6 held layers for T3 AR + suppressor")
    local prevZ = 1.0
    for _, sp in ipairs(heldLayers) do
        assert(ComponentGetValue2(sp, "special_scale_y") == -0.18, "All held layers must flip special_scale_y=-0.18 when aiming left")
        local z = ComponentGetValue2(sp, "z_index")
        assert(z > 0.59 and z < 0.60, "All held layers must sit strictly behind player_arm_r (0.59) and in front of body (0.60), got " .. tostring(z))
        assert(z < prevZ, "Later weapon layers must stack strictly in front of earlier layers")
        prevZ = z
    end
    local view = tac.view(s, player)
    assert(view.slots[1].bay == "weaponPrimary" and view.slots[1].reserved == false and view.slots[1].kind == "primary_ar" and view.slots[1].rounds == 30)
    tac.exitMode(s, player)

    -- Rescue packs weaponPrimary into Lost Loadout Crate; Data Link stays safe!
    s.gearLink = { id = s.nextItemId, item = { kind = "data_link", remaining = 3 } }
    s.nextItemId = s.nextItemId + 1
    local crateId = assert(NHDeathDrop.packRescueCrate(s, 320, 480))
    assert(s.weaponPrimary == nil and s.gearLink ~= nil)
    assert(s.lostCrates[crateId].gear.weaponPrimary.id == arId)
    local recovered = NHDeathDrop.lootAll(s, crateId)
    assert(recovered and s.weaponPrimary and s.weaponPrimary.id == arId)
    assert(NHPrimaryWeapons.encodeGene(s.weaponPrimary.item.build) == NHPrimaryWeapons.encodeGene(ar.build))
    assert(NHStore.commit(s))

    -- True Death (endRun) permanently clears weaponPrimary while preserving Data Link & Bank
    s.bankGold = 777
    NHStore.endRun(s, s.runSerial)
    assert(s.weaponPrimary == nil and s.gearLink ~= nil and s.bankGold == 777)
    assert(NHStore.commit(s))
end
print("5. Bay 7 equip, Tactical Mode 0.18x multi-layer aiming flip & hand-in-front z_index, rescue crate & true death passed.")

-- === 6. New Weapon Mastery Categories (smg, sg, sr, lmg + rifle reuse) ===
do
    local s = freshProfile()
    NHStore.mastery.bind(s)
    GlobalsSetValue("noita_hideout_run_v1", s.profile .. "/" .. s.runSerial)
    for kind, fam in pairs({ primary_ar = "rifle", primary_smg = "smg", primary_sg = "sg", primary_sr = "sr", primary_lmg = "lmg" }) do
        assert(NHStore.mastery.family[kind] == fam)
        NHStore.mastery.earn(kind, 75)
        assert(NHStore.mastery.rank(kind) == 1, "Expected Lv1 mastery for " .. kind)
    end
    NHStore.mastery.sync(s)
    assert(NHStore.commit(s))
    local reloaded = assert(NHStore.load())
    for _, fam in ipairs({ "rifle", "smg", "sg", "sr", "lmg" }) do
        assert(reloaded.weaponMastery[fam] == 75)
    end
end
print("6. Mastery families (rifle reuse + smg/sg/sr/lmg) persistence passed.")

-- === 7. Gunsmith UI Tab, Layered Preview Rendering & Forge Dispatch ===
do
    local clickIds, drawnImgs, drawnTexts = {}, {}, {}
    function GuiCreate() return 1 end
    function GuiStartFrame() drawnImgs, drawnTexts = {}, {} end
    function GuiOptionsAdd() end
    function GuiOptionsAddForNextWidget() end
    function GuiImageNinePiece() end
    function GuiIdPush() end
    function GuiIdPop() end
    function GuiZSet() end
    function GuiZSetForNextWidget() end
    function GuiColorSetForNextWidget() end
    function GuiTooltip() end
    function GuiGetScreenDimensions() return 1280, 720 end
    function GuiGetImageDimensions(_, path)
        if tostring(path):find("primary/") then
            if tostring(path):find("addon_muzzle") then return 32, 16 end
            if tostring(path):find("addon_c_") then return 32, 20 end
            return 112, 56
        end
        return 20, 20
    end
    function GuiGetTextDimensions(_, txt, sc)
        local chars = select(2, tostring(txt or ""):gsub("[^\128-\191]", ""))
        return chars * 5 * (sc or 1), 9 * (sc or 1)
    end
    function GuiImage(_, id, x, y, path, a, sx)
        drawnImgs[#drawnImgs + 1] = { id = id, x = x, y = y, path = path, a = a, sx = sx }
    end
    function GuiText(_, x, y, txt) drawnTexts[#drawnTexts + 1] = { x = x, y = y, text = txt } end
    function GuiButton(_, id, x, y, txt)
        drawnTexts[#drawnTexts + 1] = { id = id, x = x, y = y, text = txt }
        return clickIds[id] == true
    end
    function GuiGetPreviousWidgetInfo() return false, false, false, 0, 0, 0, 0, 0, 0, 0, 0 end
    function InputIsMouseButtonDown() return false end
    function InputIsMouseButtonJustDown() return false end
    function InputIsMouseButtonJustUp() return false end
    function InputIsKeyDown() return false end
    function InputGetMousePosOnScreen() return 0, 0 end
    function GameGetCameraBounds() return 0, 0, 640, 360 end
    function DEBUG_GetMouseWorld() return 0, 0 end
    function GameIsInventoryOpen() return true end

    NHProducts = NHProducts or { icons = {} }
    NHPerks = { enabled = false, panelSpace = function() return 0 end, draw = function() end }
    NHSpells = NHSpells or {}
    dofile("mods/noita_hideout/files/ui.lua")

    local dispatched = {}
    local function dispatch(action, arg) dispatched[#dispatched + 1] = { action = action, arg = arg } end

    local baseModel = {
        open = true, near = true, mode = "case", lang = "zh", revision = 1, capacity = 4,
        backpackCapacity = 0, backpack_loot = {}, secure_loot = {}, native_slots = {},
        warehouse = { wand = {} }, warehouse_capacity = { wand = 48, spell = 48, containers = 48, supplies = 48, equipment = 48, collection = 48, industrial = 96, materials = 16 },
        gear = {}, maxUses = 5, showWarehouse = true, salvage_enabled = true,
        weaponStationLevel = 3, warehouseWandFull = false, bankGold = 500,
        resources = { mat_metal = 200, mat_ceramic = 200, mat_resin = 200, mat_bioactive = 200,
            mat_metametal = 20, mat_metaceramic = 20, arcane_scrap = 20, container_scrap = 20,
            essence_fire = 500, essence_force = 500, essence_cutting = 500 },
        progression = { expansion = {}, upgrade = {} },
        recipes = {}, shopGoods = {}, essences = {}, materials = {}, docks = {},
    }

    -- Prime one frame, then unfold Hideout (211), then click Gunsmith tab (227)
    NHUI.draw(baseModel, dispatch)
    clickIds = { [211] = true }
    NHUI.draw(baseModel, dispatch)
    clickIds = { [227] = true }
    NHUI.draw(baseModel, dispatch)
    -- Render Gunsmith tab: verify 112x56 layered preview sprites, single scrollbar, zero top-overflow, and pinned Forge!
    local panelTop = nil
    clickIds = {}
    NHUI.draw(baseModel, dispatch)
    local sawPrimaryLayer, sawForge, scrollBarCount = false, false, 0
    for _, im in ipairs(drawnImgs) do
        if im.id == 210 then panelTop = im.y end
        if im.id == 7102 then scrollBarCount = scrollBarCount + 1 end
        if tostring(im.path):find("items/primary/ar_base%.png", 1, false) then sawPrimaryLayer = true end
    end
    assert(sawPrimaryLayer, "Gunsmith tab must render live layered 112x56 weapon preview")
    assert(scrollBarCount <= 1, "Gunsmith tab must draw at most ONE scrollbar, got " .. tostring(scrollBarCount))
    for _, t in ipairs(drawnTexts) do
        if t.id == 8710 then
            sawForge = true
            assert(not tostring(t.text):find("→", 1, true), "Forge button must not use unsupported Unicode arrow glyph")
        end
        if panelTop and t.id and t.id >= 8600 then
            assert(t.y >= panelTop, "Gunsmith widget " .. tostring(t.id) .. " overflowed above panel top!")
        end
    end
    assert(sawForge, "Pinned Forge primary button (8710) must always be visible")

    -- Click Propellant [+] (8656) and Slot A [>] (8686), then verify scrolled-down layout keeps Forge pinned & zero overflow!
    clickIds = { [8656] = true, [8686] = true }
    NHUI.draw(baseModel, dispatch)
    assert(NHUI.gunsmithState().build.p == 1 and NHUI.gunsmithState().build.slotA == "payload_ap",
        "got p=" .. tostring(NHUI.gunsmithState().build.p) .. " slotA=" .. tostring(NHUI.gunsmithState().build.slotA))

    -- Simulate scrolling down with mouse wheel over the Gunsmith scroll area: Forge (8710) must stay pinned & NO row above panelTop!
    local prevWheelDown = InputIsMouseButtonJustDown
    local scrollClicks = 0
    function InputIsMouseButtonJustDown(btn)
        if btn == 5 and scrollClicks < 6 then scrollClicks = scrollClicks + 1; return true end
        return false
    end
    local prevMouseWorld = DEBUG_GetMouseWorld
    function DEBUG_GetMouseWorld() return 320, 260 end
    clickIds = {}
    for _ = 1, 6 do
        frame = frame + 1
        NHUI.draw(baseModel, dispatch)
    end
    InputIsMouseButtonJustDown = prevWheelDown
    DEBUG_GetMouseWorld = prevMouseWorld
    local postScrollForge, postScrollBars = false, 0
    for _, im in ipairs(drawnImgs) do
        if im.id == 7102 then postScrollBars = postScrollBars + 1 end
    end
    assert(postScrollBars <= 1, "Scrolled Gunsmith tab must still have only ONE scrollbar, got " .. tostring(postScrollBars))
    for _, t in ipairs(drawnTexts) do
        if t.id == 8710 then postScrollForge = true end
        if panelTop and t.id and t.id >= 8600 then
            assert(t.y >= panelTop, "Scrolled Gunsmith widget " .. tostring(t.id) .. " overflowed above panel top!")
        end
    end
    assert(postScrollForge, "Pinned Forge button (8710) must remain visible after scrolling")

    clickIds = { [8710] = true }
    NHUI.draw(baseModel, dispatch)
    assert(#dispatched == 1 and dispatched[1].action == "craft_primary")
    assert(dispatched[1].arg.kind == "primary_ar" and dispatched[1].arg.build.p == 1 and dispatched[1].arg.build.slotA == "payload_ap")
end
print("7. Gunsmith Workshop UI tab, live 112x56 layered preview, and Forge dispatch passed.")
print("ALL PRIMARY GUNSMITH PHASE 1 SPECS PASSED!")
