local files = "mods/noita_hideout/files/"
NHEW=dofile(files.."ew.lua")
if ModIsEnabled and ModIsEnabled("quant.ew") and dofile(files.."ew_wait_peer.lua").install() then
    dofile(files.."ew_reinforce_patch.lua").install()
end
local expeditions=dofile(files.."ew_expeditions.lua")
dofile_once(files.."ew_items.lua")
local storm = dofile(files .. "storm/runtime.lua")
local deependDay,deependDayPending
dofile_once(files .. "store.lua")
dofile_once(files .. "bank.lua")
dofile_once(files .. "workshop_clock.lua")
local mountain_storage=dofile(files .. "mountain_storage.lua")
local terminals=dofile(files .. "terminals/station.lua")
local remoteTerminal=dofile(files .. "terminals/remote.lua")
local travel=dofile(files.."travel/network.lua")
travel.setMultiplayer(NHEW)
local terminalAccess=dofile(files.."terminals/access.lua")
local fireSupport=dofile(files.."fire_support.lua")
dofile_once(files .. "home_wand_edit.lua")
dofile_once(files .. "wand.lua")
NHSpellCompat=dofile(files.."spell_compat.lua")
dofile_once(files .. "potion.lua")
dofile_once(files .. "transfers.lua")
dofile_once(files .. "ew_deposit.lua")
NHInventoryUse=dofile(files .. "inventory_use.lua")
NHCompanions.registerItems()
NHCardWallets.registerItem()
NHRelics.registerItems()
NHTablets.register()
NHNativeValuables.register()
NHRedRelics.register()
NHIndustrialGoods.register()
NHVitalPickups.register()
NHSalvageBell=dofile(files.."salvage_bell.lua")
NHRewind=dofile(files.."rewind_watch.lua")
NHStormProducts.register()
dofile_once(files .. "products.lua")
NHFirearms.registerItems()
NHKatanas.registerItems()
NHPrimaryWeapons.registerItems()
NHSurgeryCleanse=dofile(files .. "surgery_cleanse.lua")
NHSurgery=dofile(files .. "surgery.lua")
dofile_once(files .. "perks.lua")
dofile_once(files .. "native_items.lua")
dofile_once(files .. "doses.lua")
dofile_once(files .. "quick_wheel.lua")
dofile_once(files .. "consumable_fx.lua")
NHMechRuntime = dofile(files .. "mech_runtime.lua")
local pickup=dofile(files .. "pickup.lua")
local migrateGroundItems,migrateSupportGuns
local deliverGift=dofile(files.."companions/gifts.lua")
local rescue=dofile(files.."rescue.lua")
local turretRuntime=dofile(files.."turret_runtime.lua")
local tarotRuntime=dofile(files.."tarot_runtime.lua")
local tarotSight=dofile(files.."tarot_sight.lua")
local shieldRuntime=dofile(files .. "shield_runtime.lua")
dofile_once(files .. "shield_feedback.lua")
local fissionZone=dofile(files .. "fission_zone.lua")
local ammoRuntime=dofile(files .. "ammo_runtime.lua")
local katanaRuntime=dofile(files.."katana_runtime.lua")
local tacticalRuntime=dofile(files.."tactical_runtime.lua")
dofile_once(files.."tactical_mobility.lua")
dofile_once(files.."combat_feedback.lua")
dofile_once(files.."hideout_restock.lua")
dofile_once(files .. "ui.lua")
NHNative.registerTranslations()

local deathScript=files.."enemy_loot.lua"
-- EW enumerates extra modules in its OnModInit, including when it loads first.
function OnModPreInit()
    if ModIsEnabled("quant.ew") then
        local modules="mods/quant.ew/files/api/extra_modules.lua"
        ModLuaFileAppend(modules,files.."ew_module.lua")
        ModLuaFileAppend(modules,files.."terminals/beacon_rpc.lua")
        ModLuaFileAppend(modules,files.."ew_claim.lua")
        ModLuaFileAppend(modules,files.."ew_reinforce_rpc.lua")
        ModLuaFileAppend(modules,files.."ew_reinforce_fx.lua")
        ModLuaFileAppend(modules,files.."tarot_vitality_ew.lua")
        ModLuaFileAppend(modules,files.."tarot_shared_health_ew.lua")
        ModLuaFileAppend(modules,files.."salvage_bell_ew.lua")
        ModLuaFileAppend(modules,files.."loot_bonuses_ew.lua")
        ModLuaFileAppend(modules,files.."katana_ew.lua")
    end
end
function OnModInit()
    dofile(files .. "storm/register.lua")
    ModLuaFileAppend("data/scripts/biomes/lake_statue.lua",files.."terminals/beacon_lake_scene.lua")
    ModLuaFileAppend("data/scripts/biomes/teleroom.lua",files.."terminals/beacon_portal_scene.lua")
    ModLuaFileAppend("data/scripts/buildings/teleroom.lua",files.."terminals/beacon_portal_door.lua")
    ModRegisterAudioEventMappings(files.."reactor_audio/events.txt")
    ModRegisterAudioEventMappings(files.."reload_audio/events.txt")
    dofile(files .. "loot_spawn_sources.lua")()
    ammoRuntime.registerControllers()
    NHFirearms.modes.register(NHFirearms.mods)
    NHPrimaryWeapons.bakeWorldSprites()
    dofile("mods/noita_hideout/files/mastery_effects.lua").registerProjectiles()
    ModLuaFileAppend("data/scripts/gun/gun_actions.lua",files.."firearm_actions.lua")
    ModLuaFileAppend("data/scripts/gun/gun_actions.lua",files.."experimental/actions.lua")
    local fbHookScript = files .. "combat_damage_hook.lua"
    for _,base in ipairs({"basic","flying","robot","robot_boss_limbs"}) do
        local path="data/entities/base_enemy_"..base..".xml"
        local xml=ModTextFileGetContent(path)
        if xml and xml:match("</Entity>%s*$") then
            local inject = ""
            if not xml:find(deathScript,1,true) then
                inject = inject .. '<LuaComponent _tags="nh_bag_drop" script_death="'..deathScript..'" execute_every_n_frame="-1" />'
            end
            if not xml:find(fbHookScript,1,true) then
                inject = inject .. '<LuaComponent _tags="nh_fb_watch" script_damage_received="'..fbHookScript..'" execute_every_n_frame="-1" />'
            end
            if inject ~= "" then
                ModTextFileSetContent(path,(xml:gsub("</Entity>%s*$",inject.."</Entity>")))
            end
        end
    end
    NHWand.registerTemplates()
    NHPotion.readTemplates()
    NHVitalPickups.patchVanillaXmls()
end

function OnModPostInit()
    if ModIsEnabled("deep_end") then
        deependDay=dofile(files.."deepend_day.lua")
        deependDay.patchRewards()
        deependDayPending=true
    end
    dofile(files.."tarot_sight_shader.lua")
    if not ModIsEnabled("new_enemies") then return end
    dofile(files.."tarot_sight_ne.lua")()
    local path = "data/entities/misc/healthbar_dummy.xml"
    if not ModDoesFileExist(path) then return end
    local xml = ModTextFileGetContent(path)
    if not xml then return end

    -- New Enemies fills the proxy after EntityLoad returns. Its old one-frame
    -- lifetime ends before a LuaComponent can check what the registry supplied.
    local seeded = xml:gsub("<DamageModelComponent%s[^>]*>", function(tag)
        if tag:find('%swait_for_kill_flag_on_death="1"') and not tag:find("%smax_hp%s*=") then
            return (tag:gsub('%shp="0"', ' hp="1" max_hp="1"', 1))
        end
    end, 1)
    if seeded == xml then return end
    local fixed, lifetime = seeded:gsub('(<LifetimeComponent%s+)lifetime="1"(%s*/>)', '%1lifetime="2"%2', 1)
    local guard = '<LuaComponent script_source_file="' .. files .. 'enemy_proxy_healthbar.lua" execute_every_n_frame="1" />'
    local bars
    fixed, bars = fixed:gsub('<BossHealthBarComponent%s+in_world="1"%s*/>',
        '<BossHealthBarComponent _enabled="0" gui="0" in_world="0" />' .. guard, 1)
    if lifetime == 1 and bars == 1 then ModTextFileSetContent(path, fixed) end
end

local run_key = "noita_hideout_run_v1"
local home_x_key, home_y_key = "noita_hideout_origin_x", "noita_hideout_origin_y"
local state, run_id, home_x, home_y, player_id
local popup
local opened, mouse_release, case_open = false, false, nil
local lang, status, last_error = "en", "", nil
local model_cache, next_attempt = nil, 0
local last_dose_frame = -1
local left_down,fire_request=false,nil
local collectible_fire_down=false
local quick_click={player=nil,handled=false}
local last_pickup_press
local legacy_migrated=false
local right_use
-- A paid link belongs to this player and lasts through one opening of the native inventory.
local inventory_aim={x=1,y=0}
local next_room_check,pending_visits=0,{}
local blocked_production
local bank_synced=false
local wallet_allowed
local waiting_since,waiting_notice,waiting_profile

local function tr(zh, en)
    return lang == "zh" and zh or en
end

local error_translations = {
    ["Committed hideout data missing; restore matching settings and save data."]="已保存的藏身处档案数据缺失，已停止读取。请恢复同一份完整存档备份。",
    ["Latest committed hideout snapshot unavailable; restore a matching backup"]="最新藏身处档案无法通过校验，已停止读取。请保留现状并恢复完整备份。",
    ["Hideout revision missing; restore a matching backup"]="藏身处档案记录不完整，已停止读取。请恢复匹配的完整备份。",
    ["Save profile directory missing. Restore matching settings."]="当前存档与藏身处档案目录不匹配，请恢复同一份完整备份。",
    ["Newer hideout profile. Update the mod."]="档案由更新版本的藏身处创建，请先更新模组。",
    ["Settings readback failed"]="本次保存未通过读回校验，操作未完成。请保留存档并检查游戏保存状态。",
    ["Profile changed. Reload and retry."]="档案已被其他操作更新，请重新打开藏身处后重试。",
    ["Prototype profile exceeds 1 MiB"]="个人档案已达 1 MiB 上限。请先取出物品腾出空间，再重试。",
    ["Hideout profile needs room to finish its deposit (1 MiB)"]="个人档案空间不足，需为待完成的入库保留空间。请先取出仓库物品后重试。",
    ["A charged shield is required."]="请装备至少还有半格充能的护盾。",
    ["Not enough shield charge."]="护盾充能不足，开启斩夺需要半格护盾。",
    ["Pick up this item before storing it."]="请先用原版交互拾取，再从自己的物品栏存入。",
    ["The original owner must handle this legacy item."]="这件旧物品的来源无法在联机中确认，已保留原物。",
    ["This container belongs to another profile."]="这只容器的内容保存在另一位玩家的档案中，已保留原物。",
    ["A free personal inventory slot is required."]="请先腾出一个个人物品栏位。",
    ["Waiting for item ownership. Try again."]="正在等待房主确认物品归属，请稍后重试。",
    ["Another player claimed this item."]="另一位玩家已预留或存入这件物品。",
    ["Another deposit is pending."]="已有一件物品正在入库，请先完成或取消。",
    ["Could not lock this item for deposit."]="无法锁定这件物品，已停止入库。",
    ["Not enough room in the hideout profile to finish this deposit."]="藏身处档案空间不足，无法完成这次入库。",
    ["The item could not be stored."]="这件物品未能入库。",
    ["The selected item changed before deposit."]="物品已发生变化，已停止入库。",
    ["Mech Hangar level too low."]="机甲整备库等级不足，请先扩建升级。",
    ["Blueprint already unlocked."]="该机甲模块蓝图已解锁。",
    ["Blueprint is locked."]="该机甲模块蓝图尚未解锁。",
    ["Module storage is full."]="机甲部件库存已达上限。",
    ["EN output overloaded."]="机甲总出力超过动力核心上限，请调整配装。",
    ["Missing manufactured mech modules."]="当前配装存在尚未制造的消耗性模块。",
    ["Incomplete mech loadout."]="请先填满全部 6 个必填机甲槽位。",
    ["Active mech is already intact."]="当前现役机甲状态完好，无需修复。",
    ["No active mech in service."]="当前没有服役中的现役机甲。",
    ["Need 10 of each logistics pack for emergency repair."]="紧急抢修需要四种支援资源包各 10 件。",
    ["Mech is disabled; repair via kills/gold or use 4x10 logistics packs."]="机甲处于大破状态，请通过杀敌/藏身处金币修复或消耗 4x10 支援包抢修。",
    ["The item could not be located."]="未找到申请入库的原物。",
    ["Could not verify a local deposit receipt. The item remains locked."]="暂时无法核实本机的入库记录，物品仍由藏身处保管。",
    ["Storage access is no longer available."]="已离开存取范围，入库申请已撤销。",
    ["Destination is no longer accessible."]="当前无法使用原先选定的存入位置。",
    ["Item ownership could not be verified."]="无法核实这件物品的联机归属，已保留原物。",
    ["Entangled Worlds handles player death."]="EW 接管联机死亡判定，已有保单和同伴会保留。",
    ["Wallet transfers are unavailable with shared gold."]="EW 共享金币或连接待确认期间，私人银行暂停存取。",
    ["Spell recipe unavailable."]="尚未解锁此法术的合成配方。",
    ["Fire support unavailable."]="请装备数据链并建造火力支援站。",
    ["No clear strike path."]="目标附近没有可用弹道，请重新标记。",
    ["Supply support unavailable."]="请装备数据链并建造补给支援站。",
    ["Not enough supply logistics packs."]="补给资源包不足。",
    ["Not enough intel logistics packs."]="情报资源包不足。",
    ["Not enough reinforcement logistics packs."]="增援资源包不足。",
    ["No room for reinforcement."]="身边没有足够空间部署增援。",
    ["Reinforcement deployment failed."]="增援部署失败。",
    ["Support station level too low."]="当前支援站等级不足。",
    ["Radar already active."]="该雷达已生效。",
    ["Recon scan failed."]="探查启动失败。",
    ["Data link unavailable."]="数据链连接已中断。",
    ["This Kammi has already been activated."]="卡密已经启动。",
    ["Item unavailable."]="物品当前无法存取。",
    ["No clear supply landing site."]="附近没有可供补给舱降落的空地。",
    ["Supply pod could not open."]="补给箱未能全部弹出，本次投送未扣费。",
    ["Not enough strike logistics packs."]="轰炸资源包不足，轰炸未发射。",
    ["Kennel is required."] = "请先建造狗窝。",
    ["Cattery is required."] = "请先建造猫窝。",
    ["Invalid loot stack."] = "战利品容器数量无效。",
    ["Invalid bandage count."] = "绷带的剩余卷数无效。",
    ["Invalid throwable count."] = "投掷物的剩余数量无效。",
    ["Need a free slot for the used item."] = "需要一个空格存放使用后的物品。",
    ["Invalid medkit."] = "医疗包的剩余次数无效。",
    ["Invalid surgery kit."] = "手术包的使用次数无效。",
    ["Equipment slot occupied."] = "装备槽已占用，请先取出。",
    ["Shield or charger unavailable."] = "请先装上护盾和充能器。",
    ["No broken shield cell."] = "护盾没有碎格，已保留充能器。",
    ["Invalid shield equipment."] = "护盾的储能记录无效。",
    ["Invalid backpack equipment."] = "背包装备数据无效。",
    ["Cannot store a backpack inside a backpack."] = "背包内不能再嵌套存放背包。",
    ["Empty some backpack slots before switching to a smaller pack."] = "请先腾出部分背包格，再换装更小的背包。",
    ["Empty the backpack before removing it."] = "请先清空背包内物品，再卸下背包。",
    ["Deposit carried materials at a hideout access point before switching to a smaller pack."] = "请先前往存取点自动存入随身材料，再换装更小的背包。",
    ["Deposit carried materials at a hideout access point before removing the backpack."] = "请先前往存取点自动存入随身材料，再卸下背包。",
    ["Item cannot be placed in rig quick-slots."] = "该物品无法放入弹挂快捷栏。",
    ["Empty excess quick-slots before switching to a smaller rig."] = "请先腾出多余的快捷栏位，再换装低级弹挂。",
    ["Empty excess quick-slots before removing the rig."] = "请先腾出多余的快捷栏位（保留不超过 2 格），再卸下弹挂。",
    ["Unknown material."] = "未知的材料品类。",
    ["Unknown material trade."] = "无效的材料交易请求。",
    ["Invalid quantity."] = "交易数量无效。",
    ["Invalid trade quote."] = "价格校验失败，请重试。",
    ["Price exceeds safe limit."] = "交易总额超出上限。",
    ["Invalid industrial trade."] = "无效的工业品交易请求。",
    ["Invalid industrial stack."] = "工业品堆叠数量无效。",
    ["No industrial goods to sell."] = "工业品库中没有可出售的物品。",
    ["Collection needs room for the reward cards."] = "藏品库空间不足，无法容纳分解产出的卡片。",
    ["Carried material capacity full."] = "随身材料仓已满，请先前往存取点自动入库。",
    ["Could not pack lost loadout crate."] = "未能打包遗落战备箱。",
    ["Tactical weapons can only be equipped in tactical slots."] = "模组武器只能装在战术武器槽或模组物品栏中，按 Q 切入战术模式使用。",
    ["No tactical weapon equipped."] = "尚未在装备栏挂载模组武器。",
    ["Unknown primary weapon chassis."] = "未知的主武器基底。",
    ["Weapon station level too low for this track."] = "武器工位等级不足，无法强化到该档位。",
    ["Weapon station Lv 2 is required for Slot B modules."] = "B 槽弹道改造需要 2 级武器工位。",
    ["Weapon station Lv 3 is required for Slot C modules."] = "C 槽右键战术模块需要 3 级武器工位。",
    ["Relic unavailable."] = "此物品无法装入这个遗物插槽。",
    ["Card wallet changed."] = "卡片夹已移动，请重新选择。",
    ["Card wallet slot unavailable."] = "卡片夹栏位已改变，或此格无法叠放该卡。",
    ["Invalid card wallet."] = "卡片夹记录无效。",
    ["Could not create card wallet."] = "未能生成卡片夹。",
    ["Select a carried summon card."] = "请从原版道具栏选择一张召唤卡。",
    ["Hold a wand or flask first."] = "请先拾取并切换到手中的魔杖或药瓶。",
    ["This item has no storage adapter."] = "仓库尚未适配这件物品。",
    ["Wrong loading slot."] = "请将药瓶和粉末袋放入各自的装卸格。",
    ["Incompatible material."] = "这个容器无法装载该物料。",
    ["Container is empty."] = "容器已经为空。",
    ["No stock or free capacity."] = "库存已用尽或容器已满。",
    ["Inventory slot changed."] = "目标栏位已变动。",
    ["Spell catalog is not ready."] = "本局法术列表尚未就绪，请稍后再试。",
    ["Spell is not loaded."] = "本局未加载这张法术。",
    ["Store this spell loose or on a wand to discover it."] = "请先将这张法术或装有它的法杖存入仓库或安全箱，登记后即可复刻。",
    ["Material catalog is not ready."] = "本局物料列表尚未就绪，请稍后再试。",
    ["Material stock changed."] = "该种物料的库存已改变，请重新确认数量。",
    ["Material is available in this game."] = "本局仍可使用这种物料，库存已保留。",
    ["Container contents changed."] = "容器内容已改变，请重新查看要清理的成分。",
    ["Invalid stored wand deck."] = "无法核对这根法杖的法术记录，已保留原物。",
    ["Unknown dragon nest wand."] = "找不到这根龙巢法杖的原始配置，已保留原物。",
    ["Spell compatibility has changed. Reopen this item."] = "法术状态已变化，请重新打开此物品。",
    ["The stored wand template is unavailable."] = "存储的魔杖依赖缺失，请恢复原模组。",
    ["No storable replacement spell is available."] = "本局没有可存入仓库的替代法术。",
    ["Could not rebuild this spell with its current action."] = "当前法术无法重建，原物已保留。",
    ["Could not verify the rebuilt wand."] = "重建的魔杖未通过校验，原物已保留。",
    ["Slot unavailable."] = "目标格无法接收这件物品。",
    ["No free destination slot."] = "没有可接收这件物品的栏位。",
    ["Item is no longer in this container."] = "物品已移出该容器。",
    ["Material storage is full."] = "物料库的种类格已满。",
    ["Construction unavailable."] = "这项建设尚未开放。",
    ["Upgrade level changed."] = "项目等级已变动，请重新查看。",
    ["Not enough construction resources."] = "建设所需的库存不足。",
    ["Facility is locked."] = "请先扩建对应的工位。",
    ["Spell not unlocked in this save."] = "请先在当前存档中解锁这张原版法术。",
    ["Product storage is full."] = "成品所属仓库没有可预留的空格。",
    ["Perk already equipped."] = "已装备同一种特质。",
    ["No packable perk nearby."] = "附近没有可封装的特质。",
    ["Could not activate perk."] = "未能激活这项特质。",
    ["Could not create packed perk."] = "未能生成特质物品。",
    ["Another order is active."] = "工坊已有一张在制订单。",
    ["Not enough bulk ingredients."] = "物料库存中的原料不足。",
    ["Not enough workshop resources."] = "仓库中的制造资源不足。",
    ["Missing stored ingredient."] = "消耗品仓库中缺少所需成品。",
    ["Farm plot changed."] = "田块已变化，请重新选择。",
    ["Unknown crop."] = "无法识别这种作物。",
    ["Farm equipment is required."] = "种植这类作物需要先扩建农业设备。",
    ["A farm plot is required."] = "请先开垦一块田。",
    ["Livestock equipment is required."] = "请先扩建畜牧设备。",
    ["Beehive is required."] = "请先建造蜂箱。",
    ["Dragon nest is required."] = "请先建造龙巢。",
    ["Gel pool is required."] = "请先建造凝胶池。",
    ["No matching pen is free."] = "这种幼畜的栏舍已满。",
    ["Livestock collection changed."] = "栏舍已变化，请重新选择。",
    ["Missing catalyst."] = "物料库中缺少所需的催化样品。",
    ["Invalid gold transfer."] = "无法识别这笔存取操作。",
    ["Invalid gold amount."] = "请输入有效的金币数额。",
    ["Not enough carried gold."] = "随身金币不足。",
    ["Not enough stored gold."] = "存钱罐余额不足。",
    ["Unknown shop item."] = "找不到这项转化。",
    ["Not enough hideout resources."] = "藏身处资源不足，请先在消耗品页转入资源。",
    ["Invalid supply trade."] = "此物品不支持这项交易。",
    ["Supplies storage is full."] = "消耗品仓库没有空格。",
    ["Equipment storage is full."] = "装备仓库没有空格。",
    ["Item ID limit reached."] = "藏身处无法再分配新的物品编号。",
    ["Wallet is full."] = "钱包余额已达上限。",
    ["Piggy bank is full."] = "存钱罐余额已达上限。",
    ["Wallet unavailable."] = "当前钱包无法存取金币。",
    ["Gold transfer exceeds the exact integer range."] = "这笔转账超过可精确记录的金额。",
    ["Already insured."] = "已投保，一次救援后可再次购买。",
    ["Not enough arcane scrap."] = "奥术物质不足。",
    ["Insurance policy changed."] = "保单已变更。",
    ["Invalid wallet receipt."] = "钱包转账记录异常。",
    ["Could not record the wallet transfer."] = "钱包转账记录写入失败，将重试。",
    ["Could not update the wallet."] = "钱包写入失败，将重试。",
    ["Waiting for wallet settlement."] = "待随身金币或钱包空间足够后，将继续结算。",
    ["Not enough empty containers."] = "容器仓库里可用的空容器不足。",
    ["Only empty containers can be dismantled."] = "只能拆解仓库内已清空的普通物料容器。",
    ["No essence for this spell."] = "这张法术没有对应的精华。",
    ["Resource storage is full."] = "这项资源的库存已满。",
    ["Invalid salvage mode."] = "无法识别所选的拆解方式。",
    ["Collectible exhausted."] = "这件藏品的耐久已耗尽，仍可在藏品页全额分解。",
    ["Collection needs room for the reward cards."] = "藏品页空间不足，请为奖励卡腾出位置后重试。",
    ["Rewind already active."] = "倒流表已经启动。",
    ["Field already active."] = "这件遗物的领域仍在生效。",
    ["Reactor already active."] = "堆芯直通仍在生效。",
    ["Shared health cannot be rewound."] = "EW 共享血量模式下无法启动倒流表。",
    ["Rewind unavailable."] = "当前无法记录倒流锚点。",
    ["Bell sync unavailable."] = "联机打捞钟尚未就绪，请稍后重试。",
    ["The selected item is no longer in your quick inventory."] = "这件物品已经离开快捷栏。",
    ["The case is already in your inventory."] = "安全箱就在你的道具栏里。",
    ["The case is already within reach."] = "安全箱就在附近，可按 G 开箱。",
    ["No dose available."] = "针剂包已空。",
    ["Pouch unavailable."] = "这只针剂包已不在原处。",
    ["Could not mark the pouch."] = "未能标记这只针剂包。",
    ["Hold your injector pouch first."] = "请先取回这只针剂包。",
    ["Secure valuables slot is full."] = "贵重物品格已满。",
    ["This syringe is no longer available."] = "这支针剂已经用掉或收回。",
    ["Could not create the stimulant effect."] = "无法创建激活剂效果。",
    ["Health is full."] = "生命值已满。",
    ["Unknown hideout item."] = "未能识别这件藏身处物品。",
    ["Only a recognized ordinary flask can be stored"] = "未能识别这个瓶子的类型。",
    ["This flask has attachments that cannot be restored"] = "药瓶带有无法还原的附件，已保留原瓶。",
    ["Unsupported flask script"] = "药瓶带有无法还原的脚本，已保留原瓶",
    ["Unsupported flask state"] = "药瓶带有无法还原的自定义状态，已保留原瓶",
    ["Unsupported flask component"] = "药瓶带有无法还原的组件，已保留原瓶",
    ["Duplicate ItemAIKnowledgeComponent"] = "物品带有重复的 AI 识别组件，无法确认应使用哪一份。",
    ["Cannot inspect ItemAIKnowledgeComponent"] = "无法读取物品的 AI 识别组件。",
    ["Unsupported item AI field"] = "物品的 AI 识别组件包含尚未支持的字段",
    ["Invalid item AI field"] = "无法准确读取物品的 AI 识别字段",
    ["Invalid stored item AI knowledge"] = "库存中的物品 AI 识别记录无效。",
    ["Could not restore ItemAIKnowledgeComponent"] = "无法在取出的物品上还原 AI 识别组件。",
    ["Item AI readback mismatch"] = "取出时 AI 识别状态未能正确还原",
    ["Unsupported flask tag"] = "药瓶带有无法还原的标签，已保留原瓶",
    ["Cannot inspect flask components"] = "无法检查药瓶的组件，已保留原瓶。",
    ["Cannot inspect flask script"] = "无法检查药瓶脚本，已保留原瓶。",
    ["This flask still has a shop price"] = "这只药瓶仍带有商店价格。",
    ["Flask contains a quantity that cannot be restored exactly"] = "这瓶药水的余量无法精确还原，已保留原瓶。",
    ["Unsupported wand template"] = "未适配的魔杖模板",
    ["Unknown wand template"] = "未能识别魔杖模板",
    ["Unsupported wand script"] = "魔杖带有无法还原的脚本",
    ["Deepend must be enabled to restore this wand."] = "请启用深渊模组后再取出这根魔杖，仓库记录已保留。",
    ["Deepend must be enabled to restore this spell."] = "请启用深渊模组后再取出这张法术，仓库记录已保留。",
    ["Deepend sword is missing its native behavior."] = "深渊剑杖缺少原有的手持效果，已保留原杖。",
    ["Could not verify Deepend sword particles"] = "无法确认深渊剑杖的粒子组件",
    ["Could not verify Deepend wand script"] = "无法确认深渊魔杖的脚本设置",
    ["Unsupported Deepend spell configuration"] = "这张深渊法术的组件与原有模板不符",
    ["Deepend scope has a pending shot"] = "深渊瞄准镜正准备射击，请等射击结束后再存入。",
    ["Duplicate wand shop pickup effect."] = "魔杖带有重复的商店拾取特效。",
    ["Could not verify the shop pickup effect."] = "无法核实商店拾取特效。",
    ["Invalid wand shop pickup state."] = "魔杖的商店拾取特效状态无效。",
    ["Unsupported wand component"] = "魔杖带有无法还原的组件",
    ["Unsupported wand variable"] = "魔杖带有无法还原的状态",
    ["Wand is still generating"] = "魔杖仍在生成，请稍后重试",
    ["Cannot store a wand with an outstanding shop price"] = "这根魔杖仍带有商店价格。",
    ["Missing flask component"] = "瓶子缺少必要组件",
    ["Unsupported wand attachment"] = "魔杖带有无法还原的附件",
    ["Unsupported spell script"] = "法术带有无法还原的脚本",
    ["Unsupported spell attachment"] = "法术带有无法还原的附件",
    ["Unsupported spell variable"] = "法术带有无法还原的状态",
    ["Could not verify the original hitbox after Unseen."] = "无法确认原碰撞框，已保留原物。",
    ["Wait for Unseen or Swallowed to wear off before storing this item."] = "请等隐形或吞噬效果结束后再存入。",
}

local function report(problem)
    local raw = tostring(problem)
    local reason = raw:gsub('^.-%.lua"?%]?:%d+:%s*', "")
    status = reason
    if lang == "zh" then
        local key, detail = reason:match("^(.-): (.+)$")
        if error_translations[reason] then status = error_translations[reason]
        elseif key and error_translations[key] then status = error_translations[key] .. "（" .. detail .. "）" end
    end
    if raw ~= last_error then
        last_error = raw
        NHUI.notify(status,true)
        GamePrint("[Hideout] " .. status)
        print("[noita_hideout] " .. raw)
    end
end

local function feedback(message)
    last_error, status = nil, message
    NHUI.notify(message)
end

local function surgery_feedback(result,kind,subtype,extra)
    if kind=="dose" then
        if result=="completed" then
            local d=NHInjectors.get(subtype)
            local name=d and tr(d.zh,d.en) or tr("激活剂","Injector")
            feedback(tr("已注射 ","Injected ")..name..tr("，剩余耐久 "," · Durability ")..tostring(extra or 0).."%")
        elseif result=="interrupted" then
            feedback(tr("注射中断，针剂已保留。","Injection interrupted. Syringe kept."))
        end
        return
    end
    if NHMedkits.types[kind] then
        if result=="completed" then feedback(tr("包扎完成。","Treatment complete."))
        elseif result=="interrupted" then feedback(tr("治疗中断，使用次数已保留。","Treatment interrupted. Use kept.")) end
        return
    end
    if NHFirearms.packs[kind] then
        if result=="completed" then feedback(tr("备弹已补入弹挂。","Ammo rig resupplied."))
        elseif result=="interrupted" then feedback(tr("补弹中断，已保留耐久。","Resupply interrupted. Use kept.")) end
        return
    end
    if NHShields.chargers[kind] then
        if result=="interrupted" then feedback(tr("充能中断，已保留耐久。","Charging interrupted. Use kept."))
        elseif result=="completed" then
            feedback(tr("碎盾已修复。","Shield repaired."))
            if player_id and EntityGetIsAlive(player_id) then
                local _, curC, d = shieldRuntime.activeShield(player_id)
                local maxC = (d and d.cells or 2) * NHShields.cell
                NHShieldFeedback.emit(player_id, (curC >= maxC) and "full_charge" or "cell_full", {
                    before = math.max(0, curC - NHShields.cell), after = curC, maxCharge = maxC
                })
            end
        elseif result=="unneeded" then feedback(tr("没有碎盾需要修复。","No broken shield cell.")) end
        return
    end
    if result=="interrupted" then feedback(tr("手术中断，手术包已保留。","Surgery interrupted. Kit kept."))
    elseif result=="completed" then feedback(tr("手术完成。","Surgery complete."))
    elseif result=="unneeded" then feedback(tr("生命已满，无需手术。","At full health with no condition to treat.")) end
end

local last_auto_deposit_rev, last_surge_reset_cycle

local function invalidate()
    state, run_id, model_cache = nil, nil, nil
    bank_synced=false
    last_auto_deposit_rev, last_surge_reset_cycle = nil, nil
    next_attempt = GameGetFrameNum() + 60
end

local function save(draft,only_time,passive)
    local cached=only_time and model_cache
    if cached and cached.profile_revision~=draft.revision then cached=nil end
    NHAffinity.sync(draft)
    NHStore.mastery.sync(draft)
    shieldRuntime.snapshot(draft,player_id)
    tacticalRuntime.snapshot(draft,player_id)
    local ok, err = NHStore.commit(draft)
    if not ok then
        if passive and tostring(err):find("1 MiB",1,true) then
            blocked_production={profile=draft.profile,run=draft.runSerial,revision=draft.revision}
            if state.revision~=draft.revision then
                local saved=NHStore.load()
                if saved and saved.profile==draft.profile and saved.runSerial==draft.runSerial
                    and saved.ewActive==draft.ewActive then state,model_cache=saved,nil end
            end
            report(tr("个人档案已达 1 MiB 上限。生产进度已暂存，取出仓库物品腾出空间后将重新结算。",
                "Profile at its 1 MiB limit. Production is queued. Withdraw stored items to make room."))
            return false,"capacity"
        end
        invalidate(); report(err); return false
    end
    NHCompanions.checkpointProduction(draft)
    tacticalRuntime.clearDirty()
    if cached then cached.profile_revision=draft.revision end
    state, model_cache = draft, cached or nil
    return true
end

local function confirmed_world(profile)
    if NHEW.bind(profile) and NHEW.ready() then return NHEW.world() end
    local frame=GameGetFrameNum()
    waiting_since=waiting_since or frame
    if frame-waiting_since>=300 and not waiting_notice then
        GamePrint(tr("藏身处等待联机确认，请检查双方的 EW 和藏身处版本。",
            "Hideout is waiting for the host. Check that everyone's EW and Hideout versions match."))
        waiting_notice=true
    end
end

-- A solo run stages its token before allocating a serial. A multiplayer run
-- selects a local expedition journal after the host confirms its world.
local function attach()
    if state and run_id then
        local world=NHEW.enabled() and NHEW.world()
        if not world or state.ewActive==world then return true end
        invalidate()
        next_attempt=0
        NHClock.reset()
        NHFarm.resetClock()
        NHCompanions.resetProduction()
        pending_visits,blocked_production,popup,case_open,opened={},nil,nil,nil,false
    end
    if GameGetFrameNum() < next_attempt then return false end
    next_attempt = GameGetFrameNum() + 60
    local scope
    if waiting_profile then
        scope=confirmed_world(waiting_profile)
        if not scope then return false end
    end
    local draft, err = NHStore.load()
    if not draft then report(err); return false end
    if NHEW.enabled() and waiting_profile~=draft.profile then
        waiting_profile=draft.profile
        scope=confirmed_world(waiting_profile)
        if not scope then return false end
    end
    if expeditions.select(draft,scope) then
        local ok,reason=NHStore.commit(draft)
        if not ok then report(reason); return false end
    end
    local token = scope and draft.profile.."/"..draft.runSerial or GlobalsGetValue(run_key, "")
    if scope then GlobalsSetValue(run_key,token) end
    if token == "" then
        token = draft.profile .. "/" .. (draft.runSerial + 1)
        GlobalsSetValue(run_key, token)
    end
    local profile, serial = token:match("^(%d+)/(%d+)$")
    serial = tonumber(serial)
    if tonumber(profile) ~= draft.profile or not serial or serial < 1
        or serial < draft.runSerial or serial > draft.runSerial + 1 then
        report(tr("世界与藏身处的远征编号不符。请开启新战局。", "World and hideout run IDs differ. Start a new run."))
        return false
    end
    if serial == draft.runSerial + 1 then
        NHStore.newRun(draft)
        if not save(draft) then return false end
    end
    state, run_id = draft, serial
    last_error,status=nil,""
    waiting_since,waiting_notice,waiting_profile=nil,nil,nil
    if draft.closedThrough<serial then
        NHAffinity.bind(draft)
        NHStore.mastery.bind(draft)
    end
    return true
end

local function set_home(player, spawned)
    if home_x and home_y then return end
    home_x = tonumber(GlobalsGetValue(home_x_key, ""))
    home_y = tonumber(GlobalsGetValue(home_y_key, ""))
    if home_x and home_y then return end
    local x, y = EntityGetTransform(player)
    local origin_x = tonumber(MagicNumbersGetValue("DESIGN_PLAYER_START_POS_X"))
    local origin_y = tonumber(MagicNumbersGetValue("DESIGN_PLAYER_START_POS_Y"))
    -- Enabling the prototype on a continued game must not move the warehouse underground.
    if origin_x and origin_y and (not spawned or (x-origin_x)^2 + (y-origin_y)^2 > 192^2) then
        x, y = origin_x, origin_y
    end
    home_x, home_y = x, y
    GlobalsSetValue(home_x_key, tostring(x))
    GlobalsSetValue(home_y_key, tostring(y))
end

local function near_home(x,y,hx,hy)
    return hx and hy and (x-hx)^2+(y-hy)^2<=80^2
end

local function resolve_access(player,x,y,hx,hy)
    local station=mountain_storage.inRange(player,x,y)
    local landmark=travel.landmarkName(player,x,y)
    local remote=remoteTerminal.inRange(player,x,y)
    local nearby=station or landmark~=nil or remote or near_home(x,y,hx,hy) or travel.inCabin(player,x,y)
    return nearby,station,landmark,remote
end

local function near_hideout(player)
    return terminalAccess.access(player,home_x,home_y,resolve_access)
end

function NHEWDeposit.canAccess(s,player,intent)
    if intent.dest=="warehouse" or intent.dest=="docks" then return near_hideout(player) end
    return intent.dest=="safe" or intent.dest=="backpack" or intent.dest=="rig" or intent.dest=="gear" or intent.dest=="bag"
end

local function active_run()
    if not state or not run_id or state.closedThrough>=run_id then return false end
    local scope=NHEW.enabled() and NHEW.world()
    return not scope or scope==state.ewActive
end

NHCompanions.onProductionSummon=function(player)
    if not active_run() then return end
    local frame=GameGetFrameNum()
    NHCompanions.observeProduction(state,NHFarm.observe(state,frame),frame,player)
end

local function active_draft()
    local draft, err = NHStore.load()
    if not draft then report(err); return end
    if draft.profile ~= state.profile or draft.ewActive~=state.ewActive or draft.runSerial ~= run_id or draft.closedThrough >= run_id then
        invalidate()
        report(tr("远征档案已经改变。", "The active run has changed."))
        return
    end
    return draft
end

NHEWReinforce=dofile(files.."ew_reinforce.lua")(function() return state end,active_draft,save,tr,feedback)

local function commit_edit(edit, zh, en, arg)
    -- Edit a detached snapshot; a failed write must not leave changed fields in the HUD.
    local draft=active_draft()
    if not draft then return false end
    local changed, reason = edit(draft, arg)
    if not changed then
        if draft.revision~=state.revision then
            local latest=active_draft()
            if latest then state,model_cache=latest,nil end
        end
        report(reason)
        return false
    end
    if not save(draft) then return false end
    if zh then feedback(tr(zh, en)) end
    return true
end

local function productionBlocked(frame)
    if not blocked_production then return false end
    local b=blocked_production
    if b.profile==state.profile and b.run==run_id and b.revision==state.revision
        and (frame%60~=0 or NHStore.publishedRevision(b.profile)==b.revision) then return true end
    blocked_production=nil
    return false
end

local function update_workshop(player,frame,farm_time)
    local order=state.order
    local elapsed=order and order.required or 0
    if frame>=next_room_check then
        next_room_check=frame+10
        local key,ax,ay=NHClock.mountainAt(player)
        mountain_storage.update(player,ax,ay)
        terminalAccess.invalidateAccess()
        if key and not state.checkpoints[key] then pending_visits[key]=true end
    end
    if productionBlocked(frame) then return true end
    local pending_visit=next(pending_visits)
    -- Finish already-paid legacy orders on the first update. New crafts settle immediately.
    -- Farm production and Holy Mountain discovery keep their own existing clocks.
    local farm_due=NHFarm.due(state,farm_time)
    -- Farm payments already checkpoint player progress during the same save.
    local progress_due=not farm_due and frame%3600==0 and
        (NHStore.mastery.changed(state) or (farm_time==state.farm.time and NHAffinity.changed(state)))
    if not pending_visit and not farm_due and not progress_due and (not order or (elapsed<order.required and elapsed-order.progress<600)) then return true end
    local draft=active_draft()
    if not draft then return false end
    local changed,done=NHStore.advanceProduction(draft,{run=run_id,orderId=order and order.id or false,
        progress=elapsed,checkpoint=pending_visit})
    local farm_changed,produced,cards
    if farm_due then farm_changed,produced,cards=NHFarm.sync(draft,farm_time) end
    if changed or farm_changed or progress_due then
        local saved,reason=save(draft,not done and not produced,true)
        if not saved then return reason=="capacity" end
        if done then feedback(tr("旧订单已立即完成，成品已入库。","Previous order completed immediately. Output delivered to storage.")) end
        if cards and #cards>0 then feedback(NHCompanions.rewardText(cards,lang,state)) end
    elseif draft.revision~=state.revision then
        state,model_cache=draft,nil
    end
    if pending_visit then pending_visits[pending_visit]=nil end
    NHClock.observe(state,frame)
    return true
end

local function inject(player,subtype,pay,available,getAvail)
    local frame = GameGetFrameNum()
    if last_dose_frame == frame then return end
    last_dose_frame = frame
    local d = NHInjectors.get(subtype)
    if not d then report("Unknown hideout item."); return end
    local dm = EntityGetFirstComponentIncludingDisabled(player,"DamageModelComponent")
    if dm and (ComponentGetValue2(dm,"hp") or 0) <= 0 then return end
    local avail = getAvail and getAvail() or NHStore.doseDurability
    local plan = NHInjectors.computeUse(subtype, avail)
    if not plan then return end
    mouse_release = true
    return NHSurgery.beginInjector(player, subtype, plan.castFrames, available or function() return true end, function()
        local liveAvail = getAvail and getAvail() or avail
        local ok, result = NHInjectors.use(player, subtype, pay, liveAvail)
        if not ok then
            if result then report(result) end
            return "interrupted"
        end
        return "completed", result
    end)
end

local function translated(key)
    if not key or key=="" then return end
    local value=GameTextGetTranslatedOrNot(key)
    if value and value~="" and value:sub(1,1)~="$" then return value end
end

local function item_label(entry)
    local item = entry.item
    local ind=NHIndustrialGoods and NHIndustrialGoods.types[item.kind]
    if ind then return tr(ind.zh,ind.en) end
    local vital=NHVitalPickups and NHVitalPickups.types[item.kind]
    if vital then return tr(vital.zh,vital.en) end
    local storm=NHStormProducts.types[item.kind]
    if storm then return tr(storm.zh,storm.en) end
    local shield=NHShields.types[item.kind] or NHShields.chargers[item.kind] or NHFirearms.items[item.kind] or NHBackpacks.types[item.kind]
    if shield then return tr(shield.zh,shield.en) end
    if NHPrimaryWeapons and NHPrimaryWeapons.chassis[item.kind] then
        return NHPrimaryWeapons.displayName(item, lang)
    end
    if item.kind=="relic_chain" then return tr("遗物链","Relic chain") end
    if item.kind == "potion" then return NHPotion.label(item, lang) end
    if item.kind=="card_wallet" or NHEquipment.links[item.kind] then
        local d=NHEquipment.get(item.kind,item.tier)
        return tr(d.zh,d.en)
    end
    if item.kind == "dose" then
        local d=NHInjectors.get(item.subtype)
        return tr(d.zh,d.en)
    end
    if item.kind=="bandage" then return translated(item.name) or tr("绷带","Bandage") end
    local throwable=NHThrowables.types[item.kind]
    if throwable then return tr(throwable.zh,throwable.en) end
    local kit=NHMedkits.types[item.kind] or NHSurgeryKits.types[item.kind]
    if kit then return translated(item.name) or tr(kit.zh,kit.en) end
    if item.kind == "spell" then
        local id=item.card.id
        local recipe=NHStore.spellRecipes[id]
        local name=item.name and item.name:match("^%$action_") and translated(item.name)
        name=name or translated(recipe and recipe.item.name or "$action_"..id:lower())
            or (recipe and tr(recipe.zh,recipe.en)) or translated(item.name) or id
        return name .. (item.card.stack and (" ×" .. item.card.stack) or "")
    end
    local name = item.name or ""
    if name ~= "" then name = GameTextGetTranslatedOrNot(name) end
    if item.kind=="summon_card" then return translated(item.name) or tr(NHCompanions.cardDefinition(item.species).zh,NHCompanions.cardDefinition(item.species).en) end
    if item.kind~="wand" then return name~="" and name or item.kind end
    if not name or name == "" then name = tr("魔杖", "Wand") end
    return name .. " (" .. #(item.cards or {}) .. tr(" 个法术)", " spells)")
end

local function stored_view(entry)
    local item=entry.item
    local potion=item.kind=="potion" and item or nil
    local wallet=item.kind=="card_wallet" and NHEquipment.get(item.kind,item.tier)
    local bp=NHBackpacks.types[item.kind]
    local ind=NHIndustrialGoods and NHIndustrialGoods.types[item.kind]
    local vital=NHVitalPickups and NHVitalPickups.types[item.kind]
    local equipment=NHEquipment.links[item.kind] or NHShields.types[item.kind] or NHShields.chargers[item.kind] or NHFirearms.items[item.kind] or bp
    local relics
    if item.kind=="relic_chain" then
        relics={}
        for cell=1,4 do
            local row=item.cells[cell]
            if row then relics[#relics+1]=cell..". "..item_label(row) end
        end
    end
    local rarityDef=ind and NHIndustrialGoods.rarities[ind.rarity] or (vital and NHIndustrialGoods.rarities[vital.rarity])
    local primaryDef=NHPrimaryWeapons and NHPrimaryWeapons.chassis[item.kind]
    local primaryQ=primaryDef and NHPrimaryWeapons.quality(item.build) or nil
    local primaryStats=primaryDef and NHPrimaryWeapons.stats(item.kind,item.build) or nil
    return {id=entry.id,kind=item.kind,name=item_label(entry),potion=potion,relic=item.relic,capacity=(wallet and wallet.capacity) or (bp and bp.capacity),
        actionId=item.card and item.card.id,relics=relics,charge=item.charge,reserve=item.reserve,rounds=item.rounds,mode=item.mode,
        build=primaryDef and item.build or nil,
        looted=primaryDef and item.looted or nil,
        maxRounds=primaryStats and primaryStats.magazine or nil,
        primaryQuality=primaryQ,
        primaryLines=primaryDef and NHPrimaryWeapons.summaryLines(item,lang) or nil,
        rarity=rarityDef and rarityDef.tier or nil,rarityColor=(rarityDef and rarityDef.color) or (primaryQ and primaryQ.color) or nil,
        sellPrice=ind and ind.sellPrice or (vital and vital.sellValue or nil),
        vital=vital~=nil or nil,
        icon=potion and NHPotion.inventoryIcon(potion) or (item.kind=="dose" and NHInjectors.get(item.subtype).icon)
            or (primaryDef and primaryDef.icon)
            or (ind and ind.icon) or (vital and vital.icon)
            or (wallet and wallet.icon) or (equipment and equipment.icon) or (NHLootBags.types[item.kind] or {}).icon
            or (NHStormProducts.types[item.kind] or {}).icon or item.icon or (item.sprite and item.sprite.image_file) or NHProducts.icons[item.kind],
        remaining=(NHRedRelics.types[item.kind] and item.remaining) or (vital and 1) or NHEquipment.linkUses(item.kind,item.remaining) or NHMedkits.remaining(item) or (NHFoods.byId[item.kind] and NHFoods.byId[item.kind].uses),
        count=item.count or ((item.kind=="bandage" or item.kind=="grenade" or ind) and 1 or nil),
        subtype=item.subtype,species=item.species,dockSlot=NHPotion.dockSlot(item)}
end

local function inventory_view(showWarehouse)
    local catalogReady=NHSpellCompat.ready()
    local materialsReady=showWarehouse and NHPotion.materialsReady() or false
    local stormCycle=NHMaterials.currentStormCycle()
    local walletReady=not NHEW.walletAllowed() or bank_synced
    if model_cache and model_cache.profile_revision==state.revision and model_cache.showWarehouse==showWarehouse
        and model_cache.spellCatalogReady==catalogReady and model_cache.materialCatalogReady==materialsReady
        and model_cache.stormCycle==stormCycle and model_cache.walletReady==walletReady then return model_cache end
    local model = {revision = state.revision, profile_revision=state.revision, secure_loot = {}, backpack_loot = {}, rig_loot = {}, warehouse = {}}
    model.showWarehouse,model.spellCatalogReady,model.materialCatalogReady=showWarehouse,catalogReady,materialsReady
    model.stormCycle,model.walletReady=stormCycle,walletReady
    model.workshopOutput=state.order and state.order.output
    model.affinityPoints=function(species) return NHAffinity.points(state,species) end
    model.masteryText=function(kind) return NHStore.mastery.label(state,kind,lang) end
    model.bombardmentText=NHStore.mastery.bombardmentSummary(state,lang)
    model.masteryOverview=NHStore.mastery.overview and NHStore.mastery.overview(state,lang) or nil
    model.essences={}
    for _,key in ipairs(NHEssences.order) do
        local kind=NHEssences.types[key]
        model.essences[#model.essences+1]={key=key,name=tr(kind.zh,kind.en),amount=state.resources[key] or 0,
            source=kind.source and tr(kind.source.zh,kind.source.en)}
    end
    model.docks,model.materials={},{}
    for _,row in ipairs(state.docks) do
        local view=stored_view(row)
        view.used,view.capacity=NHPotion.fillLevel(row.item)
        model.docks[row.slot]=view
    end
    for name,amount in pairs(state.materials) do
        local unloaded=materialsReady and NHPotion.materialAvailable(name)==false or nil
        model.materials[#model.materials+1]={key=name,name=unloaded and name or NHPotion.materialName(name,lang),amount=amount,
            slot=not unloaded and NHPotion.materialSlot(name) or nil,unloaded=unloaded}
    end
    table.sort(model.materials,function(a,b) return a.key<b.key end)
    local function warehouse_slot(kind,slot,view)
        local category=NHStore.category(kind)
        model.warehouse[category]=model.warehouse[category] or {}
        model.warehouse[category][slot]=view
    end
    for i, entry in ipairs(state.warehouse) do
        local view=stored_view(entry)
        if catalogReady and (entry.item.kind=="spell" or entry.item.kind=="wand") then
            view.spellCompat=NHSpellCompat.inspect(entry.item)
            if entry.item.kind=="spell" and view.spellCompat then
                model.hasMissingSpells=true
                view.quickIncompatibleMode=NHStore.quickIncompatibleMode(entry.item,state)
            end
        end
        if showWarehouse and entry.item.kind=="wand" then
            view.wandBodyMissing=not NHWand.bodyAvailable(entry.item) or nil
            if view.spellCompat or view.wandBodyMissing then model.hasMissingWands=true end
            local yields,reason=NHStore.wandSalvageYields(entry.item)
            view.wand_salvage_ready=yields~=nil and NHStore.canReceiveSalvage(state,yields)
            if yields then
                view.wand_yields={}
                local function addYield(key,definition)
                    if yields[key] and definition then view.wand_yields[#view.wand_yields+1]={key=key,name=tr(definition.zh,definition.en),
                        amount=yields[key],stock=state.resources[key] or 0} end
                end
                for _,key in ipairs(NHMaterials.order) do addYield(key,NHMaterials.types[key]) end
                for _,key in ipairs(NHEssences.order) do addYield(key,NHEssences.types[key]) end
            elseif reason then view.wand_salvage_reason=error_translations[reason] and tr(error_translations[reason],reason) or reason end
        end
        if showWarehouse and NHPrimaryWeapons and NHPrimaryWeapons.chassis[entry.item.kind] then
            local q=NHPrimaryWeapons.salvageQuote(entry.item)
            if q then
                local yields={}
                local function addRefund(key,def)
                    if q.resources[key] and def then
                        yields[#yields+1]={key=key,name=tr(def.zh,def.en),amount=q.resources[key],stock=state.resources[key] or 0}
                    end
                end
                for _,key in ipairs(NHMaterials.order) do addRefund(key,NHMaterials.types[key]) end
                for _,key in ipairs(NHEssences.order) do addRefund(key,NHEssences.types[key]) end
                local canPay=state.bankGold>=q.goldFee
                local canRecv=NHStore.canReceiveSalvage(state,q.resources)
                view.primary_salvage={
                    goldFee=q.goldFee,
                    sellValue=q.sellValue,
                    canPayGold=canPay,
                    canReceive=canRecv,
                    ready=canPay and canRecv,
                    yields=yields,
                }
            end
        end
        view.trade=NHStore.supplyTrade.quote(entry.item)
        local amount,resource=NHStore.salvageYield(entry.item)
        if not amount and entry.item.kind=="potion" then
            amount,resource=NHStore.salvageYield(entry.item,"store_contents")
            if amount then
                view.store_contents={}
                local missing,identified
                if materialsReady then missing,identified=NHPotion.inspectContents(entry.item) end
                view.missingMaterials=missing
                if missing then model.hasMissingContainerMaterials=true end
                local valid={}
                for key,n in pairs(entry.item.materials) do
                    local unloaded=missing and missing[key]~=nil or nil
                    if not unloaded then valid[key]=n end
                    table.insert(view.store_contents,{key=key,name=unloaded and key or NHPotion.materialName(key,lang),amount=n,unloaded=unloaded})
                end
                table.sort(view.store_contents,function(a,b) return a.key<b.key end)
                view.quick_materials_unknown=not identified or nil
                view.quick_materials_fit=identified==true and NHStore.canStockMaterials(state,valid)
                view.materials_fit=NHStore.canStockMaterials(state,entry.item.materials)
            end
        end
        if amount then
            local resDef=NHStore.alchemyResources[resource]
            view.salvage_yield=amount
            view.salvage_resource=resource
            view.salvage_name=resDef and tr(resDef.zh,resDef.en) or (resource=="container_scrap" and tr("炼金基质","Alchemical matrix") or tr("奥术物质","Arcane matter"))
            view.salvage_stock=state.resources[resource] or 0
            if entry.item.kind=="potion" then
                local prog=state.containerSalvageProgress or 0
                local step=NHStore.containerSalvageStep or 10
                view.salvage_matrix_progress=prog
                view.salvage_matrix_target=step
                view.salvage_matrix_bonus=(prog+1>=step) and 1 or 0
                view.salvage_matrix_stock=state.resources.container_scrap or 0
            end
        end
        if entry.item.kind=="spell" then
            local card=entry.item.card
            view.spell_uses=card.item and card.item.uses_remaining
            local count,key=NHStore.salvageYield(entry.item,"essence")
            if count then
                local kind=NHEssences.types[key]
                local profile=NHEssences.healingProfiles[card.id]
                view.quick_essence=NHStore.canRecraftSpell(entry.item,state)
                view.essence={key=key,name=tr(kind.zh,kind.en),amount=count,stock=state.resources[key] or 0,
                    per_card=NHEssences.values[card.id],basis=profile and tr(profile.zh,profile.en)}
            end
        end
        warehouse_slot(entry.item.kind,entry.slot or i,view)
    end
    if state.order and state.order.output.item and not NHStore.slotIndex(state,"warehouse",state.order.output.slot,state.order.output.item.kind) then
        warehouse_slot(state.order.output.item.kind,state.order.output.slot,{
            kind="reserved",name=tr("工坊成品预留格","Reserved for workshop output")})
    end
    model.capacity = NHStore.safeCapacity(state)
    model.backpackCapacity = NHBackpacks.capacity(state)
    model.rigCapacity = NHRigPockets.capacity(state)
    local _, wheelKeyName = NHRigPockets.quickWheelKeyCode()
    model.quickWheelKeyName = wheelKeyName
    local fmSafeCap = NHMaterials.safeCap(state)
    local fmPackCap = NHMaterials.backpackCap(state)
    local fmTotalCap = fmSafeCap + fmPackCap
    local fmEntries = {}
    for _, key in ipairs(NHMaterials.order) do
        local def = NHMaterials.types[key]
        local qty = NHMaterials.fieldAmount(state, key)
        local safeAmt = math.min(qty, fmSafeCap)
        local packAmt = math.max(0, qty - fmSafeCap)
        fmEntries[#fmEntries + 1] = {
            key = key,
            name = tr(def.zh, def.en),
            short = tr(def.shortZh, def.shortEn),
            icon = def.icon,
            color = def.color,
            amount = qty,
            safe = safeAmt,
            risk = packAmt,
            stock = state.resources[key] or 0,
            full = qty >= fmTotalCap,
            packFull = fmPackCap > 0 and packAmt >= fmPackCap,
            safeFull = safeAmt >= fmSafeCap,
            isMeta = def.isMeta,
            sellPrice = def.sellPrice,
        }
    end
    model.fieldMaterials = {
        safeCap = fmSafeCap,
        backpackCap = fmPackCap,
        totalCap = fmTotalCap,
        atRiskValue = NHMaterials.atRiskValue(state),
        entries = fmEntries,
    }
    for _, entry in ipairs(state.safe) do
        model.secure_loot[entry.slot or 1] = stored_view(entry)
    end
    for _, entry in ipairs(state.backpack or {}) do
        model.backpack_loot[entry.slot or 1] = stored_view(entry)
    end
    for _, entry in ipairs(state.rig or {}) do
        model.rig_loot[entry.slot or 1] = stored_view(entry)
    end
    for id,pouch in pairs(state.pouches) do
        local d=NHEquipment.get("pouch",pouch.tier)
        local view={id=id,kind="pouch",name=tr(d.zh,d.en).." #"..id,icon=d.icon,doses=pouch.doses,capacity=d.capacity}
        if pouch.location=="safe" then model.secure_loot[pouch.slot]=view
        elseif pouch.location=="backpack" then model.backpack_loot[pouch.slot]=view
        elseif pouch.location=="warehouse" then warehouse_slot("pouch",pouch.slot,view) end
    end
    local function source_detail(sources,payment)
        local lines={payment and tr("库存 / 本次扣料","Stock / payment")
            or tr("可混用，按优先顺序列出","Combined stock, in preferred order")}
        for _,key in ipairs(sources) do
            local amount=string.format("%.0f",state.materials[key] or 0)
            if payment then amount=amount..string.format(" / %.0f",payment[key] or 0) end
            lines[#lines+1]=NHPotion.materialName(key,lang).."  "..amount
        end
        return table.concat(lines,"\n")
    end
    model.progression=NHStore.progressMenu(state,lang)
    for _,projects in pairs(model.progression) do
        for _,project in ipairs(projects) do
            for _,cost in ipairs(project.costs) do
                if cost.alternatives then cost.detail=source_detail(cost.alternatives,project.materialPayment) end
            end
        end
    end
    model.warehouse_capacity={}
    for _,category in ipairs({"wand","spell","containers","supplies","equipment","collection","industrial","materials"}) do
        model.warehouse_capacity[category]=NHStore.warehouseCapacity(state,category)
    end
    local indGold,indItems=NHIndustrialGoods.totalWarehouseSellValue(state)
    model.industrialSummary={totalGold=indGold,totalItems=indItems}
    model.salvage_enabled=NHStore.level(state,"salvage")>0
    model.weaponStationLevel=NHStore.level(state,"grenade")
    model.mech=NHMechState.view(state)
    model.warehouseWandFull=NHStore.freeSlot(state,"warehouse",nil,"primary_ar")==nil
    model.resources={}
    for k,v in pairs(state.resources or {}) do model.resources[k]=v end
    model.shopGoods={}
    local facility_names={}
    for _,project in ipairs(model.progression.expansion) do facility_names[project.id]=project.name end
    model.recipes,model.spellRecipes,model.spellFamilies={},{},{}
    local function listSpell(key,view)
        local list=model.spellRecipes[key]
        if not list then list={}; model.spellRecipes[key]=list end
        list[#list+1]=view
    end
    for _,recipe in ipairs(NHStore.recipes) do
        local ready,reason,payment=NHStore.canStartBatch(state,recipe)
        local view={id=recipe.id,category=recipe.category,alchemyMode=recipe.alchemyMode,
            name=tr(recipe.zh,recipe.en),icon=recipe.icon,output=recipe.count or 1,
            inputs={},outputs={},catalysts={},note=recipe.noteZh and tr(recipe.noteZh,recipe.noteEn),
            duration=0,
            ready=ready,unlocked=reason~="Facility is locked." and reason~="Spell not unlocked in this save."
                and reason~="Spell is not loaded." and reason~="Spell catalog is not ready."
                and reason~="Store this spell loose or on a wand to discover it.",
            facility_name=recipe.facility and ((facility_names[recipe.facility] or recipe.facility)
                ..((recipe.facilityLevel or 1)>1 and (" Lv"..recipe.facilityLevel) or "")) or nil}
        local kit=recipe.item and (NHMedkits.types[recipe.item.kind] or NHSurgeryKits.types[recipe.item.kind])
        if kit and kit.healPercent then view.medkit=kit end
        if recipe.item and recipe.item.kind=="dose" then
            view.icon=NHInjectors.get(recipe.item.subtype).icon
        elseif recipe.item and (recipe.category=="food" or recipe.category=="medical" or recipe.category=="weapons" or recipe.category=="equipment") then
            view.icon=recipe.item.icon
        end
        if recipe.category=="spell" then
            local card=recipe.item
            view.actionId=card.card.id
            view.name=translated(card.name) or view.name
            view.spellType=recipe.spellType
            view.icon=card.icon
            view.refundKey=NHEssences.byAction[view.actionId]
            view.refundAmount=NHEssences.values[view.actionId]
            if recipe.designGroup then listSpell(recipe.designGroup,view) end
            for key in pairs(recipe.resources) do
                if NHEssences.types[key] then listSpell(key,view) end
            end
        end
        if reason=="Facility is locked." then
            view.reason=tr("需要先建造","Build first: ")..view.facility_name
        elseif not ready then
            view.reason=(lang=="zh" and error_translations[reason]) or reason
        end
        for _,input in ipairs(recipe.inputs) do
            local name=NHPotion.materialName(input.name,lang)
            local detail
            local sources,labelZh,labelEn=NHStore.ingredientSources(input,recipe.category)
            if #sources>1 then
                local group=labelZh and tr(labelZh,labelEn) or NHPotion.materialName(input.name)
                name=group..tr("（合计）"," (total)")
                detail=source_detail(sources,payment)
            end
            table.insert(view.inputs,{name=name,amount=input.amount,detail=detail,available=NHStore.ingredientStock(state,input,recipe.category)})
        end
        local resources={}
        for key in pairs(recipe.resources or {}) do resources[#resources+1]=key end
        table.sort(resources)
        for _,key in ipairs(resources) do
            local kind=NHStore.alchemyResources[key] or NHEssences.types[key] or NHFarm.crops[key] or NHLivestock.resources[key]
            local name=key=="arcane_scrap" and tr("奥术物质","Arcane matter")
                or key=="container_scrap" and tr("炼金基质","Alchemical matrix") or tr(kind.zh,kind.en)
            table.insert(view.inputs,{name=name,amount=recipe.resources[key],available=state.resources[key] or 0,
                essence=NHEssences.types[key] and key})
        end
        if recipe.goldCost then
            table.insert(view.inputs,{name=tr("存钱罐金币","Piggy bank gold"),amount=recipe.goldCost,available=state.bankGold})
        end
        if recipe.storedIngredient then
            local kind=recipe.storedIngredient
            local count,ingredientIndex=NHStore.warehouseIngredientCount(state,kind)
            local inputKit=NHMedkits.types[kind]
            local name=inputKit and tr(inputKit.zh,inputKit.en) or GameTextGetTranslatedOrNot("$nh_hideout_"..kind)
            local detail=tr("消耗品仓库","Supplies storage")
            if inputKit then
                detail=tr("优先使用消耗品仓库中剩余次数最少的一包，精华用量固定。",
                    "Uses the kit with the fewest charges in supplies storage. Essence cost is fixed.")
                local row=ingredientIndex and state.warehouse[ingredientIndex]
                if row then
                    local remaining=NHMedkits.remaining(row.item)
                    name=name.." ("..remaining.."/"..inputKit.uses..")"
                end
            end
            table.insert(view.inputs,{name=name,amount=1,available=count,detail=detail})
        end
        local held=state.order and state.order.recipe==recipe.id and state.order.catalysts
        for _,sample in ipairs(recipe.catalysts or {}) do
            table.insert(view.catalysts,{name=NHPotion.materialName(sample.name,lang),amount=sample.amount,
                available=state.materials[sample.name] or 0,held=held and held[sample.name] or 0})
        end
        for name,amount in pairs(recipe.materials or {}) do
            table.insert(view.outputs,{key=name,name=NHPotion.materialName(name,lang),amount=amount})
        end
        for key,amount in pairs(recipe.resourceYield or {}) do
            local kind=NHStore.alchemyResources[key]
            table.insert(view.outputs,{key=key,name=tr(kind.zh,kind.en),amount=amount,stock=state.resources[key] or 0})
        end
        table.sort(view.outputs,function(a,b) return a.key<b.key end)
        if recipe.emptyContainers then
            table.insert(view.inputs,{name=tr("仓库空容器","Empty containers"),amount=recipe.emptyContainers,
                available=NHStore.emptyContainerCount(state)})
        end
        local menu=recipe.category=="storm_products" and model.shopGoods or model.recipes
        table.insert(menu,view)
        if state.order and recipe.id==(state.order.recipe or "stable") then model.order_name=view.name end
    end
    for _,good in ipairs(NHStore.shopGoods) do
        local ready,reason=NHStore.canBuyGood(state,good)
        local resource=NHStore.alchemyResources[good.resource]
        if not good.insurance and NHEW.walletAllowed() and not bank_synced then ready,reason=false,"Waiting for wallet settlement." end
        model.shopGoods[#model.shopGoods+1]={id=good.id,category=good.category,name=tr(good.zh,good.en),
            pen=good.animal and ready and reason or nil, yield=good.yield,
            icon=good.icon,resourceName=resource and tr(resource.zh,resource.en),
            resourceStock=resource and (state.resources[good.resource] or 0),
            quantity=good.quantity,price=good.price,scrap=good.scrap,insured=good.insurance and state.insuranceActive,ready=ready,
            reason=not ready and ((lang=="zh" and error_translations[reason]) or reason) or nil}
    end
    for _,key in ipairs(NHMaterials.order) do
        local def=NHMaterials.types[key]
        local stock=state.resources[key] or 0
        local q1=NHMaterials.quoteBuy(state,key,1,stormCycle)
        local buyBatches={}
        for _,qty in ipairs(def.buyBatches) do
            local q=NHMaterials.quoteBuy(state,key,qty,stormCycle)
            local canBuy=walletReady and q~=nil and state.bankGold>=q.totalGold and qty<=NHStore.maxResourceAmount-stock
            buyBatches[#buyBatches+1]={qty=qty,cost=q and q.totalGold or 0,canBuy=canBuy}
        end
        local sellBatches={}
        for _,qty in ipairs(def.sellBatches) do
            local canSell=walletReady and stock>=qty and qty*def.sellPrice<=NHStore.maxGold-state.bankGold
            sellBatches[#sellBatches+1]={qty=qty,gold=qty*def.sellPrice,canSell=canSell}
        end
        local sellAllGold=stock*def.sellPrice
        local canSellAll=walletReady and stock>0 and sellAllGold<=NHStore.maxGold-state.bankGold
        local surgeNote=q1.multiplier>1 and string.format(" ×%.2g",q1.multiplier) or ""
        model.shopGoods[#model.shopGoods+1]={
            id="mat_trade_"..key,
            category="mod_materials",
            materialTrade=true,
            key=key,
            tier=def.tier,
            isMeta=def.isMeta,
            name=tr(def.zh,def.en),
            listRight=string.format("%d · %dg%s",stock,q1.unitPrice,surgeNote),
            icon=def.icon,
            color=def.color,
            stock=stock,
            sellPrice=def.sellPrice,
            buyBase=def.buyBase,
            unitBuy=q1.unitPrice,
            multiplier=q1.multiplier,
            tierIndex=q1.tier,
            maxTier=q1.maxTier,
            purchased=q1.purchased,
            surgeStep=q1.surgeStep,
            nextStepRemaining=q1.nextStepRemaining,
            buyBatches=buyBatches,
            sellBatches=sellBatches,
            sellAllGold=sellAllGold,
            canSellAll=canSellAll,
            walletPaused=not walletReady,
            ready=walletReady and (buyBatches[1].canBuy or stock>0),
            reason=not walletReady and tr("等待钱包同步。","Waiting for wallet settlement.") or nil,
        }
    end
    for _,group in ipairs({
        {"experimental","实验性","Experimental"},
        {"rules","反熵与施法规则","Casting rules"},
        {"matter","材料生成与转化","Material creation and conversion"},
        {"utility","空间与功能","Space and utility"},
        {"combat","投射物与常规修正","Projectiles and modifiers"},
        {"special","被动与特殊来源","Passives and special spells"},
    }) do
        if model.spellRecipes[group[1]] then
            model.spellFamilies[#model.spellFamilies+1]={id=group[1],name=tr(group[2],group[3])}
        end
    end
    for _,entry in ipairs(model.essences) do
        if model.spellRecipes[entry.key] then
            model.spellFamilies[#model.spellFamilies+1]={id=entry.key,name=entry.name,color=NHEssences.types[entry.key].color}
        end
    end
    if state.order and not model.order_name then
        local product=state.order.output.item
        model.order_name=translated(product and product.name) or tr("工坊订单","Workshop order")
    end
    model.maxUses=NHStore.doseDurability
    model.order_active = state.order ~= false
    model_cache = model
    return model
end

-- Quick wands and tools have independent x coordinates. Loose cards use
-- the full inventory's actual row and column; children of wands are excluded.
local function native_slots(player)
    local inv = EntityGetFirstComponentIncludingDisabled(player,"Inventory2Component")
    if not inv then return {} end
    local slots = {}
    for _, parent in ipairs(EntityGetAllChildren(player) or {}) do
        local name = EntityGetName(parent)
        local full = name == "inventory_full"
        if full or name == "inventory_quick" then
            local columns = full and ComponentGetValue2(inv,"full_inventory_slots_x") or 8
            local rows = full and ComponentGetValue2(inv,"full_inventory_slots_y") or 1
            local grid = {}
            for y=0,rows-1 do
                for col=0,columns-1 do
                    local lane = full and "spell" or (col<4 and "wand" or "tool")
                    local x = lane=="tool" and col-4 or col
                    local slot = {key="native", lane=lane, parent=parent, xslot=x, yslot=y, col=col}
                    slots[#slots+1] = slot
                    grid[y*columns+col] = slot
                end
            end
            for _, id in ipairs(EntityGetAllChildren(parent) or {}) do
                local item = EntityGetFirstComponentIncludingDisabled(id,"ItemComponent")
                if item then
                    local kind = NHNative.kind(id) or NHTransfers.item_kind(id) or "other"
                    local x,y = ComponentGetValue2(item,"inventory_slot")
                    if x and y and x>=0 and y>=0 and x<(full and columns or 4) and y<rows then
                        local slot = grid[y*columns+x+(not full and NHFirearms.nativeLane(kind,id)~="wand" and 4 or 0)]
                        if slot then
                            slot.entity,slot.kind = id,kind
                            local firearm=NHFirearms.items[kind]
                            if firearm and not firearm.uses then
                                local meter=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent",firearm.magazine and "nh_magazine" or "nh_reserve")
                                if meter then slot[firearm.magazine and "rounds" or "reserve"]=firearm.magazine and ComponentGetValue2(meter,"value_int") or NHFirearms.reserve(meter) end
                            end
                            if kind=="dose" then slot.remaining,slot.subtype=NHDoses.remaining(state,id) end
                            if NHFoods.byId[kind] then
                                local bites=ComponentGetValue2(item,"uses_remaining")
                                if bites==-1 then bites=NHFoods.byId[kind].uses end
                                if NHStore.validBandageCount(bites) then NHFoods.setBites(slot,bites) end
                            end
                            if NHMedkits.capacity(kind) then
                                local n=ComponentGetValue2(item,"uses_remaining")
                                NHMedkits.unpack(slot,kind=="bandage" and n==-1 and 1 or n)
                            end
                            if NHEquipment.links[kind] then slot.remaining=NHEquipment.linkUses(kind,ComponentGetValue2(item,"uses_remaining")) end
                            if NHRedRelics.types[kind] then slot.remaining=ComponentGetValue2(item,"uses_remaining") end
                            if NHGuns.types[kind] then NHGuns.unpack(slot,NHGuns.physicalRounds(kind,id,item)) end
                            if NHLootBags.types[kind] or NHTurrets.types[kind] then slot.count=ComponentGetValue2(item,"uses_remaining") end
                            if NHStormProducts.types[kind] then slot.count=NHStormProducts.worldCount(item) end
                            if kind=="pouch" then slot.pouchId=NHDoses.isPouch(state,id) end
                            if kind=="card_wallet" then
                                local row=NHCardWallets.carried(state,player,id)
                                slot.walletId=row and row.id
                            elseif kind=="summon_card" then
                                local card=NHCompanions.captureCard(id)
                                if card then slot.remaining,slot.species=card.remaining,card.species end
                            end
                            slot.icon = ComponentGetValue2(item,"ui_sprite")
                            local legacy=NHShields.legacyIcons[kind] or NHFirearms.legacyIcons[kind] or (NHLootBags.types[kind] or {}).legacyIcon
                            if legacy and slot.icon==legacy then
                                slot.icon=NHNative.refreshArt(id,item,NHProducts.icons[kind])
                            end
                            if kind=="potion" then
                                slot.dockSlot=NHPotion.carriedDockSlot(id,item)
                            end
                        end
                    end
                end
            end
        end
    end
    return slots
end

local function matching_slot(player, wanted)
    for _, slot in ipairs(native_slots(player)) do
        if slot.parent==wanted.parent and slot.lane==wanted.lane and
            slot.xslot==wanted.xslot and slot.yslot==wanted.yslot then return slot end
    end
end

local function place_in_slot(player, id, slot)
    local live = matching_slot(player,slot)
    if not live or live.entity or EntityGetRootEntity(id) ~= id then return false end
    local item = EntityGetFirstComponentIncludingDisabled(id,"ItemComponent")
    if not item then return false end
    local kind = NHTransfers.item_kind(id)
    if NHTacticalWeapons and NHTacticalWeapons.isTacticalWeapon(kind) then return false end
    local lane = NHFirearms.lane(kind)
    if lane ~= slot.lane then return false end
    if lane=="spell" then
        EntityAddChild(slot.parent,id)
    else
        GamePickUpInventoryItem(player,id,false)
        if EntityGetParent(id)~=slot.parent then return false end
    end
    ComponentSetValue2(item,"inventory_slot",slot.xslot,slot.yslot)
    EntitySetComponentsWithTagEnabled(id,"enabled_in_hand",false)
    EntitySetComponentsWithTagEnabled(id,"enabled_in_world",false)
    EntitySetComponentsWithTagEnabled(id,"enabled_in_inventory",true)
    local inv = EntityGetFirstComponentIncludingDisabled(player,"Inventory2Component")
    ComponentSetValue2(inv,"mForceRefresh",true)
    local x,y = ComponentGetValue2(item,"inventory_slot")
    return EntityGetParent(id)==slot.parent and x==slot.xslot and y==slot.yslot
end

local function popup_accessible(player)
    if not popup then return false end
    if popup.kind=="rig" then return case_open and GameIsInventoryOpen() end
    if popup.kind=="firearm" then
        return case_open and GameIsInventoryOpen() and (popup.container=="safe" or popup.container=="backpack" or popup.container=="gear" or near_hideout(player)) and NHFirearms.stored(state,popup)~=nil
    end
    if popup.kind=="relic_chain" then return case_open and GameIsInventoryOpen() and NHRelics.chain(state,popup)~=nil end
    if popup.kind=="card_wallet" then
        return (not popup.slot or (GameIsInventoryOpen() and (popup.container=="safe" or popup.container=="backpack" or near_hideout(player))))
            and NHCardWallets.get(state,player,popup)~=nil
    end
    local pouch=state.pouches[popup.id]
    if not pouch then return false end
    if popup.slot then
        return pouch.location==popup.container and pouch.slot==popup.slot and GameIsInventoryOpen()
            and (popup.container=="safe" or popup.container=="backpack" or near_hideout(player))
    end
    return EntityGetIsAlive(popup.entity) and NHDoses.isPouch(state,popup.entity)==popup.id
        and EntityGetRootEntity(popup.entity)==player
end

local function matches_popup(player,id)
    return popup and not popup.kind and popup.id==id and popup_accessible(player)
end

local function matches_wallet(player,id)
    return popup and popup.kind=="card_wallet" and popup.id==id and popup_accessible(player)
end

local function connect_remote(player,pay)
    if near_hideout(player) then
        GamePrint(tr("附近已有藏身处存取点。","A local hideout access point is in range."))
        return
    end
    local ok,reason=remoteTerminal.deploy(player,pay)
    if not ok then
        if reason=="spawn" then GamePrint(tr("无法部署小型终端，未消耗耐久。","Could not deploy terminal; no charge consumed."))
        elseif reason=="blocked" then GamePrint(tr("此处无法部署：需要可到达的空旷地面。","Cannot deploy here: clear, reachable ground is required.")) end
        return
    end
    terminalAccess.invalidateAccess()
    NHHomeWandEdit.update(player,true)
    model_cache,last_error,status=nil,nil,""
    GamePrint(tr("已部署小型终端，可使用 10 分钟。在附近打开物品栏即可存取。",
        "Small terminal deployed for 10 minutes. Open inventory nearby to access storage."))
end

local function start_charger(player,kind,available,source,payPhysical)
    shieldRuntime.snapshot(state,player)
    local shield=state.gearShield
    if not shield or NHShields.broken(shield)==0 then surgery_feedback("unneeded",kind); return end
    local id,epoch=shield.id,shield.epoch
    local function matches(s)
        return s and s.gearShield and s.gearShield.id==id and s.gearShield.epoch==epoch
    end
    NHSurgery.beginUse(player,kind,NHShields.chargers[kind].castFrames,function()
        return matches(state) and available()
    end,function()
        shieldRuntime.snapshot(state,player)
        if NHShields.broken(state.gearShield)==0 then return "unneeded" end
        local ok=commit_edit(function(draft)
            if not matches(draft) then return false,"Inventory slot changed." end
            shieldRuntime.snapshot(draft,player)
            local repaired,reason=NHShields.repair(draft,kind)
            if not repaired then return false,reason end
            if source then return NHInventoryUse.spend(draft,player,source) end
            return true
        end)
        if not ok then return "interrupted" end
        if payPhysical then payPhysical() end
        shieldRuntime.sync(state,player)
        return "completed"
    end)
end

local function start_ammo_pack(player,kind,available,source,payPhysical)
    local row=state.gearRig
    local capacity=row and NHFirearms.rigs[row.item.kind].capacity
    local pack=NHFirearms.packs[kind]
    if not row or row.item.reserve>=capacity then
        feedback(row and tr("弹挂已满。","Ammo rig full.") or tr("请先装备弹挂。","Equip an ammo rig first."))
        return
    end
    local id=row.id
    NHSurgery.beginUse(player,kind,pack.castFrames,function()
        return state and state.gearRig and state.gearRig.id==id and available()
    end,function()
        if state.gearRig.item.reserve>=capacity then return "interrupted" end
        local ok=commit_edit(function(draft)
            local rig=draft.gearRig
            if not rig or rig.id~=id or rig.item.reserve>=capacity then return false,"Inventory slot changed." end
            rig.item.reserve=math.min(capacity,rig.item.reserve+pack.refill)
            if source then return NHInventoryUse.spend(draft,player,source) end
            return true
        end)
        if not ok then return "interrupted" end
        if payPhysical then payPhysical() end
        return "completed"
    end)
end

local function relic_feedback(ok,kind)
    if not ok then report(kind)
    elseif kind=="rewind_watch" then feedback(tr("倒流锚点已记录。60 秒内首次受击，5 秒后闪回。","Anchor set. A hit within 60 seconds triggers a rewind 5 seconds later."))
    elseif kind=="salvage_bell" then feedback(tr("打捞钟已鸣响，掉落加成持续 15 分钟。","Salvage Bell rung. Drop bonus active for 15 minutes."))
    elseif kind=="stasis_hourglass" then feedback(tr("静滞领域已展开，持续 30 秒。","Stasis field opened for 30 seconds."))
    elseif kind=="dustless_duster" then feedback(tr("无尘领域已展开，接下来 60 秒将随你移动。","Repulsion field active around you for 60 seconds."))
    elseif kind=="mana_reactor" then feedback(tr("堆芯直通已启动，持续 90 秒。","Reactor direct power active for 90 seconds.")) end
end

local function use_carried(player,entity,slot)
    local kind=NHNative.kind(entity) or NHTransfers.item_kind(entity)
    if NHEquipment.links[kind] then
        connect_remote(player,function()
            local draft=active_draft()
            if not draft then return false end
            local ok,reason=NHTransfers.reconcile(draft,player)
            if not ok then report(reason); return false end
            if draft.revision~=state.revision then state,model_cache=draft,nil end
            return NHProducts.spendRemoteCharge(player,entity)
        end)
    elseif kind=="pouch" then
        local id=NHDoses.isPouch(state,entity)
        if id then opened,popup=true,{id=id,entity=entity} end
    elseif kind=="card_wallet" then
        local row=NHCardWallets.carried(state,player,entity)
        if row then opened,popup=true,{kind=kind,id=row.id,entity=entity} end
    elseif kind=="dose" then
        local remaining,subtype=NHDoses.remaining(state,entity)
        if not remaining then report("This syringe is no longer available."); return end
        local function doseAvail()
            return EntityGetIsAlive(entity) and EntityGetRootEntity(entity)==player and NHDoses.remaining(state,entity)~=nil
        end
        local function getDur()
            local r=NHDoses.remaining(state,entity)
            return r or NHStore.doseDurability
        end
        inject(player,subtype,function(cost)
            return NHDoses.consume(state,player,entity,slot~=nil,cost)
        end,doseAvail,getDur)
    elseif NHRedRelics.types[kind] then
        relic_feedback(NHRedRelics.activate(state,player,entity,slot))
    elseif kind=="summon_card" then
        local card=NHCompanions.captureCard(entity)
        local ok=NHCompanions.use(player,entity,lang,slot~=nil,function() return commit_edit(NHTarot.refillDraft) end)
        if ok and card and NHTarot.types[card.species] then
            shieldRuntime.sync(state,player)
            NHTarot.refillGuns(player)
            rescue.arm(state,player)
            ammoRuntime.reset()
            feedback(tr("塔罗牌已生效。","Tarot card activated."))
        end
    elseif NHFirearms.packs[kind] then
        local available,pay=NHSurgery.physicalSource(player,entity,slot,4*NHFirearms.packs[kind].uses)
        start_ammo_pack(player,kind,available,nil,pay)
    elseif NHShields.chargers[kind] then
        local maximum=kind==NHShields.charger and 2147483647 or 4*NHShields.chargers[kind].uses
        local available,pay=NHSurgery.physicalSource(player,entity,slot,maximum)
        start_charger(player,kind,available,nil,pay)
    elseif NHSurgeryKits.types[kind] then
        local _,reason=NHSurgery.start(player,entity,slot)
        surgery_feedback(reason)
    else
        local matSummary
        NHProducts.use(player,entity,slot,slot and inventory_aim,function(dose,subtype,matGrants)
            local ok=commit_edit(function(draft)
                if NHLootBags.types[kind] and NHLootBags.types[kind].loot then NHTarot.refillDraft(draft) end
                if matGrants and NHMaterials then
                    matSummary={}
                    for mk,amt in pairs(matGrants) do
                        local acc=NHMaterials.addField(draft,mk,amt)
                        if acc>0 then matSummary[#matSummary+1]={key=mk,amount=acc} end
                    end
                end
                if dose then return NHDoses.registerLoot(draft,dose,subtype) end
                return true
            end)
            if ok and matSummary and #matSummary>0 then
                local parts={}
                for _,m in ipairs(matSummary) do
                    local md=NHMaterials.types[m.key]
                    parts[#parts+1]=(md and tr(md.zh,md.en) or m.key).." +"..m.amount
                end
                feedback(tr("获得材料：","Materials gained: ")..table.concat(parts,tr("、",", ")))
            end
            return ok
        end)
    end
end

local function inventory_access(player,source)
    if not active_run() then return false end
    if source.container=="warehouse" then return near_hideout(player) end
    if source.container=="pouch" then return matches_popup(player,source.pouchId) end
    if source.container=="card_wallet" then return matches_wallet(player,source.walletId) end
    return source.container=="safe" or source.container=="backpack" or source.container=="rig" or source.container=="gear"
end

local function use_inventory(player,source)
    if source.container=="native" then
        local slot=matching_slot(player,source)
        if slot and slot.entity==source.entity and slot.kind==source.kind and EntityGetRootEntity(slot.entity)==player then
            if (NHEquipment.links[slot.kind] or NHRedRelics.types[slot.kind]) and slot.remaining~=source.remaining then return end
            use_carried(player,slot.entity,slot)
        end
        return
    end
    if not inventory_access(player,source) then return end
    if source.container=="safe" or source.container=="backpack" or source.container=="rig" or source.container=="warehouse" or source.container=="gear" then
        if not source.fromWheel and (not case_open or not GameIsInventoryOpen()) then return end
        if source.kind=="pouch" then
            local pouch=NHPouches.at(state,source.container,source.slot)
            if pouch and pouch.id==source.storedId then popup={id=pouch.id,container=source.container,slot=pouch.slot} end
            return
        elseif source.kind=="relic_chain" then
            local ref={kind="relic_chain",container=source.container,slot=source.slot,id=source.storedId}
            if NHRelics.chain(state,ref) then popup=ref end
            return
        elseif source.kind=="card_wallet" then
            local ref={kind="card_wallet",id=source.storedId,slot=source.slot,container=source.container}
            if NHCardWallets.get(state,player,ref) then popup=ref end
            return
        end
    elseif source.container=="card_wallet" then source.wallet=popup end
    local item=NHInventoryUse.peek(state,player,source)
    if not item then return end
    local function pay(doseOrCost,subtype,matGrants)
        if not inventory_access(player,source) then return false end
        local costOverride = (type(doseOrCost)=="number" and subtype==nil) and doseOrCost or nil
        local dose
        if not costOverride then dose = doseOrCost end
        local matSummary
        local ok=commit_edit(function(draft)
            local spent,err=NHInventoryUse.spend(draft,player,source,costOverride)
            if spent and NHLootBags.types[item.kind] and NHLootBags.types[item.kind].loot then NHTarot.refillDraft(draft) end
            if spent and item.kind=="summon_card" and NHTarot.types[item.species] then NHTarot.refillDraft(draft) end
            if spent and matGrants and NHMaterials then
                matSummary={}
                for mk,amt in pairs(matGrants) do
                    local acc=NHMaterials.addField(draft,mk,amt)
                    if acc>0 then matSummary[#matSummary+1]={key=mk,amount=acc} end
                end
            end
            if spent and dose then return NHDoses.registerLoot(draft,dose,subtype,true) end
            return spent,err
        end)
        if ok and matSummary and #matSummary>0 then
            local parts={}
            for _,m in ipairs(matSummary) do
                local md=NHMaterials.types[m.key]
                parts[#parts+1]=(md and tr(md.zh,md.en) or m.key).." +"..m.amount
            end
            feedback(tr("获得材料：","Materials gained: ")..table.concat(parts,tr("、",", ")))
        end
        return ok
    end
    if NHEquipment.links[item.kind] then
        connect_remote(player,pay)
    elseif item.kind=="dose" then
        local function doseAvail()
            return inventory_access(player,source) and NHInventoryUse.peek(state,player,source)~=nil
        end
        local function getDur()
            local cur=NHInventoryUse.peek(state,player,source)
            return cur and (cur.remaining or NHStore.doseDurability) or NHStore.doseDurability
        end
        inject(player,item.subtype,function(cost)
            local cur=NHInventoryUse.peek(state,player,source)
            local curRem=cur and (cur.remaining or NHStore.doseDurability) or NHStore.doseDurability
            local spend=math.max(1,math.floor(tonumber(cost) or 1))
            local left=math.max(0,curRem-spend)
            if pay(spend) then return true,left end
        end,doseAvail,getDur)
    elseif NHRedRelics.types[item.kind] then
        local paid
        local ok,reason=NHRedRelics.activateStored(state,player,item,function()
            paid=pay()
            return paid
        end)
        -- A rejected commit has already reported the precise storage error.
        if paid~=false then relic_feedback(ok,reason) end
    elseif NHVitalPickups and NHVitalPickups.types[item.kind] then
        local paid
        local ok,reason=NHVitalPickups.activateStored(state,player,item,function()
            paid=pay()
            return paid
        end)
        if ok then
            local def=NHVitalPickups.types[item.kind]
            feedback(tr("已激活：","Activated: ")..tr(def.zh,def.en))
        elseif paid~=false and reason then report(reason) end
    elseif item.kind=="summon_card" then
        local ok=NHCompanions.summon(player,item.species,lang,pay)
        if ok and NHTarot.types[item.species] then
            shieldRuntime.sync(state,player)
            NHTarot.refillGuns(player)
            rescue.arm(state,player)
            ammoRuntime.reset()
            feedback(tr("塔罗牌已生效。","Tarot card activated."))
        end
    elseif NHFirearms.packs[item.kind] then
        start_ammo_pack(player,item.kind,function()
            return inventory_access(player,source) and NHInventoryUse.peek(state,player,source)~=nil
        end,source)
    elseif NHShields.chargers[item.kind] then
        start_charger(player,item.kind,function()
            return inventory_access(player,source) and NHInventoryUse.peek(state,player,source)~=nil
        end,source)
    elseif NHSurgeryKits.types[item.kind] or NHMedkits.types[item.kind] then
        local _,reason=NHSurgery.begin(player,item.kind,function()
            return inventory_access(player,source) and NHInventoryUse.peek(state,player,source)~=nil
        end,pay,function()
            local cur=NHInventoryUse.peek(state,player,source)
            return cur and NHMedkits.charges(cur) or 100
        end)
        surgery_feedback(reason,item.kind)
    elseif NHTurrets and NHTurrets.types[item.kind] then
        dofile("mods/noita_hideout/files/turret_runtime.lua").deploy(player,item.kind,pay)
    else
        NHProducts.apply(player,item.kind,pay,source.aim or inventory_aim)
    end
end

local function close_panel()
    popup=nil
    opened, case_open, mouse_release = false, nil, true
end

local function transfer_error(err, item)
    if item and item ~= 0 and EntityGetIsAlive(item) then
        print(("[noita_hideout] deposit declined: name=%s file=%s tags=%s reason=%s"):format(
            EntityGetName(item) or "", EntityGetFilename(item) or "", EntityGetTags(item) or "", tostring(err)))
    end
    local latest, read_error = NHStore.load()
    if latest and latest.profile == state.profile and latest.runSerial == run_id then
        state, model_cache = latest, nil
    else invalidate() end
    report(read_error or err)
end

local function workshop_action(player,action,index)
    if not case_open or not GameIsInventoryOpen() or not near_hideout(player) then return end
    if action=="bank_transfer" and type(index)=="table" then
        local draft=active_draft()
        if not draft then return end
        local reason
        bank_synced,reason=NHBank.reconcile(draft,player)
        if not bank_synced then report(reason); return end
        local amount,problem=NHBank.prepare(draft,player,index)
        if not amount then report(problem); return end
        if not save(draft) then return end
        bank_synced,reason=NHBank.reconcile(state,player)
        if not bank_synced then report(reason); return end
        last_error,status=nil,""
    elseif action=="shop_buy" and type(index)=="table" then
        if index.id~="rescue_policy" and NHEW.walletAllowed() and not bank_synced then report("Waiting for wallet settlement."); return end
        if index.id=="rescue_policy" then
            commit_edit(NHStore.buyGood,"已投保，可救援一次。","Insured for one rescue.",index)
        elseif NHLivestock.species[index.id] then
            local now=NHFarm.observe(state,GameGetFrameNum())
            commit_edit(function(draft) return NHStore.buyGood(draft,index,now) end,
                "转化完成，幼畜已送入设施。","Conversion complete. Youngstock delivered.")
        else commit_edit(NHStore.buyGood,"转化完成。","Conversion complete.",index) end
    elseif action=="trade_material" and type(index)=="table" then
        if NHEW.walletAllowed() and not bank_synced then report("Waiting for wallet settlement."); return end
        local cycleId=NHMaterials.currentStormCycle()
        local tradeQuote
        local ok=commit_edit(function(draft)
            local success,result=NHStore.tradeMaterial(draft,index,cycleId)
            if not success then return false,result end
            tradeQuote=result
            return true
        end)
        if ok and tradeQuote then
            local def=NHMaterials.types[index.key]
            local mname=def and tr(def.zh,def.en) or tostring(index.key)
            if index.mode=="buy" then
                feedback(tr("已购入 %s ×%d（耗金 %d）。","Bought %s x%d (-%dg)."):format(mname,tradeQuote.quantity,tradeQuote.totalGold))
            else
                feedback(tr("已出售 %s ×%d（入账 +%d 金）。","Sold %s x%d (+%dg)."):format(mname,tradeQuote.quantity,tradeQuote.totalGold))
            end
        end
    elseif action=="buy_upgrade" and type(index)=="table" then
        local now=NHFarm.observe(state,GameGetFrameNum())
        commit_edit(function(draft) return NHStore.buyUpgrade(draft,index,now) end,"建设完成。","Construction complete.")
    elseif action=="farm_plant" and type(index)=="table" then
        local frame=GameGetFrameNum()
        local now=NHFarm.observe(state,frame)
        if commit_edit(function(draft) return NHFarm.plant(draft,index,now) end) then
            local crop=NHFarm.crops[index.crop]
            feedback(string.format(tr("田地 %d 下轮产出%s。","Field %d will produce %s next."),index.plot,tr(crop.zh,crop.en)))
            NHFarm.observe(state,frame)
        end
    elseif action=="organize_warehouse" and type(index)=="table" then
        commit_edit(NHStore.organizeWarehouse,"当前仓库页已整理。","Stash tab sorted.",index)
    elseif action=="convert_spell" and type(index)=="table" then
        commit_edit(NHSpellCompat.convert,"法术已在原仓位更新。","Spells updated in their original storage slot.",index)
    elseif action=="purge_material" and type(index)=="table" then
        commit_edit(NHPotion.purgeMaterial,"已清理该种失效物料。","Unloaded material removed from bulk storage.",index)
    elseif action=="supply_trade" and type(index)=="table" then
        commit_edit(NHStore.supplyTrade.apply,index.mode=="sell" and "已出售，金币已存入存钱罐。" or "产物已计入资源库存。",
            index.mode=="sell" and "Sold. Gold deposited." or "Product added to resource stock.",index)
    elseif action=="industrial_trade" and type(index)=="table" then
        if index.mode~="dismantle" and NHEW.walletAllowed() and not bank_synced then report("Waiting for wallet settlement."); return end
        local resA,resB
        local ok=commit_edit(function(draft)
            local success,a,b=NHStore.tradeIndustrial(draft,index)
            if not success then return false,a end
            resA,resB=a,b
            return true
        end)
        if ok then
            if index.mode=="sell_all" then
                feedback(tr("已一键出售 %d 件工业品（入账 +%d 金）。","Sold all %d industrial goods (+%dg)."):format(resB or 0,resA or 0))
            elseif index.mode=="sell" then
                local def=NHIndustrialGoods.types[index.kind]
                local name=def and tr(def.zh,def.en) or tostring(index.kind)
                feedback(tr("已出售 %s ×%d（入账 +%d 金）。","Sold %s x%d (+%dg)."):format(name,resB or 1,resA or 0))
            elseif index.mode=="dismantle" and type(resA)=="table" then
                local parts={}
                for _,k in ipairs(NHMaterials.order) do
                    if resA[k] and resA[k]>0 then
                        local mdef=NHMaterials.types[k]
                        parts[#parts+1]=(mdef and tr(mdef.zh,mdef.en) or k).." +"..tostring(resA[k])
                    end
                end
                feedback(tr("拆解完成：","Dismantled: ")..table.concat(parts,tr("、",", ")))
            end
        end
    elseif action=="craft_primary" and type(index)=="table" then
        local forgedName
        local ok=commit_edit(function(draft)
            local success,slotOrErr,forged=NHStore.craftPrimary(draft,index)
            if not success then return false,slotOrErr end
            forgedName=NHPrimaryWeapons.displayName(forged,lang)
            return true
        end)
        if ok then
            feedback(tr("铸造完成："..(forgedName or "主武器").."，已存入魔杖库。",
                "Forged: "..(forgedName or "Primary weapon").." delivered to Wand storage."))
        end
    elseif action=="mech_hangar" and type(index)=="table" then
        local op=index.op
        local noteZh,noteEn
        local ok=commit_edit(function(draft)
            if op=="unlock" then
                local s,res=NHStore.mechUnlock(draft,index.partId)
                if not s then return false,res end
                noteZh="已解锁机甲蓝图: "..res.zh
                noteEn="Unlocked mech blueprint: "..res.en
                return true
            elseif op=="craft" then
                local part=NHMechCatalog.get(index.partId)
                local s,res=NHStore.mechCraft(draft,index.partId,index.qty or 1)
                if not s then return false,res end
                noteZh=string.format("制造完成: %s (库存 x%d)",part and part.zh or "",res)
                noteEn=string.format("Manufactured: %s (stock x%d)",part and part.en or "",res)
                return true
            elseif op=="set_draft" then
                local s,err=NHStore.mechSetDraft(draft,index.slot,index.partId)
                if not s then return false,err end
                return true
            elseif op=="repair_gold" then
                local s,costOrErr=NHStore.mechRepairGold(draft)
                if not s then return false,costOrErr end
                noteZh=string.format("机甲已满态修复 (消耗 %d 金)。",costOrErr)
                noteEn=string.format("Mech fully repaired (%dg).",costOrErr)
                return true
            elseif op=="repair_logistics" then
                local s,err=NHStore.mechRepairLogistics(draft)
                if not s then return false,err end
                noteZh="已消耗 4x10 支援包完成紧急抢修，机甲满态待命。"
                noteEn="Emergency repair complete (10x each logistics pack)."
                return true
            elseif op=="retire" then
                local s,err=NHStore.mechRetire(draft)
                if not s then return false,err end
                noteZh="现役机甲已退役，可按新配装重新空降组装。"
                noteEn="Active mech retired. Ready to assemble a new loadout."
                return true
            end
            return false,"Unknown mech hangar action."
        end)
        if ok and noteZh then feedback(tr(noteZh,noteEn)) end
    elseif action=="salvage_primary" and type(index)=="table" then
        local feePaid
        local ok=commit_edit(function(draft)
            local success,quoteOrErr=NHStore.salvagePrimary(draft,index)
            if not success then return false,quoteOrErr end
            feePaid=quoteOrErr.goldFee
            return true
        end)
        if ok then
            feedback(tr(("主武器已无损拆解（工费 %d 金），全部材料与精华已返还。"):format(feePaid or 0),
                ("Primary weapon dismantled (%dg fee). All materials and essences refunded."):format(feePaid or 0)))
        end
    elseif action=="salvage" and type(index)=="table" then
        if index.mode=="primary" then
            local feePaid
            local ok=commit_edit(function(draft)
                local success,quoteOrErr=NHStore.salvagePrimary(draft,index)
                if not success then return false,quoteOrErr end
                feePaid=quoteOrErr.goldFee
                return true
            end)
            if ok then
                feedback(tr(("主武器已无损拆解（工费 %d 金），全部材料与精华已返还。"):format(feePaid or 0),
                    ("Primary weapon dismantled (%dg fee). All materials and essences refunded."):format(feePaid or 0)))
            end
        elseif index.mode=="wand_contents" then
            commit_edit(NHStore.salvage,"法杖已拆解，材料与法术产物已入库。","Wand dismantled. Materials and spell yields stored.",index)
        elseif index.mode=="quick_incompatible_contents" then
            local matrixBonus
            local ok=commit_edit(function(draft)
                local success,info=NHPotion.salvageMissingContainer(draft,index)
                if not success then return false,info end
                matrixBonus=(info=="matrix_bonus")
                return true
            end)
            if ok then
                feedback(matrixBonus and tr("已清除失效物料并拆解容器，满 10 提纯额外析出 炼金基质 +1！","Cleared unloaded contents and dismantled container; 10/10 refined +1 alchemical matrix!")
                    or tr("已清除失效物料，有效成分与容器材料已入库。","Unloaded contents cleared. Remaining materials and container yield stored."))
            end
        elseif index.mode=="quick_incompatible" then
            commit_edit(NHStore.salvage,"失效法术已拆解，产物已入库。","Incompatible spell dismantled. Yield stored.",index)
        elseif index.mode=="collectible" then
            commit_edit(NHRedRelics.salvage,"分解完成，四种资源包、塔罗牌和同伴卡已入库。","Four types of logistics packs, tarot cards and companion cards stored.",index)
        elseif index.mode=="vital" then
            local grantedCards
            local ok=commit_edit(function(draft)
                local success,cards=NHVitalPickups.decompose(draft,index)
                if not success then return false,cards end
                grantedCards=cards
                return true
            end)
            if ok then
                local names={}
                for _,species in ipairs(grantedCards or {}) do
                    local cdef=NHCompanions.cardDefinition(species)
                    names[#names+1]=cdef and tr(cdef.zh,cdef.en) or tostring(species)
                end
                local def=NHVitalPickups.types[index.kind]
                feedback(tr("分解完成：获得 %s 及 4 通常各 %d + 4 超材料各 %d。",
                    "Dismantled: got %s + %d each standard + %d each metamaterial."):format(
                    table.concat(names,tr("、",", ")),def and def.standardAmount or 0,def and def.metaAmount or 0))
            end
        elseif index.mode=="essence" or index.mode=="quick_essence" then
            commit_edit(NHStore.salvage,"提取完成，精华已入库。","Essence extracted and stored.",index)
        elseif index.mode=="store_contents" or index.kind=="potion" then
            local matrixBonus
            local ok=commit_edit(function(draft)
                local success,info=NHStore.salvage(draft,index)
                if not success then return false,info end
                matrixBonus=(info=="matrix_bonus")
                return true
            end)
            if ok then
                local prog=state.containerSalvageProgress or 0
                local step=NHStore.containerSalvageStep or 10
                if matrixBonus then
                    feedback(tr("容器已拆解，累计满 10 件额外析出 炼金基质 +1！","Container dismantled; 10/10 refined +1 alchemical matrix!"))
                elseif index.mode=="store_contents" then
                    feedback(tr("物料已入库，容器已拆解（炼金基质提纯 %d/%d）。","Contents stored and container dismantled (matrix %d/%d)."):format(prog,step))
                else
                    feedback(tr("容器已拆解（炼金基质提纯 %d/%d）。","Container dismantled (matrix %d/%d)."):format(prog,step))
                end
            end
        else
            commit_edit(NHStore.salvage,"拆解完成，产物已入库。","Item dismantled. Yield stored.",index)
        end
    elseif action=="hideout_restock" then
        if NHEW.walletAllowed() and not bank_synced then report("Waiting for wallet settlement."); return end
        local _,at_station,_,remote_linked=near_hideout(player)
        local rateMult=(at_station or remote_linked) and NHHideoutRestock.FIELD_SURCHARGE or 1.0
        local ok,res=NHHideoutRestock.execute(state,player,commit_edit,rateMult,shieldRuntime)
        if not ok then
            if res=="Insufficient gold." then report(tr("资金不足。","Insufficient gold."))
            elseif res=="Already at full condition." then feedback(tr("状态已满，无需整备。","Already at full condition."))
            else report(res) end
        else
            model_cache=nil
            feedback(tr("一键整备完成，花费 %d 金。","Restock complete (%d g spent)."):format(res.total or 0))
        end
    elseif action=="order" or (action=="craft" and index and index.id) then
        if commit_edit(NHStore.craft,"合成完成，成品已入库。","Craft complete. Output delivered to storage.",index and index.id) then
            NHClock.observe(state,GameGetFrameNum())
        end
    elseif ModSettingGet("noita_hideout.developer_tools") == true then
        if action == "restock" then
            commit_edit(NHStore.restock, "测试针剂包已重发，内有两支。", "Test pouch reissued with two doses.")
        elseif action == "test_cards" then
            if commit_edit(NHCompanions.grantSet) then
                feedback(NHCompanions.rewardText(NHCompanions.order,lang,state))
            end
        elseif action == "test_wallet" then
            commit_edit(NHStore.grantTestWallet,"空卡片夹已放入装备库。","Empty card wallet delivered to equipment storage.")
        elseif action == "preview_items" then
            local x, y = EntityGetTransform(player)
            local wand, err = NHWand.sample(x - 9, y - 5)
            if not wand then report(err); return end
            local flask, problem = NHPotion.sample(x + 9, y - 5)
            if not flask then EntityKill(wand); report(problem); return end
            feedback(tr("扫帚杖和半瓶混合液已放在脚边。", "Sample broom and half-full flask dropped nearby."))
        end
    end
end

local quick_stored

local function dispatch(player, action, index)
    terminalAccess.invalidateAccess()
    if not opened or not active_run() then return end
    if action=="cancel_deposit" then
        local ok,reason=NHEWDeposit.cancel(state,index)
        if not ok and reason then report(reason) end
        return
    end
    if action=="travel_to" then
        if case_open then travel.choose(player,index) end
        return
    end
    if case_open or popup then
        if action=="quick_transfer" then
            if case_open and type(index)=="table" and index.key~="native" then
                quick_click.handled=true
                quick_click.player=player
                left_down=InputIsMouseButtonDown(1)
                local ok,err,dest,slot=quick_stored(player,index,(near_hideout(player)))
                if ok then
                    status=""
                    if dest and err~="Item deposit queued." then NHUI.showTransfer(dest,index.kind,slot) end
                elseif err then transfer_error(err) end
            end
            return
        end
        if action=="use_inventory" then
            if type(index)=="table" then use_inventory(player,index) end
            return
        end
        if action=="close_container" then
            popup=nil
            if not case_open then close_panel() end
            return
        end
        if action=="loot_all_container" or action=="take_container_slot" then
            if not case_open or not GameIsInventoryOpen() or type(index)~="table" or not index.cid then return end
            local nearLoot=NHLootContainers.observe(state,player)
            if not nearLoot or nearLoot.cid~=index.cid then
                report(tr("距离容器过远。","Move closer to the container."))
                return
            end
            if action=="loot_all_container" then
                local moved,mats,emptied,shieldEv=0,{},false,nil
                local ok=commit_edit(function(draft)
                    shieldRuntime.snapshot(draft,player)
                    local success,a,b,c,d=NHLootContainers.lootAll(draft,nearLoot)
                    if not success then return false,a end
                    moved,mats,emptied,shieldEv=a,b,c,d
                    return true
                end)
                if ok then
                    if shieldEv then
                        shieldRuntime.sync(state,player)
                        NHShieldFeedback.emit(player,shieldEv.full and "full_charge" or (shieldEv.crossedCell and "cell_full" or "recharge_start"),shieldEv)
                    end
                    if emptied then NHLootContainers.syncEntityVisual(nearLoot.entity,state.lootContainers and state.lootContainers[nearLoot.cid],nearLoot.isShip,true) end
                    feedback(tr("已收取 %d 项战利品。","Collected %d loot entries."):format(moved))
                end
            else
                local infoRes
                local ok=commit_edit(function(draft)
                    shieldRuntime.snapshot(draft,player)
                    local success,res=NHLootContainers.takeSlot(draft,nearLoot,index.slotIndex,index.dest,index.destSlot)
                    if not success then return false,res end
                    infoRes=res
                    return true
                end)
                if ok and infoRes then
                    if infoRes.shield then
                        shieldRuntime.sync(state,player)
                        NHShieldFeedback.emit(player,infoRes.shield.full and "full_charge" or (infoRes.shield.crossedCell and "cell_full" or "recharge_start"),infoRes.shield)
                    end
                    if infoRes.emptied then NHLootContainers.syncEntityVisual(nearLoot.entity,state.lootContainers and state.lootContainers[nearLoot.cid],nearLoot.isShip,true) end
                    if infoRes.dest=="weaponPrimary" then
                        feedback(tr("已直接装备至 [1] 主武器槽。","Equipped into [1] Primary bay."))
                    elseif infoRes.kind=="loose_ammo" then
                        local vi=NHLootContainers.supplyVariantInfo("loose_ammo",infoRes.variant)
                        feedback(tr("已吸收%s，补充备弹 +%d。","Absorbed %s (+%d ammo reserve)."):format(tr(vi.zh,vi.en),infoRes.accepted or 0))
                    elseif infoRes.kind=="loose_ammo_scrap" then
                        local vi=NHLootContainers.supplyVariantInfo("loose_ammo",infoRes.variant)
                        local m1=NHMaterials.types[infoRes.mat1 or "mat_metal"]
                        local m2=NHMaterials.types[infoRes.mat2 or "mat_bioactive"]
                        feedback(tr("多余%s已拆解（%s +%d、%s +%d）。","Scrapped spare %s (+%d %s, +%d %s)."):format(
                            tr(vi.zh,vi.en), m1 and tr(m1.zh,m1.en) or "", infoRes.qty1 or infoRes.metal or 0,
                            m2 and tr(m2.zh,m2.en) or "", infoRes.qty2 or infoRes.bio or 0))
                    elseif infoRes.kind=="used_battery" then
                        local vi=NHLootContainers.supplyVariantInfo("used_battery",infoRes.variant)
                        feedback(tr("已吸收%s，充入 %.2f 格护盾。","Absorbed %s (+%.2f shield cells)."):format(tr(vi.zh,vi.en),(infoRes.accepted or 0)/(NHShields.cell or 60000)))
                    elseif infoRes.kind=="used_battery_scrap" then
                        local vi=NHLootContainers.supplyVariantInfo("used_battery",infoRes.variant)
                        local m1=NHMaterials.types[infoRes.mat1 or "mat_ceramic"]
                        local m2=NHMaterials.types[infoRes.mat2 or "mat_metal"]
                        feedback(tr("多余%s已拆解（%s +%d、%s +%d）。","Scrapped spare %s (+%d %s, +%d %s)."):format(
                            tr(vi.zh,vi.en), m1 and tr(m1.zh,m1.en) or "", infoRes.qty1 or infoRes.ceramic or 0,
                            m2 and tr(m2.zh,m2.en) or "", infoRes.qty2 or infoRes.metal or 0))
                    else
                        status=""
                    end
                end
            end
            return
        end
        if action=="loot_all_crate" or action=="take_crate_item" then
            if not case_open or not GameIsInventoryOpen() or type(index)~="table" or not index.crateId then return end
            local nearCrate=NHDeathDrop.observe(state,player)
            if not nearCrate or nearCrate.crate.id~=index.crateId then
                report(tr("距离遗落战备箱过远。","Move closer to the lost loadout crate."))
                return
            end
            if action=="loot_all_crate" then
                local emptied,moved=false,0
                local ok=commit_edit(function(draft)
                    local taken
                    taken,emptied,moved=NHDeathDrop.lootAll(draft,index.crateId)
                    if not taken then return false,"No free destination slot." end
                    return true
                end)
                if ok then
                    shieldRuntime.sync(state,player)
                    if emptied then
                        NHDeathDrop.killCrateEntity(state,index.crateId)
                        feedback(tr("已取回遗落战备箱全部物品（%d 件）。","Recovered all %d items from loadout crate."):format(moved))
                    else
                        feedback(tr("已取回 %d 件物品，其余仍留在战备箱中。","Recovered %d items; remaining gear stays in crate."):format(moved))
                    end
                end
            else
                local emptied=false
                local ok=commit_edit(function(draft)
                    local taken
                    taken,emptied=NHDeathDrop.takeOne(draft,index.crateId,index.entryType,index.key,index.dest,index.slot)
                    if not taken then return false,"No free destination slot." end
                    return true
                end)
                if ok then
                    if index.entryType=="gear" then shieldRuntime.sync(state,player) end
                    if emptied then NHDeathDrop.killCrateEntity(state,index.crateId) end
                    status=""
                end
            end
            return
        end
        if type(index)~="table" or action=="buy_upgrade" or action=="craft" or action=="craft_primary"
            or action=="mech_hangar"
            or action=="salvage" or action=="salvage_primary" or action=="hideout_restock"
            or action=="bank_transfer" or action=="shop_buy" or action=="trade_material" or action=="industrial_trade"
            or action=="farm_plant" or action=="organize_warehouse" or action=="supply_trade"
            or action=="convert_spell" or action=="purge_material" then
            workshop_action(player,action,index)
            return
        end
        if action=="equip_perk" or action=="unequip_perk" or action=="pack_perk" then
            if not NHPerks.enabled then return end
            if not case_open or not GameIsInventoryOpen() then return end
            if action=="pack_perk" then
                local ok,reason=NHPerks.pack(state,player,index.entity)
                if ok then feedback(tr("特质已封装，可在脚边拾取。","Packed perk dropped at your feet."))
                else report(reason) end
                return
            end
        end
        local container=index.container or "safe"
        if container~="safe" and container~="backpack" and container~="rig" and container~="warehouse" and container~="docks" and container~="gear" then return end
        if container~="safe" and container~="backpack" and container~="rig" and container~="gear" and not (case_open and GameIsInventoryOpen() and near_hideout(player)) then return end
        if action=="move_gear" then
            if not case_open or not GameIsInventoryOpen() then return end
            if (index.source=="warehouse" or index.destination=="warehouse") and not near_hideout(player) then return end
            local ok=commit_edit(function(draft)
                shieldRuntime.snapshot(draft,player)
                tacticalRuntime.snapshot(draft,player)
                return NHShields.move(draft,index)
            end)
            if ok then
                shieldRuntime.sync(state,player)
                tacticalRuntime.syncHeld(state,player,GameIsInventoryOpen() or opened)
            end
            return
        end
        if action=="equip_stored_perk" or action=="store_equipped_perk" then
            if not NHPerks.enabled then return end
            if not case_open or not GameIsInventoryOpen() or (container~="safe" and container~="backpack" and container~="warehouse") then return end
            local move=action=="equip_stored_perk" and NHPerks.equipStored or NHPerks.storeEquipped
            local ok,reason=move(state,player,index)
            if not ok then transfer_error(reason) else status="" end
            return
        end
        if container=="docks" then
            if action=="material_transfer" then
                commit_edit(NHPotion.transferMaterial,nil,nil,index)
                return
            elseif action=="move_dock" then
                local from,to=index.source,index.destination
                if not ((from=="docks" and (to=="safe" or to=="backpack" or to=="warehouse"))
                    or (to=="docks" and (from=="safe" or from=="backpack" or from=="warehouse"))) then return end
                commit_edit(function(draft)
                    local i=NHStore.slotIndex(draft,from,index.from,"potion")
                    local row=i and draft[from][i]
                    if not row or row.id~=index.entity or row.item.kind~="potion"
                        or not NHStore.freeSlot(draft,to,index.safeSlot,"potion") then return false,"Inventory slot changed." end
                    if to=="docks" and NHPotion.dockSlot(row.item)~=index.safeSlot then return false,"Wrong loading slot." end
                    table.remove(draft[from],i)
                    row.slot=index.safeSlot
                    table.insert(draft[to],row)
                    return true
                end)
                return
            elseif action~="cancel_native" and not ((action=="place" or action=="secure_withdraw") and index.kind=="potion") then return end
        end
        if index.chainId and not (popup and popup.kind=="relic_chain" and popup.id==index.chainId and popup_accessible(player)) then return end
        if action=="move_gun_attachment" then
            if popup and popup.kind=="firearm" and popup_accessible(player) then
                commit_edit(function(draft) return NHFirearms.socket(draft,popup,index) end)
            end
            return
        end
        if action=="open_container" then
            if index.kind=="rig" or (NHRigPockets and NHRigPockets.rigCapacities[index.kind]) then
                if case_open and GameIsInventoryOpen() then
                    popup=(popup and popup.kind=="rig") and nil or {kind="rig"}
                end
                return
            end
            if NHFirearms.items[index.kind] and NHFirearms.items[index.kind].magazine then
                local ref={kind="firearm",id=index.entity,slot=index.safeSlot,container=container}
                if case_open and GameIsInventoryOpen() and NHFirearms.stored(state,ref) then popup=ref end
                return
            end
            if index.kind=="relic_chain" then
                local ref={kind="relic_chain",id=index.entity,slot=index.safeSlot,container=container}
                if case_open and GameIsInventoryOpen() and NHRelics.chain(state,ref) then popup=ref end
                return
            end
            if index.kind=="card_wallet" then
                local ref={kind="card_wallet",id=index.walletId,slot=index.safeSlot,container=container}
                if not ref.slot then ref.entity=index.entity end
                if ref.id and (not ref.slot or (case_open and GameIsInventoryOpen())) and NHCardWallets.get(state,player,ref) then popup=ref end
                return
            end
            if not index.pouchId then return end
            if index.safeSlot then
                local pouch=NHPouches.at(state,container,index.safeSlot)
                if case_open and GameIsInventoryOpen() and pouch and pouch.id==index.pouchId then
                    popup={id=pouch.id,slot=pouch.slot,container=container}
                end
            elseif index.entity and NHDoses.isPouch(state,index.entity)==index.pouchId and EntityGetRootEntity(index.entity)==player then
                popup={id=index.pouchId,entity=index.entity}
            end
            return
        end
        if action=="move_chain_relic" then
            if not index.chainId or ((index.source=="warehouse" or index.destination=="warehouse") and not near_hideout(player)) then return end
            commit_edit(function(draft) return NHRelics.move(draft,popup,index) end)
            return
        end
        if action=="move_wallet_card" then
            if not matches_wallet(player,index.walletId) then return end
            if (not index.sourceCell or not index.targetCell) and not (case_open and GameIsInventoryOpen()) then return end
            local source=index.sourceCell and {cell=index.sourceCell,species=index.species,remaining=index.remaining,count=index.count}
                or {container=container,slot=index.from,id=index.entity}
            local target=index.targetCell and {cell=index.targetCell} or {container=container,slot=index.safeSlot}
            local ok,reason=NHCardWallets.move(state,player,popup,source,target)
            if ok then status="" else transfer_error(reason) end
            return
        end
        if action=="move_food" or action=="move_stored_card" or action=="move_wallet" or action=="move_terminal" or action=="move_relic" or action=="move_firearm" then
            local from,to=index.source,index.destination
            if not case_open or not GameIsInventoryOpen() or (from~="safe" and from~="backpack" and from~="rig" and from~="warehouse")
                or (to~="safe" and to~="backpack" and to~="rig" and to~="warehouse") or ((from=="warehouse" or to=="warehouse") and not near_hideout(player)) then return end
            if to=="rig" and not NHRigPockets.accepts(index.kind) then report("Item cannot be placed in rig quick-slots."); return end
            if action=="move_food" then
                commit_edit(function(draft)
                    local at=NHStore.slotIndex(draft,from,index.from,index.kind)
                    local row=at and draft[from][at]
                    if not row or row.id~=index.entity or row.item.kind~=index.kind or not NHStore.stackUnits(row.item)
                        or not index.safeSlot or (from==to and index.from==index.safeSlot) then return false,"Inventory slot changed." end
                    if NHStormProducts.types[index.kind] or (NHIndustrialGoods and NHIndustrialGoods.types[index.kind]) then
                        local capLimit=NHStormProducts.types[index.kind] and NHStormProducts.stackLimit or NHIndustrialGoods.stackLimit
                        local dest=NHStore.slotIndex(draft,to,index.safeSlot,index.kind)
                        local target=dest and draft[to][dest].item
                        if target and target.kind==index.kind then
                            local n=row.item.count or 1
                            local take=math.min(n,capLimit-(target.count or 1))
                            if take==0 then return false,"Inventory slot changed." end
                            target.count=(target.count or 1)+take
                            if take==n then table.remove(draft[from],at) else row.item.count=n-take end
                            return true
                        end
                    end
                    local _,dest=NHStore.stackSlot(draft,to,row.item,index.safeSlot)
                    if dest then
                        local target=draft[to][dest].item
                        NHStore.mergeStack(target,row.item)
                    elseif NHStore.freeSlot(draft,to,index.safeSlot,index.kind) then
                        row.slot=index.safeSlot
                        table.insert(draft[to],row)
                    else return false,"Inventory slot changed." end
                    table.remove(draft[from],at)
                    return true
                end)
            elseif action=="move_stored_card" then
                commit_edit(function(draft)
                    return NHCompanions.moveCard(draft,from,index.from,to,index.safeSlot,index.entity)
                end)
            else
                local kind=action=="move_wallet" and "card_wallet" or "remote_terminal"
                if action=="move_terminal" and index.kind then
                    if not NHEquipment.links[index.kind] then return end
                    kind=index.kind
                elseif action=="move_relic" then
                    if index.kind~="relic" and index.kind~="relic_chain" and index.kind~="tablet" and index.kind~="native_valuable"
                        and not NHRedRelics.types[index.kind] and not (NHVitalPickups and NHVitalPickups.types[index.kind]) then return end
                    kind=index.kind
                elseif action=="move_firearm" then
                    local isPrimary=NHPrimaryWeapons and NHPrimaryWeapons.chassis[index.kind]~=nil
                    if not isPrimary and (not NHFirearms.items[index.kind] or NHFirearms.packs[index.kind]) then return end
                    kind=index.kind
                end
                local moved=commit_edit(function(draft)
                    local at=NHStore.slotIndex(draft,from,index.from,kind)
                    local row=at and draft[from][at]
                    if not row or row.id~=index.entity or row.item.kind~=kind
                        or not NHStore.freeSlot(draft,to,index.safeSlot,kind) then return false,"Inventory slot changed." end
                    table.remove(draft[from],at)
                    row.slot=index.safeSlot
                    table.insert(draft[to],row)
                    return true
                end)
                if moved and popup and popup.kind=="card_wallet" and popup.id==index.entity then
                    popup={kind="card_wallet",id=index.entity,container=to,slot=index.safeSlot}
                end
            end
            return
        end
        if action=="unpack_dose" or action=="pack_dose" or action=="move_cell" or action=="swap_cell" then
            if not matches_popup(player,index.pouchId) then return end
            local ok,reason
            if action=="swap_cell" then ok,reason=NHDoses.swapCell(state,index.sourceCell,index.targetCell,popup.id)
            elseif action=="move_cell" then ok,reason=NHDoses.moveCell(state,index.sourceCell,index.targetCell,popup.id)
            else ok,reason=NHDoses.moveDose(state,index.safeSlot,action=="unpack_dose",index.sourceCell or index.targetCell,container,popup.id) end
            if not ok then report(reason) else status="" end
            return
        end
        if action=="move_safe_dose" then
            local ok,reason=NHDoses.moveSafeDose(state,index.from,index.safeSlot,container)
            if not ok then report(reason) else status="" end
            return
        end
        if action=="move_pouch" then
            local from,to=index.source,index.destination
            if not case_open or not GameIsInventoryOpen() or not index.safeSlot
                or (from~="warehouse" and from~="safe" and from~="backpack") or (to~="warehouse" and to~="safe" and to~="backpack")
                or ((from=="warehouse" or to=="warehouse") and not near_hideout(player)) then return end
            local moved=commit_edit(function(draft)
                local pouch=NHPouches.at(draft,from,index.from)
                if not pouch or pouch.id~=index.pouchId or not NHStore.freeSlot(draft,to,index.safeSlot,"pouch") then
                    return false,"Inventory slot changed."
                end
                pouch.location,pouch.slot=to,index.safeSlot
                return true
            end)
            if moved and popup and popup.id==index.pouchId then
                popup={id=index.pouchId,container=to,slot=index.safeSlot}
            end
            return moved
        end
        if action=="swap_stored" then
            local from,to=index.source,index.destination
            local fromSlot,toSlot=index.from,index.safeSlot
            if not case_open or not GameIsInventoryOpen() or not fromSlot or not toSlot
                or (from~="safe" and from~="backpack" and from~="rig" and from~="warehouse") or (to~="safe" and to~="backpack" and to~="rig" and to~="warehouse")
                or (from==to and fromSlot==toSlot)
                or ((from=="warehouse" or to=="warehouse") and not near_hideout(player)) then return end
            local swapped=commit_edit(function(draft)
                local function locate(loc,slotNum,kind,id)
                    if kind=="pouch" then
                        local p=NHPouches.at(draft,loc,slotNum)
                        if p and p.id==id then return {isPouch=true,pouch=p,kind="pouch",id=p.id} end
                        return nil
                    end
                    local idx=NHStore.slotIndex(draft,loc,slotNum,kind)
                    local row=idx and draft[loc][idx]
                    if row and row.id==id and row.item.kind==kind then
                        return {isPouch=false,idx=idx,row=row,kind=kind,id=row.id}
                    end
                    return nil
                end
                local a=locate(from,fromSlot,index.kind,index.entity)
                local b=locate(to,toSlot,index.targetKind,index.targetEntity)
                if not a or not b then return false,"Inventory slot changed." end
                if (to=="backpack" and NHBackpacks.types[a.kind]) or (from=="backpack" and NHBackpacks.types[b.kind]) then
                    return false,"Cannot store a backpack inside a backpack."
                end
                if (to=="rig" and not NHRigPockets.accepts(a.kind)) or (from=="rig" and not NHRigPockets.accepts(b.kind)) then
                    return false,"Item cannot be placed in rig quick-slots."
                end
                local out=draft.order and draft.order.output
                if out and out.item then
                    local outCat=NHStore.category(out.item.kind)
                    if (from=="warehouse" and fromSlot==out.slot and NHStore.category(a.kind)==outCat)
                        or (to=="warehouse" and toSlot==out.slot and NHStore.category(b.kind)==outCat) then
                        return false,"Inventory slot changed."
                    end
                end
                if from==to and from=="warehouse" and NHStore.category(a.kind)~=NHStore.category(b.kind) then
                    return false,"Inventory slot changed."
                end
                if from~=to then
                    if to=="warehouse" and NHStore.category(a.kind)~=NHStore.category(b.kind) then
                        return false,"Inventory slot changed."
                    end
                    if from=="warehouse" and NHStore.category(b.kind)~=NHStore.category(a.kind) then
                        return false,"Inventory slot changed."
                    end
                end
                local function assign(entry,oldLoc,newLoc,newSlot)
                    if entry.isPouch then
                        entry.pouch.location,entry.pouch.slot=newLoc,newSlot
                    else
                        entry.row.slot=newSlot
                        if oldLoc~=newLoc then
                            for i,r in ipairs(draft[oldLoc]) do
                                if r==entry.row then table.remove(draft[oldLoc],i); break end
                            end
                            table.insert(draft[newLoc],entry.row)
                        end
                    end
                end
                assign(a,from,to,toSlot)
                assign(b,to,from,fromSlot)
                return true
            end)
            if swapped and popup then
                if popup.id==index.entity then popup.container,popup.slot=to,toSlot
                elseif popup.id==index.targetEntity then popup.container,popup.slot=from,fromSlot end
            end
            return
        end
        if action=="move_warehouse" then
            local from,to=index.source or container,index.destination or container
            if (from~="safe" and from~="backpack" and from~="rig" and from~="warehouse") or (to~="safe" and to~="backpack" and to~="rig" and to~="warehouse")
                or not index.from or not index.safeSlot or (from==to and index.from==index.safeSlot)
                or ((from=="warehouse" or to=="warehouse") and not near_hideout(player)) then return end
            if to=="rig" and not NHRigPockets.accepts(index.kind) then report("Item cannot be placed in rig quick-slots."); return end
            commit_edit(function(draft)
                local i=NHStore.slotIndex(draft,from,index.from,index.kind)
                local row=i and draft[from][i]
                if not row or row.id~=index.entity or not NHStore.freeSlot(draft,to,index.safeSlot,index.kind) then
                    return false,"Inventory slot changed."
                end
                local out=draft.order and draft.order.output
                if out and out.item then
                    local outCat=NHStore.category(out.item.kind)
                    if (from=="warehouse" and index.from==out.slot and NHStore.category(row.item.kind)==outCat)
                        or (to=="warehouse" and index.safeSlot==out.slot and NHStore.category(row.item.kind)==outCat) then
                        return false,"Inventory slot changed."
                    end
                end
                row.slot=index.safeSlot
                if from~=to then
                    table.remove(draft[from],i)
                    table.insert(draft[to],row)
                end
                return true
            end)
            return
        end
        if not GameIsInventoryOpen() and not popup_accessible(player) then return end
        local slot = matching_slot(player,index)
        if not slot then return end
        local ok,result
        if action=="place" or action=="cancel_native" or action=="reject_relic" or action=="equip_perk" then
            local id = index.entity
            if not id or not EntityGetIsAlive(id) then return end
            -- Vanilla can complete its outside-inventory throw before the post
            -- callback. Reclaim only this drag's original entity and empty slot.
            if not slot.entity and EntityGetRootEntity(id)==id then
                if NHEW.enabled() then report("Pick up this item before storing it."); return end
                if not place_in_slot(player,id,slot) then return end
            elseif slot.entity~=id then return end
            local inv = EntityGetFirstComponentIncludingDisabled(player,"Inventory2Component")
            if ComponentGetValue2(inv,"mThrowItem")==id then ComponentSetValue2(inv,"mThrowItem",0) end
            if action=="reject_relic" then report("Relic unavailable."); return end
            if action=="cancel_native" then return end
            if action=="equip_perk" then
                ok,result=NHPerks.equip(state,player,id,index.safeSlot,slot)
                if not ok then report(result) else status="" end
                return
            end
            local kind = NHNative.kind(id)
            if index.intoGear then
                ok,result=NHTransfers.deposit(state,player,"gear",id,index.safeSlot)
                if ok then shieldRuntime.sync(state,player) end
            elseif index.chainId and index.targetCell then
                ok,result=NHTransfers.deposit(state,player,"safe",id,index.targetCell,nil,popup)
            elseif index.walletId and index.targetCell then
                if not matches_wallet(player,index.walletId) then return end
                ok,result=NHCardWallets.move(state,player,popup,{entity=id},{cell=index.targetCell})
            elseif container=="docks" then ok,result=NHTransfers.deposit(state,player,container,id,index.safeSlot)
            elseif kind=="pouch" and index.safeSlot then ok,result=NHDoses.storePouch(state,player,id,index.safeSlot,container)
            elseif kind=="dose" then
                if not index.safeSlot and not (index.intoContainer and matches_popup(player,index.pouchId)) then return end
                ok,result=NHDoses.deposit(state,player,id,index.safeSlot,index.targetCell,container,index.pouchId)
            else ok,result=NHTransfers.deposit(state,player,container,id,index.safeSlot) end
        else
            if slot.entity then return end
            local function deliver(id) return place_in_slot(player,id,slot) end
            if action=="take_gear" then
                if NHTacticalWeapons and NHTacticalWeapons.isTacticalWeapon(index.kind) then
                    report("Tactical weapons can only be equipped in tactical slots.")
                    return
                end
                shieldRuntime.snapshot(state,player)
                ok,result=NHTransfers.withdrawGear(state,player,index.storedId,index.kind,deliver)
                if ok then shieldRuntime.sync(state,player) end
            elseif action=="unequip_perk" then
                ok,result=NHPerks.unequip(state,player,index.safeSlot,index.storedId,slot)
                if not ok then report(result) else status="" end
                return
            elseif action=="take_pouch" then
                local pouch=NHPouches.at(state,container,index.safeSlot)
                if not pouch or pouch.id~=index.pouchId then return end
                ok,result=NHDoses.takePouch(state,player,deliver,pouch.id)
            elseif action=="take_relic" and index.chainId then
                ok,result=NHTransfers.withdrawRelic(state,player,popup,index.sourceCell,index.storedId,deliver)
            elseif action=="take_card" then
                if not matches_wallet(player,index.walletId) then return end
                ok,result=NHCardWallets.move(state,player,popup,
                    {cell=index.sourceCell,species=index.species,remaining=index.remaining,count=index.count},{deliver=deliver})
            elseif action=="take_dose" then
                if not matches_popup(player,index.pouchId) then return end
                ok,result=NHDoses.withdraw(state,player,deliver,popup.entity,nil,index.sourceCell,container,popup.id)
            elseif action=="secure_withdraw" then
                local row = NHStore.slotIndex(state,container,index.safeSlot,index.kind)
                if not row or state[container][row].id~=index.storedId then return end
                if NHTacticalWeapons and NHTacticalWeapons.isTacticalWeapon(state[container][row].item.kind) then
                    report("Tactical weapons can only be equipped in tactical slots.")
                    return
                end
                if state[container][row].item.kind=="dose" then
                    ok,result=NHDoses.withdraw(state,player,deliver,nil,index.safeSlot,nil,container)
                else ok,result=NHTransfers.withdraw(state,player,row,container,deliver) end
            else return end
        end
        if not ok then transfer_error(result,action=="place" and index.entity)
        else status="" end
    end
end

local function quick_warehouse(dockSlot)
    if dockSlot and NHStore.freeSlot(state,"docks",dockSlot,"potion") then return "docks",dockSlot end
    return "warehouse"
end

local function quick_deposit(player,source,nearby,forceDest)
    local live=matching_slot(player,source)
    if not live or live.entity~=source.entity or live.kind~=source.kind then return nil,"Inventory slot changed." end
    local kind,id=live.kind,live.entity
    local hasBp=NHBackpacks.capacity(state)>0
    local isBp=NHBackpacks.types[kind]~=nil
    local tacBay=NHTacticalWeapons and NHTacticalWeapons.bayOf(kind)
    local preferRig=NHRigPockets.accepts(kind)
        and not (NHVitalPickups and NHVitalPickups.types[kind])
        and not (NHLootBags and NHLootBags.types[kind])
    local dest,preferred,fallback
    if type(forceDest)=="string" then
        dest=forceDest
    elseif tacBay and not state[tacBay] then
        dest,preferred,fallback="gear",NHTacticalWeapons.slot(kind),hasBp and "backpack" or "safe"
    elseif nearby then
        dest,preferred=quick_warehouse(live.dockSlot)
        fallback=(hasBp and not isBp) and "backpack" or "safe"
    elseif isBp and not state.gearBackpack then
        dest,preferred,fallback="gear",6,"safe"
    elseif preferRig then
        dest,fallback="rig",hasBp and "backpack" or "safe"
    elseif hasBp and not isBp then
        dest,fallback="backpack","safe"
    else
        dest="safe"
    end
    if kind~="dose" and kind~="pouch" then
        local ok,err,actualDest,actualSlot=NHTransfers.deposit(state,player,dest,id,preferred,fallback)
        if not ok and err=="No free destination slot." and ((nearby and fallback=="backpack") or (dest=="rig" and fallback=="backpack")) then
            ok,err,actualDest,actualSlot=NHTransfers.deposit(state,player,"safe",id)
        end
        if ok and actualDest=="gear" then shieldRuntime.sync(state,player) end
        return ok,err,actualDest,actualSlot
    end
    local slot=NHTransfers.storageSlot(state,dest,live)
    if not slot and fallback then
        dest=fallback
        slot=NHTransfers.storageSlot(state,dest,live)
    end
    if not slot and (nearby or preferRig) and dest=="backpack" then
        dest="safe"
        slot=NHTransfers.storageSlot(state,dest,live)
    end
    if not slot then return nil,"No free destination slot." end
    local ok,reason
    if kind=="dose" then ok,reason=NHDoses.deposit(state,player,id,slot,nil,dest)
    else ok,reason=NHDoses.storePouch(state,player,id,slot,dest) end
    return ok,reason,dest,slot
end

local function pickup_feedback(dest,kind,autoDrawBay)
    if dest=="vital_used" then
        feedback(tr("背包与安全箱已满，已原地激活。","Backpack & secure case full - activated immediately."))
    elseif autoDrawBay=="weaponSupport" then
        feedback(tr("已装备重型支援武器，自动切入战术模式。","Heavy support weapon equipped - Tactical Mode active."))
    elseif dest=="gear" and NHTacticalWeapons and NHTacticalWeapons.isTacticalWeapon(kind) then
        local _,keyName=tacticalRuntime.toggleKeyCode()
        feedback(tr(("已挂载至战术武器槽（按 %s 切入战术模式）。"):format(keyName),
            ("Equipped in tactical weapon bay (press %s for Tactical Mode)."):format(keyName)))
    elseif dest=="gear" then feedback(tr("已自动装备背包。","Equipped backpack."))
    elseif dest=="rig" then feedback(tr("已拾取到弹挂快捷栏。","Picked up into rig quick-slot."))
    elseif dest=="backpack" then feedback(tr("已拾取到背包。","Picked up into backpack."))
    else feedback(tr("已拾取到安全箱。","Picked up into the secure case.")) end
end

local function pickup_press(player,after_update)
    local controls=EntityGetFirstComponentIncludingDisabled(player,"ControlsComponent")
    local stamp=controls and ComponentGetValue2(controls,"mButtonFrameInteract")
    local frame=GameGetFrameNum()
    if type(stamp)~="number" or stamp<=0 or stamp==last_pickup_press or math.abs(frame-stamp)>1
        or not ComponentGetValue2(controls,"mButtonDownInteract") then return end
    last_pickup_press=stamp
    local toSafe=NHUI.shiftDown()
    -- Some input reaches ControlsComponent during the engine update. If vanilla
    -- already picked an item, route that exact entity instead of its neighbour.
    if after_update then
        for _,slot in ipairs(native_slots(player)) do
            local item=slot.entity and EntityGetFirstComponentIncludingDisabled(slot.entity,"ItemComponent")
            local picked=item and ComponentGetValue2(item,"mFramePickedUp")
            if picked==frame or picked==stamp then
                local isTactical=NHTacticalWeapons and NHTacticalWeapons.isTacticalWeapon(slot.kind)
                local autoMod=not toSafe and (isTactical or NHBackpacks.isAutoPickupModItem(slot.kind))
                local safeStack=NHLootBags.types[slot.kind] and NHStore.stackSlot(state,"safe",slot)
                    and not pickup.stackTarget(state,player,slot.kind,slot.count,slot.entity)
                if (toSafe or autoMod or safeStack) and slot.kind~="other" and not EntityGetFirstComponentIncludingDisabled(slot.entity,"ItemCostComponent") then
                    local ok,err,dest=quick_deposit(player,slot,false,toSafe and "safe" or nil)
                    if not ok then
                        if not (autoMod and not isTactical and err=="No free destination slot.") then transfer_error(err) end
                    elseif err~="Item deposit queued." then
                        local drawBay=not toSafe and dest=="gear" and NHTacticalWeapons and NHTacticalWeapons.isSupportWeapon(slot.kind) and "weaponSupport" or nil
                        if drawBay then tacticalRuntime.forceDraw(state,player,drawBay) end
                        pickup_feedback(dest,slot.kind,drawBay)
                    end
                end
                return
            end
        end
    end
    local claimed,err,stored,dest,autoDrawBay=pickup.interact(state,player,toSafe,native_slots)
    if claimed then
        ComponentSetValue2(controls,"mButtonDownInteract",false)
        ComponentSetValue2(controls,"mButtonFrameInteract",-1)
        if err then transfer_error(err)
        elseif stored then
            if autoDrawBay then tacticalRuntime.forceDraw(state,player,autoDrawBay) end
            pickup_feedback(dest,autoDrawBay and state[autoDrawBay] and state[autoDrawBay].item.kind or nil,autoDrawBay)
        end
    end
end

quick_stored = function(player,source,nearby)
    local src=source.key=="valuable" and "safe" or source.key
    local kind=source.kind
    if src=="gear" then
        local field=NHShields.field(kind)
        local gear=field and state[field]
        if not gear or gear.id~=source.entity or gear.item.kind~=kind then return nil,"Inventory slot changed." end
        local isBp=NHBackpacks.types[kind]~=nil
        local candidates={}
        if nearby then candidates[#candidates+1]="warehouse" end
        if not isBp and NHBackpacks.capacity(state)>0 then candidates[#candidates+1]="backpack" end
        candidates[#candidates+1]="safe"
        for _,dest in ipairs(candidates) do
            local targetSlot=NHTransfers.storageSlot(state,dest,gear.item)
            if targetSlot then
                local committed=commit_edit(function(draft)
                    return NHShields.move(draft,{source="gear",destination=dest,kind=kind,safeSlot=targetSlot,entity=gear.id})
                end)
                if committed then
                    shieldRuntime.sync(state,player)
                    tacticalRuntime.syncHeld(state,player,GameIsInventoryOpen() or opened)
                    return true,nil,dest,targetSlot
                end
                return false
            end
        end
        return nil,"No free destination slot."
    end
    if src~="safe" and src~="backpack" and src~="rig" and not nearby then return nil,"Slot unavailable." end
    local index=NHStore.slotIndex(state,src,source.safeSlot,kind)
    local row=index and state[src][index]
    local pouch=kind=="pouch" and NHPouches.at(state,src,source.safeSlot)
    if kind=="pouch" then
        if not pouch or pouch.id~=source.entity then return nil,"Inventory slot changed." end
    elseif not row or row.id~=source.entity or row.item.kind~=kind then return nil,"Inventory slot changed." end

    local field=NHShields.field(kind)
    local isTactical=NHTacticalWeapons and NHTacticalWeapons.isTacticalWeapon(kind)
    local isRigUsable=NHRigPockets.accepts(kind)
    local noNative=isTactical or (NHVitalPickups and NHVitalPickups.types[kind]~=nil) or isRigUsable
    if (src=="warehouse" or src=="backpack" or src=="rig" or (isTactical and src=="safe")) and field and not state[field] then
        local ok=commit_edit(function(draft)
            if draft[field] then
                return false,"Inventory slot changed."
            end
            return NHShields.move(draft,{source=src,destination="gear",kind=kind,from=source.safeSlot,entity=row.id})
        end)
        if ok then
            shieldRuntime.sync(state,player)
            tacticalRuntime.syncHeld(state,player,GameIsInventoryOpen() or opened)
            return true,nil,"gear",NHShields.slot(kind)
        end
        return false
    end
    local dest,preferred="safe",nil
    if src=="safe" or src=="backpack" or src=="rig" then
        if nearby then dest,preferred=quick_warehouse(row and NHPotion.dockSlot(row.item))
        elseif src=="rig" then dest=NHBackpacks.capacity(state)>0 and "backpack" or "safe"
        elseif src=="backpack" then dest=isRigUsable and "rig" or "safe"
        elseif isRigUsable then dest="rig"
        elseif noNative and NHBackpacks.capacity(state)>0 then dest="backpack" end
    elseif isRigUsable and not (NHVitalPickups and NHVitalPickups.types[kind]) and not (NHLootBags and NHLootBags.types[kind]) then
        dest="rig"
    elseif NHBackpacks.capacity(state)>0 and not NHBackpacks.types[kind] then
        dest="backpack"
    end
    local slot
    if pouch then slot=NHStore.freeSlot(state,dest,nil,kind)
    elseif (src=="safe" or src=="backpack" or src=="rig") and nearby then slot=NHTransfers.storageSlot(state,dest,row.item,preferred) end
    if (src~="safe" and src~="backpack" and src~="rig") or not nearby or not slot then
        if not noNative then
            local stackDelivery=row and pickup.stackDelivery(state,player,row.item,src=="warehouse")
            if stackDelivery then return NHTransfers.withdraw(state,player,index,src,stackDelivery,src=="warehouse") end
            local lane=NHFirearms.lane(kind)
            for _,native in ipairs(native_slots(player)) do
                if not native.entity and native.lane==lane then
                    local function deliver(id) return place_in_slot(player,id,native) end
                    if pouch then return NHDoses.takePouch(state,player,deliver,pouch.id) end
                    if kind=="dose" then return NHDoses.withdraw(state,player,deliver,nil,source.safeSlot,nil,src) end
                    return NHTransfers.withdraw(state,player,index,src,deliver,src=="warehouse")
                end
            end
        end
        if src=="safe" then
            if not noNative then return nil,"No free destination slot." end
            local cands={}
            if isRigUsable then cands[#cands+1]="rig" end
            if NHBackpacks.capacity(state)>0 and not NHBackpacks.types[kind] then cands[#cands+1]="backpack" end
            local foundDest,foundSlot
            for _,d in ipairs(cands) do
                local sSlot=NHTransfers.storageSlot(state,d,row.item)
                if sSlot then foundDest,foundSlot=d,sSlot; break end
            end
            if not foundSlot then return nil,"No free destination slot." end
            dest,slot=foundDest,foundSlot
        elseif src=="rig" then
            local cands={}
            if NHBackpacks.capacity(state)>0 then cands[#cands+1]="backpack" end
            cands[#cands+1]="safe"
            local foundDest,foundSlot
            for _,d in ipairs(cands) do
                local sSlot=NHTransfers.storageSlot(state,d,row.item)
                if sSlot then foundDest,foundSlot=d,sSlot; break end
            end
            if not foundSlot then return nil,"No free destination slot." end
            dest,slot=foundDest,foundSlot
        elseif src=="backpack" then
            local cands={}
            if isRigUsable then cands[#cands+1]="rig" end
            cands[#cands+1]="safe"
            local foundDest,foundSlot
            for _,d in ipairs(cands) do
                local sSlot=pouch and NHStore.freeSlot(state,d,nil,kind) or NHTransfers.storageSlot(state,d,row.item)
                if sSlot then foundDest,foundSlot=d,sSlot; break end
            end
            if not foundSlot then return nil,"No free destination slot." end
            dest,preferred,slot=foundDest,nil,foundSlot
        elseif src=="warehouse" and (dest=="rig" or dest=="backpack") then
            local cands={}
            if dest=="rig" then cands[#cands+1]="rig" end
            if NHBackpacks.capacity(state)>0 and not NHBackpacks.types[kind] then cands[#cands+1]="backpack" end
            cands[#cands+1]="safe"
            local foundDest
            for _,d in ipairs(cands) do
                local check=pouch and NHStore.freeSlot(state,d,nil,kind) or NHTransfers.storageSlot(state,d,row.item)
                if check then foundDest=d; break end
            end
            if foundDest then dest=foundDest else dest="safe" end
        end
    end
    if pouch then
        slot=slot or NHStore.freeSlot(state,dest,nil,kind)
        if not slot then return nil,"No free destination slot." end
        local ok=dispatch(player,"move_pouch",{source=src,destination=dest,container=src,
            from=source.safeSlot,safeSlot=slot,pouchId=pouch.id})
        return ok,nil,dest,slot
    end
    return NHTransfers.moveStored(state,src,index,dest,src=="warehouse",preferred)
end

-- Only suppress transient button state while the panel owns input.
local function suppress_item_input(player)
    local c = EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
    if not c then return end
    for _, key in ipairs({"Fire", "Fire2", "Throw", "Kick"}) do
        ComponentSetValue2(c, "mButtonDown" .. key, false)
        ComponentSetValue2(c, "mButtonFrame" .. key, -1)
    end
end

function OnWorldInitialized()
    deependDayPending=deependDay~=nil
    tarotSight.reset(true)
    storm.preloadAudio()
    local newBagsOnly = "noita_hideout.floating_bags_from_start"
    local newCardsOnly = "noita_hideout.floating_cards_from_start"
    local newGunArt = "noita_hideout.support_art_from_start"
    if GameGetFrameNum() <= 1 and GlobalsGetValue(run_key, "") == "" then
        GlobalsSetValue(newBagsOnly, "1")
        GlobalsSetValue(newCardsOnly, "1")
        GlobalsSetValue(newGunArt, "1")
    end
    local oldBags, oldCards = GlobalsGetValue(newBagsOnly, "") ~= "1", GlobalsGetValue(newCardsOnly, "") ~= "1"
    migrateGroundItems = (oldBags or oldCards) and dofile(files .. "legacy_loot_bags.lua")(oldBags, oldCards) or nil
    migrateSupportGuns = GlobalsGetValue(newGunArt, "") ~= "1" and NHProducts.repairNearbySupportWeapons or nil
    NHEW.reset()
    NHEWDeposit.reset()
    if NHEW.enabled() then
        for _,key in ipairs({"status","issuer","local_peer","item_request","reinforce_mode","reinforce_targets","reinforce_request",
            "reinforce_sponsor_offer","reinforce_sponsor_reply","reinforce_redirect"}) do GlobalsSetValue("nh_ew."..key,"") end
    end
    wallet_allowed=nil
    waiting_since,waiting_notice,waiting_profile=nil,nil,nil
    travel.reset()
    fireSupport.reset()
    ammoRuntime.reset()
    katanaRuntime.reset(true)
    tacticalRuntime.reset()
    NHTacticalMobility.reset()
    NHQuickWheel.reset()
    NHMechRuntime.reset()
    NHCombatFeedback.resetHud()
    NHShieldFeedback.resetHud()
    NHShieldFeedback.restoreDamageFlash()
    NHConsumableFx.resetHud()
    NHSurgery.reset()
    right_use=nil
    inventory_aim.x,inventory_aim.y=1,0
    NHClock.reset()
    mountain_storage.reset()
    terminals.reset()
    NHFarm.resetClock()
    NHCompanions.resetProduction()
    NHHomeWandEdit.reset()
    NHRelics.reset()
    bank_synced=false
    next_room_check,pending_visits,blocked_production=0,{},nil
    state, run_id, home_x, home_y, player_id = nil, nil, nil, nil, nil
    opened, mouse_release, next_attempt, last_dose_frame = false, false, 0, -1
    case_open,popup = nil,nil
    collectible_fire_down=false
    quick_click.player=nil
    quick_click.handled=false
    last_pickup_press=nil
    legacy_migrated=false
    NHNative.resetInput()
    model_cache, status, last_error = nil, "", nil
    lang = NHNative.language()
end

function OnPlayerSpawned(player)
    if not NHEW.localBody(player) then return end
    katanaRuntime.reset(true)
    tacticalRuntime.reset(player)
    NHTacticalMobility.reset(player)
    NHCombatFeedback.resetHud()
    NHShieldFeedback.resetHud()
    NHConsumableFx.resetHud()
    NHInjectors.cleanupStale(player)
    tarotSight.sync(player)
    NHSurgery.reset(player)
    player_id = player
    set_home(player, true)
    local x,y=EntityGetTransform(player)
    NHHomeWandEdit.update(player,near_home(x,y,home_x,home_y))
    if attach() and active_run() then
        NHClock.observe(state,GameGetFrameNum())
        local frame=GameGetFrameNum()
        NHCompanions.observeProduction(state,NHFarm.observe(state,frame),frame,player)
        NHPerks.update(state,player,not NHPerks.enabled)
        NHRelics.update(state,player)
        shieldRuntime.sync(state,player)
        rescue.arm(state,player)
        tarotRuntime.refreshLifeIcons(player)
    end
end

function OnPausedChanged(is_paused,is_inventory_pause)
    -- The pause menu can start a fresh world before the next regular checkpoint.
    if not is_paused or is_inventory_pause then return end
    if player_id then
        tacticalRuntime.suspendForPause(state,player_id)
        if NHMechRuntime and NHMechRuntime.suspendForPause then
            NHMechRuntime.suspendForPause(player_id,state,active_run() and commit_edit or nil)
        end
    end
    if not active_run() then return end
    local frame=GameGetFrameNum()
    if productionBlocked(frame) then return end
    local now=NHFarm.observe(state,frame)
    if now<=state.farm.time and not NHFarm.due(state,now) and not NHAffinity.changed(state) and not NHStore.mastery.changed(state) and not tacticalRuntime.isDirty() then return end
    local draft=active_draft()
    if not draft then return end
    local _,produced,cards=NHFarm.sync(draft,now)
    if save(draft,not produced,true) and cards and #cards>0 then feedback(NHCompanions.rewardText(cards,lang,state)) end
end

local function local_body_with_tag(tag)
    for _,id in ipairs(EntityGetWithTag(tag) or {}) do
        if NHEW.localBody(id) then return id end
    end
end
local function current_player()
    if player_id and EntityGetIsAlive(player_id) and EntityHasTag(player_id,"player_unit") and NHEW.localBody(player_id) then return player_id end
    local previous=player_id
    player_id=local_body_with_tag("player_unit")
    if player_id~=previous then
        if player_id then tarotSight.sync(player_id) else tarotSight.reset() end
    end
    return player_id
end

function OnWorldPreUpdate()
    local stormRound=storm.update(state and state.gearLink~=nil)
    if stormRound then travel.scheduleRepair(stormRound) end
    local player = current_player()
    remoteTerminal.update()
    if player and GameGetFrameNum()%60==0 then
        if migrateGroundItems then migrateGroundItems() end
        if migrateSupportGuns and GameGetFrameNum()%180==0 then migrateSupportGuns(player) end
        NHNative.refreshLinkArt()
        NHStormProducts.refreshLegacyItems(player)
        NHVitalPickups.patchLiveEntities(player)
        NHKatanas.refreshLoadedCards()
        for _,kind in ipairs(NHFirearms.weaponOrder) do
            for _,id in ipairs(EntityGetWithTag("noita_hideout_"..kind) or {}) do
                NHFirearms.ensureBuiltInAction(id,kind)
                if kind=="battle_staff" then NHFirearms.repairStaff(id,player)
                else NHFirearms.repairGunSprite(id,kind) end
            end
        end
    end
    if player then
        set_home(player,false)
        terminals.home(player,home_x,home_y)
        if active_run() then rescue.arm(state,player) end
    elseif active_run() then
        local body=local_body_with_tag("polymorphed_player")
        if body then
            if ammoRuntime.guardMimic(body) then NHRewind.polymorph(body,state)
            else rescue.polymorph(state,body) end
        end
    end
    -- Covers existing worlds and enemies with independent entity templates.
    if player and GameGetFrameNum()%15==0 then
        for _,enemy in ipairs(EntityGetWithTag("enemy") or {}) do
            if not EntityGetFirstComponentIncludingDisabled(enemy,"LuaComponent","nh_bag_drop") then
                EntityAddComponent2(enemy,"LuaComponent",{_tags="nh_bag_drop",script_death=deathScript,execute_every_n_frame=-1})
            end
        end
    end
    local inventory_open=GameIsInventoryOpen()
    NHHomeWandEdit.update(player,player and (not state or active_run()) and near_hideout(player))
    local menu=inventory_open or opened
    -- Read the native Fire binding before a menu can suppress it. A held
    -- trigger must be released before it can activate a collectible again.
    local controls=player and EntityGetFirstComponentIncludingDisabled(player,"ControlsComponent")
    local boundFire=controls and ComponentGetValue2(controls,"mButtonDownFire")==true or false
    local collectiblePress=boundFire and not collectible_fire_down
    collectible_fire_down=boundFire
    if not opened and not inventory_open and mouse_release and not InputIsMouseButtonDown(1) and not InputIsMouseButtonDown(2) then
        mouse_release = controls and (ComponentGetValue2(controls, "mButtonDownFire") or ComponentGetValue2(controls, "mButtonDownFire2"))
    end
    local supportInput=fireSupport.input(active_run() and state,player,menu or mouse_release)
    local wheelActive,wheelClicked=NHQuickWheel.preUpdate(active_run() and state or nil,player,menu or mouse_release or supportInput)
    if wheelClicked then mouse_release=true end
    local mechActive=NHMechRuntime.preUpdate(active_run() and state or nil,player,menu or mouse_release or supportInput or wheelActive,commit_edit)
    local mechPiloting=NHMechRuntime.isPiloting(player)
    if mechPiloting and tacticalRuntime.isActive() then
        tacticalRuntime.exitMode(state,player)
        if NHMechRuntime.enforceCockpitLock then NHMechRuntime.enforceCockpitLock(player) end
    end
    local tacticalActive=not mechPiloting and tacticalRuntime.capturePreUpdate(active_run() and state or nil,player,menu or mouse_release or supportInput or wheelActive or mechActive) or false
    local tacticalCaptured=tacticalActive and tacticalRuntime.capturedInput() or nil
    local tacticalNotice=tacticalRuntime.popNotice()
    if tacticalNotice=="no_weapons" then
        feedback(tr("尚未在装备栏挂载模组武器（按 Tab 打开装备栏装配）。","No tactical weapon equipped (open Tab to equip)."))
    end
    local katanaInput=katanaRuntime.capture(player,menu or mouse_release or supportInput or wheelActive or mechActive or not active_run(),tacticalCaptured)
    if player and not menu and not wheelActive and not mechActive and active_run() then pickup_press(player,false) end
    local pressed=InputIsMouseButtonDown(1)
    quick_click.handled=false
    if not pressed or player~=quick_click.player then quick_click.player=nil end
    if player and inventory_open and case_open and active_run() and pressed and not left_down and NHUI.shiftDown() then
        local source=NHUI.quickTarget()
        if source then
            quick_click.player=player
            quick_click.handled=true
            local transfer=source.key=="native" and quick_deposit or quick_stored
            local ok,err,dest,slot=transfer(player,source,(near_hideout(player)))
            if ok then
                status=""
                if dest and err~="Item deposit queued." then NHUI.showTransfer(dest,source.kind,slot) end
            elseif err then transfer_error(err) end
        end
    end
    ammoRuntime.bind(player and active_run() and state or nil)
    if quick_click.player and controls then
        for _,action in ipairs({"Fire","LeftClick"}) do
            ComponentSetValue2(controls,"mButtonDown"..action,false)
            ComponentSetValue2(controls,"mButtonFrame"..action,-1)
        end
    end
    if tacticalActive then
        local tHeld=tacticalRuntime.activeWeapon(player)
        local tFireDown=tacticalCaptured and tacticalCaptured.fireDown
        local tFirePressed=tacticalCaptured and tacticalCaptured.firePressed
        local tTrigger=tHeld and EntityHasTag(tHeld,"nh_support_weapon") and not menu and not mouse_release and not supportInput and not wheelActive and not katanaInput and tHeld or nil
        fire_request=NHGuns.trigger(tFireDown and tTrigger or nil,tFirePressed and tTrigger~=nil,GameGetFrameNum())
    else
        local trigger=(pressed or collectiblePress) and player and not menu and not mouse_release and not supportInput and not wheelActive and not mechActive
            and not katanaInput and NHNative.held(player) or nil
        fire_request=NHGuns.trigger(pressed and trigger or nil,pressed and not left_down,GameGetFrameNum())
        if trigger and EntityHasTag(trigger,"nh_red_relic") then fire_request=collectiblePress and trigger or nil end
    end
    left_down=pressed
    right_use=NHNative.prepareRightUse(player,menu,menu and NHUI.useTarget() or nil)
    if (katanaInput or tacticalActive or wheelActive or mechActive) and not menu then right_use=nil end
    if supportInput then right_use=nil end
    if wheelActive and player then suppress_item_input(player) end
    if type(right_use)=="number" then right_use=NHNative.heldUseSlot(player,right_use) end
    if controls and not menu then
        local x,y=ComponentGetValue2(controls,"mAimingVectorNormalized")
        if type(x)=="number" and type(y)=="number" and x*x+y*y>0.000001 then
            local length=math.sqrt(x*x+y*y)
            inventory_aim.x,inventory_aim.y=x/length,y/length
        end
    end
    if not opened and not mouse_release then return end
    if GameIsInventoryOpen() then return end
    if not player then
        opened, case_open, mouse_release = false, nil, false
        return
    end
    if not opened and not InputIsMouseButtonDown(1) and not InputIsMouseButtonDown(2) then
        mouse_release = controls and (ComponentGetValue2(controls, "mButtonDownFire") or ComponentGetValue2(controls, "mButtonDownFire2"))
    end
    if opened or mouse_release then suppress_item_input(player) end
end

function OnWorldPostUpdate()
    if deependDayPending and deependDay.update() then deependDayPending=false end
    local player = current_player()
    if not player then
        katanaRuntime.reset()
        tacticalRuntime.exitMode(state,nil)
        NHTacticalMobility.reset()
    NHQuickWheel.reset()
    NHMechRuntime.reset()
    end
    fireSupport.finishInput()
    local inventory_open=GameIsInventoryOpen()
    local inv_shown=inventory_open or opened or case_open
    local storm_yield=inv_shown and (player and near_hideout(player) and "home" or "field") or nil
    local stormBox=storm.draw(player,lang,inv_shown,storm_yield)
    NHHomeWandEdit.update(player,player and (not state or active_run()) and near_hideout(player))
    local gun=fire_request
    fire_request=nil
    local used=right_use
    right_use=nil
    surgery_feedback(NHSurgery.update(player))
    if player then set_home(player, false) end
    local traveler=player or local_body_with_tag("polymorphed_player")
    -- A saved spectator has no playable body. Its profile still has to bind
    -- to this EW peer before the host can authorize a reinforcement.
    if not run_id and not traveler and not (NHEW.enabled() and GameHasFlagRun("ew_flag_notplayer_active")) then return end
    if not attach() or not active_run() then return end
    local frame = GameGetFrameNum()
    NHRewind.update(state,player,commit_edit)
    if not active_run() then return end
    if state.ewDepositPending and NHEW.enabled() then
        local event,reason=NHEWDeposit.update(state,player,NHEWDeposit.canAccess)
        if event then
            model_cache=nil
            if event=="stored" then feedback(tr("物品已入库。","Item deposited."))
            elseif event=="cancelled" then feedback(tr("入库申请已撤销。","Deposit cancelled."))
            elseif reason then report(reason) end
        end
    end
    if state.ewReinforcePending and frame%10==0 then
        NHEWReinforce.settle()
        if not state then return end
    end
    if frame%10==0 and NHEW.enabled() and (state.ewReinforceSponsors or GlobalsGetValue("nh_ew.reinforce_sponsor_offer","")~="") then
        NHEWReinforce.updateSponsor()
        if not state then return end
    end
    if frame%60==0 then
        turretRuntime.upgradeEmplacements()
        turretRuntime.upgradeWorkshopDecoys()
    end
    if player and frame%60==0 then tarotRuntime.refreshLifeIcons(player) end
    local mimicFrames
    if not player then
        NHRelics.update(state,nil)
        local active,frames=ammoRuntime.guardMimic(traveler)
        if active then mimicFrames=frames; NHRewind.polymorph(traveler,state)
        else rescue.polymorph(state,traveler) end
    end
    if not traveler then
        NHCompanions.observeProduction(state,nil,frame,nil)
        NHClock.suspend(); NHFarm.suspendClock(); opened,case_open=false,nil
        return
    end
    local wallet_now=NHEW.walletAllowed()
    if wallet_now~=wallet_allowed then
        wallet_allowed,bank_synced,model_cache=wallet_now,false,nil
    end
    if player and wallet_now and not bank_synced then
        local reason
        bank_synced,reason=NHBank.reconcile(state,player)
        if bank_synced then model_cache=nil else report(reason) end
    end
    if player then
        rescue.arm(state,player)
        local source,kept,lost,crateId=rescue.settle(state,player,home_x,home_y,commit_edit,travel.rescue)
        if not state then return end
        if source then
            tacticalRuntime.reset(player)
            shieldRuntime.sync(state,player)
            local who=source=="policy" and tr("保险","Insurance") or tr(NHCompanions.species[source].zh,NHCompanions.species[source].en)
            local msg=tr("救援，正在转送母舰。保留 %d 金，遗落 %d 金。"," rescue en route to the mothership. Kept %d gold, lost %d.")
            local crateNote=crateId and tr(" 装备与背包已封入原地遗落战备箱。"," Gear and backpack packed into a lost loadout crate.") or ""
            GamePrint(who..msg:format(kept,lost)..crateNote)
            rescue.arm(state,player)
        end
        travel.update(player,home_x,home_y,inventory_open or opened)
    end
    local farm_time=NHFarm.observe(state,frame)
    NHCompanions.observeProduction(state,farm_time,frame,player)
    if not update_workshop(traveler,frame,farm_time) then return end
    if not player then
        opened,case_open=false,nil
        if mimicFrames and mimicFrames>0 then NHUI.draw({mimicFrames=mimicFrames,lang=lang}) end
        return
    end
    deliverGift(player,lang,active_draft,save)
    if not state then return end
    local mechPiloting=NHMechRuntime.isPiloting(player)
    if not inventory_open and not opened and not mechPiloting then pickup_press(player,true) end
    if not legacy_migrated or frame%60==0 then
        legacy_migrated=true
        local migrated=tacticalRuntime.migrateLegacyCarried(state,player)
        if migrated>0 then
            model_cache=nil
            local _,keyName=tacticalRuntime.toggleKeyCode()
            feedback(tr(("已将 %d 件随身模组武器迁入战术武器槽/模组物品栏，按 %s 切入战术模式使用。"):format(migrated,keyName),
                ("Migrated %d mod weapon(s) to tactical slots/storage. Press %s for Tactical Mode."):format(migrated,keyName)))
        end
    end
    if not mechPiloting then tacticalRuntime.syncHeld(state,player,inventory_open or opened) end
    local tacticalCaptured=not mechPiloting and tacticalRuntime.isActive() and tacticalRuntime.capturedInput() or nil
    local mobilityView=NHTacticalMobility.update(player,{
        tacticalActive=not mechPiloting and tacticalRuntime.isActive(),
        blocked=inventory_open or opened or mechPiloting,
        fireDown=tacticalCaptured and tacticalCaptured.fireDown,
        rightDown=tacticalCaptured and tacticalCaptured.rightDown,
    })
    local katanaView,katanaUpdated
    local weaponEnabled=not inventory_open and not opened and not mechPiloting
    local function updateKatana(ctx)
        katanaUpdated=true
        katanaView=katanaRuntime.update(state,player,commit_edit,weaponEnabled,ctx)
    end
    local ammoKey=tonumber(ModSettingGet("noita_hideout.ammo_key")) or 5
    if ammoKey==21 then ammoKey=5 end
    local ammoView,castMimic=ammoRuntime.update(state,player,commit_edit,{enabled=weaponEnabled,canMimic=shieldRuntime.canMimic,updateKatana=updateKatana,
        onSpend=NHStore.mastery.earn,
        fireDown=tacticalCaptured and tacticalCaptured.fireDown,
        firePressed=tacticalCaptured and tacticalCaptured.firePressed,
        rightDown=tacticalCaptured and tacticalCaptured.rightDown,
        rightPressed=tacticalCaptured and tacticalCaptured.rightPressed,
        pressed=InputIsKeyJustDown(ammoKey),down=InputIsKeyDown and InputIsKeyDown(ammoKey),reload=InputIsKeyJustDown(21),keyName=string.char(65+ammoKey-4)})
    if not state then return end
    if not katanaUpdated then updateKatana() end
    if not state then return end
    pickup.finishPickups(state,player)
    fireSupport.update(state,player,commit_edit,report)
    if not active_run() then return end
    if not inventory_open and not opened and not mechPiloting then
        if tacticalRuntime.isActive() then
            local tacticalHeld=tacticalRuntime.activeWeapon(player)
            if tacticalHeld then
                if gun and gun==tacticalHeld then NHProducts.fireHeld(player,tacticalHeld)
                elseif EntityHasTag(tacticalHeld,"nh_support_weapon") then NHProducts.poseSupportGun(player,tacticalHeld) end
            end
        else
            local held=NHNative.held(player)
            if gun and gun==held and EntityHasTag(held,"nh_red_relic") then
                relic_feedback(NHRedRelics.activate(state,player,held))
            elseif gun and gun==held then NHProducts.fireHeld(player)
            else NHProducts.poseSupportGun(player,held) end
        end
    end
    local _,supportDepleted=tacticalRuntime.syncLiveToState(state,player)
    if supportDepleted then
        commit_edit(function(draft)
            tacticalRuntime.snapshot(draft,player)
            return true
        end)
        tacticalRuntime.syncHeld(state,player,inventory_open or opened)
    end
    local restored
    if used and (used.container=="held" or used.container=="native") then
        restored=NHNative.recoverUseSlot(player,used,place_in_slot)
    end
    if frame % 60 == 0 then
        local ok, err = NHTransfers.reconcile(state, player)
        if ok then ok, err = NHDoses.reconcile(state, player) end
        if ok then NHPerks.update(state,player,not NHPerks.enabled) end
        if not ok then invalidate(); report(err); return end
    end
    local was_open,was_case_open = opened,case_open
    if popup and not popup_accessible(player) then
        popup=nil
        if not case_open then close_panel() end
    end
    if inventory_open then
        opened,case_open=true,true
        -- A held right click can reach us just as the engine opens the inventory.
        if used and used.container=="held" and used.owner==player and (NHNative.held(player)==used.entity or restored)
            and NHEquipment.links[NHTransfers.item_kind(used.entity)] then use_carried(player,used.entity,used) end
    elseif case_open then
        close_panel()
    elseif popup then
        if InputIsKeyJustDown(41) then close_panel() end
    elseif used and used.container=="held" and used.owner==player then
        if NHNative.held(player)==used.entity then use_carried(player,used.entity)
        elseif restored then use_carried(player,used.entity,used) end
    end
    if not inventory_open and not opened and not mechPiloting then
        local wheelTrig=NHQuickWheel.popTrigger()
        if wheelTrig then use_inventory(player,wheelTrig) end
    end
    if not active_run() then return end
    local nearby,at_station,landmark_name,remote_linked=near_hideout(player)
    if nearby and NHMaterials.hasField(state) and last_auto_deposit_rev~=state.revision then
        last_auto_deposit_rev=state.revision
        local deposited
        local ok=commit_edit(function(draft)
            deposited=NHMaterials.depositFieldToHideout(draft)
            if not deposited then return false end
            return true
        end)
        if ok and deposited then
            last_auto_deposit_rev=nil
            local parts={}
            for _,entry in ipairs(deposited) do
                local def=NHMaterials.types[entry.key]
                parts[#parts+1]=(def and tr(def.zh,def.en) or entry.key).." +"..tostring(entry.amount)
            end
            feedback(tr("已自动存入材料：","Auto-deposited materials: ")..table.concat(parts,tr("、",", ")))
        end
    elseif not nearby then
        last_auto_deposit_rev=nil
    end
    local curStormCycle=NHMaterials.currentStormCycle()
    if state.marketSurge and state.marketSurge.cycle~=curStormCycle and last_surge_reset_cycle~=curStormCycle then
        last_surge_reset_cycle=curStormCycle
        feedback(tr("周期风暴结束，材料市场稀缺溢价已重置。","Cycle storm ended - material market surge reset."))
    end
    -- Discoveries made outside the hideout can unlock vanilla spells without changing its inventory.
    if case_open and (not was_case_open or (nearby and model_cache and not model_cache.near)) then model_cache=nil end
    local model = opened and inventory_view(case_open and nearby) or {}
    model.backpackValue = NHStore.backpackRiskValue(state)
    model.backpackSlots = {
        used = NHBackpacks.usedCount(state),
        capacity = NHBackpacks.capacity(state),
        equipped = state.gearBackpack ~= nil,
    }
    model.stormInset = stormBox and stormBox.bottomInset or 0
    model.stormBox = stormBox
    model.storageHealth = opened and NHStore.health() or nil
    model.fireSupport=not opened and fireSupport.view(state,player) or nil
    model.travel=(case_open or not opened) and travel.view() or nil
    model.ammo=ammoView
    model.reticlePlayer=not opened and not inventory_open and player or nil
    model.katana=katanaView
    model.tactical=tacticalRuntime.view(state,player,ammoView,katanaView,mobilityView)
    local fbActive = (model.tactical and model.tactical.active) or (model.fireSupport and model.fireSupport.active)
    NHCombatFeedback.watchNearby(player, GameGetFrameNum(), fbActive)
    model.combatFeedback = NHCombatFeedback.poll(GameGetFrameNum())
    model.shield=shieldRuntime.sync(state,player)
    model.shieldFeedback=NHShieldFeedback.poll(GameGetFrameNum())
    model.consumablePulse=NHConsumableFx.poll(GameGetFrameNum())
    model.perceptionCompass=not opened and not inventory_open and NHLootContainers.nearbyUnsearched(state,player,420) or nil
    model.fission=fissionZone.updatePlayer(player)
    model.rescue=rescue.view(state,player)
    model.deployment=not opened and (turretRuntime.heldPreview(player) or remoteTerminal.heldPreview(player,nearby)) or nil
    if case_open then
        model.gear={shield=state.gearShield and stored_view(state.gearShield),charger=state.gearCharger and stored_view(state.gearCharger),
            rig=state.gearRig and stored_view(state.gearRig),ammo=state.gearAmmo and stored_view(state.gearAmmo),
            link=state.gearLink and stored_view(state.gearLink),backpack=state.gearBackpack and stored_view(state.gearBackpack),
            weaponPrimary=state.weaponPrimary and stored_view(state.weaponPrimary),
            weaponMulti=state.weaponMulti and stored_view(state.weaponMulti),
            weaponSupport=state.weaponSupport and stored_view(state.weaponSupport)}
        if model.gear.shield and model.shield then model.gear.shield.charge=model.shield.charge end
    else model.gear=nil end
    local nearCrateInfo,crateCompass=NHDeathDrop.observe(state,player)
    if nearCrateInfo then
        if opened then
            local crate=nearCrateInfo.crate
            local entries={}
            for _,field in ipairs(NHDeathDrop.droppableGearFields) do
                local row=crate.gear and crate.gear[field]
                if row then
                    local v=stored_view(row)
                    v.entryType,v.entryKey="gear",field
                    entries[#entries+1]=v
                end
            end
            for _,p in pairs(state.pouches or {}) do
                if p.location=="crate" and p.crateId==crate.id then
                    local d=NHEquipment.get("pouch",p.tier)
                    entries[#entries+1]={id=p.id,kind="pouch",name=tr(d.zh,d.en).." #"..p.id,
                        icon=d.icon,doses=p.doses,capacity=d.capacity,entryType="pouch",entryKey=p.id}
                end
            end
            for _,row in ipairs(crate.items or {}) do
                local v=stored_view(row)
                v.entryType,v.entryKey="item",row.id
                entries[#entries+1]=v
            end
            if crate.materials then
                for _,matKey in ipairs(NHMaterials.order) do
                    local qty=crate.materials[matKey]
                    if qty and qty>0 then
                        local def=NHMaterials.types[matKey]
                        entries[#entries+1]={kind="field_material",name=tr(def.zh,def.en),icon=def.icon,
                            count=qty,matKey=matKey,isMeta=def.isMeta,entryType="material",entryKey=matKey}
                    end
                end
            end
            model.nearCrate={id=crate.id,entries=entries,count=#entries}
        else
            model.nearCrate={id=nearCrateInfo.crate.id}
        end
    else
        model.nearCrate=nil
    end
    local nearLootInfo=NHLootContainers.observe(state,player)
    if nearLootInfo then
        local cdef=NHLootContainers.types[nearLootInfo.kind]
        local lootTitleZh,lootTitleEn,lootAccent=NHLootContainers.displayMeta(nearLootInfo.kind,nearLootInfo.faction)
        if opened and case_open then
            if not (state.lootContainers and state.lootContainers[nearLootInfo.cid]) then
                commit_edit(function(draft)
                    NHLootContainers.ensureRecord(draft,nearLootInfo)
                    return true
                end)
            end
            local rec=state.lootContainers and state.lootContainers[nearLootInfo.cid]
            local readySlot,scanInfo=NHLootContainers.tickScan(rec,nearLootInfo.cid,player)
            if readySlot then
                local revRes
                local ok=commit_edit(function(draft)
                    shieldRuntime.snapshot(draft,player)
                    local success,res=NHLootContainers.commitReveal(draft,nearLootInfo,readySlot)
                    if not success then return false end
                    revRes=res
                    return true
                end)
                if ok and revRes then
                    rec=state.lootContainers and state.lootContainers[nearLootInfo.cid]
                    local px,py=EntityGetTransform(player)
                    if revRes.kind=="material" then
                        local mdef=NHMaterials.types[revRes.matKey]
                        local mName=mdef and tr(mdef.shortZh,mdef.shortEn) or revRes.matKey
                        if revRes.accepted>0 then
                            NHLootContainers.addFlash(nearLootInfo.cid,readySlot,"+"..mName..revRes.accepted,revRes.overflow>0)
                            if GamePlaySound then GamePlaySound("data/audio/Desktop/event_cues.bank","event_cues/pick_item_generic/create",px,py) end
                        else
                            NHLootContainers.addFlash(nearLootInfo.cid,readySlot,tr("材料满","Full"),true)
                        end
                    elseif revRes.kind=="loose_ammo" then
                        local vi=NHLootContainers.supplyVariantInfo("loose_ammo",revRes.variant)
                        if revRes.accepted>0 then
                            NHLootContainers.addFlash(nearLootInfo.cid,readySlot,"+"..tostring(revRes.accepted)..tr(vi.flashZh,vi.flashEn),revRes.overflow>0)
                            if GamePlaySound then GamePlaySound("data/audio/Desktop/animals.bank","animals/shotgun_cock",px,py) end
                        else
                            NHLootContainers.addFlash(nearLootInfo.cid,readySlot,revRes.hasRig and tr("弹挂满","Full") or tr("无弹挂","No rig"),true)
                        end
                    elseif revRes.kind=="used_battery" then
                        local vi=NHLootContainers.supplyVariantInfo("used_battery",revRes.variant)
                        if revRes.accepted>0 then
                            model.shield=shieldRuntime.sync(state,player)
                            if revRes.shield then
                                NHShieldFeedback.emit(player,revRes.shield.full and "full_charge" or (revRes.shield.crossedCell and "cell_full" or "recharge_start"),revRes.shield)
                            end
                            NHLootContainers.addFlash(nearLootInfo.cid,readySlot,string.format("+%.1f%s",revRes.accepted/(NHShields.cell or 60000),tr(vi.flashZh,vi.flashEn)),revRes.overflow>0)
                        else
                            NHLootContainers.addFlash(nearLootInfo.cid,readySlot,revRes.hasShield and tr("护盾满","Full") or tr("无护盾","No shld"),true)
                        end
                    elseif GamePlaySound then
                        GamePlaySound("data/audio/Desktop/event_cues.bank",
                            (revRes.rarity or 1)>=4 and "event_cues/chest/create" or "event_cues/pick_item_generic/create",px,py)
                    end
                    if revRes.emptied then
                        NHLootContainers.syncEntityVisual(nearLootInfo.entity,rec,nearLootInfo.isShip,true)
                    end
                end
            end
            if rec then
                local slotViews={}
                local revealedCount,remainingCount=0,0
                for si,sl in ipairs(rec.slots) do
                    if sl.revealed then revealedCount=revealedCount+1 end
                    if not sl.taken then remainingCount=remainingCount+1 end
                    local rdef=NHIndustrialGoods.rarities[sl.rarity or 1]
                    local sv={
                        slotIndex=si,
                        type=sl.type,
                        revealed=sl.revealed,
                        taken=sl.taken,
                        rarity=sl.rarity or 1,
                        rarityColor=rdef and rdef.color or {0.8,0.8,0.8},
                    }
                    if sl.type=="material" then
                        local md=NHMaterials.types[sl.matKey]
                        sv.matKey=sl.matKey
                        sv.name=md and tr(md.zh,md.en) or sl.matKey
                        sv.short=md and tr(md.shortZh,md.shortEn) or sl.matKey
                        sv.icon=md and md.icon
                        sv.amount=sl.amount
                        sv.remaining=sl.remaining
                        sv.capFull=sl.revealed and not sl.taken and sl.remaining>0
                    elseif sl.type=="loose_ammo" then
                        local vi=NHLootContainers.supplyVariantInfo("loose_ammo",sl.variant)
                        local m1=NHMaterials.types[vi.scrap[1] or "mat_metal"]
                        local m2=NHMaterials.types[vi.scrap[2] or "mat_bioactive"]
                        sv.name=tr(vi.zh,vi.en)
                        sv.icon=vi.icon
                        sv.scrapHint=(m1 and tr(m1.zh,m1.en) or "")..tr("与"," and ")..(m2 and tr(m2.zh,m2.en) or "")
                        sv.amount=sl.amount
                        sv.remaining=sl.remaining
                        sv.capFull=sl.revealed and not sl.taken and sl.remaining>0
                    elseif sl.type=="used_battery" then
                        local vi=NHLootContainers.supplyVariantInfo("used_battery",sl.variant)
                        local m1=NHMaterials.types[vi.scrap[1] or "mat_ceramic"]
                        local m2=NHMaterials.types[vi.scrap[2] or "mat_metal"]
                        sv.name=tr(vi.zh,vi.en)
                        sv.icon=vi.icon
                        sv.scrapHint=(m1 and tr(m1.zh,m1.en) or "")..tr("与"," and ")..(m2 and tr(m2.zh,m2.en) or "")
                        sv.amount=sl.amount
                        sv.remaining=sl.remaining
                        sv.cellsText=string.format("%.2f",(sl.remaining or 0)/(NHShields.cell or 60000))
                        sv.capFull=sl.revealed and not sl.taken and sl.remaining>0
                    else
                        sv.view=stored_view({id=si,item=sl.item})
                    end
                    slotViews[si]=sv
                end
                model.nearLoot={
                    cid=nearLootInfo.cid,
                    kind=nearLootInfo.kind,
                    faction=nearLootInfo.faction,
                    name=tr(lootTitleZh,lootTitleEn),
                    accent=lootAccent,
                    cols=cdef.cols,
                    rows=cdef.rows,
                    slots=slotViews,
                    revealedCount=revealedCount,
                    remainingCount=remainingCount,
                    nearbyCount=nearLootInfo.nearbyCount or 1,
                    scan=scanInfo,
                }
            end
        else
            NHLootContainers.resetScan()
            model.nearLoot={cid=nearLootInfo.cid,name=tr(lootTitleZh,lootTitleEn),nearbyCount=nearLootInfo.nearbyCount or 1}
        end
    else
        NHLootContainers.resetScan()
        model.nearLoot=nil
    end
    model.crateCompass=not opened and #crateCompass>0 and crateCompass or nil
    if opened and nearby then
        model.bankGold=state.bankGold
        model.walletGold,model.walletInfinite=NHBank.wallet(player)
        model.ewWalletPaused=not wallet_now
        if not bank_synced then model.walletGold=nil end
        model.farm=NHFarm.view(state,lang,farm_time)
        model.masteryOverview=NHStore.mastery.overview and NHStore.mastery.overview(state,lang) or nil
        model.restock=NHHideoutRestock.quote(state,player,(at_station or remote_linked) and NHHideoutRestock.FIELD_SURCHARGE or 1.0)
    end
    if opened and state.order then
        model.order_remaining=math.ceil((state.order.required-NHClock.observe(state,frame))/60)
    end
    if opened and (case_open or popup) then model.native_slots=native_slots(player) end
    model.rightUse=used and used.container~="held" and used or nil
    model.popup = popup ~= nil
    model.gunId,model.rigPopup=nil,nil
    model.walletId,model.pouchId,model.cells,model.pouchName=nil,nil,nil,nil
    model.walletCapacity,model.pouchCapacity,model.chainId=nil,nil,nil
    if popup and popup.kind=="rig" then
        model.rigPopup=true
        model.pouchCapacity=NHRigPockets.capacity(state)
        model.pouchName=tr("弹挂快捷栏","Quick pockets")
        model.cells=model.rig_loot or {}
    elseif popup and popup.kind=="firearm" then
        local gun=NHFirearms.stored(state,popup)
        local a,b=NHFirearms.mods.parse(gun.configured)
        model.gunId,model.pouchCapacity,model.cells=popup.id,2,{a,b}
        model.pouchName=tr("枪械配件","Gun attachments")
    elseif popup and popup.kind=="relic_chain" then
        local chain=NHRelics.chain(state,popup)
        model.chainId,model.pouchName=chain.id,tr("遗物链","Relic chain")
        model.pouchCapacity,model.cells=NHRelics.capacity(state),{}
        for cell,row in pairs(chain.item.cells) do model.cells[cell]=stored_view(row) end
    elseif popup and popup.kind=="card_wallet" then
        local wallet=NHCardWallets.get(state,player,popup)
        local d=NHEquipment.get("card_wallet",wallet.item.tier)
        model.walletId,model.pouchName=popup.id,tr(d.zh,d.en).." #"..popup.id
        model.cells=wallet.item.cells or {}
        model.walletCapacity=d.capacity
    elseif popup then
        local pouch=state.pouches[popup.id]
        local d=NHEquipment.get("pouch",pouch.tier)
        model.pouchId,model.pouchName=popup.id,tr(d.zh,d.en).." #"..popup.id
        model.cells,model.pouchCapacity=pouch.cells,d.capacity
    end
    model.mode = case_open and "case" or (popup and "container" or "closed")
    model.ewDeposit=state.ewDepositPending and NHEWDeposit.view(state) or nil
    model.open, model.near, model.lang, model.status = opened, nearby, lang, status
    model.at_station=at_station
    model.landmarkName=not opened and landmark_name or nil
    model.remote_linked=remote_linked
    model.terminals=remoteTerminal.view()
    model.turretStatus=not opened and not model.fireSupport and turretRuntime.status(player) or nil
    model.quickWheel=not opened and not inventory_open and NHQuickWheel.view(state,stored_view,lang) or nil
    if NHMechRuntime and NHMechRuntime.postSync then NHMechRuntime.postSync(player) end
    model.mechHud=not opened and not inventory_open and NHMechRuntime.view(state,player) or nil
    model.surgery=NHSurgery.view()

    if case_open and NHPerks.enabled then NHPerks.view(state,player,model) end
    model.debug = opened and ModSettingGet("noita_hideout.developer_tools") == true
    model.quickHandled = quick_click.handled or quick_click.player ~= nil
    quick_click.handled = false
    NHUI.draw(model, function(action, index)
        -- Ignore transfers on the frame that opens the panel.
        if was_open and opened and (not case_open or was_case_open) then dispatch(player, action, index) end
    end)
    if state then NHRelics.update(state,player) end
    if state and castMimic then
        NHStore.mastery.earn(ammoView.kind,castMimic(shieldRuntime,state))
    end
end

OnWorldPreUpdate=terminalAccess.duringUpdate(OnWorldPreUpdate)
OnWorldPostUpdate=terminalAccess.duringUpdate(OnWorldPostUpdate)

function OnPlayerDied()
    tarotSight.reset()
    fireSupport.reset()
    ammoRuntime.reset()
    tacticalRuntime.reset(player_id)
    NHTacticalMobility.reset(player_id)
    NHQuickWheel.reset()
    NHMechRuntime.reset()
    NHShieldFeedback.restoreDamageFlash()
    NHInjectors.cleanupStale(player_id)
    NHConsumableFx.resetHud()
    NHRelics.update(state,nil)
    NHSurgery.reset()
    NHHomeWandEdit.update(nil,false)
    popup=nil
    opened, case_open = false, nil
    -- EW can revive this same player. A death callback alone cannot close
    -- the expedition or discard their carried injector pouch.
    if NHEW.enabled() then return end
    if GlobalsGetValue(run_key, "") == "" then return end
    next_attempt = 0
    if not attach() or not active_run() then return end
    local elapsed=NHClock.observe(state,GameGetFrameNum())
    local farm_time=NHFarm.observe(state,GameGetFrameNum())
    local order_id=state.order and state.order.id or false
    commit_edit(function(draft)
        NHStore.advanceProduction(draft,{run=run_id,orderId=order_id,progress=elapsed,checkpoint=next(pending_visits)})
        NHFarm.sync(draft,farm_time)
        return NHStore.endRun(draft,run_id)
    end)
end
