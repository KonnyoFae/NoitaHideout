-- Deepend writes a day-rate multiplier once, inside OnPlayerSpawned. Its
-- Holy Mountain challenge reads total world time divided by that multiplier.
local M={}
local challenge="data/scripts/buildings/workshop_trigger_check_stats.lua"
local initialized="DEEP_END_MOD_INITIALIZED_ONLY_ONCE"
local offsetKey="noita_hideout.deepend_day_offset"
local expression="local adjusted_time = time_total * tc_factor / time_speed"
local replacement='local adjusted_time = (time_total - (tonumber(GlobalsGetValue("'..offsetKey..'","0")) or 0)) * tc_factor / time_speed'
local function acceptsNormalRate(source)
    return source and (source:find(replacement,1,true) or not source:find("time_total",1,true)
        or not source:find("time_dt",1,true))
end

function M.patchRewards()
    local source=ModTextFileGetContent(challenge)
    if not source or acceptsNormalRate(source) then return end
    if not source:find("function DEEP_END_speed_run_bonus(",1,true) then return end
    local first,last=source:find(expression,1,true)
    if not first or source:find(expression,last+1,true) then return end
    ModTextFileSetContent(challenge,source:sub(1,first-1)..replacement..source:sub(last+1))
end

-- The controller stops calling this after it returns true. Both callback
-- orders reach this point after Deepend has finished its first-spawn writes.
function M.update()
    local initializedValue=GlobalsGetValue(initialized,"")
    if initializedValue~="oh yeah" and initializedValue~="yes" then return false end
    if GlobalsGetValue(offsetKey,"")~="" then return true end
    local world=GameGetWorldStateEntity()
    if not world or world==0 then return false end
    local state=EntityGetFirstComponentIncludingDisabled(world,"WorldStateComponent")
    if not state then return false end
    local rate=ComponentGetValue2(state,"time_dt")
    local configured=tonumber(ModSettingGet("DEEP_END.TIME"))
    if not configured or rate<=1 then return true end
    configured=math.max(1,math.min(600,configured))
    if math.abs(rate-configured)>configured*0.000001 then return true end

    local total=ComponentGetValue2(state,"time_total")
    -- Another mod's later OnModPostInit may have replaced our virtual script.
    if total>0 and not acceptsNormalRate(ModTextFileGetContent(challenge)) then
        print("[noita_hideout] Deepend day rate kept: unrecognized Holy Mountain time calculation.")
        return true
    end
    -- At the transition (total-offset)/1 equals the old total/rate. Each
    -- later second advances the challenge at normal speed. Keep both the
    -- accumulated world time and the current sun position on their trajectory.
    GlobalsSetValue(offsetKey,("%.17g"):format(total-total/rate))
    ComponentSetValue2(state,"time_dt",1)
    return true
end

return M
