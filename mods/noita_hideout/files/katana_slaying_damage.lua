-- Runs last for this one Dragon King hit when the target has scripted armor.
function damage_about_to_be_received(damage,x,y,owner,critical)
    local hook=GetUpdatedComponentID()
    local tag="nh_dragon_hit_"..owner
    if not ComponentHasTag(hook,tag) then return damage,critical end
    ComponentRemoveTag(hook,tag)
    if damage<=0 then return damage,0 end
    local dm=EntityGetFirstComponentIncludingDisabled(GetUpdatedEntityID(),"DamageModelComponent")
    if not dm then return damage,critical end
    local blades=dofile_once("mods/noita_hideout/files/katanas.lua")
    return ComponentGetValue2(dm,"max_hp")*blades.types.dragon_king.slayingFraction,0
end
