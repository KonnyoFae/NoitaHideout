local root="mods/noita_hideout/files/terminals/"
local image="data/biome_impl/the_end/the_end_shop.png"
local normal="data/biome/_pixel_scenes.xml"
local ngfile="data/biome/_pixel_scenes_newgame_plus.xml"
local files,entities={},{}
local function shop(x,y)
    return ("<PixelScene pos_y='%d' material_filename='%s' pos_x='%d' />"):format(y,image,x)
end
files[normal]="<File>data/shop.xml</File><!--"..shop(9000,12000).."-->"
files["data/shop.xml"]=shop(0,-13954)..shop(960,31744).."<File>data/shop.xml</File>"
files[ngfile]=shop(1800,-18000)
function ModTextFileGetContent(path) return files[path] end
local ng,loaded=0,true
function SessionNumbersGetValue() return tostring(ng) end
function GetParallelWorldPosition(x) return math.floor(x/(71*512)+0.5),0 end
function BiomeMapGetSize() return 71,48 end
function DoesWorldExistAt() return loaded end
function EntityGetTransform(id) return entities[id].x,entities[id].y end
function EntityHasTag(id,tag) return entities[id].tags[tag] end
function EntityAddTag(id,tag) entities[id].tags[tag]=true end
local function entity(x,y,components,tags)
    entities[#entities+1]={x=x,y=y,tags=tags or {},components=components or {}}
    return #entities
end
local function radius(x,y,r,tag)
    local ids={}
    for i,e in ipairs(entities) do
        if (not tag or e.tags[tag]) and (e.x-x)^2+(e.y-y)^2<=r*r then ids[#ids+1]=i end
    end
    return ids
end
function EntityGetInRadiusWithTag(x,y,r,tag) return radius(x,y,r,tag) end
function EntityGetInRadius(x,y,r) return radius(x,y,r) end
function EntityGetComponentIncludingDisabled(id,kind) return entities[id].components[kind] end
function EntityGetFirstComponentIncludingDisabled(id,kind)
    return (EntityGetComponentIncludingDisabled(id,kind) or {})[1]
end
function EntityGetFirstComponent(id,kind)
    local c=EntityGetFirstComponentIncludingDisabled(id,kind)
    if c and c.enabled~=false then return c end
end
function ComponentGetValue2(c,field)
    if field=="target" then return unpack(c.target) end
    return c[field]
end
function EntityLoad(path,x,y)
    local tag=assert(path:match("terminals/(beacon_%a+_origin)%.xml$"))
    return entity(x,y,nil,{["nh_"..tag]=true})
end
local shelfX,shelfY,shelfUnderside=0,-13954,false
function RaytracePlatforms(x)
    if x>=shelfX+35 and x<=shelfX+220 then return true,x,shelfY+154 end
end
function RaytraceSurfaces(x)
    if shelfUnderside and (x==shelfX+40 or x==shelfX+215) then return true,x,shelfY+160 end
end
local anchors=dofile(root.."beacon_anchors.lua")
local function check(px,py,key,x,y)
    local sites=anchors.nearby(px,py)
    if not key then assert(#sites==0); return end
    local s=assert(sites[1])
    assert(#sites==1 and s.key==key and s.x==x and s.y==y)
end
-- Nothing on the vanilla island footprint proves the island exists.
check(-13480,201)
local west=-(71*512)
entity(west-13677,93,{LuaComponent={{script_source_file="another/script.lua"}}})
check(west-13480,201)
entity(west-14060,374,{MaterialAreaCheckerComponent={{}},LuaComponent={{script_material_area_checker_success="data/scripts/biomes/lake_statue.lua"}}})
loaded=false; check(west-13480,201); loaded=true
check(west-13480,201,"lakeisland",west-13677,93)
assert(#radius(west-13677,93,1,"nh_beacon_lake_origin")==1)
check(west-13480,201,"lakeisland",west-13677,93)
assert(#radius(west-13677,93,1,"nh_beacon_lake_origin")==1)
entities={}
entity(-14060,74,{TeleportComponent={{target={7522,-134}}}})
check(-13480,201)
entities[1].components.TeleportComponent[1].target={7522,-133}
check(-13480,201,"lakeisland",-13677,93)
entities={}
entity(-13677,93,{LuaComponent={{script_source_file="data/entities/animals/boss_spirit/spawner.lua"}}})
check(-13480,201,"lakeisland",-13677,93)
-- A moved new island carries the generator position, independently of drops.
entities={}
local generated=false
function spawn_spirit_spawner() generated=true end
dofile(root.."beacon_lake_scene.lua")
spawn_spirit_spawner(3800,2800)
assert(generated)
check(4000,2900,"lakeisland",3800,2800)

-- The original door script tags loaded old entities even if its gate is off.
entities={}
local dx,dy=3584,11776
local door=entity(dx+126,dy+244,{TeleportComponent={{enabled=false}}})
function GetUpdatedEntityID() return door end
dofile(root.."beacon_portal_door.lua")
check(dx+252,dy+242)
entities[door].components.TeleportComponent[1].enabled=true
check(dx+252,dy+242,"portalroom",dx,dy)
-- A newly generated off-grid room prefers its actual scene origin.
local called={}
function init(...) called={...} end
dofile(root.."beacon_portal_scene.lua")
init(dx+50,dy+30,512,512)
assert(called[1]==dx+50 and called[4]==512)
check(dx+252,dy+242,"portalroom",dx+50,dy+30)
-- A fixed scene declaration and an actual shaped shelf are both required.
check(32,-13800)
shelfUnderside=true
loaded=false; check(32,-13800); loaded=true
check(32,-13800,"skywork",0,-13954)
ng=1; check(32,-13800)
shelfX,shelfY=1800,-18000
check(1810,-17900,"skywork",1800,-18000)
ng=0; check(1810,-17900)
shelfX,shelfY=960,31744
check(1280,31900,"hellwork",960,31744)
shelfX,shelfY=9000,12000
check(9128,12154)
print("Beacon anchors: island witnesses, streamed doors, moved scenes, active manifests and sold-out shop geometry passed.")
