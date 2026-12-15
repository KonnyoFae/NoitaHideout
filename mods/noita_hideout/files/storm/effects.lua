-- A read-only view of the current local body. The effect owners persist their
-- clocks across save/continue. Nothing from this display is persisted.
local files="mods/noita_hideout/files/"
local tarot=dofile(files.."tarot_sight.lua")
local injectors={}
for _,id in ipairs(NHInjectors.order) do
    local def=NHInjectors.types[id]
    injectors[def.tag]=def
end
local rows={}
local owner,language,sampled,previous

local function add(icon,label,frames,order,frame,details)
    if frames and frames>0 then
        rows[#rows+1]={icon=icon,label=label,frames=frames,deadline=frame+frames,order=order,details=details}
    end
end

local function deadline(entity,tag,frame)
    local c=EntityGetFirstComponentIncludingDisabled(entity,"VariableStorageComponent",tag)
    return c and ComponentGetValue2(c,"value_int")-frame
end

-- Script-driven regeneration and meals store remaining pulses, including
-- the 12-frame quick heal. Only the fraction of the current pulse is elapsed.
local function pulseFrames(entity,interval,frame)
    local c=EntityGetFirstComponentIncludingDisabled(entity,"VariableStorageComponent")
    if not c then return end
    local hook=EntityGetFirstComponentIncludingDisabled(entity,"LuaComponent")
    local last=hook and ComponentGetValue2(hook,"mLastExecutionFrame")
    local elapsed=last and last>=0 and math.min(interval-1,math.max(0,frame-last)) or 0
    return ComponentGetValue2(c,"value_int")*interval-elapsed
end

local function attached(player,lang,frame)
    for _,child in ipairs(EntityGetAllChildren(player) or {}) do
        local tags=","..(EntityGetTags(child) or "")..","
        local dose=injectors[tags:match(",(noita_hideout_stimulant[%w_]*),")]
        if dose then
            local left
            local stateComp=EntityGetFirstComponentIncludingDisabled(child,"VariableStorageComponent","nh_inj_state")
            if stateComp then
                local hook=EntityGetFirstComponentIncludingDisabled(child,"LuaComponent")
                local last=hook and ComponentGetValue2(hook,"mLastExecutionFrame")
                local elapsed=last and last>=0 and math.min(14,math.max(0,frame-last)) or 0
                left=(ComponentGetValue2(stateComp,"value_int") or 0)-elapsed
            elseif dose.healPercent then
                left=pulseFrames(child,60*dose.seconds/(dose.timerTicks or dose.seconds),frame)
            else
                local c=EntityGetFirstComponentIncludingDisabled(child,"GameEffectComponent")
                left=c and ComponentGetValue2(c,"frames")
            end
            local note=lang=="zh" and dose.zhEffect or dose.enEffect
            add(dose.icon,dose[lang],left,"4"..dose.id,frame,note and {note} or nil)
        elseif tags:find(",nh_medical_after,",1,true) then
            local cfg=EntityGetFirstComponentIncludingDisabled(child,"VariableStorageComponent","nh_med_after")
            if cfg then
                local kind=ComponentGetValue2(cfg,"name") or "medkit"
                local left=pulseFrames(child,60,frame)
                local spec=ComponentGetValue2(cfg,"value_string") or "0.3:0"
                local _,wardStr=spec:match("^([^:]+):(%d+)$")
                local isWard=(tonumber(wardStr) or 0)>0
                local dr=math.floor((ComponentGetValue2(cfg,"value_float") or 0)+0.5)
                local title=isWard and (lang=="zh" and "术后稳定" or "Post-op ward")
                    or (lang=="zh" and "止血康复" or "Recovery")
                local note=isWard and (lang=="zh" and ("常见异常防护 · 缓回 · 减伤 "..dr.."%") or ("Debuff ward · regen · "..dr.."% DR"))
                    or (lang=="zh" and ("持续缓回 · 止痛减伤 "..dr.."%") or ("Gentle regen · "..dr.."% DR"))
                add(files.."items/"..kind..".png",title,left,"4z_med",frame,{note})
            end
        elseif tags:find(",noita_hideout_meal_",1,true) then
            local icon=EntityGetFirstComponentIncludingDisabled(child,"UIIconComponent")
            if icon then
                local name=ComponentGetValue2(icon,"name")
                local desc=ComponentGetValue2(icon,"description")
                local descText=desc and desc~="" and GameTextGetTranslatedOrNot(desc) or nil
                add(ComponentGetValue2(icon,"icon_sprite_file"),GameTextGetTranslatedOrNot(name),
                    pulseFrames(child,60,frame),"5"..name,frame,descText and {descText} or nil)
            end
        elseif tags:find(",nh_enemy_radar,",1,true) or tags:find(",nh_item_radar,",1,true) then
            local enemy=tags:find(",nh_enemy_radar,",1,true)
            local life=EntityGetFirstComponentIncludingDisabled(child,"LifetimeComponent")
            if life then
                local kind=enemy and "radar_enemy" or "radar_item"
                local note=enemy and (lang=="zh" and "持续指示附近敌方位置" or "Shows nearby enemy directions")
                    or (lang=="zh" and "持续指示附近物品位置" or "Shows nearby item directions")
                add("data/ui_gfx/perk_icons/"..kind..".png",GameTextGetTranslatedOrNot("$perk_"..kind),
                    ComponentGetValue2(life,"kill_frame")-frame,"6"..kind,frame,{note})
            end
        end
    end
end

local function companionDetails(species,lang)
    local def=NHCompanions and NHCompanions.species and NHCompanions.species[species]
    if not def then return nil end
    local zh=lang=="zh"
    local lines={}
    if zh and def.combatZh then lines[#lines+1]=def.combatZh
    elseif not zh and def.combatEn then lines[#lines+1]=def.combatEn end
    local pts=(NHAffinity and NHAffinity.livePoints and GlobalsGetValue) and NHAffinity.livePoints(species) or 0
    local tier=(NHAffinity and NHAffinity.tier) and NHAffinity.tier(pts) or 0
    local bonus=NHCompanions.bonuses and NHCompanions.bonuses[tier]
    if bonus then
        if def.role=="support" then
            lines[#lines+1]=zh and ("光环：每秒回血 "..bonus.heal.."% · 移速 +"..bonus.speed.."% · 魔力 +"..bonus.mana.."/s")
                or ("Aura: +"..bonus.heal.."% HP/s · +"..bonus.speed.."% spd · +"..bonus.mana.." mana/s")
        elseif def.role=="melee" then
            lines[#lines+1]=zh and ("光环：力场伤 "..bonus.fieldDamage.." · 近战减伤 "..bonus.meleeResist.."%")
                or ("Aura: field "..bonus.fieldDamage.." · -"..bonus.meleeResist.."% melee")
        elseif def.role=="flight" then
            local lift=(def.lift or 0)+bonus.lift
            local fuel=(def.fuel or 0)+bonus.fuel
            lines[#lines+1]=zh and ("光环：推力 +"..lift.."% · 燃料 +"..fuel.."%")
                or ("Aura: +"..lift.."% lift · +"..fuel.."% fuel")
        end
        lines[#lines+1]=zh and ("好感度 "..pts.." · 救援保金 "..pts) or ("Affinity "..pts.." · Keep "..pts.."g")
        if NHCompanions.giftMinutes then
            lines[#lines+1]=zh and ("每 "..NHCompanions.giftMinutes(def).." 分钟赠 "..bonus.giftLevel.." 级礼盒")
                or ("Gift box T"..bonus.giftLevel.." / "..NHCompanions.giftMinutes(def).."m")
        end
    end
    return #lines>0 and lines or nil
end

local function sample(player,lang,frame,locations)
    local species,_,follow=NHCompanions.active(player)
    if species then
        add(NHCompanions.cardIcon(species),NHCompanions.species[species][lang],follow,"1",frame,companionDetails(species,lang))
    end
    for i,id in ipairs(NHTarot.timedOrder) do
        local left=tarot.framesLeft(player,"nh_"..id,frame)
        if left>0 then
            local tdef=NHTarot.types[id]
            local note=lang=="zh" and tdef.noteZh or tdef.noteEn
            add(NHCompanions.cardIcon(id),tdef[lang],left,"2"..i,frame,note and {note} or nil)
        end
    end
    local function relic(id,left,order)
        local def=NHRedRelics.types[id]
        local note=lang=="zh" and def.noteZh or def.noteEn
        add(def.item.icon,def[lang],left,order,frame,note and {note} or nil)
    end
    relic("salvage_bell",NHSalvageBell.remaining(player),"31")
    relic("rewind_watch",NHRewind.remaining(player),"32")
    relic("stasis_hourglass",deadline(player,"nh_hourglass_cast",frame),"33")
    local duster=(EntityGetAllChildren(player,"nh_duster_field") or {})[1]
    if duster then relic("dustless_duster",deadline(duster,"nh_duster_until",frame),"34") end
    relic("mana_reactor",deadline(player,"nh_reactor_active",frame),"35")
    attached(player,lang,frame)
    local radarLeft=locations.remaining(frame)
    local pulseLeft=locations.pulseRemaining and locations.pulseRemaining(frame) or 0
    if radarLeft>0 then
        add(files.."items/remote_terminal.png",lang=="zh" and "设施雷达" or "Site radar",radarLeft,"6site",frame,
            {lang=="zh" and "6000 像素内集装箱、飞艇、油钻与气塔边缘信标与锁框定位" or "Edge beacons & lock frames for containers, ships, rigs & towers (6000 px)"})
    elseif pulseLeft>0 then
        add(files.."items/remote_terminal.png",lang=="zh" and "集装箱脉冲" or "Supply pulse",pulseLeft,"6site",frame,
            {lang=="zh" and "数据链自动脉冲：临时标示新刷新的物资集装箱方位" or "Data link pulse: briefly marking newly spawned supply containers"})
    end
    table.sort(rows,function(a,b) return a.order<b.order end)
end

return function(player,lang,frame,locations)
    if player~=owner or lang~=language or not sampled or frame<previous or frame-sampled>=15 then
        rows={}
        owner,language,sampled=player,lang,frame
        if player and player~=0 then sample(player,lang,frame,locations) end
    else
        for i=#rows,1,-1 do
            local row=rows[i]
            row.frames=row.deadline-frame
            if row.frames<=0 then table.remove(rows,i) end
        end
    end
    previous=frame
    return rows
end
