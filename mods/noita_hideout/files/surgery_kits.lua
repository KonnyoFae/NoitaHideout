local kits={
    order={"field_surgery_kit","tactical_surgery_kit","advanced_surgery_kit"},
    types={
        field_surgery_kit={
            zh="野战手术包",en="Field surgery kit",uses=100,legacyUses=8,isPercent=true,
            healPercent=25,costPerHp=0.80,cleanseBaseCost=8,castFrames=180,
            afterSeconds=20,afterHealRate=0.30,afterDR=5,afterCleanseWard=true,
            ingredient="medkit",herbs=3,essence=2,workSeconds=30,
        },
        tactical_surgery_kit={
            zh="战术手术包",en="Tactical surgery kit",uses=100,legacyUses=6,isPercent=true,
            healPercent=40,costPerHp=0.60,cleanseBaseCost=8,castFrames=240,
            afterSeconds=30,afterHealRate=0.40,afterDR=8,afterCleanseWard=true,
            ingredient="tactical_medkit",herbs=5,essence=3,workSeconds=90,
        },
        advanced_surgery_kit={
            zh="高端手术包",en="Advanced surgery kit",uses=100,legacyUses=6,isPercent=true,
            healPercent=60,costPerHp=0.45,cleanseBaseCost=8,castFrames=300,
            afterSeconds=45,afterHealRate=0.55,afterDR=12,afterCleanseWard=true,
            ingredient="advanced_medkit",herbs=8,essence=4,workSeconds=180,
        },
    },
}

for _,kit in pairs(kits.types) do
    kit.noteZh=string.format("100%% 耐久，按缺血比例动态消耗。基础用时 %g 秒且受伤不中断，清除全异常并恢复最高 %d%% 生命，附带 %d 秒术后稳定期（常见异常防护 + 缓回 + 减伤 %d%%）。",
        kit.castFrames/60,kit.healPercent,kit.afterSeconds,kit.afterDR)
    kit.noteEn=string.format("100%% durability (proportional). %gs uninterruptible operation: cleanses debuffs / heals up to %d%% HP / grants %ds post-op ward (+regen and %d%% DR).",
        kit.castFrames/60,kit.healPercent,kit.afterSeconds,kit.afterDR)
end

function kits.recipe(kind)
    local kit=kits.types[kind]
    return {id=kind,category="medical",facility="medical",zh=kit.zh,en=kit.en,durationFrames=kit.workSeconds*60,
        inputs={},storedIngredient=kit.ingredient,resources={herb=kit.herbs,essence_healing=kit.essence},
        count=4,item={kind=kind,count=4,remaining=kit.uses,name="$nh_hideout_"..kind,icon="mods/noita_hideout/files/items/"..kind..".png"},
        noteZh=kit.noteZh,noteEn=kit.noteEn}
end

return kits
