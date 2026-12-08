-- Dynamic tracking marker manager for bombardment calls and active salvos.
-- Spawns N markers in the designated zone that continuously follow living hostile
-- enemies: distinct targets first when enough enemies are present, and evenly
-- stacked onto surviving enemies when fewer enemies are in range.
local M={}
local root="mods/noita_hideout/files/"
local targets=dofile(root.."field_targets.lua")

local function isFriendly(owner,id,targets)
    if id==owner then return true end
    if owner and owner~=0 and EntityGetIsAlive(owner) and GameGetGameEffectCount and EntityGetHerdRelationSafe then
        return targets.friendly(owner,id)
    end
    return EntityHasTag(id,"player_unit") or EntityHasTag(id,"polymorphed_player")
        or EntityHasTag(id,"noita_hideout_companion") or EntityHasTag(id,"nh_deployed_turret")
        or EntityHasTag(id,"nh_reinforcement") or EntityHasTag(id,"nh_decoy") or EntityHasTag(id,"summon_player")
end

local function aliveHostile(id,owner,targets,cx,cy,limitSq)
    if not id or id==0 or not EntityGetIsAlive(id) then return end
    if not (EntityHasTag(id,"enemy") or targets.livingBody(id)) then return end
    if isFriendly(owner,id,targets) then return end
    local model=EntityGetFirstComponentIncludingDisabled(id,"DamageModelComponent")
    local hp=model and ComponentGetValue2(model,"hp")
    if model and (not hp or hp<=0) then return end
    local x,y
    if EntityGetFirstHitboxCenter then x,y=EntityGetFirstHitboxCenter(id) end
    if not x and EntityGetTransform then x,y=EntityGetTransform(id) end
    if not x or not y then return end
    if DoesWorldExistAt and not DoesWorldExistAt(math.floor(x)-1,math.floor(y)-1,math.ceil(x)+1,math.ceil(y)+1) then return end
    local distSq=(x-cx)^2+(y-cy)^2
    if limitSq and distSq>limitSq then return end
    local maxHp=model and ComponentGetValue2(model,"max_hp") or hp or 0
    return x,y,hp or 0,maxHp,distSq
end

local function buildFallbackPoints(cx,cy,ox,oy,count,spread,seed)
    local points={{x=cx,y=cy,ox=ox or 0,oy=oy or 0}}
    if count<=1 then return points end
    local s=(seed or 1)%2147483646+1
    local function nextRand()
        s=(s*48271)%2147483647
        return s/2147483647
    end
    local rMax=math.max(12,spread or 36)
    local ring=count-1
    for i=1,ring do
        local angle=(i-1+0.25+0.5*nextRand())*2*math.pi/ring
        local r=rMax*(0.38+0.55*math.sqrt(nextRand()))
        points[i+1]={x=cx+math.cos(angle)*r,y=cy+math.sin(angle)*r,ox=0,oy=0}
    end
    return points
end

function M.create(cx,cy,ox,oy,spec,seed,owner)
    local count=math.max(1,spec.markers or 1)
    local acquire=spec.acquireRadius or 96
    local chase=spec.chaseRadius or (acquire+50)
    local fallbacks=buildFallbackPoints(cx,cy,ox,oy,count,spec.fallbackSpread or spec.spread or math.floor(acquire*0.48),seed)
    local slots={}
    for i=1,count do
        local f=fallbacks[i]
        slots[i]={
            index=i,
            x=f.x,y=f.y,
            fx=f.x,fy=f.y,
            ox=f.ox,oy=f.oy,
            target=nil,
            stackIndex=1,stackTotal=1,
            spent=false,
            beacon=nil,
        }
    end
    local group={
        cx=cx,cy=cy,ox=ox or 0,oy=oy or 0,
        count=count,
        acquire=acquire,
        chase=chase,
        priority=spec.priority or "nearest",
        slots=slots,
    }
    M.update(group,owner)
    return group
end

function M.recenter(group,cx,cy,ox,oy,spec,seed,owner)
    if not group then return M.create(cx,cy,ox,oy,spec,seed,owner) end
    group.cx,group.cy,group.ox,group.oy=cx,cy,ox or 0,oy or 0
    local fallbacks=buildFallbackPoints(cx,cy,ox,oy,group.count,spec.fallbackSpread or spec.spread or math.floor(group.acquire*0.48),seed)
    for i,slot in ipairs(group.slots) do
        local f=fallbacks[i]
        slot.fx,slot.fy=f.x,f.y
        if not slot.target then
            slot.x,slot.y,slot.ox,slot.oy=f.x,f.y,f.ox,f.oy
        end
    end
    M.update(group,owner)
    return group
end

function M.update(group,owner)
    if not group then return end
    local cx,cy=group.cx,group.cy
    local chaseSq=group.chase*group.chase
    local acquireSq=group.acquire*group.acquire
    local active={}
    for _,slot in ipairs(group.slots) do
        if not slot.spent then active[#active+1]=slot end
    end
    if #active==0 then return end

    local liveInfo={}
    local assigned={}
    for _,slot in ipairs(active) do
        if slot.target then
            local tx,ty,hp,maxHp,dSq=aliveHostile(slot.target,owner,targets,cx,cy,chaseSq)
            if tx then
                liveInfo[slot.target]={id=slot.target,x=tx,y=ty,hp=hp,maxHp=maxHp,distSq=dSq}
                assigned[slot.target]=(assigned[slot.target] or 0)+1
            else
                slot.target=nil
            end
        end
    end

    local candidates={}
    local seen={}
    if EntityGetInRadiusWithTag then
        for _,id in ipairs(EntityGetInRadiusWithTag(cx,cy,group.acquire,"enemy") or {}) do
            if not seen[id] then
                seen[id]=true
                local tx,ty,hp,maxHp,dSq=aliveHostile(id,owner,targets,cx,cy,acquireSq)
                if tx then
                    local info={id=id,x=tx,y=ty,hp=hp,maxHp=maxHp,distSq=dSq}
                    liveInfo[id]=info
                    candidates[#candidates+1]=info
                end
            end
        end
    end

    local heaviest=group.priority=="heaviest"
    table.sort(candidates,function(a,b)
        if heaviest then
            if a.maxHp~=b.maxHp then return a.maxHp>b.maxHp end
            if a.hp~=b.hp then return a.hp>b.hp end
        end
        if a.distSq~=b.distSq then return a.distSq<b.distSq end
        return a.id<b.id
    end)

    -- 1) Rebalance excess stacked locks onto any newly entered, unlocked enemies.
    if #candidates>0 then
        for _,cand in ipairs(candidates) do
            if (assigned[cand.id] or 0)==0 then
                local donor
                local maxStack=1
                for _,slot in ipairs(active) do
                    if slot.target and (assigned[slot.target] or 0)>maxStack then
                        maxStack=assigned[slot.target]
                        donor=slot
                    end
                end
                if donor then
                    assigned[donor.target]=assigned[donor.target]-1
                    donor.target=cand.id
                    assigned[cand.id]=1
                end
            end
        end

        -- 2) Assign every unlocked marker: distinct enemy first, then stack evenly on survivors.
        for _,slot in ipairs(active) do
            if not slot.target then
                local chosen
                local lowestCount=math.huge
                for _,cand in ipairs(candidates) do
                    local c=assigned[cand.id] or 0
                    if c<lowestCount then
                        lowestCount=c
                        chosen=cand
                        if c==0 then break end
                    end
                end
                if chosen then
                    slot.target=chosen.id
                    assigned[chosen.id]=(assigned[chosen.id] or 0)+1
                end
            end
        end
    end

    -- 3) Refresh marker world coordinates and stacked-lock visual offsets.
    local stackCursor={}
    for _,slot in ipairs(active) do
        local info=slot.target and liveInfo[slot.target]
        if info then
            slot.x,slot.y,slot.ox,slot.oy=info.x,info.y,0,0
            local total=assigned[slot.target] or 1
            local idx=(stackCursor[slot.target] or 0)+1
            stackCursor[slot.target]=idx
            slot.stackIndex,slot.stackTotal=idx,total
        else
            slot.target=nil
            slot.stackIndex,slot.stackTotal=1,1
        end
    end
end

function M.activeSlots(group)
    local out={}
    if not group then return out end
    for _,slot in ipairs(group.slots) do
        if not slot.spent then out[#out+1]=slot end
    end
    return out
end

function M.peek(group,index)
    if not group then return end
    local slot=index and group.slots[index]
    if slot and not slot.spent then return slot end
    for _,s in ipairs(group.slots) do
        if not s.spent then return s end
    end
    return group.slots[1]
end

function M.consume(group,index)
    local slot=M.peek(group,index)
    if not slot then return end
    slot.spent=true
    if slot.beacon and EntityGetIsAlive and EntityGetIsAlive(slot.beacon)
        and EntityHasTag and EntityHasTag(slot.beacon,"nh_strike_beacon") then
        EntityKill(slot.beacon)
    end
    slot.beacon=nil
    return slot
end

function M.clearBeacons(group)
    if not group then return end
    for _,slot in ipairs(group.slots) do
        if slot.beacon and EntityGetIsAlive and EntityGetIsAlive(slot.beacon)
            and EntityHasTag and EntityHasTag(slot.beacon,"nh_strike_beacon") then
            EntityKill(slot.beacon)
        end
        slot.beacon=nil
    end
end

-- Refresh markers for the next salvo wave or finisher round: clears old beacons,
-- reactivates `count` slots (dropping dead targets and re-acquiring surviving enemies).
function M.nextWave(group,owner,count,priority)
    if not group then return end
    M.clearBeacons(group)
    local targetCount=math.max(1,count or group.count)
    if priority then group.priority=priority end
    group.wave=(group.wave or 1)+1
    local fallbacks=buildFallbackPoints(group.cx,group.cy,group.ox,group.oy,targetCount,
        math.floor(group.acquire*0.48),(group.wave*7919)%2147483646+1)
    local slots={}
    for i=1,targetCount do
        local f=fallbacks[i]
        slots[i]={
            index=i,
            x=f.x,y=f.y,
            fx=f.x,fy=f.y,
            ox=f.ox,oy=f.oy,
            target=nil,
            stackIndex=1,stackTotal=1,
            spent=false,
            beacon=nil,
        }
    end
    group.count=targetCount
    group.slots=slots
    M.update(group,owner)
end

local function killBeacon(slot)
    if slot.beacon and EntityGetIsAlive and EntityGetIsAlive(slot.beacon)
        and EntityHasTag and EntityHasTag(slot.beacon,"nh_strike_beacon") then
        EntityKill(slot.beacon)
    end
    slot.beacon=nil
end

function M.syncBeacons(group,due,totalFrames,radius,style,leadPath)
    if not group then return end
    local primaryAlive=false
    local seenTargets={}
    for _,slot in ipairs(group.slots) do
        if slot.spent then
            killBeacon(slot)
        elseif slot.target and seenTargets[slot.target] then
            -- Deduplicate stacked locks: one glowing beacon per locked enemy avoids redundant lights/particles.
            killBeacon(slot)
        else
            if slot.target then seenTargets[slot.target]=true end
            local bx,by=slot.x,slot.y
            if not slot.beacon or not EntityGetIsAlive(slot.beacon) or not EntityHasTag(slot.beacon,"nh_strike_beacon") then
                if EntityLoad then
                    local id=EntityLoad(root.."strike_beacon.xml",bx,by)
                    if id and id~=0 and EntityHasTag(id,"nh_strike_beacon") then
                        local data=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent","nh_beacon_data")
                        if data then
                            ComponentSetValue2(data,"name",style or "fire")
                            ComponentSetValue2(data,"value_int",due or 0)
                            ComponentSetValue2(data,"value_float",math.min(radius or 28,28))
                            ComponentSetValue2(data,"value_string",tostring(math.max(1,totalFrames or 90)))
                        end
                        local port=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent","nh_beacon_port")
                        if port then
                            -- Only the first active beacon during queued countdown emits the 0.5 s pre-launch cue.
                            if primaryAlive or not leadPath then
                                ComponentSetValue2(port,"value_int",1)
                            else
                                ComponentSetValue2(port,"value_float",leadPath.sx)
                                ComponentSetValue2(port,"value_string",tostring(leadPath.sy))
                            end
                        end
                        slot.beacon=id
                    end
                end
            else
                if EntitySetTransform then EntitySetTransform(slot.beacon,bx,by) end
                if not primaryAlive and leadPath then
                    local port=EntityGetFirstComponentIncludingDisabled(slot.beacon,"VariableStorageComponent","nh_beacon_port")
                    if port then
                        ComponentSetValue2(port,"value_float",leadPath.sx)
                        ComponentSetValue2(port,"value_string",tostring(leadPath.sy))
                    end
                end
            end
            if slot.beacon then primaryAlive=true end
        end
    end
end

return M
