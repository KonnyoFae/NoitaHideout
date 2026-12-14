-- Orbital Laser (3-star bombardment): 7-second continuous Hammer-of-Dawn pillar.
-- Smoothly tracks the heaviest hostile enemy in range, deals composite SLICE+FIRE+DRILL
-- damage + shield drain + slow molten terrain cutting, and obeys Bombardment mastery Lv30 0% self-damage.
local root="mods/noita_hideout/files/"
local id=GetUpdatedEntityID()
local state=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent","nh_orbital_state")
if not state then return end

local age=(tonumber(ComponentGetValue2(state,"name")) or 0)+1
ComponentSetValue2(state,"name",tostring(age))

local x,y=EntityGetTransform(id)
if not x or not DoesWorldExistAt(math.floor(x)-1,math.floor(y)-1,math.ceil(x)+1,math.ceil(y)+1) then return end

local owner=ComponentGetValue2(state,"value_int") or 0
local hasOwner=owner~=0 and EntityGetIsAlive(owner)
local targetId=math.floor(tonumber(ComponentGetValue2(state,"value_float")) or 0)

local masteryEffects=dofile_once(root.."mastery_effects.lua")
local enemyFactor,selfFactor=masteryEffects.readStrike(id)
local targets=dofile_once(root.."field_targets.lua")
local shrapnel=dofile_once(root.."shrapnel.lua")
local multiplayer=ModIsEnabled and ModIsEnabled("quant.ew") or false

local function validEnemy(eid)
    if not eid or eid==0 or eid==owner or not EntityGetIsAlive(eid) then return end
    if not (EntityHasTag(eid,"enemy") or targets.livingBody(eid)) then return end
    if shrapnel.isFriendly(owner,hasOwner,eid,targets) then return end
    local dm=EntityGetFirstComponent(eid,"DamageModelComponent")
    if not dm or ComponentGetValue2(dm,"hp")<=0 then return end
    local tx,ty
    if EntityGetFirstHitboxCenter then tx,ty=EntityGetFirstHitboxCenter(eid) end
    if not tx then tx,ty=EntityGetTransform(eid) end
    if not tx or not DoesWorldExistAt(math.floor(tx)-1,math.floor(ty)-1,math.ceil(tx)+1,math.ceil(ty)+1) then return end
    local dSq=(tx-x)^2+(ty-y)^2
    if dSq>220*220 then return end
    local maxHp=ComponentGetValue2(dm,"max_hp") or ComponentGetValue2(dm,"hp") or 0
    return tx,ty,maxHp,dSq
end

-- Reacquire heaviest enemy in 220 px every 6 frames or when current target dies.
local tx,ty=validEnemy(targetId)
if not tx or age%6==1 then
    local bestId,bestHp,bestDistSq,bx,by
    for _,cand in ipairs(EntityGetInRadiusWithTag(x,y,220,"enemy") or {}) do
        local cx,cy,hp,dSq=validEnemy(cand)
        if cx and (not bestId or hp>bestHp or (hp==bestHp and dSq<bestDistSq)) then
            bestId,bestHp,bestDistSq,bx,by=cand,hp,dSq,cx,cy
        end
    end
    if bestId then
        targetId,tx,ty=bestId,bx,by
        ComponentSetValue2(state,"value_float",bestId)
    elseif not tx then
        targetId=0
        ComponentSetValue2(state,"value_float",0)
    end
end

-- Smooth orbital tracking slew (~96 px/sec).
if tx and ty then
    local dx,dy=tx-x,ty-y
    local dist=math.sqrt(dx*dx+dy*dy)
    local step=1.6
    if dist>step then
        x,y=x+dx/dist*step,y+dy/dist*step
    else
        x,y=tx,ty
    end
    EntitySetTransform(id,x,y)
end

-- Visual pillar pulse + smooth fade-in (12 frames) & fade-out (24 frames).
local fadeIn=math.min(1,age/12)
local fadeOut=math.min(1,math.max(0,(420-age)/24))
local envelope=fadeIn*fadeOut
local beam=EntityGetFirstComponentIncludingDisabled(id,"SpriteComponent","nh_orbital_beam")
if beam then
    local pulse=0.88+0.18*math.sin(age*0.45)
    ComponentSetValue2(beam,"special_scale_x",math.max(0.08,pulse*envelope))
    ComponentSetValue2(beam,"special_scale_y",260/64)
    ComponentSetValue2(beam,"alpha",0.94*envelope)
    if EntityRefreshSprite then EntityRefreshSprite(id,beam) end
end
local light=EntityGetFirstComponentIncludingDisabled(id,"LightComponent","nh_orbital_light")
if light then
    ComponentSetValue2(light,"radius",math.floor(95*envelope))
end

if GameCreateCosmeticParticle and age%2==0 and envelope>0.15 then
    local dir=(age%4==0) and 1 or -1
    GameCreateCosmeticParticle("spark_yellow",x+dir*4,y-2,1,dir*75,-65,0,0.12,0.26,false,true,true,true,0,120)
    GameCreateCosmeticParticle("fire",x-dir*3,y-3,1,-dir*30,-48,0,0.12,0.22,false,true,false,true,0,-10)
end

-- Settle high-energy beam damage & shield drain every 6 frames (10 ticks/sec).
if age%6==0 and envelope>0.15 then
    local msg="$nh_hideout_strike_orbital_laser"
    local shooter=hasOwner and owner or 0
    local seen={}
    local function inBeam(ex,ey,halfW,halfH)
        return math.abs(ex-x)<=16+halfW and ey<=y+18+halfH and ey>=y-240-halfH
    end
    for _,tag in ipairs({"enemy","mortal"}) do
        for _,target in ipairs(EntityGetInRadiusWithTag(x,y-80,180,tag) or {}) do
            if not seen[target] and target~=owner and EntityGetIsAlive(target) then
                seen[target]=true
                if (EntityHasTag(target,"enemy") or targets.livingBody(target))
                    and not shrapnel.isFriendly(owner,hasOwner,target,targets)
                    and targets.canAffect(target,multiplayer) then
                    local dm=EntityGetFirstComponent(target,"DamageModelComponent")
                    if dm and ComponentGetValue2(dm,"hp")>0 then
                        local ex,ey
                        if EntityGetFirstHitboxCenter then ex,ey=EntityGetFirstHitboxCenter(target) end
                        if not ex then ex,ey=EntityGetTransform(target) end
                        local box=EntityGetFirstComponent(target,"HitboxComponent")
                        local hw,hh=4,4
                        if box then
                            hw=(ComponentGetValue2(box,"aabb_max_x")-ComponentGetValue2(box,"aabb_min_x"))*0.5
                            hh=(ComponentGetValue2(box,"aabb_max_y")-ComponentGetValue2(box,"aabb_min_y"))*0.5
                        end
                        if ex and inBeam(ex,ey,hw,hh) then
                            local fb=NHCombatFeedback or (dofile_once or dofile)(root.."combat_feedback.lua")
                            if fb and fb.watch then fb.watch(target) end
                            EntityInflictDamage(target,0.8*enemyFactor,"DAMAGE_SLICE",msg,"NONE",0,0,shooter,ex,ey)
                            EntityInflictDamage(target,0.6*enemyFactor,"DAMAGE_FIRE",msg,"NONE",0,0,shooter,ex,ey)
                            EntityInflictDamage(target,0.6*enemyFactor,"DAMAGE_DRILL",msg,"NONE",0,0,shooter,ex,ey)
                        end
                    end
                end
            end
        end
    end
    if EntityGetInRadiusWithTag then
        for _,sid in ipairs(EntityGetInRadiusWithTag(x,y-40,110,"energy_shield") or {}) do
            local host=EntityGetRootEntity(sid)
            local shield=EntityGetFirstComponent(sid,"EnergyShieldComponent")
            if shield and not shrapnel.isFriendly(owner,hasOwner,host,targets) then
                local sx,sy=EntityGetTransform(sid)
                if sx and inBeam(sx,sy,12,12) then
                    local energy=ComponentGetValue2(shield,"energy")
                    if energy and energy>0 then ComponentSetValue2(shield,"energy",math.max(0,energy-0.35)) end
                end
            end
        end
    end
    if hasOwner and selfFactor>0 then
        local ox,oy
        if EntityGetFirstHitboxCenter then ox,oy=EntityGetFirstHitboxCenter(owner) end
        if not ox then ox,oy=EntityGetTransform(owner) end
        if ox and inBeam(ox,oy,4,6) then
            EntityInflictDamage(owner,0.6*selfFactor,"DAMAGE_FIRE",msg,"NONE",0,0,owner,ox,oy)
            EntityInflictDamage(owner,0.4*selfFactor,"DAMAGE_SLICE",msg,"NONE",0,0,owner,ox,oy)
        end
    end
    if GameScreenshake and age%18==0 then GameScreenshake(4,x,y) end
end

-- Slowly melt a vertical trench at the beam's impact point every 12 frames.
if age%12==0 and envelope>0.2 and EntityLoad then
    EntityLoad(root.."projectiles/strike_laser_scorch.xml",x,y)
end
