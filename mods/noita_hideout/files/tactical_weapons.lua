-- Tactical three-slot weapon catalog & ownership rules.
-- Separates Casting Mode (vanilla wands + 4 quickbar items + 7 small tool launchers)
-- from Tactical Mode (3 dedicated mod weapon bays: Primary, Multi-role, Support).
--
-- Primary bay (slot 7) is wired into schema, validation, HUD and death drops,
-- and kept intentionally reserved for the upcoming primary weapon line.
local TW = {}

TW.bays = {"weaponPrimary", "weaponMulti", "weaponSupport"}
TW.baySlots = {weaponPrimary = 7, weaponMulti = 8, weaponSupport = 9}
TW.slotToBay = {[7] = "weaponPrimary", [8] = "weaponMulti", [9] = "weaponSupport"}

-- Multi-class customizable primary weapons (Gunsmith line, bay slot 7).
local primaryWeapons = NHPrimaryWeapons or dofile("mods/noita_hideout/files/primary_weapons.lua")
TW.primaryOrder = {}
TW.primaryTypes = {}
for _, k in ipairs(primaryWeapons.order) do
    TW.primaryOrder[#TW.primaryOrder + 1] = k
    TW.primaryTypes[k] = true
end

-- Multi-role weapons (firearms, bow, battle staff, and katanas).
TW.multiOrder = {
    "scatter_revolver", "marksman_rifle", "battle_staff", "hunting_bow",
    "hf_blade", "hf_murasama", "dragon_king",
}
TW.multiTypes = {}
for _, k in ipairs(TW.multiOrder) do TW.multiTypes[k] = true end

-- Heavy support weapons (air-dropped / crafted heavy ordnance).
-- The 7 small tool launchers (derringer, flare_gun, sedative_launcher,
-- magic_tube, fire_tube, frost_tube, shock_tube) intentionally stay in
-- vanilla inventory_quick (Casting Mode).
TW.supportOrder = {
    "heavy_mg", "auto_grenade", "missile_launcher",
    "railgun", "heavy_plasma", "bfg", "mini_nuke_launcher",
}
TW.supportTypes = {}
for _, k in ipairs(TW.supportOrder) do TW.supportTypes[k] = true end

-- Returns "weaponPrimary" | "weaponMulti" | "weaponSupport" | nil
function TW.bayOf(kind)
    if not kind then return nil end
    if TW.primaryTypes[kind] then return "weaponPrimary" end
    if TW.multiTypes[kind] then return "weaponMulti" end
    if TW.supportTypes[kind] then return "weaponSupport" end
    return nil
end

-- Returns gear slot index 7 | 8 | 9 | nil (aligned with NHShields.fields)
function TW.slot(kind)
    local bay = TW.bayOf(kind)
    return bay and TW.baySlots[bay] or nil
end

function TW.isTacticalWeapon(kind)
    return TW.bayOf(kind) ~= nil
end

function TW.isSupportWeapon(kind)
    return kind ~= nil and TW.supportTypes[kind] == true
end

function TW.isMultiWeapon(kind)
    return kind ~= nil and TW.multiTypes[kind] == true
end

function TW.isPrimaryWeapon(kind)
    return kind ~= nil and TW.primaryTypes[kind] == true
end

-- Classifies tactical weapon family for reticle / HUD / runtime dispatch.
function TW.family(kind)
    if not kind then return nil end
    if TW.supportTypes[kind] then return "support" end
    if NHKatanas and NHKatanas.types[kind] then return "katana" end
    if kind == "hunting_bow" or kind == "battle_staff" then return "charge" end
    if NHFirearms and NHFirearms.modes and NHFirearms.modes.guns[kind] then return "firearm" end
    if TW.primaryTypes[kind] then return "firearm" end
    return nil
end

-- Validates an equipped tactical weapon record (stored in state.weaponPrimary/Multi/Support).
-- Support weapons equipped in a bay always occupy a single physical launcher (count == 1).
function TW.valid(item)
    if type(item) ~= "table" or not item.kind then return false end
    local kind = item.kind
    if TW.supportTypes[kind] then
        local guns = NHGuns or dofile("mods/noita_hideout/files/guns.lua")
        if not guns.types[kind] then return false end
        if item.count ~= nil and item.count ~= 1 then return false end
        local rounds = guns.rounds(item)
        return rounds ~= nil and rounds >= 1 and rounds <= guns.types[kind].capacity
    end
    if TW.primaryTypes[kind] then
        local pw = NHPrimaryWeapons or dofile("mods/noita_hideout/files/primary_weapons.lua")
        return pw.valid(item)
    end
    if TW.multiTypes[kind] then
        local firearms = NHFirearms or dofile("mods/noita_hideout/files/firearms.lua")
        if firearms.items[kind] and firearms.items[kind].magazine then
            return firearms.valid(item)
        end
        local katanas = NHKatanas or dofile("mods/noita_hideout/files/katanas.lua")
        if katanas.types[kind] then
            return katanas.valid(item)
        end
    end
    return false
end

-- Returns true if the item kind is a tactical weapon that can stack in storage
-- (currently support weapons can stack in warehouse/backpack/safe).
function TW.stackableCapacity(kind)
    if not TW.supportTypes[kind] then return nil end
    local guns = NHGuns or dofile("mods/noita_hideout/files/guns.lua")
    local g = guns.types[kind]
    return g and g.capacity or nil
end

function TW.hasAnyEquipped(state)
    if not state then return false end
    for _, bay in ipairs(TW.bays) do
        if state[bay] ~= nil then return true end
    end
    return false
end

-- Ordered list of currently occupied bays (Primary -> Multi -> Support).
function TW.occupiedBays(state)
    local out = {}
    if not state then return out end
    for _, bay in ipairs(TW.bays) do
        if state[bay] ~= nil then out[#out + 1] = bay end
    end
    return out
end

-- Friendly bay labels for HUD & notifications.
TW.bayMeta = {
    weaponPrimary = {key = "1", zh = "主武器",   en = "Primary",    shortZh = "主", shortEn = "PRI"},
    weaponMulti   = {key = "2", zh = "多功能",   en = "Multi-role", shortZh = "多", shortEn = "MUL"},
    weaponSupport = {key = "3", zh = "支援武器", en = "Support",    shortZh = "支", shortEn = "SUP"},
}

return TW
