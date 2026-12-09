local gui
local bars = dofile("mods/noita_hideout/files/world_status_bar.lua")
local mouse_x, mouse_y

local function aiming_at(x, y, width, height)
    return mouse_x >= x and mouse_x <= x + width and mouse_y >= y and mouse_y <= y + height
end

local function clock(seconds)
    return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function rect(id, x, y, width, height, r, g, b, alpha, z)
    bars.rect(gui,id,x,y,width,height,r,g,b,alpha,z)
end

local function station_bar(id, x, y, width, height, label, fill, r, g, b)
    local bar = math.max(32, width)
    if aiming_at(x - bar/2 - 2, y - height - 7, bar + 4, height + 8) then return end
    bars.draw(gui,id,x,y,bar,label,width,height,fill,r,g,b)
end

local function draw_sites(stations, containers, sw, sh, chinese, left, top, width, height)
    local rigs = EntityGetWithTag("cycle_storm_rig") or {}
    local wells = EntityGetWithTag("cycle_storm_well") or {}
    local scs = containers and (EntityGetWithTag("nh_supply_container") or {}) or {}
    if #rigs == 0 and #wells == 0 and #scs == 0 then return end
    local frame = GameGetFrameNum()
    for i, rig in ipairs(rigs) do
        local rx, ry = EntityGetTransform(rig)
        local x = (rx - left) * sw / width
        local y = (ry - 28 - top) * sh / height
        if x >= 0 and x <= sw and y >= 0 and y <= sh then
            local active, fill, seconds, count = stations.rigProgress(rig, frame)
            local label = chinese and "待启动" or "Idle"
            if active then
                label = string.format(chinese and "钻探中 %ds · 已出%d罐" or "Drilling %ds · %d out", seconds, count)
            end
            local tw, th = GuiGetTextDimensions(gui, label, 0.8)
            station_bar(100 + i * 3, x, y, tw, th, label, fill, 0.94, 0.39, 0.25)
        end
    end
    for i, well in ipairs(wells) do
        local wx, wy = EntityGetTransform(well)
        local x = (wx - left) * sw / width
        if x >= 0 and x <= sw and wy >= top then
            local fill, seconds, tower_height = stations.wellProgress(well, frame)
            if fill and fill > 0 and wy - tower_height < top + height then
                local label = (chinese and "气塔剩余 " or "Gas tower · ") .. clock(seconds)
                local tw, th = GuiGetTextDimensions(gui, label, 0.8)
                -- From the base of the tower its roof can be above the camera.
                local y = math.max(th + 8, (wy - tower_height - 3 - top) * sh / height)
                local margin = math.max(32, tw)/2 + 2
                x = math.max(margin, math.min(sw-margin, x))
                station_bar(100 + (#rigs + i) * 3, x, y, tw, th, label, fill, 0.38, 0.76, 1)
            end
        end
    end
    for i, sc in ipairs(scs) do
        local sx, sy = EntityGetTransform(sc)
        local x = (sx - left) * sw / width
        local y = (sy - 46 - top) * sh / height
        if x >= -24 and x <= sw + 24 and y >= -12 and y <= sh + 12 then
            local unlocking, fill, seconds, def = containers.unlockProgress(sc, frame)
            if unlocking and def then
                local label = string.format(chinese and "%s 解锁 %ds" or "%s %ds", chinese and def.shortZh or def.shortEn, seconds)
                local tw, th = GuiGetTextDimensions(gui, label, 0.8)
                local c = def.color or { 1, 0.8, 0.3 }
                station_bar(240 + i * 3, math.max(tw/2 + 4, math.min(sw - tw/2 - 4, x)), math.max(th + 8, y), tw, th, label, fill, c[1], c[2], c[3])
            end
        end
    end
end

local site_styles = {
    ship = { zh = "飞艇", en = "Ship", steelZh = "钢铁舰队", steelEn = "Fleet", color = { 1.00, 0.84, 0.36 } },
    well = { zh = "气塔", en = "Tower", color = { 0.38, 0.78, 1.00 } },
    rig  = { zh = "油钻", en = "Rig",   color = { 0.96, 0.44, 0.28 } },
}
local dir_arrows = { ">", "v>", "v", "<v", "<", "<^", "^", "^>" }
local scan_rows, next_scan = {}, 0

-- DMZ / Helldivers style screen-edge tactical beacons & on-screen diamond lock brackets.
local function draw_scan(locations, containers, sw, sh, left, top, cw, ch, chinese)
    local frame = GameGetFrameNum()
    local visible = locations.radarVisible and locations.radarVisible(frame) or (locations.active and locations.active(frame))
    if not visible then next_scan = 0; return nil end
    local player = (EntityGetWithTag("player_unit") or {})[1]
    if not player then return nil end
    local px, py = EntityGetTransform(player)
    if frame >= next_scan or frame < next_scan - 15 then
        scan_rows = locations.allActive and locations.allActive(px, py, frame, locations.radius) or locations.nearby(px, py, frame)
        next_scan = frame + 15
    end
    if #scan_rows == 0 then return nil end
    local isPulseOnly = not locations.active(frame)
    local pulseAlpha = isPulseOnly and math.min(1, (locations.pulseRemaining(frame) or 0) / 90) or 1
    local hoveredTip
    local placed = {}
    local maxShown = math.min(#scan_rows, 10)
    local cx, cy = sw * 0.5, sh * 0.5
    local marginX, marginY = 18, 18
    for i = 1, maxShown do
        local site = scan_rows[i]
        local cdef = site.kind == "container" and containers and containers.structures[site.variant]
        local st = site_styles[site.kind]
        local col = (cdef and cdef.color) or (st and st.color) or { 1.0, 0.84, 0.40 }
        local shortName
        if cdef then
            shortName = chinese and cdef.shortZh or cdef.shortEn
        elseif site.kind == "ship" and site.layout == "steel" then
            shortName = chinese and st.steelZh or st.steelEn
        elseif st then
            shortName = chinese and st.zh or st.en
        else
            shortName = site.kind
        end
        local dist = math.floor(math.sqrt(site.d or ((site.x - px)^2 + (site.y - py)^2)) + 0.5)
        local sx = (site.x - left) * sw / cw
        local sy = (site.y - 16 - top) * sh / ch
        local onScreen = sx >= 18 and sx <= sw - 18 and sy >= 18 and sy <= sh - 24
        local baseId = 500 + i * 16
        if onScreen then
            -- Sleek on-screen diamond bracket frame
            local r = 7
            rect(baseId + 1, sx - r, sy - r, 4, 1, col[1], col[2], col[3], 0.92 * pulseAlpha, -12)
            rect(baseId + 2, sx - r, sy - r, 1, 4, col[1], col[2], col[3], 0.92 * pulseAlpha, -12)
            rect(baseId + 3, sx + r - 3, sy - r, 4, 1, col[1], col[2], col[3], 0.92 * pulseAlpha, -12)
            rect(baseId + 4, sx + r, sy - r, 1, 4, col[1], col[2], col[3], 0.92 * pulseAlpha, -12)
            rect(baseId + 5, sx - r, sy + r, 4, 1, col[1], col[2], col[3], 0.92 * pulseAlpha, -12)
            rect(baseId + 6, sx - r, sy + r - 3, 1, 4, col[1], col[2], col[3], 0.92 * pulseAlpha, -12)
            rect(baseId + 7, sx + r - 3, sy + r, 4, 1, col[1], col[2], col[3], 0.92 * pulseAlpha, -12)
            rect(baseId + 8, sx + r, sy + r - 3, 1, 4, col[1], col[2], col[3], 0.92 * pulseAlpha, -12)
            local lbl = shortName .. " " .. dist
            local lw, lh = GuiGetTextDimensions(gui, lbl, 0.72)
            local lx = math.max(4, math.min(sw - lw - 4, sx - lw * 0.5))
            local ly = math.min(sh - lh - 4, sy + r + 3)
            rect(baseId + 9, lx - 2, ly - 1, lw + 4, lh + 2, 0.04, 0.07, 0.11, 0.78 * pulseAlpha, -11)
            GuiZSetForNextWidget(gui, -13)
            GuiColorSetForNextWidget(gui, col[1], col[2], col[3], pulseAlpha)
            GuiText(gui, lx, ly, lbl, 0.72)
        else
            -- Clamped screen-edge tactical beacon pill
            local dx, dy = sx - cx, sy - cy
            if math.abs(dx) < 0.001 and math.abs(dy) < 0.001 then dy = -1 end
            local arrowIdx = math.floor(math.atan2(dy, dx) * 4 / math.pi + 0.5) % 8 + 1
            local arrow = dir_arrows[arrowIdx]
            local lbl = string.format("%s %s %d", arrow, shortName, dist)
            local lw, lh = GuiGetTextDimensions(gui, lbl, 0.72)
            local pw, ph = lw + 8, lh + 3
            local halfW = sw * 0.5 - marginX - pw * 0.5
            local halfH = sh * 0.5 - marginY - ph * 0.5
            local tx = math.abs(dx) > 0.001 and (halfW / math.abs(dx)) or math.huge
            local ty = math.abs(dy) > 0.001 and (halfH / math.abs(dy)) or math.huge
            local t = math.min(tx, ty)
            local bx = math.floor(cx + dx * t - pw * 0.5)
            local by = math.floor(cy + dy * t - ph * 0.5)
            bx = math.max(4, math.min(sw - pw - 4, bx))
            by = math.max(12, math.min(sh - ph - 32, by))
            -- Gently nudge vertically if overlapping an earlier edge beacon
            for _, p in ipairs(placed) do
                if math.abs(bx - p.x) < pw and math.abs(by - p.y) < ph + 2 then
                    by = math.min(sh - ph - 32, p.y + ph + 2)
                end
            end
            placed[#placed + 1] = { x = bx, y = by }
            rect(baseId + 1, bx, by, pw, ph, 0.04, 0.07, 0.11, 0.84 * pulseAlpha, -11)
            rect(baseId + 2, bx, by, 2, ph, col[1], col[2], col[3], 0.95 * pulseAlpha, -12)
            rect(baseId + 3, bx, by, pw, 1, col[1], col[2], col[3], 0.45 * pulseAlpha, -12)
            GuiZSetForNextWidget(gui, -13)
            GuiColorSetForNextWidget(gui, col[1], col[2], col[3], pulseAlpha)
            GuiText(gui, bx + 4, by + 1, lbl, 0.72)
            if aiming_at(bx, by, pw, ph) then
                local lines = { (cdef and (chinese and cdef.zh or cdef.en) or shortName) .. " · " .. dist .. " px" }
                if site.biome and site.biome ~= "" then
                    local bName = GameTextGetTranslatedOrNot and GameTextGetTranslatedOrNot(site.biome) or site.biome
                    lines[#lines + 1] = (chinese and "生态：" or "Biome: ") .. bName
                end
                if site.state == "unlocking" and site.unlockEnd then
                    local sec = math.max(0, math.ceil((site.unlockEnd - frame) / 60))
                    lines[#lines + 1] = (chinese and "正在解锁：" or "Unlocking: ") .. clock(sec)
                elseif site.expires and site.expires > frame then
                    local sec = math.ceil((site.expires - frame) / 60)
                    lines[#lines + 1] = (chinese and "失效倒计时：" or "Expires in: ") .. clock(sec)
                end
                hoveredTip = lines
            end
        end
    end
    return hoveredTip
end

local icon_sizes={}
local function effect_icon(id,x,y,size,path)
    local zoom=icon_sizes[path]
    if not zoom then
        local w,h=GuiGetImageDimensions(gui,path)
        if not w or not h or w<=0 or h<=0 then return end
        local longest=math.max(w,h)
        zoom={w=w/longest,h=h/longest,scale=1/longest}
        icon_sizes[path]=zoom
    end
    GuiImage(gui,id,x+(1-zoom.w)*size/2,y+(1-zoom.h)*size/2,path,1,size*zoom.scale)
end

local function station_label(x,y,label,scale,lit,gas)
    if lit and gas then GuiColorSetForNextWidget(gui,0.38,0.76,1,1)
    elseif lit then GuiColorSetForNextWidget(gui,1,0.43,0.37,1)
    else GuiColorSetForNextWidget(gui,0.58,0.60,0.62,1) end
    GuiText(gui,x,y,label,scale)
end

local function hintCard(lines,sw,sh,panelY)
    if type(lines)=="string" then lines={lines} end
    if #lines==0 then return end
    local maxW,scale,lineH=0,0.85,9
    for _,line in ipairs(lines) do
        local w=GuiGetTextDimensions(gui,line)
        maxW=math.max(maxW,w)
    end
    scale=math.min(0.85,(sw-16)/math.max(maxW,1))
    local boxW=math.ceil(maxW*scale)+8
    local step=math.max(8,math.ceil(lineH*scale)+1)
    local boxH=#lines*step+6
    local x=math.max(4,math.min(sw-boxW-4,mouse_x-boxW/2))
    local y=panelY-boxH-5
    if y<2 then y=math.min(sh-boxH-2,mouse_y+12) end
    rect(45,x,y,boxW,boxH,0.05,0.08,0.12,0.95,-95)
    rect(46,x,y,boxW,1,0.36,0.50,0.62,0.90,-96)
    rect(47,x,y+boxH-1,boxW,1,0.36,0.50,0.62,0.90,-96)
    rect(48,x,y+1,1,boxH-2,0.36,0.50,0.62,0.90,-96)
    rect(49,x+boxW-1,y+1,1,boxH-2,0.36,0.50,0.62,0.90,-96)
    for i,line in ipairs(lines) do
        GuiZSetForNextWidget(gui,-97)
        if i==1 then GuiColorSetForNextWidget(gui,1,0.86,0.48,1)
        else GuiColorSetForNextWidget(gui,0.88,0.93,0.96,1) end
        GuiText(gui,x+4,y+3+(i-1)*step,line,scale)
    end
end

local function hint(text,sw,sh,panelY)
    if type(text)=="table" then return hintCard(text,sw,sh,panelY) end
    local w,h=GuiGetTextDimensions(gui,text)
    local scale=math.min(0.85,(sw-12)/math.max(w,1))
    w,h=w*scale,h*scale
    local x=math.max(4,math.min(sw-w-4,mouse_x-w/2))
    local y=panelY-h-6
    if y<2 then y=math.min(sh-h-2,mouse_y+h+4) end
    rect(45,x-2,y-1,w+4,h+2,0.06,0.09,0.13,0.94,-3)
    GuiZSetForNextWidget(gui,-4)
    GuiText(gui,x,y,text,scale)
end

local timer_rows={}
local function measure_timers(effects,fps,locale)
    local count,widest=0,0
    if not effects then return 0,9 end
    for _,effect in ipairs(effects) do
        if effect.frames>0 then
            count=count+1
            local row=timer_rows[count] or {}
            timer_rows[count]=row
            local seconds=math.ceil(effect.frames/fps)
            if row.seconds~=seconds or row.locale~=locale then
                row.seconds,row.time,row.locale=seconds,clock(seconds),locale
                -- The localized fallback font can paint wider digits than the
                -- scaled measurement reports. Reserve one full digit cell per glyph.
                row.width=math.max(GuiGetTextDimensions(gui,row.time),5*#row.time)
            end
            row.icon,row.label,row.details=effect.icon,effect.label,effect.details
            widest=math.max(widest,row.width)
        end
    end
    return count,8+1+widest
end

return function(weather, current, elapsed, age, stations, locations, effects, inventoryOpen, yieldMode, containers)
    if not gui then
        dofile_once("data/scripts/lib/utilities.lua")
        gui = GuiCreate()
    end
    GuiStartFrame(gui)
    GuiOptionsAdd(gui, GUI_OPTION.NonInteractive)
    GuiOptionsAdd(gui, GUI_OPTION.NoPositionTween)
    local sw, sh = GuiGetScreenDimensions(gui)
    local left, top, cw, ch = GameGetCameraBounds()
    if cw <= 0 or ch <= 0 then return end
    local wx, wy = DEBUG_GetMouseWorld()
    mouse_x, mouse_y = (wx - left) * sw / cw, (wy - top) * sh / ch
    local language = GameTextGet("$current_language")
    local chinese = language == "完全汉化" or language:find("中文", 1, true) ~= nil
    if stations or containers then draw_sites(stations, containers, sw, sh, chinese, left, top, cw, ch) end
    local locale = chinese and "zh" or "en"
    local stage=weather.phases[current]
    elapsed=math.max(0,math.min(stage.frames,elapsed))
    local countdown=clock(math.ceil((stage.frames-elapsed)/weather.fps))
    local status=stage[locale].."  "..(chinese and ("剩余 "..countdown) or (countdown.." left"))
    local progress=clock(math.floor(age/weather.fps)).." / "..clock(weather.frames/weather.fps)
    local wellLabel=chinese and "[气塔]" or "[Gas tower]"
    local rigLabel=chinese and "[油钻]" or "[Oil rig]"
    local statusW=GuiGetTextDimensions(gui,status)
    local progressW=GuiGetTextDimensions(gui,progress)
    local wellW=GuiGetTextDimensions(gui,wellLabel)
    local rigW=GuiGetTextDimensions(gui,rigLabel)
    local space=GuiGetTextDimensions(gui,wellLabel.." "..rigLabel)-wellW-rigW
    local headerW=statusW+progressW+wellW+rigW+space+12
    local baseWidth=math.min(sw-16,math.max(chinese and 200 or 218,headerW))
    local width=baseWidth
    local x=sw-width-8
    local yielded=false
    if inventoryOpen then
        if yieldMode=="home" then
            -- At Hideout: yield to bottom-left below vanilla wand editing so the entire right-half height is free.
            local homeOccupied=math.min(sw-10,330*math.min(1,(sw-10)/330))
            local homeLeft=sw-5-homeOccupied
            if homeLeft>=130 then
                width=math.min(baseWidth,math.max(116,math.floor(homeLeft-14)))
                x=8
                yielded=true
            else
                x=8
                yielded=false
            end
        else
            -- In the field: slide immediately left of the compact 154px Tactical Panel so it gets full vertical height.
            local tacReserve=164
            if sw-tacReserve>=124 then
                width=math.min(baseWidth,math.max(116,math.floor(sw-tacReserve-10)))
                x=math.max(6,sw-tacReserve-width)
                yielded=true
            end
        end
    end
    if width<=0 or sh<20 then return end
    local headerScale=math.min(1,width/headerW)
    local rigX=x+width-rigW*headerScale
    local wellX=rigX-(wellW+space)*headerScale
    local progressX=x+statusW*headerScale+(wellX-x-(statusW+progressW)*headerScale)/2
    local wellPending,rigPending,wellRunning,rigRunning
    if stations then wellPending,rigPending,wellRunning,rigRunning=select(3,stations.available()) end

    local count,cellW=measure_timers(effects,weather.fps,locale)
    local columns=math.max(1,math.floor((width+4)/(cellW+4)))
    local rows=math.ceil(count/columns)
    local gridScale=1
    -- On short displays fit the entire list, retaining the input order.
    if rows>0 then
        gridScale=math.min(1,width/cellW,math.max(1,sh-35)/(rows*10))
        columns=math.max(1,math.floor((width/gridScale+4)/(cellW+4)))
        rows=math.ceil(count/columns)
    end
    local gridY=26
    local height=(rows>0 and gridY+rows*10*gridScale or 25)
    local y=sh-6-height
    local beaconTip = locations and draw_scan(locations,containers,sw,sh,left,top,cw,ch,chinese) or nil
    local hovered=aiming_at(x-3,y-2,width+6,height+4)
    local hidePanel=hovered and not inventoryOpen
    local tip=beaconTip
    if hovered then
        if wellPending and aiming_at(wellX,y,wellW*headerScale,9*headerScale) then
            tip=chinese and "雪原待落地" or "Pending · Snow"
        elseif rigPending and aiming_at(rigX,y,rigW*headerScale,9*headerScale) then
            tip=chinese and "沙漠待落地" or "Pending · Desert"
        end
    end
    if not hidePanel then
        rect(1,x-3,y-2,width+6,height+4,0.05,0.08,0.12,inventoryOpen and 0.78 or 0.82,5)
        if inventoryOpen then
            rect(2,x-3,y-2,width+6,1,0.34,0.48,0.58,0.75,4)
            rect(3,x-3,y+height+1,width+6,1,0.34,0.48,0.58,0.75,4)
            rect(4,x-3,y-1,1,height+2,0.34,0.48,0.58,0.75,4)
            rect(5,x+width+2,y-1,1,height+2,0.34,0.48,0.58,0.75,4)
        end
        GuiColorSetForNextWidget(gui,1,0.88,0.59,1)
        GuiText(gui,x,y,status,headerScale)
        GuiText(gui,progressX,y,progress,headerScale)
        local blink=GameGetFrameNum()%60<30
        station_label(wellX,y,wellLabel,headerScale,wellRunning and blink or not wellRunning and wellPending,true)
        station_label(rigX,y,rigLabel,headerScale,rigRunning and blink or not rigRunning and rigPending,false)

        local start_frame=0
        for i,phase in ipairs(weather.phases) do
            local begin=math.floor(width*start_frame/weather.frames)
            start_frame=start_frame+phase.frames
            local span=math.floor(width*start_frame/weather.frames)-begin-1
            if span>0 then
                rect(10+i,x+begin,y+11,span,2,0.44,0.54,0.65,0.75,1)
                local fill=i<current and span or i==current and math.max(1,math.floor(span*elapsed/phase.frames)) or 0
                if fill>0 then rect(20+i,x+begin,y+11,fill,2,1,0.79,0.39,1,0) end
                local name=phase[locale]
                local labelW=GuiGetTextDimensions(gui,name)
                local scale=math.min(0.8,span/math.max(1,labelW))
                if i==current then GuiColorSetForNextWidget(gui,1,0.88,0.59,1)
                else GuiColorSetForNextWidget(gui,0.77,0.81,0.86,1) end
                GuiText(gui,x+begin+(span-labelW*scale)/2,y+14,name,scale)
            end
        end
    end
    for i=1,count do
        local effect=timer_rows[i]
        local cellX=x+(i-1)%columns*(cellW+4)*gridScale
        local cellY=y+gridY+math.floor((i-1)/columns)*10*gridScale
        local cellOver=aiming_at(cellX-1,cellY-1,(cellW+2)*gridScale,10*gridScale)
        if not hidePanel then
            if inventoryOpen and cellOver then
                rect(11000+i,cellX-1,cellY-1,(cellW+2)*gridScale,9*gridScale,0.34,0.78,0.92,0.22,2)
            end
            effect_icon(10000+i,cellX,cellY,8*gridScale,effect.icon)
            GuiColorSetForNextWidget(gui,1,0.88,0.59,1)
            GuiText(gui,cellX+9*gridScale,cellY,effect.time,0.8*gridScale)
        end
        if effect.label and cellOver then
            if inventoryOpen and effect.details and #effect.details>0 then
                local card={effect.label.."  ("..effect.time..")"}
                for _,line in ipairs(effect.details) do card[#card+1]=line end
                tip=card
            elseif inventoryOpen then
                tip={effect.label.."  ("..effect.time..")"}
            else
                tip=effect.label
            end
        end
    end
    -- The panel yields to the reticle in combat; when Tab inventory is open it relocates clear of the Tactical Loadout.
    if tip then hint(tip,sw,sh,y) end
    return {x=x-3,y=y-2,width=width+6,height=height+4,yielded=yielded,bottomInset=yielded and 0 or (sh-(y-2))}
end
