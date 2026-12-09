-- Exercise material discovery and disposal against real NH1 profile commits.
local settings,flags,frame={},{},1
local refusePublish=false
function ModSettingGet(key) return settings[key] end
function ModSettingSet(key,value)
    if not (refusePublish and key:match("_revision$")) then settings[key]=value end
end
function HasFlagPersistent(key) return flags[key]==true end
function AddFlagPersistent(key) flags[key]=true end
function GameGetFrameNum() return frame end

local classes={{"water"},{"sand","mod_dust"},{"steam"},{"fire"},{"rock","ice"}}
local names={[0]="air","water","sand","mod_dust","steam","fire","rock","ice","hidden_cell"}
local ids,lookups={},{}
for id,name in pairs(names) do ids[name]=id end
local function list(i)
    return function(statics,particles)
        assert(statics and particles)
        return classes[i]
    end
end
CellFactory_GetAllLiquids,CellFactory_GetAllSands=list(1),list(2)
CellFactory_GetAllGases,CellFactory_GetAllFires,CellFactory_GetAllSolids=list(3),list(4),list(5)
function CellFactory_GetName(id) return names[id] end
function CellFactory_GetType(name)
    lookups[name]=(lookups[name] or 0)+1
    if name=="ambiguous" then return ids.rock end
    return ids[name] or (name=="lost_powder" and -1 or 0)
end
dofile("mods/noita_hideout/files/store.lua")
dofile("mods/noita_hideout/files/potion.lua")

local gases=classes[3]
classes[3]={}
assert(not NHPotion.materialsReady() and NHPotion.materialAvailable("lost_liquid")==nil)
assert(NHPotion.materialAvailable("nh_philosopher_stone")==true)
classes[3],frame=gases,32
assert(NHPotion.materialsReady())
for _,name in pairs(names) do assert(NHPotion.materialAvailable(name)==true) end
assert(NHPotion.materialAvailable("ambiguous")==nil)
assert(NHPotion.materialAvailable("lost_powder")==false and NHPotion.materialAvailable("lost_liquid")==false)
for _=1,3 do
    assert(NHPotion.materialAvailable("lost_liquid")==false)
    assert(NHPotion.materialName("lost_liquid","en")=="lost_liquid")
    assert(not NHPotion.contentsColor({materials={lost_liquid=2,water=3}}))
end
assert(lookups.lost_liquid==1 and lookups.ambiguous==1 and not lookups.nh_philosopher_stone)
assert(NHPotion.materialSlot("mod_dust")==2 and not NHPotion.materialSlot("ice"))

local function load() return assert(NHStore.load()) end
local s=load()
local function container(variant,materials)
    return {kind="potion",capacity=1000,variant=variant,materials=materials}
end
s.levels.salvage=1
s.warehouse={{id=1,slot=1,item=container(nil,{water=30,rock=2,steam=1,lost_liquid=7,lost_powder=9})},
    {slot=2,item=container("powder_stash",{lost_powder=11,mod_dust=2})},
    {id=3,slot=3,item=container(nil,{water=50})},{id=4,slot=4,item=container(nil,{lost_liquid=10})}}
s.nextItemId=5
s.materials={water=1,lost_liquid=120,lost_powder=8}
s.resources={nh_philosopher_stone=999}
assert(NHStore.commit(s))
local function request(s,i)
    local row=s.warehouse[i]
    return {id=row.id,kind=row.item.kind,slot=row.slot,revision=s.revision,expected=NHPotion.inspectContents(row.item)}
end
local function purge(s,name,n,revision)
    return NHPotion.purgeMaterial(s,{key=name,amount=n,revision=revision or s.revision})
end
s=load()
assert(not purge(s,"lost_liquid",119) and not purge(s,"lost_liquid",120,s.revision-1))
assert(not purge(s,"water",1) and not purge(s,"nh_philosopher_stone",999))
classes[1][2]="lost_liquid" -- restored mod between the preview and confirmation
assert(not purge(s,"lost_liquid",120) and s.materials.lost_liquid==120)
classes[1][2]=nil
classes[3]={}
assert(not purge(s,"lost_liquid",120) and s.materials.lost_liquid==120)
classes[3]=gases
assert(purge(s,"lost_liquid",120) and s.materials.water==1 and s.materials.lost_powder==8 and s.resources.nh_philosopher_stone==999)
assert(not purge(s,"lost_liquid",120))
refusePublish=true
assert(not NHStore.commit(s))
refusePublish=false
s=load()
assert(s.materials.lost_liquid==120 and purge(s,"lost_liquid",120) and NHStore.commit(s))

s=load()
local req=request(s,1)
assert(req.expected.lost_liquid==7 and req.expected.lost_powder==9 and req.expected.water==nil)
assert(not NHPotion.inspectContents(s.warehouse[3].item))
s.levels.salvage=0
assert(not NHPotion.salvageMissingContainer(s,req))
s.levels.salvage=1
for _,bad in ipairs({{id=2},{slot=3},{kind="spell"},{revision=s.revision-1},{expected={lost_liquid=7}}}) do
    local invalid={}
    for k,v in pairs(req) do invalid[k]=v end
    for k,v in pairs(bad) do invalid[k]=v end
    assert(not NHPotion.salvageMissingContainer(s,invalid))
end
classes[2][3]="lost_powder"
assert(not NHPotion.salvageMissingContainer(s,req) and #s.warehouse==4)
classes[2][3]=nil
s.warehouse[1].item.materials.ambiguous=3
local certain,identified=NHPotion.inspectContents(s.warehouse[1].item)
assert(not identified and certain.lost_liquid==7)
assert(not NHPotion.salvageMissingContainer(s,req) and s.materials.water==1)
s.warehouse[1].item.materials.ambiguous=nil
s.resources.mat_ceramic=NHStore.maxResourceAmount
assert(not NHPotion.salvageMissingContainer(s,req) and #s.warehouse==4 and s.materials.water==1)
s.resources.mat_ceramic=nil
s.materials.water=NHStore.maxMaterialAmount
assert(not NHPotion.salvageMissingContainer(s,req) and not s.resources.mat_ceramic)
s.materials.water=1
for i=1,NHStore.warehouseCapacity(s,"materials")-2 do s.materials["filled"..i]=1 end
assert(not NHPotion.salvageMissingContainer(s,req) and #s.warehouse==4 and not s.materials.rock)
s=load()
assert(NHPotion.salvageMissingContainer(s,request(s,1)))
assert(#s.warehouse==3 and s.resources.mat_ceramic==2 and s.containerSalvageProgress==1 and s.materials.water==31 and s.materials.rock==2 and s.materials.steam==1)
assert(not s.materials.lost_liquid and s.materials.lost_powder==8)
refusePublish=true
assert(not NHStore.commit(s))
refusePublish=false
s=load()
assert(#s.warehouse==4 and s.warehouse[1].item.materials.lost_liquid==7 and not s.resources.mat_ceramic and not s.containerSalvageProgress)
assert(NHPotion.salvageMissingContainer(s,request(s,1)) and NHStore.commit(s))
s=load()
assert(NHPotion.salvageMissingContainer(s,request(s,1)) and s.materials.mod_dust==2) -- id-less legacy pouch (+2 mat_resin)
assert(NHPotion.salvageMissingContainer(s,request(s,2))) -- every component is missing, still refund the shell (+2 mat_ceramic)
assert(not NHPotion.salvageMissingContainer(s,request(s,1))) -- valid flask still uses the normal path
assert(NHStore.salvage(s,{kind="potion",id=3,slot=3,mode="store_contents"}))
assert(s.resources.mat_ceramic==6 and s.resources.mat_resin==2 and s.containerSalvageProgress==4 and s.materials.water==81 and not next(s.warehouse))
local orphan=container(nil,{lost_liquid=5})
assert(NHPotion.storeContents(s,orphan) and s.materials.lost_liquid==5 and not next(orphan.materials))
print("Material compatibility: complete palette, stale proposals, mixed flasks and powders, capacity and NH1 rollback passed.")
