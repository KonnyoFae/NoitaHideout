local root="mods/noita_hideout/files/"
local F=dofile(root.."firearms.lua")
local A=F.mods
local saved={gearRig={item={kind="ammo_rig",reserve=11}},warehouse={{item={kind="improved_ammo_rig",reserve=32}}},
    transit={issued={{row={item={kind="advanced_ammo_rig",reserve=49}}}}}}
F.migratePoints(saved)
F.migratePoints(saved)
assert(saved.gearRig.item.reserve==110 and saved.warehouse[1].item.reserve==320 and saved.transit.issued[1].row.item.reserve==490)
actions={}
local mag={name="scatter_revolver",value_int=6}
local profile={value_string=""}
local frame,reactorUntil=42,nil
local world={noita_hideout_run_v1="1/1"}
function GlobalsGetValue(key,default) return world[key] or default end
function GlobalsSetValue(key,value) world[key]=value end
local mastery=dofile(root.."weapon_mastery.lua")
local account={profile=1,runSerial=1}
local remote=false
function GetUpdatedEntityID() return 1 end
function EntityGetRootEntity() return 1 end
function GameGetFrameNum() return frame end
function EntityHasTag(entity,tag)
    if entity==1 and tag=="player_unit" then return true end
    if entity==1 and tag=="ew_client" then return remote end
    if tag=="nh_reactor_active" then return entity==1 and reactorUntil~=nil end
    return entity==2 and tag=="nh_firearm"
end
function dofile_once(path)
    assert(path==root.."mana_reactor.lua")
    return {active=function(player,now) return player==1 and (now or GameGetFrameNum())<reactorUntil end}
end
function EntityGetFirstComponentIncludingDisabled(_,name,tag)
    if name=="Inventory2Component" then return {mActiveItem=2} end
    return tag=="nh_magazine" and mag or profile
end
function ComponentGetValue2(c,k) return c[k] end
function ComponentSetValue2(c,k,v) c[k]=v end
local bullets,contacts,children,plain,depth,trigger,configs
function BeginProjectile(path)
    depth=depth+1
    if depth==1 then bullets[#bullets+1]=path else assert(trigger); children[#children+1]=path end
end
function BeginTriggerHitWorld() assert(depth==1 and not trigger); trigger=true; contacts=contacts+1 end
function EndTrigger() assert(trigger and depth==1); trigger=false end
function EndProjectile() depth=depth-1; assert(depth>=0) end
function add_projectile(path) plain[#plain+1]=path end
function create_shot(n) assert(n==0); return {state={}} end
function register_action(state) assert(next(state)==nil) end
function SetProjectileConfigs() assert(trigger); configs=configs+1 end
dofile(root.."firearm_actions.lua")
local variants={}
local shotsHeard=0
local expectedSounds={pistol="projectiles/bullet_smg_enemy",magnum="player_projectiles/bullet_heavy_fast",
    scatter="projectiles/shotgun",spray="player_projectiles/flamethrower",rifle="projectiles/minigun",
    sniper="projectiles/bullet_sniper_enemy",missile="projectiles/rocket_tiny",beam="player_projectiles/megalaser"}
function EntityGetTransform(owner) assert(owner==1); return 13,17 end
function GamePlaySound(bank,event,posX,posY)
    assert(bank=="data/audio/Desktop/projectiles.bank" and event==expectedSounds.scatter.."/create" and posX==13 and posY==17)
    shotsHeard=shotsHeard+1
end
function ModTextFileSetContent(path,xml) assert(not variants[path]); variants[path]=xml end
F.modes.register(A)
local function fire(kind,index,impact,flight,points)
    shotsHeard=0
    bullets,children,plain,contacts,depth,trigger,configs={},{},{},0,0,false,0
    c={speed_multiplier=1,spread_degrees=0,extra_entities="",game_effect_entities=""}
    mag.name,mag.value_float,mag.value_int,mag.value_bool,mag.value_string=kind,index,points,false,"-1"
    profile.name=A.profile(impact,flight)
    actions[kind=="marksman_rifle" and 2 or 1].action()
    assert(depth==0 and not trigger)
end
for kind,list in pairs(F.modes.guns) do for index,mode in ipairs(list) do
    for _,core in ipairs({false,"frost","shock","blast","plasma","toxin","fire"}) do
        for _,trajectory in ipairs({false,"speed","cursor","homing","pierce"}) do
            fire(kind,index,core,trajectory,mode.cost)
            assert(mag.value_int==0 and (core and contacts or #plain)==(mode.pellets or 1))
            local path=F.modes.path(mode,core,trajectory)
            assert((core and bullets[1] or plain[1])==path)
            local xml=assert(variants[path])
            if mode.id=="scatter" then
                assert(shotsHeard==1 and not xml:find("<AudioComponent",1,true))
            else
                assert(shotsHeard==0 and xml:find('event_root="'..expectedSounds[mode.id]..'"',1,true))
            end
            local loss=(core and 1 or 0)+(trajectory and 1 or 0)
            local direct=tonumber(xml:match('<ProjectileComponent.-damage="([%d%.]+)"'))
            assert(math.abs(direct*25-math.max(0,mode.damage-loss))<0.001)
            if core then assert(configs==contacts and children[1]==root.."projectiles/ammo_"..core..".xml") end
            if trajectory=="speed" then assert(c.speed_multiplier==1.5) end
            if mode.blast then assert(math.abs(tonumber(xml:match('<config_explosion.-damage="([%d%.]+)"'))*25-(mode.blast-(mode.id=="missile" and loss or 0)))<0.001) end
            if mode.id=="missile" then assert(xml:find(trajectory=="homing" and 'detect_distance="210"' or 'detect_distance="120"',1,true)) end
            if mode.id=="spray" and core=="frost" then assert(not xml:find('emitted_material_name="fire"',1,true)) end
            fire(kind,index,core,trajectory,mode.cost-1)
            assert(mag.value_int==mode.cost-1 and #plain==0 and contacts==0 and shotsHeard==0)
        end
    end
end end
reactorUntil=frame+5400
for kind,list in pairs(F.modes.guns) do
    for index,mode in ipairs(list) do
        for _,points in ipairs({0,mode.cost-1,mode.cost+1}) do
            fire(kind,index,"frost","pierce",points)
            assert(mag.value_int==points and contacts==(mode.pellets or 1) and c.fire_rate_wait==mode.wait)
            assert(bullets[1]==F.modes.path(mode,"frost","pierce"))
            if mode.semi then
                actions[1].action()
                assert(contacts==1,"powered gun must still wait for the next press")
            end
        end
    end
end
frame=reactorUntil
fire("marksman_rifle",3,false,false,11)
assert(#plain==0 and mag.value_int==11,"unexpired tag cannot fund another shot past its deadline")
fire("marksman_rifle",3,false,false,13)
assert(#plain==1 and mag.value_int==1)
reactorUntil=nil
reflecting=true
fire("scatter_revolver",1,false,false,1)
assert(mag.value_int==1 and #plain==1)
reflecting=false
do
    mastery.bind(account)
    local before=mastery.points(account,"pistol")
    fire("scatter_revolver",3,false,false,6)
    assert(mastery.points(account,"pistol")==before+6)
    fire("scatter_revolver",3,false,false,5)
    remote=true; fire("scatter_revolver",3,false,false,6); remote=false
    reflecting=true; fire("scatter_revolver",1,false,false,1); reflecting=false
    reactorUntil=frame+60; fire("scatter_revolver",3,false,false,6); reactorUntil=nil
    assert(mastery.points(account,"pistol")==before+6,"unpaid or remote shot earned points")
end
local old={warehouse={{item={kind="marksman_rifle",rounds=5,configured="frost/pierce"}}}}
F.migrateMagazines(old); F.migrateMagazines(old)
assert(old.warehouse[1].item.rounds==30 and old.warehouse[1].item.mode==1 and old.warehouse[1].item.configured=="frost/pierce")
local runtime=dofile(root.."ammo_runtime.lua")
frame=10
local reloadSounds,completed=0,0
function EntityGetTransform(entity) assert(entity==1); return 12,34 end
function GamePlaySound(bank,event,posX,posY)
    assert(posX==12 and posY==34)
    if event=="animals/shotgun_cock" then
        assert(bank=="data/audio/Desktop/animals.bank")
        reloadSounds=reloadSounds+1
    else
        assert(bank=="mods/noita_hideout/files/reload_audio/nh_reload.bank" and event=="nh_reload/complete")
        assert(mag.value_int>0)
        completed=completed+1
    end
end
NHFirearms=F
NHNative={held=function() return 2 end}
local nativeComponent=EntityGetFirstComponentIncludingDisabled
local ability={mana=5}
function EntityGetFirstComponentIncludingDisabled(_,kind,tag)
    if kind=="AbilityComponent" then return ability end
    if tag=="nh_magazine" then return mag end
end
local state={gearRig={id=1,item={kind="ammo_rig",reserve=10}}}
local function update(input,fail)
    input=input or {}; input.enabled=true
    return runtime.update(state,1,function(edit) if fail then return false end; return edit(state) end,input)
end
local aimX,aimY=0,0
function GameGetIsGamepadConnected() return false end
function DEBUG_GetMouseWorld() return aimX,aimY end
function GameGetCameraBounds() return -100,-60,200,120 end
mag.name,mag.value_float,mag.value_int="marksman_rifle",3,5
local first=update()
assert(first.loading==72 and first.reloadProgress==0 and reloadSounds==1)
assert(update({reload=true}).loading==72 and reloadSounds==1)
update({pressed=true,down=true}); frame=frame+1
assert(update().index==4 and not mag.value_bool and mag.value_int==5)
assert(update({reload=true}).loading==72 and mag.value_bool and reloadSounds==2)
frame=frame+72; update(nil,true)
assert(state.gearRig.item.reserve==10 and mag.value_int==5 and completed==0)
update({reload=true}); frame=frame+72; update()
assert(state.gearRig.item.reserve==0 and mag.value_int==15 and ability.mana==15)
assert(not update({reload=true}).reloadProgress and reloadSounds==3 and completed==1)
for _,point in ipairs({{0,-50,1},{50,0,2},{0,50,3},{-50,0,4},{0,0,4}}) do
    aimX,aimY=point[1],point[2]
    update({pressed=true,down=true}); frame=frame+15
    assert(update({down=true}).menu and mag.value_bool)
    frame=frame+1; assert(update().index==point[3] and not mag.value_bool)
end
mag.name,mag.value_float,mag.value_int="scatter_revolver",1,36
state.gearRig.item.reserve=10
update({reload=true}); assert(reloadSounds==3)
mag.value_int=35
assert(update({reload=true}).loading==54 and reloadSounds==4)
frame=frame+27; assert(update().reloadProgress==0.5 and completed==1)
frame=frame+27; update(); assert(mag.value_int==36 and reloadSounds==4 and completed==2)
mag.value_int=0
assert(update().loading==54)
reactorUntil=frame+5400
frame=frame+54
local previousReserve=state.gearRig.item.reserve
local function checkFeed()
    local view=update({reload=true})
    assert(view.powered and not view.loading and not mag.value_bool and reloadSounds==5 and completed==2)
    assert(mag.value_int==0 and ability.mana==0 and state.gearRig.item.reserve==previousReserve)
end
checkFeed()
frame=reactorUntil-1
checkFeed()
frame=reactorUntil
assert(not update().powered and update().loading==54)
frame=frame+54
update()
assert(mag.value_int==previousReserve and state.gearRig.item.reserve==0 and reloadSounds==6 and completed==3)
mastery.earn("scatter_revolver",54)
assert(mastery.rank("scatter_revolver")==1)
mag.value_int=0
state.gearRig.item.reserve=1
assert(update({reload=true}).loading==53)
frame=frame+13
assert(math.abs(update().reloadProgress-13/53)<0.000001)
runtime.update(state,1,function() error("closed inventory committed a reload") end,{enabled=false})
frame=frame+53
assert(update().reloadProgress==0 and completed==3)
EntityGetFirstComponentIncludingDisabled=nativeComponent
fire("scatter_revolver",1,false,false,1)
local levelOne=F.modes.path(F.modes.guns.scatter_revolver[1],nil,nil,1)
assert(plain[1]==levelOne and math.abs(tonumber(variants[levelOne]:match('ProjectileComponent damage="([^"]+)"'))*25-11)<0.001)
print("Eight modes: 280 loadouts, projectile damage, payloads, costs, empty fire, selection, partial reload, rollback and migration passed.")
