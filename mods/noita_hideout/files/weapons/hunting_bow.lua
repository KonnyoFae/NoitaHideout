return {
    briefZh="蓄力发射特种箭。",briefEn="Draw for special arrows.",
    zh="猎杀弓",en="Hunting bow",magazine=60,loadFrames=60,scrap=12,
    resources={mat_resin=35,mat_ceramic=25,mat_metaceramic=3,arcane_scrap=7},
    icon="mods/noita_hideout/files/items/hunting_bow_icon.png",
    noteZh="按住拉弓，每半秒升一档，松开发射。B 切换火力、侦查、辅助和机动，R 换弹。",
    noteEn="Hold to draw, gaining a tier every half second. Release to shoot. B changes mode and R reloads.",
    controller="mods/noita_hideout/files/bow/controller.lua",
    modes=dofile("mods/noita_hideout/files/bow/modes.lua"),
}
