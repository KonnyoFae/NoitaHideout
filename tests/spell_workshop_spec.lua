local settings,flags={},{}
local failPublish=false
function ModSettingGet(key) return settings[key] end
function ModSettingSet(key,value)
    if failPublish and key:match("_revision$") then return end
    settings[key]=value
end
function HasFlagPersistent(key) return flags[key]==true end
function AddFlagPersistent(key) flags[key]=true end
NHSpellCompat={present=function() return true end}
dofile("mods/noita_hideout/files/store.lua")
dofile("mods/noita_hideout/files/potion.lua")

local state=assert(NHStore.load())
local run=NHStore.newRun(state)
local expectedCounts={projectile=122,static_projectile=45,draw_many=14,modifier=143,material=26,other=42,utility=25,passive=5}
local seen,counts={},{}
local durationExamples={LIGHT_BULLET=5,BOMB=10,HEAL_BULLET=30,REGENERATION_FIELD=60,NUKE=120,NUKE_GIGA=180}
local durationBands={[5]=true,[10]=true,[30]=true,[60]=true,[120]=true,[180]=true}
local advanced={}
assert(#NHEssences.advancedSpells==214)
for _,spell in ipairs(NHEssences.advancedSpells) do advanced[spell.id]=true end
local experimental={}
ACTION_TYPE_PROJECTILE,ACTION_TYPE_STATIC_PROJECTILE,ACTION_TYPE_MODIFIER,ACTION_TYPE_DRAW_MANY=0,1,2,3
ACTION_TYPE_MATERIAL,ACTION_TYPE_OTHER,ACTION_TYPE_UTILITY,ACTION_TYPE_PASSIVE=4,5,6,7
actions={}
dofile("mods/noita_hideout/files/experimental/actions.lua")
assert(#actions==#NHEssences.experimentalSpells)
for _,action in ipairs(actions) do experimental[action.id]=action end
local hideoutSpells={
    NH_FISSION_BOLT={mana=45,delay=12,spread=0,primary="essence_bolt",ordinary=100,secondary="essence_fission",rare=120},
    NH_FUSION_BOLT={mana=45,delay=12,spread=0,primary="essence_high_energy",ordinary=140,secondary="essence_fusion",rare=180},
    NH_FISSION_SNIPER={mana=65,delay=36,spread=-20,primary="essence_bolt",ordinary=180,secondary="essence_fission",rare=180},
    NH_FUSION_SNIPER={mana=65,delay=36,spread=-20,primary="essence_high_energy",ordinary=220,secondary="essence_fusion",rare=240},
    NH_FISSION_ROCKET_SWARM={mana=80,delay=40,spread=0,shots=3,primary="essence_bolt",ordinary=220,secondary="essence_fission",rare=210},
    NH_FUSION_ROCKET_SWARM={mana=80,delay=40,spread=0,shots=3,primary="essence_high_energy",ordinary=260,secondary="essence_fusion",rare=270},
    NH_FISSION_MISSILE={mana=100,delay=50,spread=0,primary="essence_bolt",ordinary=260,secondary="essence_fission",rare=250},
    NH_FUSION_MISSILE={mana=100,delay=50,spread=0,primary="essence_high_energy",ordinary=300,secondary="essence_fusion",rare=320},
}
for id in pairs(hideoutSpells) do assert(experimental[id],id) end
local cheapestLegacySpell={}
local originalUnlocks=0
for _,recipe in ipairs(NHStore.recipes) do
    if recipe.category=="spell" then
        local card=recipe.item.card
        assert(not seen[card.id] and recipe.id=="spell_"..card.id)
        seen[card.id]=recipe
        assert(expectedCounts[recipe.spellType],card.id)
        local action=experimental[card.id]
        if action then
            assert(recipe.experimental and recipe.designGroup=="experimental")
            assert(action.type==_G["ACTION_TYPE_"..recipe.spellType:upper()] and tonumber(action.spawn_probability)==0)
            assert(action.name==recipe.item.name and action.sprite==recipe.item.icon)
            local icon=assert(io.open(action.sprite,"rb"))
            assert(icon:read(8)=="\137PNG\r\n\26\n")
            icon:close()
            local expected=hideoutSpells[card.id]
            if expected then
                local path="mods/noita_hideout/files/experimental/"..card.id:sub(4):lower()..".xml"
                local shots=0
                function add_projectile(cast) assert(cast==path); shots=shots+1 end
                c={fire_rate_wait=7,spread_degrees=30,speed_multiplier=1.4,pattern_degrees=12}
                action.action()
                assert(shots==(expected.shots or 1) and action.related_projectiles[1]==path and not action.max_uses)
                assert(action.related_projectiles[2]==expected.shots)
                assert(c.fire_rate_wait==7+expected.delay and c.spread_degrees==30+expected.spread)
                assert(c.speed_multiplier==1.4 and c.pattern_degrees==12)
                assert(action.mana==expected.mana and card.item.uses_remaining==-1)
                assert(recipe.resources[expected.primary]==expected.ordinary and recipe.resources[expected.secondary]==expected.rare)
                local amount,key=NHStore.salvageYield(recipe.item,"essence")
                assert(key==expected.primary and amount==expected.ordinary)
            end
        else
            assert(not recipe.experimental and recipe.item.icon:match("^data/ui_gfx/gun_actions/"),card.id)
            counts[recipe.spellType]=(counts[recipe.spellType] or 0)+1
        end
        local key=NHEssences.byAction[card.id]
        local amount=recipe.resources[key]
        local seconds=recipe.durationFrames/60
        assert(durationBands[seconds] and NHStore.productionFrames(recipe)==recipe.durationFrames,card.id)
        assert(not durationExamples[card.id] or durationExamples[card.id]==seconds,card.id)
        local refund,resource=NHStore.salvageYield(recipe.item,"essence")
        assert(recipe.facility=="salvage" and refund>0 and refund<=amount and key==resource,card.id)
        if not advanced[card.id] and not action then
            assert(refund==amount,card.id)
            cheapestLegacySpell[key]=math.min(cheapestLegacySpell[key] or amount,amount)
        end
        assert(not card.stack and recipe.item.kind=="spell")
        assert(recipe.item.name:match("^%$action_") or card.id=="FUNKY_SPELL" and recipe.item.name=="???",card.id)
        local full=card.item.uses_remaining
        assert(full==-1 or full>=1)
        state.resources,state.materials={},{}
        for ingredient,cost in pairs(recipe.resources) do
            assert(NHEssences.types[ingredient] and cost>0 and cost==math.floor(cost),card.id)
            state.resources[ingredient]=cost
        end
        for _,input in ipairs(recipe.inputs) do state.materials[input.name]=input.amount end
        if recipe.requiresDiscovery then
            state.discoveredSpells=state.discoveredSpells or {}
            state.discoveredSpells[card.id]=true
        end
        state.levels.salvage=0
        local ok,reason=NHStore.startOrder(state,recipe.id)
        assert(not ok and reason=="Facility is locked." and state.resources[key]==amount)
        state.levels.salvage=1
        if recipe.unlockFlag then
            flags[recipe.unlockFlag]=false
            ok,reason=NHStore.startOrder(state,recipe.id)
            assert(not ok and reason=="Spell not unlocked in this save." and state.resources[key]==amount)
            AddFlagPersistent(recipe.unlockFlag)
            if not action then originalUnlocks=originalUnlocks+1 end
        end
        -- Missing even one secondary essence leaves the rest of the payment intact.
        for missing,cost in pairs(recipe.resources) do
            state.resources[missing]=cost-1
            ok,reason=NHStore.startOrder(state,recipe.id)
            assert(not ok and reason=="Not enough workshop resources." and not state.order,card.id)
            for ingredient,price in pairs(recipe.resources) do
                assert(state.resources[ingredient]==price-(ingredient==missing and 1 or 0),card.id)
            end
            for _,input in ipairs(recipe.inputs) do assert(state.materials[input.name]==input.amount) end
            state.resources[missing]=cost
        end
        for _,input in ipairs(recipe.inputs) do
            state.materials[input.name]=input.amount-1
            ok,reason=NHStore.startOrder(state,recipe.id)
            assert(not ok and reason=="Not enough bulk ingredients." and state.resources[key]==amount)
            state.materials[input.name]=input.amount
        end
        assert(NHStore.startOrder(state,recipe.id))
        for _,input in ipairs(recipe.inputs) do assert(not state.materials[input.name]) end
        local order=state.order
        assert(order.required==recipe.durationFrames)
        assert(not next(state.resources) and order.output.slot==1 and not NHStore.freeSlot(state,"warehouse",1,"spell"))
        assert(NHStore.freeSlot(state,"warehouse",1,"wand")==1 and not NHStore.startOrder(state,recipe.id))
        assert(NHStore.commit(state))
        state=assert(NHStore.load())
        local halfway={run=run,orderId=order.id,progress=math.max(math.floor(order.required/2),order.required-NHStore.checkpointFrames)}
        assert(NHStore.advanceProduction(state,halfway) and state.order and #state.warehouse==0)
        halfway.checkpoint="temple/"..order.id
        local changed,finished=NHStore.advanceProduction(state,halfway)
        assert(changed and finished and not state.order and #state.warehouse==1)
        assert(not NHStore.advanceProduction(state,halfway))
        local row=state.warehouse[1]
        assert(row.slot==1 and row.item.card.id==card.id and row.item.card.item.uses_remaining==full)
        assert(row.item.card.useDefaultPickups)
        row.item.card.item.uses_remaining=0
        assert(card.item.uses_remaining==full)
        assert(NHStore.salvage(state,{id=row.id,kind="spell",slot=row.slot,mode="essence"}))
        assert(#state.warehouse==0 and next(state.resources)==key and state.resources[key]==refund,card.id)
        assert(not next(state.resources,key) and not next(state.materials) and NHStore.commit(state),card.id)
    end
end
for id in pairs(NHEssences.byAction) do assert(seen[id],id) end
for id in pairs(experimental) do assert(seen[id],id) end
for _,recipe in ipairs(NHStore.recipes) do
    if recipe.category=="medical" or recipe.category=="weapons" then
        for key,amount in pairs(recipe.resources or {}) do
            if cheapestLegacySpell[key] then assert(amount*10<=cheapestLegacySpell[key],recipe.id..": "..key) end
        end
    end
end
for kind,total in pairs(expectedCounts) do assert(counts[kind]==total,kind) end
assert(originalUnlocks==100 and seen.SPEED and seen.DAMAGE and seen.HOMING and seen.WATER_TRAIL)
assert(not NHStore.startOrder(state,"spell_MODDED_UNKNOWN"))

-- A rejected instant craft must leave both rare balances and the warehouse
-- untouched on reload. A successful retry may only refund the ordinary input.
local water=seen.MATERIAL_WATER
local waterCost=water.resources
assert(waterCost.essence_creation==40 and waterCost.essence_fission==10 and waterCost.essence_fusion==10)
state.resources={essence_creation=40,essence_fission=10,essence_fusion=10}
state.materials={}
for _,input in ipairs(water.inputs) do state.materials[input.name]=input.amount end
assert(NHStore.commit(state))
assert(NHStore.craft(state,water.id))
failPublish=true
assert(not NHStore.commit(state))
failPublish=false
state=assert(NHStore.load())
assert(#state.warehouse==0 and not state.order)
for ingredient,cost in pairs(waterCost) do assert(state.resources[ingredient]==cost) end
for _,input in ipairs(water.inputs) do assert(state.materials[input.name]==input.amount) end
assert(NHStore.craft(state,water.id) and NHStore.commit(state))
state=assert(NHStore.load())
assert(#state.warehouse==1 and not next(state.resources) and not next(state.materials))
local craftedWater=state.warehouse[1]
assert(NHStore.salvage(state,{id=craftedWater.id,kind="spell",slot=craftedWater.slot,mode="essence"}))
assert(next(state.resources)=="essence_creation" and not next(state.resources,"essence_creation"))

for slot=1,NHStore.warehouseCapacity(state,"spell") do
    state.warehouse[slot]={slot=slot,id=state.nextItemId,item={kind="spell",card={id="LIGHT_BULLET"}}}
    state.nextItemId=state.nextItemId+1
end
state.resources={essence_enhancement=80,essence_negentropy=30}
local ok,why=NHStore.startOrder(state,"spell_MANA_REDUCE")
assert(not ok and why=="Product storage is full." and not state.order)
assert(state.resources.essence_enhancement==80 and state.resources.essence_negentropy==30)
state.resources.essence_high_energy=375
table.remove(state.warehouse,4)
assert(NHStore.startOrder(state,"spell_BOMB") and state.order.output.slot==4)
local template
for _,recipe in ipairs(NHStore.recipes) do if recipe.id=="spell_BOMB" then template=recipe.item end end
state.order.output.item.card.item.uses_remaining=1
assert(template.card.item.uses_remaining==3,"each order must own its native item fields")
print(("Spell workshop: 422 vanilla and %d experimental recipe round trips, ordinary refunds, mixed payments, warehouse reservations and save reloads passed."):format(#actions))
