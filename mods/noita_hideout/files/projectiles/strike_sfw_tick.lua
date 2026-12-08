-- Sensor-Fuzed Weapon (SFW) controller: hovers & spins in place sweeping a red sensor cone.
-- The instant its nose aligns with an unobstructed hostile enemy, it ignites its rocket
-- thruster, locks homing onto that target, and accelerates straight into impact.
local root="mods/noita_hideout/files/"
local id=GetUpdatedEntityID()
local sfw=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent","nh_sfw")
if not sfw then return end

local state=ComponentGetValue2(sfw,"value_int") or 0
local x,y=EntityGetTransform(id)
if not x then return end

-- State 2: Ignited rocket sprint! Emit a crisp exhaust spark and let HomingComponent steer.
if state==2 then
    local vel=EntityGetFirstComponentIncludingDisabled(id,"VelocityComponent")
    if vel and GameCreateCosmeticParticle then
        local vx,vy=ComponentGetValue2(vel,"mVelocity")
        local len=math.sqrt(vx*vx+vy*vy)
        if len>1 then
            GameCreateCosmeticParticle("spark_yellow",x-vx/len*5,y-vy/len*5,1,-vx*0.2,-vy*0.2,0,0.08,0.16,false,true,false,true,0,0)
        end
    end
    return
end

local age=(tonumber(ComponentGetValue2(sfw,"name")) or 0)+2
ComponentSetValue2(sfw,"name",tostring(age))

local angle=(ComponentGetValue2(sfw,"value_float") or 0)+(tonumber(ComponentGetValue2(sfw,"value_string")) or 0.18)
ComponentSetValue2(sfw,"value_float",angle)
EntitySetTransform(id,x,y,angle)

local dx,dy=math.cos(angle),math.sin(angle)
-- Lightweight 2-dot red scanner sightline ahead of the spinning warhead.
if GameCreateCosmeticParticle then
    GameCreateCosmeticParticle("spark_red",x+dx*10,y+dy*10,1,dx*60,dy*60,0,0.04,0.07,false,true,true,false,0,0)
    GameCreateCosmeticParticle("spark_red",x+dx*24,y+dy*24,1,dx*40,dy*40,0,0.04,0.06,false,true,true,false,0,0)
end

-- Give submunitions 12 frames (0.2 s) to disperse from carrier before arming sensor ignition.
if age<12 then return end
if state==0 then ComponentSetValue2(sfw,"value_int",1) end

local shot=EntityGetFirstComponentIncludingDisabled(id,"ProjectileComponent")
if not shot then return end
local owner=ComponentGetValue2(shot,"mWhoShot")
local hasOwner=owner and owner~=0 and EntityGetIsAlive(owner)
local targets=dofile_once(root.."field_targets.lua")
local shrapnel=dofile_once(root.."shrapnel.lua")

local bestTarget,bestDistSq,bestTx,bestTy
local coneCos=math.cos(0.32) -- ~18.3 degree half-cone alignment ahead of the spinning nose
for _,target in ipairs(EntityGetInRadiusWithTag(x,y,170,"enemy") or {}) do
    if target~=owner and EntityGetIsAlive(target) and not shrapnel.isFriendly(owner,hasOwner,target,targets) then
        local model=EntityGetFirstComponent(target,"DamageModelComponent")
        if model and ComponentGetValue2(model,"hp")>0 then
            local tx,ty
            if EntityGetFirstHitboxCenter then tx,ty=EntityGetFirstHitboxCenter(target) end
            if not tx then tx,ty=EntityGetTransform(target) end
            if tx then
                local rx,ry=tx-x,ty-y
                local dSq=rx*rx+ry*ry
                if dSq>1 and dSq<=170*170 then
                    local dist=math.sqrt(dSq)
                    local dot=(rx*dx+ry*dy)/dist
                    if dot>=coneCos and (not bestDistSq or dSq<bestDistSq) then
                        if not RaytraceSurfaces or not RaytraceSurfaces(x,y,tx,ty) then
                            bestTarget,bestDistSq,bestTx,bestTy=target,dSq,tx,ty
                        end
                    end
                end
            end
        end
    end
end

if not bestTarget then return end

-- Target aligned in sensor cone! Ignite rocket motor and sprint straight at target.
ComponentSetValue2(sfw,"value_int",2)
local rx,ry=bestTx-x,bestTy-y
local dist=math.max(1,math.sqrt(rx*rx+ry*ry))
local ux,uy=rx/dist,ry/dist
local aimAngle=math.atan2(uy,ux)
EntitySetTransform(id,x,y,aimAngle)

local vel=EntityGetFirstComponentIncludingDisabled(id,"VelocityComponent")
if vel then
    ComponentSetValue2(vel,"air_friction",-2.2)
    ComponentSetValue2(vel,"terminal_velocity",680)
    ComponentSetValue2(vel,"mVelocity",ux*360,uy*360)
end
ComponentSetValue2(shot,"velocity_sets_rotation",true)
local curLife=ComponentGetValue2(shot,"lifetime") or 60
ComponentSetValue2(shot,"lifetime",math.min(curLife,48))

if EntityAddComponent2 then
    EntityAddComponent2(id,"HomingComponent",{
        target_tag="nh_sfw_no_auto",
        predefined_target=bestTarget,
        detect_distance=220,
        homing_targeting_coeff=65,
        homing_velocity_multiplier=1,
    })
end
if GamePlaySound then
    GamePlaySound("data/audio/Desktop/misc.bank","game_effect/teleport/tick",x,y)
    GamePlaySound("data/audio/Desktop/projectiles.bank","projectiles/rocket/create",x,y)
end
if GameCreateCosmeticParticle then
    for i=1,6 do
        local spread=(i-3.5)*0.22
        local c,s=math.cos(spread),math.sin(spread)
        local bx,by=-(ux*c-uy*s),-(ux*s+uy*c)
        GameCreateCosmeticParticle("spark_white",x+bx*4,y+by*4,1,bx*140,by*140,0,0.09,0.18,false,true,false,true,0,20)
    end
end
