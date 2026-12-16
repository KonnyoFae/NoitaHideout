-- Cross-VM Mech Vitals Bus.
-- Pure stateless reader/writer over VariableStorageComponent("nh_mech_vitals") on the
-- Mech Chassis entity so the Main Mod VM (mech_runtime.lua), Mech Component VM
-- (mech_damage.lua), and Pilot Component VM (shield_damage.lua) all operate atomically
-- on the exact same live Shield, Armor, Doomed, and Core Charge state.

local V = {
    DOOMED_DURATION_FRAMES = 210,
    SHIELD_REGEN_DELAY_FRAMES = 240,
}

local VITALS_TAG = "nh_mech_vitals"

local function alive(id)
    return id and id ~= 0 and (not EntityGetIsAlive or EntityGetIsAlive(id))
end

local function nowFrame()
    return GameGetFrameNum and GameGetFrameNum() or 0
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function isZh()
    if GameTextGet then
        local loc = GameTextGet("$nh_hideout_locale")
        if loc == "zh" then return true end
        local cur = GameTextGet("$current_language")
        if cur == "简体中文" or cur == "完全汉化" then return true end
    end
    return false
end

local function getComp(mechId, create)
    if not alive(mechId) or not EntityGetFirstComponentIncludingDisabled then return nil end
    local c = EntityGetFirstComponentIncludingDisabled(mechId, "VariableStorageComponent", VITALS_TAG)
    if not c and create and EntityAddComponent2 then
        c = EntityAddComponent2(mechId, "VariableStorageComponent", {
            _tags = VITALS_TAG,
            name = VITALS_TAG,
            value_string = "",
            value_int = -1,
        })
    end
    return c
end

local function encode(v)
    return string.format("%.2f,%.2f,%.2f,%.2f,%d,%d,%d,%.2f,%d,%.2f,%.2f",
        tonumber(v.armor) or 0,
        tonumber(v.maxArmor) or 1,
        tonumber(v.shield) or 0,
        tonumber(v.maxShield) or 0,
        v.doomed and 1 or 0,
        math.floor(tonumber(v.doomedTimer) or 0),
        math.floor(tonumber(v.lastHitFrame) or -999),
        tonumber(v.coreCharge) or 0,
        math.floor(tonumber(v.pilotId) or 0),
        tonumber(v.mitMult) or 1.0,
        tonumber(v.reactiveStored) or 0)
end

local function decode(s, lastDmgFrame)
    if type(s) ~= "string" or s == "" then return nil end
    local parts = {}
    for tok in s:gmatch("[^,]+") do parts[#parts + 1] = tok end
    if #parts < 9 then return nil end
    return {
        armor = tonumber(parts[1]) or 0,
        maxArmor = math.max(1, tonumber(parts[2]) or 1),
        shield = tonumber(parts[3]) or 0,
        maxShield = math.max(0, tonumber(parts[4]) or 0),
        doomed = (tonumber(parts[5]) or 0) ~= 0,
        doomedTimer = tonumber(parts[6]) or 0,
        lastHitFrame = tonumber(parts[7]) or -999,
        coreCharge = tonumber(parts[8]) or 0,
        pilotId = tonumber(parts[9]) or 0,
        mitMult = tonumber(parts[10]) or 1.0,
        reactiveStored = tonumber(parts[11]) or 0,
        lastDmgFrame = tonumber(lastDmgFrame) or -1,
    }
end

function V.read(mechId)
    local c = getComp(mechId, false)
    if not c then return nil end
    return decode(ComponentGetValue2(c, "value_string"), ComponentGetValue2(c, "value_int"))
end

function V.write(mechId, v)
    local c = getComp(mechId, true)
    if not c or type(v) ~= "table" then return false end
    ComponentSetValue2(c, "value_string", encode(v))
    if v.lastDmgFrame ~= nil then
        ComponentSetValue2(c, "value_int", math.floor(v.lastDmgFrame))
    end
    return true
end

function V.init(mechId, snap)
    snap = snap or {}
    local v = {
        armor = tonumber(snap.armor) or tonumber(snap.maxArmor) or 600,
        maxArmor = math.max(1, tonumber(snap.maxArmor) or 600),
        shield = tonumber(snap.shield) or tonumber(snap.maxShield) or 0,
        maxShield = math.max(0, tonumber(snap.maxShield) or 0),
        doomed = snap.doomed == true,
        doomedTimer = tonumber(snap.doomedTimer) or 0,
        lastHitFrame = tonumber(snap.lastHitFrame) or -999,
        coreCharge = tonumber(snap.coreCharge) or 0,
        pilotId = tonumber(snap.pilotId) or 0,
        mitMult = tonumber(snap.mitMult) or 1.0,
        reactiveStored = tonumber(snap.reactiveStored) or 0,
        lastDmgFrame = -1,
    }
    V.write(mechId, v)
    return v
end

function V.setPilot(mechId, pilotId)
    local v = V.read(mechId)
    if not v then return false end
    v.pilotId = alive(pilotId) and pilotId or 0
    return V.write(mechId, v)
end

function V.setMitigation(mechId, mitMult, resetReactive)
    local v = V.read(mechId)
    if not v then return false end
    local target = clamp(tonumber(mitMult) or 1.0, 0.1, 1.0)
    if v.mitMult == target and not resetReactive then return true end
    v.mitMult = target
    if resetReactive then v.reactiveStored = 0 end
    return V.write(mechId, v)
end

function V.popReactiveStored(mechId)
    local v = V.read(mechId)
    if not v then return 0 end
    local stored = v.reactiveStored or 0
    if stored > 0 then
        v.reactiveStored = 0
        V.write(mechId, v)
    end
    return stored
end

function V.addCoreCharge(mechId, delta)
    if not delta or delta == 0 then return false end
    local v = V.read(mechId)
    if not v then return false end
    local nextVal = clamp((v.coreCharge or 0) + delta, 0, 100)
    if nextVal == v.coreCharge then return true end
    v.coreCharge = nextVal
    return V.write(mechId, v)
end

-- Atomically applies engine damage (1.0 = 25 display armor/shield) to Mech Shield -> Armor -> Doomed.
-- sourceKind = "chassis" | "pilot_splash":
--   Same-frame AoE splashes hitting the seated pilot after chassis already absorbed the hit are deduplicated!
function V.applyDamage(mechId, engineDamage, sourceKind)
    if not alive(mechId) then return false end
    if type(engineDamage) ~= "number" or engineDamage <= 0 then return true end
    local v = V.read(mechId)
    if not v then return false end

    local frame = nowFrame()
    if sourceKind == "pilot_splash" and v.lastDmgFrame == frame then
        return true, v
    end

    local rawDmg = engineDamage * 25
    local mit = clamp(v.mitMult or 1.0, 0.1, 1.0)
    local dmg = rawDmg * mit
    if mit <= 0.45 then
        v.reactiveStored = math.min(1200, (v.reactiveStored or 0) + rawDmg)
    end
    v.lastHitFrame = frame
    v.lastDmgFrame = frame

    local mx, my = 0, 0
    if EntityGetTransform then mx, my = EntityGetTransform(mechId) end

    -- 1. Absorb into Mech Shield first
    local spill = dmg
    if v.shield > 0 then
        local before = v.shield
        local absorbed = math.min(v.shield, spill)
        v.shield = math.max(0, v.shield - absorbed)
        spill = spill - absorbed
        if v.pilotId and v.pilotId > 0 and alive(v.pilotId) then
            local shfb = NHShieldFeedback or (dofile_once and dofile_once("mods/noita_hideout/files/shield_feedback.lua"))
            if shfb and shfb.emit then
                local evKind = v.shield <= 0 and "full_break" or "hit"
                shfb.emit(v.pilotId, evKind, {
                    before = before * 1000,
                    after = v.shield * 1000,
                    maxCharge = math.max(1, v.maxShield * 1000),
                    spill = spill,
                })
            end
        end
    end

    -- 2. Overflow hits Mech Armor and builds Core Charge
    if spill > 0 then
        v.armor = math.max(0, v.armor - spill)
        v.coreCharge = clamp(v.coreCharge + spill * 0.015, 0, 100)
        if GameScreenshake then GameScreenshake(math.min(12, 3 + spill * 0.03), mx, my) end
        if GamePlaySound then GamePlaySound("data/audio/Desktop/materials.bank", "collision/metalhollow", mx, my) end
    end

    -- 3. Doomed warning vs follow-up hit accelerating destruction timer
    if v.armor <= 0 then
        if not v.doomed then
            v.doomed = true
            v.doomedTimer = V.DOOMED_DURATION_FRAMES
            if v.pilotId and v.pilotId > 0 and GamePrintImportant then
                if isZh() then GamePrintImportant("警告: 机体濒毁!", "立即按 E 紧急弹射保全部件!")
                else GamePrintImportant("WARNING: MECH DOOMED!", "Press E now to emergency-eject and save parts!") end
            end
        else
            v.doomedTimer = math.max(0, v.doomedTimer - math.max(25, math.floor(spill * 0.4)))
        end
    end

    V.write(mechId, v)
    return true, v
end

-- Regenerates Mech Shield after out-of-combat delay and returns the up-to-date vitals table.
function V.tick(mechId, shieldRegenPerSec, delayFrames)
    local v = V.read(mechId)
    if not v then return nil end
    local frame = nowFrame()
    local changed = false

    if v.doomed then
        v.doomedTimer = math.max(0, v.doomedTimer - 1)
        changed = true
    elseif v.shield < v.maxShield and (frame - v.lastHitFrame) >= (delayFrames or V.SHIELD_REGEN_DELAY_FRAMES) then
        v.shield = math.min(v.maxShield, v.shield + (shieldRegenPerSec or 26) / 60)
        changed = true
    end

    if changed then V.write(mechId, v) end
    return v
end

NHMechVitals = V
return V
