-- Attribute-based 8-material Wand Salvage engine (Phase 4 / Q6 & Q9):
-- Maps visible vanilla wand attributes (calibrated against gun_procedural.lua
-- across tiers 1..6 and 10, at 10g standard / 200g metamaterial sell prices)
-- to all 4 Standard Materials + 4 Metamaterials, with two anti-arbitrage guards:
--   1. Slow-reload free-multicast suppression (reload_time >= 60 caps apr at 2).
--   2. Starter wand floor (starting_wand / starting_bomb_wand -> low standard only, 0 meta).
local M = {}

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function M.isStarterWand(item)
    if type(item) ~= "table" then return false end
    local tpl = tostring(item.template or ""):lower()
    if tpl:find("starting_wand", 1, true) or tpl:find("starting_bomb_wand", 1, true) then
        return true
    end
    local nm = tostring(item.name or (item.item and item.item.item_name) or ""):lower()
    if nm == "default_gun" or nm == "bomb_wand" then
        return true
    end
    return false
end

function M.alwaysCastCount(item)
    local cards = item and item.cards
    if type(cards) ~= "table" then return 0 end
    local n = 0
    for _, card in pairs(cards) do
        if type(card) == "table" and card.item and card.item.permanently_attached then
            n = n + 1
        end
    end
    return n
end

-- Computes the 8-material body yield table for a stored wand record (excluding deck spell essences).
-- Zero-valued metamaterials are omitted so UI previews and stock writes stay crisp and clean.
function M.bodyYields(item)
    if M.isStarterWand(item) then
        return {
            mat_metal = 2,
            mat_ceramic = 2,
            mat_resin = 1,
            mat_bioactive = 1,
        }
    end

    local ability = (item and item.ability) or {}
    local gun = (item and item.gun_config) or {}
    local cast = (item and item.gunaction_config) or {}

    local manaMax = tonumber(ability.mana_max) or 120
    local manaCharge = tonumber(ability.mana_charge_speed) or 30
    local shuffle = gun.shuffle_deck_when_empty
    if shuffle == nil then shuffle = true end
    local isUnshuffle = (shuffle == false or shuffle == 0)
    local apr = math.max(1, tonumber(gun.actions_per_round) or 1)
    local capacity = math.max(1, math.floor((tonumber(gun.deck_capacity) or 4) + 0.5))
    local reloadTime = tonumber(gun.reload_time) or 45
    local castDelay = tonumber(cast.fire_rate_wait) or 15
    local spread = tonumber(cast.spread_degrees) or 3
    local speedMult = tonumber(cast.speed_multiplier) or 1.0
    local alwaysCasts = M.alwaysCastCount(item)

    local energy = math.max(0, manaMax) + math.max(0, manaCharge)
    -- Guardrail 1: gun_procedural.lua grants free multicast on slow-reloading wands (>= 60 frames).
    local effApr = reloadTime >= 60 and math.min(apr, 2) or apr

    -- 4 Standard Materials (10g sell / 40g base buy):
    --   Metal     <- cast delay + effective multicast
    --   Ceramic   <- reload time + spread control
    --   Resin     <- deck capacity
    --   Bioactive <- mana charge speed (gentle knee above 600)
    local delayScore = clamp(24 - castDelay, 0, 32)
    local metal = math.max(1, math.floor(1 + delayScore * 0.36 + (effApr - 1) * 2.8 + energy * 0.0050))

    local reloadScore = clamp(65 - reloadTime, 0, 65)
    local spreadScore = clamp(6 - spread, 0, 26)
    local ceramic = math.max(1, math.floor(1 + reloadScore * 0.20 + spreadScore * 0.42 + energy * 0.0040))

    local resin = math.max(1, math.floor(capacity * 0.80 + energy * 0.0038))

    local effCharge = manaCharge <= 600 and math.max(0, manaCharge) or (600 + (manaCharge - 600) * 0.55)
    local bioactive = math.max(1, math.floor(1 + effCharge / 30))

    local yields = {
        mat_metal = metal,
        mat_ceramic = ceramic,
        mat_resin = resin,
        mat_bioactive = bioactive,
    }

    -- 4 Metamaterials (200g sell / 800g base buy):
    --   Metametal   <- mid-tier energy gate + fast cast / true multicast / high speed mult (or <= -8f easter egg)
    --   Metaceramic <- mid-tier energy gate + fast reload / negative spread (or <= -15 deg easter egg)
    --   Arcane      <- high mana_max (>= 750) + always_cast (+1 each)
    --   Matrix      <- unshuffle x high capacity (>= 9), or giant shuffle deck (>= 18)
    local midGate = energy >= 650 and manaCharge >= 75

    local metametal = 0
    if midGate then
        local pts = 0
        if castDelay <= 12 then pts = pts + (14 - castDelay) * 0.13 end
        if reloadTime < 60 and apr >= 2 then pts = pts + math.min(3, apr - 1) * 0.70 end
        if speedMult >= 1.15 then pts = pts + math.min(1.5, (speedMult - 1.10) * 3.5) end
        if pts > 0 then metametal = math.floor(pts + energy / 1600) end
    end
    if castDelay <= -8 then metametal = math.max(metametal, 1) end
    metametal = math.min(6, metametal)
    if metametal > 0 then yields.mat_metametal = metametal end

    local metaceramic = 0
    if midGate then
        local pts = 0
        if reloadTime <= 22 then pts = pts + (26 - reloadTime) * 0.10 end
        if spread <= -2 then pts = pts + math.min(2.2, (-spread - 1) * 0.18) end
        if pts > 0 then metaceramic = math.floor(pts + energy / 1600) end
    end
    if spread <= -15 then metaceramic = math.max(metaceramic, 1) end
    metaceramic = math.min(6, metaceramic)
    if metaceramic > 0 then yields.mat_metaceramic = metaceramic end

    local arcane = alwaysCasts
    if manaMax >= 750 then
        arcane = arcane + math.min(6, 1 + math.floor((manaMax - 750) / 320))
    end
    if arcane > 0 then yields.arcane_scrap = arcane end

    local matrix = 0
    if isUnshuffle and capacity >= 9 then
        matrix = math.min(6, 1 + math.floor((capacity - 9) / 4))
    elseif capacity >= 18 then
        matrix = math.min(3, 1 + math.floor((capacity - 18) / 5))
    end
    if matrix > 0 then yields.container_scrap = matrix end

    return yields
end

function M.estimateSellValue(yields)
    if type(yields) ~= "table" then return 0 end
    local mat = NHMaterials
    local total = 0
    for key, amount in pairs(yields) do
        local def = mat and mat.types[key]
        if def and type(amount) == "number" and amount > 0 then
            total = total + amount * def.sellPrice
        end
    end
    return total
end

return M
