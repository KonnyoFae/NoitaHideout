local M={}
local path="mods/noita_hideout/files/spell_catalog_reader.lua"
local resultTag="nh_spell_catalog_result"
local reader,result,expires
local retryAfter=0
local catalog,entries,flags,checkedFrame

local function read(payload)
    local byId,weighted,unlock={},{},{}
    for line in payload:gmatch("([^\n]+)\n") do
        local id,flag,rawWeight=line:match("^([^\t]+)\t([^\t]*)\t([^\t]+)$")
        local weight=tonumber(rawWeight)
        if not id or byId[id] or not weight or weight<0 or weight~=weight or weight==math.huge then return end
        byId[id]=true
        if weight>0 then
            weighted[#weighted+1]={id=id,weight=weight,flag=flag}
            if flag~="" then unlock[flag]=false end
        end
    end
    if not byId.NH_AMMO_HOMING or payload:sub(-1)~="\n" then return end
    table.sort(weighted,function(a,b) return a.id<b.id end)
    entries,flags=weighted,unlock
    catalog={byId=byId,pool={}}
end

local function updatePool(frame)
    if checkedFrame==frame then return end
    local changed=checkedFrame==nil
    for flag,old in pairs(flags) do
        local ok,value=pcall(HasFlagPersistent,flag)
        local unlocked=ok and value==true
        if unlocked~=old then changed=true end
        flags[flag]=unlocked
    end
    checkedFrame=frame
    if not changed then return end
    local pool,maxWeight={},0
    for _,entry in ipairs(entries) do
        if entry.flag=="" or flags[entry.flag] then
            maxWeight=math.max(maxWeight,entry.weight)
            pool[#pool+1]={id=entry.id,weight=entry.weight}
        end
    end
    -- Normalizing preserves the odds and bounds the sum even for custom weights.
    for index=#pool,1,-1 do
        local entry=pool[index]
        entry.weight=entry.weight/maxWeight
        if entry.weight==0 then table.remove(pool,index) end
    end
    catalog.pool=pool
end

local function startReader(frame)
    reader=EntityCreateNew("nh_spell_catalog_reader")
    if not reader or reader==0 then return end
    -- No item, projectile or enemy components. Keep the reader local under EW.
    EntityAddTag(reader,"ew_no_enemy_sync")
    EntitySetTransform(reader,GameGetCameraPos())
    expires=frame+120
    EntityAddComponent2(reader,"LifetimeComponent",{lifetime=120})
    result=EntityAddComponent2(reader,"VariableStorageComponent",{_tags=resultTag})
    if result and result~=0 then
        EntityAddComponent2(reader,"LuaComponent",{script_source_file=path,execute_on_added=true,
            execute_every_n_frame=-1,remove_after_executed=true})
    end
end

-- Only called from a running world. A failed/incomplete read stays unknown and
-- retries later. Successful membership is stable for the loaded mod selection.
function M.get(includePool)
    if not GameGetFrameNum or not EntityCreateNew then return end
    local frame=GameGetFrameNum()
    if not catalog then
        if not reader and frame>=retryAfter then
            retryAfter=frame+300
            pcall(startReader,frame)
        end
        if not reader then return end
        local alive=reader~=0 and EntityGetIsAlive(reader)
        if alive and result and result~=0 and ComponentGetValue2(result,"value_bool") then
            local payload=ComponentGetValue2(result,"value_string")
            if type(payload)=="string" and #payload>0 and #payload==ComponentGetValue2(result,"value_int") then read(payload) end
        elseif alive and expires and frame<expires then return end
        if alive then EntityKill(reader) end
        reader,result,expires=nil,nil,nil
    end
    if catalog and includePool~=false then updatePool(frame) end
    return catalog
end

return M
