-- Hideout & Access-Point One-Click Full Restock Service:
--   * Hideout Home: 1.0x base rate; Holy Mountain Access Point / Portable Remote Terminal: 1.2x field rate.
--   * Restores: full HP, full negative-status/curse/fission cleanse (via NHSurgeryCleanse),
--     full equipped Shield charge + broken cell repair, and full Ammo Rig reserve + equipped gun magazine top-off.
--   * Atomic affordability check (carried wallet + Hideout bankGold): if short, refuses cleanly ("Insufficient gold.").
local M = {}

M.HP_FULL_COST      = 120 -- Base gold to restore 100% missing HP
M.CLEANSE_COST      = 40  -- Base flat gold when any negative status/burn/poison/curse/fission is active
M.SHIELD_CELL_COST  = 40  -- Base gold per missing shield cell (linear fractional ceil)
M.AMMO_COST_PER_PT  = 0.2 -- Base gold per missing ammo rig point (2g per 10 pts)
M.MAG_ONLY_COST     = 2   -- Nominal base gold when rig is full and only gun magazine needs top-off
M.FIELD_SURCHARGE   = 1.2 -- 1.2x surcharge at Holy Mountain access point & Remote Terminal

local function alive(e)
    return e and e ~= 0 and (not EntityGetIsAlive or EntityGetIsAlive(e))
end

local function scaleCost(base, rateMult)
    if not base or base <= 0 then return 0 end
    return math.max(1, math.ceil(base * (rateMult or 1.0) - 1e-6))
end

local function readWallet(player)
    if not alive(player) or not EntityGetFirstComponentIncludingDisabled then return 0, false end
    local w = EntityGetFirstComponentIncludingDisabled(player, "WalletComponent")
    if not w then return 0, false end
    local inf = ComponentGetValue2(w, "mHasReachedInf") == true
    local money = tonumber(ComponentGetValue2(w, "money")) or 0
    return math.max(0, math.floor(money)), inf
end

local function readLiveShieldCharge(state, player)
    local row = state and state.gearShield
    if not row or not row.item or not NHShields or not NHShields.types[row.item.kind] then
        return 0, 0, nil
    end
    local d = NHShields.types[row.item.kind]
    local maxCharge = d.cells * NHShields.cell
    local cur = row.item.charge or 0
    if alive(player) and EntityGetFirstComponentIncludingDisabled then
        local m = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", "nh_equipped_shield")
        if m and ComponentGetValue2(m, "name") == row.item.kind then
            local live = tonumber(ComponentGetValue2(m, "value_int"))
            if live ~= nil then cur = live end
        end
    end
    return math.max(0, math.min(maxCharge, cur)), maxCharge, d
end

local function equippedMagNeed(state)
    local need = 0
    if not state then return 0 end
    if state.weaponPrimary and state.weaponPrimary.item and NHPrimaryWeapons then
        local it = state.weaponPrimary.item
        if NHPrimaryWeapons.chassis[it.kind] then
            local st = NHPrimaryWeapons.stats(it.kind, it.build)
            local cur = it.rounds or 0
            if st and st.magazine and cur < st.magazine then
                need = need + (st.magazine - cur)
            end
        end
    end
    if state.weaponMulti and state.weaponMulti.item then
        local it = state.weaponMulti.item
        local def = (NHFirearms and NHFirearms.items[it.kind]) or (NHKatanas and NHKatanas.types[it.kind])
        if def and def.magazine and (it.rounds or 0) < def.magazine then
            need = need + (def.magazine - (it.rounds or 0))
        end
    end
    return need
end

-- Computes exact itemized quote (0g for any component already full/clean).
-- rateMult = 1.0 (Hideout Home) or 1.2 (Holy Mountain Access Point / Remote Terminal).
function M.quote(state, player, rateMult)
    rateMult = (type(rateMult) == "number" and rateMult > 0) and rateMult or 1.0
    local hpNeedFrac, hpMissingDisplay = 0, 0
    local hpBase = 0
    if alive(player) and EntityGetFirstComponentIncludingDisabled then
        local dm = EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
        if dm then
            local hp = tonumber(ComponentGetValue2(dm, "hp")) or 0
            local maxHp = tonumber(ComponentGetValue2(dm, "max_hp")) or 0
            if maxHp > 0 and hp < maxHp - 0.001 then
                hpNeedFrac = math.max(0, math.min(1, (maxHp - hp) / maxHp))
                local scale = (MagicNumbersGetValue and tonumber(MagicNumbersGetValue("GUI_HP_MULTIPLIER"))) or 25
                hpMissingDisplay = math.max(1, math.ceil((maxHp - hp) * scale - 1e-6))
                hpBase = math.max(1, math.ceil(hpNeedFrac * M.HP_FULL_COST))
            end
        end
    end

    local cleanseNeed = false
    if alive(player) and NHSurgeryCleanse and NHSurgeryCleanse.has then
        if EntityGetComponentIncludingDisabled or NHSurgeryCleanse ~= _G.NHRealSurgeryCleanse then
            cleanseNeed = NHSurgeryCleanse.has(player) == true
        end
    end
    local cleanseBase = cleanseNeed and M.CLEANSE_COST or 0

    local curShield, maxShield = readLiveShieldCharge(state, player)
    local shieldMissingCells = 0
    local shieldBase = 0
    if maxShield > 0 and curShield < maxShield then
        shieldMissingCells = (maxShield - curShield) / NHShields.cell
        shieldBase = math.max(1, math.ceil(shieldMissingCells * M.SHIELD_CELL_COST - 1e-6))
    end

    local ammoMissing = 0
    local ammoBase = 0
    local rigRow = state and state.gearRig
    if rigRow and rigRow.item and NHFirearms and NHFirearms.rigs[rigRow.item.kind] then
        local cap = NHFirearms.rigs[rigRow.item.kind].capacity or 0
        local cur = rigRow.item.reserve or 0
        if cap > cur then
            ammoMissing = cap - cur
            ammoBase = math.max(1, math.ceil(ammoMissing * M.AMMO_COST_PER_PT - 1e-6))
        end
    end
    local magNeed = equippedMagNeed(state)
    if ammoBase == 0 and magNeed > 0 then
        ammoBase = M.MAG_ONLY_COST
    end

    local hpCost      = scaleCost(hpBase, rateMult)
    local cleanseCost = scaleCost(cleanseBase, rateMult)
    local shieldCost  = scaleCost(shieldBase, rateMult)
    local ammoCost    = scaleCost(ammoBase, rateMult)
    local total       = hpCost + cleanseCost + shieldCost + ammoCost
    local needed      = (hpNeedFrac > 0) or cleanseNeed or (shieldMissingCells > 0) or (ammoMissing > 0) or (magNeed > 0)

    local walletGold, infGold = readWallet(player)
    local bankGold = math.max(0, math.floor((state and state.bankGold) or 0))
    local available = infGold and math.huge or (walletGold + bankGold)
    local canAfford = (not needed) or infGold or (available >= total)

    return {
        needed = needed,
        rateMult = rateMult,
        hpCost = hpCost,
        hpMissing = hpMissingDisplay,
        cleanseCost = cleanseCost,
        cleanseNeed = cleanseNeed,
        shieldCost = shieldCost,
        shieldMissingCells = shieldMissingCells,
        ammoCost = ammoCost,
        ammoMissing = ammoMissing,
        magNeed = magNeed,
        total = total,
        walletGold = walletGold,
        bankGold = bankGold,
        infGold = infGold,
        availableGold = available,
        canAfford = canAfford,
    }
end

-- Executes atomic full restock. Returns (ok, errOrResult).
-- Strictly refuses without partial charges if combined (wallet + bankGold) < total!
function M.execute(state, player, commit, rateMult, shieldRuntime)
    if not alive(player) or not state then return false, "Player unavailable." end
    local q = M.quote(state, player, rateMult)
    if not q.needed then return false, "Already at full condition." end
    if not q.canAfford then return false, "Insufficient gold." end

    local walletSpend = q.infGold and 0 or math.min(q.walletGold, q.total)
    local bankSpend   = q.infGold and 0 or math.max(0, q.total - walletSpend)

    local shieldBefore, shieldMax = readLiveShieldCharge(state, player)
    local updatedBays = {}
    local ok, err = commit(function(draft)
        if bankSpend > 0 then
            local curBank = math.floor(draft.bankGold or 0)
            if curBank < bankSpend then return false, "Insufficient gold." end
            draft.bankGold = curBank - bankSpend
        end
        if draft.gearShield and draft.gearShield.item and NHShields and NHShields.types[draft.gearShield.item.kind] then
            local d = NHShields.types[draft.gearShield.item.kind]
            local fullC = d.cells * NHShields.cell
            if (draft.gearShield.item.charge or 0) < fullC or (draft.gearShield.item.repair or 0) > 0 then
                draft.gearShield.item.charge = fullC
                draft.gearShield.item.repair = 0
                draft.gearShield.item.delay = 0
                draft.gearShield.epoch = (draft.revision or 0) + 1
            end
        end
        if draft.gearRig and draft.gearRig.item and NHFirearms and NHFirearms.rigs[draft.gearRig.item.kind] then
            local cap = NHFirearms.rigs[draft.gearRig.item.kind].capacity or 0
            if (draft.gearRig.item.reserve or 0) < cap then
                draft.gearRig.item.reserve = cap
                draft.gearRig.epoch = (draft.revision or 0) + 1
            end
        end
        if draft.weaponPrimary and draft.weaponPrimary.item and NHPrimaryWeapons and NHPrimaryWeapons.chassis[draft.weaponPrimary.item.kind] then
            local st = NHPrimaryWeapons.stats(draft.weaponPrimary.item.kind, draft.weaponPrimary.item.build)
            if st and st.magazine and (draft.weaponPrimary.item.rounds or 0) < st.magazine then
                draft.weaponPrimary.item.rounds = st.magazine
                draft.weaponPrimary.epoch = (draft.revision or 0) + 1
                updatedBays[#updatedBays + 1] = { bay = "weaponPrimary", epoch = draft.weaponPrimary.epoch, rounds = st.magazine }
            end
        end
        if draft.weaponMulti and draft.weaponMulti.item then
            local it = draft.weaponMulti.item
            local def = (NHFirearms and NHFirearms.items[it.kind]) or (NHKatanas and NHKatanas.types[it.kind])
            if def and def.magazine and (it.rounds or 0) < def.magazine then
                it.rounds = def.magazine
                draft.weaponMulti.epoch = (draft.revision or 0) + 1
                updatedBays[#updatedBays + 1] = { bay = "weaponMulti", epoch = draft.weaponMulti.epoch, rounds = def.magazine }
            end
        end
        return true
    end)
    if not ok then return false, err or "Restock failed." end

    -- 1) Deduct wallet share
    if walletSpend > 0 then
        local w = EntityGetFirstComponentIncludingDisabled(player, "WalletComponent")
        if w then
            local curM = tonumber(ComponentGetValue2(w, "money")) or 0
            ComponentSetValue2(w, "money", math.max(0, curM - walletSpend))
        end
    end

    -- 2) Restore full HP
    if q.hpMissing > 0 then
        local dm = EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
        if dm then
            local maxHp = tonumber(ComponentGetValue2(dm, "max_hp")) or 0
            if maxHp > 0 then ComponentSetValue2(dm, "hp", maxHp) end
        end
    end

    -- 3) Cleanse all negative statuses, curses, stains & fission residue
    if q.cleanseNeed and NHSurgeryCleanse and NHSurgeryCleanse.cleanse then
        NHSurgeryCleanse.cleanse(player)
    end

    -- 4) Sync shield live + trigger full-charge feedback
    if q.shieldMissingCells > 0 then
        if shieldRuntime and shieldRuntime.sync then shieldRuntime.sync(state, player) end
        if NHShieldFeedback and NHShieldFeedback.emit then
            NHShieldFeedback.emit(player, "full_charge", {
                before = shieldBefore, after = shieldMax, maxCharge = shieldMax,
            })
        end
    end

    -- 5) Sync currently virtual-held tactical weapon magazine if active
    if #updatedBays > 0 and NHTactical and NHTactical.activeWeapon then
        local held = NHTactical.activeWeapon(player)
        local activeBay = NHTactical.activeBay and NHTactical.activeBay() or nil
        for _, ub in ipairs(updatedBays) do
            if ub.bay == activeBay and held and EntityGetIsAlive(held) then
                local mag = EntityGetFirstComponentIncludingDisabled(held, "VariableStorageComponent", "nh_magazine")
                if mag then ComponentSetValue2(mag, "value_int", ub.rounds) end
                if NHTactical.syncEpoch then NHTactical.syncEpoch(ub.bay, ub.epoch) end
            end
        end
    end

    -- 6) Satisfying layered audio + recovery sparkles
    local px, py = EntityGetTransform(player)
    if GamePlaySound then
        if q.hpMissing > 0 or q.cleanseNeed then
            GamePlaySound("data/audio/Desktop/event_cues.bank", "event_cues/heart_fullhp/create", px or 0, py or 0)
        end
        if q.ammoMissing > 0 or q.magNeed > 0 then
            GamePlaySound("mods/noita_hideout/files/reload_audio/nh_reload.bank", "nh_reload/complete", px or 0, py or 0)
        end
    end
    if GameCreateCosmeticParticle and px and py then
        for i = 1, 10 do
            local ang = (i / 10) * math.pi * 2
            local mat = (i % 2 == 0) and "spark_green" or "spark_blue"
            GameCreateCosmeticParticle(mat, px, py - 4, 1, math.cos(ang) * 48, math.sin(ang) * 48 - 14, 0,
                0.18, 0.34, false, true, false, false, 0, 50)
        end
    end

    return true, {
        total = q.total,
        walletSpend = walletSpend,
        bankSpend = bankSpend,
        rateMult = q.rateMult,
        quote = q,
    }
end

NHHideoutRestock = M
return M
