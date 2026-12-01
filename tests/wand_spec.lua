-- Isolated Noita API mock for the two code paths that used to lose a
-- passive wand attachment or regenerate a deck on top of its restored cards.
local ents, comps, next_id, last_load = {}, {}, 0, 0
local frame, missing_action = 500, nil
local function id() next_id = next_id + 1; return next_id end
local function entity(file)
    local e = id()
    ents[e] = {file = file, name = "", components = {}, children = {}}
    return e
end
function EntityCreateNew(name)
    local e=entity("")
    ents[e].name=name or ""
    return e
end
function EntityAddComponent2(e, t, v)
    local c = id()
    if t=="LuaComponent" and v and v.script_item_picked_up=="data/scripts/items/shop_effect.lua" then
        local defaults={script_source_file="",execute_every_n_frame=1,execute_on_added=false,execute_on_removed=false,
            execute_times=0,remove_after_executed=false,limit_all_callbacks=false,enable_coroutines=false,
            call_init_function=false,limit_how_many_times_per_frame=-1,limit_to_every_n_frame=-1,
            vm_type="SHARED_BY_MANY_COMPONENTS"}
        for key,value in pairs(v) do defaults[key]=value end
        v=defaults
    end
    comps[c] = {type = t, data = v or {}}
    table.insert(ents[e].components, c)
    return c
end
function EntityGetAllComponents(e) return ents[e].components end
function EntityGetComponentIncludingDisabled(e, t, tag)
    local result = {}
    for _, c in ipairs(ents[e].components) do
        -- Noita treats an explicit empty tag as a tag filter.
        local tags=","..(comps[c].data._tags or "")..","
        if comps[c].type == t and (not tag or (tag~="" and tags:find(","..tag..",",1,true))) then
            result[#result + 1] = c
        end
    end
    return result
end
function EntityGetFirstComponentIncludingDisabled(e, t, tag)
    return EntityGetComponentIncludingDisabled(e, t, tag)[1]
end
function ComponentGetMembers(c)
    local fields=comps[c].data
    if comps[c].type~="ItemAIKnowledgeComponent" then return fields end
    local result={}
    for key,value in pairs(fields) do if key~="_tags" then result[key]=value end end
    return result
end
function ComponentGetTypeName(c) return comps[c].type end
function ComponentGetIsEnabled(c) return true end
function ComponentGetValue2(c, field)
    local v = comps[c].data[field]
    if type(v) == "table" then return unpack(v) end
    if v == nil then return 0 end -- scalar defaults in this mock
    return v
end
function ComponentSetValue2(c, k, v, second)
    if second ~= nil then v = {v, second} end
    comps[c].data[k] = v
end
function ComponentObjectGetMembers(c, k) return comps[c].data[k] end
function ComponentObjectGetValue2(c, k, f) return comps[c].data[k][f] end
function ComponentObjectSetValue2(c, k, f, v) comps[c].data[k][f] = v end
local function remove(list, value)
    for i, v in ipairs(list) do if v == value then table.remove(list, i); return end end
end
function EntityRemoveComponent(e, c) remove(ents[e].components, c) end
function EntityGetAllChildren(e) return ents[e].children end
function EntityGetParent(e) return ents[e].parent or 0 end
function EntityGetRootEntity(e) return ents[e].parent and EntityGetRootEntity(ents[e].parent) or e end
function EntityGetIsAlive(e) return ents[e] and not ents[e].dead end
function EntityAddChild(e, child) ents[child].parent = e; table.insert(ents[e].children, child) end
function EntityRemoveFromParent(e) remove(ents[ents[e].parent].children, e); ents[e].parent = nil end
function EntityKill(e) ents[e].dead = true; for _, child in ipairs(ents[e].children) do EntityKill(child) end end
function EntityGetFilename(e) return ents[e].file end
function EntityGetTags(e) return ents[e].tags or "item,wand" end
function EntityHasTag(e,tag) return (","..EntityGetTags(e)..","):find(","..tag..",",1,true)~=nil end
function EntityAddTag(e, tag) ents[e].tags = EntityGetTags(e) .. "," .. tag end
function EntityRemoveTag() error("Unexpected tag removal") end
function EntityGetName(e) return ents[e].name end
function EntitySetName(e, name) ents[e].name = name end
function EntityRefreshSprite(e, c)
    local sprite = comps[c].data
    if sprite.image_file:lower():match("%.png$") then
        sprite.rect_animation, sprite.next_rect_animation = "", ""
    elseif sprite.rect_animation == "missing_clip" then
        sprite.rect_animation = ""
    end
end
function EntitySetComponentsWithTagEnabled() end
function GameGetFrameNum() return frame end
function CreateItemActionEntity(action)
    if action == missing_action then return 0 end
    local e = entity("")
    EntityAddComponent2(e, "ItemActionComponent", {action_id = action})
    EntityAddComponent2(e, "ItemComponent", {uses_remaining = -1, permanently_attached = false})
    return e
end
function EntityLoad(file)
    local e = entity(file)
    if file:match("wand_level_0[123]%.xml$") then EntityAddComponent2(e,"LightComponent",{r=255,g=255,b=255}) end
    local item = {item_name = "Wand", always_use_item_name_in_ui = false}
    EntityAddComponent2(e, "ItemComponent", item)
    EntityAddComponent2(e, "AbilityComponent", {use_gun_script = true, mNextFrameUsable = 0,
        mReloadNextFrameUsable = 0, gun_config = {deck_capacity = 1},
        gunaction_config = {fire_rate_wait = 17, spread_degrees = -3.5}})
    EntityAddComponent2(e, "SpriteComponent", {_tags = "item",
        image_file = file:match("wand_varpuluuta") and "data/items_gfx/wands/custom/plant_02.png"
            or "data/items_gfx/handgun.xml",
        rect_animation = "JobAbilityMachinegun", next_rect_animation = "default"})
    EntityAddComponent2(e, "HotspotComponent", {_tags = "shoot_pos", offset = {22, 0}})
    EntityAddComponent2(e, "LuaComponent", {execute_on_added = true, remove_after_executed = true,
        script_source_file = "data/scripts/gun/procedural/wand_level_05_better.lua"})
    if file:match("wand_varpuluuta") then
        local cleaner = entity("")
        EntityAddComponent2(cleaner, "CellEaterComponent", {only_stain = true, radius = 20, eat_probability = 10})
        EntityAddComponent2(cleaner, "InheritTransformComponent")
        EntityAddChild(e, cleaner)
        item.item_name = "$item_wand_varpuluuta"
        item.always_use_item_name_in_ui = true
        EntityAddComponent2(e, "LuaComponent", {execute_on_added = true, remove_after_executed = false,
            script_source_file = "data/scripts/gun/procedural/wand_varpuluuta.lua"})
    end
    EntityAddChild(e, CreateItemActionEntity("TEST_GENERATED_CARD"))
    last_load = e
    return e
end

dofile("mods/noita_hideout/files/wand.lua")
local sample = assert(NHWand.sample(25, 10))
EntityAddTag(sample, "test_wand_tag")
local a = EntityGetFirstComponentIncludingDisabled(sample, "AbilityComponent")
ComponentSetValue2(a, "stat_times_player_has_edited", 3)
ComponentSetValue2(a, "stat_times_player_has_shot", 34)
ComponentSetValue2(a, "mNextFrameUsable", frame + 12)
local saved = assert(NHWand.capture(sample))
assert(saved.cleaner.radius == 20 and #saved.cards == 3)
assert(saved.cards[1].id == "SPEED" and saved.cards[1].item.permanently_attached)
assert(saved.cards[3].id == "BOMB" and saved.cards[3].x == 2 and saved.cards[3].item.uses_remaining == 2)
frame = 50 -- restore into a world with a different frame clock
local rebuilt = assert(NHWand.restore(saved, 26, 10))
local rebuilt_ability = EntityGetFirstComponentIncludingDisabled(rebuilt, "AbilityComponent")
assert(ComponentGetValue2(rebuilt_ability, "mNextFrameUsable") == 62)
local rebuilt_data = assert(NHWand.capture(rebuilt))
assert(rebuilt_data.ability.stat_times_player_has_shot == 34 and rebuilt_data.ability.stat_times_player_has_edited == 3)
assert(rebuilt_data.cleaner.radius == 20 and #rebuilt_data.cards == 3)
assert(rebuilt_data.cards[3].item.uses_remaining == 2 and rebuilt_data.gun_config.deck_capacity == 4)
assert(rebuilt_data.gunaction_config.spread_degrees == -3.5)
-- Old records contain clip names inherited from the broom's former XML
-- sprite. A plain PNG has no clips; a failed or successful withdrawal must
-- never rewrite the source record behind the journal's back.
assert(saved.sprite.rect_animation == "" and saved.sprite.next_rect_animation == "")
saved.sprite.rect_animation, saved.sprite.next_rect_animation = "JobAbilityMachinegun", "default"
assert(NHWand.restore(saved, 26, 10))
assert(saved.sprite.rect_animation == "JobAbilityMachinegun" and saved.sprite.next_rect_animation == "default")
-- For an XML sprite, animation mismatches still reject the clone.
saved.sprite.image_file = "data/items_gfx/handgun.xml"
saved.sprite.rect_animation = "missing_clip"
local bad, error_text = NHWand.restore(saved, 26, 10)
assert(not bad and error_text:match("wand%.sprite%.rect_animation") and ents[last_load].dead)
saved.sprite.image_file = "data/items_gfx/wands/custom/plant_02.png"
-- Refuse before deleting an unsupported attachment, and remove an incomplete restore.
local extra = entity("mods/other/attachment.xml")
EntityAddChild(sample, extra)
assert(not NHWand.capture(sample) and not ents[sample].dead and not ents[extra].dead)
missing_action = "BOMB"
assert(not NHWand.restore(saved, 0, 0) and ents[last_load].dead)
for _, child in ipairs(EntityGetAllChildren(last_load)) do assert(ents[child].dead) end
-- Starter wands can report the player's filename because they are inline children.
local starter = EntityLoad("data/entities/player.xml")
local comp = EntityGetFirstComponentIncludingDisabled(starter, "ItemComponent")
ComponentSetValue2(comp, "item_name", "default_gun")
ComponentSetValue2(comp, "collect_nondefault_actions", true)
ComponentSetValue2(comp, "remove_on_death", true)
ComponentSetValue2(EntityGetFirstComponentIncludingDisabled(starter, "AbilityComponent"), "sprite_file", "data/items_gfx/handgun.xml")
EntityRemoveComponent(starter, EntityGetFirstComponentIncludingDisabled(starter, "LuaComponent"))
assert(assert(NHWand.capture(starter)).template == "data/entities/items/starting_wand_rng.xml")

ents[starter].file = "??sav/player.xml"
function ComponentGetTags(c) return comps[c].data._tags end
function EntitySetComponentIsEnabled(_, c, value) comps[c].enabled = value end
function ComponentGetIsEnabled(c) return comps[c].enabled ~= false end
local history = EntityAddComponent2(starter, "VariableStorageComponent", {
    name="$spell_lab_shugged_operation_read_from_wand", _tags="spell_lab_shugged_edit_panel_history",
    value_bool=false, value_int=1, value_float=0, value_string="BOUNCY_ORB:,BOUNCY_ORB:,"
})
EntitySetComponentIsEnabled(starter, history, false)
local record = assert(NHWand.capture(starter))
assert(record.editor[1].values.value_string=="BOUNCY_ORB:,BOUNCY_ORB:," and not record.editor[1].enabled)
assert(NHWand.restore(record, 0, 0))

do
    local itemAI=dofile("tests/item_ai_fixture.lua")
    local wand=assert(NHWand.restore(record,0,0))
    itemAI.add(wand,false)
    local savedAI=assert(NHWand.capture(wand))
    local load,defaultAI=EntityLoad
    function EntityLoad(path)
        local e=load(path)
        defaultAI=itemAI.add(e,true)
        ComponentSetValue2(defaultAI,"never_use",false)
        ComponentSetValue2(defaultAI,"_tags","template_a,template_b")
        return e
    end
    local copy=assert(NHWand.restore(savedAI,0,0))
    EntityLoad=load
    assert(EntityGetFirstComponentIncludingDisabled(copy,"ItemAIKnowledgeComponent")==defaultAI)
    itemAI.check(copy,false)
    assert(not EntityGetFirstComponentIncludingDisabled(assert(NHWand.restore(record,0,0)),"ItemAIKnowledgeComponent"))
    local duplicate=itemAI.add(wand,true)
    assert(not NHWand.capture(wand) and not ents[wand].dead)
    EntityRemoveComponent(wand,duplicate)
    EntityAddComponent2(wand,"AIKnowledgeComponent",{})
    local result,why=NHWand.capture(wand)
    assert(not result and why:find("AIKnowledgeComponent",1,true) and not ents[wand].dead)
    itemAI.check(wand,false)

    local stock=assert(NHWand.restore(record,0,0))
    local marker=itemAI.addStock(stock,"wand",true)
    assert(assert(NHWand.capture(stock)).aiKnowledge==nil)
    itemAI.checkStock(stock,marker,"wand",true)
    local duplicateStock=itemAI.addStock(stock,"wand",true)
    result,why=NHWand.capture(stock)
    assert(not result and why:find("Duplicate",1,true) and EntityGetIsAlive(stock))
    EntityRemoveComponent(stock,duplicateStock)
    ComponentSetValue2(marker,"_tags","quest_profile")
    assert(assert(NHWand.capture(stock)).aiKnowledge.tags=="quest_profile")
    ComponentSetValue2(marker,"_tags","")
    ComponentSetValue2(marker,"ranged_min_distance",8)
    assert(assert(NHWand.capture(stock)).aiKnowledge.ranged_min_distance==8)
    ComponentSetValue2(marker,"ranged_min_distance",0)
    EntitySetComponentIsEnabled(stock,marker,false)
    local ground=assert(NHWand.capture(stock))
    assert(ground.aiKnowledge.enabled==false and ground.aiKnowledge.is_weapon)
    local explicit=assert(NHWand.restore(ground,0,0))
    itemAI.checkStock(explicit,EntityGetFirstComponentIncludingDisabled(explicit,"ItemAIKnowledgeComponent"),"wand",false)
    local player,quick=EntityCreateNew("player"),EntityCreateNew("inventory_quick")
    ents[player].tags="player_unit"
    EntityAddChild(player,quick)
    EntityAddChild(quick,stock)
    local compact=assert(NHWand.capture(stock))
    assert(compact.aiKnowledge==nil)
    itemAI.checkStock(stock,marker,"wand",false)
    EntitySetName(quick,"inventory_full")
    assert(assert(NHWand.capture(stock)).aiKnowledge==nil)
    EntitySetName(quick,"quest_storage")
    assert(assert(NHWand.capture(stock)).aiKnowledge.enabled==false)
    itemAI.checkStock(stock,marker,"wand",false)
    local ordinary=assert(NHWand.restore(compact,0,0))
    assert(not EntityGetFirstComponentIncludingDisabled(ordinary,"ItemAIKnowledgeComponent"))
    -- Simulate an already stored 0.42.41 wand on a template without an AI component.
    compact.aiKnowledge={is_weapon=true,is_ranged_weapon=true}
    local old=assert(NHWand.restore(compact,0,0))
    itemAI.checkStock(old,EntityGetFirstComponentIncludingDisabled(old,"ItemAIKnowledgeComponent"),"wand",true)
    assert(compact.aiKnowledge.is_weapon and assert(NHWand.capture(old)).aiKnowledge==nil)
    local wrong=assert(NHWand.restore(record,0,0))
    itemAI.addStock(wrong,"potion",true)
    assert(assert(NHWand.capture(wrong)).aiKnowledge.is_consumed)
    local broomAI=itemAI.addStock(rebuilt,"wand",true)
    assert(assert(NHWand.capture(rebuilt)).aiKnowledge.is_weapon)
    EntityRemoveComponent(rebuilt,broomAI)
end

local loose=CreateItemActionEntity("LIGHT_BULLET")
local item=EntityGetFirstComponentIncludingDisabled(loose,"ItemComponent")
ComponentSetValue2(item,"inventory_slot",7,0)
ComponentSetValue2(item,"uses_remaining",3)
EntityAddComponent2(loose,"VariableStorageComponent",{name="stackable_spells_count",value_int=4})
local spell=assert(NHSpell.capture(loose))
local clone=assert(NHSpell.restore(spell,0,0))
local again=assert(NHSpell.capture(clone))
assert(again.card.id=="LIGHT_BULLET" and again.card.item.uses_remaining==3 and again.card.stack==4)

-- A newly crafted card starts with native pickup helpers. A later capture
-- preserves the actual state if that helper is disabled or removed in play.
local create=CreateItemActionEntity
local helper="data/scripts/particles/test_pickup.lua"
missing_action=nil
function CreateItemActionEntity(action)
    local e=create(action)
    EntityAddComponent2(e,"LuaComponent",{script_item_picked_up=helper})
    return e
end
function EntityGetTransform() return 0,0 end
local fresh={kind="spell",card={id="BOMB",x=0,y=0,item={uses_remaining=3},useDefaultPickups=true}}
local made=assert(NHSpell.restore(fresh,0,0))
local script=assert(EntityGetFirstComponentIncludingDisabled(made,"LuaComponent"))
local physical=EntityGetFirstComponentIncludingDisabled(made,"ItemComponent")
assert(ComponentGetValue2(physical,"uses_remaining")==3 and ComponentGetIsEnabled(script))
EntitySetComponentIsEnabled(made,script,false)
local used=assert(NHSpell.capture(made))
assert(not used.card.useDefaultPickups and used.card.pickups[helper]==false)
local restored=assert(NHSpell.restore(used,0,0))
assert(not ComponentGetIsEnabled(assert(EntityGetFirstComponentIncludingDisabled(restored,"LuaComponent"))))
EntityRemoveComponent(made,script)
local removed=assert(NHSpell.restore(assert(NHSpell.capture(made)),0,0))
assert(not EntityGetFirstComponentIncludingDisabled(removed,"LuaComponent"))

-- Vanilla merchants append this pickup effect after creating the card.
-- Buying it removes its price component but leaves the Lua component behind.
CreateItemActionEntity=create
local shopEffect="data/scripts/items/shop_effect.lua"
for _,id in ipairs({"DISC_BULLET","DISC_BULLET_BIG"}) do
    local card=CreateItemActionEntity(id)
    local fx=EntityAddComponent2(card,"LuaComponent",{script_item_picked_up=shopEffect,mTimesExecuted=1})
    local enabled=id=="DISC_BULLET"
    EntitySetComponentIsEnabled(card,fx,enabled)
    local price=EntityAddComponent2(card,"ItemCostComponent",{cost=120})
    assert(not NHSpell.capture(card))
    EntityRemoveComponent(card,price)
    local paid=assert(NHSpell.capture(card))
    assert(paid.card.pickups[shopEffect]==enabled)
    local copy=assert(NHSpell.restore(paid,0,0))
    assert(assert(NHSpell.capture(copy)).card.pickups[shopEffect]==enabled)
    assert(not EntityGetFirstComponentIncludingDisabled(copy,"ItemCostComponent"))
    local plain=assert(NHSpell.restore(assert(NHSpell.capture(CreateItemActionEntity(id))),0,0))
    assert(not EntityGetFirstComponentIncludingDisabled(plain,"LuaComponent"))
    EntityAddChild(starter,card)
    assert(NHWand.restore(assert(NHWand.capture(starter)),0,0))
    ComponentSetValue2(fx,"script_kick","mods/other/kick.lua")
    assert(not NHSpell.capture(card))
    EntityRemoveFromParent(card)
end

-- The shop attaches a separate cosmetic callback to a wand root after loading
-- its template. A disabled callback is distinct from a wand that never had one.
do
    local wand=assert(NHWand.restore(record,0,0))
    local deck=EntityGetAllChildren(wand)
    local function shopScripts(e)
        local result={}
        for _,c in ipairs(EntityGetComponentIncludingDisabled(e,"LuaComponent")) do
            if ComponentGetValue2(c,"script_item_picked_up")==shopEffect then result[#result+1]=c end
        end
        return result
    end
    assert(record.shopPickup==nil and #shopScripts(wand)==0)
    local fx=EntityAddComponent2(wand,"LuaComponent",{script_item_picked_up=shopEffect,
        mLastExecutionFrame=343195,mTimesExecutedThisFrame=1})
    for _,enabled in ipairs({false,true}) do
        EntitySetComponentIsEnabled(wand,fx,enabled)
        local snapshot=assert(NHWand.capture(wand))
        for i=1,2 do
            assert(snapshot.shopPickup==enabled)
            local copy=assert(NHWand.restore(snapshot,0,0))
            local scripts=shopScripts(copy)
            assert(#scripts==1 and ComponentGetIsEnabled(scripts[1])==enabled)
            assert(not EntityGetFirstComponentIncludingDisabled(copy,"ItemCostComponent"))
            snapshot=assert(NHWand.capture(copy))
        end
    end
    EntitySetComponentIsEnabled(wand,fx,false)
    local function declined()
        assert(not NHWand.capture(wand))
        assert(not ents[wand].dead and shopScripts(wand)[1]==fx and not ComponentGetIsEnabled(fx))
        for _,card in ipairs(deck) do assert(not ents[card].dead and ents[card].parent==wand) end
    end
    local price=EntityAddComponent2(wand,"ItemCostComponent",{cost=375,stealable=true})
    declined()
    EntityRemoveComponent(wand,price)
    local duplicate=EntityAddComponent2(wand,"LuaComponent",{script_item_picked_up=shopEffect})
    declined()
    EntityRemoveComponent(wand,duplicate)
    for field,value in pairs({script_kick="mods/other/kick.lua",
        script_material_area_checker_success="data/scripts/animals/wand_charm.lua",
        _tags="enabled_in_world",execute_every_n_frame=3,vm_type="ONE_PER_COMPONENT_INSTANCE"}) do
        local before=comps[fx].data[field]
        ComponentSetValue2(fx,field,value)
        declined()
        ComponentSetValue2(fx,field,before)
    end
    local stored=assert(NHWand.capture(wand))
    local factory=EntityLoad
    function EntityLoad(path)
        local result=factory(path)
        EntityAddComponent2(result,"LuaComponent",{script_item_picked_up=shopEffect})
        return result
    end
    local copy=assert(NHWand.restore(stored,0,0))
    local legacy=assert(NHWand.restore(record,0,0))
    EntityLoad=factory
    local scripts=shopScripts(copy)
    assert(#scripts==1 and not ComponentGetIsEnabled(scripts[1]))
    assert(#shopScripts(legacy)==0 and record.shopPickup==nil and stored.shopPickup==false and not ents[wand].dead)
end

do
    dofile("mods/noita_hideout/files/store.lua")
    for _,key in ipairs({"nest_wand_010","nest_wand_011","nest_wand_013","nest_wand_016"}) do
        local preset=assert(NHDragonLoot.wandItem(key))
        local entity=assert(NHWand.restore(preset,30,25))
        local actual=assert(NHWand.capture(entity))
        assert(actual.template==preset.template and #actual.cards==1 and actual.cards[1].id==preset.cards[1].id)
        assert(NHWand.restore(actual,0,0))
    end
end

do
    local seed,generated
    function dofile_once(path) assert(path=="data/scripts/gun/procedural/gun_procedural.lua") end
    function SetRandomSeed(x,y) seed=x+32768*y end
    function get_gun_data(cost,level,unshuffle)
        assert(cost==({30,40,60})[level] and unshuffle==false)
        generated=(generated or 0)+1
        return {mana_max=100+seed%113,deck_capacity=3+seed%8}
    end
    function make_wand_from_gun_data(gun,wand)
        local a=EntityGetFirstComponentIncludingDisabled(wand,"AbilityComponent")
        ComponentSetValue2(a,"mana_max",gun.mana_max)
        local light=EntityGetFirstComponentIncludingDisabled(wand,"LightComponent")
        ComponentSetValue2(light,"r",128);ComponentSetValue2(light,"g",0)
        ComponentObjectSetValue2(a,"gun_config","deck_capacity",gun.deck_capacity)
    end
    function wand_add_random_cards(_,wand,level)
        assert(#EntityGetAllChildren(wand)==0)
        for slot=1,level+1 do
            local card=CreateItemActionEntity(slot%2==0 and "SPITTER" or "BULLET")
            ComponentSetValue2(EntityGetFirstComponentIncludingDisabled(card,"ItemComponent"),"inventory_slot",slot-1,0)
            EntityAddChild(wand,card)
        end
    end
    for i=1,6 do
        local value=32768+i
        local record=assert(NHWand.generateDiscovery(value))
        assert(seed==value and ents[last_load].dead and record.ability.mana_max==100+value%113)
        assert(#record.cards==2+value%3 and record.template:find(("level_%02d.xml"):format(1+value%3),1,true))
        local restored=assert(NHWand.restore(record,5,10))
        local again=assert(NHWand.capture(restored))
        assert(again.light and again.light.r==128 and again.light.g==0)
        assert(again.gun_config.deck_capacity==record.gun_config.deck_capacity and #again.cards==#record.cards and generated==i)
    end
    wand_add_random_cards=function() error("temporary generation failure") end
    assert(not NHWand.generateDiscovery(777) and ents[last_load].dead)
end

do
    dofile("mods/noita_hideout/files/ew_items.lua")
    NHEW={enabled=function() return true end}
    function ComponentHasTag(c,tag)
        for value in (comps[c].data._tags or ""):gmatch("[^,]+") do if value==tag then return true end end
        return false
    end
    local watched=assert(NHWand.restore(record,0,0))
    EntityAddTag(watched,"nh_rewind_equipment")
    EntityAddComponent2(watched,"VariableStorageComponent",{_tags="nh_rewind_equipment",name="nh_rewind_equipment",value_string="solo/1/2/3|1|wand|0|67"})
    local callback=EntityAddComponent2(watched,"LuaComponent",{_tags="nh_rewind_throw,enabled_in_inventory,enabled_in_hand,enabled_in_world",
        script_throw_item="mods/noita_hideout/files/rewind_throw.lua",execute_every_n_frame=-1})
    local stored=assert(NHWand.capture(watched))
    local issued=assert(NHWand.restore(stored,0,0))
    assert(not stored.tags.nh_rewind_equipment and not EntityGetFirstComponentIncludingDisabled(issued,"VariableStorageComponent","nh_rewind_equipment"))
    assert(not EntityGetFirstComponentIncludingDisabled(issued,"LuaComponent","nh_rewind_throw"))
    ComponentSetValue2(callback,"script_damage_received","mods/another/script.lua")
    assert(not NHWand.capture(watched))
    local e=assert(NHWand.restore(record,0,0))
    local card=CreateItemActionEntity("LIGHT_BULLET")
    local function attach(id)
        EntityAddComponent2(id,"VariableStorageComponent",{name="ew_gid_lid",value_string="18446744073709551604",
            value_int=15,value_bool=false,value_float=0})
        return EntityAddComponent2(id,"LuaComponent",{_tags="ew_des_lua,ew_remove_on_send,enabled_in_inventory,enabled_in_hand,enabled_in_world",
            script_throw_item="mods/quant.ew/files/system/entity_sync_helper/item_notify.lua"})
    end
    attach(e)
    local callback=attach(card)
    EntityAddTag(e,"ew_des")
    local saved=assert(NHWand.capture(e))
    assert(not saved.tags.ew_des and not saved.tags.polymorphable_NOT)
    assert(NHWand.restore(saved,0,0))
    assert(NHSpell.capture(card))
    EntityAddChild(e,card)
    assert(NHWand.capture(e))
    local function var(entity,name,tags)
        return EntityAddComponent2(entity,"VariableStorageComponent",{name=name,_tags=tags,
            value_bool=false,value_int=0,value_float=0,value_string=""})
    end
    local rootState=var(e,"ew_no_ground","enabled_in_world,enabled_in_inventory")
    assert(not NHWand.capture(e))
    ComponentSetValue2(rootState,"_tags","enabled_in_world,quest")
    assert(not NHWand.capture(e))
    ComponentSetValue2(rootState,"_tags","")
    local extra=var(e,"ew_no_ground")
    assert(not NHWand.capture(e))
    EntityRemoveComponent(e,extra)
    local cardState=var(card,"ew_was_stealable","quest")
    assert(not NHSpell.capture(card) and not NHWand.capture(e))
    ComponentSetValue2(cardState,"_tags","")
    assert(NHSpell.capture(card))
    extra=var(card,"ew_was_stealable")
    assert(not NHSpell.capture(card))
    EntityRemoveComponent(card,extra)
    ComponentSetValue2(callback,"script_kick","mods/other/kick.lua")
    assert(not NHSpell.capture(card) and not NHWand.capture(e))
    NHEW,NHEWItems=nil,nil
end

-- Deepend's root callback runs on the ground. Its enabled flag changes as
-- the engine moves the wand in and out of inventory; its configuration must
-- be stock, and handling a deposit must never rewrite the original.
do
    local vanillaLoad,oldEnabled,oldRemove=EntityLoad,ModIsEnabled,EntityRemoveTag
    local enabled=true
    ModIsEnabled=function(name) return enabled and name=="deep_end" end
    local prefix="data/entities/items/"
    local spin="data/scripts/gun/procedural/wand_spin_by_speed.lua"
    local tower=prefix.."wands/wand_good/wand_good_1"
    local choice=prefix.."wands/wand_good/wand_good_pickup.lua"
    local level=prefix.."wand_level_100.xml"
    local ordinary=prefix.."wand_level_04.xml"
    local oldTransform,oldSet,oldApply=EntityGetTransform,EntitySetTransform,EntityApplyTransform
    local sizes={}
    EntityGetTransform=function(id)
        local s=sizes[id] or {1,-1}
        return 0,0,0,s[1],s[2]
    end
    function EntitySetTransform(id,x,y,r,sx,sy) sizes[id]={sx,sy} end
    EntityApplyTransform=EntitySetTransform
    function EntityRemoveTag(id,tag)
        local rest={}
        for v in EntityGetTags(id):gmatch("[^,]+") do if v~=tag then rest[#rest+1]=v end end
        ents[id].tags=table.concat(rest,",")
    end
    function EntityLoad(path)
        local e=vanillaLoad(path)
        local c=EntityGetFirstComponentIncludingDisabled(e,"LuaComponent")
        if path==tower..".xml" then
            EntityAddTag(e,"wand_good")
            ComponentSetValue2(c,"script_source_file",tower..".lua")
            EntityAddComponent2(e,"LuaComponent",{script_item_picked_up=choice,remove_after_executed=true})
        elseif path==level or (enabled and path==ordinary) then
            if path==level then ComponentSetValue2(c,"script_source_file","data/scripts/gun/procedural/wand_level_100.lua") end
            EntityAddComponent2(e,"LuaComponent",{_tags="enabled_in_world",script_source_file=spin,execute_every_n_frame=1})
            EntityAddComponent2(e,"LightComponent",{r=255,g=178,b=118})
        end
        return e
    end
    local e=EntityLoad(level)
    local hooks=EntityGetComponentIncludingDisabled(e,"LuaComponent")
    local _,reason=NHWand.capture(e)
    assert(reason:find("still generating",1,true) and EntityGetIsAlive(e))
    EntitySetComponentIsEnabled(e,hooks[1],false)
    _,reason=NHWand.capture(e)
    assert(reason:find("still generating",1,true),"inventory must not make an unfinished generator safe to discard")
    EntityRemoveComponent(e,hooks[1])
    EntityAddTag(e,"abyss_wand")
    local item=EntityGetFirstComponentIncludingDisabled(e,"ItemComponent")
    ComponentSetValue2(item,"is_all_spells_book",true)
    local light=EntityGetFirstComponentIncludingDisabled(e,"LightComponent")
    ComponentSetValue2(light,"g",0)
    ComponentSetValue2(light,"update_properties",false)
    EntitySetComponentIsEnabled(e,hooks[2],false)
    local snapshot=assert(NHWand.capture(e))
    assert(snapshot.deepend.spin and snapshot.deepend.allSpellsBook and snapshot.light.g==0)
    assert(not ComponentGetIsEnabled(hooks[2]) and EntityGetIsAlive(e))
    local copy=assert(NHWand.restore(snapshot,0,0))
    assert(#EntityGetComponentIncludingDisabled(copy,"LuaComponent")==1)
    assert(ComponentGetValue2(EntityGetFirstComponentIncludingDisabled(copy,"LightComponent"),"update_properties")==false)
    enabled=false
    assert(not NHWand.restore(snapshot,0,0))
    enabled=true
    ComponentSetValue2(hooks[2],"script_damage_received","mods/example/damage.lua")
    assert(not NHWand.capture(e) and EntityGetIsAlive(e))
    comps[hooks[2]].data.script_damage_received=nil
    ComponentSetValue2(hooks[2],"execute_every_n_frame",2)
    assert(not NHWand.capture(e))

    -- A wand that predates Deepend can coexist with the mod's newer factory.
    -- Record the missing hook explicitly and preserve both display scales on
    -- withdrawal. It is still a vanilla wand when Deepend is later disabled.
    local plain=EntityLoad(ordinary)
    for _,c in ipairs(EntityGetComponentIncludingDisabled(plain,"LuaComponent")) do EntityRemoveComponent(plain,c) end
    sizes[plain]={0.872,-0.872}
    local noSpin=assert(NHWand.capture(plain))
    assert(noSpin.deepend.spin==false and noSpin.deepend.scale[2]==0.872)
    local plainCopy=assert(NHWand.restore(noSpin,0,0))
    assert(sizes[plainCopy][1]==0.872 and sizes[plainCopy][2]==-0.872)
    assert(#EntityGetComponentIncludingDisabled(plainCopy,"LuaComponent")==0)
    enabled=false
    local noDeep=noSpin
    -- Both factories have the same native ground light in the real game.
    local load=EntityLoad
    function EntityLoad(path)
        local id=load(path)
        if path==ordinary then EntityAddComponent2(id,"LightComponent",{r=255,g=178,b=118}) end
        return id
    end
    assert(NHWand.restore(noDeep,0,0))
    EntityLoad=load
    enabled=true
    -- An actual prior-version record, which says nothing about Deepend,
    -- inherits the newly installed factory's visual hook.
    noSpin.deepend=nil
    local preUpdate=assert(NHWand.restore(noSpin,0,0))
    assert(#EntityGetComponentIncludingDisabled(preUpdate,"LuaComponent")==1)
    ComponentSetValue2(hooks[2],"execute_every_n_frame",1)
    EntityAddComponent2(e,"LuaComponent",comps[hooks[2]].data)
    assert(not NHWand.capture(e))

    e=EntityLoad(tower..".xml")
    hooks=EntityGetComponentIncludingDisabled(e,"LuaComponent")
    EntityRemoveComponent(e,hooks[1])
    _,reason=NHWand.capture(e)
    assert(reason:find("Pick up this item",1,true))
    EntityRemoveComponent(e,hooks[2])
    assert(not NHWand.capture(e),"unclaimed choice tag must also refuse direct storage")
    EntityRemoveTag(e,"wand_good")
    local selected=assert(NHWand.capture(e))
    copy=assert(NHWand.restore(selected,0,0))
    assert(#EntityGetComponentIncludingDisabled(copy,"LuaComponent")==0 and not EntityHasTag(copy,"wand_good"))
    assert(#EntityGetAllChildren(copy)==#EntityGetAllChildren(e))

    local adapter=dofile("mods/noita_hideout/files/deepend_wands.lua")
    local anonymous=entity("??sav/player.xml")
    local asset="data/items_gfx/wands/wand_0012.png"
    local ability=EntityAddComponent2(anonymous,"AbilityComponent",{ui_name="Rapid bolt wand",gun_level=101,sprite_file=asset})
    local item=EntityAddComponent2(anonymous,"ItemComponent",{item_name="saved affix"})
    for _,kind in ipairs({"Sprite","Hotspot","ItemAlchemy","ManaReloader","MaterialAreaChecker","SpriteParticleEmitter","Velocity"}) do
        EntityAddComponent2(anonymous,kind.."Component",{})
    end
    local lamp=EntityAddComponent2(anonymous,"LightComponent",{r=255,g=0,b=0})
    for i=1,2 do for _,kind in ipairs({"spray","digger"}) do
        EntityAddComponent2(anonymous,"AudioLoopComponent",{file="data/audio/Desktop/projectiles.bank",event_name="player_projectiles/"..kind.."/loop"})
    end end
    assert(adapter.legacy(anonymous,ability,item)==level)
    ComponentSetValue2(lamp,"b",10)
    assert(not adapter.legacy(anonymous,ability,item))
    ComponentSetValue2(ability,"gun_level",3)
    local dormant=EntityAddComponent2(anonymous,"LuaComponent",{script_source_file="data/scripts/gun/procedural/wand_level_01.lua",
        execute_on_added=true,remove_after_executed=true})
    assert(not adapter.legacy(anonymous,ability,item))
    EntitySetComponentIsEnabled(anonymous,dormant,false)
    assert(adapter.legacy(anonymous,ability,item)==prefix.."wand_empty.xml")
    ComponentSetValue2(dormant,"script_kick","mods/example/kick.lua")
    assert(not pcall(adapter.legacy,anonymous,ability,item))

    local sword=entity(adapter.sword)
    local hand=EntityAddComponent2(sword,"LuaComponent",{_tags="enabled_in_hand",script_source_file=adapter.swordScript,execute_every_n_frame=1})
    local function emitter(id)
        return EntityAddComponent2(id,"ParticleEmitterComponent",{_tags="enabled_in_hand",gravity={0,0},
            create_real_particles=false,emitted_material_name="spark_blue",m_next_emit_frame=397})
    end
    function EntityLoad(path)
        assert(path=="mods/noita_hideout/files/deepend_sword_emitter.xml")
        local probe=entity(path)
        emitter(probe)
        return probe
    end
    local fx=emitter(sword)
    ComponentSetValue2(fx,"m_next_emit_frame",723)
    local seen={}
    assert(adapter.script(hand,adapter.sword,seen) and adapter.particle(fx,adapter.sword,seen))
    assert(not pcall(adapter.finish,sword,adapter.sword,seen))
    for i,action in ipairs({"DE_F_T_L","NOLLA","DE_TELEPORT_PROJECTILE_GRENADE"}) do
        local variable=EntityAddComponent2(sword,"VariableStorageComponent",{name="always_cast_action_"..i,
            _tags="always_cast_action",value_string=action,value_int=0,value_float=0,value_bool=false})
        assert(adapter.variable(variable,adapter.sword,seen))
        assert(not pcall(adapter.variable,variable,adapter.sword,seen))
        ComponentSetValue2(variable,"value_string","BOMB")
        assert(not pcall(adapter.variable,variable,adapter.sword,{}))
    end
    assert(adapter.finish(sword,adapter.sword,seen))
    ComponentSetValue2(fx,"gravity",0,2)
    assert(not pcall(adapter.particle,fx,adapter.sword,{}))
    ComponentSetValue2(fx,"gravity",0,0)
    ComponentSetValue2(fx,"create_real_particles",true)
    assert(not pcall(adapter.particle,fx,adapter.sword,{}))
    assert(not adapter.particle(fx,level,{}))
    EntityLoad,ModIsEnabled,EntityRemoveTag=vanillaLoad,oldEnabled,oldRemove
    EntityGetTransform,EntitySetTransform,EntityApplyTransform=oldTransform,oldSet,oldApply
end

-- New Enemies can leave repeated hitbox backups on loose cards and wands.
-- A snapshot must match an ordinary one while the original remains untouched.
do
    local key="new_enemies_unseen_effect_old_values_values"
    local restoreScript="data/scripts/misc/unseen_restore_script.lua"
    local function box(height,masked,tags)
        return {_tags=tags,aabb_min_x=masked and 0 or -4,aabb_max_x=masked and 0 or 4,
            aabb_min_y=masked and -450 or -height,aabb_max_y=masked and -450 or height,
            damage_multiplier=masked and 0 or 1,offset={0,0},is_player=false,is_item=false,is_enemy=height==3}
    end
    local special="data/entities/misc/custom_cards/teleport_projectile_short.xml"
    function ModTextFileGetContent(path)
        assert(path==special)
        return '<Entity><Base file="data/entities/base_custom_card.xml" /></Entity>'
    end
    function CreateItemActionEntity(action)
        local card=create(action)
        ents[card].file=action=="TELEPORT_PROJECTILE_SHORT" and special or "data/entities/misc/custom_cards/action.xml"
        ents[card].tags="card_action"
        EntityAddComponent2(card,"HitboxComponent",box(3,false,"enabled_in_world"))
        return card
    end
    local loadWand=EntityLoad
    function EntityLoad(path)
        local wand=loadWand(path)
        EntityAddComponent2(wand,"HitboxComponent",box(4,false,"enabled_in_world"))
        return wand
    end
    function ModIsEnabled(mod) return mod=="new_enemies" end
    local function residue(e,height,n)
        local original=EntityGetFirstComponentIncludingDisabled(e,"HitboxComponent")
        comps[original].data=box(height,true,"enabled_in_world")
        ComponentSetValue2(original,"offset",0,450)
        local backup,temp
        for i=1,n do
            local data=box(height,i>1,"enabled_in_world,temp_hitbox")
            temp=EntityAddComponent2(e,"HitboxComponent",data)
            local values=("aabb_max_x:number=%d,damage_multiplier:number=%d,aabb_min_x:number=%d,aabb_max_y:number=%d,aabb_min_y:number=%d")
                :format(data.aabb_max_x,data.damage_multiplier,data.aabb_min_x,data.aabb_max_y,data.aabb_min_y)
            backup=EntityAddComponent2(e,"VariableStorageComponent",{name=key,value_string=values,
                value_int=0,value_float=0,value_bool=false})
        end
        return original,backup,temp
    end
    local function restoreHelper(e)
        return EntityAddComponent2(e,"LuaComponent",{
            _tags="enabled_in_world,enabled_in_hand,enabled_in_inventory,disabled_visual",
            script_source_file=restoreScript,execute_every_n_frame=300,execute_on_added=false,execute_on_removed=false,
            remove_after_executed=false,call_init_function=false,execute_times=0,limit_how_many_times_per_frame=-1,
            limit_to_every_n_frame=-1,limit_all_callbacks=false,enable_coroutines=false})
    end
    local function equal(a,b)
        if type(a)~="table" or type(b)~="table" then return a==b end
        for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
        for k in pairs(b) do if a[k]==nil then return false end end
        return true
    end
    local function normalBox(e,height)
        local boxes=EntityGetComponentIncludingDisabled(e,"HitboxComponent")
        assert(#boxes==1 and equal(comps[boxes[1]].data,box(height,false,"enabled_in_world")))
    end
    local player=entity("data/entities/player.xml")
    local inventory=entity("")
    ents[inventory].name="inventory_full"
    EntityAddChild(player,inventory)
    local card=CreateItemActionEntity("BURST_8")
    EntityAddChild(inventory,card)
    ComponentSetValue2(EntityGetFirstComponentIncludingDisabled(card,"ItemComponent"),"uses_remaining",3)
    local plain=assert(NHSpell.capture(card))
    local primary,backup,temp=residue(card,3,3)
    EntitySetComponentIsEnabled(card,backup,false)
    local captured=assert(NHSpell.capture(card))
    assert(equal(plain,captured))
    ents[card].file="mods/other/entities/custom_card.xml"
    assert(not NHSpell.capture(card) and not ents[card].dead)
    ents[card].file="??SAV/player.xml"
    assert(equal(plain,assert(NHSpell.capture(card))))
    local teleport=CreateItemActionEntity("TELEPORT_PROJECTILE_SHORT")
    residue(teleport,3,1)
    local specialized=assert(NHSpell.capture(teleport))
    local restoredTeleport=assert(NHSpell.restore(specialized,0,0))
    assert(ents[restoredTeleport].file==special)
    normalBox(restoredTeleport,3)
    ents[teleport].file="??SAV/player.xml"
    assert(equal(specialized,assert(NHSpell.capture(teleport))))
    ents[teleport].file="data/entities/misc/custom_cards/torch_electric.xml"
    assert(not NHSpell.capture(teleport) and not ents[teleport].dead)
    -- Reconstructing this action now would give it different collision geometry.
    local factory=CreateItemActionEntity
    local changedAction="TEST_CHANGED_SPELL_HITBOX"
    local changed=factory(changedAction)
    ents[changed].file="??SAV/player.xml"
    residue(changed,3,1)
    local probe
    function CreateItemActionEntity(action,x,y)
        local e=factory(action,x,y)
        if action==changedAction then
            probe=e
            ComponentSetValue2(EntityGetFirstComponentIncludingDisabled(e,"HitboxComponent"),"aabb_min_x",-9)
        end
        return e
    end
    local result,why=NHSpell.capture(changed)
    CreateItemActionEntity=factory
    assert(not result and why:find("original hitbox",1,true) and not ents[changed].dead and ents[probe].dead)
    local clone=assert(NHSpell.restore(captured,0,0))
    normalBox(clone,3)
    assert(equal(plain,assert(NHSpell.capture(clone))))
    restoreHelper(clone)
    assert(equal(plain,assert(NHSpell.capture(clone))))
    assert(not ents[card].dead and #EntityGetComponentIncludingDisabled(card,"HitboxComponent")==4
        and #EntityGetComponentIncludingDisabled(card,"VariableStorageComponent")==3
        and ComponentGetValue2(primary,"aabb_min_y")==-450 and not ComponentGetIsEnabled(backup))

    local storedValue=ComponentGetValue2(backup,"value_string")
    ComponentSetValue2(backup,"value_string",(storedValue:gsub("aabb_min_x:number=0","aabb_min_x:number=-14")))
    assert(not NHSpell.capture(card))
    ComponentSetValue2(backup,"value_string",storedValue)
    ComponentSetValue2(temp,"damage_multiplier",2)
    assert(not NHSpell.capture(card))
    ComponentSetValue2(temp,"damage_multiplier",0)
    local custom=EntityAddComponent2(card,"VariableStorageComponent",{name="another_mod_marker"})
    assert(not NHSpell.capture(card) and not ents[card].dead)
    EntityRemoveComponent(card,custom)
    local fx=restoreHelper(card)
    assert(equal(plain,assert(NHSpell.capture(card))))
    ComponentSetValue2(fx,"script_kick","mods/other/kick.lua")
    assert(not NHSpell.capture(card))
    comps[fx].data.script_kick=nil

    for _,name in ipairs({"NEW_ENEMIES_UNSEEN","NEW_ENEMIES_SWALLOWED"}) do
        local effect=entity("")
        EntityAddComponent2(effect,"GameEffectComponent",{effect="CUSTOM",custom_effect_id=name,frames=400})
        EntityAddChild(player,effect)
        local result,why=NHSpell.capture(card)
        assert(not result and why:find("Wait for Unseen or Swallowed",1,true) and not ents[card].dead)
        EntityRemoveFromParent(effect)
    end
    EntityRemoveFromParent(card)
    local wand=assert(NHWand.restore(record,0,0))
    EntityAddChild(wand,card)
    local plainWand=assert(NHWand.capture(wand))
    local wandBox=residue(wand,4,1)
    restoreHelper(wand)
    local repaired=assert(NHWand.capture(wand))
    assert(equal(repaired,plainWand) and ComponentGetValue2(wandBox,"damage_multiplier")==0)
    local rebuilt=assert(NHWand.restore(repaired,0,0))
    normalBox(rebuilt,4)
    local found=false
    for _,child in ipairs(EntityGetAllChildren(rebuilt)) do
        local action=EntityGetFirstComponentIncludingDisabled(child,"ItemActionComponent")
        if action and ComponentGetValue2(action,"action_id")=="BURST_8" then
            normalBox(child,3)
            found=true
        end
    end
    assert(found)
    comps[primary].data=box(3,false,"enabled_in_world")
    assert(equal(plain,assert(NHSpell.capture(card))))
    custom=EntityAddComponent2(card,"HitboxComponent",box(3,false,"quest_hitbox"))
    assert(not NHWand.capture(wand) and not ents[wand].dead and not ents[card].dead)
    EntityRemoveComponent(card,custom)
    assert(equal(repaired,assert(NHWand.capture(wand))))
    local incomplete=CreateItemActionEntity("BURST_8")
    local baseBox,lostBackup,lostTemp=residue(incomplete,3,1)
    EntityRemoveComponent(incomplete,lostBackup)
    assert(not NHSpell.capture(incomplete))
    comps[baseBox].data=box(3,false,"enabled_in_world")
    assert(NHSpell.capture(incomplete))
    EntityRemoveComponent(incomplete,lostTemp)
    comps[baseBox].data=box(3,true,"enabled_in_world,disabled_visual")
    assert(not NHSpell.capture(incomplete))
end
