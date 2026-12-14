-- Unified Tactical Combat Feedback Engine:
--   1. Cross-VM Hitmarker (reticle X + verified vanilla audio with anti-clipping throttling)
--   2. Zero-polling enemy damage_received watcher (exact 1-shot kills, piercing, DoTs, bombardments)
--   3. Bottom-Right Killfeed (Tactical Mode weapons & Fire Support bombardments ONLY)
--   4. BF1 / Helldivers 2 style Center-Lower Kill Streak Skull Counter
local M = {}
local root = "mods/noita_hideout/files/"
local hookScript = root .. "combat_damage_hook.lua"

local G_HIT_SEQ      = "nh_fb_hit_seq"
local G_HIT_DATA     = "nh_fb_hit_data"
local G_SFX_FRAME    = "nh_fb_sfx_frame"
local G_HI_SFX_FRAME = "nh_fb_hi_sfx_frame"
local G_KILL_QUEUE   = "nh_fb_kill_queue"
local G_KILL_SEEN    = "nh_fb_kill_seen"

local tierPriority = {
    flesh        = 1,
    armor        = 2,
    shield       = 3,
    crit         = 4,
    shield_break = 5,
    kill         = 6,
}

local tierDuration = {
    flesh        = 10,
    armor        = 11,
    shield       = 12,
    crit         = 13,
    shield_break = 14,
    kill         = 18,
}

M.tierPriority = tierPriority
M.tierDuration = tierDuration

-- Verified vanilla Noita FMOD sound cues (decoded directly from Master Bank.strings.bank)
M.sounds = {
    flesh = {
        { "data/audio/Desktop/ui.bank",        "ui/item_move_over_new_slot" },
        { "data/audio/Desktop/materials.bank", "collision/meat" },
    },
    armor = {
        { "data/audio/Desktop/materials.bank", "collision/metalhollow" },
        { "data/audio/Desktop/ui.bank",        "ui/item_move_over_new_slot" },
    },
    shield = {
        { "data/audio/Desktop/projectiles.bank", "player_projectiles/shield/block" },
    },
    shield_break = {
        { "data/audio/Desktop/projectiles.bank", "player_projectiles/shield/deactivate" },
        { "data/audio/Desktop/materials.bank",   "materials/electric_spark" },
    },
    crit = {
        { "data/audio/Desktop/projectiles.bank", "player_projectiles/critical_hit/create" },
    },
    kill = {
        { "data/audio/Desktop/ui.bank",          "ui/item_move_success" },
        { "data/audio/Desktop/projectiles.bank", "player_projectiles/critical_hit/create" },
    },
}

local knownWeapons = {
    primary_ar        = { zh = "突击步枪",   en = "AR",           color = "38e8ff" },
    primary_smg       = { zh = "冲锋枪",     en = "SMG",          color = "38e8ff" },
    primary_sg        = { zh = "霰弹枪",     en = "SG",           color = "38e8ff" },
    primary_sr        = { zh = "狙击步枪",   en = "SR",           color = "38e8ff" },
    primary_lmg       = { zh = "轻机枪",     en = "LMG",          color = "38e8ff" },
    scatter_revolver  = { zh = "散弹左轮",   en = "Revolver",     color = "48e4ff" },
    marksman_rifle    = { zh = "精准步枪",   en = "Marksman",     color = "48e4ff" },
    hunting_bow       = { zh = "猎杀弓",     en = "Hunting Bow",  color = "50f0a0" },
    battle_staff      = { zh = "武装杖",     en = "Battle Staff", color = "50f0a0" },
    katana            = { zh = "太刀",       en = "Katana",       color = "50f0a0" },
    hf_blade          = { zh = "高频刃",     en = "HF Blade",     color = "50f0a0" },
    heavy_mg          = { zh = "重机枪",     en = "Heavy MG",     color = "ffaa38" },
    grenade_launcher  = { zh = "榴弹发射器", en = "Grenade Lnch", color = "ffaa38" },
    rocket_launcher   = { zh = "裂解火箭",   en = "Rocket",       color = "ffaa38" },
    homing_missile    = { zh = "导弹发射器", en = "Missile",      color = "ffaa38" },
    railgun           = { zh = "电磁轨道炮", en = "Railgun",      color = "ffaa38" },
    bfg               = { zh = "BFG",        en = "BFG",          color = "58ff84" },
    mini_nuke         = { zh = "微型核弹筒", en = "Mini-Nuke",    color = "ff7048" },
    mini_nuke_launcher= { zh = "微型核弹筒", en = "Mini-Nuke",    color = "ff7048" },
    shock_mine        = { zh = "电击地雷",   en = "Shock Mine",   color = "ffaa38" },
    sentry_turret     = { zh = "哨戒炮台",   en = "Sentry",       color = "ffaa38" },
    escort_drone      = { zh = "护航无人机", en = "Escort",       color = "ffaa38" },
    artillery         = { zh = "炮击支援",   en = "Artillery",    color = "ffae38" },
    cluster           = { zh = "集束轰炸",   en = "Cluster",      color = "ffae38" },
    airburst          = { zh = "空爆轰炸",   en = "Airburst",     color = "ffae38" },
    missile_barrage   = { zh = "末敏弹幕",   en = "SFW Barrage",  color = "ffae38" },
    orbital_laser     = { zh = "轨道激光",   en = "Orbital Laser",color = "ffcf58" },
    fission_nuke      = { zh = "裂解核弹",   en = "Fission Nuke", color = "58f5a8" },
    fusion_nuke       = { zh = "聚合核弹",   en = "Fusion Nuke",  color = "ff8844" },
    dust_nuke         = { zh = "尘云核弹",   en = "Dust Nuke",    color = "66f098" },
    incendiary        = { zh = "燃烧轰炸",   en = "Incendiary",   color = "ff7a38" },
    gas               = { zh = "毒气轰炸",   en = "Gas Strike",   color = "84e85c" },
    plasma            = { zh = "等离子轰炸", en = "Plasma Strike",color = "5cc8ff" },
}

local function alive(e)
    return e and e ~= 0 and (not EntityGetIsAlive or EntityGetIsAlive(e))
end

local function nowFrame()
    return GameGetFrameNum and GameGetFrameNum() or 0
end

local function sanitize(str)
    if type(str) ~= "string" then return "" end
    return (str:gsub("[|\r\n]", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function rgbToHex(col)
    if type(col) == "string" then return col:gsub("^#", "") end
    if type(col) == "table" and col[1] then
        local r = math.max(0, math.min(255, math.floor((col[1] or 1) * 255 + 0.5)))
        local g = math.max(0, math.min(255, math.floor((col[2] or 1) * 255 + 0.5)))
        local b = math.max(0, math.min(255, math.floor((col[3] or 1) * 255 + 0.5)))
        return string.format("%02x%02x%02x", r, g, b)
    end
    return "38e8ff"
end

function M.hexToRgb(hex)
    if type(hex) ~= "string" then return { 0.28, 0.90, 1.00 } end
    local h = hex:gsub("^#", "")
    if #h ~= 6 then return { 0.28, 0.90, 1.00 } end
    local r = tonumber(h:sub(1, 2), 16) or 72
    local g = tonumber(h:sub(3, 4), 16) or 230
    local b = tonumber(h:sub(5, 6), 16) or 255
    return { r / 255, g / 255, b / 255 }
end

function M.encodeSource(spec)
    if type(spec) == "string" then
        local d = knownWeapons[spec]
        if d then
            return table.concat({ sanitize(spec), sanitize(d.zh), sanitize(d.en), "", "", d.color }, "|")
        end
        return table.concat({ sanitize(spec), sanitize(spec), sanitize(spec), "", "", "38e8ff" }, "|")
    end
    if type(spec) ~= "table" then return nil end
    local kind = sanitize(spec.kind or "tactical")
    local base = knownWeapons[kind]
    local zh = sanitize(spec.zh or (base and base.zh) or kind)
    local en = sanitize(spec.en or (base and base.en) or kind)
    local tagZh = sanitize(spec.tagZh or "")
    local tagEn = sanitize(spec.tagEn or "")
    local hex = rgbToHex(spec.color or (base and base.color) or "38e8ff")
    return table.concat({ kind, zh, en, tagZh, tagEn, hex }, "|")
end

function M.decodeSource(raw)
    if type(raw) ~= "string" or raw == "" then return nil end
    local parts = {}
    local start = 1
    while true do
        local p = raw:find("|", start, true)
        if not p then
            parts[#parts + 1] = raw:sub(start)
            break
        end
        parts[#parts + 1] = raw:sub(start, p - 1)
        start = p + 1
    end
    if #parts < 3 then return nil end
    return {
        kind  = parts[1] or "tactical",
        zh    = parts[2] or parts[1] or "战术武器",
        en    = parts[3] or parts[1] or "Tactical",
        tagZh = parts[4] or "",
        tagEn = parts[5] or "",
        color = parts[6] or "38e8ff",
    }
end

function M.sourceForMessage(message)
    if type(message) ~= "string" or message == "" then return nil end
    if message == "BFG" then return M.encodeSource("bfg") end
    local strikeProj = message:match("^%$nh_hideout_strike_(.+)$")
    if strikeProj then
        if knownWeapons[strikeProj] then return M.encodeSource(strikeProj) end
        -- Match known bombardment prefix variants (e.g. artillery_barrage, nuke_fission, etc.)
        for k in pairs(knownWeapons) do
            if strikeProj:find(k, 1, true) then return M.encodeSource(k) end
        end
        return M.encodeSource({ kind = strikeProj, zh = "火力支援", en = "Fire Support", color = "ffae38" })
    end
    if message == "$nh_hideout_nuke_thermal" then
        return M.encodeSource({ kind = "nuke_thermal", zh = "核爆冲击", en = "Nuke Blast", color = "ff7840" })
    elseif message == "$nh_hideout_fission_contamination" then
        return M.encodeSource({ kind = "fission_zone", zh = "裂解污染", en = "Fission Zone", color = "58f5a8" })
    elseif message == "$nh_hideout_primary_ub_grenade" then
        return M.encodeSource({ kind = "ub_grenade", zh = "下挂榴弹", en = "UB Grenade", color = "ffbc42" })
    elseif message == "$nh_hideout_primary_he_frag" then
        return M.encodeSource({ kind = "primary_he", zh = "破片弹头", en = "HE Frag", color = "ffaa38" })
    elseif message == "$nh_hideout_primary_ap" then
        return M.encodeSource({ kind = "primary_ap", zh = "穿甲弹头", en = "AP Round", color = "78d8ff" })
    elseif message == "$nh_hideout_primary_fire" then
        return M.encodeSource({ kind = "primary_fire", zh = "炽燃弹头", en = "Incendiary", color = "ff7838" })
    elseif message == "$nh_hideout_primary_frost" then
        return M.encodeSource({ kind = "primary_frost", zh = "冰霜弹头", en = "Frost", color = "7ce8ff" })
    elseif message == "$nh_hideout_primary_shock" then
        return M.encodeSource({ kind = "primary_shock", zh = "感电弹头", en = "Shock", color = "58c8ff" })
    elseif message == "$nh_hideout_primary_acid" then
        return M.encodeSource({ kind = "primary_acid", zh = "腐蚀弹头", en = "Acid", color = "78f062" })
    elseif message == "$nh_hideout_battle_staff" then
        return M.encodeSource("battle_staff")
    elseif message == "$nh_hideout_hf_blade" or message:find("^%$nh_hideout_katana") then
        return M.encodeSource("katana")
    elseif message == "$nh_hideout_shock_tube" then
        return M.encodeSource({ kind = "shock_tube", zh = "电弧弹", en = "Arc Shell", color = "58c8ff" })
    elseif message == "$nh_hideout_shrapnel" then
        return M.encodeSource({ kind = "shrapnel", zh = "战术破片", en = "Shrapnel", color = "ffae38" })
    elseif message:find("^%$nh_hideout_") then
        local tail = message:gsub("^%$nh_hideout_", "")
        if knownWeapons[tail] then return M.encodeSource(tail) end
        return M.encodeSource({ kind = tail, zh = "战术打击", en = "Tactical", color = "ffae38" })
    end
    return nil
end

-- Helper to build clean weapon source metadata for Primary Weapons (with quality tint & optional tag)
function M.primarySource(kind, build, extraTagZh, extraTagEn)
    local P = NHPrimaryWeapons
    local qual = (P and build and P.quality) and P.quality(build) or nil
    local def = (P and P.chassis) and P.chassis[kind] or knownWeapons[kind]
    return M.encodeSource({
        kind  = kind or "primary_ar",
        zh    = (def and def.zh) or (knownWeapons[kind] and knownWeapons[kind].zh) or "主武器",
        en    = (def and (def.code or def.en)) or (knownWeapons[kind] and knownWeapons[kind].en) or "Primary",
        tagZh = extraTagZh or "",
        tagEn = extraTagEn or "",
        color = (qual and qual.color) or "38e8ff",
    })
end

-- Attach tactical source metadata to any spawned projectile entity (primary, multi, support, strike)
function M.tagProjectile(proj, encodedOrSpec)
    if not alive(proj) or not EntityAddComponent2 then return false end
    local encoded = type(encodedOrSpec) == "string" and encodedOrSpec:find("|", 1, true)
        and encodedOrSpec or M.encodeSource(encodedOrSpec)
    if not encoded then return false end
    local comp = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(proj, "VariableStorageComponent", "nh_fb_src")
    if comp then
        ComponentSetValue2(comp, "value_string", encoded)
        ComponentSetValue2(comp, "value_int", nowFrame())
    else
        EntityAddComponent2(proj, "VariableStorageComponent", {
            _tags = "nh_fb_src",
            name = "nh_fb_src",
            value_string = encoded,
            value_int = nowFrame(),
        })
    end
    return true
end

function M.readProjectileSource(proj)
    if not alive(proj) or not EntityGetFirstComponentIncludingDisabled then return nil end
    local comp = EntityGetFirstComponentIncludingDisabled(proj, "VariableStorageComponent", "nh_fb_src")
    if not comp then return nil end
    local val = ComponentGetValue2(comp, "value_string")
    return (type(val) == "string" and val ~= "") and val or nil
end

-- Remember last tactical source on a target (enables accurate DoT / burn / fission / bleed kill attribution!)
function M.rememberTargetSource(target, encodedOrSpec)
    if not alive(target) or not EntityAddComponent2 then return false end
    local encoded = type(encodedOrSpec) == "string" and encodedOrSpec:find("|", 1, true)
        and encodedOrSpec or M.encodeSource(encodedOrSpec)
    if not encoded then return false end
    local comp = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(target, "VariableStorageComponent", "nh_fb_last_src")
    if comp then
        ComponentSetValue2(comp, "value_string", encoded)
        ComponentSetValue2(comp, "value_int", nowFrame())
    else
        EntityAddComponent2(target, "VariableStorageComponent", {
            _tags = "nh_fb_last_src",
            name = "nh_fb_last_src",
            value_string = encoded,
            value_int = nowFrame(),
        })
    end
    return true
end

function M.readTargetSource(target, maxAgeFrames)
    if not alive(target) or not EntityGetFirstComponentIncludingDisabled then return nil end
    local comp = EntityGetFirstComponentIncludingDisabled(target, "VariableStorageComponent", "nh_fb_last_src")
    if not comp then return nil end
    local stamped = ComponentGetValue2(comp, "value_int") or -9999
    if nowFrame() - stamped > (maxAgeFrames or 240) then return nil end
    local val = ComponentGetValue2(comp, "value_string")
    return (type(val) == "string" and val ~= "") and val or nil
end

local function isProtectedBody(entity)
    if not alive(entity) then return true end
    if EntityHasTag(entity, "player_unit") or EntityHasTag(entity, "polymorphed_player")
        or EntityHasTag(entity, "ew_peer") or EntityHasTag(entity, "ew_client")
        or EntityHasTag(entity, "ew_notplayer") or EntityHasTag(entity, "noita_hideout_companion")
        or EntityHasTag(entity, "nh_deployed_turret") or EntityHasTag(entity, "nh_reinforcement")
        or EntityHasTag(entity, "nh_decoy") or EntityHasTag(entity, "summon_player") then
        return true
    end
    return false
end

-- Attach zero-polling damage_received watcher once to any hostile entity
function M.watch(entity)
    if not alive(entity) or isProtectedBody(entity) then return false end
    if EntityHasTag and EntityHasTag(entity, "nh_fb_watched") then return true end
    if EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(entity, "LuaComponent", "nh_fb_watch") then
        if EntityAddTag then EntityAddTag(entity, "nh_fb_watched") end
        return true
    end
    local dm = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(entity, "DamageModelComponent")
    if not dm then return false end
    if not EntityAddComponent2 then return false end
    EntityAddComponent2(entity, "LuaComponent", {
        _tags = "nh_fb_watch",
        execute_every_n_frame = -1,
        script_damage_received = hookScript,
    })
    if EntityAddTag then EntityAddTag(entity, "nh_fb_watched") end
    return true
end

local lastScanFrame = -99
function M.watchNearby(player, frame, active)
    if not active or not alive(player) or not EntityGetInRadiusWithTag then return 0 end
    frame = frame or nowFrame()
    if frame - lastScanFrame < 12 and frame >= lastScanFrame then return 0 end
    lastScanFrame = frame
    local px, py = EntityGetTransform(player)
    if not px or not py then return 0 end
    local count = 0
    for _, tag in ipairs({ "enemy", "mortal" }) do
        for _, entity in ipairs(EntityGetInRadiusWithTag(px, py, 560, tag) or {}) do
            if not EntityHasTag(entity, "nh_fb_watched") and M.watch(entity) then
                count = count + 1
            end
        end
    end
    return count
end

function M.classifyVictim(victim, message, isFatal, opts)
    opts = opts or {}
    if isFatal then return "kill" end
    if opts.shieldBreak then return "shield_break" end
    if opts.shieldHit then return "shield" end
    if opts.crit then return "crit" end
    if alive(victim) then
        if message == "$nh_hideout_primary_ap" then return "armor" end
        if EntityHasTag and (EntityHasTag(victim, "robot") or EntityHasTag(victim, "mechanical")
            or EntityHasTag(victim, "tank") or EntityHasTag(victim, "turret")) then
            return "armor"
        end
        if EntityGetAllChildren then
            for _, ch in ipairs(EntityGetAllChildren(victim) or {}) do
                local es = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(ch, "EnergyShieldComponent")
                if es and (ComponentGetValue2(es, "energy") or 0) > 0.05 then
                    return "shield"
                end
            end
        end
        local dm = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(victim, "DamageModelComponent")
        if dm and ComponentObjectGetValue2 then
            local mult = tonumber(ComponentObjectGetValue2(dm, "damage_multipliers", "projectile"))
            if mult and mult > 0 and mult <= 0.45 then return "armor" end
        end
    end
    return "flesh"
end

function M.resolveVictimName(victim)
    if not alive(victim) then return "$FALLBACK_HOSTILE" end
    local raw
    if EntityGetFirstComponentIncludingDisabled then
        local ui = EntityGetFirstComponentIncludingDisabled(victim, "UIInfoComponent")
        if ui then
            local n = ComponentGetValue2(ui, "name")
            if type(n) == "string" and n ~= "" then raw = n end
        end
    end
    if (not raw or raw == "") and EntityGetName then
        local n = EntityGetName(victim)
        if type(n) == "string" and n ~= "" then raw = n end
    end
    if not raw or raw == "" then return "$FALLBACK_HOSTILE" end
    local translated = (GameTextGetTranslatedOrNot and GameTextGetTranslatedOrNot(raw)) or raw
    translated = sanitize(translated)
    if translated == "" or translated:sub(1, 1) == "$" then return "$FALLBACK_HOSTILE" end
    return translated
end

-- Emit hitmarker + anti-clipping vanilla audio across Lua VMs via Globals
function M.emitHit(tier, x, y)
    tier = tierPriority[tier] and tier or "flesh"
    local prio = tierPriority[tier] or 1
    local frame = nowFrame()
    local isHigh = (tier == "kill" or tier == "shield_break")

    -- Cross-VM audio throttling (prevents shotgun 9-pellet / 1800-RPM ear-blasting!)
    if GamePlaySound and GlobalsGetValue and GlobalsSetValue then
        local canPlay = false
        if isHigh then
            local lastHi = tonumber(GlobalsGetValue(G_HI_SFX_FRAME, "-999")) or -999
            if frame - lastHi >= 2 or frame < lastHi then
                GlobalsSetValue(G_HI_SFX_FRAME, tostring(frame))
                GlobalsSetValue(G_SFX_FRAME, tostring(frame))
                canPlay = true
            end
        else
            local lastSfx = tonumber(GlobalsGetValue(G_SFX_FRAME, "-999")) or -999
            if frame - lastSfx >= 3 or frame < lastSfx then
                GlobalsSetValue(G_SFX_FRAME, tostring(frame))
                canPlay = true
            end
        end
        if canPlay then
            local px, py = x or 0, y or 0
            if (px == 0 and py == 0) and EntityGetWithTag and EntityGetTransform then
                local pl = (EntityGetWithTag("player_unit") or {})[1]
                if pl then px, py = EntityGetTransform(pl) end
            end
            for _, cue in ipairs(M.sounds[tier] or M.sounds.flesh) do
                GamePlaySound(cue[1], cue[2], px or 0, py or 0)
            end
        end
    end

    if GlobalsGetValue and GlobalsSetValue then
        -- Preserve higher priority event if another hit fired earlier on the exact same frame
        local prevData = GlobalsGetValue(G_HIT_DATA, "")
        local prevF, _, prevP = prevData:match("^(%-?%d+)|([^|]+)|(%d+)$")
        if tonumber(prevF) == frame and (tonumber(prevP) or 0) > prio then
            return false
        end
        local seq = (tonumber(GlobalsGetValue(G_HIT_SEQ, "0")) or 0) + 1
        GlobalsSetValue(G_HIT_DATA, ("%d|%s|%d"):format(frame, tier, prio))
        GlobalsSetValue(G_HIT_SEQ, tostring(seq))
    end
    return true
end

local function markKillSeen(victimId, frame)
    if not victimId or victimId == 0 or not GlobalsGetValue or not GlobalsSetValue then return true end
    local raw = GlobalsGetValue(G_KILL_SEEN, "")
    local entries = {}
    for idStr, fStr in raw:gmatch("(%d+):(%d+)") do
        local id, f = tonumber(idStr), tonumber(fStr)
        if id == victimId and math.abs(frame - (f or 0)) < 180 then
            return false -- Duplicate death report suppressed!
        end
        if id and f and math.abs(frame - f) < 180 then
            entries[#entries + 1] = id .. ":" .. f
        end
    end
    entries[#entries + 1] = victimId .. ":" .. frame
    while #entries > 24 do table.remove(entries, 1) end
    GlobalsSetValue(G_KILL_SEEN, table.concat(entries, ","))
    return true
end

-- Enqueue a confirmed tactical/bombardment kill for Bottom-Right Killfeed + Center-Lower Skull Counter
function M.emitKill(victim, encodedSource, x, y)
    local frame = nowFrame()
    if victim and victim ~= 0 and not markKillSeen(victim, frame) then
        return false
    end
    local src = M.decodeSource(encodedSource) or {
        kind = "tactical", zh = "战术武器", en = "Tactical", tagZh = "", tagEn = "", color = "38e8ff"
    }
    local victimName = M.resolveVictimName(victim)
    M.emitHit("kill", x, y)
    if GlobalsGetValue and GlobalsSetValue then
        local line = table.concat({
            tostring(frame),
            sanitize(src.zh),
            sanitize(src.en),
            sanitize(src.tagZh),
            sanitize(src.tagEn),
            sanitize(src.color),
            sanitize(victimName),
        }, "|")
        local existing = GlobalsGetValue(G_KILL_QUEUE, "")
        if existing == "" then
            GlobalsSetValue(G_KILL_QUEUE, line)
        else
            -- Keep up to 24 queued kills per tick so mega-nuke multi-kills preserve full streak count
            local lines = {}
            for seg in existing:gmatch("[^\n]+") do lines[#lines + 1] = seg end
            lines[#lines + 1] = line
            while #lines > 24 do table.remove(lines, 1) end
            GlobalsSetValue(G_KILL_QUEUE, table.concat(lines, "\n"))
        end
    end
    return true
end

-- Called from combat_damage_hook.lua (inside enemy VM) on exact engine damage_received
function M.onEnemyDamage(victim, damage, message, responsible, isFatal, projectile)
    if not victim or victim == 0 or (damage or 0) <= 0 then return false end
    if isProtectedBody(victim) then return false end

    -- 1) Resolve tactical/bombardment source (ignores Casting Mode vanilla wands!)
    local src = nil
    if projectile and projectile ~= 0 then
        src = M.readProjectileSource(projectile)
    end
    local msgSrc = M.sourceForMessage(message)
    if not src and msgSrc then
        -- Prefer remembered specific weapon name over generic "$nh_hideout_shrapnel" or payload tag
        if message == "$nh_hideout_shrapnel" or (type(message) == "string" and message:find("^%$nh_hideout_primary_")) then
            src = M.readTargetSource(victim, 240) or msgSrc
        else
            src = msgSrc
        end
    end
    if not src then
        -- Delayed DoT / fire / poison / bleed kill after a recent tactical hit?
        if isFatal or not responsible or responsible == 0 then
            src = M.readTargetSource(victim, 240)
        end
    end
    if not src then return false end

    -- Remember this tactical source on the victim so follow-up DoT kills keep proper credit
    M.rememberTargetSource(victim, src)

    local x, y
    if EntityGetTransform then x, y = EntityGetTransform(victim) end
    local dm = EntityGetFirstComponentIncludingDisabled and EntityGetFirstComponentIncludingDisabled(victim, "DamageModelComponent")
    local dead = (isFatal == true) or (dm and (ComponentGetValue2(dm, "hp") or 1) <= 0) or (EntityGetIsAlive and not EntityGetIsAlive(victim))
    if dead then
        return M.emitKill(victim, src, x, y)
    end
    local tier = M.classifyVictim(victim, message, false)
    return M.emitHit(tier, x, y)
end

-- === Main-VM HUD Consumer State (used by init.lua & tactical_hud.lua) ===
local lastReadSeq = 0
local hudHit = nil
local killfeed = {}
local streakCount = 0
local streakLastFrame = -9999
local STREAK_WINDOW = 270 -- 4.5s Helldivers 2 / BF1 combo window
local FEED_HOLD     = 240 -- 4.0s hold + 0.6s fade
local FEED_FADE     = 36
local FEED_MAX      = 5

function M.resetHud()
    lastReadSeq = (GlobalsGetValue and tonumber(GlobalsGetValue(G_HIT_SEQ, "0"))) or 0
    hudHit = nil
    killfeed = {}
    streakCount = 0
    streakLastFrame = -9999
    lastScanFrame = -99
    if GlobalsSetValue then
        GlobalsSetValue(G_KILL_QUEUE, "")
    end
end

function M.poll(frame)
    frame = frame or nowFrame()

    -- 1) Consume hitmarker pulse
    if GlobalsGetValue then
        local seq = tonumber(GlobalsGetValue(G_HIT_SEQ, "0")) or 0
        if seq ~= lastReadSeq then
            lastReadSeq = seq
            local data = GlobalsGetValue(G_HIT_DATA, "")
            local hf, tier, prio = data:match("^(%-?%d+)|([^|]+)|(%d+)$")
            local hFrame = tonumber(hf) or frame
            local hPrio = tonumber(prio) or (tierPriority[tier] or 1)
            local keepExisting = hudHit
                and (frame - hudHit.frame) < (tierDuration[hudHit.tier] or 10)
                and (hudHit.prio or 1) > hPrio
            if tier and tierDuration[tier] and not keepExisting then
                hudHit = {
                    tier = tier,
                    prio = hPrio,
                    frame = hFrame,
                    maxFrames = tierDuration[tier],
                }
            end
        end

        -- 2) Drain kill queue into Bottom-Right Killfeed + Center-Lower Streak Skull Counter
        local q = GlobalsGetValue(G_KILL_QUEUE, "")
        if q ~= "" then
            GlobalsSetValue(G_KILL_QUEUE, "")
            for line in q:gmatch("[^\n]+") do
                local parts = {}
                local s = 1
                while true do
                    local p = line:find("|", s, true)
                    if not p then parts[#parts + 1] = line:sub(s); break end
                    parts[#parts + 1] = line:sub(s, p - 1)
                    s = p + 1
                end
                local kf = tonumber(parts[1]) or frame
                local wZh = parts[2] or "战术武器"
                local wEn = parts[3] or "Tactical"
                local tZh = parts[4] or ""
                local tEn = parts[5] or ""
                local hex = parts[6] or "38e8ff"
                local vName = parts[7] or "$FALLBACK_HOSTILE"

                -- Advance BF1 / Helldivers 2 kill streak counter
                if frame - streakLastFrame > STREAK_WINDOW or frame < streakLastFrame then
                    streakCount = 1
                else
                    streakCount = streakCount + 1
                end
                streakLastFrame = kf

                -- Collapse identical weapon + tag + victim kills within 1.5s to keep feed crisp
                local merged = false
                for i = #killfeed, 1, -1 do
                    local row = killfeed[i]
                    if row.weaponZh == wZh and row.tagZh == tZh and row.victim == vName and (kf - row.frame) <= 90 then
                        row.count = (row.count or 1) + 1
                        row.frame = kf
                        row.flashFrame = kf
                        -- Bubble refreshed row to newest slot (bottom/front)
                        table.remove(killfeed, i)
                        killfeed[#killfeed + 1] = row
                        merged = true
                        break
                    end
                end
                if not merged then
                    killfeed[#killfeed + 1] = {
                        frame = kf,
                        flashFrame = kf,
                        weaponZh = wZh,
                        weaponEn = wEn,
                        tagZh = tZh,
                        tagEn = tEn,
                        color = M.hexToRgb(hex),
                        victim = vName,
                        count = 1,
                    }
                    while #killfeed > FEED_MAX do table.remove(killfeed, 1) end
                end
            end
        end
    end

    -- 3) Expire finished animations cleanly
    local hitView = nil
    if hudHit then
        local age = frame - hudHit.frame
        if age >= 0 and age < hudHit.maxFrames then
            hitView = {
                tier = hudHit.tier,
                age = age,
                maxFrames = hudHit.maxFrames,
                alpha = 1 - (age / hudHit.maxFrames) ^ 1.5,
            }
        else
            hudHit = nil
        end
    end

    for i = #killfeed, 1, -1 do
        local age = frame - killfeed[i].frame
        if age < 0 or age >= (FEED_HOLD + FEED_FADE) then
            table.remove(killfeed, i)
        end
    end

    local feedView = nil
    if #killfeed > 0 then
        feedView = {}
        for i = 1, #killfeed do
            local r = killfeed[i]
            local age = frame - r.frame
            local alpha = 1
            if age > FEED_HOLD then
                alpha = math.max(0, 1 - (age - FEED_HOLD) / FEED_FADE)
            end
            local flashAge = frame - (r.flashFrame or r.frame)
            feedView[i] = {
                weaponZh = r.weaponZh,
                weaponEn = r.weaponEn,
                tagZh = r.tagZh,
                tagEn = r.tagEn,
                color = r.color,
                victim = r.victim,
                count = r.count,
                alpha = alpha,
                slide = math.min(1, age / 7),
                flash = flashAge >= 0 and flashAge < 10 and (1 - flashAge / 10) or 0,
            }
        end
    end

    local streakView = nil
    if streakCount > 0 then
        local age = frame - streakLastFrame
        if age >= 0 and age < STREAK_WINDOW then
            local alpha = 1
            if age > STREAK_WINDOW - 36 then
                alpha = math.max(0, (STREAK_WINDOW - age) / 36)
            end
            local pop = age < 10 and (1 - age / 10) or 0
            streakView = {
                count = streakCount,
                age = age,
                alpha = alpha,
                pop = pop,
            }
        else
            streakCount = 0
        end
    end

    return {
        hitmarker = hitView,
        killfeed = feedView,
        streak = streakView,
    }
end

NHCombatFeedback = M
return M
