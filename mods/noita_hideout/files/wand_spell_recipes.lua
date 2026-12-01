-- Native draw and modifier cards. Prices are per card, in its primary essence.
local spells={}
local function add(spellType,id,zh,en,family,value,options)
    local spell=options or {}
    spell.spellType,spell.id,spell.zh,spell.en=spellType,id,zh,en
    spell.family,spell.value="essence_"..family,value
    spells[#spells+1]=spell
end
local function draw(...) add("draw_many",...) end
local function modifier(...) add("modifier",...) end

-- Directional and scatter formations cost less than comparable forward volleys.
draw("BURST_2","二重法术","Double spell","enhancement",70)
draw("BURST_3","三重法术","Triple spell","enhancement",110)
draw("BURST_4","四重法术","Quadruple spell","enhancement",170)
draw("BURST_8","八倍法术","Octuple spell","enhancement",310,{unlock="card_unlocked_musicbox"})
draw("BURST_X","无尽法术","Myriad Spell","enhancement",430,{unlock="card_unlocked_musicbox",uses=30})
draw("SCATTER_2","二重散射法术","Double scatter spell","enhancement",60)
draw("SCATTER_3","三重散射法术","Triple scatter spell","enhancement",90)
draw("SCATTER_4","四重散射法术","Quadruple scatter spell","enhancement",130)
draw("I_SHAPE","阵型 - 背后","Formation - behind your back","enhancement",60)
draw("Y_SHAPE","阵型 - 分叉","Formation - bifurcated","enhancement",65)
draw("T_SHAPE","阵型 - 上下","Formation - above and below","enhancement",85)
draw("W_SHAPE","阵型 - 三叉","Formation - trifurcated","enhancement",95)
draw("CIRCLE_SHAPE","阵型 - 六边形","Formation - hexagon","enhancement",160)
draw("PENTAGRAM_SHAPE","阵型 - 五边形","Formation - pentagon","enhancement",140)

modifier("SPREAD_REDUCE","降低散射","Reduce spread","enhancement",85)
modifier("HEAVY_SPREAD","沉重散射","Heavy spread","enhancement",75)
modifier("LIFETIME","延长存在时间","Increase lifetime","enhancement",155)
modifier("LIFETIME_DOWN","缩减存在时间","Reduce lifetime","enhancement",120)
modifier("GRAVITY","重力","Gravity","force",105)
modifier("GRAVITY_ANTI","反重力","Anti-gravity","force",105)
modifier("PINGPONG_PATH","乒乓回弹","Ping-pong path","force",160)
modifier("HORIZONTAL_ARC","水平路径","Horizontal path","force",120)
modifier("ORBIT_SHOT","盘旋魔弹","Orbiting Arc","force",115)
modifier("SPIRALING_SHOT","螺旋魔弹","Spiral Arc","force",110)
modifier("BOUNCE","弹跳","Bounce","force",115)
modifier("REMOVE_BOUNCE","移除弹跳","Remove Bounce","force",90)
modifier("HOMING","追踪","Homing","enhancement",210)
modifier("HOMING_SHORT","短距离追踪","Short-range Homing","enhancement",130)
modifier("HOMING_ROTATE","转向敌人","Rotate towards foes","enhancement",140)
modifier("AUTOAIM","自动瞄准","Auto-Aim","enhancement",105)
modifier("DAMAGE","伤害增强","Damage Plus","bolt",150)
modifier("DAMAGE_RANDOM","随机伤害","Random damage","bolt",120,{unlock="card_unlocked_pyramid"})
modifier("CRITICAL_HIT","暴击增强","Critical Plus","bolt",100)
modifier("HEAVY_SHOT","沉重一击","Heavy Shot","bolt",225)
modifier("LIGHT_SHOT","轻巧魔弹","Light shot","force",125)
modifier("KNOCKBACK","击退","Knockback","force",105)
modifier("RECOIL","后座力","Recoil","force",100)
modifier("RECOIL_DAMPER","后座阻尼器","Recoil Damper","force",100)
modifier("SPEED","加速","Speed Up","force",110)
modifier("ACCELERATING_SHOT","加速魔弹","Accelerating shot","force",140)
modifier("DECELERATING_SHOT","减速魔弹","Decelerating shot","force",125)
modifier("EXPLOSIVE_PROJECTILE","易爆的投射物","Explosive projectile","high_energy",200)
modifier("ELECTRIC_CHARGE","电荷放射","Electric charge","lightning",150)
modifier("FREEZE","冰冻放射","Freeze charge","frost",150)
modifier("BOUNCE_SPARK","泡泡弹跳","Bubbly bounce","bolt",125)
modifier("FIREBALL_RAY","火球发射器","Fireball thrower","fire",240,{uses=16})
modifier("ARC_ELECTRIC","电弧","Electric Arc","lightning",140)
modifier("ARC_FIRE","火焰弧","Fire Arc","fire",110)
modifier("WATER_TRAIL","清水轨迹","Water trail","creation",60,{inputs={{name="water",amount=50}}})
modifier("FIRE_TRAIL","火焰轨迹","Fire trail","fire",90)

return spells
