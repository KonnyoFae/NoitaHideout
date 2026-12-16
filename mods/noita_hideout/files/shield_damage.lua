local runtime=dofile("mods/noita_hideout/files/shield_runtime.lua")
local ew=NHEW or dofile("mods/noita_hideout/files/ew.lua")

dofile_once("mods/noita_hideout/files/companions.lua")
dofile_once("mods/noita_hideout/files/affinity.lua")
local rescue=dofile("mods/noita_hideout/files/rescue.lua")

-- Settle the actual hit inside the damage message, including fatal hits.
-- The earlier food callback sees damage before typed multipliers and crits.
function damage_about_to_be_received(damage,x,y,responsible,critical)
    local player=GetUpdatedEntityID()
    if damage>0 and EntityHasTag(player,"nh_mech_pilot") then
        local ck=NHMechCockpit or (dofile_once and dofile_once("mods/noita_hideout/files/mech_cockpit.lua"))
        local vt=NHMechVitals or (dofile_once and dofile_once("mods/noita_hideout/files/mech_vitals.lua"))
        local chassisId=ck and ck.findChassisForPilot and ck.findChassisForPilot(player)
        if chassisId and vt and vt.applyDamage and vt.applyDamage(chassisId,damage,"pilot_splash") then return 0,0 end
        local mr=NHMechRuntime
        if mr and mr.onPilotHit and mr.onPilotHit(player,damage) then return 0,0 end
    end
    local dash=EntityGetFirstComponentIncludingDisabled(player,"VariableStorageComponent","nh_katana_dash_guard")
    if damage>0 and dash and ComponentGetValue2(dash,"value_int")>GameGetFrameNum() then return 0,0 end
    local tacDash=EntityGetFirstComponentIncludingDisabled(player,"VariableStorageComponent","nh_tactical_dash_guard")
    if damage>0 and tacDash and ComponentGetValue2(tacDash,"value_int")>GameGetFrameNum() then return 0,0 end
    if damage>0 and EntityHasTag(player,"nh_rewind_armed")
        and dofile_once("mods/noita_hideout/files/rewind_watch.lua").blockHit(player,damage) then return 0,0 end
    if damage>0 then
        local inj=NHInjectors or dofile_once("mods/noita_hideout/files/injectors.lua")
        if inj and inj.damageFactor then
            local factor=inj.damageFactor(player)
            if factor<0.999 then damage=damage*factor end
        end
    end
    if ew.localBody(player) then rescue.lifePriority(player) end
    return damage,critical
end

function damage_received(damage)
    if damage<=0 then return end
    local player=GetUpdatedEntityID()
    if not ew.localBody(player) then return end
    local bypass=EntityHasTag(player,"nh_fission_bypass_shield")
    local spill,before,after=damage,0,0
    if not bypass then spill,before,after=runtime.hit(player,damage) end
    if not bypass and type(before)=="number" and type(after)=="number" and before>after then
        local loadFn=dofile_once or dofile
        local S=NHShields or loadFn("mods/noita_hideout/files/shields.lua")
        local shfb=NHShieldFeedback or loadFn("mods/noita_hideout/files/shield_feedback.lua")
        local _,_,d=runtime.activeShield(player)
        local maxCharge=(d and d.cells or 2)*S.cell
        local beforeCells=math.ceil(before/S.cell)
        local afterCells=math.ceil(after/S.cell)
        local evKind=after==0 and "full_break" or (afterCells<beforeCells and "cell_break" or "hit")
        shfb.emit(player,evKind,{before=before,after=after,maxCharge=maxCharge,spill=spill,brokenCell=beforeCells})
    end
    local model=EntityGetFirstComponentIncludingDisabled(player,"DamageModelComponent")
    if not model then return end
    if spill<damage then
        ComponentSetValue2(model,"hp",ComponentGetValue2(model,"hp")+(damage-spill))
    end
    local reactor
    if not bypass and EntityHasTag(player,"nh_reactor_active") then
        reactor=dofile_once("mods/noita_hideout/files/mana_reactor.lua")
        reactor.hit(player,before,after)
    end
    if ComponentGetValue2(model,"hp")<=0 then
        local inj=NHInjectors or dofile_once("mods/noita_hideout/files/injectors.lua")
        if inj and inj.tryExtraLife and inj.tryExtraLife(player,model) then return end
        rescue.intercept(player,model)
        if reactor and EntityHasTag(player,"nh_reactor_active") and ComponentGetValue2(model,"hp")<=0 then reactor.cancel(player) end
    end
end
