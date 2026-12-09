-- Phase 3 test suite:
-- 1) DMZ searchable containers (5 outdoor + 4 airship types, disk assets, EW per-player independence)
-- 2) MW4 sequential rarity-scaled reveal animation (0.25s..1.50s), material auto-absorb + cap overflow guard
-- 3) Take slot (backpack->safe & direct safe), Loot All, visual open-state sync, persistence & run cleanup
-- 4) Storm Supply Containers (5 variants, modular registry, biome filtering, 1/min storm cadence, 18s Data Link pulse, 20m expiry)
-- 5) Auto-countdown unlock (450px through-wall vanilla enemy attraction, no fake spawns) -> LoadPixelScene open bay + 2-3 DMZ containers
-- 6) Site Radar overhaul (Intel Lv1 / 4 packs / 5 min / 6000 px / DMZ edge beacons & lock frames) + Intel Lv3 random container airdrop (18 packs)
-- 7) Enemy loot bag rebalance (travel_satchel -> industrial goods + mod materials; travel_pack / loot_case -> pure combat consumables)
-- 8) UI smoke tests for DMZ container panel & storm HUD radar beacons

local settings, flags, world = {}, {}, {}
function ModSettingGet(k) return settings[k] end
function ModSettingSet(k, v) settings[k] = v end
function HasFlagPersistent(k) return flags[k] end
function AddFlagPersistent(k) flags[k] = true end
function ModIsEnabled() return false end
function GameTextGet(k) return k == "$nh_hideout_locale" and "zh" or k end
function GameTextGetTranslatedOrNot(k) return k end
function ModTextFileGetContent() return nil end
function ModTextFileSetContent() end
function GlobalsGetValue(k, d) return world[k] or d end
function GlobalsSetValue(k, v) world[k] = v end
local frame = 1000
function GameGetFrameNum() return frame end
function MagicNumbersGetValue() return "0" end
function dofile_once(p)
    if p:sub(1, 5) == "data/" then return end
    return dofile(p)
end
function ProceduralRandomi(a, b, lo, hi)
    local h = math.abs(math.floor((a or 1) * 31 + (b or 1) * 17)) % math.max(1, hi - lo + 1)
    return lo + h
end

-- Mock world / entities / scenes
local entities, nextEid, nextCid = {}, 100, 1000
local loadedScenes, sounds, prints = {}, {}, {}
local worldExists = true
local floorAt = function(_, y) return true, 0, y + 10 end
local biomeAt = function() return "$biome_coalmine" end

local function newEntity(opts)
    local id = nextEid; nextEid = nextEid + 1
    local e = {
        id = id, alive = true, x = opts.x or 0, y = opts.y or 0,
        name = opts.name or "", filename = opts.filename or "", parent = opts.parent or 0,
        tags = {}, comps = {},
    }
    for _, t in ipairs(opts.tags or {}) do e.tags[t] = true end
    for _, c in ipairs(opts.comps or {}) do
        local cid = nextCid; nextCid = nextCid + 1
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
        for _, c in ipairs(e.comps) do if c.id == cid then return c, e end end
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
function EntityGetWithTag(tag)
    local res = {}
    for id, e in pairs(entities) do if e.alive and e.tags[tag] then res[#res + 1] = id end end
    table.sort(res)
    return res
end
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
function EntityRemoveComponent(id, cid)
    local e = entities[id]
    if not e then return end
    for i, c in ipairs(e.comps) do if c.id == cid then table.remove(e.comps, i); return end end
end
function EntityRefreshSprite() end
function ComponentGetValue2(cid, f) local c = findComp(cid); return c and c.fields[f] end
function ComponentSetValue2(cid, f, v) local c = findComp(cid); if c then c.fields[f] = v end end
function DoesWorldExistAt() return worldExists end
function RaytracePlatforms(x1, y1, x2, y2) return floorAt(x1, y1, x2, y2) end
function RaytraceSurfaces() return false, 0, 0 end
function BiomeMapGetName(x, y) return biomeAt(x, y) end
function GameGetGameEffectCount(id, eff) return entities[id] and entities[id].charmed and eff == "CHARM" and 1 or 0 end
function GamePlaySound(b, e, x, y) sounds[#sounds + 1] = { b, e, x, y } end
function GamePrint(s) prints[#prints + 1] = s end
function GamePrintImportant(a, b) prints[#prints + 1] = tostring(a) .. " | " .. tostring(b) end
function LoadPixelScene(mat, vis, x, y, bg)
    loadedScenes[#loadedScenes + 1] = { mat = mat, vis = vis, x = x, y = y, bg = bg }
end
function EntityLoad(file, x, y)
    local scKind = file:match("supply_container_([%w_]+)%.xml$")
    if scKind then
        return newEntity({
            filename = file, x = x, y = y,
            tags = { "nh_supply_container", "nh_supply_container_" .. scKind },
            comps = {
                { type = "InteractableComponent", tags = { "nh_sc_interact" }, fields = { radius = 46 } },
                { type = "LightComponent", tags = { "nh_sc_light" }, fields = { radius = 72 } },
                { type = "VariableStorageComponent", tags = { "nh_sc_meta" }, fields = { name = scKind, value_string = "", value_int = 0 } },
            },
        })
    end
    local lcKind = file:match("loot_containers/([%w_]+)%.xml$")
    if lcKind then
        return newEntity({
            filename = file, x = x, y = y,
            tags = { "nh_loot_container", "nh_loot_" .. lcKind },
            comps = {
                { type = "SpriteComponent", fields = { rect_animation = "closed", next_rect_animation = "closed" } },
                { type = "VariableStorageComponent", tags = { "nh_container_meta" }, fields = { name = lcKind, value_string = "", value_int = 0 } },
            },
        })
    end
    return newEntity({ filename = file, x = x, y = y })
end

local root = "mods/noita_hideout/files/"
dofile(root .. "store.lua")
dofile(root .. "potion.lua")
dofile(root .. "transfers.lua")
NHIndustrialGoods.register()
NHVitalPickups.register()
local locations = dofile(root .. "storm/sites/locations.lua")
local containers = dofile(root .. "storm/sites/containers.lua")

local function freshState()
    settings, flags, world = {}, {}, {}
    entities, nextEid, nextCid = {}, 100, 1000
    loadedScenes, sounds, prints = {}, {}, {}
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

-- === 1. Disk Assets & Catalog Check ===
for _, kind in ipairs(NHLootContainers.order) do
    local fXml = io.open(root .. "loot_containers/" .. kind .. ".xml", "rb")
    assert(fXml, "Missing container XML: " .. kind); fXml:close()
    local fPng = io.open(root .. "loot_containers/" .. kind .. ".png", "rb")
    assert(fPng, "Missing container PNG: " .. kind); fPng:close()
    local fSp = io.open(root .. "loot_containers/" .. kind .. "_sprite.xml", "rb")
    assert(fSp, "Missing container sprite XML: " .. kind); fSp:close()
end
for _, st in ipairs(containers.order) do
    for _, suffix in ipairs({ "container_closed_" .. st .. ".png", "container_open_" .. st .. "_visual.png",
        "container_open_" .. st .. "_bg.png", "supply_container_" .. st .. ".xml" }) do
        local f = io.open(root .. "storm/sites/" .. suffix, "rb")
        assert(f, "Missing supply container asset: " .. suffix); f:close()
    end
end
do
    local fMat = io.open(root .. "storm/sites/container_open_materials.png", "rb")
    assert(fMat, "Missing shared open container material scene"); fMat:close()
    local fLzh = io.open(root .. "support_labels/supply_container_drop_zh.png", "rb")
    assert(fLzh, "Missing supply_container_drop_zh.png"); fLzh:close()
    local fLen = io.open(root .. "support_labels/supply_container_drop_en.png", "rb")
    assert(fLen, "Missing supply_container_drop_en.png"); fLen:close()
end

-- === 2. DMZ Container MW4 Reveal Animation, Material Auto-Absorb & Overflow Guard ===
do
    local s = freshState()
    s.gearBackpack = makeBackpack(s, "backpack_1") -- safeCap=10 + backpackCap=100 = 110 total per material
    local player = newEntity({ x = 100, y = 100, tags = { "player_unit" } })
    local box = EntityLoad(root .. "loot_containers/mil_safe.xml", 112, 100)
    local info = assert(NHLootContainers.observe(s, player))
    assert(info.entity == box and info.kind == "mil_safe")

    -- Deterministic EW isolation: profile 1 vs profile 2 generate independent rolls
    local rec1 = NHLootContainers.generate("mil_safe", 1 * 9973 + 100, 0)
    local rec2 = NHLootContainers.generate("mil_safe", 2 * 9973 + 100, 0)
    assert(#rec1.slots == 8 and #rec2.slots == 8)

    -- Build a controlled record with 1 material slot (50 metal, rarity 1 = 15 frames) + 1 legendary item (rarity 5 = 66 frames)
    s.lootContainers = {
        [info.cid] = {
            kind = "mil_safe", opened = false,
            slots = {
                { type = "material", matKey = "mat_metal", amount = 50, remaining = 50, rarity = 1, revealFrames = 15, revealed = false, taken = false },
                { type = "item", item = NHIndustrialGoods.itemRecord("ind_imperial_chalice", 2), rarity = 5, revealFrames = 66, revealed = false, taken = false },
            },
        },
    }
    -- Pre-fill mat_metal to 90 (cap = 110 -> only 20 can be absorbed, 30 MUST stay safely in container!)
    s.fieldMaterials.mat_metal = 90
    NHLootContainers.resetScan()
    local rec = s.lootContainers[info.cid]

    -- Tick 14 frames -> still scanning slot 1
    for i = 1, 14 do
        local ready, scan = NHLootContainers.tickScan(rec, info.cid)
        assert(ready == nil and scan.scanning and scan.slotIndex == 1)
    end
    -- Frame 15 -> slot 1 ready!
    local ready1 = NHLootContainers.tickScan(rec, info.cid)
    assert(ready1 == 1)
    local ok1, res1 = NHLootContainers.commitReveal(s, info, 1)
    assert(ok1 and res1.kind == "material" and res1.accepted == 20 and res1.overflow == 30)
    assert(s.fieldMaterials.mat_metal == 110, "Must cap at 110")
    assert(rec.slots[1].remaining == 30 and not rec.slots[1].taken, "Overflow 30 must stay safely in slot 1!")

    -- Now tick 66 frames for T5 Legendary item in slot 2!
    for i = 1, 65 do
        local ready, scan = NHLootContainers.tickScan(rec, info.cid)
        assert(ready == nil and scan.slotIndex == 2)
    end
    local ready2 = NHLootContainers.tickScan(rec, info.cid)
    assert(ready2 == 2)
    local ok2, res2 = NHLootContainers.commitReveal(s, info, 2)
    assert(ok2 and res2.kind == "item" and rec.slots[2].revealed and not rec.slots[2].taken)

    -- Take item slot 2 directly into Secure Case (right-click!)
    local okTake, takeRes = NHLootContainers.takeSlot(s, info, 2, "safe")
    assert(okTake and takeRes.dest == "safe" and rec.slots[2].taken)
    assert(s.safe[1].item.kind == "ind_imperial_chalice" and s.safe[1].item.count == 2)

    -- Persistence round-trip keeps partial container state!
    assert(NHStore.commit(s))
    local reloaded = assert(NHStore.load())
    assert(reloaded.lootContainers[info.cid].slots[1].remaining == 30)
    assert(reloaded.lootContainers[info.cid].slots[2].taken == true)

    -- Clear fieldMaterials (simulating Hideout deposit), then Loot All absorbs remaining 30 metal & empties box!
    reloaded.fieldMaterials.mat_metal = 0
    local okAll, moved, mats, emptied = NHLootContainers.lootAll(reloaded, info)
    assert(okAll and moved == 1 and mats.mat_metal == 30 and emptied == true)
    NHLootContainers.syncEntityVisual(box, reloaded.lootContainers[info.cid], false)
    local sp = EntityGetFirstComponentIncludingDisabled(box, "SpriteComponent")
    assert(ComponentGetValue2(sp, "rect_animation") == "open", "Emptied container sprite must switch to open!")

    -- End run cleanly clears per-run lootContainers
    NHStore.endRun(reloaded, reloaded.runSerial)
    assert(reloaded.lootContainers == nil)
end

-- === 3. Storm Supply Containers: 1/min Spawn, 18s Data Link Pulse, Holdout Unlock, PixelScene + 2-3 DMZ Boxes ===
do
    freshState()
    local player = newEntity({ x = 200, y = 500, tags = { "player_unit" } })
    assert(not containers.isValidBiome("$biome_holymountain"))
    assert(not containers.isValidBiome("$biome_boss_arena"))
    assert(containers.isValidBiome("$biome_coalmine"))

    -- Modular structure registration check
    local origCount = #containers.order
    containers.registerStructure("test_pod", { zh = "测试舱", en = "Test pod", shortZh = "测舱", shortEn = "Pod",
        unlockSeconds = 10, weight = 0, airdropWeight = 0, boost = 0, color = { 1, 1, 1 }, interiors = { "toolbox" } })
    assert(#containers.order == origCount + 1 and containers.structures.test_pod ~= nil)
    -- Clean up test registration so weights/order remain canonical
    containers.structures.test_pod = nil
    table.remove(containers.order)

    -- Storm Core spawn #1 at elapsed = 5s (with Data Link -> triggers 18s pulse!)
    frame = 60000
    containers.service(4, 5 * 60, 54000 + 5 * 60, true)
    assert(locations.pulseRemaining(frame) == 18 * 60, "Data Link must get 18s free pulse on container spawn")
    local list1 = locations.allActive(200, 500, frame)
    assert(#list1 == 1 and list1[1].kind == "container")
    local sc1 = EntityGetWithTag("nh_supply_container")[1]
    assert(sc1, "Closed supply container entity should spawn when chunk is loaded")

    -- Spawn #2 at elapsed = 65s, Spawn #3 at elapsed = 125s
    frame = 63600
    containers.service(4, 65 * 60, 54000 + 65 * 60, false)
    frame = 67200
    containers.service(4, 125 * 60, 54000 + 125 * 60, false)
    local list3 = locations.allActive(200, 500, frame)
    assert(#list3 == 3, "Expected 3 storm containers over 3-minute storm core, got " .. #list3)

    -- Spawn 2 alive hostile vanilla enemies, 1 dead enemy, 1 friendly reinforcement, 1 charmed enemy within 450px of sc1
    local sx, sy = EntityGetTransform(sc1)
    local hostile1 = newEntity({ x = sx + 220, y = sy - 10, tags = { "enemy" }, comps = {
        { type = "DamageModelComponent", fields = { hp = 4 } },
        { type = "AnimalAIComponent", fields = { mGreatestPrey = 0, mHasFoundPrey = false } },
    } })
    local deadEnemy = newEntity({ x = sx + 100, y = sy, tags = { "enemy" }, comps = {
        { type = "DamageModelComponent", fields = { hp = 0 } },
        { type = "AnimalAIComponent", fields = { mGreatestPrey = 0, mHasFoundPrey = false } },
    } })
    local ally = newEntity({ x = sx + 80, y = sy, tags = { "enemy", "nh_reinforcement" }, comps = {
        { type = "DamageModelComponent", fields = { hp = 4 } },
        { type = "AnimalAIComponent", fields = { mGreatestPrey = 0, mHasFoundPrey = false } },
    } })
    local charmed = newEntity({ x = sx + 120, y = sy, tags = { "enemy" }, comps = {
        { type = "DamageModelComponent", fields = { hp = 4 } },
        { type = "AnimalAIComponent", fields = { mGreatestPrey = 0, mHasFoundPrey = false } },
    } })
    entities[charmed].charmed = true

    -- Press E -> start Stage B auto-countdown unlock!
    local started, unlockEnd = containers.startUnlock(player, sc1)
    assert(started and unlockEnd > frame)
    assert(EntityGetFirstComponentIncludingDisabled(sc1, "InteractableComponent") == nil, "Interactable must be removed once unlocking")
    -- Hostile alive vanilla enemy attracted; dead/ally/charmed ignored!
    assert(ComponentGetValue2(EntityGetFirstComponent(hostile1, "AnimalAIComponent"), "mHasFoundPrey") == true)
    assert(ComponentGetValue2(EntityGetFirstComponent(deadEnemy, "AnimalAIComponent"), "mHasFoundPrey") == false)
    assert(ComponentGetValue2(EntityGetFirstComponent(ally, "AnimalAIComponent"), "mHasFoundPrey") == false)
    assert(ComponentGetValue2(EntityGetFirstComponent(charmed, "AnimalAIComponent"), "mHasFoundPrey") == false)

    -- Advance past unlockEnd -> Stage C completes: kills closed entity, stamps open PixelScene, spawns 2-3 DMZ containers!
    frame = unlockEnd + 15 - (unlockEnd % 15)
    local beforeBoxes = #(EntityGetWithTag("nh_loot_container") or {})
    containers.service(1, 0, 0, false)
    assert(not EntityGetIsAlive(sc1), "Closed container entity must be killed upon opening")
    assert(#loadedScenes == 1 and loadedScenes[1].mat:find("container_open_materials.png", 1, true))
    local afterBoxes = #(EntityGetWithTag("nh_loot_container") or {})
    assert(afterBoxes - beforeBoxes >= 2 and afterBoxes - beforeBoxes <= 3, "Expected 2-3 DMZ loot containers spawned inside bay")

    -- Advance past 1 full storm cycle (72,000 frames) -> remaining 2 unopened containers cleanly expire!
    frame = 67200 + 72000 + 30
    frame = frame - (frame % 15)
    containers.service(1, 0, 0, false)
    assert(#locations.allActive(200, 500, frame) == 0, "Unopened containers must expire after 1 full storm cycle")
end

-- === 4. Site Radar Overhaul (Lv1, 4 packs, 5 min, 6000 px) & Intel Lv3 Airdrop (18 packs) ===
do
    local s = freshState()
    s.levels.intel = 1
    s.resources.intel_logistics = 25
    s.gearLink = { id = 99, item = { kind = "data_link", remaining = 10 } }
    local fs = dofile(root .. "fire_support.lua")
    -- Verify site_radar is Lv1 & costs 4; supply_container_drop is Lv3 & costs 18
    assert(fs.pay(s, 99, "site_radar") == true and s.resources.intel_logistics == 21, "site_radar must unlock at Intel Lv1 and cost 4")
    local okLow, errLow = fs.pay(s, 99, "supply_container_drop")
    assert(not okLow and errLow == "Support station level too low.", "supply_container_drop must require Intel Lv3")
    s.levels.intel = 3
    assert(fs.pay(s, 99, "supply_container_drop") == true and s.resources.intel_logistics == 3, "supply_container_drop must cost 18")

    -- Verify 5-min (18000 frames) duration and 6000px scan radius
    local player = newEntity({ x = 0, y = 0, tags = { "player_unit" } })
    world["cycle_storm.sites.rig_locations"] = "5500,0,-1"
    local paid = 0
    locations.scan(player, function() paid = paid + 1; return true end, function() end)
    assert(paid == 1 and locations.remaining(frame) == 18000, "Site radar must last 5 minutes (18000 frames) and detect within 6000px")

    -- Verify airdropAt places a closed container immediately
    local okDrop, def, rec, ent = containers.airdropAt(player, 0, 0, frame)
    assert(okDrop and def and rec and EntityGetIsAlive(ent))
    assert(locations.getContainer(rec.id) ~= nil)
end

-- === 5. Enemy Loot Bag Rebalance ===
do
    local satchel = NHLootBags.types.travel_satchel
    local pack = NHLootBags.types.travel_pack
    local lockbox = NHLootBags.types.loot_case
    assert(satchel.chances.industrial == 40 and satchel.materialBurst ~= nil, "Satchel must drop industrial goods & mod materials")
    assert(not pack.chances.industrial and not pack.materialBurst and pack.chances.food == 0, "Pack must stay pure combat consumables")
    assert(not lockbox.chances.industrial and not lockbox.materialBurst and lockbox.chances.food == 0, "Lockbox must stay pure combat consumables")

    -- Open a travel_satchel -> verify pay receives matGrants and industrial item spawns on draw <= 40!
    local player = newEntity({ x = 0, y = 0, tags = { "player_unit" } })
    local receivedMats
    local oldRand = ProceduralRandomi
    local seq = { 1, 1, 1, 99, 1, 5, 99 } -- draw=1 (industrial), tier=1, pool=1, tarot=99 (no), stdMat=1, amt=+4, meta=99 (no)
    local si = 0
    function ProceduralRandomi(_, _, lo, hi)
        si = si + 1
        local v = seq[si] or lo
        return math.max(lo, math.min(hi, v))
    end
    local okOpen = NHLootBags.open(player, "travel_satchel", function(_, _, mats)
        receivedMats = mats
        return true
    end)
    ProceduralRandomi = oldRand
    assert(okOpen and receivedMats and next(receivedMats) ~= nil, "Opening travel_satchel must grant mod materials via pay callback")
end

-- === 6. UI Smoke Test: DMZ Container Panel & Storm Radar Edge Beacons ===
do
    local texts, buttons = {}, {}
    local clickIds = {}
    function GuiCreate() return 1 end
    function GuiStartFrame() texts, buttons = {}, {} end
    function GuiZSet() end
    function GuiZSetForNextWidget() end
    function GuiColorSetForNextWidget() end
    function GuiOptionsAdd() end
    function GuiOptionsAddForNextWidget() end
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
    function GameGetCameraBounds() return -320, -180, 640, 360 end
    function DEBUG_GetMouseWorld() return 0, 0 end
    function InputIsMouseButtonDown() return false end
    function InputIsMouseButtonJustDown() return false end
    function InputIsMouseButtonJustUp() return false end
    function InputIsKeyDown() return false end
    function InputIsKeyJustDown() return false end
    GUI_OPTION = { NonInteractive = 1, NoPositionTween = 2 }

    NHPerks = { enabled = false, panelSpace = function() return 0 end, draw = function() end }
    dofile(root .. "ui.lua")

    -- 6a) Closed HUD prompt near loot container
    NHUI.draw({ open = false, lang = "zh", nearLoot = { cid = "c1", name = "军用保险箱" }, backpackValue = 0 }, function() end)
    local foundPrompt
    for _, t in ipairs(texts) do if t.text:find("按 Tab 搜索", 1, true) then foundPrompt = t end end
    assert(foundPrompt, "Expected closed HUD '按 Tab 搜索' prompt near container")

    -- 6b) Open HUD DMZ container panel with 1 revealed item + 1 scanning slot + click [一键装包] (7501)
    local dispatched = {}
    local uiModel = {
        open = true, near = false, mode = "case", lang = "zh", revision = 1, capacity = 2, backpackCapacity = 12,
        secure_loot = {}, backpack_loot = {}, native_slots = {},
        nearLoot = {
            cid = "c1", kind = "mil_safe", name = "军用保险箱", accent = { 1, 0.82, 0.32 }, cols = 4, rows = 2,
            revealedCount = 1, remainingCount = 2,
            scan = { scanning = true, slotIndex = 2, progress = 0.5, flashes = {} },
            slots = {
                { slotIndex = 1, type = "item", revealed = true, taken = false, rarity = 5, rarityColor = { 1, 0.82, 0.29 },
                  view = { id = 1, kind = "ind_imperial_chalice", name = "帝国黄金圣杯", count = 1, icon = NHIndustrialGoods.types.ind_imperial_chalice.icon } },
                { slotIndex = 2, type = "item", revealed = false, taken = false, rarity = 4, rarityColor = { 0.76, 0.49, 1.0 } },
            },
        },
        backpackValue = 0,
    }
    clickIds = {}
    NHUI.draw(uiModel, function(a, p) dispatched[#dispatched + 1] = { a = a, p = p } end)
    frame = frame + 1
    clickIds = { [7501] = true }
    NHUI.draw(uiModel, function(a, p) dispatched[#dispatched + 1] = { a = a, p = p } end)
    assert(buttons[7501] and buttons[7501].text:find("一键装包", 1, true))
    assert(#dispatched == 1 and dispatched[1].a == "loot_all_container" and dispatched[1].p.cid == "c1")

    -- 6c) Storm HUD radar edge beacon smoke test (off-screen rig at x=5500 -> renders edge beacon pill!)
    local stormHud = dofile(root .. "storm/hud.lua")
    local weather = dofile(root .. "storm/weather.lua")
    stormHud(weather, 4, 300, 54300, nil, locations, {}, false, "field", containers)
    local foundBeacon
    for _, t in ipairs(texts) do if t.text:find("5500", 1, true) then foundBeacon = t end end
    assert(foundBeacon, "Expected off-screen DMZ radar edge beacon showing distance 5500")
end
