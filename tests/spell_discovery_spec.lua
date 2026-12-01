local settings,flags={},{}
local rejectHead=false
function ModSettingGet(key) return settings[key] end
function ModSettingSet(key,value)
    if not (rejectHead and key:match("_revision$")) then settings[key]=value end
end
function HasFlagPersistent(key) return flags[key]==true end
function AddFlagPersistent(key) flags[key]=true end
NHSpellCompat={present=function() return true end}
dofile("mods/noita_hideout/files/store.lua")
local recipes={}
for _,recipe in ipairs(NHStore.recipes) do
    if recipe.category=="spell" then recipes[recipe.item.card.id]=recipe end
end
local s=assert(NHStore.load())
NHStore.newRun(s)
s.levels.salvage=1
local portal,swamp,rainbow=recipes.SUMMON_PORTAL,recipes.SEA_SWAMP,recipes.RAINBOW_TRAIL
local function can(recipe) return NHStore.canRecraftSpell(recipe.item,s) end
local function storeRow(where,item)
    local row={slot=1,id=s.nextItemId,item=item}
    s.nextItemId=s.nextItemId+1
    s[where]={row}
end
local ok,why=can(portal)
assert(not ok and why=="Store this spell loose or on a wand to discover it.")
assert(NHStore.commit(s))
storeRow("warehouse",portal.item)
rejectHead=true
assert(not NHStore.commit(s) and not can(portal))
rejectHead=false
s=assert(NHStore.load())
assert(not can(portal) and #s.warehouse==0)
storeRow("warehouse",portal.item)
assert(NHStore.commit(s) and can(portal))
assert(NHStore.salvage(s,{kind="spell",id=s.warehouse[1].id,slot=1,mode="essence"}))
assert(NHStore.commit(s))
s=assert(NHStore.load())
assert(#s.warehouse==0 and can(portal))

-- Emulate a stored wand written by a version without these discovery recipes.
rainbow.requiresDiscovery,swamp.requiresDiscovery=nil,nil
storeRow("safe",{kind="wand",cards={swamp.item.card,rainbow.item.card}})
s.discoveredSpells=nil
assert(NHStore.commit(s))
rainbow.requiresDiscovery,swamp.requiresDiscovery=true,true
s=assert(NHStore.load())
assert(can(swamp) and s.discoveredSpells.RAINBOW_TRAIL)
ok,why=can(rainbow)
assert(not ok and why=="Spell not unlocked in this save.")
flags[rainbow.unlockFlag]=true
assert(can(rainbow))
s.safe={}
assert(NHStore.commit(s))
s=assert(NHStore.load())
assert(#s.safe==0 and can(swamp) and can(rainbow))
print("Spell discoveries persist after withdrawal, respect native flags and recover loose and wand cards on legacy profiles.")
