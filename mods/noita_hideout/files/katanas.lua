local root="mods/noita_hideout/files/"
local K={order={"hf_blade","hf_murasama","dragon_king"},types={}}
-- shieldCostFraction is measured against one HUD shield cell.
K.zandatsu={chargeFrames=36,shieldPointsPerSecond=5,radius=160,shieldCostFraction=0.5,
    shieldRewardFraction=0.1,ammoReward=5,healthRewardFraction=0.05}
local flurry={id="flurry",zh="乱舞冲刺",en="Flurry sprint",cost=1,minCost=0,chargeFrames=15,interval=60}
local aura={id="empower",zh="剑气强化",en="Blade aura",cost=30,minCost=0,chargeFrames=30,duration=1800,damageMult=1.5}
K.aura=aura
local modeZh="长按右键 0.6 秒固定消耗半格护盾，进入静滞斩夺。余额不足半格时无法启动。每格为最大生命的一半，初始每格 50 点，扣 25 点可维持 5 秒。每消耗 5 点护盾可维持 1 秒。期间移动受限。按住左键连续快斩，再按右键可提前退出。斩夺亲手击杀敌人恢复最大护盾的 10%、5 点弹挂备弹和最大生命的 5%。"
local modeEn="Hold right-click for 0.6 seconds to spend half of one shield cell and enter stasis Blade Mode. You need at least half a cell to activate it. One cell holds half your maximum HP (initially 50 points), so paying 25 points grants 5 seconds. Every 5 shield points spent grants 1 second. Movement is restricted. Hold left-click to slash repeatedly and press right-click again to leave early. Each direct Blade Mode kill restores 10% of maximum shield, 5 reserve ammo points and 5% of maximum HP."
K.types.hf_blade={zh="高频振动刀",en="High-frequency blade",scrap=12,resources={mat_metal=35,mat_metametal=4,mat_metaceramic=2,arcane_scrap=6},chargeAttack="technique",chargeFrames=30,
    briefZh="可施展电能爆破斩。",briefEn="Charged volt cleave.",
    magazine=60,loadFrames=60,heavyBurst="shock",
    modes={
        {id="dart",zh="智能催眠镖",en="Tranquilizer dart",cost=3,minCost=0,chargeFrames=30},
        flurry,aura,
        {id="shock",zh="电能爆破斩",en="Volt cleave",cost=15,minCost=0,chargeFrames=30},
    },
    quickDamage=2,quickReach=36,quickFxReach=30,quickLunge=10,quickLungeFrames=3,quickWidth=12,quickFrames=5,quickCooldown=10,
    heavyDamage=6,heavyReach=140,heavyFxReach=116,heavyLunge=64,heavyLungeFrames=4,heavyWidth=36,heavyFrames=7,heavyCooldown=24,
    noteZh="60 点弹匣。点按免费挥刀，B 选刀技，R 装填。蓄满松开可射出智能催眠镖（3 点）、强化剑气 30 秒（30 点）或释放延迟电爆斩（15 点）。乱舞蓄满后按住维持，每秒 1 点，提升跑跳并自动迎击。"..modeZh,
    noteEn="60-round magazine. Tap for a free slash, B selects a technique, R reloads. Charge and release for a tranquilizer dart (3), a 30-second blade aura (30), or a delayed volt cleave (15). Hold flurry to sprint, jump higher and intercept threats (1/s). "..modeEn}
K.types.hf_murasama={zh="高频村正",en="High-frequency Murasama",scrap=24,resources={mat_metal=50,mat_metametal=8,mat_metaceramic=6,arcane_scrap=12},chargeAttack="technique",chargeFrames=36,
    briefZh="蓄力施展拔刀斩。",briefEn="Charged draw slash.",
    magazine=90,loadFrames=60,heavyBurst="glitter",
    modes={
        {id="draw",zh="子弹拔刀斩",en="Bullet draw",cost=5,minCost=0,chargeFrames=36},
        flurry,aura,
        {id="glitter",zh="烈焰爆破斩",en="Flame cleave",cost=30,minCost=0,chargeFrames=36},
    },
    quickDamage=2.4,quickReach=39,quickFxReach=32,quickLunge=12,quickLungeFrames=3,quickWidth=12,quickFrames=5,quickCooldown=10,
    dashDamage=7,dashReach=60,dashFxReach=50,dashDistance=120,dashFrames=6,dashWidth=16,dashCooldown=24,
    heavyDamage=8,heavyReach=180,heavyFxReach=150,heavyLunge=360,heavyLungeFrames=9,heavyWidth=48,heavyFrames=10,heavyCooldown=30,
    noteZh="90 点弹匣。点按免费挥刀，B 选技，R 装填。子弹拔刀斩蓄满闪红，松手花 5 点在起点爆破并冲刺。乱舞每秒 1 点，剑气强化 30 点维持 30 秒。烈焰爆破斩花 30 点，以三倍距离和范围斩击，命中后引爆闪烁炸弹。"..modeZh,
    noteEn="90-round magazine. Tap to slash, B selects, R reloads. Release the red flash for a bullet draw and a blast at takeoff (5). Flurry costs 1/s, blade aura costs 30 for 30s. Flame cleave triples draw range and travel and primes each enemy hit with a glitter bomb (30). "..modeEn}
K.types.dragon_king={zh="龙王",en="Dragon King",durability=90,warehouseCategory="collection",
    briefZh="时停中自由移动。",briefEn="Move in stasis.",
    chargeAttack="stasis_dash",chargeFrames=18,shortStasisFrames=120,
    quickDamage=3,quickReach=54,quickFxReach=46,quickLunge=14,quickLungeFrames=3,quickWidth=18,quickFrames=5,quickCooldown=10,
    dashDamage=8,dashReach=80,dashFxReach=68,dashDistance=160,dashFrames=8,dashWidth=20,dashCooldown=24,
    plunderDurationFrames=1800,plunderDurabilityCost=1,radius=160,freeMovement=true,
    slayingFrames=30*60,slayingFraction=0.34,
    noteZh="遗物太刀，无碎片制作配方。点按左键大范围快斩，长按左键 0.3 秒展开最多 2 秒的短暂静滞，松开向准星疾冲斩，全程免费。长按右键 0.6 秒仅消耗 1 点耐久，进入可自由移动的 30 秒静滞斩夺。按住左键连续快斩，再按右键提前退出。斩夺亲手击杀恢复最大护盾的 10%、5 点弹挂备弹和最大生命的 5%。耐久耗尽仍可快斩和使用免费左键技能。斩夺期间，你击杀的合格敌人对补给袋、塔罗和大红各有 25% 的重抽机会。开域同时进入斩龙，龙王每刀扣除敌人最大生命的 34%，退域后持续 30 秒。",
    noteEn="Relic katana with no scrap crafting recipe. Tap left-click for a wide slash. Hold left-click for 0.3 seconds to create up to 2 seconds of brief stasis and release to dash-slash toward the reticle at no resource cost. Hold right-click for 0.6 seconds to spend only 1 durability for 30 seconds of stasis Blade Mode with free movement. Hold left-click to slash repeatedly and press right-click again to exit. Each direct Blade Mode kill restores 10% of maximum shield, 5 reserve ammo and 5% of maximum HP. At zero durability, quick slashes and the free left-click skill remain available. Your eligible kills in Blade Mode gain a 25% reroll chance each for bags, tarot and red relics. Entering Blade Mode activates Dragon Slayer. Each Dragon King slash deals 34% of the enemy's maximum HP until 30 seconds after exit."}
for kind,d in pairs(K.types) do
    d.kind=kind
    d.noteZh=d.noteZh.." 所有斩击都能把接触刀刃的子弹沿刀尖方向弹出，包括自己和友军的子弹。"
    d.noteEn=d.noteEn.." Any slash can deflect shots along the blade, including your own and your allies' shots."
    d.file=root.."items/"..kind..".xml"
    d.icon=root.."items/"..kind.."_icon.png"
    d.sprite=root.."items/"..kind.."_sprite.xml"
    d.gripX,d.gripY,d.scale=56,32,0.5
    d.action="NH_"..kind:upper()
end

function K.item(kind)
    local d=K.types[kind]
    if d then return {kind=kind,name="$nh_hideout_"..kind,icon=d.icon,remaining=d.durability,
        rounds=d.magazine,mode=d.modes and 1} end
end

function K.valid(item)
    if type(item)~="table" or not K.types[item.kind] or (item.count~=nil and item.count~=1)
        or item.reserve~=nil then return false end
    local def=K.types[item.kind]
    if def.magazine then
        if item.remaining~=nil then return false end
        if item.rounds==nil and item.mode==nil then return true end -- pre-magazine warehouse record
        return type(item.rounds)=="number" and item.rounds==math.floor(item.rounds) and item.rounds>=0 and item.rounds<=def.magazine
            and type(item.mode)=="number" and item.mode==math.floor(item.mode) and def.modes[item.mode]~=nil
    end
    if item.rounds~=nil or item.mode~=nil then return false end
    local maximum=def.durability
    if not maximum then return item.remaining==nil end
    local n=item.remaining
    return type(n)=="number" and n>=0 and n<=maximum and n==math.floor(n)
end

function K.magazine(entity,def)
    local mag=EntityGetFirstComponentIncludingDisabled(entity,"VariableStorageComponent","nh_magazine")
    if not mag then
        mag=EntityAddComponent2(entity,"VariableStorageComponent",{_tags="nh_magazine",name=def.kind,
            value_int=def.magazine,value_float=1})
    end
    if mag and mag~=0 then return mag end
end

function K.recipe(kind)
    local d=assert(K.types[kind],"Unknown katana")
    if not d.scrap then return end
    local res={}
    for k,v in pairs(d.resources or {arcane_scrap=d.scrap}) do res[k]=v end
    return {id=kind,category="weapons",zh=d.zh,en=d.en,inputs={},resources=res,
        durationFrames=d.scrap*60,item=K.item(kind),noteZh=d.noteZh,noteEn=d.noteEn}
end

function K.kind(entity)
    if not entity or entity==0 then return end
    for _,kind in ipairs(K.order) do
        if EntityHasTag(entity,"noita_hideout_"..kind) then return kind end
    end
end

-- Keep the native wand lane and hand anchor, but let only the katana
-- controller use this item. An empty permanent action still starts vanilla's
-- gun/reload cycle when click_to_use is left at its default true value.
-- Repair the same entity so old saves keep their slot, cards and durability.
function K.repairNative(entity,kind)
    local actual=K.kind(entity)
    if not actual or (kind and actual~=kind) then return false end
    local ability=EntityGetFirstComponentIncludingDisabled(entity,"AbilityComponent")
    if not ability or not ComponentGetValue2(ability,"use_gun_script") then return false end
    ComponentSetValue2(ability,"click_to_use",false)
    ComponentObjectSetValue2(ability,"gun_config","reload_time",0)
    ComponentSetValue2(ability,"reload_time_frames",0)
    ComponentSetValue2(ability,"mReloadFramesLeft",0)
    ComponentSetValue2(ability,"mReloadNextFrameUsable",0)
    local def=K.types[actual]
    if def.magazine then
        local mag=K.magazine(entity,def)
        if not mag then return false end
        ComponentSetValue2(ability,"mana_max",def.magazine)
        ComponentSetValue2(ability,"mana",ComponentGetValue2(mag,"value_int"))
    end
    return true
end

-- The native gun system owns the weapon slot, while the katana runtime owns
-- combat. A permanent empty action prevents accidental native projectiles.
local lockAction=dofile(root.."weapons/builtin_action.lua")
local function prepareCard(entity,def)
    local ability=EntityGetFirstComponentIncludingDisabled(entity,"AbilityComponent")
    if not ability or not ComponentGetValue2(ability,"use_gun_script") then return false end
    if not lockAction(entity,def.action) then return false end
    -- Noita subtracts always-casts from the total when it displays editable slots.
    if ComponentObjectGetValue2(ability,"gun_config","deck_capacity")==0 then
        ComponentObjectSetValue2(ability,"gun_config","deck_capacity",1)
    end
    return true
end

function K.refreshLoadedCards()
    for _,entity in ipairs(EntityGetWithTag("nh_katana") or {}) do
        local def=K.types[K.kind(entity)]
        if def then prepareCard(entity,def) end
    end
end

function K.ensureBuiltInAction(entity,kind)
    kind=kind or K.kind(entity)
    local d=K.types[kind]
    if not d or not K.repairNative(entity,kind) then return false end
    return prepareCard(entity,d)
end

function K.registerItems()
    for _,id in ipairs(K.order) do
        local kind=id
        local d=K.types[kind]
        NHProducts.icons[kind]=d.icon
        NHTransfers.registerItem(kind,function(entity) return EntityHasTag(entity,"noita_hideout_"..kind) end,{
            warehouseCategory=d.warehouseCategory or "wand",
            capture=function(entity)
                local item=EntityGetFirstComponentIncludingDisabled(entity,"ItemComponent")
                local ability=EntityGetFirstComponentIncludingDisabled(entity,"AbilityComponent")
                if not item or not ability or not ComponentGetValue2(ability,"use_gun_script")
                    or EntityGetFirstComponentIncludingDisabled(entity,"ItemCostComponent") then return nil,"Katana unavailable." end
                -- The immutable katana record has no spell payload. Refuse
                -- foreign cards rather than destroying them during storage.
                for _,child in ipairs(EntityGetAllChildren(entity) or {}) do
                    local action=EntityGetFirstComponentIncludingDisabled(child,"ItemActionComponent")
                    if action and ComponentGetValue2(action,"action_id")~=d.action then
                        return nil,"Remove added spells before storing this katana."
                    end
                end
                local record=K.item(kind)
                if d.magazine then
                    local mag=K.magazine(entity,d)
                    if not mag then return nil,"Katana magazine unavailable." end
                    record.rounds,record.mode=ComponentGetValue2(mag,"value_int"),ComponentGetValue2(mag,"value_float")
                end
                if d.durability then record.remaining=ComponentGetValue2(item,"uses_remaining") end
                if not K.valid(record) then return nil,"Invalid katana durability." end
                return record
            end,
            restore=function(record,x,y)
                if not K.valid(record) or record.kind~=kind then return nil,"Invalid katana." end
                local entity=EntityLoad(d.file,x,y)
                if not entity or entity==0 then return nil,"Katana unavailable." end
                local item=EntityGetFirstComponentIncludingDisabled(entity,"ItemComponent")
                local ability=EntityGetFirstComponentIncludingDisabled(entity,"AbilityComponent")
                if not item or not ability or not ComponentGetValue2(ability,"use_gun_script") or not K.ensureBuiltInAction(entity,kind) then
                    EntityKill(entity)
                    return nil,"Katana unavailable."
                end
                if d.durability then ComponentSetValue2(item,"uses_remaining",record.remaining) end
                if d.magazine then
                    local mag=K.magazine(entity,d)
                    ComponentSetValue2(mag,"value_int",record.rounds or d.magazine)
                    ComponentSetValue2(mag,"value_float",record.mode or 1)
                    ComponentSetValue2(ability,"mana",record.rounds or d.magazine)
                end
                return entity
            end,
        })
    end
end
return K
