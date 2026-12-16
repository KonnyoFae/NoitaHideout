-- Mech Cockpit Seat & Player Isolation Layer.
-- Implements True Seat-in-Chest Piloting:
--   * ZERO modifications to ANY SpriteComponent on the player or arm_r!
--     (100% skin-mod safe; player sits inside the solid armored chest behind z_index 0.26..0.44.)
--   * Native C++ ControlsComponent.enabled = false on player cleanly suppresses all vanilla
--     movement, wand casting, potion spraying, throwing & quickbar slot changes with zero hacks.
--   * Disables CharacterCollisionComponent & sets dont_update_velocity_and_xform = true while
--     seated so low tunnels never push out or suffocate the seated pilot; unseat always releases
--     the pilot in open floor space (mechX, mechY - 8).
--   * Collapses cape VerletPhysicsComponent.resting_distance (never disables the component!).
--   * Stores bound chassis entity ID in VariableStorageComponent("nh_mech_seat_rec") so
--     shield_damage.lua in its separate component VM routes splash hits to the same mech vitals.

local vitals = NHMechVitals or dofile_once("mods/noita_hideout/files/mech_vitals.lua")

local C = {}

local SEAT_REC_TAG = "nh_mech_seat_rec"
local LEGACY_HIDDEN_TAG = "nh_mech_hidden_sprite"
local LEGACY_HITBOX_TAG = "nh_mech_hitbox_rec"
local LEGACY_PLAT_TAG = "nh_mech_plat_rec"
local LEGACY_PLAT_MOD_TAG = "nh_mech_plat_mod"

local savedVanillaItem = nil
local hiddenVanillaItems = {}

local function alive(id)
    return id and id ~= 0 and (not EntityGetIsAlive or EntityGetIsAlive(id))
end

local function nowFrame()
    return GameGetFrameNum and GameGetFrameNum() or 0
end

local function applyTransform(eid, x, y, rot)
    local fn = EntityApplyTransform or EntitySetTransform
    if fn then fn(eid, x, y, rot or 0) end
end

local function collectVanillaItems(player)
    local out, seen = {}, {}
    local function add(id)
        if not alive(id) or seen[id] or (EntityHasTag and EntityHasTag(id, "nh_tactical_held")) then return end
        seen[id] = true
        out[#out + 1] = id
    end
    if alive(player) then
        if GameGetAllInventoryItems then
            for _, id in ipairs(GameGetAllInventoryItems(player) or {}) do add(id) end
        end
        if EntityGetAllChildren and EntityGetName then
            for _, child in ipairs(EntityGetAllChildren(player) or {}) do
                if EntityGetName(child) == "inventory_quick" then
                    for _, item in ipairs(EntityGetAllChildren(child) or {}) do add(item) end
                end
            end
        end
        if EntityGetFirstComponentIncludingDisabled then
            local inv = EntityGetFirstComponentIncludingDisabled(player, "Inventory2Component")
            if inv then
                local act = ComponentGetValue2(inv, "mActiveItem")
                if act and act ~= 0 then add(act) end
            end
        end
    end
    if alive(savedVanillaItem) and (not alive(player) or not EntityGetRootEntity or EntityGetRootEntity(savedVanillaItem) == player) then
        add(savedVanillaItem)
    end
    return out
end

local function hideVanillaHands(player)
    if not alive(player) or not EntitySetComponentsWithTagEnabled then return end
    for _, id in ipairs(collectVanillaItems(player)) do
        EntitySetComponentsWithTagEnabled(id, "enabled_in_hand", false)
        hiddenVanillaItems[id] = true
    end
end

local function restoreVanillaHands(player)
    local target = nil
    if alive(savedVanillaItem) and (not alive(player) or not EntityGetRootEntity or EntityGetRootEntity(savedVanillaItem) == player) then
        target = savedVanillaItem
    elseif alive(player) and EntityGetFirstComponentIncludingDisabled then
        local inv = EntityGetFirstComponentIncludingDisabled(player, "Inventory2Component")
        local act = inv and ComponentGetValue2(inv, "mActiveItem") or nil
        if alive(act) then target = act end
    end
    for id in pairs(hiddenVanillaItems) do
        if alive(id) and id ~= target and EntitySetComponentsWithTagEnabled then
            EntitySetComponentsWithTagEnabled(id, "enabled_in_hand", false)
        end
        hiddenVanillaItems[id] = nil
    end
    if alive(target) and EntitySetComponentsWithTagEnabled then
        EntitySetComponentsWithTagEnabled(target, "enabled_in_hand", true)
    end
    if alive(player) and EntityGetFirstComponentIncludingDisabled then
        local inv = EntityGetFirstComponentIncludingDisabled(player, "Inventory2Component")
        if inv then
            if alive(target) then
                ComponentSetValue2(inv, "mActiveItem", target)
                ComponentSetValue2(inv, "mActualActiveItem", target)
            end
            ComponentSetValue2(inv, "mForceRefresh", true)
        end
    end
end

local function findCapeVerlet(player)
    if not alive(player) or not EntityGetAllChildren then return nil, nil end
    for _, child in ipairs(EntityGetAllChildren(player) or {}) do
        local name = EntityGetName and EntityGetName(child) or ""
        if name == "cape" or (EntityHasTag and EntityHasTag(child, "cape")) then
            local vp = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(child, "VerletPhysicsComponent")
            if vp then return child, vp end
        end
    end
    return nil, nil
end

local function encodeSeatRec(origMatDmg, origCapeDist)
    return string.format("%d,%.3f", origMatDmg and 1 or 0, tonumber(origCapeDist) or 2.0)
end

local function decodeSeatRec(s)
    if type(s) ~= "string" or s == "" then return true, 2.0 end
    local m, d = s:match("^([^,]+),([^,]+)$")
    return (tonumber(m) or 1) ~= 0, tonumber(d) or 2.0
end

local function clearPlayerControlButtons(ctrl)
    if not ctrl then return end
    for _, action in ipairs({
        "Left", "Right", "Up", "Down", "Jump", "Fly",
        "Fire", "Fire2", "Throw", "LeftClick", "RightClick", "Interact", "DropItem", "HolsterItem",
    }) do
        ComponentSetValue2(ctrl, "mButtonDown" .. action, false)
        ComponentSetValue2(ctrl, "mButtonFrame" .. action, -1)
    end
    ComponentSetValue2(ctrl, "mButtonDownDelayLineFire", 0)
    ComponentSetValue2(ctrl, "mButtonDownDelayLineFire2", 0)
    ComponentSetValue2(ctrl, "mButtonDownDelayLineThrow", 0)
end

local OWNER_TAG = "nh_mech_owner"

function C.localOwnerKey()
    if NHEW and NHEW.issuer then
        local id = NHEW.issuer()
        if type(id) == "string" and id ~= "" then return id end
    end
    return "solo"
end

function C.isLocalOwner(player)
    if not alive(player) then return false end
    if EntityHasTag then
        if EntityHasTag(player, "ew_client") or EntityHasTag(player, "ew_notplayer") or EntityHasTag(player, "nh_ew_waiting") then
            return false
        end
    end
    if NHEW and NHEW.localBody and not NHEW.localBody(player) then return false end
    return true
end

function C.tagOwner(eid, ownerKey, playerId)
    if not alive(eid) or not EntityAddComponent2 then return end
    local rec = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(eid, "VariableStorageComponent", OWNER_TAG)
    if rec then
        ComponentSetValue2(rec, "value_string", ownerKey or "solo")
        ComponentSetValue2(rec, "value_int", playerId or 0)
    else
        EntityAddComponent2(eid, "VariableStorageComponent", {
            _tags = OWNER_TAG,
            name = OWNER_TAG,
            value_string = ownerKey or "solo",
            value_int = playerId or 0,
        })
    end
end

function C.isOwnedByLocal(eid, ownerKey)
    if not alive(eid) then return false end
    if not EntityGetFirstComponentIncludingDisabled then return true end
    local rec = EntityGetFirstComponentIncludingDisabled(eid, "VariableStorageComponent", OWNER_TAG)
    if not rec then return true end -- legacy single-player entity without owner tag
    local stored = ComponentGetValue2(rec, "value_string")
    return not stored or stored == "" or stored == (ownerKey or C.localOwnerKey())
end

-- Cross-VM helper: returns bound mech chassis entity ID for a seated pilot.
function C.findChassisForPilot(player)
    if not alive(player) or not EntityGetFirstComponentIncludingDisabled then return nil end
    local rec = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", SEAT_REC_TAG)
    if not rec then return nil end
    local id = ComponentGetValue2(rec, "value_int")
    if id and id > 0 and alive(id) then return id end
    return nil
end

-- Seats the pilot inside the mech's armored chest without touching any player SpriteComponent.
function C.seat(player, mechId, seatX, seatY)
    if not alive(player) or not alive(mechId) then return false end

    local inv = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "Inventory2Component")
    local curAct = inv and ComponentGetValue2(inv, "mActiveItem") or nil
    savedVanillaItem = alive(curAct) and curAct or nil

    local dm = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
    local origMatDmg = dm and (ComponentGetValue2(dm, "materials_damage") ~= false) or true
    local _, capeVp = findCapeVerlet(player)
    local origCapeDist = capeVp and (tonumber(ComponentGetValue2(capeVp, "resting_distance")) or 2.0) or 2.0

    -- Persist seat binding & reversible settings on player entity (survives VM boundaries & pause!)
    if EntityGetFirstComponentIncludingDisabled then
        local rec = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", SEAT_REC_TAG)
        if rec then
            ComponentSetValue2(rec, "value_int", mechId)
        elseif EntityAddComponent2 then
            EntityAddComponent2(player, "VariableStorageComponent", {
                _tags = SEAT_REC_TAG,
                name = SEAT_REC_TAG,
                value_int = mechId,
                value_string = encodeSeatRec(origMatDmg, origCapeDist),
            })
        end
    end

    if EntityAddTag then EntityAddTag(player, "nh_mech_pilot") end
    vitals.setPilot(mechId, player)

    -- 1. Disable player ControlsComponent natively so vanilla movement/wands/flasks/quickbar cannot fire!
    local ctrl = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
    if ctrl then
        clearPlayerControlButtons(ctrl)
        ComponentSetValue2(ctrl, "enabled", false)
    end

    -- 2. Suspend player physics & terrain collision so low ceilings never push out or crush the pilot
    local cd = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "CharacterDataComponent")
    if cd then
        ComponentSetValue2(cd, "dont_update_velocity_and_xform", true)
        ComponentSetValue2(cd, "mVelocity", 0, 0)
    end
    local col = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "CharacterCollisionComponent")
    if col and EntitySetComponentIsEnabled then
        EntitySetComponentIsEnabled(player, col, false)
    end

    -- 3. Sealed pressurized cockpit: immune to material ticks while inside (hazards hit mech chassis!)
    if dm then
        ComponentSetValue2(dm, "materials_damage", false)
    end

    -- 4. Collapse cape neatly inside chest armor WITHOUT disabling VerletPhysicsComponent
    if capeVp then
        ComponentSetValue2(capeVp, "resting_distance", 0.1)
    end

    -- 5. Hide held vanilla items (enabled_in_hand=false) so long wands never poke through chest armor
    hideVanillaHands(player)

    -- 6. Seat player dead-center behind solid chest armor
    applyTransform(player, seatX, seatY, 0)
    return true
end

-- Keeps seated pilot locked inside chest armor, pressurized, stain-free, and controls silenced.
function C.syncSeat(player, seatX, seatY)
    if not alive(player) then return end
    local ctrl = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
    if ctrl and ComponentGetValue2(ctrl, "enabled") ~= false then
        clearPlayerControlButtons(ctrl)
        ComponentSetValue2(ctrl, "enabled", false)
    end
    local cd = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "CharacterDataComponent")
    if cd then
        ComponentSetValue2(cd, "dont_update_velocity_and_xform", true)
        ComponentSetValue2(cd, "mVelocity", 0, 0)
    end
    local dm = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
    if dm then
        local maxAir = tonumber(ComponentGetValue2(dm, "air_in_lungs_max")) or 5.0
        ComponentSetValue2(dm, "air_in_lungs", maxAir)
    end
    if EntityRemoveStainStatusEffect then
        EntityRemoveStainStatusEffect(player, "ON_FIRE")
        EntityRemoveStainStatusEffect(player, "POISONED")
        EntityRemoveStainStatusEffect(player, "RADIOACTIVE")
        EntityRemoveStainStatusEffect(player, "SLIMY")
        EntityRemoveStainStatusEffect(player, "BLOODY")
        EntityRemoveStainStatusEffect(player, "POLYMORPH")
    end
    hideVanillaHands(player)
    applyTransform(player, seatX, seatY, 0)
end

-- Safely releases the pilot into open floor space (exitX, exitY) and restores every player component.
function C.unseat(player, mechId, exitX, exitY, opts)
    opts = opts or {}
    if alive(mechId) then vitals.setPilot(mechId, 0) end
    if not alive(player) then
        savedVanillaItem = nil
        hiddenVanillaItems = {}
        return
    end

    local origMatDmg, origCapeDist = true, 2.0
    local rec = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", SEAT_REC_TAG)
    if rec then
        origMatDmg, origCapeDist = decodeSeatRec(ComponentGetValue2(rec, "value_string"))
        if EntityRemoveComponent then EntityRemoveComponent(player, rec) end
    end

    if EntityRemoveTag then EntityRemoveTag(player, "nh_mech_pilot") end

    if exitX and exitY and not opts.keepPosition then
        applyTransform(player, exitX, exitY, 0)
    end

    local cd = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "CharacterDataComponent")
    if cd then
        ComponentSetValue2(cd, "dont_update_velocity_and_xform", false)
        if opts.ejectVy then
            ComponentSetValue2(cd, "mVelocity", (opts.ejectVx or 0), opts.ejectVy)
        else
            ComponentSetValue2(cd, "mVelocity", 0, 0)
        end
    end

    local col = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "CharacterCollisionComponent")
    if col and EntitySetComponentIsEnabled then
        EntitySetComponentIsEnabled(player, col, true)
    end

    local dm = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
    if dm then
        ComponentSetValue2(dm, "materials_damage", origMatDmg)
    end

    local _, capeVp = findCapeVerlet(player)
    if capeVp then
        ComponentSetValue2(capeVp, "resting_distance", origCapeDist)
    end

    local ctrl = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
    if ctrl then
        clearPlayerControlButtons(ctrl)
        ComponentSetValue2(ctrl, "enabled", true)
    end

    restoreVanillaHands(player)
    savedVanillaItem = nil

    if opts.iframes and opts.iframes > 0 and EntityGetFirstComponentIncludingDisabled and EntityAddComponent2 then
        local g = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", "nh_tactical_dash_guard")
        local untilF = nowFrame() + opts.iframes
        if g then
            ComponentSetValue2(g, "value_int", untilF)
        else
            EntityAddComponent2(player, "VariableStorageComponent", {
                _tags = "nh_tactical_dash_guard",
                name = "nh_tactical_dash_guard",
                value_int = untilF,
            })
        end
    end
end

-- One-time cosmetic recovery for saves affected by an earlier build that enabled vanilla disabled overlays.
function C.repairAccidentalVanillaCosmetics(player)
    if not alive(player) or not EntityGetComponentIncludingDisabled or not EntitySetComponentIsEnabled then return end
    local hasFlag = HasFlagPersistent or function() return false end
    local hasLukki = false
    if GlobalsGetValue then
        local a = tonumber(GlobalsGetValue("PERK_PICKED_ATTACK_FOOT_PICKUP_COUNT", "0")) or 0
        local l = tonumber(GlobalsGetValue("PERK_PICKED_LEGGY_FEET_PICKUP_COUNT", "0")) or 0
        hasLukki = (a > 0) or (l > 0)
    end
    local rules = {
        { tag = "lukki_enable", allow = hasLukki },
        { tag = "player_amulet", allow = hasFlag("secret_amulet") },
        { tag = "player_amulet_gem", allow = hasFlag("secret_amulet_gem") },
        { tag = "player_hat2", allow = hasFlag("secret_hat") },
        { tag = "player_hat2_shadow", allow = hasFlag("secret_hat") },
    }
    for _, rule in ipairs(rules) do
        if not rule.allow then
            for _, sp in ipairs(EntityGetComponentIncludingDisabled(player, "SpriteComponent", rule.tag) or {}) do
                if not ComponentGetIsEnabled or ComponentGetIsEnabled(sp) then
                    EntitySetComponentIsEnabled(player, sp, false)
                    if ComponentRemoveTag then ComponentRemoveTag(sp, LEGACY_HIDDEN_TAG) end
                end
            end
        end
    end
end

-- Auto-heals any stale seat / legacy Stage 3 modifiers left over from a Save & Quit or reload,
-- and cleans up any orphaned mech chassis/part/dome entities not owned by active runtime.
function C.cleanupStale(player, keepChassisId, keepPartSet, keepDomeId)
    if alive(player) then
        C.repairAccidentalVanillaCosmetics(player)

        -- Heal stale seat state from a previous session
        local hasSeatRec = EntityGetFirstComponentIncludingDisabled
            and EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", SEAT_REC_TAG) ~= nil
        local hasPilotTag = EntityHasTag and EntityHasTag(player, "nh_mech_pilot") == true
        if hasSeatRec or hasPilotTag then
            C.unseat(player, nil, nil, nil, { keepPosition = true })
        end

        -- Heal any legacy Stage 3 hidden sprite / hitbox / platforming records cleanly
        if EntityGetComponentIncludingDisabled then
            for _, sp in ipairs(EntityGetComponentIncludingDisabled(player, "SpriteComponent", LEGACY_HIDDEN_TAG) or {}) do
                if EntitySetComponentIsEnabled then EntitySetComponentIsEnabled(player, sp, true) end
                ComponentSetValue2(sp, "visible", true)
                if ComponentRemoveTag then ComponentRemoveTag(sp, LEGACY_HIDDEN_TAG) end
                if EntityRefreshSprite then EntityRefreshSprite(player, sp) end
            end
            for _, child in ipairs(EntityGetAllChildren and EntityGetAllChildren(player) or {}) do
                for _, sp in ipairs(EntityGetComponentIncludingDisabled(child, "SpriteComponent", LEGACY_HIDDEN_TAG) or {}) do
                    if EntitySetComponentIsEnabled then EntitySetComponentIsEnabled(child, sp, true) end
                    ComponentSetValue2(sp, "visible", true)
                    if ComponentRemoveTag then ComponentRemoveTag(sp, LEGACY_HIDDEN_TAG) end
                    if EntityRefreshSprite then EntityRefreshSprite(child, sp) end
                end
                for _, vp in ipairs(EntityGetComponentIncludingDisabled(child, "VerletPhysicsComponent", LEGACY_HIDDEN_TAG) or {}) do
                    if EntitySetComponentIsEnabled then EntitySetComponentIsEnabled(child, vp, true) end
                    if ComponentRemoveTag then ComponentRemoveTag(vp, LEGACY_HIDDEN_TAG) end
                end
            end
            local hbRec = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", LEGACY_HITBOX_TAG)
            if hbRec then
                local hb = EntityGetFirstComponentIncludingDisabled(player, "HitboxComponent")
                if hb then
                    local s = ComponentGetValue2(hbRec, "value_string") or ""
                    local a, b, c, d = s:match("^([^,]+),([^,]+),([^,]+),([^,]+)$")
                    if a and b and c and d then
                        ComponentSetValue2(hb, "aabb_min_x", tonumber(a))
                        ComponentSetValue2(hb, "aabb_max_x", tonumber(b))
                        ComponentSetValue2(hb, "aabb_min_y", tonumber(c))
                        ComponentSetValue2(hb, "aabb_max_y", tonumber(d))
                    end
                end
                if EntityRemoveComponent then EntityRemoveComponent(player, hbRec) end
            end
            local pRec = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", LEGACY_PLAT_TAG)
            if pRec then
                local spec = ComponentGetValue2(pRec, "value_string") or ""
                for _, plat in ipairs(EntityGetComponentIncludingDisabled(player, "CharacterPlatformingComponent", LEGACY_PLAT_MOD_TAG) or {}) do
                    for pair in spec:gmatch("[^,]+") do
                        local field, fStr = pair:match("^([^=]+)=([%d%.]+)$")
                        local factor = tonumber(fStr)
                        if field and factor and factor > 0.001 then
                            local cur = ComponentGetValue2(plat, field)
                            if type(cur) == "number" then ComponentSetValue2(plat, field, cur / factor) end
                        end
                    end
                    if ComponentRemoveTag then ComponentRemoveTag(plat, LEGACY_PLAT_MOD_TAG) end
                end
                if EntityRemoveComponent then EntityRemoveComponent(player, pRec) end
            end
        end
    end

    -- Clean up ONLY local-owner orphaned serialized mech chassis, rig parts, or dome shields (EW safe!)
    if EntityGetWithTag and EntityKill then
        local ownerKey = C.localOwnerKey()
        keepPartSet = keepPartSet or {}
        for _, eid in ipairs(EntityGetWithTag("nh_mech_chassis") or {}) do
            if eid ~= keepChassisId and alive(eid) and C.isOwnedByLocal(eid, ownerKey) then EntityKill(eid) end
        end
        for _, eid in ipairs(EntityGetWithTag("nh_mech_part") or {}) do
            if not keepPartSet[eid] and alive(eid) and C.isOwnedByLocal(eid, ownerKey) then EntityKill(eid) end
        end
        for _, eid in ipairs(EntityGetWithTag("nh_mech_dome") or {}) do
            if eid ~= keepDomeId and alive(eid) and C.isOwnedByLocal(eid, ownerKey) then EntityKill(eid) end
        end
    end
end

function C.resetState()
    savedVanillaItem = nil
    hiddenVanillaItems = {}
end

NHMechCockpit = C
return C
