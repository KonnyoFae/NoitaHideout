local settings,flags,world={},{},{}
function ModSettingGet(key) return settings[key] end
function ModSettingSet(key,value) settings[key]=value end
function HasFlagPersistent(key) return flags[key] or false end
function AddFlagPersistent(key) flags[key]=true end
function GlobalsGetValue(key,default) return world[key] or default end
function GlobalsSetValue(key,value) world[key]=value end
dofile("mods/noita_hideout/files/store.lua")
local mastery=NHStore.mastery
local gunVM=dofile("mods/noita_hideout/files/weapon_mastery.lua")
local state=assert(NHStore.load())
assert(not state.weaponMastery)
NHStore.newRun(state)
local key="noita_hideout_run_v1"
world[key]=state.profile.."/"..state.runSerial
mastery.bind(state)
assert(mastery.label(state,"hunting_bow","zh")=="弓 Lv0 0/60" and not mastery.label(state,"wand","en"))
for kind,cost in pairs({hf_blade=3,hf_murasama=5,scatter_revolver=6,marksman_rifle=12,battle_staff=10,hunting_bow=2,
    heavy_mg=56,auto_grenade=2,missile_launcher=1,railgun=1}) do
    gunVM.earn(kind,cost)
end
assert(mastery.label(state,"railgun","zh")=="支援 Lv1 0/110")
assert(mastery.label(state,"heavy_mg","en")=="Support Lv1 0/110")
assert(mastery.label(state,"bfg","en")=="Support Lv1 0/110" and mastery.rank("heavy_plasma")==1)
gunVM.earn("dragon_king",0)
gunVM.earn("battle_staff",nil)
assert(mastery.label(state,"dragon_king","en")=="Blade Lv0 · Relic Lv0")
assert(mastery.changed(state))
mastery.sync(state)
assert(not mastery.changed(state))
assert(NHStore.commit(state))
state=assert(NHStore.load())
for kind,count in pairs({pistol=6,rifle=12,blade=8,bow=2,staff=10,support=60}) do assert(state.weaponMastery[kind]==count) end
-- Reloading a checkpoint cannot add the same consumption twice.
mastery.bind(state)
mastery.sync(state)
assert(not mastery.changed(state))
world[key]="2/1"
gunVM.earn("scatter_revolver",8)
assert(mastery.points(state,"pistol")==6)
local other={profile=2,runSerial=1}
mastery.bind(other)
assert(mastery.points(other,"pistol")==0 and mastery.points(state,"pistol")==6)
world[key]="1/2"
NHStore.newRun(state)
mastery.bind(state)
gunVM.earn("hf_murasama",30)
assert(mastery.points(state,"blade")==38)
-- Resuming an older world snapshot starts the next spend at the saved total.
world.nh_weapon_mastery_blade="2"
mastery.bind(state)
gunVM.earn("hf_blade",1)
assert(mastery.points(state,"blade")==9)
for _,family in ipairs({"pistol","relic"}) do
    for level=1,30 do
        local threshold=mastery.threshold(family,level)
        assert(mastery.level(family,threshold-1)==level-1)
        assert(mastery.level(family,threshold)==level)
    end
end
assert(mastery.threshold("bow",30)==23550 and mastery.threshold("relic",30)==6150)
gunVM.earn("hf_blade",51)
gunVM.durabilitySpent(6)
assert(mastery.rank("hf_murasama")==1 and mastery.rank("salvage_bell")==1)
assert(mastery.rank("dragon_king")==2 and mastery.factor("dragon_king")==1.2)
assert(mastery.label(state,"hf_blade","en")=="Blade Lv1 0/110")
assert(mastery.label(state,"dragon_king","zh")=="刀 Lv1 · 遗物 Lv1")
gunVM.earn("dragon_king",0)
gunVM.earn("salvage_bell",50)
assert(mastery.points(state,"blade")==60 and mastery.points(state,"relic")==60)
gunVM.durabilitySpent(700)
gunVM.earn("hf_murasama",25000)
assert(mastery.label(state,"hf_blade","en")=="Blade Lv30" and mastery.factor("dragon_king")==7)
mastery.sync(state)
assert(NHStore.commit(state))
assert(NHStore.load().weaponMastery.relic==7060)
-- Independent bombardment mastery: separate from support weapons, 5 XP per pack,
-- same 60L + 5L(L-1) curve, and caller self-damage linearly reaches 0% at Lv30.
assert(mastery.threshold("bombardment",1)==60 and mastery.threshold("bombardment",10)==1050 and mastery.threshold("bombardment",30)==6150)
assert(mastery.bombardmentRank()==0 and mastery.selfDamageFactor()==1)
assert(mastery.selfDamageFactorForRank(15)==0.5 and mastery.selfDamageFactorForRank(30)==0)
assert(mastery.bombardmentSummary(state,"zh")=="轰炸 Lv0 0/60 · 伤害 1.0× · 自伤 100%")
assert(mastery.bombardmentSummary(state,"en")=="Bombardment Lv0 0/60 · 1.0x dmg · 100% self")
local supportBefore=mastery.points(state,"support")
gunVM.bombardmentSpent(12)
assert(mastery.points(state,"bombardment")==60 and mastery.points(state,"support")==supportBefore)
assert(mastery.bombardmentRank()==1 and mastery.bombardmentFactor()==1.1)
assert(math.abs(mastery.selfDamageFactor()-(29/30))<0.0001)
assert(mastery.bombardmentSummary(state,"zh")=="轰炸 Lv1 0/70 · 伤害 1.1× · 自伤 97%")
gunVM.bombardmentSpent(1218)
assert(mastery.bombardmentRank()==30 and mastery.bombardmentFactor()==4 and mastery.selfDamageFactor()==0)
assert(mastery.bombardmentSummary(state,"zh")=="轰炸 Lv30 · 伤害 4.0× · 自伤 0%")
assert(mastery.bombardmentSummary(state,"en")=="Bombardment Lv30 · 4.0x dmg · 0% self")
mastery.sync(state)
assert(NHStore.commit(state))
assert(NHStore.load().weaponMastery.bombardment==6150 and NHStore.load().weaponMastery.support==supportBefore)
print("Weapon mastery: legacy profile, local receipts, shared family, bombardment decoupling, checkpoints and separate expeditions passed.")
