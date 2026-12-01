dofile("mods/noita_hideout/files/essences.lua")

local counts = {}
local total = 0
for id, key in pairs(NHEssences.byAction) do
    assert(NHEssences.types[key], id)
    local value = NHEssences.values[id]
    assert(type(value) == "number" and value > 1 and value == math.floor(value), id)
    counts[key] = (counts[key] or 0) + 1
    total = total + 1
end
assert(total == 422 + #NHEssences.experimentalSpells and #NHEssences.order == 20)
for id in pairs(NHEssences.values) do assert(NHEssences.byAction[id], id) end
local values = NHEssences.values
assert(values.HEAL_BULLET == 175 and values.ANTIHEAL == 567 and values.REGENERATION_FIELD == 175)
assert(values.BOMB == 375 and values.LIGHT_BULLET == 60)
assert(values.LIGHT_BULLET_TRIGGER > values.LIGHT_BULLET and values.NUKE_GIGA > values.NUKE)
local visited = {}
for _, key in ipairs(NHEssences.order) do
    local label = NHEssences.types[key]
    assert(counts[key] and not visited[key] and type(label.zh) == "string" and label.zh ~= "", key)
    assert(type(label.en) == "string" and label.en ~= "", key)
    visited[key] = true
end
for key in pairs(NHEssences.types) do assert(visited[key], key) end

-- Identical translations, similar names and trigger payloads can have different effects.
local examples = {
    LASER = "beam", GLOWING_BOLT = "high_energy", LASER_EMITTER_CUTTER = "cutting",
    ANTIHEAL = "healing", MIST_BLOOD = "creation", SLIMEBALL = "toxin", MIST_SLIME = "creation",
    ACIDSHOT = "acid", CLOUD_ACID = "acid", CLOUD_THUNDER = "lightning",
    LIGHT_BULLET_TRIGGER_2 = "bolt", PROJECTILE_GRAVITY_FIELD = "force",
    VACUUM_ENTITIES = "displacement", VACUUM_POWDER = "displacement", VACUUM_LIQUID = "displacement",
    NH_FISSION_BOLT = "bolt", NH_FUSION_BOLT = "high_energy",
}
for id, family in pairs(examples) do assert(NHEssences.byAction[id] == "essence_" .. family, id) end
-- Ordinary cards, including future gravity or nuclear modifiers, must not open another source.
local special = {
    essence_fission = {"NUKE"},
    essence_fusion = {"NUKE_GIGA"},
    essence_gravity = {"BLACK_HOLE", "BLACK_HOLE_DEATH_TRIGGER", "BLACK_HOLE_BIG", "BLACK_HOLE_GIGA"},
    essence_negentropy = {"WHITE_HOLE", "WHITE_HOLE_BIG", "WHITE_HOLE_GIGA"},
}
for key, ids in pairs(special) do
    assert(counts[key] == #ids, key)
    for _, id in ipairs(ids) do assert(NHEssences.byAction[id] == key, id) end
end
for _, id in ipairs({
    "LANCE_HOLY", "CURSED_ORB", "SUMMON_HOLLOW_EGG", "RANDOM_PROJECTILE",
    "RANDOM_STATIC_PROJECTILE", "BOMB_DETONATOR", "DELAYED_SPELL", "DESTRUCTION", "FUNKY_SPELL",
    "SEA_ACID", "BOMB_HOLY", "BOMB_HOLY_GIGA", "ALL_NUKES", "ORBIT_NUKES",
    "ALL_BLACKHOLES", "MANA_REDUCE", "OMEGA", "MATERIAL_WATER",
}) do
    assert(NHEssences.byAction[id] and not special[NHEssences.byAction[id]], id)
end
assert(not NHEssences.byAction.MODDED_UNKNOWN_SPELL)
print(("Spell essences: %d mapped spells, 20 named resources, exclusive special essence sources validated."):format(total))
