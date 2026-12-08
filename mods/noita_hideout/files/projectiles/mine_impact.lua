-- Bombardment minelayer (field_mine.xml): Magnetic Storm HE Mine settlement.
-- Dual-radius blast (22 px) + EMP electric shock & brief paralysis + outer HE shrapnel (34 px)
-- + chain detonation of nearby mines, scaled by Bombardment mastery (0% self-damage at Lv30).
local root="mods/noita_hideout/files/"
local entity=GetUpdatedEntityID()
if not EntityGetFirstComponentIncludingDisabled(entity,"ExplosionComponent") then return end

local detonated=false
local dm=EntityGetFirstComponentIncludingDisabled(entity,"DamageModelComponent")
if dm and (ComponentGetValue2(dm,"hp") or 1)<=0 then detonated=true end
if not detonated and EntityGetComponentIncludingDisabled then
    for _,sprite in ipairs(EntityGetComponentIncludingDisabled(entity,"SpriteComponent") or {}) do
        if ComponentGetValue2(sprite,"rect_animation")=="detonate" then
            detonated=true
            break
        end
    end
elseif not detonated then
    local sprite=EntityGetFirstComponentIncludingDisabled(entity,"SpriteComponent")
    if sprite and ComponentGetValue2(sprite,"rect_animation")=="detonate" then detonated=true end
end
if not detonated then return end

local x,y=EntityGetTransform(entity)
if not x or not DoesWorldExistAt(math.floor(x)-1,math.floor(y)-1,math.ceil(x)+1,math.ceil(y)+1) then return end

local owner=(EntityGetWithTag("player_unit") or {})[1] or (EntityGetWithTag("polymorphed_player") or {})[1] or 0
local hasOwner=owner~=0 and EntityGetIsAlive(owner)
local mastery=dofile_once(root.."weapon_mastery.lua")
local rank=mastery.bombardmentRank and mastery.bombardmentRank() or 0
local enemyFactor=mastery.factorForRank and mastery.factorForRank(rank) or 1
local selfFactor=mastery.selfDamageFactorForRank and mastery.selfDamageFactorForRank(rank) or 1

local blastRadius,shrapnelRadius=22,34
local baseBlast,baseShock,baseShrapnel=5.0,3.2,2.8
local msg="$nh_hideout_strike_minelayer"

if GamePlaySound then
    GamePlaySound("data/audio/Desktop/explosion.bank","explosions/electric",x,y)
end
if GameCreateCosmeticParticle then
    for i=1,10 do
        local a=i*math.pi/5
        local dx,dy=math.cos(a),math.sin(a)
        GameCreateCosmeticParticle("spark_electric",x,y,1,dx*140,dy*140,0,0.10,0.22,false,true,true,false,0,30)
    end
end

local shrapnel=dofile_once(root.."shrapnel.lua")
local targets=dofile_once(root.."field_targets.lua")
local multiplayer=ModIsEnabled and ModIsEnabled("quant.ew") or false
local blastSq=blastRadius*blastRadius
local seen={}

local function hitEnemy(target)
    if seen[target] or target==owner or not EntityGetIsAlive(target) then return end
    seen[target]=true
    if not (EntityHasTag(target,"enemy") or targets.livingBody(target)) then return end
    if shrapnel.isFriendly(owner,hasOwner,target,targets) then return end
    if not targets.canAffect(target,multiplayer) then return end
    local model=EntityGetFirstComponent(target,"DamageModelComponent")
    if not model or ComponentGetValue2(model,"hp")<=0 then return end
    local dSq,tx,ty=shrapnel.distanceSq(x,y,target)
    if dSq>blastSq or not shrapnel.clearLine(x,y,tx,ty,dSq) then return end
    local shooter=hasOwner and owner or 0
    EntityInflictDamage(target,baseBlast*enemyFactor,"DAMAGE_EXPLOSION",msg,"NONE",0,0,shooter,tx,ty)
    EntityInflictDamage(target,baseShock*enemyFactor,"DAMAGE_ELECTRICITY",msg,"NONE",0,0,shooter,tx,ty)
    if GetGameEffectLoadTo then
        local shock=GameGetGameEffect and GameGetGameEffect(target,"ELECTROCUTION")
        if shock and shock~=0 then
            local frames=ComponentGetValue2(shock,"frames")
            if frames and frames>=0 and frames<90 then ComponentSetValue2(shock,"frames",90) end
        else
            shock=GetGameEffectLoadTo(target,"ELECTROCUTION",false)
            if shock and shock~=0 then ComponentSetValue2(shock,"frames",90) end
        end
    end
end

for _,tag in ipairs({"enemy","mortal"}) do
    for _,target in ipairs(EntityGetInRadiusWithTag(x,y,blastRadius+24,tag) or {}) do
        hitEnemy(target)
    end
end

-- Chain-detonate neighboring magnetic mines within 44 px.
if EntityGetInRadiusWithTag then
    for _,other in ipairs(EntityGetInRadiusWithTag(x,y,44,"nh_field_mine") or {}) do
        if other~=entity and EntityGetIsAlive(other) then
            local oDm=EntityGetFirstComponentIncludingDisabled(other,"DamageModelComponent")
            if oDm and (ComponentGetValue2(oDm,"hp") or 0)>0 then
                EntityInflictDamage(other,2,"DAMAGE_EXPLOSION",msg,"NONE",0,0,hasOwner and owner or 0,x,y)
            end
        end
    end
end

if hasOwner and selfFactor>0 then
    local dSq,ox,oy=shrapnel.distanceSq(x,y,owner)
    if dSq<=blastSq and shrapnel.clearLine(x,y,ox,oy,dSq) then
        EntityInflictDamage(owner,baseBlast*selfFactor,"DAMAGE_EXPLOSION",msg,"NONE",0,0,owner,ox,oy)
    end
end

shrapnel.detonate({
    x=x,y=y,owner=owner,
    radius=shrapnelRadius,damage=baseShrapnel,profile="he",
    enemyFactor=enemyFactor,selfFactor=selfFactor,selfDamage=baseShrapnel,
    message=msg,
})
