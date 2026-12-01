-- New vanilla recipes, grouped by effect. The primary amount is both a cost and
-- the single ordinary essence recovered per card. All extra costs are spent.
local spells={}
local group

local function add(spellType,id,zh,en,family,value,extraEssences,options)
    local spell=options or {}
    spell.spellType,spell.id,spell.zh,spell.en=spellType,id,zh,en
    spell.family,spell.value="essence_"..family,value
    spell.extraEssences,spell.designGroup=extraEssences,group
    spells[#spells+1]=spell
end

group="rules"

-- Mana and timing
add("modifier","MANA_REDUCE","额外法力","Add mana","enhancement",80,{negentropy=30},{sprite="mana"})
add("modifier","RECHARGE","缩减充能时间","Reduce recharge time","enhancement",85,{negentropy=25})
add("modifier","SLOW_BUT_STEADY","缓慢但坚定","Slow But Steady","enhancement",70,{negentropy=20},{unlock="card_unlocked_maths"})
add("modifier","NOLLA","零时","Nolla","enhancement",150,{negentropy=100},{unlock="card_unlocked_pyramid"})
add("utility","RESET","魔杖刷新","Wand Refresh","enhancement",220,{negentropy=160},{unlock="card_unlocked_mestari"})
add("static_projectile","DELAYED_SPELL","延迟施法","Delayed spellcast","enhancement",85,{negentropy=35})

-- Greek letters
add("other","ALPHA","初始","Alpha","enhancement",150,{negentropy=110},{unlock="card_unlocked_duplicate"})
add("other","GAMMA","伽马校正","Gamma","enhancement",150,{negentropy=110},{unlock="card_unlocked_duplicate"})
add("other","TAU","陶","Tau","enhancement",195,{negentropy=160},{unlock="card_unlocked_duplicate"})
add("other","OMEGA","终结","Omega","enhancement",240,{negentropy=240},{unlock="card_unlocked_duplicate"})
add("other","MU","谬","Mu","enhancement",185,{negentropy=150},{unlock="card_unlocked_duplicate"})
add("other","PHI","斐","Phi","enhancement",200,{negentropy=175},{unlock="card_unlocked_duplicate"})
add("other","SIGMA","西格玛","Sigma","enhancement",190,{negentropy=155},{unlock="card_unlocked_duplicate"})
add("other","ZETA","泽塔","Zeta","enhancement",175,{negentropy=145},{unlock="card_unlocked_duplicate"})

-- Copies, divides and Larpa
add("other","DUPLICATE","法术复制","Spell duplication","enhancement",190,{negentropy=100},{unlock="card_unlocked_mestari"})
add("other","DIVIDE_2","一分为二","Divide by 2","enhancement",115,{negentropy=50},{unlock="card_unlocked_musicbox"})
add("other","DIVIDE_3","一分为三","Divide by 3","enhancement",155,{negentropy=85},{unlock="card_unlocked_musicbox"})
add("other","DIVIDE_4","一分为四","Divide by 4","enhancement",200,{negentropy=120},{unlock="card_unlocked_musicbox"})
add("other","DIVIDE_10","一分为十","Divide by 10","enhancement",300,{negentropy=270},{uses=5,unlock="card_unlocked_divide"})
add("modifier","QUANTUM_SPLIT","量子分割","Quantum Split","enhancement",130,{negentropy=85})
add("modifier","BOUNCE_LARPA","拉帕弹跳","Larpa Bounce","enhancement",165,{negentropy=100})
add("modifier","ORBIT_LARPA","环绕拉帕","Orbit Larpa","enhancement",225,{negentropy=140,gravity=35},{unlock="card_unlocked_dragon"})
add("modifier","LARPA_CHAOS","混沌拉帕","Chaos larpa","enhancement",180,{negentropy=110})
add("modifier","LARPA_DOWNWARDS","下方向拉帕","Downwards larpa","enhancement",165,{negentropy=85})
add("modifier","LARPA_UPWARDS","上方向拉帕","Upwards larpa","enhancement",165,{negentropy=85})
add("modifier","LARPA_CHAOS_2","复制轨迹","Copy trail","enhancement",260,{negentropy=185},{unlock="card_unlocked_alchemy"})
add("modifier","LARPA_DEATH","拉帕爆炸","Larpa Explosion","enhancement",200,{negentropy=125},{uses=30})

-- Triggers and conditions
add("other","ADD_TRIGGER","追加触发","Add trigger","enhancement",195,{negentropy=125},{sprite="trigger",unlock="card_unlocked_mestari"})
add("other","ADD_TIMER","追加计时","Add timer","enhancement",185,{negentropy=120},{sprite="timer",unlock="card_unlocked_mestari"})
add("other","ADD_DEATH_TRIGGER","追加失效触发","Add expiration trigger","enhancement",205,{negentropy=135},{sprite="death_trigger",unlock="card_unlocked_mestari"})
add("other","IF_ENEMY","要求 - 敌人数量","Requirement - Enemies","enhancement",75,{negentropy=20},{unlock="card_unlocked_maths"})
add("other","IF_PROJECTILE","要求 - 投射物法术数量","Requirement - Projectile Spells","enhancement",75,{negentropy=20},{unlock="card_unlocked_maths"})
add("other","IF_HP","要求 - 生命值低下","Requirement - Low Health","enhancement",75,{negentropy=20},{unlock="card_unlocked_maths"})
add("other","IF_HALF","要求 - 每次","Requirement - Every Other","enhancement",65,{negentropy=15},{unlock="card_unlocked_maths"})
add("other","IF_END","要求 - 终点","Requirement - Endpoint","enhancement",60,{negentropy=10},{unlock="card_unlocked_maths"})
add("other","IF_ELSE","要求 - 否则","Requirement - Otherwise","enhancement",60,{negentropy=10},{unlock="card_unlocked_maths"})

-- Random draws and effects
add("projectile","RANDOM_PROJECTILE","随机投射物法术","Random projectile spell","bolt",95,{negentropy=35},{unlock="card_unlocked_pyramid"})
add("static_projectile","RANDOM_STATIC_PROJECTILE","随机静态投射物法术","Random static projectile spell","high_energy",105,{negentropy=40},{unlock="card_unlocked_pyramid"})
add("modifier","RANDOM_MODIFIER","随机修正法术","Random modifier spell","enhancement",105,{negentropy=40},{unlock="card_unlocked_pyramid"})
add("other","RANDOM_SPELL","随机法术","Random spell","enhancement",150,{negentropy=80},{unlock="card_unlocked_pyramid"})
add("other","DRAW_RANDOM","复制随机法术","Copy random spell","enhancement",115,{negentropy=55},{unlock="card_unlocked_pyramid"})
add("other","DRAW_RANDOM_X3","三次复制随机法术","Copy random spell thrice","enhancement",195,{negentropy=115},{unlock="card_unlocked_pyramid"})
add("other","DRAW_3_RANDOM","复制三个随机法术","Copy three random spells","enhancement",210,{negentropy=130},{unlock="card_unlocked_pyramid"})
add("modifier","RANDOM_EXPLOSION","混沌魔法","Chaos magic","high_energy",190,{negentropy=140},{uses=30})

-- Holy spells
add("projectile","LANCE_HOLY","圣枪","Holy Lance","cutting",180,{negentropy=75},{name="holy"})

group="matter"

-- Basic materials
add("material","SOILBALL","一把泥土","Chunk of soil","creation",40,{fusion=8,fission=8},{sprite="soil"})
add("material","MATERIAL_WATER","水","Water","creation",40,{fusion=10,fission=10},{inputs={{name="water",amount=25}}})
add("material","MATERIAL_OIL","油","Oil","creation",50,{fusion=12,fission=10},{inputs={{name="oil",amount=25}}})
add("material","MATERIAL_BLOOD","血液","Blood","creation",65,{fusion=15,fission=12},{uses=250,inputs={{name="blood",amount=25}}})
add("material","MATERIAL_ACID","酸液","Acid","creation",100,{fusion=25,fission=20},{inputs={{name="acid",amount=25}}})
add("material","MATERIAL_CEMENT","水泥","Cement","creation",75,{fusion=18,fission=15},{unlock="card_unlocked_material_cement"})

-- Material circles and seas
add("material","CIRCLE_FIRE","烈火之环","Circle of fire","creation",110,{fusion=45,fission=30},{uses=15})
add("material","CIRCLE_ACID","酸液之环","Circle of acid","creation",145,{fusion=65,fission=45},{uses=4})
add("material","CIRCLE_OIL","油液之环","Circle of oil","creation",90,{fusion=35,fission=25},{uses=15})
add("material","CIRCLE_WATER","清水之环","Circle of water","creation",80,{fusion=30,fission=20},{uses=15})
add("material","SEA_LAVA","岩浆之海","Sea of lava","creation",230,{fusion=140,fission=80},{uses=3,unlock="card_unlocked_sea_lava"})
add("material","SEA_ALCOHOL","酒精之海","Sea of alcohol","creation",155,{fusion=95,fission=50},{uses=3})
add("material","SEA_OIL","油脂之海","Sea of oil","creation",145,{fusion=90,fission=45},{uses=3})
add("material","SEA_WATER","水之海","Sea of water","creation",125,{fusion=80,fission=40},{uses=3})
add("material","SEA_SWAMP","召唤沼泽","Summon Swamp","creation",170,{fusion=100,fission=55},{uses=3,requiresDiscovery=true})
add("material","SEA_ACID","酸液之海","Sea of acid","creation",210,{fusion=125,fission=75},{uses=3})
add("material","SEA_ACID_GAS","可燃气体之海","Sea of flammable gas","creation",190,{fusion=115,fission=65},{uses=3})
add("material","SEA_MIMIC","拟态之海","Sea of Mimicium","creation",260,{fusion=160,fission=90},{uses=2,unlock="card_unlocked_sea_mimic"})

-- Touch spells
add("material","TOUCH_GOLD","黄金之触","Touch of Gold","polymorph",260,{fusion=100,fission=160},{uses=1})
add("material","TOUCH_WATER","清水之触","Touch of Water","polymorph",160,{fusion=50,fission=90},{uses=5})
add("material","TOUCH_OIL","油脂之触","Touch of Oil","polymorph",165,{fusion=50,fission=95},{uses=5})
add("material","TOUCH_ALCOHOL","烈酒之触","Touch of Spirits","polymorph",170,{fusion=55,fission=100},{uses=5})
add("material","TOUCH_PISS","黄金之触？","Touch of Gold?","polymorph",145,{fusion=45,fission=80},{uses=4,unlock="card_unlocked_piss"})
add("material","TOUCH_GRASS","草之触","Touch of Grass","polymorph",165,{fusion=55,fission=95},{uses=4,unlock="card_unlocked_touch_grass"})
add("material","TOUCH_BLOOD","鲜血之触","Touch of Blood","polymorph",175,{fusion=60,fission=105},{uses=3})
add("material","TOUCH_SMOKE","烟雾之触","Touch of Smoke","polymorph",165,{fusion=50,fission=95},{uses=5})

-- Material transmutations
add("modifier","WATER_TO_POISON","化水为毒","Water to poison","polymorph",90,{fusion=30,fission=40})
add("modifier","BLOOD_TO_ACID","溶血为酸","Blood to acid","polymorph",115,{fusion=35,fission=55})
add("modifier","LAVA_TO_BLOOD","熔岩化血","Lava to blood","polymorph",110,{fusion=35,fission=50})
add("modifier","LIQUID_TO_EXPLOSION","液体引爆","Liquid Detonation","high_energy",150,{fusion=45,fission=75})
add("modifier","TOXIC_TO_ACID","毒性淤泥酸液化","Toxic sludge to acid","polymorph",105,{fusion=35,fission=50})
add("modifier","STATIC_TO_SAND","化地为砂","Ground to sand","polymorph",130,{fusion=35,fission=70},{uses=8})
add("modifier","TRANSMUTATION","混乱转化","Chaotic transmutation","polymorph",155,{fusion=50,fission=80,negentropy=25},{uses=8})

-- Material trails and arcs
add("modifier","ACID_TRAIL","酸液轨迹","Acid trail","acid",95,{fusion=10,fission=8},{inputs={{name="acid",amount=35}}})
add("modifier","POISON_TRAIL","毒素轨迹","Poison trail","toxin",90,{fusion=8,fission=6},{inputs={{name="poison",amount=35}}})
add("modifier","OIL_TRAIL","油液轨迹","Oil trail","creation",65,{fusion=6,fission=4},{inputs={{name="oil",amount=35}}})
add("modifier","GUNPOWDER_TRAIL","火药轨迹","Gunpowder trail","creation",80,{fusion=8,fission=6},{inputs={{name="gunpowder",amount=35}}})
add("modifier","ARC_GUNPOWDER","火药弧","Gunpowder Arc","creation",95,{fusion=10,fission=8},{inputs={{name="gunpowder",amount=25}}})
add("modifier","ARC_POISON","毒液弧","Poison Arc","toxin",105,{fusion=10,fission=8},{inputs={{name="poison",amount=25}}})

group="utility"

-- Structures and sight
add("utility","TEMPORARY_WALL","召唤墙壁","Summon Wall","force",80,{enhancement=30},{uses=20})
add("utility","TEMPORARY_PLATFORM","召唤平台","Summon Platform","creation",60,{enhancement=20},{uses=20})
add("utility","X_RAY","全知之眼","All-seeing eye","enhancement",120,{negentropy=30},{uses=10})

-- Cast location
add("utility","LONG_DISTANCE_CAST","远距离施放","Long-distance cast","displacement",95,{gravity=35})
add("utility","TELEPORT_CAST","传送施放","Teleporting cast","displacement",130,{gravity=55})
add("utility","SUPER_TELEPORT_CAST","传送施放","Warp cast","displacement",175,{gravity=90,negentropy=40})
add("utility","CASTER_CAST","随心法术","Inner spell","displacement",105,{gravity=45})
add("modifier","HOMING_AREA","投射物区域传送","Projectile Area Teleport","displacement",170,{gravity=75})
add("other","SUMMON_PORTAL","召唤传送门","Summon portal","displacement",220,{gravity=125,negentropy=65},{uses=7,requiresDiscovery=true})

-- Projectile copy formations
add("utility","I_SHOT","复制法术","Iplicate Spell","enhancement",100,{negentropy=45},{uses=30})
add("utility","Y_SHOT","分叉法术","Yplicate Spell","enhancement",110,{negentropy=50},{uses=30})
add("utility","T_SHOT","上下法术","Tiplicate Spell","enhancement",140,{negentropy=65},{uses=25})
add("utility","W_SHOT","三岔法术","Wuplicate Spell","enhancement",150,{negentropy=70},{uses=20})
add("utility","QUAD_SHOT","四重法术","Quplicate Spell","enhancement",175,{negentropy=90},{uses=20})
add("utility","PENTA_SHOT","五角法术","Peplicate Spell","enhancement",205,{negentropy=110,gravity=20},{uses=20})
add("utility","HEXA_SHOT","六角法术","Heplicate Spell","enhancement",230,{negentropy=140,gravity=30},{uses=20})

-- Sacrifice and power conversion
add("utility","BLOOD_MAGIC","血液魔法","Blood magic","enhancement",130,{negentropy=65},{inputs={{name="blood",amount=30}}})
add("utility","MONEY_MAGIC","黄金变力量","Gold to Power","enhancement",150,{negentropy=70},{sprite="golden_punch"})
add("utility","BLOOD_TO_POWER","血液变力量","Blood to Power","enhancement",170,{negentropy=85},{sprite="blood_punch",inputs={{name="blood",amount=30}}})
add("modifier","DAMAGE_FOREVER","法力转伤害","Mana To Damage","enhancement",145,{negentropy=65},{uses=20})
add("modifier","SPELLS_TO_POWER","法术变力量","Spells to Power","enhancement",200,{negentropy=115})
add("modifier","ESSENCE_TO_POWER","精华变力量","Essence to Power","enhancement",210,{negentropy=130},{name="enemies_to_power"})

-- Projectile transformations
add("utility","ALL_NUKES","核弹置换术","Spells to nukes","enhancement",225,{negentropy=135,fission=160},{uses=2,unlock="card_unlocked_alchemy"})
add("utility","ALL_DISCS","巨型锯刃置换术","Spells to giga sawblades","enhancement",150,{negentropy=85,cutting=90},{unlock="card_unlocked_alchemy"})
add("utility","ALL_ROCKETS","魔法飞弹置换术","Spells to magic missiles","enhancement",155,{negentropy=85,high_energy=80},{uses=10,unlock="card_unlocked_alchemy"})
add("utility","ALL_DEATHCROSSES","死亡十字置换术","Spells to death crosses","enhancement",175,{negentropy=105,high_energy=115},{uses=15,unlock="card_unlocked_alchemy"})
add("utility","ALL_BLACKHOLES","黑洞置换术","Spells to black holes","enhancement",220,{negentropy=130,gravity=150},{uses=10,unlock="card_unlocked_alchemy"})
add("utility","ALL_ACID","酸液置换术","Spells to acid","enhancement",155,{negentropy=90,acid=80},{unlock="card_unlocked_alchemy"})

group="combat"

-- Paths and homing
add("modifier","SINEWAVE","蛇行","Slithering path","force",80)
add("modifier","CHAOTIC_ARC","混乱之路","Chaotic path","force",80)
add("modifier","AVOIDING_ARC","规避弧度","Avoiding arc","force",95)
add("modifier","FLOATING_ARC","悬浮弧度","Floating arc","force",85)
add("modifier","FLY_DOWNWARDS","向下飞行","Fly downwards","force",75)
add("modifier","FLY_UPWARDS","向上飞行","Fly upwards","force",75)
add("modifier","LINE_ARC","线性弧","Linear arc","force",95)
add("modifier","PHASING_ARC","相位弧度","Phasing Arc","displacement",135)
add("modifier","TRUE_ORBIT","真实环绕","True Orbit","force",120,{gravity=30})
add("modifier","ANTI_HOMING","反追踪","Anti Homing","force",90)
add("modifier","HOMING_WAND","魔杖追踪","Wand Homing","enhancement",145,nil,{unlock="card_unlocked_homing_wand"})
add("modifier","HOMING_SHOOTER","回旋镖","Boomerang","force",110)
add("modifier","HOMING_ACCELERATING","加速追踪","Accelerative Homing","enhancement",170)
add("modifier","HOMING_CURSOR","瞄准弧度","Aiming Arc","enhancement",155)
add("modifier","GRAVITY_FIELD_ENEMY","专属重力领域","Personal gravity field","force",155,{gravity=45},{uses=20})

-- Piercing and terrain
add("modifier","PIERCING_SHOT","穿刺魔弹","Piercing shot","bolt",195,{enhancement=85})
add("modifier","CLIPPING_SHOT","穿凿魔弹","Drilling shot","cutting",130,{enhancement=50})
add("modifier","MATTER_EATER","物质吞噬者","Matter eater","cutting",180,{enhancement=65,fission=75},{uses=10})
add("modifier","CRUMBLING_EARTH_PROJECTILE","地震魔弹","Earthquake shot","cutting",160,{enhancement=50,fission=50},{uses=15})

-- Impact, explosions and chains
add("projectile","FUNKY_SPELL","???","???","bolt",125,nil,{nativeName="???",sprite="machinegun_bullet",unlock="card_unlocked_funky"})
add("static_projectile","BOMB_DETONATOR","炸药引爆器","Explosive Detonator","high_energy",85,nil,{sprite="pipe_bomb_detonator"})
add("modifier","EXPLOSION_REMOVE","移除爆炸","Remove Explosion","force",85)
add("modifier","EXPLOSION_TINY","聚爆","Concentrated Explosion","high_energy",100)
add("modifier","BLOODLUST","嗜血","Bloodlust","bolt",185,nil,{inputs={{name="blood",amount=20}}})
add("modifier","AREA_DAMAGE","伤害领域","Damage field","force",160)
add("modifier","ZERO_DAMAGE","归零魔弹","Null shot","bolt",95)
add("modifier","CLUSTERMOD","霰爆弹","Clusterbolt","bolt",140,nil,{sprite="clusterbomb"})
add("modifier","ROCKET_DOWNWARDS","下方向集束魔弹","Downwards bolt bundle","high_energy",130)
add("modifier","ROCKET_OCTAGON","八角形集束魔弹","Octagonal bolt bundle","high_energy",185)
add("modifier","FIZZLE","闪灭","Fizzle","bolt",65,{negentropy=5})
add("modifier","CHAIN_SHOT","连锁法术","Chain Spell","bolt",175)
add("modifier","UNSTABLE_GUNPOWDER","爆竹","Firecrackers","high_energy",95,nil,{inputs={{name="gunpowder",amount=25}}})

-- Status, critical hits and curses
add("projectile","CURSED_ORB","诅咒之球","Cursed sphere","toxin",125)
add("modifier","HITFX_BURNING_CRITICAL_HIT","燃烧时暴击","Critical on burning","fire",110,{enhancement=35},{sprite="burning_critical"})
add("modifier","HITFX_CRITICAL_WATER","潮湿（浸水）敌人暴击","Critical on wet (water) enemies","bolt",95,{enhancement=30},{sprite="critical_water"})
add("modifier","HITFX_CRITICAL_OIL","油污敌人暴击","Critical on oiled enemies","bolt",95,{enhancement=30},{sprite="critical_oil"})
add("modifier","HITFX_CRITICAL_BLOOD","染血敌人暴击","Critical on bloody enemies","bolt",95,{enhancement=30},{sprite="critical_blood"})
add("modifier","HITFX_TOXIC_CHARM","迷惑性毒性淤泥","Charm on toxic sludge","toxin",115,{enhancement=35},{sprite="charm_on_toxic"})
add("modifier","HITFX_EXPLOSION_SLIME","粘液敌人爆炸","Explosion on slimy enemies","high_energy",125,{enhancement=35},{sprite="explode_on_slime"})
add("modifier","HITFX_EXPLOSION_SLIME_GIGA","粘液敌人巨型爆炸","Giant explosion on slimy enemies","high_energy",215,{enhancement=70},{sprite="explode_on_slime_giga",uses=20})
add("modifier","HITFX_EXPLOSION_ALCOHOL","醉酒敌人爆炸","Explosion on drunk enemies","high_energy",135,{enhancement=40},{sprite="explode_on_alcohol"})
add("modifier","HITFX_EXPLOSION_ALCOHOL_GIGA","醉酒敌人巨型爆炸","Giant explosion on drunk enemies","high_energy",225,{enhancement=75},{sprite="explode_on_alcohol_giga",uses=20})
add("modifier","HITFX_PETRIFY","石化","Petrify","polymorph",165,{enhancement=60},{name="petrify",sprite="petrify"})
add("modifier","CURSE","猛毒诅咒","Venomous Curse","toxin",155,{enhancement=50})
add("modifier","CURSE_WITHER_PROJECTILE","虚弱诅咒 - 投射物","Weakening Curse - Projectiles","bolt",145,{enhancement=50})
add("modifier","CURSE_WITHER_EXPLOSION","虚弱诅咒 - 爆炸","Weakening Curse - Explosives","high_energy",150,{enhancement=50})
add("modifier","CURSE_WITHER_MELEE","虚弱诅咒 - 近战","Weakening Curse - Melee","force",135,{enhancement=45})
add("modifier","CURSE_WITHER_ELECTRICITY","虚弱诅咒 - 雷电","Weakening Curse - Electricity","lightning",145,{enhancement=50})

-- Elemental bounces, emitters and orbits
add("modifier","LASER_EMITTER_WIDER","电浆束增强器","Plasma Beam Enhancer","beam",130,{enhancement=40})
add("modifier","BOUNCE_EXPLOSION","易爆的弹跳","Explosive bounce","high_energy",140)
add("modifier","BOUNCE_LASER","汇聚之光弹跳","Concentrated light bounce","beam",130)
add("modifier","BOUNCE_LASER_EMITTER","电浆束弹跳","Plasma Beam Bounce","beam",145)
add("modifier","BOUNCE_SMALL_EXPLOSION","火花弹跳","Sparkly bounce","high_energy",95)
add("modifier","BOUNCE_LIGHTNING","闪电弹跳","Lightning bounce","lightning",150)
add("modifier","BOUNCE_HOLE","吸尘弹跳","Vacuum bounce","displacement",125,nil,{uses=20})
add("modifier","LIGHTNING_RAY","闪电发射器","Lightning thrower","lightning",205,nil,{uses=16})
add("modifier","TENTACLE_RAY","触手怪","Tentacler","summoning",180,nil,{uses=16})
add("modifier","LASER_EMITTER_RAY","电浆束发射器","Plasma Beam Thrower","beam",200,nil,{uses=16})
add("modifier","FIREBALL_RAY_LINE","双向火球发射器","Two-way fireball thrower","fire",200,nil,{uses=20})
add("modifier","FIREBALL_RAY_ENEMY","专属火球发射器","Personal fireball thrower","fire",190,nil,{uses=20})
add("modifier","LIGHTNING_RAY_ENEMY","专属闪电投射器","Personal lightning caster","lightning",200,nil,{uses=20})
add("modifier","TENTACLE_RAY_ENEMY","专属触手怪","Personal tentacler","summoning",175,nil,{uses=20})
add("modifier","ORBIT_DISCS","锯刃环绕","Sawblade Orbit","cutting",190,nil,{unlock="card_unlocked_dragon"})
add("modifier","ORBIT_FIREBALLS","火球环绕","Fireball Orbit","fire",180,nil,{unlock="card_unlocked_dragon"})
add("modifier","ORBIT_NUKES","核弹环绕","Nuke Orbit","high_energy",225,{fission=125,gravity=35},{uses=3,unlock="card_unlocked_dragon"})
add("modifier","ORBIT_LASERS","电浆束环绕","Plasma Beam Orbit","beam",205,nil,{unlock="card_unlocked_dragon"})
add("modifier","BURN_TRAIL","燃烧轨迹","Burning trail","fire",100)

-- Summoning and protection
add("utility","SUMMON_WANDGHOST","召唤魔法棒","Summon Taikasauva","summoning",160,{enhancement=40},{uses=1})
add("projectile","SUMMON_HOLLOW_EGG","召唤空的蛋","Summon hollow egg","summoning",85,{enhancement=20})
add("modifier","NECROMANCY","死灵之术","Necromancy","summoning",180,{negentropy=50},{unlock="card_unlocked_necromancy"})
add("modifier","ENERGY_SHIELD_SHOT","投射物能量盾","Projectile energy shield","force",150)

group="special"

-- Passive cards
add("passive","TORCH","火把","Torch","fire",60)
add("passive","TORCH_ELECTRIC","电子火把","Electric Torch","lightning",70)
add("passive","ENERGY_SHIELD","能量盾","Energy shield","force",190)
add("passive","ENERGY_SHIELD_SECTOR","能量盾部分","Energy shield sector","force",135)
add("passive","TINY_GHOST","召唤迷你幽灵","Summon Tiny Ghost","summoning",140)

-- Light and color
add("modifier","LIGHT","光","Light","beam",35)
add("modifier","COLOUR_RED","红色闪光","Red Glimmer","creation",15,nil,{unlock="card_unlocked_paint"})
add("modifier","COLOUR_ORANGE","橙色闪光","Orange Glimmer","creation",15,nil,{unlock="card_unlocked_paint"})
add("modifier","COLOUR_GREEN","绿色闪光","Green Glimmer","creation",15,nil,{unlock="card_unlocked_paint"})
add("modifier","COLOUR_YELLOW","黄色闪光","Yellow Glimmer","creation",15,nil,{unlock="card_unlocked_paint"})
add("modifier","COLOUR_PURPLE","紫色闪光","Purple Glimmer","creation",15,nil,{unlock="card_unlocked_paint"})
add("modifier","COLOUR_BLUE","蓝色闪光","Blue Glimmer","creation",15,nil,{unlock="card_unlocked_paint"})
add("modifier","COLOUR_RAINBOW","彩虹闪光","Rainbow Glimmer","creation",30,nil,{unlock="card_unlocked_paint"})
add("modifier","COLOUR_INVIS","隐形法术","Invisible Spell","creation",40,nil,{unlock="card_unlocked_paint"})
add("modifier","RAINBOW_TRAIL","彩虹轨迹","Rainbow trail","creation",40,nil,{unlock="card_unlocked_rainbow_trail",requiresDiscovery=true})

-- Instrument notes
add("other","OCARINA_A","陶笛 - 音符 A","Ocarina - note A","enhancement",15,nil,{unlock="card_unlocked_ocarina",requiresDiscovery=true})
add("other","OCARINA_B","陶笛 - 音符 B","Ocarina - note B","enhancement",15,nil,{unlock="card_unlocked_ocarina",requiresDiscovery=true})
add("other","OCARINA_C","陶笛 - 音符 C","Ocarina - note C","enhancement",15,nil,{unlock="card_unlocked_ocarina",requiresDiscovery=true})
add("other","OCARINA_D","陶笛 - 音符 D","Ocarina - note D","enhancement",15,nil,{unlock="card_unlocked_ocarina",requiresDiscovery=true})
add("other","OCARINA_E","陶笛 - 音符 E","Ocarina - note E","enhancement",15,nil,{unlock="card_unlocked_ocarina",requiresDiscovery=true})
add("other","OCARINA_F","陶笛 - 音符 F","Ocarina - note F","enhancement",15,nil,{unlock="card_unlocked_ocarina",requiresDiscovery=true})
add("other","OCARINA_GSHARP","陶笛 - 音符 G#","Ocarina - note G#","enhancement",15,nil,{unlock="card_unlocked_ocarina",requiresDiscovery=true})
add("other","OCARINA_A2","陶笛 - 音符 A2","Ocarina - note A2","enhancement",15,nil,{unlock="card_unlocked_ocarina",requiresDiscovery=true})
add("other","KANTELE_A","齐特琴 - 音符 A","Kantele - note A","enhancement",15,nil,{unlock="card_unlocked_kantele",requiresDiscovery=true})
add("other","KANTELE_D","齐特琴 - 音符 D","Kantele - note D","enhancement",15,nil,{unlock="card_unlocked_kantele",requiresDiscovery=true})
add("other","KANTELE_DIS","齐特琴 - 音符 D#","Kantele - note D#","enhancement",15,nil,{unlock="card_unlocked_kantele",requiresDiscovery=true})
add("other","KANTELE_E","齐特琴 - 音符 E","Kantele - note E","enhancement",15,nil,{unlock="card_unlocked_kantele",requiresDiscovery=true})
add("other","KANTELE_G","齐特琴 - 音符 G","Kantele - note G","enhancement",15,nil,{unlock="card_unlocked_kantele",requiresDiscovery=true})

-- Endgame effects
add("static_projectile","DESTRUCTION","破坏","Destruction","high_energy",340,{fission=140,negentropy=100},{uses=5,unlock="card_unlocked_destruction"})
add("other","ALL_SPELLS","万物之终结","The end of everything","enhancement",430,{fission=180,fusion=180,gravity=150,negentropy=300},{uses=1,unlock="card_unlocked_everything",requiresDiscovery=true})
add("other","CESSATION","不复存在","Cessation","enhancement",245,{negentropy=190},{uses=25,unlock="card_unlocked_cessation"})

return spells
