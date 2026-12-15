local M={
    order={"bandage","medkit","tactical_medkit","advanced_medkit"},
    types={
        bandage={
            zh="绷带",en="Bandage",uses=100,legacyUses=8,isPercent=true,
            healPercent=10,costPerHp=2.0,castFrames=30,
            afterSeconds=15,afterHealRate=0.25,afterDR=5,
        },
        medkit={
            zh="小医疗包",en="Medkit",uses=100,legacyUses=8,isPercent=true,
            healPercent=20,costPerHp=0.85,castFrames=60,
            afterSeconds=20,afterHealRate=0.35,afterDR=6,
        },
        tactical_medkit={
            zh="战术医疗包",en="Tactical medkit",uses=100,legacyUses=6,isPercent=true,
            healPercent=35,costPerHp=0.65,castFrames=90,
            afterSeconds=25,afterHealRate=0.45,afterDR=8,
        },
        advanced_medkit={
            zh="高端医疗包",en="Advanced medkit",uses=100,legacyUses=6,isPercent=true,
            healPercent=55,costPerHp=0.45,castFrames=120,
            afterSeconds=30,afterHealRate=0.60,afterDR=12,
        },
    },
}

for _,kit in pairs(M.types) do
    local fullHp=math.floor(100/kit.costPerHp+0.5)
    kit.noteZh=string.format("100%% 耐久，按缺血比例动态消耗（满耐约奶 %d%% 生命）。单次上限 %d%%、基础用时 %g 秒，完成后附带 %d 秒止血康复（缓回 + 减伤 %d%%）。",
        fullHp,kit.healPercent,kit.castFrames/60,kit.afterSeconds,kit.afterDR)
    kit.noteEn=string.format("100%% durability (proportional to missing HP / ~%d%% total). Up to %d%% HP in %gs + %ds recovery tail (+regen and %d%% DR).",
        fullHp,kit.healPercent,kit.castFrames/60,kit.afterSeconds,kit.afterDR)
end

function M.kitOf(kind)
    return M.types[kind] or (NHSurgeryKits and NHSurgeryKits.types[kind])
end

function M.isPercent(kind)
    local kit=M.kitOf(kind)
    return kit~=nil and kit.isPercent==true
end

function M.capacity(kind)
    local kit=M.kitOf(kind) or (NHShields and NHShields.supply(kind))
    return kit and kit.uses
end

function M.validUses(kind,n)
    local cap=M.capacity(kind)
    return cap and type(n)=="number" and n==math.floor(n) and n>=1 and n<=cap
end

function M.remaining(item)
    if item.remaining==nil and (item.kind=="bandage" or item.kind=="medkit") then return M.capacity(item.kind) end
    return item.remaining
end

function M.charges(item)
    local n=item.count
    if n==nil then n=1 end
    local left=M.remaining(item)
    if M.validUses(item.kind,left) and type(n)=="number" and n==math.floor(n) and n>=1 and n<=4 then
        return (n-1)*M.capacity(item.kind)+left
    end
end

function M.unpack(item,total)
    local cap=M.capacity(item.kind)
    if type(total)~="number" or total<1 or total>4*cap or total~=math.floor(total) then return false end
    item.count,item.remaining=math.ceil(total/cap),(total-1)%cap+1
    return true
end

function M.canCombine(kind,a,b)
    local cap=M.capacity(kind)
    return a and b and a+b<=4*cap and (a%cap==0 or b%cap==0)
end

function M.castFramesFor(kind,rank)
    local kit=M.kitOf(kind)
    if not kit then return 60 end
    local scale=(NHStore and NHStore.mastery and NHStore.mastery.medicalTimeScale)
        and NHStore.mastery.medicalTimeScale(rank) or 1
    return math.max(6,math.floor(kit.castFrames*scale+0.5))
end

-- Computes proportional missing-HP durability consumption + mastery scaling + zero-waste tail.
function M.computeUse(kind,missingPct,didCleanse,availDur,rank)
    local kit=M.kitOf(kind)
    if not kit then return nil end
    local mastery=NHStore and NHStore.mastery
    local costScale=(mastery and mastery.medicalCostScale) and mastery.medicalCostScale(rank) or 1
    local durScale=(mastery and mastery.medicalDurationScale) and mastery.medicalDurationScale(rank) or 1
    local wantHeal=math.min(math.max(0,tonumber(missingPct) or 0),kit.healPercent or 0)
    local rawCost=wantHeal*(kit.costPerHp or 1)+(didCleanse and (kit.cleanseBaseCost or 0) or 0)
    local needCost=math.max(1,math.ceil(rawCost*costScale))
    local avail=math.max(1,math.floor(tonumber(availDur) or kit.uses or 100))
    local spend,actualHeal,ratio
    if avail<needCost then
        spend=avail
        ratio=avail/needCost
        actualHeal=wantHeal*ratio
    else
        spend=needCost
        ratio=1.0
        actualHeal=wantHeal
    end
    local afterSec=math.max(1,math.floor((kit.afterSeconds or 15)*durScale*math.max(0.4,ratio)+0.5))
    return {
        spend=spend,
        needCost=needCost,
        healPct=actualHeal,
        ratio=ratio,
        afterSeconds=afterSec,
        afterHealRate=kit.afterHealRate or 0.3,
        afterDR=kit.afterDR or 5,
        afterCleanseWard=kit.afterCleanseWard==true,
    }
end

function M.item(kind,count)
    return {kind=kind,remaining=M.capacity(kind),count=count,name="$nh_hideout_"..kind,
        icon="mods/noita_hideout/files/items/"..kind..".png"}
end

function M.upgradeRecipe(kind,ingredient,herbs,essence,seconds)
    local kit=M.types[kind]
    return {id=kind,category="medical",facility="medical",zh=kit.zh,en=kit.en,durationFrames=seconds*60,
        inputs={},storedIngredient=ingredient,resources={herb=herbs,essence_healing=essence},item=M.item(kind,4),count=4,
        noteZh=kit.noteZh,noteEn=kit.noteEn}
end

return M
