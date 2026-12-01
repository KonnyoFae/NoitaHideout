-- Unpublished examples exercise extension through the same gun and workshop entry points as shipped cards.
local files = "mods/noita_hideout/files/"
local catalog = files .. "experimental/cards.lua"
local original = dofile
local fixture = {
    id="NH_FRAMEWORK_TEST", zh="测试", en="Test", descZh="测试说明", descEn="Test description",
    family="essence_bolt", value=70, extraEssences={gravity=20}, icon="test.png",
    spellType="modifier", price=0, mana=0, uses=3, castDelay=-4,
    vanillaRefs={card="DAMAGE", projectile="DAMAGE modifies the next projectile",
        trail="DAMAGE uses that projectile's trail", hit="DAMAGE uses that projectile's hit effect"},
    cast=function() draw_actions(1, true) end,
}
local enumsLoaded = false
function dofile(path)
    if path == "data/scripts/gun/gun_enums.lua" then
        ACTION_TYPE_PROJECTILE, ACTION_TYPE_MODIFIER, enumsLoaded = 0, 2, true
        return
    end
    local result = original(path)
    if path == catalog then result[#result + 1] = fixture end
    return result
end

actions = {}
dofile(files .. "experimental/actions.lua")
assert(enumsLoaded)
local action = actions[#actions]
assert(action.id == fixture.id and action.type == ACTION_TYPE_MODIFIER and not action.related_projectiles)
assert(action.max_uses == 3 and action.mana == 0 and action.price == 0 and action.sprite == "test.png")
local draws = 0
function draw_actions(n, instant) assert(instant); draws = draws + n end
c = {fire_rate_wait=6}
action.action()
assert(draws == 1 and c.fire_rate_wait == 2)

dofile(files .. "essences.lua")
local found
for _, recipe in ipairs(dofile(files .. "spell_recipes.lua")) do
    if recipe.id == "spell_" .. fixture.id then found = recipe end
end
assert(found and found.experimental and found.noteZh == fixture.descZh and found.noteEn == fixture.descEn)
assert(found.item.name == action.name and found.item.icon == action.sprite and found.item.card.item.uses_remaining == 3)
assert(found.resources.essence_bolt == 70 and found.resources.essence_gravity == 20)
assert(NHEssences.byAction[fixture.id] == "essence_bolt" and NHEssences.values[fixture.id] == 70)

fixture.family = "essence_fission"
assert(not pcall(dofile, files .. "essences.lua"))
fixture.vanillaRefs.trail = " "
local ok, message = pcall(dofile, files .. "experimental/spell_framework.lua")
assert(not ok and message:find("vanillaRefs.trail", 1, true))
fixture.vanillaRefs.trail = "DAMAGE"
fixture.id = "NH_FISSION_BOLT"
assert(not pcall(dofile, files .. "experimental/spell_framework.lua"))
print("Spell framework: custom casting, shared charge count, translations, duplicate IDs and rare-essence protection passed.")
