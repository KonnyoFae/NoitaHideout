-- Overlay aiming borrows fire input while active and returns control immediately on mark or cancel.
local S={resource="strike_logistics",station="support",shortage="Not enough strike logistics packs.",
    projects={}}
local resupply=dofile("mods/noita_hideout/files/resupply.lua")
local reinforcements=dofile("mods/noita_hideout/files/reinforcements.lua")
local locations=dofile("mods/noita_hideout/files/storm/sites/locations.lua")
local supplyContainers=dofile("mods/noita_hideout/files/storm/sites/containers.lua")
local cabin=dofile("mods/noita_hideout/files/travel/cabin.lua")
local masteryEffects=dofile("mods/noita_hideout/files/mastery_effects.lua")
local strikePayloads=dofile("mods/noita_hideout/files/strike_payloads.lua")
local strikeMarkers=dofile("mods/noita_hideout/files/strike_markers.lua")
local recon={resource="intel_logistics",station="intel",shortage="Not enough intel logistics packs."}
local mechService={resource="mech_free",station="mech_hangar",shortage="Mech is not ready for deployment."}
local pricing,services={},{}
local playerDrop={resource="supply_logistics",shortage=resupply.shortage}
local playerProjects={"ew_player_drop"}
local playerCode={"Up","Down","Right","Left","Up"}
pricing.ew_player_drop={cost=5,response=4.0,minResponse=1.0}
services.ew_player_drop=playerDrop
local function playersVisible() return NHEWReinforce and NHEWReinforce.visible() end
-- Each menu entry carries its unlock tier, fixed price per call, base response seconds and minimum floor.
local function category(service,entries)
    local order={}
    for i,entry in ipairs(entries) do
        local id,level,cost,response,minResponse=unpack(entry)
        order[i]=id
        services[id]=service
        pricing[id]={level=level,cost=cost,response=response,minResponse=minResponse}
    end
    S.projects[#S.projects+1]=order
end
category(resupply,{
    {"resupply",1,5,3.5,0.8},{"heavy_mg",1,3,3.5,0.8},{"auto_grenade",2,6,4.5,1.0},{"heavy_plasma",2,12,4.5,1.0},
    {"missile_launcher",3,18,6.0,1.2},{"railgun",3,28,6.0,1.2},{"bfg",3,30,6.0,1.2},{"mini_nuke_launcher",3,28,6.0,1.2},
})
category(S,{
    {"tracking_strike",1,3,2.5,0.8},{"strafe",1,5,3.5,1.0},{"minelayer",1,4,3.5,1.0},{"barrage",2,12,4.5,1.2},
    {"missile_strafe",2,10,4.5,1.2},{"plasma_strafe",2,15,4.5,1.2},{"missile_barrage",3,24,5.5,1.5},{"rail_snipe",3,28,5.5,1.5},
    {"orbital_laser",3,30,5.5,1.5},{"fission_nuke",3,36,7.5,4.0},{"fusion_nuke",3,42,8.0,4.5},{"dust_nuke",3,34,6.5,3.5},
})
category(mechService,{
    {"mech_drop",1,0,3.0,0.8},{"mech_emergency_drop",1,10,3.0,0.8},
})
category(reinforcements,{
    {"gun_drone",1,4,3.5,0.8},{"robot_soldier",1,5,3.5,0.8},{"mg_turret",1,5,3.5,0.8},
    {"repair_drone",2,10,4.5,1.0},{"robot_spy",2,9,4.5,1.0},{"missile_crab",2,14,4.5,1.0},{"chaingun_turret",2,10,4.5,1.0},
    {"shield_drone",3,20,6.0,1.2},{"laser_drone",3,24,6.0,1.2},{"robot_assassin",3,22,6.0,1.2},{"robot_monk",3,21,6.0,1.2},
    {"necrobot",3,30,6.0,1.2},{"missile_turret",3,18,6.0,1.2},
})
category(recon,{
    {"recon",1,1,2.5,0.6},{"site_radar",1,4,2.5,0.6},{"berserk_field",1,5,3.5,0.8},{"enemy_radar",2,6,2.5,0.6},{"regeneration_field",2,12,2.5,0.6},
    {"polymorph_field",2,10,3.5,0.8},{"supply_container_drop",3,18,4.5,1.2},{"black_hole_big",3,20,6.0,3.0},{"white_hole_big",3,20,6.0,3.0},
})
function S.responseFrames(linkKind,project)
    local entry=pricing[project]
    if not entry then return 60 end
    return NHEquipment.responseFrames(linkKind,entry.response,entry.minResponse)
end
local radarScripts={enemy_radar="data/scripts/perks/radar.lua"}
local function hasRadar(player,project)
    for _,c in ipairs(EntityGetComponent(player,"LuaComponent","perk_component") or {}) do
        if ComponentGetValue2(c,"script_source_file")==radarScripts[project] then return true end
    end
    return #(EntityGetAllChildren(player,"nh_"..project) or {})>0
end
local menu,call,owner,releaseFire,releaseCancel
local patterns=dofile("mods/noita_hideout/files/strike_patterns.lua")
local activeZones={}
local airborne,salvo
local directions={"Left","Right","Up","Down"}
local directionKeys={Left={4,80},Right={7,79},Up={26,82},Down={22,81}} -- WASD and arrows
local movementInputs={"Left","Right","Up","Down","Jump","Fly"}
local stageKeys={}
local lastWheelStamp={}
local commandLink,stanceControls,eatingGuard,eatUntilUp
local latencyGuard,crouchInput
local function clear(c,action)
    ComponentSetValue2(c,"mButtonDown"..action,false)
    ComponentSetValue2(c,"mButtonFrame"..action,-1)
end

local function rawDirection(key)
    local keys=directionKeys[key]
    return InputIsKeyDown(keys[1]) or InputIsKeyDown(keys[2])
end

local function mappedDown(c,key)
    if ComponentGetValue2(c,"mButtonDown"..key)==true then return true end
    -- While typing, the latest sample of a rebound key can still be in the delay line.
    return c==stanceControls and (ComponentGetValue2(c,"mButtonDownDelayLine"..key) or 0)%2==1
end

local function restoreMovementInput()
    local c=stanceControls
    local pose,borrowed=crouchInput,latencyGuard
    crouchInput,latencyGuard=nil,nil
    if not (pose or borrowed) or not owner or not EntityGetIsAlive(owner)
        or EntityGetFirstComponentIncludingDisabled(owner,"ControlsComponent")~=c then return end
    if pose then
        -- Keep a real down-key sample taken during the native update. If input
        -- was not resampled, put back the physical state read before our crouch.
        local line=ComponentGetValue2(c,"mButtonDownDelayLineDown")
        if line~=pose.injected then
            pose.sample=line%2
            pose.down=pose.sample==1
        end
        ComponentSetValue2(c,"mButtonDownDown",pose.down)
        ComponentSetValue2(c,"mButtonDownDelayLineDown",pose.sample)
    end
    if borrowed and ComponentGetValue2(c,"input_latency_frames")==1 then
        ComponentSetValue2(c,"input_latency_frames",0)
    end
end

local function restoreEating()
    local guard=eatingGuard
    eatingGuard=nil
    if not guard or not EntityGetIsAlive(guard.player)
        or EntityGetFirstComponentIncludingDisabled(guard.player,"PlatformShooterPlayerComponent")~=guard.component then return end
    if guard.cells and ComponentGetValue2(guard.component,"eating_cells_per_frame")==0 then
        ComponentSetValue2(guard.component,"eating_cells_per_frame",guard.cells)
    end
    if guard.delay and ComponentGetValue2(guard.component,"eating_delay_frames")==2 then
        ComponentSetValue2(guard.component,"eating_delay_frames",guard.delay)
    end
end

local function blockEating(player,c)
    clear(c,"Eat")
    -- Native eating starts when the held Down input ages past eating_delay_frames.
    -- Keep it one frame old so crouching never generates a new press or ages into a bite.
    ComponentSetValue2(c,"mButtonFrameDown",GameGetFrameNum()-1)
    -- Native input can resample Eat during the engine update, after the pre-update hook.
    local shooter=EntityGetFirstComponentIncludingDisabled(player,"PlatformShooterPlayerComponent")
    if not shooter then return end
    eatingGuard={player=player,component=shooter}
    local cells=ComponentGetValue2(shooter,"eating_cells_per_frame")
    if cells and cells>0 then
        eatingGuard.cells=cells
        ComponentSetValue2(shooter,"eating_cells_per_frame",0)
    end
    -- A modded instant bite must also wait out our one-frame crouch, including
    -- the tick between the pre-update hook and native input processing.
    local delay=ComponentGetValue2(shooter,"eating_delay_frames")
    if delay and delay<2 then
        eatingGuard.delay=delay
        ComponentSetValue2(shooter,"eating_delay_frames",2)
    end
end

local function closeCommands()
    commandLink,menu=nil,nil
    restoreMovementInput()
    if stanceControls and owner and EntityGetIsAlive(owner)
        and EntityGetFirstComponentIncludingDisabled(owner,"ControlsComponent")==stanceControls then
        for _,key in ipairs(movementInputs) do
            ComponentSetValue2(stanceControls,"mButtonDownDelayLine"..key,0)
        end
    end
    stanceControls=nil
end

local function holdStance(player,c)
    local entering=stanceControls~=c
    stanceControls=c
    -- Native input may sample the physical key again after this hook. It will read
    -- an empty previous sample for movement, even if the new sample is held.
    local delay=ComponentGetValue2(c,"input_latency_frames")
    if delay==0 then
        latencyGuard=true
        delay=1
        ComponentSetValue2(c,"input_latency_frames",1)
    end
    local body=EntityGetFirstComponentIncludingDisabled(player,"CharacterDataComponent")
    if body and ComponentGetValue2(body,"is_on_ground") then
        -- Down and Eat are separate engine actions even when bound to the same key.
        -- Seed the delayed Down sample so native movement and animation see a held
        -- crouch. Never synthesize a press edge, which could also drop a platform.
        crouchInput={down=ComponentGetValue2(c,"mButtonDownDown")==true,
            sample=(ComponentGetValue2(c,"mButtonDownDelayLineDown") or 0)%2,
            injected=2^(math.min(31,math.max(1,delay or 1))-1)}
        if entering then
            local vx,vy=ComponentGetValue2(body,"mVelocity")
            if vx~=0 then ComponentSetValue2(body,"mVelocity",0,vy) end
        end
    end
    for _,key in ipairs(movementInputs) do
        clear(c,key)
        ComponentSetValue2(c,"mButtonDownDelayLine"..key,0)
    end
    if crouchInput then
        ComponentSetValue2(c,"mButtonDownDown",true)
        ComponentSetValue2(c,"mButtonDownDelayLineDown",crouchInput.injected)
    end
end

function S.finishInput()
    restoreMovementInput()
    restoreEating()
end

local function clearBeacon()
    if call and call.beacon and EntityGetIsAlive(call.beacon) and EntityHasTag(call.beacon,"nh_strike_beacon") then
        EntityKill(call.beacon)
    end
    if call then
        if call.markers then strikeMarkers.clearBeacons(call.markers) end
        call.beacon=nil
    end
end

local function closeCall()
    clearBeacon()
    if call and call.pod and EntityGetIsAlive(call.pod) and EntityHasTag(call.pod,"nh_supply_pod") then EntityKill(call.pod) end
    call=nil
end

local function syncBeacon(x,y,path)
    local beacon=call and call.beacon
    if not beacon or not EntityGetIsAlive(beacon) or not EntityHasTag(beacon,"nh_strike_beacon") then return end
    if EntitySetTransform then EntitySetTransform(beacon,x,y) end
    if path then
        local port=EntityGetFirstComponentIncludingDisabled(beacon,"VariableStorageComponent","nh_beacon_port")
        if port then
            ComponentSetValue2(port,"value_float",path.sx)
            ComponentSetValue2(port,"value_string",tostring(path.sy))
        end
    end
end

local function spawnBeacon(x,y,due,totalFrames,radius,style,path)
    if not EntityLoad then return end
    local id=EntityLoad("mods/noita_hideout/files/strike_beacon.xml",x,y)
    if not id or id==0 or not EntityHasTag(id,"nh_strike_beacon") then return end
    local data=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent","nh_beacon_data")
    if data then
        ComponentSetValue2(data,"name",style or "fire")
        ComponentSetValue2(data,"value_int",due)
        ComponentSetValue2(data,"value_float",radius or 32)
        ComponentSetValue2(data,"value_string",tostring(math.max(1,totalFrames or 90)))
    end
    call.beacon=id
    syncBeacon(x,y,path)
end

local function aboard(x,y)
    -- Include a player standing on the outer hull, even on the arrival frame before a refit finishes.
    if cabin.deep then cabin.followBerth() end
    return cabin.inside(x,y) or cabin.wouldEmbed(x,y+1)
end

local function cancelAim()
    if call and call.phase=="aim" then closeCall() end
end

local function cancelOnBoard()
    closeCall()
    closeCommands()
    restoreEating()
    eatUntilUp,releaseCancel=nil,nil
end

function S.reset(keepZones)
    closeCall()
    if salvo and salvo.markers then strikeMarkers.clearBeacons(salvo.markers) end
    closeCommands()
    restoreEating()
    owner,releaseFire,releaseCancel,airborne,salvo,eatUntilUp=nil,nil,nil,nil,nil,nil
    if not keepZones then activeZones={} end
    stageKeys={}
    lastWheelStamp={}
end

local function wheel(c)
    local frame=GameGetFrameNum()
    for _,key in ipairs({"ChangeItemR","ChangeItemL"}) do
        local stamp=ComponentGetValue2(c,"mButtonFrame"..key)
        if lastWheelStamp[key]~=stamp and (stamp==frame or
            (stamp==frame+1 and ComponentGetValue2(c,"mButtonDown"..key))) then
            lastWheelStamp[key]=stamp
            return key=="ChangeItemR" and 1 or -1
        end
    end
    if InputIsMouseButtonJustDown and InputIsMouseButtonJustDown(5) then return 1 end
    if InputIsMouseButtonJustDown and InputIsMouseButtonJustDown(4) then return -1 end
end

local function interval(pos,dir,low,high)
    if math.abs(dir)<0.00001 then
        if pos<low or pos>high then return math.huge,-math.huge end
        return -math.huge,math.huge
    end
    local a,b=(low-pos)/dir,(high-pos)/dir
    return math.min(a,b),math.max(a,b)
end

local function handRay(player)
    local arm=(EntityGetAllChildren(player,"player_arm_r") or {})[1]
    local x,y
    if arm then x,y=EntityGetHotspot(arm,"hand",true) end
    if not x then x,y=EntityGetTransform(player) end
    local dx,dy=NHProducts.aim(player)
    if not dx then return end
    if not GameGetIsGamepadConnected() then
        local mx,my=DEBUG_GetMouseWorld()
        local length=math.sqrt((mx-x)^2+(my-y)^2)
        if length>0.01 then dx,dy=(mx-x)/length,(my-y)/length end
    end
    return x,y,dx,dy
end

local function aim(x,y,dx,dy,spec)
    local sweep=spec.pattern=="sweep"
    local trace=sweep and patterns.sweepTrace or RaytraceSurfaces
    local reach=spec.range or 240
    if (spec.range or spec.markers) and not GameGetIsGamepadConnected() then
        local mx,my=DEBUG_GetMouseWorld()
        reach=math.min(reach,math.sqrt((mx-x)^2+(my-y)^2))
    end
    local hit,tx,ty=trace(x,y,x+dx*reach,y+dy*reach)
    local limit=hit and math.sqrt((tx-x)^2+(ty-y)^2) or reach
    if spec.range then
        if hit then limit=math.max(0,limit-2) end
        return {sx=x,sy=y,x=x+dx*limit,y=y+dy*limit,hit=true}
    end
    if sweep or spec.surfaceOnly then return {sx=x,sy=y,x=x+dx*limit,y=y+dy*limit,hit=hit} end
    local target
    for _,id in ipairs(EntityGetInRadiusWithTag(x,y,260,"enemy") or {}) do
        local box=EntityGetFirstComponent(id,"HitboxComponent")
        local cx,cy=EntityGetFirstHitboxCenter(id)
        if box and cx then
            local hw=(ComponentGetValue2(box,"aabb_max_x")-ComponentGetValue2(box,"aabb_min_x"))/2
            local hh=(ComponentGetValue2(box,"aabb_max_y")-ComponentGetValue2(box,"aabb_min_y"))/2
            local ax,bx=interval(x,dx,cx-hw,cx+hw)
            local ay,by=interval(y,dy,cy-hh,cy+hh)
            local distance=math.max(0,ax,ay)
            if distance<=math.min(bx,by,limit) then
                target,limit=id,distance
            end
        end
    end
    if spec.markers then
        return {sx=x,sy=y,x=x+dx*limit,y=y+dy*limit,target=target,hit=true}
    end
    return {sx=x,sy=y,x=x+dx*limit,y=y+dy*limit,target=target,hit=target~=nil or hit}
end

-- Sample around the open side of the mark. A terrain hit can lie one pixel
-- inside the solid, while a locked actor's mark is its hitbox center.
local bearings={}
for i=0,15 do
    local angle=i*math.pi/8
    bearings[#bearings+1]={x=math.sin(angle),y=math.cos(angle)}
end
local function strikePath(x,y,ox,oy,spec)
    if spec.placed then
        if DoesWorldExistAt(math.floor(x)-1,math.floor(y)-1,math.ceil(x)+1,math.ceil(y)+1) then
            return {sx=x,sy=y,x=x,y=y,radius=spec.radius}
        end
        return
    end
    local trace=spec.pattern=="sweep" and patterns.sweepTrace or RaytraceSurfaces
    local px,py=x+ox,y+oy
    if spec.surfaceOnly and not trace(px,py,x-ox,y-oy) then return end
    local nx,ny=0,-1
    local nearest,hx,hy
    for _,d in ipairs(bearings) do
        local hit,tx,ty=trace(px,py,px+d.x*72,py+d.y*72)
        if hit then
            local distance=(tx-px)^2+(ty-py)^2
            if not nearest or distance<nearest then
                nearest,hx,hy,nx,ny=distance,tx,ty,-d.x,-d.y
            end
        end
    end
    if nearest and spec.pattern=="sweep" then
        nx,ny=patterns.sweepNormal(hx,hy,nx,ny)
    elseif nearest then
        local ok,dx,dy=GetSurfaceNormal(hx+nx*2,hy+ny*2,8,12)
        if ok and dx*nx+dy*ny>0.3 then
            local length=math.sqrt(dx*dx+dy*dy)
            nx,ny=dx/length,dy/length
        end
    end
    local maxApproach=spec.approach or 200
    local function worldLoaded(ax,ay,bx,by)
        return DoesWorldExistAt(math.floor(math.min(ax,bx))-1,math.floor(math.min(ay,by))-1,
            math.ceil(math.max(ax,bx))+1,math.ceil(math.max(ay,by))+1)
    end
    local function lane(dx,dy)
        local sx,sy=x+dx*maxApproach,y+dy*maxApproach
        local hit,tx,ty=trace(px,py,sx,sy)
        local length=hit and math.min(maxApproach,(tx-x)*dx+(ty-y)*dy-4) or maxApproach
        if length<10 then return end
        sx,sy=x+dx*length,y+dy*length
        if not worldLoaded(sx,sy,x,y) then
            if not worldLoaded(x+dx*10,y+dy*10,x,y) then return end
            local lo,hi=10,length
            for _=1,7 do
                local mid=(lo+hi)*0.5
                if worldLoaded(x+dx*mid,y+dy*mid,x,y) then lo=mid else hi=mid end
            end
            length=lo
            sx,sy=x+dx*length,y+dy*length
        end
        -- Trace back to just before impact so the marked solid itself is allowed.
        if trace(sx,sy,x+dx*2,y+dy*2) then return end
        local extra=spec.through or 0
        local endX,endY=x-extra*dx,y-extra*dy
        if extra>0 and not worldLoaded(x,y,endX,endY) then return end
        return {sx=sx,sy=sy,x=x,y=y,endX=endX,endY=endY,frames=math.ceil((length+extra)*60/spec.speed),
            radius=spec.radius,danger=spec.danger,nx=nx,ny=ny}
    end
    local path=lane(nx,ny)
    if path then return path end
    -- At corners try nearby directions on the same exposed side.
    for _,angle in ipairs({math.pi/8,-math.pi/8,math.pi/4,-math.pi/4}) do
        local c,s=math.cos(angle),math.sin(angle)
        path=lane(nx*c-ny*s,nx*s+ny*c)
        if path then return path end
    end
end

local function salvoPath(v)
    for offset=0,#v.route-1 do
        local p=patterns.point(v.route,v.index+offset,v.sweep)
        local path=strikePath(p.x,p.y,p.ox,p.oy,v.spec)
        if path then return path end
        if p.alternatives then
            for _,other in ipairs(p.alternatives) do
                path=strikePath(other.x,other.y,other.ox,other.oy,v.spec)
                if path then return path end
            end
        end
    end
    local m=v.origin
    return strikePath(m.x,m.y,m.ox,m.oy,v.spec)
end

local function markerStrikePath(group,spec,slot,scanAll)
    if slot then
        local path=strikePath(slot.x,slot.y,slot.ox,slot.oy,spec)
        if path then return path,slot end
    end
    if scanAll then
        for _,s in ipairs(strikeMarkers.activeSlots(group)) do
            if s~=slot then
                local path=strikePath(s.x,s.y,s.ox,s.oy,spec)
                if path then return path,s end
            end
        end
    end
    local fallback=strikePath(group.cx,group.cy,group.ox,group.oy,spec)
    return fallback,slot or strikeMarkers.peek(group)
end

local function refreshPath(x,y,ox,oy,force,px,py)
    local frame=GameGetFrameNum()
    local memo=call.probe
    local spec=patterns[call.project]
    if not force and memo and frame-memo.frame<6 and memo.x==x and memo.y==y and memo.ox==ox and memo.oy==oy and memo.px==px and memo.py==py then return end
    call.probe={x=x,y=y,ox=ox,oy=oy,frame=frame,px=px,py=py}
    if spec.markers then
        if call.phase=="aim" then
            call.markers=strikeMarkers.recenter(call.markers,x,y,ox,oy,spec,call.seed,owner)
        else
            strikeMarkers.update(call.markers,owner)
        end
        call.center={x=call.markers.cx,y=call.markers.cy,radius=call.markers.acquire}
        local lead=strikeMarkers.peek(call.markers)
        call.path=markerStrikePath(call.markers,spec,lead)
    elseif spec.pattern=="area" and call.phase=="aim" then
        call.route=patterns.area(spec,x,y,call.seed)
        call.center={x=x,y=y,radius=spec.spread+(spec.danger or spec.radius)}
        call.route[1].ox,call.route[1].oy=ox,oy
        call.path=strikePath(x,y,ox,oy,spec)
    else
        call.path=strikePath(x,y,ox,oy,spec)
        if spec.pattern=="sweep" and call.phase=="aim" and call.path then
            call.route=patterns.sweep(spec,call.path,px,py,call.route)
        end
    end
end

local function aliveEnemy(id)
    if not id or id==0 or not EntityGetIsAlive(id) or not EntityHasTag(id,"enemy") then return end
    local damage=EntityGetFirstComponentIncludingDisabled(id,"DamageModelComponent")
    if damage and ComponentGetValue2(damage,"hp")<=0 then return end
    local x,y=EntityGetFirstHitboxCenter(id)
    if not x or not DoesWorldExistAt(math.floor(x)-1,math.floor(y)-1,math.ceil(x)+1,math.ceil(y)+1) then return end
    return x,y
end

local function reacquireTarget(x,y)
    local best,bestDist,bx,by
    for _,id in ipairs(EntityGetInRadiusWithTag(x,y,48,"enemy") or {}) do
        local ex,ey=aliveEnemy(id)
        if ex then
            local dist=(ex-x)^2+(ey-y)^2
            if not bestDist or dist<bestDist then best,bestDist,bx,by=id,dist,ex,ey end
        end
    end
    return best,bx,by
end

local function projectStatus(state,project)
    local service=services[project]
    if not service then return "no_projects" end
    if not call and salvo and patterns[project] then return "support_busy" end
    if call then return "support_busy" end
    local required=pricing[project].level
    if required and NHStore.level(state,service.station)<required then return "need_station_"..required end
    if service==mechService then
        if NHMechRuntime and NHMechRuntime.isPiloting and NHMechRuntime.isPiloting(owner) then return "mech_piloting" end
        local m=state.mech
        local hasActive=m and m.active and m.active~=false
        if project=="mech_drop" then
            if hasActive then
                if m.active.status=="disabled" then return "mech_disabled" end
                return nil
            end
            local chk=NHMechState and NHMechState.assemblyCheck(state)
            if not chk or not chk.ready then return "mech_not_ready" end
            return nil
        else
            if hasActive then
                if m.active.status=="ready" then return "mech_intact" end
            else
                local fb=NHMechState and NHMechState.emergencyFabricateLoadout and NHMechState.emergencyFabricateLoadout(state)
                if not fb then return "mech_not_ready" end
            end
            if not (NHMechState and NHMechState.hasEmergencyLogistics(state)) then return "insufficient_packs" end
            return nil
        end
    end
    if project=="site_radar" and locations.active(GameGetFrameNum()) then return "radar_active" end
    if radarScripts[project] and hasRadar(owner,project) then return "radar_active" end
    local cost=service==playerDrop and NHEWReinforce.redirectAvailable() and 0 or pricing[project].cost
    if (state.resources[service.resource] or 0)<cost then return "insufficient_packs" end
    if service==playerDrop and not NHEWReinforce.available() then return "ew_player_unavailable" end
end

local function enterPlayerCode(state,edge)
    local key
    for _,name in ipairs(directions) do
        if edge[name] then
            if key then menu.entered=0;return end
            key=name
        end
    end
    if not key then return end
    local entered=menu.entered or 0
    if key=="Left" and entered==0 then menu.level=1;return end
    if projectStatus(state,"ew_player_drop") then menu.entered=0;return end
    if key~=playerCode[entered+1] then menu.entered=key==playerCode[1] and 1 or 0;return end
    menu.entered=entered+1
    if menu.entered==#playerCode then
        local x,y=EntityGetTransform(owner)
        local ticket,reason=NHEWReinforce.select(owner,x,y)
        if not ticket then menu.entered=0;if reason then GamePrint(reason) end;return end
        local link=state.gearLink
        call={phase="connecting",project="ew_player_drop",linkId=link.id,ticket=ticket,
            connectedAt=GameGetFrameNum()+S.responseFrames(link.item.kind,"ew_player_drop")}
        menu=nil
    end
end

local function browse(c,state)
    local edge={}
    local mapped=false
    for _,key in ipairs(directions) do
        local down=mappedDown(c,key)
        if key=="Up" then down=down or mappedDown(c,"Fly") end
        edge[key]=down
        mapped=mapped or down
    end
    for _,key in ipairs(directions) do
        -- The movement lock can suppress the mapped fields. Keep command entry live in that case.
        local down=edge[key] or (not mapped and rawDirection(key))
        edge[key]=down and not stageKeys[key] and not menu.fresh
        stageKeys[key]=down
    end
    menu.fresh=false
    local categories=playersVisible() and 6 or 5
    if menu.category>categories then menu.category,menu.level,menu.entered=3,1,nil end
    if menu.level==1 then
        if edge.Left then menu.category=(menu.category+categories-2)%categories+1
        elseif edge.Right then menu.category=menu.category%categories+1
        elseif edge.Down then menu.level,menu.project,menu.entered=2,1,0 end
    elseif menu.category==6 then
        enterPlayerCode(state,edge)
    elseif edge.Left then
        menu.level=menu.level-1
    else
        local projects=S.projects[menu.category]
        local previous=menu.project
        if edge.Up then menu.project=math.max(1,menu.project-1)
        elseif edge.Down and menu.project<#projects then menu.project=menu.project+1 end
        local project=projects[menu.project]
        if menu.project~=previous or projectStatus(state,project) then
            menu.level=2
        elseif edge.Right and not edge.Up and not edge.Down then
            if menu.level==2 then
                menu.level=3
            else
                local link=state.gearLink
                local targeted=patterns[project]~=nil
                local frames=S.responseFrames(link.item.kind,project)
                if targeted then
                    call={phase="aim",project=project,targeted=true,tracking=false,linkId=link.id,
                        responseFrames=frames,seed=GameGetFrameNum()%2147483646+1}
                else
                    call={phase="connecting",project=project,targeted=false,linkId=link.id,
                        weapon=services[project]==resupply and project~="resupply" and project or nil,
                        tier=project=="resupply" and NHStore.level(state,"resupply") or nil,
                        connectedAt=GameGetFrameNum()+frames}
                end
                menu=nil
            end
        end
    end
end

function S.input(state,player,blocked)
    restoreMovementInput()
    restoreEating()
    if player and player==owner and state and not state.gearLink and salvo then
        closeCall()
        closeCommands()
        eatUntilUp=nil
        return false
    end
    if not player or not state or not state.gearLink then
        if owner then S.reset(player and owner==player) end
        return false
    end
    if owner~=player then S.reset(owner==nil); owner=player end
    if call and state.gearLink.id~=call.linkId then closeCall() end
    local opening=not blocked and InputIsKeyJustDown(224)
    local onBoard=(opening or call or commandLink or eatUntilUp) and aboard(EntityGetTransform(player))
    if onBoard and (call or commandLink or eatUntilUp) then cancelOnBoard() end
    local c=EntityGetFirstComponentIncludingDisabled(player,"ControlsComponent")
    if blocked or not c or ComponentGetValue2(c,"enabled")==false then
        cancelAim(); closeCommands(); eatUntilUp,releaseCancel=nil,nil; return false
    end
    if opening and onBoard then
        GamePrint(GameTextGetTranslatedOrNot("$nh_support_disabled_aboard"))
        opening=false
    end
    -- Read the real Down sample before closing the menu clears its delay line.
    if commandLink or opening or eatUntilUp then
        eatUntilUp=rawDirection("Down") or mappedDown(c,"Down") or ComponentGetValue2(c,"mButtonDownEat")==true
    end
    if commandLink and (not InputIsKeyDown(224) or commandLink~=state.gearLink.id) then closeCommands() end
    if opening then
        cancelAim()
        commandLink=state.gearLink.id
        menu={level=1,category=3,fresh=true}
    end
    local owned=commandLink~=nil
    if commandLink then
        if menu then browse(c,state) end
        holdStance(player,c)
    elseif call and call.phase=="aim" then
        if not call.aimReady then
            call.aimReady=true
            call.anchor=NHNative.held(player)
            for _,key in ipairs({"ChangeItemR","ChangeItemL"}) do
                lastWheelStamp[key]=ComponentGetValue2(c,"mButtonFrame"..key)
            end
        end
        local rightDown=(InputIsMouseButtonJustDown and InputIsMouseButtonJustDown(2))
            or ComponentGetValue2(c,"mButtonDownFire2")==true
        if rightDown then
            closeCall()
            releaseCancel=true
            owned=true
        elseif NHNative.held(player)~=call.anchor or wheel(c)~=nil then
            closeCall()
        else
            owned=true
            local x,y,dx,dy=handRay(player)
            if x then call.grip={x=x,y=y,dx=dx,dy=dy} end
            call.beam=x and aim(x,y,dx,dy,patterns[call.project])
            local b=call.beam
            if b and b.hit and (not call.tracking or b.target) then
                local mx,my=b.x,b.y
                local ox,oy=-dx*3,-dy*3
                if b.target then mx,my=EntityGetFirstHitboxCenter(b.target); ox,oy=0,0 end
                local px,py=EntityGetTransform(player)
                refreshPath(mx,my,ox,oy,false,px,py)
                if InputIsMouseButtonJustDown(1) and call.path then
                    local spec=patterns[call.project]
                    call.phase,call.target,call.marker="queued",b.target,{x=mx,y=my,ox=ox,oy=oy}
                    call.due=GameGetFrameNum()+call.responseFrames
                    call.beam,call.grip,call.anchor,call.aimReady=nil,nil,nil,nil
                    releaseFire=true
                    local payload=strikePayloads[call.project]
                    local style=payload and payload.fx or (spec.fx or "fire")
                    if spec.markers then
                        call.markers=strikeMarkers.recenter(call.markers,mx,my,ox,oy,spec,call.seed,player)
                        call.center={x=call.markers.cx,y=call.markers.cy,radius=call.markers.acquire}
                        local lead=strikeMarkers.peek(call.markers)
                        if lead then call.marker.x,call.marker.y=lead.x,lead.y end
                        strikeMarkers.syncBeacons(call.markers,call.due,call.responseFrames,spec.danger or spec.radius,style,call.path)
                    else
                        spawnBeacon(mx,my,call.due,call.responseFrames,call.center and call.center.radius or call.path.danger or call.path.radius,style,call.path)
                    end
                end
            else
                call.path,call.probe,call.route,call.center,call.markers=nil,nil,nil,nil,nil
            end
        end
    end
    if commandLink or eatUntilUp then blockEating(player,c) end
    if owned and InputIsMouseButtonDown(1) then releaseFire=true end
    if not InputIsMouseButtonDown(1) then releaseFire=false end
    if releaseCancel and not InputIsMouseButtonDown(2) then releaseCancel=false end
    if owned or releaseFire or releaseCancel then
        -- Native switching can equip another wand later in this same frame.
        -- Keep the held click from casting it even if the engine resamples Fire.
        if releaseFire then
            local untilFrame=GameGetFrameNum()+2
            for _,id in ipairs(GameGetAllInventoryItems(player) or {}) do
                if EntityHasTag(id,"wand") then
                    local a=EntityGetFirstComponentIncludingDisabled(id,"AbilityComponent")
                    if a and ComponentGetValue2(a,"mNextFrameUsable")<untilFrame then
                        ComponentSetValue2(a,"mNextFrameUsable",untilFrame)
                    end
                end
            end
        end
        for _,key in ipairs({"Fire","Fire2","LeftClick","RightClick","Throw"}) do clear(c,key) end
        ComponentSetValue2(c,"mButtonLastFrameFire",-1)
        for _,key in ipairs({"Fire","Fire2","Throw"}) do ComponentSetValue2(c,"mButtonDownDelayLine"..key,0) end
        return true
    end
    return false
end

function S.pay(draft,linkId,project,boxTier)
    project=project or "tracking_strike"
    local service=services[project]
    if not draft.gearLink or (linkId and draft.gearLink.id~=linkId) then return false,"Data link unavailable." end
    if not service then return false,"Unknown support project." end
    -- Player recoveries are paid once by the successful EW recovery receipt.
    if service==playerDrop then return false,"Player recovery requires a confirmed receipt." end
    if service==mechService then
        if NHStore.level(draft,"mech_hangar")<1 then return false,"Mech Hangar level too low." end
        return NHStore.mechPrepareSummon(draft,{emergencyRepair=project=="mech_emergency_drop"})
    end
    if NHStore.level(draft,service.station)<math.max(boxTier or 0,pricing[project].level) then return false,"Support station level too low." end
    local cost=pricing[project].cost
    if (draft.resources[service.resource] or 0)<cost then return false,service.shortage end
    NHStore.deductStock(draft.resources,{[service.resource]=cost})
    return true
end

local function scan(player,project,pay,report)
    if project=="site_radar" then return locations.scan(player,pay,report) end
    if project=="supply_container_drop" then
        local px,py=EntityGetTransform(player)
        local fx,fy=supplyContainers.probeFloor(px,py,true)
        if not fx then report("No clear supply landing site."); return end
        if not pay() then return end
        local ok,def,_,entity=supplyContainers.airdropAt(player,fx,fy,GameGetFrameNum())
        if ok and def then
            resupply.landingWave(player,fx,fy)
            local zh=GameTextGet and (GameTextGet("$nh_hideout_locale")=="zh" or GameTextGet("$current_language")=="简体中文" or GameTextGet("$current_language")=="完全汉化")
            if GamePrintImportant then
                if zh then GamePrintImportant("空投集装箱已着陆",def.zh.." · 靠近按 E 启动解锁！")
                else GamePrintImportant("Supply container landed",def.en.." - press E to unlock!") end
            end
        elseif entity then
            EntityKill(entity)
        end
        return
    end
    local x,y=EntityGetTransform(player)
    local radar=radarScripts[project]
    if radar and hasRadar(player,project) then report("Radar already active."); return end
    local vitality=project=="regeneration_field"
    local file=vitality and "data/entities/projectiles/deck/regeneration_field.xml" or
        ("mods/noita_hideout/files/"..(radar and project or "recon_scan")..".xml")
    local id=EntityLoad(file,x,y)
    if not id or id==0 then report("Recon scan failed."); return end
    if radar then EntityAddChild(player,id)
    elseif not EntityGetFirstComponentIncludingDisabled(id,vitality and "ProjectileComponent" or "MagicXRayComponent") then
        EntityKill(id); report("Recon scan failed."); return
    end
    if not pay() then
        local shot=EntityGetFirstComponentIncludingDisabled(id,"ProjectileComponent")
        if shot then EntityRemoveComponent(id,shot) end
        EntityKill(id)
    end
end

local function buildSchedule(spec)
    local list={}
    if spec.waves and spec.burst then
        local shotGap=spec.shotInterval or spec.interval or 4
        local waveGap=spec.waveInterval or 14
        for w=1,spec.waves do
            for b=1,spec.burst do
                if not (w==1 and b==1) then
                    list[#list+1]={delay=b==1 and waveGap or shotGap,newWave=b==1}
                end
            end
        end
        if spec.finisher then list[#list+1]={delay=waveGap,finisher=true,newWave=true,waveCount=1,priority="heaviest"} end
    elseif spec.shots and spec.shots>1 then
        for _=2,spec.shots do list[#list+1]={delay=spec.interval or 10} end
    end
    return list
end
S.buildSchedule=buildSchedule

local function spawnRailTrail(path)
    if not EntityLoad or not path then return end
    local dx,dy=(path.endX or path.x)-path.sx,(path.endY or path.y)-path.sy
    local length=math.sqrt(dx*dx+dy*dy)
    if length<4 then return end
    local angle=math.atan2(dy,dx)
    local trail=EntityLoad("mods/noita_hideout/files/projectiles/strike_rail_trail.xml",path.sx,path.sy)
    if trail and trail~=0 then
        if EntitySetTransform then EntitySetTransform(trail,path.sx,path.sy,angle) end
        local cfg=EntityGetFirstComponentIncludingDisabled(trail,"VariableStorageComponent","nh_rail_trail")
        if cfg then
            ComponentSetValue2(cfg,"value_float",length)
            ComponentSetValue2(cfg,"value_string",tostring(angle))
        end
    end
end

local function launchRound(player,path,spec,strike,targetId)
    if spec.orbital then
        local id=EntityLoad(spec.projectile,path.x,path.y)
        if not id or id==0 then return end
        local orbState=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent","nh_orbital_state")
        if not orbState then EntityKill(id); return end
        ComponentSetValue2(orbState,"value_int",player)
        ComponentSetValue2(orbState,"value_float",targetId or 0)
        if strike and EntityAddComponent2 then
            masteryEffects.rememberStrike(id,strike.enemyFactor or 1,strike.selfFactor,strike.project)
        end
        return {id=id,component=orbState,path=path,expires=GameGetFrameNum()+420}
    end
    local id=EntityLoad(spec.projectile,path.sx,path.sy)
    if not id or id==0 then return end
    local shot=EntityGetFirstComponentIncludingDisabled(id,"ProjectileComponent")
    local velocity=EntityGetFirstComponentIncludingDisabled(id,"VelocityComponent")
    if not shot or not velocity then
        if shot then EntityRemoveComponent(id,shot) end
        EntityKill(id)
        return
    end
    if spec.placed then
        ComponentSetValue2(shot,"mWhoShot",player)
        local genome=EntityGetFirstComponentIncludingDisabled(player,"GenomeDataComponent")
        if genome then ComponentSetValue2(shot,"mShooterHerdId",ComponentGetValue2(genome,"herd_id")) end
        ComponentSetValue2(velocity,"mVelocity",0,0)
        return {id=id,component=shot,path=path}
    end
    GameShootProjectile(player,path.sx,path.sy,path.endX,path.endY,id)
    local x,y,angle,scaleX,scaleY=EntityGetTransform(id)
    if x~=path.sx or y~=path.sy then EntityApplyTransform(id,path.sx,path.sy,angle,scaleX,scaleY) end
    ComponentSetValue2(shot,"mWhoShot",player)
    ComponentSetValue2(velocity,"gravity_y",0)
    ComponentSetValue2(velocity,"air_friction",0)
    ComponentSetValue2(velocity,"mVelocity",(path.endX-path.sx)*60/path.frames,(path.endY-path.sy)*60/path.frames)
    ComponentSetValue2(shot,"lifetime_randomness",0)
    -- A contact payload must cross the marked surface before its flight timer expires.
    ComponentSetValue2(shot,"lifetime",path.frames+(spec.surfaceOnly and 3 or 0))
    ComponentObjectSetValue2(shot,"config_explosion","explosion_radius",path.radius)
    if spec.homing and targetId and targetId~=0 and EntityGetIsAlive(targetId) and EntityAddComponent2 then
        EntityAddComponent2(id,"HomingComponent",{target_tag="nh_strike_no_auto",predefined_target=targetId,
            detect_distance=220,homing_targeting_coeff=36,homing_velocity_multiplier=1})
    end
    local enemyFactor=strike and strike.enemyFactor or 1
    if strike then
        local payloadId=spec.payloadId or strike.project
        local fb = NHCombatFeedback or (dofile_once or dofile)("mods/noita_hideout/files/combat_feedback.lua")
        if fb and fb.tagProjectile then fb.tagProjectile(id, payloadId) end
        ComponentSetValue2(shot,"friendly_fire",false)
        ComponentSetValue2(shot,"explosion_dont_damage_shooter",true)
        if spec.direct then
            ComponentSetValue2(shot,"damage",spec.direct*enemyFactor)
        else
            local baseDirect=ComponentGetValue2(shot,"damage")
            if baseDirect and baseDirect>0 and enemyFactor~=1 then
                ComponentSetValue2(shot,"damage",baseDirect*enemyFactor)
            end
        end
        if strikePayloads[payloadId] then
            ComponentObjectSetValue2(shot,"config_explosion","damage",0)
        elseif spec.blast then
            ComponentObjectSetValue2(shot,"config_explosion","damage",spec.blast*enemyFactor)
        end
        if EntityAddComponent2 then
            masteryEffects.rememberStrike(id,enemyFactor,strike.selfFactor,payloadId)
            if enemyFactor~=1 then masteryEffects.remember(id,enemyFactor) end
        end
    else
        if spec.direct then ComponentSetValue2(shot,"damage",spec.direct) end
        if spec.blast then ComponentObjectSetValue2(shot,"config_explosion","damage",spec.blast) end
    end
    return {id=id,component=shot,path=path,expires=GameGetFrameNum()+path.frames+2}
end

local function playSounds(list,x,y)
    if not list or not GamePlaySound then return end
    for _,cue in ipairs(list) do GamePlaySound(cue[1],cue[2],x,y) end
end

local function advanceSalvo(player)
    if not salvo then return end
    if salvo.markers then
        strikeMarkers.update(salvo.markers,player)
        local payload=salvo.strike and strikePayloads[salvo.strike.project]
        local style=payload and payload.fx or (salvo.spec.fx or "fire")
        strikeMarkers.syncBeacons(salvo.markers,salvo.due,salvo.spec.interval or salvo.spec.shotInterval or 10,salvo.spec.danger or salvo.spec.radius,style,nil)
    end
    if GameGetFrameNum()<salvo.due then return end
    local step=salvo.schedule[salvo.step]
    if not step then
        if salvo.markers then strikeMarkers.clearBeacons(salvo.markers) end
        salvo=nil
        return
    end
    local roundSpec=step.finisher and salvo.spec.finisherSpec or salvo.spec
    local path,targetId
    if salvo.markers then
        local slot=strikeMarkers.peek(salvo.markers)
        local usedSlot
        path,usedSlot=markerStrikePath(salvo.markers,roundSpec,slot,true)
        if usedSlot then
            targetId=usedSlot.target
            strikeMarkers.consume(salvo.markers,usedSlot.index)
        end
    else
        path=step.finisher and strikePath(salvo.origin.x,salvo.origin.y,salvo.origin.ox,salvo.origin.oy,roundSpec) or salvoPath(salvo)
    end
    if path then
        local fired=launchRound(player,path,roundSpec,salvo.strike,targetId)
        if fired then
            airborne=fired
            local payloadId=roundSpec.payloadId or (salvo.strike and salvo.strike.project)
            local payload=payloadId and strikePayloads[payloadId]
            if payload then playSounds(payload.launchSounds,path.sx,path.sy) end
        end
    end
    salvo.index=salvo.index+1
    salvo.step=salvo.step+1
    local nextStep=salvo.schedule[salvo.step]
    if nextStep then
        if salvo.markers and (nextStep.newWave or #strikeMarkers.activeSlots(salvo.markers)==0) then
            strikeMarkers.nextWave(salvo.markers,player,nextStep.waveCount or salvo.spec.markers or salvo.spec.burst,nextStep.priority or salvo.spec.priority)
        end
        salvo.due=GameGetFrameNum()+nextStep.delay
    elseif airborne then
        if salvo.markers then strikeMarkers.clearBeacons(salvo.markers) end
        salvo.due=airborne.expires
    else
        if salvo.markers then strikeMarkers.clearBeacons(salvo.markers) end
        salvo=nil
    end
end

function S.update(state,player,commit,report)
    resupply.eject()
    advanceSalvo(player)
    -- Travel or rescue can move the caller between the input and delivery hooks.
    if (call or commandLink) and aboard(EntityGetTransform(player)) then cancelOnBoard() end
    if not call then return end
    if not state.gearLink or state.gearLink.id~=call.linkId or owner~=player then S.reset(); return end
    local service=services[call.project]
    local order=call
    local paidDraft=nil
    local function pay()
        paidDraft=nil
        return commit(function(draft)
            local ok,err=S.pay(draft,order.linkId,order.project,order.tier)
            if ok then paidDraft=draft end
            return ok,err
        end)
    end
    local redirect=service==playerDrop and call.ticket and call.ticket.redirect
    if service==mechService then
        if order.project=="mech_emergency_drop" and not call.paid and NHMechState and not NHMechState.hasEmergencyLogistics(state) then
            closeCall()
            report("Need 10 of each logistics pack for emergency repair.")
            return
        end
    elseif not redirect and not call.paid and (state.resources[service.resource] or 0)<pricing[call.project].cost then
        closeCall()
        report(service.shortage)
        return
    end
    if service==playerDrop then
        if not playersVisible() then closeCall();return end
        if GameGetFrameNum()<call.connectedAt then return end
        local ticket=call.ticket
        closeCall()
        local x,y=ticket.x,ticket.y
        if ticket.redirect then x,y=resupply.alternatePlayerSite(player) end
        if not x then report("No clear supply landing site.");return end
        local ok,reason=NHEWReinforce.request(player,x,y,ticket)
        if not ok and reason then report(reason) end
        return
    end
    if service==recon and not call.targeted then
        if GameGetFrameNum()<call.connectedAt then return end
        closeCall()
        scan(player,order.project,pay,report)
        return
    end
    if service==resupply or service==reinforcements or service==mechService then
        if call.phase=="connecting" then
            if GameGetFrameNum()<call.connectedAt then return end
            if not resupply.launch(call,player) then
                closeCall()
                report(service==resupply and "No clear supply landing site." or (service==mechService and "No clear mech drop zone." or "No room for reinforcement."))
            end
        else
            local result=resupply.advance(call)
            if result=="landed" then
                local ok,err
                if service==resupply then ok,err=resupply.deliver(call,pay)
                elseif service==mechService then
                    ok=pay()
                    if ok and NHMechRuntime and NHMechRuntime.dropAt then
                        local dropState = paidDraft or state
                        local dropped = NHMechRuntime.dropAt(dropState,player,call.x,call.y)
                        if not dropped then ok=false; err="Mech deployment failed." end
                    end
                else ok=reinforcements.deploy(player,call,pay,report) end
                if ok then
                    EntityLoad("mods/noita_hideout/files/pod_open_fx.xml",call.x,call.y)
                    resupply.landingWave(player,call.x,call.y)
                end
                closeCall()
                if err then report(err) end
            elseif result=="failed" then
                closeCall()
                report(service==resupply and "No clear supply landing site." or (service==mechService and "No clear mech drop zone." or "No room for reinforcement."))
            end
        end
        return
    end
    if call.phase~="queued" then return end
    local m=call.marker
    local due=GameGetFrameNum()>=call.due
    local spec=patterns[call.project]
    local firstSlot
    if spec.markers and call.markers then
        strikeMarkers.update(call.markers,player)
        local lead=strikeMarkers.peek(call.markers)
        if lead then m.x,m.y=lead.x,lead.y end
        local now=GameGetFrameNum()
        if due or not call.path or not call.pathFrame or now-call.pathFrame>=6 then
            call.path,firstSlot=markerStrikePath(call.markers,spec,lead,due)
            call.pathFrame=now
        else
            firstSlot=lead
        end
        if not due then
            local payload=strikePayloads[call.project]
            local style=payload and payload.fx or (spec.fx or "fire")
            strikeMarkers.syncBeacons(call.markers,call.due,call.responseFrames,spec.danger or spec.radius,style,call.path)
            return
        end
    elseif spec.shots or spec.waves then
        if not due then syncBeacon(m.x,m.y,call.path); return end
        local p=call.route[1]
        call.path=strikePath(p.x,p.y,p.ox,p.oy,spec)
    else
        refreshPath(m.x,m.y,m.ox,m.oy,due)
        if not due then syncBeacon(m.x,m.y,call.path); return end
    end
    local path=call.path
    if not path then closeCall(); report("No clear strike path."); return end
    local strike
    if service==S then
        local rank=NHStore and NHStore.mastery and NHStore.mastery.bombardmentRank() or 0
        strike={project=call.project,rank=rank,
            enemyFactor=NHStore and NHStore.mastery and NHStore.mastery.factorForRank(rank) or 1,
            selfFactor=NHStore and NHStore.mastery and NHStore.mastery.selfDamageFactorForRank(rank) or 1}
    end
    local shot=launchRound(player,path,spec,strike,firstSlot and firstSlot.target)
    if not shot then closeCall(); return end
    if not commit(function(draft)
        return S.pay(draft,call.linkId,call.project)
    end) then
        EntityRemoveComponent(shot.id,shot.component)
        EntityKill(shot.id)
        closeCall()
        return
    end
    if service==S and NHStore and NHStore.mastery then
        NHStore.mastery.bombardmentSpent(pricing[call.project].cost)
    end
    local payload=strike and strikePayloads[strike.project]
    if payload then playSounds(payload.launchSounds,spec.orbital and path.x or path.sx,spec.orbital and path.y or path.sy) end
    if strike and strike.project=="rail_snipe" then spawnRailTrail(path) end
    if spec.orbital and EntityLoad then
        local fx=EntityLoad("mods/noita_hideout/files/projectiles/strike_fx.xml",path.x,path.y)
        if fx and fx~=0 then
            local cfg=EntityGetFirstComponentIncludingDisabled(fx,"VariableStorageComponent","nh_strike_fx")
            if cfg then
                ComponentSetValue2(cfg,"name","fire")
                ComponentSetValue2(cfg,"value_float",44)
                ComponentSetValue2(cfg,"value_string","24")
            end
        end
    end
    if spec.alert then
        shot.alert=spec.alert
        activeZones[#activeZones+1]=shot
    elseif not spec.placed and not spec.orbital then
        airborne=shot
    end
    local schedule=buildSchedule(spec)
    if call.markers and firstSlot then
        strikeMarkers.consume(call.markers,firstSlot.index)
    end
    if #schedule>0 then
        local handoff=call.markers
        call.markers=nil
        if handoff and (schedule[1].newWave or #strikeMarkers.activeSlots(handoff)==0) then
            strikeMarkers.nextWave(handoff,player,schedule[1].waveCount or spec.markers or spec.burst,schedule[1].priority or spec.priority)
        end
        salvo={spec=spec,route=call.route,center=call.center,origin=call.marker,markers=handoff,
            sweep=spec.pattern=="sweep",index=2,step=1,schedule=schedule,strike=strike,
            due=GameGetFrameNum()+schedule[1].delay}
    end
    closeCall()
end

function S.view(state,player)
    if airborne and (GameGetFrameNum()>airborne.expires or not EntityGetIsAlive(airborne.id)) then airborne=nil end
    for i=#activeZones,1,-1 do
        if not EntityGetIsAlive(activeZones[i].id) then table.remove(activeZones,i) end
    end
    if not menu and not call and not airborne and not salvo and #activeZones==0 then return end
    local x,y=EntityGetTransform(player)
    if aboard(x,y) then return end
    local projects=menu and (menu.category==6 and playerProjects or S.projects[menu.category])
    local project=menu and menu.level>=2 and projects[menu.project]
    local status=menu and menu.level>=2 and projectStatus(state,project)
    local payment
    local service=services[project]
    if service then
        if service==mechService then
            if project=="mech_emergency_drop" then
                local minPack=nil
                for _,pk in ipairs(NHMechCatalog and NHMechCatalog.logisticsPacks or {}) do
                    local v=(state.resources and state.resources[pk]) or 0
                    minPack=minPack and math.min(minPack,v) or v
                end
                payment={resource="mech_logistics_40",cost=10,stock=minPack or 0}
            else
                payment={resource="mech_free",cost=0,stock=0,noDigits=true}
            end
        else
            local cost=service==playerDrop and NHEWReinforce.redirectAvailable() and 0 or pricing[project].cost
            payment={resource=service.resource,cost=cost,stock=state.resources[service.resource] or 0}
        end
    end
    local bombardment=menu and menu.category==2 and NHStore and NHStore.mastery
        and NHStore.mastery.bombardmentStatus(state) or nil
    return {menu=menu,projects=projects,projectStatus=status,playerCategory=menu and playersVisible(),
        playerCode=menu and menu.category==6 and menu.level==2 and playerCode or nil,
        call=call,x=x,y=y,payment=payment,airborne=airborne,salvo=salvo,activeZones=activeZones,
        bombardment=bombardment,
        alert=call and patterns[call.project] and patterns[call.project].alert}
end
return S
