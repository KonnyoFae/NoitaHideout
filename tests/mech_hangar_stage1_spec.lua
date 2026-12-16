-- Mech System Stage 1 Spec:
-- Verifies 5 Chassis + 3 Armament catalog (decoupled arms & standalone hand weapons),
-- Power Core EN Output cap + dual surplus bonuses (EN regen/cruise + cooldown haste),
-- Mech Hangar Lv1-3 facility progression, two-stage R&D unlock -> consumable part craft,
-- first-deploy part consumption, free intact/damaged redeploy, kill/gold/4x10-logistics
-- tiered repair, total destruction blueprint retention, NH1 persistence, and Hideout UI tab.

-- Minimal Noita mock environment for NHStore + NHUI
local settings, flags = {}, {}
function ModSettingGet(k) return settings[k] end
function ModSettingSet(k, v) settings[k] = v end
function ModSettingRemove(k) settings[k] = nil end
function HasFlagPersistent(k) return flags[k] == true end
function AddFlagPersistent(k) flags[k] = true end
function GameGetFrameNum() return 100 end
function ModIsEnabled() return false end

dofile("mods/noita_hideout/files/store.lua")

local cat = assert(NHMechCatalog, "NHMechCatalog must load")
local ms = assert(NHMechState, "NHMechState must load")

-- === 1. Catalog Taxonomy, Decoupled Arm/Weapon Anchors & Font Safety ===
do
    assert(#cat.chassisSlots == 5 and #cat.weaponSlots == 3 and #cat.allSlots == 8)
    assert(#cat.byCategory.body == 3 and #cat.byCategory.arms == 3 and #cat.byCategory.legs == 3)
    assert(#cat.byCategory.booster == 3 and #cat.byCategory.core == 3)
    assert(#cat.byCategory.hand_weapon == 5 and #cat.byCategory.shoulder == 3)
    assert(#cat.order == 23, "Expected 23 Stage 1 mech modules, got " .. tostring(#cat.order))

    -- Verify decoupled arm & standalone hand weapon anchors + zero forbidden CJK glyphs
    local forbidden = { "\239\188\155", "\239\188\143", "\227\128\140", "\227\128\141", "\227\128\144", "\227\128\145", "\226\134\146", "\226\154\160", "\226\128\148", "\226\128\166", "\226\128\147" }
    local function checkZh(txt, ctx)
        if not txt then return end
        for _, bad in ipairs(forbidden) do
            assert(not txt:find(bad, 1, true), "Forbidden CJK glyph in " .. ctx .. ": " .. txt)
        end
    end
    for _, pid in ipairs(cat.order) do
        local p = cat.get(pid)
        checkZh(p.zh, pid); checkZh(p.shortZh, pid); checkZh(p.traitZh, pid); checkZh(p.noteZh, pid)
        if p.active then checkZh(p.active.zh, pid); checkZh(p.active.descZh, pid) end
        if p.coreAbility then checkZh(p.coreAbility.zh, pid); checkZh(p.coreAbility.descZh, pid) end
        if p.category == "arms" then
            assert(p.anchors and p.anchors.shoulderPivot and p.anchors.handGrip, "Arm must declare decoupled shoulderPivot & handGrip")
        elseif p.category == "hand_weapon" then
            assert(p.anchors and p.anchors.grip and p.anchors.muzzle, "Hand weapon must declare standalone grip & muzzle")
        elseif p.category == "body" then
            assert(p.anchors and p.anchors.waist and p.anchors.shoulderPivot and p.anchors.bayMount and p.anchors.shoulderMount and p.anchors.boosterMount)
        end
    end

    -- Hand weapons fit BOTH handPrimary and handBay, and reject shoulder/chassis parts
    assert(cat.matchesSlot("handPrimary", "hw_vulcan") and cat.matchesSlot("handBay", "hw_vulcan"))
    assert(not cat.matchesSlot("handPrimary", "sw_swarm") and not cat.matchesSlot("shoulder", "hw_vulcan"))
    assert(not cat.matchesSlot("body", "arms_vortex"))
end
print("1. 5+3 Mech Catalog, decoupled arm/weapon anchors & CJK font safety passed.")

-- === 2. EN Output Budget & Dual Surplus Bonuses (EN Regen + Cooldown Haste) ===
do
    -- Overloaded Lv1 core with Lv3 heavy parts -> invalid
    local heavyOver = cat.evaluate({
        body = "body_bastion", arms = "arms_vortex", legs = "legs_tank", booster = "boost_breaker",
        core = "core_pulse", handPrimary = "hw_railgun", handBay = "hw_furnace", shoulder = "sw_hammer",
    })
    assert(heavyOver.complete and heavyOver.overloaded and not heavyOver.valid, "Heavy stack on Lv1 core must overload")
    assert(heavyOver.totalLoad == 153 and heavyOver.outputCap == 105 and heavyOver.surplus == -48)

    -- Same heavy stack on Lv3 Titan core (175 cap) -> valid with 22 surplus (~12.6%)
    local heavyOk = cat.evaluate({
        body = "body_bastion", arms = "arms_vortex", legs = "legs_tank", booster = "boost_breaker",
        core = "core_titan", handPrimary = "hw_railgun", handBay = "hw_furnace", shoulder = "sw_hammer",
    })
    assert(heavyOk.valid and not heavyOk.overloaded and heavyOk.surplus == 22)
    assert(heavyOk.maxArmor == 1450 + 480 and heavyOk.maxShield == 520)
    assert(heavyOk.enRegenMult > 1.15 and heavyOk.cooldownSpeedMult > 1.10)

    -- Ultra-light loadout on Titan core (empty optional handBay & shoulder) -> hits 50% cap: +70% EN regen, +50% CD speed, -30% cruise drain!
    local lightMax = cat.evaluate({
        body = "body_recon", arms = "arms_marksman", legs = "legs_biped", booster = "boost_gale",
        core = "core_titan", handPrimary = "hw_anvil", handBay = nil, shoulder = nil,
    })
    assert(lightMax.valid and lightMax.totalLoad == 66 and lightMax.surplus == 109)
    assert(lightMax.surplusRatio == 0.50)
    assert(lightMax.enRegenMult == 1.70 and lightMax.cruiseEnMult == 0.70 and lightMax.cooldownSpeedMult == 1.50)
    -- Verify cooldown rotation acceleration applies to Body Active (24 / 1.5 = 16), Arms Active (14 / 1.5 = 9.33), Dash (3.2 / 1.5 = 2.13)
    assert(math.abs(lightMax.bodyActiveCdEff - 16.0) < 0.02)
    assert(math.abs(lightMax.armsActiveCdEff - 9.33) < 0.02)
    assert(math.abs(lightMax.dashCooldownEff - 2.13) < 0.02)
end
print("2. Power Core EN Output cap, overload rejection & dual surplus bonuses (EN + cooldown haste) passed.")

-- === 3. Mech Hangar Facility Progression (Lv1-3), Two-Stage R&D/Craft & Lifecycle ===
do
    local s = assert(NHStore.load())
    s.runSerial = 1

    -- Facility gating: cannot unlock before building mech_hangar Lv1
    local ok, err = NHStore.mechUnlock(s, "body_recon")
    assert(not ok and err == "Mech Hangar level too low.")

    -- Upgrade Mech Hangar Lv0 -> Lv1 -> Lv2 -> Lv3 via real progression system
    s.materials.sand = 2000; s.materials.oil = 2000; s.materials.gunpowder = 2000
    s.resources.mat_metal = 500; s.resources.mat_ceramic = 500; s.resources.mat_resin = 500; s.resources.mat_bioactive = 500
    s.resources.mat_metametal = 80; s.resources.mat_metaceramic = 80; s.resources.arcane_scrap = 80; s.resources.container_scrap = 80
    s.resources.essence_force = 500; s.resources.essence_high_energy = 500; s.resources.essence_creation = 500

    local menu0 = NHStore.progressMenu(s, "zh")
    local hangarEntry
    for _, row in ipairs(menu0.expansion) do if row.id == "mech_hangar" then hangarEntry = row; break end end
    assert(hangarEntry and hangarEntry.section == "workshop" and hangarEntry.level == 0 and hangarEntry.canBuy,
        "mech_hangar must appear as a workshop facility")

    assert(NHStore.buyUpgrade(s, { id = "mech_hangar", level = 0 }))
    assert(NHStore.level(s, "mech_hangar") == 1)
    -- Tier 2 part still blocked at Lv1
    local okT2, errT2 = NHStore.mechUnlock(s, "body_vanguard")
    assert(not okT2 and errT2 == "Mech Hangar level too low.")
    -- Verify Lv2 and Lv3 upgrades work and cap at max=3
    assert(NHStore.buyUpgrade(s, { id = "mech_hangar", level = 1 }))
    assert(NHStore.buyUpgrade(s, { id = "mech_hangar", level = 2 }))
    assert(NHStore.level(s, "mech_hangar") == 3)
    assert(not NHStore.buyUpgrade(s, { id = "mech_hangar", level = 3 }))
    -- Reset to Lv1 for the Lv1 starter unlock tests below
    s.levels.mech_hangar = 1

    -- Unlock full Lv1 starter suite (consumes precious metamaterials & essences once)
    local starterParts = { "body_recon", "arms_marksman", "legs_biped", "boost_gale", "core_pulse", "hw_anvil", "sw_swarm" }
    local metaBefore = s.resources.mat_metametal
    for _, pid in ipairs(starterParts) do
        local uOk, uRes = NHStore.mechUnlock(s, pid)
        assert(uOk and uRes.id == pid, "Unlock failed for " .. pid .. ": " .. tostring(uRes))
        assert(ms.isUnlocked(s, pid))
    end
    assert(s.resources.mat_metametal < metaBefore, "Unlocking blueprints must consume metamaterials")
    -- Duplicate unlock rejected
    assert(not NHStore.mechUnlock(s, "body_recon"))

    -- Draft editing does NOT consume stock, and blocks locked blueprints
    assert(not NHStore.mechSetDraft(s, "body", "body_vanguard"))
    assert(NHStore.mechSetDraft(s, "body", "body_recon"))
    assert(NHStore.mechSetDraft(s, "arms", "arms_marksman"))
    assert(NHStore.mechSetDraft(s, "legs", "legs_biped"))
    assert(NHStore.mechSetDraft(s, "booster", "boost_gale"))
    assert(NHStore.mechSetDraft(s, "core", "core_pulse"))
    assert(NHStore.mechSetDraft(s, "handPrimary", "hw_anvil"))
    assert(NHStore.mechSetDraft(s, "handBay", "hw_anvil")) -- same weapon in both hand slots!
    assert(NHStore.mechSetDraft(s, "shoulder", "sw_swarm"))

    -- Craft 1 of each part -> assemblyCheck MUST flag missing 2nd hw_anvil!
    for _, pid in ipairs(starterParts) do
        assert(NHStore.mechCraft(s, pid, 1))
        assert(ms.stockCount(s, pid) == 1)
    end
    local chk1 = ms.assemblyCheck(s)
    assert(not chk1.ready and chk1.reason == "Missing manufactured mech modules." and chk1.missingStock.hw_anvil == 1,
        "Equipping same weapon in Primary + Bay must require 2 stocked copies")

    -- Craft 2nd hw_anvil -> now assemblyCheck is READY! (Total load: 14+12+14+14+12+12+14 = 92 <= 105!)
    assert(NHStore.mechCraft(s, "hw_anvil", 1))
    assert(ms.stockCount(s, "hw_anvil") == 2)
    local chk2 = ms.assemblyCheck(s)
    assert(chk2.ready and chk2.eval.totalLoad == 92 and chk2.eval.outputCap == 105)

    -- First field summon consumes exact stock (2 hw_anvil, 1 of each other) and enters active service!
    local sumOk, active = NHStore.mechPrepareSummon(s)
    assert(sumOk and active and active.status == "ready" and active.armor == 600 and active.shield == 250)
    assert(active.ammo.primary == 120 and active.ammo.bay == 120 and active.ammo.shoulder == 8)
    for _, pid in ipairs(starterParts) do
        assert(ms.stockCount(s, pid) == 0, "First summon must consume stocked part " .. pid)
    end

    -- Subsequent intact summon is FREE (zero parts, zero logistics)!
    local sumOk2, active2 = NHStore.mechPrepareSummon(s)
    assert(sumOk2 and active2.status == "ready" and active2.armor == 600)

    -- Take damage & spend ammo -> status = "damaged"; redeploy still FREE preserving HP/ammo!
    assert(ms.syncFieldState(s, { armor = 360, shield = 0, ammo = { primary = 40, bay = 100, shoulder = 4 }, coreCharge = 55 }))
    assert(s.mech.active.status == "damaged" and s.mech.active.armor == 360)
    local sumDmg, activeDmg = NHStore.mechPrepareSummon(s)
    assert(sumDmg and activeDmg.status == "damaged" and activeDmg.armor == 360 and activeDmg.ammo.primary == 40)

    -- Enemy kills repair damaged mech progressively
    local kOk, kRes = ms.onEnemyKill(s, "boss")
    assert(kOk and kRes == "topped" and s.mech.active.armor == 360 + math.ceil(600 * 0.25))
    assert(s.mech.active.ammo.primary > 40 and s.mech.active.killsCredited == 1)

    -- Hideout Gold repair restores 100% ready!
    local qDmg = ms.goldRepairQuote(s)
    assert(qDmg and qDmg.needed and qDmg.cost >= 50)
    s.bankGold = qDmg.cost - 1
    assert(not NHStore.mechRepairGold(s))
    s.bankGold = qDmg.cost + 100
    local gOk, paid = NHStore.mechRepairGold(s)
    assert(gOk and paid == qDmg.cost and s.bankGold == 100)
    assert(s.mech.active.status == "ready" and s.mech.active.armor == 600 and s.mech.active.ammo.primary == 120)

    -- Heavy Wreck / Disabled state: normal summon blocked; kills advance progress & shrink gold fee!
    assert(ms.markDisabled(s))
    assert(s.mech.active.status == "disabled" and s.mech.active.repairProgress == 0)
    assert(not NHStore.mechPrepareSummon(s))
    local qDis0 = ms.goldRepairQuote(s)
    assert(qDis0.cost == 3000)

    -- Kill 2 bosses (+40%) + 1 elite (+6%) + 2 normals (+4%) = 50% progress!
    ms.onEnemyKill(s, "boss"); ms.onEnemyKill(s, "boss")
    ms.onEnemyKill(s, "elite")
    ms.onEnemyKill(s, "normal"); ms.onEnemyKill(s, "normal")
    assert(s.mech.active.repairProgress == 50)
    local qDis50 = ms.goldRepairQuote(s)
    assert(qDis50.cost == 1500, "50% kill-repair progress must halve Hideout gold buyout to 1500g")

    -- Emergency 4x10 logistics redeploy: rejects atomically if 1 pack short, succeeds when all 4 >= 10!
    s.resources.supply_logistics = 10
    s.resources.strike_logistics = 10
    s.resources.reinforcement_logistics = 10
    s.resources.intel_logistics = 9
    assert(not NHStore.mechPrepareSummon(s, { emergencyRepair = true }))
    assert(s.resources.supply_logistics == 10, "Failed emergency repair must not partially spend logistics packs")

    s.resources.intel_logistics = 12
    local eOk, eAct = NHStore.mechPrepareSummon(s, { emergencyRepair = true })
    assert(eOk and eAct.status == "ready" and eAct.armor == 600 and eAct.ammo.primary == 120)
    assert(s.resources.supply_logistics == nil and s.resources.strike_logistics == nil
        and s.resources.reinforcement_logistics == nil and s.resources.intel_logistics == 2)

    -- Disabled auto-finishes to ready when kill-repair reaches 100%
    assert(ms.markDisabled(s))
    for _ = 1, 5 do ms.onEnemyKill(s, "boss") end
    assert(s.mech.active.status == "ready" and s.mech.active.armor == 600 and s.mech.active.repairProgress == 100)

    -- Persistence round-trip via NHStore.commit -> NHStore.load
    s.mech.active.coreCharge = 77
    local cOk, cErr = NHStore.commit(s)
    assert(cOk, "NHStore.commit with populated mech state must succeed: " .. tostring(cErr))
    local reloaded = assert(NHStore.load())
    assert(reloaded.mech and reloaded.mech.active and reloaded.mech.active.coreCharge == 77)
    assert(reloaded.mech.unlocked.body_recon == true and reloaded.mech.draft.handBay == "hw_anvil")

    -- Total Destruction (obliterated / Nuclear Eject): active mech & mounted parts lost, blueprints & remaining stock intact!
    assert(NHStore.mechCraft(reloaded, "body_recon", 1))
    assert(ms.markDestroyed(reloaded))
    assert(reloaded.mech.active == false)
    assert(ms.isUnlocked(reloaded, "body_recon") and ms.isUnlocked(reloaded, "sw_swarm"), "All permanent blueprints must survive destruction")
    assert(ms.stockCount(reloaded, "body_recon") == 1, "Unused hangar stock must survive destruction")
end
print("3. Hangar Lv1-3, R&D/Craft, 2x hand-weapon stock check, tiered repair, 4x10 emergency redeploy & persistence passed.")

-- === 4. Hideout Mech Hangar UI Tab (Single Scrollbar, Zero Overflow & Full Dispatch) ===
do
    local width, height = 640, 360
    local clickId = nil
    local drawnTexts, drawnWidgets = {}, {}
    local scrollBarCount = 0

    function GuiCreate() return {} end
    function GuiStartFrame() drawnTexts = {}; drawnWidgets = {}; scrollBarCount = 0 end
    function GuiGetScreenDimensions() return width, height end
    function GuiZSet() end
    function GuiZSetForNextWidget() end
    function dofile_once(p)
        if p == "data/scripts/lib/utilities.lua" then
            GUI_OPTION = { AlwaysClickable = 3, NoPositionTween = 6, Layout_NoLayouting = 15 }
        end
    end
    function GuiOptionsAddForNextWidget() end
    function GuiOptionsAdd() end
    function GuiOptionsRemove() end
    function GuiAnimateBegin() end
    function GuiAnimateAlphaFadeIn() end
    function GuiAnimateEnd() end
    function GuiIdPushString() end
    function GuiIdPop() end
    function GuiColorSetForNextWidget() end
    function GuiImageNinePiece(_, id, x, y, w, h) drawnWidgets[id] = { x = x, y = y, w = w, h = h } end
    function GuiImage(_, id, x, y, sprite, _, sc, scY)
        drawnWidgets[id] = { x = x, y = y, w = sc or 1, h = scY or sc or 1, sprite = sprite }
        if sprite == "data/ui_gfx/1px_white.png" and id == 7100 then scrollBarCount = scrollBarCount + 1 end
    end
    function GuiGetPreviousWidgetInfo() return false, false, false, 0, 0, 0, 0 end
    function GuiTooltip() end
    function GuiGetImageDimensions() return 20, 20 end
    function MagicNumbersGetValue() return "20" end
    function GuiGetTextDimensions(_, v, sc)
        local w = 0
        for ch in tostring(v or ""):gmatch("[^\128-\191][\128-\191]*") do w = w + (#ch > 1 and 8 or 4) end
        return w * (sc or 1), 9 * (sc or 1)
    end
    function GuiText(_, x, y, v)
        drawnTexts[v] = { x = x, y = y }
    end
    function GuiButton(_, id, x, y, v)
        drawnTexts[v] = { x = x, y = y, id = id }
        drawnWidgets[id] = { x = x, y = y, text = v }
        return clickId == id
    end
    function InputIsMouseButtonDown() return false end
    function InputIsMouseButtonJustDown() return false end
    function InputIsMouseButtonJustUp() return false end
    function InputIsKeyDown() return false end
    function GameGetCameraBounds() return 0, 0, width, height end
    function DEBUG_GetMouseWorld() return 0, 0 end

    NHPerks = { enabled = false, panelSpace = function() return 0 end, draw = function() end }
    dofile("mods/noita_hideout/files/ui.lua")

    local s = assert(NHStore.load())
    s.runSerial = 1
    s.mech = ms.empty()
    s.levels.mech_hangar = 2
    s.resources.mat_metametal = 20; s.resources.mat_metaceramic = 20; s.resources.arcane_scrap = 20; s.resources.container_scrap = 20
    s.resources.mat_metal = 200; s.resources.mat_ceramic = 200; s.resources.mat_resin = 200; s.resources.mat_bioactive = 200
    s.resources.essence_force = 200; s.resources.essence_high_energy = 200; s.resources.essence_creation = 200
    s.resources.supply_logistics = 10; s.resources.strike_logistics = 10; s.resources.reinforcement_logistics = 10; s.resources.intel_logistics = 10
    s.bankGold = 5000
    assert(NHStore.mechUnlock(s, "body_recon"))
    assert(NHStore.mechUnlock(s, "body_vanguard"))
    assert(NHStore.mechUnlock(s, "arms_marksman"))
    assert(NHStore.mechUnlock(s, "legs_biped"))
    assert(NHStore.mechUnlock(s, "boost_gale"))
    assert(NHStore.mechUnlock(s, "core_pulse"))
    assert(NHStore.mechUnlock(s, "hw_anvil"))
    assert(NHStore.mechSetDraft(s, "body", "body_recon"))
    assert(NHStore.mechSetDraft(s, "arms", "arms_marksman"))
    assert(NHStore.mechSetDraft(s, "legs", "legs_biped"))
    assert(NHStore.mechSetDraft(s, "booster", "boost_gale"))
    assert(NHStore.mechSetDraft(s, "core", "core_pulse"))
    assert(NHStore.mechSetDraft(s, "handPrimary", "hw_anvil"))

    local function makeModel()
        return {
            open = true, near = true, mode = "case", lang = "zh",
            capacity = 4, revision = 1, maxUses = 3, stormInset = 30,
            bankGold = s.bankGold,
            resources = s.resources,
            mech = ms.view(s),
            secure_loot = {}, backpack_loot = {}, rig_loot = {}, gear = {}, native_slots = {},
            warehouse = {}, warehouse_capacity = { wand = 8, spell = 8, containers = 8, supplies = 8, equipment = 8, collection = 8, industrial = 16, materials = 8 },
            docks = {}, materials = {}, essences = {},
            progression = { expansion = {}, upgrade = {} }, recipes = {}, shopGoods = {},
        }
    end

    local lastAct, lastArg
    local function render(click)
        clickId = click
        lastAct, lastArg = nil, nil
        NHUI.draw(makeModel(), function(a, b) lastAct, lastArg = a, b end)
        clickId = nil
        return lastAct, lastArg
    end

    render()          -- prime
    render(211)       -- unfold Hideout
    render(228)       -- select Mech Hangar tab
    render()          -- draw Assembly subtab
    local panel = assert(drawnWidgets[210], "Hideout panel must render")
    assert(drawnTexts["整备装配"] and drawnTexts["研发制造"] and drawnTexts["服役修复"], "Mech subtabs must render")
    assert(drawnWidgets[9164] and drawnWidgets[9165] and drawnWidgets[9167] and drawnWidgets[9168],
        "Live 8-layer Mech Hangar preview sprites (legs, body, decoupled arm, standalone weapon) must render")
    assert(drawnTexts["机身"] and drawnTexts["手部"] and drawnTexts["腿部"],
        "Mech chassis slot labels must render below live preview")
    assert(scrollBarCount <= 1, "Mech Hangar must render at most 1 scrollbar, got " .. tostring(scrollBarCount))
    for k, t in pairs(drawnTexts) do
        if k == "机身" or k == "动力核心" or k == "整备装配" then
            assert(t.y >= panel.y, "Mech UI text overflowed above Hideout panel top: " .. k)
        end
    end

    -- Click [>] on slot 1 (body) -> dispatches set_draft to body_vanguard
    local act, arg = render(9202)
    assert(act == "mech_hangar" and arg and arg.op == "set_draft" and arg.slot == "body" and arg.partId == "body_vanguard",
        "Cycling body slot must dispatch mech_hangar set_draft")

    -- Switch to R&D subtab (9102), click craft on body_recon (9301)
    render(9102)
    render()
    act, arg = render(9301)
    assert(act == "mech_hangar" and arg and arg.op == "craft" and arg.partId == "body_recon" and arg.qty == 1,
        "Unlocked R&D card must dispatch mech_hangar craft")

    -- Switch to Service subtab (9103) with a disabled active mech -> verify Gold & 4x10 Logistics repair buttons + 2-step retire!
    for _, pid in ipairs({ "body_recon", "arms_marksman", "legs_biped", "boost_gale", "core_pulse", "hw_anvil" }) do
        assert(NHStore.mechCraft(s, pid, 1))
    end
    assert(NHStore.mechPrepareSummon(s))
    assert(ms.markDisabled(s))
    render(9103)
    render()
    act, arg = render(9401)
    assert(act == "mech_hangar" and arg and arg.op == "repair_gold", "Gold repair button must dispatch repair_gold")
    act, arg = render(9402)
    assert(act == "mech_hangar" and arg and arg.op == "repair_logistics", "4x10 logistics button must dispatch repair_logistics")
    -- Two-step retire guard: first click (9410) asks confirmation, second click (9411) dispatches retire
    act = render(9410)
    assert(not act and NHUI.mechState().retireConfirm == true, "Retire button must require confirmation")
    act, arg = render(9411)
    assert(act == "mech_hangar" and arg and arg.op == "retire", "Confirming retire must dispatch retire")
end
print("4. Hideout Mech Hangar UI tab (Assembly, R&D/Craft, Service/Repair, zero overflow) passed.")
print("ALL MECH STAGE 1 SPECS PASSED!")
