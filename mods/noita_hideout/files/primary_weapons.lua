-- Procedural Gunsmith & Primary Weapon System (weaponPrimary, bay slot 7).
-- 5 tactile ballistic chassis (AR, SMG, SG, SR, LMG) x 4 upgrade rails (1:1 mirror of
-- 4 Standard + 4 Metamaterials) x 3 orthogonal functional module slots (A/B/C),
-- with deterministic 5% gold-fee lossless salvage, procedural military naming, and
-- zero-disk-IO 5-layer tactical visual assembly.
local P = {
    order = {},
    chassis = {},
    tracks = {},
    trackOrder = { "propellant", "action", "barrel", "magazine" },
    slots = { "slotA", "slotB", "slotC" },
    modules = { slotA = {}, slotB = {}, slotC = {} },
    moduleOrder = { slotA = {}, slotB = {}, slotC = {} },
    moduleById = {},
}

local itemRoot = "mods/noita_hideout/files/items/"
local spriteRoot = itemRoot .. "primary/"
local materials = NHMaterials or dofile("mods/noita_hideout/files/materials_catalog.lua")

local function whole(n)
    return type(n) == "number" and n >= 0 and n == math.floor(n) and n <= 2147483647
end

local function round1(n)
    return math.floor(n * 10 + 0.5) / 10
end

-- === 1. Five Ballistic Chassis (Lv 0 stock specs; damage in Display HP, /25 at engine spawn) ===
local function addChassis(def)
    def.icon = itemRoot .. def.kind .. ".png"
    def.file = itemRoot .. def.kind .. ".xml"
    def.canvasW, def.canvasH, def.worldScale = 112, 56, 0.18
    P.order[#P.order + 1] = def.kind
    P.chassis[def.kind] = def
end

addChassis({
    kind = "primary_ar",
    shortId = "ar",
    code = "AR",
    zh = "突击步枪",
    en = "Assault Rifle",
    shortZh = "步枪",
    shortEn = "Rifle",
    mastery = "rifle",
    damage = 10,
    pellets = 1,
    wait = 8,
    magazine = 30,
    ammoRatio = 3,
    reloadFrames = 78,
    reloadType = "mag",
    speed = 920,
    life = 46,
    pierce = 0,
    baseSpread = 1.8,
    shotSpread = 1.05,
    maxSpread = 11.0,
    shotClimb = 1.45,
    maxClimb = 12.0,
    recoverRate = 0.24,
    moveSpreadMult = 1.30,
    adsMoveMult = 0.58,
    adsSpreadMult = 0.48,
    adsClimbMult = 0.55,
    hoverFuelMult = 0.40,
    shake = 0.9,
    pushback = 0,
    sound = "projectiles/bullet_smg_enemy",
    baseCost = { mat_metal = 10, mat_ceramic = 6, mat_resin = 6, mat_bioactive = 4 },
    anchors = { gripX = 36, gripY = 34, muzzleX = { 84, 92, 102 }, muzzleY = 20, underX = 78, underY = 25, sideX = 52, sideY = 17 },
})

addChassis({
    kind = "primary_smg",
    shortId = "smg",
    code = "SMG",
    zh = "冲锋枪",
    en = "Submachine Gun",
    shortZh = "冲锋",
    shortEn = "SMG",
    mastery = "smg",
    damage = 6,
    pellets = 1,
    wait = 4,
    magazine = 40,
    ammoRatio = 4,
    reloadFrames = 58,
    reloadType = "mag",
    speed = 760,
    life = 32,
    pierce = 0,
    baseSpread = 2.6,
    shotSpread = 0.70,
    maxSpread = 12.5,
    shotClimb = 0.55,
    maxClimb = 6.5,
    recoverRate = 0.30,
    moveSpreadMult = 1.08,
    adsMoveMult = 0.78,
    adsSpreadMult = 0.52,
    adsClimbMult = 0.60,
    hoverFuelMult = 0.40,
    shake = 0.5,
    pushback = 0,
    sound = "projectiles/bullet_smg_enemy",
    baseCost = { mat_metal = 8, mat_ceramic = 6, mat_resin = 8, mat_bioactive = 4 },
    anchors = { gripX = 38, gripY = 33, muzzleX = { 83, 91, 101 }, muzzleY = 17, underX = 76, underY = 22, sideX = 60, sideY = 17 },
})

addChassis({
    kind = "primary_sg",
    shortId = "sg",
    code = "SG",
    zh = "霰弹枪",
    en = "Combat Shotgun",
    shortZh = "霰弹",
    shortEn = "Shotgun",
    mastery = "sg",
    damage = 6,
    pellets = 7,
    wait = 34,
    magazine = 6,
    ammoRatio = 1,
    reloadFrames = 18, -- per shell (interruptible by firing!)
    reloadType = "shell",
    speed = 780,
    life = 24,
    pierce = 0,
    baseSpread = 6.5,
    shotSpread = 2.40,
    maxSpread = 15.0,
    shotClimb = 5.80,
    maxClimb = 16.0,
    recoverRate = 0.22,
    moveSpreadMult = 1.15,
    adsMoveMult = 0.62,
    adsSpreadMult = 0.45,
    adsClimbMult = 0.65,
    hoverFuelMult = 0.40,
    shake = 2.2,
    pushback = 18,
    sound = "projectiles/shotgun",
    baseCost = { mat_metal = 10, mat_ceramic = 4, mat_resin = 6, mat_bioactive = 6 },
    anchors = { gripX = 31, gripY = 31, muzzleX = { 82, 92, 102 }, muzzleY = 17, underX = 76, underY = 24, sideX = 48, sideY = 18 },
})

addChassis({
    kind = "primary_sr",
    shortId = "sr",
    code = "SR",
    zh = "狙击步枪",
    en = "Sniper Rifle",
    shortZh = "狙击",
    shortEn = "Sniper",
    mastery = "sr",
    damage = 42,
    pellets = 1,
    wait = 48,
    magazine = 5,
    ammoRatio = 1,
    reloadFrames = 96,
    reloadType = "mag",
    speed = 1450,
    life = 72,
    pierce = 1,
    baseSpread = 0.4,
    shotSpread = 3.20,
    maxSpread = 14.0,
    shotClimb = 7.20,
    maxClimb = 18.0,
    recoverRate = 0.20,
    moveSpreadMult = 2.20,
    adsMoveMult = 0.46,
    adsSpreadMult = 0.30,
    adsClimbMult = 0.60,
    adsChargeFrames = 30,
    adsChargeDmgMult = 1.25,
    adsChargePierce = 1,
    hoverFuelMult = 0.40,
    shake = 2.8,
    pushback = 24,
    sound = "projectiles/bullet_sniper_enemy",
    baseCost = { mat_metal = 12, mat_ceramic = 8, mat_resin = 4, mat_bioactive = 6 },
    anchors = { gripX = 29, gripY = 32, muzzleX = { 84, 94, 104 }, muzzleY = 22, underX = 68, underY = 26, sideX = 63, sideY = 21 },
})

addChassis({
    kind = "primary_lmg",
    shortId = "lmg",
    code = "MG",
    zh = "轻机枪",
    en = "Light Machine Gun",
    shortZh = "机枪",
    shortEn = "LMG",
    mastery = "lmg",
    damage = 9,
    pellets = 1,
    wait = 6,
    magazine = 75,
    ammoRatio = 3,
    reloadFrames = 135,
    reloadType = "mag",
    speed = 900,
    life = 48,
    pierce = 0,
    baseSpread = 3.4,
    shotSpread = 0.85,
    maxSpread = 13.5,
    shotClimb = 1.65,
    maxClimb = 14.0,
    recoverRate = 0.18,
    sustainedAfter = 4, -- after 4 shots, heavy inertia cuts recoil/spread to 0.55x
    sustainedMult = 0.55,
    moveSpreadMult = 1.45,
    adsMoveMult = 0.35,
    adsSpreadMult = 0.45,
    adsClimbMult = 0.40,
    hoverFuelMult = 0.40,
    shake = 1.3,
    pushback = 8,
    sound = "projectiles/minigun",
    baseCost = { mat_metal = 14, mat_ceramic = 6, mat_resin = 10, mat_bioactive = 6 },
    anchors = { gripX = 37, gripY = 34, muzzleX = { 86, 94, 102 }, muzzleY = 18, underX = 83, underY = 25, sideX = 44, sideY = 18 },
})

-- === 2. Four Base Upgrade Rails (Lv 0..5; strict 1:1 mirror of 4 Standard + 4 Metamaterials) ===
P.tracks = {
    propellant = {
        key = "p", zh = "发射药", en = "Propellant",
        descZh = "提升威力与穿透，增大后坐力", descEn = "Damage & pierce +, recoil +",
        stdMat = "mat_bioactive", metaMat = "arcane_scrap",
        steps = {
            { mat_bioactive = 8 },
            { mat_bioactive = 16 },
            { mat_bioactive = 28 },
            { arcane_scrap = 2 },
            { arcane_scrap = 4 },
        },
        dmgMult = { [0] = 1.00, 1.18, 1.38, 1.60, 1.90, 2.25 },
        pierceAdd = { [0] = 0, 0, 1, 1, 2, 3 },
        pelletAdd = { [0] = 0, 0, 0, 1, 1, 2 }, -- Shotgun extra pellets
        recoilMult = { [0] = 1.00, 1.14, 1.28, 1.42, 1.56, 1.70 },
    },
    action = {
        key = "a", zh = "枪机", en = "Action",
        descZh = "提升射速与回正，降低后坐力", descEn = "Fire rate & recovery +, recoil -",
        stdMat = "mat_ceramic", metaMat = "mat_metaceramic",
        steps = {
            { mat_ceramic = 8 },
            { mat_ceramic = 16 },
            { mat_ceramic = 28 },
            { mat_metaceramic = 2 },
            { mat_metaceramic = 4 },
        },
        waitMult = { [0] = 1.00, 0.92, 0.84, 0.76, 0.68, 0.60 },
        recoilMult = { [0] = 1.00, 0.92, 0.84, 0.76, 0.68, 0.60 },
        recoverMult = { [0] = 1.00, 1.12, 1.24, 1.36, 1.48, 1.60 },
    },
    barrel = {
        key = "b", zh = "枪管", en = "Barrel",
        descZh = "提升精度、初速与射程，降低后坐力", descEn = "Accuracy, speed & range +, recoil -",
        stdMat = "mat_metal", metaMat = "mat_metametal",
        steps = {
            { mat_metal = 8 },
            { mat_metal = 16 },
            { mat_metal = 28 },
            { mat_metametal = 2 },
            { mat_metametal = 4 },
        },
        spreadMult = { [0] = 1.00, 0.88, 0.76, 0.64, 0.52, 0.40 },
        speedMult = { [0] = 1.00, 1.08, 1.16, 1.24, 1.32, 1.40 },
        rangeMult = { [0] = 1.00, 1.12, 1.24, 1.36, 1.48, 1.60 },
        recoilMult = { [0] = 1.00, 0.93, 0.86, 0.79, 0.72, 0.65 },
    },
    magazine = {
        key = "m", zh = "弹匣", en = "Magazine",
        descZh = "扩充弹匣容量，4~5 级提升备弹换算率", descEn = "Capacity +, Lv4-5 improve reserve ratio",
        stdMat = "mat_resin", metaMat = "container_scrap",
        steps = {
            { mat_resin = 8 },
            { mat_resin = 16 },
            { mat_resin = 28 },
            { container_scrap = 2 },
            { container_scrap = 4 },
        },
        capMult = { [0] = 1.00, 1.25, 1.50, 1.80, 2.15, 2.55 },
        ratioAdd = { [0] = 0, 0, 0, 0, 1, 2 }, -- SG/SR receive +0.5 / +1.0
        reloadMult = { [0] = 1.00, 1.00, 1.00, 1.00, 0.90, 0.80 },
    },
}

-- Weapon Station (grenade) level unlocks:
--   Lv 0 -> Gunsmith locked
--   Lv 1 -> Track cap 2, Slot A open
--   Lv 2 -> Track cap 3, Slot A + Slot B open
--   Lv 3 -> Track cap 5 (full Metamaterials), Slot A + B + C open
function P.maxTrackLevel(stationLevel)
    local lv = stationLevel or 0
    if lv >= 3 then return 5 end
    if lv == 2 then return 3 end
    if lv == 1 then return 2 end
    return 0
end

function P.slotUnlocked(slotKey, stationLevel)
    local lv = stationLevel or 0
    if slotKey == "slotA" then return lv >= 1 end
    if slotKey == "slotB" then return lv >= 2 end
    if slotKey == "slotC" then return lv >= 3 end
    return false
end

function P.canBuildAtLevel(build, stationLevel)
    local lv = stationLevel or 0
    if lv < 1 then return false, "Facility is locked." end
    local b = P.normalizeBuild(build)
    local cap = P.maxTrackLevel(lv)
    for _, k in ipairs({ "p", "a", "b", "m" }) do
        if b[k] > cap then return false, "Weapon station level too low for this track." end
    end
    if b.slotA and not P.slotUnlocked("slotA", lv) then return false, "Facility is locked." end
    if b.slotB and not P.slotUnlocked("slotB", lv) then return false, "Weapon station Lv 2 is required for Slot B modules." end
    if b.slotC and not P.slotUnlocked("slotC", lv) then return false, "Weapon station Lv 3 is required for Slot C modules." end
    return true
end

-- === 3. Three Orthogonal Functional Module Slots (19 modules) ===
local function addModule(slotKey, def)
    def.slot = slotKey
    def.reqLevel = slotKey == "slotA" and 1 or (slotKey == "slotB" and 2 or 3)
    P.modules[slotKey][def.id] = def
    P.moduleOrder[slotKey][#P.moduleOrder[slotKey] + 1] = def.id
    P.moduleById[def.id] = def
end

-- Slot A · Payload Cores (8)
addModule("slotA", {
    id = "payload_ap", zh = "穿甲破盾弹头", en = "AP Shield-Breaker",
    tagZh = "穿甲", tagEn = "AP", tier = "std",
    glow = { 0.84, 0.92, 1.00 },
    resources = { mat_metal = 16, essence_cutting = 60 },
    descZh = "穿透 +1，对能量盾与重甲/机械目标伤害 ×1.45。",
    descEn = "+1 pierce; 1.45x damage vs shields and armored/robotic targets.",
})
addModule("slotA", {
    id = "payload_fire", zh = "烈焰灼烧弹头", en = "Incendiary Core",
    tagZh = "炽焰", tagEn = "Flame", tier = "std",
    glow = { 1.00, 0.48, 0.18 },
    resources = { mat_bioactive = 12, essence_fire = 60 },
    descZh = "附加火焰伤害并高概率点燃命中目标。",
    descEn = "Adds fire damage and ignites struck enemies.",
})
addModule("slotA", {
    id = "payload_frost", zh = "极寒急冻弹头", en = "Cryo-Freeze Core",
    tagZh = "寒霜", tagEn = "Cryo", tier = "std",
    glow = { 0.45, 0.88, 1.00 },
    resources = { mat_ceramic = 12, essence_frost = 60 },
    descZh = "附加冰冻伤害并施加 2.5 秒急冻减速控场。",
    descEn = "Adds ice damage and applies 2.5s freeze control.",
})
addModule("slotA", {
    id = "payload_shock", zh = "电弧连锁弹头", en = "Arc-Shock Core",
    tagZh = "电弧", tagEn = "Arc", tier = "std",
    glow = { 1.00, 0.92, 0.34 },
    resources = { mat_metal = 12, essence_lightning = 75 },
    descZh = "命中向 48px 内最多 2 名敌人跳跃电弧并强效剥盾。",
    descEn = "Chains lightning to up to 2 enemies within 48px and strips shields.",
})
addModule("slotA", {
    id = "payload_acid", zh = "酸蚀溶甲弹头", en = "Corrosive Core",
    tagZh = "酸蚀", tagEn = "Acid", tier = "std",
    glow = { 0.72, 0.96, 0.25 },
    resources = { mat_bioactive = 14, essence_acid = 75 },
    descZh = "附加酸蚀腐蚀伤害并短暂削弱目标抗性。",
    descEn = "Adds acid corrosion damage and briefly weakens enemy resistances.",
})
addModule("slotA", {
    id = "payload_he_frag", zh = "高爆破片弹头", en = "HE-Frag Core",
    tagZh = "破片", tagEn = "Frag", tier = "meta",
    glow = { 1.00, 0.72, 0.24 },
    resources = { mat_metametal = 2, essence_high_energy = 120 },
    descZh = "命中触发 28px 轻量几何破片（0 自伤），显著增强群体清场。",
    descEn = "Triggers a 28px geometric shrapnel burst on hit (0 self-damage).",
})
addModule("slotA", {
    id = "payload_fission", zh = "裂解辐射弹头", en = "Fission Core",
    tagZh = "裂解", tagEn = "Fission", tier = "meta",
    glow = { 0.28, 1.00, 0.74 },
    resources = { arcane_scrap = 2, essence_toxin = 120 },
    descZh = "命中叠加裂解削抗与诅咒伤害（0 自伤），克制高抗后期敌。",
    descEn = "Stacks fission resistance shred and curse damage (0 self-damage).",
})
addModule("slotA", {
    id = "payload_fusion", zh = "聚合诱发弹头", en = "Fusion Inducer Core",
    tagZh = "聚合", tagEn = "Fusion", tier = "meta",
    glow = { 0.86, 0.48, 1.00 },
    resources = { arcane_scrap = 2, essence_high_energy = 120 },
    descZh = "命中叠加聚合印记，叠满 5 层或击杀目标时诱发延迟聚合爆破。",
    descEn = "Applies fusion marks; 5 stacks or kill induces a delayed fusion blast.",
})

-- Slot B · Ballistics Mods (6, incl. Suppressor)
addModule("slotB", {
    id = "ballistics_suppressor", zh = "战术消音套件", en = "Tactical Suppressor",
    tagZh = "消音", tagEn = "Silenced", tier = "std",
    muzzleAddon = "addon_muzzle_suppressor.png",
    resources = { mat_resin = 14, mat_ceramic = 10, essence_displacement = 50 },
    descZh = "消除枪口闪光与高噪警报，大幅降低仇恨吸引，后坐力 -12%。",
    descEn = "Suppresses muzzle flash & aggro noise; -12% recoil.",
})
addModule("slotB", {
    id = "ballistics_ricochet", zh = "跳弹弹芯", en = "Ricochet Core",
    tagZh = "跳弹", tagEn = "Ricochet", tier = "std",
    muzzleAddon = "addon_muzzle_brake.png",
    resources = { mat_ceramic = 14, essence_bolt = 70 },
    descZh = "撞击硬墙反弹 2 次并在反弹时柔和转向附近敌人。",
    descEn = "Bounces twice off walls and nudges toward nearby enemies.",
})
addModule("slotB", {
    id = "ballistics_drill", zh = "强击穿凿弹道", en = "Breacher Ballistics",
    tagZh = "穿凿", tagEn = "Breach", tier = "std",
    muzzleAddon = "addon_muzzle_brake.png",
    resources = { mat_metal = 16, essence_cutting = 75 },
    descZh = "击退翻倍，可穿凿松软土层、冰块与木质薄掩体。",
    descEn = "Doubles knockback and breaches soft terrain, ice, and thin cover.",
})
addModule("slotB", {
    id = "ballistics_hv", zh = "高速稳流弹道", en = "Hyper-Velocity Rail",
    tagZh = "磁轨", tagEn = "Rail", tier = "meta",
    muzzleAddon = "addon_muzzle_rail.png",
    resources = { mat_metaceramic = 2, essence_beam = 100 },
    descZh = "初速 +55%、射程 +40%、消除下坠且静态散布 -25%。",
    descEn = "+55% velocity, +40% range, zero drop, -25% base spread.",
})
addModule("slotB", {
    id = "ballistics_homing", zh = "微导追踪弹道", en = "Micro-Guidance",
    tagZh = "微导", tagEn = "Smart", tier = "meta",
    muzzleAddon = "addon_muzzle_rail.png",
    resources = { arcane_scrap = 2, essence_displacement = 110 },
    descZh = "弹丸飞行中柔和追踪路径附近敌方目标。",
    descEn = "Softly steers rounds toward nearby enemies along the flight path.",
})
addModule("slotB", {
    id = "ballistics_split", zh = "分束弹片弹道", en = "Split-Shot Array",
    tagZh = "分束", tagEn = "Split", tier = "meta",
    muzzleAddon = "addon_muzzle_rail.png",
    resources = { container_scrap = 2, essence_bolt = 110 },
    descZh = "首击或达射程中段时分裂为 2 枚 40% 威力子破片弹。",
    descEn = "Splits into 2 sub-rounds (40% damage) on impact or mid-flight.",
})

-- Slot C · Right-Click Tactical Overrides (5)
addModule("slotC", {
    id = "tactical_overclock", zh = "过载扳机", en = "Overclock Trigger",
    tagZh = "过载", tagEn = "Overclock", tier = "meta",
    addon = "addon_c_overclock.png", addonMount = "side",
    resources = { mat_metametal = 2, mat_metaceramic = 1, essence_lightning = 120 },
    descZh = "按住右键启动高爆发过载射速（射速 ×2），取消 ADS 减后坐且后坐 ×1.35。",
    descEn = "Hold RMB for 2x fire-rate burst; disables ADS stability (+35% recoil).",
})
addModule("slotC", {
    id = "tactical_stabilizer", zh = "主动制退系统", en = "Active Stabilizer",
    tagZh = "零震", tagEn = "Zero-G", tier = "meta",
    addon = "addon_c_stabilizer.png", addonMount = "side",
    resources = { mat_metaceramic = 3, essence_force = 140 },
    descZh = "按住右键持续消耗悬浮能量，消除后坐力与散布化作零震“激光枪”（燃料耗尽失效）。",
    descEn = "Hold RMB to burn jetpack fuel for near-zero recoil & spread (stops at 0 fuel).",
})
addModule("slotC", {
    id = "tactical_ub_grenade", zh = "下挂微型榴弹", en = "UB Micro-Grenade",
    tagZh = "榴挂", tagEn = "UBGL", tier = "meta",
    addon = "addon_c_ub_grenade.png", addonMount = "under",
    cooldownFrames = 180, reserveCost = 5,
    resources = { mat_metametal = 2, essence_high_energy = 120 },
    descZh = "单击右键发射下挂微榴弹（冷却 3s、耗 5 备弹、0 自伤），完整继承 A 槽弹头与 B 槽弹道加成！",
    descEn = "Click RMB to fire a micro-grenade (3s CD, 5 reserve, 0 self-dmg) inheriting Slot A & B mods!",
})
addModule("slotC", {
    id = "tactical_ub_dart", zh = "下挂麻醉飞镖", en = "UB Sedative Dart",
    tagZh = "镖挂", tagEn = "Dart", tier = "meta",
    addon = "addon_c_ub_dart.png", addonMount = "under",
    cooldownFrames = 150, reserveCost = 3,
    resources = { arcane_scrap = 2, essence_toxin = 100 },
    descZh = "单击右键发射高速智能麻醉飞镖（冷却 2.5s、耗 3 备弹），强控高危目标。",
    descEn = "Click RMB to fire a smart sedative dart (2.5s CD, 3 reserve) to incapacitate threats.",
})
addModule("slotC", {
    id = "tactical_ub_loiter", zh = "下挂巡飞弹", en = "UB Loitering Munition",
    tagZh = "巡挂", tagEn = "Loiter", tier = "meta",
    addon = "addon_c_ub_loiter.png", addonMount = "under",
    cooldownFrames = 300, reserveCost = 8,
    resources = { mat_metametal = 2, container_scrap = 1, essence_summoning = 130 },
    descZh = "单击右键发射自动索敌巡飞弹（冷却 5s、耗 8 备弹、0 自伤），吃主武器熟练度。",
    descEn = "Click RMB to launch an autonomous loitering munition (5s CD, 8 reserve, 0 self-dmg).",
})

-- === 4. Build Normalization, Validation & Stat Computation ===
function P.normalizeBuild(build)
    local b = type(build) == "table" and build or {}
    local function clampLv(v)
        v = tonumber(v) or 0
        if v < 0 then return 0 end
        if v > 5 then return 5 end
        return math.floor(v)
    end
    local out = {
        p = clampLv(b.p),
        a = clampLv(b.a),
        b = clampLv(b.b),
        m = clampLv(b.m),
    }
    if type(b.slotA) == "string" and P.modules.slotA[b.slotA] then out.slotA = b.slotA end
    if type(b.slotB) == "string" and P.modules.slotB[b.slotB] then out.slotB = b.slotB end
    if type(b.slotC) == "string" and P.modules.slotC[b.slotC] then out.slotC = b.slotC end
    return out
end

function P.validBuild(build)
    if type(build) ~= "table" then return false end
    for _, k in ipairs({ "p", "a", "b", "m" }) do
        local v = build[k]
        if not whole(v) or v > 5 then return false end
    end
    if build.slotA ~= nil and not P.modules.slotA[build.slotA] then return false end
    if build.slotB ~= nil and not P.modules.slotB[build.slotB] then return false end
    if build.slotC ~= nil and not P.modules.slotC[build.slotC] then return false end
    return true
end

function P.stats(kind, build)
    local def = P.chassis[kind]
    if not def then return nil end
    local b = P.normalizeBuild(build)
    local tp, ta, tb, tm = P.tracks.propellant, P.tracks.action, P.tracks.barrel, P.tracks.magazine

    local dmg = round1(def.damage * tp.dmgMult[b.p])
    local pellets = def.pellets + (kind == "primary_sg" and tp.pelletAdd[b.p] or 0)
    local wait = math.max(2, math.floor(def.wait * ta.waitMult[b.a] + 0.5))
    local magazine = math.max(1, math.ceil(def.magazine * tm.capMult[b.m]))
    local ratioStep = (kind == "primary_sg" or kind == "primary_sr") and 0.5 or 1.0
    local ammoRatio = def.ammoRatio + tm.ratioAdd[b.m] * ratioStep
    local reloadFrames = math.max(6, math.floor(def.reloadFrames * tm.reloadMult[b.m] + 0.5))

    local spreadMult = tb.spreadMult[b.b]
    local speedMult = tb.speedMult[b.b]
    local rangeMult = tb.rangeMult[b.b]
    local recoilMult = tp.recoilMult[b.p] * ta.recoilMult[b.a] * tb.recoilMult[b.b]
    local pierce = def.pierce + tp.pierceAdd[b.p]

    if b.slotA == "payload_ap" then
        pierce = pierce + 1
    end
    if b.slotB == "ballistics_suppressor" then
        recoilMult = recoilMult * 0.88
    elseif b.slotB == "ballistics_hv" then
        speedMult = speedMult * 1.55
        rangeMult = rangeMult * 1.40
        spreadMult = spreadMult * 0.75
    end

    local baseSpread = round1(math.max(0.15, def.baseSpread * spreadMult))
    local shotSpread = round1(math.max(0.15, def.shotSpread * recoilMult))
    local shotClimb = round1(math.max(0.15, def.shotClimb * recoilMult))
    local recoverRate = round1(def.recoverRate * ta.recoverMult[b.a])
    local speed = math.floor(def.speed * speedMult + 0.5)
    local life = math.floor(def.life * rangeMult + 0.5)

    return {
        kind = kind,
        damage = dmg,
        pellets = pellets,
        wait = wait,
        rpm = math.floor(3600 / wait + 0.5),
        dps = math.floor(dmg * pellets * (60 / wait) + 0.5),
        magazine = magazine,
        ammoRatio = ammoRatio,
        reloadFrames = reloadFrames,
        reloadType = def.reloadType,
        speed = speed,
        life = life,
        pierce = pierce,
        baseSpread = baseSpread,
        shotSpread = shotSpread,
        maxSpread = round1(def.maxSpread * math.max(0.55, math.min(1.45, recoilMult))),
        shotClimb = shotClimb,
        maxClimb = round1(def.maxClimb * math.max(0.55, math.min(1.45, recoilMult))),
        recoverRate = recoverRate,
        recoilFactor = round1(recoilMult),
        moveSpreadMult = def.moveSpreadMult,
        adsMoveMult = def.adsMoveMult,
        adsSpreadMult = def.adsSpreadMult,
        adsClimbMult = def.adsClimbMult,
        hoverFuelMult = def.hoverFuelMult,
        adsChargeFrames = def.adsChargeFrames,
        adsChargeDmgMult = def.adsChargeDmgMult,
        adsChargePierce = def.adsChargePierce,
        sustainedAfter = def.sustainedAfter,
        sustainedMult = def.sustainedMult,
        shake = round1(def.shake * math.max(0.5, recoilMult)),
        pushback = math.min(28, math.floor(def.pushback * recoilMult + 0.5)),
        suppressed = b.slotB == "ballistics_suppressor",
        slotA = b.slotA,
        slotB = b.slotB,
        slotC = b.slotC,
        build = b,
    }
end

-- === 5. Deterministic Crafting Cost & 5% Lossless Salvage ===
function P.buildCost(kind, build)
    local def = P.chassis[kind]
    if not def then return nil end
    local b = P.normalizeBuild(build)
    local res = {}
    local function addMap(map)
        if not map then return end
        for k, v in pairs(map) do
            if v and v > 0 then res[k] = (res[k] or 0) + v end
        end
    end
    addMap(def.baseCost)
    for _, trackName in ipairs(P.trackOrder) do
        local track = P.tracks[trackName]
        local lv = b[track.key] or 0
        for i = 1, lv do addMap(track.steps[i]) end
    end
    if b.slotA and P.modules.slotA[b.slotA] then addMap(P.modules.slotA[b.slotA].resources) end
    if b.slotB and P.modules.slotB[b.slotB] then addMap(P.modules.slotB[b.slotB].resources) end
    if b.slotC and P.modules.slotC[b.slotC] then addMap(P.modules.slotC[b.slotC].resources) end

    local sellValue = 0
    for k, qty in pairs(res) do
        local mdef = materials and materials.types and materials.types[k]
        if mdef then sellValue = sellValue + qty * (mdef.sellPrice or 0) end
    end
    local fee = math.max(10, math.floor(sellValue * 0.05 + 0.5))
    return res, sellValue, fee
end

function P.salvageQuote(item)
    if type(item) ~= "table" or not P.chassis[item.kind] then return nil end
    local res, sellValue, fee = P.buildCost(item.kind, item.build)
    return { resources = res, sellValue = sellValue, goldFee = fee }
end

-- === 6. Quality Tier & Procedural Military Naming ===
P.qualities = {
    { id = "standard",    min = 0,  zh = "制式", en = "Standard",    color = { 0.86, 0.88, 0.90 } },
    { id = "refined",     min = 4,  zh = "精良", en = "Refined",     color = { 0.44, 0.90, 0.54 } },
    { id = "tactical",    min = 9,  zh = "战术", en = "Tactical",    color = { 0.38, 0.74, 1.00 } },
    { id = "specialized", min = 15, zh = "特化", en = "Specialized", color = { 0.78, 0.48, 1.00 } },
    { id = "masterwork",  min = 21, zh = "大师", en = "Masterwork",  color = { 1.00, 0.80, 0.30 } },
}

function P.quality(build)
    local b = P.normalizeBuild(build)
    local score = b.p + b.a + b.b + b.m
    for _, k in ipairs({ "p", "a", "b", "m" }) do
        if b[k] >= 4 then score = score + (b[k] - 3) end
    end
    if b.slotA then score = score + (P.modules.slotA[b.slotA].tier == "meta" and 3 or 2) end
    if b.slotB then score = score + (P.modules.slotB[b.slotB].tier == "meta" and 3 or 2) end
    if b.slotC then score = score + 3 end
    local q, tierNum = P.qualities[1], 1
    for idx, tier in ipairs(P.qualities) do
        if score >= tier.min then q, tierNum = tier, idx end
    end
    return q, score, tierNum
end

function P.qualityTierNumber(build)
    local _, _, tierNum = P.quality(build)
    return tierNum
end

function P.displayName(kind, build, lang)
    if type(kind) == "table" then
        lang = build
        build = kind.build
        kind = kind.kind
    end
    local def = P.chassis[kind]
    if not def then return tostring(kind or "") end
    local b = P.normalizeBuild(build)
    local zh = lang ~= "en"

    local maxLv = math.max(b.p, b.a, b.b, b.m)
    local suffix = ""
    if b.p >= 4 and b.a >= 4 and b.b >= 4 and b.m >= 4 then
        suffix = "EX"
    elseif maxLv > 0 then
        if b.p == maxLv then suffix = b.p >= 4 and "X" or "H"
        elseif b.b == maxLv then suffix = "L"
        elseif b.a == maxLv then suffix = "R"
        else suffix = "C" end
    end
    local modelCode = def.code .. "-" .. tostring(maxLv) .. suffix

    local tags = {}
    local function pushMod(slotKey, id)
        local m = id and P.modules[slotKey][id]
        if m and #tags < 2 then tags[#tags + 1] = zh and m.tagZh or m.tagEn end
    end
    pushMod("slotA", b.slotA)
    pushMod("slotC", b.slotC)
    if #tags < 2 then pushMod("slotB", b.slotB) end

    if #tags == 0 then
        if maxLv == 0 then
            tags[1] = zh and "制式" or "Stock"
        elseif b.p == maxLv then
            tags[1] = zh and (b.p >= 4 and "奥药" or "重药") or (b.p >= 4 and "Arc-Charge" or "Hot-Load")
        elseif b.b == maxLv then
            tags[1] = zh and "精管" or "Long-Barrel"
        elseif b.a == maxLv then
            tags[1] = zh and "速射" or "Rapid"
        else
            tags[1] = zh and "高容" or "Extended"
        end
    end

    if zh then
        local bodyName = (#tags >= 2) and def.shortZh or def.zh
        return modelCode .. " " .. table.concat(tags, "") .. bodyName
    end
    return modelCode .. " " .. table.concat(tags, " ") .. " " .. def.shortEn
end

-- === 7. Tactical Procedural 5-Layer Visual Descriptor (Zero Disk I/O!) ===
local function tierBucket(lv)
    if lv >= 4 then return 3 end
    if lv >= 2 then return 2 end
    return 1
end

local actionColors = {
    [1] = { 0.55, 0.60, 0.68, 1.0 }, -- Lv0-1 Dark tactical steel
    [2] = { 0.86, 0.83, 0.76, 1.0 }, -- Lv2-3 Tactical ceramic grey/tan
    [3] = { 0.98, 0.80, 0.36, 1.0 }, -- Lv4-5 Metaceramic gold accent
}

local glowPalettes = {
    prop_bio = { 0.32, 0.92, 0.56 },
    prop_arc = { 0.75, 0.48, 1.00 },
}
for _, id in ipairs(P.moduleOrder.slotA) do
    local mod = P.modules.slotA[id]
    if mod and mod.glow then glowPalettes[id] = mod.glow end
end

local worldSpritesBaked = false

-- Pre-bakes virtual in-memory tinted action/glow sprites at OnModInit using
-- Noita's built-in ModImage API (zero disk writes, Workshop compliant, <3 ms).
function P.bakeWorldSprites()
    if worldSpritesBaked or not (ModImageMakeEditable and ModImageGetPixel and ModImageSetPixel) then return false end
    local function packABGR(r, g, b, a)
        return a * 16777216 + b * 65536 + g * 256 + r
    end
    local function scanMask(path)
        local id, w, h = ModImageMakeEditable(path, 0, 0)
        if not id or id == 0 or not w or w <= 0 or not h or h <= 0 then return nil end
        local pts = {}
        for y = 0, h - 1 do
            for x = 0, w - 1 do
                local c = ModImageGetPixel(id, x, y)
                local a = math.floor(c / 16777216) % 256
                if a > 0 then
                    -- Grayscale mask: read G channel (immune to R/B swaps)
                    local lum = math.floor(c / 256) % 256
                    pts[#pts + 1] = { x, y, lum / 255, a }
                end
            end
        end
        return pts, w, h
    end
    local function bake(dstPath, pts, w, h, rgb)
        local dst = ModImageMakeEditable(dstPath, w, h)
        if not dst or dst == 0 then return end
        local cr, cg, cb = rgb[1] * 255, rgb[2] * 255, rgb[3] * 255
        for i = 1, #pts do
            local p = pts[i]
            local lum = p[3]
            local r = math.min(255, math.floor(cr * lum + 0.5))
            local g = math.min(255, math.floor(cg * lum + 0.5))
            local b = math.min(255, math.floor(cb * lum + 0.5))
            ModImageSetPixel(dst, p[1], p[2], packABGR(r, g, b, p[4]))
        end
    end
    for _, kind in ipairs(P.order) do
        local shortId = P.chassis[kind].shortId
        local actPts, aw, ah = scanMask(spriteRoot .. shortId .. "_action.png")
        if actPts then
            for tier = 1, 3 do
                bake(spriteRoot .. "_tinted/" .. shortId .. "_action_" .. tier .. ".png", actPts, aw, ah, actionColors[tier])
            end
        end
        local glowPts, gw, gh = scanMask(spriteRoot .. shortId .. "_glow.png")
        if glowPts then
            for key, rgb in pairs(glowPalettes) do
                bake(spriteRoot .. "_tinted/" .. shortId .. "_glow_" .. key .. ".png", glowPts, gw, gh, rgb)
            end
        end
    end
    worldSpritesBaked = true
    return true
end

function P.layers(kind, build)
    if type(kind) == "table" then
        build = kind.build
        kind = kind.kind
    end
    local def = P.chassis[kind]
    if not def then return {}, 0, 0 end
    local b = P.normalizeBuild(build)
    local id = def.shortId
    local an = def.anchors
    local bTier = tierBucket(b.b)
    local mTier = tierBucket(b.m)
    local aTier = tierBucket(b.a)
    local ac = actionColors[aTier]
    local actRaw = spriteRoot .. id .. "_action.png"
    local actWorld = worldSpritesBaked and (spriteRoot .. "_tinted/" .. id .. "_action_" .. aTier .. ".png") or actRaw

    local cw, ch = def.canvasW or 112, def.canvasH or 56
    local list = {
        { id = "mag",    image = spriteRoot .. id .. "_mag_" .. mTier .. ".png",    ox = 0, oy = 0, w = cw, h = ch, r = 1, g = 1, b = 1, a = 1, dz = 0.00 },
        { id = "barrel", image = spriteRoot .. id .. "_barrel_" .. bTier .. ".png", ox = 0, oy = 0, w = cw, h = ch, r = 1, g = 1, b = 1, a = 1, dz = -0.01 },
        { id = "base",   image = spriteRoot .. id .. "_base.png",                   ox = 0, oy = 0, w = cw, h = ch, r = 1, g = 1, b = 1, a = 1, dz = -0.02 },
        { id = "action", image = actRaw, worldImage = actWorld,                     ox = 0, oy = 0, w = cw, h = ch, r = ac[1], g = ac[2], b = ac[3], a = ac[4], dz = -0.03 },
    }

    -- Layer 5: Propellant + Slot A dynamic glow window
    local glowCol, glowAlpha, glowKey
    local modA = b.slotA and P.modules.slotA[b.slotA]
    if modA and modA.glow then
        glowCol = modA.glow
        glowKey = modA.id
        glowAlpha = b.p >= 4 and 1.0 or (b.p >= 2 and 0.90 or 0.78)
    elseif b.p >= 4 then
        glowCol = glowPalettes.prop_arc
        glowKey = "prop_arc"
        glowAlpha = 0.95
    elseif b.p >= 2 then
        glowCol = glowPalettes.prop_bio
        glowKey = "prop_bio"
        glowAlpha = 0.80
    end
    if glowCol then
        local glowRaw = spriteRoot .. id .. "_glow.png"
        local glowWorld = worldSpritesBaked and (spriteRoot .. "_tinted/" .. id .. "_glow_" .. glowKey .. ".png") or glowRaw
        list[#list + 1] = {
            id = "glow", image = glowRaw, worldImage = glowWorld,
            ox = 0, oy = 0, w = cw, h = ch,
            r = glowCol[1], g = glowCol[2], b = glowCol[3], a = glowAlpha, dz = -0.04,
            emissive = true,
        }
    end

    -- Layer 6a: Slot B Muzzle Addon (32x16) snapped to exact barrel tip!
    local muzzleX = an.muzzleX[bTier]
    local tipX = muzzleX + 2
    local modB = b.slotB and P.modules.slotB[b.slotB]
    if modB and modB.muzzleAddon then
        list[#list + 1] = {
            id = "muzzle", image = spriteRoot .. modB.muzzleAddon,
            ox = muzzleX, oy = an.muzzleY - 8, w = 32, h = 16,
            r = 1, g = 1, b = 1, a = 1, dz = -0.05,
        }
        tipX = muzzleX + (modB.id == "ballistics_suppressor" and 28 or (modB.muzzleAddon == "addon_muzzle_rail.png" and 29 or 21))
    end

    -- Layer 6b: Slot C Tactical Addon (32x20) snapped to underbarrel or receiver side
    local modC = b.slotC and P.modules.slotC[b.slotC]
    if modC and modC.addon then
        local ox, oy
        if modC.addonMount == "under" then
            ox, oy = an.underX - 16, an.underY - 1
        else
            ox, oy = an.sideX - 16, an.sideY - 10
        end
        list[#list + 1] = {
            id = "tactical", image = spriteRoot .. modC.addon,
            ox = ox, oy = oy, w = 32, h = 20,
            r = 1, g = 1, b = 1, a = 1, dz = -0.06,
        }
    end

    return list, tipX, an.muzzleY, glowCol
end

-- Mounts all 5-7 layered SpriteComponents onto a world/held primary weapon entity
-- at 0.18x lossless scale (matching Noita's handheld proportion) and aligns shoot_pos
-- strictly behind player_arm_r so the character's hand grips in front of the weapon.
function P.applyVisual(entity, kind, build)
    if not entity or entity == 0 then return end
    local def = P.chassis[kind]
    if not def then return end
    local an = def.anchors
    local scale = def.worldScale or 0.18
    local layerList, tipX, muzzleY = P.layers(kind, build)

    -- Hide single fallback SpriteComponent and strip any previous layered sprites.
    if EntityGetComponentIncludingDisabled then
        for _, comp in ipairs(EntityGetComponentIncludingDisabled(entity, "SpriteComponent") or {}) do
            if ComponentHasTag and ComponentHasTag(comp, "nh_primary_layer") then
                if EntityRemoveComponent then EntityRemoveComponent(entity, comp) end
            else
                ComponentSetValue2(comp, "visible", false)
            end
        end
    else
        local baseSprite = EntityGetFirstComponentIncludingDisabled(entity, "SpriteComponent")
        if baseSprite then ComponentSetValue2(baseSprite, "visible", false) end
    end

    if EntityAddComponent2 then
        for _, L in ipairs(layerList) do
            EntityAddComponent2(entity, "SpriteComponent", {
                _tags = "enabled_in_hand,enabled_in_world,nh_primary_layer",
                image_file = L.worldImage or L.image,
                offset_x = an.gripX - L.ox,
                offset_y = an.gripY - L.oy,
                has_special_scale = true,
                special_scale_x = scale,
                special_scale_y = scale,
                alpha = L.a or 1,
                emissive = L.emissive == true,
                z_index = 0.595 + (L.dz or 0) * 0.05,
                update_transform = true,
                update_transform_rotation = true,
            })
        end
    end

    local hotspot = EntityGetFirstComponentIncludingDisabled(entity, "HotspotComponent", "shoot_pos")
    if hotspot then
        ComponentSetValue2(hotspot, "offset", (tipX - an.gripX) * scale, (muzzleY - an.gripY) * scale)
    end
end

-- === 8. Item Record Factory, Validation & Entity Serialization ===
function P.item(kind, build, opts)
    local def = P.chassis[kind]
    if not def then return nil end
    local b = P.normalizeBuild(build)
    local st = P.stats(kind, b)
    opts = opts or {}
    return {
        kind = kind,
        name = "$nh_hideout_" .. kind,
        icon = def.icon,
        rounds = opts.rounds ~= nil and opts.rounds or st.magazine,
        ammoCarry = opts.ammoCarry or 0,
        build = b,
        looted = opts.looted and true or nil,
    }
end

function P.valid(item)
    if type(item) ~= "table" or not P.chassis[item.kind] then return false end
    if item.count ~= nil and item.count ~= 1 then return false end
    if item.reserve ~= nil or item.remaining ~= nil then return false end
    if not P.validBuild(item.build) then return false end
    local st = P.stats(item.kind, item.build)
    if not whole(item.rounds) or item.rounds > st.magazine then return false end
    local carry = item.ammoCarry or 0
    if type(carry) ~= "number" or carry < 0 or carry >= st.ammoRatio + 0.001 then return false end
    if item.looted ~= nil and type(item.looted) ~= "boolean" then return false end
    return true
end

function P.encodeGene(build)
    local b = P.normalizeBuild(build)
    return table.concat({
        tostring(b.p), tostring(b.a), tostring(b.b), tostring(b.m),
        b.slotA or "", b.slotB or "", b.slotC or "",
    }, "|")
end

function P.decodeGene(raw)
    if type(raw) ~= "string" or raw == "" then return P.normalizeBuild(nil) end
    local parts = {}
    local start = 1
    while true do
        local sep = raw:find("|", start, true)
        if not sep then
            parts[#parts + 1] = raw:sub(start)
            break
        end
        parts[#parts + 1] = raw:sub(start, sep - 1)
        start = sep + 1
    end
    return P.normalizeBuild({
        p = tonumber(parts[1]) or 0,
        a = tonumber(parts[2]) or 0,
        b = tonumber(parts[3]) or 0,
        m = tonumber(parts[4]) or 0,
        slotA = parts[5] ~= "" and parts[5] or nil,
        slotB = parts[6] ~= "" and parts[6] or nil,
        slotC = parts[7] ~= "" and parts[7] or nil,
    })
end

function P.kindOf(entity)
    if not entity or entity == 0 then return nil end
    for _, kind in ipairs(P.order) do
        if EntityHasTag(entity, "noita_hideout_" .. kind) then return kind end
    end
    return nil
end

function P.capture(entity)
    local kind = P.kindOf(entity)
    if not kind then return nil, "Unknown primary weapon." end
    local geneComp = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_primary_gene")
    local build = P.decodeGene(geneComp and ComponentGetValue2(geneComp, "value_string") or "")
    local looted = geneComp and ComponentGetValue2(geneComp, "value_bool") == true or nil
    local st = P.stats(kind, build)
    local magComp = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_magazine")
    local rounds = magComp and ComponentGetValue2(magComp, "value_int") or st.magazine
    local carry = magComp and ComponentGetValue2(magComp, "value_float") or 0
    if not whole(rounds) then rounds = st.magazine end
    rounds = math.max(0, math.min(st.magazine, rounds))
    if type(carry) ~= "number" or carry < 0 or carry >= st.ammoRatio then carry = 0 end
    return P.item(kind, build, { rounds = rounds, ammoCarry = carry, looted = looted })
end

function P.restore(record, x, y)
    if not P.valid(record) then return nil, "Invalid primary weapon record." end
    local def = P.chassis[record.kind]
    local entity = EntityLoad(def.file, x or 0, y or 0)
    if not entity or entity == 0 then return nil, "Could not restore primary weapon." end
    local geneComp = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_primary_gene")
        or EntityAddComponent2(entity, "VariableStorageComponent", { _tags = "nh_primary_gene", name = "nh_primary_gene" })
    if geneComp then
        ComponentSetValue2(geneComp, "value_string", P.encodeGene(record.build))
        ComponentSetValue2(geneComp, "value_bool", record.looted == true)
    end
    local magComp = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_magazine")
        or EntityAddComponent2(entity, "VariableStorageComponent", { _tags = "nh_magazine", name = record.kind })
    if magComp then
        ComponentSetValue2(magComp, "name", record.kind)
        ComponentSetValue2(magComp, "value_int", record.rounds or 0)
        ComponentSetValue2(magComp, "value_float", record.ammoCarry or 0)
    end
    local ability = EntityGetFirstComponentIncludingDisabled(entity, "AbilityComponent")
    if ability then
        local st = P.stats(record.kind, record.build)
        ComponentSetValue2(ability, "mana_max", st.magazine)
        ComponentSetValue2(ability, "mana", record.rounds or st.magazine)
    end
    P.applyVisual(entity, record.kind, record.build)
    return entity
end

function P.registerItems()
    if not NHTransfers or not NHTransfers.registerItem then return end
    for _, kind in ipairs(P.order) do
        local tag = "noita_hideout_" .. kind
        NHTransfers.registerItem(kind, function(entity)
            return EntityHasTag(entity, tag)
        end, {
            warehouseCategory = "wand",
            capture = P.capture,
            restore = P.restore,
        })
    end
end

-- === 9. Random Looted Primary Generator (Military / Classified Containers & Airship Safe) ===
local stdSlotA, metaSlotA = {}, {}
for _, id in ipairs(P.moduleOrder.slotA) do
    if P.modules.slotA[id].tier == "meta" then metaSlotA[#metaSlotA + 1] = id else stdSlotA[#stdSlotA + 1] = id end
end
local stdSlotB, metaSlotB = {}, {}
for _, id in ipairs(P.moduleOrder.slotB) do
    if P.modules.slotB[id].tier == "meta" then metaSlotB[#metaSlotB + 1] = id else stdSlotB[#stdSlotB + 1] = id end
end

function P.generateLoot(tier, rng)
    local nextRand = rng or math.random
    local function pick(arr) return arr[math.floor(nextRand() * #arr) + 1] end
    local kind = pick(P.order)
    local high = tier == "classified" or tier == "airship"
    local budget = high and (5 + math.floor(nextRand() * 4)) or (3 + math.floor(nextRand() * 4)) -- 5..8 or 3..6
    local b = { p = 0, a = 0, b = 0, m = 0 }
    local keys = { "p", "a", "b", "m" }
    local lv3Count = 0
    for _ = 1, budget do
        local chosen
        for _ = 1, 8 do
            local k = pick(keys)
            local cap = (lv3Count >= 1) and 2 or 3
            if b[k] < cap then chosen = k; break end
        end
        if not chosen then break end
        b[chosen] = b[chosen] + 1
        if b[chosen] >= 3 then lv3Count = lv3Count + 1 end
    end
    if high then
        if nextRand() < 0.70 then b.slotA = pick(nextRand() < 0.30 and metaSlotA or stdSlotA) end
        if nextRand() < 0.55 then b.slotB = pick(nextRand() < 0.25 and metaSlotB or stdSlotB) end
        if nextRand() < 0.18 then b.slotC = pick(P.moduleOrder.slotC) end
    else
        if nextRand() < 0.45 then
            if nextRand() < 0.60 then b.slotA = pick(stdSlotA) else b.slotB = pick(stdSlotB) end
        end
    end
    return P.item(kind, b, { looted = true })
end

-- === 10. Concise Tooltip / Spec Summary Lines ===
function P.summaryLines(item, lang)
    if type(item) ~= "table" or not P.chassis[item.kind] then return {} end
    local zh = lang ~= "en"
    local st = P.stats(item.kind, item.build)
    local b = st.build
    local q = P.quality(b)
    local lines = {}
    lines[#lines + 1] = string.format(
        zh and "%s · 弹药%d / 枪机%d / 枪管%d / 弹匣%d" or "%s | Prop %d / Act %d / Brl %d / Mag %d",
        zh and q.zh or q.en, b.p, b.a, b.b, b.m
    )
    local dmgTxt = st.pellets > 1
        and string.format(zh and "%g×%d" or "%gx%d", st.damage, st.pellets)
        or string.format("%g", st.damage)
    lines[#lines + 1] = string.format(
        zh and "威力 %s · 射速 %d/分 · 穿透 %d · 弹匣 %d/%d (1:%g)"
            or "DMG %s | %d RPM | Pierce %d | Mag %d/%d (1:%g)",
        dmgTxt, st.rpm, st.pierce, item.rounds or st.magazine, st.magazine, st.ammoRatio
    )
    lines[#lines + 1] = string.format(
        zh and "散布 %.1f° · 上跳 %.1f° · 初速 %d" or "Spread %.1f deg | Climb %.1f deg | Vel %d",
        st.baseSpread, st.shotClimb, st.speed
    )
    for _, slotKey in ipairs(P.slots) do
        local id = b[slotKey]
        if id then
            local m = P.modules[slotKey][id]
            local label = slotKey == "slotA" and (zh and "弹头" or "Core")
                or (slotKey == "slotB" and (zh and "弹道" or "Ball.") or (zh and "右键" or "RMB"))
            lines[#lines + 1] = label .. (zh and " · " or " | ") .. (zh and m.zh or m.en)
        end
    end
    local _, _, fee = P.buildCost(item.kind, b)
    if item.looted then
        lines[#lines + 1] = string.format(
            zh and "野外成品枪 · 拆解台 %d 金无损拆解" or "Field loot | %dg lossless salvage at bench",
            fee or 10
        )
    else
        lines[#lines + 1] = string.format(
            zh and "拆解台无损返料工费：%d 金" or "Bench lossless salvage fee: %dg",
            fee or 10
        )
    end
    return lines
end

NHPrimaryWeapons = P
return P
