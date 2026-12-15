local root="mods/noita_hideout/files/travel/"
local cabin=dofile(root.."cabin.lua")
local coopCabin=dofile(root.."ew_cabin.lua")
local routes=dofile(root.."routes.lua")
local landmarks=dofile("mods/noita_hideout/files/terminals/landmarks.lua")
local access=dofile("mods/noita_hideout/files/terminals/access.lua")
local N={}
local prefix,cycle,checkedFrame="nh_travel.",nil,nil
local adapter,room,owner,shipKey
local repairRound,repairedRound="",""
local function read(key) return GlobalsGetValue(prefix..key,"") end
local function write(key,value) GlobalsSetValue(prefix..key,value) end
local function say(key) GamePrint(GameTextGetTranslatedOrNot("$nh_travel_"..key)) end
local function near(x,y,tx,ty,r) return (x-tx)^2+(y-ty)^2<=r*r end
local function here(x,y,r,tag) return (EntityGetInRadiusWithTag(x,y,r,tag) or {})[1] end
local function coords(x,y) return ("%d,%d"):format(math.floor(x),math.floor(y)) end
local terminalX,terminalY=cabin.point(cabin.terminal)
local infirmaryX,infirmaryY=cabin.point(cabin.infirmary)
local berthKnown,berthSettled,probeStart,checkedSite
-- Coordinates and steel masks of previously shipped cabins.
local formerCabins={
    ["1"]={left=164,top=-26480,w=192,h=80,consoleX=264,consoleY=-26413,gate="318,-26424",mask="prototype_clear.png"},
    ["2"]={left=10,top=-26756,w=500,h=356,consoleX=192,consoleY=-26549,gate="309,-26560",mask="three_deck_clear.png"},
}
if cabin.deep then
    formerCabins["3"]={left=68,top=-26568,w=384,h=168,gate="159,-26439"}
end
local function outbound(kind) return kind=="home" or kind=="mountain" or kind=="landmark" end
local function moveGateFrom(source)
    local gate,kind,rest=read("gate"):match("^([^,]+,[^,]+),(%a+),(.+)$")
    if gate==source and outbound(kind) then write("gate",coords(cabin.point(cabin.gate))..","..kind..","..rest) end
end
local function selectBerth(index)
    local previous=coords(cabin.point(cabin.gate))
    cabin.selectBerth(index)
    terminalX,terminalY=cabin.point(cabin.terminal)
    infirmaryX,infirmaryY=cabin.point(cabin.infirmary)
    GlobalsSetValue("nh_travel.deep_berth_live",tostring(cabin.index))
    moveGateFrom(previous)
    probeStart,checkedSite=nil,nil
end
local function hostBerth()
    local key,n,settled,start=GlobalsGetValue("nh_ew.ship_berth",""):match("^([^|]+)|(%d+)|([01])|(%d+)$")
    if key==shipKey then
        n,start=tonumber(n),tonumber(start)
        return cabin.berths[n] and n,settled=="1",cabin.berths[start] and start
    end
end
local function localBerth(n)
    local prev=read("ew_berth_index")
    if prev~="" and prev~=tostring(n) then
        if read("built")==cabin.revision then write("built","") end
        write("ew_stamped","")
    end
    write("ew_berth_index",tostring(n))
    write("deep_berth_bottom",tostring(cabin.bottom))
end
local formerBuilt,formerPlacing
local function inBounds(c,x,y)
    return c and x>=c.left and x<c.left+c.w and y>=c.top and y<c.top+c.h
end
local function inFormerCabin(x,y)
    return inBounds(formerBuilt,x,y) or inBounds(formerPlacing,x,y)
end
local menu,held,startHold,latched,hint,lastMountain,lastLandmark
local returnKeys={["10"]="G",["11"]="H",["13"]="J"}
local function returnKey()
    local key=tostring(ModSettingGet("noita_hideout.return_key") or "11")
    if not returnKeys[key] then key="11" end
    return tonumber(key),returnKeys[key]
end
local function syncCycle(frame)
    if frame and frame==checkedFrame then return end
    checkedFrame=frame
    local world,issuer
    if adapter and adapter.enabled() then
        if adapter.ready() then world,issuer=adapter.world(),adapter.issuer() end
        if not world or not issuer then
            cycle,room,owner,shipKey=nil,nil,nil,nil
            menu,held,startHold,latched,hint,lastMountain,lastLandmark=nil,nil,nil,false,nil,nil,nil
            return
        end
    end
    local ng=tonumber(SessionNumbersGetValue and SessionNumbersGetValue("NEW_GAME_PLUS_COUNT")) or 0
    if cycle==ng and room==world and owner==issuer then return end
    if cycle~=nil and room==world and owner==issuer then
        write("trip","")
        write("gate","")
        write("exit","")
    end
    cycle,room,owner=ng,world,issuer
    landmarks.reset()
    menu,held,startHold,latched,hint,lastMountain,lastLandmark=nil,nil,nil,false,nil,nil,nil
    access.invalidateAccess()
    if world then
        prefix="nh_travel.ew."..world.."."..issuer..".ng"..ng.."."
        shipKey=world.."."..ng.."."..cabin.revision
    else
        prefix=ng==0 and "nh_travel." or ("nh_travel.ng"..ng..".")
        shipKey=nil
    end
    repairRound,repairedRound=read("repair_round"),read("repaired_round")
    if cabin.deep then
        local n,start
        if shipKey then n,berthSettled,start=hostBerth() else n=tonumber(read("deep_berth")) end
        berthKnown=n and cabin.berths[n]~=nil
        selectBerth(berthKnown and n or start or 1)
        if shipKey and berthKnown then localBerth(n) end
    elseif read("built")=="3d" or read("placing"):match("^3d,") then
        local bottom=tonumber(read("deep_berth_bottom"))
        if bottom then
            local top=bottom-cabin.height
            formerCabins["3d"]={left=cabin.left,top=top,w=cabin.width,h=cabin.height,
                gate=coords(cabin.left+cabin.gate.x,top+cabin.gate.y)}
        end
    end
    if shipKey then
        local layout=read("ew_layout")
        if (cabin.deep and layout~=cabin.revision) or (not cabin.deep and layout=="3d") then
            write("ew_stamped","")
            write("ew_layout",cabin.revision)
        end
    end
    formerBuilt=formerCabins[read("built")]
    formerPlacing=formerCabins[read("placing"):match("^([^,]+),")]
    for _,c in pairs(formerCabins) do
        moveGateFrom(c.gate)
    end
    return true
end
function N.setMultiplayer(value) adapter=value end
function N.reset() cycle=nil; checkedFrame=nil; syncCycle() end
function N.scheduleRepair(round)
    syncCycle()
    if cycle==nil then return end
    if shipKey then coopCabin.schedule(shipKey,round); return end
    local stamp=tostring(round)
    if stamp~=repairRound then
        repairRound=stamp
        write("repair_round",stamp)
    end
end
function N.inCabin(player,x,y)
    if cycle==nil or (adapter and adapter.enabled() and (not adapter.ready() or room~=adapter.world())) then return false end
    if not x then x,y=EntityGetTransform(player) end
    return cabin.inside(x,y) and read("built")==cabin.revision
end

function N.landmarkName(player,x,y)
    if not x then x,y=EntityGetTransform(player) end
    local id,site=landmarks.near(x,y)
    if id then return site.name end
end

local function register(id)
    local x,y=EntityGetTransform(id)
    local pos=coords(x,y)..";"
    local routes=read("stations")
    if not (";"..routes):find(";"..pos,1,true) then
        write("stations",routes..pos)
        say("unlocked")
    end
end

-- Check the head, shoulders and feet on both sides of a standing player.
-- Probes from a low air point first (avoiding indoor ceilings) before trying `y - up`
-- (catching uphill terrain slopes).
local function probeFloorAt(x,y,up,down,checkFn)
    local sx,sy=checkFn(x,y-4,y+down)
    if sx then return sx,sy end
    if up>4 then
        sx,sy=checkFn(x,y-up,y+down)
        if sx then return sx,sy end
    end
end

local function strictFloorCheck(x,startY,endY)
    local hit,_,floor=RaytracePlatforms(x,startY,x,endY)
    if not hit or not floor then return end
    for side=-4,4,2 do
        if RaytraceSurfacesAndLiquiform(x+side,floor-20,x+side,floor-1)
            or not RaytracePlatforms(x+side,floor-1,x+side,floor+4) then return end
    end
    return x,floor-6
end

-- Tolerates natural terrain slopes (+/-4px across shoulder width) and shallow <=4px
-- surface liquids/powders (storm rain, blood, snow) while strictly rejecting solid walls
-- and deep liquid pools.
local function relaxedFloorCheck(x,startY,endY)
    local hit,_,floor=RaytracePlatforms(x,startY,x,endY)
    if not hit or not floor then return end
    local solidRay=RaytraceSurfaces or RaytraceSurfacesAndLiquiform
    local minFloor=floor
    local floors={}
    for side=-4,4,2 do
        local sHit,_,fSide=RaytracePlatforms(x+side,floor-4,x+side,floor+5)
        if not sHit or not fSide or math.abs(fSide-floor)>4 then return end
        floors[side]=fSide
        if fSide<minFloor then minFloor=fSide end
    end
    for side=-4,4,2 do
        local fSide=floors[side]
        if solidRay(x+side,minFloor-18,x+side,fSide-1) then return end
        if RaytraceSurfacesAndLiquiform(x+side,minFloor-18,x+side,minFloor-5) then return end
    end
    return x,minFloor-6
end

local function landingAt(x,y,up,down,relaxed)
    local sx,sy=probeFloorAt(x,y,up,down,strictFloorCheck)
    if sx then return sx,sy end
    if relaxed then return probeFloorAt(x,y,up,down,relaxedFloorCheck) end
end

local function landing(x,y,relaxed)
    local offsets={0,10,-10,20,-20,32,-32}
    for _,dx in ipairs(offsets) do
        local sx,sy=landingAt(x+dx,y,8,48,false)
        if sx then return sx,sy end
    end
    if relaxed then
        for _,dx in ipairs(offsets) do
            local sx,sy=landingAt(x+dx,y,20,56,true)
            if sx then return sx,sy end
        end
    end
end

local function nearbyLanding(x,y,radius,relaxed)
    -- Steep slopes or broken ground may hide the only standable foothold
    -- between the seven ordinary samples, or slightly uphill from the console.
    for dx=0,radius do
        local sx,sy=landingAt(x+dx,y,32,64,false)
        if sx then return sx,sy end
        if dx>0 then
            sx,sy=landingAt(x-dx,y,32,64,false)
            if sx then return sx,sy end
        end
    end
    if relaxed then
        for dx=0,radius do
            local sx,sy=landingAt(x+dx,y,32,64,true)
            if sx then return sx,sy end
            if dx>0 then
                sx,sy=landingAt(x-dx,y,32,64,true)
                if sx then return sx,sy end
            end
        end
    end
end

-- Safe fallback strictly for placing a hovering return portal beside a living player
-- when surrounding terrain is steep, flooded, or tightly enclosed.
local function portalAnchorNear(x,y,side)
    local solidRay=RaytraceSurfaces or RaytraceSurfacesAndLiquiform
    for _,dx in ipairs({side*20,-side*20,side*12,-side*12,0}) do
        local cx=x+dx
        if DoesWorldExistAt(cx-8,y-14,cx+8,y+12)
            and not solidRay(cx-3,y-10,cx+3,y-2)
            and not solidRay(cx+3,y-10,cx-3,y-2) then
            local hit,_,floor=RaytracePlatforms(cx,y-4,cx,y+24)
            local gy=(hit and floor and not solidRay(cx,floor-12,cx,floor-2)) and (floor-6) or y
            return cx,gy
        end
    end
end

local function move(player,x,y)
    local motion=EntityGetFirstComponentIncludingDisabled(player,"CharacterDataComponent")
    if motion then ComponentSetValue2(motion,"mVelocity",0,0) end
    EntitySetTransform(player,x,y)
end
local function protect(player)
    if not (EntityGetAllChildren(player,"nh_transit_protection") or {})[1] then
        local x,y=EntityGetTransform(player)
        local e=EntityLoad(root.."transit_protection.xml",x,y)
        if e and e~=0 then
            if cabin.deep then
                -- The child expires after 32 frames. Keep its protection
                -- alive until the next update can replace that child.
                local effect=EntityGetFirstComponentIncludingDisabled(e,"GameEffectComponent")
                if effect then ComponentSetValue2(effect,"frames",36) end
            end
            EntityAddChild(player,e)
        end
    end
end

local function localConsole()
    local id=here(terminalX,terminalY,4,"nh_travel_console")
    if not id then id=EntityLoad(root.."console.xml",terminalX,terminalY) end
    return id and id~=0
end

local function ensureCabin(player,boarding)
    local verified=false
    if cabin.deep and not berthKnown then
        if not boarding or not cabin.siteLoaded() then return false end
        local frame=GameGetFrameNum()
        if not probeStart then probeStart=frame end
        if frame-probeStart<20 then return false end
        if shipKey then
            local mode,token=coopCabin.authority(shipKey)
            if mode~="build" then
                if mode=="wait" then coopCabin.ask(shipKey) end
                return false
            end
            if checkedSite~=token then
                if not cabin.siteEmpty(player) then return false,"occupied" end
                checkedSite=token
            end
            coopCabin.claim(shipKey,cabin.index)
            return false
        end
        if not cabin.siteEmpty(player) then return false,"occupied" end
        verified=true
        berthKnown=true
        write("deep_berth",tostring(cabin.index))
        write("deep_berth_bottom",tostring(cabin.bottom))
    end
    if shipKey then
        local ready,failure=coopCabin.ensure(shipKey,cabin,player,read,write,function(p,x,y) protect(p); move(p,x,y) end,localConsole,berthSettled)
        if ready then formerBuilt,formerPlacing=nil,nil end
        return ready,failure
    end
    local built=read("built")
    local restoring=built~=cabin.revision or repairRound~=repairedRound
    if restoring then
        if not DoesWorldExistAt(cabin.left,cabin.top,cabin.left+cabin.width-1,cabin.bottom-1) then return false end
        local frame=GameGetFrameNum()
        local revision,attempt=read("placing"):match("^([^,]+),(%d+)$")
        local age=attempt and frame-tonumber(attempt)
        if revision~=cabin.revision or age<0 or age>=120 then
            if cabin.deep and built~=cabin.revision and revision~=cabin.revision and not verified
                and read("deep_placed_at")~=tostring(cabin.index) then
                if not cabin.siteLoaded() then return false end
                if not cabin.siteEmpty(player) then return false,"occupied" end
            end
            for version,c in pairs(formerCabins) do
                if not cabin.deep and c.mask and (version==built or version==revision) and
                    not DoesWorldExistAt(c.left,c.top,c.left+c.w-1,c.top+c.h-1) then return false end
            end
            for version,c in pairs(formerCabins) do
                if not cabin.deep and c.mask and (version==built or version==revision) then
                    RemovePixelSceneBackgroundSprite(cabin.background,c.left,c.top)
                    LoadPixelScene(root..c.mask,"",c.left,c.top,"",true,true,{},50,true)
                    for _,id in ipairs(EntityGetInRadiusWithTag(c.consoleX,c.consoleY,4,"nh_travel_console") or {}) do
                        EntityKill(id)
                    end
                end
            end
            if built==cabin.revision and cabin.wouldEmbed(EntityGetTransform(player)) then
                protect(player)
                move(player,infirmaryX,infirmaryY)
            end
            if revision==cabin.revision or built==cabin.revision then
                RemovePixelSceneBackgroundSprite(cabin.background,cabin.left,cabin.top)
            end
            LoadPixelScene(cabin.material,cabin.background,cabin.left,cabin.top,cabin.background,true,true,{},50,true)
            if cabin.deep then write("deep_placed_at",tostring(cabin.index)) end
            write("repairing_round",repairRound)
            write("placing",cabin.revision..","..frame)
            return false
        end
        if age==0 or not RaytracePlatforms(infirmaryX,infirmaryY,infirmaryX,infirmaryY+24)
            or not RaytracePlatforms(terminalX,terminalY-8,terminalX,terminalY+5) then return false end
    end
    if not DoesWorldExistAt(terminalX-8,terminalY-8,terminalX+8,terminalY+8) then return not restoring end
    if not localConsole() then return false end
    if restoring then
        write("built",cabin.revision)
        formerBuilt,formerPlacing=nil,nil
        access.invalidateAccess()
        write("placing","")
        repairedRound=read("repairing_round")
        write("repaired_round",repairedRound)
    end
    return true
end

local function begin(player,kind,x,y,bx,by)
    -- The player streams the destination. Save the return point before moving
    -- and hold still until the loaded material grid yields a standable floor.
    if cabin.deep and not berthKnown and (kind=="ship" or kind=="refit" or kind=="rescue") then
        local start
        if shipKey then local _,_,first=hostBerth(); start=first end
        selectBerth(start or 1)
        x,y=infirmaryX,infirmaryY
    end
    write("trip",table.concat({kind,coords(x,y),coords(bx,by),GameGetFrameNum()+240},","))
    menu=nil
    protect(player)
end
function N.rescue(player,hx,hy)
    syncCycle()
    if cycle==nil or (adapter and adapter.enabled() and not adapter.rescueAllowed()) then return false end
    write("gate","")
    begin(player,"rescue",infirmaryX,infirmaryY,hx,hy)
end

local function transit(player,data,frame)
    local kind,x,y,bx,by,deadline=data:match("^(%a+),(-?%d+),(-?%d+),(-?%d+),(-?%d+),(%d+)$")
    if not kind then write("trip",""); return end
    x,y,bx,by,deadline=tonumber(x),tonumber(y),tonumber(bx),tonumber(by),tonumber(deadline)
    -- A pending outbound trip from the previous version can still roll back.
    if (outbound(kind) or kind=="back") and inFormerCabin(bx,by) then
        bx,by=infirmaryX,infirmaryY
        if kind=="back" then x,y=bx,by end
    end
    local inbound=kind=="ship" or kind=="rescue" or kind=="refit"
        or (kind=="back" and x==infirmaryX and y==infirmaryY)
    if inbound and cabin.deep and (x~=infirmaryX or y~=infirmaryY) then
        deadline=frame+240
        write("trip",table.concat({kind,coords(infirmaryX,infirmaryY),coords(bx,by),deadline},","))
    end
    if inbound then x,y=infirmaryX,infirmaryY end
    protect(player)
    local loaded=DoesWorldExistAt(x-70,y-35,x+70,y+56)
    local failure
    if loaded and inbound then loaded,failure=ensureCabin(player,true) end
    if failure=="rejected" and cabin.berths[cabin.index+1] then failure=nil end
    if inbound and cabin.deep and not berthKnown and (failure or frame>=deadline)
        and (not shipKey or coopCabin.authority(shipKey)=="build") and cabin.berths[cabin.index+1] then
        selectBerth(cabin.index+1)
        write("trip",table.concat({kind,coords(infirmaryX,infirmaryY),coords(bx,by),frame+240},","))
        move(player,infirmaryX,infirmaryY)
        return
    end
    if loaded and kind=="mountain" then loaded=here(x,y,4,"noita_hideout_mountain_storage")~=nil end
    if loaded and kind=="landmark" then loaded=here(x,y,4,"nh_landmark_terminal")~=nil end
    local deepReturn=cabin.deep and kind=="home"
    if loaded then
        local tx,ty=x,y
        local terminal
        if kind=="home" then
            terminal=here(x,y,128,"nh_home_terminal")
            if terminal then tx,ty=EntityGetTransform(terminal) end
        end
        local sx,sy
        if deepReturn then
            if terminal and (frame%15==0 or frame>=deadline)
                and DoesWorldExistAt(tx-85,ty-33,tx+85,ty+69) then
                sx,sy=landing(tx+12,ty,true)
                if not sx then sx,sy=nearbyLanding(tx,ty,80,true) end
            end
        elseif inbound then
            sx,sy=landing(tx,ty,true)
            if not sx then
                -- Mothership infirmary is already verified solid-decked by ensureCabin;
                -- tolerate spilled liquids/powders on the deck if solid headroom is clear.
                local solidRay=RaytraceSurfaces or RaytraceSurfacesAndLiquiform
                local hit,_,floor=RaytracePlatforms(tx,ty-4,tx,ty+24)
                if hit and floor and not solidRay(tx-3,floor-18,tx-3,floor-2)
                    and not solidRay(tx+3,floor-18,tx+3,floor-2) then
                    sx,sy=tx,floor-6
                end
            end
        else
            if outbound(kind) then tx=tx+12 end
            sx,sy=landing(tx,ty,true)
            if not sx and outbound(kind) then sx,sy=nearbyLanding(tx,ty,48,true) end
        end
        if sx then
            move(player,sx,sy)
            write("trip","")
            if kind~="back" and kind~="refit" then write("gate","") end
            return
        end
    end
    if failure or frame>=deadline or (loaded and kind~="back" and not deepReturn) then
        if kind=="back" then
            -- Last resort is the original stand position or known spawn point.
            move(player,bx,by)
            write("trip","")
        else
            write("exit","1")
            begin(player,"back",bx,by,bx,by)
            say(kind=="rescue" and "rescue_fallback" or "blocked")
        end
        return
    end
    move(player,x,y)
end

local function syncGate(gx,gy)
    local found
    for _,id in ipairs(EntityGetWithTag("nh_travel_gate") or {}) do
        local x,y=EntityGetTransform(id)
        if gx and x==gx and y==gy and not found then found=id else EntityKill(id) end
    end
    if gx and not found and DoesWorldExistAt(gx-8,gy-8,gx+8,gy+8) then
        found=EntityLoad(root.."gate.xml",gx,gy)
    end
    return found and found~=0
end

local function openGate(gx,gy,kind,x,y,mustLeave)
    gx,gy=math.floor(gx),math.floor(gy)
    if not syncGate(gx,gy) then say("blocked"); return end
    write("gate",table.concat({coords(gx,gy),kind,coords(x,y)},","))
    write("exit",mustLeave and "1" or "")
    say("gate_ready")
end

local function atConsole(x,y)
    return near(x,y,terminalX,terminalY,36) and cabin.inside(x,y) and read("built")==cabin.revision
        and here(terminalX,terminalY,4,"nh_travel_console")~=nil
end

function N.choose(player,index)
    syncCycle()
    if cycle==nil then return end
    local row=menu and menu.rows[index]
    if not row or not GameIsInventoryOpen() or not atConsole(EntityGetTransform(player)) or read("trip")~="" then return end
    local gx,gy=cabin.point(cabin.gate)
    openGate(gx,gy,row.kind,row.x,row.y)
end

local function returnGate(player,terminal)
    local x,y=EntityGetTransform(player)
    local tx=EntityGetTransform(terminal)
    local side=x<tx and -1 or 1
    -- Prefer clean dry level ground 27px aside, then tolerate natural slopes / thin rain puddles,
    -- then scan nearby ground, and finally anchor near the living player if enclosed/flooded.
    local gx,gy=landing(x+side*27,y,false)
    if not gx then gx,gy=landing(x-side*27,y,false) end
    if not gx then gx,gy=landing(x+side*27,y,true) end
    if not gx then gx,gy=landing(x-side*27,y,true) end
    if not gx then gx,gy=nearbyLanding(x,y,44,true) end
    if not gx then gx,gy=portalAnchorNear(x,y,side) end
    if not gx then say("blocked"); return end
    openGate(gx,gy-3,"ship",infirmaryX,infirmaryY,near(x,y,gx,gy-3,12))
end

function N.update(player,hx,hy,blocked)
    local frame=GameGetFrameNum()
    local x,y=EntityGetTransform(player)
    -- Native NG+ can replace the world between updates. Check it on the
    -- maintenance tick and before acting on an outstanding trip or a gate.
    local coop=adapter and adapter.enabled()
    if coop and (not adapter.ready() or adapter.world()~=room or adapter.issuer()~=owner)
        or cycle==nil or frame%15==0 then syncCycle(frame) end
    if cycle==nil then return end
    if cabin.deep and shipKey and not berthSettled and (frame%15==0 or read("trip")~="") then
        local n,settled,start=hostBerth()
        if n and (not berthKnown or n~=cabin.index) then
            berthKnown=true; selectBerth(n); localBerth(n)
        elseif not n and start and berthKnown then
            berthKnown=false; selectBerth(start)
        end
        berthSettled=settled
    end
    if frame%15==0 then
        landmarks.update(x,y,prefix,room,frame)
        access.invalidateAccess()
    end
    hint=nil
    local trip=read("trip")
    if trip~="" then
        if syncCycle(frame) then return end
        transit(player,trip,frame)
        hint={transit=true}
        return
    end
    if frame%15==0 and (cabin.overlaps(x,y,x,y,240) or ((formerBuilt or formerPlacing) and inFormerCabin(x,y))
        or (not shipKey and frame%60==0 and repairRound~=repairedRound and read("built")==cabin.revision)) then
        if inFormerCabin(x,y) then
            begin(player,"refit",infirmaryX,infirmaryY,hx,hy)
            return
        end
        ensureCabin(player)
        x,y=EntityGetTransform(player)
    end
    local data=read("gate")
    local gx,gy,kind,tx,ty=data:match("^(-?%d+),(-?%d+),(%a+),(-?%d+),(-?%d+)$")
    gx,gy=tonumber(gx),tonumber(gy)
    if frame%15==0 then syncGate(gx,gy) end
    if gx then
        if not near(x,y,gx,gy,12) then
            if read("exit")=="1" then write("exit","") end
        elseif not blocked and read("exit")=="" and here(gx,gy,2,"nh_travel_gate") then
            if syncCycle(frame) then return end
            begin(player,kind,tonumber(tx),tonumber(ty),x,y)
            return
        end
    end
    local mountain=here(x,y,48,"noita_hideout_mountain_storage")
    if mountain~=lastMountain then
        if mountain then
            syncCycle(frame)
            register(mountain)
        end
        lastMountain=mountain
    end
    local landmark,site,world=landmarks.near(x,y)
    if landmark~=lastLandmark then
        if landmark then
            syncCycle(frame)
            if landmarks.unlock(prefix,site,world,landmark) then say(site.key.."_unlocked") end
        end
        lastLandmark=landmark
    end
    if hx and hy and atConsole(x,y) then
        if not menu then menu=routes.collect(read("stations"),hx,hy,landmarks.unlocked(prefix)) end
        menu.gateKind,menu.gateX,menu.gateY=kind,tonumber(tx),tonumber(ty)
        held,startHold,latched=nil,nil,false
        return
    end
    menu=nil
    if blocked then held,startHold=nil,nil; return end
    local terminal=mountain or landmark or here(x,y,48,"nh_home_terminal") or here(x,y,48,"nh_remote_station")
    if not terminal then held,startHold,latched=nil,nil,false; return end
    local key,label=returnKey()
    hint={key=label}
    local down=InputIsKeyDown(key) and not InputIsKeyDown(224)
    if not down then latched=false end
    if not down or latched then held,startHold=nil,nil; return end
    if held~=terminal then held,startHold=terminal,frame end
    hint.percent=math.min(100,math.floor((frame-startHold)*100/36))
    if frame-startHold>=36 then
        if syncCycle(frame) then return end
        latched=true
        returnGate(player,terminal)
    end
end
function N.view() return menu or hint end
return N
