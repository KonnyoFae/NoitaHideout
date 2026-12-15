-- Unified death & rescue drop system ("Lost Loadout Crate").
-- - True death (endRun): permanently clears droppable equipped gear (shield, charger, rig, ammo, backpack),
--   all backpack contents, backpack pouches, and crates from the ended run. Data Link, Safe, Warehouse,
--   Bank and progression survive.
-- - Insurance / companion rescue: atomically packs all droppable equipped gear + backpack + backpack contents
--   into an indestructible fireproof/acidproof crate at the fatal coordinates (x, y) for in-run recovery.
local D = {}

-- Data Link ("gearLink") is explicitly NOT in this list: it never drops on death or rescue!
D.droppableGearFields = {
    "gearShield", "gearCharger", "gearRig", "gearAmmo", "gearBackpack",
    "weaponPrimary", "weaponMulti", "weaponSupport",
}
D.crateProximity = 48

local function copyRow(row)
    if not row then return nil end
    local r = {}
    for k, v in pairs(row) do r[k] = v end
    return r
end

function D.hasDroppableLoadout(state)
    if not state then return false end
    for _, field in ipairs(D.droppableGearFields) do
        if state[field] ~= nil then return true end
    end
    if state.backpack and #state.backpack > 0 then return true end
    if state.rig and #state.rig > 0 then return true end
    for _, p in pairs(state.pouches or {}) do
        if p.location == "backpack" then return true end
    end
    if NHMaterials then
        local _, _, hasOverflow = NHMaterials.splitAtRisk(state)
        if hasOverflow then return true end
    end
    return false
end

-- Called inside NHStore.endRun(state, run_id) on true death / run close.
-- Clears droppable equipped gear, backpack, backpack contents, backpack/crate pouches,
-- backpack overflow materials (safe-protected materials are preserved in Hideout storage), and ended-run crates.
function D.clearOnEndRun(state)
    if NHMaterials then
        NHMaterials.clearOverflowOnEndRun(state)
    end
    for _, field in ipairs(D.droppableGearFields) do
        state[field] = nil
    end
    state.backpack = {}
    state.rig = {}
    for id, p in pairs(state.pouches or {}) do
        if p.location == "backpack" or p.location == "crate" then
            state.pouches[id] = nil
        end
    end
    state.lostCrates = {}
end

local function isCrateEmpty(state, crate)
    if not crate then return true end
    for _, field in ipairs(D.droppableGearFields) do
        if crate.gear and crate.gear[field] ~= nil then return false end
    end
    if crate.items and #crate.items > 0 then return false end
    if crate.materials and next(crate.materials) ~= nil then return false end
    for _, p in pairs(state.pouches or {}) do
        if p.location == "crate" and p.crateId == crate.id then return false end
    end
    return true
end

-- Packs droppable gear + backpack + backpack contents + overflow field materials into a new crate record on a commit draft.
-- Returns crateId when a crate was created, or nil when the player had nothing droppable.
function D.packRescueCrate(draft, x, y)
    if not D.hasDroppableLoadout(draft) then return nil end
    if draft.nextItemId >= NHStore.maxResourceAmount then return nil end
    local crateId = draft.nextItemId
    draft.nextItemId = crateId + 1
    local overflowMats = NHMaterials and NHMaterials.packOverflowForRescue(draft) or nil
    local crate = {
        id = crateId,
        run = draft.runSerial,
        x = math.floor((x or 0) + 0.5),
        y = math.floor((y or 0) + 0.5),
        gear = {},
        items = {},
        materials = overflowMats,
    }
    for _, field in ipairs(D.droppableGearFields) do
        if draft[field] ~= nil then
            crate.gear[field] = copyRow(draft[field])
            draft[field] = nil
        end
    end
    local nextSlot = 1
    for _, row in ipairs(draft.backpack or {}) do
        local copied = copyRow(row)
        copied.slot = nextSlot
        nextSlot = nextSlot + 1
        crate.items[#crate.items + 1] = copied
    end
    draft.backpack = {}
    for _, row in ipairs(draft.rig or {}) do
        local copied = copyRow(row)
        copied.slot = nextSlot
        nextSlot = nextSlot + 1
        crate.items[#crate.items + 1] = copied
    end
    draft.rig = {}
    for _, p in pairs(draft.pouches or {}) do
        if p.location == "backpack" then
            p.location = "crate"
            p.crateId = crateId
            p.slot = nextSlot
            nextSlot = nextSlot + 1
        end
    end
    draft.lostCrates = draft.lostCrates or {}
    draft.lostCrates[crateId] = crate
    return crateId
end

function D.preloadCrateEntity(x, y)
    local entity = EntityLoad("mods/noita_hideout/files/items/lost_loadout_crate.xml", x, y)
    if not entity or entity == 0 then return nil end
    local tag = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_crate_id")
    if not tag then
        EntityKill(entity)
        return nil
    end
    return entity, tag
end

function D.stampCrateEntity(state, entity, crateId, tag)
    tag = tag or (entity and entity ~= 0 and EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_crate_id"))
    if not tag or not crateId then return false end
    ComponentSetValue2(tag, "value_int", crateId)
    ComponentSetValue2(tag, "value_string", tostring(state.profile) .. "/" .. tostring(state.runSerial) .. "/" .. tostring(crateId))
    return true
end

function D.spawnCrateEntity(state, crateId, x, y)
    if not crateId then return nil end
    local entity, tag = D.preloadCrateEntity(x, y)
    if not entity then return nil end
    D.stampCrateEntity(state, entity, crateId, tag)
    return entity
end

function D.crateEntityId(state, entity)
    if not state or not entity or entity == 0 or not EntityGetIsAlive(entity) then return nil end
    local tag = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_crate_id")
    if not tag then return nil end
    local id = ComponentGetValue2(tag, "value_int")
    local scope = ComponentGetValue2(tag, "value_string")
    local expected = tostring(state.profile) .. "/" .. tostring(state.runSerial) .. "/" .. tostring(id)
    if scope ~= expected then return nil end
    return id
end

-- Stores a row into preferred container ("backpack" -> "safe"), merging stacks when supported.
local function fileRowInto(draft, row, containers, preferredSlot)
    local item = row.item
    local isBackpackItem = NHBackpacks and NHBackpacks.types[item.kind] ~= nil
    for _, dest in ipairs(containers) do
        local rigBlocked = dest == "rig" and not (NHRigPockets and NHRigPockets.accepts(item.kind))
        if not (dest == "backpack" and isBackpackItem) and not rigBlocked then
            -- 1) Try stacking cards or stackable consumables/packs
            if item.kind == "summon_card" then
                local slot, idx = NHCompanions.cardSlot(draft, dest, preferredSlot, item, item.count or 1)
                if slot then
                    if NHCompanions.put(draft, dest, slot, idx, item, row.id, row.origin) then
                        return true, dest, slot
                    end
                end
            elseif item.kind == "dose" then
                local rem = item.remaining or NHStore.doseDurability
                local cnt = item.count or 1
                if rem == NHStore.doseDurability then
                    for _, existing in ipairs(draft[dest] or {}) do
                        if existing.item.kind == "dose" and (not preferredSlot or existing.slot == preferredSlot)
                            and NHStore.acceptsDose(existing.item, rem, item.subtype)
                            and cnt <= NHStore.maxResourceAmount - (existing.item.count or 1) then
                            existing.item.count = (existing.item.count or 1) + cnt
                            return true, dest, existing.slot
                        end
                    end
                end
                local slot = NHStore.freeSlot(draft, dest, preferredSlot, "dose")
                if slot then
                    local copied = copyRow(row)
                    copied.slot = slot
                    draft[dest][#draft[dest] + 1] = copied
                    return true, dest, slot
                end
            else
                local stackSlot, stackIdx = NHStore.stackSlot(draft, dest, item, preferredSlot)
                if stackIdx then
                    NHStore.mergeStack(draft[dest][stackIdx].item, item)
                    return true, dest, stackSlot
                end
                local slot = NHStore.freeSlot(draft, dest, preferredSlot, item.kind)
                if slot then
                    local copied = copyRow(row)
                    copied.slot = slot
                    draft[dest][#draft[dest] + 1] = copied
                    return true, dest, slot
                end
            end
        end
    end
    return false
end

-- Atomically equips empty gear slots (backpack first!) and moves all possible crate items into backpack/safe.
-- Returns ok, emptied, movedCount
function D.lootAll(draft, crateId)
    local crate = draft.lostCrates and draft.lostCrates[crateId]
    if not crate or crate.run ~= draft.runSerial then return false, false, 0 end
    local moved = 0
    -- 1) Re-equip backpack first so its slots open up for the rest of the crate!
    if crate.gear.gearBackpack and not draft.gearBackpack then
        draft.gearBackpack = copyRow(crate.gear.gearBackpack)
        crate.gear.gearBackpack = nil
        moved = moved + 1
    end
    -- 2) Re-equip empty droppable gear slots (shield, charger, rig, ammo)
    for _, field in ipairs(D.droppableGearFields) do
        local row = crate.gear[field]
        if row then
            if not draft[field] then
                draft[field] = copyRow(row)
                if field == "gearShield" or field == "gearRig" or field == "weaponPrimary" or field == "weaponMulti" or field == "weaponSupport" then
                    draft[field].epoch = draft.revision + 1
                    if field == "gearShield" then draft[field].equippedAt = draft[field].epoch end
                end
                crate.gear[field] = nil
                moved = moved + 1
            else
                local ok = fileRowInto(draft, row, {"backpack", "safe"})
                if ok then
                    crate.gear[field] = nil
                    moved = moved + 1
                end
            end
        end
    end
    -- 3) Move crate pouches into backpack -> safe
    for _, p in pairs(draft.pouches or {}) do
        if p.location == "crate" and p.crateId == crateId then
            local slot = NHStore.freeSlot(draft, "backpack", nil, "pouch")
            local dest = "backpack"
            if not slot then
                slot = NHStore.freeSlot(draft, "safe", nil, "pouch")
                dest = "safe"
            end
            if slot then
                p.location, p.slot, p.crateId = dest, slot, nil
                moved = moved + 1
            end
        end
    end
    -- 4) Move crate items into backpack -> rig (for consumables/tools) -> safe
    local remaining = {}
    for _, row in ipairs(crate.items or {}) do
        local ok = fileRowInto(draft, row, {"backpack", "rig", "safe"})
        if ok then moved = moved + 1
        else remaining[#remaining + 1] = row end
    end
    crate.items = remaining
    -- 5) Recover overflow field materials up to safeCap + newly-equipped backpackCap
    if NHMaterials and crate.materials then
        local leftMats = {}
        for _, matKey in ipairs(NHMaterials.order) do
            local qty = crate.materials[matKey]
            if qty and qty > 0 then
                local accepted, leftover = NHMaterials.addField(draft, matKey, qty)
                if accepted > 0 then moved = moved + 1 end
                if leftover > 0 then leftMats[matKey] = leftover end
            end
        end
        crate.materials = next(leftMats) and leftMats or nil
    end
    local emptied = isCrateEmpty(draft, crate)
    if emptied then draft.lostCrates[crateId] = nil end
    return moved > 0 or emptied, emptied, moved
end

-- Takes a single entry from a crate:
--   entryType == "gear":  key = field name ("gearShield", ...), equips if empty else files into dest
--   entryType == "item":  key = row.id, files into dest ("backpack" / "safe")
--   entryType == "pouch": key = pouch.id, files into dest ("backpack" / "safe")
function D.takeOne(draft, crateId, entryType, key, dest, preferredSlot)
    local crate = draft.lostCrates and draft.lostCrates[crateId]
    if not crate or crate.run ~= draft.runSerial then return false, false end
    local ok = false
    if entryType == "gear" then
        local row = crate.gear and crate.gear[key]
        if not row then return false, false end
        if (dest == "gear" or not dest) and not draft[key] then
            draft[key] = copyRow(row)
            if key == "gearShield" or key == "gearRig" or key == "weaponPrimary" or key == "weaponMulti" or key == "weaponSupport" then
                draft[key].epoch = draft.revision + 1
                if key == "gearShield" then draft[key].equippedAt = draft[key].epoch end
            end
            crate.gear[key] = nil
            ok = true
        else
            local targets = (dest == "safe" or dest == "backpack") and {dest} or {"backpack", "safe"}
            ok = fileRowInto(draft, row, targets, preferredSlot)
            if ok then crate.gear[key] = nil end
        end
    elseif entryType == "pouch" then
        local p = draft.pouches and draft.pouches[key]
        if not p or p.location ~= "crate" or p.crateId ~= crateId then return false, false end
        local targets = (dest == "safe" or dest == "backpack") and {dest} or {"backpack", "safe"}
        for _, d in ipairs(targets) do
            local slot = NHStore.freeSlot(draft, d, preferredSlot, "pouch")
            if slot then
                p.location, p.slot, p.crateId = d, slot, nil
                ok = true
                break
            end
        end
    elseif entryType == "item" then
        local idx
        for i, row in ipairs(crate.items or {}) do
            if row.id == key then idx = i; break end
        end
        if not idx then return false, false end
        local targets = (dest == "safe" or dest == "backpack" or dest == "rig") and {dest} or {"backpack", "rig", "safe"}
        ok = fileRowInto(draft, crate.items[idx], targets, preferredSlot)
        if ok then table.remove(crate.items, idx) end
    elseif entryType == "material" then
        local qty = NHMaterials and crate.materials and crate.materials[key]
        if not qty or qty <= 0 then return false, false end
        local accepted, leftover = NHMaterials.addField(draft, key, qty)
        if accepted > 0 then
            crate.materials[key] = leftover > 0 and leftover or nil
            if not next(crate.materials) then crate.materials = nil end
            ok = true
        end
    end
    if not ok then return false, false end
    local emptied = isCrateEmpty(draft, crate)
    if emptied then draft.lostCrates[crateId] = nil end
    return true, emptied
end

-- Finds the closest valid crate entity within D.crateProximity (for Tab crate looting)
-- and returns all active crates in this run for HUD compass guidance.
function D.observe(state, player)
    if not state or not player or player == 0 or not state.lostCrates or not next(state.lostCrates) then
        return nil, {}
    end
    local px, py = EntityGetTransform(player)
    local nearCrate, nearEntity, nearDistSq
    local entitiesById = {}
    for _, entity in ipairs(EntityGetWithTag("nh_lost_crate") or {}) do
        local cid = D.crateEntityId(state, entity)
        if cid and state.lostCrates[cid] then
            entitiesById[cid] = entity
            local ex, ey = EntityGetTransform(entity)
            local dSq = (ex - px) ^ 2 + (ey - py) ^ 2
            if dSq <= D.crateProximity ^ 2 and (not nearDistSq or dSq < nearDistSq) then
                nearCrate, nearEntity, nearDistSq = state.lostCrates[cid], entity, dSq
            end
        end
    end
    local compass = {}
    for cid, crate in pairs(state.lostCrates) do
        if crate.run == state.runSerial then
            local ex, ey = crate.x, crate.y
            if entitiesById[cid] then ex, ey = EntityGetTransform(entitiesById[cid]) end
            local dx, dy = ex - px, ey - py
            local dist = math.floor(math.sqrt(dx * dx + dy * dy) + 0.5)
            compass[#compass + 1] = {id = cid, x = ex, y = ey, dx = dx, dy = dy, dist = dist, entity = entitiesById[cid]}
        end
    end
    table.sort(compass, function(a, b) return a.dist < b.dist end)
    return nearCrate and {crate = nearCrate, entity = nearEntity} or nil, compass
end

function D.killCrateEntity(state, crateId)
    for _, entity in ipairs(EntityGetWithTag("nh_lost_crate") or {}) do
        if D.crateEntityId(state, entity) == crateId then
            EntityKill(entity)
        end
    end
end

function D.validate(s, whole, validateItem, validDose)
    if s.backpack ~= nil then
        assert(type(s.backpack) == "table", "Invalid backpack storage")
        local cap = NHBackpacks.capacity(s)
        local seen = {}
        for _, row in ipairs(s.backpack) do
            local slot = row.slot or 1
            if row.item.kind == "card_wallet" then assert(NHCardWallets.valid(row.item), "Invalid card wallet") end
            if row.item.kind == "summon_card" then assert(NHCompanions.validCard(row.item), "Invalid summon card") end
            if row.item.kind == "dose" then assert(validDose(row.item.remaining or NHStore.doseDurability, row.item.count or 1, row.item.subtype), "Invalid backpack injector") end
            validateItem(row.item)
            assert(row.item.kind ~= "pouch" and not NHBackpacks.types[row.item.kind]
                and whole(slot) and slot >= 1 and slot <= cap and not seen[slot], "Invalid backpack slot")
            seen[slot] = true
        end
    end
    if s.rig ~= nil then
        assert(type(s.rig) == "table", "Invalid rig quick-slot storage")
        local cap = NHRigPockets and NHRigPockets.capacity(s) or 2
        local seen = {}
        for _, row in ipairs(s.rig) do
            local slot = row.slot or 1
            if row.item.kind == "summon_card" then assert(NHCompanions.validCard(row.item), "Invalid summon card") end
            if row.item.kind == "dose" then assert(validDose(row.item.remaining or NHStore.doseDurability, row.item.count or 1, row.item.subtype), "Invalid rig injector") end
            validateItem(row.item)
            assert(NHRigPockets and NHRigPockets.accepts(row.item.kind)
                and whole(slot) and slot >= 1 and slot <= cap and not seen[slot], "Invalid rig quick-slot")
            seen[slot] = true
        end
    end
    if s.lostCrates ~= nil then
        assert(type(s.lostCrates) == "table", "Invalid lost crates")
        for id, crate in pairs(s.lostCrates) do
            assert(whole(id) and id > 0 and id < s.nextItemId and type(crate) == "table" and crate.id == id, "Invalid lost crate identity")
            assert(whole(crate.run) and type(crate.gear) == "table" and type(crate.items) == "table", "Invalid lost crate contents")
            for field, row in pairs(crate.gear) do
                assert(NHShields.field(row.item.kind) == field and NHShields.valid(row.item), "Invalid dropped gear in crate")
            end
            for _, row in ipairs(crate.items) do
                if row.item.kind == "card_wallet" then assert(NHCardWallets.valid(row.item), "Invalid card wallet") end
                if row.item.kind == "summon_card" then assert(NHCompanions.validCard(row.item), "Invalid summon card") end
                if row.item.kind == "dose" then assert(validDose(row.item.remaining or NHStore.doseDurability, row.item.count or 1, row.item.subtype), "Invalid crate injector") end
                validateItem(row.item)
            end
            if crate.materials ~= nil and NHMaterials then
                NHMaterials.validateMap(crate.materials, whole, "lost crate materials")
            end
        end
    end
end

return D
