local font="data/fonts/font_small_numbers.xml"
local pixel="mods/noita_hideout/files/support_card_pixel.png"

local function cursor(player)
    if GameGetIsGamepadConnected() then
        local shooter=EntityGetFirstComponentIncludingDisabled(player,"PlatformShooterPlayerComponent")
        if shooter and ComponentGetValue2(shooter,"mHasGamepadControlsPrev") then
            local controls=EntityGetFirstComponentIncludingDisabled(player,"ControlsComponent")
            if controls then return ComponentGetValue2(controls,"mGamePadCursorInWorld") end
        end
    end
    return DEBUG_GetMouseWorld()
end

local function widget(gui,z)
    GuiOptionsAddForNextWidget(gui,GUI_OPTION.NonInteractive)
    GuiOptionsAddForNextWidget(gui,GUI_OPTION.NoPositionTween)
    GuiZSetForNextWidget(gui,z)
end

return function(gui,player,ammo,support,sw,sh,tactical)
    if tactical and tactical.active then return end
    if ammo and ammo.menu or support and (support.menu or support.call and support.call.phase=="aim") then return end
    local held=NHNative.held(player)
    if not held then return end
    local label,progress
    if ammo and ammo.gun==held then
        label=ammo.powered and "∞" or tostring(ammo.rounds)
        progress=ammo.reloadProgress
    elseif EntityHasTag(held,"nh_support_weapon") then
        local item=EntityGetFirstComponentIncludingDisabled(held,"ItemComponent")
        local rounds=item and ComponentGetValue2(item,"uses_remaining")
        if not rounds or rounds<=0 then return end
        label=tostring(rounds)
    else return end

    local wx,wy=cursor(player)
    local cx,cy,cw,ch=GameGetCameraBounds()
    if not wx or not wy or cw<=0 or ch<=0 then return end
    local mx,my=(wx-cx)*sw/cw,(wy-cy)*sh/ch
    if mx<0 or mx>sw or my<0 or my>sh then return end
    local tw,th=GuiGetTextDimensions(gui,label,1,2,font,true)
    local w=math.max(tw+4,progress and 20 or 0)
    local h=th+2+(progress and 3 or 0)
    local x=math.floor(mx+6+w<=sw and mx+6 or mx-6-w)
    local y=math.floor(my+5+h<=sh and my+5 or my-5-h)
    widget(gui,-80)
    GuiColorSetForNextWidget(gui,0.09,0.075,0.06,1)
    GuiImage(gui,7830,x,y,pixel,0.78,w,h)
    widget(gui,-81)
    GuiText(gui,x+2,y+1,label,1,font,true)
    if progress then
        local width=w-4
        widget(gui,-81)
        GuiColorSetForNextWidget(gui,0.42,0.38,0.31,1)
        GuiImage(gui,7831,x+2,y+h-3,pixel,1,width,2)
        local filled=math.floor(width*progress+0.5)
        if filled>0 then
            widget(gui,-82)
            GuiColorSetForNextWidget(gui,1,0.82,0.40,1)
            GuiImage(gui,7832,x+2,y+h-3,pixel,1,filled,2)
        end
    end
end
