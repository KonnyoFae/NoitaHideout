local spawnSpirit=spawn_spirit_spawner
if spawnSpirit then
    function spawn_spirit_spawner(x,y)
        local result=spawnSpirit(x,y)
        EntityLoad("mods/noita_hideout/files/terminals/beacon_lake_origin.xml",x,y)
        return result
    end
end
