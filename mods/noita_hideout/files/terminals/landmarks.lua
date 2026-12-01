local L={}
local root="mods/noita_hideout/files/terminals/"
local fixed=dofile(root.."station.lua")
local beacons=dofile(root.."beacons.lua")
local build=dofile(root.."beacon_build.lua")
-- Vanilla's bridge cell ends at -9728. The pyramid entrance's west face
-- meets the surface near 8704. Probe away from each structure, onto land.
local sites={
    {key="snowcliff",name={"冻结避难所东崖","Frozen Vault · East Cliff"},x=-9700,step=12,tall=true,
        biome="$biome_vault_frozen",bx=-9970,by=768},
    {key="pyramid",name={"金字塔西麓","Pyramid · West Foot"},x=8660,step=-12,tall=true,
        biome="$biome_pyramid",bx=9984,by=-640},
}
local catalog={}
for _,s in ipairs(sites) do catalog[#catalog+1]=s end
for _,s in ipairs(beacons.sites) do catalog[#catalog+1]=s end
local function nearbySite(x,y,margin)
    if y < -512-margin or y > 320+margin then return end
    local world=GetParallelWorldPosition(x,0)
    -- One biome-map cell spans 512 pixels. NG+ can change the map width.
    local offset=world==0 and 0 or world*BiomeMapGetSize()*512
    for _,s in ipairs(sites) do
        local dx=(x-offset-s.x)*(s.step>0 and 1 or -1)
        if dx>=-margin and dx<=16*math.abs(s.step)+margin then return s,world,offset end
    end
end

local function worldPrefix(prefix,world)
    -- Keep the main world's 0.42.5 placement and unlock keys.
    if world==0 then return prefix end
    return prefix.."world"..world.."."
end

local function position(prefix,s)
    local x,y=GlobalsGetValue(prefix..s.key.."_position",""):match("^(-?%d+),(-?%d+)$")
    return tonumber(x),tonumber(y)
end

local function probe(site,x,top,bottom)
    if not DoesWorldExistAt(x,top,x,bottom) then return end
    local hit,_,floor=RaytraceSurfaces(x,top,x,bottom)
    if not hit or floor<top+32 or floor>bottom-10 or GameGetSkyVisibility(x,floor-20)<0.5 then return end
    local plan={x=x,y=math.floor(floor)-7}
    if build.naturalReady(site,plan) then return plan.y end
end

local function place(s,x,y)
    if not DoesWorldExistAt(x-18,y-32,x+18,y+16) then return end
    local tag="nh_landmark_"..s.key
    local id=(EntityGetInRadiusWithTag(x,y,4,tag) or {})[1]
    if not id then
        id=EntityLoad(root.."station.xml",x,y)
        if not id or id==0 then return end
        EntityRemoveTag(id,"nh_home_terminal")
        EntityAddTag(id,"nh_landmark_terminal")
        EntityAddTag(id,tag)
    end
    -- The station owns the route even if its decorative child needs a retry.
    if s.indoor then fixed.fitIndoor(id) else fixed.fitWaypoint(id,s.tall) end
    return id
end

local function updateSurface(px,py,prefix)
    local s,world,offset=nearbySite(px,py,320)
    if not s then return end
    prefix=worldPrefix(prefix,world)
    local x,y=position(prefix,s)
    if x then
        place(s,x,y)
        return
    end
    if BiomeMapGetName(offset+s.bx,s.by)~=s.biome then return end
    -- Probe a streamed column near the player. Sky and footing checks
    -- reject underground visits, trees, the bridge and the pyramid slope.
    local top=math.max(-512,math.floor(py)-180)
    local bottom=math.min(320,math.floor(py)+200)
    if bottom-top<42 then return end
    for i=0,16 do
        x=offset+s.x+i*s.step
        y=probe(s,x,top,bottom)
        if y then break end
    end
    if not y then return end
    if place(s,x,y) then GlobalsSetValue(prefix..s.key.."_position",("%d,%d"):format(x,y)) end
end

function L.reset() beacons.reset() end
function L.update(px,py,prefix,room,frame)
    updateSurface(px,py,prefix)
    local world=GetParallelWorldPosition(px,py)
    beacons.update(px,py,worldPrefix(prefix,world),room,world,frame,position,place)
end

function L.near(x,y)
    for _,id in ipairs(EntityGetInRadiusWithTag(x,y,48,"nh_landmark_terminal") or {}) do
        for _,s in ipairs(catalog) do
            if EntityHasTag(id,"nh_landmark_"..s.key) then
                local sx,sy=EntityGetTransform(id)
                return id,s,GetParallelWorldPosition(sx,sy)
            end
        end
    end
end

function L.unlock(prefix,s,world,id)
    local base=worldPrefix(prefix,world)
    -- A co-op visitor can see the actual station before local construction
    -- maintenance runs. Save its origin alongside the personal discovery.
    if not position(base,s) then
        local x,y=EntityGetTransform(id)
        GlobalsSetValue(base..s.key.."_position",("%d,%d"):format(x,y))
    end
    local key=base..s.key.."_unlocked"
    if GlobalsGetValue(key,"")=="1" then return false end
    if world~=0 then
        local worlds=GlobalsGetValue(prefix.."landmark_worlds","")
        local token=world..";"
        if not (";"..worlds):find(";"..token,1,true) then
            GlobalsSetValue(prefix.."landmark_worlds",worlds..token)
        end
    end
    GlobalsSetValue(key,"1")
    return true
end

function L.unlocked(prefix)
    local stops={}
    local function addWorld(world)
        local base=worldPrefix(prefix,world)
        for _,s in ipairs(catalog) do
            if GlobalsGetValue(base..s.key.."_unlocked","")=="1" then
                local x,y=position(base,s)
                if x then stops[#stops+1]={kind="landmark",world=world,x=x,y=y,name=s.name,beacon=not s.indoor} end
            end
        end
    end
    addWorld(0)
    for world in GlobalsGetValue(prefix.."landmark_worlds",""):gmatch("(-?%d+);") do addWorld(tonumber(world)) end
    return stops
end
return L
