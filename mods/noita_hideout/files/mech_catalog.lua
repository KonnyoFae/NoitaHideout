-- Armored Core V x Titanfall Modular Mech Catalog (Stage 1: Data & EN Output Model).
-- 5 Chassis Slots (body, arms, legs, booster, core) + 3 Armament Slots
-- (handPrimary, handBay, shoulder). Arms and Hand Weapons are strictly decoupled
-- so any arm frame pairs cleanly with any hand weapon, and handBay reuses the
-- exact same standalone weapon sprite when holstered behind the shoulder.
--
-- Font safety: ZERO forbidden notosans_zhcn glyphs in ZH strings.

local M = {
    chassisSlots = { "body", "arms", "legs", "booster", "core" },
    weaponSlots = { "handPrimary", "handBay", "shoulder" },
    allSlots = { "body", "arms", "legs", "booster", "core", "handPrimary", "handBay", "shoulder" },
    requiredSlots = { body = true, arms = true, legs = true, booster = true, core = true, handPrimary = true },
    categories = { "body", "arms", "legs", "booster", "core", "hand_weapon", "shoulder" },
    slotToCategory = {
        body = "body",
        arms = "arms",
        legs = "legs",
        booster = "booster",
        core = "core",
        handPrimary = "hand_weapon",
        handBay = "hand_weapon",
        shoulder = "shoulder",
    },
    slotLabels = {
        body = { zh = "机身", en = "Body" },
        arms = { zh = "手部", en = "Arms" },
        legs = { zh = "腿部", en = "Legs" },
        booster = { zh = "推进器", en = "Booster" },
        core = { zh = "动力核心", en = "Power Core" },
        handPrimary = { zh = "主手武器", en = "Primary Hand" },
        handBay = { zh = "肩挂备用武", en = "Bay Hand" },
        shoulder = { zh = "肩部固定武", en = "Shoulder Unit" },
    },
    categoryLabels = {
        body = { zh = "机身", en = "Body" },
        arms = { zh = "手部", en = "Arms" },
        legs = { zh = "腿部", en = "Legs" },
        booster = { zh = "推进器", en = "Booster" },
        core = { zh = "动力核心", en = "Power Core" },
        hand_weapon = { zh = "手部武器", en = "Hand Weapon" },
        shoulder = { zh = "肩部武器", en = "Shoulder Weapon" },
    },
    logisticsPacks = { "supply_logistics", "strike_logistics", "reinforcement_logistics", "intel_logistics" },
    emergencyLogisticsEach = 10,
    surplusMaxRatio = 0.50,
    surplusEnRegenSlope = 1.40,
    surplusCruiseDrainSlope = 0.60,
    surplusCooldownSlope = 1.00,
    parts = {},
    byCategory = {},
    order = {},
}

for _, cat in ipairs(M.categories) do
    M.byCategory[cat] = {}
end

local function round2(n)
    return math.floor(n * 100 + 0.5) / 100
end

local function round1(n)
    return math.floor(n * 10 + 0.5) / 10
end

local function register(def)
    assert(def.id and def.category and M.byCategory[def.category], "Invalid mech part definition")
    assert(not M.parts[def.id], "Duplicate mech part id: " .. tostring(def.id))
    def.tier = def.tier or 1
    def.enLoad = def.enLoad or 0
    def.unlockCost = def.unlockCost or {}
    def.craftCost = def.craftCost or {}
    M.parts[def.id] = def
    M.order[#M.order + 1] = def.id
    local list = M.byCategory[def.category]
    list[#list + 1] = def
    return def
end

-- === 1. Body Frames (Chassis Slot 1: Armor / Shield / Q Body Active) ===
register({
    id = "body_recon",
    category = "body",
    tier = 1,
    zh = "轻装机身 猎隼",
    en = "Recon Body Falcon",
    shortZh = "猎隼机身",
    shortEn = "Falcon",
    armor = 600,
    shield = 250,
    shieldRegen = 26,
    enLoad = 14,
    active = {
        id = "optical_camo",
        zh = "光学迷彩",
        en = "Optical Camo",
        descZh = "进入 8 秒光学隐身并大幅降低敌方仇恨，附带主动穿墙扫描标记。",
        descEn = "8s optical cloak with reduced aggro and wall-piercing target scan.",
        duration = 8.0,
        cooldown = 24.0,
    },
    unlockCost = { mat_metametal = 2, mat_metaceramic = 2, essence_force = 40 },
    craftCost = { mat_metal = 24, mat_ceramic = 18, mat_resin = 16 },
    anchors = { waist = { 34, 54 }, shoulderPivot = { 22, 25 }, bayMount = { 16, 22 }, shoulderMount = { 22, 12 }, boosterMount = { 13, 34 } },
    sprite = "mods/noita_hideout/files/mech/body_recon.png",
})

register({
    id = "body_vanguard",
    category = "body",
    tier = 2,
    zh = "均衡机身 先锋",
    en = "Assault Body Vanguard",
    shortZh = "先锋机身",
    shortEn = "Vanguard",
    armor = 950,
    shield = 380,
    shieldRegen = 32,
    enLoad = 20,
    active = {
        id = "electric_smoke",
        zh = "电子反制烟雾",
        en = "Electric Smoke",
        descZh = "释放 6 秒电离烟雾，清除周边敌方弹幕，烟内减伤 45% 并电击近身敌人。",
        descEn = "6s ionized smoke screen clearing projectiles, 45% mitigation and shock.",
        duration = 6.0,
        cooldown = 22.0,
    },
    unlockCost = { mat_metametal = 4, mat_metaceramic = 4, arcane_scrap = 3, essence_high_energy = 70 },
    craftCost = { mat_metal = 36, mat_ceramic = 30, mat_resin = 22, mat_metametal = 1 },
    anchors = { waist = { 32, 54 }, shoulderPivot = { 24, 25 }, bayMount = { 15, 21 }, shoulderMount = { 22, 12 }, boosterMount = { 12, 34 } },
    sprite = "mods/noita_hideout/files/mech/body_vanguard.png",
})

register({
    id = "body_bastion",
    category = "body",
    tier = 3,
    zh = "重装机身 堡垒",
    en = "Heavy Body Bastion",
    shortZh = "堡垒机身",
    shortEn = "Bastion",
    armor = 1450,
    shield = 520,
    shieldRegen = 38,
    enLoad = 28,
    active = {
        id = "reactive_armor",
        zh = "反应装甲过载",
        en = "Reactive Overdrive",
        descZh = "7 秒内获得 60% 全伤害减免与完全霸体，结束时释放环形反震冲击波。",
        descEn = "7s of 60% damage mitigation and poise, discharging a radial blast wave.",
        duration = 7.0,
        cooldown = 26.0,
    },
    unlockCost = { mat_metametal = 7, mat_metaceramic = 6, container_scrap = 4, essence_creation = 110 },
    craftCost = { mat_metal = 52, mat_ceramic = 44, mat_resin = 28, mat_metametal = 2, mat_metaceramic = 1 },
    anchors = { waist = { 32, 54 }, shoulderPivot = { 25, 24 }, bayMount = { 15, 21 }, shoulderMount = { 23, 11 }, boosterMount = { 12, 33 } },
    sprite = "mods/noita_hideout/files/mech/body_bastion.png",
})

-- === 2. Arm Frames (Chassis Slot 2: Decoupled Mechanical Arm + RMB Arm Active) ===
register({
    id = "arms_marksman",
    category = "arms",
    tier = 1,
    zh = "稳控机械臂 准星",
    en = "Precision Arms Reticle",
    shortZh = "准星臂",
    shortEn = "Reticle",
    spreadMult = 0.75,
    reloadMult = 0.82,
    meleeMult = 1.0,
    enLoad = 12,
    active = {
        id = "fire_control_lock",
        zh = "精密射控锁稳",
        en = "Fire-Control Lock",
        descZh = "5 秒内散布缩减 65%、后坐归零、手部武器穿透 +1。",
        descEn = "5s precision lock: -65% spread, zero recoil, +1 hand-weapon pierce.",
        duration = 5.0,
        cooldown = 14.0,
    },
    unlockCost = { mat_metametal = 2, mat_metaceramic = 2, essence_force = 35 },
    craftCost = { mat_metal = 20, mat_ceramic = 20, mat_resin = 12 },
    anchors = { shoulderPivot = { 24, 18 }, handGrip = { 50, 42 } },
    sprite = "mods/noita_hideout/files/mech/arms_marksman.png",
    armScale = 0.88,
})

register({
    id = "arms_vortex",
    category = "arms",
    tier = 2,
    zh = "偏转机械臂 漩涡",
    en = "Deflector Arms Vortex",
    shortZh = "漩涡臂",
    shortEn = "Vortex",
    spreadMult = 0.90,
    reloadMult = 0.90,
    meleeMult = 1.15,
    enLoad = 18,
    active = {
        id = "vortex_shield",
        zh = "漩涡偏转盾",
        en = "Vortex Shield",
        descZh = "按住展开引力力场捕获前方弹幕，松开右键反向聚焦轰回敌群。",
        descEn = "Hold to trap incoming projectiles in a grav-field, release to hurl back.",
        duration = 3.5,
        cooldown = 12.0,
    },
    unlockCost = { mat_metametal = 3, mat_metaceramic = 4, arcane_scrap = 4, essence_force = 80 },
    craftCost = { mat_metal = 30, mat_ceramic = 28, mat_resin = 18, arcane_scrap = 1 },
    anchors = { shoulderPivot = { 24, 18 }, handGrip = { 50, 43 } },
    sprite = "mods/noita_hideout/files/mech/arms_vortex.png",
    armScale = 0.88,
})

register({
    id = "arms_piledriver",
    category = "arms",
    tier = 2,
    zh = "格斗机械臂 碎岩",
    en = "Brawler Arms Piledriver",
    shortZh = "碎岩臂",
    shortEn = "Piledriver",
    spreadMult = 1.0,
    reloadMult = 0.95,
    meleeMult = 1.75,
    enLoad = 16,
    active = {
        id = "piledriver_strike",
        zh = "高频打桩重拳",
        en = "Piledriver Strike",
        descZh = "前冲挥出高频穿甲打桩重拳，造成巨额近战爆发并直接击碎厚岩壁。",
        descEn = "Lunge with a high-frequency armored pilebunker shattering rock and foes.",
        duration = 0.5,
        cooldown = 8.0,
    },
    unlockCost = { mat_metametal = 5, mat_metaceramic = 2, container_scrap = 2, essence_high_energy = 70 },
    craftCost = { mat_metal = 34, mat_ceramic = 22, mat_bioactive = 14, mat_metametal = 1 },
    anchors = { shoulderPivot = { 24, 18 }, handGrip = { 50, 43 } },
    sprite = "mods/noita_hideout/files/mech/arms_piledriver.png",
    armScale = 0.88,
})

-- === 3. Legs / Lower Chassis (Chassis Slot 3: Ground Mobility, Wall-Kick, Terrain Break) ===
register({
    id = "legs_biped",
    category = "legs",
    tier = 1,
    zh = "标准二足 行者",
    en = "Bipedal Legs Strider",
    shortZh = "行者二足",
    shortEn = "Strider",
    legType = "biped",
    moveSpeed = 1.00,
    jumpPower = 1.00,
    armorBonus = 0,
    dashCharges = 2,
    hoverCostMult = 1.00,
    airSpreadMult = 1.00,
    terrainCrush = 1,
    dashBreakPower = 2,
    wallKick = true,
    hazardImmune = false,
    enLoad = 14,
    traitZh = "贴墙蹬跳 / 2 冲刺格 / 标准步行碾压与冲刺破障",
    traitEn = "Boost-Drive wall kick | 2 dashes | Standard crush & dash breach",
    unlockCost = { mat_metametal = 2, mat_metaceramic = 2, essence_creation = 35 },
    craftCost = { mat_metal = 24, mat_ceramic = 18, mat_resin = 14 },
    anchors = { waist = { 32, 12 }, feetY = 62 },
    sprite = "mods/noita_hideout/files/mech/legs_biped_idle.png",
    animXml = "mods/noita_hideout/files/mech/legs_biped.xml",
})

register({
    id = "legs_quad",
    category = "legs",
    tier = 2,
    zh = "重型四足 蛛盾",
    en = "Tetrapod Legs Arachnid",
    shortZh = "蛛盾四足",
    shortEn = "Arachnid",
    legType = "quad",
    moveSpeed = 0.88,
    jumpPower = 0.92,
    armorBonus = 200,
    dashCharges = 2,
    hoverCostMult = 0.50,
    airSpreadMult = 0.60,
    terrainCrush = 1,
    dashBreakPower = 2,
    wallKick = false,
    hazardImmune = false,
    enLoad = 20,
    traitZh = "高空悬停省能 50% / 空中架枪稳态减散布 40% / +200 装甲",
    traitEn = "-50% hover EN | -40% airborne spread | +200 armor",
    unlockCost = { mat_metametal = 4, mat_metaceramic = 4, container_scrap = 3, essence_force = 75 },
    craftCost = { mat_metal = 36, mat_ceramic = 30, mat_resin = 20, mat_metaceramic = 1 },
    anchors = { waist = { 32, 14 }, feetY = 61 },
    sprite = "mods/noita_hideout/files/mech/legs_quad_idle.png",
    animXml = "mods/noita_hideout/files/mech/legs_quad.xml",
})

register({
    id = "legs_tank",
    category = "legs",
    tier = 3,
    zh = "坦克履带 巨无霸",
    en = "Tank Treads Behemoth",
    shortZh = "巨无霸履带",
    shortEn = "Behemoth",
    legType = "tank",
    moveSpeed = 0.95,
    jumpPower = 0.55,
    armorBonus = 480,
    dashCharges = 1,
    hoverCostMult = 1.45,
    airSpreadMult = 0.85,
    terrainCrush = 2,
    dashBreakPower = 3,
    wallKick = false,
    hazardImmune = true,
    enLoad = 24,
    traitZh = "+480 装甲 / 步行重碾压 / 2.2倍冲刺破墙撞击 / 免疫地面毒火池",
    traitEn = "+480 armor | Heavy walk crush | 2.2x dash breach | Ground hazard immunity",
    unlockCost = { mat_metametal = 7, mat_metaceramic = 5, container_scrap = 4, essence_creation = 110 },
    craftCost = { mat_metal = 54, mat_ceramic = 38, mat_resin = 24, mat_metametal = 2, mat_metaceramic = 1 },
    anchors = { waist = { 32, 25 }, feetY = 51 },
    sprite = "mods/noita_hideout/files/mech/legs_tank_idle.png",
    animXml = "mods/noita_hideout/files/mech/legs_tank.xml",
})

-- === 4. Boosters (Chassis Slot 4: Flight, Dash Speed, Cruise Mode) ===
register({
    id = "boost_gale",
    category = "booster",
    tier = 1,
    zh = "突进推进器 疾风",
    en = "Sprint Booster Gale",
    shortZh = "疾风推",
    shortEn = "Gale",
    hoverThrust = 1.00,
    hoverEnPerSec = 24,
    dashSpeed = 1.30,
    dashCooldown = 3.2,
    cruiseSpeedMult = 2.20,
    cruiseEnRatio = 0.34,
    dashBreakBonus = 0,
    enLoad = 14,
    traitZh = "最短冲刺回复 / 2.2倍巡航最高极速",
    traitEn = "Fastest dash recharge | 2.2x top cruise flight speed",
    unlockCost = { mat_metametal = 2, arcane_scrap = 2, essence_high_energy = 40 },
    craftCost = { mat_metal = 18, mat_ceramic = 16, mat_bioactive = 18 },
    anchors = { mount = { 38, 24 }, nozzle = { 10, 34 } },
    sprite = "mods/noita_hideout/files/mech/boost_gale.png",
})

register({
    id = "boost_skystride",
    category = "booster",
    tier = 2,
    zh = "长效推进器 长空",
    en = "Endurance Booster Skystride",
    shortZh = "长空推",
    shortEn = "Skystride",
    hoverThrust = 1.12,
    hoverEnPerSec = 18,
    dashSpeed = 1.05,
    dashCooldown = 4.0,
    cruiseSpeedMult = 1.90,
    cruiseEnRatio = 0.22,
    dashBreakBonus = 0,
    enLoad = 16,
    traitZh = "超低悬停与巡航能耗（巡航仅 22%）/ 跨图续航王",
    traitEn = "Ultra-low hover & cruise drain (22%) for long biome crossings",
    unlockCost = { mat_metaceramic = 4, arcane_scrap = 4, container_scrap = 2, essence_force = 75 },
    craftCost = { mat_metal = 24, mat_ceramic = 28, mat_bioactive = 24, arcane_scrap = 1 },
    anchors = { mount = { 38, 25 }, nozzle = { 10, 34 } },
    sprite = "mods/noita_hideout/files/mech/boost_skystride.png",
})

register({
    id = "boost_breaker",
    category = "booster",
    tier = 3,
    zh = "破城推进器 破城",
    en = "Siege Booster Breaker",
    shortZh = "破城推",
    shortEn = "Breaker",
    hoverThrust = 1.35,
    hoverEnPerSec = 26,
    dashSpeed = 1.20,
    dashCooldown = 3.8,
    cruiseSpeedMult = 2.00,
    cruiseEnRatio = 0.30,
    dashBreakBonus = 1,
    enLoad = 22,
    traitZh = "重机强力爬升 / 冲刺额外破障冲击波与落地重震",
    traitEn = "High-lift heavy thrust | Bonus dash breach wave & slam shockwave",
    unlockCost = { mat_metametal = 6, arcane_scrap = 5, container_scrap = 4, essence_high_energy = 105 },
    craftCost = { mat_metal = 40, mat_ceramic = 32, mat_bioactive = 30, mat_metametal = 1, arcane_scrap = 1 },
    anchors = { mount = { 38, 24 }, nozzle = { 8, 36 } },
    sprite = "mods/noita_hideout/files/mech/boost_breaker.png",
})

-- === 5. Power Cores (Chassis Slot 5: EN Output Cap, EN Pool & Regen, C Core Ultimate) ===
register({
    id = "core_pulse",
    category = "core",
    tier = 1,
    zh = "机动核心 轻脉",
    en = "Agility Core Pulse",
    shortZh = "轻脉核",
    shortEn = "Pulse",
    outputCap = 105,
    enMax = 100,
    enRegen = 28,
    enLoad = 0,
    coreAbility = {
        id = "overdrive_core",
        zh = "超频核心",
        en = "Overdrive Core",
        descZh = "12 秒内无限 EN、射速 +35%、全部主动技能与肩武冷却翻倍加速。",
        descEn = "12s infinite EN, +35% fire rate, and 2x active/shoulder cooldown speed.",
        duration = 12.0,
        chargeNeeded = 100,
    },
    unlockCost = { arcane_scrap = 3, container_scrap = 2, essence_high_energy = 50 },
    craftCost = { mat_metal = 20, mat_ceramic = 20, mat_bioactive = 20, arcane_scrap = 1 },
})

register({
    id = "core_ares",
    category = "core",
    tier = 2,
    zh = "全能核心 战神",
    en = "Combat Core Ares",
    shortZh = "战神核",
    shortEn = "Ares",
    outputCap = 135,
    enMax = 125,
    enRegen = 24,
    enLoad = 0,
    coreAbility = {
        id = "salvo_core",
        zh = "齐射核心",
        en = "Salvo Core",
        descZh = "3.5 秒内发射 24 发自动追踪鼠标方向的高爆微导弹覆盖战场。",
        descEn = "3.5s guided barrage launching 24 high-explosive tracking micro-missiles.",
        duration = 3.5,
        chargeNeeded = 100,
    },
    unlockCost = { mat_metametal = 4, arcane_scrap = 5, container_scrap = 4, essence_high_energy = 90 },
    craftCost = { mat_metal = 32, mat_ceramic = 30, mat_bioactive = 28, arcane_scrap = 2 },
})

register({
    id = "core_titan",
    category = "core",
    tier = 3,
    zh = "重装核心 泰坦炉",
    en = "Titan Reactor Core",
    shortZh = "泰坦炉",
    shortEn = "Titan",
    outputCap = 175,
    enMax = 150,
    enRegen = 20,
    enLoad = 0,
    coreAbility = {
        id = "laser_core",
        zh = "贯通激光核心",
        en = "Laser Core",
        descZh = "3.5 秒持续发射超高能贯通粒子主炮，熔穿路径一切常规岩体与敌人。",
        descEn = "3.5s continuous high-energy beam melting rock and piercing all targets.",
        duration = 3.5,
        chargeNeeded = 100,
    },
    unlockCost = { mat_metametal = 6, mat_metaceramic = 6, arcane_scrap = 7, container_scrap = 5, essence_high_energy = 140 },
    craftCost = { mat_metal = 46, mat_ceramic = 44, mat_bioactive = 38, arcane_scrap = 2, container_scrap = 2 },
})

-- === 6. Hand Weapons (Shared pool for handPrimary & handBay; standalone weapon art!) ===
register({
    id = "hw_vulcan",
    category = "hand_weapon",
    tier = 1,
    zh = "重型转管机炮 火神",
    en = "Rotary Autocannon Vulcan",
    shortZh = "火神机炮",
    shortEn = "Vulcan",
    enLoad = 14,
    ammoType = "ballistic",
    damage = 28,
    pellets = 1,
    rpm = 720,
    spread = 3.4,
    pierce = 0,
    magSize = 100,
    reserveMax = 400,
    ammoRegenPerSec = 14.0,
    reloadFrames = 96,
    noteZh = "高射速弹幕压制与清杂",
    noteEn = "High-ROF ballistic suppression",
    unlockCost = { mat_metametal = 2, essence_high_energy = 35 },
    craftCost = { mat_metal = 24, mat_resin = 16, mat_bioactive = 12 },
    anchors = { grip = { 18, 42 }, muzzle = { 62, 30 } },
    sprite = "mods/noita_hideout/files/mech/hw_vulcan.png",
    weaponScale = 0.88,
})

register({
    id = "hw_anvil",
    category = "hand_weapon",
    tier = 1,
    zh = "自动突击重炮 铁砧",
    en = "Heavy Assault Cannon Anvil",
    shortZh = "铁砧突击炮",
    shortEn = "Anvil",
    enLoad = 12,
    ammoType = "ballistic",
    damage = 68,
    pellets = 1,
    rpm = 240,
    spread = 1.4,
    pierce = 1,
    magSize = 30,
    reserveMax = 120,
    ammoRegenPerSec = 3.5,
    reloadFrames = 78,
    noteZh = "中远距精准破甲点射",
    noteEn = "Accurate mid-long AP burst cannon",
    unlockCost = { mat_metametal = 2, mat_metaceramic = 1, essence_force = 35 },
    craftCost = { mat_metal = 22, mat_ceramic = 16, mat_resin = 14 },
    anchors = { grip = { 24, 42 }, muzzle = { 60, 29 } },
    sprite = "mods/noita_hideout/files/mech/hw_anvil.png",
    weaponScale = 0.88,
})

register({
    id = "hw_furnace",
    category = "hand_weapon",
    tier = 2,
    zh = "热能重霰弹 熔炉",
    en = "Thermite Shotgun Furnace",
    shortZh = "熔炉霰弹",
    shortEn = "Furnace",
    enLoad = 15,
    ammoType = "ballistic",
    damage = 34,
    pellets = 6,
    rpm = 95,
    spread = 9.5,
    pierce = 0,
    magSize = 8,
    reserveMax = 48,
    ammoRegenPerSec = 1.5,
    reloadFrames = 84,
    noteZh = "近距扇面破甲爆发并附带灼烧",
    noteEn = "Close-range incendiary flak burst",
    unlockCost = { mat_metametal = 3, mat_metaceramic = 3, essence_high_energy = 65 },
    craftCost = { mat_metal = 30, mat_ceramic = 24, mat_bioactive = 20, mat_metametal = 1 },
    anchors = { grip = { 18, 42 }, muzzle = { 58, 29 } },
    sprite = "mods/noita_hideout/files/mech/hw_furnace.png",
    weaponScale = 0.88,
})

register({
    id = "hw_arclight",
    category = "hand_weapon",
    tier = 2,
    zh = "脉冲光束步枪 弧光",
    en = "Pulse Beam Rifle Arclight",
    shortZh = "弧光光束",
    shortEn = "Arclight",
    enLoad = 18,
    ammoType = "energy",
    damage = 84,
    pellets = 1,
    rpm = 210,
    spread = 0.8,
    pierce = 1,
    enPerShot = 7,
    magSize = 0,
    reserveMax = 0,
    reloadFrames = 0,
    noteZh = "消耗 EN 气槽，免备弹无限续航",
    noteEn = "EN-powered beam rifle with infinite ammo",
    unlockCost = { mat_metaceramic = 3, arcane_scrap = 4, essence_high_energy = 75 },
    craftCost = { mat_ceramic = 30, mat_resin = 20, mat_bioactive = 18, arcane_scrap = 1 },
    anchors = { grip = { 18, 43 }, muzzle = { 61, 32 } },
    sprite = "mods/noita_hideout/files/mech/hw_arclight.png",
    weaponScale = 0.88,
})

register({
    id = "hw_railgun",
    category = "hand_weapon",
    tier = 3,
    zh = "反装甲磁轨炮 穿云",
    en = "Anti-Armor Railgun Skybreaker",
    shortZh = "穿云磁轨",
    shortEn = "Skybreaker",
    enLoad = 22,
    ammoType = "ballistic",
    damage = 340,
    pellets = 1,
    rpm = 48,
    spread = 0.3,
    pierce = 4,
    magSize = 4,
    reserveMax = 32,
    ammoRegenPerSec = 0.5,
    reloadFrames = 108,
    noteZh = "高穿超高初速电磁重狙，击穿多目标与薄岩",
    noteEn = "Hyper-velocity rail lance piercing foes and thin rock",
    unlockCost = { mat_metametal = 6, mat_metaceramic = 5, arcane_scrap = 4, essence_force = 110 },
    craftCost = { mat_metal = 44, mat_ceramic = 36, mat_bioactive = 26, mat_metametal = 2, arcane_scrap = 1 },
    anchors = { grip = { 16, 44 }, muzzle = { 63, 30 } },
    sprite = "mods/noita_hideout/files/mech/hw_railgun.png",
    weaponScale = 0.88,
})

-- === 7. Shoulder Fixed Weapons (Slot 8, dedicated B key) ===
register({
    id = "sw_swarm",
    category = "shoulder",
    tier = 1,
    zh = "追踪导弹巢 蜂群",
    en = "Homing Missile Pod Swarm",
    shortZh = "蜂群导弹",
    shortEn = "Swarm",
    enLoad = 14,
    mode = "salvo",
    damage = 85,
    burstCount = 6,
    cooldown = 10.0,
    ammoMax = 8,
    ammoRegenPerSec = 1 / 12,
    noteZh = "按 B 齐射 6 发自动寻的微导弹",
    noteEn = "Press B to launch a 6-missile homing salvo",
    unlockCost = { mat_metametal = 2, container_scrap = 2, essence_high_energy = 45 },
    craftCost = { mat_metal = 24, mat_resin = 18, mat_bioactive = 18 },
    anchors = { mount = { 22, 38 }, muzzle = { 42, 16 } },
    sprite = "mods/noita_hideout/files/mech/sw_swarm.png",
    shoulderScale = 0.88,
})

register({
    id = "sw_ciws",
    category = "shoulder",
    tier = 2,
    zh = "近防拦截炮 卫士 CIWS",
    en = "Point-Defense CIWS Sentinel",
    shortZh = "卫士近防",
    shortEn = "Sentinel",
    enLoad = 16,
    mode = "toggle_ciws",
    damage = 22,
    burstCount = 1,
    cooldown = 2.0,
    ammoMax = 240,
    ammoRegenPerSec = 5.0,
    noteZh = "按 B 开关自动拦截弹幕并点射贴身小怪",
    noteEn = "Press B to toggle auto projectile intercept and close defense",
    unlockCost = { mat_metametal = 4, mat_metaceramic = 3, arcane_scrap = 2, essence_force = 75 },
    craftCost = { mat_metal = 30, mat_ceramic = 26, mat_resin = 20, mat_metaceramic = 1 },
    anchors = { mount = { 22, 40 }, muzzle = { 44, 22 } },
    sprite = "mods/noita_hideout/files/mech/sw_ciws.png",
    shoulderScale = 0.88,
})

register({
    id = "sw_hammer",
    category = "shoulder",
    tier = 3,
    zh = "肩扛重炮 雷锤",
    en = "Shoulder Siege Cannon Hammer",
    shortZh = "雷锤重炮",
    shortEn = "Hammer",
    enLoad = 24,
    mode = "cannon",
    damage = 420,
    burstCount = 1,
    cooldown = 14.0,
    ammoMax = 12,
    ammoRegenPerSec = 1 / 15,
    noteZh = "按 B 轰出大范围破障高爆重炮弹",
    noteEn = "Press B to fire a heavy siege explosive breaching shell",
    unlockCost = { mat_metametal = 6, mat_metaceramic = 4, container_scrap = 4, essence_high_energy = 115 },
    craftCost = { mat_metal = 46, mat_ceramic = 34, mat_bioactive = 32, mat_metametal = 2, container_scrap = 1 },
    anchors = { mount = { 20, 38 }, muzzle = { 46, 20 } },
    sprite = "mods/noita_hideout/files/mech/sw_hammer.png",
    shoulderScale = 0.88,
})

function M.get(partId)
    return partId and M.parts[partId] or nil
end

function M.matchesSlot(slot, partId)
    local cat = M.slotToCategory[slot]
    local part = cat and M.parts[partId]
    return part ~= nil and part.category == cat
end

function M.defaultLoadout()
    return {
        body = "body_recon",
        arms = "arms_marksman",
        legs = "legs_biped",
        booster = "boost_gale",
        core = "core_pulse",
        handPrimary = "hw_anvil",
        handBay = nil,
        shoulder = "sw_swarm",
    }
end

-- Compute full aggregated combat/flight stats and EN Output surplus bonuses.
function M.evaluate(loadout)
    loadout = type(loadout) == "table" and loadout or {}
    local parts = {}
    local missingRequired = {}
    local invalidSlots = {}
    for _, slot in ipairs(M.allSlots) do
        local pid = loadout[slot]
        if pid ~= nil then
            if M.matchesSlot(slot, pid) then
                parts[slot] = M.parts[pid]
            else
                invalidSlots[#invalidSlots + 1] = slot
            end
        elseif M.requiredSlots[slot] then
            missingRequired[#missingRequired + 1] = slot
        end
    end

    local totalLoad = 0
    for _, slot in ipairs(M.allSlots) do
        local p = parts[slot]
        if p and slot ~= "core" then
            totalLoad = totalLoad + (p.enLoad or 0)
        end
    end

    local core = parts.core
    local body = parts.body
    local arms = parts.arms
    local legs = parts.legs
    local booster = parts.booster
    local hp = parts.handPrimary
    local hb = parts.handBay
    local sh = parts.shoulder

    local outputCap = core and core.outputCap or 0
    local surplus = outputCap - totalLoad
    local overloaded = outputCap <= 0 or totalLoad > outputCap
    local surplusRatio = 0
    if outputCap > 0 and surplus > 0 then
        surplusRatio = math.min(M.surplusMaxRatio, surplus / outputCap)
    end

    -- Dual surplus bonuses: EN regeneration + Cruise economy + Active/Shoulder cooldown rotation speed.
    local enRegenMult = round2(1.0 + surplusRatio * M.surplusEnRegenSlope)
    local cruiseEnMult = round2(1.0 - surplusRatio * M.surplusCruiseDrainSlope)
    local cooldownSpeedMult = round2(1.0 + surplusRatio * M.surplusCooldownSlope)

    local maxArmor = (body and body.armor or 0) + (legs and legs.armorBonus or 0)
    local maxShield = body and body.shield or 0
    local shieldRegen = body and body.shieldRegen or 0
    local enMax = core and core.enMax or 0
    local baseEnRegen = core and core.enRegen or 0
    local enRegen = round1(baseEnRegen * enRegenMult)

    local hoverEnPerSec = round1((booster and booster.hoverEnPerSec or 24) * (legs and legs.hoverCostMult or 1.0))
    local cruiseSpeed = round2((booster and booster.cruiseSpeedMult or 1.8))
    local cruiseEnPerSec = round1((booster and booster.hoverEnPerSec or 24) * (booster and booster.cruiseEnRatio or 0.30) * cruiseEnMult)
    local dashCharges = legs and legs.dashCharges or 1
    local dashCooldownEff = round2((booster and booster.dashCooldown or 4.0) / cooldownSpeedMult)
    local bodyActiveCdEff = body and body.active and round2(body.active.cooldown / cooldownSpeedMult) or 0
    local armsActiveCdEff = arms and arms.active and round2(arms.active.cooldown / cooldownSpeedMult) or 0
    local shoulderCdEff = sh and round2(sh.cooldown / cooldownSpeedMult) or 0

    local complete = #missingRequired == 0 and #invalidSlots == 0
    return {
        complete = complete,
        valid = complete and not overloaded,
        missingRequired = missingRequired,
        invalidSlots = invalidSlots,
        parts = parts,
        outputCap = outputCap,
        totalLoad = totalLoad,
        surplus = surplus,
        overloaded = overloaded,
        surplusRatio = round2(surplusRatio),
        enRegenMult = enRegenMult,
        cruiseEnMult = cruiseEnMult,
        cooldownSpeedMult = cooldownSpeedMult,
        maxArmor = maxArmor,
        maxShield = maxShield,
        shieldRegen = shieldRegen,
        enMax = enMax,
        enRegen = enRegen,
        moveSpeed = legs and legs.moveSpeed or 1.0,
        jumpPower = legs and legs.jumpPower or 1.0,
        hoverThrust = booster and booster.hoverThrust or 1.0,
        hoverEnPerSec = hoverEnPerSec,
        cruiseSpeed = cruiseSpeed,
        cruiseEnPerSec = cruiseEnPerSec,
        dashCharges = dashCharges,
        dashSpeed = booster and booster.dashSpeed or 1.0,
        dashCooldownEff = dashCooldownEff,
        dashBreakPower = (legs and legs.dashBreakPower or 1) + (booster and booster.dashBreakBonus or 0),
        terrainCrush = legs and legs.terrainCrush or 1,
        wallKick = legs and legs.wallKick == true or false,
        hazardImmune = legs and legs.hazardImmune == true or false,
        bodyActiveCdEff = bodyActiveCdEff,
        armsActiveCdEff = armsActiveCdEff,
        shoulderCdEff = shoulderCdEff,
        ammoMax = {
            primary = hp and hp.ammoType == "ballistic" and (hp.reserveMax or 0) or 0,
            bay = hb and hb.ammoType == "ballistic" and (hb.reserveMax or 0) or 0,
            shoulder = sh and (sh.ammoMax or 0) or 0,
        },
    }
end

return M
