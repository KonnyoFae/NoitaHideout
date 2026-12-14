local mastery=dofile("mods/noita_hideout/files/weapon_mastery.lua")
local primaryCombat=NHPrimaryCombat or dofile("mods/noita_hideout/files/primary_combat.lua")
local R={}
local catalog=(NHFirearms and NHFirearms.modes.catalog) or dofile("mods/noita_hideout/files/weapons/catalog.lua")
local controllers={}
for _,kind in ipairs(catalog.order) do
    local path=catalog.items[kind].controller
    if path then
        local controller=dofile(path)
        assert(type(controller.updateHeld)=="function" and type(controller.reset)=="function",kind..": incomplete weapon controller")
        controllers[kind]=controller
    end
end

function R.registerControllers()
    for _,kind in ipairs(catalog.order) do
        local controller=controllers[kind]
        if controller and controller.register then controller.register() end
    end
end

R.guardMimic=controllers.battle_staff.guardMimic
local activeController
local targetKey="nh_ammo_gold_target"
local activeGun,activeRig,heldSince,due,reloadFrames
local rewind

local function clearHeld()
    if activeController then activeController.reset() end
    activeController,activeGun,activeRig,heldSince,due=nil,nil,nil,nil,nil
end

local function goldKey(s)
    local row=s and s.gearRig
    if row then return ("nh_ammo_gold.%d.%d.%d"):format(s.profile,s.runSerial,row.id) end
end

function R.bind(s)
    local key=s and s.gearRig and s.gearRig.item.reserve<NHFirearms.rigs[s.gearRig.item.kind].capacity and goldKey(s) or ""
    if GlobalsGetValue(targetKey,"")~=key then GlobalsSetValue(targetKey,key) end
end

function R.reset(player)
    clearHeld()
    if primaryCombat then primaryCombat.reset(player) end
    R.bind(nil)
end

-- Pickup scripts and the controller have separate Lua states. The cumulative
-- world counter is acknowledged in the same profile write as the reserve.
function R.gold(s,commit)
    local key=goldKey(s)
    if not key then return true end
    local total=math.floor((tonumber(GlobalsGetValue(key,"0")) or 0)/10)
    local item=s.gearRig.item
    local seen=item.goldKey==key and item.goldSeen or 0
    if total<=seen then return true end
    return commit(function(draft)
        if goldKey(draft)~=key then return false,"Inventory slot changed." end
        local rig=draft.gearRig.item
        local prior=rig.goldKey==key and rig.goldSeen or 0
        rig.reserve=math.min(NHFirearms.rigs[rig.kind].capacity,rig.reserve+10*math.max(0,total-prior))
        rig.goldKey,rig.goldSeen=key,math.max(total,prior)
        return true
    end)
end

local function aimedMode(player)
    local dx,dy
    if GameGetIsGamepadConnected() then
        local controls=EntityGetFirstComponentIncludingDisabled(player,"ControlsComponent")
        if not controls then return end
        dx,dy=ComponentGetValue2(controls,"mAimingVectorNormalized")
        if dx*dx+dy*dy<0.1 then return end
    else
        local mx,my=DEBUG_GetMouseWorld()
        local cx,cy,width,height=GameGetCameraBounds()
        dx,dy=mx-cx-width/2,my-cy-height/2
        if dx*dx+dy*dy<(height*0.04)^2 then return end
    end
    if math.abs(dx)>math.abs(dy) then return dx>0 and 2 or 4 end
    return dy>0 and 3 or 1
end

local function activeWeapon(player, input)
    if input and input.weapon then return input.weapon end
    if NHTactical and NHTactical.isActive() then return NHTactical.activeWeapon(player) end
    return NHNative.held(player)
end

function R.update(s,player,commit,input)
    local gun=activeWeapon(player,input)
    if gun and EntityHasTag(gun,"nh_primary_weapon") then
        clearHeld()
        return primaryCombat.update(s,player,gun,commit,input),nil
    end
    if primaryCombat then primaryCombat.clear(player) end
    local blade=gun and EntityHasTag(gun,"nh_katana") and NHKatanas.types[NHKatanas.kind(gun)]
    if blade and not blade.magazine then blade=nil end
    if not gun or (not blade and not EntityHasTag(gun,"nh_firearm")) then
        clearHeld()
        return
    end
    local mag=blade and NHKatanas.magazine(gun,blade) or EntityGetFirstComponentIncludingDisabled(gun,"VariableStorageComponent","nh_magazine")
    local ability=EntityGetFirstComponentIncludingDisabled(gun,"AbilityComponent")
    local kind=mag and ComponentGetValue2(mag,"name")
    local def=blade or NHFirearms.items[kind]
    local modes=blade and blade.modes or NHFirearms.modeList(kind)
    if not mag or not ability or not modes then clearHeld(); return end
    local index=blade and ComponentGetValue2(mag,"value_float") or NHFirearms.prepareMagazine(gun,mag)
    local points=ComponentGetValue2(mag,"value_int")
    local row=s.gearRig
    local id=row and row.id
    local reserve=row and row.item.reserve or 0
    local rigChanged=activeGun==gun and activeRig~=id
    if activeGun~=gun or rigChanged then
        clearHeld()
        activeController=controllers[kind]
        activeGun,activeRig=gun,id
    end
    local frame=GameGetFrameNum()
    local powered=NHFirearms.modes.guns[kind] and EntityHasTag(player,"nh_reactor_active")
        and dofile_once("mods/noita_hideout/files/mana_reactor.lua").active(player,frame)
    local canReload=not powered and points<def.magazine and reserve>0
    -- A pending reload has not spent its reserve until the timer commits.
    if not canReload then due=nil end
    local function beginReload()
        reloadFrames=math.max(1,math.floor(def.loadFrames/(1+mastery.rank(kind)*0.02)+0.5))
        due=frame+reloadFrames
        local x,y=EntityGetTransform(player)
        GamePlaySound("data/audio/Desktop/animals.bank","animals/shotgun_cock",x,y)
    end
    local menu,hover,selecting
    if not input.enabled then heldSince,due=nil,nil
    else
        if input.pressed then heldSince=frame end
        if heldSince then
            selecting=true
            menu=frame-heldSince>=15
            if menu then
                hover=aimedMode(player)
                if not modes[hover] then hover=nil end
            end
            if not input.down then
                local selected=menu and hover or (not menu and index%#modes+1)
                if selected and selected~=index then
                    index=selected
                    ComponentSetValue2(mag,"value_float",index)
                    if points>=(modes[index].minCost or modes[index].cost) then due=nil end
                end
                menu,heldSince=false,nil
            end
        end
        if canReload and not due and not heldSince and (input.reload or points<(modes[index].minCost or modes[index].cost)) then
            beginReload()
        end
    end
    if due and frame>=due then
        due=nil
        local added=0
        local reloadedBay,reloadedEpoch
        local ok=commit(function(draft)
            local rig=draft.gearRig
            local currentGun=activeWeapon(player,input)
            if not rig or rig.id~=id or currentGun~=gun then return false,"Inventory slot changed." end
            added=math.min(def.magazine-points,rig.item.reserve)
            if added<=0 then return false,"No reserve." end
            rig.item.reserve=rig.item.reserve-added
            if EntityHasTag(gun,"nh_tactical_held") and NHTactical then
                local bay=NHTactical.activeBay()
                if bay and draft[bay] and draft[bay].item and draft[bay].item.kind==kind then
                    draft[bay].item.rounds=points+added
                    draft[bay].epoch=draft.revision+1
                    reloadedBay,reloadedEpoch=bay,draft[bay].epoch
                end
            end
            return true
        end)
        if ok then
            points,reserve=points+added,reserve-added
            ComponentSetValue2(mag,"value_int",points)
            if reloadedBay and NHTactical and NHTactical.syncEpoch then
                NHTactical.syncEpoch(reloadedBay,reloadedEpoch)
            end
            local x,y=EntityGetTransform(player)
            GamePlaySound("mods/noita_hideout/files/reload_audio/nh_reload.bank","nh_reload/complete",x,y)
            if EntityHasTag(player,"nh_rewind_armed") then
                rewind=rewind or dofile("mods/noita_hideout/files/rewind_loadout.lua")
                rewind.reloaded(s,player,gun,added,points-added)
            end
        end
    end
    local blocked=due~=nil or heldSince~=nil or not input.enabled
    if ComponentGetValue2(mag,"value_bool")~=blocked then ComponentSetValue2(mag,"value_bool",blocked) end
    local view={kind=kind,max=def.magazine,reserve=reserve,modes=modes,index=index,menu=menu,hover=hover,keyName=input.keyName,powered=powered,katana=blade and true}
    local afterUpdate
    local pureFirearm=not blade and not activeController and NHFirearms.modes.guns[kind] and EntityHasTag(gun,"nh_tactical_held") and NHTactical and NHTactical.shooter
    if activeController or (blade and input.updateKatana) or pureFirearm then
        local ctx={player=player,gun=gun,mag=mag,kind=kind,index=index,mode=modes[index],points=points,frame=frame,
            powered=powered,fireDown=input.fireDown,firePressed=input.firePressed,
            blocked=blocked or input.pressed or input.reload,
            reloading=input.enabled and not heldSince and not input.pressed and due~=nil,canMimic=input.canMimic,
            selecting=selecting,interrupt=rigChanged or input.reload}
        if blade then input.updateKatana(ctx)
        elseif pureFirearm then pureFirearm.updateHeld(ctx)
        else activeController.updateHeld(ctx) end
        local remaining=ComponentGetValue2(mag,"value_int")
        if input.onSpend and remaining<points then input.onSpend(kind,points-remaining) end
        points=remaining
        view.charge,view.mimicTarget,afterUpdate=ctx.charge,ctx.mimicTarget,ctx.afterUpdate
        if ctx.needsReload and canReload and not due then
            beginReload()
            ComponentSetValue2(mag,"value_bool",true)
        end
    end
    if ComponentGetValue2(ability,"mana")~=points then ComponentSetValue2(ability,"mana",points) end
    view.rounds,view.loading=points,due and due-frame
    view.gun=gun
    view.reloadProgress=due and (1-view.loading/reloadFrames)
    return view,afterUpdate
end
return R
