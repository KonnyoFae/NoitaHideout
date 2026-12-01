-- A dedicated LuaComponent runs the native catalogue and every installed append in
-- its own script context. Some appends replace globals, including HasFlagPersistent.
local entity=GetUpdatedEntityID()
local output=EntityGetFirstComponentIncludingDisabled(entity,"VariableStorageComponent","nh_spell_catalog_result")
if not output then return end

local function numbers(value)
    if type(value)~="string" and type(value)~="number" then return end
    local result={}
    for token in (tostring(value)..","):gmatch("([^,]*),") do
        local n=tonumber(token)
        if not n or n~=n or n<0 or n==math.huge then return end
        result[#result+1]=n
    end
    return result
end

local function spawnWeight(action)
    if type(action.action)~="function" or type(action.type)~="number" then return 0 end
    local levels,weights=numbers(action.spawn_level),numbers(action.spawn_probability)
    if not levels or not weights or #levels~=#weights then return 0 end
    local total=0
    for i,level in ipairs(levels) do
        if level~=math.floor(level) then return 0 end
        total=total+weights[i]
    end
    return total<math.huge and total or 0
end

-- The engine logs errors from native do_mod_appends and can still return a
-- partially populated actions table. Read each registered append exactly once
-- per invocation, in engine order, so a broken mod never makes valid IDs vanish.
local function readActions()
    local compile,appends=loadfile,ModLuaFileGetAppends
    local compiled,once,active={},{},{}
    local failed=false
    local function run(path,onlyOnce)
        if onlyOnce and once[path] then return once[path][1] end
        if active[path] then failed=true; error("Circular catalogue script: "..path) end
        local chunk,err=compiled[path]
        if not chunk then
            chunk,err=compile(path)
            if not chunk then failed=true; return nil,err end
            compiled[path]=chunk
        end
        active[path]=true
        local ok,value=pcall(chunk)
        if not ok then failed=true; error(value,0) end
        if onlyOnce then once[path]={value} end
        for _,append in ipairs(appends(path) or {}) do run(append,false) end
        active[path]=nil
        return value
    end

    -- Nested dependencies get the same append and dofile_once semantics. Only
    -- this short-lived component VM sees the temporary loaders.
    local nativeFile,nativeOnce=dofile,dofile_once
    dofile=function(path) return run(path,false) end
    dofile_once=function(path) return run(path,true) end
    actions=nil
    local ok=pcall(function()
        run("data/scripts/gun/gun_enums.lua",false)
        run("data/scripts/gun/gun_actions.lua",false)
    end)
    dofile,dofile_once=nativeFile,nativeOnce
    if ok and not failed and type(actions)=="table" then return actions end
end

local function collect()
    local registered=readActions()
    if not registered then return end

    local rows,seen={},{}
    for key,action in pairs(registered) do
        -- Look at every numeric entry, including entries after holes left by mods.
        if type(key)=="number" then
            if type(action)~="table" or type(action.id)~="string" or action.id=="" or action.id:find("%c") then return end
            local id=action.id
            local flag=action.spawn_requires_flag
            local weight=spawnWeight(action)
            if flag==nil then flag="" end
            if type(flag)~="string" or flag:find("%c") or (action.spawn_manual_unlock and flag=="") then
                flag,weight="",0
            end
            -- The engine may resolve duplicate definitions differently across mods.
            -- Their ID is present, but it isn't a reliable compensation target.
            if seen[id] then rows[id]=id.."\t\t0\n"
            else rows[id]=id.."\t"..flag.."\t"..tostring(weight).."\n" end
            seen[id]=true
        end
    end
    -- The hideout itself appends these actions. A base-only or interrupted read
    -- must never label the rest of a modded warehouse as missing.
    if not seen.NH_AMMO_HOMING then return end
    local lines={}
    for _,line in pairs(rows) do lines[#lines+1]=line end
    return table.concat(lines)
end

local ok,payload=pcall(collect)
if ok and payload then
    ComponentSetValue2(output,"value_string",payload)
    ComponentSetValue2(output,"value_int",#payload)
end
ComponentSetValue2(output,"value_bool",true)
