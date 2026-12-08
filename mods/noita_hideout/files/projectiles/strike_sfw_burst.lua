-- Airburst carrier dispersal for Missile Barrage: deploys 4 spinning Sensor-Fuzed
-- Weapons (SFW) into open air around the detonation point, inheriting bombardment mastery.
local root="mods/noita_hideout/files/"
local entity=GetUpdatedEntityID()
local shot=EntityGetFirstComponentIncludingDisabled(entity,"ProjectileComponent")
if not shot then return end

local x,y=EntityGetTransform(entity)
if not x or not DoesWorldExistAt(math.floor(x)-1,math.floor(y)-1,math.ceil(x)+1,math.ceil(y)+1) then return end

local masteryEffects=dofile_once(root.."mastery_effects.lua")
local enemyFactor,selfFactor=masteryEffects.readStrike(entity)
local owner=ComponentGetValue2(shot,"mWhoShot")
local herd=ComponentGetValue2(shot,"mShooterHerdId")

if GamePlaySound then
    GamePlaySound("data/audio/Desktop/explosion.bank","explosions/magic_rocket_big",x,y)
    GamePlaySound("data/audio/Desktop/explosion.bank","explosions/propane_tank",x,y)
end
local fx=EntityLoad(root.."projectiles/strike_fx.xml",x,y)
if fx and fx~=0 then
    local cfg=EntityGetFirstComponentIncludingDisabled(fx,"VariableStorageComponent","nh_strike_fx")
    if cfg then
        ComponentSetValue2(cfg,"name","fire")
        ComponentSetValue2(cfg,"value_float",34)
        ComponentSetValue2(cfg,"value_string","14")
    end
end

-- Step slightly away from immediate impact wall so submunitions disperse cleanly into air.
local sx,sy=x,y
local vel=EntityGetFirstComponentIncludingDisabled(entity,"VelocityComponent")
if vel then
    local vx,vy=ComponentGetValue2(vel,"mVelocity")
    if vx*vx+vy*vy<0.01 then vx,vy=ComponentGetValue2(vel,"mPrevVelocity") end
    local len=math.sqrt(vx*vx+vy*vy)
    if len>1 then
        local bx,by=x-vx/len*8,y-vy/len*8
        if not RaytraceSurfaces or not RaytraceSurfaces(x,y,bx,by) then sx,sy=bx,by end
    end
end

local baseSeed=((math.floor(x)*19+math.floor(y)*37)%360)*math.pi/180
for i=1,4 do
    local dirAngle=baseSeed+(i-1)*(math.pi*0.5)+((i%2==0) and 0.14 or -0.14)
    local dx,dy=math.cos(dirAngle),math.sin(dirAngle)
    local px,py=sx+dx*6,sy+dy*6
    if RaytraceSurfaces and RaytraceSurfaces(sx,sy,px,py) then px,py=sx,sy end
    local sub=EntityLoad(root.."projectiles/strike_submunition.xml",px,py)
    if sub and sub~=0 then
        local sShot=EntityGetFirstComponentIncludingDisabled(sub,"ProjectileComponent")
        local sVel=EntityGetFirstComponentIncludingDisabled(sub,"VelocityComponent")
        if sShot and sVel then
            ComponentSetValue2(sShot,"mWhoShot",owner or 0)
            if herd then ComponentSetValue2(sShot,"mShooterHerdId",herd) end
            local baseDirect=ComponentGetValue2(sShot,"damage") or 16
            ComponentSetValue2(sShot,"damage",baseDirect*enemyFactor)
            local speed=68+(i%2)*24
            ComponentSetValue2(sVel,"mVelocity",dx*speed,dy*speed-12)
            local sfw=EntityGetFirstComponentIncludingDisabled(sub,"VariableStorageComponent","nh_sfw")
            if sfw then
                ComponentSetValue2(sfw,"value_int",0)
                ComponentSetValue2(sfw,"value_float",dirAngle)
                ComponentSetValue2(sfw,"value_string",tostring((i%2==0 and 1 or -1)*0.18))
            end
            if EntityAddComponent2 then
                masteryEffects.rememberStrike(sub,enemyFactor,selfFactor,"sfw_submunition")
                if enemyFactor~=1 then masteryEffects.remember(sub,enemyFactor) end
            end
        end
    end
end
