-- Primary Weapon Ballistic Combat, Three-Layer Recoil/Spread, ADS & Air-Hover Engine.
-- Handles all 5 ballistic primary chassis (AR, SMG, SG, SR, LMG) in Tactical Mode Bay [1]:
--   1. Exact ammoRatio + ammoCarry reload buffer (zero loss on partial reload)
--      + interruptible shell-by-shell reload for Shotgun (fire cancels reload immediately).
--   2. Three-layer 2D recoil: dynamic spread cone, vertical muzzle climb (with manual
--      pull-down), gun visual pitch/kickback, LMG sustained-fire inertia, and airborne pushback.
--   3. Default RMB ADS (when Slot C is empty): safe reversible movement-speed scaling,
--      airborne auto-hover at 0.4x jet fuel rate (algebraically compatible with other gravity
--      multipliers), SG fan choke, SR 0.5s steady-aim charge (+25% dmg, +1 pierce), LMG bracing.
--   4. Fair mastery XP accrual normalized to equivalent reserve points consumed.
local C = {}
local root = "mods/noita_hideout/files/"
local mastery = dofile(root .. "weapon_mastery.lua")
local modules = NHPrimaryModules or dofile(root .. "primary_modules.lua")

local bulletXml = root .. "projectiles/primary_bullet.xml"
local soundBank = "data/audio/Desktop/projectiles.bank"
local adsMoveTag = "nh_primary_ads_move"
local adsPlatformTag = "nh_primary_ads_scaled"
local hoverTag = "nh_primary_ads_hover"
local hoverPlatformTag = "nh_primary_ads_hover_scaled"
local hoverGravityScale = 0.02 -- Non-zero so multiplicative gravity buffs/debuffs stay commutative!
local adsMoveFields = { "run_velocity", "fly_velocity_x", "velocity_min_x", "velocity_max_x" }

local activeGun, activeRig, activePlayer
local readyFrame = 0
local lastShotFrame = -1000
local wasFireDown = false
local spreadDeg = 0
local climbDeg = 0
local kickPx = 0
local burstCount = 0
local reloadDue = nil
local reloadTotal = 0
local xpCarry = 0
local adsActive = false
local hoverActive = false
local adsChargeFrames = 0
local overclockActive = false
local stabilizerActive = false
local stabFuelTrack = nil
local stabDryLock = false
local tacticalReadyFrame = 0
local tacticalCdMax = 0
local adsFadeAlpha = 0
local rewind

local function alive(e)
    return e and e ~= 0 and (not EntityGetIsAlive or EntityGetIsAlive(e))
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function round4(v)
    return math.floor(v * 10000 + 0.5) / 10000
end

-- === Safe Reversible ADS Movement Speed & Hover Gravity Scaling ===
local function releaseAdsMove(player)
    if not alive(player) or not EntityGetFirstComponentIncludingDisabled then return end
    local rec = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", adsMoveTag)
    if rec then
        local factor = ComponentGetValue2(rec, "value_float")
        if type(factor) == "number" and factor > 0.001 then
            for _, plat in ipairs(EntityGetComponentIncludingDisabled(player, "CharacterPlatformingComponent", adsPlatformTag) or {}) do
                for field in (ComponentGetValue2(rec, "value_string") or ""):gmatch("[^,]+") do
                    local cur = ComponentGetValue2(plat, field)
                    if type(cur) == "number" then
                        ComponentSetValue2(plat, field, cur / factor)
                    end
                end
                if ComponentRemoveTag then ComponentRemoveTag(plat, adsPlatformTag) end
            end
        end
        if EntityRemoveComponent then EntityRemoveComponent(player, rec) end
    end
    if EntityRemoveTag then EntityRemoveTag(player, adsMoveTag) end
end

local function applyAdsMove(player, targetFactor)
    if not alive(player) then return false end
    local factor = clamp(targetFactor or 0.6, 0.2, 1.0)
    local plat = EntityGetFirstComponentIncludingDisabled(player, "CharacterPlatformingComponent")
    if not plat then
        releaseAdsMove(player)
        return false
    end
    local rec = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", adsMoveTag)
    if rec then
        local prev = ComponentGetValue2(rec, "value_float")
        local tagged = ComponentHasTag and ComponentHasTag(plat, adsPlatformTag)
        if tagged and type(prev) == "number" and math.abs(prev - factor) < 0.001 then
            return true
        end
        releaseAdsMove(player)
    end
    local applied = {}
    for _, field in ipairs(adsMoveFields) do
        if type(ComponentGetValue2(plat, field)) == "number" then
            applied[#applied + 1] = field
        end
    end
    if #applied == 0 then return false end
    local created = EntityAddComponent2 and EntityAddComponent2(player, "VariableStorageComponent", {
        _tags = adsMoveTag,
        value_float = factor,
        value_string = table.concat(applied, ","),
    })
    if not created or created == 0 then return false end
    for _, field in ipairs(applied) do
        ComponentSetValue2(plat, field, ComponentGetValue2(plat, field) * factor)
    end
    if ComponentAddTag then ComponentAddTag(plat, adsPlatformTag) end
    if EntityAddTag then EntityAddTag(player, adsMoveTag) end
    -- Softly clamp horizontal momentum on ADS entry so aiming feels immediately grounded
    local motion = EntityGetFirstComponentIncludingDisabled(player, "CharacterDataComponent")
    if motion then
        local vx, vy = ComponentGetValue2(motion, "mVelocity")
        local minX = ComponentGetValue2(plat, "velocity_min_x")
        local maxX = ComponentGetValue2(plat, "velocity_max_x")
        if type(vx) == "number" and type(vy) == "number" and type(minX) == "number" and type(maxX) == "number" then
            local clampedX = clamp(vx * math.min(1, factor + 0.25), minX, maxX)
            if clampedX ~= vx then ComponentSetValue2(motion, "mVelocity", clampedX, vy) end
        end
    end
    return true
end

local function releaseHover(player)
    if not alive(player) or not EntityGetFirstComponentIncludingDisabled then return end
    local rec = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", hoverTag)
    if rec then
        local scale = ComponentGetValue2(rec, "value_float")
        if type(scale) == "number" and scale > 0.0001 then
            for _, plat in ipairs(EntityGetComponentIncludingDisabled(player, "CharacterPlatformingComponent", hoverPlatformTag) or {}) do
                local g = ComponentGetValue2(plat, "pixel_gravity")
                if type(g) == "number" then
                    ComponentSetValue2(plat, "pixel_gravity", g / scale)
                end
                if ComponentRemoveTag then ComponentRemoveTag(plat, hoverPlatformTag) end
            end
        end
        if EntityRemoveComponent then EntityRemoveComponent(player, rec) end
    end
    if EntityRemoveTag then EntityRemoveTag(player, hoverTag) end
end

local function applyHover(player, frame, fuelMult)
    if not alive(player) then return false, 0, 1 end
    local motion = EntityGetFirstComponentIncludingDisabled(player, "CharacterDataComponent")
    local plat = EntityGetFirstComponentIncludingDisabled(player, "CharacterPlatformingComponent")
    if not motion or not plat then
        releaseHover(player)
        return false, 0, 1
    end
    local onGround = ComponentGetValue2(motion, "is_on_ground") == true
    local fuel = tonumber(ComponentGetValue2(motion, "mFlyingTimeLeft")) or 0
    local maxFuel = tonumber(ComponentGetValue2(motion, "fly_time_max")) or 3.0
    if maxFuel <= 0 then maxFuel = 3.0 end

    -- Let player ascend freely when actively pressing Up/Fly, otherwise hover cleanly when airborne!
    local controls = EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
    local pressingFly = controls and (
        ComponentGetValue2(controls, "mButtonDownFly") == true
        or ComponentGetValue2(controls, "mButtonDownUp") == true
    ) or false

    if onGround or pressingFly or fuel <= 0.001 then
        releaseHover(player)
        return false, fuel, maxFuel
    end

    local rec = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", hoverTag)
    if not rec or not (ComponentHasTag and ComponentHasTag(plat, hoverPlatformTag)) then
        if rec then releaseHover(player) end
        local g = ComponentGetValue2(plat, "pixel_gravity")
        if type(g) == "number" and EntityAddComponent2 then
            local created = EntityAddComponent2(player, "VariableStorageComponent", {
                _tags = hoverTag,
                value_float = hoverGravityScale,
            })
            if created and created ~= 0 then
                ComponentSetValue2(plat, "pixel_gravity", g * hoverGravityScale)
                if ComponentAddTag then ComponentAddTag(plat, hoverPlatformTag) end
                if EntityAddTag then EntityAddTag(player, hoverTag) end
            end
        end
    end

    -- Drain jetpack fuel at 0.4x vanilla rate (vanilla drains 1.0/60 sec per frame)
    local drain = (fuelMult or 0.40) / 60
    local nextFuel = math.max(0, fuel - drain)
    ComponentSetValue2(motion, "mFlyingTimeLeft", nextFuel)

    -- Smoothly damp vertical speed to rock-steady hover (keeping gentle horizontal strafe!)
    local vx, vy = ComponentGetValue2(motion, "mVelocity")
    if type(vx) == "number" and type(vy) == "number" then
        local nextVy = vy * 0.72
        if math.abs(nextVy) < 3.5 then nextVy = 0 end
        ComponentSetValue2(motion, "mVelocity", vx, nextVy)
    end

    -- Subtle cyan hover thruster cosmetic puff under feet every 8 frames
    if frame % 8 == 0 and GameCreateCosmeticParticle then
        local px, py = EntityGetTransform(player)
        if px and py then
            GameCreateCosmeticParticle("spark_blue",
                px + (math.random() * 4 - 2), py + 2, 1, 0, 22, 0, 0.14, 0.22, true, true, false, false, 0, 0)
        end
    end

    if nextFuel <= 0.0001 then
        releaseHover(player)
        return false, 0, maxFuel
    end
    return true, nextFuel, maxFuel
end

function C.cleanupStale(player)
    if alive(player) then
        releaseHover(player)
        releaseAdsMove(player)
    end
    if EntityGetWithTag then
        for _, e in ipairs(EntityGetWithTag(hoverTag) or {}) do releaseHover(e) end
        for _, e in ipairs(EntityGetWithTag(adsMoveTag) or {}) do releaseAdsMove(e) end
    end
end

function C.clear(player)
    local owner = alive(player) and player or (alive(activePlayer) and activePlayer or nil)
    if owner then
        releaseHover(owner)
        releaseAdsMove(owner)
    end
    activeGun, activeRig, activePlayer = nil, nil, nil
    readyFrame = 0
    lastShotFrame = -1000
    wasFireDown = false
    spreadDeg = 0
    climbDeg = 0
    kickPx = 0
    burstCount = 0
    reloadDue = nil
    reloadTotal = 0
    xpCarry = 0
    adsActive = false
    hoverActive = false
    adsChargeFrames = 0
    overclockActive = false
    stabilizerActive = false
    stabFuelTrack = nil
    stabDryLock = false
    tacticalReadyFrame = 0
    tacticalCdMax = 0
    adsFadeAlpha = 0
end

function C.reset(player)
    C.clear(player)
    C.cleanupStale(player)
end

-- Helper exposed for deterministic reload math & unit tests
function C.computeReload(need, ratio, reserve, carry)
    need = math.max(0, math.floor(need or 0))
    ratio = math.max(0.1, tonumber(ratio) or 1)
    reserve = math.max(0, math.floor(reserve or 0))
    carry = math.max(0, tonumber(carry) or 0)
    if need <= 0 then return 0, 0, round4(carry) end

    local remNeed = math.max(0, need - carry)
    local spend = 0
    local gained = 0
    if remNeed > 1e-6 and reserve > 0 then
        local pts = math.ceil(remNeed / ratio - 1e-9)
        spend = math.min(reserve, pts)
        gained = spend * ratio
    end
    local pool = carry + gained
    local added = math.min(need, math.floor(pool + 1e-6))
    local nextCarry = pool - added
    if nextCarry < 1e-5 then nextCarry = 0 end
    if nextCarry >= ratio then nextCarry = math.max(0, ratio - 0.001) end
    return added, spend, round4(nextCarry)
end

-- Computes real signed muzzle climb angle (radians) from facing & aim elevation.
-- Facing right: climbs counter-clockwise (-Y); facing left: clockwise (-Y).
-- Within 18 deg of vertical, attenuates to gentle sway to avoid flipping across vertical axis.
function C.climbRadians(dx, dy, climbDegrees, shotSeed)
    if not climbDegrees or climbDegrees <= 0.0001 then return 0 end
    local rad = math.rad(climbDegrees)
    local absDx = math.abs(dx or 1)
    if absDx < 0.309 then -- sin(18 deg) ~= 0.309
        local sway = ((shotSeed or 0) % 2 == 0) and 1 or -1
        return sway * rad * 0.45
    end
    return (dx < 0) and rad or -rad
end

local function groundPierceProfile(pierce)
    if pierce >= 4 then return 6, 11 end
    if pierce == 3 then return 4, 10 end
    if pierce == 2 then return 2, 8 end
    return 0, 0
end

local function spawnPrimaryVolley(player, kind, st, build, spawnX, spawnY, baseAngle, spreadAngleDeg, climbRad, rank, chargedSr)
    local genome = EntityGetFirstComponentIncludingDisabled(player, "GenomeDataComponent")
    local herd = genome and ComponentGetValue2(genome, "herd_id") or 0
    local masteryFactor = mastery.factorForRank(rank)
    local chargeMult = chargedSr and (st.adsChargeDmgMult or 1.25) or 1.0
    local pierce = (st.pierce or 0) + (chargedSr and (st.adsChargePierce or 1) or 0)
    local dmgEngine = math.max(0.02, (st.damage * masteryFactor * chargeMult) / 25)
    local gCoeff, gDur = groundPierceProfile(pierce)

    local pellets = st.pellets or 1
    local spreadRad = math.rad(math.max(0.05, spreadAngleDeg or 0))
    local speed = st.speed or 900
    local life = st.life or 46
    local flashRadius = st.suppressed and 0 or (kind == "primary_sr" and 48 or kind == "primary_sg" and 46 or kind == "primary_smg" and 28 or 36)
    local knockback = kind == "primary_sg" and 1.2 or kind == "primary_sr" and 1.6 or kind == "primary_lmg" and 0.6 or 0.4

    local fired = 0
    local aimHeading = baseAngle + climbRad
    for i = 1, pellets do
        local offset = 0
        if spreadRad > 0 then
            if pellets > 1 then
                -- Stratified fan distribution for SG buckshot: zero hollow gaps!
                local stratum = ((i - 0.5) / pellets) * 2 - 1
                local jitter = (math.random() - 0.5) * (1.1 / pellets)
                offset = (stratum + jitter) * spreadRad
            else
                offset = (math.random() * 2 - 1) * spreadRad
            end
        end
        local heading = aimHeading + offset
        local nx, ny = math.cos(heading), math.sin(heading)
        local proj = EntityLoad(bulletXml, spawnX, spawnY)
        if proj and proj ~= 0 then
            fired = fired + 1
            local vx, vy = nx * speed, ny * speed
            GameShootProjectile(player, spawnX, spawnY, spawnX + vx, spawnY + vy, proj)
            local shot = EntityGetFirstComponentIncludingDisabled(proj, "ProjectileComponent")
            local vel = EntityGetFirstComponentIncludingDisabled(proj, "VelocityComponent")
            if shot then
                ComponentSetValue2(shot, "mWhoShot", player)
                ComponentSetValue2(shot, "mShooterHerdId", herd)
                ComponentSetValue2(shot, "damage", dmgEngine)
                ComponentSetValue2(shot, "lifetime", life)
                ComponentSetValue2(shot, "speed_min", speed)
                ComponentSetValue2(shot, "speed_max", speed)
                ComponentSetValue2(shot, "penetrate_entities", pierce > 0)
                ComponentSetValue2(shot, "ground_penetration_coeff", gCoeff)
                ComponentSetValue2(shot, "ground_penetration_max_durability_to_destroy", gDur)
                ComponentSetValue2(shot, "knockback_force", knockback)
                ComponentSetValue2(shot, "shoot_light_flash_radius", flashRadius)
            end
            if vel then
                ComponentSetValue2(vel, "mVelocity", vx, vy)
            end
            -- Attach Phase 3 Slot A payload & Slot B ballistic modifiers cleanly!
            modules.configureProjectile(proj, {
                kind = kind,
                slotA = st.slotA,
                slotB = st.slotB,
                isGrenade = false,
                isChild = false,
                owner = player,
                dmgEngine = dmgEngine,
                pellets = pellets,
                pierce = pierce,
            })
            local fb = NHCombatFeedback or (dofile_once or dofile)(root .. "combat_feedback.lua")
            if fb and fb.tagProjectile then
                fb.tagProjectile(proj, fb.primarySource(kind, build, chargedSr and "蓄" or nil, chargedSr and "CHG" or nil))
            end
        end
    end
    return fired
end

function C.update(s, player, gun, commit, input)
    if not alive(player) or not alive(gun) then
        C.clear(player)
        return nil
    end
    local P = NHPrimaryWeapons or dofile(root .. "primary_weapons.lua")
    local kind = P.kindOf(gun)
    if not kind then
        C.clear(player)
        return nil
    end
    local mag = EntityGetFirstComponentIncludingDisabled(gun, "VariableStorageComponent", "nh_magazine")
    local geneComp = EntityGetFirstComponentIncludingDisabled(gun, "VariableStorageComponent", "nh_primary_gene")
    local ability = EntityGetFirstComponentIncludingDisabled(gun, "AbilityComponent")
    if not mag then
        C.clear(player)
        return nil
    end
    local build = P.decodeGene(geneComp and ComponentGetValue2(geneComp, "value_string") or "")
    local st = P.stats(kind, build)
    local def = P.chassis[kind]
    if not st or not def then
        C.clear(player)
        return nil
    end

    local row = s and s.gearRig
    local rigId = row and row.id
    local reserve = row and row.item.reserve or 0
    local rigChanged = activeGun == gun and activeRig ~= rigId
    if activeGun ~= gun or activePlayer ~= player or rigChanged then
        C.clear(player)
        activeGun, activeRig, activePlayer = gun, rigId, player
        spreadDeg = st.baseSpread
    end

    local frame = GameGetFrameNum()
    local rounds = math.max(0, math.min(st.magazine, math.floor(tonumber(ComponentGetValue2(mag, "value_int")) or 0)))
    local carry = math.max(0, tonumber(ComponentGetValue2(mag, "value_float")) or 0)
    if carry >= st.ammoRatio then carry = 0 end

    local powered = EntityHasTag(player, "nh_reactor_active")
        and dofile_once(root .. "mana_reactor.lua").active(player, frame)
    local rank = mastery.localShooter(player) and mastery.rank(kind) or 0
    local canReload = (not powered) and (rounds < st.magazine) and (reserve > 0 or carry >= 1)
    if not canReload then reloadDue = nil end

    local function beginReload(isShellChain)
        reloadTotal = math.max(6, math.floor(st.reloadFrames / (1 + rank * 0.02) + 0.5))
        reloadDue = frame + reloadTotal
        if not isShellChain then
            local px, py = EntityGetTransform(player)
            if GamePlaySound then
                GamePlaySound("data/audio/Desktop/animals.bank", "animals/shotgun_cock", px or 0, py or 0)
            end
        end
    end

    local enabled = input and input.enabled == true
    local fireDown = enabled and input.fireDown == true
    local firePressed = enabled and (input.firePressed ~= nil and input.firePressed == true or (fireDown and not wasFireDown))
    wasFireDown = fireDown
    local rightDown = enabled and input.rightDown == true
    local rightPressed = enabled and input.rightPressed == true
    local reloadKey = enabled and input.reload == true

    -- 1) Shotgun shell-by-shell reload interrupt: clicking/holding fire with >=1 shell cancels immediately!
    if reloadDue and st.reloadType == "shell" and rounds > 0 and (firePressed or fireDown) then
        reloadDue = nil
        reloadTotal = 0
    end

    if not enabled then
        reloadDue = nil
    else
        if canReload and not reloadDue and (reloadKey or (rounds <= 0 and (firePressed or fireDown))) then
            beginReload(false)
        end
    end

    -- 2) Settle pending reload (full mag or 1 shell for SG)
    if reloadDue and frame >= reloadDue then
        reloadDue = nil
        local needNow = st.reloadType == "shell" and 1 or (st.magazine - rounds)
        local added, spent, nextCarry = 0, 0, carry
        local reloadedBay, reloadedEpoch
        local ok = commit(function(draft)
            local rig = draft.gearRig
            local curReserve = rig and rig.item.reserve or 0
            if rigId and (not rig or rig.id ~= rigId) then return false, "Inventory slot changed." end
            added, spent, nextCarry = C.computeReload(needNow, st.ammoRatio, curReserve, carry)
            if added <= 0 then return false, "No reserve." end
            if spent > 0 then
                if not rig or rig.item.reserve < spent then return false, "No reserve." end
                rig.item.reserve = rig.item.reserve - spent
            end
            if EntityHasTag(gun, "nh_tactical_held") and NHTactical then
                local bay = NHTactical.activeBay()
                if bay and draft[bay] and draft[bay].item and draft[bay].item.kind == kind then
                    draft[bay].item.rounds = rounds + added
                    draft[bay].item.ammoCarry = nextCarry
                    draft[bay].epoch = draft.revision + 1
                    reloadedBay, reloadedEpoch = bay, draft[bay].epoch
                end
            end
            return true
        end)
        if ok then
            rounds = rounds + added
            carry = nextCarry
            reserve = math.max(0, reserve - spent)
            ComponentSetValue2(mag, "value_int", rounds)
            ComponentSetValue2(mag, "value_float", carry)
            if reloadedBay and NHTactical and NHTactical.syncEpoch then
                NHTactical.syncEpoch(reloadedBay, reloadedEpoch)
            end
            local px, py = EntityGetTransform(player)
            if st.reloadType == "shell" and rounds < st.magazine and (reserve > 0 or carry >= 1) then
                if GamePlaySound then GamePlaySound("data/audio/Desktop/animals.bank", "animals/shotgun_cock", px or 0, py or 0) end
                beginReload(true)
            else
                if GamePlaySound then GamePlaySound("mods/noita_hideout/files/reload_audio/nh_reload.bank", "nh_reload/complete", px or 0, py or 0) end
            end
            if EntityHasTag(player, "nh_rewind_armed") and spent > 0 then
                rewind = rewind or dofile(root .. "rewind_loadout.lua")
                rewind.reloaded(s, player, gun, spent, rounds - added)
            end
        end
    end

    -- 3) Right-Click Behavior: Default ADS + Hover (when Slot C empty) OR Slot C Override Module!
    local motion = EntityGetFirstComponentIncludingDisabled(player, "CharacterDataComponent")
    local isOnGround = not motion or ComponentGetValue2(motion, "is_on_ground") == true
    local curFuel = motion and (tonumber(ComponentGetValue2(motion, "mFlyingTimeLeft")) or 0) or 0
    local maxFuel = motion and (tonumber(ComponentGetValue2(motion, "fly_time_max")) or 3.0) or 3.0
    if maxFuel <= 0 then maxFuel = 3.0 end

    local mob = NHTacticalMobility
    local mobDashing = mob and mob.isDashing and mob.isDashing() or false
    local mobSprintBonus = mob and mob.sprintSpreadBonus and mob.sprintSpreadBonus() or 0
    local adsAllowed = enabled and (st.slotC == nil) and (reloadDue == nil) and (not mobDashing)
    adsActive = adsAllowed and rightDown
    overclockActive = enabled and (st.slotC == "tactical_overclock") and (reloadDue == nil) and (not mobDashing) and rightDown
    stabilizerActive = false
    local hoverFuel, hoverMaxFuel = curFuel, maxFuel

    if not rightDown then
        stabFuelTrack = nil
        if curFuel >= 0.25 then stabDryLock = false end
    end

    if adsActive then
        applyAdsMove(player, st.adsMoveMult)
        hoverActive, hoverFuel, hoverMaxFuel = applyHover(player, frame, st.hoverFuelMult)
    elseif enabled and st.slotC == "tactical_stabilizer" and reloadDue == nil and rightDown then
        -- Active Recoil Stabilizer: consumes jet fuel on BOTH ground (0.7x) and air (hover 0.4x + 0.5x = 0.9x)
        -- to clamp recoil/spread to near-zero; shuts off when fuel hits 0 until recharged!
        releaseAdsMove(player)
        if not stabDryLock and motion and curFuel > 0.001 then
            local effFuel = stabFuelTrack and math.min(curFuel, stabFuelTrack) or curFuel
            if effFuel <= 0.001 then
                stabDryLock = true
                stabFuelTrack = 0
                releaseHover(player)
                hoverActive = false
                hoverFuel = 0
            else
                stabilizerActive = true
                if not isOnGround then
                    hoverActive, hoverFuel, hoverMaxFuel = applyHover(player, frame, 0.90)
                    stabFuelTrack = hoverFuel
                    if hoverFuel <= 0.001 then
                        stabilizerActive = false
                        stabDryLock = true
                    end
                else
                    releaseHover(player)
                    hoverActive = false
                    local nextFuel = math.max(0, effFuel - 0.70 / 60)
                    ComponentSetValue2(motion, "mFlyingTimeLeft", nextFuel)
                    stabFuelTrack = nextFuel
                    hoverFuel = nextFuel
                    if nextFuel <= 0.001 then
                        stabilizerActive = false
                        stabDryLock = true
                    end
                end
            end
        else
            releaseHover(player)
            hoverActive = false
        end
    else
        releaseHover(player)
        releaseAdsMove(player)
        hoverActive = false
    end

    -- SR Steady-Aim Focus Charge during ADS
    if adsActive and st.adsChargeFrames and st.adsChargeFrames > 0 and rounds > 0 then
        adsChargeFrames = math.min(st.adsChargeFrames, adsChargeFrames + 1)
    else
        adsChargeFrames = 0
    end
    local adsChargeRatio = (st.adsChargeFrames and st.adsChargeFrames > 0) and (adsChargeFrames / st.adsChargeFrames) or 0

    -- 4) Movement state, burst decay & smooth spread/climb/kick recovery
    local pvx = 0
    if motion then
        local mvx = ComponentGetValue2(motion, "mVelocity")
        if type(mvx) == "number" then pvx = mvx end
    end
    local moveMult = 1.0
    if stabilizerActive then
        moveMult = 1.0
    elseif hoverActive then
        if math.abs(pvx) > 25 then
            moveMult = 1 + (st.moveSpreadMult - 1) * 0.35
        end
    elseif not isOnGround then
        moveMult = st.moveSpreadMult
    elseif math.abs(pvx) > 18 then
        moveMult = 1 + (st.moveSpreadMult - 1) * math.min(1, (math.abs(pvx) - 18) / 80)
    end

    if frame - lastShotFrame > (st.wait + 14) then
        burstCount = 0
    end
    local floorSpread = stabilizerActive and math.min(0.25, st.baseSpread * 0.12)
        or (st.baseSpread * moveMult * (adsActive and st.adsSpreadMult or 1.0) + mobSprintBonus)
    local capSpread = stabilizerActive and math.min(0.60, st.maxSpread * 0.10)
        or (st.maxSpread * (adsActive and math.max(0.55, st.adsSpreadMult * 1.15) or 1.0) + mobSprintBonus)
    local capClimb = stabilizerActive and 0.40
        or (st.maxClimb * (adsActive and st.adsClimbMult or 1.0))
    if stabilizerActive then
        spreadDeg = math.max(floorSpread, spreadDeg * 0.72)
        climbDeg = climbDeg * 0.68
        if climbDeg < 0.05 then climbDeg = 0 end
    elseif frame - lastShotFrame >= 4 then
        local recRate = st.recoverRate * (adsActive and 1.35 or 1.0)
        if spreadDeg > floorSpread then
            spreadDeg = math.max(floorSpread, spreadDeg - recRate * 1.45)
        elseif spreadDeg < floorSpread then
            spreadDeg = math.min(floorSpread, spreadDeg + recRate * 1.6)
        end
        climbDeg = math.max(0, climbDeg - st.recoverRate * (adsActive and 1.45 or 1.15))
    elseif spreadDeg < floorSpread then
        spreadDeg = floorSpread
    end
    if kickPx > 0 then
        kickPx = math.max(0, kickPx - 0.55)
    end

    -- 5) Pose gun with live climb pitch & recoil kickback, read exact muzzle & aim vector
    local shooter = NHTactical and NHTactical.shooter
    local dx, dy, tipX, tipY, aimDist, handX, handY = 1, 0, 0, 0, 80, 0, 0
    local aimAngle = 0
    local climbRad = 0
    if shooter and shooter.poseFirearm then
        -- First read un-pitched aim vector to compute signed climb direction
        local rawDx, rawDy, _, _, rawDist, hx, hy = shooter.poseFirearm(player, gun, kind)
        if type(rawDx) == "number" and type(rawDy) == "number" then
            dx, dy = rawDx, rawDy
            aimDist = rawDist or 80
            handX, handY = hx or 0, hy or 0
            aimAngle = math.atan2(dy, dx)
            climbRad = C.climbRadians(dx, dy, climbDeg, burstCount)
            local sprintPitch = (mob and mob.weaponPosePitchRad) and mob.weaponPosePitchRad(dx) or 0
            local sprintTuck = (mob and mob.sprintPose) and (mob.sprintPose() * 1.5) or 0
            -- Apply recoiled visual pose (pitch + sprint high-port raise + axial kickback)
            _, _, tipX, tipY = shooter.poseFirearm(player, gun, kind, {
                pitchRad = climbRad + sprintPitch,
                kickPx = kickPx + sprintTuck,
            })
        end
    end

    -- 6) Firing logic (LMB primary shot + RMB click Underbarrel Ordnance!)
    local fired = false
    local ubFired = false
    local blocked = (not enabled) or (reloadDue ~= nil)

    -- 6a) Slot C Underbarrel Ordnance (UB Micro-Grenade / UB Sedative Dart / UB Loitering Munition)
    local modC = st.slotC and P.modules.slotC[st.slotC]
    if not blocked and rightPressed and modC and modC.cooldownFrames and frame >= tacticalReadyFrame then
        local ubCost = powered and 0 or (modC.reserveCost or 0)
        local canPay = (ubCost == 0) or (reserve >= ubCost)
        if canPay then
            local px, py = EntityGetTransform(player)
            local sx, sy = tipX, tipY
            if RaytraceSurfaces and px and py then
                local hitWall, hx, hy = RaytraceSurfaces(px, py - 4, tipX, tipY)
                if hitWall then
                    local bx, by = px - hx, (py - 4) - hy
                    local dist = math.max(1, math.sqrt(bx * bx + by * by))
                    sx, sy = hx + bx / dist, hy + by / dist
                end
            end
            local paid = true
            if ubCost > 0 then
                paid = commit(function(draft)
                    local rig = draft.gearRig
                    if not rig or (rigId and rig.id ~= rigId) or (rig.item.reserve or 0) < ubCost then
                        return false, "No reserve."
                    end
                    rig.item.reserve = rig.item.reserve - ubCost
                    return true
                end)
            end
            if paid then
                local launched = modules.fireUnderbarrel(player, kind, st, build, sx, sy, dx, dy, rank)
                if launched then
                    ubFired = true
                    reserve = math.max(0, reserve - ubCost)
                    tacticalCdMax = modC.cooldownFrames
                    tacticalReadyFrame = frame + modC.cooldownFrames
                    kickPx = math.max(kickPx, 2.2)
                    if GameScreenshake then GameScreenshake(1.6, sx, sy) end
                    if input and input.onSpend and mastery.localShooter(player) and (modC.reserveCost or 0) > 0 then
                        input.onSpend(kind, modC.reserveCost)
                    end
                elseif ubCost > 0 then
                    -- Refund reserve if entity failed to spawn
                    commit(function(draft)
                        local rig = draft.gearRig
                        if rig and (not rigId or rig.id == rigId) then
                            rig.item.reserve = rig.item.reserve + ubCost
                            return true
                        end
                        return false
                    end)
                end
            end
        end
    end

    if not blocked and fireDown and frame >= readyFrame then
        if not powered and rounds <= 0 then
            if canReload and not reloadDue then beginReload(false) end
        else
            local px, py = EntityGetTransform(player)
            local spawnX, spawnY = tipX, tipY
            if RaytraceSurfaces and px and py then
                local hitWall, hx, hy = RaytraceSurfaces(px, py - 4, tipX, tipY)
                if hitWall then
                    local bx, by = px - hx, (py - 4) - hy
                    local dist = math.max(1, math.sqrt(bx * bx + by * by))
                    spawnX, spawnY = hx + bx / dist, hy + by / dist
                end
            end
            local chargedSr = st.adsChargeFrames and adsChargeFrames >= st.adsChargeFrames or false
            local shotSpreadDeg = math.max(floorSpread, spreadDeg)
            local spawned = spawnPrimaryVolley(player, kind, st, build, spawnX, spawnY, aimAngle, shotSpreadDeg, climbRad, rank, chargedSr)
            if spawned > 0 then
                fired = true
                if not powered then
                    rounds = math.max(0, rounds - 1)
                    ComponentSetValue2(mag, "value_int", rounds)
                end
                local effWait = overclockActive and math.max(2, math.floor(st.wait * 0.5 + 0.5)) or math.max(2, st.wait)
                readyFrame = frame + effWait
                lastShotFrame = frame
                burstCount = burstCount + 1
                if chargedSr then adsChargeFrames = 0 end

                -- Normalized mastery XP accrual (equivalent reserve points spent!)
                if input and input.onSpend and mastery.localShooter(player) then
                    xpCarry = xpCarry + (1 / math.max(0.5, st.ammoRatio))
                    if xpCarry >= 1 - 1e-6 then
                        local pts = math.floor(xpCarry + 1e-6)
                        xpCarry = math.max(0, xpCarry - pts)
                        input.onSpend(kind, pts)
                    end
                end

                -- Apply recoil impulses (Layer 1 spread, Layer 2 climb, Layer 3 kick/shake/pushback)
                local sustained = st.sustainedAfter and burstCount >= st.sustainedAfter
                local inertia = sustained and (st.sustainedMult or 0.55) or 1.0
                local spreadMultNow = stabilizerActive and 0.05
                    or overclockActive and 1.35
                    or (adsActive and st.adsSpreadMult or 1.0)
                local climbMultNow = stabilizerActive and 0.04
                    or overclockActive and 1.35
                    or (adsActive and st.adsClimbMult or 1.0)
                local addSpread = st.shotSpread * spreadMultNow * inertia
                local addClimb = st.shotClimb * climbMultNow * inertia
                if kind == "primary_lmg" and adsActive then
                    addClimb = addClimb * 0.70 -- LMG ADS heavy braced bonus (-30% extra climb)
                end
                spreadDeg = math.min(capSpread, shotSpreadDeg + addSpread)
                climbDeg = math.min(capClimb, climbDeg + addClimb)
                kickPx = stabilizerActive and 0.4
                    or math.min(2.8, (kind == "primary_sr" and 2.8 or kind == "primary_sg" and 2.4 or kind == "primary_lmg" and 1.9 or 1.6))

                -- Re-pose immediately on shot frame so visual kick is instant!
                if shooter and shooter.poseFirearm then
                    climbRad = C.climbRadians(dx, dy, climbDeg, burstCount)
                    shooter.poseFirearm(player, gun, kind, { pitchRad = climbRad, kickPx = kickPx })
                end

                -- Audio, muzzle flash, brass ejection & restrained screenshake
                if GamePlaySound and not st.suppressed then
                    GamePlaySound(soundBank, (def.sound or "projectiles/bullet_smg_enemy") .. "/create", spawnX, spawnY)
                end
                if not st.suppressed then
                    local flashXml = (kind == "primary_sr" or kind == "primary_sg" or build.p >= 4)
                        and "data/entities/particles/muzzle_flashes/muzzle_flash_large.xml"
                        or "data/entities/particles/muzzle_flashes/muzzle_flash_small.xml"
                    local flash = EntityLoad(flashXml, spawnX, spawnY)
                    if flash and flash ~= 0 then
                        EntitySetTransform(flash, spawnX, spawnY, aimAngle + climbRad, 1, 1)
                    end
                end
                -- Eject a tiny cosmetic brass casing spark back-upward from the ejection port
                if GameCreateCosmeticParticle then
                    local ejectX = handX + dx * 3
                    local ejectY = handY + dy * 3 - 2
                    local flipX = dx < 0 and 1 or -1
                    GameCreateCosmeticParticle("spark_yellow", ejectX, ejectY, 1,
                        flipX * (24 + math.random() * 14), -(34 + math.random() * 14), 0,
                        0.16, 0.28, true, true, false, false, 0, 140)
                end
                if st.shake and st.shake > 0 and GameScreenshake then
                    GameScreenshake(st.shake * (adsActive and 0.7 or 1.0), spawnX, spawnY)
                end
                -- Subtle airborne recoil pushback for heavy weapons (<= 28 px/s cap)
                if st.pushback and st.pushback > 0 and motion and not isOnGround then
                    local mvx, mvy = ComponentGetValue2(motion, "mVelocity")
                    if type(mvx) == "number" and type(mvy) == "number" then
                        local push = math.min(28, st.pushback * (adsActive and 0.65 or 1.0))
                        ComponentSetValue2(motion, "mVelocity", mvx - dx * push, mvy - dy * push * 0.55)
                    end
                end
                -- Auto-begin reload when firing last round (if reserve available)
                if not powered and rounds <= 0 and (reserve > 0 or carry >= 1) and not reloadDue then
                    beginReload(false)
                end
            end
        end
    end

    if ability then
        if ComponentGetValue2(ability, "mana_max") ~= st.magazine then
            ComponentSetValue2(ability, "mana_max", st.magazine)
        end
        if ComponentGetValue2(ability, "mana") ~= rounds then
            ComponentSetValue2(ability, "mana", rounds)
        end
    end
    ComponentSetValue2(mag, "value_bool", reloadDue ~= nil or not enabled)

    local sustainedNow = st.sustainedAfter ~= nil and burstCount >= st.sustainedAfter and (frame - lastShotFrame <= st.wait + 14)
    local impactAngle = aimAngle + climbRad
    local tacticalCd = math.max(0, tacticalReadyFrame - frame)
    if adsActive or stabilizerActive then
        adsFadeAlpha = math.min(1, adsFadeAlpha + 0.22)
    else
        adsFadeAlpha = math.max(0, adsFadeAlpha - 0.085)
    end
    local sinceShot = frame - lastShotFrame
    local firePreviewAlpha = 0
    if sinceShot >= 0 and sinceShot <= 42 then
        if sinceShot <= 16 then
            firePreviewAlpha = 1.0
        else
            local u = (sinceShot - 16) / 26
            firePreviewAlpha = (1 - u) * (1 - u)
        end
    end
    local spreadPreviewAlpha = clamp(math.max(firePreviewAlpha, adsFadeAlpha), 0, 1)
    local previewMaxRange = clamp((st.range or 300) * 0.65, 115, 245)
    local telemetry = {
        kind = kind,
        build = build,
        ammoRatio = st.ammoRatio,
        slotB = st.slotB,
        slotC = st.slotC,
        spreadDeg = math.max(floorSpread, spreadDeg),
        spreadPreviewAlpha = spreadPreviewAlpha,
        previewMaxRange = previewMaxRange,
        lastShotFrame = lastShotFrame,
        climbDeg = climbDeg,
        climbRad = climbRad,
        aimAngle = aimAngle,
        aimDist = aimDist,
        handX = handX,
        handY = handY,
        muzzleX = tipX,
        muzzleY = tipY,
        impactWorldX = handX + math.cos(impactAngle) * aimDist,
        impactWorldY = handY + math.sin(impactAngle) * aimDist,
        ads = adsActive,
        hover = hoverActive,
        overclock = overclockActive,
        stabilizer = stabilizerActive,
        stabilizerDry = stabDryLock and (st.slotC == "tactical_stabilizer") and rightDown,
        hoverFuelRatio = hoverMaxFuel > 0 and clamp(hoverFuel / hoverMaxFuel, 0, 1) or 0,
        adsChargeRatio = adsChargeRatio,
        sustained = sustainedNow,
        tacticalCd = tacticalCd,
        tacticalCdMax = tacticalCdMax,
        reloadType = st.reloadType,
        fired = fired,
        ubFired = ubFired,
    }
    local loading = reloadDue and math.max(0, reloadDue - frame) or nil
    local reloadProgress = (reloadDue and reloadTotal > 0) and clamp(1 - loading / reloadTotal, 0, 1) or nil
    return {
        kind = kind,
        gun = gun,
        rounds = rounds,
        max = st.magazine,
        reserve = reserve,
        powered = powered,
        loading = loading,
        reloadProgress = reloadProgress,
        primary = telemetry,
    }
end

-- Exposes live telemetry for unit tests & HUD
function C.state()
    return {
        spreadDeg = spreadDeg,
        climbDeg = climbDeg,
        kickPx = kickPx,
        burstCount = burstCount,
        ads = adsActive,
        hover = hoverActive,
        overclock = overclockActive,
        stabilizer = stabilizerActive,
        stabilizerDry = stabDryLock,
        tacticalReadyFrame = tacticalReadyFrame,
        adsChargeFrames = adsChargeFrames,
        reloading = reloadDue ~= nil,
        reloadDue = reloadDue,
        adsFadeAlpha = adsFadeAlpha,
        lastShotFrame = lastShotFrame,
    }
end

NHPrimaryCombat = C
return C
