local M={order={"travel_satchel","travel_pack","loot_case"},types={
    -- Travel Satchel (行囊): connects to Industrial Goods (T1-T2) & Mod Materials + light supplies.
    travel_satchel={zh="行囊",en="Satchel",gold=1,tarot=2,card=0,
        chances={industrial=40,food=20,medical=20,tool=20,dose=0},
        supplyChances={food=35,medical=35,tool=30,dose=0},
        materialBurst={stdMin=10,stdMax=20,metaChance=10,metaAmount=1},
        medical={"bandage","medkit","field_surgery_kit"},
        tools={"magic_tube","flare_gun","turret_pack","shield_charger","ammo_pack","sedative_launcher"}},
    -- Travel Pack (背包) & Lockbox (保险盒): pure combat consumables (NO industrial goods / materials).
    travel_pack={zh="背包",en="Backpack",gold=2,tarot=6,card=3,
        chances={food=0,medical=38,tool=34,dose=28},
        medical={"tactical_medkit","tactical_surgery_kit"},
        tools={"fire_tube","frost_tube","rocket_turret_pack","improved_shield_charger","improved_ammo_pack","sedative_launcher"},
        doses={"fire","lightning","frost","healing","quick_heal","haste","poison"}},
    loot_case={zh="保险盒",en="Lockbox",gold=3,tarot=16,card=9,red=1,
        chances={food=0,medical=32,tool=33,dose=35},
        medical={"advanced_medkit","advanced_surgery_kit"},
        tools={"shock_tube","derringer","shield_turret_pack","advanced_shield_charger","advanced_ammo_pack","sedative_launcher"},
        doses={"healing_2","regen_mana","shield","invisible","rage","physical","resist_all"}},
}}
local root="mods/noita_hideout/files/items/"
M.packKinds={"supply_pack","improved_supply_pack","advanced_supply_pack"}
local function definePack(level,zh,en,charger,ammo)
    local kind=M.packKinds[level]
    local loot=M.order[level]
    M.types[kind]={zh=zh,en=en,loot=loot,icon=root..kind..".png",legacyIcon=root..loot..".png",charger=charger,ammo=ammo}
end
definePack(1,"基础补给箱","Basic supply box","shield_charger","ammo_pack")
definePack(2,"进阶补给箱","Improved supply box","improved_shield_charger","improved_ammo_pack")
definePack(3,"高级补给箱","Advanced supply box","advanced_shield_charger","advanced_ammo_pack")
local function defineGift(level,zh,food,relic)
    M.types["gift_box_"..level]={zh=zh,en="Gift box "..level,guaranteedPack=M.packKinds[level],
        food=food,relic=relic,tarot=100-food-relic}
end
defineGift(1,"一级礼物盒",60,30)
defineGift(2,"二级礼物盒",50,35)
defineGift(3,"三级礼物盒",40,40)
function M.item(kind,count)
    return {kind=kind,count=count or 1,name="$nh_hideout_"..kind,icon=M.types[kind].icon or root..kind..".png"}
end

local function tarotFile(roll)
    local tarot=NHTarot or dofile("mods/noita_hideout/files/tarot.lua")
    return tarot.dropFile(roll)
end

local function giftBonusFile(bag,roll)
    local chance=roll(100)
    if chance<=bag.food then return root..NHFoods[roll(#NHFoods)].id..".xml" end
    if chance<=bag.food+bag.relic then
        local relics=NHRelics.dropFiles
        return relics[roll(#relics)]
    end
    return tarotFile(roll)
end

-- Stage the entire payout before charging the clicked item. Stored and
-- carried containers both open at the player's feet.
function M.open(player,kind,pay)
    local bag=M.types[kind]
    local tier=M.types[bag.loot] or bag
    local isSupplyBox=bag.loot~=nil
    local x,y=EntityGetTransform(player)
    local frame=GameGetFrameNum()
    local rollIndex=0
    local function roll(maximum)
        rollIndex=rollIndex+1
        return ProceduralRandomi(x+frame,y+player+rollIndex*7919,1,maximum)
    end
    local entities={}
    local dose,subtype,matGrants
    local function spawn(entity)
        if entity and entity~=0 then entities[#entities+1]=entity; return true end
        return false
    end
    local function payout()
        if bag.guaranteedPack then
            if not spawn(EntityLoad(root..bag.guaranteedPack..".xml",x-5,y-4)) then return end
            if not spawn(EntityLoad(giftBonusFile(bag,roll),x+5,y-4)) then return end
            return pay()
        end
        if isSupplyBox then
            if not spawn(EntityLoad(root..bag.charger..".xml",x-6,y-6)) then return end
            if not spawn(EntityLoad(root..bag.ammo..".xml",x+6,y-6)) then return end
        end
        for i=1,tier.gold do
            if not spawn(EntityLoad("data/entities/items/pickup/goldnugget.xml",x+i-2,y-3)) then return end
        end
        local chance=(isSupplyBox and tier.supplyChances) or tier.chances
        local draw=roll(100)
        local indCut=chance.industrial or 0
        local itemKind
        if indCut>0 and draw<=indCut and NHIndustrialGoods then
            local rTier=roll(100)<=65 and 1 or 2
            local pool=NHIndustrialGoods.byRarity[rTier]
            if pool and #pool>0 then
                itemKind=pool[roll(#pool)]
            else
                itemKind=NHFoods[roll(#NHFoods)].id
            end
        elseif draw<=indCut+chance.food then
            itemKind=NHFoods[roll(#NHFoods)].id
        elseif draw<=indCut+chance.food+chance.medical then
            itemKind=tier.medical[roll(#tier.medical)]
        elseif draw<=indCut+chance.food+chance.medical+chance.tool then
            itemKind=tier.tools[roll(#tier.tools)]
        else
            subtype=tier.doses[roll(#tier.doses)]
            dose=NHNative.spawn("dose",x-5,y-4,subtype)
            if not spawn(dose) then return end
        end
        if itemKind and not spawn(EntityLoad(root..itemKind..".xml",x-5,y-4)) then return end
        if roll(100)<=tier.tarot then
            if not spawn(EntityLoad(tarotFile(roll),x+5,y-4)) then return end
        end
        if tier.card>0 and roll(100)<=tier.card then
            local id=NHCompanions.order[roll(#NHCompanions.order)]
            if not spawn(EntityLoad(root.."card_"..id..".xml",x-9,y-5)) then return end
        end
        -- A supply box shares its tier's ordinary loot; the red roll belongs to the lockbox itself.
        if bag.red and roll(100)<=bag.red then
            local reds=dofile("mods/noita_hideout/files/red_collectibles.lua")
            if not spawn(EntityLoad(reds[roll(#reds)].file,x+9,y-5)) then return end
        end
        -- Travel satchel additionally yields a direct burst of mod materials into fieldMaterials.
        if not isSupplyBox and tier.materialBurst and NHMaterials then
            local b=tier.materialBurst
            local stdKey=NHMaterials.standardOrder[roll(#NHMaterials.standardOrder)]
            local stdAmt=b.stdMin+(roll(b.stdMax-b.stdMin+1)-1)
            matGrants={[stdKey]=stdAmt}
            if roll(100)<=b.metaChance then
                local metaKey=NHMaterials.metaOrder[roll(#NHMaterials.metaOrder)]
                matGrants[metaKey]=(matGrants[metaKey] or 0)+b.metaAmount
            end
        end
        if not pay(dose,subtype,matGrants) then return end
        if dose then NHDoses.confirmLoot(dose) end
        return true
    end
    if payout() then return true end
    for _,entity in ipairs(entities) do EntityKill(entity) end
end
return M
