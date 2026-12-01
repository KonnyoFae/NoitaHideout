-- Exercise warehouse edits against the actual NH1 journal. Only the action
-- registry and entity factories are fixtures.
local settings,flags={},{}
local rejectWrite=false
function ModSettingGet(key) return settings[key] end
function ModSettingSet(key,value)
    if rejectWrite and key:match("_revision$") then return end
    settings[key]=value
end
function HasFlagPersistent(key) return flags[key]==true end
function AddFlagPersistent(key) flags[key]=true end
dofile("mods/noita_hideout/files/store.lua")

local function copy(t)
    if type(t)~="table" then return t end
    local out={}
    for k,v in pairs(t) do out[k]=copy(v) end
    return out
end
local function spell(id,uses)
    return {kind="spell",name="$"..id,icon=id..".png",card={id=id,x=0,y=0,
        pickups={[id.."_pickup"]=true},item={uses_remaining=uses,permanently_attached=false,is_frozen=false}}}
end
local pool={{id="A",weight=1},{id="B",weight=0.6}}
local actions={byId={A=true,B=true,NATIVE=true},pool=pool}
local registry=actions
local loader=assert(loadfile("mods/noita_hideout/files/spell_compat.lua"))
setfenv(loader,setmetatable({dofile=function(path)
    assert(path=="mods/noita_hideout/files/spell_catalog.lua")
    return {get=function() return registry end}
end},{__index=_G}))
local compat=loader()

local alive,created={},0
local fail={}
local function spawn(record)
    created=created+1
    alive[created]=record
    return created
end
function EntityKill(e) assert(alive[e]);alive[e]=nil end
function CreateItemActionEntity(id)
    assert(actions.byId[id],"Missing source IDs must never be spawned")
    if fail[id]=="unavailable" then return 0 end
    return spawn(spell(fail[id]=="wrong_id" and "WRONG" or id,3))
end
NHSpell={
    adapterAvailable=function(card) return not card.deepend end,
    capture=function(e)
        local record=copy(alive[e])
        if fail[record.card.id]=="unsupported" then return nil,"Unsupported card" end
        return record
    end,
    restore=function(record)
        local result=copy(record)
        if fail[record.card.id]=="readback" then result.card.item.uses_remaining=100 end
        return spawn(result)
    end
}
NHWand={
    bodyAvailable=function(item) return not item.disabledBody end,
    restore=function(item)
        if item.badAttachment then return nil,"Unsupported attachment" end
        return spawn(copy(item))
    end
}

local old=spell("GONE",0)
old.card.x,old.card.y,old.card.stack=6,2,4
old.card.item.permanently_attached,old.card.item.is_frozen=true,true
old.card.deepend={counter=22}
local native=spell("NATIVE",1)
native.card.deepend={counter=99}
local state=assert(NHStore.load())
state.warehouse={{id=1,origin="old_origin",slot=4,item=copy(old)},
    {slot=6,item=copy(native)}, -- legacy row with no stable item ID
    {id=2,slot=1,item={kind="wand",cards={copy(old.card),spell("A",1).card,copy(native.card)}}},
    {slot=7,item=spell("A",1)}}
state.nextItemId=6
state.safe={{slot=1,id=5,item=copy(old)}}
assert(NHStore.commit(state))
local function reload() return assert(NHStore.load()) end
local function request(s,i)
    local row=s.warehouse[i]
    return {kind=row.item.kind,id=row.id,slot=row.slot,revision=s.revision,expected=compat.inspect(row.item)}
end

registry=nil
assert(not compat.ready() and not compat.inspect(old) and not compat.convert(state,request(state,1)))
registry=actions
assert(compat.ready() and not compat.inspect(spell("A",1)))
assert(not compat.inspect({kind="wand",discovery="preset",cards={old.card}}))
local legacyIssues=compat.inspect({kind="wand",discovery="nest_wand_010"})
assert(legacyIssues.blocked and legacyIssues.missing[1]=="LIGHT_BULLET")
local missing=compat.inspect(old)
assert(missing.missing[1]=="GONE" and #missing.changed==0)
local changed=compat.inspect(native)
assert(changed.changed[1]=="NATIVE" and #changed.missing==0 and created==0)

local s=reload()
local req=request(s,1)
req.id=2
assert(not compat.convert(s,req) and created==0)
req=request(s,1)
actions.byId.GONE=true -- the player recovered the original mod after a stale preview
assert(not compat.convert(s,req) and created==0)
actions.byId.GONE=nil
actions.pool={}
assert(not compat.convert(s,req) and s.warehouse[1].item.card.id=="GONE")
actions.pool=pool
fail.A,fail.B="wrong_id","readback"
assert(not compat.convert(s,req) and not next(alive) and s.warehouse[1].item.card.stack==4)
fail={}

assert(compat.convert(s,req))
local originalResult=s.warehouse[1].item.card.id
local row=s.warehouse[1]
assert(row.id==1 and row.slot==4 and row.origin=="old_origin")
assert(row.item.name=="$"..originalResult and row.item.icon==originalResult..".png")
assert(row.item.card.id~="GONE" and row.item.card.item.uses_remaining==3 and row.item.card.x==6 and row.item.card.y==2)
assert(row.item.card.stack==4 and row.item.card.item.permanently_attached and row.item.card.item.is_frozen)
assert(row.item.card.pickups[originalResult.."_pickup"] and not row.item.card.pickups.GONE_pickup and not row.item.card.deepend)
assert(not compat.inspect(row.item) and not compat.convert(s,req) and not next(alive))
rejectWrite=true
assert(not NHStore.commit(s))
rejectWrite=false
s=reload()
assert(s.warehouse[1].item.card.id=="GONE" and s.safe[1].item.card.id=="GONE")
s.warehouse[1].slot=8 -- moving a modern row cannot reroll its replacement
assert(compat.convert(s,request(s,1)) and s.warehouse[1].item.card.id==originalResult and NHStore.commit(s))

s=reload()
req=request(s,2)
req.revision=s.revision-1
assert(not compat.convert(s,req))
req=request(s,2)
fail.NATIVE="unsupported"
assert(not compat.convert(s,req) and s.warehouse[2].item.card.deepend and not next(alive))
fail.NATIVE=nil
actions.pool={}
local nextId=s.nextItemId
s.nextItemId=NHStore.maxResourceAmount
assert(not compat.convert(s,req) and not s.warehouse[2].id and s.warehouse[2].item.card.deepend)
s.nextItemId=nextId
assert(compat.convert(s,req)) -- same-ID rebuild works even without eligible random targets
assert(s.warehouse[2].item.card.id=="NATIVE" and s.warehouse[2].item.card.item.uses_remaining==1)
assert(not s.warehouse[2].item.card.deepend and s.warehouse[2].id==nextId and s.nextItemId==nextId+1)
rejectWrite=true
assert(not NHStore.commit(s))
rejectWrite=false
s=reload()
assert(not s.warehouse[2].id and s.warehouse[2].item.card.deepend and s.nextItemId==nextId)
assert(compat.convert(s,request(s,2)) and s.warehouse[2].id==nextId and NHStore.commit(s))
actions.pool=pool

s=reload()
local wand=s.warehouse[3].item
wand.disabledBody=true
assert(compat.inspect(wand).blocked and not compat.convert(s,request(s,3)))
wand.disabledBody=nil
wand.badAttachment=true
assert(not compat.convert(s,request(s,3)) and s.warehouse[3].item==wand and wand.cards[1].id=="GONE" and not next(alive))
wand.badAttachment=nil
assert(compat.convert(s,request(s,3)) and NHStore.commit(s))
s=reload()
local cards=s.warehouse[3].item.cards
assert(cards[1].id~="GONE" and cards[1].stack==4 and cards[1].x==6 and cards[1].item.permanently_attached)
assert(cards[2].id=="A" and cards[2].item.uses_remaining==1 and cards[3].id=="NATIVE" and not cards[3].deepend)
assert(s.safe[1].item.card.id=="GONE" and not compat.inspect(s.warehouse[3].item) and not next(alive))

-- A converted legacy card can be issued and reconciled even when another row
-- still has no ID. Only the converted row receives a new ownership identity.
local receipts={}
function GlobalsGetValue(key,default) return receipts[key] or default end
function GlobalsSetValue(key,value) receipts[key]=value end
function GameGetFrameNum() return 12 end
function EntityGetTransform() return 10,10 end
function EntityAddComponent2(e,kind,fields) alive[e].marker=fields;return fields end
function EntityGetFirstComponentIncludingDisabled(e,kind) return alive[e].marker end
function ComponentGetValue2(c,key) return c[key] end
function EntityAddTag(e,tag) alive[e].tag=tag end
function EntityHasTag(e,tag) return alive[e].tag==tag end
function GameGetAllInventoryItems() return {} end
function EntityGetWithTag() return {} end
dofile("mods/noita_hideout/files/transfers.lua")
local issued,entity=NHTransfers.withdraw(s,1,2,"warehouse")
assert(issued and alive[entity].card.id=="NATIVE" and alive[entity].marker)
assert(NHTransfers.reconcile(s,1) and not s.warehouse[3].id and s.warehouse[3].slot==7)
EntityKill(entity)
print("Warehouse spell compatibility: inspection, guarded rebuilds, wand verification and failed-commit recovery passed.")
