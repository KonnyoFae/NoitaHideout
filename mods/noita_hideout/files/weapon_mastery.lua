-- Lua weapon actions and inventory rendering run in separate VMs. Keep totals in
-- the world until the next profile checkpoint, like companion affinity.
local M={}
M.family={scatter_revolver="pistol",marksman_rifle="rifle",hunting_bow="bow",battle_staff="staff",
    hf_blade="blade",hf_murasama="blade",dragon_king="blade",
    primary_ar="rifle",primary_smg="smg",primary_sg="sg",primary_sr="sr",primary_lmg="lmg",
    heavy_mg="support",auto_grenade="support",missile_launcher="support",railgun="support",heavy_plasma="support",bfg="support",mini_nuke_launcher="support"}
M.names={pistol={"手枪","Pistol"},rifle={"步枪","Rifle"},smg={"冲锋枪","SMG"},sg={"霰弹枪","Shotgun"},sr={"狙击枪","Sniper"},lmg={"轻机枪","LMG"},bow={"弓","Bow"},staff={"杖","Staff"},blade={"刀","Blade"}}
M.names.relic={"遗物","Relic"}
M.names.support={"支援","Support"}
M.names.bombardment={"轰炸","Bombardment"}
M.names.injector={"激活剂","Injector"}
M.names.medical={"医疗","Medical"}
M.order={"rifle","smg","sg","sr","lmg","pistol","bow","staff","blade","support","bombardment","relic","injector","medical"}
M.groups={
    rifle="primary",smg="primary",sg="primary",sr="primary",lmg="primary",
    pistol="versatile",bow="versatile",staff="versatile",blade="versatile",
    support="special",bombardment="special",relic="special",
    injector="survival",medical="survival",
}
M.reloadFamilies={rifle=true,smg=true,sg=true,sr=true,lmg=true,pistol=true}
for _,kind in ipairs({"salvage_bell","rewind_watch","stasis_hourglass","dustless_duster","mana_reactor"}) do
    M.family[kind]="relic"
end
local prefix="nh_weapon_mastery_"
local maxPoints=2147483647

local function run(state)
    if not state or state.profile==nil or state.runSerial==nil then return "" end
    return state.profile.."/"..state.runSerial
end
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

function M.bombardmentSpent(packs)
    if packs and packs>0 then award("bombardment",packs*5) end
end

function M.injectorSpent(durCost)
    local gain=math.max(15,math.floor((tonumber(durCost) or 20)+0.5))
    award("injector",gain)
end

function M.medicalSpent(durCost)
    local gain=math.max(10,math.floor((tonumber(durCost) or 15)+0.5))
    award("medical",gain)
end

local function clampRank(rank)
    return math.max(0,math.min(30,tonumber(rank) or 0))
end

function M.injectorRank() return M.familyRank("injector") end
function M.medicalRank() return M.familyRank("medical") end

function M.injectorCostScale(rank) return 1-0.45*clampRank(rank)/30 end
function M.injectorTimeScale(rank) return 1-0.50*clampRank(rank)/30 end
function M.injectorDurationScale(rank) return 1+0.90*clampRank(rank)/30 end

function M.medicalCostScale(rank) return 1-0.45*clampRank(rank)/30 end
function M.medicalTimeScale(rank) return 1-0.50*clampRank(rank)/30 end
function M.medicalDurationScale(rank) return 1+1.00*clampRank(rank)/30 end

function M.threshold(family,level)
    local light=family=="relic" or family=="bombardment" or family=="injector" or family=="medical"
    return 60*level+(light and 5 or 25)*level*(level-1)
end

function M.level(family,points)
    local lo,hi=0,30
    while lo<hi do
        local mid=math.ceil((lo+hi)/2)
        if points>=M.threshold(family,mid) then lo=mid else hi=mid-1 end
    end
    return lo
end

function M.familyRank(family)
    if not family or not M.names[family] or not GlobalsGetValue then return 0 end
    local ticket=GlobalsGetValue(prefix.."run","")
    if not ticket or ticket=="" or ticket~=GlobalsGetValue("noita_hideout_run_v1","") then return 0 end
    return M.level(family,live(family))
end

-- Gameplay callers run on the owning player. Network events and delayed
-- projectiles carry the original action's bonus instead of looking it up again.
function M.rank(kind)
    local family=M.family[kind]
    if not family then return 0 end
    local rank=M.familyRank(family)
    if kind=="dragon_king" then rank=rank+M.familyRank("relic") end
    return rank
end

function M.factorForRank(rank) return 1+rank/10 end
function M.factor(kind) return M.factorForRank(M.rank(kind)) end
function M.bombardmentRank() return M.familyRank("bombardment") end
function M.bombardmentFactor() return M.factorForRank(M.bombardmentRank()) end
function M.selfDamageFactorForRank(rank)
    return math.max(0,1-math.min(30,math.max(0,rank or 0))/30)
end
function M.selfDamageFactor() return M.selfDamageFactorForRank(M.bombardmentRank()) end

function M.points(state,family)
    local total=saved(state,family)
    local ticket=run(state)
    if ticket~="" and GlobalsGetValue and GlobalsGetValue(prefix.."run","")==ticket then return math.max(total,live(family)) end
    return total
end

function M.familyLabel(state,family,lang)
    local names=M.names[family]
    if not names then return end
    local points=M.points(state,family)
    local level=M.level(family,points)
    local title=(lang=="zh" and names[1] or names[2]).." Lv"..level
    if level==30 then return title end
    local floor=M.threshold(family,level)
    return title.." "..(points-floor).."/"..(M.threshold(family,level+1)-floor)
end

function M.bombardmentStatus(state)
    local points=M.points(state,"bombardment")
    local level=M.level("bombardment",points)
    local floor=M.threshold("bombardment",level)
    local nextNeed=level<30 and (M.threshold("bombardment",level+1)-floor) or nil
    return {level=level,points=points,progress=points-floor,next=nextNeed,
        factor=M.factorForRank(level),selfFactor=M.selfDamageFactorForRank(level)}
end

function M.bombardmentSummary(state,lang)
    local base=M.familyLabel(state,"bombardment",lang)
    local info=M.bombardmentStatus(state)
    local pct=math.floor(info.selfFactor*100+0.5)
    if lang=="zh" then return string.format("%s · 伤害 %.1f× · 自伤 %d%%",base,info.factor,pct) end
    return string.format("%s · %.1fx dmg · %d%% self",base,info.factor,pct)
end

function M.overview(state,lang)
    local zh=lang=="zh"
    local out={}
    for _,family in ipairs(M.order) do
        local names=M.names[family]
        local pts=M.points(state,family)
        local lv=M.level(family,pts)
        local floor=M.threshold(family,lv)
        local nextNeed=lv<30 and (M.threshold(family,lv+1)-floor) or nil
        local prog=pts-floor
        local ratio=nextNeed and math.max(0,math.min(1,prog/math.max(1,nextNeed))) or 1
        local factor=M.factorForRank(lv)
        local reloadPct=M.reloadFamilies[family] and math.floor((1-1/(1+lv*0.02))*100+0.5) or nil
        local selfPct=family=="bombardment" and math.floor(M.selfDamageFactorForRank(lv)*100+0.5) or nil
        local xpText=nextNeed and string.format("%d/%d",prog,nextNeed) or "MAX"
        local detail
        if family=="bombardment" then
            detail=zh and string.format("进度 %s · 伤害 %.1f× · 自伤 %d%%",xpText,factor,selfPct)
                or string.format("XP %s | %.1fx dmg | %d%% self-dmg",xpText,factor,selfPct)
        elseif family=="injector" then
            local cPct=math.floor(M.injectorCostScale(lv)*100+0.5)
            local tPct=math.floor(M.injectorTimeScale(lv)*100+0.5)
            local dMul=M.injectorDurationScale(lv)
            detail=zh and string.format("进度 %s · 耗耐 %d%% · 耗时 %d%% · 时长 %.2f×",xpText,cPct,tPct,dMul)
                or string.format("XP %s | %d%% cost | %d%% time | %.2fx dur",xpText,cPct,tPct,dMul)
        elseif family=="medical" then
            local cPct=math.floor(M.medicalCostScale(lv)*100+0.5)
            local tPct=math.floor(M.medicalTimeScale(lv)*100+0.5)
            local dMul=M.medicalDurationScale(lv)
            detail=zh and string.format("进度 %s · 耗耐 %d%% · 耗时 %d%% · 后效 %.2f×",xpText,cPct,tPct,dMul)
                or string.format("XP %s | %d%% cost | %d%% time | %.2fx tail",xpText,cPct,tPct,dMul)
        elseif reloadPct then
            detail=zh and string.format("进度 %s · 伤害 %.1f× · 换弹 -%d%%",xpText,factor,reloadPct)
                or string.format("XP %s | %.1fx dmg | -%d%% reload",xpText,factor,reloadPct)
        else
            detail=zh and string.format("进度 %s · 威力 %.1f×",xpText,factor)
                or string.format("XP %s | %.1fx power",xpText,factor)
        end
        out[#out+1]={
            id=family,
            name=zh and names[1] or names[2],
            group=M.groups[family] or "special",
            level=lv,
            points=pts,
            progress=prog,
            nextNeed=nextNeed,
            ratio=ratio,
            factor=factor,
            reloadPct=reloadPct,
            selfPct=selfPct,
            detail=detail,
        }
    end
    return out
end

function M.label(state,kind,lang)
    local family=M.family[kind]
    if not family then return end
    if kind=="dragon_king" then
        local names=M.names[family]
        local title=(lang=="zh" and names[1] or names[2]).." Lv"..M.level(family,M.points(state,family))
        return title.." · "..(lang=="zh" and "遗物" or "Relic").." Lv"..M.level("relic",M.points(state,"relic"))
    end
    return M.familyLabel(state,family,lang)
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
