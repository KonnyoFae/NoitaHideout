-- Drive the real landmark catalog, placement ledger, discovery and route
-- collection. Geometry and the asynchronous host grant are controlled here.
local root="mods/noita_hideout/files/terminals/"
local env=setmetatable({},{__index=_G})
local values,entities={},{}
local nextId,frame,stamps,reps=0,0,0,0
local anchor,proposal,grant,grantedPlan,completed,released,canUseShelf
local loaded,platform,canStamp,allowSpawn,allowMast=true,false,true,true,true
local build,coop={},{}
function build.plan(site,x,y,allowShelf)
    assert(anchor.key==site.key and anchor.x==x and anchor.y==y)
    canUseShelf=allowShelf
    if proposal and (not proposal.platform or allowShelf) then return proposal end
end
function build.naturalReady() return true end
function build.towerFloor(_,floor) return floor end
function build.platformReady() return platform end
function build.placePlatform(plan)
    assert(plan.platform)
    if not canStamp then return false end
    stamps=stamps+1
    return true
end
function coop.request(room,world,key,plan)
    assert(room=="testroom" and world==0 and key=="skywork")
    if plan then assert(plan.x==proposal.x and plan.y==proposal.y) end
    if grant then return grant,grantedPlan end
end
function coop.complete(room,world,key,plan)
    assert(grant=="build" and room=="testroom" and world==0 and key=="skywork")
    completed=plan
end
function coop.release(room,world,key,plan)
    assert(grant=="build" and room=="testroom" and world==0 and key=="skywork")
    released=plan
end
function env.dofile(path)
    if path==root.."beacon_anchors.lua" then return {nearby=function()
        return anchor and {anchor} or {}
    end} end
    if path==root.."beacon_build.lua" then return build end
    if path==root.."beacon_ew.lua" then return coop end
    return setfenv(assert(loadfile(path)),env)()
end
function env.GetParallelWorldPosition(x) return math.floor(x/36352+0.5),0 end
function env.DoesWorldExistAt() return loaded end
function env.RaytracePlatforms() return false end
function env.GlobalsGetValue(k,d) return values[k] or d end
function env.GlobalsSetValue(k,v) values[k]=v end
function env.EntityLoad(path,x,y)
    if not allowSpawn then return 0 end
    if path==root.."beacon_tall.xml" or path==root.."beacon_low.xml" then
        if not allowMast then return 0 end
        reps=reps+1
        return {path=path,x=x,y=y}
    end
    assert(path==root.."station.xml")
    nextId=nextId+1
    entities[nextId]={x=x,y=y,tags={nh_home_terminal=true},comps={}}
    return nextId
end
function env.EntityHasTag(id,tag) return entities[id].tags[tag] end
function env.EntityRemoveTag(id,tag) entities[id].tags[tag]=nil end
function env.EntityAddTag(id,tag) entities[id].tags[tag]=true end
function env.EntityGetTransform(id) return entities[id].x,entities[id].y end
function env.EntityGetAllChildren(id) return {entities[id].mast} end
function env.EntityAddChild(id,mast) entities[id].mast=mast end
function env.EntityGetInRadiusWithTag(x,y,r,tag)
    local result={}
    for id,e in pairs(entities) do
        if e.tags[tag] and (e.x-x)^2+(e.y-y)^2<=r*r then result[#result+1]=id end
    end
    return result
end
function env.EntityGetFirstComponentIncludingDisabled(id,kind,tag) return entities[id].comps[kind..(tag or "")] end
function env.EntityAddComponent2(id,kind,c) entities[id].comps[kind..(c._tags or "")]=c; return c end
function env.ComponentSetValue2(c,k,v) c[k]=v end
function env.EntityRefreshSprite() end
local L=env.dofile(root.."landmarks.lua")
local function visit(x,y,prefix,room)
    frame=frame+90
    L.update(x,y,prefix,room,frame)
end
local function discover(x,y,prefix)
    local id,s,w=L.near(x,y)
    assert(id and s.key)
    return L.unlock(prefix,s,w,id)
end
local prefix="nh_travel."
anchor={key="portalroom",x=3584,y=7168}
proposal={x=3836,y=7410}
loaded=false; visit(3900,7460,prefix)
assert(nextId==0)
loaded=true; allowSpawn=false; visit(3900,7460,prefix)
assert(nextId==0 and not values[prefix.."portalroom_position"])
allowSpawn=true; visit(3900,7460,prefix)
assert(nextId==1 and reps==0 and values[prefix.."portalroom_position"]=="3836,7410")
anchor=nil; visit(3900,7460,prefix)
assert(nextId==1 and reps==0 and env.EntityHasTag(1,"nh_landmark_portalroom"))
local cabinet=entities[1].comps.SpriteComponent
assert(not entities[1].mast and cabinet.offset_x==32 and cabinet.special_scale_x==0.5)
assert(not env.EntityHasTag(1,"nh_home_terminal") and env.EntityHasTag(1,"nh_terminal_v2"))
assert(values[prefix.."portalroom_position"]=="3836,7410" and #L.unlocked(prefix)==0)
assert(not L.near(3836+49,7410))
assert(discover(3836+48,7410,prefix) and not discover(3836,7410,prefix))
local route=L.unlocked(prefix)[1]
assert(route.x==3836 and route.y==7410 and not route.beacon and route.world==0)
local routes=env.dofile("mods/noita_hideout/files/travel/routes.lua")
local function english(zh,en) return en end
local _,detail=routes.label(route,english)
assert(detail=="Hideout terminal")

-- Continuing or replacing an unloaded terminal preserves its original ID
-- while present, and its coordinates and route when the entity goes missing.
anchor=nil; proposal=nil
L=env.dofile(root.."landmarks.lua")
visit(3836,7410,prefix); assert(nextId==1 and reps==0)
entities[1]=nil
visit(3836,7410,prefix); assert(nextId==2 and reps==0 and #L.unlocked(prefix)==1)
local east=36352
anchor={key="lakeisland",x=east-13677,y=93}
proposal={x=east-13480,y=201}
function env.BiomeMapGetSize() return 71,48 end
allowMast=false; visit(proposal.x,proposal.y,prefix)
assert(not values[prefix.."lakeisland_position"] and values[prefix.."world1.lakeisland_position"])
assert(nextId==3 and reps==0)
anchor=nil; allowMast=true; visit(proposal.x,proposal.y,prefix)
assert(nextId==3 and reps==1 and entities[3].mast.path==root.."beacon_tall.xml")
assert(discover(proposal.x,proposal.y,prefix) and #L.unlocked(prefix)==2)
_,detail=routes.label(L.unlocked(prefix)[2],english)
assert(detail=="Hideout beacon")
local ng="nh_travel.ng1."
-- Fresh world terrain and native anchors, isolated NG+ ledger.
entities={}; anchor=nil; proposal=nil; L.reset()
visit(east-13480,201,ng)
assert(not L.near(east-13480,201) and #L.unlocked(ng)==0 and #L.unlocked(prefix)==2)
anchor={key="hellwork",x=0,y=24576}
proposal=nil; visit(0,24576,ng)
assert(not L.near(0,24576) and not values[ng.."hellwork_position"])

-- An unsafe strip is never committed. A successful write may be delayed
-- across a reload; once recorded it is never reissued, even after digging.
proposal={x=-75,y=24723,platform=true}
canStamp=false; visit(-75,24723,ng)
assert(stamps==0 and not values[ng.."hellwork_shelf"])
canStamp=true; visit(-75,24723,ng)
assert(stamps==1 and not L.near(-75,24723) and not values[ng.."hellwork_position"])
anchor=nil; L=env.dofile(root.."landmarks.lua")
visit(-75,24723,ng); assert(stamps==1 and not L.near(-75,24723))
platform=true; visit(-75,24723,ng)
assert(discover(-75,24723,ng) and #L.unlocked(ng)==1)
entities={}; platform=false
visit(-75,24723,ng); assert(stamps==1 and L.near(-75,24723))

local host,guest="nh_travel.ew.testroom.host.ng0.","nh_travel.ew.testroom.guest.ng0."
local room="testroom"
anchor={key="skywork",x=0,y=-13954}
proposal={x=320,y=-13810,platform=true}; grantedPlan=proposal
visit(320,-13810,guest,room)
assert(canUseShelf==false and stamps==1 and not values[guest.."skywork_position"] and not completed)
proposal={x=320,y=-13810}; grantedPlan=proposal
grant="build"; loaded=false; visit(320,-13810,guest,room)
assert(released==grantedPlan and not completed and stamps==1)
loaded=true; visit(320,-13810,guest,room)
assert(stamps==1 and completed==grantedPlan and not values[guest.."skywork_position"])
grant="done"; visit(320,-13810,guest,room)
assert(stamps==1 and #L.unlocked(guest)==0)
assert(discover(320,-13810,guest) and #L.unlocked(guest)==1 and #L.unlocked(host)==0)
-- A late join sees canonical coordinates, even if its own placement plan differs.
proposal={x=-64,y=-13790}; entities={}
visit(320,-13810,host,room)
assert(stamps==1 and #L.unlocked(host)==0 and values[host.."skywork_position"]=="320,-13810")
assert(discover(320,-13810,host) and #L.unlocked(host)==1)
-- When a solo strip is destroyed before the first verification, another
-- natural landing can finish the station without restoring any material.
local damaged="nh_travel.ng2."
entities={}; platform=false; L.reset()
anchor={key="hellwork",x=0,y=24576}
proposal={x=-75,y=24723,platform=true}
visit(-75,24723,damaged)
assert(stamps==2 and values[damaged.."hellwork_shelf"]=="-75,24723")
L=env.dofile(root.."landmarks.lua")
visit(-75,24723,damaged)
assert(not canUseShelf and stamps==2 and not values[damaged.."hellwork_position"])
proposal={x=249,y=24568}
visit(-75,24723,damaged)
assert(stamps==2 and values[damaged.."hellwork_position"]=="249,24568")
print("Beacon sites: streamed placement, 48px discovery, reload deduplication, isolated routes and solo-only platform writes passed.")
