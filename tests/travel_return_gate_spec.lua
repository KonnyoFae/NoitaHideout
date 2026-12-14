-- Travel Return Gate & Transit Landing Regression Spec:
-- Simulates 2D solid/liquid terrain grids to verify that opening the return portal
-- (Hold G) and transiting to/from the Mothership cleanly handle:
--   1. Sloped natural hillsides (like Mines Entrance, +/-2..3px across 9px shoulder width).
--   2. Shallow surface liquids/powders (storm rainwater, blood, snow puddles 1..4px deep).
--   3. Low indoor ceilings (e.g., 22px headroom caves / Holy Mountain arches where y-32 hits roof).
--   4. Flooded / tight remote-terminal pockets (portal anchor fallback near living player + mustLeave).
--   5. Spilled puddle on the Mothership infirmary deck (never locks player out of own ship).
--   6. Safety invariants: solid rock walls and deep liquid/lava pools are STILL strictly rejected!

local globals, messages, gates = {}, {}, {}
local frame = 100
local keyDown = false
local playerX, playerY = 227, -85
local terminalX, terminalY = 251, -85
local terminalTag = "nh_home_terminal"
local worldLoaded = true

-- 2D terrain classifier: returns "air", "solid", or "liquid" at integer (x, y).
local terrainFn = function() return "air" end

function GlobalsGetValue(k, d) return globals[k] ~= nil and globals[k] or d end
function GlobalsSetValue(k, v) globals[k] = tostring(v) end
function GameGetFrameNum() return frame end
function GameTextGetTranslatedOrNot(k) return k end
function GamePrint(msg) messages[#messages + 1] = msg end
function ModSettingGet() return "10" end
function ModIsEnabled() return false end
function InputIsKeyDown(code) return code == 10 and keyDown end
function GameIsInventoryOpen() return false end
function DoesWorldExistAt() return worldLoaded end
function RemovePixelSceneBackgroundSprite() end
function LoadPixelScene() end
function BiomeMapGetName() return "_EMPTY_" end
function GetParallelWorldPosition() return 0 end

-- Discrete ray marcher matching Noita's RaytracePlatforms / RaytraceSurfaces / RaytraceSurfacesAndLiquiform.
local function march(x1, y1, x2, y2, hitTest)
    local dx, dy = x2 - x1, y2 - y1
    local steps = math.max(1, math.ceil(math.max(math.abs(dx), math.abs(dy))))
    for i = 0, steps do
        local t = i / steps
        local x = math.floor(x1 + dx * t + 0.5)
        local y = math.floor(y1 + dy * t + 0.5)
        if hitTest(terrainFn(x, y)) then
            return true, x, y
        end
    end
    return false, x2, y2
end

function RaytracePlatforms(x1, y1, x2, y2)
    return march(x1, y1, x2, y2, function(m) return m == "solid" end)
end
function RaytraceSurfaces(x1, y1, x2, y2)
    return march(x1, y1, x2, y2, function(m) return m == "solid" end)
end
function RaytraceSurfacesAndLiquiform(x1, y1, x2, y2)
    return march(x1, y1, x2, y2, function(m) return m == "solid" or m == "liquid" end)
end
function Raytrace(x1, y1, x2, y2)
    return RaytraceSurfaces(x1, y1, x2, y2)
end

local nextEnt = 500
local ents = {}
function EntityLoad(file, x, y)
    local id = nextEnt
    nextEnt = nextEnt + 1
    local tags = {}
    if tostring(file):find("gate.xml", 1, true) then
        tags.nh_travel_gate = true
        gates[#gates + 1] = { id = id, x = x, y = y }
    elseif tostring(file):find("console.xml", 1, true) then
        tags.nh_travel_console = true
    elseif tostring(file):find("transit_protection.xml", 1, true) then
        tags.nh_transit_protection = true
    end
    ents[id] = { id = id, file = file, x = x, y = y, alive = true, tags = tags, children = {} }
    return id
end
function EntityKill(id) if ents[id] then ents[id].alive = false end end
function EntityGetIsAlive(id) return id == 1 or id == 2 or (ents[id] and ents[id].alive) or false end
function EntityHasTag(id, tag)
    if id == 2 then return tag == terminalTag end
    return ents[id] and ents[id].tags[tag] == true or false
end
function EntityGetTransform(id)
    if id == 1 then return playerX, playerY end
    if id == 2 then return terminalX, terminalY end
    local e = ents[id]
    return e and e.x or 0, e and e.y or 0
end
function EntitySetTransform(id, x, y)
    if id == 1 then playerX, playerY = x, y
    elseif ents[id] then ents[id].x, ents[id].y = x, y end
end
function EntityGetFirstComponentIncludingDisabled() return nil end
function EntityAddChild() end
function EntityGetAllChildren() return {} end
function EntityGetWithTag(tag)
    local out = {}
    for id, e in pairs(ents) do
        if e.alive and e.tags[tag] then out[#out + 1] = id end
    end
    return out
end
function EntityGetInRadiusWithTag(x, y, r, tag)
    if tag == terminalTag then
        if (x - terminalX) ^ 2 + (y - terminalY) ^ 2 <= r * r then return { 2 } end
        return {}
    end
    local out = {}
    for id, e in pairs(ents) do
        if e.alive and e.tags[tag] and (e.x - x) ^ 2 + (e.y - y) ^ 2 <= r * r then
            out[#out + 1] = id
        end
    end
    return out
end

local rawDofile, loaded = dofile, {}
function dofile_once(p) if not loaded[p] then loaded[p] = rawDofile(p) or true end return loaded[p] end

local network = dofile("mods/noita_hideout/files/travel/network.lua")

local function resetScenario(px, py, tx, ty, tTag, fn)
    globals, messages, gates, ents = {}, {}, {}, {}
    frame = 100
    keyDown = false
    playerX, playerY = px, py
    terminalX, terminalY = tx, ty
    terminalTag = tTag or "nh_home_terminal"
    terrainFn = fn
    worldLoaded = true
    network.reset()
end

local function holdReturnKey()
    -- Release first so latch resets cleanly
    keyDown = false
    frame = frame + 1
    network.update(1, terminalX, terminalY, false)
    keyDown = true
    for _ = 1, 38 do
        frame = frame + 1
        network.update(1, terminalX, terminalY, false)
    end
    keyDown = false
end

local function hasMsg(target)
    for _, m in ipairs(messages) do if m == target then return true end end
    return false
end

-- ============================================================================
-- 1. Sloped Mines Entrance hillside (0.5px/px slope: previously rejected 100%!)
-- ============================================================================
do
    resetScenario(227, -85, 251, -85, "nh_home_terminal", function(x, y)
        local floorY = math.floor(-79 + (x - 227) * 0.45)
        return y >= floorY and "solid" or "air"
    end)
    holdReturnKey()
    assert(hasMsg("$nh_travel_gate_ready") and not hasMsg("$nh_travel_blocked"),
        "Return gate must open cleanly on sloped Mines Entrance terrain")
    assert(#gates == 1, "Expected 1 spawned return gate on sloped ground")
end

-- ============================================================================
-- 2. Storm Rainwater / Blood / Snow 3px surface puddle covering entire floor!
-- ============================================================================
do
    resetScenario(227, -85, 251, -85, "nh_home_terminal", function(_, y)
        if y >= -79 then return "solid" end
        if y >= -82 then return "liquid" end -- 3px rainwater puddle everywhere!
        return "air"
    end)
    holdReturnKey()
    assert(hasMsg("$nh_travel_gate_ready") and not hasMsg("$nh_travel_blocked"),
        "Return gate must tolerate shallow storm rainwater / blood puddles")
end

-- ============================================================================
-- 3. Low indoor cave / Holy Mountain arch (ceiling 22px above floor, y-32 inside roof!)
-- ============================================================================
do
    resetScenario(227, 100, 251, 100, "nh_remote_station", function(_, y)
        if y >= 106 or y <= 83 then return "solid" end -- 22px tall corridor (84..105 air)
        return "air"
    end)
    holdReturnKey()
    assert(hasMsg("$nh_travel_gate_ready") and not hasMsg("$nh_travel_blocked"),
        "Return gate must open cleanly inside low-ceiling rooms without raytracing into the roof")
    assert(gates[1].y >= 88 and gates[1].y <= 102, "Portal must sit inside corridor air, got y=" .. tostring(gates[1].y))
end

-- ============================================================================
-- 4. Flooded deep-water cave next to remote terminal -> safe portal anchor + mustLeave!
-- ============================================================================
do
    resetScenario(227, 100, 240, 100, "nh_remote_station", function(_, y)
        if y >= 112 then return "solid" end
        if y >= 95 then return "liquid" end -- 17px deep pool where player is wading!
        return "air"
    end)
    holdReturnKey()
    assert(hasMsg("$nh_travel_gate_ready") and not hasMsg("$nh_travel_blocked"),
        "Return gate must fall back to safe solid-free portal anchor when player stands in deep water")
end

-- ============================================================================
-- 5. Transit to Mothership infirmary with spilled puddle on cabin deck (never locks out!)
-- ============================================================================
do
    -- Cabin built already; infirmary is at (241, -26517), deck at y = -26508, spilled 6px puddle on deck!
    resetScenario(227, -85, 251, -85, "nh_home_terminal", function(x, y)
        if y < -26000 then
            if y >= -26508 then return "solid" end
            if y >= -26514 then return "liquid" end -- spilled liquid on infirmary deck!
            return "air"
        end
        return y >= -79 and "solid" or "air"
    end)
    globals["nh_travel.built"] = "3"
    -- Spawn console so ensureCabin passes cleanly
    EntityLoad("mods/noita_hideout/files/travel/console.xml", 292, -26425)
    globals["nh_travel.trip"] = "ship,241,-26517,227,-85,400"
    frame = frame + 1
    network.update(1, 251, -85, false)
    assert(globals["nh_travel.trip"] == "" and not hasMsg("$nh_travel_blocked"),
        "Inbound Mothership transit must never bounce back on spilled deck liquids")
    assert(playerX == 241 and playerY == -26514, "Player must stand on infirmary floor (-26508 - 6 = -26514)")
end

-- ============================================================================
-- 6. Safety invariant: Transit outbound into solid rock wall or deep lava pool MUST reject!
-- ============================================================================
do
    resetScenario(241, -26517, 251, -85, "nh_home_terminal", function(_, y)
        if y >= -79 then return "solid" end
        if y >= -95 then return "liquid" end -- 16px deep lethal lava/acid pool across entire arrival zone!
        return "air"
    end)
    globals["nh_travel.built"] = "3"
    globals["nh_travel.trip"] = "home,227,-85,241,-26517,400"
    frame = frame + 1
    network.update(1, 227, -85, false)
    assert(hasMsg("$nh_travel_blocked"), "Outbound transit into deep 16px submerged liquid pool MUST still abort safely!")
end

print("travel_return_gate_spec: OK")
