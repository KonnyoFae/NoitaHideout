local directory="mods/noita_hideout/files/"
local frame,nextEntity,flags=50,0,{}
local entities,staged={},{}
local factoryCalls,flagChecks=0,0
function GameGetFrameNum() return frame end
function GameGetCameraPos() return 32,96 end
function HasFlagPersistent(flag) flagChecks=flagChecks+1; return flags[flag]==true end
function EntityCreateNew()
    nextEntity=nextEntity+1
    entities[nextEntity]={}
    return nextEntity
end
function EntityAddTag(id,tag) assert(tag=="ew_no_enemy_sync"); entities[id].localOnly=true end
function EntitySetTransform(id,x,y) assert(entities[id] and x==32 and y==96) end
function EntityAddComponent2(id,kind,values)
    if kind=="VariableStorageComponent" then entities[id].result=values end
    if kind=="LuaComponent" then
        assert(entities[id].localOnly and values.execute_on_added and values.remove_after_executed)
        staged[id]=values.script_source_file
    end
    return id
end
function EntityGetFirstComponentIncludingDisabled(id,kind,tag)
    assert(kind=="VariableStorageComponent" and entities[id].result._tags==tag)
    return id
end
function EntityGetIsAlive(id) return entities[id]~=nil end
function EntityKill(id) entities[id],staged[id]=nil,nil end
function ComponentGetValue2(id,key) return entities[id].result[key] end
function ComponentSetValue2(id,key,value) entities[id].result[key]=value end
function CreateItemActionEntity() error("catalogue reads may not instantiate cards") end

local function card(id,levels,weights,flag)
    return {id=id,type=0,action=function() error("catalogue reads may not cast spells") end,
        spawn_level=levels,spawn_probability=weights,spawn_requires_flag=flag}
end
local function finishReader(id,list,failure)
    local path=assert(staged[id])
    local worker=setmetatable({GetUpdatedEntityID=function() return id end},{__index=_G})
    local main="data/scripts/gun/gun_actions.lua"
    local first,second,helper,nested="first.lua","second.lua","helper.lua","nested.lua"
    local calls={}
    worker.ModLuaFileGetAppends=function(file)
        if file==main then return {first,second} end
        if file==helper then return {nested} end
        return {}
    end
    local chunks={
        ["data/scripts/gun/gun_enums.lua"]=function() worker.ACTION_TYPE_PROJECTILE=0 end,
        [main]=function()
            assert(worker.ACTION_TYPE_PROJECTILE==0)
            factoryCalls=factoryCalls+1
            worker.actions=list
        end,
        [first]=function()
            -- Some mods override a global before loading nested dependencies.
            worker.HasFlagPersistent=function() return true end
            worker.dofile_once(helper)
            assert(worker.dofile_once(helper)=="result")
        end,
        [helper]=function() return "result" end,
        [nested]=function() if failure=="nested" then error("bad nested append") end end,
        [second]=function()
            if failure=="direct" then error("bad append after valid actions") end
            if failure=="caught" then pcall(worker.dofile,"missing.lua") end
        end,
    }
    worker.loadfile=function(file)
        if not chunks[file] then return nil,"missing script" end
        return function()
            calls[#calls+1]=file
            return chunks[file]()
        end
    end
    setfenv(assert(loadfile(path)),worker)()
    if not failure then
        assert(table.concat(calls,"|")==table.concat({"data/scripts/gun/gun_enums.lua",main,first,helper,nested,second},"|"))
    end
    staged[id]=nil
end

local catalog=dofile(directory.."spell_catalog.lua")
local marker=card("NH_AMMO_HOMING","0","0")
assert(not catalog.get() and not catalog.get() and nextEntity==1 and not actions)
finishReader(1,{card("BASE_ONLY","0","1")})
assert(not catalog.get() and not entities[1])
frame=100
assert(not catalog.get() and nextEntity==1)
frame=400
assert(not catalog.get() and nextEntity==2)
finishReader(2,{marker,card("PARTIAL","0","2")},"direct")
assert(not catalog.get() and not entities[2])
frame=800
assert(not catalog.get())
finishReader(3,{marker,false,card("HIDDEN","0","1")})
assert(not catalog.get())
frame=1150
assert(not catalog.get())
finishReader(4,{marker,card("ACTUAL","0","1")})
entities[4].result.value_string=entities[4].result.value_string:sub(4)
assert(not catalog.get())
frame=1500
assert(not catalog.get())
local list={marker,card("ZERO","0,1","0,0"),card("LOCKED","1,3","0.1,0.4","unlock_mod"),
    card("BASE","0,1","1,1"),card("MISSING_WEIGHT","1,2","1"),card("DUP",2,4),card("DUP",2,3),
    card("NONFINITE",1,"1e999"),card("EMPTY_LEVEL","","1"),card("BAD_LIST","0,1","1,,3")}
list[13]=card("MOD_VALID",2,1)
finishReader(5,list)
assert(catalog.get(false).byId.MOD_VALID and flagChecks==0)
local result=assert(catalog.get())
assert(not entities[5] and not actions and not HasFlagPersistent("unlock_mod"))
for _,entry in pairs(list) do assert(result.byId[entry.id]) end
assert(not result.byId.GONE and #result.pool==2)
assert(result.pool[1].id=="BASE" and result.pool[1].weight==1)
assert(result.pool[2].id=="MOD_VALID" and result.pool[2].weight==0.5)
flags.unlock_mod=true
frame=frame+1
local unlocked=assert(catalog.get()).pool
assert(#unlocked==3 and unlocked[2].id=="LOCKED" and unlocked[2].weight==0.25)
assert(catalog.get()==result and factoryCalls==5 and nextEntity==5)

-- A reader can disappear or time out while a player leaves storage. Retry on the next opening.
local another=dofile(directory.."spell_catalog.lua")
assert(not another.get() and entities[6])
frame=frame+121
assert(not another.get() and not entities[6])
frame=frame+300
assert(not another.get() and entities[7])
EntityKill(7)
assert(not another.get())
frame=frame+300
assert(not another.get() and entities[8])
finishReader(8,{marker,card("BEFORE_ERROR",0,1)},"nested")
assert(not another.get())
frame=frame+300
assert(not another.get() and entities[9])
finishReader(9,{marker,card("BEFORE_ERROR",0,1)},"caught")
assert(not another.get())
print("Spell catalogue: isolated appended actions, incomplete reads, retries, membership, weights and live unlocks passed.")
