return {
    briefZh="长程多用途步枪。",briefEn="Long-range rifle.",
    zh="多功能步枪",en="Multimode rifle",magazine=60,loadFrames=72,scrap=10,
    icon="mods/noita_hideout/files/items/marksman_rifle.png",
    noteZh="60 点共用弹匣：自动、狙击、微型导弹、光束。R 整匣装填。",
    noteEn="60-point magazine: auto, sniper, micro missile or beam. R reloads.",
    legacyMagazineScale=6,
    actionIcon="data/ui_gfx/gun_actions/light_bullet.png",
    modes={
        {id="rifle",zh="自动步枪",en="Auto rifle",cost=1,damage=15,wait=16,speed=980,life=60,trail="spark",
            sound="projectiles/minigun"},
        {id="sniper",behavior="sniper",zh="狙击",en="Sniper",cost=6,damage=95,wait=56,speed=1800,life=60,trail="spark_white",shake=3,
            sound="projectiles/bullet_sniper_enemy"},
        {id="missile",behavior="missile",zh="微型导弹",en="Micro missile",cost=12,damage=0,blast=120,radius=26,wait=48,speed=280,life=180,trail="fire",shake=2,
            sound="projectiles/rocket_tiny"},
        {id="beam",behavior="beam",zh="光束",en="Beam",cost=3,damage=30,blast=20,radius=13,wait=21,speed=2100,life=37,trail="spark_blue",shake=1,
            sound="player_projectiles/megalaser"},
    },
}
