-- Factory attachments and Lua callbacks remain native. Payloads contain only
-- persistent gameplay values; world entity IDs never survive the transaction.
local D=dofile("mods/noita_hideout/files/deepend_cards.lua")
local active=true
function ModIsEnabled(name) return active and name=="deep_end" end
local function entity() return {cs={},children={},tags={}} end
local function component(e,kind,fields,tags)
    local c={kind=kind,fields=fields or {},tags=tags or ""}
    e.cs[#e.cs+1]=c; return c
end
function EntityGetAllComponents(e) return e.cs end
function EntityGetAllChildren(e) return e.children end
function EntityGetComponentIncludingDisabled(e,kind)
    local out={}
    for _,c in ipairs(e.cs) do if c.kind==kind then out[#out+1]=c end end
    return out
end
function ComponentGetTypeName(c) return c.kind end
function ComponentGetTags(c) return c.tags end
function ComponentGetIsEnabled(c) return true end
function ComponentHasTag(c,tag) return (","..c.tags..","):find(","..tag..",",1,true)~=nil end
function ComponentGetMembers(c) return c.fields end
function ComponentGetValue2(c,key) return c.fields[key] end
function ComponentSetValue2(c,key,v) c.fields[key]=v end
function EntityGetTransform() return 0,0 end
function EntityHasTag(e,t) return e.tags[t]==true end
function EntityAddTag(e,t) e.tags[t]=true end
function EntityRemoveTag(e,t) e.tags[t]=nil end
local destroyed=0
function EntityKill(e) assert(not e.dead); e.dead=true; destroyed=destroyed+1 end
local function script(e,file,interval,tags)
    return component(e,"LuaComponent",{script_source_file="data/scripts/"..file,
        execute_every_n_frame=interval,mTimesExecuted=0,execute_on_added=false,execute_on_removed=false},tags)
end
function CreateItemActionEntity(id)
    local e=entity()
    if id=="DE_ENERGY_SHIELD_POD" then
        script(e,"gun/de_shield_activation.lua",3,"enabled_in_hand")
        for i=1,2 do
            local sub=entity(); e.children[i]=sub
            component(sub,"EnergyShieldComponent",{energy=0,max_energy=0.65,radius=17},"enabled_in_hand")
        end
    elseif id=="DE_TR_PRISMA" then
        script(e,"projectiles/de_terraprisma_switch.lua",1,"enabled_in_hand")
    elseif id=="DE_FLOATING_WANNO" then
        EntityAddTag(e,"de_plankter_wand")
        script(e,"gun/de_plankter.lua",2,"enabled_in_hand")
        component(e,"VariableStorageComponent",{name="",value_int=0,value_float=0,value_string="",value_bool=false},"enabled_in_hand")
    elseif id=="DE_SNIPERSCOPE" then
        script(e,"gun/de_shield_activation.lua",3,"enabled_in_hand")
        local sub=entity(); e.children[1]=sub
        script(sub,"gun/de_sniper_fire.lua",6); script(sub,"gun/de_sniper_aim.lua",1)
        component(sub,"VariableStorageComponent",{name="wand_state",value_int=2,value_float=0,value_bool=false,value_string="3872"})
    elseif id=="ENERGY_SHIELD" or id=="ENERGY_SHIELD_SECTOR" then
        component(e,"EnergyShieldComponent",{energy=0,max_energy=1,radius=16},"enabled_in_hand")
    elseif id=="TINY_GHOST" then
        script(e,"animals/tiny_ghost_move.lua",1,"enabled_in_hand")
        script(e,"animals/tiny_ghost_shoot.lua",25,"enabled_in_hand")
        local switch=script(e,"animals/tiny_ghost_enabled_changed.lua",-1,"enabled_in_hand")
        switch.fields.script_enabled_changed=switch.fields.script_source_file
        switch.fields.script_source_file=nil
    elseif id=="TOUCH_GRASS" then
        script(e,"projectiles/touch_grass.lua",20,"enabled_in_hand,enabled_in_world")
        component(e,"VariableStorageComponent",{name="",value_int=0,value_float=0,value_string="",value_bool=false},"enabled_in_hand")
    end
    return e
end
local function capture(e,id) return D.capture(e,id,assert(D.spec(id))) end
local id="DE_ENERGY_SHIELD_POD"
local pod=CreateItemActionEntity(id)
pod.children[1].cs[1].fields.energy=0.42
pod.children[2].cs[1].fields.energy=0.11
pod.cs[1].fields.mTimesExecuted=543
local saved=capture(pod,id)
assert(saved.energy[1]==0.42 and saved.energy[2]==0.11 and destroyed==1)
local clone=CreateItemActionEntity(id)
D.restore(clone,id,saved)
assert(#clone.children==2 and clone.children[1].cs[1].fields.energy==0.42 and clone.children[2].cs[1].fields.energy==0.11)
assert(destroyed==1)
component(pod.children[1],"LuaComponent",{script_source_file="mods/other/added.lua"})
assert(not pcall(capture,pod,id) and not pod.dead and not pod.children[1].dead)
clone.cs[1].fields.script_damage_received="mods/other/damage.lua"
assert(not pcall(capture,clone,id))
clone.cs[1].fields.script_damage_received=nil
clone.cs[1].fields.execute_every_n_frame=2
assert(not pcall(capture,clone,id))
local prisma=CreateItemActionEntity("DE_TR_PRISMA")
prisma.tags.de_terraprisma_ai_disabled=true
local p=capture(prisma,"DE_TR_PRISMA")
component(prisma,"DamageModelComponent",{hp=5})
assert(not pcall(capture,prisma,"DE_TR_PRISMA") and not prisma.dead)
local other=CreateItemActionEntity("DE_TR_PRISMA")
D.restore(other,"DE_TR_PRISMA",p)
assert(other.tags.de_terraprisma_ai_disabled)
local floating=CreateItemActionEntity("DE_FLOATING_WANNO")
floating.cs[2].fields.value_int=3
local f=capture(floating,"DE_FLOATING_WANNO")
other=CreateItemActionEntity("DE_FLOATING_WANNO")
D.restore(other,"DE_FLOATING_WANNO",f); assert(other.cs[2].fields.value_int==3)
local scope=CreateItemActionEntity("DE_SNIPERSCOPE")
local s=capture(scope,"DE_SNIPERSCOPE"); assert(not s.wand_state and s.version==1)
scope.children[1].cs[3].fields.value_bool=true
assert(not pcall(capture,scope,"DE_SNIPERSCOPE"))
local freshScope=CreateItemActionEntity("DE_SNIPERSCOPE")
freshScope.children[1].cs[3].fields.value_bool=true
D.restore(freshScope,"DE_SNIPERSCOPE",s)
local cache=freshScope.children[1].cs[3].fields
assert(not cache.value_bool and cache.value_int==0 and cache.value_string=="NULL_ENTITY")
active=false
assert(not D.spec("DE_TR_PRISMA") and not pcall(D.restore,prisma,"DE_TR_PRISMA",p))
for _,id in ipairs({"ENERGY_SHIELD","ENERGY_SHIELD_SECTOR"}) do
    local shield=CreateItemActionEntity(id)
    shield.cs[1].fields.energy=0.36
    local saved=capture(shield,id)
    local restored=CreateItemActionEntity(id)
    D.restore(restored,id,saved)
    assert(restored.cs[1].fields.energy==0.36)
end
local ghost=CreateItemActionEntity("TINY_GHOST")
assert(capture(ghost,"TINY_GHOST").version==1)
ghost.cs[3].fields.script_enabled_changed=nil
ghost.cs[3].fields.script_shot="data/scripts/animals/tiny_ghost_enabled_changed.lua"
assert(not pcall(capture,ghost,"TINY_GHOST"))
local grass=CreateItemActionEntity("TOUCH_GRASS")
assert(not capture(grass,"TOUCH_GRASS").count)
grass.cs[2].fields.value_int=3
assert(not pcall(capture,grass,"TOUCH_GRASS"))
print("Deepend passive cards preserve shield energy, toggle and charge; unknown callbacks and pending shots keep the original.")
