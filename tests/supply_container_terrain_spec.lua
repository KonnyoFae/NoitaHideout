-- Storm Supply Container 2D Terrain Materialization Regression Spec:
-- Verifies that containers NEVER get trapped as invisible ghost radar markers inside solid rock:
--   1. Low-ceiling underground caverns (where cy-26 would hit the roof) materialize cleanly.
--   2. Narrow rock slits (<60px wide) are strictly rejected (no half-buried sprites).
--   3. Pending targets whose streamed chunk is inside a rock pillar snap to the nearest real cavern.
--   4. Pending targets buried deep in 100% solid rock auto-relocate to a real cavern near the player.
--   5. Unreachable solid-rock pending targets with no valid relocation biome are cleanly purged
--      instead of lingering forever as dead pulse-radar markers.

local globals, entities, prints = {}, {}, {}
local frame = 100
local nextId = 500
local terrainFn = function() return "air" end
local biomeFn = function() return "$biome_coalmine" end
local loadedFn = function() return true end

function GlobalsGetValue(k, d) return globals[k] ~= nil and globals[k] or d end
function GlobalsSetValue(k, v) globals[k] = tostring(v) end
function GameGetFrameNum() return frame end
function GamePrint(m) prints[#prints + 1] = m end
function GameTextGet(k) return k end
function GameTextGetTranslatedOrNot(k) return k end
function BiomeMapGetName(x, y) return biomeFn(x, y) end
function DoesWorldExistAt(x1, y1, x2, y2) return loadedFn(x1, y1, x2, y2) end
function ProceduralRandomi(_, _, lo, hi) return lo end

local function march(x1, y1, x2, y2)
    local dx, dy = x2 - x1, y2 - y1
    local steps = math.max(1, math.ceil(math.max(math.abs(dx), math.abs(dy))))
    for i = 0, steps do
        local t = i / steps
        local x = math.floor(x1 + dx * t + 0.5)
        local y = math.floor(y1 + dy * t + 0.5)
        if terrainFn(x, y) == "solid" then return true, x, y end
    end
    return false, x2, y2
end
function RaytracePlatforms(x1, y1, x2, y2) return march(x1, y1, x2, y2) end
function RaytraceSurfaces(x1, y1, x2, y2) return march(x1, y1, x2, y2) end

local function parseTags(s)
    local t = {}
    for w in tostring(s or ""):gmatch("[^,%s]+") do t[w] = true end
    return t
end

function EntityLoad(file, x, y)
    local id = nextId
    nextId = nextId + 1
    local tags = {}
    local comps = {}
    if tostring(file):find("supply_container_", 1, true) then
        tags.nh_supply_container = true
        comps[#comps + 1] = { type = "VariableStorageComponent", tags = { nh_sc_meta = true }, vals = { name = "", value_string = "", value_int = 0 } }
        comps[#comps + 1] = { type = "InteractableComponent", tags = { nh_sc_interact = true }, vals = {} }
    end
    entities[id] = { id = id, file = file, x = x, y = y, alive = true, tags = tags, comps = comps }
    return id
end
function EntityKill(id) if entities[id] then entities[id].alive = false end end
function EntityGetIsAlive(id) return entities[id] ~= nil and entities[id].alive end
function EntityHasTag(id, tag) return entities[id] and entities[id].tags[tag] == true or false end
function EntityGetTransform(id) local e = entities[id]; return e.x, e.y end
function EntityGetWithTag(tag)
    local out = {}
    for id, e in pairs(entities) do
        if e.alive and e.tags[tag] then out[#out + 1] = id end
    end
    return out
end
function EntityGetInRadiusWithTag(x, y, r, tag)
    local out = {}
    for id, e in pairs(entities) do
        if e.alive and e.tags[tag] and (e.x - x) ^ 2 + (e.y - y) ^ 2 <= r * r then out[#out + 1] = id end
    end
    return out
end
function EntityGetFirstComponentIncludingDisabled(id, ctype, tag)
    local e = entities[id]
    if not e then return nil end
    for _, c in ipairs(e.comps) do
        if c.type == ctype and (not tag or c.tags[tag]) then return c end
    end
end
function ComponentGetValue2(c, k) return c and c.vals and c.vals[k] end
function ComponentSetValue2(c, k, v) if c then c.vals[k] = v end end

local root = "mods/noita_hideout/files/storm/sites/"
local locations = dofile(root .. "locations.lua")
local containers = dofile(root .. "containers.lua")

local function reset(px, py, tFn, bFn)
    globals, entities, prints = {}, {}, {}
    frame = 100
    terrainFn = tFn
    biomeFn = bFn or function() return "$biome_coalmine" end
    loadedFn = function() return true end
    local pid = nextId; nextId = nextId + 1
    entities[pid] = { id = pid, x = px, y = py, alive = true, tags = { player_unit = true }, comps = {} }
    return pid
end

-- ============================================================================
-- 1. Low-ceiling cave (roof at y=50, floor at y=95; cy=70 -> cy-26=44 inside roof!)
-- ============================================================================
do
    reset(500, 500, function(x, y)
        if y >= 50 and y < 95 and x >= 120 and x <= 280 then return "air" end
        return "solid"
    end)
    local fx, fy = containers.probeFloor(200, 70, false)
    assert(fx == 200 and fy == 95, "probeFloor must locate true cave floor without hitting ceiling rock, got " .. tostring(fx) .. "," .. tostring(fy))
end

-- ============================================================================
-- 2. Narrow 16px rock slit must be STRICTLY rejected (no half-buried containers!)
-- ============================================================================
do
    reset(500, 500, function(x, y)
        if y >= 40 and y < 100 and x >= 192 and x <= 208 then return "air" end -- only 16px wide!
        return "solid"
    end)
    assert(containers.probeFloor(200, 70, false) == nil, "Strict probeFloor must reject 16px narrow rock slit")
    assert(containers.probeFloor(200, 70, true) == nil, "Lenient probeFloor must also reject 16px narrow rock slit")
end

-- ============================================================================
-- 3. Pending target inside solid rock pillar snaps to adjacent real cavern (+144, +48)
-- ============================================================================
do
    reset(200, 200, function(x, y)
        -- Real open cavern centered at (344, 248): x in [290..410], y in [200..270]
        if x >= 290 and x <= 410 and y >= 200 and y < 270 then return "air" end
        return "solid"
    end)
    locations.setContainer("sc_pillar", {
        id = "sc_pillar", x = 200, y = 200, variant = "military", state = "pending",
        expires = 80000, unlockEnd = 0, biome = "$biome_coalmine",
    })
    frame = 120 -- divisible by 15
    containers.service(1, 0, 0, false)
    local rec = locations.getContainer("sc_pillar")
    assert(rec and rec.state == "closed" and rec.x >= 290 and rec.y == 270,
        "Pending container inside rock pillar must snap to nearby cavern and materialize as closed")
    assert(#EntityGetWithTag("nh_supply_container") == 1, "Materialized closed container entity must exist in world")
end

-- ============================================================================
-- 4. Pending target deep inside 100% solid rock wall auto-relocates to cavern near player!
-- ============================================================================
do
    -- Target is at (2000, 2000) surrounded completely by solid rock; player at (500, 500) near open cavern at (740, 500)!
    reset(500, 500, function(x, y)
        if x >= 680 and x <= 820 and y >= 460 and y < 530 then return "air" end
        return "solid"
    end)
    locations.setContainer("sc_solid_wall", {
        id = "sc_solid_wall", x = 2000, y = 2000, variant = "classified", state = "pending",
        expires = 80000, unlockEnd = 0, biome = "$biome_coalmine",
    })
    for step = 1, 4 do
        frame = 120 + step * 15
        containers.service(1, 0, 0, false)
    end
    local rec = locations.getContainer("sc_solid_wall")
    assert(rec and rec.state == "closed" and rec.x >= 680 and rec.x <= 820 and rec.y == 530,
        "Deep solid-rock pending container must auto-relocate to open cavern near player")
    assert(#EntityGetWithTag("nh_supply_container") == 1, "Relocated container entity must materialize cleanly")
end

-- ============================================================================
-- 5. Unreachable solid rock everywhere (no valid cavern) -> cleanly purged, ZERO ghost marker!
-- ============================================================================
do
    reset(500, 500, function() return "solid" end, function() return "$biome_holymountain" end)
    locations.setContainer("sc_ghost", {
        id = "sc_ghost", x = 2000, y = 2000, variant = "industrial", state = "pending",
        expires = 80000, unlockEnd = 0, biome = "$biome_coalmine",
    })
    for step = 1, 4 do
        frame = 120 + step * 15
        containers.service(1, 0, 0, false)
    end
    assert(locations.getContainer("sc_ghost") == nil, "Unreachable solid-rock ghost container must be cleanly purged after retries")
    assert(#locations.allActive(500, 500, frame) == 0, "Zero ghost markers should remain on radar")
end

print("supply_container_terrain_spec: OK")
