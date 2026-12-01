-- World origin is derived from the dock's horizontal centre and bottom edge.
-- All points below are local pixels measured from the top left of the art.
local C={
    center=260,bottom=-26400,width=384,height=168,
    material="mods/noita_hideout/files/travel/cabin_materials.png",
    background="mods/noita_hideout/files/travel/cabin_background.png",revision="3",
    infirmary={x=173,y=51},terminal={x=224,y=143},gate={x=91,y=129},
}
C.left=C.center-math.floor(C.width/2)
C.top=C.bottom-C.height
C.deep=ModIsEnabled and ModIsEnabled("deep_end")
if C.deep then
    C.revision="3d"
    C.berths={-1536,-1024,-2048,-2560,-3072,-4096,-768}
    function C.selectBerth(index)
        if not C.berths[index] then return end
        C.index,C.bottom=index,C.berths[index]
        C.top=C.bottom-C.height
    end
    C.selectBerth(1)

    -- The travel controller owns the run/NG+/room-scoped choice. The storm
    -- and fire support scripts can run in separate Lua states.
    function C.followBerth()
        C.selectBerth(tonumber(GlobalsGetValue("nh_travel.deep_berth_live","1")))
    end
    function C.siteLoaded()
        return DoesWorldExistAt(C.left-12,C.top-12,C.left+C.width+11,C.bottom+11)
    end
    -- Identify the two decks, their shared open hatch and the cantilevered
    -- upper deck after EW streams terrain without our local entity/ledger.
    function C.hasHull()
        for _,p in ipairs({{80,60},{348,60},{121,144}}) do
            local x,y=C.left+p[1],C.top+p[2]
            local hit,_,floor=RaytracePlatforms(x,y-16,x,y+4)
            if not hit or not floor or math.abs(floor-y)>1 then return false end
        end
        return not RaytracePlatforms(C.left+214,C.top+48,C.left+214,C.top+118)
            and not RaytracePlatforms(C.left+348,C.top+111,C.left+348,C.top+155)
    end
    function C.siteEmpty(player)
        local l,t,r,b=C.left-12,C.top-12,C.left+C.width+11,C.bottom+11
        -- Both dimensions are smaller than a 512px biome cell. The corners
        -- cover every intersected cell, including at a biome boundary.
        for _,x in ipairs({l,r}) do
            for _,y in ipairs({t,b}) do
                if BiomeMapGetName(x,y)~="_EMPTY_" then return false end
            end
        end
        for y=t,b do
            if Raytrace(l,y,r,y) then return false end
        end
        local mx,my=(l+r)/2,(t+b)/2
        local radius=math.sqrt((r-l)^2+(b-t)^2)/2+1
        for _,entity in ipairs(EntityGetInRadius(mx,my,radius) or {}) do
            local root=EntityGetRootEntity(entity)
            if root~=player then
                local x,y=EntityGetTransform(entity)
                if x>=l and x<=r and y>=t and y<=b then
                    -- Other EW visitors may be waiting in the infirmary.
                    local visitor=EntityHasTag(root,"ew_peer")
                    if not visitor or C.wouldEmbed(EntityGetTransform(root)) then return false end
                end
            end
        end
        return true
    end
end
function C.point(p) return C.left+p.x,C.top+p.y end
function C.overlaps(left,top,right,bottom,padding)
    local d=padding or 0
    return right>=C.left-d and left<=C.left+C.width+d and bottom>=C.top-d and top<=C.bottom+d
end
function C.inside(x,y)
    x,y=x-C.left,y-C.top
    if y>=60 and y<104 then return x>=201 and x<226 end
    if y>=20 and y<60 then return x>=math.max(5,49-y) and x<381 end
    return y>=104 and y<144 and x>=math.max(17,y-87) and x<253
end
-- Test the standing player's footprint before filling a breached wall.
function C.wouldEmbed(x,y)
    if not C.overlaps(x-4,y-13,x+4,y+5,0) then return false end
    for row=math.max(0,math.floor(y-C.top-13)),math.min(C.height-1,math.floor(y-C.top+5)) do
        local bow,stern
        if row<84 then
            bow,stern=math.max(0,42-row),383
        else
            bow,stern=math.max(13,row-91),255
        end
        local left=math.max(math.floor(x-4),C.left+bow)
        local right=math.min(math.floor(x+4),C.left+stern)
        if left<=right and (not C.inside(left,C.top+row) or not C.inside(right,C.top+row)) then return true end
    end
    return false
end
return C
