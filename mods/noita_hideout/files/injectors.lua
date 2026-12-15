-- 14 Reworked Injectors (strict 1:1 legacy ID retention, 100% percentage durability,
-- Injector Station Lv1-3 gating, Injector Mastery cost/cast-time/duration scaling,
-- zero firearm/tactical-shield interaction, base duration >= 60s).
local M = { types = {}, order = {}, uses = 100 }
local root = "mods/noita_hideout/files/"

local function define(spec)
    local id = spec.id
    local filename = id == "fire" and "dose" or ("dose_" .. id)
    local effect = id == "fire" and "stimulant" or ("stimulant_" .. id)
    local d = {
        id = id,
        zh = spec.zh,
        en = spec.en,
        tier = spec.tier or 1,
        essence = "essence_" .. spec.essence,
        cost = spec.cost or 6,
        extraRes = spec.extraRes,
        workSeconds = spec.workSeconds or 90,
        seconds = spec.seconds or 60,
        durabilityCost = spec.durabilityCost or 25,
        castFrames = spec.castFrames or 42,
        filename = filename,
        icon = root .. "items/" .. filename .. ".png",
        effect = effect,
        tag = "noita_hideout_" .. effect,
        zhEffect = spec.zhEffect,
        enEffect = spec.enEffect,
        healPercent = spec.healPercent,
        dr = spec.dr or 0,
        color = spec.color or { 0.30, 0.90, 1.00 },
        spark = spec.spark or "spark_teal",
        invulnSeconds = spec.invulnSeconds,
    }
    M.types[id] = d
    M.order[#M.order + 1] = id
end

-- === Tier 1 (Injector Station Lv1) ===
define({
    id = "quick_heal", tier = 1,
    zh = "急救肾上腺素", en = "Emergency adrenaline",
    essence = "healing", cost = 4, extraRes = { mat_bioactive = 6 },
    workSeconds = 60, seconds = 60, durabilityCost = 25, castFrames = 36,
    healPercent = 40, dr = 8,
    color = { 1.00, 0.34, 0.38 }, spark = "spark_red",
    zhEffect = "瞬回 18% 生命并在 5 秒内再急回 22%，附带 60 秒肾上腺素余效（移速 +10%、减伤 8%）",
    enEffect = "Instant 18% HP + 22% over 5s, plus 60s adrenaline (+10% speed, 8% DR)",
})
define({
    id = "healing", tier = 1,
    zh = "止血再生针", en = "Hemostatic regen stim",
    essence = "healing", cost = 4, extraRes = { mat_bioactive = 6 },
    workSeconds = 75, seconds = 90, durabilityCost = 20, castFrames = 36,
    healPercent = 72,
    color = { 0.30, 0.94, 0.56 }, spark = "spark_green",
    zhEffect = "90 秒内每秒恢复最大生命的 0.8%，并持续解除减速/黏液沾染",
    enEffect = "0.8% max HP/s for 90s while clearing slime and slowdowns",
})
define({
    id = "haste", tier = 1,
    zh = "迅捷神经剂", en = "Neural sprint stim",
    essence = "displacement", cost = 4, extraRes = { mat_resin = 6 },
    workSeconds = 60, seconds = 90, durabilityCost = 20, castFrames = 36,
    color = { 1.00, 0.78, 0.28 }, spark = "spark_yellow",
    zhEffect = "90 秒内大幅提升移动与跳跃速度，并持续抵抗减速效果",
    enEffect = "90s of boosted run, flight, and jump speed with slowdown resistance",
})
define({
    id = "lightning", tier = 1,
    zh = "推进超载剂", en = "Thruster overdrive stim",
    essence = "lightning", cost = 5, extraRes = { mat_metal = 6 },
    workSeconds = 75, seconds = 90, durabilityCost = 20, castFrames = 36,
    color = { 0.36, 0.86, 1.00 }, spark = "spark_blue",
    zhEffect = "90 秒内战术垫步冷却减半、垫步与冲刺耗油 -45%，每秒额外回复 12% 喷气燃料",
    enEffect = "90s: -50% dash CD, -45% dash/sprint fuel drain, +12% jetpack fuel/s",
})

-- === Tier 2 (Injector Station Lv2) ===
define({
    id = "fire", tier = 2,
    zh = "元素隔绝剂", en = "Elemental insulator",
    essence = "fire", cost = 6, extraRes = { mat_ceramic = 10, mat_bioactive = 8 },
    workSeconds = 110, seconds = 120, durabilityCost = 25, castFrames = 48,
    color = { 0.38, 0.92, 0.98 }, spark = "spark_blue",
    zhEffect = "120 秒内同时免疫火焰、雷电与冰冻三系伤害，并立即灭火解冻",
    enEffect = "120s of simultaneous fire, electricity, and freeze immunity",
})
define({
    id = "poison", tier = 2,
    zh = "生化净化剂", en = "Bio-purge serum",
    essence = "toxin", cost = 6, extraRes = { mat_bioactive = 12, mat_ceramic = 6 },
    workSeconds = 110, seconds = 120, durabilityCost = 25, castFrames = 48,
    color = { 0.42, 0.96, 0.44 }, spark = "spark_green",
    zhEffect = "立即清除负面异常，120 秒内免疫毒泥、中毒与裂解辐射污染区",
    enEffect = "Instant debuff cleanse + 120s immunity to toxic sludge, poison, and fission fallout",
})
define({
    id = "physical", tier = 2,
    zh = "硬化镇痛剂", en = "Hardened analgesic",
    essence = "force", cost = 6, extraRes = { mat_ceramic = 10, mat_metal = 8 },
    workSeconds = 110, seconds = 90, durabilityCost = 25, castFrames = 48,
    dr = 20,
    color = { 0.82, 0.86, 0.92 }, spark = "spark_white",
    zhEffect = "90 秒内免疫近战伤害，并获得 20% 全伤害镇痛减免",
    enEffect = "90s of melee immunity plus 20% all-damage reduction",
})
define({
    id = "frost", tier = 2,
    zh = "战地感知剂", en = "Field perception stim",
    essence = "frost", cost = 6, extraRes = { mat_resin = 10, mat_bioactive = 8 },
    workSeconds = 100, seconds = 120, durabilityCost = 25, castFrames = 48,
    color = { 0.76, 0.54, 1.00 }, spark = "spark_purple",
    zhEffect = "120 秒内容器搜索揭示速度 ×2.5，并在画面指示附近未搜刮的容器与集装箱",
    enEffect = "120s: 2.5x DMZ container reveal speed and directional scanner for nearby unsearched containers",
})
define({
    id = "invisible", tier = 2,
    zh = "光学迷彩剂", en = "Optical camo stim",
    essence = "polymorph", cost = 6, extraRes = { mat_resin = 10, mat_ceramic = 8 },
    workSeconds = 100, seconds = 60, durabilityCost = 25, castFrames = 48,
    color = { 0.66, 0.72, 1.00 }, spark = "spark_purple",
    zhEffect = "60 秒隐身与 +10% 移速，破隐瞬间自动触发 3 秒 +35% 疾步脱身加速",
    enEffect = "60s invisibility (+10% speed); breaking stealth triggers a 3s +35% escape burst",
})
define({
    id = "shield", tier = 2,
    zh = "铁身躯药剂", en = "Iron flesh serum",
    essence = "force", cost = 7, extraRes = { mat_metal = 14, mat_ceramic = 10 },
    workSeconds = 120, seconds = 60, durabilityCost = 25, castFrames = 48,
    dr = 65,
    color = { 0.74, 0.78, 0.84 }, spark = "spark_white",
    zhEffect = "60 秒铁身躯状态：移动速度大幅降低 45%（禁用冲刺加速），换取 65% 巨额全伤害减免",
    enEffect = "60s Iron Flesh: -45% movement speed (no sprint boost) in exchange for massive 65% all-damage reduction",
})

-- === Tier 3 (Injector Station Lv3) ===
define({
    id = "healing_2", tier = 3,
    zh = "细胞过载血清", en = "Cellular overdrive serum",
    essence = "healing", cost = 8, extraRes = { mat_bioactive = 16, container_scrap = 2 },
    workSeconds = 150, seconds = 90, durabilityCost = 30, castFrames = 60,
    healPercent = 135,
    color = { 0.28, 1.00, 0.70 }, spark = "spark_green",
    zhEffect = "90 秒内临时提升 25% 最大生命上限，并每秒回复 1.5% 最大生命",
    enEffect = "90s: +25% temporary max HP cap and 1.5% max HP/s rapid regeneration",
})
define({
    id = "rage", tier = 3,
    zh = "狂战药剂", en = "Warlord battle stim",
    essence = "enhancement", cost = 6, extraRes = { mat_bioactive = 14, arcane_scrap = 2 },
    workSeconds = 135, seconds = 60, durabilityCost = 30, castFrames = 60,
    dr = 20,
    color = { 1.00, 0.36, 0.24 }, spark = "spark_red",
    zhEffect = "60 秒狂战亢奋：暴击率大幅提升、行动提速，并附带 20% 减伤",
    enEffect = "60s battle fury: boosted critical hits, faster movement, and 20% damage reduction",
})
define({
    id = "resist_all", tier = 3,
    zh = "绝境圣盾剂", en = "Last-stand aegis",
    essence = "force", cost = 9, extraRes = { mat_metaceramic = 2, container_scrap = 2 },
    workSeconds = 180, seconds = 72, invulnSeconds = 12, durabilityCost = 50, castFrames = 60,
    dr = 35,
    color = { 1.00, 0.92, 0.62 }, spark = "spark_yellow",
    zhEffect = "瞬清全异常并给予 12 秒无敌保护，无敌结束后无缝衔接 60 秒坚韧（全伤害 -35%）",
    enEffect = "Instant cleanse + 12s invulnerability seamlessly followed by 60s Fortitude (35% DR)",
})
define({
    id = "regen_mana", tier = 3,
    zh = "不灭复苏血清", en = "Immortal revival serum",
    essence = "healing", cost = 9, extraRes = { arcane_scrap = 3, container_scrap = 2 },
    workSeconds = 180, seconds = 180, durabilityCost = 50, castFrames = 60,
    color = { 1.00, 0.84, 0.32 }, spark = "spark_yellow",
    zhEffect = "180 秒待命：承受致命伤害时优先拦截并原地复活（恢复 60% 生命、清异常、2.5 秒无敌），不掉装备不耗保险",
    enEffect = "180s standby: intercepts a fatal hit before rescue, reviving at 60% HP with cleanse & 2.5s invulnerability (no gear drop)",
})

function M.get(id)
    return M.types[id or "fire"]
end

function M.recipe(id)
    local d = M.types[id]
    local res = { active_herb = d.tier >= 3 and 3 or 2, [d.essence] = d.cost }
    for k, v in pairs(d.extraRes or {}) do res[k] = v end
    return {
        id = id == "fire" and "injector" or ("injector_" .. id),
        category = "medical",
        facility = "injector",
        facilityLevel = d.tier,
        zh = d.zh,
        en = d.en,
        durationFrames = d.workSeconds * 60,
        inputs = {},
        resources = res,
        item = { kind = "dose", subtype = id, remaining = M.uses, count = 1 },
        noteZh = string.format("100%% 耐久，基础单次耗耐 %d%%、用时 %g 秒（随激活剂熟练度优化）。效果：%s。",
            d.durabilityCost, d.castFrames / 60, d.zhEffect),
        noteEn = string.format("100%% durability. Base cost %d%%, %g s cast (scales with Injector Mastery). %s.",
            d.durabilityCost, d.castFrames / 60, d.enEffect),
    }
end

-- Computes exact durability cost, cast duration, and mastery-scaled effect duration.
-- Supports zero-waste final dose: if remaining < needCost, spends all remaining and scales duration proportionally (>= 40%).
function M.computeUse(subtype, availDur, rank)
    local d = M.get(subtype)
    if not d then return nil end
    local mastery = NHStore and NHStore.mastery
    if rank == nil and mastery and mastery.injectorRank then rank = mastery.injectorRank() end
    rank = rank or 0
    local costScale = (mastery and mastery.injectorCostScale) and mastery.injectorCostScale(rank) or 1
    local timeScale = (mastery and mastery.injectorTimeScale) and mastery.injectorTimeScale(rank) or 1
    local durScale  = (mastery and mastery.injectorDurationScale) and mastery.injectorDurationScale(rank) or 1

    local needCost = math.max(1, math.ceil((d.durabilityCost or 25) * costScale))
    local avail = math.max(1, math.floor(tonumber(availDur) or M.uses))
    local spend = math.min(avail, needCost)
    local ratio = avail < needCost and math.max(0.40, avail / needCost) or 1.0
    local castFrames = math.max(10, math.floor((d.castFrames or 42) * timeScale + 0.5))
    local effectiveSeconds = math.max(1, math.floor((d.seconds or 60) * durScale * ratio + 0.5))
    local invulnSeconds = d.invulnSeconds
        and math.max(3, math.floor(d.invulnSeconds * math.min(1.35, durScale) * ratio + 0.5)) or nil

    return {
        spend = spend,
        needCost = needCost,
        ratio = ratio,
        castFrames = castFrames,
        effectiveSeconds = effectiveSeconds,
        effectiveFrames = effectiveSeconds * 60,
        invulnFrames = invulnSeconds and (invulnSeconds * 60) or nil,
        durScale = durScale,
    }
end

-- Synchronizes all native GameEffectComponents on a stimulant child entity to exact frame counts.
local function syncGameEffects(entity, frames, invulnFrames)
    local getComps = EntityGetComponentIncludingDisabled or EntityGetComponent
    if not getComps then return end
    for _, ge in ipairs(getComps(entity, "GameEffectComponent") or {}) do
        local eff = ComponentGetValue2(ge, "effect")
        if eff == "PROTECTION_ALL" and invulnFrames then
            ComponentSetValue2(ge, "frames", invulnFrames)
        else
            ComponentSetValue2(ge, "frames", frames)
        end
    end
end

-- Executes the actual buff attachment & instant injection effects AFTER entity is prepared and paid.
local function finalizeEffect(player, d, entity, fresh, plan)
    local cfg = EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent", "nh_inj_state")
        or EntityGetFirstComponentIncludingDisabled(entity, "VariableStorageComponent")
    if cfg then
        ComponentSetValue2(cfg, "name", d.id)
        ComponentSetValue2(cfg, "value_int", plan.effectiveFrames)
        if d.id == "quick_heal" then
            ComponentSetValue2(cfg, "value_float", d.dr or 8)
            ComponentSetValue2(cfg, "value_string", "20") -- 20 ticks * 15f = 5s rapid burst
        elseif d.id == "healing_2" then
            local alreadyBonus = (not fresh) and (ComponentGetValue2(cfg, "value_float") or 0) or 0
            if alreadyBonus <= 0 then
                local dm = EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
                if dm then
                    local curMax = ComponentGetValue2(dm, "max_hp") or 4
                    local curHp = ComponentGetValue2(dm, "hp") or 0
                    local bonus = curMax * 0.25
                    ComponentSetValue2(dm, "max_hp", curMax + bonus)
                    if curHp > 0 then ComponentSetValue2(dm, "hp", curHp + bonus) end
                    ComponentSetValue2(cfg, "value_float", bonus)
                end
            end
        elseif d.id == "invisible" then
            ComponentSetValue2(cfg, "value_float", 0)
            ComponentSetValue2(cfg, "value_string", "armed")
        elseif d.id == "regen_mana" then
            ComponentSetValue2(cfg, "value_float", 0)
            ComponentSetValue2(cfg, "value_string", "ready")
        else
            ComponentSetValue2(cfg, "value_float", d.dr or 0)
        end
    end

    syncGameEffects(entity, plan.effectiveFrames, plan.invulnFrames)

    -- Instant injection effects
    if d.id == "quick_heal" then
        local dm = EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
        if dm then
            local hp = ComponentGetValue2(dm, "hp") or 0
            local maxHp = ComponentGetValue2(dm, "max_hp") or 0
            if hp > 0 and hp < maxHp then
                ComponentSetValue2(dm, "hp", math.min(maxHp, hp + maxHp * 0.18 * (plan.ratio or 1)))
            end
        end
    elseif d.id == "fire" then
        local dm = EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
        if dm then
            ComponentSetValue2(dm, "mFireFramesLeft", 0)
            ComponentSetValue2(dm, "mIsOnFire", false)
        end
    elseif d.id == "poison" or d.id == "resist_all" then
        local cleanse = NHSurgeryCleanse or (dofile_once and dofile_once(root .. "surgery_cleanse.lua"))
        if cleanse and cleanse.cleanse then cleanse.cleanse(player) end
    end

    if fresh then EntityAddChild(player, entity) end

    if NHStore and NHStore.mastery and NHStore.mastery.injectorSpent then
        NHStore.mastery.injectorSpent(plan.spend)
    end
    if NHConsumableFx and NHConsumableFx.onInjectorComplete then
        NHConsumableFx.onInjectorComplete(player, d)
    end
    return true
end

function M.applyEffect(player, subtype, plan)
    local d = M.get(subtype)
    if not d then return nil, "Unknown hideout item." end
    plan = plan or M.computeUse(subtype, M.uses)
    local entity
    for _, child in ipairs(EntityGetAllChildren(player, d.tag) or {}) do
        if EntityHasTag(child, d.tag) then entity = child; break end
    end
    local fresh = not entity
    if fresh then
        local x, y = EntityGetTransform(player)
        entity = EntityLoad(root .. d.effect .. ".xml", x, y)
        if not entity or entity == 0 then return nil, "Could not create the stimulant effect." end
    end
    return finalizeEffect(player, d, entity, fresh, plan)
end

-- Transaction-safe inject entry: loads stimulant entity BEFORE paying so EntityLoad failure never charges
-- durability, and cleans up any freshly loaded entity if pay() rejects or fails to commit.
function M.use(player, subtype, pay, availDur, rank)
    local d = M.get(subtype)
    if not d then return nil, "Unknown hideout item." end
    local dm = EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
    if dm and (ComponentGetValue2(dm, "hp") or 0) <= 0 then return nil end

    local entity
    for _, child in ipairs(EntityGetAllChildren(player, d.tag) or {}) do
        if EntityHasTag(child, d.tag) then entity = child; break end
    end
    local fresh = not entity
    if fresh then
        local x, y = EntityGetTransform(player)
        entity = EntityLoad(root .. d.effect .. ".xml", x, y)
        if not entity or entity == 0 then return nil, "Could not create the stimulant effect." end
    end

    local plan = M.computeUse(subtype, availDur or M.uses, rank)
    local consumed, remaining = pay(plan.spend)
    if not consumed then
        if fresh then EntityKill(entity) end
        return nil, remaining
    end
    finalizeEffect(player, d, entity, fresh, plan)
    return true, remaining
end

-- Returns combined multiplicative damage factor from active injector + medical recovery DR buffs.
function M.damageFactor(player)
    if not player or player == 0 then return 1.0 end
    local mult = 1.0
    for _, child in ipairs(EntityGetAllChildren(player) or {}) do
        local inj = EntityGetFirstComponentIncludingDisabled(child, "VariableStorageComponent", "nh_inj_state")
        if inj then
            local sub = ComponentGetValue2(inj, "name") or ""
            if sub ~= "healing_2" then -- healing_2 stores maxHpBonus in value_float, not DR
                local dr = ComponentGetValue2(inj, "value_float") or 0
                if dr > 0 and dr < 100 then
                    mult = mult * (1 - dr / 100)
                end
            end
        end
        local med = EntityGetFirstComponentIncludingDisabled(child, "VariableStorageComponent", "nh_med_after")
        if med then
            local dr = ComponentGetValue2(med, "value_float") or 0
            if dr > 0 and dr < 100 then
                mult = mult * (1 - dr / 100)
            end
        end
    end
    return math.max(0.15, mult)
end

-- Intercepts fatal damage when Immortal Revival Serum (regen_mana) is active.
-- Runs BEFORE rescue.intercept so player revives on the spot with zero gear drop or insurance loss!
function M.tryExtraLife(player, model)
    if not player or player == 0 or not model then return false end
    if (ComponentGetValue2(model, "hp") or 0) > 0 then return false end
    local child = (EntityGetAllChildren(player, "noita_hideout_stimulant_regen_mana") or {})[1]
    if not child then return false end
    local cfg = EntityGetFirstComponentIncludingDisabled(child, "VariableStorageComponent", "nh_inj_state")
    if not cfg or ComponentGetValue2(cfg, "value_string") ~= "ready" then return false end

    ComponentSetValue2(cfg, "value_string", "spent")
    EntityKill(child)

    local maxHp = ComponentGetValue2(model, "max_hp") or 4
    ComponentSetValue2(model, "hp", math.max(2.0, maxHp * 0.60))

    local cleanse = NHSurgeryCleanse or (dofile_once and dofile_once(root .. "surgery_cleanse.lua"))
    if cleanse and cleanse.cleanse then cleanse.cleanse(player) end

    if GetGameEffectLoadTo then
        local inv = GetGameEffectLoadTo(player, "PROTECTION_ALL", false)
        if inv and inv ~= 0 then ComponentSetValue2(inv, "frames", 150) end
    end
    if NHConsumableFx and NHConsumableFx.onExtraLifeRevive then
        NHConsumableFx.onExtraLifeRevive(player)
    end
    return true
end

-- Cleans up any stale Iron Flesh / injector speed scaling after death/respawn.
function M.cleanupStale(player)
    if not player or player == 0 or not EntityGetIsAlive(player) then return end
    local pairsToClear = {
        { "nh_iron_flesh_rec", "nh_iron_flesh_plat" },
        { "nh_inj_haste_rec", "nh_inj_haste_plat" },
        { "nh_inj_quick_rec", "nh_inj_quick_plat" },
        { "nh_inj_camo_rec", "nh_inj_camo_plat" },
        { "nh_inj_rage_rec", "nh_inj_rage_plat" },
    }
    for _, p in ipairs(pairsToClear) do
        local rec = EntityGetFirstComponentIncludingDisabled(player, "VariableStorageComponent", p[1])
        if rec then
            local spec = ComponentGetValue2(rec, "value_string") or ""
            for _, plat in ipairs(EntityGetComponentIncludingDisabled(player, "CharacterPlatformingComponent", p[2]) or {}) do
                for pair in spec:gmatch("[^,]+") do
                    local field, fStr = pair:match("^([^=]+)=([%d%.]+)$")
                    local factor = tonumber(fStr)
                    if field and factor and factor > 0.001 then
                        local cur = ComponentGetValue2(plat, field)
                        if type(cur) == "number" then ComponentSetValue2(plat, field, cur / factor) end
                    end
                end
                if ComponentRemoveTag then ComponentRemoveTag(plat, p[2]) end
            end
            if EntityRemoveComponent then EntityRemoveComponent(player, rec) end
        end
        if EntityRemoveTag then EntityRemoveTag(player, p[1]) end
    end
end

return M
