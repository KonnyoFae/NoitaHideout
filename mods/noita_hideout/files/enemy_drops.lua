local D = {redPool = dofile("mods/noita_hideout/files/red_collectibles.lua")}

local function bagKind(hp, score, draw)
    if score < 1 then
        if draw < hp / 20 then return "travel_satchel" end
    elseif score < 1.5 then
        local pack = score - 1
        if draw < pack then return "travel_pack" end
        if draw < pack + 0.5 then return "travel_satchel" end
    else
        local case = math.min(0.5, score - 1.5)
        if draw < case then return "loot_case" end
        if draw < case + 0.5 then return "travel_pack" end
        return "travel_satchel"
    end
end

local bagRank={travel_satchel=1,travel_pack=2,loot_case=3}
local packRank={enemy_pack_1=1,enemy_pack_2=2,enemy_pack_3=3}
local bossTags={
    "boss_centipede","boss","miniboss","boss_wizard","boss_dragon","boss_limbs",
    "boss_alchemist","boss_pit","boss_robot","boss_ghost","boss_fish","boss_gate","boss_meat","boss_sky",
}

function D.isBoss(entity, maxHp)
    if type(maxHp) == "number" and maxHp == maxHp and maxHp < math.huge and (25 * maxHp) >= 1500 then
        return true
    end
    if entity and entity ~= 0 and EntityHasTag then
        for _, tag in ipairs(bossTags) do
            if EntityHasTag(entity, tag) then return true end
        end
    end
    return false
end

-- Official Noita GenomeDataComponent herd_id -> faction mapping.
local herdFaction = {
    -- Bio / Creatures / Spiders / Slimes / Fungi / Worms
    spider = "bio", slimes = "bio", slimes_friendly = "bio", ant = "bio", rat = "bio",
    bat = "bio", bigbat = "bio", fly = "bio", worm = "bio", fungus = "bio",
    flower = "bio", eel = "bio", wolf = "bio", deer = "bio", elk = "bio",
    sheep = "bio", duck = "bio", frog = "bio", fish = "bio", maggot = "bio",
    helpless = "bio", nest = "bio", zombie = "bio", boss_dragon = "bio",
    -- Hiisi / Mercenaries
    orcs = "hiisi", healer = "hiisi",
    -- Robots / Turrets / Constructs
    robot = "robot", trap = "robot",
    -- Mages / Alchemists / Ghosts / Undead / Arcane
    mage = "mage", mage_swapper = "mage", ghost = "mage", ghost_boss = "mage",
    ghoul = "mage", curse = "mage", fire = "mage", ice = "mage",
    boss_limbs = "mage", necromancer = "mage", crystal = "mage", apparition = "mage",
}

-- Accurate enemy faction classifier: prioritizes Noita GenomeDataComponent.herd_id,
-- with tag and entity filename fallback for custom/modded entities.
function D.detectFaction(entity)
    if not entity or entity == 0 then return "generic" end
    if EntityHasTag and EntityHasTag(entity, "robot") then return "robot" end
    local fn = (EntityGetFilename and EntityGetFilename(entity) or ""):lower()
    if fn:find("boss_robot", 1, true) then return "robot" end
    if fn:find("boss_dragon", 1, true) then return "bio" end
    if HerdIdToString and EntityGetFirstComponentIncludingDisabled then
        local genome = EntityGetFirstComponentIncludingDisabled(entity, "GenomeDataComponent")
        if genome then
            local herdId = ComponentGetValue2(genome, "herd_id")
            local herd = herdId and HerdIdToString(herdId)
            if herd and herdFaction[herd] then return herdFaction[herd] end
        end
    end
    if fn:find("robot", 1, true) or fn:find("tank", 1, true) or fn:find("turret", 1, true)
        or fn:find("drone", 1, true) or fn:find("mecha", 1, true) or fn:find("roboguard", 1, true)
        or fn:find("necrobot", 1, true) or fn:find("spearbot", 1, true) or fn:find("flamer", 1, true)
        or fn:find("icer", 1, true) or fn:find("lasergun", 1, true) or fn:find("missilecrab", 1, true) then
        return "robot"
    end
    if fn:find("hiisi", 1, true) or fn:find("shotgunner", 1, true) or fn:find("sniper", 1, true)
        or fn:find("scavenger", 1, true) or fn:find("miner", 1, true) or fn:find("gunner", 1, true)
        or fn:find("goblin", 1, true) then
        return "hiisi"
    end
    if fn:find("wizard", 1, true) or fn:find("mage", 1, true) or fn:find("alchemist", 1, true)
        or fn:find("necro", 1, true) or fn:find("phantom", 1, true) or fn:find("ghost", 1, true)
        or fn:find("skull", 1, true) or fn:find("wraith", 1, true) or fn:find("shaman", 1, true)
        or fn:find("enlightened", 1, true) or fn:find("monk", 1, true) or fn:find("statue", 1, true)
        or fn:find("boss_centipede", 1, true) or fn:find("boss_pit", 1, true) then
        return "mage"
    end
    if fn:find("longleg", 1, true) or fn:find("lukki", 1, true) or fn:find("spitter", 1, true)
        or fn:find("slime", 1, true) or fn:find("acid", 1, true) or fn:find("fungus", 1, true)
        or fn:find("blob", 1, true) or fn:find("worm", 1, true) or fn:find("spider", 1, true)
        or fn:find("bat", 1, true) or fn:find("rat", 1, true) or fn:find("fly", 1, true)
        or fn:find("ant", 1, true) or fn:find("frog", 1, true) or fn:find("maggot", 1, true)
        or fn:find("tentacler", 1, true) or fn:find("flower", 1, true) or fn:find("firebug", 1, true)
        or fn:find("minipit", 1, true) or fn:find("zombie", 1, true) then
        return "bio"
    end
    return "generic"
end

D.packVisuals = {
    generic = {
        enemy_pack_1 = { "enemy_pack_1" },
        enemy_pack_2 = { "enemy_pack_2" },
        enemy_pack_3 = { "enemy_pack_3" },
    },
    hiisi = {
        enemy_pack_1 = { "enemy_pack_1", "ep_hiisi_1b" },
        enemy_pack_2 = { "enemy_pack_2", "ep_hiisi_2b" },
        enemy_pack_3 = { "enemy_pack_3" },
    },
    bio = {
        enemy_pack_1 = { "ep_bio_1a", "ep_bio_1b" },
        enemy_pack_2 = { "ep_bio_2a", "ep_bio_2b" },
        enemy_pack_3 = { "ep_bio_3" },
    },
    robot = {
        enemy_pack_1 = { "ep_robot_1a", "ep_robot_1b" },
        enemy_pack_2 = { "ep_robot_2a", "ep_robot_2b" },
        enemy_pack_3 = { "ep_robot_3" },
    },
    mage = {
        enemy_pack_1 = { "ep_mage_1a", "ep_mage_1b" },
        enemy_pack_2 = { "ep_mage_2a", "ep_mage_2b" },
        enemy_pack_3 = { "ep_mage_3" },
    },
}

function D.packEntityFile(packKind, faction, seed)
    local byFaction = D.packVisuals[faction] or D.packVisuals.generic
    local list = (byFaction and byFaction[packKind]) or { packKind }
    local idx = 1
    if #list > 1 then
        idx = (math.abs(math.floor(seed or 0)) % #list) + 1
    end
    return "mods/noita_hideout/files/loot_containers/" .. list[idx] .. ".xml"
end

local LOG175 = math.log10(175)
local function packKind(hp, isBoss, draw)
    if isBoss or hp >= 1500 then return "enemy_pack_3" end
    if hp >= 175 then
        local t3 = math.min(0.25, math.max(0, (hp - 600) / 3600))
        local t2 = math.min(0.85, 0.35 + (hp - 175) / 600)
        if draw < t3 then return "enemy_pack_3" end
        if draw < t3 + t2 then return "enemy_pack_2" end
        return "enemy_pack_1"
    end
    local dropRate = math.min(0.48, 0.14 + 0.34 * math.min(1, math.log10(math.max(1, hp)) / LOG175))
    if draw >= dropRate then return nil end
    local t2Frac = hp >= 80 and math.min(0.25, (hp - 80) / 380) or 0
    if draw < dropRate * t2Frac then return "enemy_pack_2" end
    return "enemy_pack_1"
end

function D.rollPack(maxHp, isBoss, allowBonus, sample, rerolls)
    if maxHp == nil then return isBoss and "enemy_pack_3" or "enemy_pack_1" end
    if type(maxHp) ~= "number" or not (maxHp > 0 and maxHp < math.huge) then return end
    local hp = 25 * maxHp
    local score = math.log10(hp)
    local pack = packKind(hp, isBoss, sample(1))
    if not allowBonus then return pack end
    local x = math.max(0.5, score)
    local tarotRate, redRate = math.min(1, 0.008 * x^2), math.min(1, 0.00030 * x^3)
    local tarot, red = sample(2) < tarotRate, sample(3) < redRate
    if rerolls then
        if pack ~= "enemy_pack_3" and rerolls.bag and sample(6) < rerolls.bag then
            local second = packKind(hp, isBoss, sample(7))
            if (packRank[second] or 0) > (packRank[pack] or 0) then pack = second end
        end
        if not tarot and rerolls.tarot and sample(8) < rerolls.tarot then tarot = sample(9) < tarotRate end
        if not red and rerolls.red and sample(10) < rerolls.red then red = sample(11) < redRate end
    end
    return pack, tarot, red
end

function D.roll(maxHp, allowBonus, sample, rerolls)
    -- Standalone enemy templates without a damage model historically gave one satchel.
    if maxHp == nil then return "travel_satchel" end
    if type(maxHp) ~= "number" or not (maxHp > 0 and maxHp < math.huge) then return end
    local hp = 25 * maxHp
    local score = math.log10(hp)
    local bag = bagKind(hp, score, sample(1))
    if not allowBonus then return bag end
    local x = math.max(0.5, score)
    local tarotRate,redRate=math.min(1,0.008*x^2),math.min(1,0.00030*x^3)
    local tarot,red=sample(2)<tarotRate,sample(3)<redRate
    -- Lanes 1–5 retain their original meaning. Each category has its own
    -- independent chance to retry, and still yields at most one object.
    if rerolls then
        if bag~="loot_case" and rerolls.bag and sample(6)<rerolls.bag then
            local second=bagKind(hp,score,sample(7))
            if (bagRank[second] or 0)>(bagRank[bag] or 0) then bag=second end
        end
        if not tarot and rerolls.tarot and sample(8)<rerolls.tarot then tarot=sample(9)<tarotRate end
        if not red and rerolls.red and sample(10)<rerolls.red then red=sample(11)<redRate end
    end
    return bag, tarot, red
end

return D
