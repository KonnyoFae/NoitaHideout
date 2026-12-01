local api=dofile_once("mods/quant.ew/files/api/ew_api.lua")
local rpc=api.new_rpc_namespace("nh_beacons")
local M={}
local sites={lakeisland=true,portalroom=true,skywork=true,hellwork=true}
local reply="nh_ew.beacon_reply"
local scope,visits,grants,sequence=nil,{},{},0

local function integer(v)
    return type(v)=="number" and math.abs(v)<=2147483647 and v==math.floor(v)
end
local function siteKey(world,site)
    if integer(world) and sites[site] then return world.."."..site end
end
local function validPlan(data,world)
    if type(data)~="string" or #data>32 then return false end
    local x,y=data:match("^(-?%d+),(-?%d+)$")
    x,y=tonumber(x),tonumber(y)
    return integer(x) and integer(y) and GetParallelWorldPosition(x,0)==world
end

local function session()
    local room=nh_ew_session and nh_ew_session.world()
    if not room then return end
    local mine=nh_ew_session.challenge(ctx.my_id)
    local host=nh_ew_session.challenge(ctx.host_id)
    if not mine or not host then return end
    local cycle=tonumber(SessionNumbersGetValue("NEW_GAME_PLUS_COUNT")) or 0
    local name=room.."|"..cycle.."|"..mine.."|"..host
    if scope~=name then
        scope,visits,grants=name,{},{}
    end
    return room,cycle,mine,host
end

local function acceptDecision(key,visit,mode,data)
    local v=visits[key]
    if not v or visit~=v.number then return false end
    if mode=="done" then
        v.mode,v.data,v.action=mode,data,nil
    elseif mode=="retry" and v.action=="built" and v.data==data then
        visits[key]=nil
    elseif mode=="build" and not v.action and v.mode~="done" then
        v.mode,v.data=mode,data
    end
    return true
end
local function decide(peer,boot,room,cycle,world,site,visit,action,data)
    local key=siteKey(world,site)
    if not key or not integer(visit) or visit<1 then return end
    local field="nh_ew.beacon."..room..".ng"..cycle.."."..key
    -- A replacement builder rechecks the reserved spot before changing it.
    local status,plan=GlobalsGetValue(field,""):match("^(%a+)|(.+)$")
    local grant=grants[key]
    -- An otherwise connected visitor can lose its departure during a new
    -- handshake. Reopen the nomination when another visit is still waiting.
    if grant and (nh_ew_session.challenge(grant.peer)~=grant.boot
        or action=="ask" and GameGetFrameNum()-grant.at>=180) then
        grants[key],grant=nil,nil
    end
    local owns=grant and grant.peer==peer and grant.boot==boot and grant.visit==visit
    local mode
    if action=="built" and owns and data==plan then
        status="done"
        GlobalsSetValue(field,"done|"..plan)
        grants[key]=nil
    elseif action=="built" and status~="done" then
        if not validPlan(data,world) then return end
        mode,plan="retry",data
    elseif action=="leave" or action=="reject" then
        if owns then
            if action=="reject" and data==plan then
                GlobalsSetValue(field,"")
            end
            grants[key]=nil
        end
        return
    elseif action=="ask" and status~="done" then
        if not grant then
            if not plan and not validPlan(data,world) then return end
            grant={peer=peer,boot=boot,visit=visit,at=GameGetFrameNum()}
            if not plan then
                plan=data
                GlobalsSetValue(field,"reserved|"..plan)
            end
            grants[key]=grant
            owns=true
        end
    elseif status~="done" then return end
    if not mode then
        if status~="done" and not owns then return end
        mode=status=="done" and "done" or "build"
    end
    if peer==ctx.my_id then acceptDecision(key,visit,mode,plan)
    else rpc.decision(peer,boot,nh_ew_session.challenge(ctx.host_id),room,cycle,world,site,visit,mode,plan) end
end

local function send(room,cycle,mine,host,v,action,data)
    v.sent=GameGetFrameNum()
    if ctx.is_host then decide(ctx.my_id,mine,room,cycle,v.world,v.site,v.number,action,data)
    else rpc.request(mine,host,room,cycle,v.world,v.site,v.number,action,data) end
end
rpc.opts_reliable()
function rpc.request(boot,host,room,cycle,world,site,visit,action,data)
    local active,count,_,hostBoot=session()
    local peer=api.rpc_player_data().peer_id
    if ctx.is_host and active and room==active and cycle==count and hostBoot==host
        and type(boot)=="string" and nh_ew_session.challenge(peer)==boot then
        decide(peer,boot,room,cycle,world,site,visit,action,data)
    end
end
rpc.opts_reliable()
function rpc.decision(peer,boot,host,room,cycle,world,site,visit,mode,data)
    local active,count,mine,hostBoot=session()
    if ctx.is_host or not active or api.rpc_player_data().peer_id~=ctx.host_id or peer~=ctx.my_id
        or active~=room or count~=cycle or mine~=boot or hostBoot~=host then return end
    local key=siteKey(world,site)
    if not key or not integer(visit) or (mode~="build" and mode~="done" and mode~="retry") or not validPlan(data,world) then return end
    if not acceptDecision(key,visit,mode,data) and mode=="build" then
        -- The site streamed out before the grant arrived.
        rpc.request(mine,host,room,cycle,world,site,visit,"leave","")
    end
end

util.add_cross_call("ew_hideout_beacon",function(room,world,site,action,data)
    local active,cycle,mine,host=session()
    local key=siteKey(world,site)
    if not active or active~=room or not key then return end
    local frame=GameGetFrameNum()
    local v=visits[key]
    if action=="ask" then
        if not v then
            sequence=sequence+1
            v={world=world,site=site,number=sequence}
            visits[key]=v
        end
        v.touched=frame
        if not v.mode and (data~=v.proposed or frame-v.sent>=30) then
            v.proposed=data
            send(room,cycle,mine,host,v,"ask",data)
        end
        if v.mode and not v.action then GlobalsSetValue(reply,v.mode.."|"..v.data) end
    elseif v and v.mode=="build" and data==v.data and (action=="built" or action=="reject") then
        v.action=action
        send(room,cycle,mine,host,v,action,data)
        if action=="reject" then visits[key]=nil end
    end
end)
function M.on_world_update()
    local frame=GameGetFrameNum()
    if frame%15~=0 then return end
    local room,cycle,mine,host=session()
    if not room then return end
    for key,v in pairs(visits) do
        if v.action=="built" then
            if frame-v.sent>=30 then send(room,cycle,mine,host,v,"built",v.data) end
        elseif v.mode~="done" and frame-v.touched>=90 then
            send(room,cycle,mine,host,v,"leave","")
            visits[key]=nil
        end
    end
end
return M
