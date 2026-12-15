-- Tactical Mode Mobility System (Option B Shift: Instant Dash on Press -> Seamless Sprint on Hold).
--   * Scoped strictly to Tactical Mode (never fires while in Casting Mode or when any UI is open).
--   * Tap/Press Shift (LShift 225 / RShift 229): 0ms Tactical Dash (9 frames physics velocity burst,
--     11 frames clean i-frames via nh_tactical_dash_guard, wall-safe via engine physics).
--     Direction: follows A/D input; when neutral (no A/D), executes a Backstep opposite aim/facing.
--   * Keep holding Shift + A/D: seamlessly transitions into Tactical Sprint (1.42x speed,
--     raised-barrel +38 deg weapon pose, non-interrupting reload, 15% jetpack fuel safety floor).
--   * Reuses vanilla jetpack fuel bar (mFlyingTimeLeft) safely alongside ADS hover & Stabilizer.
local M = {}

local sprintRecTag   = "nh_tac_sprint_rec"
local sprintPlatTag  = "nh_tac_sprint_plat"
local dashCapRecTag  = "nh_tac_dashcap_rec"
local dashCapPlatTag = "nh_tac_dashcap_plat"
local dashGuardTag   = "nh_tactical_dash_guard"
local katanaSprintTag = "nh_katana_sprint"

local sprintFields = {
    run_velocity   = 1.42,
    velocity_min_x = 1.42,
    velocity_max_x = 1.42,
    fly_velocity_x = 1.22,
}
local sprintFieldsKatanaCap = {
    run_velocity   = 1.15,
    velocity_min_x = 1.15,
    velocity_max_x = 1.15,
    fly_velocity_x = 1.10,
}
local dashCapFields = { "velocity_min_x", "velocity_max_x", "fly_velocity_x" }

M.DASH_FRAMES       = 9
M.IFRAME_FRAMES     = 11
M.DASH_CD_FRAMES    = 33     -- 0.55s anti-spam cooldown
M.DASH_FUEL_FRAC    = 0.24   -- 24% of max jetpack fuel per dash
M.DASH_MIN_FRAC     = 0.18   -- minimum fuel required to dash
M.SPRINT_FLOOR_FRAC = 0.15   -- 15% safety floor so sprint never drains fuel dry over pits
M.SPRINT_DRAIN_RATE = 0.18   -- 18% of max fuel per second while sprinting
M.SPRINT_PITCH_DEG  = 38     -- COD-style high-port raised barrel angle

local activePlayer = nil
local prevShift = false
local dashFrames = 0
local dashDir = 1
local dashCdUntil = -100
local sprinting = false
local sprintPose = 0
local sprintFuelTrack = nil
local fuelHudUntil = -100

local function alive(e)
    return e and e ~= 0 and (not EntityGetIsAlive or EntityGetIsAlive(e))
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function nowFrame()
    return GameGetFrameNum and GameGetFrameNum() or 0
end

local function shiftIsDown()
    if not InputIsKeyDown then return false end
    return InputIsKeyDown(225) or InputIsKeyDown(229)
end

local function readHorizontalInput(player)
    local left, right = false, false
    if alive(player) and EntityGetFirstComponentIncludingDisabled then
        local ctrl = EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
        if ctrl then
            left = ComponentGetValue2(ctrl, "mButtonDownLeft") == true
            right = ComponentGetValue2(ctrl, "mButtonDownRight") == true
        end
    end
    if not left and not right and InputIsKeyDown then
        left = InputIsKeyDown(4) == true  -- A
        right = InputIsKeyDown(7) == true -- D
    end
    if right and not left then return 1 end
    if left and not right then return -1 end
    return 0
end

local function resolveAimFacingX(player)
    if not alive(player) then return 1 end
    local px, py, _, sx = EntityGetTransform(player)
    if DEBUG_GetMouseWorld and px then
        local mx = DEBUG_GetMouseWorld()
        if type(mx) == "number" and math.abs(mx - px) > 2 then
            return (mx >= px) and 1 or -1
        end
    end
    return (sx and sx < 0) and -1 or 1
end

-- === Safe Reversible Tagged Platforming Scaling ===
local function releaseTaggedScale(player, recTag, platTag)
    if not alive(player) or not EntityGetFirstComponentIncludingDisabled then return end
    local rec = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", recTag)
    if rec then
        local spec = ComponentGetValue2(rec, "value_string") or ""
        for _, plat in ipairs(EntityGetComponentIncludingDisabled(player, "CharacterPlatformingComponent", platTag) or {}) do
            for pair in spec:gmatch("[^,]+") do
                local field, fStr = pair:match("^([^=]+)=([%d%.]+)$")
                local factor = tonumber(fStr)
                if field and factor and factor > 0.001 then
                    local cur = ComponentGetValue2(plat, field)
                    if type(cur) == "number" then
                        ComponentSetValue2(plat, field, cur / factor)
                    end
                end
            end
            if ComponentRemoveTag then ComponentRemoveTag(plat, platTag) end
        end
        if EntityRemoveComponent then EntityRemoveComponent(player, rec) end
    end
    if EntityRemoveTag then EntityRemoveTag(player, recTag) end
end

local function applyTaggedScale(player, recTag, platTag, fieldMap)
    if not alive(player) or not EntityGetFirstComponentIncludingDisabled then return false end
    local plat = EntityGetFirstComponentIncludingDisabled(player, "CharacterPlatformingComponent")
    if not plat then
        releaseTaggedScale(player, recTag, platTag)
        return false
    end
    local parts = {}
    for field, factor in pairs(fieldMap) do
        if type(ComponentGetValue2(plat, field)) == "number" then
            parts[#parts + 1] = field .. "=" .. string.format("%.4f", factor)
        end
    end
    table.sort(parts)
    if #parts == 0 then return false end
    local encoded = table.concat(parts, ",")
    local rec = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", recTag)
    if rec then
        local tagged = ComponentHasTag and ComponentHasTag(plat, platTag)
        if tagged and ComponentGetValue2(rec, "value_string") == encoded then
            return true
        end
        releaseTaggedScale(player, recTag, platTag)
    end
    local created = EntityAddComponent2 and EntityAddComponent2(player, "VariableStorageComponent", {
        _tags = recTag,
        value_string = encoded,
    })
    if not created or created == 0 then return false end
    for field, factor in pairs(fieldMap) do
        local cur = ComponentGetValue2(plat, field)
        if type(cur) == "number" then
            ComponentSetValue2(plat, field, cur * factor)
        end
    end
    if ComponentAddTag then ComponentAddTag(plat, platTag) end
    if EntityAddTag then EntityAddTag(player, recTag) end
    return true
end

local function setDashGuard(player, untilFrame)
    if not alive(player) or not EntityGetFirstComponentIncludingDisabled then return end
    local comp = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", dashGuardTag)
    if comp then
        ComponentSetValue2(comp, "value_int", untilFrame)
    elseif EntityAddComponent2 then
        EntityAddComponent2(player, "VariableStorageComponent", {
            _tags = dashGuardTag,
            value_int = untilFrame,
        })
    end
end

local function clearDashGuard(player)
    if not alive(player) or not EntityGetFirstComponentIncludingDisabled then return end
    local comp = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", dashGuardTag)
    if comp then ComponentSetValue2(comp, "value_int", 0) end
end

local function emitDashParticles(player, dir, burst)
    if not GameCreateCosmeticParticle or not alive(player) then return end
    local px, py = EntityGetTransform(player)
    if not px or not py then return end
    local n = burst and 7 or 2
    for i = 1, n do
        local oy = -2 - (i % 4) * 3
        local vx = -dir * (48 + i * 14)
        local vy = ((i % 3) - 1) * 16
        local mat = (i % 2 == 0) and "spark_white" or "spark_blue"
        GameCreateCosmeticParticle(mat, px - dir * 3, py + oy, 1, vx, vy, 0,
            0.10, 0.20, false, true, false, false, 0, 20)
    end
end

function M.cleanupStale(player)
    if alive(player) then
        releaseTaggedScale(player, sprintRecTag, sprintPlatTag)
        releaseTaggedScale(player, dashCapRecTag, dashCapPlatTag)
        clearDashGuard(player)
    end
    if EntityGetWithTag then
        for _, p in ipairs(EntityGetWithTag(sprintRecTag) or {}) do
            releaseTaggedScale(p, sprintRecTag, sprintPlatTag)
        end
        for _, p in ipairs(EntityGetWithTag(dashCapRecTag) or {}) do
            releaseTaggedScale(p, dashCapRecTag, dashCapPlatTag)
        end
    end
end

function M.reset(player)
    local target = alive(player) and player or activePlayer
    if alive(target) then
        releaseTaggedScale(target, sprintRecTag, sprintPlatTag)
        releaseTaggedScale(target, dashCapRecTag, dashCapPlatTag)
        clearDashGuard(target)
    end
    M.cleanupStale(target)
    activePlayer = nil
    prevShift = false
    dashFrames = 0
    dashDir = 1
    dashCdUntil = -100
    sprinting = false
    sprintPose = 0
    sprintFuelTrack = nil
    fuelHudUntil = -100
end

function M.isDashing()
    return dashFrames > 0
end

function M.isSprinting()
    return sprinting == true
end

function M.sprintPose()
    return sprintPose
end

function M.sprintSpreadBonus()
    return sprintPose * 3.2
end

-- Returns pose pitch angle in radians to tilt a weapon upward into COD high-port Tactical Sprint posture.
function M.weaponPosePitchRad(aimDx)
    if sprintPose <= 0.005 then return 0 end
    local rad = math.rad(M.SPRINT_PITCH_DEG) * sprintPose
    -- Facing right (aimDx >= 0): tilt barrel UP (-rad CCW); facing left: tilt UP (+rad CW)
    return (aimDx and aimDx < 0) and rad or -rad
end

-- Main per-frame update. Called in Tactical Mode BEFORE weapon fire/ADS so Dash overrides ADS cleanly!
-- opts = { tacticalActive = bool, blocked = bool, fireDown = bool, rightDown = bool, shiftOverride = bool? }
function M.update(player, opts)
    opts = opts or {}
    local frame = nowFrame()
    if not opts.tacticalActive or opts.blocked or not alive(player) then
        local target = alive(player) and player or activePlayer
        if alive(target) then
            releaseTaggedScale(target, sprintRecTag, sprintPlatTag)
            releaseTaggedScale(target, dashCapRecTag, dashCapPlatTag)
            clearDashGuard(target)
        end
        activePlayer = nil
        prevShift = false
        dashFrames = 0
        sprinting = false
        sprintPose = 0
        sprintFuelTrack = nil
        return nil
    end

    if activePlayer and activePlayer ~= player then
        releaseTaggedScale(activePlayer, sprintRecTag, sprintPlatTag)
        releaseTaggedScale(activePlayer, dashCapRecTag, dashCapPlatTag)
        clearDashGuard(activePlayer)
        dashFrames = 0
        sprinting = false
        sprintFuelTrack = nil
    end
    activePlayer = player

    local shiftDown = (opts.shiftOverride ~= nil) and (opts.shiftOverride == true) or shiftIsDown()
    local shiftPressed = shiftDown and not prevShift
    prevShift = shiftDown

    local motion = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(player, "CharacterDataComponent")
    local curFuel = motion and (tonumber(ComponentGetValue2(motion, "mFlyingTimeLeft")) or 0) or 0
    local maxFuel = motion and (tonumber(ComponentGetValue2(motion, "fly_time_max")) or 3.0) or 3.0
    if maxFuel <= 0 then maxFuel = 3.0 end
    local isOnGround = not motion or ComponentGetValue2(motion, "is_on_ground") == true
    local moveDir = (opts.moveDir ~= nil) and opts.moveDir or readHorizontalInput(player)

    -- 1) Option B Rising Edge: 0ms Instant Tactical Dash (Backstep opposite aim/facing when neutral!)
    local hasThruster = alive(player) and EntityGetAllChildren
        and #(EntityGetAllChildren(player, "noita_hideout_stimulant_lightning") or {}) > 0
    local hasIronFlesh = alive(player) and EntityHasTag and EntityHasTag(player, "nh_iron_flesh_rec")
    local dashCdFrames = hasThruster and math.max(10, math.floor(M.DASH_CD_FRAMES * 0.5)) or M.DASH_CD_FRAMES
    local dashFuelFrac = hasThruster and (M.DASH_FUEL_FRAC * 0.55) or M.DASH_FUEL_FRAC
    local dashMinFrac  = hasThruster and (M.DASH_MIN_FRAC * 0.55) or M.DASH_MIN_FRAC
    local sprintDrain  = hasThruster and (M.SPRINT_DRAIN_RATE * 0.55) or M.SPRINT_DRAIN_RATE

    local justDashed = false
    if shiftPressed and dashFrames <= 0 and not hasIronFlesh then
        if frame >= dashCdUntil then
            if curFuel >= maxFuel * dashMinFrac then
                if moveDir ~= 0 then
                    dashDir = moveDir
                else
                    -- Neutral (no A/D): Backstep opposite current aim/facing direction!
                    local facingX = (opts.facingX ~= nil) and opts.facingX or resolveAimFacingX(player)
                    dashDir = -facingX
                end
                dashFrames = M.DASH_FRAMES
                dashCdUntil = frame + dashCdFrames
                local nextFuel = math.max(0, curFuel - maxFuel * dashFuelFrac)
                if motion then
                    ComponentSetValue2(motion, "mFlyingTimeLeft", nextFuel)
                    curFuel = nextFuel
                end
                sprintFuelTrack = nil
                fuelHudUntil = frame + 42
                setDashGuard(player, frame + M.IFRAME_FRAMES)
                applyTaggedScale(player, dashCapRecTag, dashCapPlatTag, {
                    velocity_min_x = 2.6, velocity_max_x = 2.6, fly_velocity_x = 2.6,
                })
                emitDashParticles(player, dashDir, true)
                if GamePlaySound then
                    local px, py = EntityGetTransform(player)
                    GamePlaySound("data/audio/Desktop/player.bank", "player/air_whoosh", px or 0, py or 0)
                end
                justDashed = true
            else
                fuelHudUntil = frame + 24
                if GamePlaySound then
                    local px, py = EntityGetTransform(player)
                    GamePlaySound("data/audio/Desktop/ui.bank", "ui/button_denied", px or 0, py or 0)
                end
            end
        end
    end

    -- 2) Active Dash Velocity Burst (pure Noita physics -> zero wall clipping!)
    if dashFrames > 0 then
        sprinting = false
        releaseTaggedScale(player, sprintRecTag, sprintPlatTag)
        local t = (M.DASH_FRAMES - dashFrames) / math.max(1, M.DASH_FRAMES - 1)
        local speed = 295 - t * 105
        if motion then
            local _, vy = ComponentGetValue2(motion, "mVelocity")
            vy = tonumber(vy) or 0
            local nextVy = isOnGround and math.min(vy, 10) or clamp(vy * 0.65, -45, 35)
            ComponentSetValue2(motion, "mVelocity", dashDir * speed, nextVy)
        end
        if dashFrames % 2 == 0 then
            emitDashParticles(player, dashDir, false)
        end
        dashFrames = dashFrames - 1
        if dashFrames <= 0 then
            releaseTaggedScale(player, dashCapRecTag, dashCapPlatTag)
        end
    else
        releaseTaggedScale(player, dashCapRecTag, dashCapPlatTag)

        -- 3) Seamless Transition into Tactical Sprint while Shift stays held + horizontal input + fuel > 15% safety floor
        local floorFuel = maxFuel * M.SPRINT_FLOOR_FRAC
        local combatBusy = (opts.fireDown == true) or (opts.rightDown == true)
        local effFuel = sprintFuelTrack and math.min(curFuel, sprintFuelTrack) or curFuel
        local canSprint = shiftDown and (moveDir ~= 0) and (not combatBusy) and (not hasIronFlesh) and (effFuel > floorFuel + 0.002)

        if canSprint then
            sprinting = true
            local map = (EntityHasTag and EntityHasTag(player, katanaSprintTag)) and sprintFieldsKatanaCap or sprintFields
            applyTaggedScale(player, sprintRecTag, sprintPlatTag, map)
            local drain = (maxFuel * sprintDrain) / 60
            local nextFuel = math.max(floorFuel, effFuel - drain)
            if motion then
                ComponentSetValue2(motion, "mFlyingTimeLeft", nextFuel)
                curFuel = nextFuel
            end
            sprintFuelTrack = nextFuel
            fuelHudUntil = frame + 36
            if nextFuel <= floorFuel + 0.002 then
                sprinting = false
                releaseTaggedScale(player, sprintRecTag, sprintPlatTag)
                sprintFuelTrack = nil
            end
        else
            sprinting = false
            sprintFuelTrack = nil
            releaseTaggedScale(player, sprintRecTag, sprintPlatTag)
        end
    end

    -- 4) Smooth Sprint-to-Fire Weapon Raised Pose Ramp (~6f up, ~7f down)
    if sprinting then
        sprintPose = math.min(1, sprintPose + 0.18)
    else
        sprintPose = math.max(0, sprintPose - 0.16)
    end

    return {
        dashing = dashFrames > 0 or justDashed,
        justDashed = justDashed,
        dashDir = dashDir,
        dashCd = math.max(0, dashCdUntil - frame),
        sprinting = sprinting,
        sprintPose = sprintPose,
        sprintSpreadBonus = M.sprintSpreadBonus(),
        fuelRatio = clamp(curFuel / maxFuel, 0, 1),
        showFuel = (dashFrames > 0) or sprinting or (frame <= fuelHudUntil),
        lowFuel = (curFuel <= maxFuel * (M.SPRINT_FLOOR_FRAC + 0.03)),
    }
end

NHTacticalMobility = M
return M
