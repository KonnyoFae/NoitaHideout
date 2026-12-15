local injectors=dofile("mods/noita_hideout/files/injectors.lua")
local base="mods/noita_hideout/files/"
local entities,updating={},nil
local function read(path)
    local f=assert(io.open(path,"rb"))
    local bytes=f:read("*a")
    f:close()
    return bytes
end
local function entity(tag)
    local id=#entities+1
    entities[id]={alive=true,tag=tag,tags={[tag]=true},components={},children={}}
    return id
end
local function component(id,kind,fields)
    local list=entities[id].components[kind] or {}
    entities[id].components[kind]=list
    fields._tagSet={}
    for t in tostring(fields._tags or ""):gmatch("[^,]+") do fields._tagSet[t]=true end
    list[#list+1]=fields
    return fields
end
function EntityGetAllChildren(id,tag)
    local live={}
    for _,child in ipairs(entities[id].children) do
        if entities[child].alive and (not tag or entities[child].tags[tag]) then live[#live+1]=child end
    end
    return live
end
function EntityLoad(path)
    local xml=read(path)
    local id=entity(assert(xml:match('<Entity [^>]*tags="([^"]+)"')))
    for kind,attributes in xml:gmatch("<(%w+Component)%s+([^>]+)/>") do
        local fields={}
        for name,value in attributes:gmatch('([%w_]+)="([^"]*)"') do fields[name]=tonumber(value) or value end
        component(id,kind,fields)
    end
    return id
end
function EntityKill(id) entities[id].alive=false end
function EntityGetIsAlive(id) return entities[id] and entities[id].alive or false end
function EntityGetParent(id) return entities[id].parent end
function EntityHasTag(id,tag) return entities[id].tags[tag]==true end
function EntityAddTag(id,tag) entities[id].tags[tag]=true end
function EntityRemoveTag(id,tag) entities[id].tags[tag]=nil end
function EntityGetTransform() return 0,0 end
function EntityAddChild(id,child)
    entities[child].parent=id
    table.insert(entities[id].children,child)
end
function EntityGetComponent(id,kind,tag)
    local list=entities[id].components[kind]
    if not list or not tag then return list end
    local out={}
    for _,c in ipairs(list) do if c._tagSet[tag] then out[#out+1]=c end end
    return out
end
function EntityGetComponentIncludingDisabled(id,kind,tag) return EntityGetComponent(id,kind,tag) end
function EntityGetFirstComponentIncludingDisabled(id,kind,tag)
    local list=EntityGetComponent(id,kind,tag)
    return list and list[1] or nil
end
function EntityAddComponent2(id,kind,fields) return component(id,kind,fields or {}) end
function EntityRemoveComponent(id,comp)
    for _,list in pairs(entities[id].components) do
        for i=#list,1,-1 do if list[i]==comp then table.remove(list,i) end end
    end
end
function ComponentHasTag(c,tag) return c._tagSet[tag]==true end
function ComponentAddTag(c,tag) c._tagSet[tag]=true end
function ComponentRemoveTag(c,tag) c._tagSet[tag]=nil end
function ComponentGetValue2(c,key) return c[key] end
function ComponentSetValue2(c,key,value) c[key]=value end
function GetUpdatedEntityID() return updating end

local player=entity("player_unit")
local damage=component(player,"DamageModelComponent",{hp=1,max_hp=5})
local plat=component(player,"CharacterPlatformingComponent",{run_velocity=154,velocity_min_x=-57,velocity_max_x=57,fly_velocity_x=52,jump_velocity_y=-95})
local paid=0
local function pay(spend) paid=paid+1; return true,100-(spend or 25) end
local function reject() return nil,"rejected" end
local function active(id) return EntityGetAllChildren(player,injectors.get(id).tag)[1] end

assert(#injectors.order==14 and injectors.uses==100)
local native={
    fire={"PROTECTION_FIRE","PROTECTION_ELECTRICITY","PROTECTION_FREEZE"},
    haste={"MOVEMENT_FASTER"},
    invisible={"INVISIBILITY"},
    rage={"CRITICAL_HIT_BOOST","MOVEMENT_FASTER"},
    physical={"PROTECTION_MELEE"},
    poison={"PROTECTION_RADIOACTIVITY"},
    resist_all={"PROTECTION_ALL"},
}
for _,id in ipairs(injectors.order) do
    local d=injectors.get(id)
    assert(d.seconds>=60,id.." base duration must be >= 60s")
    local item=read(base.."items/"..d.filename..".xml")
    assert(item:find('ui_sprite="'..d.icon..'"',1,true) and item:find("noita_hideout_dose,",1,true),id)
    assert(read(d.icon):sub(1,8)=="\137PNG\r\n\26\n")
    local ok,reason=injectors.use(player,id,reject)
    assert(not ok and reason=="rejected" and not active(id) and not entities[#entities].alive,id)
    local previous=paid
    ok,reason=injectors.use(player,id,pay)
    assert(ok and reason==100-d.durabilityCost and paid==previous+1,id)
    local effect=assert(active(id))
    local cfg=assert(EntityGetFirstComponentIncludingDisabled(effect,"VariableStorageComponent","nh_inj_state"),id)
    assert(cfg.name==id and cfg.value_int==d.seconds*60,id)
    if native[id] then
        local found={}
        for _,ge in ipairs(EntityGetComponent(effect,"GameEffectComponent") or {}) do
            found[ge.effect]=ge.frames
        end
        for _,effName in ipairs(native[id]) do
            local want=(effName=="PROTECTION_ALL" and d.invulnSeconds) and (d.invulnSeconds*60) or (d.seconds*60)
            assert(found[effName]==want,id.." missing native "..effName)
        end
    end
    cfg.value_int=15
    assert(not injectors.use(player,id,reject) and cfg.value_int==15,id)
    assert(injectors.use(player,id,pay) and cfg.value_int==d.seconds*60 and paid==previous+2,id)
    assert(#EntityGetAllChildren(player,d.tag)==1 and active(id)==effect,id)
end

-- Emergency Adrenaline (quick_heal): instant +18% + 20 ticks * 1.1% (+22%) over 5s + adrenaline tail
damage.hp,damage.max_hp=1,10
assert(injectors.use(player,"quick_heal",pay))
assert(math.abs(damage.hp-2.8)<1e-6,"instant +18% max HP")
updating=assert(active("quick_heal"))
local tick=assert(loadfile(base.."injector_tick.lua"))
for i=1,20 do tick() end
assert(math.abs(damage.hp-5.0)<1e-6,"+22% rapid burst over 5s")
assert(active("quick_heal"),"adrenaline tail continues for full 60s")

-- Cellular Overdrive (healing_2): reversible +25% temporary MaxHP + 1.5%/s regen + clean restore on expiry
damage.hp,damage.max_hp=4,10
EntityKill(assert(active("healing_2")))
assert(injectors.use(player,"healing_2",pay))
assert(math.abs(damage.max_hp-12.5)<1e-6 and math.abs(damage.hp-6.5)<1e-6)
updating=assert(active("healing_2"))
tick()
assert(math.abs(damage.hp-(6.5+12.5*0.00375))<1e-6)
EntityGetFirstComponentIncludingDisabled(updating,"VariableStorageComponent","nh_inj_state").value_int=15
tick()
assert(not active("healing_2") and math.abs(damage.max_hp-10)<1e-6,"temp MaxHP bonus cleanly restored")

-- Iron Flesh (shield): -45% movement speed & 65% DR, ZERO vanilla shield perk entity, reversible cleanup
local qh=active("quick_heal")
if qh then
    EntityGetFirstComponentIncludingDisabled(qh,"VariableStorageComponent","nh_inj_state").value_int=15
    updating=qh; tick()
end
local shieldXml=read(base.."stimulant_shield.xml")
assert(not shieldXml:find("perks/shield.xml",1,true) and shieldXml:find("injector_tick.lua",1,true))
local baseRun=plat.run_velocity
updating=assert(active("shield"))
tick()
assert(math.abs(plat.run_velocity-baseRun*0.55)<0.1,"Iron Flesh slows run velocity by 45%")
assert(injectors.damageFactor(player)<0.35,"Iron Flesh + active DR drastically reduces damage")
EntityGetFirstComponentIncludingDisabled(updating,"VariableStorageComponent","nh_inj_state").value_int=15
tick()
assert(math.abs(plat.run_velocity-baseRun)<0.1,"Iron Flesh expiry restores exact run velocity")

-- Immortal Revival Serum (regen_mana): standby Extra Life intercepts lethal damage at 60% MaxHP
damage.hp,damage.max_hp=0,10
assert(injectors.tryExtraLife(player,damage))
assert(math.abs(damage.hp-6.0)<1e-6 and not active("regen_mana"))
damage.hp=0
assert(not injectors.use(player,"quick_heal",pay),"cannot inject while dead")

-- Selective Bio-Purge antitoxin tick: clears temporary POISON on player & status child, leaves items/permanent/other buffs intact
updating=assert(active("poison"))
function GameGetGameEffectCount(target,id) assert(target==player and id=="POISON"); return 1 end
local mixed=entity("status")
EntityAddChild(player,mixed)
local toxin=component(mixed,"GameEffectComponent",{effect="POISON",frames=400})
local haste=component(mixed,"GameEffectComponent",{effect="MOVEMENT_FASTER",frames=300})
local permanent=component(mixed,"GameEffectComponent",{effect="POISON",frames=-1})
local held=entity("item")
EntityAddChild(player,held)
component(held,"ItemComponent",{})
local onItem=component(held,"GameEffectComponent",{effect="POISON",frames=100})
local onPlayer=component(player,"GameEffectComponent",{effect="POISON",frames=50})
tick()
assert(toxin.frames==1 and onPlayer.frames==1 and permanent.frames==-1 and onItem.frames==100 and haste.frames==300)
print("Injector catalog: all 14 reworked injectors, 100% durability, Iron Flesh, Cellular Overdrive, Extra Life & Bio-Purge passed.")
