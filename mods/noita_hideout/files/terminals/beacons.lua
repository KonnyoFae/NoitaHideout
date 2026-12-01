local root="mods/noita_hideout/files/terminals/"
local anchors=dofile(root.."beacon_anchors.lua")
local build=dofile(root.."beacon_build.lua")
local coop=dofile(root.."beacon_ew.lua")
local B={sites={
    {key="lakeisland",name={"湖心岛东岸","Lake Island · East Shore"},tall=true},
    {key="portalroom",name={"六门传送室","Fast Travel Room"},indoor=true},
    {key="skywork",name={"天空伟大之作商店","The Work (Sky) · Spell Shop"}},
    {key="hellwork",name={"地狱伟大之作商店","The Work (Hell) · Spell Shop"}},
}}

local nextProbe={}
function B.reset()
    nextProbe={}
end

local function coords(x,y) return ("%d,%d"):format(x,y) end
local function near(px,py,x,y) return math.abs(px-x)<=448 and math.abs(py-y)<=448 end

local function record(site,key,x,y,place)
    if place(site,x,y) then
        GlobalsSetValue(key.."_position",coords(x,y))
        nextProbe[key]=nil
    end
end

local function commission(site,anchor,key,room,world,frame,place,allowShelf)
    local mode,plan
    if room then mode,plan=coop.request(room,world,site.key) end
    if not plan then
        local due=nextProbe[key]
        if due and frame<due and frame>=due-90 then return end
        nextProbe[key]=frame+90
        plan=build.plan(site,anchor.x,anchor.y,allowShelf)
        if room and plan then mode,plan=coop.request(room,world,site.key,plan) end
    end
    if not plan or (room and not mode) then return end
    if not DoesWorldExistAt(plan.x-24,plan.y-48,plan.x+24,plan.y+20) then
        if mode=="build" then coop.release(room,world,site.key,plan) end
        return
    end
    if plan.platform and not build.platformReady(plan.x,plan.y) then
        if allowShelf and build.placePlatform(plan) then
            GlobalsSetValue(key.."_shelf",coords(plan.x,plan.y))
        end
        return
    end
    if mode=="build" then
        if not build.naturalReady(site,plan) then
            coop.release(room,world,site.key,plan)
            return
        end
        coop.complete(room,world,site.key,plan)
        return
    end
    record(site,key,plan.x,plan.y,place)
end

function B.update(px,py,base,room,world,frame,position,place)
    local nearby
    for _,site in ipairs(B.sites) do
        local x,y=position(base,site)
        if x then
            if near(px,py,x,y) then place(site,x,y) end
        else
            local key=base..site.key
            -- A solo strip is written once. If it is lost before verification,
            -- a later visit may adopt another natural landing at the same shop.
            -- EW only shares natural landings; solid pixel writes can be local.
            local shelf=not room and GlobalsGetValue(key.."_shelf","") or ""
            local sx,sy=shelf:match("^(-?%d+),(-?%d+)$")
            sx,sy=tonumber(sx),tonumber(sy)
            if sx and near(px,py,sx,sy) and build.platformReady(sx,sy) then
                record(site,key,sx,sy,place)
            else
                nearby=nearby or anchors.nearby(px,py)
                for _,anchor in ipairs(nearby) do
                    if anchor.key==site.key then
                        commission(site,anchor,key,room,world,frame,place,not room and not sx)
                        break
                    end
                end
            end
        end
    end
end

return B
