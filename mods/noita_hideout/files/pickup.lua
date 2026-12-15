local P={}

local function units(id,kind)
    local item=EntityGetFirstComponentIncludingDisabled(id,"ItemComponent")
    if NHStormProducts.types[kind] then return NHStormProducts.worldCount(item),item end
    if NHIndustrialGoods and NHIndustrialGoods.types[kind] then return NHIndustrialGoods.worldCount(item),item end
    return item and ComponentGetValue2(item,"uses_remaining"),item
end

-- Search the actual quick inventory. Different loot tiers can occupy adjacent
-- slots and the first candidate of the same family need not be compatible.
function P.stackTarget(state,player,kind,amount,source)
    local gun=NHGuns.types[kind]
    local medical=NHMedkits.capacity(kind)
    if not (medical or gun or NHLootBags.types[kind] or NHTurrets.types[kind]) or not NHStore.validBandageCount(amount) then return end
    for _,id in ipairs(NHTransfers.carried(player)) do
        if id~=source and EntityHasTag(id,"noita_hideout_"..kind) and NHTransfers.available(state,player,id) then
            local count,item=units(id)
            if NHStore.validBandageCount(count) and count<=(NHTurrets.types[kind] and NHTurrets.stackLimit or 2147483647)-amount and
                (not medical or NHMedkits.canCombine(kind,count,amount)) and
                (not gun or NHGuns.canCombine(gun,(count-1)%gun.capacity+1,(amount-1)%gun.capacity+1)) then
                return item,count+amount
            end
        end
    end
end

local function finishMerge(player,id,left)
    local source=EntityGetFirstComponentIncludingDisabled(id,"ItemComponent")
    ComponentSetValue2(source,"uses_remaining",left)
    if left==0 then
        if EntityGetRootEntity(id)==player then GameKillInventoryItem(player,id) else EntityKill(id) end
    end
    local inv=EntityGetFirstComponentIncludingDisabled(player,"Inventory2Component")
    if inv then ComponentSetValue2(inv,"mForceRefresh",true) end
end

-- Withdrawals apply their plan only after the profile write succeeds.
local function pickupPlan(state,player,kind,amount,source)
    local isStorm=NHStormProducts.types[kind]~=nil
    local isInd=NHIndustrialGoods and NHIndustrialGoods.types[kind]~=nil
    if not isStorm and not isInd then
        local target,total=P.stackTarget(state,player,kind,amount,source)
        if target then return function(id)
            ComponentSetValue2(target,"uses_remaining",total)
            finishMerge(player,id,0)
        end,0 end
        return
    end
    local limit=isStorm and NHStormProducts.stackLimit or NHIndustrialGoods.stackLimit
    local validCount=isStorm and NHStormProducts.count or NHIndustrialGoods.count
    local matchTag=isStorm and kind or ("noita_hideout_"..kind)
    if not amount or not validCount(amount) then return end
    local moves,left={},amount
    for _,id in ipairs(NHTransfers.carried(player)) do
        if id~=source and EntityHasTag(id,matchTag) and not EntityGetFirstComponentIncludingDisabled(id,"ItemCostComponent")
            and NHTransfers.available(state,player,id) then
            local n,item=units(id,kind)
            if n and n<limit then
                local take=math.min(left,limit-n)
                moves[#moves+1]={item=item,count=n+take}
                left=left-take
                if left==0 then break end
            end
        end
    end
    if left==amount then return end
    return function(id)
        for _,move in ipairs(moves) do ComponentSetValue2(move.item,"uses_remaining",move.count) end
        finishMerge(player,id,left)
    end,left
end

function P.stackDelivery(state,player,item,one)
    if NHEWItems and NHEWItems.enabled() then return end
    local kind=item.kind
    local amount=one and (item.remaining or NHMedkits.capacity(kind) or 1) or NHStore.stackUnits(item)
    local _,left=pickupPlan(state,player,kind,amount)
    if left~=0 then return end
    return function(id)
        local apply,remainder=pickupPlan(state,player,kind,units(id,kind),id)
        if remainder==0 then return true,function() apply(id) end end
    end
end

function P.finishPickups(state,player)
    if not EntityHasTag(player,"nh_has_merge_pickup") then return end
    EntityRemoveTag(player,"nh_has_merge_pickup")
    for _,id in ipairs(NHTransfers.carried(player)) do
        if EntityGetIsAlive(id) and EntityHasTag(id,"nh_merge_pickup") then
            EntityRemoveTag(id,"nh_merge_pickup")
            if not (NHEWItems and NHEWItems.enabled()) and not EntityGetFirstComponentIncludingDisabled(id,"ItemCostComponent") and NHTransfers.available(state,player,id) then
                local kind=NHTransfers.item_kind(id)
                local apply=pickupPlan(state,player,kind,units(id,kind),id)
                if apply then apply(id) end
            end
        end
    end
end

local function nearestItem(player)
    local x,y=EntityGetTransform(player)
    local best,nearest
    for _,id in ipairs(EntityGetInRadius(x,y,32) or {}) do
        if EntityGetRootEntity(id)==id then
            local isVital=NHVitalPickups and EntityHasTag(id,"nh_vital_pickup")
            local item=EntityGetFirstComponent(id,"ItemComponent")
            if isVital then
                local ix,iy=EntityGetTransform(id)
                local d=(ix-x)^2+(iy-y)^2
                local radius=22
                if d<=radius*radius and (not best or d<best or (d==best and id<nearest)) then
                    nearest,best=id,d
                end
            elseif item and ComponentGetValue2(item,"is_pickable") and not ComponentGetValue2(item,"auto_pickup")
                and ComponentGetValue2(item,"next_frame_pickable")<=GameGetFrameNum() then
                local ix,iy=EntityGetTransform(id)
                local d=(ix-x)^2+(iy-y)^2
                local radius=ComponentGetValue2(item,"item_pickup_radius")
                if d<=radius*radius and (not best or d<best or (d==best and id<nearest)) then
                    nearest,best=id,d
                end
            end
        end
    end
    return nearest
end

local function hasFreeNativeSlot(player,kind,nativeSlots)
    local lane=NHFirearms.lane(kind)
    for _,slot in ipairs(nativeSlots(player)) do
        if slot.lane==lane and not slot.entity then return true end
    end
    return false
end

local function storeGroundDoseOrPouch(state,player,id,kind,targets)
    local record={kind=kind}
    if kind=="dose" then record.remaining,record.subtype=NHDoses.remaining(state,id) end
    for _,dest in ipairs(targets) do
        local slot=NHTransfers.storageSlot(state,dest,record)
        if slot then
            local ok,err
            if kind=="pouch" then ok,err=NHDoses.storePouch(state,player,id,slot,dest,true)
            else ok,err=NHDoses.deposit(state,player,id,slot,nil,dest,nil,true) end
            return ok,err,dest
        end
    end
    return nil,"No free destination slot."
end

-- Return whether this press was claimed. Mod items prioritize Backpack -> Secure Case
-- (and empty gear slot for backpacks); tactical mod weapons NEVER enter vanilla quickbar
-- (ground heavy support weapons auto-equip into weaponSupport and trigger Tactical Mode!);
-- ordinary vanilla items and the 7 small tool launchers continue through the engine's quickbar.
function P.interact(state,player,toSafe,nativeSlots)
    local id=nearestItem(player)
    if id and not EntityGetFirstComponentIncludingDisabled(id,"ItemCostComponent") then
        local vitalKind=NHVitalPickups and NHVitalPickups.detectEntity(id)
        if vitalKind then
            if NHEWItems and NHEWItems.enabled() then
                local ok,err,dest=NHVitalPickups.collectDirect(state,player,id,vitalKind,toSafe)
                return true,err,ok,dest
            end
            local hasBackpack=NHBackpacks and NHBackpacks.capacity(state)>0
            local primary=toSafe and "safe" or (hasBackpack and "backpack" or "safe")
            local fallback=(not toSafe and hasBackpack) and "safe" or nil
            local ok,err,dest=NHTransfers.pickupTo(state,player,id,primary,nil,fallback)
            if not ok and err=="No free destination slot." then
                local ix,iy=EntityGetTransform(id)
                local applied,applyErr=NHVitalPickups.applyEffect(vitalKind,player,ix,iy)
                if applied then
                    EntityKill(id)
                    return true,nil,true,"vital_used"
                end
                return true,applyErr,false,nil
            end
            return true,err,ok,dest
        end
    end
    if NHEWItems and NHEWItems.enabled() then
        if toSafe and id then return true,"Pick up this item before storing it." end
        return
    end
    if not id or EntityGetFirstComponentIncludingDisabled(id,"ItemCostComponent") then return end
    local kind=NHNative.kind(id) or NHTransfers.item_kind(id)
    if not kind then return end
    if kind=="battle_staff" then NHFirearms.repairStaff(id,player) end
    local hasBackpack=NHBackpacks and NHBackpacks.capacity(state)>0
    local isTactical=NHTacticalWeapons and NHTacticalWeapons.isTacticalWeapon(kind)
    if isTactical then
        local ok,err,dest,autoDrawBay
        if toSafe then
            ok,err,dest=NHTransfers.pickupTo(state,player,id,"safe")
        elseif NHTacticalWeapons.isSupportWeapon(kind) then
            if not state.weaponSupport then
                ok,err,dest=NHTransfers.pickupTo(state,player,id,"gear",9)
            else
                ok,err,dest=NHTransfers.swapGroundGear(state,player,id,"weaponSupport")
            end
            if ok then autoDrawBay="weaponSupport" end
        else
            local bayField=NHTacticalWeapons.bayOf(kind)
            local baySlot=NHTacticalWeapons.slot(kind)
            if bayField and not state[bayField] then
                ok,err,dest=NHTransfers.pickupTo(state,player,id,"gear",baySlot)
            elseif hasBackpack then
                ok,err,dest=NHTransfers.pickupTo(state,player,id,"backpack",nil,"safe")
            else
                ok,err,dest=NHTransfers.pickupTo(state,player,id,"safe")
            end
        end
        return true,err,ok,dest,autoDrawBay
    end
    local partial=false
    local autoMod=not toSafe and NHBackpacks and NHBackpacks.isAutoPickupModItem(kind)
    if not toSafe then
        local amount=units(id,kind)
        local apply,left=pickupPlan(state,player,kind,amount,id)
        if apply then
            if not NHTransfers.available(state,player,id) then return true end
            apply(id)
            if left==0 then return true end
            partial=true
            if hasFreeNativeSlot(player,kind,nativeSlots) then return end
        end
        if not autoMod then
            local safeStack=NHLootBags.types[kind] and NHStore.validBandageCount(amount)
                and NHStore.stackSlot(state,"safe",{kind=kind,count=amount})
            if not safeStack and hasFreeNativeSlot(player,kind,nativeSlots) then return end
        end
    end
    local ok,err,dest
    local isBackpackItem=NHBackpacks and NHBackpacks.types[kind]~=nil
    local preferRig=not toSafe and NHRigPockets and NHRigPockets.accepts(kind)
        and not (NHVitalPickups and NHVitalPickups.types[kind])
        and not (NHLootBags and NHLootBags.types[kind])
    if toSafe then
        if kind=="dose" or kind=="pouch" then ok,err,dest=storeGroundDoseOrPouch(state,player,id,kind,{"safe"})
        else ok,err,dest=NHTransfers.pickupTo(state,player,id,"safe") end
    elseif isBackpackItem and not state.gearBackpack then
        ok,err,dest=NHTransfers.pickupTo(state,player,id,"gear",6,"safe")
    elseif kind=="dose" or kind=="pouch" then
        local targets={}
        if kind=="dose" and preferRig then targets[#targets+1]="rig" end
        if hasBackpack then targets[#targets+1]="backpack" end
        targets[#targets+1]="safe"
        ok,err,dest=storeGroundDoseOrPouch(state,player,id,kind,targets)
    elseif preferRig then
        ok,err,dest=NHTransfers.pickupTo(state,player,id,"rig",nil,hasBackpack and "backpack" or "safe")
        if not ok and err=="No free destination slot." and hasBackpack then
            ok,err,dest=NHTransfers.pickupTo(state,player,id,"safe")
        end
    elseif hasBackpack and not isBackpackItem then
        ok,err,dest=NHTransfers.pickupTo(state,player,id,"backpack",nil,"safe")
    else
        ok,err,dest=NHTransfers.pickupTo(state,player,id,"safe")
    end
    if not ok and not toSafe and err=="No free destination slot." then
        if autoMod and hasFreeNativeSlot(player,kind,nativeSlots) then return partial end
        return partial
    end
    return true,err,ok,dest
end

return P
