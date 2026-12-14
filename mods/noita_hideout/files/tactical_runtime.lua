-- Pure Virtual Tactical Hold Layer (Tactical Mode vs Casting Mode).
--
-- NEVER touches, swaps, or rearranges vanilla inventory_quick!
-- When Tactical Mode is active:
--   1. Captures raw fire/right-click inputs in OnWorldPreUpdate before suppressing
--      vanilla ControlsComponent actions so the held vanilla wand/item never fires.
--   2. Keeps the pre-Tactical vanilla mActiveItem locked so 1/2/3/mouse-wheel
--      inside Tactical Mode switch Tactical Weapon Bays without disturbing Casting Mode.
--   3. Attaches a single live virtual held entity ("nh_tactical_held") directly to
--      the player representing state[bay], hiding the vanilla held sprite cleanly
--      while active and restoring it immediately on exit / Tab / polymorph / death.
local M = {}
local root = "mods/noita_hideout/files/"
local TW = NHTacticalWeapons or dofile(root .. "tactical_weapons.lua")
local shooter = dofile(root .. "tactical_shooter.lua")

local keyNames = {
    [6] = "C",
    [20] = "Q",
    [25] = "V",
    [27] = "X",
}

local active = false
local bay = nil
local lastBay = nil
local held = nil
local heldOwner = nil
local heldBay = nil
local heldRowId = nil
local heldEpoch = nil
local heldKind = nil
local heldConfigured = nil
local hiddenVanillaItems = {}
local vanillaHandsHidden = false
local wasBlocked = false
local savedVanillaItem = nil
local guardedVanilla = {}
local releaseAfterExit = false
local captured = nil
local prevFire = false
local prevRight = false
local lastRawWheelFrame = -100
local lastAnyWheelFrame = -100
local lastWheelStamp = {}
local pendingNotice = nil
local dirty = false

local function alive(e)
    return e and e ~= 0 and EntityGetIsAlive(e)
end

function M.toggleKeyCode()
    local code = ModSettingGet and tonumber(ModSettingGet("noita_hideout.tactical_key")) or 20
    if not keyNames[code] then code = 20 end
    return code, keyNames[code]
end

function M.isActive()
    return active == true
end

function M.activeBay()
    return active and bay or nil
end

function M.activeWeapon(player)
    if not active or not alive(held) then return nil end
    if player and heldOwner ~= player then return nil end
    return held
end

function M.capturedInput()
    return captured
end

function M.bloom()
    return shooter.bloom()
end

function M.popNotice()
    local n = pendingNotice
    pendingNotice = nil
    return n
end

local function collectVanillaInventoryItems(player)
    local out, seen = {}, {}
    local function add(id)
        if not alive(id) or seen[id] or id == held or EntityHasTag(id, "nh_tactical_held") then return end
        seen[id] = true
        out[#out + 1] = id
    end
    if alive(player) then
        for _, id in ipairs(GameGetAllInventoryItems(player) or {}) do add(id) end
        for _, child in ipairs(EntityGetAllChildren(player) or {}) do
            if EntityGetName(child) == "inventory_quick" then
                for _, item in ipairs(EntityGetAllChildren(child) or {}) do add(item) end
            end
        end
        local v = NHNative and NHNative.held and NHNative.held(player) or nil
        if v then add(v) end
    end
    if alive(savedVanillaItem) and (not alive(player) or EntityGetRootEntity(savedVanillaItem) == player) then
        add(savedVanillaItem)
    end
    return out
end

function M.restoreVanillaHand(player, force)
    if not force and not vanillaHandsHidden and next(hiddenVanillaItems) == nil then
        return
    end
    vanillaHandsHidden = false
    local owner = alive(player) and player or (alive(heldOwner) and heldOwner or nil)
    local target
    if alive(savedVanillaItem) and (not owner or EntityGetRootEntity(savedVanillaItem) == owner) then
        target = savedVanillaItem
    elseif owner and NHNative and NHNative.held then
        local v = NHNative.held(owner)
        if alive(v) and v ~= held and not EntityHasTag(v, "nh_tactical_held") then target = v end
    end
    for id in pairs(hiddenVanillaItems) do
        if alive(id) and id ~= target then
            EntitySetComponentsWithTagEnabled(id, "enabled_in_hand", false)
        end
        hiddenVanillaItems[id] = nil
    end
    if alive(target) then
        EntitySetComponentsWithTagEnabled(target, "enabled_in_hand", true)
    end
    if owner then
        local inv = EntityGetFirstComponentIncludingDisabled(owner, "Inventory2Component")
        if inv then ComponentSetValue2(inv, "mForceRefresh", true) end
    end
end

local function hideVanillaHands(player)
    vanillaHandsHidden = true
    for _, id in ipairs(collectVanillaInventoryItems(player)) do
        EntitySetComponentsWithTagEnabled(id, "enabled_in_hand", false)
        hiddenVanillaItems[id] = true
    end
end

local function lockVanillaActiveItem(player)
    if not alive(player) or not alive(savedVanillaItem) or EntityGetRootEntity(savedVanillaItem) ~= player then return end
    local inv = EntityGetFirstComponentIncludingDisabled(player, "Inventory2Component")
    if not inv then return end
    local cur = ComponentGetValue2(inv, "mActiveItem")
    local actual = ComponentGetValue2(inv, "mActualActiveItem")
    if cur ~= savedVanillaItem or actual ~= savedVanillaItem then
        ComponentSetValue2(inv, "mActiveItem", savedVanillaItem)
        ComponentSetValue2(inv, "mActualActiveItem", savedVanillaItem)
        ComponentSetValue2(inv, "mForceRefresh", true)
    end
end

local function clearHeldMetadata()
    held = nil
    heldOwner = nil
    heldBay = nil
    heldRowId = nil
    heldEpoch = nil
    heldKind = nil
    heldConfigured = nil
end

function M.destroyHeld(player)
    local owner = player or heldOwner
    if alive(held) then
        EntitySetComponentsWithTagEnabled(held, "enabled_in_hand", false)
        EntityRemoveFromParent(held)
        EntityKill(held)
    end
    if alive(owner) then
        for _, child in ipairs(EntityGetAllChildren(owner, "nh_tactical_held") or {}) do
            EntitySetComponentsWithTagEnabled(child, "enabled_in_hand", false)
            EntityRemoveFromParent(child)
            EntityKill(child)
        end
    end
    if NHProducts and NHProducts.resetMount then NHProducts.resetMount() end
    if NHPrimaryCombat and NHPrimaryCombat.clear then NHPrimaryCombat.clear(owner) end
    clearHeldMetadata()
    shooter.reset()
end

-- Mirrors live rounds/mode/remaining from the virtual held entity into `targetState`
-- (either the in-memory `state` or a commit `draft`).
-- Returns (changed, supportDepleted).
local function mirrorEntityToRow(entity, row, kind)
    if not alive(entity) or not row or not row.item or row.item.kind ~= kind then
        return false, false
    end
    local item = row.item
    if TW.isSupportWeapon(kind) then
        local comp = EntityGetFirstComponentIncludingDisabled(entity, "ItemComponent")
        local rounds = comp and ComponentGetValue2(comp, "uses_remaining")
        if type(rounds) == "number" then
            if rounds <= 0 then
                return true, true
            end
            if item.remaining ~= rounds then
                item.remaining = rounds
                item.count = 1
                return true, false
            end
        end
        return false, false
    end
    if TW.isPrimaryWeapon(kind) then
        local mag = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_magazine")
        if mag then
            local rounds = ComponentGetValue2(mag, "value_int")
            local carry = ComponentGetValue2(mag, "value_float")
            local changed = false
            if type(rounds) == "number" and rounds >= 0 and item.rounds ~= rounds then
                item.rounds = rounds
                changed = true
            end
            if type(carry) == "number" and carry >= 0 and (item.ammoCarry or 0) ~= carry then
                item.ammoCarry = carry
                changed = true
            end
            return changed, false
        end
        return false, false
    end
    local blade = NHKatanas and NHKatanas.types[kind]
    if blade and blade.durability then
        local comp = EntityGetFirstComponentIncludingDisabled(entity, "ItemComponent")
        local rem = comp and ComponentGetValue2(comp, "uses_remaining")
        if type(rem) == "number" and rem >= 0 and item.remaining ~= rem then
            item.remaining = rem
            return true, false
        end
        return false, false
    end
    local mag = (blade and NHKatanas.magazine(entity, blade))
        or EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_magazine")
    if mag then
        local rounds = ComponentGetValue2(mag, "value_int")
        local mode = ComponentGetValue2(mag, "value_float")
        local changed = false
        if type(rounds) == "number" and rounds >= 0 and item.rounds ~= rounds then
            item.rounds = rounds
            changed = true
        end
        if type(mode) == "number" and mode >= 1 and item.mode ~= mode then
            item.mode = math.floor(mode)
            changed = true
        end
        return changed, false
    end
    return false, false
end

function M.syncEpoch(targetBay, epoch)
    if targetBay and targetBay == heldBay then
        heldEpoch = epoch
    end
end

function M.snapshot(draft, player)
    if not draft or not alive(held) or not heldBay then return false end
    if player and heldOwner ~= player then return false end
    local row = draft[heldBay]
    if not row or row.id ~= heldRowId or (row.epoch or 0) ~= (heldEpoch or 0) then return false end
    local changed, depleted = mirrorEntityToRow(held, row, heldKind)
    if depleted then
        draft[heldBay] = nil
        return true
    end
    return changed
end

function M.syncLiveToState(state, player)
    if not state or not alive(held) or not heldBay then return false, false end
    if player and heldOwner ~= player then return false, false end
    local row = state[heldBay]
    if not row or row.id ~= heldRowId then return false, false end
    local changed, depleted = mirrorEntityToRow(held, row, heldKind)
    if changed then dirty = true end
    return changed, depleted
end

function M.isDirty()
    return dirty
end

function M.clearDirty()
    dirty = false
end

local function guardVanillaItems(player, frame)
    if not alive(player) then return end
    local untilFrame = frame + 3
    local inv = EntityGetFirstComponentIncludingDisabled(player, "Inventory2Component")
    if inv and ComponentGetValue2(inv, "mThrowItem") ~= 0 then
        ComponentSetValue2(inv, "mThrowItem", 0)
    end
    local present = {}
    for _, id in ipairs(GameGetAllInventoryItems(player) or {}) do
        if alive(id) and not EntityHasTag(id, "nh_tactical_held") then
            present[id] = true
            local rec = guardedVanilla[id]
            local ability = EntityGetFirstComponentIncludingDisabled(id, "AbilityComponent")
            local potion = EntityGetFirstComponentIncludingDisabled(id, "PotionComponent")
            local itemComp = EntityGetFirstComponentIncludingDisabled(id, "ItemComponent")
            if not rec then
                rec = {}
                if ability then
                    rec.ability = ability
                    rec.clickToUse = ComponentGetValue2(ability, "click_to_use")
                    rec.throwAsItem = ComponentGetValue2(ability, "throw_as_item")
                    rec.nextUsable = ComponentGetValue2(ability, "mNextFrameUsable") or 0
                end
                if potion then
                    rec.potion = potion
                    rec.potionEnabled = ComponentGetIsEnabled(potion)
                end
                if itemComp and ComponentGetValue2(itemComp, "drinkable") == true then
                    rec.itemComp = itemComp
                    rec.drinkable = true
                end
                guardedVanilla[id] = rec
            end
            if ability then
                if ComponentGetValue2(ability, "click_to_use") ~= false then
                    ComponentSetValue2(ability, "click_to_use", false)
                end
                if ComponentGetValue2(ability, "throw_as_item") ~= false then
                    ComponentSetValue2(ability, "throw_as_item", false)
                end
                local curNext = ComponentGetValue2(ability, "mNextFrameUsable") or 0
                if curNext < untilFrame then
                    ComponentSetValue2(ability, "mNextFrameUsable", untilFrame)
                end
            end
            if potion and rec.potionEnabled then
                EntitySetComponentIsEnabled(id, potion, false)
            end
            if rec.itemComp and rec.drinkable then
                ComponentSetValue2(rec.itemComp, "drinkable", false)
            end
        end
    end
    -- Restore any item that left inventory_quick while guarded.
    for id, rec in pairs(guardedVanilla) do
        if not present[id] then
            if alive(id) then
                if rec.ability then
                    if rec.clickToUse ~= nil then ComponentSetValue2(rec.ability, "click_to_use", rec.clickToUse) end
                    if rec.throwAsItem ~= nil then ComponentSetValue2(rec.ability, "throw_as_item", rec.throwAsItem) end
                    ComponentSetValue2(rec.ability, "mNextFrameUsable", math.max(frame, rec.nextUsable or 0))
                end
                if rec.potion and rec.potionEnabled then
                    EntitySetComponentIsEnabled(id, rec.potion, true)
                end
                if rec.itemComp and rec.drinkable then
                    ComponentSetValue2(rec.itemComp, "drinkable", true)
                end
            end
            guardedVanilla[id] = nil
        end
    end
end

function M.restoreVanillaGuards()
    local frame = GameGetFrameNum and GameGetFrameNum() or 0
    for id, rec in pairs(guardedVanilla) do
        if alive(id) then
            if rec.ability then
                if rec.clickToUse ~= nil then ComponentSetValue2(rec.ability, "click_to_use", rec.clickToUse) end
                if rec.throwAsItem ~= nil then ComponentSetValue2(rec.ability, "throw_as_item", rec.throwAsItem) end
                local target = rec.nextUsable or 0
                if target <= frame then target = frame end
                ComponentSetValue2(rec.ability, "mNextFrameUsable", target)
            end
            if rec.potion and rec.potionEnabled then
                EntitySetComponentIsEnabled(id, rec.potion, true)
            end
            if rec.itemComp and rec.drinkable then
                ComponentSetValue2(rec.itemComp, "drinkable", true)
            end
        end
        guardedVanilla[id] = nil
    end
end

local function suppressControls(c)
    if not c then return end
    for _, action in ipairs({"Fire", "Fire2", "Throw", "LeftClick", "RightClick", "ChangeItemR", "ChangeItemL", "HolsterItem", "DropItem"}) do
        ComponentSetValue2(c, "mButtonDown" .. action, false)
        ComponentSetValue2(c, "mButtonFrame" .. action, -1)
    end
    ComponentSetValue2(c, "mButtonCountChangeItemR", 0)
    ComponentSetValue2(c, "mButtonCountChangeItemL", 0)
    ComponentSetValue2(c, "mButtonLastFrameFire", -1)
    ComponentSetValue2(c, "mButtonDownDelayLineFire", 0)
    ComponentSetValue2(c, "mButtonDownDelayLineFire2", 0)
    ComponentSetValue2(c, "mButtonDownDelayLineThrow", 0)
end

local function syncWheelStamps(c)
    if not c then return end
    for _, key in ipairs({"ChangeItemR", "ChangeItemL"}) do
        lastWheelStamp[key] = ComponentGetValue2(c, "mButtonFrame" .. key)
    end
end

local function readWheelDelta(c, frame)
    -- 1) Raw mouse wheel buttons first (SDL Mouse_wheel_down=5, Mouse_wheel_up=4).
    -- Swallowing the delayed ControlsComponent ChangeItemR/L echo for 3 frames
    -- prevents a single scroll notch from double-cycling two occupied bays.
    local rawDelta
    if InputIsMouseButtonJustDown and InputIsMouseButtonJustDown(5) then
        rawDelta = 1
    elseif InputIsMouseButtonJustDown and InputIsMouseButtonJustDown(4) then
        rawDelta = -1
    end
    if rawDelta then
        lastRawWheelFrame = frame
        syncWheelStamps(c)
        if frame - lastAnyWheelFrame <= 1 then return nil end
        lastAnyWheelFrame = frame
        return rawDelta
    end
    -- 2) Secondary path for gamepad / rebound ChangeItemR/L keys.
    if c then
        if frame - lastRawWheelFrame <= 3 then
            for _, key in ipairs({"ChangeItemR", "ChangeItemL"}) do
                local stamp = ComponentGetValue2(c, "mButtonFrame" .. key)
                if type(stamp) == "number" and stamp > 0 then lastWheelStamp[key] = stamp end
            end
            return nil
        end
        for _, key in ipairs({"ChangeItemR", "ChangeItemL"}) do
            local count = ComponentGetValue2(c, "mButtonCount" .. key)
            local stamp = ComponentGetValue2(c, "mButtonFrame" .. key)
            local down = ComponentGetValue2(c, "mButtonDown" .. key) == true
            local countFired = type(count) == "number" and count > 0
            local stampFired = type(stamp) == "number" and stamp > 0 and lastWheelStamp[key] ~= stamp
                and (stamp == frame or (stamp == frame + 1 and down))
            if countFired or stampFired then
                if type(stamp) == "number" and stamp > 0 then lastWheelStamp[key] = stamp end
                if frame - lastAnyWheelFrame <= 1 then return nil end
                lastAnyWheelFrame = frame
                return key == "ChangeItemR" and 1 or -1
            end
        end
    end
    return nil
end

function M.exitMode(state, player)
    if state and player then M.syncLiveToState(state, player) end
    if bay then lastBay = bay end
    active = false
    bay = nil
    captured = nil
    M.destroyHeld(player)
    if NHPrimaryCombat and NHPrimaryCombat.reset then NHPrimaryCombat.reset(player) end
    M.restoreVanillaGuards()
    if player and not wasBlocked then lockVanillaActiveItem(player) end
    M.restoreVanillaHand(player)
    wasBlocked = false
    savedVanillaItem = nil
    if InputIsMouseButtonDown and (InputIsMouseButtonDown(1) or InputIsMouseButtonDown(2)) then
        releaseAfterExit = true
    end
end

-- Called on ESC pause (before Save & Quit can serialize the world) so neither
-- the virtual held entity nor temporary vanilla guard flags are ever saved!
function M.suspendForPause(state, player)
    if state and player then M.syncLiveToState(state, player) end
    M.destroyHeld(player)
    if NHPrimaryCombat and NHPrimaryCombat.reset then NHPrimaryCombat.reset(player) end
    M.restoreVanillaGuards()
    if player and not wasBlocked then lockVanillaActiveItem(player) end
    M.restoreVanillaHand(player)
end

function M.reset(player)
    active = false
    bay = nil
    lastBay = nil
    captured = nil
    releaseAfterExit = false
    prevFire, prevRight = false, false
    lastRawWheelFrame = -100
    lastAnyWheelFrame = -100
    lastWheelStamp = {}
    pendingNotice = nil
    dirty = false
    M.destroyHeld(player)
    if NHPrimaryCombat and NHPrimaryCombat.reset then NHPrimaryCombat.reset(player) end
    M.restoreVanillaGuards()
    M.restoreVanillaHand(player)
    vanillaHandsHidden = false
    wasBlocked = false
    savedVanillaItem = nil
end

local function pickEntryBay(state, preferred)
    if preferred and state[preferred] then return preferred end
    if lastBay and state[lastBay] then return lastBay end
    local occupied = TW.occupiedBays(state)
    return occupied[1]
end

local function switchBay(state, player, nextBay)
    if not nextBay or not state[nextBay] then return false end
    if nextBay == bay then return true end
    M.syncLiveToState(state, player)
    bay = nextBay
    lastBay = nextBay
    return true
end

local function cycleBay(state, player, delta)
    local occupied = TW.occupiedBays(state)
    if #occupied <= 1 then return false end
    local idx = 1
    for i, b in ipairs(occupied) do
        if b == bay then idx = i; break end
    end
    local nextIdx = ((idx - 1 + delta) % #occupied) + 1
    return switchBay(state, player, occupied[nextIdx])
end

-- Enters Tactical Mode and immediately equips/draws `targetBay` (e.g. picking up heavy support weapon).
function M.forceDraw(state, player, targetBay)
    if not state or not player or not alive(player) or not state[targetBay] then return false end
    if not active then
        savedVanillaItem = NHNative and NHNative.held and NHNative.held(player) or nil
    else
        M.syncLiveToState(state, player)
    end
    active = true
    bay = targetBay
    lastBay = targetBay
    local controls = EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
    syncWheelStamps(controls)
    M.syncHeld(state, player, false)
    return true
end

-- Runs in OnWorldPreUpdate BEFORE native ControlsComponent consumption.
-- Returns true while Tactical Mode owns combat input (so Casting Mode handlers stand down).
function M.capturePreUpdate(state, player, blocked)
    captured = nil
    if not player or not alive(player) or not state then
        if active then M.exitMode(state, player) end
        prevFire, prevRight = false, false
        return false
    end

    -- Auto-exit if all bays became empty (e.g. dropped/unequipped/spent).
    if active and not TW.hasAnyEquipped(state) then
        M.exitMode(state, player)
    elseif active and (not bay or not state[bay]) then
        local fallback = pickEntryBay(state)
        if fallback then
            bay, lastBay = fallback, fallback
        else
            M.exitMode(state, player)
        end
    end

    local controls = EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
    local toggleCode = M.toggleKeyCode()
    local frame = GameGetFrameNum()

    if not blocked then
        if InputIsKeyJustDown and InputIsKeyJustDown(toggleCode) then
            if active then
                M.exitMode(state, player)
            else
                local target = pickEntryBay(state)
                if target then
                    savedVanillaItem = NHNative and NHNative.held and NHNative.held(player) or nil
                    active = true
                    bay = target
                    lastBay = target
                    releaseAfterExit = false
                    syncWheelStamps(controls)
                else
                    pendingNotice = "no_weapons"
                end
            end
        end
        if active then
            -- Direct bay keys: top row 1/2/3 (30/31/32) + numpad 1/2/3 (89/90/91)
            local bayKeys = {
                {30, 89, "weaponPrimary"},
                {31, 90, "weaponMulti"},
                {32, 91, "weaponSupport"},
            }
            for _, entry in ipairs(bayKeys) do
                if InputIsKeyJustDown and (InputIsKeyJustDown(entry[1]) or InputIsKeyJustDown(entry[2])) then
                    if state[entry[3]] then
                        switchBay(state, player, entry[3])
                    end
                end
            end
            -- Mouse wheel & gamepad ChangeItemR/L cycle occupied tactical weapon bays (debounced!)
            local delta = readWheelDelta(controls, frame)
            if delta then cycleBay(state, player, delta) end
        end
    end

    if not active then
        prevFire, prevRight = false, false
        if releaseAfterExit then
            local m1 = InputIsMouseButtonDown and InputIsMouseButtonDown(1) == true
            local m2 = InputIsMouseButtonDown and InputIsMouseButtonDown(2) == true
            if not m1 and not m2 then
                releaseAfterExit = false
                M.restoreVanillaGuards()
            else
                guardVanillaItems(player, frame)
                suppressControls(controls)
            end
        end
        return false
    end

    -- Capture raw fire / right-click input BEFORE suppressing vanilla ControlsComponent!
    local mouseLeft = InputIsMouseButtonDown and InputIsMouseButtonDown(1) == true or false
    local mouseRight = InputIsMouseButtonDown and InputIsMouseButtonDown(2) == true or false
    local boundFire = controls and ComponentGetValue2(controls, "mButtonDownFire") == true or false
    local boundThrow = controls and ComponentGetValue2(controls, "mButtonDownThrow") == true or false
    local fireDown = not blocked and (mouseLeft or boundFire)
    local rightDown = not blocked and (mouseRight or boundThrow)
    captured = {
        frame = frame,
        fireDown = fireDown,
        firePressed = fireDown and not prevFire,
        rightDown = rightDown,
        rightPressed = rightDown and not prevRight,
        mouseLeft = mouseLeft,
        mouseRight = mouseRight,
        boundFire = boundFire,
        boundThrow = boundThrow,
        blocked = blocked == true,
    }
    prevFire, prevRight = fireDown, rightDown

    -- Suppress BOTH ControlsComponent (incl. delay lines) AND carried vanilla items'
    -- AbilityComponent/PotionComponent so Noita's engine CANNOT cast/spray/throw even
    -- if ControlsSystem resamples physical buttons after OnWorldPreUpdate!
    if not blocked then
        if wasBlocked then
            savedVanillaItem = NHNative and NHNative.held and NHNative.held(player) or nil
            wasBlocked = false
        end
        suppressControls(controls)
        guardVanillaItems(player, frame)
        lockVanillaActiveItem(player)
        hideVanillaHands(player)
    else
        wasBlocked = true
        M.restoreVanillaGuards()
        M.restoreVanillaHand(player)
    end
    M.syncHeld(state, player, blocked)
    return true
end

local worldStripTypes = {
    "PhysicsBodyComponent",
    "PhysicsBody2Component",
    "PhysicsImageShapeComponent",
    "PhysicsKeepInWorldComponent",
    "PhysicsThrowableComponent",
    "VelocityComponent",
    "SimplePhysicsComponent",
    "UIInfoComponent",
    "ItemCostComponent",
}

-- Strips Box2D/world physics and disables AbilityComponent on virtual held entities
-- so neither Box2D bodies nor stale AbilityComponent rotations can lock aim rotation.
local function prepareTacticalEntity(entity)
    if EntityRemoveComponent then
        for _, compType in ipairs(worldStripTypes) do
            if EntityGetComponentIncludingDisabled then
                for _, comp in ipairs(EntityGetComponentIncludingDisabled(entity, compType) or {}) do
                    EntityRemoveComponent(entity, comp)
                end
            else
                local comp = EntityGetFirstComponentIncludingDisabled(entity, compType)
                while comp do
                    EntityRemoveComponent(entity, comp)
                    local nextComp = EntityGetFirstComponentIncludingDisabled(entity, compType)
                    if nextComp == comp then break end
                    comp = nextComp
                end
            end
        end
    end
    local ability = EntityGetFirstComponentIncludingDisabled(entity, "AbilityComponent")
    if ability and EntitySetComponentIsEnabled then
        EntitySetComponentIsEnabled(entity, ability, false)
    end
    local sprites = EntityGetComponentIncludingDisabled and EntityGetComponentIncludingDisabled(entity, "SpriteComponent", "enabled_in_hand")
    if not sprites or #sprites == 0 then
        local one = EntityGetFirstComponentIncludingDisabled(entity, "SpriteComponent", "enabled_in_hand")
        sprites = one and { one } or {}
    end
    for _, sprite in ipairs(sprites) do
        ComponentSetValue2(sprite, "update_transform", true)
        ComponentSetValue2(sprite, "update_transform_rotation", true)
        if EntityHasTag(entity, "nh_katana") then
            ComponentSetValue2(sprite, "visible", false)
        end
    end
end

-- Synchronizes the live virtual held entity ("nh_tactical_held") with state[bay].
function M.syncHeld(state, player, blocked)
    if not active or not state or not player or not alive(player) then
        if alive(held) then M.destroyHeld(player) end
        M.restoreVanillaHand(player)
        return nil
    end
    if not bay or not state[bay] then
        local fallback = pickEntryBay(state)
        if fallback then
            bay, lastBay = fallback, fallback
        else
            M.exitMode(state, player)
            return nil
        end
    end
    local row = state[bay]
    local kind = row.item.kind
    local epoch = row.epoch or 0
    local cfg = row.item.configured or (row.item.build and NHPrimaryWeapons and NHPrimaryWeapons.encodeGene(row.item.build) or "")

    local needsRebuild = not alive(held)
        or heldOwner ~= player
        or heldBay ~= bay
        or heldRowId ~= row.id
        or heldEpoch ~= epoch
        or heldKind ~= kind
        or heldConfigured ~= cfg

    if needsRebuild then
        M.destroyHeld(player)
        local px, py = EntityGetTransform(player)
        local entity = NHTransfers and NHTransfers.restoreRecord and NHTransfers.restoreRecord(row.item, px, py) or nil
        if not alive(entity) then
            return nil
        end
        EntityAddTag(entity, "nh_tactical_held")
        local ic = EntityGetFirstComponentIncludingDisabled(entity, "ItemComponent")
        if ic then
            ComponentSetValue2(ic, "is_pickable", false)
            ComponentSetValue2(ic, "play_hover_animation", false)
            ComponentSetValue2(ic, "play_spinning_animation", false)
        end
        EntityAddChild(player, entity)
        EntitySetComponentsWithTagEnabled(entity, "enabled_in_world", false)
        EntitySetComponentsWithTagEnabled(entity, "enabled_in_inventory", false)
        EntitySetComponentsWithTagEnabled(entity, "enabled_in_hand", not blocked)
        if NHFirearms and NHFirearms.items[kind] and NHFirearms.items[kind].magazine then
            if kind == "battle_staff" then NHFirearms.repairStaff(entity, player)
            else NHFirearms.repairGunSprite(entity, kind) end
        end
        prepareTacticalEntity(entity)
        held = entity
        heldOwner = player
        heldBay = bay
        heldRowId = row.id
        heldEpoch = epoch
        heldKind = kind
        heldConfigured = cfg
    else
        EntitySetComponentsWithTagEnabled(held, "enabled_in_hand", not blocked)
    end

    if blocked then
        wasBlocked = true
        M.restoreVanillaGuards()
        M.restoreVanillaHand(player)
    else
        if wasBlocked then
            savedVanillaItem = NHNative and NHNative.held and NHNative.held(player) or nil
            wasBlocked = false
        end
        guardVanillaItems(player, GameGetFrameNum())
        lockVanillaActiveItem(player)
        hideVanillaHands(player)
        -- Pose non-katana tactical weapons immediately (including support weapons!)
        local fam = TW.family(kind)
        if fam == "charge" or fam == "firearm" then
            shooter.poseFirearm(player, held, kind)
        elseif fam == "support" and NHProducts and NHProducts.poseSupportGun then
            NHProducts.poseSupportGun(player, held)
        end
    end
    return held
end

-- Exposes tactical shooter for ammo_runtime.lua
M.shooter = shooter

-- Migrates legacy mod weapons sitting in vanilla inventory_quick (from older saves)
-- into empty weapon bay -> backpack -> safe -> warehouse with zero item loss.
function M.migrateLegacyCarried(state, player)
    if not state or not player or not alive(player) then return 0 end
    if NHEWItems and NHEWItems.enabled() then return 0 end
    local moved = 0
    local carried = NHTransfers.carried(player)
    for _, id in ipairs(carried) do
        if alive(id) and not EntityHasTag(id, "nh_tactical_held") then
            local kind = NHNative.kind(id) or NHTransfers.item_kind(id)
            if TW.isTacticalWeapon(kind) and not EntityGetFirstComponentIncludingDisabled(id, "ItemCostComponent") then
                local bayField = TW.bayOf(kind)
                local baySlot = TW.slot(kind)
                local ok = false
                if bayField and not state[bayField] then
                    ok = NHTransfers.deposit(state, player, "gear", id, baySlot)
                end
                if not ok and NHBackpacks and NHBackpacks.capacity(state) > 0 then
                    ok = NHTransfers.deposit(state, player, "backpack", id)
                end
                if not ok then
                    ok = NHTransfers.deposit(state, player, "safe", id)
                end
                if not ok then
                    ok = NHTransfers.deposit(state, player, "warehouse", id)
                end
                if ok then moved = moved + 1 end
            end
        end
    end
    return moved
end

-- Builds compact HUD view model for tactical_hud.lua & ui.lua
function M.view(state, player, ammoView, katanaView, mobilityView)
    local _, keyName = M.toggleKeyCode()
    local slots = {}
    for idx, bayField in ipairs(TW.bays) do
        local row = state and state[bayField] or nil
        local item = row and row.item or nil
        local kind = item and item.kind or nil
        local meta = TW.bayMeta[bayField]
        local icon, maxRounds, rounds, remaining, build
        if kind then
            local primary = NHPrimaryWeapons and NHPrimaryWeapons.chassis[kind]
            local gun = NHGuns and NHGuns.types[kind]
            local firearm = NHFirearms and NHFirearms.items[kind]
            local katana = NHKatanas and NHKatanas.types[kind]
            icon = (primary and primary.icon)
                or (gun and (gun.displaySprite or item.icon))
                or (firearm and firearm.icon)
                or (katana and katana.icon)
                or (NHProducts and NHProducts.icons[kind])
                or item.icon
            if primary then
                local st = NHPrimaryWeapons.stats(kind, item.build)
                rounds = item.rounds or 0
                maxRounds = st.magazine
                build = item.build
            elseif gun then
                remaining = item.remaining or 0
                maxRounds = gun.capacity
            elseif firearm and firearm.magazine then
                rounds = item.rounds or 0
                maxRounds = firearm.magazine
            elseif katana then
                if katana.magazine then
                    rounds = item.rounds or 0
                    maxRounds = katana.magazine
                elseif katana.durability then
                    remaining = item.remaining or 0
                    maxRounds = katana.durability
                end
            end
        end
        slots[idx] = {
            bay = bayField,
            key = meta.key,
            zh = meta.zh,
            en = meta.en,
            shortZh = meta.shortZh,
            shortEn = meta.shortEn,
            reserved = false,
            active = active and bay == bayField,
            kind = kind,
            build = build,
            family = TW.family(kind),
            icon = icon,
            rounds = rounds,
            remaining = remaining,
            max = maxRounds,
            mode = item and item.mode or nil,
        }
    end
    local activeRow = active and bay and state and state[bay] or nil
    local activeKind = activeRow and activeRow.item and activeRow.item.kind or nil
    local quickSlots = 8
    if alive(player) and EntityGetFirstComponentIncludingDisabled then
        local inv = EntityGetFirstComponentIncludingDisabled(player, "Inventory2Component")
        local qs = inv and tonumber(ComponentGetValue2(inv, "quick_inventory_slots"))
        if qs and qs >= 4 and qs <= 16 then quickSlots = math.min(qs, 10) end
    end
    local rigRow = state and state.gearRig or nil
    local rigDef = rigRow and NHFirearms and NHFirearms.rigs and NHFirearms.rigs[rigRow.item.kind] or nil
    local packRow = state and state.gearAmmo or nil
    local packUses = packRow and (packRow.item.remaining or packRow.item.count) or 0
    return {
        active = active == true,
        bay = active and bay or nil,
        kind = activeKind,
        family = TW.family(activeKind),
        keyName = keyName,
        hasWeapons = TW.hasAnyEquipped(state),
        quickSlots = quickSlots,
        bloom = shooter.bloom(),
        slots = slots,
        ammo = ammoView,
        primary = ammoView and ammoView.primary or nil,
        katana = katanaView,
        supportRemaining = activeKind and TW.isSupportWeapon(activeKind) and activeRow.item.remaining or nil,
        supportCapacity = activeKind and TW.isSupportWeapon(activeKind) and NHGuns.types[activeKind].capacity or nil,
        reserve = rigRow and rigRow.item.reserve or 0,
        rigMax = rigDef and rigDef.capacity or nil,
        ammoPackUses = packUses,
        mobility = mobilityView,
    }
end

NHTactical = M
return M
