local root="mods/noita_hideout/files/"
local mastery=dofile(root.."weapon_mastery.lua")
local effects=dofile(root.."mastery_effects.lua")
local K=NHKatanas or dofile(root.."katanas.lua")
local combat=dofile(root.."katana_combat.lua")
local fields=dofile(root.."katana_field.lua")
local resources=dofile(root.."katana_resources.lua")
local rewards=dofile(root.."katana_rewards.lua")
local loot=dofile(root.."loot_bonuses.lua")
local visual=dofile(root.."katana_visual.lua")
local fx=dofile(root.."katana_fx.lua")
local movement=dofile(root.."katana_movement.lua")
local buttons=dofile(root.."katana_input.lua")
local shoot=dofile(root.."bow/shoot.lua")
local M={}
local takeoffMultiplier=1.25
local slayingTag="nh_dragon_slaying"
local current,input,serial=nil,nil,0
local function first(id,kind,tag)
    if tag then return EntityGetFirstComponentIncludingDisabled(id,kind,tag) end
    return EntityGetFirstComponentIncludingDisabled(id,kind)
end
local function network(name,...)
    if CrossCall and ModIsEnabled("quant.ew") and GlobalsGetValue("nh_ew.status","")~="" then CrossCall(name,...) end
end
local function clock(player)
    return first(player,"VariableStorageComponent","nh_katana_clock")
        or EntityAddComponent2(player,"VariableStorageComponent",{_tags="nh_katana_clock"})
end
local function cooldown(player,untilFrame)
    local c=clock(player)
    if c then ComponentSetValue2(c,"value_int",untilFrame) end
end
local function ready(player,frame)
    local c=clock(player)
    return c and frame>=ComponentGetValue2(c,"value_int")
end
local function guard(player,untilFrame)
    if not player or not EntityGetIsAlive(player) then return end
    local c=first(player,"VariableStorageComponent","nh_katana_dash_guard")
    if not c and untilFrame>0 then c=EntityAddComponent2(player,"VariableStorageComponent",{_tags="nh_katana_dash_guard"}) end
    if c then ComponentSetValue2(c,"value_int",untilFrame) end
end
local function slayingRemaining(player,frame)
    local timer=first(player,"VariableStorageComponent",slayingTag)
    local left=timer and ComponentGetValue2(timer,"value_int")-frame
    if left and left>0 then return left end
end
local function leaveField()
    if not current or not current.field then return end
    if current.slaying and EntityGetIsAlive(current.player) then
        loot.deactivate(current.player,"dragon_king_plunder")
        local ended=math.min(GameGetFrameNum(),current.fieldEnd)
        ComponentSetValue2(current.slaying,"value_int",ended+(current.slayingTail or K.types.dragon_king.slayingFrames))
        ComponentSetValue2(current.slaying,"value_bool",false)
        current.slaying=nil
    end
    movement.release(current.player)
    fields.cancel(current.field)
    network("ew_hideout_katana_field",current.fieldToken,0,0,0,0)
    current.field,current.fieldToken,current.fieldEnd=nil,nil,nil
    if current.attack and current.attack.plunder then current.attack=nil end
end
local function leaveShortField()
    if not current or not current.shortField then return end
    fields.cancel(current.shortField)
    network("ew_hideout_katana_field",current.shortToken,0,0,0,0)
    current.shortField,current.shortToken,current.shortEnd=nil,nil,nil
end
local function restricted()
    return current and current.field and not K.types[current.kind].freeMovement
end
local function stopFlurry(c)
    if not c or not c.flurry then return end
    c.flurry=nil
    if c.attack and c.attack.flurry then c.attack=nil end
    movement.sprint(c.player,false)
end
local function cancel()
    stopFlurry(current)
    leaveShortField()
    leaveField()
    if current then guard(current.player,0);visual.reset(current.player) end
    current=nil
end
function M.reset(saved)
    cancel()
    input=nil
    visual.reset()
    movement.reset()
    if saved then
        for _,field in ipairs(EntityGetWithTag("nh_katana_field") or {}) do fields.cancel(field) end
    end
end
local function suppress(c)
    for _,key in ipairs({"Fire","Fire2","Throw","LeftClick","RightClick"}) do
        ComponentSetValue2(c,"mButtonDown"..key,false)
        ComponentSetValue2(c,"mButtonFrame"..key,-1)
    end
    ComponentSetValue2(c,"mButtonDownDelayLineFire",0)
    ComponentSetValue2(c,"mButtonDownDelayLineThrow",0)
    ComponentSetValue2(c,"mButtonDownDelayLineFire2",0)
end
local function heldWeapon(player)
    if NHTactical and NHTactical.isActive() then return NHTactical.activeWeapon(player) end
    return NHNative.held(player)
end

-- Capture before vanilla item use or another UI handler consumes the buttons.
function M.capture(player,blocked,tacticalCaptured)
    -- Polymorph can preserve a slowed original body while replacing the active player.
    -- Clean its serialized multiplier when that body returns without its old field.
    if player and (not current or current.player~=player or not current.field) then
        movement.release(player)
        -- A saved or polymorphed body can return after the field controller was lost.
        local timer=first(player,"VariableStorageComponent",slayingTag)
        if timer and ComponentGetValue2(timer,"value_bool") then
            loot.deactivate(player,"dragon_king_plunder")
            ComponentSetValue2(timer,"value_bool",false)
        end
    end
    if player and (not current or current.player~=player or not current.flurry) and EntityHasTag(player,"nh_katana_sprint") then
        movement.sprint(player,false)
    end
    local weapon=player and heldWeapon(player)
    local kind=weapon and K.kind(weapon)
    if not kind then cancel();input=nil;return false end
    local c=first(player,"ControlsComponent")
    if not c then cancel();input=nil;return true end
    local equipped=not current or current.player~=player or current.weapon~=weapon
    if equipped then
        cancel()
        current={player=player,weapon=weapon,kind=kind,buttons={}}
        K.ensureBuiltInAction(weapon,kind)
        guard(player,0)
    end
    if tacticalCaptured then
        input={
            left=tacticalCaptured.fireDown==true,
            right=tacticalCaptured.rightDown==true,
            mouseLeft=tacticalCaptured.mouseLeft==true,
            leftPress=tacticalCaptured.firePressed==true,
            rightPress=tacticalCaptured.rightPressed==true,
            heldAtEquip=(tacticalCaptured.fireDown or tacticalCaptured.rightDown or tacticalCaptured.mouseLeft or tacticalCaptured.mouseRight)==true,
        }
    else
        input=buttons.sample(current.buttons,c,GameGetFrameNum())
    end
    input.player,input.weapon,input.blocked,input.frame=player,weapon,blocked,GameGetFrameNum()
    if equipped then current.release=input.heldAtEquip end
    if blocked then
        stopFlurry(current)
        leaveShortField()
        leaveField()
        current.attack,current.charge=nil,nil
        current.release=input.heldAtEquip
        guard(player,0)
    end
    if restricted() and not blocked then movement.apply(player) end
    if not blocked then suppress(c) end
    return true
end

local function aim(player,preferMouse)
    local x,y,_,facing=EntityGetTransform(player)
    local dx,dy=NHProducts.aim(player,x,y-4,preferMouse)
    if not dx or dx*dx+dy*dy<0.0001 then dx,dy=facing and facing<0 and -1 or 1,0 end
    local length=math.sqrt(dx*dx+dy*dy)
    return x,y,dx/length,dy/length
end
local function token(player,frame)
    serial=serial+1
    return "nh_katana/"..player.."/"..frame.."/"..serial
end
local function boostAttack(player,a,frame)
    a.rank=mastery.rank(a.kind)
    a.damage=a.damage*(1+a.rank/10)
    if a.kind=="dragon_king" then
        a.slaying=slayingRemaining(player,frame)~=nil
    end
    local aura=first(player,"VariableStorageComponent","nh_katana_aura")
    if aura and ComponentGetValue2(aura,"value_int")>frame then
        a.damage=a.damage*K.aura.damageMult
        a.distance=a.distance*2
        a.empowered=true
    end
end
local function slash(player,def,frame,heavy,plunder,preferMouse,autoX,autoY)
    local x,y,dx,dy=aim(player,preferMouse)
    if autoX then dx,dy=autoX,autoY end
    local prefix=heavy and "heavy" or "quick"
    local a={token=token(player,frame),kind=current.kind,damage=def[prefix.."Damage"],width=def[prefix.."Width"],
        reach=def[prefix.."Reach"],fxReach=def[prefix.."FxReach"],distance=def[prefix.."Lunge"],
        lungeFrames=def[prefix.."LungeFrames"],duration=def[prefix.."Frames"],start=frame,dx=dx,dy=dy,hit={},plunder=plunder==true}
    if plunder and not def.freeMovement then a.distance=a.distance*movement.factor end
    a.burst=heavy and def.heavyBurst or nil
    a.flurry=autoX~=nil
    boostAttack(player,a,frame)
    current.attack=a
    cooldown(player,frame+(plunder and 6 or def[prefix.."Cooldown"]))
    GamePlaySound("data/audio/Desktop/player.bank","player/throw",x,y)
end
local function apply(player,a,x,y,handX,handY,showFx)
    local tipX,tipY=handX+a.dx*a.reach,handY+a.dy*a.reach
    local event={token=a.token,kind=a.kind,x1=x,y1=y,x2=tipX,y2=tipY,width=a.width,damage=a.damage,
        fxX=handX,fxY=handY,fxReach=a.fxReach,plunder=a.plunder==true,showFx=showFx,levelTakeoff=a.levelTakeoff,
        burst=a.burst,rank=a.rank,empowered=a.empowered,slaying=a.slaying}
    local hits=combat.apply(player,event,a.hit)
    network("ew_hideout_katana_attack",event)
    local angle,scale,flip=math.atan2(a.dy,a.dx),a.fxReach/64,a.dx<0 and -1 or 1
    if showFx then a.fx=fx.spawn(handX,handY,angle,a.kind,scale,flip)
    elseif a.fx then fx.follow(a.fx,handX,handY,angle,scale,flip) end
    if hits>0 and not a.sounded then
        GamePlaySound("data/audio/Desktop/player.bank","player/kick",tipX,tipY)
        a.sounded=true
    end
end
local function dash(player,def,frame,preferMouse)
    local x,y,dx,dy=aim(player,preferMouse)
    current.attack={token=token(player,frame),kind=current.kind,start=frame,duration=def.dashFrames,lungeFrames=def.dashFrames,
        distance=def.dashDistance,reach=def.dashReach,fxReach=def.dashFxReach,dx=dx,dy=dy,hit={},
        width=def.dashWidth,damage=def.dashDamage,guarded=true}
    boostAttack(player,current.attack,frame)
    cooldown(player,frame+def.dashFrames+def.dashCooldown)
    guard(player,frame+def.dashFrames)
    GamePlaySound("data/audio/Desktop/player.bank","player/throw",x,y)
    return true
end
-- One ordinary press owns one charge. Its trigger policy belongs to the
-- weapon; the lifetime of an active Blade Mode belongs to the field entity.
local function startField(c,def,frame,fixedDuration,short,pay)
    local field,duration=fields.activate(c.player,{radius=K.zandatsu.radius,duration=fixedDuration,weapon=c.weapon},pay)
    if not field then return end
    local id=token(c.player,frame)
    if short then
        c.shortField,c.shortToken,c.shortEnd=field,id,frame+duration
    else
        c.field,c.fieldToken,c.fieldEnd=field,id,frame+duration
        if not def.freeMovement then movement.apply(c.player) end
    end
    local x,y=EntityGetTransform(field)
    network("ew_hideout_katana_field",id,x,y,K.zandatsu.radius,duration)
    if not short then GamePlaySound("data/audio/Desktop/projectiles.bank","player_projectiles/kantele/a/create",x,y) end
end

local function maintainField(c,field,id,deadline,frame)
    if not fields.active(field) then return false end
    local x,y=EntityGetTransform(field)
    local px,py=EntityGetTransform(c.player)
    if (px-x)^2+(py-y)^2>K.zandatsu.radius^2 then return false end
    if frame%15==0 then network("ew_hideout_katana_field",id,x,y,K.zandatsu.radius,deadline-frame) end
    return true
end

local function bladeMode(c,def,frame)
    if input.rightPress then
        leaveField()
        c.release=true
        return
    end
    if not def.freeMovement then movement.apply(c.player) end
    if input.left and ready(c.player,frame) then slash(c.player,def,frame,false,true) end
end

local function spendTechnique(c,mode,act)
    local ammo=c.ammo
    if not ammo or ammo.reloading then return false end
    local points=ComponentGetValue2(ammo.mag,"value_int")
    if points<mode.cost then ammo.needsReload=true;return false end
    if act and not act() then return false end
    ComponentSetValue2(ammo.mag,"value_int",points-mode.cost)
    return true
end

local function technique(c,def,charge,frame)
    local mode=c.ammo and c.ammo.mode
    local full=mode and frame-charge.start>=mode.chargeFrames
    if not input.left then
        c.charge=nil
        if not full then slash(c.player,def,frame,false,false,charge.mouse);return end
        if charge.loading then return end
        if mode.id=="dart" then
            spendTechnique(c,mode,function()
                local x,y,dx,dy=aim(c.player,charge.mouse)
                local factor=mastery.factor(c.kind)
                local function configure(id) effects.remember(id,factor) end
                local fired=shoot.volley(c.player,root.."projectiles/sedative_dart.xml",x+dx*5,y-4+dy*5,dx,dy,300,1,0,configure,true)
                if fired then GamePlaySound("data/audio/Desktop/player.bank","player/throw",x,y) end
                return fired
            end)
        elseif mode.id=="empower" then
            spendTechnique(c,mode,function()
                local aura=first(c.player,"VariableStorageComponent","nh_katana_aura")
                    or EntityAddComponent2(c.player,"VariableStorageComponent",{_tags="nh_katana_aura"})
                if not aura or aura==0 then return false end
                ComponentSetValue2(aura,"value_int",frame+math.floor(mode.duration*mastery.factor(c.kind)+0.5))
                local x,y=EntityGetTransform(c.player)
                GamePlaySound("data/audio/Desktop/projectiles.bank","player_projectiles/kantele/a/create",x,y)
                return true
            end)
        elseif mode.id=="draw" then
            spendTechnique(c,mode,function()
                local x,y=EntityGetTransform(c.player)
                local blast=EntityLoad(root.."katana_draw_blast.xml",x,y-4)
                local shot=blast and blast~=0 and first(blast,"ProjectileComponent")
                if not shot then
                    if blast and blast~=0 then EntityKill(blast) end
                    return false
                end
                effects.projectile(shot,mastery.factor(c.kind))
                ComponentSetValue2(shot,"mWhoShot",c.player)
                return dash(c.player,def,frame,charge.mouse)
            end)
        elseif mode.id==def.heavyBurst and spendTechnique(c,mode) then slash(c.player,def,frame,true,false,charge.mouse) end
    elseif full and mode.id=="flurry" then
        c.charge=nil
        if not charge.loading and spendTechnique(c,mode) then
            c.flurry=frame+mode.interval
            movement.sprint(c.player,true)
        end
    end
end

local function maintainFlurry(c,def,frame)
    local mode=c.ammo and c.ammo.mode
    if not input.left or not mode or mode.id~="flurry" then stopFlurry(c);return end
    if frame>=c.flurry then
        if not spendTechnique(c,mode) then stopFlurry(c);return end
        c.flurry=frame+mode.interval
    end
    movement.sprint(c.player,true)
    if not c.attack and ready(c.player,frame) then
        local dx,dy=combat.flurryAim(c.player,def.quickReach)
        if dx then slash(c.player,def,frame,false,false,false,dx,dy) end
    end
end

local function primary(c,def,charge,frame)
    if def.modes then technique(c,def,charge,frame);return end
    local full=frame-charge.start>=def.chargeFrames
    if not input.left then
        c.charge=nil
        if def.chargeAttack=="stasis_dash" and full then
            leaveShortField()
            dash(c.player,def,frame,charge.mouse)
        else
            slash(c.player,def,frame,false,false,charge.mouse)
        end
    elseif def.chargeAttack=="stasis_dash" and full and not charge.opened then
        charge.opened=true
        startField(c,def,frame,def.shortStasisFrames,true,function() return true end)
    end
end

local function payRelic(c,def,frame,state)
    local tail=math.floor((def.slayingFrames or 0)*mastery.factor(c.kind)+0.5)
    local function pay() return resources.spendDurability(state,c.player,c.weapon) end
    if not def.slayingFrames then return pay() end
    local timer=first(c.player,"VariableStorageComponent",slayingTag)
        or EntityAddComponent2(c.player,"VariableStorageComponent",{_tags=slayingTag})
    if not timer or timer==0 or not loot.activate(c.player,"dragon_king_plunder",pay) then return false end
    c.slaying,c.slayingTail=timer,tail
    ComponentSetValue2(timer,"value_int",frame+tail)
    ComponentSetValue2(timer,"value_bool",true)
    return true
end

local function ordinary(c,def,frame,state,commit)
    if not c.charge then
        if input.leftPress then c.charge={hand="left",start=frame,mouse=input.mouseLeft,loading=c.ammo and c.ammo.reloading}
        elseif input.rightPress then c.charge={hand="right",start=frame} end
    end
    local charge=c.charge
    if not charge then return end
    -- A fresh hold may begin during recovery. Releasing it during recovery
    -- discards it, so a tap cannot unexpectedly fire after the cooldown.
    if c.attack or not ready(c.player,frame) then
        if (charge.hand=="left" and not input.left) or (charge.hand=="right" and not input.right) then c.charge=nil end
        return
    end
    if charge.hand=="left" then
        primary(c,def,charge,frame)
    elseif not input.right then
        c.charge=nil
    elseif frame-charge.start>=K.zandatsu.chargeFrames then
        c.charge=nil
        startField(c,def,frame,def.plunderDurationFrames,false,function()
            if def.durability then return payRelic(c,def,frame,state) end
            local paid,points=resources.spend(c.player,c.weapon,commit,K.zandatsu.shieldCostFraction)
            if not paid then return false end
            return true,math.max(1,math.floor(points*60/K.zandatsu.shieldPointsPerSecond+0.5))
        end)
    end
end

-- Limit only displacement supplied by the swing. Walking out of the fixed
-- field still ends Blade Mode. Leave a subpixel margin for native float transforms.
local function fieldStep(field,x,y,dx,dy,distance)
    local cx,cy=EntityGetTransform(field)
    local ox,oy=x-cx,y-cy
    local radius=K.zandatsu.radius
    if (ox+dx*distance)^2+(oy+dy*distance)^2<=(radius-0.125)^2 then return distance end
    local along=ox*dx+oy*dy
    local exitDistance=math.sqrt(math.max(0,along*along+radius*radius-ox*ox-oy*oy))-along
    return math.min(distance,math.max(0,exitDistance-0.125))
end

local function groundTakeoff(c,a,motion,x,y)
    if not motion or not ComponentGetValue2(motion,"is_on_ground") then return end
    local platform=first(c.player,"CharacterPlatformingComponent")
    local jumpY=platform and ComponentGetValue2(platform,"jump_velocity_y")
    if not jumpY or jumpY>=0 then return end
    local lift=-jumpY*takeoffMultiplier
    local forward=(ComponentGetValue2(platform,"jump_velocity_x") or 0)*takeoffMultiplier
    if c.field then
        -- The field already drives its own horizontal stride. Reserve room
        -- for that stride and for the ballistic rise inside its fixed rim.
        local cx,cy=EntityGetTransform(c.field)
        local room=K.zandatsu.radius-math.sqrt((x-cx)^2+(y-cy)^2)-a.distance-1
        local gravity=ComponentGetValue2(platform,"pixel_gravity") or 0
        if room<=0 or gravity<=0 then return end
        lift=math.min(lift,math.sqrt(2*gravity*room))
        forward=0
    end
    if a.dy>0 then
        -- Swing down while jumping forward. Keep the original aim on the
        -- blade and spend only the horizontal part of the stride.
        a.levelTakeoff=true
        a.distance=a.distance*math.abs(a.dx)
    end
    return forward*a.dx,-lift
end

local function advanceAttack(c,a,frame)
    local player=c.player
    local x,y,rotation,sx,sy=EntityGetTransform(player)
    local fromX,fromY=x,y
    local tx,ty=x,y
    local tick=frame-a.start+1
    local blocked=false
    if tick<=a.lungeFrames then
        local motion=first(player,"CharacterDataComponent")
        local jumpX,jumpY
        if tick==1 then jumpX,jumpY=groundTakeoff(c,a,motion,x,y) end
        local driveX,driveY=a.dx,a.dy
        if a.levelTakeoff then driveX,driveY=a.dx<0 and -1 or 1,0 end
        -- Linearly increasing steps sum to the configured travel distance.
        local distance=a.distance*2*tick/(a.lungeFrames*(a.lungeFrames+1))
        -- Native physics may have already delivered some of this step since
        -- PostUpdate. Include that travel in the sweep and only drive the rest.
        if a.lastX then
            local dx,dy=x-a.lastX,y-a.lastY
            local drift=math.min(distance/a.drivePerPixel,a.nativeStep,math.max(0,dx*a.moveX+dy*a.moveY))
            if dx*dx+dy*dy<=(distance+8)^2 then
                fromX,fromY=x-drift*a.moveX,y-drift*a.moveY
                distance=distance-drift*a.drivePerPixel
            end
            a.lastX=nil
        end
        local moved,offsetX,offsetY
        tx,ty,moved,offsetX,offsetY=combat.safeStep(x,y,driveX,driveY,distance)
        blocked=moved+0.000001<distance
        if c.field and moved>0 then
            local vx,vy=tx-x,ty-y
            local travel=math.sqrt(vx*vx+vy*vy)
            if travel>0 then
                local inside=fieldStep(c.field,x,y,vx/travel,vy/travel,travel)
                if inside<travel then
                    -- The straight chord to the field rim may cut through a
                    -- ledge that the original two-leg movement went around.
                    tx,ty=combat.safeStep(x,y,vx/travel,vy/travel,inside,true)
                end
            end
        end
        if moved>0 then EntitySetTransform(player,tx,ty,rotation or 0,sx or 1,sy or 1) end
        if motion and not c.field then
            local vx,vy=ComponentGetValue2(motion,"mVelocity")
            if blocked then
                -- A diagonal thrust into a floor must not cancel running
                -- speed or turn it into an upward bounce (and vice versa).
                if vx*driveX>0 and select(3,combat.safeStep(tx,ty,vx>0 and 1 or -1,0,2,true))<2 then vx=0 end
                if vy*driveY>0 and select(3,combat.safeStep(tx,ty,0,vy>0 and 1 or -1,2,true))<2 then vy=0 end
                ComponentSetValue2(motion,"mVelocity",vx,vy)
            else
                local dx,dy=tx-fromX-(offsetX or 0),ty-fromY-(offsetY or 0)
                local travel=math.sqrt(dx*dx+dy*dy)
                if travel>0 then
                    dx,dy=dx/travel,dy/travel
                    -- Hand a fifth of the swept speed to native movement, up
                    -- to 180 px/s. Native drag controls the end of the swing.
                    local speed=math.min(180,travel*60*0.2)
                    local add=math.max(0,speed-vx*dx-vy*dy)
                    ComponentSetValue2(motion,"mVelocity",vx+dx*add,vy+dy*add)
                    a.lastX,a.lastY,a.moveX,a.moveY,a.nativeStep=tx,ty,dx,dy,speed/60
                    -- While sliding, one horizontal or vertical pixel can
                    -- consume more than one pixel of the aimed drive.
                    a.drivePerPixel=math.max(1,
                        math.abs(driveX)>0.000001 and math.abs(dx/driveX) or 0,
                        math.abs(driveY)>0.000001 and math.abs(dy/driveY) or 0)
                end
            end
        end
        if jumpY then
            local vx,vy=ComponentGetValue2(motion,"mVelocity")
            if not blocked and (tx-x)*jumpX>0 then
                vx=jumpX>0 and math.max(vx,jumpX) or math.min(vx,jumpX)
            end
            ComponentSetValue2(motion,"mVelocity",vx,math.min(vy,jumpY))
        end
    end
    -- The whole path from the previous hand to the new blade tip is one
    -- capsule. Terrain checks and the hit set apply to this one swing.
    apply(player,a,fromX,fromY-4,tx,ty-4,tick==1)
    if a.guarded and (blocked or tick>=a.duration) then
        guard(player,0)
        a.guarded=false
    end
    if tick>=a.duration then c.attack=nil end
    return math.atan2(a.dy,a.dx),0.08*math.sin(math.pi*tick/(a.duration+1))*(a.dx<0 and -1 or 1)
end

function M.update(state,player,commit,enabled,ammo)
    if player then rewards.claim(state,player,commit) end
    if not current or not input then return end
    local c=current
    -- Noita advances GameGetFrameNum between PreUpdate and PostUpdate.
    local inputAge=GameGetFrameNum()-input.frame
    if not player or c.player~=player or not EntityGetIsAlive(player) or heldWeapon(player)~=c.weapon
        or input.weapon~=c.weapon or inputAge<0 or inputAge>1 then cancel();return end
    local dm=first(player,"DamageModelComponent")
    if not dm or ComponentGetValue2(dm,"hp")<=0 then cancel();return end
    local frame=GameGetFrameNum()
    local def=K.types[c.kind]
    c.ammo=ammo
    if input.blocked or not enabled then
        stopFlurry(c)
        leaveShortField()
        leaveField()
        c.attack,c.charge=nil,nil
        c.release=input.heldAtEquip
        guard(player,0)
        if EntityHasTag(c.weapon,"nh_tactical_held") then
            visual.reset(player)
        else
            visual.pose(player,c.weapon,c.kind,frame)
        end
        return
    end
    if ammo and (ammo.selecting or ammo.interrupt) then
        stopFlurry(c)
        c.charge=nil
        c.release=input.heldAtEquip
    end
    local suppressInput=c.release or (ammo and ammo.selecting)
    if c.release then c.release=input.heldAtEquip end
    if c.shortField and not maintainField(c,c.shortField,c.shortToken,c.shortEnd,frame) then leaveShortField() end
    if c.field then
        if maintainField(c,c.field,c.fieldToken,c.fieldEnd,frame) then
            if c.slaying then ComponentSetValue2(c.slaying,"value_int",frame+(c.slayingTail or def.slayingFrames)) end
            if not suppressInput then bladeMode(c,def,frame) end
        else leaveField(); c.release=input.left or input.right end
    elseif not suppressInput then
        if not c.flurry then ordinary(c,def,frame,state,commit) end
        if c.flurry then maintainFlurry(c,def,frame) end
    end
    local angle,kick
    if c.attack then angle,kick=advanceAttack(c,c.attack,frame) end
    local charge=c.charge
    local preparing=charge and charge.hand=="right"
    local chargeFrames=preparing and K.zandatsu.chargeFrames or (ammo and ammo.mode.chargeFrames or def.chargeFrames)
    local progress=charge and math.min(1,(frame-charge.start)/chargeFrames)
    local flash=ammo and ammo.mode.id=="draw" and charge and charge.hand=="left" and not charge.loading and progress==1
    visual.pose(player,c.weapon,c.kind,frame,{angle=angle,handKick=kick,flash=flash})
    local item=def.durability and first(c.weapon,"ItemComponent")
    local aura=first(player,"VariableStorageComponent","nh_katana_aura")
    local auraLeft=aura and ComponentGetValue2(aura,"value_int")-frame
    return {kind=c.kind,charge=progress,chargeFrames=chargeFrames,preparing=preparing,plunder=c.field and math.max(0,c.fieldEnd-frame),
        slaying=def.slayingFrames and slayingRemaining(player,frame),
        flurry=c.flurry~=nil,aura=auraLeft and auraLeft>0 and auraLeft,
        stasis=c.shortField and math.max(0,c.shortEnd-frame),remaining=item and ComponentGetValue2(item,"uses_remaining")}
end
return M
