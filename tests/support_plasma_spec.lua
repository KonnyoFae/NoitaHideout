local root="mods/noita_hideout/files/"
local effects=dofile(root.."mastery_effects.lua")
local generated={}
function ModTextFileGetContent(path)
    local file=assert(io.open(path,"rb"))
    local xml=file:read("*a")
    file:close()
    return xml
end
function ModTextFileSetContent(path,xml)
    assert(not generated[path],path)
    generated[path]=xml
end
effects.registerProjectiles()
local cloud=root.."projectiles/plasma_cloud.xml"
local original=ModTextFileGetContent(cloud)
local damage='damage_to_entities="([^"]+)"'
local geometry=original:gsub(damage,"damage_to_entities")
for rank=1,30 do
    local xml=assert(generated[effects.plasmaCloud(rank)])
    local count=0
    for value in xml:gmatch(damage) do
        count=count+1
        assert(math.abs(tonumber(value)-0.07*(1+rank/10))<1e-8)
    end
    assert(count==8 and xml:gsub(damage,"damage_to_entities")==geometry)
end
assert(not generated[cloud])
assert(ModTextFileGetContent(root.."projectiles/strike_plasma.xml"):find('load_this_entity="'..cloud..'"',1,true))
