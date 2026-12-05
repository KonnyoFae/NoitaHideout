-- Lua weapon actions and inventory rendering run in separate VMs. Keep totals in
-- the world until the next profile checkpoint, like companion affinity.
local M={}
M.family={scatter_revolver="pistol",marksman_rifle="rifle",hunting_bow="bow",battle_staff="staff",
    hf_blade="blade",hf_murasama="blade",dragon_king="blade",
    heavy_mg="support",auto_grenade="support",missile_launcher="support",railgun="support",heavy_plasma="support",bfg="support"}
M.names={pistol={"手枪","Pistol"},rifle={"长枪","Rifle"},bow={"弓","Bow"},staff={"杖","Staff"},blade={"刀","Blade"}}
M.names.relic={"遗物","Relic"}
M.names.support={"支援","Support"}
for _,kind in ipairs({"salvage_bell","rewind_watch","stasis_hourglass","dustless_duster","mana_reactor"}) do
    M.family[kind]="relic"
end
local prefix="nh_weapon_mastery_"
local maxPoints=2147483647

local function run(state) return state.profile.."/"..state.runSerial end
local function saved(state,family) return state.weaponMastery and state.weaponMastery[family] or 0 end
local function live(family) return tonumber(GlobalsGetValue(prefix..family,"0")) or 0 end

function M.validate(state,whole)
    if state.weaponMastery==nil then return end
    assert(type(state.weaponMastery)=="table","Invalid weapon mastery")
    for family,total in pairs(state.weaponMastery) do
        assert(M.names[family] and whole(total) and total<=maxPoints,"Invalid weapon mastery total")
    end
end

function M.bind(state)
    local ticket=run(state)
    local continued=GlobalsGetValue(prefix.."run","")==ticket
    for family in pairs(M.names) do
        local total=saved(state,family)
        if not continued or live(family)<total then GlobalsSetValue(prefix..family,tostring(total)) end
    end
    GlobalsSetValue(prefix.."run",ticket)
end

local function award(family,cost)
    if not family or not cost or cost<=0 then return end
    if not GlobalsGetValue then return end
    local ticket=GlobalsGetValue(prefix.."run","")
    if not ticket or ticket=="" or ticket~=GlobalsGetValue("noita_hideout_run_v1","") then return end
    GlobalsSetValue(prefix..family,tostring(math.min(maxPoints,live(family)+cost)))
end

function M.earn(kind,cost)
    local family=M.family[kind]
    if family~="relic" then award(family,cost) end
end

function M.localShooter(owner)
    return EntityHasTag(owner,"player_unit") and not EntityHasTag(owner,"ew_client")
        and not EntityHasTag(owner,"ew_notplayer") and not EntityHasTag(owner,"nh_ew_waiting")
end

function M.durabilitySpent(cost)
    award("relic",cost*10)
end

function M.threshold(family,level)
    return 60*level+(family=="relic" and 5 or 25)*level*(level-1)
end

function M.level(family,points)
    local lo,hi=0,30
    while lo<hi do
        local mid=math.ceil((lo+hi)/2)
        if points>=M.threshold(family,mid) then lo=mid else hi=mid-1 end
    end
    return lo
end

-- Gameplay callers run on the owning player. Network events and delayed
-- projectiles carry the original action's bonus instead of looking it up again.
function M.rank(kind)
    local family=M.family[kind]
    if not family or not GlobalsGetValue then return 0 end
    local ticket=GlobalsGetValue(prefix.."run","")
    if not ticket or ticket=="" or ticket~=GlobalsGetValue("noita_hideout_run_v1","") then return 0 end
    local rank=M.level(family,live(family))
    if kind=="dragon_king" then rank=rank+M.level("relic",live("relic")) end
    return rank
end

function M.factorForRank(rank) return 1+rank/10 end
function M.factor(kind) return M.factorForRank(M.rank(kind)) end

function M.points(state,family)
    local total=saved(state,family)
    if GlobalsGetValue(prefix.."run","")==run(state) then return math.max(total,live(family)) end
    return total
end

function M.label(state,kind,lang)
    local family=M.family[kind]
    if not family then return end
    local names=M.names[family]
    local points=M.points(state,family)
    local level=M.level(family,points)
    local title=(lang=="zh" and names[1] or names[2]).." Lv"..level
    if kind=="dragon_king" then
        return title.." · "..(lang=="zh" and "遗物" or "Relic").." Lv"..M.level("relic",M.points(state,"relic"))
    end
    if level==30 then return title end
    local floor=M.threshold(family,level)
    return title.." "..(points-floor).."/"..(M.threshold(family,level+1)-floor)
end

function M.changed(state)
    if GlobalsGetValue(prefix.."run","")~=run(state) then return false end
    for family in pairs(M.names) do
        if live(family)>saved(state,family) then return true end
    end
    return false
end

function M.sync(state)
    if GlobalsGetValue(prefix.."run","")~=run(state) then return end
    for family in pairs(M.names) do
        local total=live(family)
        if total>saved(state,family) then
            state.weaponMastery=state.weaponMastery or {}
            state.weaponMastery[family]=total
        end
    end
end
return M
