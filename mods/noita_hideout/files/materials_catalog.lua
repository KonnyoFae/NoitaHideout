-- Two-tier 4+4 mod materials system (Standard Materials + Metamaterials):
--   - Dual-form lifecycle: physical cells only inside world containers, numeric
--     in carried `state.fieldMaterials` and permanent Hideout `state.resources`.
--   - Dual-layer carried capacity per material:
--       safeCap(10 + 10 * safeLevel) + backpackCap(0 / 100 / 300 / 900)
--   - Bidirectional Gold <-> Materials market with fixed 4x base spread and
--     per-storm-cycle scarcity surge pricing (resets when each Cycle Storm ends).
local M = {
    order = {},
    standardOrder = {},
    metaOrder = {},
    types = {},
    surgeMultipliers = { 1.0, 1.25, 1.5, 2.0, 2.5 },
    backpackMaterialCaps = {
        backpack_1 = 100,
        backpack_2 = 300,
        backpack_3 = 900,
    },
    maxAmount = 9007199254740991,
}

local itemRoot = "mods/noita_hideout/files/items/"

local function define(key, tier, zh, en, shortZh, shortEn, iconFile, color)
    local isMeta = tier == "meta"
    local sellPrice = isMeta and 200 or 10
    local def = {
        key = key,
        tier = tier,
        isMeta = isMeta,
        zh = zh,
        en = en,
        shortZh = shortZh,
        shortEn = shortEn,
        icon = itemRoot .. iconFile,
        color = color,
        sellPrice = sellPrice,
        buyBase = sellPrice * 4,
        surgeStep = isMeta and 10 or 100,
        buyBatches = isMeta and { 1, 5, 10 } or { 1, 10, 50 },
        sellBatches = isMeta and { 1, 5, 10 } or { 1, 10, 50 },
    }
    M.order[#M.order + 1] = key
    if isMeta then
        M.metaOrder[#M.metaOrder + 1] = key
    else
        M.standardOrder[#M.standardOrder + 1] = key
    end
    M.types[key] = def
end

-- 4 Standard Materials (sell 10g / base buy 40g, surge every 100 bought per storm cycle)
define("mat_metal",      "standard", "金属",     "Metal",             "金", "Mt", "mat_metal.png",       { 0.72, 0.77, 0.80 })
define("mat_ceramic",    "standard", "陶瓷",     "Ceramic",           "陶", "Ce", "mat_ceramic.png",     { 0.89, 0.87, 0.83 })
define("mat_resin",      "standard", "树脂",     "Resin",             "树", "Rs", "mat_resin.png",       { 0.85, 0.64, 0.25 })
define("mat_bioactive",  "standard", "活性",     "Bioactive",         "活", "Bi", "mat_bioactive.png",   { 0.30, 0.83, 0.54 })

-- 4 Metamaterials (sell 200g / base buy 800g, surge every 10 bought per storm cycle)
-- Note: `arcane_scrap` and `container_scrap` reuse legacy resource keys for 100% save compatibility.
define("mat_metametal",  "meta",     "超金属",   "Metametal",         "超金", "MM", "mat_metametal.png",  { 0.42, 0.66, 1.00 })
define("mat_metaceramic","meta",     "超陶瓷",   "Metaceramic",       "超陶", "MC", "mat_metaceramic.png",{ 0.94, 0.84, 0.48 })
define("arcane_scrap",   "meta",     "奥术物质", "Arcane matter",     "奥术", "Ar", "mat_arcane.png",     { 0.71, 0.48, 1.00 })
define("container_scrap","meta",     "炼金基质", "Alchemical matrix", "基质", "Mx", "mat_matrix.png",     { 0.27, 0.88, 0.82 })

local function isWhole(n)
    return type(n) == "number" and n >= 0 and n <= M.maxAmount and n == math.floor(n)
end

-- === Dual-layer carried capacity ===

function M.safeCap(state)
    local lv = state and state.levels and state.levels.safe or 0
    if type(lv) ~= "number" or lv < 0 then lv = 0 end
    return 10 + 10 * lv
end

function M.backpackCapForKind(kind)
    return (kind and M.backpackMaterialCaps[kind]) or 0
end

function M.backpackCap(state)
    local row = state and state.gearBackpack
    local kind = row and row.item and row.item.kind
    return M.backpackCapForKind(kind)
end

function M.totalCap(state)
    return M.safeCap(state) + M.backpackCap(state)
end

function M.canFitMaterialCap(state, newBackpackKind)
    local fm = state and state.fieldMaterials
    if not fm then return true end
    local cap = M.safeCap(state) + M.backpackCapForKind(newBackpackKind)
    for key, amount in pairs(fm) do
        if M.types[key] and (amount or 0) > cap then
            return false, key, amount, cap
        end
    end
    return true
end

-- === Field materials lifecycle ===

function M.fieldAmount(state, key)
    local fm = state and state.fieldMaterials
    return (fm and fm[key]) or 0
end

function M.hasField(state)
    local fm = state and state.fieldMaterials
    if not fm then return false end
    for _, key in ipairs(M.order) do
        if (fm[key] or 0) > 0 then return true end
    end
    return false
end

-- Adds carried field material up to totalCap(state). Never silently drops overflow.
-- Returns accepted, overflow.
function M.addField(state, key, amount)
    if not M.types[key] or not isWhole(amount) or amount == 0 then
        return 0, amount or 0
    end
    state.fieldMaterials = state.fieldMaterials or {}
    local cur = state.fieldMaterials[key] or 0
    local cap = M.totalCap(state)
    local space = math.max(0, cap - cur)
    local accepted = math.min(amount, space)
    if accepted > 0 then
        state.fieldMaterials[key] = cur + accepted
    end
    return accepted, amount - accepted
end

-- Atomically transfers all carried fieldMaterials into permanent Hideout state.resources.
-- Returns sorted list {{key=k, amount=n}, ...} if anything was deposited, else nil.
function M.depositFieldToHideout(state)
    local fm = state and state.fieldMaterials
    if not fm then return nil end
    state.resources = state.resources or {}
    local maxRes = (NHStore and NHStore.maxResourceAmount) or M.maxAmount
    local deposited = {}
    for _, key in ipairs(M.order) do
        local carried = fm[key] or 0
        if carried > 0 then
            local cur = state.resources[key] or 0
            local headroom = math.max(0, maxRes - cur)
            local moved = math.min(carried, headroom)
            if moved > 0 then
                state.resources[key] = cur + moved
                local left = carried - moved
                fm[key] = left > 0 and left or nil
                deposited[#deposited + 1] = { key = key, amount = moved }
            end
        end
    end
    return #deposited > 0 and deposited or nil
end

-- Splits carried field materials into safe-protected portion vs at-risk backpack overflow.
function M.splitAtRisk(state)
    local safeLimit = M.safeCap(state)
    local protected, overflow = {}, {}
    local hasOverflow = false
    local fm = state and state.fieldMaterials or {}
    for _, key in ipairs(M.order) do
        local n = fm[key] or 0
        if n > 0 then
            local keep = math.min(n, safeLimit)
            local drop = n - keep
            if keep > 0 then protected[key] = keep end
            if drop > 0 then
                overflow[key] = drop
                hasOverflow = true
            end
        end
    end
    return protected, overflow, hasOverflow
end

-- Rescue / insurance: keeps safe-protected materials on player, returns overflow table for lost crate.
function M.packOverflowForRescue(draft)
    local protected, overflow, hasOverflow = M.splitAtRisk(draft)
    if not hasOverflow then return nil end
    draft.fieldMaterials = protected
    return overflow
end

-- True death (endRun): safe-protected portion is preserved into permanent Hideout storage;
-- backpack overflow beyond safeCap is permanently lost.
function M.clearOverflowOnEndRun(state)
    local fm = state and state.fieldMaterials
    if not fm or not next(fm) then
        state.fieldMaterials = {}
        return
    end
    local safeLimit = M.safeCap(state)
    local maxRes = (NHStore and NHStore.maxResourceAmount) or M.maxAmount
    state.resources = state.resources or {}
    local remaining = {}
    for _, key in ipairs(M.order) do
        local n = fm[key] or 0
        if n > 0 then
            local keep = math.min(n, safeLimit)
            if keep > 0 then
                local cur = state.resources[key] or 0
                local moved = math.min(keep, math.max(0, maxRes - cur))
                if moved > 0 then state.resources[key] = cur + moved end
                local leftover = keep - moved
                if leftover > 0 then remaining[key] = leftover end
            end
        end
    end
    state.fieldMaterials = remaining
end

-- Risk-only sell value of carried materials (excludes safeCap protected quota).
function M.atRiskValue(state)
    local safeLimit = M.safeCap(state)
    local fm = state and state.fieldMaterials
    if not fm then return 0 end
    local total = 0
    for _, key in ipairs(M.order) do
        local n = fm[key] or 0
        if n > safeLimit then
            total = total + (n - safeLimit) * M.types[key].sellPrice
        end
    end
    return total
end

-- === Storm-cycle scarcity surge & Gold <-> Materials market ===

function M.currentStormCycle()
    if GlobalsGetValue then
        local sched = GlobalsGetValue("cycle_storm.schedule.v3", "")
        if type(sched) == "string" and sched ~= "" then
            return sched
        end
    end
    return "cycle_0"
end

function M.purchasedInCycle(state, key, cycleId)
    local surge = state and state.marketSurge
    if not surge or surge.cycle ~= cycleId or not surge.purchased then return 0 end
    return surge.purchased[key] or 0
end

function M.unitBuyPrice(key, purchasedCount)
    local def = M.types[key]
    if not def then return nil end
    local tierIdx = math.min(#M.surgeMultipliers, math.floor((purchasedCount or 0) / def.surgeStep) + 1)
    local mult = M.surgeMultipliers[tierIdx]
    return math.floor(def.buyBase * mult + 0.5), mult, tierIdx
end

-- Computes exact marginal-bracket total price so buying xN once equals buying x1 N times.
function M.quoteBuy(state, key, quantity, cycleId)
    local def = M.types[key]
    if not def or not isWhole(quantity) or quantity < 1 then return nil end
    cycleId = cycleId or M.currentStormCycle()
    local purchased = M.purchasedInCycle(state, key, cycleId)
    local step = def.surgeStep
    local maxTier = #M.surgeMultipliers
    local curUnit, curMult, curTier = M.unitBuyPrice(key, purchased)

    local totalGold = 0
    local rem = quantity
    local cursor = purchased
    while rem > 0 do
        local tierIdx = math.min(maxTier, math.floor(cursor / step) + 1)
        local unitPrice = math.floor(def.buyBase * M.surgeMultipliers[tierIdx] + 0.5)
        local take
        if tierIdx >= maxTier then
            take = rem
        else
            local nextBoundary = tierIdx * step
            take = math.min(rem, nextBoundary - cursor)
        end
        if take > math.floor((M.maxAmount - totalGold) / unitPrice) then
            return nil, "Price exceeds safe limit."
        end
        totalGold = totalGold + take * unitPrice
        cursor = cursor + take
        rem = rem - take
    end

    local nextStepRemaining = curTier < maxTier and (curTier * step - purchased) or 0
    return {
        key = key,
        quantity = quantity,
        totalGold = totalGold,
        unitPrice = curUnit,
        multiplier = curMult,
        tier = curTier,
        maxTier = maxTier,
        purchased = purchased,
        surgeStep = step,
        nextStepRemaining = nextStepRemaining,
        cycle = cycleId,
    }
end

function M.quoteSell(state, key, quantity)
    local def = M.types[key]
    if not def or not isWhole(quantity) or quantity < 1 then return nil end
    local stock = (state and state.resources and state.resources[key]) or 0
    if quantity > math.floor(M.maxAmount / def.sellPrice) then return nil end
    return {
        key = key,
        quantity = quantity,
        unitPrice = def.sellPrice,
        totalGold = quantity * def.sellPrice,
        stock = stock,
    }
end

function M.buy(state, key, quantity, cycleId)
    local def = M.types[key]
    if not def then return false, "Unknown material." end
    if not isWhole(quantity) or quantity < 1 then return false, "Invalid quantity." end
    cycleId = cycleId or M.currentStormCycle()
    local quote, err = M.quoteBuy(state, key, quantity, cycleId)
    if not quote then return false, err or "Invalid trade quote." end
    state.resources = state.resources or {}
    local maxRes = (NHStore and NHStore.maxResourceAmount) or M.maxAmount
    local stock = state.resources[key] or 0
    if quantity > maxRes - stock then return false, "Resource storage is full." end
    local paid, reason = NHStore.spendGold(state, quote.totalGold)
    if not paid then return false, reason end
    state.resources[key] = stock + quantity

    local nextPurchased = {}
    if state.marketSurge and state.marketSurge.cycle == cycleId and state.marketSurge.purchased then
        for k, v in pairs(state.marketSurge.purchased) do nextPurchased[k] = v end
    end
    nextPurchased[key] = (nextPurchased[key] or 0) + quantity
    state.marketSurge = { cycle = cycleId, purchased = nextPurchased }
    return true, quote
end

function M.sell(state, key, quantity)
    local def = M.types[key]
    if not def then return false, "Unknown material." end
    if not isWhole(quantity) or quantity < 1 then return false, "Invalid quantity." end
    state.resources = state.resources or {}
    local stock = state.resources[key] or 0
    if stock < quantity then return false, "Not enough hideout resources." end
    local quote = M.quoteSell(state, key, quantity)
    if not quote then return false, "Invalid trade quote." end
    local credited, reason = NHStore.creditGold(state, quote.totalGold)
    if not credited then return false, reason end
    local left = stock - quantity
    state.resources[key] = left > 0 and left or nil
    return true, quote
end

-- === Save validation ===

function M.validateMap(map, whole, label)
    assert(type(map) == "table", "Invalid " .. label)
    for k, n in pairs(map) do
        assert(M.types[k] ~= nil and whole(n) and n > 0, "Invalid " .. label .. " entry")
    end
end

function M.validate(s, whole)
    if s.fieldMaterials ~= nil then
        M.validateMap(s.fieldMaterials, whole, "field materials")
        local cap = M.totalCap(s)
        for _, n in pairs(s.fieldMaterials) do
            assert(n <= cap, "Field materials exceed carried capacity")
        end
    end
    if s.marketSurge ~= nil then
        assert(type(s.marketSurge) == "table", "Invalid market surge")
        assert(type(s.marketSurge.cycle) == "string" and #s.marketSurge.cycle > 0 and #s.marketSurge.cycle <= 64,
            "Invalid market surge cycle")
        assert(type(s.marketSurge.purchased) == "table", "Invalid market surge history")
        for k, n in pairs(s.marketSurge.purchased) do
            assert(M.types[k] ~= nil and whole(n) and n > 0, "Invalid market surge entry")
        end
    end
end

return M
