-- Area fission resistance stripping and poison burst for the support Fission Rocket Launcher.
-- Scales fission load with Support mastery; skips rolled-back shots and protects allies/owner.
local root="mods/noita_hideout/files/"
local entity=GetUpdatedEntityID()
local shot=EntityGetFirstComponentIncludingDisabled(entity,"ProjectileComponent")
if not shot then return end

local life=ComponentGetValue2(shot,"lifetime")
local onTimeout=ComponentGetValue2(shot,"on_lifetime_out_explode")
if life and life<=0 and not onTimeout then return end

local x,y=EntityGetTransform(entity)
if not x or not DoesWorldExistAt(math.floor(x)-1,math.floor(y)-1,math.ceil(x)+1,math.ceil(y)+1) then return end

local radius=24
local baseLoad=22
if GameCreateCosmeticParticle then
    for i=1,10 do
        local a=i*math.pi/5
        local dx,dy=math.cos(a),math.sin(a)
        GameCreateCosmeticParticle("spark_teal",x,y,1,dx*radius*5,dy*radius*5,0xffa0ff04,0.09,0.17,false,true,true,false,0,0)
    end
end

local owner=ComponentGetValue2(shot,"mWhoShot")
if not owner or owner==0 or not EntityGetIsAlive(owner) then return end

local masteryEffects=dofile_once(root.."mastery_effects.lua")
local shrapnel=dofile_once(root.."shrapnel.lua")
local expEffects=dofile_once(root.."experimental/effects.lua")
local factor=masteryEffects.read(entity)
local load=baseLoad*factor
local rSq=radius*radius
local seen={}

for _,tag in ipairs({"enemy","mortal"}) do
    for _,target in ipairs(EntityGetInRadiusWithTag(x,y,radius+24,tag) or {}) do
        if not seen[target] and target~=owner and EntityGetIsAlive(target) then
            seen[target]=true
            local dSq,tx,ty=shrapnel.distanceSq(x,y,target)
            if dSq<=rSq and shrapnel.clearLine(x,y,tx,ty,dSq) then
                expEffects.fission(target,owner,load)
            end
        end
    end
end
