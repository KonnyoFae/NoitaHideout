-- Exercise the normal game and gun-action entry points with two unpublished weapons.
local files="mods/noita_hideout/files/"
local catalogPath=files.."weapons/catalog.lua"
local controllerPath="fixture/charge_controller.lua"
local shipped=dofile(catalogPath)
for _,kind in ipairs(shipped.order) do
    local d=shipped.items[kind]
    local file=assert(io.open(files.."items/"..kind..".xml","rb"))
    local xml=file:read("*a")
    file:close()
    local mag=assert(xml:match('<VariableStorageComponent[^>]*_tags="nh_magazine"[^>]*/>'),kind)
    assert(mag:find('name="'..kind..'"',1,true) and mag:find('value_int="'..d.magazine..'"',1,true),kind)
    assert(mag:find('value_float="1"',1,true) and xml:find('mana_max="'..d.magazine..'"',1,true),kind)
    for _,token in ipairs({"noita_hideout_"..kind,'use_gun_script="1"','deck_capacity="1"','_tags="shoot_pos"'}) do
        assert(xml:find(token,1,true),kind..": entity missing "..token)
    end
    assert(io.open(d.icon,"rb")):close()
end
local function weapon(modes,controller)
    return {zh="样例",en="Fixture",icon="fixture.png",noteZh="样例",noteEn="Fixture",
        magazine=9,loadFrames=12,scrap=2,modes=modes,controller=controller}
end
local function nativeMode()
    return {id="fixture_shot",behavior="sniper",zh="射击",en="Shot",cost=3,damage=9,wait=8,
        speed=60,life=24,sound="projectiles/bullet_sniper_enemy"}
end
local registered,resets,updates=0,0,0
local original=dofile
function dofile(path)
    if path==controllerPath then
        return {
            register=function() registered=registered+1 end,
            reset=function() resets=resets+1 end,
            updateHeld=function(ctx)
                updates=updates+1
                assert(ctx.index==1 and ctx.mode.id=="fixture_draw")
                if ctx.blocked then return end
                ctx.charge=NHFirearms.chargeTier(ctx.mode,16)
                local cost=ctx.mode.costs[ctx.charge+1]
                if ctx.points<cost then ctx.needsReload=true; return end
                ComponentSetValue2(ctx.mag,"value_int",ctx.points-cost)
            end,
        }
    end
    local result=original(path)
    if path==catalogPath then
        result.add("fixture_native",weapon({nativeMode()}))
        result.add("fixture_draw",weapon({{id="fixture_draw",zh="蓄力",en="Draw",
            costs={2,1},chargeFrames=16}},controllerPath))
    end
    return result
end
NHFirearms=dofile(files.."firearms.lua")
local f=NHFirearms
local catalog=f.modes.catalog
assert(not pcall(catalog.add,"duplicate_shot",weapon({nativeMode()})))
assert(not pcall(catalog.add,"fixture_draw",weapon({nativeMode()})))
assert(f.weaponOrder[#f.weaponOrder]=="fixture_draw" and f.order[#f.weaponOrder+1]=="ammo_rig")
for _,kind in ipairs({"fixture_native","fixture_draw"}) do
    local item=f.recipe(kind).item
    assert(item.rounds==9 and item.mode==1 and f.valid(item) and f.lane(kind)=="wand")
    item.mode=2
    assert(not f.valid(item))
end
local draw=f.modeList("fixture_draw")[1]
assert(draw.minCost==1 and draw.cost==2 and f.chargeTier(draw,15)==0 and f.chargeTier(draw,160)==1)
local legacy={kind="fixture_native",rounds=1}
f.migrateMagazines(legacy)
assert(legacy.rounds==1)

actions={}
ACTION_TYPE_PROJECTILE,ACTION_TYPE_UTILITY=1,2
dofile(files.."firearm_actions.lua")
local cards={}
for _,a in ipairs(actions) do cards[a.id]=a end
assert(cards.NH_FIXTURE_DRAW.type==ACTION_TYPE_UTILITY and cards.NH_FIXTURE_NATIVE.type==ACTION_TYPE_PROJECTILE)
local xmls={}
function ModTextFileSetContent(path,xml) xmls[path]=xml end
f.modes.register(f.mods)
local path=f.modes.path(nativeMode())
assert(xmls[path]:find('penetrate_entities="1"',1,true) and xmls[path]:find(nativeMode().sound,1,true))
local mag={name="fixture_native",value_int=5,value_float=0}
local ability,inv={}, {mActiveItem=2}
function GetUpdatedEntityID() return 1 end
function EntityGetRootEntity() return 1 end
function EntityHasTag(entity,tag) return entity==2 and tag=="nh_firearm" end
function EntityGetFirstComponentIncludingDisabled(_,kind,tag)
    if tag=="nh_magazine" then return mag end
    if kind=="Inventory2Component" then return inv end
    if kind=="AbilityComponent" then return ability end
end
function ComponentGetValue2(component,key) return component[key] end
function ComponentSetValue2(component,key,value) component[key]=value end
assert(f.prepareMagazine(2,mag)==1 and mag.value_int==5)
local shots=0
function add_projectile(p) assert(p==path); shots=shots+1 end
c={spread_degrees=0}
reflecting=true
cards.NH_FIXTURE_NATIVE.action()
assert(mag.value_int==5 and shots==1)
reflecting=false
cards.NH_FIXTURE_NATIVE.action()
assert(mag.value_int==2 and shots==2)
cards.NH_FIXTURE_NATIVE.action()
assert(mag.value_int==2 and shots==2)

local runtime=dofile(files.."ammo_runtime.lua")
function PolymorphTableGet() return {} end
runtime.registerControllers()
assert(registered==1)
local frame,held=0,2
function GameGetFrameNum() return frame end
function GameGetIsGamepadConnected() return false end
function DEBUG_GetMouseWorld() return 200,50 end
function GameGetCameraBounds() return 0,0,200,100 end
function GamePlaySound() end
function EntityGetTransform() return 0,0 end
NHNative={held=function() return held end}
local state={gearRig={id=1,item={reserve=3}}}
local masteryPoints=0
local function tick(input)
    input=input or {enabled=true}
    input.onSpend=function(kind,cost)
        assert(kind=="fixture_draw")
        masteryPoints=masteryPoints+cost
    end
    return runtime.update(state,1,function(fn) return fn(state) end,input)
end
mag.name,mag.value_int="fixture_draw",1
local view=tick()
assert(view.charge==1 and view.rounds==0 and ability.mana==0 and not view.loading)
frame=1
view=tick()
assert(view.loading==12 and state.gearRig.item.reserve==3)
assert(masteryPoints==1,"empty trigger or pending reload earned mastery")
frame=13
view=tick()
assert(view.rounds==2 and state.gearRig.item.reserve==0)
assert(masteryPoints==2,"shot in the frame a reload finished was lost or counted twice")
frame=14
tick({enabled=true,pressed=true,down=true})
frame=30
view=tick({enabled=true,down=true})
assert(view.menu and not view.hover,"empty wheel sectors must not select a missing mode")
frame=31
view=tick({enabled=true})
assert(not view.menu and view.index==1 and mag.value_float==1)
held=nil
tick()
tick()
assert(resets==1 and updates==6)
held=2
state.gearRig.item.reserve=3
mag.value_int=0
view=tick()
assert(view.loading==12)
held=nil
tick()
frame=frame+20
held=2
view=tick()
assert(view.loading==12 and view.rounds==0 and state.gearRig.item.reserve==3,
    "an interrupted reload must start a new timer without spending reserve")

-- A newly authored animated weapon can use the shared pose clock without any legacy entity tags.
local sprite={has_special_scale=true,special_scale_x=0.5,special_scale_y=0.5,rect_animation="release"}
local clock={value_float=frame,value_string="idle_blue"}
function EntityGetFirstComponentIncludingDisabled(_,kind,tag)
    if kind=="SpriteComponent" then return sprite end
    if tag=="nh_weapon_pose_clock" then return clock end
end
function EntityGetTransform() return 0,0,0,1,-1 end
function EntityRefreshSprite() end
dofile(files.."equipment_sprite_mirror.lua")
assert(sprite.special_scale_y==-0.5 and sprite.rect_animation=="release")
frame=frame+2
dofile(files.."equipment_sprite_mirror.lua")
assert(sprite.rect_animation=="idle_blue" and sprite.next_rect_animation=="idle_blue")
print("Weapon framework: custom IDs, cards, projectiles, charge, reload, wheel, pose and cleanup passed.")
