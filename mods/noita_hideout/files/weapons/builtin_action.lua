-- Keep the built-in card in the single native wand slot, including on restored items.
return function(entity,actionId)
    local card,item
    for _,child in ipairs(EntityGetAllChildren(entity) or {}) do
        local action=EntityGetFirstComponentIncludingDisabled(child,"ItemActionComponent")
        if action and ComponentGetValue2(action,"action_id")==actionId then
            card=child
            item=EntityGetFirstComponentIncludingDisabled(card,"ItemComponent")
            if not item then return false end
            if ComponentGetValue2(item,"permanently_attached") and ComponentGetValue2(item,"is_frozen") then return true end
            break
        end
    end
    if not card then
        local x,y=EntityGetTransform(entity)
        card=CreateItemActionEntity(actionId,x,y)
        if not card or card==0 then return false end
        item=EntityGetFirstComponentIncludingDisabled(card,"ItemComponent")
        if not item then EntityKill(card);return false end
        EntityAddChild(entity,card)
        EntitySetComponentsWithTagEnabled(card,"enabled_in_world",false)
        EntitySetComponentsWithTagEnabled(card,"enabled_in_hand",false)
    end
    -- The one slot already exists. Converting it to always cast consumes that slot.
    ComponentSetValue2(item,"inventory_slot",0,0)
    ComponentSetValue2(item,"permanently_attached",true)
    ComponentSetValue2(item,"is_frozen",true)
    local owner=EntityGetRootEntity(entity)
    local inventory=EntityGetFirstComponentIncludingDisabled(owner,"Inventory2Component")
    if inventory then ComponentSetValue2(inventory,"mForceRefresh",true) end
    return true
end
