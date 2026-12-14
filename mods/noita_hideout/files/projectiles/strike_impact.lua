-- Unified bombardment dual-radius blast + shrapnel settlement:
-- 1) Spawns shockwave ring & cosmetic afterglow covering outer shrapnel radius.
-- 2) Applies enemyFactor-scaled main blast inside blastRadius (and optional shield drain).
-- 3) Applies unscaled selfBlast * selfFactor only to the caller inside blastRadius (0% at Lv30).
-- 4) Invokes shrapnel.detonate over the wider outer radius (wall-occluded, distance-attenuated).
local root="mods/noita_hideout/files/"
local entity=GetUpdatedEntityID()
local shot=EntityGetFirstComponentIncludingDisabled(entity,"ProjectileComponent")
-- A cancelled or rolled-back projectile removes ProjectileComponent before EntityKill.
if not shot then return end

local masteryEffects=dofile_once(root.."mastery_effects.lua")
local enemyFactor,selfFactor,project=masteryEffects.readStrike(entity)
if not project or project=="" then return end
local payloads=dofile_once(root.."strike_payloads.lua")
local payload=payloads[project]
if not payload then return end

local x,y=EntityGetTransform(entity)
if not x or not DoesWorldExistAt(math.floor(x)-1,math.floor(y)-1,math.ceil(x)+1,math.ceil(y)+1) then return end

local outerRadius=payload.radius or 24
local blastRadius=payload.blastRadius or outerRadius
local msg="$nh_hideout_strike_"..project
if GamePlaySound and payload.impactSounds then
    for _,cue in ipairs(payload.impactSounds) do
        GamePlaySound(cue[1],cue[2],x,y)
    end
end
local fx=EntityLoad(root.."projectiles/strike_fx.xml",x,y)
if fx and fx~=0 then
    local cfg=EntityGetFirstComponentIncludingDisabled(fx,"VariableStorageComponent","nh_strike_fx")
    if cfg then
        ComponentSetValue2(cfg,"name",payload.fx or "fire")
        ComponentSetValue2(cfg,"value_float",outerRadius)
        ComponentSetValue2(cfg,"value_string",tostring(payload.shake or 14))
    end
end

local owner=ComponentGetValue2(shot,"mWhoShot")
local hasOwner=owner and owner~=0 and EntityGetIsAlive(owner)
local targets=dofile_once(root.."field_targets.lua")
local shrapnel=dofile_once(root.."shrapnel.lua")
local multiplayer=ModIsEnabled and ModIsEnabled("quant.ew") or false

if payload.shieldDrain and payload.shieldDrain>0 and EntityGetInRadiusWithTag then
    for _,sid in ipairs(EntityGetInRadiusWithTag(x,y,outerRadius+16,"energy_shield") or {}) do
        local host=EntityGetRootEntity(sid)
        local shield=EntityGetFirstComponent(sid,"EnergyShieldComponent")
        if shield and not shrapnel.isFriendly(owner,hasOwner,host,targets) then
            local energy=ComponentGetValue2(shield,"energy")
            if energy and energy>0 then
                ComponentSetValue2(shield,"energy",math.max(0,energy-payload.shieldDrain))
            end
        end
    end
end

local blastSq=blastRadius*blastRadius
local seen={}
local function checkEnemy(target)
    if seen[target] or target==owner or not EntityGetIsAlive(target) then return end
    seen[target]=true
    if not (EntityHasTag(target,"enemy") or targets.livingBody(target)) then return end
    if shrapnel.isFriendly(owner,hasOwner,target,targets) then return end
    if not targets.canAffect(target,multiplayer) then return end
    local model=EntityGetFirstComponent(target,"DamageModelComponent")
    if not model or ComponentGetValue2(model,"hp")<=0 then return end
    local dSq,tx,ty=shrapnel.distanceSq(x,y,target)
    if dSq>blastSq or not shrapnel.clearLine(x,y,tx,ty,dSq) then return end
    local fb=NHCombatFeedback or (dofile_once or dofile)(root.."combat_feedback.lua")
    if fb and fb.watch then fb.watch(target) end
    for _,hit in ipairs(payload.hits or {}) do
        local amount=hit.amount*enemyFactor
        if amount>0 then
            EntityInflictDamage(target,amount,hit.type,msg,"NONE",0,0,hasOwner and owner or 0,tx,ty)
        end
    end
end

for _,tag in ipairs({"enemy","mortal"}) do
    for _,target in ipairs(EntityGetInRadiusWithTag(x,y,blastRadius+24,tag) or {}) do
        checkEnemy(target)
    end
end

-- Caller self-damage strictly uses the unscaled base blast multiplied by selfFactor (0% at Lv30).
if hasOwner and selfFactor>0 and payload.selfBlast and payload.selfBlast>0 then
    local dSq,ox,oy=shrapnel.distanceSq(x,y,owner)
    if dSq<=blastSq and shrapnel.clearLine(x,y,ox,oy,dSq) then
        local selfAmount=payload.selfBlast*selfFactor
        if selfAmount>0 then
            EntityInflictDamage(owner,selfAmount,"DAMAGE_EXPLOSION",msg,"NONE",0,0,owner,ox,oy)
        end
    end
end

if payload.shrapnel and payload.shrapnel.damage and payload.shrapnel.damage>0 then
    shrapnel.detonate({
        x=x,y=y,owner=owner,
        radius=outerRadius,
        damage=payload.shrapnel.damage,
        profile=payload.shrapnel.profile or "he",
        enemyFactor=enemyFactor,
        selfFactor=selfFactor,
        selfDamage=payload.shrapnel.selfDamage or payload.shrapnel.damage,
        message=msg,
    })
end

if payload.fission and payload.fission.load and payload.fission.load>0 then
    local fRadius=payload.fission.radius or outerRadius
    local fSq=fRadius*fRadius
    if GameCreateCosmeticParticle then
        for i=1,12 do
            local a=i*math.pi/6
            local dx,dy=math.cos(a),math.sin(a)
            GameCreateCosmeticParticle("spark_teal",x,y,1,dx*fRadius*5,dy*fRadius*5,0xffa0ff04,0.10,0.20,false,true,true,false,0,0)
        end
    end
    if hasOwner then
        local expEffects=dofile_once(root.."experimental/effects.lua")
        local fSeen={}
        for _,tag in ipairs({"enemy","mortal"}) do
            for _,target in ipairs(EntityGetInRadiusWithTag(x,y,fRadius+24,tag) or {}) do
                if not fSeen[target] and target~=owner and EntityGetIsAlive(target) then
                    fSeen[target]=true
                    local dSq,tx,ty=shrapnel.distanceSq(x,y,target)
                    if dSq<=fSq and shrapnel.clearLine(x,y,tx,ty,dSq) then
                        expEffects.fission(target,owner,payload.fission.load*enemyFactor)
                    end
                end
            end
        end
    end
end
