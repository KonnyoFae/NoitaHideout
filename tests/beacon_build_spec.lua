local B=dofile("mods/noita_hideout/files/terminals/beacon_build.lua")
local terminal=dofile("mods/noita_hideout/files/terminals/station.lua")
local site={key="portalroom"}
local terrain,extra,streamed,stamp
local objects,masts={},{}
local mastSprite={offset_y=240}
local mastLight={offset_y=-119}
local refreshes,allowMast=0,true
function DoesWorldExistAt() return streamed end
local function ray(x,y,tx,ty,withLiquid)
    local steps=math.max(math.abs(tx-x),math.abs(ty-y),1)
    for i=0,steps do
        local sx,sy=math.floor(x+(tx-x)*i/steps),math.floor(y+(ty-y)*i/steps)
        local floor=terrain(sx)
        local cell=extra(sx,sy)
        if (floor and sy>=floor) or cell=="wall" or withLiquid and cell=="liquid" then return true,sx,sy end
    end
    return false
end
function RaytracePlatforms(...) return ray(...) end
function RaytraceSurfacesAndLiquiform(x,y,tx,ty) return ray(x,y,tx,ty,true) end
function EntityGetInRadius() return objects end
function EntityGetRootEntity(id) return id.parent or id end
function EntityGetFirstHitboxCenter(id) return id.x,id.y end
function EntityGetFirstComponentIncludingDisabled(id,kind)
    if type(id)=="string" and kind=="LightComponent" then return mastLight end
    if type(id)=="string" and kind=="SpriteComponent" then return mastSprite end
    return id[kind]
end
function EntityHasTag(id,tag) return id[tag] end
function EntityAddTag(id,tag) id[tag]=true end
function ComponentSetValue2(c,key,value) c[key]=value end
function ComponentGetValue2(c,key) return c[key] end
function EntityRefreshSprite() refreshes=refreshes+1 end
function EntityGetTransform() return 19,22 end
function EntityGetAllChildren() return {unpack(masts)} end
function EntityLoad(path,x,y)
    assert(x==19 and y==22)
    return allowMast and path or 0
end
function EntityAddChild(id,mast) masts[#masts+1]=mast end
function EntityKill(mast)
    for i,child in ipairs(masts) do
        if child==mast then table.remove(masts,i); return end
    end
    error("unexpected entity removal")
end
function LoadPixelScene(mask,_,x,y,background,skipBiome,skipEdges)
    assert(not stamp and background=="" and skipBiome and skipEdges)
    assert(mask=="mods/noita_hideout/files/terminals/beacon_platform.png")
    stamp={x=x,y=y}
end
local function empty() end
extra,streamed=empty,true
terrain=function(x) if x>=227 and x<=281 then return 249 end end
local plan=assert(B.plan(site,0,0))
assert(plan.x==252 and plan.y==242 and not plan.platform)
assert(B.naturalReady(site,plan))
extra=function(x,y) if x==255 and y==212 then return "wall" end end
assert(B.plan(site,0,0),"overhead terrain above the indoor cabinet is allowed")
extra=function(x,y) if x==255 and y==220 then return "wall" end end
assert(not B.plan(site,0,0),"the full-height centered portal-room cabinet needs headroom")
assert(not B.naturalReady(site,plan),"an approved site can become obstructed before commissioning")
extra=empty
objects={{x=253,y=241,TeleportComponent=true}}
assert(not B.plan(site,0,0),"preserve other mods' existing portals at potential stations")
objects={{x=253,y=241,item_pickup=true,parent=76}}
assert(B.plan(site,0,0),"a visitor can hold an item while the decorative mast is installed")
objects={}
terrain=function(x) if x>=212 and x<=286 then return 371 end end
plan=assert(B.plan(site,0,0))
assert(plan.x==236 and plan.y==364 and not plan.platform,"the altered six-door room has a clear lower landing")
objects={{x=236,y=357,TeleportComponent=true}}
assert(not B.plan(site,0,0),"the alternate landing must also preserve existing doors")
objects={}
local station={SpriteComponent={},nh_terminal_v2=true,nh_comms_tower_fitted=true,nh_shop_tower_v4=true}
masts={"saved half-buried shop mast","extra old mast"}
allowMast=false
assert(not terminal.fitWaypoint(station,false) and #masts==2 and not station.nh_grounded_tower_v5 and refreshes==0)
allowMast=true
terrain=function(x) return x<0 and 26 or 31 end
assert(terminal.fitWaypoint(station,false) and terminal.fitWaypoint(station,false) and #masts==1 and masts[1]:match("beacon_low.xml$"))
local console=station.SpriteComponent
assert(station.nh_grounded_tower_v5 and refreshes==2 and console.has_special_scale)
assert(mastSprite.offset_y==236 and mastLight.offset_y==-117,
    "move the complete 256px sprite and its signal together to the measured surface")
assert(22+math.floor((255-mastSprite.offset_y)*0.5)==31,"the last painted row sits on the measured surface")
assert(console.offset_x==12 and console.offset_y==42 and console.special_scale_x==0.3125 and console.special_scale_y==0.3125)
site.key="lakeisland"; masts={}
local ax,ay=-13677,93
terrain=function() return 208 end
plan=assert(B.plan(site,ax,ay))
assert(plan.x==-13480 and plan.y==201 and terminal.fitWaypoint({SpriteComponent={},nh_terminal_v2=true},true) and masts[1]:match("beacon_tall.xml$"))
local shore={SpriteComponent={},nh_terminal_v2=true,nh_waypoint_tower_v2=true}
masts={"saved half-buried shore mast"}
local shoreMast=assert(terminal.fitWaypoint(shore,true))
assert(shoreMast~="saved half-buried shore mast" and terminal.fitWaypoint(shore,true)==shoreMast and #masts==1)
streamed=false; assert(not B.plan(site,ax,ay)); streamed=true
local originalX=plan.x
extra=function(x,y) if x==originalX-10 and y==208-127 then return "wall" end end
assert(not B.naturalReady(site,plan) and assert(B.plan(site,ax,ay)).x~=originalX,"the island moves the tower clear of an overhang at the tip")
for _,key in ipairs({"snowcliff","pyramid"}) do
    assert(not B.naturalReady({key=key},plan),"the same antenna clearance applies at "..key)
end
extra=empty
terrain=function(x) return 208+math.floor((x-originalX)/4) end
assert(B.naturalReady({key="snowcliff"},plan) and not B.naturalReady({key="skywork"},plan),
    "a walkable open snow slope supports a tower even when it is too steep for a shop landing")
site.key="skywork"
terrain=function() return 154 end
plan=assert(B.plan(site,0,0))
assert(plan.x<=41-104 and plan.y==147 and not plan.platform)
local floor=plan.y+7
local towerX=plan.x
terrain=function(x) return x<towerX-16 and floor+4 or floor end
assert(B.towerFloor(towerX,floor)==floor and not B.naturalReady(site,plan),"avoid leaving one end of the plate in the air")
terrain=function(x) return x<=towerX+5 and x~=towerX and floor-3 or floor end
assert(B.towerFloor(towerX,floor)==floor-3 and B.naturalReady(site,plan),"seat the plate on its own ground level")
extra=function(x,y) if x==towerX-10 and y==floor-130 then return "wall" end end
assert(not B.naturalReady(site,plan),"test the tip at its raised position on sloping ground")
extra=empty
terrain=function() return floor end
local worldLoaded=DoesWorldExistAt
DoesWorldExistAt=function(_,top) return top>floor-127 end
assert(not B.naturalReady(site,plan),"defer the shop grant until the antenna's chunk is loaded")
DoesWorldExistAt=worldLoaded
extra=function(x,y) if x==plan.x-10 and y==floor-127 then return "wall" end end
assert(not B.naturalReady(site,plan),"the full-size antenna reaches 128px above the shop ledge")
extra=function(x,y) if x==plan.x-17 and y==floor-108 then return "wall" end end
assert(not B.naturalReady(site,plan),"preserve the exposed side of the shop tower cabinet")
extra=function(x,y) if x==plan.x-22 and y==floor-59 then return "wall" end end
assert(not B.naturalReady(site,plan),"protect the wide lower half of the unburied tower")
extra=function(x,y) if x==plan.x+10 and y==floor-55 then return "wall" end end
assert(B.naturalReady(site,plan),"unrelated overhead above the operating console is allowed")
extra=function(x,y) if x<35 and y==floor-124 then return "wall" end end
assert(assert(B.plan(site,0,0,false)).x>=215+104,"a blocked antenna moves new stations to the reachable clear side")
extra=empty
objects={{x=plan.x-10,y=floor-126,InteractableComponent=true}}
assert(not B.naturalReady(site,plan),"an object that appeared at the antenna invalidates a delayed grant")
objects={{x=plan.x+12,y=floor-62,InteractableComponent=true}}
assert(B.naturalReady(site,plan),"a high object beside the antenna may stay")
objects={}
extra=function(x,y) if x<35 and y>=145 then return "liquid" end end
plan=assert(B.plan(site,0,0)); assert(plan.x>=215+104,"try the dry side")
extra=empty
terrain=function(x) if x>=35 and x<=220 or x< -86 or x>355 then return 154 end end
assert(not B.plan(site,0,0),"a large void separates either side from the real shop")

-- A broad level shoulder on one side and a six-pixel recess under the other.
-- The unobstructed native candidate fails the full-width standing tolerance.
site.key="hellwork"
terrain=function(x)
    if x>=35 and x<=220 or x<35 and x>=-48 then return 154 end
    if x< -48 and x>=-90 then return x>=-64 and 154 or 160 end
end
assert(not B.plan(site,0,0,false),"both sides lack a full native landing surface")
plan=assert(B.plan(site,0,0))
assert(plan.platform and plan.x==-63 and plan.y==144 and not stamp)
assert(not B.platformReady(plan.x,plan.y))
extra=function(x,y) if x==plan.x-10 and y==plan.y+7-125 then return "wall" end end
assert(not B.placePlatform(plan) and not stamp,"recheck the antenna before committing any material")
extra=empty
objects={{x=plan.x,y=plan.y+4}}
assert(not B.placePlatform(plan) and not stamp,"recheck the occupied strip on construction")
objects={{x=plan.x-25,y=plan.y+8}}
assert(not B.placePlatform(plan) and not stamp,"the widened strip also avoids bodies underneath the left foot")
objects={{x=plan.x,y=plan.y-17,InteractableComponent=true}}
assert(not B.placePlatform(plan) and not stamp,"preserve an object that appeared above the approved pad")
objects={}
assert(B.placePlatform(plan) and stamp.x==plan.x-24 and stamp.y==plan.y+7)
extra=function(x,y)
    if x>=stamp.x and x<stamp.x+40 and y>=stamp.y and y<stamp.y+3 then return "wall" end
end
assert(B.platformReady(plan.x,plan.y) and not B.placePlatform(plan),"resume from an already stamped platform")
local material=extra
extra=function(x,y)
    if x==plan.x-17 and y==plan.y+7-109 then return "wall" end
    return material(x,y)
end
assert(not B.platformReady(plan.x,plan.y),"a deposited platform still needs clear space for the tower")
extra=function(x,y)
    if x~=stamp.x+5 and x>=stamp.x and x<stamp.x+40 and y>=stamp.y and y<stamp.y+3 then return "wall" end
end
assert(not B.platformReady(plan.x,plan.y),"a partially destroyed strip cannot be claimed as ready")
extra=function(x,y)
    if x>=plan.x-16 and x<=plan.x+15 and y>=stamp.y and y<stamp.y+3 then return "wall" end
end
terrain=function(x) return x<plan.x-16 and stamp.y+2 or stamp.y+6 end
assert(B.platformReady(plan.x,plan.y),"a pending 32px strip with supporting rock under its left edge can be adopted")
terrain=function() return stamp.y+9 end
assert(not B.platformReady(plan.x,plan.y),"do not adopt or widen an old narrow strip over a drop")
extra=empty
terrain=function() return 180 end
assert(not B.placePlatform(plan),"a mined-out footing must not create a floating island")
print("Beacon building: landings, shop paths, one-time flooring and saved tower art upgrades passed.")
