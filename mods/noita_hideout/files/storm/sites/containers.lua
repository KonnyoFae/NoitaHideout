-- Storm Supply Containers & Modular Outdoor Structure Registry (Phase 3 / Q4, Q9, Q10):
--   - During Storm Core (phase == 4, 3 min), spawns 1 container every 60s (max 3/storm) in the
--     player's current biome and directly adjacent valid biomes.
--   - Two-stage streaming placement: registers pending coordinates immediately (triggering an 18s
--     free Data Link pulse), materializing the indestructible closed entity once its chunk streams in.
--   - Unopened containers expire cleanly after 1 full storm cycle (20 min = 72,000 frames).
--   - Pressing E starts an auto-countdown unlock (30-60s, player free to kite) that attracts alive
--     nearby vanilla enemies within 450px (no fake spawns).
--   - Unlock completion stamps an open walkthrough steel bay via LoadPixelScene (both sides open,
--     permanent part of the map) and spawns 2-3 theme-matched DMZ searchable containers inside!
--   - Modular structure registry (`M.registerStructure`) allows future outdoor structures to plug in.
local M = {
    structures = {},
    order = {},
    width = 84,
    height = 40,
    expiryFrames = 72000, -- 20 min = 1 full storm cycle
    tauntRadius = 450,
}

local root = "mods/noita_hideout/files/storm/sites/"
local lootRoot = "mods/noita_hideout/files/loot_containers/"
local locations = dofile(root .. "locations.lua")
local prefix = "cycle_storm.sites.container_"
local pendingFails = {}

function M.registerStructure(id, def)
    def.id = id
    M.structures[id] = def
    M.order[#M.order + 1] = id
end

M.registerStructure("industrial", {
    zh = "工业建材集装箱", en = "Industrial container", shortZh = "建材箱", shortEn = "Ind.Box",
    unlockSeconds = 30, weight = 32, airdropWeight = 16, boost = 0,
    color = { 0.94, 0.56, 0.24 },
    interiors = { "toolbox", "toolbox", "chem_crate" },
})
M.registerStructure("military", {
    zh = "战术军械集装箱", en = "Military container", shortZh = "军械箱", shortEn = "Mil.Box",
    unlockSeconds = 45, weight = 24, airdropWeight = 30, boost = 0,
    color = { 0.54, 0.78, 0.44 },
    interiors = { "mil_safe", "elec_cabinet", "toolbox" },
})
M.registerStructure("medical", {
    zh = "医疗冷链集装箱", en = "Medical container", shortZh = "医疗箱", shortEn = "Med.Box",
    unlockSeconds = 35, weight = 22, airdropWeight = 20, boost = 0,
    color = { 0.42, 0.88, 0.96 },
    interiors = { "med_case", "med_case", "chem_crate" },
})
M.registerStructure("arcane", {
    zh = "奥术科研集装箱", en = "Arcane container", shortZh = "奥术箱", shortEn = "Arc.Box",
    unlockSeconds = 50, weight = 14, airdropWeight = 22, boost = 1,
    color = { 0.74, 0.48, 1.00 },
    interiors = { "elec_cabinet", "mil_safe" },
})
M.registerStructure("classified", {
    zh = "绝密装甲集装箱", en = "Classified container", shortZh = "绝密箱", shortEn = "Top.Box",
    unlockSeconds = 60, weight = 8, airdropWeight = 12, boost = 1,
    color = { 1.00, 0.34, 0.34 },
    interiors = { "mil_safe", "mil_safe", "elec_cabinet" },
})

local forbiddenBiomes = {
    [""] = true,
    ["_EMPTY_"] = true,
    ["$biome_holymountain"] = true,
    ["$biome_boss_arena"] = true,
    ["$biome_boss_victoryroom"] = true,
    ["$biome_watchtower"] = true,
    ["$biome_orbroom"] = true,
    ["$biome_barren"] = true,
    ["$biome_scale"] = true,
}

function M.isValidBiome(name)
    if type(name) ~= "string" or name == "" then return false end
    if forbiddenBiomes[name] then return false end
    if name:find("holymountain", 1, true) or name:find("boss_arena", 1, true) or name:find("victoryroom", 1, true) then
        return false
    end
    return true
end

function M.pickVariant(seed, y, isAirdrop)
    local total = 0
    local weights = {}
    local deep = (y or 0) > 4000
    for i, id in ipairs(M.order) do
        local def = M.structures[id]
        local w = isAirdrop and def.airdropWeight or def.weight
        if not isAirdrop and deep and id == "classified" then w = w * 3 end
        weights[i] = w
        total = total + w
    end
    local r = (math.abs(math.floor(seed or 1)) * 48271) % math.max(1, total) + 1
    local acc = 0
    for i, id in ipairs(M.order) do
        acc = acc + weights[i]
        if r <= acc then return id end
    end
    return M.order[1]
end

local function isFarFromOtherContainers(x, y, ignoreId)
    local ok = true
    locations.eachContainer(function(rec)
        if rec.id ~= ignoreId and rec.state ~= "open" then
            if (rec.x - x)^2 + (rec.y - y)^2 < 260 * 260 then ok = false end
        end
    end)
    return ok
end

-- Selects a target coordinate in the player's current biome or one of the 8 directly adjacent 512px biome cells.
function M.pickSpawnTarget(px, py, frame)
    if not BiomeMapGetName then return nil end
    local candidates = {}
    local offsets = {
        { 0, 0 },
        { -512, 0 }, { 512, 0 }, { 0, -512 }, { 0, 512 },
        { -512, -512 }, { 512, -512 }, { -512, 512 }, { 512, 512 },
    }
    for i, off in ipairs(offsets) do
        local tx = math.floor(px + off[1])
        local ty = math.floor(py + off[2])
        local bname = BiomeMapGetName(tx, ty)
        if M.isValidBiome(bname) and isFarFromOtherContainers(tx, ty) then
            -- Small deterministic jitter inside the 512px biome cell so containers spread organically
            local jx = ProceduralRandomi and ProceduralRandomi(frame + i * 31, tx, -140, 140) or ((i * 53) % 280 - 140)
            local jy = ProceduralRandomi and ProceduralRandomi(frame + i * 71, ty, -90, 90) or ((i * 37) % 180 - 90)
            local cx, cy = tx + jx, ty + jy
            -- Keep same biome after jitter; if chunk is already loaded, snap straight to a real open cavern floor!
            local sx, sy = (BiomeMapGetName(cx, cy) == bname) and cx or tx, (BiomeMapGetName(cx, cy) == bname) and cy or ty
            local validCandidate = true
            local fx, fy
            if DoesWorldExistAt and DoesWorldExistAt(sx - 48, sy - 48, sx + 48, sy + 64) then
                fx, fy = M.probeFloor(sx, sy, false)
                if not fx then fx, fy = M.probeFloor(sx, sy, true) end
                if fx then
                    sx, sy = fx, fy
                else
                    -- Loaded chunk around this coordinate is solid rock with no cavern: skip!
                    validCandidate = false
                end
            end
            if validCandidate then
                candidates[#candidates + 1] = { x = sx, y = sy, biome = bname, resolved = fx ~= nil }
            end
        end
    end
    if #candidates == 0 then return nil end
    local idx = ProceduralRandomi and ProceduralRandomi(frame, math.floor(px) + math.floor(py), 1, #candidates)
        or ((math.abs(frame + math.floor(px)) % #candidates) + 1)
    return candidates[idx]
end

-- Helper: checks if an 84x40 container can cleanly rest on `ground` at `cx` with real open cavern headroom.
local function checkFloorSpot(cx, ground, lenient)
    ground = math.floor(ground)
    if BiomeMapGetName and not M.isValidBiome(BiomeMapGetName(cx, ground - 16)) then
        return false
    end
    local cols = lenient and { -22, 0, 22 } or { -30, 0, 30 }
    local topClear = lenient and 28 or 34
    for _, ox in ipairs(cols) do
        if RaytraceSurfaces(cx + ox, ground - topClear, cx + ox, ground - 6) then
            return false
        end
    end
    -- Also reject narrow slits by verifying horizontal clearance across the middle of the 84x40 box
    local halfSpan = lenient and 22 or 30
    if RaytraceSurfaces(cx - halfSpan, ground - 18, cx + halfSpan, ground - 18) then
        return false
    end
    local leftHit, _, lg = RaytracePlatforms(cx - 28, ground - 20, cx - 28, ground + 20)
    local rightHit, _, rg = RaytracePlatforms(cx + 28, ground - 20, cx + 28, ground + 20)
    if lenient then
        local leftOk = leftHit and math.abs(lg - ground) <= 20
        local rightOk = rightHit and math.abs(rg - ground) <= 20
        if not (leftOk or rightOk) then return false end
    else
        if not (leftHit and rightHit and math.abs(lg - ground) <= 16 and math.abs(rg - ground) <= 16) then
            return false
        end
    end
    if locations.shipOverlaps(cx - 50, ground - 46, cx + 50, ground + 6) then
        return false
    end
    for _, tag in ipairs({ "nh_home_terminal", "nh_landmark_terminal", "nh_supply_container" }) do
        if #(EntityGetInRadiusWithTag(cx, ground - 16, 68, tag) or {}) > 0 then
            return false
        end
    end
    return true
end

-- Probes loaded terrain near (x, y) for a genuine open cavern floor where an 84x40 container
-- sits visibly in open air (NEVER starts floor rays inside solid rock!).
local probeOffsetsNormal = {
    {0,0}, {48,0}, {-48,0}, {0,-48}, {0,48},
    {48,-48}, {-48,-48}, {48,48}, {-48,48},
    {96,0}, {-96,0}, {0,-96}, {0,96},
    {96,-48}, {-96,-48}, {96,48}, {-96,48},
    {144,0}, {-144,0}, {96,-96}, {-96,-96}, {96,96}, {-96,96},
    {144,-48}, {-144,-48}, {144,48}, {-144,48},
    {192,0}, {-192,0}, {0,-144}, {0,144},
    {192,-48}, {-192,-48}, {192,48}, {-192,48},
}
local probeOffsetsLenient = {
    {0,0}, {24,0}, {-24,0}, {0,-24}, {0,24},
    {48,0}, {-48,0}, {0,-48}, {0,48},
    {48,-48}, {-48,-48}, {48,48}, {-48,48},
    {96,0}, {-96,0}, {0,-96}, {0,96},
    {96,-48}, {-96,-48}, {96,48}, {-96,48},
    {144,0}, {-144,0}, {192,0}, {-192,0}, {0,-144}, {0,144},
}
local airProbes = { 0, -24, 24, -48, 48 }

function M.probeFloor(x, y, lenient)
    if not DoesWorldExistAt or not RaytracePlatforms then return nil end
    local tryOffsets = lenient and probeOffsetsLenient or probeOffsetsNormal
    for _, off in ipairs(tryOffsets) do
        local cx = math.floor(x + off[1])
        local cy = math.floor(y + off[2])
        if DoesWorldExistAt(cx - 48, cy - 64, cx + 48, cy + 96) then
            local lastGround
            for _, aOff in ipairs(airProbes) do
                local airY = cy + aOff
                -- Confirm `airY` is truly open air BEFORE casting downward for floor!
                if not RaytraceSurfaces(cx - 2, airY - 2, cx + 2, airY + 2) then
                    local hit, _, ground = RaytracePlatforms(cx, airY, cx, airY + 96)
                    if hit and ground and ground > airY then
                        ground = math.floor(ground)
                        if ground ~= lastGround then
                            lastGround = ground
                            if checkFloorSpot(cx, ground, lenient) then
                                return cx, ground
                            end
                        end
                    end
                end
            end
        end
    end
    return nil
end

local function findContainerEntity(id)
    for _, e in ipairs(EntityGetWithTag("nh_supply_container") or {}) do
        if EntityGetIsAlive(e) then
            local meta = EntityGetFirstComponentIncludingDisabled(e, "VariableStorageComponent", "nh_sc_meta")
            if meta and ComponentGetValue2(meta, "value_string") == id then return e, meta end
        end
    end
end

local function spawnClosedEntity(rec)
    local xml = root .. "supply_container_" .. rec.variant .. ".xml"
    local e = EntityLoad(xml, rec.x, rec.y)
    if not e or e == 0 then return nil end
    local meta = EntityGetFirstComponentIncludingDisabled(e, "VariableStorageComponent", "nh_sc_meta")
    if meta then
        ComponentSetValue2(meta, "name", rec.variant)
        ComponentSetValue2(meta, "value_string", rec.id)
        ComponentSetValue2(meta, "value_int", rec.state == "unlocking" and (rec.unlockEnd or 0) or 0)
    end
    if rec.state == "unlocking" then
        local interact = EntityGetFirstComponentIncludingDisabled(e, "InteractableComponent")
        if interact then EntityRemoveComponent(e, interact) end
    end
    return e
end

-- Attracts alive nearby vanilla enemies within 450px (through walls) toward the unlocking container / player.
-- Does NOT spawn any artificial enemies!
function M.attractVanillaEnemies(cx, cy, containerEntity)
    if not EntityGetInRadiusWithTag then return 0 end
    local players = EntityGetWithTag("player_unit") or {}
    local target = players[1] or containerEntity
    if not target or not EntityGetIsAlive(target) then return 0 end
    local count = 0
    for _, enemy in ipairs(EntityGetInRadiusWithTag(cx, cy - 18, M.tauntRadius, "enemy") or {}) do
        if EntityGetIsAlive(enemy) and not EntityHasTag(enemy, "nh_reinforcement")
            and not EntityHasTag(enemy, "nh_companion") and not EntityHasTag(enemy, "player_unit") then
            local dm = EntityGetFirstComponentIncludingDisabled(enemy, "DamageModelComponent")
            local aliveHp = not dm or (tonumber(ComponentGetValue2(dm, "hp")) or 0) > 0
            local ai = aliveHp and EntityGetFirstComponent(enemy, "AnimalAIComponent")
            local charmed = GameGetGameEffectCount and GameGetGameEffectCount(enemy, "CHARM") > 0 or false
            if ai and not charmed then
                ComponentSetValue2(ai, "mGreatestPrey", target)
                ComponentSetValue2(ai, "mGreatestThreat", target)
                ComponentSetValue2(ai, "mHasFoundPrey", true)
                -- Nudge aggro / home range slightly so distant vanilla mobs actively converge on the container
                if ComponentSetValue2 then
                    ComponentSetValue2(ai, "sense_creatures_through_walls", true)
                end
                count = count + 1
            end
        end
    end
    return count
end

-- Starts Stage B (auto-countdown unlock) when the player presses E on a closed Supply Container.
function M.startUnlock(player, entity)
    if not player or not EntityHasTag(player, "player_unit") then return false end
    if not entity or not EntityGetIsAlive(entity) then return false end
    local meta = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_sc_meta")
    if not meta then return false end
    local id = ComponentGetValue2(meta, "value_string")
    local rec = id and locations.getContainer(id)
    if not rec or rec.state ~= "closed" then return false end
    local def = M.structures[rec.variant]
    if not def then return false end

    local frame = GameGetFrameNum()
    local unlockEnd = frame + def.unlockSeconds * 60
    rec.state = "unlocking"
    rec.unlockEnd = unlockEnd
    locations.setContainer(id, rec)
    ComponentSetValue2(meta, "value_int", unlockEnd)
    local interact = EntityGetFirstComponentIncludingDisabled(entity, "InteractableComponent")
    if interact then EntityRemoveComponent(entity, interact) end
    if GamePlaySound then
        GamePlaySound("data/audio/Desktop/misc.bank", "game_effect/on_fire/create", rec.x, rec.y - 18)
    end
    local locale = GameTextGet and GameTextGet("$nh_hideout_locale")
    local zh = locale == "zh" or (GameTextGet and (GameTextGet("$current_language") == "简体中文" or GameTextGet("$current_language") == "完全汉化"))
    if GamePrint then
        if zh then
            GamePrint(("%s 已启动解锁（%d 秒），警戒周边被吸引的敌军！"):format(def.zh, def.unlockSeconds))
        else
            GamePrint(("%s unlocking (%ds) - defend against incoming enemies!"):format(def.en, def.unlockSeconds))
        end
    end
    M.attractVanillaEnemies(rec.x, rec.y, entity)
    return true, unlockEnd
end

-- Completes Stage C: removes closed entity, permanently stamps open steel bay via LoadPixelScene
-- (both left & right sides open!), and spawns 2-3 theme-matched DMZ searchable containers on the deck.
function M.finishUnlock(rec, entity)
    local def = M.structures[rec.variant]
    if not def then return false end
    if entity and EntityGetIsAlive(entity) then EntityKill(entity) end

    local left = math.floor(rec.x - M.width / 2)
    local top = math.floor(rec.y - M.height)
    local matPng = root .. "container_open_materials.png"
    local visPng = root .. "container_open_" .. rec.variant .. "_visual.png"
    local bgPng = root .. "container_open_" .. rec.variant .. "_bg.png"
    if LoadPixelScene then
        LoadPixelScene(matPng, visPng, left, top, bgPng, true, false, {}, 50, true)
    end
    if EntityLoad then
        EntityLoad("mods/noita_hideout/files/pod_open_fx.xml", rec.x, rec.y - 16)
    end
    if GamePlaySound then
        GamePlaySound("data/audio/Desktop/explosions.bank", "explosions/tnt", rec.x, rec.y - 16)
    end

    -- Spawn 2-3 DMZ Loot Containers neatly on the open bay's steel floor (y = rec.y - 4)
    local interiors = def.interiors
    local xs = #interiors == 2 and { -18, 18 } or { -26, 0, 26 }
    local spawned = {}
    for i, lootKind in ipairs(interiors) do
        local lx = rec.x + (xs[i] or 0)
        local ly = rec.y - 4
        local box = EntityLoad(lootRoot .. lootKind .. ".xml", lx, ly)
        if box and box ~= 0 then
            local meta = EntityGetFirstComponentIncludingDisabled(box, "VariableStorageComponent", "nh_container_meta")
            if meta then
                ComponentSetValue2(meta, "name", lootKind)
                ComponentSetValue2(meta, "value_string", "sc_" .. rec.id .. "_" .. i)
                ComponentSetValue2(meta, "value_int", def.boost or 0)
            end
            spawned[#spawned + 1] = box
        end
    end

    -- Now permanently part of map terrain; clear from unopened radar/expiry registry!
    locations.setContainer(rec.id, nil)
    local locale = GameTextGet and GameTextGet("$nh_hideout_locale")
    local zh = locale == "zh" or (GameTextGet and (GameTextGet("$current_language") == "简体中文" or GameTextGet("$current_language") == "完全汉化"))
    if GamePrintImportant then
        if zh then
            GamePrintImportant(def.zh .. " 已开启", "两侧舱门已展开，靠近货箱按 Tab 搜刮！")
        else
            GamePrintImportant(def.en .. " opened", "Both doors open - approach crates and press Tab to loot!")
        end
    end
    return true, spawned
end

-- Intel Lv3 Airdrop: drops a random closed Supply Container near the player/beacon target!
function M.airdropAt(player, x, y, frame)
    frame = frame or (GameGetFrameNum and GameGetFrameNum() or 0)
    local fx, fy = M.probeFloor(x, y, true)
    if not fx then
        -- Fallback right beside caller if cave floor is slightly tight
        local px, py = EntityGetTransform(player)
        fx, fy = M.probeFloor(px, py, true)
    end
    if not fx then return false, "No clear supply landing site." end
    local variant = M.pickVariant(frame + math.floor(fx) * 17 + math.floor(fy) * 31, fy, true)
    local def = M.structures[variant]
    local biome = BiomeMapGetName and BiomeMapGetName(fx, fy) or ""
    local id = string.format("drop_%d_%d_%d", frame, fx, fy)
    local rec = {
        id = id,
        x = fx,
        y = fy,
        variant = variant,
        state = "closed",
        expires = frame + M.expiryFrames,
        unlockEnd = 0,
        biome = biome,
    }
    local entity = spawnClosedEntity(rec)
    if not entity then return false, "No clear supply landing site." end
    locations.setContainer(id, rec)
    if EntityLoad then
        EntityLoad("mods/noita_hideout/files/pod_open_fx.xml", fx, fy - 12)
    end
    return true, def, rec, entity
end

-- Called every frame by storm/runtime.lua; handles 1/min storm spawns, streaming materialization,
-- unlocking enemy attraction & completion, and 1-storm-cycle expiry cleanup.
function M.service(phase, elapsed, age, hasDataLink)
    local frame = GameGetFrameNum()

    -- 1) Storm Core (phase == 4, 3 min): spawn 1 container every 60s (5s, 65s, 125s -> 3 max per storm)
    if phase == 4 and elapsed then
        local round = tostring(frame - (age or 0))
        if GlobalsGetValue(prefix .. "round", "") ~= round then
            GlobalsSetValue(prefix .. "round", round)
            GlobalsSetValue(prefix .. "spawned", "0")
        end
        local spawned = tonumber(GlobalsGetValue(prefix .. "spawned", "0")) or 0
        local targetCount = 0
        if elapsed >= 5 * 60 then targetCount = 1 end
        if elapsed >= 65 * 60 then targetCount = 2 end
        if elapsed >= 125 * 60 then targetCount = 3 end
        if spawned < targetCount then
            local player = (EntityGetWithTag("player_unit") or {})[1]
            if player then
                local px, py = EntityGetTransform(player)
                local target = M.pickSpawnTarget(px, py, frame + spawned * 97)
                if target then
                    local variant = M.pickVariant(frame + target.x * 13 + target.y * 29 + spawned * 73, target.y, false)
                    local def = M.structures[variant]
                    local id = string.format("sc_%s_%d", round, spawned + 1)
                    local rec = {
                        id = id,
                        x = target.x,
                        y = target.y,
                        variant = variant,
                        state = "pending",
                        expires = frame + M.expiryFrames,
                        unlockEnd = 0,
                        biome = target.biome,
                    }
                    -- Materialize immediately if target chunk is already loaded
                    local fx, fy = target.resolved and target.x or nil, target.resolved and target.y or nil
                    if not fx then
                        fx, fy = M.probeFloor(rec.x, rec.y, false)
                        if not fx then fx, fy = M.probeFloor(rec.x, rec.y, true) end
                    end
                    if fx then
                        rec.x, rec.y, rec.state = fx, fy, "closed"
                        spawnClosedEntity(rec)
                    end
                    locations.setContainer(id, rec)
                    GlobalsSetValue(prefix .. "spawned", tostring(spawned + 1))
                    if hasDataLink then
                        locations.pulse(frame, locations.pulseFrames)
                    end
                    local locale = GameTextGet and GameTextGet("$nh_hideout_locale")
                    local zh = locale == "zh" or (GameTextGet and (GameTextGet("$current_language") == "简体中文" or GameTextGet("$current_language") == "完全汉化"))
                    local bLabel = GameTextGetTranslatedOrNot and GameTextGetTranslatedOrNot(target.biome) or target.biome
                    if GamePrint then
                        if zh then
                            GamePrint(("风暴物资：%s 已投放于 [%s]%s"):format(def.zh, bLabel, hasDataLink and "（数据链已脉冲定位 18s）" or ""))
                        else
                            GamePrint(("Storm supply: %s landed in [%s]%s"):format(def.en, bLabel, hasDataLink and " (Data Link 18s pulse)" or ""))
                        end
                    end
                else
                    -- Still advance slot count if completely outside valid biomes so we don't spin every frame
                    GlobalsSetValue(prefix .. "spawned", tostring(spawned + 1))
                end
            end
        end
    end

    -- 2) Every 15 frames: stream in pending containers, tick unlocking containers, clean expired unopened ones
    if frame % 15 ~= 0 then return end
    local toProcess = {}
    locations.eachContainer(function(rec) toProcess[#toProcess + 1] = rec end)
    for _, rec in ipairs(toProcess) do
        if rec.state == "pending" then
            if frame >= rec.expires then
                pendingFails[rec.id] = nil
                locations.setContainer(rec.id, nil)
            elseif DoesWorldExistAt and DoesWorldExistAt(rec.x - 64, rec.y - 64, rec.x + 64, rec.y + 64) then
                local fx, fy = M.probeFloor(rec.x, rec.y, false)
                if not fx then fx, fy = M.probeFloor(rec.x, rec.y, true) end
                if fx then
                    rec.x, rec.y, rec.state = fx, fy, "closed"
                    if spawnClosedEntity(rec) then
                        pendingFails[rec.id] = nil
                        locations.setContainer(rec.id, rec)
                    end
                else
                    -- The loaded region around this unloaded target turned out to be solid rock!
                    -- After 4 retries (~1s), auto-relocate to a real open cavern near the player
                    -- (or cleanly drop the unreachable record) so zero ghost radar markers remain!
                    local fails = (pendingFails[rec.id] or 0) + 1
                    pendingFails[rec.id] = fails
                    if fails >= 4 then
                        pendingFails[rec.id] = nil
                        local relocated = false
                        local player = (EntityGetWithTag("player_unit") or {})[1]
                        if player then
                            local px, py = EntityGetTransform(player)
                            for _, rel in ipairs({ {240, 0}, {-240, 0}, {0, 180}, {0, -180}, {240, 160}, {-240, 160}, {160, 0}, {-160, 0} }) do
                                local rx, ry = M.probeFloor(px + rel[1], py + rel[2], true)
                                if rx and isFarFromOtherContainers(rx, ry, rec.id) then
                                    rec.x, rec.y, rec.state = rx, ry, "closed"
                                    if BiomeMapGetName then rec.biome = BiomeMapGetName(rx, ry - 16) or rec.biome end
                                    if spawnClosedEntity(rec) then
                                        locations.setContainer(rec.id, rec)
                                        relocated = true
                                        break
                                    end
                                end
                            end
                        end
                        if not relocated then
                            locations.setContainer(rec.id, nil)
                        end
                    end
                end
            end
        elseif rec.state == "closed" then
            if frame >= rec.expires then
                local e = findContainerEntity(rec.id)
                if e then EntityKill(e) end
                locations.setContainer(rec.id, nil)
            elseif DoesWorldExistAt and DoesWorldExistAt(rec.x - 16, rec.y - 16, rec.x + 16, rec.y + 16) then
                -- Ensure closed entity still exists if unloaded/reloaded
                if not findContainerEntity(rec.id) then
                    spawnClosedEntity(rec)
                end
            end
        elseif rec.state == "unlocking" then
            local e = findContainerEntity(rec.id)
            if frame >= (rec.unlockEnd or 0) then
                if DoesWorldExistAt and DoesWorldExistAt(rec.x - 48, rec.y - 44, rec.x + 48, rec.y + 10) then
                    M.finishUnlock(rec, e)
                end
            elseif frame % 30 == 0 then
                M.attractVanillaEnemies(rec.x, rec.y, e)
                if e then
                    local light = EntityGetFirstComponentIncludingDisabled(e, "LightComponent", "nh_sc_light")
                    if light then
                        local pulse = (frame % 60 == 0) and 110 or 64
                        ComponentSetValue2(light, "radius", pulse)
                    end
                end
            end
        end
    end
end

-- Progress helper for world_status_bar rendering in storm/hud.lua
function M.unlockProgress(entity, frame)
    if not entity or not EntityGetIsAlive(entity) then return false end
    local meta = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_sc_meta")
    if not meta then return false end
    local variant = ComponentGetValue2(meta, "name")
    local unlockEnd = tonumber(ComponentGetValue2(meta, "value_int")) or 0
    local def = M.structures[variant]
    if not def then return false end
    if unlockEnd <= 0 then
        return false, 0, def.unlockSeconds, def
    end
    local total = def.unlockSeconds * 60
    local left = math.max(0, unlockEnd - frame)
    local fill = math.max(0, math.min(1, 1 - left / total))
    return true, fill, math.ceil(left / 60), def
end

return M
