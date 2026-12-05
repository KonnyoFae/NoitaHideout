local charge=GetUpdatedEntityID()
local timer=EntityGetFirstComponent(charge,"VariableStorageComponent","nh_katana_burst")
local factor=1+(ComponentGetValue2(timer,"value_float") or 0)/10
local glitter=ComponentGetValue2(timer,"value_string")=="glitter"
-- The inert component keeps native entity references to both ends across save/load.
local link=EntityGetFirstComponentIncludingDisabled(charge,"ProjectileComponent")
local target=ComponentGetValue2(link,"mEntityThatShot")
local frame=GameGetFrameNum()
local x,y=EntityGetTransform(charge)
if target~=0 and EntityGetIsAlive(target) then
    x,y=EntityGetFirstHitboxCenter(target)
    if not x then x,y=EntityGetTransform(target) end
    EntitySetTransform(charge,x,y)
end
if frame<ComponentGetValue2(timer,"value_int") then
    if frame%3==0 then GameCreateCosmeticParticle(glitter and "spark_red" or "spark_electric",x,y,3,0,-8,0,0.08,0.15,true,true,false,false,0,0) end
    return
end
local owner=ComponentGetValue2(link,"mWhoShot")
EntityKill(charge)
if glitter then
    -- Detonate the vanilla spell at the marked enemy, including its twelve native shrapnel projectiles.
    local bomb=EntityLoad("data/entities/projectiles/deck/glitter_bomb.xml",x,y)
    local p=bomb and bomb~=0 and EntityGetFirstComponentIncludingDisabled(bomb,"ProjectileComponent")
    if p then
        local effects=dofile("mods/noita_hideout/files/mastery_effects.lua")
        effects.projectile(p,factor)
        if factor>1 then
            ComponentObjectSetValue2(p,"config_explosion","load_this_entity",effects.glitter(math.floor((factor-1)*10+0.5)))
        end
        ComponentSetValue2(p,"mWhoShot",owner)
        ComponentSetValue2(p,"lifetime",1)
    end
    return
end
GamePlaySound("data/audio/Desktop/explosion.bank","explosions/electric_small",x,y)
local radius=32
for i=1,16 do
    local a=i*math.pi/8
    local dx,dy=math.cos(a),math.sin(a)
    GameCreateCosmeticParticle("spark_electric",x+dx*8,y+dy*8,3,dx*100,dy*100,0,0.10,0.24,true,true,false,false,0,0)
end
if owner==0 or not EntityGetIsAlive(owner) then return end
local combat=dofile_once("mods/noita_hideout/files/katana_combat.lua")
local function shock(id)
    if combat.hostile(owner,id) then
        local dm=EntityGetFirstComponent(id,"DamageModelComponent")
        if dm and ComponentGetValue2(dm,"hp")>0 then
            EntityInflictDamage(id,3*factor,"DAMAGE_ELECTRICITY","$nh_hideout_hf_blade","NONE",0,0,owner,x,y)
        end
    end
end
if target~=0 and EntityGetIsAlive(target) then shock(target) end
for _,id in ipairs(EntityGetInRadius(x,y,radius) or {}) do
    if id~=target then shock(id) end
end
