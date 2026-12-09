-- Tiny engine stand-in checks material IDs, one-indexed vectors, and spawn rollback.
dofile("mods/noita_hideout/files/potion.lua")
function ModDoesFileExist(path) return path=="data/entities/items/pickup/potion.xml" end
function ModTextFileGetContent()
    return [[<Entity>
        <LuaComponent script_item_picked_up="data/scripts/items/potion_effect.lua" />
        <LuaComponent script_source_file="data/scripts/items/example_mod_tick.lua" />
        <VariableStorageComponent name="example_charges" />
    </Entity>]]
end
NHPotion.readTemplates()
local ids = {water = 2, slime = 6, magic_liquid_unstable_teleportation = 8, magic_liquid_teleportation = 9}
local next_id, last, entities = 1, nil, {}
local itemAI=dofile("tests/item_ai_fixture.lua")
local kinds = {"MaterialInventoryComponent", "MaterialSuckerComponent", "PotionComponent",
    "DamageModelComponent", "ItemComponent", "LuaComponent", "ExplodeOnDamageComponent",
    "VariableStorageComponent", "GameEffectComponent", "ItemAIKnowledgeComponent","AIKnowledgeComponent"}
local missing_on_add

function EntityLoad(path)
    local e = next_id
    last, next_id = e, e + 1
    entities[e] = {path = path, tags = {}, components = {}}
    for i = 1, 7 do
        local kind = kinds[i]
        entities[e].components[kind] = {
            id = 100 * e + i, barrel_size = 1000, max_capacity = -1, do_reactions = 20,
            hp = 0.5, has_been_picked_by_player = false, on_death_spill = true,
            count_per_material_type = {},
        }
    end
    entities[e].components.LuaComponent.script_item_picked_up = "data/scripts/items/potion_effect.lua"
    entities[e].components.LuaComponent.remove_after_executed = true
    return e
end
function EntityGetFirstComponentIncludingDisabled(e, kind, tag)
    local c = entities[e].components[kind]
    if c and (not tag or c._tags == tag) then return c.id end
end
function EntityGetComponentIncludingDisabled(e, kind)
    local id = EntityGetFirstComponentIncludingDisabled(e, kind)
    return id and {id}
end
local function comp(id)
    return entities[math.floor(id / 100)].components[kinds[id % 100]]
end
function ComponentGetValue2(id, f) return comp(id)[f] end
function ComponentSetValue2(id, f, v) comp(id)[f] = v end
function ComponentGetMembers(id)
    local values=comp(id)
    if ComponentGetTypeName(id)~="ItemAIKnowledgeComponent" then return values end
    local fields={}
    for k,v in pairs(values) do
        if k~="id" and k~="_tags" and k~="disabled" then fields[k]=v end
    end
    return fields
end
function ComponentGetTypeName(id) return kinds[id % 100] end
function ComponentHasTag(id,tag) return comp(id)._tags==tag end
function ComponentGetTags(id) return comp(id)._tags end
function ComponentGetIsEnabled(id) return not comp(id).disabled end
function EntitySetComponentIsEnabled(_,id,enabled) comp(id).disabled=not enabled end
function EntityGetAllComponents(e)
    local result = {}
    for _, c in pairs(entities[e].components) do result[#result+1] = c.id end
    return result
end
function EntityAddComponent2(e, kind, fields)
    for i, name in ipairs(kinds) do
        if name == kind then
            fields.id = 100 * e + i
            entities[e].components[kind] = fields
            return fields.id
        end
    end
    error("Unknown fixture component: " .. kind)
end
function GameGetPotionColorUint() return 0xff0011ff end
function EntityGetFilename(e) return entities[e].path end
function EntityGetName(e) return entities[e].name or "" end
function EntityHasTag(e, tag) return entities[e].tags[tag] or false end
function EntityAddTag(e, tag) entities[e].tags[tag] = true end
function EntityGetTags(e)
    local result = {}
    for tag in pairs(entities[e].tags) do result[#result+1] = tag end
    return table.concat(result, ",")
end
function EntityGetAllChildren(e) return entities[e].children end
function EntityRemoveComponent(e, id) entities[e].components[kinds[id % 100]] = nil end
function CellFactory_GetType(s) return ids[s] or -1 end
function CellFactory_GetName(id)
    for name, n in pairs(ids) do if n == id then return name end end
end
function AddMaterialInventoryMaterial(e, name, n)
    local contents = entities[e].components.MaterialInventoryComponent.count_per_material_type
    local key = ids[name] + 1
    if missing_on_add ~= name then contents[key] = (contents[key] or 0) + n end
end
function RemoveMaterialInventoryMaterial(e, name)
    assert(name == "")
    entities[e].components.MaterialInventoryComponent.count_per_material_type = {}
end
function EntityKill(e)
    assert(not entities[e].components.MaterialInventoryComponent.on_death_spill)
    assert(not entities[e].components.LuaComponent)
    assert(not entities[e].components.ExplodeOnDamageComponent)
    entities[e].killed = true
end
function GameKillInventoryItem(owner, e)
    entities[e].removed_from = owner
    EntityKill(e)
end

local sample = assert(NHPotion.sample(0, 0))
local data = assert(NHPotion.capture(sample))
assert(data.materials.slime == 250 and data.materials.magic_liquid_unstable_teleportation == 250)
assert(data.capacity == 1000 and data.reactions == 0)
assert(NHPotion.label(data, "zh"):find("250", 1, true))
local restored = assert(NHPotion.restore(data, 0, 0))
local again = assert(NHPotion.capture(restored))
assert(again.materials.slime == 250 and again.materials.magic_liquid_unstable_teleportation == 250)
assert(again.reactions == 0)
NHPotion.discard(restored, 77)
assert(entities[restored].killed and entities[restored].removed_from == 77)

assert(data.color==0xff0011ff and NHPotion.contentsColor(data)==data.color)
assert(not NHPotion.contentsColor({materials={},color=data.color}))

local unknown = {kind = "potion", materials = {missing_mod_liquid = 500}}
local before = next_id
assert(not NHPotion.restore(unknown, 0, 0) and next_id == before)
missing_on_add = "slime"
assert(not NHPotion.restore(again, 0, 0) and entities[last].killed)
local mimic = EntityLoad("data/entities/items/pickup/potion_mimic.xml")
assert(not NHPotion.capture(mimic) and not entities[mimic].killed)
entities[sample].components.MaterialInventoryComponent.count_per_material_type[3] = 2.5
assert(not NHPotion.capture(sample) and not entities[sample].killed)
print("Potion round-trip, recipe quantities, unsupported flasks and failed spawn rollback passed")

local water = EntityLoad("??sav/player.xml")
entities[water].components.ItemComponent.ui_sprite="data/ui_gfx/items/potion.png"
AddMaterialInventoryMaterial(water,"water",683)
local flask=assert(NHPotion.capture(water))
assert(assert(NHPotion.capture(assert(NHPotion.restore(flask,0,0)))).materials.water==683)

missing_on_add=nil
for _,variant in ipairs({"powder_stash","jar","jar_of_urine","potion_aggressive"}) do
    local path="data/entities/items/pickup/"..variant..".xml"
    local container=EntityLoad(path)
    AddMaterialInventoryMaterial(container,"slime",37)
    local record=assert(NHPotion.capture(container))
    assert(record.variant==variant and record.materials.slime==37)
    local rebuilt=assert(NHPotion.restore(record,0,0))
    assert(entities[rebuilt].path==path)
    entities[rebuilt].path="??sav/player.xml"
    local saved=assert(NHPotion.capture(rebuilt))
    assert(saved.variant==variant and saved.materials.slime==37)
end

-- Full discovery rewards keep both capacity and contents after a physical round trip.
for _,reward in ipairs({
    {kind="potion",materials={water=1000},capacity=1000},
    {kind="potion",variant="powder_stash",materials={slime=1500},capacity=1500},
}) do
    local rebuilt=assert(NHPotion.restore(reward,0,0))
    local saved=assert(NHPotion.capture(rebuilt))
    assert(saved.capacity==reward.capacity and NHPotion.fillLevel(saved)==reward.capacity)
end

-- Exercise the public transfer path, including ownership, journaling and the restored flask.
do
    dofile("mods/noita_hideout/files/store.lua")
    dofile("mods/noita_hideout/files/transfers.lua")
    local player, held = EntityLoad("data/entities/player.xml"), nil
    entities[player].components = {}
    EntityAddTag(player,"player_unit")
    function EntityGetIsAlive(e) return entities[e] and not entities[e].killed end
    function EntityGetParent(e) return entities[e].parent or 0 end
    function EntityGetRootEntity(e)
        while entities[e].parent do e=entities[e].parent end
        return e
    end
    function GameGetAllInventoryItems() return {held} end
    function EntityGetTransform() return 0, 0 end
    function GameGetFrameNum() return 42 end
    local settings,flags,globals = {},{},{}
    function ModSettingGet(k) return settings[k] end
    function ModSettingSet(k,v) settings[k]=v end
    function HasFlagPersistent(k) return flags[k] end
    function AddFlagPersistent(k) flags[k]=true end
    function GlobalsGetValue(k,v) return globals[k] or v end
    function GlobalsSetValue(k,v) globals[k]=v end
    local state = assert(NHStore.load())
    NHStore.newRun(state)
    assert(NHStore.commit(state))
    local originalRevision, originalId = state.revision, state.nextItemId
    local function bottle(path)
        held = EntityLoad(path)
        entities[held].parent = player
        entities[held].components.ItemComponent.ui_sprite = "data/ui_gfx/items/potion.png"
        AddMaterialInventoryMaterial(held, "water", 683)
        return held
    end
    local function refused(reason, detail)
        for _,dest in ipairs({"warehouse","safe","docks"}) do
            local ok, why = NHTransfers.deposit(state, player, dest, held)
            assert(not ok, dest.." accepted a flask with "..detail)
            assert(why:find(reason,1,true) and why:find(detail,1,true), why)
        end
        assert(EntityGetIsAlive(held) and EntityGetParent(held)==player and not entities[held].removed_from)
        assert(entities[held].components.MaterialInventoryComponent.count_per_material_type[3]==683)
        assert(not EntityHasTag(held,"noita_hideout_transfer_item"))
        assert(#state.warehouse==0 and state.revision==originalRevision and state.nextItemId==originalId)
    end
    local script = "mods/example/flask_tick.lua"
    for _,path in ipairs({"data/entities/items/pickup/potion_water.xml","??sav/player.xml",
        "data/entities/items/pickup/jar.xml","data/entities/items/pickup/powder_stash.xml"}) do
        local e = bottle(path)
        itemAI.add(e,false)
        entities[e].components.LuaComponent.script_source_file = script
        refused("script",script)
        itemAI.check(e,false)
        assert(entities[e].components.LuaComponent.script_source_file==script)
    end
    local e = bottle("data/entities/items/pickup/potion_empty.xml")
    local patched = "data/scripts/items/example_mod_tick.lua"
    entities[e].components.LuaComponent.script_throw_item = patched
    refused("script",patched)
    e = bottle("data/entities/items/pickup/potion_water.xml")
    entities[e].components.LuaComponent.remove_after_executed = false
    refused("script","remove_after_executed")
    e = bottle("data/entities/items/pickup/potion.xml")
    entities[e].components.LuaComponent.disabled=true
    refused("script","disabled")
    e = bottle("data/entities/items/pickup/potion_empty.xml")
    EntityAddComponent2(e,"VariableStorageComponent",{name="example_charges",value_int=3})
    refused("state","example_charges")
    assert(entities[e].components.VariableStorageComponent.value_int==3)
    e = bottle("data/entities/items/pickup/potion_milk.xml")
    EntityAddComponent2(e,"VariableStorageComponent",{name="potion_material",value_string="milk",value_int=9})
    refused("state","potion_material")
    entities[e].components.VariableStorageComponent.value_int=0
    entities[e].components.VariableStorageComponent.value_string="quest_stage"
    refused("state","potion_material")
    e = bottle("data/entities/items/pickup/potion.xml")
    itemAI.add(e,true)
    EntityAddComponent2(e,"GameEffectComponent",{effect="CUSTOM"})
    refused("component","GameEffectComponent")
    e = bottle("data/entities/items/pickup/potion.xml")
    EntityAddComponent2(e,"AIKnowledgeComponent",{})
    refused("component","AIKnowledgeComponent")
    e = bottle("data/entities/items/pickup/potion.xml")
    local ai=itemAI.add(e,true)
    ComponentSetValue2(ai,"future_ai_state",7)
    refused("field","future_ai_state")
    ComponentSetValue2(ai,"future_ai_state",nil)
    for field in pairs(ComponentGetMembers(ai)) do
        ComponentSetValue2(ai,field,field=="ranged_min_distance" and 0 or field=="is_safe")
    end
    ComponentSetValue2(ai,"_tags","")
    local defaultRecord=assert(NHPotion.capture(e))
    local plainAI=assert(NHPotion.restore(defaultRecord,0,0))
    local restoredAI=assert(EntityGetFirstComponentIncludingDisabled(plainAI,"ItemAIKnowledgeComponent"))
    assert(ComponentGetIsEnabled(restoredAI) and ComponentGetValue2(restoredAI,"is_safe")==true)
    assert(ComponentGetValue2(restoredAI,"is_known")==false and ComponentGetValue2(restoredAI,"ranged_min_distance")==0)
    defaultRecord.aiKnowledge.is_safe,defaultRecord.aiKnowledge.enabled=true,true
    defaultRecord.aiKnowledge.tags="test_ai_profile"
    assert(NHPotion.isMaterialContainer(defaultRecord))
    local factory,templateAI,templateFields=EntityLoad
    function EntityLoad(path)
        local shell=factory(path)
        templateAI=itemAI.add(shell,false)
        templateFields=comp(templateAI)
        ComponentSetValue2(templateAI,"_tags","template_a,template_b")
        return shell
    end
    local copy=assert(NHPotion.restore(defaultRecord,0,0))
    EntityLoad=factory
    local copyAI=assert(EntityGetFirstComponentIncludingDisabled(copy,"ItemAIKnowledgeComponent"))
    -- This mock derives IDs from entity and type, so check the component object as well.
    assert(copyAI==templateAI and comp(copyAI)==templateFields and ComponentGetIsEnabled(copyAI))
    assert(ComponentGetTags(copyAI)=="test_ai_profile" and not ComponentGetValue2(copyAI,"is_known"))
    e = bottle("data/entities/items/pickup/potion.xml")
    EntityAddTag(e,"example_quest_item")
    refused("tag","example_quest_item")

    e = bottle("data/entities/items/pickup/potion_water.xml")
    itemAI.add(e,false)
    AddMaterialInventoryMaterial(e,"slime",17)
    entities[e].components.MaterialSuckerComponent.barrel_size=1500
    entities[e].components.MaterialInventoryComponent.do_reactions=0
    entities[e].components.DamageModelComponent.hp=0.25
    EntityAddTag(e,"extra_potion_capacity")
    assert(NHTransfers.deposit(state,player,"warehouse",e))
    assert(not EntityGetIsAlive(e) and #state.warehouse==1)
    state=assert(NHStore.load())
    local stored=state.warehouse[1].item
    assert(NHPotion.isMaterialContainer(stored) and NHStore.salvageYield(stored,"store_contents")==2)
    local ok, restored = NHTransfers.withdraw(state,player,1,"warehouse")
    assert(ok and restored~=e and EntityGetIsAlive(restored) and #state.warehouse==0)
    local record = assert(NHPotion.capture(restored))
    assert(record.materials.water==683 and record.materials.slime==17 and record.capacity==1500)
    assert(record.reactions==0 and record.hp==0.25 and record.extra_capacity)
    itemAI.check(restored,false)
    record.aiKnowledge.future_ai_state=7
    assert(not NHPotion.isMaterialContainer(record) and not NHStore.salvageYield(record,"store_contents"))
    assert(not NHPotion.restore(record,0,0) and entities[last].killed)
    print("Warehouse refused modified flasks intact and round-tripped a native mixed flask including its transfer receipt.")

    local quick=EntityLoad("inventory_quick")
    entities[quick].components,entities[quick].name,entities[quick].parent={},"inventory_quick",player
    do
        local stock=bottle("data/entities/items/pickup/potion_water.xml")
        entities[stock].parent=nil
        local marker=itemAI.addStock(stock,"potion",true)
        assert(assert(NHPotion.capture(stock)).aiKnowledge==nil)
        itemAI.checkStock(stock,marker,"potion",true)

        ComponentSetValue2(marker,"_tags","quest_profile")
        assert(assert(NHPotion.capture(stock)).aiKnowledge.tags=="quest_profile")
        ComponentSetValue2(marker,"_tags","")
        ComponentSetValue2(marker,"is_known",true)
        assert(assert(NHPotion.capture(stock)).aiKnowledge.is_known)
        ComponentSetValue2(marker,"is_known",false)

        EntitySetComponentIsEnabled(stock,marker,false)
        local ground=assert(NHPotion.capture(stock))
        assert(ground.aiKnowledge.enabled==false and ground.aiKnowledge.is_consumed)
        local explicit=assert(NHPotion.restore(ground,0,0))
        itemAI.checkStock(explicit,EntityGetFirstComponentIncludingDisabled(explicit,"ItemAIKnowledgeComponent"),"potion",false)
        entities[stock].parent=quick
        assert(assert(NHPotion.capture(stock)).aiKnowledge==nil)
        itemAI.checkStock(stock,marker,"potion",false)

        assert(NHTransfers.deposit(state,player,"warehouse",stock))
        state=assert(NHStore.load())
        local entry=state.warehouse[1].item
        assert(entry.aiKnowledge==nil and entry.materials.water==683)
        local ok,copy=NHTransfers.withdraw(state,player,1,"warehouse")
        assert(ok and assert(NHPotion.capture(copy)).materials.water==683)
        assert(not EntityGetFirstComponentIncludingDisabled(copy,"ItemAIKnowledgeComponent"))

        -- 0.42.41 stored this literal even for a stock NPC assessment.
        entry.aiKnowledge={is_consumed=true}
        local old=assert(NHPotion.restore(entry,0,0))
        itemAI.checkStock(old,EntityGetFirstComponentIncludingDisabled(old,"ItemAIKnowledgeComponent"),"potion",true)
        assert(entry.aiKnowledge.is_consumed and assert(NHPotion.capture(old)).aiKnowledge==nil)

        local jar=bottle("data/entities/items/pickup/jar.xml")
        local jarAI=itemAI.addStock(jar,"potion",true)
        assert(assert(NHPotion.capture(jar)).aiKnowledge.is_consumed)
        itemAI.checkStock(jar,jarAI,"potion",true)
        local wrong=bottle("data/entities/items/pickup/potion.xml")
        itemAI.addStock(wrong,"wand",true)
        assert(assert(NHPotion.capture(wrong)).aiKnowledge.is_ranged_weapon)

        -- The mock normally stores one component per type. Expose a second
        -- stock component so even a first component omitted from the record counts.
        local all=EntityGetAllComponents
        function EntityGetAllComponents(id)
            local list=all(id)
            if id==old then list[#list+1]=jarAI end
            return list
        end
        local captured,reason=NHPotion.capture(old)
        EntityGetAllComponents=all
        assert(not captured and reason:find("Duplicate",1,true) and EntityGetIsAlive(old))
    end
    local breakPath="data/scripts/items/potion_glass_break.lua"
    local function setBreak(id)
        local lua=entities[id].components.LuaComponent
        lua.script_item_picked_up,lua.remove_after_executed=nil,false
        lua.script_death=breakPath
    end
    local oldLoad=EntityLoad
    function EntityLoad(path,...)
        local id=oldLoad(path,...)
        setBreak(id)
        return id
    end
    -- A saved solo quick-slot flask can have its stock world break hook disabled.
    local solo=bottle("data/entities/items/pickup/potion_water.xml")
    local hook=entities[solo].components.LuaComponent
    hook.disabled=true
    itemAI.add(solo,true)
    entities[solo].parent=nil
    local accepted,why=NHPotion.capture(solo)
    assert(not accepted and why:find("disabled",1,true) and EntityGetIsAlive(solo))
    entities[solo].parent=quick
    hook.script_death="mods/example/quest_break.lua"
    accepted,why=NHTransfers.deposit(state,player,"warehouse",solo)
    assert(not accepted and why:find(hook.script_death,1,true) and EntityGetRootEntity(solo)==player and EntityGetIsAlive(solo))
    hook.script_death=breakPath
    assert(NHTransfers.deposit(state,player,"warehouse",solo))
    state=assert(NHStore.load())
    assert(state.warehouse[1].item.disabledBreak and state.warehouse[1].item.materials.water==683)
    local withdrawn,copy=NHTransfers.withdraw(state,player,1,"warehouse")
    assert(withdrawn and EntityGetIsAlive(copy))
    assert(entities[copy].components.LuaComponent.script_death==breakPath and entities[copy].components.LuaComponent.disabled)
    itemAI.check(copy,true)

    -- EW carries the same world hook alongside its DES identity.
    dofile("mods/noita_hideout/files/ew_items.lua")
    NHEW={enabled=function() return true end,ready=function() return true end,issuer=function() return "A" end,
        localBody=function(id) return id==player end}
    local flask=bottle("data/entities/items/pickup/potion_empty.xml")
    entities[flask].parent=quick
    entities[flask].components.LuaComponent.disabled=true
    EntityAddComponent2(flask,"VariableStorageComponent",{name="ew_gid_lid",value_string="18446744073709551604",
        value_int=24,value_bool=false,value_float=0})
    local ewStock=itemAI.addStock(flask,"potion",false)
    assert(assert(NHPotion.capture(flask)).aiKnowledge==nil)
    itemAI.checkStock(flask,ewStock,"potion",false)
    EntityRemoveComponent(flask,ewStock)
    itemAI.add(flask,true)
    local ewRecord=assert(NHPotion.capture(flask))
    assert(ewRecord.disabledBreak and ewRecord.materials.water==683)
    local roundTrip=assert(NHPotion.restore(ewRecord,0,0))
    itemAI.check(roundTrip,true)
    assert(entities[roundTrip].components.LuaComponent.disabled)
    assert(entities[roundTrip].components.MaterialInventoryComponent.count_per_material_type[3]==683)
    assert(not entities[roundTrip].components.VariableStorageComponent)
    local variable=entities[flask].components.VariableStorageComponent
    variable._tags="enabled_in_inventory,enabled_in_world,enabled_in_hand"
    assert(not NHPotion.capture(flask) and EntityGetIsAlive(flask))
    variable._tags="enabled_in_inventory,custom_charges"
    assert(not NHPotion.capture(flask) and EntityGetIsAlive(flask))
    variable._tags=nil
    local twin=EntityAddComponent2(roundTrip,"VariableStorageComponent",{name="ew_gid_lid",
        value_string="18446744073709551604",value_int=24,value_bool=false,value_float=0})
    local all=EntityGetAllComponents
    function EntityGetAllComponents(e)
        local parts=all(e)
        if e==flask then parts[#parts+1]=twin end
        return parts
    end
    assert(not NHPotion.capture(flask) and EntityGetIsAlive(flask))
    EntityGetAllComponents=all
    variable.value_float=2
    assert(not NHPotion.capture(flask) and EntityGetIsAlive(flask))
    NHEW,NHEWItems,EntityLoad=nil,nil,oldLoad
end

-- Recolour an older stored mix and a reloaded pouch using an inert native inventory.
local probe,probes,observed=nil,0,nil
-- The native palette is fully populated before a stored flask's preview is drawn.
ids.air=0
function CellFactory_GetAllLiquids() return {"water","slime"} end
function CellFactory_GetAllSands() return {"sand"} end
function CellFactory_GetAllGases() return {"steam"} end
function CellFactory_GetAllFires() return {"fire"} end
function CellFactory_GetAllSolids() return {"rock_static"} end
function GameGetFrameNum() return 1000 end
function EntityCreateNew()
    probes=probes+1
    probe=100000+probes
    return probe
end
function EntityAddComponent2(entity,kind,settings)
    assert(entity==probe)
    if kind=="MaterialInventoryComponent" then assert(settings.on_death_spill==false and settings.do_reactions==0) end
    return 2
end
function AddMaterialInventoryMaterial(entity,name,n)
    assert(entity==probe)
    observed=observed or {}
    observed[name]=n
end
function GameGetPotionColorUint(entity)
    assert(entity==probe)
    return 0xffa02010
end
function EntityKill(entity) assert(entity==probe); probe=nil end
local legacy={materials={slime=21,water=47}}
assert(NHPotion.contentsColor(legacy)==0xffa02010 and observed.slime==21 and observed.water==47 and not probe)
local powder={variant="powder_stash",materials={slime=5}}
assert(NHPotion.contentsColor(powder)==0xffa02010)
assert(NHPotion.contentsColor(powder)==0xffa02010 and probes==2 and not probe)
