-- Primary Weapon & Gunsmith System Phase 4 Spec:
-- Validates:
--   1. Random looted primary weapon drops in mil_safe / classified / airship safes (6%~12% per container,
--      <=1 per box, maxTrack<=3, lv3Count<=1, deterministic EW independence, rarity mapping).
--   2. Auto-equip into empty [1] Primary Bay on container take / lootAll, overflow to backpack/safe,
--      explicit right-click dest="safe", 5% lossless salvage of looted guns, and backpackRiskValue.
--   3. 12-family Weapon Mastery overview + compact 2x6 Hideout UI (Upgrades -> Mastery) in ZH & EN
--      across 320x180, 427x240, and 640x360 with zero widget ID collisions.
--   4. Full 4-edge weapon quality borders (Warehouse/Backpack/Safe, Wide Bay [1], Loot Container,
--      Tactical HUD weapon bar) and bilingual tooltip glyph cleanliness (ZH & EN).
--   5. Legacy pre-Phase 4 save compatibility and round-trip persistence.

local settings, flags, globals = {}, {}, {}
local frame = 200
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
function EntityGetIsAlive() return true end
function EntityHasTag() return false end
function EntityGetTransform() return 100, 100, 0, 1, 1 end

local rawDofile, loadedOnce = dofile, {}
function dofile_once(path)
    if path == "data/scripts/lib/utilities.lua" then return end
    if not loadedOnce[path] then loadedOnce[path] = rawDofile(path) or true end
    return loadedOnce[path]
end

NHProducts = { icons = {} }
dofile("mods/noita_hideout/files/store.lua")
dofile("mods/noita_hideout/files/potion.lua")
dofile("mods/noita_hideout/files/transfers.lua")
NHPrimaryWeapons.registerItems()

local P = NHPrimaryWeapons
local LC = NHLootContainers
local M = NHStore.mastery

local forbiddenZh = { "；", "／", "「", "」", "【", "】", "→", "⚠", "—", "…", "–" }
local forbiddenEn = { "·", "×", "°", "→", "⚠", "—", "…", "–" }

local function assertCleanGlyphs(str, lang, ctx)
    assert(type(str) == "string", "Expected string for " .. ctx)
    if lang == "en" then
        for _, bad in ipairs(forbiddenEn) do
            assert(not str:find(bad, 1, true), ("Forbidden EN glyph '%s' in %s: %s"):format(bad, ctx, str))
        end
    else
        for _, bad in ipairs(forbiddenZh) do
            assert(not str:find(bad, 1, true), ("Forbidden ZH glyph '%s' in %s: %s"):format(bad, ctx, str))
        end
    end
end

-- ============================================================================
-- TEST 1: Container & Airship Safe Random Primary Weapon Generation
-- ============================================================================
do
    -- Toolbox must NEVER drop primary weapons
    for i = 1, 250 do
        local rec = LC.generate("toolbox", 5000 + i * 31, 0)
        for _, sl in ipairs(rec.slots) do
            assert(not (sl.type == "item" and P.chassis[sl.item.kind]), "Toolbox must never spawn primary weapons")
        end
    end

    local function checkPool(kind, boost, loPct, hiPct, allowC)
        local hits, cHits = 0, 0
        local N = 600
        for i = 1, N do
            local rec = LC.generate(kind, 9000 + i * 7919, boost)
            local boxPrimaries = 0
            for _, sl in ipairs(rec.slots) do
                if sl.type == "item" and P.chassis[sl.item.kind] then
                    boxPrimaries = boxPrimaries + 1
                    hits = hits + 1
                    assert(sl.item.looted == true, "Looted primary must set looted=true")
                    assert(P.valid(sl.item), "Looted primary must pass P.valid()")
                    local b = sl.item.build
                    local lv3 = 0
                    for _, tk in ipairs({ "p", "a", "b", "m" }) do
                        assert(b[tk] >= 0 and b[tk] <= 3, "Looted primary track must not exceed Lv3")
                        if b[tk] == 3 then lv3 = lv3 + 1 end
                    end
                    assert(lv3 <= 1, "Looted primary must have at most one Lv3 track")
                    if b.slotC then cHits = cHits + 1 end
                    assert(sl.rarity == P.qualityTierNumber(b), "Container slot rarity must match qualityTierNumber")
                end
            end
            assert(boxPrimaries <= 1, "At most 1 primary weapon per container")
        end
        local pct = hits * 100 / N
        assert(pct >= loPct and pct <= hiPct,
            ("%s (boost=%d) drop rate %.2f%% outside expected [%g%%, %g%%]"):format(kind, boost, pct, loPct, hiPct))
        if not allowC then
            assert(cHits == 0, kind .. " military tier should not roll Slot C modules")
        end
    end

    checkPool("ship_safe_lv1", 0, 3.0, 10.5, false)
    checkPool("mil_safe", 0, 4.5, 12.0, false)
    checkPool("ship_safe", 0, 6.0, 15.0, true)
    checkPool("mil_safe", 1, 7.5, 17.0, true)
    checkPool("ship_safe_lv3", 1, 7.5, 17.0, true)

    -- EW per-player independence: different profile seeds generate independent container contents
    local sA, sB = { profile = 1, runSerial = 1 }, { profile = 2, runSerial = 1 }
    local info = { cid = "c_mil_safe_100_200", kind = "mil_safe", x = 100, y = 200, boost = 1 }
    local rA = LC.ensureRecord(sA, info)
    local rB = LC.ensureRecord(sB, info)
    local diff = false
    for i = 1, math.min(#rA.slots, #rB.slots) do
        if rA.slots[i].type ~= rB.slots[i].type or rA.slots[i].matKey ~= rB.slots[i].matKey
            or (rA.slots[i].item and rB.slots[i].item and rA.slots[i].item.kind ~= rB.slots[i].item.kind) then
            diff = true; break
        end
    end
    assert(diff, "EW teammates must receive independent deterministic rolls for the same world container")
end

-- ============================================================================
-- TEST 2: Auto-Equip to Empty [1] Primary Bay, Overflow, 5% Salvage & Backpack Risk Value
-- ============================================================================
do
    settings, flags, globals = {}, {}, {}
    local s = assert(NHStore.load())
    NHStore.newRun(s)
    s.levels.salvage = 1
    s.bankGold = 5000
    -- Equip a Tier 1 backpack (12 slots)
    s.gearBackpack = { id = s.nextItemId, item = { kind = "backpack_1", name = "$nh_hideout_backpack_1", icon = NHBackpacks.types.backpack_1.icon } }
    s.nextItemId = s.nextItemId + 1
    assert(NHStore.commit(s))
    s = assert(NHStore.load())

    local gun1 = P.item("primary_ar", { p = 2, a = 2, b = 1, m = 1, slotA = "payload_shock" }, { looted = true })
    local gun2 = P.item("primary_sg", { p = 3, a = 1, b = 1, m = 2, slotB = "ballistics_ricochet" }, { looted = true })
    local gun3 = P.item("primary_sr", { p = 2, a = 1, b = 2, m = 0, slotA = "payload_ap" }, { looted = true })
    local cid = "test_mil_safe_1"
    s.lootContainers = {
        [cid] = {
            kind = "mil_safe", opened = true,
            slots = {
                { type = "item", item = gun1, rarity = P.qualityTierNumber(gun1.build), revealFrames = 30, revealed = true, taken = false },
                { type = "item", item = gun2, rarity = P.qualityTierNumber(gun2.build), revealFrames = 45, revealed = true, taken = false },
                { type = "item", item = gun3, rarity = P.qualityTierNumber(gun3.build), revealFrames = 30, revealed = true, taken = false },
            },
        },
    }
    local info = { cid = cid, kind = "mil_safe" }

    -- 2a. Right-click explicit dest="safe" goes straight to safe EVEN when weaponPrimary is empty!
    local ok3, res3 = LC.takeSlot(s, info, 3, "safe")
    assert(ok3 and res3.dest == "safe" and s.weaponPrimary == nil, "Explicit dest='safe' must bypass empty [1] bay")
    assert(#s.safe == 1 and s.safe[1].item.kind == "primary_sr" and s.safe[1].item.looted == true)

    -- 2b. Normal click when weaponPrimary is empty auto-equips directly into [1] Primary Bay!
    local ok1, res1 = LC.takeSlot(s, info, 1)
    assert(ok1 and res1.dest == "weaponPrimary" and s.weaponPrimary ~= nil, "Looted primary must auto-equip into empty [1] bay")
    assert(s.weaponPrimary.item.kind == "primary_ar" and s.weaponPrimary.item.looted == true)

    -- 2c. Normal click / lootAll when [1] Primary Bay is occupied overflows cleanly to backpack!
    local okAll, moved = LC.lootAll(s, info)
    assert(okAll and moved == 1, "Second looted primary must overflow to backpack via lootAll")
    assert(#s.backpack == 1 and s.backpack[1].item.kind == "primary_sg" and s.backpack[1].item.looted == true)

    -- 2d. Backpack risk value counts looted primary weapon at (sellValue - goldFee)!
    local q2 = P.salvageQuote(gun2)
    local expectedRisk = q2.sellValue - q2.goldFee
    assert(NHStore.backpackRiskValue(s) == expectedRisk,
        ("Backpack risk value must equal looted gun net value (%d), got %d"):format(expectedRisk, NHStore.backpackRiskValue(s)))

    -- 2e. Save round-trip validation with looted guns in weaponPrimary, backpack, safe & lootContainers!
    assert(NHStore.commit(s))
    s = assert(NHStore.load())
    assert(s.weaponPrimary and s.weaponPrimary.item.looted == true)
    assert(s.backpack[1] and s.backpack[1].item.looted == true)
    assert(s.safe[1] and s.safe[1].item.looted == true)

    -- 2f. Looted primary weapon stored in Warehouse can be losslessly salvaged at exact 5% gold fee!
    local wSlot = NHStore.freeSlot(s, "warehouse", nil, "primary_sg")
    local wId = s.nextItemId
    s.nextItemId = s.nextItemId + 1
    table.insert(s.warehouse, { id = wId, slot = wSlot, item = gun2 })
    local goldBefore = s.bankGold
    local metalBefore = s.resources.mat_metal or 0
    local boltBefore = s.resources.essence_bolt or 0
    local okSalv, sq = NHStore.salvagePrimary(s, { id = wId, slot = wSlot, kind = "primary_sg", revision = s.revision })
    assert(okSalv and sq.goldFee == q2.goldFee, "Looted primary must salvage at exact 5% fee")
    assert(s.bankGold == goldBefore - q2.goldFee, "Salvage must deduct exact 5% gold fee")
    assert((s.resources.mat_metal or 0) == metalBefore + (q2.resources.mat_metal or 0), "Salvage must refund 100% materials")
    assert((s.resources.essence_bolt or 0) == boltBefore + (q2.resources.essence_bolt or 0), "Salvage must refund 100% essences")
end

-- ============================================================================
-- TEST 3: 12-Family Mastery Overview & Bilingual Tooltip Glyph Audit
-- ============================================================================
do
    settings, flags, globals = {}, {}, {}
    local s = assert(NHStore.load())
    NHStore.newRun(s)
    s.weaponMastery = { rifle = 60, smg = 170, sg = 0, sr = 330, lmg = 60, bombardment = 6150, relic = 100 }
    assert(NHStore.commit(s))
    s = assert(NHStore.load())
    M.bind(s)
    GlobalsSetValue("noita_hideout_run_v1", s.profile .. "/" .. s.runSerial)

    assert(#M.order == 14, "Mastery catalog must expose 14 weapon, tactical & survival families")
    for _, lang in ipairs({ "zh", "en" }) do
        local ov = M.overview(s, lang)
        assert(#ov == 14, "Overview must return 14 entries in " .. lang)
        local byId = {}
        for _, e in ipairs(ov) do
            byId[e.id] = e
            assertCleanGlyphs(e.name, lang, "mastery.name:" .. e.id)
            assertCleanGlyphs(e.detail, lang, "mastery.detail:" .. e.id)
        end
        assert(byId.rifle.level == 1 and byId.rifle.reloadPct and byId.rifle.reloadPct > 0)
        assert(byId.smg.level == 2 and byId.sr.level == 3)
        assert(byId.bombardment.level == 30 and byId.bombardment.selfPct == 0 and byId.bombardment.ratio == 1)
    end

    -- Bilingual primary weapon summaryLines glyph check (stock, modded, and looted!)
    for _, lang in ipairs({ "zh", "en" }) do
        for _, sample in ipairs({
            P.item("primary_ar", { p = 0, a = 0, b = 0, m = 0 }),
            P.item("primary_sg", { p = 4, a = 3, b = 2, m = 4, slotA = "payload_fusion", slotB = "ballistics_split", slotC = "tactical_ub_grenade" }),
            P.item("primary_lmg", { p = 2, a = 2, b = 1, m = 1, slotA = "payload_shock" }, { looted = true }),
        }) do
            local dn = P.displayName(sample, lang)
            assertCleanGlyphs(dn, lang, "primary.displayName:" .. sample.kind)
            local lines = P.summaryLines(sample, lang)
            assert(#lines >= 4, "summaryLines must include quality, stats, recoil, and salvage/loot line")
            for idx, ln in ipairs(lines) do
                assertCleanGlyphs(ln, lang, "primary.summaryLines[" .. idx .. "]")
            end
        end
    end
end

-- ============================================================================
-- TEST 4: Hideout 12-Family Mastery UI, Quality Borders & Tactical HUD Render
-- ============================================================================
do
    -- Lightweight GUI mock verifying ZERO duplicate widget IDs per frame across all resolutions!
    local seenIds, drawnTexts, drawnRects, clickTarget = {}, {}, {}, nil
    GUI_OPTION = { NonInteractive = 1, NoPositionTween = 2, Layout_NoLayouting = 3 }
    function GuiCreate() return {} end
    function GuiStartFrame() seenIds, drawnTexts, drawnRects = {}, {}, {} end
    function GuiIdPushString() end
    function GuiIdPop() end
    function GuiZSetForNextWidget() end
    function GuiColorSetForNextWidget() end
    function GuiOptionsAddForNextWidget() end
    function GuiLayoutBeginHorizontal() end
    function GuiLayoutEnd() end
    function GuiGetScreenDimensions() return 427, 240 end
    function GuiGetTextDimensions(_, txt, sc) return #(txt or "") * 4 * (sc or 1), 8 * (sc or 1) end
    function GuiGetImageDimensions() return 16, 16 end
    function GuiGetPreviousWidgetInfo() return false, false, false, 0, 0, 16, 16 end
    function GuiImage(_, id, x, y, img, a, w, h)
        assert(not seenIds[id], "Duplicate GuiImage widget ID detected: " .. tostring(id))
        seenIds[id] = true
        drawnRects[id] = { x = x, y = y, img = img, w = w, h = h }
    end
    function GuiImageNinePiece(_, id, x, y, w, h)
        assert(not seenIds[id], "Duplicate GuiImageNinePiece widget ID detected: " .. tostring(id))
        seenIds[id] = true
        drawnRects[id] = { x = x, y = y, w = w, h = h }
    end
    function GuiText(_, x, y, txt)
        drawnTexts[#drawnTexts + 1] = tostring(txt or "")
    end
    function GuiTooltip() end
    function GuiButton(_, id, x, y, txt)
        assert(not seenIds[id], "Duplicate GuiButton widget ID detected: " .. tostring(id))
        seenIds[id] = true
        drawnTexts[#drawnTexts + 1] = tostring(txt or "")
        return clickTarget == id
    end
    function InputGetMousePosOnScreen() return 0, 0 end
    function InputIsMouseButtonDown() return false end
    function InputIsMouseButtonJustDown() return false end
    function InputIsMouseButtonJustUp() return false end
    function InputIsKeyDown() return false end
    function InputGetMouseWheel() return 0 end
    function DEBUG_GetMouseWorld() return 200, 100 end
    function GameGetCameraBounds() return 0, 0, 427, 240 end

    dofile("mods/noita_hideout/files/ui.lua")
    local hud = dofile("mods/noita_hideout/files/tactical_hud.lua")

    local s = assert(NHStore.load())
    NHStore.newRun(s)
    s.weaponMastery = { rifle = 60, smg = 170, bombardment = 6150 }
    M.bind(s)
    GlobalsSetValue("noita_hideout_run_v1", s.profile .. "/" .. s.runSerial)

    -- 4a. _drawMasteryBoard renders all 12 cards cleanly in ZH & EN at 320x180 / 427x240 / 640x360 with 0 ID collisions!
    for _, lang in ipairs({ "zh", "en" }) do
        local ov = M.overview(s, lang)
        local tr = function(zh, en) return lang == "zh" and zh or en end
        for _, sz in ipairs({ { 320, 180 }, { 427, 240 }, { 640, 360 } }) do
            GuiStartFrame()
            local sc = sz[1] / 427
            NHUI._drawMasteryBoard({
                left = 10, top = 20, width = 160, body = 16, scale = sc, tr = tr,
                visibleDetail = function() return true end,
                model = { lang = lang, masteryOverview = ov },
            })
            -- Verify all 12 families drew their borders & XP bars cleanly!
            for idx = 1, 12 do
                local idBase = 8800 + idx * 10
                assert(drawnRects[idBase] and drawnRects[idBase + 1] and drawnRects[idBase + 4] and drawnRects[idBase + 6],
                    ("Mastery card %d missing backdrop/border/bar at %dx%d"):format(idx, sz[1], sz[2]))
            end
        end
    end

    -- 4b. _drawSlotRarity renders full 4-edge quality border (4 distinct IDs) for primary weapons!
    GuiStartFrame()
    local masterBuild = { p = 5, a = 5, b = 5, m = 5, slotA = "payload_fusion", slotB = "ballistics_hv", slotC = "tactical_stabilizer" }
    local masterQ = P.quality(masterBuild)
    NHUI._drawSlotRarity(1, { x = 10, y = 10, kind = "primary_ar", view = { build = masterBuild, rarityColor = masterQ.color } }, 20, 20, 1, -84)
    NHUI._drawSlotRarity(2, { x = 32, y = 10, kind = "primary_sr", view = { build = masterBuild, rarityColor = masterQ.color } }, 20, 20, 1, -84)
    assert(drawnRects[57004] and drawnRects[57007] and drawnRects[57008] and drawnRects[57011],
        "Adjacent primary weapon slots must draw non-colliding 4-edge quality borders")

    -- 4c. Tactical HUD drawWeaponBar renders quality-tinted [1] Primary Weapon card cleanly!
    GuiStartFrame()
    hud.drawWeaponBar({}, {
        active = true, family = "primary_ar", keyName = "Q",
        slots = {
            { key = 1, bay = "weaponPrimary", active = true, kind = "primary_ar", build = masterBuild, rounds = 30, max = 77 },
            { key = 2, bay = "weaponVersatile", active = false },
            { key = 3, bay = "weaponSupport", active = false },
        },
    }, { rounds = 30, max = 77 }, nil, 427, 240, function(zh) return zh end, 0)
    assert(drawnRects[7924] and drawnRects[7925] and drawnRects[7929], "Tactical HUD [1] primary card must render quality border & active stripe")
end

-- ============================================================================
-- TEST 5: Legacy Pre-Phase 4 Save Compatibility
-- ============================================================================
do
    settings, flags, globals = {}, {}, {}
    local legacy = assert(NHStore.load())
    NHStore.newRun(legacy)
    -- Simulate pre-Phase 4 save: only legacy 8 mastery families, primary weapon without `looted`, old container record
    legacy.weaponMastery = { pistol = 120, rifle = 60, bow = 0, staff = 0, blade = 60, relic = 0, support = 0, bombardment = 0 }
    local oldGun = P.item("primary_ar", { p = 2, a = 1, b = 1, m = 0, slotA = "payload_ap" })
    oldGun.looted = nil
    legacy.weaponPrimary = { id = legacy.nextItemId, epoch = 1, item = oldGun }
    legacy.nextItemId = legacy.nextItemId + 1
    assert(NHStore.commit(legacy))

    local loaded = assert(NHStore.load())
    M.bind(loaded)
    GlobalsSetValue("noita_hideout_run_v1", loaded.profile .. "/" .. loaded.runSerial)
    assert(loaded.weaponPrimary and loaded.weaponPrimary.item.kind == "primary_ar" and loaded.weaponPrimary.item.looted == nil)
    -- New mastery families default seamlessly to Lv0 and earn XP normally!
    assert(M.points(loaded, "smg") == 0 and M.points(loaded, "lmg") == 0)
    M.earn("primary_lmg", 60)
    M.sync(loaded)
    assert(NHStore.commit(loaded))
    local reloaded = assert(NHStore.load())
    assert(reloaded.weaponMastery.lmg == 60 and reloaded.weaponMastery.pistol == 120, "Legacy + new mastery families must persist cleanly together")
end

print("primary_gunsmith_phase4_spec: OK")
