-- Noita assigns new entity IDs when a saved area is loaded. The key travels
-- with the actor, so simultaneous orbs can each keep their own per-pass ledger.
local M={}
local tag="nh_bfg_actor"
local function record(id)
    return EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent",tag)
end

function M.key(id)
    local c=record(id)
    if c then return ComponentGetValue2(c,"value_string") end
    local key=GameGetFrameNum().."/"..id
    EntityAddComponent2(id,"VariableStorageComponent",{_tags=tag,value_string=key})
    EntityAddTag(id,tag)
    return key
end

function M.resolve(id,key)
    if id~=0 and EntityGetIsAlive(id) then
        if not key or key=="" then return id end
        local c=record(id)
        if c and ComponentGetValue2(c,"value_string")==key then return id end
    end
    if key and key~="" then
        for _,actor in ipairs(EntityGetWithTag(tag) or {}) do
            local c=record(actor)
            if c and ComponentGetValue2(c,"value_string")==key then return actor end
        end
    end
    return 0
end
return M
