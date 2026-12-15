local M={}
local active

function M.reset(spawnedPlayer)
    active=nil
    -- Older saves may contain the damage listener from an unfinished operation.
    if spawnedPlayer then
        local old=EntityGetFirstComponentIncludingDisabled(spawnedPlayer,"LuaComponent","noita_hideout_surgery_damage")
        if old then EntityRemoveComponent(spawnedPlayer,old) end
    end
end

function M.view()
    if active then
        return {
            kind=active.kind,
            subtype=active.subtype,
            elapsed=active.lastFrame-active.startFrame,
            total=active.duration,
        }
    end
end

local function health(player)
    local model=EntityGetFirstComponentIncludingDisabled(player,"DamageModelComponent")
    if model then
        local hp=ComponentGetValue2(model,"hp")
        local maximum=ComponentGetValue2(model,"max_hp")
        if hp and hp>0 and maximum and maximum>0 then return model,hp,maximum end
    end
end

local function applyMedicalAfter(player,kind,plan)
    if not plan or not plan.afterSeconds or plan.afterSeconds<=0 then return end
    local existing=(EntityGetAllChildren(player,"nh_medical_after") or {})[1]
    local fresh=not existing
    local entity=existing
    if fresh then
        local x,y=EntityGetTransform(player)
        entity=EntityLoad("mods/noita_hideout/files/medical_after.xml",x,y)
        if not entity or entity==0 then return end
    end
    local cfg=EntityGetFirstComponentIncludingDisabled(entity,"VariableStorageComponent","nh_med_after")
    if not cfg then
        if fresh then EntityKill(entity) end
        return
    end
    local oldLeft=fresh and 0 or (ComponentGetValue2(cfg,"value_int") or 0)
    local oldDR=fresh and 0 or (ComponentGetValue2(cfg,"value_float") or 0)
    local oldSpec=fresh and "0:0" or (ComponentGetValue2(cfg,"value_string") or "0:0")
    local oldRateStr,oldWardStr=oldSpec:match("^([^:]+):(%d+)$")
    local oldRate=tonumber(oldRateStr) or 0
    local oldWard=(tonumber(oldWardStr) or 0)>0
    local nextLeft=math.max(oldLeft,plan.afterSeconds)
    local nextDR=math.max(oldDR,plan.afterDR or 0)
    local nextRate=math.max(oldRate,plan.afterHealRate or 0)
    local nextWard=(oldWard or plan.afterCleanseWard==true) and 1 or 0
    ComponentSetValue2(cfg,"name",kind or "medkit")
    ComponentSetValue2(cfg,"value_int",nextLeft)
    ComponentSetValue2(cfg,"value_float",nextDR)
    ComponentSetValue2(cfg,"value_string",string.format("%.2f:%d",nextRate,nextWard))
    local icon=EntityGetFirstComponentIncludingDisabled(entity,"UIIconComponent")
    if icon and kind then
        ComponentSetValue2(icon,"name","$nh_hideout_"..kind)
        ComponentSetValue2(icon,"icon_sprite_file","mods/noita_hideout/files/items/"..kind..".png")
    end
    if fresh then EntityAddChild(player,entity) end
end

function M.beginUse(player,kind,duration,available,finish,subtype)
    if active or not available() then return true end
    local dm=EntityGetFirstComponentIncludingDisabled(player,"DamageModelComponent")
    local model=health(player)
    if kind~="dose" then
        if not model then return true end
    elseif dm and not model then
        return true
    end
    local frame=GameGetFrameNum()
    active={
        player=player,kind=kind,subtype=subtype,model=model,
        available=available,finish=finish,
        startFrame=frame,lastFrame=frame,duration=math.max(1,duration or 1),
    }
    if NHConsumableFx and NHConsumableFx.onCastStart then
        NHConsumableFx.onCastStart(player,kind,subtype)
    end
    return true
end

function M.beginInjector(player,subtype,castFrames,available,finish)
    return M.beginUse(player,"dose",castFrames,available,finish,subtype)
end

function M.begin(player,kind,available,pay,getAvail)
    local surgery=NHSurgeryKits.types[kind]
    if active or not available() then return surgery~=nil end
    local model,hp,maximum=health(player)
    if not model then return surgery~=nil end
    local kit=surgery or (NHMedkits and NHMedkits.types[kind])
    if not kit then return surgery~=nil end
    local function needed(curHp,curMax)
        return curHp<curMax or (surgery and NHSurgeryCleanse.has(player))
    end
    if not needed(hp,maximum) then return surgery~=nil,"unneeded" end
    local rank=NHStore and NHStore.mastery and NHStore.mastery.medicalRank and NHStore.mastery.medicalRank() or 0
    local duration=(NHMedkits and NHMedkits.castFramesFor) and NHMedkits.castFramesFor(kind,rank) or kit.castFrames
    return M.beginUse(player,kind,duration,available,function()
        local curModel,curHp,curMax=health(player)
        if not curModel or not needed(curHp,curMax) then return "unneeded" end
        local hadDebuff=surgery~=nil and NHSurgeryCleanse.has(player)
        local missingPct=math.max(0,(curMax-curHp)/curMax*100)
        local availDur=getAvail and getAvail() or (kit.uses or 100)
        local liveRank=NHStore and NHStore.mastery and NHStore.mastery.medicalRank and NHStore.mastery.medicalRank() or rank
        local plan=(NHMedkits and NHMedkits.computeUse) and NHMedkits.computeUse(kind,missingPct,hadDebuff,availDur,liveRank) or nil
        local spend=plan and plan.spend or 1
        if not pay(spend) then return "interrupted" end
        if surgery then
            NHSurgeryCleanse.cleanse(player)
            curModel,curHp,curMax=health(player)
        end
        local healedPct=plan and plan.healPct or kit.healPercent or 0
        if curModel and curHp<curMax and healedPct>0 then
            ComponentSetValue2(curModel,"hp",math.min(curMax,curHp+curMax*healedPct/100))
        end
        applyMedicalAfter(player,kind,plan)
        if NHStore and NHStore.mastery and NHStore.mastery.medicalSpent then
            NHStore.mastery.medicalSpent(spend)
        end
        if NHConsumableFx and NHConsumableFx.onMedicalComplete then
            NHConsumableFx.onMedicalComplete(player,kind,surgery~=nil,healedPct,hadDebuff)
        end
        return "completed"
    end)
end

function M.physicalSource(player,entity,inventorySlot,maxCharges,legacyBandage)
    local function charges(item)
        local n=item and ComponentGetValue2(item,"uses_remaining")
        if legacyBandage and n==-1 then return 100 end
        if type(n)=="number" and n>=1 and n<=maxCharges and n==math.floor(n) then return n end
    end
    local function available()
        if not EntityGetIsAlive(entity) then return false end
        local item=EntityGetFirstComponentIncludingDisabled(entity,"ItemComponent")
        if not charges(item) then return false end
        if inventorySlot then
            if EntityGetRootEntity(entity)~=player then return false end
            if inventorySlot==true then return true end
            if EntityGetParent(entity)~=inventorySlot.parent then return false end
            local x,y=ComponentGetValue2(item,"inventory_slot")
            if x~=inventorySlot.xslot or y~=inventorySlot.yslot then return false end
        elseif GameIsInventoryOpen() or NHNative.held(player)~=entity then return false end
        return true
    end
    local function getAvail()
        local item=EntityGetFirstComponentIncludingDisabled(entity,"ItemComponent")
        return charges(item) or 100
    end
    return available,function(cost)
        local item=EntityGetFirstComponentIncludingDisabled(entity,"ItemComponent")
        local n=charges(item)
        if not n then return false end
        local spend=math.max(1,math.floor(tonumber(cost) or 1))
        if n<=spend then GameKillInventoryItem(player,entity)
        else ComponentSetValue2(item,"uses_remaining",n-spend) end
        return true
    end,getAvail
end

function M.start(player,entity,inventorySlot)
    if not entity or entity==0 then return false end
    local kind
    for _,id in ipairs(NHSurgeryKits.order) do
        if EntityHasTag(entity,"noita_hideout_"..id) then kind=id; break end
    end
    if not kind then return false end
    local available,pay,getAvail=M.physicalSource(player,entity,inventorySlot,4*NHSurgeryKits.types[kind].uses)
    return M.begin(player,kind,available,pay,getAvail)
end

function M.update(player)
    local cast=active
    if not cast then return end
    local frame=GameGetFrameNum()
    if player~=cast.player or frame<cast.lastFrame or not EntityGetIsAlive(player)
        or not cast.available() then
        local interruptedKind,interruptedSub=cast.kind,cast.subtype
        M.reset()
        if NHConsumableFx and NHConsumableFx.onCastInterrupt then
            NHConsumableFx.onCastInterrupt(player,interruptedKind,interruptedSub)
        end
        return "interrupted",interruptedKind,interruptedSub
    end
    local dm=EntityGetFirstComponentIncludingDisabled(player,"DamageModelComponent")
    local model=health(player)
    local healthInvalid=(cast.kind~="dose" and model~=cast.model)
        or (cast.kind=="dose" and ((dm and not model) or model~=cast.model))
    if healthInvalid then
        local interruptedKind,interruptedSub=cast.kind,cast.subtype
        M.reset()
        if NHConsumableFx and NHConsumableFx.onCastInterrupt then
            NHConsumableFx.onCastInterrupt(player,interruptedKind,interruptedSub)
        end
        return "interrupted",interruptedKind,interruptedSub
    end
    cast.lastFrame=frame
    local elapsed=frame-cast.startFrame
    if elapsed<cast.duration then
        if NHConsumableFx and NHConsumableFx.onCastTick then
            NHConsumableFx.onCastTick(player,cast.kind,cast.subtype,elapsed,cast.duration)
        end
        return
    end

    local doneKind,doneSub=cast.kind,cast.subtype
    M.reset()
    local result,extra=cast.finish()
    return result,doneKind,doneSub,extra
end

return M
