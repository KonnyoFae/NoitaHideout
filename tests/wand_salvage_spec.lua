local settings,flags={},{}
local failPublish=false
function ModSettingGet(key) return settings[key] end
function ModSettingSet(key,value)
    if failPublish and key:match("_revision$") then return end
    settings[key]=value
end
function HasFlagPersistent(key) return flags[key]==true end
function AddFlagPersistent(key) flags[key]=true end
dofile("mods/noita_hideout/files/store.lua")

local catalogReady=true
local active={LIGHT_BULLET=true,UNPRICED_MOD_CARD=true,HEAL_BULLET=true,SPORE_POD=true,MANA_REDUCE=true,MATERIAL_WATER=true,
    NUKE=true,NUKE_GIGA=true,BLACK_HOLE_DEATH_TRIGGER=true,WHITE_HOLE_GIGA=true}
NHSpellCompat={
    ready=function() return catalogReady end,
    present=function(id) if catalogReady then return active[id]==true end end,
    inspect=function(item)
        if not catalogReady or not item.card then return end
        local id=item.card.id
        if not active[id] then return {missing={id},changed={}} end
        if item.card.deepend then return {missing={},changed={id}} end
    end,
}

local s=assert(NHStore.load())
local function deposit(item)
    local row={id=s.nextItemId,slot=1,item=item}
    s.nextItemId=s.nextItemId+1
    s.warehouse={row}
    return {id=row.id,slot=1,kind=item.kind,mode=item.kind=="wand" and "wand_contents" or "quick_incompatible"}
end
local deck={
    {id="LIGHT_BULLET",stack=2,item={uses_remaining=0}},
    {id="HEAL_BULLET",item={permanently_attached=true}},
    {id="UNPRICED_MOD_CARD",item={}},
    {id="BOMB",stack=3,item={}}, -- Known essence value, but the action was removed.
    {id="MOD_GONE",stack=4,item={}},
}
local wand={kind="wand",cards=deck}
local request=deposit(wand)
local yields=assert(NHStore.wandSalvageYields(wand))
local light=NHEssences.byAction.LIGHT_BULLET
local healing=NHEssences.byAction.HEAL_BULLET
-- Body yields 4 standard mats + 1 always-cast arcane_scrap, plus 8 arcane_scrap from unpriced/missing deck cards = 9
assert(yields.mat_metal>0 and yields.mat_ceramic>0 and yields.mat_resin>0 and yields.mat_bioactive>0)
assert(yields.arcane_scrap==9 and yields[light]==2*NHEssences.values.LIGHT_BULLET and yields[healing]==175)
assert(not NHStore.salvage(s,request) and #s.warehouse==1)
s.levels.salvage=1
catalogReady=false
assert(not NHStore.wandSalvageYields(wand) and not NHStore.salvage(s,request))
local plainYields=assert(NHStore.wandSalvageYields({kind="wand"}))
assert(plainYields.mat_metal>0 and plainYields.mat_ceramic>0 and plainYields.mat_resin>0 and plainYields.mat_bioactive>0)
catalogReady=true
assert(NHStore.wandSalvageYields({kind="wand",discovery="nest_wand_010"})[light]==NHEssences.values.LIGHT_BULLET)
assert(not NHStore.wandSalvageYields({kind="wand",discovery="unknown"}))
for _,stack in ipairs({0,0.5,NHStore.maxResourceAmount}) do
    assert(not NHStore.wandSalvageYields({kind="wand",cards={{id="LIGHT_BULLET",stack=stack}}}))
end
s.resources[healing]=NHStore.maxResourceAmount-174
assert(not NHStore.canReceiveSalvage(s,yields) and not NHStore.salvage(s,request))
assert(not s.resources.arcane_scrap and not s.resources[light] and #s.warehouse==1)
s.resources[healing]=NHStore.maxResourceAmount-175
assert(NHStore.commit(s))
s=assert(NHStore.load())
request.revision=s.revision-1
assert(not NHStore.salvage(s,request))
request.revision=s.revision
assert(NHStore.salvage(s,request))
failPublish=true
assert(not NHStore.commit(s))
failPublish=false
s=assert(NHStore.load())
assert(#s.warehouse==1 and not s.resources.arcane_scrap and not s.resources[light])
assert(NHStore.salvage(s,request) and NHStore.commit(s))
s=assert(NHStore.load())
assert(#s.warehouse==0 and s.resources.arcane_scrap==9 and s.resources.mat_metal==yields.mat_metal and s.resources[healing]==NHStore.maxResourceAmount)
assert(s.resources[light]==yields[light] and not NHStore.salvage(s,request))

-- Quick extraction must not give an absent action its historical essence value.
local missing=deposit({kind="spell",card={id="BOMB",stack=3}})
local wrong={id=missing.id,slot=1,kind="spell",mode="quick_essence"}
assert(not NHStore.salvage(s,wrong))
missing.expected={missing={},changed={"BOMB"}}
assert(not NHStore.salvage(s,missing))
missing.expected=NHSpellCompat.inspect(s.warehouse[1].item)
catalogReady=false
assert(not NHStore.salvage(s,missing))
catalogReady=true
assert(NHStore.salvage(s,missing) and s.resources.arcane_scrap==12)
local altered=deposit({kind="spell",card={id="SPORE_POD",deepend={}}})
local family=NHEssences.byAction.SPORE_POD
local balance=s.resources[family] or 0
assert(NHStore.salvage(s,altered) and s.resources[family]==balance+NHEssences.values.SPORE_POD)
local healthy=deposit({kind="spell",card={id="SPORE_POD"}})
assert(not NHStore.salvage(s,healthy))

local specialDeck={
    {id="NUKE",stack=2,item={uses_remaining=0}},
    {id="NUKE_GIGA",item={permanently_attached=true}},
    {id="BLACK_HOLE_DEATH_TRIGGER",item={uses_remaining=1}},
    {id="WHITE_HOLE_GIGA",item={uses_remaining=6}},
    {id="MATERIAL_WATER",item={uses_remaining=0}},
    {id="MANA_REDUCE",stack=3,item={permanently_attached=true}},
}
local specialRequest=deposit({kind="wand",cards=specialDeck})
assert(NHStore.salvage(s,specialRequest) and NHStore.commit(s))
s=assert(NHStore.load())
for _,card in ipairs(specialDeck) do
    local amount,resource=NHStore.salvageYield({kind="spell",card=card},"essence")
    assert(s.resources[resource]==amount,card.id)
end
assert(not s.resources.essence_high_energy)
assert(s.resources.essence_negentropy==NHEssences.values.WHITE_HOLE_GIGA)
assert(s.resources.essence_fission==2*NHEssences.values.NUKE and s.resources.essence_fusion==NHEssences.values.NUKE_GIGA)
print("Wand and incompatible spell salvage: deck contents, stacks, missing actions, current-state checks, capacity and commit rollback passed.")
