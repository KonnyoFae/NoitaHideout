-- Phase 1 test suite:
-- 1) 4+4 materials catalog, legacy key compatibility (arcane_scrap / container_scrap), crystallized mana 4500g
-- 2) Dual-layer carried capacity (safeCap + backpackCap) & backpack shrink/unequip material guard
-- 3) Field material overflow clamping, Hideout auto-deposit, atRiskValue calculation
-- 4) Rescue crate material overflow packing/recovery (equip pack first!) vs true death safe preservation & overflow wipe
-- 5) Bidirectional Gold <-> 8 Materials trade, exact marginal scarcity surge across brackets, per-key independence & storm-cycle reset
-- 6) Persistence round-trip through NHStore.commit / NHStore.load

local settings, flags, world = {}, {}, {}
function ModSettingGet(k) return settings[k] end
function ModSettingSet(k, v) settings[k] = v end
function HasFlagPersistent(k) return flags[k] end
function AddFlagPersistent(k) flags[k] = true end
function ModIsEnabled() return false end
function GameTextGet(k) return k == "$nh_hideout_locale" and "zh" or k end
function GameTextGetTranslatedOrNot(k) return k end
function ModTextFileGetContent() return nil end
function GlobalsGetValue(k, d) return world[k] or d end
function GlobalsSetValue(k, v) world[k] = v end
local frame = 100
function GameGetFrameNum() return frame end
function MagicNumbersGetValue() return "0" end

local root = "mods/noita_hideout/files/"
dofile(root .. "store.lua")

local function freshState()
    settings, flags, world = {}, {}, {}
    world["cycle_storm.schedule.v3"] = "100,12345"
    local s = assert(NHStore.load())
    NHStore.newRun(s)
    assert(NHStore.commit(s))
    return assert(NHStore.load())
end

local function makeBackpackRow(s, kind)
    local d = assert(NHBackpacks.types[kind])
    local id = s.nextItemId
    s.nextItemId = id + 1
    return { id = id, item = { kind = kind, name = "$nh_hideout_" .. kind, icon = d.icon } }
end

-- === 1. Catalog, legacy rename compatibility & crystallized mana 4500g ===
assert(#NHMaterials.order == 8, "Expected 8 mod materials")
assert(#NHMaterials.standardOrder == 4 and #NHMaterials.metaOrder == 4)
assert(NHMaterials.types.mat_metal.sellPrice == 10 and NHMaterials.types.mat_metal.buyBase == 40)
assert(NHMaterials.types.arcane_scrap.sellPrice == 200 and NHMaterials.types.arcane_scrap.buyBase == 800)
assert(NHStore.alchemyResources.arcane_scrap.zh == "奥术物质" and NHStore.alchemyResources.arcane_scrap.en == "Arcane matter")
assert(NHStore.alchemyResources.container_scrap.zh == "炼金基质" and NHStore.alchemyResources.container_scrap.en == "Alchemical matrix")
assert(NHStore.alchemyResources.mat_metal.zh == "金属" and NHStore.alchemyResources.mat_metaceramic.zh == "超陶瓷")

do
    local manaOffer
    for _, offer in ipairs(NHStormProducts.offers) do
        if offer.id == "sell_crystallized_mana" then manaOffer = offer end
    end
    assert(manaOffer and manaOffer.yield.gold == 4500, "Expected crystallized mana sell price 4500g")
    local refineArc, refineMat
    for _, r in ipairs(NHStormProducts.recipes) do
        if r.id == "refine_mana_arcane" then refineArc = r end
        if r.id == "refine_mana_container" then refineMat = r end
    end
    assert(refineArc.resourceYield.arcane_scrap == 20 and refineMat.resourceYield.container_scrap == 20, "Refine yields must stay 20")
end

-- === 2. Dual-layer carried capacity & overflow clamping ===
do
    local s = freshState()
    assert(NHMaterials.safeCap(s) == 10 and NHMaterials.backpackCap(s) == 0 and NHMaterials.totalCap(s) == 10)
    s.levels.safe = 5
    assert(NHMaterials.safeCap(s) == 60 and NHMaterials.totalCap(s) == 60)
    s.levels.safe = 10
    assert(NHMaterials.safeCap(s) == 110)

    s.levels.safe = 0
    s.gearBackpack = makeBackpackRow(s, "backpack_1")
    assert(NHMaterials.totalCap(s) == 110)
    s.gearBackpack = makeBackpackRow(s, "backpack_2")
    assert(NHMaterials.totalCap(s) == 310)
    s.gearBackpack = makeBackpackRow(s, "backpack_3")
    assert(NHMaterials.totalCap(s) == 910)
    s.levels.safe = 10
    assert(NHMaterials.totalCap(s) == 1010)

    -- Clamping without silent loss
    s.levels.safe = 0
    s.gearBackpack = makeBackpackRow(s, "backpack_1") -- cap = 110
    local acc, ov = NHMaterials.addField(s, "mat_metal", 80)
    assert(acc == 80 and ov == 0 and s.fieldMaterials.mat_metal == 80)
    acc, ov = NHMaterials.addField(s, "mat_metal", 50)
    assert(acc == 30 and ov == 20 and s.fieldMaterials.mat_metal == 110)

    -- Risk-only sell value ignores safeCap(10)
    acc, ov = NHMaterials.addField(s, "arcane_scrap", 15)
    assert(acc == 15 and ov == 0)
    -- Risk metal = 100 * 10 = 1000; risk arcane = 5 * 200 = 1000 -> total 2000
    assert(NHMaterials.atRiskValue(s) == 2000, "Expected 2000 risk value, got " .. tostring(NHMaterials.atRiskValue(s)))

    -- Commit & reload persistence of fieldMaterials
    assert(NHStore.commit(s))
    local reloaded = assert(NHStore.load())
    assert(reloaded.fieldMaterials.mat_metal == 110 and reloaded.fieldMaterials.arcane_scrap == 15)
end

-- === 3. Backpack shrink / unequip guard with field materials ===
do
    local s = freshState()
    s.gearBackpack = makeBackpackRow(s, "backpack_2") -- cap 310
    local bp1 = makeBackpackRow(s, "backpack_1")
    bp1.slot = 1
    s.safe[#s.safe + 1] = bp1
    assert(NHMaterials.addField(s, "mat_resin", 150) == 150)
    assert(NHStore.commit(s))

    -- Cannot switch to backpack_1 (cap 110 < 150)
    local ok, err = NHShields.move(s, {
        source = "safe", destination = "gear", from = 1, entity = bp1.id, kind = "backpack_1",
    })
    assert(not ok and err:find("Deposit carried materials", 1, true), "Expected material shrink guard: " .. tostring(err))

    -- Cannot unequip backpack_2 (cap 10 < 150)
    local ok2, err2 = NHShields.move(s, {
        source = "gear", destination = "safe", safeSlot = 2, entity = s.gearBackpack.id, kind = "backpack_2",
    })
    assert(not ok2 and err2:find("Deposit carried materials", 1, true), "Expected material unequip guard: " .. tostring(err2))

    -- After Hideout auto-deposit, both swap and unequip succeed cleanly!
    local deposited = NHMaterials.depositFieldToHideout(s)
    assert(deposited and #deposited == 1 and deposited[1].key == "mat_resin" and deposited[1].amount == 150)
    assert(s.resources.mat_resin == 150 and not NHMaterials.hasField(s))
    assert(NHShields.move(s, {
        source = "safe", destination = "gear", from = 1, entity = bp1.id, kind = "backpack_1",
    }))
    assert(s.gearBackpack.item.kind == "backpack_1")
    assert(NHStore.commit(s))
end

-- === 4. Rescue crate overflow packing & recovery vs True Death preservation ===
do
    local s = freshState()
    s.levels.safe = 2 -- safeCap = 30
    s.gearBackpack = makeBackpackRow(s, "backpack_1") -- totalCap = 130
    assert(NHMaterials.addField(s, "mat_metal", 100) == 100) -- 30 safe, 70 overflow
    assert(NHMaterials.addField(s, "mat_ceramic", 20) == 20) -- 20 safe, 0 overflow
    assert(NHMaterials.addField(s, "mat_metametal", 35) == 35) -- 30 safe, 5 overflow
    assert(NHStore.commit(s))

    -- Insurance / companion rescue packs overflow into lost crate while keeping protected on player!
    local crateId = assert(NHDeathDrop.packRescueCrate(s, 512, 256))
    assert(s.gearBackpack == nil)
    assert(s.fieldMaterials.mat_metal == 30 and s.fieldMaterials.mat_ceramic == 20 and s.fieldMaterials.mat_metametal == 30)
    local crate = s.lostCrates[crateId]
    assert(crate and crate.materials.mat_metal == 70 and crate.materials.mat_ceramic == nil and crate.materials.mat_metametal == 5)
    assert(NHStore.commit(s))

    -- Reload and lootAll: backpack equips FIRST, then all overflow materials recover cleanly!
    s = assert(NHStore.load())
    local ok, emptied, moved = NHDeathDrop.lootAll(s, crateId)
    assert(ok and emptied and moved == 3, "Expected backpack + 2 material stacks recovered")
    assert(s.gearBackpack and s.gearBackpack.item.kind == "backpack_1")
    assert(s.fieldMaterials.mat_metal == 100 and s.fieldMaterials.mat_ceramic == 20 and s.fieldMaterials.mat_metametal == 35)
    assert(s.lostCrates[crateId] == nil)
    assert(NHStore.commit(s))

    -- Partial recovery via takeOne when backpack was NOT equipped first
    crateId = assert(NHDeathDrop.packRescueCrate(s, 600, 300))
    -- Spend protected metal down to 25 so 5 space exists in safeCap(30)
    s.fieldMaterials.mat_metal = 25
    local took, done = NHDeathDrop.takeOne(s, crateId, "material", "mat_metal")
    assert(took and not done)
    assert(s.fieldMaterials.mat_metal == 30)
    assert(s.lostCrates[crateId].materials.mat_metal == 65, "Remaining 65 must stay safely in crate")
    assert(NHStore.commit(s))

    -- True Death (endRun): protected materials move into permanent state.resources, overflow wiped!
    s = assert(NHStore.load())
    s.gearBackpack = makeBackpackRow(s, "backpack_1")
    s.fieldMaterials = { mat_metal = 100, mat_bioactive = 22, container_scrap = 45 }
    assert(NHStore.commit(s))
    assert(NHStore.endRun(s, s.runSerial))
    assert(s.resources.mat_metal == 30, "Protected 30 metal must survive true death")
    assert(s.resources.mat_bioactive == 22, "All 22 bioactive (<=30) must survive true death")
    assert(s.resources.container_scrap == 30, "Protected 30 matrix survives; 15 overflow wiped")
    assert(not NHMaterials.hasField(s) and next(s.lostCrates) == nil)
    assert(NHStore.commit(s))
end

-- === 5. Bidirectional Gold <-> Materials trade, marginal surge & storm-cycle reset ===
do
    -- Marginal bracket equivalence: buying x1 120 times == buying across boundary in batches!
    local singleSpent
    do
        local sSingle = freshState()
        sSingle.bankGold = 200000
        for _ = 1, 120 do
            assert(NHStore.tradeMaterial(sSingle, { mode = "buy", key = "mat_metal", quantity = 1 }, "c1"))
        end
        singleSpent = 200000 - sSingle.bankGold
        assert(singleSpent == 100 * 40 + 20 * 50, "Expected 5000g for 120 metal, got " .. singleSpent)
    end

    local s = freshState()
    s.bankGold = 200000
    assert(NHStore.commit(s))

    -- Exact anti-arbitrage check on all 8 materials
    for _, key in ipairs(NHMaterials.order) do
        local qb = assert(NHMaterials.quoteBuy(s, key, 1, "c1"))
        local qs = assert(NHMaterials.quoteSell(s, key, 1))
        assert(qb.totalGold == qs.totalGold * 4, "Base buy must be exactly 4x sell for " .. key)
    end

    -- Batch cross-boundary purchase: 90 + 30 -> first 10 at 40g, next 20 at 50g
    assert(NHStore.tradeMaterial(s, { mode = "buy", key = "mat_metal", quantity = 90 }, "c1"))
    assert(200000 - s.bankGold == 90 * 40)
    local ok, qCross = NHStore.tradeMaterial(s, { mode = "buy", key = "mat_metal", quantity = 30 }, "c1")
    assert(ok and qCross.totalGold == 10 * 40 + 20 * 50)
    assert(200000 - s.bankGold == singleSpent, "Batch buy must match unit-by-unit marginal price exactly")

    -- Per-material independence: ceramic is still at 1.0x (40g)
    local qCer = assert(NHMaterials.quoteBuy(s, "mat_ceramic", 1, "c1"))
    assert(qCer.unitPrice == 40 and qCer.multiplier == 1.0)

    -- Metamaterial surge steps every 10 units up to 2.5x cap (800 -> 1000 -> 1200 -> 1600 -> 2000)
    local expectedMeta = 10 * 800 + 10 * 1000 + 10 * 1200 + 10 * 1600 + 5 * 2000
    local okM, qMeta = NHStore.tradeMaterial(s, { mode = "buy", key = "mat_metametal", quantity = 45 }, "c1")
    assert(okM and qMeta.totalGold == expectedMeta, "Expected " .. expectedMeta .. ", got " .. tostring(qMeta and qMeta.totalGold))
    local qCap = assert(NHMaterials.quoteBuy(s, "mat_metametal", 1, "c1"))
    assert(qCap.unitPrice == 2000 and qCap.multiplier == 2.5)

    -- Sell back metal & metametal
    local goldBefore = s.bankGold
    assert(NHStore.tradeMaterial(s, { mode = "sell", key = "mat_metal", quantity = 50 }, "c1"))
    assert(s.bankGold == goldBefore + 500 and s.resources.mat_metal == 70)
    assert(NHStore.tradeMaterial(s, { mode = "sell", key = "mat_metametal", quantity = 5 }, "c1"))
    assert(s.bankGold == goldBefore + 1500 and s.resources.mat_metametal == 40)

    -- Persist & reload marketSurge
    assert(NHStore.commit(s))
    s = assert(NHStore.load())
    assert(NHMaterials.purchasedInCycle(s, "mat_metal", "c1") == 120)
    assert(NHMaterials.purchasedInCycle(s, "mat_metametal", "c1") == 45)

    -- Storm cycle finishes -> new cycle ID resets all surge multipliers back to 1.0x!
    local qResetMetal = assert(NHMaterials.quoteBuy(s, "mat_metal", 1, "c2"))
    local qResetMeta = assert(NHMaterials.quoteBuy(s, "mat_metametal", 1, "c2"))
    assert(qResetMetal.unitPrice == 40 and qResetMetal.multiplier == 1.0 and qResetMetal.purchased == 0)
    assert(qResetMeta.unitPrice == 800 and qResetMeta.multiplier == 1.0 and qResetMeta.purchased == 0)
    assert(NHStore.tradeMaterial(s, { mode = "buy", key = "mat_metametal", quantity = 1 }, "c2"))
    assert(s.marketSurge.cycle == "c2" and s.marketSurge.purchased.mat_metametal == 1 and s.marketSurge.purchased.mat_metal == nil)
    assert(NHStore.commit(s))
end

-- === 6. UI rendering & dispatch smoke check (mod_materials tab + Tactical Panel fieldMaterials strip) ===
do
    local guiDrawn, guiButtons, clickTarget, nextColor = {}, {}, nil, nil
    GUI_OPTION = { NonInteractive = 1, NoPositionTween = 2 }
    function dofile_once() end
    function GuiCreate() return {} end
    function GuiStartFrame() guiDrawn, guiButtons, nextColor = {}, {}, nil end
    function GuiZSet() end
    function GuiZSetForNextWidget() end
    function GuiOptionsAdd() end
    function GuiOptionsAddForNextWidget() end
    function GuiColorSetForNextWidget(_, r, g, b, a) nextColor = { r = r, g = g, b = b, a = a } end
    function GuiGetScreenDimensions() return 640, 360 end
    function GuiGetTextDimensions(_, txt, sc) return #(tostring(txt or "")) * 5 * (sc or 1), 10 * (sc or 1) end
    function GuiGetImageDimensions(_, path)
        if tostring(path):find("inventory_box", 1, true) then return 20, 20 end
        return 16, 16
    end
    function GuiImage(_, id, x, y, sprite, alpha, sx, sy, rot, rect, anim)
        guiDrawn["img:" .. tostring(id)] = { x = x, y = y, sprite = sprite, alpha = alpha, sx = sx, anim = anim, color = nextColor }
        nextColor = nil
    end
    function GuiImageNinePiece() nextColor = nil end
    function GuiText(_, x, y, txt) guiDrawn[tostring(txt)] = { x = x, y = y, color = nextColor }; nextColor = nil end
    function GuiButton(_, id, x, y, txt)
        guiButtons[id] = { x = x, y = y, txt = tostring(txt) }
        guiDrawn[tostring(txt)] = { x = x, y = y, color = nextColor }
        nextColor = nil
        return clickTarget == id
    end
    function GuiTooltip() end
    function GuiGetPreviousWidgetInfo() return false, false, false, 0, 0, 0, 0, 0, 0, 0, 0 end
    function DEBUG_GetMouseWorld() return 0, 0 end
    function GameGetCameraBounds() return 0, 0, 640, 360 end
    function InputIsKeyDown() return false end
    function InputIsMouseButtonDown() return false end
    function InputIsMouseButtonJustDown() return false end
    function InputIsMouseButtonJustUp() return false end

    NHPerks = { enabled = false, panelSpace = function() return 0 end, draw = function() end }
    NHNative = { kind = function() return nil end }
    NHPotion = { materialName = function(k) return k end }
    NHProducts = { icons = {} }
    dofile(root .. "ui.lua")

    local s = freshState()
    s.bankGold = 5000
    s.resources.mat_metal = 25
    s.gearBackpack = makeBackpackRow(s, "backpack_1")
    NHMaterials.addField(s, "mat_metal", 45) -- 10 safe, 35 risk
    NHMaterials.addField(s, "arcane_scrap", 8) -- 8 safe, 0 risk

    local q1 = NHMaterials.quoteBuy(s, "mat_metal", 1, "c1")
    local shopGoods = {
        {
            id = "mat_trade_mat_metal",
            category = "mod_materials",
            materialTrade = true,
            key = "mat_metal",
            tier = "standard",
            isMeta = false,
            name = "金属",
            listRight = "25 · 40g",
            icon = NHMaterials.types.mat_metal.icon,
            color = NHMaterials.types.mat_metal.color,
            stock = 25,
            sellPrice = 10,
            buyBase = 40,
            unitBuy = q1.unitPrice,
            multiplier = q1.multiplier,
            tierIndex = q1.tier,
            maxTier = q1.maxTier,
            purchased = q1.purchased,
            surgeStep = q1.surgeStep,
            nextStepRemaining = q1.nextStepRemaining,
            buyBatches = {
                { qty = 1, cost = 40, canBuy = true },
                { qty = 10, cost = 400, canBuy = true },
                { qty = 50, cost = 2000, canBuy = true },
            },
            sellBatches = {
                { qty = 1, gold = 10, canSell = true },
                { qty = 10, gold = 100, canSell = true },
                { qty = 50, gold = 500, canSell = false },
            },
            sellAllGold = 250,
            canSellAll = true,
            walletPaused = false,
            ready = true,
        },
    }
    local model = {
        open = true, near = true, mode = "case", lang = "zh", status = "",
        capacity = 2, backpackCapacity = 12, revision = 1, native_slots = {},
        secure_loot = {}, backpack_loot = {}, warehouse = {}, docks = {}, materials = {},
        essences = {}, recipes = {}, spellRecipes = {}, spellFamilies = {},
        shopGoods = shopGoods, progression = { expansion = {}, upgrade = {} },
        warehouse_capacity = { wand = 24, spell = 24, containers = 24, supplies = 24, equipment = 24, collection = 48, materials = 24 },
        gear = { backpack = { id = 1, kind = "backpack_1", name = "一级战术背包", icon = NHBackpacks.types.backpack_1.icon } },
        bankGold = 5000, walletGold = 0, maxUses = 5,
        fieldMaterials = {
            safeCap = 10, backpackCap = 100, totalCap = 110, atRiskValue = 350,
            entries = (function()
                local list = {}
                for _, key in ipairs(NHMaterials.order) do
                    local d = NHMaterials.types[key]
                    local qty = key == "mat_metal" and 45 or (key == "arcane_scrap" and 8 or 0)
                    list[#list + 1] = {
                        key = key, name = d.zh, short = d.shortZh, icon = d.icon, color = d.color,
                        amount = qty, safe = math.min(qty, 10), risk = math.max(0, qty - 10), stock = s.resources[key] or 0,
                        full = qty >= 110, packFull = math.max(0, qty - 10) >= 100, safeFull = math.min(qty, 10) >= 10,
                        isMeta = d.isMeta, sellPrice = d.sellPrice,
                    }
                end
                return list
            end)(),
        },
    }

    local dispatchedAction, dispatchedArg
    local function draw(clickId)
        frame = frame + 1
        clickTarget = clickId
        dispatchedAction, dispatchedArg = nil, nil
        NHUI.draw(model, function(a, b) dispatchedAction, dispatchedArg = a, b end)
    end

    -- Open workshop (click fold button if folded), switch to shop -> mod_materials tab (279), select metal (244), click Buy x10 (7602)
    draw()
    if guiButtons[211] and guiButtons[211].txt:find("[+]", 1, true) then draw(211) end
    draw(220) -- Convert/Shop tab
    draw(279) -- Mod materials sub-tab
    draw()
    assert(guiDrawn["金属"] and guiDrawn["25 · 40g"], "Expected metal row in mod_materials tab")
    -- Dedicated Materials zone (5181) sits strictly between Backpack (5141) and Secure Case (5151)
    assert(guiDrawn["img:5141"] and guiDrawn["img:5181"] and guiDrawn["img:5151"], "Expected Backpack, Materials, and Safe frames")
    assert(guiDrawn["img:5141"].y < guiDrawn["img:5181"].y and guiDrawn["img:5181"].y < guiDrawn["img:5151"].y,
        "Materials zone must sit between Backpack and Secure Case")
    assert(guiDrawn["材"] and guiDrawn["料"], "Expected vertical side-rail label for Materials zone")
    -- All 8 icons always render in ONE single horizontal row (identical y, strictly increasing x)
    local rowY = guiDrawn["img:7631"].y
    local prevX = -1
    for idx = 1, 8 do
        local ic = assert(guiDrawn["img:" .. (7630 + idx)], "Missing material icon " .. idx)
        assert(math.abs(ic.y - rowY) < 0.01, "All 8 material icons must share 1 single row (idx " .. idx .. ")")
        assert(ic.x > prevX, "Material icons must advance strictly left-to-right (idx " .. idx .. ")")
        prevX = ic.x
    end
    -- Compact 3-digit 000 pixel counters: dim grey leading zeros, bright highlighted active digits
    local function read3(idx, offset)
        local base = 19200 + (idx - 1) * 64 + offset
        local d1 = assert(guiDrawn["img:" .. base])
        local d2 = assert(guiDrawn["img:" .. (base + 1)])
        local d3 = assert(guiDrawn["img:" .. (base + 2)])
        return (d1.anim or "") .. (d2.anim or "") .. (d3.anim or ""), { d1, d2, d3 }
    end
    local function isGrey(d) return d.color and d.color.r <= 0.45 and d.color.g <= 0.48 and d.color.b <= 0.55 end
    -- mat_metal (idx 1): risk = 35 ("035" cyan), safe = 10 ("010" gold)
    local metalTopStr, metalTop = read3(1, 0)
    local metalBotStr, metalBot = read3(1, 32)
    assert(metalTopStr == "035" and metalBotStr == "010", "Expected 035 / 010 for metal, got " .. metalTopStr .. " / " .. metalBotStr)
    assert(metalTop[1].y < metalBot[1].y, "Top counter (backpack risk) must render above bottom counter (safe)")
    assert(isGrey(metalTop[1]) and not isGrey(metalTop[2]) and not isGrey(metalTop[3]), "035: leading 0 dim grey, 35 highlighted")
    assert(isGrey(metalBot[1]) and not isGrey(metalBot[2]) and not isGrey(metalBot[3]), "010: leading 0 dim grey, significant 10 highlighted")
    -- mat_ceramic (idx 2): 0 / 0 -> "000" / "000" all dim grey
    local cerTopStr, cerTop = read3(2, 0)
    local cerBotStr, cerBot = read3(2, 32)
    assert(cerTopStr == "000" and cerBotStr == "000")
    for d = 1, 3 do assert(isGrey(cerTop[d]) and isGrey(cerBot[d]), "Empty 000 must render all 3 digits dim grey") end
    -- arcane_scrap (idx 7): 0 / 8 -> "000" dim grey top, "008" (00 grey, 8 gold) bottom
    local arcTopStr, arcTop = read3(7, 0)
    local arcBotStr, arcBot = read3(7, 32)
    assert(arcTopStr == "000" and arcBotStr == "008")
    assert(isGrey(arcTop[1]) and isGrey(arcTop[2]) and isGrey(arcTop[3]))
    assert(isGrey(arcBot[1]) and isGrey(arcBot[2]) and not isGrey(arcBot[3]), "008: 00 dim grey, 8 highlighted")
    -- Zero-carried fallback still renders all 8 icons cleanly
    local savedFm = model.fieldMaterials
    model.fieldMaterials = nil
    draw()
    for idx = 1, 8 do assert(guiDrawn["img:" .. (7630 + idx)], "Zero-carried materials zone must still render all 8 icons") end
    model.fieldMaterials = savedFm
    draw()
    draw(244) -- Select metal
    draw()
    assert(guiButtons[7602] and guiButtons[7611] and guiButtons[7620], "Expected buy/sell/sell-all material buttons")
    draw(7602) -- Buy x10
    assert(dispatchedAction == "trade_material" and dispatchedArg.mode == "buy" and dispatchedArg.key == "mat_metal" and dispatchedArg.quantity == 10)
    draw(7611) -- Sell x1
    assert(dispatchedAction == "trade_material" and dispatchedArg.mode == "sell" and dispatchedArg.key == "mat_metal" and dispatchedArg.quantity == 1)
    draw(7620) -- Sell all
    assert(dispatchedAction == "trade_material" and dispatchedArg.mode == "sell" and dispatchedArg.key == "mat_metal" and dispatchedArg.quantity == 25)
end

print("Materials Phase 1 spec: catalog, dual-layer caps, rescue/death drop, auto-deposit, surge trading, and UI passed.")
