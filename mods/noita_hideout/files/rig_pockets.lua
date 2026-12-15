-- Rig Quick-Slots ("state.rig") capacity, item filter, compaction, and Quick-Use Wheel hotkey config.
-- Capacity scales with equipped Ammo Rig:
--   * No rig:                 2 base tactical pockets
--   * ammo_rig (Lv1):         4 quick-slots
--   * improved_ammo_rig (Lv2): 6 quick-slots
--   * advanced_ammo_rig (Lv3): 8 quick-slots
-- All rig quick-slot items are at-risk assets (counted in backpack risk value,
-- packed into Lost Loadout Crate on insurance/rescue, cleared on true death).
local R = {}

R.baseCapacity = 2
R.rigCapacities = {
    ammo_rig = 4,
    improved_ammo_rig = 6,
    advanced_ammo_rig = 8,
}

local wheelKeys = {
    [10]  = "G",
    [226] = "Alt",
    [25]  = "V",
    [6]   = "C",
    [27]  = "X",
    [23]  = "T",
}

function R.quickWheelKeyCode()
    local code = ModSettingGet and tonumber(ModSettingGet("noita_hideout.quick_wheel_key")) or 10
    if not wheelKeys[code] then code = 10 end
    return code, wheelKeys[code]
end

function R.capacityForKind(kind)
    return (kind and R.rigCapacities[kind]) or R.baseCapacity
end

function R.capacity(state)
    local row = state and state.gearRig
    local kind = row and row.item and row.item.kind
    return R.capacityForKind(kind)
end

-- Returns true if an item kind is a usable mod consumable or tactical tool
-- eligible for Rig Quick-Slots and the Center Quick-Use Radial Wheel.
-- Excludes pouches/wallets/chains, weapons, rigs, backpacks, shields, pure industrial goods, and vanilla items.
function R.accepts(kind)
    if not kind then return false end
    if kind == "dose" or kind == "bandage" or kind == "summon_card" then return true end
    if NHMedkits and NHMedkits.capacity and NHMedkits.capacity(kind) then return true end
    if NHSurgeryKits and NHSurgeryKits.types and NHSurgeryKits.types[kind] then return true end
    if NHShields and NHShields.supply and NHShields.supply(kind) then return true end
    if NHFirearms and NHFirearms.packs and NHFirearms.packs[kind] then return true end
    if NHFoods and NHFoods.byId and NHFoods.byId[kind] then return true end
    if NHThrowables and NHThrowables.types and NHThrowables.types[kind] then return true end
    if NHTurrets and NHTurrets.types and NHTurrets.types[kind] then return true end
    if NHEquipment and NHEquipment.links and NHEquipment.links[kind] then return true end
    if NHLootBags and NHLootBags.types and NHLootBags.types[kind] then return true end
    if NHVitalPickups and NHVitalPickups.types and NHVitalPickups.types[kind] then return true end
    if NHRedRelics and NHRedRelics.types and NHRedRelics.types[kind] and not NHRedRelics.types[kind].katana then
        return true
    end
    return false
end

function R.usedCount(state)
    return #(state and state.rig or {})
end

function R.canFit(state, newCapacity)
    return R.usedCount(state) <= (newCapacity or R.baseCapacity)
end

-- Moves any rows at slot > newCapacity down into the lowest free slots in 1..newCapacity.
-- Clones modified rows so shallow transaction drafts stay isolated until commit.
function R.compactForCapacity(state, newCapacity)
    newCapacity = newCapacity or R.baseCapacity
    if not R.canFit(state, newCapacity) then return false end
    local used = {}
    local overflow = {}
    local rows = state.rig or {}
    for i, row in ipairs(rows) do
        local s = row.slot or 1
        if s >= 1 and s <= newCapacity and not used[s] then
            used[s] = true
        else
            overflow[#overflow + 1] = i
        end
    end
    local cursor = 1
    for _, i in ipairs(overflow) do
        while used[cursor] do cursor = cursor + 1 end
        if cursor > newCapacity then return false end
        used[cursor] = true
        local copy = {}
        for k, v in pairs(rows[i]) do copy[k] = v end
        copy.slot = cursor
        rows[i] = copy
    end
    return true
end

NHRigPockets = R
return R
