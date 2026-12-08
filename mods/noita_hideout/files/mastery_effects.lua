-- Store the caster's bonus on transient effects that outlive their cast.
local M={}
local tag="nh_mastery_effect"
local strikeTag="nh_strike_mastery"
function M.remember(id,factor)
    if factor and factor~=1 then
        local existing=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent",tag)
        if existing then
            ComponentSetValue2(existing,"value_float",factor)
        else
            EntityAddComponent2(id,"VariableStorageComponent",{_tags=tag,value_float=factor})
        end
    end
end
function M.read(id)
    local c=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent",tag)
    return c and math.max(1,tonumber(ComponentGetValue2(c,"value_float")) or 1) or 1
end
function M.rememberStrike(id,enemyFactor,selfFactor,project)
    EntityAddComponent2(id,"VariableStorageComponent",{_tags=strikeTag,name=project or "",
        value_float=enemyFactor or 1,value_string=tostring(selfFactor==nil and 1 or selfFactor)})
end
function M.readStrike(id)
    local c=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent",strikeTag)
    if not c then return 1,1,"" end
    local enemy=math.max(1,tonumber(ComponentGetValue2(c,"value_float")) or 1)
    local self=tonumber(ComponentGetValue2(c,"value_string"))
    if self==nil then self=1 end
    return enemy,math.max(0,math.min(1,self)),ComponentGetValue2(c,"name") or ""
end
function M.projectile(p,factor)
    if not factor or factor==1 then return end
    ComponentSetValue2(p,"damage",ComponentGetValue2(p,"damage")*factor)
    for key in pairs(ComponentObjectGetMembers(p,"damage_by_type") or {}) do
        local value=ComponentObjectGetValue2(p,"damage_by_type",key)
        if type(value)=="number" and value~=0 then ComponentObjectSetValue2(p,"damage_by_type",key,value*factor) end
    end
    local blast=ComponentObjectGetValue2(p,"config_explosion","damage")
    if blast and blast~=0 then
        ComponentObjectSetValue2(p,"config_explosion","never_cache",true)
        ComponentObjectSetValue2(p,"config_explosion","damage",blast*factor)
    end
end
local root="mods/noita_hideout/files/projectiles/"
local deck="data/entities/projectiles/deck/"
function M.glitter(rank) return root.."katana_glitter_"..rank..".xml" end
function M.registerProjectiles()
    local mastery=dofile("mods/noita_hideout/files/weapon_mastery.lua")
    for rank=1,30 do
        local factor=mastery.factorForRank(rank)
        local shard=root.."katana_shrapnel_"..rank..".xml"
        ModTextFileSetContent(shard,('<Entity><Base file="%sglitter_bomb_shrapnel.xml"><ProjectileComponent><config_explosion damage="%s" never_cache="1" /></ProjectileComponent></Base></Entity>'):format(deck,0.5*factor))
        ModTextFileSetContent(M.glitter(rank),('<Entity><Base file="%sglitter_bomb_explosion.xml"><LoadEntitiesComponent entity_file="%s" /></Base></Entity>'):format(deck,shard))
    end
end
return M
