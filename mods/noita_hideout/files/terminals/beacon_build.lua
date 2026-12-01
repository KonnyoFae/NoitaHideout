-- Anchor coordinates belong to the vanilla scene. All plans and saved positions
-- use the terminal entity's origin, seven pixels above the standing surface.
local B={}
local root="mods/noita_hideout/files/terminals/"
local indoorClearance,consoleClearance=32,24
local padLeft,padRight=-24,15
-- Bounding widths of the full comms_tower.png at 0.5 scale,
-- relative to the station's origin. Heights are measured from the floor.
local tower={
    {left=-11,right=-8,height=128}, -- tip and antenna
    {left=-13,right=1,height=120},  -- dish
    {left=-18,right=4,height=110},  -- upper tower
    {left=-21,right=6,height=69},   -- shoulder
    {left=-23,right=7,height=64},   -- lower tower
    {left=-24,right=7,height=2},    -- bottom plate
}
local function floorAt(x,top,bottom)
    local hit,_,y=RaytracePlatforms(x,top,x,bottom)
    if hit then return math.floor(y+0.5) end
end

function B.towerFloor(x,floor)
    -- Read just inside both ends and at the centre of the 32px bottom plate.
    local a=floorAt(x-22,floor-5,floor+5) or floor
    local b=floorAt(x-9,floor-5,floor+5) or floor
    local c=floorAt(x+5,floor-5,floor+5) or floor
    local lowest=math.max(a,b,c)
    return a+b+c-math.min(a,b,c)-lowest,lowest
end

local function openColumn(x,top,bottom)
    return not RaytraceSurfacesAndLiquiform(x,top,x,bottom)
end

local function towerHeight(left,right)
    for _,part in ipairs(tower) do
        if left<=part.right and right>=part.left then return part.height end
    end
    return 0
end

local function towerClear(x,floor,towerFloor)
    local plate=tower[#tower]
    if not DoesWorldExistAt(x+plate.left,towerFloor-tower[1].height,x+plate.right,towerFloor) then return false end
    for dx=plate.left,plate.right do
        -- Footing checks already cover the console and player-sized space.
        local checkedTop=floor-(dx< -16 and 22 or consoleClearance)
        local top=towerFloor-towerHeight(dx,dx)
        if top<checkedTop and not openColumn(x+dx,top,checkedTop) then return false end
    end
    return true
end

local function occupied(x,top,bottom,physical,towerFloor)
    local scanTop=towerFloor and math.min(top,towerFloor-tower[1].height) or top
    local center=(scanTop+bottom)/2
    for _,id in ipairs(EntityGetInRadius(x,center,(bottom-scanTop)/2+45) or {}) do
        -- A decorative mast may overlap a visiting player. Avoid obscuring
        -- items and vanilla mechanisms; a solid strip must also avoid bodies.
        if EntityGetRootEntity(id)==id and (physical or EntityHasTag(id,"item_pickup") or EntityHasTag(id,"card_action")
            or EntityGetFirstComponentIncludingDisabled(id,"TeleportComponent")
            or EntityGetFirstComponentIncludingDisabled(id,"InteractableComponent")
            or EntityGetFirstComponentIncludingDisabled(id,"MaterialAreaCheckerComponent")) then
            local ex,ey=EntityGetFirstHitboxCenter(id)
            if ex then
                local width,height=4,5
                local box=EntityGetFirstComponentIncludingDisabled(id,"HitboxComponent")
                if box then
                    width=math.max(width,(ComponentGetValue2(box,"aabb_max_x")-ComponentGetValue2(box,"aabb_min_x"))/2)
                    height=math.max(height,(ComponentGetValue2(box,"aabb_max_y")-ComponentGetValue2(box,"aabb_min_y"))/2)
                end
                local left=physical and padLeft or -16
                if ex+width>=x+left and ex-width<=x+15 and ey+height>=top and ey-height<=bottom then return true end
                if towerFloor and ey-height<=towerFloor then
                    local h=towerHeight(ex-width-x,ex+width-x)
                    if h>0 and ey+height>=towerFloor-h then return true end
                end
            end
        end
    end
    return false
end

local function naturalFooting(x,floor,outdoor,slope)
    local height=outdoor and consoleClearance or indoorClearance
    if not DoesWorldExistAt(x-24,floor-height,x+24,floor+(slope and 12 or 6)) then return false end
    -- Check the tower, the visitor's standing space and the gate approach.
    for dx=-24,24 do
        -- The east cliff and the pyramid approach are open slopes. Keep the
        -- central standing area level enough while allowing the ground to fall away at its edges.
        local tolerance=slope and math.abs(dx)>12 and 10 or 4
        local y=floorAt(x+dx,floor-tolerance-1,floor+tolerance+1)
        if not y or math.abs(y-floor)>tolerance then return false end
        local clearHeight=math.abs(dx)<=16 and height or 22
        if not openColumn(x+dx,floor-clearHeight,y-1) then return false end
    end
    local towerFloor
    if outdoor then
        local lowest
        towerFloor,lowest=B.towerFloor(x,floor)
        if lowest-towerFloor>(slope and 4 or 2) or not towerClear(x,floor,towerFloor) then return false end
    end
    return not occupied(x,floor-height,floor,false,towerFloor)
end

local function fixedSite(x,expectedFloor,tolerance,outdoor)
    local height=outdoor and consoleClearance or indoorClearance
    if not DoesWorldExistAt(x-24,expectedFloor-height-tolerance,x+24,expectedFloor+tolerance+6) then return end
    local floor=floorAt(x,expectedFloor-tolerance,expectedFloor+tolerance)
    if floor and naturalFooting(x,floor,outdoor) then return {x=x,y=floor-7} end
end

function B.naturalReady(site,plan)
    local slope=site.key=="snowcliff" or site.key=="pyramid"
    return not plan.platform and naturalFooting(plan.x,plan.y+7,site.key~="portalroom",slope)
end

-- The 40x3 strip supports the tower plate and the console. Only bridge
-- shallow notches and write into empty cells; the mask never carves terrain.
local function platformSite(x,floor)
    if not DoesWorldExistAt(x+padLeft,floor-consoleClearance-2,x+padRight,floor+15) then return false end
    for y=floor,floor+2 do
        if RaytraceSurfacesAndLiquiform(x+padLeft,y,x+padRight,y) then return false end
    end
    local bearings=0
    for dx=padLeft,padRight do
        local sx=x+dx
        local base=floorAt(sx,floor+2,floor+14)
        if not base or not openColumn(sx,floor-consoleClearance,base-1) then return false end
        if base<=floor+4 then bearings=bearings+1 end
    end
    return bearings>=13 and towerClear(x,floor,floor)
end

function B.platformReady(x,y)
    local floor=y+7
    if not DoesWorldExistAt(x+padLeft,floor-consoleClearance,x+padRight,floor+3) then return false end
    for dx=padLeft,padRight do
        local actual=floorAt(x+dx,floor-3,floor+3)
        -- A previous 32px strip can use nearby rock under its left edge.
        local tolerance=dx< -16 and 2 or 1
        if not actual or math.abs(actual-floor)>tolerance or not openColumn(x+dx,floor-consoleClearance,actual-1) then return false end
    end
    local towerFloor=B.towerFloor(x,floor)
    return towerClear(x,floor,towerFloor) and not occupied(x,floor-consoleClearance,floor,false,towerFloor)
end

function B.placePlatform(plan)
    if not plan.platform then return false end
    local x,floor=plan.x,plan.y+7
    if not platformSite(x,floor) or occupied(x,floor-consoleClearance,floor,false,floor) or occupied(x,floor,floor+2,true) then return false end
    -- The caller coordinates a single write and verifies the surface later.
    LoadPixelScene(root.."beacon_platform.png","",x+padLeft,floor,"",true,true)
    return true
end

local function shortPlatform(x,floor)
    local highest=floor
    for dx=padLeft,padRight,2 do
        local y=floorAt(x+dx,floor-12,floor+14)
        if not y then return end
        highest=math.min(highest,y)
    end
    local top=highest-3
    if platformSite(x,top) and not occupied(x,top-consoleClearance,top,false,top) and not occupied(x,top,top+2,true) then
        return {x=x,y=top-7,platform=true}
    end
end

local function verticalSpace(x,top,bottom)
    for _,dx in ipairs({-4,4}) do
        if not openColumn(x+dx,top-16,bottom) then return false end
    end
    return true
end

local function horizontalSpace(x1,x2,feet)
    for dy=-16,0,2 do
        if RaytraceSurfacesAndLiquiform(x1,feet+dy,x2,feet+dy) then return false end
    end
    return true
end

-- Ordinary levitation can cross a short break between shelves. Check a
-- reversible, player-sized path, with a real landing at each end of every hop.
local function canHop(a,b)
    if math.abs(a.y-b.y)>136 then return false end
    local top,bottom=math.min(a.y,b.y)-6,math.max(a.y,b.y)-6
    if verticalSpace(a.x,top,a.y-5) and verticalSpace(b.x,top,b.y-5)
        and horizontalSpace(a.x,b.x,top) then return true end
    -- The vanilla ceiling overhangs the stock. A player can step beyond its
    -- lip, rise alongside the island and turn back onto its upper shoulder.
    for _,edge in ipairs({math.min(a.x,b.x)-20,math.max(a.x,b.x)+20}) do
        if verticalSpace(edge,top,bottom) and horizontalSpace(a.x,edge,a.y-6)
            and horizontalSpace(b.x,edge,b.y-6) then return true end
    end
    return false
end

local function shop(ax,ay,allowShelf)
    local rackY=ay+154
    local left,step,reach=ax-183,8,96
    local columns,candidates={},{}
    -- The same shop can open onto a ledge level with the stock, a lower
    -- terrace or an upper corridor. A path can wrap round either shoulder.
    for x=left,ax+439,step do
        local offsetX=x-ax
        local column={}
        columns[x]=column
        if DoesWorldExistAt(x-4,rackY-214,x+4,rackY+196) then
            local last
            for offset=-192,176,16 do
                local floor=floorAt(x,rackY+offset,rackY+offset+16)
                if floor and floor~=last and openColumn(x,floor-21,floor-2) then
                    local node={x=x,y=floor}
                    column[#column+1]=node
                    local dy=floor-7-(ay+148)
                    local outside=math.max(41-offsetX,offsetX-215,0)
                    if (offsetX<=96 or offsetX>=160) and outside*outside+dy*dy>=100*100 then
                        node.score=math.abs(outside-104)+math.abs(floor-rackY)
                        candidates[#candidates+1]=node
                    end
                    last=floor
                end
            end
        end
    end
    -- Prefer a lateral approach. Only explore connections if there is an
    -- actual buildable destination. Resume the same search for later choices.
    local queue={{x=ax+41,y=rackY},{x=ax+215,y=rackY}}
    local head=1
    local function reachable(target)
        while not target.reached and head<=#queue do
            local from=queue[head]
            head=head+1
            local first=left+step*math.ceil((from.x-reach-left)/step)
            for x=first,from.x+reach,step do
                local column=columns[x]
                if column then
                    for i=#column,1,-1 do
                        local node=column[i]
                        if canHop(from,node) then
                            node.reached=true
                            queue[#queue+1]=node
                            column[i]=column[#column]
                            column[#column]=nil
                        end
                    end
                end
            end
        end
        return target.reached
    end
    table.sort(candidates,function(a,b)
        if a.score~=b.score then return a.score<b.score end
        if a.x~=b.x then return a.x<b.x end
        return a.y<b.y
    end)
    for _,p in ipairs(candidates) do
        if (p.reached or head<=#queue) and naturalFooting(p.x,p.y,true) and reachable(p) then
            return {x=p.x,y=p.y-7}
        end
    end
    if allowShelf then
        for _,p in ipairs(candidates) do
            if p.reached or head<=#queue then
                local plan=shortPlatform(p.x,p.y)
                if plan and reachable(p) then return plan end
            end
        end
    end
end

function B.plan(site,ax,ay,allowShelf)
    if site.key=="portalroom" then
        -- Deep End puts decoration on the middle landing. The left side of
        -- its lower landing clears both banks of doors and the arrival point.
        return fixedSite(ax+252,ay+249,4,false) or fixedSite(ax+236,ay+371,5,false)
    end
    if site.key=="lakeisland" then
        for _,dx in ipairs({0,-8,8,-16,16,-24,24}) do
            local plan=fixedSite(ax+197+dx,ay+115,14,true)
            if plan then return plan end
        end
        return
    end
    if site.key~="skywork" and site.key~="hellwork" then return end
    return shop(ax,ay,allowShelf~=false)
end

return B
