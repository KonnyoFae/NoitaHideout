return {
    briefZh="蓄力释放法术。",briefEn="Charge to cast.",
    zh="武装杖",en="Battle staff",magazine=120,loadFrames=72,scrap=12,
    icon="mods/noita_hideout/files/items/staff_icon.png",
    noteZh="按住蓄力，松手释放。每半秒升一档。B 切换施法、召唤、变形和恢复，R 装填。召唤与变形可点按免费杖击。",
    noteEn="Hold to charge one tier per half second and release to cast. B switches spells, summons, transformation and recovery. Tap in summon or transformation mode to strike for free.",
    controller="mods/noita_hideout/files/battle_staff.lua",
    actionIcon="data/ui_gfx/gun_actions/energy_shield.png",
    modes={
        {id="cast",zh="施法",en="Spellcasting",costs={1,3,6,10},
            spells={{"魔法飞弹","Magic missile"},{"法力冲击","Mana pulse"},{"店长光球","Guardian orb"},{"小轨道炮","Mini railgun"}}},
        {id="summon",zh="召唤",en="Summoning",costs={0,2,4,8},
            spells={{"杖击","Strike"},{"岩石精灵","Rock spirit"},{"追踪鸭群","Homing ducks"},{"追踪陨石","Homing meteors"}}},
        {id="transform",zh="变形",en="Transformation",costs={0,5,10},
            spells={{"杖击","Strike"},{"变羊弹","Sheep bolt"},{"自身拟态","Mimic"}}},
        {id="restore",zh="恢复",en="Recovery",costs={2,8,16,32},
            spells={{"治疗魔弹","Healing bolt"},{"护盾治疗领域","Healing ward"},{"一级补给包","Supply box I"},{"生命魔晶","Life crystal"}}},
    },
}
