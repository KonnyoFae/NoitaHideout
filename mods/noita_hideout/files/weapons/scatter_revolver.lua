return {
    briefZh="四模式左轮。",briefEn="Four firing modes.",
    zh="多功能左轮",en="Multimode revolver",magazine=36,loadFrames=54,scrap=6,
    icon="mods/noita_hideout/files/items/scatter_revolver.png",
    noteZh="36 点共用弹匣：速射、马格南、霰弹、喷枪。R 整匣装填。",
    noteEn="36-point magazine: auto, magnum, scatter or spray. R reloads.",
    legacyMagazineScale=6,
    actionIcon="data/ui_gfx/gun_actions/buckshot.png",
    modes={
        {id="pistol",zh="速射",en="Auto pistol",cost=1,damage=10,wait=8,speed=640,life=22,spread=2,
            sound="projectiles/bullet_smg_enemy"},
        {id="magnum",zh="马格南",en="Magnum",cost=3,damage=33,wait=18,speed=810,life=28,semi=true,trail="spark",shake=1.6,
            sound="player_projectiles/bullet_heavy_fast"},
        {id="scatter",zh="霰弹",en="Scatter",cost=6,damage=8,wait=25,speed=580,life=16,spread=9,pellets=8,shake=2,
            sound="projectiles/shotgun"},
        {id="spray",behavior="spray",zh="喷枪",en="Sprayer",cost=1,damage=5,wait=6,speed=185,life=20,spread=5,
            sound="player_projectiles/flamethrower"},
    },
}
