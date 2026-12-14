-- Unified geometric shrapnel engine shared by bombardments, mines, support weapons,
-- workshop firearms, patrol drones, bow/staff payloads, and reinforcement turrets.
-- Delivers wall-occluded, distance-attenuated additive DAMAGE_SLICE + DAMAGE_DRILL
-- plus wall-colliding metallic spark particles without spawning physical sub-entities.
local M={}
local root="mods/noita_hideout/files/"

M.profiles={
    he={slice=0.60,drill=0.40,spark="spark_yellow"},
    ap={slice=0.35,drill=0.65,spark="spark_white"},
    plasma={slice=0.35,drill=0.65,spark="spark_blue"},
    fission={slice=0.35,drill=0.65,spark="spark_teal"},
}

-- Core zone (0-40% of shrapnel radius) takes full shrapnel; outer band (40%-100%)
-- attenuates linearly from 100% down to 30%.
function M.falloff(dist,radius)
    if not radius or radius<=0 or dist>radius then return 0 end
    local core=radius*0.4
    if dist<=core then return 1 end
    return 1-0.7*((dist-core)/(radius-core))
end

function M.distanceSq(x,y,target)
    local tx,ty
    if EntityGetFirstHitboxCenter then tx,ty=EntityGetFirstHitboxCenter(target) end
    if not tx and EntityGetTransform then tx,ty=EntityGetTransform(target) end
    if not tx then return math.huge end
    local box=EntityGetFirstComponent and EntityGetFirstComponent(target,"HitboxComponent")
    local halfW,halfH=0,0
    if box then
        halfW=(ComponentGetValue2(box,"aabb_max_x")-ComponentGetValue2(box,"aabb_min_x"))*0.5
        halfH=(ComponentGetValue2(box,"aabb_max_y")-ComponentGetValue2(box,"aabb_min_y"))*0.5
    end
    local nx=math.max(0,math.abs(tx-x)-halfW)
    local ny=math.max(0,math.abs(ty-y)-halfH)
    return nx*nx+ny*ny,tx,ty
end

function M.clearLine(x,y,tx,ty,distSq)
    if distSq<=100 or not RaytraceSurfaces then return true end
    local hit=RaytraceSurfaces(x,y,tx,ty)
    return not hit
end

function M.sparks(x,y,radius,profileName,count)
    if not GameCreateCosmeticParticle then return end
    local p=M.profiles[profileName] or M.profiles.he
    local n=count or math.max(8,math.min(18,math.floor(radius*0.6+0.5)))
    local baseAngle=((math.floor(x)*31+math.floor(y)*17)%360)*math.pi/180
    local minSpeed=math.max(90,radius*6.5)
    local spanSpeed=math.max(55,radius*4.0)
    for i=1,n do
        local jitter=((i*53)%11-5)*0.03
        local angle=baseAngle+(i-1)*(math.pi*2/n)+jitter
        local speed=minSpeed+((i*37)%100)/100*spanSpeed
        local life=0.14+((i*29)%10)*0.01
        GameCreateCosmeticParticle(p.spark,x,y,1,math.cos(angle)*speed,math.sin(angle)*speed,0,life,life+0.08,false,true,true,false,0,140)
    end
end

local function protectedWithoutOwner(entity)
    return EntityHasTag(entity,"player_unit") or EntityHasTag(entity,"polymorphed_player")
        or EntityHasTag(entity,"ew_peer") or EntityHasTag(entity,"ew_client") or EntityHasTag(entity,"ew_notplayer")
        or EntityHasTag(entity,"noita_hideout_companion") or EntityHasTag(entity,"nh_deployed_turret")
        or EntityHasTag(entity,"nh_reinforcement") or EntityHasTag(entity,"nh_decoy") or EntityHasTag(entity,"summon_player")
        or (GameGetGameEffectCount and GameGetGameEffectCount(entity,"CHARM")>0)
end

function M.isFriendly(owner,hasOwner,target,targets)
    if hasOwner then return targets.friendly(owner,target) end
    return protectedWithoutOwner(target)
end

local function inflictSplit(target,total,profile,msg,shooter,tx,ty)
    if total<=0 then return false end
    local slice=total*profile.slice
    local drill=total*profile.drill
    if slice>0 then EntityInflictDamage(target,slice,"DAMAGE_SLICE",msg,"NONE",0,0,shooter,tx,ty) end
    if drill>0 then EntityInflictDamage(target,drill,"DAMAGE_DRILL",msg,"NONE",0,0,shooter,tx,ty) end
    return true
end

function M.detonate(opts)
    if not opts then return {enemies=0,selfHit=false} end
    local x,y,radius,damage=opts.x,opts.y,opts.radius,opts.damage
    if not x or not y or not radius or radius<=0 or not damage or damage<=0 then
        return {enemies=0,selfHit=false}
    end
    if DoesWorldExistAt and not DoesWorldExistAt(math.floor(x)-1,math.floor(y)-1,math.ceil(x)+1,math.ceil(y)+1) then
        return {enemies=0,selfHit=false}
    end
    local profileName=opts.profile or "he"
    local profile=M.profiles[profileName] or M.profiles.he
    local enemyFactor=opts.enemyFactor or 1
    local selfFactor=opts.selfFactor or 0
    local selfDamage=opts.selfDamage~=nil and opts.selfDamage or damage
    local msg=opts.message and opts.message~="" and opts.message or "$nh_hideout_shrapnel"
    local owner=opts.owner
    local hasOwner=owner and owner~=0 and EntityGetIsAlive(owner)
    local shooter=hasOwner and owner or 0

    if opts.sparks~=false then
        M.sparks(x,y,radius,profileName,type(opts.sparks)=="number" and opts.sparks or nil)
    end

    local targets=dofile_once(root.."field_targets.lua")
    local multiplayer=ModIsEnabled and ModIsEnabled("quant.ew") or false
    local rSq=radius*radius
    local seen={}
    local enemyHits=0

    local function checkEnemy(target)
        if seen[target] or target==owner or not EntityGetIsAlive(target) then return end
        seen[target]=true
        if not (EntityHasTag(target,"enemy") or targets.livingBody(target)) then return end
        if hasOwner then
            if targets.friendly(owner,target) then return end
        elseif protectedWithoutOwner(target) then
            return
        end
        if not targets.canAffect(target,multiplayer) then return end
        local model=EntityGetFirstComponent(target,"DamageModelComponent")
        if not model or ComponentGetValue2(model,"hp")<=0 then return end
        local dSq,tx,ty=M.distanceSq(x,y,target)
        if dSq>rSq or not M.clearLine(x,y,tx,ty,dSq) then return end
        local fb=NHCombatFeedback or (dofile_once or dofile)(root.."combat_feedback.lua")
        if fb and fb.watch then fb.watch(target) end
        local scale=M.falloff(math.sqrt(dSq),radius)
        if inflictSplit(target,damage*enemyFactor*scale,profile,msg,shooter,tx,ty) then
            enemyHits=enemyHits+1
        end
    end

    if EntityGetInRadiusWithTag then
        for _,tag in ipairs({"enemy","mortal"}) do
            for _,target in ipairs(EntityGetInRadiusWithTag(x,y,radius+24,tag) or {}) do
                checkEnemy(target)
            end
        end
    end

    -- Self-damage is opt-in (used only by bombardment strikes via unscaled selfDamage * selfFactor).
    local selfHit=false
    if hasOwner and selfFactor>0 and selfDamage>0 then
        local dSq,ox,oy=M.distanceSq(x,y,owner)
        if dSq<=rSq and M.clearLine(x,y,ox,oy,dSq) then
            local selfScale=M.falloff(math.sqrt(dSq),radius)
            selfHit=inflictSplit(owner,selfDamage*selfFactor*selfScale,profile,msg,owner,ox,oy)
        end
    end

    return {enemies=enemyHits,selfHit=selfHit}
end

return M
