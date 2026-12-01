-- 在 cards.lua 中添加一项即可接入施法、翻译、工坊和拆解。id 同时用于仓储存档，发布后保留。
-- 例如 {id="NH_ICE_DART", zh="冰针", en="Ice Dart", descZh="射出冰针。", descEn="Fires an ice dart.",
--       family="essence_bolt", value=80, extraEssences={fusion=20}, mana=30, castDelay=8,
--       vanillaRefs={card="LIGHT_BULLET / LIGHT_BULLET_TRIGGER", projectile="LIGHT_BULLET",
--                    trail="沿用 bolt_base.xml，参考 HEAVY_BULLET 的双层粒子轨迹", hit="ICEBALL 的冻结效果"}}
-- 每种法术实现前都要查阅同类原版动作和实体。施法节奏与法力、弹道与碰撞、尾迹粒子与灯光、
-- 命中及消散时的画面、声音与范围都要逐项对照。在 vanillaRefs 中记录具体 action ID 或实体路径，
-- 说明采用了哪部分、为自定义效果改了什么；卡面、弹体、尾迹、命中四项均须填写。
-- 对没有独立弹体的法术也应说明做法，例如修正卡可写「参照 DAMAGE，沿用下一发的弹体／尾迹／命中特效」。
-- 同目录 ice_dart_icon.png 是物品栏卡面：以原版同类卡面为底换色，参照原版触发法术的版式叠加效果角标。
-- 枪械 action.sprite 仅指卡面。ice_dart.xml 定义弹速和命中效果，直射弹沿用 bolt_base.xml。
-- 飞行外观默认只用粒子和灯光。仅当法术设计明确指定飞行精灵时才添加，并给该弹体 XML 标记 nh_explicit_flight_sprite。
-- 其他施法动作可指定 spellType 并用 cast(spell) 调用原生施法函数。
-- 同一卡齐射数枚相同弹体时，设置 projectileCount 即可同时更新施法和原版卡面弹数。

--[[
直射弹的双层粒子光效（HEAVY_BULLET，data/entities/projectiles/deck/bullet_heavy.xml）
新弹体可以直接继承 bolt_base.xml。下面取自聚合弹，在新弹体的 <Entity> 内使用：

    <Base file="mods/noita_hideout/files/experimental/bolt_base.xml">
        <LightComponent r="255" g="148" b="9" />
        <ParticleEmitterComponent emitted_material_name="spark_yellow" color="ffff7203" />
        <ParticleEmitterComponent emitted_material_name="spark_yellow" color="ffffb40a" />
    </Base>

两层均使用发光材质和 render_ultrabright，每帧沿运动路径投放纯外观粒子。XML 色码为 AARRGGBB。
在 <Base> 内按顺序覆盖：第一项是尾迹 nh_bolt_trail，第二项是弹头 nh_bolt_head。
只调弹头时，第一项留一个空的 <ParticleEmitterComponent />；写在 <Base> 外会另加一层。

尾迹每 1 像素布点，保留 0.10–0.14 秒并逐渐淡出。弹头每 0.45 像素布点，在中心附近散开约 1 像素，
保持全亮，0.025–0.04 秒后消失。LightComponent 的半径 12 用于照亮周围地形。
后续若想让弹头更突出，可在新弹体中保留弹头的高饱和亮色与 custom_alpha="1"，
只把第一项尾迹的 custom_alpha 从模板的 0.95 略微下调，再按实际弹速观察头尾的明暗差。

狙击弹的实物参考是 data/entities/projectiles/sniperbullet.xml。速度提高时，在 sniper_base.xml
把尾迹寿命缩到 0.035–0.050 秒、弹头缩到 0.012–0.018 秒，使高速弹仍有清晰的亮头和短尾。
声音也取自这枚原版弹体。projectiles.bank 中的点火根路径是 projectiles/bullet_sniper_enemy，
飞掠事件是 projectiles/sniper_bullet_passby，设 set_speed_parameter="1" 传入弹速。
]]

--[[
火箭与导弹的美术参考

卡面取自 data/ui_gfx/gun_actions/。狙击弹用 LANCE 枪尖，火箭群用 BUCKSHOT 的三弹头，
追踪导弹用 MISSILE 的金属弹身。保留原图轮廓，按 LIGHT_BULLET_TRIGGER 的版式在 16×16
卡面左上叠加家族角标。裂解角标向外分开，聚合角标向内汇合。

要找弹身，沿原版实体的 SpriteComponent.image_file 找图集。原版 ROCKET（魔法飞弹）使用
fireball_small.xml。下列金属弹体的动画 XML 和同名 PNG 都在 data/projectiles_gfx/。
  火箭群    导弹螃蟹的发射物 data/entities/projectiles/rocket_tiny.xml 使用 rocket_tiny.xml。
            每帧 12×6，3 帧，每帧 0.09 秒，锚点 (4.5, 3)。
  追踪导弹  MISSILE 的 data/entities/projectiles/deck/rocket_player.xml 继承 rocket_tank.xml，
            使用 rocket.xml。每帧 13×9，3 帧，每帧 0.10 秒，锚点 (3, 4.5)。原图为 38×9，
            换色时保留 pos_y="1" 和 shrink_by_one_pixel="1"，使末帧与前两帧对齐。

整张图集只替换尾翼与弹身色带的红漆 #CF3333 / #D85D5D，保留透明像素和金属灰 #878787 / #A7A7A7。
弹体朝右绘制，rocket_base.xml 用 velocity_sets_rotation="1" 随速度转向。on_collision_die="1"
和 on_death_gfx_leave_sprite="0" 使弹体撞墙即消失。尾喷复用 fission_exhaust.xml 或 fusion_exhaust.xml 作为弹体根节点的
第二个 <Base>。两层纯外观粒子都用局部 offset.x="-2" 贴住喷口。实机左右向对照中，若把
发射器挂在跟随弹体的子实体上，位置采样会落后一帧，在高速飞行时形成肉眼可见的空档。

点火、飞行与落点的声音

下列事件都在 data/audio/Desktop/projectiles.bank，两个 explosions/ 事件也属于这个音效库。
                       点火 event_root                  飞行 event_name                命中事件
  火箭群               player_projectiles/bullet_rocket  projectiles/rocket_passby       explosions/magic_rocket_small
  追踪导弹             player_projectiles/rocket         projectiles/magic_big_passby    explosions/magic_rocket_mid

点火声挂在实际生成的弹体 AudioComponent 上。event_root 填表中的根路径，引擎在发射时播放
其 /create 事件。两行分别取自原版 ROCKET 和 MISSILE，三发齐射可沿用原生事件的同帧限流。
飞行声使用一个 auto_play="1" 的 AudioLoopComponent，随弹体移动和结束。rocket_base.xml
沿用原版机械火箭的推进循环。missile_base.xml 在 <Base> 内覆盖这个组件的 event_name，
使用原版 data/entities/projectiles/orb_pink_big_explosive.xml 的远距飞掠声。表中两个飞行事件均按距离衰减。
固定听者实测，在约 200–280 游戏像素处，后者比机械火箭循环高约 4–7 dB。调音时兼听近处点火和远处飞行。

原版 data/entities/projectiles/deck/rocket.xml 和 rocket_tier_2.xml 的 config_explosion 分别给出小、中型命中事件。
本模组在 area_impact.lua 中用 GamePlaySound(bank, event, x, y) 从落点播放一次，再遍历溅射目标。
area_contact.lua 处理实体直击，area_surface.lua 处理墙面，并排除已结算的直击和空中到期。
落点色彩用 GameCreateCosmeticParticle，其 Lua 色码按 AABBGGRR 打包。普通爆炸伤害保持为零。聚合标记真正引爆时，
由 fusion_blast.xml 单独播放 explosions/nuke。验证时分别试射单发、三发齐射、击敌、撞墙和空中到期。
]]
local files = "mods/noita_hideout/files/experimental/"
local framework = {cards = dofile(files .. "cards.lua")}
local seen = {}

local function positiveInteger(n)
    return type(n) == "number" and n > 0 and n < math.huge and n == math.floor(n)
end

for _, spell in ipairs(framework.cards) do
    local id = spell.id
    assert(type(id) == "string" and id:match("^NH_[A-Z0-9_]+$"), "Expected an NH_ spell id")
    assert(not seen[id], "Duplicate spell: " .. id)
    seen[id] = true
    for _, key in ipairs({"zh", "en", "descZh", "descEn", "family"}) do
        assert(type(spell[key]) == "string" and spell[key] ~= "", id .. " missing " .. key)
    end
    for _, stage in ipairs({"card", "projectile", "trail", "hit"}) do
        local ref = spell.vanillaRefs and spell.vanillaRefs[stage]
        assert(type(ref) == "string" and ref:match("%S"), id .. " missing vanillaRefs." .. stage)
    end
    assert(positiveInteger(spell.value), id .. " needs a positive extraction amount")
    for family, amount in pairs(spell.extraEssences or {}) do
        assert(positiveInteger(amount) and "essence_" .. family ~= spell.family, id .. " invalid cost: " .. family)
    end
    assert(spell.uses == nil or positiveInteger(spell.uses), id .. " invalid max uses")
    assert(spell.projectileCount == nil or positiveInteger(spell.projectileCount), id .. " invalid projectile count")
    assert(spell.cast == nil or type(spell.cast) == "function", id .. " invalid cast function")

    local stem = id:sub(4):lower()
    spell.spellType = spell.spellType or "projectile"
    if spell.spellType == "projectile" or spell.spellType == "static_projectile" then
        spell.projectile = spell.projectile or files .. stem .. ".xml"
    else
        assert(type(spell.cast) == "function", id .. " needs a cast function")
    end
    spell.icon = spell.icon or files .. stem .. "_icon.png"
    spell.nativeName = "$action_" .. id:lower()
    spell.nativeDescription = "$actiondesc_" .. id:lower()
    spell.price = spell.price or 180
    spell.mana = spell.mana or 45
    spell.castDelay = spell.castDelay or 12
    spell.experimental = true
    spell.designGroup = "experimental"
    spell.noteZh = spell.descZh .. (spell.detailZh or "")
    spell.noteEn = spell.descEn .. (spell.detailEn and " " .. spell.detailEn or "")
end

function framework.gunAction(spell)
    local types = {projectile=ACTION_TYPE_PROJECTILE, static_projectile=ACTION_TYPE_STATIC_PROJECTILE,
        modifier=ACTION_TYPE_MODIFIER, draw_many=ACTION_TYPE_DRAW_MANY, material=ACTION_TYPE_MATERIAL,
        other=ACTION_TYPE_OTHER, utility=ACTION_TYPE_UTILITY, passive=ACTION_TYPE_PASSIVE}
    return {
        id=spell.id, name=spell.nativeName, description=spell.nativeDescription, sprite=spell.icon,
        type=assert(types[spell.spellType], spell.id .. " unknown gun action type: " .. spell.spellType),
        related_projectiles=spell.projectile and {spell.projectile, spell.projectileCount}, max_uses=spell.uses,
        spawn_level="0", spawn_probability="0", price=spell.price, mana=spell.mana,
        action=function(...)
            if spell.cast then
                spell.cast(spell, ...)
            else
                for _ = 1, spell.projectileCount or 1 do add_projectile(spell.projectile) end
            end
            c.fire_rate_wait = c.fire_rate_wait + spell.castDelay
        end,
    }
end

return framework
