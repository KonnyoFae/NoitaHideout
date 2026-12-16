-- Mech Hangar Persistent State, Two-Stage R&D/Manufacture, Assembly & Tiered Repair Engine.
-- Lifecycle:
--   1) Unlock blueprint permanently (precious metamaterials + essences, gated by Mech Hangar Lv1-3)
--   2) Manufacture consumable part stock (standard materials + small metamaterials)
--   3) Configure 5+3 draft loadout in Hideout (validated against Power Core EN Output cap)
--   4) First summon consumes stocked parts -> creates persistent Active Mech in service
--   5) Ready / Damaged: free redeploy (preserving remaining armor/ammo); kills & Hideout gold repair
--   6) Disabled (heavy wreck / emergency eject): repair 0->100% via kills or gold, OR spend 4x10 logistics
--      packs for instant full-repair emergency redeploy
--   7) Destroyed (obliterated / nuclear self-destruct): Active Mech & its mounted parts are lost;
--      all unlocked blueprints & remaining hangar stock stay intact.

local catalog = NHMechCatalog or dofile("mods/noita_hideout/files/mech_catalog.lua")

local S = {
    maxPartStock = 99,
    killArmorPct = { normal = 0.03, elite = 0.08, boss = 0.25 },
    killAmmoPct = { normal = 0.04, elite = 0.10, boss = 0.30 },
    killDisabledPct = { normal = 2, elite = 6, boss = 20 },
    goldPerArmorRatio = 1200,
    goldPerAmmoRatio = 350,
    goldPerDisabledPct = 30,
    minGoldRepairFee = 50,
}

local function whole(n)
    return type(n) == "number" and n >= 0 and n == math.floor(n) and n <= 2147483647
end

local function clamp(n, lo, hi)
    if n < lo then return lo end
    if n > hi then return hi end
    return n
end

local function copyLoadout(src)
    local out = {}
    if type(src) ~= "table" then return out end
    for _, slot in ipairs(catalog.allSlots) do
        local pid = src[slot]
        if pid ~= nil and catalog.matchesSlot(slot, pid) then
            out[slot] = pid
        end
    end
    return out
end

function S.empty()
    return {
        unlocked = {},
        stock = {},
        draft = {},
        lastLoadout = false,
        active = false,
    }
end

-- Normalize / migrate missing mech block on older saves safely.
function S.adopt(state)
    if type(state.mech) ~= "table" then
        state.mech = S.empty()
        return state.mech
    end
    local m = state.mech
    if type(m.unlocked) ~= "table" then m.unlocked = {} end
    if type(m.stock) ~= "table" then m.stock = {} end
    if type(m.draft) ~= "table" then m.draft = {} end
    if m.lastLoadout == nil then m.lastLoadout = false end
    if m.active == nil then m.active = false end
    return m
end

-- Strict persistence schema validator called by store.lua validate().
function S.validate(state)
    if state.mech == nil then return end
    local m = state.mech
    assert(type(m) == "table", "Invalid mech profile")
    assert(type(m.unlocked) == "table", "Invalid mech blueprints")
    for pid, flag in pairs(m.unlocked) do
        assert(catalog.parts[pid] and flag == true, "Invalid mech blueprint entry")
    end
    assert(type(m.stock) == "table", "Invalid mech part stock")
    for pid, qty in pairs(m.stock) do
        assert(catalog.parts[pid] and whole(qty) and qty >= 1 and qty <= S.maxPartStock, "Invalid mech stock entry")
    end
    assert(type(m.draft) == "table", "Invalid mech draft loadout")
    for slot, pid in pairs(m.draft) do
        assert(catalog.matchesSlot(slot, pid), "Invalid mech draft slot")
    end
    if m.lastLoadout ~= nil and m.lastLoadout ~= false then
        assert(type(m.lastLoadout) == "table", "Invalid mech lastLoadout")
        for slot, pid in pairs(m.lastLoadout) do
            assert(catalog.matchesSlot(slot, pid), "Invalid mech lastLoadout slot")
        end
    end
    if m.active ~= false then
        local a = m.active
        assert(type(a) == "table", "Invalid active mech")
        assert(a.status == "ready" or a.status == "damaged" or a.status == "disabled", "Invalid active mech status")
        assert(type(a.loadout) == "table", "Invalid active mech loadout")
        local eval = catalog.evaluate(a.loadout)
        assert(eval.valid, "Invalid active mech loadout stats")
        assert(whole(a.maxArmor) and a.maxArmor >= 1 and whole(a.armor) and a.armor <= a.maxArmor, "Invalid active mech armor")
        assert(whole(a.maxShield) and whole(a.shield) and a.shield <= a.maxShield, "Invalid active mech shield")
        assert(whole(a.coreCharge) and a.coreCharge <= 100, "Invalid active mech core charge")
        assert(whole(a.repairProgress) and a.repairProgress <= 100, "Invalid active mech repair progress")
        assert(type(a.ammo) == "table", "Invalid active mech ammo")
        for _, k in ipairs({ "primary", "bay", "shoulder" }) do
            assert(whole(a.ammo[k]) and a.ammo[k] <= (eval.ammoMax[k] or 0), "Invalid active mech ammo slot")
        end
        if a.killsCredited ~= nil then
            assert(whole(a.killsCredited), "Invalid active mech kill counter")
        end
    end
end

function S.hangarLevel(state)
    return (state.levels and state.levels.mech_hangar) or 0
end

function S.isUnlocked(state, partId)
    local m = state.mech
    return m and m.unlocked and m.unlocked[partId] == true or false
end

function S.stockCount(state, partId)
    local m = state.mech
    return (m and m.stock and m.stock[partId]) or 0
end

local function hasResources(state, cost, mult)
    mult = mult or 1
    local res = state.resources or {}
    for k, qty in pairs(cost or {}) do
        if (res[k] or 0) < qty * mult then
            return false, k
        end
    end
    return true
end

local function spendResources(state, cost, mult)
    mult = mult or 1
    state.resources = state.resources or {}
    for k, qty in pairs(cost or {}) do
        local nextVal = (state.resources[k] or 0) - qty * mult
        if nextVal <= 0 then state.resources[k] = nil else state.resources[k] = nextVal end
    end
end

-- === 1. Permanent Blueprint Unlock (Precious Metamaterials + Essences) ===
function S.unlockBlueprint(state, partId)
    local part = catalog.get(partId)
    if not part then return false, "Unknown mech module." end
    local m = S.adopt(state)
    local lv = S.hangarLevel(state)
    if lv < part.tier then return false, "Mech Hangar level too low." end
    if m.unlocked[partId] then return false, "Blueprint already unlocked." end
    if not hasResources(state, part.unlockCost, 1) then
        return false, "Not enough workshop resources."
    end
    spendResources(state, part.unlockCost, 1)
    m.unlocked[partId] = true
    return true, part
end

-- === 2. Consumable Part Manufacture (Standard Mats + Minor Meta) ===
function S.craftPart(state, partId, qty)
    qty = qty or 1
    if not whole(qty) or qty < 1 or qty > 20 then return false, "Invalid craft quantity." end
    local part = catalog.get(partId)
    if not part then return false, "Unknown mech module." end
    local m = S.adopt(state)
    local lv = S.hangarLevel(state)
    if lv < part.tier then return false, "Mech Hangar level too low." end
    if not m.unlocked[partId] then return false, "Blueprint is locked." end
    local current = m.stock[partId] or 0
    if current + qty > S.maxPartStock then return false, "Module storage is full." end
    if not hasResources(state, part.craftCost, qty) then
        return false, "Not enough workshop resources."
    end
    spendResources(state, part.craftCost, qty)
    m.stock[partId] = current + qty
    return true, m.stock[partId]
end

-- === 3. Draft Loadout Editing (Zero Stock Cost Until First Deploy!) ===
function S.setDraftSlot(state, slot, partId)
    if not catalog.slotToCategory[slot] then return false, "Unknown mech slot." end
    local m = S.adopt(state)
    if partId == nil or partId == false or partId == "" then
        if catalog.requiredSlots[slot] then
            return false, "Core mech slot cannot be empty."
        end
        m.draft[slot] = nil
        return true
    end
    if not catalog.matchesSlot(slot, partId) then return false, "Module does not fit this slot." end
    if not m.unlocked[partId] then return false, "Blueprint is locked." end
    m.draft[slot] = partId
    return true
end

-- Check whether current draft can be assembled & deployed right now.
function S.assemblyCheck(state)
    local m = S.adopt(state)
    local lv = S.hangarLevel(state)
    local eval = catalog.evaluate(m.draft)
    local needed = {}
    local lockedParts = {}
    for _, slot in ipairs(catalog.allSlots) do
        local pid = m.draft[slot]
        if pid then
            needed[pid] = (needed[pid] or 0) + 1
            if not m.unlocked[pid] then lockedParts[pid] = true end
        end
    end
    local missingStock = {}
    for pid, count in pairs(needed) do
        local have = m.stock[pid] or 0
        if have < count then
            missingStock[pid] = count - have
        end
    end
    local reason
    if lv < 1 then
        reason = "Facility is locked."
    elseif not eval.complete then
        reason = "Incomplete mech loadout."
    elseif next(lockedParts) then
        reason = "Blueprint is locked."
    elseif eval.overloaded then
        reason = "EN output overloaded."
    elseif next(missingStock) then
        reason = "Missing manufactured mech modules."
    end
    return {
        ready = reason == nil,
        reason = reason,
        eval = eval,
        needed = needed,
        missingStock = missingStock,
        lockedParts = lockedParts,
    }
end

local function fullActiveFrom(loadout, eval)
    return {
        loadout = copyLoadout(loadout),
        status = "ready",
        armor = eval.maxArmor,
        maxArmor = eval.maxArmor,
        shield = eval.maxShield,
        maxShield = eval.maxShield,
        ammo = {
            primary = eval.ammoMax.primary,
            bay = eval.ammoMax.bay,
            shoulder = eval.ammoMax.shoulder,
        },
        coreCharge = 0,
        repairProgress = 100,
        killsCredited = 0,
    }
end

local function refillActive(active)
    local eval = catalog.evaluate(active.loadout)
    active.maxArmor = eval.maxArmor
    active.maxShield = eval.maxShield
    active.armor = eval.maxArmor
    active.shield = eval.maxShield
    active.ammo = {
        primary = eval.ammoMax.primary,
        bay = eval.ammoMax.bay,
        shoulder = eval.ammoMax.shoulder,
    }
    active.repairProgress = 100
    active.status = "ready"
    return eval
end

-- === 4. Initial Assembly & Summon (Consumes Stocked Parts Once!) ===
function S.assembleActive(state)
    local m = S.adopt(state)
    if m.active ~= false then return false, "An active mech is already in service." end
    local check = S.assemblyCheck(state)
    if not check.ready then return false, check.reason end
    for pid, count in pairs(check.needed) do
        local rem = (m.stock[pid] or 0) - count
        if rem <= 0 then m.stock[pid] = nil else m.stock[pid] = rem end
    end
    m.active = fullActiveFrom(m.draft, check.eval)
    m.lastLoadout = copyLoadout(m.draft)
    return true, m.active, check.eval
end

-- Retire current active mech voluntarily in Hideout so player can assemble a fresh draft.
-- Parts mounted on the retired frame are expended (never refunded).
function S.retireActive(state)
    local m = S.adopt(state)
    if m.active == false then return false, "No active mech in service." end
    if type(m.active.loadout) == "table" then m.lastLoadout = copyLoadout(m.active.loadout) end
    m.active = false
    return true
end

-- Resolves a valid loadout for 4x10 emergency auto-fabrication fallback when no spare parts remain.
function S.emergencyFabricateLoadout(state)
    local m = state and state.mech
    if type(m) ~= "table" then return nil, nil end
    local candidates = {}
    if type(m.active) == "table" and type(m.active.loadout) == "table" then
        candidates[#candidates + 1] = m.active.loadout
    end
    if type(m.draft) == "table" then
        candidates[#candidates + 1] = m.draft
    end
    if type(m.lastLoadout) == "table" then
        candidates[#candidates + 1] = m.lastLoadout
    end
    for _, cand in ipairs(candidates) do
        local cleaned = copyLoadout(cand)
        local eval = catalog.evaluate(cleaned)
        if eval and eval.valid then
            return cleaned, eval
        end
    end
    return nil, nil
end

-- === 5. Summon Readiness & Emergency 4x10 Logistics Pack Redeploy ===
function S.hasEmergencyLogistics(state)
    local res = state.resources or {}
    local need = catalog.emergencyLogisticsEach
    for _, key in ipairs(catalog.logisticsPacks) do
        if (res[key] or 0) < need then return false, key end
    end
    return true
end

function S.emergencyRepairWithLogistics(state)
    local m = S.adopt(state)
    local a = m.active
    if a ~= false and a.status == "ready" then
        return false, "Active mech is already intact."
    end
    local fallbackLoadout, fallbackEval
    if a == false then
        fallbackLoadout, fallbackEval = S.emergencyFabricateLoadout(state)
        if not fallbackLoadout then
            return false, "No active mech in service."
        end
    end
    if not S.hasEmergencyLogistics(state) then
        return false, "Need 10 of each logistics pack for emergency repair."
    end
    local need = catalog.emergencyLogisticsEach
    for _, key in ipairs(catalog.logisticsPacks) do
        local rem = (state.resources[key] or 0) - need
        if rem <= 0 then state.resources[key] = nil else state.resources[key] = rem end
    end
    if a == false then
        -- Fallback emergency field fabrication: reproduces previous/draft mech config without requiring spare parts!
        m.active = fullActiveFrom(fallbackLoadout, fallbackEval)
        m.lastLoadout = copyLoadout(fallbackLoadout)
        return true, m.active
    end
    refillActive(a)
    if type(a.loadout) == "table" then m.lastLoadout = copyLoadout(a.loadout) end
    return true, a
end

-- Unified field summon gate:
-- - No active mech -> consumes stocked draft parts & assembles active mech;
--   OR when emergencyRepair=true and spare parts are missing, emergency-fabricates using previous/draft loadout for 4x10 packs!
-- - Ready or Damaged active mech -> ZERO part cost, redeploy with current armor/ammo
-- - Disabled active mech -> requires emergencyRepair=true (spends 4x10 logistics, zero part cost)
function S.prepareSummon(state, options)
    options = options or {}
    local m = S.adopt(state)
    if m.active == false then
        if options.emergencyRepair then
            local ok, res = S.emergencyRepairWithLogistics(state)
            if not ok then return false, res end
            return true, m.active, catalog.evaluate(m.active.loadout)
        end
        return S.assembleActive(state)
    end
    local a = m.active
    if a.status == "ready" or a.status == "damaged" then
        if options.emergencyRepair and a.status == "damaged" then
            local ok, res = S.emergencyRepairWithLogistics(state)
            if not ok then return false, res end
            return true, m.active, catalog.evaluate(m.active.loadout)
        end
        return true, a, catalog.evaluate(a.loadout)
    end
    if a.status == "disabled" then
        if options.emergencyRepair then
            local ok, err = S.emergencyRepairWithLogistics(state)
            if not ok then return false, err end
            return true, m.active, catalog.evaluate(m.active.loadout)
        end
        return false, "Mech is disabled; repair via kills/gold or use 4x10 logistics packs."
    end
    return false, "Invalid active mech state."
end

-- === 6. Combat Damage Sync, Disabled Heavy Wreck & Total Destruction ===
function S.syncFieldState(state, snap)
    local m = S.adopt(state)
    local a = m.active
    if a == false or type(snap) ~= "table" then return false end
    if a.status == "disabled" then return false end
    local eval = catalog.evaluate(a.loadout)
    if snap.armor ~= nil then
        a.armor = clamp(math.floor(snap.armor + 0.5), 0, a.maxArmor)
    end
    if snap.shield ~= nil then
        a.shield = clamp(math.floor(snap.shield + 0.5), 0, a.maxShield)
    end
    if snap.coreCharge ~= nil then
        a.coreCharge = clamp(math.floor(snap.coreCharge + 0.5), 0, 100)
    end
    if type(snap.ammo) == "table" then
        for _, k in ipairs({ "primary", "bay", "shoulder" }) do
            if snap.ammo[k] ~= nil then
                a.ammo[k] = clamp(math.floor(snap.ammo[k] + 0.5), 0, eval.ammoMax[k] or 0)
            end
        end
    end
    local ammoSpent = (a.ammo.primary < eval.ammoMax.primary)
        or (a.ammo.bay < eval.ammoMax.bay)
        or (a.ammo.shoulder < eval.ammoMax.shoulder)
    if a.armor < a.maxArmor or ammoSpent then
        a.status = "damaged"
    else
        a.status = "ready"
        a.repairProgress = 100
    end
    return true
end

function S.markDisabled(state)
    local m = S.adopt(state)
    local a = m.active
    if a == false then return false end
    if type(a.loadout) == "table" then m.lastLoadout = copyLoadout(a.loadout) end
    a.status = "disabled"
    a.armor = 0
    a.shield = 0
    a.repairProgress = 0
    return true
end

-- Complete destruction or Nuclear Eject: active mech & its mounted parts are lost,
-- permanent blueprints, unused hangar stock, and lastLoadout (for 4x10 fallback fabrication) remain intact.
function S.markDestroyed(state)
    local m = S.adopt(state)
    if m.active == false then return false end
    if type(m.active.loadout) == "table" then m.lastLoadout = copyLoadout(m.active.loadout) end
    m.active = false
    return true
end

-- === 7. Kill-Accelerated Repair & Hideout Gold-Accelerated Repair ===
function S.onEnemyKill(state, enemyTier)
    local m = S.adopt(state)
    local a = m.active
    if a == false then return false end
    local tier = S.killDisabledPct[enemyTier] and enemyTier or "normal"
    a.killsCredited = (a.killsCredited or 0) + 1
    local eval = catalog.evaluate(a.loadout)
    if a.status == "disabled" then
        local gain = S.killDisabledPct[tier] or 2
        a.repairProgress = clamp((a.repairProgress or 0) + gain, 0, 100)
        if a.repairProgress >= 100 then
            refillActive(a)
            return true, "repaired"
        end
        return true, "progress", a.repairProgress
    elseif a.status == "damaged" then
        local armorGain = math.max(1, math.ceil(a.maxArmor * (S.killArmorPct[tier] or 0.03)))
        a.armor = clamp(a.armor + armorGain, 0, a.maxArmor)
        a.shield = a.maxShield
        local ammoPct = S.killAmmoPct[tier] or 0.04
        for _, k in ipairs({ "primary", "bay", "shoulder" }) do
            local mx = eval.ammoMax[k] or 0
            if mx > 0 and a.ammo[k] < mx then
                a.ammo[k] = clamp(a.ammo[k] + math.max(1, math.ceil(mx * ammoPct)), 0, mx)
            end
        end
        local allFull = a.armor >= a.maxArmor
            and a.ammo.primary >= eval.ammoMax.primary
            and a.ammo.bay >= eval.ammoMax.bay
            and a.ammo.shoulder >= eval.ammoMax.shoulder
        if allFull then
            a.status = "ready"
            a.repairProgress = 100
            return true, "repaired"
        end
        return true, "topped"
    end
    return false
end

function S.goldRepairQuote(state)
    local m = state.mech
    if not m or m.active == false then return nil end
    local a = m.active
    if a.status == "ready" then return { needed = false, cost = 0, status = "ready" } end
    local eval = catalog.evaluate(a.loadout)
    if a.status == "disabled" then
        local remPct = clamp(100 - (a.repairProgress or 0), 1, 100)
        local cost = math.max(S.minGoldRepairFee, remPct * S.goldPerDisabledPct)
        return { needed = true, cost = cost, status = "disabled", remainingPct = remPct }
    end
    local missingArmorRatio = a.maxArmor > 0 and clamp((a.maxArmor - a.armor) / a.maxArmor, 0, 1) or 0
    local totalAmmoMax = (eval.ammoMax.primary or 0) + (eval.ammoMax.bay or 0) + (eval.ammoMax.shoulder or 0)
    local totalAmmoCur = (a.ammo.primary or 0) + (a.ammo.bay or 0) + (a.ammo.shoulder or 0)
    local missingAmmoRatio = totalAmmoMax > 0 and clamp((totalAmmoMax - totalAmmoCur) / totalAmmoMax, 0, 1) or 0
    local cost = math.max(S.minGoldRepairFee,
        math.ceil(missingArmorRatio * S.goldPerArmorRatio + missingAmmoRatio * S.goldPerAmmoRatio))
    return { needed = true, cost = cost, status = "damaged" }
end

function S.repairWithGold(state)
    local quote = S.goldRepairQuote(state)
    if not quote or not quote.needed then return false, "Active mech is already intact." end
    if (state.bankGold or 0) < quote.cost then return false, "Not enough stored gold." end
    state.bankGold = state.bankGold - quote.cost
    refillActive(state.mech.active)
    return true, quote.cost
end

-- Build lightweight read-only view snapshot for Hideout UI.
function S.view(state)
    local m = S.adopt(state)
    local check = S.assemblyCheck(state)
    local activeView = nil
    if m.active ~= false then
        local a = m.active
        local eval = catalog.evaluate(a.loadout)
        activeView = {
            status = a.status,
            armor = a.armor,
            maxArmor = a.maxArmor,
            shield = a.shield,
            maxShield = a.maxShield,
            ammo = { primary = a.ammo.primary, bay = a.ammo.bay, shoulder = a.ammo.shoulder },
            ammoMax = eval.ammoMax,
            coreCharge = a.coreCharge,
            repairProgress = a.repairProgress,
            killsCredited = a.killsCredited or 0,
            loadout = copyLoadout(a.loadout),
            eval = eval,
            goldQuote = S.goldRepairQuote(state),
            canEmergencyLogistics = S.hasEmergencyLogistics(state),
        }
    end
    local unlockedCopy, stockCopy = {}, {}
    for k, v in pairs(m.unlocked) do unlockedCopy[k] = v end
    for k, v in pairs(m.stock) do stockCopy[k] = v end
    local fbLoadout = S.emergencyFabricateLoadout(state)
    local hasLog = S.hasEmergencyLogistics(state)
    return {
        hangarLevel = S.hangarLevel(state),
        unlocked = unlockedCopy,
        stock = stockCopy,
        draft = copyLoadout(m.draft),
        assembly = check,
        active = activeView,
        hasFallbackLoadout = fbLoadout ~= nil,
        canEmergencyFabricate = (m.active == false) and (fbLoadout ~= nil) and hasLog,
    }
end

return S
