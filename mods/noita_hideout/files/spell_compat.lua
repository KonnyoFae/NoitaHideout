-- Only committed warehouse rows can be exchanged. Catalog reads and UI inspection
-- never create card entities or edit the profile.
local catalog=dofile("mods/noita_hideout/files/spell_catalog.lua")
local M={}

function M.ready()
    return catalog.get(false)~=nil
end

-- An unavailable registry is distinct from a confirmed missing action.
function M.present(id)
    local actions=catalog.get(false)
    if actions then return actions.byId[id]==true end
end

local function issue(card,actions)
    if type(card)~="table" or type(card.id)~="string" or card.id=="" then return end
    if not actions.byId[card.id] then return "missing" end
    if not NHSpell.adapterAvailable(card) then return "changed" end
end

local function inspect(item,actions)
    local result
    local function check(card)
        local kind=issue(card,actions)
        if kind then
            result=result or {missing={},changed={}}
            table.insert(result[kind],card.id)
        end
    end
    if item.kind=="spell" then
        check(item.card)
    elseif item.kind=="wand" then
        local cards=NHStore.storedWandCards(item)
        if type(cards)=="table" then
            for _,card in ipairs(cards) do check(card) end
        end
        if result and (item.discovery or not NHWand.bodyAvailable(item)) then result.blocked=true end
    end
    return result
end

function M.inspect(item)
    if not item or (item.kind~="spell" and item.kind~="wand") then return end
    local actions=catalog.get(false)
    if actions then return inspect(item,actions) end
end

local function equal(a,b)
    if a==b then return true end
    if type(a)~="table" or type(b)~="table" then return false end
    for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end

-- The card factory supplies all action-specific state. The ordinary storage
-- codecs must accept the result and reproduce it before the old record changes.
local function captureProbe(ok,entity,id)
    if not ok or not entity or entity==0 then return end
    local captured,record=pcall(NHSpell.capture,entity)
    EntityKill(entity)
    if captured and record and record.card.id==id then return record end
end

local function buildCard(id,old)
    local ok,entity=pcall(CreateItemActionEntity,id,0,0)
    local record=captureProbe(ok,entity,id)
    if not record then return end
    local card=record.card
    card.x,card.y=old.x or card.x,old.y or card.y
    card.stack=old.stack or (card.stack and 1)
    local saved=old.item or {}
    for _,key in ipairs({"permanently_attached","is_frozen","is_identified","has_been_picked_by_player"}) do
        if saved[key]~=nil then card.item[key]=saved[key] end
    end
    if id==old.id and type(saved.uses_remaining)=="number" and saved.uses_remaining>=0
        and type(card.item.uses_remaining)=="number" and card.item.uses_remaining>=0 then
        card.item.uses_remaining=math.min(saved.uses_remaining,card.item.uses_remaining)
    end
    ok,entity=pcall(NHSpell.restore,record,0,0)
    local actual=captureProbe(ok,entity,id)
    if equal(record,actual) then return record end
end

local modulus=2147483647
local function stableSeed(profile,row,slot,index,id)
    local key=table.concat({profile,row.id or row.origin or slot,index,id},"/")
    local value=7
    for i=1,#key do value=(value*131+key:byte(i))%modulus end
    return math.max(1,value)
end

local function replacement(old,actions,seed)
    if actions.byId[old.id] then
        return buildCard(old.id,old),"Could not rebuild this spell with its current action."
    end
    local remaining={}
    for i,entry in ipairs(actions.pool) do remaining[i]=entry end
    -- Probe without replacement, with a fixed work limit for large mod packs.
    -- A known ordinary spell can still provide a fallback if it is eligible.
    for _=1,math.min(12,#remaining) do
        seed=(seed*48271)%modulus
        local total=0
        for _,entry in ipairs(remaining) do total=total+entry.weight end
        local offset=seed/modulus*total
        local chosen=#remaining
        for i,entry in ipairs(remaining) do
            offset=offset-entry.weight
            if offset<0 then chosen=i;break end
        end
        local entry=table.remove(remaining,chosen)
        local record=buildCard(entry.id,old)
        if record then return record end
    end
    for _,entry in ipairs(remaining) do
        if entry.id=="LIGHT_BULLET" then
            local record=buildCard(entry.id,old)
            if record then return record end
            break
        end
    end
    return nil,"No storable replacement spell is available."
end

function M.convert(state,request)
    local actions=catalog.get()
    if not actions then return false,"Spell catalog is not ready." end
    if type(request)~="table" or (request.kind~="spell" and request.kind~="wand") then return false,"Inventory slot changed." end
    local index=NHStore.slotIndex(state,"warehouse",request.slot,request.kind)
    local row=index and state.warehouse[index]
    if not row or row.id~=request.id or row.item.kind~=request.kind or (not row.id and request.revision~=state.revision) then
        return false,"Inventory slot changed."
    end
    local item=row.item
    local info=inspect(item,actions)
    if not info or (request.expected and not equal(info,request.expected)) then
        return false,"Spell compatibility has changed. Reopen this item."
    end
    if info.blocked then return false,"The stored wand template is unavailable." end
    if not row.id and state.nextItemId>=NHStore.maxResourceAmount then return false,"Inventory slot changed." end

    local function exchange(card,position)
        return replacement(card,actions,stableSeed(state.profile,row,request.slot,position,card.id))
    end
    local result
    if item.kind=="spell" then
        local record,reason=exchange(item.card,1)
        if not record then return false,reason end
        result=record
    else
        result={}
        for k,v in pairs(item) do result[k]=v end
        result.cards={}
        for i,card in ipairs(item.cards) do
            if issue(card,actions) then
                local record,reason=exchange(card,i)
                if not record then return false,reason end
                result.cards[i]=record.card
            else result.cards[i]=card end
        end
        -- restore verifies every wand field and its entire deck against a fresh
        -- capture. A body dependency or another broken attachment aborts the row.
        local ok,wand=pcall(NHWand.restore,result,0,0)
        if not ok or not wand or wand==0 then return false,"Could not verify the rebuilt wand." end
        EntityKill(wand)
    end
    -- Very old rows predate item IDs. Allocate one only once the result is
    -- verified so its eventual withdrawal can have a valid transfer receipt.
    if not row.id then
        row.id=state.nextItemId
        state.nextItemId=state.nextItemId+1
    end
    row.item=result
    return true
end

return M
