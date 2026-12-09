local containers = dofile_once("mods/noita_hideout/files/storm/sites/containers.lua")
function interacting(player, entity)
    containers.startUnlock(player, entity)
end
