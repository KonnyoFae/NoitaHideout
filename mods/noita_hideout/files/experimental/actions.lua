-- Shops and other action-table readers can run gun_actions.lua before gun.lua.
if ACTION_TYPE_PROJECTILE == nil then dofile("data/scripts/gun/gun_enums.lua") end
local framework = dofile("mods/noita_hideout/files/experimental/spell_framework.lua")
for _, spell in ipairs(framework.cards) do
    actions[#actions + 1] = framework.gunAction(spell)
end
