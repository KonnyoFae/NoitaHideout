local root="mods/noita_hideout/files/terminals/"
local frame,ng,room=0,0,"room1"
local peers,boots,queue={},{},{}

local function install(id,saved)
    local c={save=saved or {},handlers={}}
    boots[id]=(boots[id] or "").."b"
    peers[id]=c
    local env=setmetatable({},{__index=_G})
    env.ctx={my_id=id,host_id="host",is_host=id=="host"}
    env.nh_ew_session={
        world=function() return room end,
        challenge=function(p) return peers[p] and boots[p] end
    }
    env.GetParallelWorldPosition=function(x) return math.floor((x+18000)/36000) end
    env.SessionNumbersGetValue=function() return tostring(ng) end
    env.GameGetFrameNum=function() return frame end
    env.GlobalsGetValue=function(k,d) return c.save[k] or d end
    env.GlobalsSetValue=function(k,v) c.save[k]=v end
    local api={rpc_player_data=function() return {peer_id=c.sender} end}
    api.new_rpc_namespace=function()
        return setmetatable({opts_reliable=function() end},{__newindex=function(t,k,f)
            c.handlers[k]=f
            rawset(t,k,function(...)
                for dest in pairs(peers) do
                    if dest~=id then queue[#queue+1]={id,dest,k,{...}} end
                end
            end)
        end})
    end
    env.dofile_once=function(path) assert(path:match("ew_api.lua$")); return api end
    env.util={add_cross_call=function(name,f)
        env.CrossCall=function(n,...) assert(n==name); f(...) end
    end}
    c.hook=setfenv(assert(loadfile(root.."beacon_rpc.lua")),env)()
    c.bridge=setfenv(assert(loadfile(root.."beacon_ew.lua")),env)()
    return c
end
local function deliver()
    local messages=queue; queue={}
    for _,m in ipairs(messages) do
        local c=peers[m[2]]
        if c then c.sender=m[1];c.handlers[m[3]](unpack(m[4]));c.sender=nil end
    end
end
local function advance(n)
    for i=1,n do
        frame=frame+1
        for _,p in pairs(peers) do p.hook.on_world_update() end
        deliver()
    end
end
local host,guest=install("host"),install("guest")
local key="skywork"
local left={x=-100,y=-13800}
local right={x=310,y=-13798}
local function request(c,plan,world)
    return c.bridge.request(room,world or 0,key,plan)
end
local function check(c,mode,plan,proposal,world)
    local m,p=request(c,proposal,world)
    assert(m==mode and p and p.x==plan.x and p.y==plan.y and p.platform==plan.platform,
        ("frame %d expected %s at %d,%d; got %s %s"):format(frame,mode,plan.x,plan.y,tostring(m),p and p.x or ""))
end
-- A guest may discover the store alone. Only the guest receives the grant,
-- and a different local floor on the host cannot move the reservation.
assert(not request(guest,{x=left.x,y=left.y,platform=true}))
advance(3)
assert(not request(guest))
assert(not host.save["nh_ew.beacon.room1.ng0.0.skywork"])
assert(not request(guest,left))
advance(3)
check(guest,"build",left)
assert(not request(host,right))
-- Late packets for a stale boot or a different site cannot complete it.
host.sender="guest"
host.handlers.request("previous",boots.host,room,ng,0,key,1,"built","-100,-13800")
host.sender=nil
assert(host.save["nh_ew.beacon.room1.ng0.0.skywork"]=="reserved|-100,-13800")
guest.bridge.complete(room,0,key,left)
assert(not request(guest))
advance(35)
check(host,"done",left,right)
check(guest,"done",left)

-- Both the room ledger and the completed state survive new processes. A
-- visitor no longer needs any intact local ground to query the saved site.
local oldHost=host.save
host=install("host",oldHost);guest=install("guest",guest.save)
assert(not request(guest))
advance(3);check(guest,"done",left)

-- Locations in another parallel world get their own nomination. A builder
-- can explicitly reject unmodified terrain and let another spot win.
local far={x=35900,y=-13910}
check(host,"build",far,far,1)
host.bridge.release(room,1,key,far)
local other={x=36310,y=-13800}
assert(not request(guest,other,1))
advance(3);check(guest,"build",other,nil,1)
guest.bridge.complete(room,1,key,other)
advance(3);check(host,"done",other,nil,1)

-- An offline or distant builder relinquishes the site, but a new builder
-- checks the already-reserved coordinates before accepting them.
ng=1
assert(not request(guest,left))
advance(3);check(guest,"build",left)
peers.guest=nil
check(host,"build",left,right)
guest=install("guest")
assert(not request(guest,right))
advance(105)
assert(not request(guest,right))
advance(3);check(guest,"build",left,right)
guest.bridge.complete(room,0,key,left)
advance(3);check(host,"done",left)

-- In a different room an old result cannot authorize any construction.
room="room2"
assert(not request(guest))
advance(2);assert(not request(guest))
assert(not request(host,{x=99999,y=10},0))
check(host,"build",right,right)

-- If one endpoint stalls with an unacknowledged grant and remains online,
-- an active visitor can take over. Late acceptance from the old visit
-- receives a retry and can subsequently learn the host's final choice.
room="room3"
assert(not request(guest,left))
advance(3);check(guest,"build",left)
frame=frame+200  -- guest game loop and its departure notification both stopped
check(host,"build",left,right)
guest.bridge.complete(room,0,key,left)
advance(3);assert(not request(guest))
host.bridge.release(room,0,key,left)
check(host,"build",right,right)
host.bridge.complete(room,0,key,right)
advance(35);request(guest);advance(3);check(guest,"done",right)
print("EW beacons: exclusive grants, shared positions, distinct worlds/NG+, retries and reconnects passed.")
