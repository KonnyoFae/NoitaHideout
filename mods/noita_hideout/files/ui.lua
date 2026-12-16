NHUI = {}

NHUI._mechUI = dofile("mods/noita_hideout/files/mech_ui.lua")
NHMechHud = dofile("mods/noita_hideout/files/mech_hud.lua")
function NHUI.mechState()
    return NHUI._mechUI.state
end
local foods=dofile("mods/noita_hideout/files/cooking.lua").byId
local bags=(NHLootBags or dofile("mods/noita_hideout/files/loot_bags.lua")).types
local gunCatalog=NHGuns or dofile("mods/noita_hideout/files/guns.lua")
local guns=gunCatalog.types
local turretCatalog=NHTurrets or dofile("mods/noita_hideout/files/turrets.lua")
local turrets=turretCatalog.types
local stormProducts=NHStormProducts or dofile("mods/noita_hideout/files/storm_products.lua")
local backpacks=NHBackpacks or dofile("mods/noita_hideout/files/backpacks.lua")
NHTacticalWeapons=NHTacticalWeapons or dofile("mods/noita_hideout/files/tactical_weapons.lua")
local tacticalHud=dofile("mods/noita_hideout/files/tactical_hud.lua")
local gui
local scrollMenu=dofile("mods/noita_hideout/files/menu_scroll.lua")
local drawTravel=dofile("mods/noita_hideout/files/travel/hud.lua")
local worldBars=dofile("mods/noita_hideout/files/world_status_bar.lua")
local travelRoutes=dofile("mods/noita_hideout/files/travel/routes.lua")
local storageStatus=dofile("mods/noita_hideout/files/storage_status.lua")
local dmz=dofile("mods/noita_hideout/files/ui_dmz.lua")
local dragEngine=dofile("mods/noita_hideout/files/ui_drag.lua")
local tab = "shop"
local homeWasOpen=false
local warehouse_tab, folded = "wand", false
local dismantle_mode=false
local sorted_stock={}
local secure_folded=false
local bankRowHeight=13
local bank_hold
local warehouse_tabs_y=22
local warehouse_tabs = {
    {id=75,key="wand",zh="魔杖",en="Wands",shortZh="杖",shortEn="Wand"},
    {id=76,key="spell",zh="法术",en="Spells",shortZh="术",shortEn="Spell"},
    {id=77,key="containers",zh="容器",en="Containers",shortEn="Cont."},
    {id=78,key="supplies",zh="消耗品",en="Supplies",shortZh="消耗",shortEn="Sup."},
    {id=79,key="equipment",zh="装备",en="Equipment",shortEn="Gear"},
    {id=80,key="materials",zh="物料",en="Materials",shortEn="Mats"},
    {id=82,key="essences",zh="精华",en="Essences",shortEn="Ess."},
    {id=83,key="collection",zh="藏品",en="Collection",shortEn="Cards"},
    {id=84,key="industrial",zh="战利品",en="Loot",shortZh="战利",shortEn="Loot"},
}
local workshop_folded=true
local travelSession
local recipe_category="alchemy"
local spell_family
local spell_types={
    projectile={"投射物","Projectile"},static_projectile={"静态投射物","Static projectile"},
    modifier={"修正","Modifier"},draw_many={"多重施放","Multicast"},
    material={"材料","Material"},other={"其他","Other"},utility={"功能","Utility"},passive={"被动","Passive"},
}
local alchemy_mode="synthesis"
local shop_category="materials"
local expansion_section="inventory"
local upgrade_section="projects"
local selected_entry,salvage_target
local farm_page,selected_plot="plots",nil
local livestock_page,selected_pen="pens",nil
local work_tabs={
    {key="shop",id=220,zh="转化",en="Convert"},
    {key="orders",id=212,zh="工坊",en="Workshop"},
    {key="gunsmith",id=227,zh="枪匠",en="Gunsmith"},
    {key="mech",id=228,zh="机甲",en="Mech"},
    {key="expansion",id=218,zh="扩建",en="Build"},
    {key="upgrade",id=219,zh="升级",en="Upgrades"},
    {key="farm",id=221,zh="种植",en="Farm"},
    {key="livestock",id=223,zh="畜牧",en="Livestock"},
    {key="samples",id=213,zh="测试物资",en="Supplies"},
}
local recipe_tabs={
    {key="alchemy",id=250,zh="炼金",en="Alchemy"},
    {key="medical",id=251,zh="医疗",en="Medical"},
    {key="weapons",id=252,zh="武器",en="Weapons"},
    {key="containers",id=266,zh="容器",en="Containers"},
    {key="equipment",id=253,zh="装备",en="Equipment"},
    {key="food",id=222,zh="食物",en="Food"},
    {key="spell",id=225,zh="法术",en="Spells"},
}
local alchemy_tabs={
    {key="synthesis",id=254,zh="炼成",en="Synthesis"},
    {key="decomposition",id=255,zh="分解",en="Decomposition"},
    {key="rubedo",id=267,zh="红化",en="Rubedo"},
    {key="logistics",id=268,zh="后勤资源包",en="Logistics packs"},
}
local shop_tabs={
    {key="storm_products",id=269,zh="产物转化",en="Storm products"},
    {key="mod_materials",id=279,zh="材料交易",en="Mod materials"},
    {key="services",id=265,zh="服务",en="Services"},
    {key="materials",id=256,zh="物料",en="Materials"},
    {key="supplies",id=257,zh="消耗品",en="Consumables"},
    {key="livestock",id=259,zh="幼畜",en="Youngstock"},
}
local expansion_tabs={
    {key="inventory",id=270,zh="库存",en="Storage"},
    {key="workshop",id=271,zh="工坊",en="Workshop"},
    {key="production",id=272,zh="生产",en="Production"},
    {key="support",id=273,zh="支援",en="Support"},
}
local upgrade_tabs={
    {key="projects",id=274,zh="设施",en="Projects"},
    {key="mastery",id=275,zh="熟练度",en="Mastery"},
}
local farm_tabs={
    {key="plots",id=410,zh="田地",en="Plots"},
    {key="stock",id=411,zh="农产库存",en="Crop stock"},
}
local livestock_tabs={
    {key="pens",id=440,zh="栏舍",en="Pens"},
    {key="produce",id=441,zh="畜产库存",en="Produce"},
}
local white = { 0.96, 0.93, 0.84 }
local gold = { 1.00, 0.83, 0.47 }
local warning = { 1.00, 0.53, 0.38 }
local muted = { 0.76, 0.80, 0.78 }
local green = { 0.62, 0.95, 0.75 }
local function tint(color)
    GuiColorSetForNextWidget(gui, color[1], color[2], color[3], 1)
end

-- Trim at character boundaries. The GUI can run with either Chinese or English game fonts.
local function fit(value, available, scale)
    local original = tostring(value or ""):gsub("[\r\n]+", " ")
    local width = GuiGetTextDimensions(gui, original, scale)
    if width <= available then return original, false end
    local chars = {}
    for char in original:gmatch("[^\128-\191][\128-\191]*") do
        chars[#chars + 1] = char
    end
    local lo, hi = 0, #chars
    while lo < hi do
        local n = math.ceil((lo + hi) / 2)
        local w = GuiGetTextDimensions(gui, table.concat(chars, "", 1, n) .. "...", scale)
        if w <= available then lo = n else hi = n - 1 end
    end
    return table.concat(chars, "", 1, lo) .. "...", true
end

-- Measure complete UTF-8 characters, keeping English words together when they fit.
local function wrap_text(value,available,scale)
    local lines={}
    local word_char="^[A-Za-z0-9_'%-]$"
    local text=tostring(value or ""):gsub("\r\n","\n"):gsub("\r","\n")
    for paragraph in (text.."\n"):gmatch("(.-)\n") do
        local chars={}
        for char in paragraph:gmatch("[^\128-\191][\128-\191]*") do chars[#chars+1]=char end
        if #chars==0 then lines[#lines+1]="" end
        local first=1
        while first<=#chars do
            local lo,hi=first-1,#chars
            while lo<hi do
                local last=math.ceil((lo+hi)/2)
                if GuiGetTextDimensions(gui,table.concat(chars,"",first,last),scale)<=available then lo=last
                else hi=last-1 end
            end
            local last=math.max(first,lo)
            if last<#chars and chars[last]:match(word_char) and chars[last+1]:match(word_char) then
                local word_start=last
                while word_start>first and chars[word_start-1]:match(word_char) do word_start=word_start-1 end
                -- Only move the unfinished ASCII word; an earlier space must
                -- not pull a run of Chinese text onto the next line.
                if word_start>first then last=word_start-1 end
            end
            lines[#lines+1]=table.concat(chars,"",first,last):gsub("%s+$","")
            first=last+1
            while first<=#chars and chars[first]:match("%s") do first=first+1 end
        end
    end
    return lines
end

local recipe_note_cache
local function recipe_note_lines(text,width,scale)
    local cache=recipe_note_cache
    if not cache or cache.text~=text or cache.width~=width or cache.scale~=scale then
        cache={text=text,width=width,scale=scale,lines=wrap_text(text,width,scale)}
        recipe_note_cache=cache
    end
    return cache.lines
end

local katana_tip_cache
local function katana_tip_lines(source,sw,sh,scale)
    local text=table.concat(source,"\n")
    local cache=katana_tip_cache
    if cache and cache.text==text and cache.sw==sw and cache.sh==sh and cache.scale==scale then
        return cache.lines,cache.textScale
    end
    local textScale=scale
    local lines=wrap_text(text,math.max(1,math.min(300*scale,sw-8*scale-4)),scale)
    if #lines*10*scale+8*scale>sh-4 then
        lines=wrap_text(text,math.max(1,sw-8*scale-4),scale)
        if #lines*10*scale+8*scale>sh-4 then
            -- Use the screen before reducing text size; keep every instruction.
            local lo,hi=0,scale
            for _=1,12 do
                local candidate=(lo+hi)/2
                local wrapped=wrap_text(text,math.max(1,sw-8*candidate-4),candidate)
                if #wrapped*10*candidate+8*candidate<=sh-4 then lo=candidate
                else hi=candidate end
            end
            textScale=lo
            lines=wrap_text(text,math.max(1,sw-8*textScale-4),textScale)
        end
    end
    katana_tip_cache={text=text,sw=sw,sh=sh,scale=scale,lines=lines,textScale=textScale}
    return lines,textScale
end

local drag, last_case_frame
local last_inventory_layout
local case_columns,case_rows=6,2
local visible_case_slots=case_columns*case_rows
local equipment_tabs_y,equipment_grid_y=19,36
local revealSafe
local loading
local transfer_slot
function NHUI.showTransfer(container,kind,slot)
    if container=="gear" or container=="backpack" or container=="rig" then
        secure_folded=false
    elseif container=="safe" then
        secure_folded=false
        revealSafe=math.floor((slot-1)/case_columns)
    else
        folded,workshop_folded,loading,dismantle_mode=false,true,nil,false
        warehouse_tab=container=="docks" and "materials" or NHStore.category(kind)
        transfer_slot=container=="warehouse" and slot or nil
    end
end
local material_rows=4
local function compact(n)
    local unit,suffix
    if n>=1e12 then unit,suffix=1e12,"T"
    elseif n>=1e9 then unit,suffix=1e9,"B"
    elseif n>=1e6 then unit,suffix=1e6,"M"
    elseif n>=1e3 then unit,suffix=1e3,"k"
    else return tostring(n) end
    return tostring(math.floor(n/unit*10)/10)..suffix
end
local function storage_key(key)
    if key=="valuable" then return "safe" end
    if key=="backpack" or key=="rig" or key=="warehouse" or key=="docks" then return key end
end

local function slot_at(layout,x,y)
    for i=#layout,1,-1 do
        local box=layout[i]
        if x>=box.x and y>=box.y and x<box.x+box.w and y<box.y+box.h then return box.slot,box end
    end
end

local function use_source(slot)
    if not slot or not slot.kind then return end
    if slot.dismantle and not (slot.dismantle=="supplies" and bags[slot.kind]) then return end
    if not (slot.key=="valuable" and slot.kind=="relic_chain") and not NHNative.usableKind(slot.kind) then return end
    local source={kind=slot.kind}
    if slot.key=="native" and slot.entity then
        source.container,source.entity,source.parent="native",slot.entity,slot.parent
        source.lane,source.xslot,source.yslot=slot.lane,slot.xslot,slot.yslot
    elseif (slot.key=="warehouse" or slot.key=="valuable" or slot.key=="backpack" or slot.key=="rig") and slot.entity then
        source.container,source.slot,source.storedId=storage_key(slot.key),slot.safeSlot,slot.entity
        if slot.key=="warehouse" and (NHRedRelics.types[slot.kind] or (NHVitalPickups and NHVitalPickups.types[slot.kind])) and NHUI.shiftDown() then source.preview=true end
    elseif slot.key=="gear" and (NHShields.supply(slot.kind) or NHEquipment.links[slot.kind]) and slot.entity then
        source.container,source.storedId="gear",slot.entity
    elseif slot.key=="dose" and slot.pouchId then
        source.container,source.pouchId,source.cell="pouch",slot.pouchId,slot.cell
    elseif slot.key=="card_cell" and slot.walletId then
        source.container,source.walletId,source.cell="card_wallet",slot.walletId,slot.cell
    else return end
    source.remaining,source.count,source.subtype,source.species=slot.remaining,slot.count,slot.subtype,slot.species
    return source
end

local function hovered_inventory_slot()
    local layout=last_inventory_layout
    if not layout or drag then return end
    local age=GameGetFrameNum()-layout.frame
    if age<0 or age>1 then return end
    local sw,sh=GuiGetScreenDimensions(gui)
    if sw~=layout.width or sh~=layout.height then return end
    local wx,wy=DEBUG_GetMouseWorld()
    local cx,cy,cw,ch=GameGetCameraBounds()
    local mx,my,rawMx,rawMy=dragEngine.cursor(sw,sh,wx,wy,cx,cy,cw,ch)
    -- Honor engine-verified GuiGetPreviousWidgetInfo hover from the last render frame
    -- so mod-slot Shift+click / right-click never misses due to camera projection drift.
    local direct=layout.directSlot
    if direct and direct.key~="native" and direct.key~="panel" and layout.directRawX and layout.directRawY then
        local dx,dy=rawMx-layout.directRawX,rawMy-layout.directRawY
        if dx*dx+dy*dy<=16 then return direct end
    end
    local hit=slot_at(layout,mx,my)
    if hit and hit.key~="native" then return hit end
    local rawHit=slot_at(layout,rawMx,rawMy)
    if rawHit and rawHit.key=="native" then return rawHit end
    return hit
end

function NHUI.useTarget()
    return use_source(hovered_inventory_slot())
end

local function quick_source(slot)
    return slot and not slot.dismantle and slot.entity and slot.kind and slot.kind~="other"
        and (slot.key=="native" or slot.key=="valuable" or slot.key=="backpack" or slot.key=="rig" or slot.key=="warehouse" or slot.key=="docks" or slot.key=="gear")
end

local function quick_check_pending(category,model)
    return (category=="spell" or category=="wand") and model.spellCatalogReady==false
        or category=="containers" and model.materialCatalogReady==false
end

function NHUI.quickTarget()
    local slot=hovered_inventory_slot()
    if quick_source(slot) then return slot end
end

function NHUI.shiftDown()
    return InputIsKeyDown and (InputIsKeyDown(225) or InputIsKeyDown(229))
end

local function same_use(source,prepared)
    if not source then return false end
    for key,value in pairs(source) do if prepared[key]~=value then return false end end
    for key,value in pairs(prepared) do if source[key]~=value then return false end end
    return true
end
local full_tile = "data/ui_gfx/inventory/full_inventory_box.png"
local tile = "data/ui_gfx/inventory/quick_inventory_box.png"
local icons = {
    pouch = "mods/noita_hideout/files/items/pouch.png",
    dose = "mods/noita_hideout/files/items/dose.png",
    wand = "data/items_gfx/handgun.png", potion = "data/items_gfx/potion.png",
}

local hoverTips={}
-- Native wand cards skip the description when painting their stats. Draw the
-- extra row between the hovered slot and the wand panel below the quickbar.
function hoverTips.nativeRow(text,box,sw,sh,scale)
    scale=0.8*scale
    local naturalWidth=GuiGetTextDimensions(gui,text,scale)
    scale=scale*math.min(1,(sw-8)/math.max(1,naturalWidth))
    local w,h=GuiGetTextDimensions(gui,text,scale)
    -- At fractional scales Noita can draw the Chinese fallback at its next
    -- bitmap size. Reserve its unscaled footprint for this single short row.
    local fullWidth=GuiGetTextDimensions(gui,text)
    w=math.min(sw-8,math.max(w,fullWidth))
    local x=math.max(2,math.min(box.x,sw-w-8))
    local y=box.y+box.h+1
    if y+h+4>sh then y=math.max(2,box.y-h-4) end
    dmz.tipBox(gui,201,x,y,w+6,h+2,-92)
    GuiZSetForNextWidget(gui,-93)
    tint(white)
    GuiText(gui,x+2,y+1,text,scale)
end

function hoverTips.atCursor(lines,mx,my,sw,sh,scale,katana)
    if katana then lines,scale=katana_tip_lines(lines,sw,sh,scale) end
    local pad=4*scale
    local line_h=10*scale
    local limit=math.max(1,math.floor((sh-2*pad-4)/line_h))
    local width=0
    local count=katana and #lines or math.min(#lines,limit)
    for i=1,count do
        if not katana then
            if i==limit and #lines>limit then lines[i]="... +"..(#lines-limit+1) end
            lines[i]=fit(lines[i],sw-2*pad-4,scale)
        end
        local text_width=GuiGetTextDimensions(gui,lines[i],scale)
        width=math.max(width,text_width)
    end
    width=width+2*pad
    local height=count*line_h+2*pad
    local x,y=mx+8*scale,my+8*scale
    if x+width>sw-2 then x=mx-width-5*scale end
    if y+height>sh-2 then y=my-height-5*scale end
    x=math.max(2,math.min(x,sw-width-2))
    y=math.max(2,math.min(y,sh-height-2))
    dmz.tipBox(gui,200,x,y,width,height,-92)
    for i=1,count do
        GuiZSetForNextWidget(gui,-93)
        tint(i==1 and gold or white)
        GuiText(gui,x+pad,y+pad+(i-1)*line_h,lines[i],scale)
    end
end

local function item_details(slot,model,tr)
    local red=NHRedRelics.types[slot.kind]
    if red then
        local current=(slot.view or slot).remaining
        local lines={tr(red.zh,red.en),tr(red.noteZh,red.noteEn)}
        if current~=nil then lines[#lines+1]=string.format(tr("剩余耐久 %d / %d","Durability %d / %d"),current,red.item.remaining) end
        if current==0 then lines[#lines+1]=tr("已耗尽，仍可全额分解","Exhausted. Dismantles for full value.") end
        return lines
    end
    local ind=NHIndustrialGoods and NHIndustrialGoods.types[slot.kind]
    if ind then
        local count=slot.count or 1
        local r=NHIndustrialGoods.rarities[ind.rarity]
        local parts={}
        for _,k in ipairs(NHMaterials.order) do
            if ind.dismantle[k] then
                local mdef=NHMaterials.types[k]
                parts[#parts+1]=(mdef and tr(mdef.zh,mdef.en) or k).."×"..ind.dismantle[k]
            end
        end
        return {
            string.format("%s [%s] ×%d",tr(ind.zh,ind.en),tr(r.zh,r.en),count),
            string.format(tr("出售价 %d 金（整组 %d 金）","Sell %dg (stack %dg)"),ind.sellPrice,ind.sellPrice*count),
            tr("单件拆解：","Dismantles: ")..table.concat(parts,tr("、",", ")),
            tr("单格上限 20 · 战利品库可出售或拆解","Stack limit 20 - Sell or dismantle in Loot stash"),
        }
    end
    local vital=NHVitalPickups and NHVitalPickups.types[slot.kind]
    if vital then
        return {
            tr(vital.zh,vital.en),
            tr(vital.noteZh,vital.noteEn),
            string.format(tr("风险资产估值 %d 金","At-risk est. value %dg"),vital.sellValue),
        }
    end
    local shield=NHShields.types[slot.kind]
    if shield then
        local charge=slot.view and slot.view.charge or shield.cells*NHShields.cell
        return {tr(shield.zh,shield.en),string.format(tr("盾量 %.2f / %d 格","Charge %.2f / %d cells"),charge/NHShields.cell,shield.cells),
            tr("每格为最大生命的 50%（初始 50 点）","Each cell holds 50% max HP (initially 50 points)"),
            tr("盾上减伤 ","Shield resistance ")..shield.resist.."%",shield.poly and tr("装备时免疫变形","Polymorph immunity while equipped") or nil}
    elseif backpacks.types[slot.kind] then
        local bp=backpacks.types[slot.kind]
        return {tr(bp.zh,bp.en),
            string.format(tr("容量 %d 格（6×%d） · 材料 +%d/类","Capacity %d slots (6×%d) · +%d/mat"),bp.capacity,bp.rows,bp.materialCap or 0),
            tr(bp.noteZh,bp.noteEn)}
    elseif slot.kind=="field_material" then
        local fm=model.fieldMaterials
        local capLine=fm and string.format(tr("随身材料上限：安全箱 %d + 背包 %d = %d","Carried cap: Safe %d + Pack %d = %d"),fm.safeCap,fm.backpackCap,fm.totalCap)
        return {string.format("%s ×%.0f",slot.name,slot.count or 1),
            tr("遗落背包材料 · 回收后自动进入随身材料仓","Dropped field material · recovers into carried materials"),
            capLine}
    elseif NHFirearms.rigs[slot.kind] then
        return {slot.name,string.format(tr("备弹 %d / %d","Reserve %d / %d"),(slot.view or slot).reserve or 0,NHFirearms.rigs[slot.kind].capacity)}
    elseif NHKatanas.types[slot.kind] and NHKatanas.types[slot.kind].magazine then
        local d=NHKatanas.types[slot.kind]
        local view=slot.view or slot
        local mode=d.modes[view.mode or 1]
        return {tr(d.zh,d.en),("%s  %d/%d"):format(tr(mode.zh,mode.en),view.rounds or d.magazine,d.magazine),tr(d.noteZh,d.noteEn)}
    elseif NHPrimaryWeapons and NHPrimaryWeapons.chassis[slot.kind] then
        local view=slot.view or slot
        local lines={slot.name or NHPrimaryWeapons.displayName(slot.kind,view.build,model.lang)}
        local summary=view.primaryLines or NHPrimaryWeapons.summaryLines({kind=slot.kind,build=view.build,rounds=view.rounds},model.lang)
        for _,ln in ipairs(summary) do lines[#lines+1]=ln end
        return lines
    elseif NHFirearms.items[slot.kind] and NHFirearms.items[slot.kind].magazine then
        local d=NHFirearms.items[slot.kind]
        if d.fixed then return {tr(d.zh,d.en),tr(d.noteZh,d.noteEn)} end
        return {tr(d.zh,d.en),string.format(tr("枪内 %d / %d","Loaded %d / %d"),(slot.view or slot).rounds or 0,d.magazine),tr(d.noteZh,d.noteEn),tr("单击已存放的枪以装配","Click a stored gun to fit attachments")}
    elseif NHShields.supply(slot.kind) then
        local d=NHShields.supply(slot.kind)
        return {tr(d.zh,d.en),tr(d.noteZh,d.noteEn),string.format(tr("剩余耐久 %d / %d","Uses left %d / %d"),slot.remaining or d.uses,d.uses)}
    end
    local record=slot.view and slot.view.potion
    if record then
        local used,capacity=NHPotion.fillLevel(record)
        local lines={NHPotion.containerName(record,model.lang).."  "..used.."/"..capacity}
        local names={}
        for name in pairs(record.materials) do names[#names+1]=name end
        table.sort(names)
        for _,name in ipairs(names) do
            lines[#lines+1]=NHPotion.materialName(name,model.lang).."  "..string.format("%.0f",record.materials[name])
        end
        return lines
    end
    if slot.kind=="relic" and slot.view then return {slot.name,NHRelics.description(slot.view.relic,model.lang)} end
    if slot.kind=="relic_chain" then
        local lines={slot.name}
        if slot.view and slot.view.relics then
            for _,name in ipairs(slot.view.relics) do lines[#lines+1]=name end
            if #slot.view.relics==0 then lines[#lines+1]=tr("未装入遗物","No relics socketed.") end
        end
        lines[#lines+1]=slot.key=="valuable" and tr("点击或右键打开，拖入遗物以激活","Click or right-click to open. Drag in a relic to activate it.")
            or tr("移入安全箱后可打开遗物链，取出或激活遗物","Move to the secure case to open the chain and remove or activate relics.")
        return lines
    end
    if slot.kind=="pouch" or slot.kind=="card_wallet" then
        local details={slot.name,tr("点击或右键打开，拖动移动","Click or right-click to open. Drag to move.")}
        if slot.view and slot.view.capacity then
            table.insert(details,2,tr("容量 ","Slots ")..slot.view.capacity)
        end
        if slot.view and slot.view.doses then
            table.insert(details,2,tr("针剂数量 ","Injectors: ")..slot.view.doses)
        end
        return details
    end
    local turret=turrets[slot.kind]
    local storm=stormProducts.types[slot.kind]
    if storm then return {tr(storm.zh,storm.en).." ×"..(slot.count or 1),
        tr("每组上限 ","Stack limit ")..stormProducts.stackLimit,
        tr("在消耗品页转为藏身处资源","Convert to hideout resources in Supplies."),
        tr("在产物转化页加工或出售资源","Process or sell resources in Storm products.")} end
    if turret then return {tr(turret.zh,turret.en).." ×"..(slot.count or 1),tr(turret.noteZh,turret.noteEn)} end
    local gun=guns[slot.kind]
    if gun then return {tr(gun.zh,gun.en).." ×"..(slot.count or 1),
        tr("当前弹量 ","Loaded ")..slot.remaining.."/"..gun.capacity,tr(gun.noteZh,gun.noteEn)} end
    local bag=bags[slot.kind]
    if bag and bag.guaranteedPack then
        local pack=bags[bag.guaranteedPack]
        return {tr(bag.zh,bag.en).." ×"..(slot.count or 1),
            tr("右键开启，必得一个","Right-click for one ")..tr(pack.zh,pack.en),
            tr("另得一件奖励","Plus one bonus item"),
            tr("食品 %d%% · 遗物 %d%% · 塔罗牌 %d%%","Food %d%% · Relic %d%% · Tarot %d%%"):format(bag.food,bag.relic,bag.tarot)}
    end
    if bag and bag.loot then
        local loot=bags[bag.loot]
        return {tr(bag.zh,bag.en).." ×"..(slot.count or 1),tr("补满已装备护盾与弹挂","Refills equipped shield and ammo rig"),
            tr("充能器、弹药盒各一件","One charger and one ammo box"),tr("普通随机奖励 · ","Standard loot · ")..tr(loot.zh,loot.en)}
    end
    if bag then
        local chance=bag.chances
        local lines={tr(bag.zh,bag.en).." ×"..(slot.count or 1),tr("右键打开，奖励落在脚边","Right-click to open at your feet"),
            tr("必得 %d 金和一件物品","Always drops %d gold and one item"):format(bag.gold*10)}
        if chance.industrial and chance.industrial>0 then
            lines[#lines+1]=tr("战利品 %d%% · 另附随机模组材料入仓","Loot %d%% - Plus mod materials"):format(chance.industrial)
        end
        lines[#lines+1]=tr("食物 %d%% · 医疗 %d%%","Food %d%% · Medical %d%%"):format(chance.food,chance.medical)
        lines[#lines+1]=tr("工具 %d%% · 针剂 %d%%","Tool %d%% · Injector %d%%"):format(chance.tool,chance.dose)
        lines[#lines+1]=tr("额外掉落 · 塔罗牌 %d%% · 同伴卡 %d%%","Bonus drops · Tarot %d%% · Companion card %d%%"):format(bag.tarot,bag.card)
        if bag.red then lines[#lines+1]=tr("额外大红 %d%% · 每盒独立","Extra red relic %d%% · Independent per box"):format(bag.red) end
        return lines
    end
    local food=foods[slot.kind]
    if food then
        local lines={slot.name,tr("当前份剩余 ","Current portion ")..(slot.remaining or food.uses).."/"..food.uses
            ..tr("   数量 ","   Count ")..(slot.count or 1)}
        for _,note in ipairs(tr(food.notesZh,food.notesEn)) do lines[#lines+1]=note end
        return lines
    end
    if NHEquipment.links[slot.kind] then
        local device=NHEquipment.links[slot.kind]
        local lines={slot.name,tr("剩余部署次数 ","Deployments left ")..(slot.remaining or device.uses).."/"..device.uses,
            tr(device.noteZh,device.noteEn)}
        if model and model.bombardmentText then lines[#lines+1]=model.bombardmentText end
        return lines
    end
    local surgery=NHSurgeryKits.types[slot.kind]
    if surgery then
        return {slot.name..((slot.count or 1)>1 and " ×"..slot.count or ""),
            string.format(tr("当前耐久 %d%% · 按缺血比例动态耗耐","Durability %d%% · Proportional cost"),slot.remaining or surgery.uses),
            string.format(tr("清全异常 · 单次最高恢复 %d%% 生命","Cleanses debuffs · Up to %d%% HP"),surgery.healPercent),
            string.format(tr("基础用时 %g 秒（受伤不中断） · 术后稳定 %d 秒","Base %g s (uninterruptible) · %d s post-op ward"),surgery.castFrames/60,surgery.afterSeconds or 20)}
    end
    local kit=NHMedkits.types[slot.kind]
    if kit then
        return {(slot.name or kit.zh)..((slot.count or 1)>1 and " ×"..slot.count or ""),
            string.format(tr("当前耐久 %d%% · 按缺血比例动态耗耐","Durability %d%% · Proportional cost"),slot.remaining or kit.uses),
            string.format(tr("基础用时 %g 秒 · 单次最高 %d%% · 康复 %d 秒（减伤 %d%%）","Base %g s · Up to %d%% HP · %d s recovery (%d%% DR)"),
                kit.castFrames/60,kit.healPercent,kit.afterSeconds or 15,kit.afterDR or 5)}
    end
    if slot.kind=="summon_card" then
        local species=NHCompanions.cardDefinition(slot.species)
        local lines={species and tr(species.zh,species.en) or slot.name,
            tr("耐久 ","Durability ")..slot.remaining.."/"..NHCompanions.cardCapacity(slot.species),
            tr("数量 ","Count ")..string.format("%.0f",slot.count or 1)}
        if NHTarot.types[slot.species] then lines[#lines+1]=tr(species.noteZh,species.noteEn); return lines end
        if not species then return lines end
        lines[#lines+1]=tr(species.combatZh,species.combatEn)
        local immunity=NHCompanions.immunities.types[slot.species]
        lines[#lines+1]=tr(immunity.zh,immunity.en)
        if not model.affinityPoints then return lines end
        local points=model.affinityPoints(slot.species)
        local tier=NHAffinity.tier(points)
        local bonus=NHCompanions.bonuses[tier]
        local affinity=tr("好感度 ","Affinity ")..points.."/"..NHAffinity.maxPoints
        local nextTier=NHAffinity.thresholds[tier+2]
        lines[#lines+1]=nextTier and (affinity..tr("   下一阶段 ","   Next at ")..nextTier) or affinity
        lines[#lines+1]=tr("救援可保留金币 ","Gold kept on rescue: ")..points
        lines[#lines+1]=tr("随行时对应设施产量 +","Matching facility output while active +")..("%.2f%%"):format(NHAffinity.productionBasisPoints(points)/100)
        if points>1000 then lines[#lines+1]=tr("随行产卡概率 +","Extra card chance +")..("%.2f%%"):format(NHAffinity.incomeBasisPoints(points)/100) end
        if slot.species=="dryad" then lines[#lines+1]=tr("毒泥免疫","Toxic sludge immunity")
        elseif slot.species=="bee" then lines[#lines+1]=tr("提高移动速度","Faster movement") end
        if species.shield and bonus.shieldRecharge>0 then
            local rate=math.floor(100*bonus.shieldRecharge/NHCompanions.bonuses[3].shieldRecharge+0.5)
            lines[#lines+1]=tr("飞弹护盾 · 原版充能速度的 %d%%","Projectile shield at %d%% of normal recharge"):format(rate)
        end
        if species.role=="flight" then
            lines[#lines+1]=tr("上升速度 +%d%%","Ascent speed +%d%%"):format(species.lift+bonus.lift)
            lines[#lines+1]=tr("每秒恢复 %d%% 飞行能量","Restores %d%% flight fuel per second"):format(species.fuel+bonus.fuel)
        elseif species.role=="melee" then
            lines[#lines+1]=tr("领域半径 %d，每半秒造成 %d 近战伤害","Field radius %d, deals %d melee damage every 0.5 s"):format(species.radius,bonus.fieldDamage)
            lines[#lines+1]=tr("近战减伤 %d%%，免疫击退","Melee resistance %d%%, knockback immunity"):format(bonus.meleeResist)
        else
            lines[#lines+1]=tr("每秒恢复最大生命的 %g%%","Heals %g%% of max HP per second"):format(bonus.heal)
            lines[#lines+1]=tr("行动速度 +%d%%","Movement speed +%d%%"):format(bonus.speed)
            lines[#lines+1]=tr("持续汇聚法力，法杖额外回复 %d 法力/秒","Mana regeneration, extra %d wand mana/s"):format(bonus.mana)
        end
        lines[#lines+1]=tr("每 %d 分钟赠送 %d 级礼物盒","Every %d min: tier %d gift box"):format(NHCompanions.giftMinutes(species),bonus.giftLevel)
        return lines
    end
    if slot.kind=="dose" then
        local d=NHInjectors.get(slot.subtype)
        local rem=slot.remaining or model.maxUses
        local costHint=d.durabilityCost and string.format(tr("基础单次耗耐 %d%% · 耗时 %g 秒","Base cost %d%% · Cast %g s"),d.durabilityCost,(d.castFrames or 42)/60) or ""
        local lines={tr(d.zh,d.en),
            string.format(tr("当前耐久 %d%%   数量 %d","Durability %d%%   Count %d"),rem,slot.count or 1),
            tr(d.zhEffect,d.enEffect)}
        if costHint~="" then lines[#lines+1]=costHint end
        return lines
    end
    local throwable=NHThrowables.types[slot.kind]
    if throwable then
        return {tr(throwable.zh,throwable.en).." ×"..(slot.count or 1),tr(throwable.noteZh,throwable.noteEn)}
    end
    return {slot.name or slot.kind}
end

-- Right-half DMZ home layout: keeps the entire left half (vanilla wand editing) clear.
-- Tactical loadout docks at the far right; Hideout console (Stash / Hideout Workshop) docks immediately left of it.
local function home_layout(sw,scale,tile_width,tacticalWidth,bottomY)
    local rightMargin=5
    local gap=4
    local tacW=tacticalWidth or 154
    local safeLeftBound=math.floor(sw*0.45)
    local rightRoom=math.max(168,(sw-rightMargin-safeLeftBound)/scale-tacW-gap)
    local consoleW=math.min(208,math.max(168,math.floor(rightRoom)))
    local tacX=sw-rightMargin-tacW*scale
    local consoleX=math.max(5,tacX-gap*scale-consoleW*scale)
    return {
        stashX=consoleX,
        stash=consoleW,
        middle=consoleX,
        bench=consoleW,
        secure=tacW,
        tacX=tacX,
        bottomY=bottomY,
    }
end

local function stash_tabs(width,scale,tr)
    local tabs={}
    local available=width-8
    local label_room=available-(#warehouse_tabs-1)*2
    local total=0
    for i,t in ipairs(warehouse_tabs) do
        local name=tr(t.zh,t.en)
        local w=GuiGetTextDimensions(gui,name,scale)/scale
        tabs[i]={name=name,full=name,w=w}
        total=total+w
    end
    -- Use recognizable short labels before shrinking text on narrow displays.
    if total*0.85>label_room then
        total=0
        for i,t in ipairs(warehouse_tabs) do
            local pos=tabs[i]
            pos.name=tr(t.shortZh or t.zh,t.shortEn or t.en)
            pos.w=GuiGetTextDimensions(gui,pos.name,scale)/scale
            total=total+pos.w
        end
    end
    local factor=math.min(1,label_room/total)
    local spacing=math.min(8,(available-total*factor)/(#tabs-1))
    local x=4
    for _,pos in ipairs(tabs) do
        pos.x,pos.scale,pos.w=x,scale*factor,pos.w*factor
        x=x+pos.w+spacing
    end
    return tabs,warehouse_tabs_y+15
end

local function time_text(seconds)
    return string.format("%d:%02d",math.floor(seconds/60),seconds%60)
end

local function rate_text(rate)
    return (string.format("%.2f",rate):gsub("%.?0+$",""))
end

local function transfer_batch(elapsed,limit)
    if elapsed==0 then return 1 end
    if elapsed>=24 and (elapsed-24)%6==0 then
        return math.min(limit,5*2^math.floor((elapsed-24)/24))
    end
end

local bankUnits={"","k","M","B","T","P"}
local function bank_amount(n)
    if n<1000 then return string.format("%.0f",n) end
    local unit,index=1,1
    while index<#bankUnits and n>=unit*1000 do unit,index=unit*1000,index+1 end
    local precision=n>=100*unit and 1 or n>=10*unit and 10 or 100
    return tostring(math.floor(n/(unit/precision))/precision)..bankUnits[index]
end

local function open_shop()
    tab,selected_entry,salvage_target,bank_hold="shop",nil,nil,nil
end

local function draw_shop_bank(model,left,top,width,scale,tr,dispatch,mx,my)
    local title=tr("存款余额：","Savings:")
    local deposit,withdraw=tr("[存入]","[Deposit]"),tr("[取出]","[Withdraw]")
    local balance=model.bankGold or 0
    local amount=bank_amount(balance)
    local titleW=GuiGetTextDimensions(gui,title)
    local depositW=GuiGetTextDimensions(gui,deposit)
    local withdrawW=GuiGetTextDimensions(gui,withdraw)
    -- Reserve a fixed balance cell so crossing 999 or 1M cannot interrupt a held transfer.
    local balanceW=GuiGetTextDimensions(gui,"8.88M")
    local gap=2
    local rowScale=scale*math.min(1,(width-12)/(titleW+depositW+balanceW+withdrawW+3*gap))
    local x=left+6*scale
    local y=top
    local depositX=x+(titleW+gap)*rowScale
    local balanceX=depositX+(depositW+gap)*rowScale
    local withdrawX=balanceX+(balanceW+gap)*rowScale
    tint(muted)
    GuiText(gui,x,y,title,rowScale)
    tint(gold)
    GuiText(gui,balanceX+(balanceW-GuiGetTextDimensions(gui,amount))*rowScale/2,y,amount,rowScale)
    GuiTooltip(gui,title,string.format("%.0f",balance))
    local frame=GameGetFrameNum()
    local previous=bank_hold
    bank_hold=nil
    local function transfer(id,caption,direction,bx,source,destination)
        local limit=source and destination and not model.walletInfinite and math.min(source,NHStore.maxGold-destination) or 0
        tint(limit>0 and green or muted)
        GuiButton(gui,id,bx,y,caption,rowScale)
        local help=tr("点按转移 1 金币，按住加速","Click for 1 gold, hold to transfer faster")
        if model.ewWalletPaused then help=tr("EW 共享金币或等待连接确认，私人银行暂停存取","Private wallet transfers paused while gold is shared or EW is connecting")
        elseif model.walletInfinite then help=tr("无限金币钱包不支持存取","Transfers unavailable with infinite gold")
        elseif not model.walletGold then help=tr("当前钱包不可用","Wallet unavailable")
        else help=help.."\n"..tr("随身金币 ","Wallet ")..string.format("%.0f",model.walletGold) end
        GuiTooltip(gui,caption,help)
        local w,h=GuiGetTextDimensions(gui,caption,rowScale)
        if limit<=0 or drag or mx<bx or mx>=bx+w or my<y or my>=y+h or not InputIsMouseButtonDown(1) then return end
        if InputIsMouseButtonJustDown(1) then bank_hold={id=id,start=frame}
        elseif previous and previous.id==id and previous.frame==frame-1 then bank_hold=previous end
        if bank_hold then
            bank_hold.frame=frame
            local batch=transfer_batch(frame-bank_hold.start,10000)
            if batch then dispatch("bank_transfer",{direction=direction,amount=math.min(limit,batch)}) end
        end
    end
    transfer(274,deposit,"deposit",depositX,model.walletGold,model.bankGold)
    transfer(275,withdraw,"withdraw",withdrawX,model.bankGold,model.walletGold)
end

local essence_columns,essence_rows=4,5
local function stock_rows(key,entries)
    local cache=sorted_stock[key]
    if not cache then return entries end
    if cache.source~=entries then
        local sorted={}
        for i,entry in ipairs(entries) do sorted[i]=entry end
        table.sort(sorted,function(a,b)
            if a.amount~=b.amount then return a.amount>b.amount end
            return a.key<b.key
        end)
        cache.source,cache.rows=entries,sorted
    end
    return cache.rows
end

local function draw_essences(entries,start,limit,left,top,width,scale,mx,my)
    local column_width=(width-8)/essence_columns
    local cell_width=(column_width-3)*scale
    local stacked=column_width<50
    local pitch=stacked and 18 or 14
    local line_height=(stacked and 9 or 13)*scale
    local tip
    for i=1,math.min(limit,#entries-start+1) do
        local entry=entries[start+i-1]
        local kind=NHEssences.types[entry.key]
        local x=left+(4+(i-1)%essence_columns*column_width)*scale
        local y=top+(2+math.floor((i-1)/essence_columns)*pitch)*scale
        local value=compact(entry.amount)
        local full_width,full_height=GuiGetTextDimensions(gui,value)
        local value_scale=math.min(scale,(stacked and cell_width or cell_width*0.55)/full_width,line_height/full_height)
        local value_width=GuiGetTextDimensions(gui,value,value_scale)
        local name_space=stacked and cell_width or cell_width-value_width-2*scale
        local name=entry.name:gsub("精华$",""):gsub(" [Ee]ssence$","")
        if kind and entry.name==kind.en and GuiGetTextDimensions(gui,name,scale)>name_space then
            name=kind.shortEn
        end
        local name_width,name_height=GuiGetTextDimensions(gui,name)
        local name_scale=math.min(scale,name_space/math.max(1,name_width),line_height/name_height)
        local color=kind and kind.color or white
        tint(color)
        GuiText(gui,x,y,name,name_scale)
        tint(color)
        GuiText(gui,stacked and x or x+cell_width-value_width,y+(stacked and 9*scale or 0),value,value_scale)
        if mx>=x and mx<x+column_width*scale and my>=y and my<y+pitch*scale then
            tip={entry.name.."  "..string.format("%.0f",entry.amount),entry.source}
        end
    end
    return tip
end

local function show_production_project(id)
    tab,expansion_section,selected_entry="expansion","production",id
end

local function draw_farm(farm,y,tr,button,label,value_row,dispatch)
    if #farm.plots==0 then
        if button(412,6,y,tr("去扩建田地","Build farmland")) then
            show_production_project("farmland")
        end
        return
    end
    local plot=selected_plot and farm.plots[selected_plot]
    local crops={}
    for _,crop in ipairs(farm.crops) do crops[crop.id]=crop end
    if not plot then
        for i,entry in ipairs(farm.plots) do
            local crop=crops[entry.crop]
            local state=tr("空闲","Empty")
            if crop then
                state=crop.name.."  "..(entry.blocked and tr("库存已满","Storage full") or time_text(farm.remaining))
            end
            local title=string.format(tr("田 %d","Plot %d"),i).."   "..state
            if button(420+i,6,y+(i-1)*13,title) then selected_plot=i end
        end
        return
    end
    if button(413,6,y,tr("< 田地","< Plots")) then selected_plot=nil; return end
    local crop=crops[plot.crop]
    local title=string.format(tr("田 %d","Plot %d"),plot.id)
    label(y+14,title.." · "..(crop and crop.name or tr("选择作物","Choose crop")),white)
    local choices_y=y+28
    if crop then
        if plot.blocked then label(y+28,tr("农产库存已满","Crop storage full"),muted)
        else value_row(y+28,tr("下次分钟结算","Next settlement"),time_text(farm.remaining),white) end
        choices_y=y+42
    end
    for i,choice in ipairs(farm.crops) do
        local active=plot.crop==choice.id
        local output=rate_text(choice.plotRate)..tr("/分","/min")
        local name=(active and "["..choice.name.."]" or choice.name).."  "..output
        local detail=choice.name.."  "..output..tr("（单块田）"," per plot").."   "
            ..tr("库存 ","In storage ")..string.format("%.0f",choice.stock)
        if not choice.unlocked then detail=detail.."   "..tr("需要农业设备","Needs farming equipment") end
        if button(430+i,6,choices_y+(i-1)*13,name,active and green or choice.unlocked and gold or muted,detail)
            and choice.unlocked and not active then
            dispatch("farm_plant",{plot=plot.id,token=plot.token,crop=choice.id})
        end
    end
end

local forage_rows={
    dog={{"犬娘卡","Hound maiden card","3%"}},
    cat={{"猫娘卡","Cat maiden card","3%"}},
    queen_bee={{"蜂娘卡","Bee card","3%"}},
    dragon_egg=NHDragonLoot.odds,
    gel_pool={
        {"香料 + 激活剂","Spice + injector",NHGelPool.bonusChance.."%","同时产出 1 份香料和 1 支随机满耐久激活剂。香料存入农产库存，激活剂存入消耗品库。",
            "Adds 1 spice to crop stock and 1 random full-charge injector to supplies in the same harvest."},
        {"凝胶少女卡","Gel maiden card","3%","每轮独立抽取，获得的卡片存入藏品库。","Rolled separately each cycle. The card goes to the collection."},
    },
}

local function show_forage(species,y,tr,value_row)
    for _,reward in ipairs(forage_rows[species] or {}) do
        local name=tr(reward[1],reward[2])
        value_row(y,name,reward[3],muted,reward[4] and name,reward[4] and tr(reward[4],reward[5]))
        y=y+13
    end
    return y
end

local function find_pen(farm,species)
    if not species then return end
    for _,pen in ipairs(farm.pens) do
        if pen.species==species then return pen end
    end
end

local function draw_livestock(farm,y,tr,button,label,value_row)
    if #farm.pens==0 then
        if button(442,6,y,tr("去扩建畜牧设备","Build livestock pens")) then show_production_project("livestock") end
        if button(446,6,y+13,tr("建造凝胶池","Build gel pool")) then show_production_project("gel_pool") end
        return
    end
    local pen=find_pen(farm,selected_pen)
    if not pen then
        for i,p in ipairs(farm.pens) do
            local text=p.title.."   "..p.count.."/"..p.capacity
            if p.count>0 then
                local remaining=p.adults>0 and farm.remaining or p.growthRemaining
                text=text.."   "..(p.blocked and tr("库存已满","Storage full") or time_text(remaining))
            end
            if button(450+i,6,y+(i-1)*13,text) then selected_pen=p.species end
        end
        return
    end
    if button(443,6,y,tr("< 栏舍","< Pens")) then selected_pen=nil; return end
    label(y+14,pen.title,white)
    value_row(y+27,tr("已用 / 容量","Used / capacity"),pen.count.." / "..pen.capacity,white)
    value_row(y+40,tr("成熟 / 成长中","Adult / growing"),pen.adults.." / "..pen.juveniles,white)
    local interval=pen.petRows and tr("同伴卡抽取间隔","Companion card interval") or tr("抽取间隔","Reward roll interval")
    value_row(y+53,interval,pen.effectivePeriod and time_text(pen.effectivePeriod) or tr("未生产","Idle"),white)
    local next_y=y+66
    if pen.growthRemaining then
        local maturity=pen.species=="dragon_egg" and tr("下次孵化","Next hatch") or tr("下次成熟","Next maturity")
        value_row(next_y,maturity,time_text(pen.growthRemaining),white)
        next_y=next_y+13
    end
    if pen.blocked then
        local full=tr("畜产库存已满","Produce storage full")
        if pen.petRows then full=tr("寻物等待库存空位","Finds awaiting storage space")
        elseif pen.species=="dragon_egg" then full=tr("存钱罐已满","Bank full")
        elseif pen.species=="gel_pool" then full=tr("草药或纤维库存已满","Herb or fiber stock full") end
        label(next_y,full,muted)
        next_y=next_y+13
    elseif pen.adults>0 then
        value_row(next_y,tr("下次分钟结算","Next settlement"),time_text(farm.remaining),white)
        next_y=next_y+13
    end
    if pen.petRows then
        for _,row in ipairs(pen.petRows) do
            local detail
            if row.fraction then detail=tr("已累计 ","Saved progress ")..math.floor(row.fraction*100).."%"
            elseif row.id=="dog_find" then detail=tr("每份等概率获得 3 纤维、2 粮食或 1 草药。","Each bundle is equally likely to contain 3 fiber, 2 grain or 1 herb.")
            else detail=tr("每件为一支满弹发射器或一个诱饵。猫窝升级可找到更多种类。","Each find is one loaded launcher or one decoy. Upgrading the cattery opens more types.") end
            value_row(next_y,row.label,row.rate..tr("/分","/min"),white,row.label,detail)
            next_y=next_y+13
        end
        if (pen.findsPending or 0)>0 then
            value_row(next_y,tr("待入库物品","Items awaiting space"),compact(pen.findsPending),gold)
            next_y=next_y+13
        end
        if (pen.sharedFindsPending or 0)>0 then
            value_row(next_y,tr("猫狗共有待入库大红","Joint valuables awaiting space"),compact(pen.sharedFindsPending),gold)
            next_y=next_y+13
        end
    else
        value_row(next_y,tr("每分 ","/min ")..pen.rateLabel,pen.rateValue,white,tr("每分钟产量","Output per minute"),pen.rateLabel.."   "..pen.rateValue)
        next_y=next_y+13
    end
    if pen.rareProgress then
        value_row(next_y,tr("珍品进度","Rare treasure progress"),pen.rareProgress.."/100",gold,
            tr("下次珍品","Next rare treasure"),tr("每次寻宝增加 33 点，满 100 点时本次交付珍品，余数保留。","Each discovery adds 33 points. At 100 the discovery is rare and the remainder carries over."))
        next_y=next_y+13
    end
    next_y=show_forage(pen.species,next_y,tr,value_row)
    if pen.species=="dragon_egg" and (farm.dragonPending or 0)>0 then
        value_row(next_y,tr("已找到，待入库","Found, awaiting space"),compact(farm.dragonPending),gold)
        next_y=next_y+13
    elseif pen.species=="gel_pool" then
        if (farm.gelPending or 0)>0 then
            value_row(next_y,tr("待入库激活剂","Injectors awaiting space"),compact(farm.gelPending),gold)
            next_y=next_y+13
        end
        if (farm.gelSpicePending or 0)>0 then
            value_row(next_y,tr("待入库香料","Spice awaiting space"),compact(farm.gelSpicePending),gold)
            next_y=next_y+13
        end
    end
    if pen.count<pen.capacity then
        if button(444,6,next_y,tr("转化","Convert to ")..pen.young) then
            tab,shop_category,selected_entry="shop","livestock",pen.species
        end
    elseif pen.canExpand then
        if button(447,6,next_y,tr("扩建栏位","Expand capacity")) then
            show_production_project(pen.expansion)
        end
    else
        label(next_y,tr("已达饲养上限","Maximum capacity"),muted)
    end
end

local function position_work_tabs(tabs,y,width,scale,tr,debug)
    local x,positions=6,{}
    for _,t in ipairs(tabs) do
        if t.key~="samples" or debug then
            local name=tr(t.zh,t.en)
            local w=GuiGetTextDimensions(gui,name,scale)/scale
            if x>6 and x+w>width-5 then x,y=6,y+13 end
            positions[#positions+1]={id=t.id,key=t.key,name=name,x=x,y=y}
            x=x+w+7
        end
    end
    return positions,y+16
end

local function draw_workshop(model,layout,scale,sh,tr,dispatch,mx,my,panels)
    local left,width=layout.middle,layout.bench
    if not model.debug and tab=="samples" then open_shop() end
    local nav,body=layout.workTabs,layout.navEnd
    local nav_end=body
    local crafting=tab=="orders"
    local gunsmith=tab=="gunsmith"
    local mechHangar=tab=="mech"
    local alchemy=crafting and recipe_category=="alchemy"
    local spells=crafting and recipe_category=="spell"
    local shopping=tab=="shop"
    local building=tab=="expansion"
    local upgrading=tab=="upgrade"
    local masteryBoard=upgrading and upgrade_section=="mastery"
    local farming=tab=="farm"
    local ranching=tab=="livestock"
    local menu=not masteryBoard and model.progression[tab] or nil
    local spellGroup
    if building then
        menu={}
        for _,project in ipairs(model.progression.expansion) do
            if project.section==expansion_section then menu[#menu+1]=project end
        end
    elseif spells then
        for _,group in ipairs(model.spellFamilies or {}) do
            if group.id==spell_family then spellGroup=group; break end
        end
        if spell_family and not spellGroup then spell_family,selected_entry=nil,nil end
        menu=spell_family and model.spellRecipes[spell_family] or model.spellFamilies
    elseif crafting then
        menu={}
        for _,recipe in ipairs(model.recipes) do
            if recipe.category==recipe_category and (not alchemy or recipe.alchemyMode==alchemy_mode) then
                menu[#menu+1]=recipe
            end
        end
    elseif shopping then
        menu={}
        for _,good in ipairs(model.shopGoods or {}) do
            if good.category==shop_category then menu[#menu+1]=good end
        end
    end
    local selected
    for _,item in ipairs(menu or {}) do
        if item.id==selected_entry then selected=item; break end
    end
    local recipe_detail=selected and (crafting or (shopping and selected.inputs))
    local outputs=recipe_detail and selected.outputs
    local catalysts=recipe_detail and selected.catalysts
    local catalyst_count=catalysts and #catalysts or 0
    local show_outputs=outputs and (#outputs>1 or (#outputs==1 and (outputs[1].name~=selected.name or catalyst_count>0)))
    local function close_salvage()
        if salvage_target and salvage_target.returnToStash then
            folded,workshop_folded=false,true
        end
        salvage_target=nil
    end
    local salvage
    if salvage_target and salvage_target.mode=="purge_material" then
        for _,mat in ipairs(model.materials or {}) do
            if mat.key==salvage_target.key and mat.amount==salvage_target.amount and mat.unloaded then salvage=mat; break end
        end
        if not salvage then close_salvage() end
    elseif salvage_target and (model.salvage_enabled or salvage_target.mode=="collectible" or salvage_target.mode=="spell_compat" or salvage_target.mode=="industrial" or salvage_target.mode=="vital") then
        local category=model.warehouse[NHStore.category(salvage_target.kind)]
        salvage=category and category[salvage_target.slot]
        if not salvage or salvage.id~=salvage_target.id or salvage.kind~=salvage_target.kind
            or (salvage_target.mode=="spell_compat" and (not salvage.spellCompat or
                (not salvage.id and salvage_target.revision~=(model.profile_revision or model.revision))))
            or (salvage_target.mode~="spell_compat" and not (salvage_target.mode=="collectible" and NHRedRelics.types[salvage.kind]
                or salvage_target.mode=="industrial" and NHIndustrialGoods and NHIndustrialGoods.types[salvage.kind]
                or salvage_target.mode=="vital" and NHVitalPickups and NHVitalPickups.types[salvage.kind]
                or salvage_target.mode=="primary" and NHPrimaryWeapons and NHPrimaryWeapons.chassis[salvage.kind] and salvage.primary_salvage
                or salvage_target.mode=="wand_contents" and salvage.kind=="wand" or salvage.salvage_yield))
            or ((salvage_target.mode=="store_contents")~=(salvage.store_contents~=nil))
            or (salvage_target.mode=="essence" and not salvage.essence) then close_salvage(); salvage=nil end
    end
    local per_card=salvage and salvage_target.mode=="essence" and salvage.essence.per_card
    local shop_bank=shopping and not salvage
    if shop_bank then
        nav_end=body+bankRowHeight
        body=nav_end
    end
    local category_tabs
    if not salvage then
        if building and not selected then category_tabs=expansion_tabs
        elseif upgrading and not selected then category_tabs=upgrade_tabs
        elseif crafting and not selected then category_tabs=recipe_tabs
        elseif shopping and not selected then category_tabs=shop_tabs
        elseif farming then category_tabs=farm_tabs
        elseif ranching then category_tabs=livestock_tabs end
    end
    local category_nav,alchemy_nav
    local function position_subtabs(navWidth)
        category_nav,body=position_work_tabs(category_tabs,nav_end,navWidth or width,scale,tr)
        if alchemy then alchemy_nav,body=position_work_tabs(alchemy_tabs,body,navWidth or width,scale,tr) end
    end
    if category_tabs then position_subtabs() end
    local function available(item)
        if crafting then return item.ready and item.unlocked~=false and not model.order_active end
        if shopping then return item.ready end
        return item.canBuy
    end
    local preview=recipe_detail and (selected.category=="medical" or selected.category=="weapons" or selected.category=="storm_products") and selected.icon
    -- Reserve the existing scrollbar's five pixels before measuring the note.
    local wrappedNote=recipe_detail and selected.note and (spells or NHKatanas.types[selected.id])
        and recipe_note_lines(selected.note,math.max(1,(width-17)*scale),scale)
    local materialID=salvage and salvage_target.mode=="purge_material" and wrap_text(salvage.key,math.max(1,(width-17)*scale),scale)
    local body_height=62
    if tab=="samples" and not salvage then body_height=82
    elseif materialID then body_height=72+12*#materialID
    elseif salvage and salvage_target.mode=="wand_contents" then body_height=65+12*#(salvage.wand_yields or {})
    elseif salvage and salvage_target.mode=="primary" then body_height=112+12*#((salvage.primary_salvage and salvage.primary_salvage.yields) or {})
    elseif gunsmith and not salvage then body_height=NHUI._gunsmithHeight()
    elseif mechHangar and not salvage then body_height=NHUI._mechUI.height(model)
    elseif masteryBoard and not salvage then body_height=134
    elseif salvage and salvage_target.mode=="spell_compat" then
        local issues=salvage_target.expected
        body_height=66+12*(#issues.missing+#issues.changed+(#issues.missing>0 and 1 or 0)+(#issues.changed>0 and 1 or 0))
    elseif salvage and salvage_target.mode=="collectible" then body_height=80+12*#NHRedRelics.resourceKeys
    elseif salvage and salvage_target.mode=="industrial" then
        local def=NHIndustrialGoods.types[salvage.kind]
        local nMats=0
        for _ in pairs(def.dismantle) do nMats=nMats+1 end
        body_height=118+12*nMats
    elseif salvage and salvage_target.mode=="vital" then body_height=104
    elseif salvage then
        body_height=77+(salvage.essence and 14 or 0)+(salvage.spell_uses~=nil and 13 or 0)+(per_card and 13 or 0)+(salvage.salvage_matrix_target and 13 or 0)
        if salvage.store_contents then body_height=body_height+13+12*#salvage.store_contents end
    elseif ranching then
        local pen=find_pen(model.farm,selected_pen)
        if livestock_page=="produce" then body_height=13*(1+#model.farm.produce)+5
        elseif pen then
            body_height=92+13*#(forage_rows[pen.species] or {})
            if pen.petRows then body_height=body_height+13*(#pen.petRows-1) end
            if (pen.findsPending or 0)>0 then body_height=body_height+13 end
            if (pen.sharedFindsPending or 0)>0 then body_height=body_height+13 end
            if pen.rareProgress then body_height=body_height+13 end
            if pen.count>0 then body_height=body_height+13 end
            if pen.growthRemaining then body_height=body_height+13 end
            if pen.species=="dragon_egg" and (model.farm.dragonPending or 0)>0 then body_height=body_height+13 end
            if pen.species=="gel_pool" then
                if (model.farm.gelPending or 0)>0 then body_height=body_height+13 end
                if (model.farm.gelSpicePending or 0)>0 then body_height=body_height+13 end
            end
        else body_height=13*math.max(2,#model.farm.pens)+5 end
    elseif farming then
        local farm=model.farm
        local plot=selected_plot and farm.plots[selected_plot]
        if farm_page=="stock" then body_height=13*(1+#farm.crops)+5
        elseif not plot then body_height=13*math.max(1,#farm.plots)+5
        else body_height=(plot.crop and 42 or 28)+13*#farm.crops+2 end
    elseif recipe_detail then
        body_height=68+12*#selected.inputs+(preview and 5 or 0)
        if spells then body_height=body_height+13 end
        if spells and selected.refundKey then body_height=body_height+13 end
        if catalyst_count>0 then body_height=body_height+13+12*catalyst_count end
        if show_outputs then body_height=body_height+13+12*#outputs end
        if outputs and outputs[1] and outputs[1].stock then body_height=body_height+13 end
        if selected.medkit then body_height=body_height+(NHSurgeryKits.types[selected.id] and 65 or 39)
        elseif foods[selected.id] then body_height=body_height+13*(1+#foods[selected.id].notesZh)
        elseif selected.note then body_height=body_height+13*(wrappedNote and #wrappedNote or 1) end
        if model.order_active and selected.unlocked==false then body_height=body_height+13 end
    elseif shopping and selected and selected.materialTrade then
        body_height=134
    elseif shopping and selected then
        body_height=86+(selected.scrap and 14 or 0)+(NHLivestock.species[selected.id] and 65 or 0)+13*#(forage_rows[selected.id] or {})
    elseif selected then body_height=80+12*#selected.costs
    elseif menu then
        body_height=5+13*math.max(1,#menu)
        if spells and spell_family then body_height=body_height+13 end
        if crafting and model.order_active then body_height=body_height+15 end
    end
    local height=workshop_folded and 20 or layout.panelHeight
    local bottom=layout.bottomY or (sh-5)
    local top=workshop_folded and (layout.workshopBarTop or (bottom-height*scale)) or (bottom-height*scale)
    panels[#panels+1]={x=left,y=top,w=width*scale,h=height*scale,slot={key="panel"}}
    local detailTop,detailBottom
    local function visibleDetail(y,h)
        return not detailTop or (y>=detailTop and y+(h or 10)<=detailBottom)
    end
    local function label(y,value,color,x)
        if not visibleDetail(y) then return end
        x=x or 6
        local txt,short=fit(value,(width-x-6)*scale,scale)
        tint(color or white)
        GuiText(gui,left+x*scale,top+y*scale,txt,scale)
        if short then GuiTooltip(gui,value,"") end
    end
    local function recipe_icon(id,y,path,size)
        if not path then return 6 end
        if not visibleDetail(y,size) then return 8+size end
        local w,h=GuiGetImageDimensions(gui,path)
        if w<=0 or h<=0 then return 6 end
        GuiImage(gui,id,left+6*scale,top+y*scale,path,1,size*scale/math.max(w,h))
        return 8+size
    end
    local function button(id,x,y,value,color,tip,detail)
        if not visibleDetail(y) then return false end
        local txt,short=fit(value,(width-x-5)*scale,scale)
        tint(color or gold)
        local clicked=GuiButton(gui,id,left+x*scale,top+y*scale,txt,scale)
        if tip or short then GuiTooltip(gui,tip or value,detail or "") end
        return clicked and not drag
    end
    dmz.panel(gui,210,left,top,width*scale,height*scale,0.78,dmz.colors.accentCyan,-79)
    local hover=mx>=left and mx<left+width*scale and my>=top and my<top+height*scale
    local toggleHint=travelSession and not workshop_folded and tr("折叠后显示旅行终端","Fold to show travel routes")
    local health=storageStatus.describe(model.storageHealth,model.lang)
    local title=(workshop_folded and "[+] " or "[-] ")..tr("藏身处","Hideout")..(health and health.attention and " !" or "")
    local tip=health and health.title or toggleHint
    local detail=health and health.detail or nil
    if health and toggleHint then detail=toggleHint.."\n"..detail end
    if button(211,6,3,title,nil,tip,detail) then
        workshop_folded=not workshop_folded
        if not workshop_folded then
            folded=true
            open_shop()
        end
        return hover
    end
    if workshop_folded then return hover end
    for _,t in ipairs(nav) do
        if button(t.id,t.x,t.y,t.name,t.key==tab and gold or muted) then
            tab,selected_entry,salvage_target=t.key,nil,nil
            selected_pen=nil
            selected_plot=nil
            return hover
        end
    end
    if shop_bank then draw_shop_bank(model,left,top+layout.navEnd*scale,width,scale,tr,dispatch,mx,my) end
    -- Keep all navigation above the scrolling body when there is room. On a
    -- narrow screen wrapped subcategories may scroll, but the main tabs stay put.
    local listHeader=(spells and spell_family and 13 or 0)+(crafting and model.order_active and 15 or 0)
    local rowList=menu and not selected and not salvage and height-body-listHeader>=17
    local function scroll_body(key,start,pitch)
        local room=height-3-start
        if room<=0 then return end
        local overflow=math.max(0,body+body_height-(height-3))
        local visible=math.max(1,math.floor(room/pitch))
        local steps=math.ceil(overflow/pitch)
        local first=scrollMenu.rows(gui,key,7102,visible+steps,visible,left,top+start*scale,width*scale,room*scale,scale,mx,my,nil,drag)
        local offset=math.min(first*pitch,overflow)
        detailTop,detailBottom=start+offset,height-3+offset
        top=top-offset*scale
        if steps>0 then width=width-5 end
    end
    local section=building and expansion_section or upgrading and upgrade_section or (spells and spell_family) or (alchemy and alchemy_mode)
        or (crafting and recipe_category) or (shopping and shop_category) or (farming and farm_page) or (ranching and livestock_page) or tab
    local viewKey=table.concat({tab,section,selected and selected.id or (farming and selected_plot) or (ranching and selected_pen) or ""},"/")
    local pageBody=not rowList and not salvage and not selected and not gunsmith and not mechHangar
    local scrollTabs=pageBody and category_tabs and height-body<38 and body+body_height>height-3
    if scrollTabs then
        position_subtabs(width-5)
        scroll_body(viewKey,nav_end,13)
    end
    for _,t in ipairs(category_nav or {}) do
        local current=building and expansion_section or upgrading and upgrade_section or ranching and livestock_page or farming and farm_page or (shopping and shop_category or recipe_category)
        if button(t.id,t.x,t.y,t.name,t.key==current and gold or muted) then
            if building then expansion_section=t.key
            elseif upgrading then upgrade_section=t.key
            elseif ranching then livestock_page,selected_pen=t.key,nil
            elseif farming then farm_page,selected_plot=t.key,nil
            elseif shopping then shop_category=t.key else recipe_category=t.key end
            selected_entry=nil
            return hover
        end
    end
    for _,t in ipairs(alchemy_nav or {}) do
        if button(t.id,t.x,t.y,t.name,t.key==alchemy_mode and gold or muted) then
            alchemy_mode,selected_entry=t.key,nil
            return hover
        end
    end
    if pageBody and not scrollTabs then scroll_body(viewKey,body,13) end
    -- Quantities and timers stay visible even when a long name needs a tooltip.
    local function value_row(y,name,value,color,tip,detail)
        if not visibleDetail(y) then return end
        local right=width-6-GuiGetTextDimensions(gui,value,scale)/scale
        local txt,short=fit(name,(right-9)*scale,scale)
        tint(muted)
        GuiText(gui,left+6*scale,top+y*scale,txt,scale)
        if short or detail then GuiTooltip(gui,name,detail or "") end
        tint(color)
        GuiText(gui,left+right*scale,top+y*scale,value,scale)
        if tip then GuiTooltip(gui,tip,detail or "") end
    end
    local function stock_table(entries,y)
        local rate_label=width<110 and tr("每分","/min") or tr("每分钟","Per min")
        local rows={{name=tr("产物","Item"),stock=tr("库存","Stock"),rate=rate_label}}
        local kennel=find_pen(model.farm,"dog")
        for _,entry in ipairs(entries) do
            local rate=rate_text(entry.perMinute)
            rows[#rows+1]={name=entry.name,stock=compact(entry.stock),rate=rate,entry=entry}
        end
        local stock_w,rate_w=0,0
        for _,r in ipairs(rows) do
            r.stockWidth=GuiGetTextDimensions(gui,r.stock,scale)
            r.rateWidth=GuiGetTextDimensions(gui,r.rate,scale)
            stock_w=math.max(stock_w,r.stockWidth)
            rate_w=math.max(rate_w,r.rateWidth)
        end
        local name_x=left+4*scale
        local rate_right=left+(width-3)*scale
        -- A scrollbar and large balances can otherwise squeeze every crop name down to "...".
        local min_name=GuiGetTextDimensions(gui,tr("草...","W..."),scale)
        local number_factor=math.min(1,(rate_right-name_x-6*scale-min_name)/(stock_w+rate_w))
        local stock_right=rate_right-rate_w*number_factor-3*scale
        local name_w=stock_right-stock_w*number_factor-3*scale-name_x
        for i,r in ipairs(rows) do
            local logicalY=y+(i-1)*13
            if visibleDetail(logicalY) then
                local row_y=top+logicalY*scale
                local entry=r.entry
                local detail=entry and string.format(tr("库存 %.0f\n每分钟产量 %s","Stock %.0f\nOutput per minute %s"),
                    entry.stock,r.rate)
                if entry and kennel and kennel.adults>0 and (entry.id=="fiber" or entry.id=="grain" or entry.id=="herb") then
                    detail=detail..tr("\n犬寻物按长期平均值计入。","\nIncludes the average from dog finds.")
                end
                tint(entry and white or muted)
                GuiText(gui,name_x,row_y,fit(r.name,name_w,scale),scale)
                if detail then GuiTooltip(gui,r.name,detail) end
                tint(entry and entry.stock>0 and white or muted)
                GuiText(gui,stock_right-r.stockWidth*number_factor,row_y,r.stock,scale*number_factor)
                if detail then GuiTooltip(gui,r.name,detail) end
                tint(entry and entry.perMinute>0 and green or muted)
                GuiText(gui,rate_right-r.rateWidth*number_factor,row_y,r.rate,scale*number_factor)
                if detail then GuiTooltip(gui,r.name,detail)
                else GuiTooltip(gui,tr("每分钟产量","Output per minute"),tr("包含设施和随行好感加成，小数结转。随机产物显示平均值。","Includes facilities and active affinity. Fractions carry over. Random yields show their average.")) end
            end
        end
    end
    local function cost(y,name,have,need,detail,essence)
        if not visibleDetail(y) then return end
        local balance=compact(have).." / "..compact(need)
        local tip=string.format("%s  %.0f / %.0f",name,have,need)
        local kind=NHEssences.types[essence]
        if not kind then
            value_row(y,name,balance,have>=need and green or gold,tip,detail)
            return
        end
        local x,right=left+6*scale,left+(width-6)*scale
        local text=name
        local amount_width=GuiGetTextDimensions(gui,balance,scale)
        if GuiGetTextDimensions(gui,text,scale)+amount_width+3*scale>right-x then
            text=tr(kind.zh:gsub("精华$",""),kind.shortEn)
        end
        local factor=math.min(1,(right-x-3*scale)/(GuiGetTextDimensions(gui,text,scale)+amount_width))
        tint(kind.color)
        GuiText(gui,x,top+y*scale,text,scale*factor)
        GuiTooltip(gui,tip,detail or "")
        tint(kind.color)
        GuiText(gui,right-amount_width*factor,top+y*scale,balance,scale*factor)
        GuiTooltip(gui,tip,detail or "")
    end
    local function order_status(y)
        local remaining=time_text(model.order_remaining)
        value_row(y,tr("生产中：","Making: ")..model.order_name,remaining,white,tr("剩余 ","Time left ")..remaining)
    end
    if materialID then
        label(body,tr("清理未加载物料","Clear unloaded material"),warning)
        scroll_body("purge_material/"..salvage.key,body+13,12)
        local y=body+13
        for _,line in ipairs(materialID) do label(y,line); y=y+12 end
        value_row(y,tr("将清理的库存","Stock to clear"),string.format("%.0f",salvage.amount),warning)
        if button(261,6,y+17,tr("保留库存","Keep stock")) then close_salvage() end
        if button(260,6,y+31,tr("确认清理此种物料","Clear this material"),warning) then
            local req=salvage_target
            close_salvage()
            dispatch("purge_material",req)
        end
    elseif salvage and salvage_target.mode=="wand_contents" then
        label(body,tr("拆解魔杖","Dismantle wand"),gold)
        scroll_body("salvage/wand",body+13,12)
        label(body+13,salvage.name)
        local y=body+26
        for _,entry in ipairs(salvage.wand_yields or {}) do
            value_row(y,entry.name,"+"..string.format("%.0f",entry.amount),green)
            y=y+12
        end
        if salvage.wand_salvage_ready then
            if button(260,6,y+2,tr("确认拆解","Dismantle item")) then
                local req=salvage_target
                close_salvage()
                dispatch("salvage",req)
                return hover
            end
        else label(y+2,salvage.wand_salvage_reason or (salvage.wand_yields and tr("资源库存空间不足","Resource storage full"))
            or tr("当前无法拆解","Dismantling unavailable"),muted) end
        if button(261,6,y+16,tr("取消","Cancel")) then close_salvage() end
    elseif salvage and salvage_target.mode=="primary" then
        NHUI._drawPrimarySalvage({left=left,getTop=function() return top end,getWidth=function() return width end,
            body=body,scale=scale,tr=tr,label=label,value_row=value_row,button=button,
            visibleDetail=visibleDetail,scroll_body=scroll_body,dispatch=dispatch,model=model},
            salvage,salvage_target,close_salvage)
    elseif salvage and salvage_target.mode=="spell_compat" then
        label(body,tr("法术兼容处理","Spell compatibility"),gold)
        scroll_body("spell_compat/"..salvage_target.slot,body+13,12)
        label(body+13,salvage.name)
        local issues=salvage_target.expected
        local y=body+26
        for _,key in ipairs({"missing","changed"}) do
            if #issues[key]>0 then
                label(y,key=="missing" and tr("缺失 · 随机替换","Missing · random replacement") or tr("旧状态失效 · 重建同名法术","Old state · rebuild same spell"),gold)
                y=y+12
                for _,id in ipairs(issues[key]) do
                    label(y,id)
                    y=y+12
                end
            end
        end
        if button(261,6,y+1,tr("保留原物","Keep original"),nil,tr("保留记录，稍后可恢复原模组。","Keep the record while you restore the original mod.")) then close_salvage() end
        if issues.blocked then
            label(y+15,tr("此杖无法原位换卡，可保留或拆解","Keep or dismantle this wand"),muted)
        elseif button(260,6,y+15,tr("确认转换","Confirm conversion"),nil,
            salvage.kind=="wand" and tr("更新杖内列出的法术，并保存到原仓位。","Update the listed spells in this wand and save it in this slot.")
                or tr("转换整叠法术，并保存到原仓位。","Convert this entire stack and save it in this slot.")) then
            local req=salvage_target
            close_salvage()
            dispatch("convert_spell",req)
        end
    elseif salvage and salvage_target.mode=="collectible" then
        local def=NHRedRelics.types[salvage.kind]
        label(body,tr("分解藏品","Dismantle collectible"),gold)
        scroll_body("salvage/"..def.id,body+13,12)
        label(body+13,tr(def.zh,def.en))
        local y=body+27
        for _,key in ipairs(NHRedRelics.resourceKeys) do
            local pack=NHStore.alchemyResources[key]
            value_row(y,tr(pack.zh,pack.en),"+"..NHRedRelics.resourceAmount,green)
            y=y+12
        end
        for _,species in ipairs({def.tarot,def.companion}) do
            local card=NHCompanions.cardDefinition(species)
            value_row(y,tr(card.zh,card.en),"+"..NHRedRelics.cardCount,green)
            y=y+12
        end
        if button(260,6,y+2,tr("确认分解","Dismantle item"),green) then
            local req=salvage_target
            close_salvage()
            dispatch("salvage",req)
            return hover
        end
        if button(261,6,y+15,tr("取消","Cancel")) then close_salvage() end
    elseif salvage and salvage_target.mode=="industrial" then
        local def=NHIndustrialGoods.types[salvage.kind]
        local r=NHIndustrialGoods.rarities[def.rarity]
        local count=salvage.count or 1
        label(body,tr("战利品处理","Loot processing"),gold)
        scroll_body("salvage/ind/"..def.id,body+13,12)
        label(body+13,string.format("%s [%s] ×%d",tr(def.zh,def.en),tr(r.zh,r.en),count),r.color)
        local y=body+27
        value_row(y,tr("单件售价","Unit sell"),tostring(def.sellPrice).."g",gold)
        y=y+12
        if count>1 then
            value_row(y,tr("整组售价","Stack sell"),tostring(def.sellPrice*count).."g",gold)
            y=y+12
        end
        label(y,tr("拆解产出（单件 / 整组）","Dismantle yield (1 / stack)"),muted)
        y=y+12
        for _,matKey in ipairs(NHMaterials.order) do
            local perUnit=def.dismantle[matKey]
            if perUnit then
                local mdef=NHMaterials.types[matKey]
                local valStr=count>1 and ("+"..perUnit.." / +"..(perUnit*count)) or ("+"..perUnit)
                value_row(y,tr(mdef.zh,mdef.en),valStr,green)
                y=y+12
            end
        end
        local function sendInd(mode,qty)
            local req={mode=mode,kind=salvage_target.kind,slot=salvage_target.slot,id=salvage_target.id,quantity=qty}
            if qty=="all" or count<=1 then close_salvage() end
            dispatch("industrial_trade",req)
        end
        if button(7640,6,y+2,tr("出售 ×1 (+%dg)","Sell x1 (+%dg)"):format(def.sellPrice),gold) then sendInd("sell",1); return hover end
        y=y+13
        if count>1 then
            if button(7641,6,y+2,tr("出售整组 ×%d (+%dg)","Sell stack x%d (+%dg)"):format(count,def.sellPrice*count),gold) then sendInd("sell","all"); return hover end
            y=y+13
        end
        if button(7642,6,y+2,tr("拆解 ×1","Dismantle x1"),green) then sendInd("dismantle",1); return hover end
        y=y+13
        if count>1 then
            if button(7643,6,y+2,tr("拆解整组 ×%d","Dismantle stack x%d"):format(count),green) then sendInd("dismantle","all"); return hover end
            y=y+13
        end
        if button(261,6,y+2,tr("返回","Back")) then close_salvage() end
    elseif salvage and salvage_target.mode=="vital" then
        local def=NHVitalPickups.types[salvage.kind]
        label(body,tr("分解藏品","Dismantle collectible"),gold)
        scroll_body("salvage/vital/"..def.kind,body+13,12)
        label(body+13,tr(def.zh,def.en))
        local y=body+27
        local cardLabel=def.cardPool=="tarot" and tr("随机塔罗牌","Random tarot card") or tr("随机同伴卡","Random companion card")
        value_row(y,cardLabel,"+"..def.cardCount,gold)
        y=y+12
        value_row(y,tr("4 种通常材料（各）","4 Standard mats (each)"),"+"..def.standardAmount,green)
        y=y+12
        value_row(y,tr("4 种超材料（各）","4 Metamaterials (each)"),"+"..def.metaAmount,green)
        y=y+12
        if button(260,6,y+2,tr("确认分解","Dismantle item"),green) then
            local req=salvage_target
            close_salvage()
            dispatch("salvage",req)
            return hover
        end
        if button(261,6,y+15,tr("取消","Cancel")) then close_salvage() end
    elseif salvage then
        label(body,tr("拆解","Dismantle"),gold)
        scroll_body("salvage/"..salvage.kind.."/"..salvage_target.mode,body+13,12)
        label(body+13,salvage.name)
        local y=body+27
        local extract=salvage_target.mode=="essence"
        local amount,stock=salvage.salvage_yield,salvage.salvage_stock
        if salvage.store_contents then
            label(y,salvage.missingMaterials and tr("全部存入物料库，含未加载物料","Store all contents, including unloaded") or tr("存入物料库","Store in bulk storage"),muted)
            y=y+13
            for _,entry in ipairs(salvage.store_contents) do
                value_row(y,entry.unloaded and ("! "..(entry.key or entry.name)) or entry.name,"+"..compact(entry.amount),
                    entry.unloaded and warning or green,nil,string.format("%.0f",entry.amount))
                y=y+12
            end
        end
        if salvage.essence then
            local essence=tr("精华","Essence")
            local scrap=tr("碎片","Scrap")
            local choice=extract and "["..essence.."]" or essence
            if button(262,6,y,choice,extract and gold or muted) then salvage_target.mode="essence"; return hover end
            local x=13+GuiGetTextDimensions(gui,choice,scale)/scale
            if button(263,x,y,extract and scrap or "["..scrap.."]",extract and muted or gold) then
                salvage_target.mode="scrap"; return hover
            end
            y=y+14
        end
        if salvage.spell_uses~=nil then
            value_row(y,tr("剩余次数","Charges left"),salvage.spell_uses<0 and "∞" or tostring(salvage.spell_uses),
                white,nil,tr("剩余次数不影响回收量","Remaining charges do not affect the yield"))
            y=y+13
        end
        if extract then
            amount,stock=salvage.essence.amount,salvage.essence.stock
            if per_card then
                local full=tr("每张满额","Per full card")
                local detail=salvage.essence.basis
                if detail then
                    detail=detail.."\n"..tr("每 1 点标称治疗量折合 1 个治疗精华。",
                        "1 HP of potential healing yields 1 healing essence.")
                else
                    detail=tr("按原版满次数估算伤害或功能价值。\n无限次按 20 次计。超过 375 的部分\n按八分之一折算，整卡四舍五入。",
                        "Priced by damage or utility at full charges.\nUnlimited spells use a 20-cast reference.\nValue above 375 counts at one eighth.\nThe total is rounded to the nearest unit.")
                end
                value_row(y,full,tostring(per_card),white,full,detail)
                y=y+13
            end
            value_row(y,salvage.essence.name,"+"..amount,green)
            value_row(y+12,tr("当前库存","In storage"),compact(stock),white,string.format("%.0f",stock))
        else
            label(y,salvage.salvage_name.." +"..amount,green)
            label(y+12,tr("当前库存 ","In storage ")..compact(stock),muted)
            if salvage.salvage_matrix_target then
                y=y+13
                if (salvage.salvage_matrix_bonus or 0)>0 then
                    label(y+12,tr("满 10 提纯 · 炼金基质 +1！","10/10 refined · Alchemical matrix +1!"),green)
                else
                    local p=salvage.salvage_matrix_progress or 0
                    label(y+12,string.format(tr("炼金基质提纯：%d/%d -> %d/%d","Matrix progress: %d/%d -> %d/%d"),
                        p,salvage.salvage_matrix_target,p+1,salvage.salvage_matrix_target),gold)
                end
            end
        end
        local matrixFits=(salvage.salvage_matrix_bonus or 0)==0 or (salvage.salvage_matrix_stock or 0)<NHStore.maxResourceAmount
        if salvage.materials_fit==false then label(y+26,tr("物料库空间不足","Material storage full"),muted)
        elseif amount<=NHStore.maxResourceAmount-stock and matrixFits then
            local confirm=salvage.store_contents and tr("存放并拆解","Store and dismantle")
                or extract and tr("确认提取","Extract essence") or tr("确认拆解","Dismantle item")
            if button(260,6,y+26,confirm,green) then
                local req=salvage_target
                close_salvage()
                dispatch("salvage",req)
                return hover
            end
        else label(y+26,tr("库存已满","Storage full"),muted) end
        if button(261,6,y+38,tr("取消","Cancel")) then close_salvage() end
    elseif ranching then
        if livestock_page=="produce" then stock_table(model.farm.produce,body)
        else draw_livestock(model.farm,body,tr,button,label,value_row) end
    elseif farming then
        if farm_page=="stock" then stock_table(model.farm.crops,body)
        else draw_farm(model.farm,body,tr,button,label,value_row,dispatch) end
    elseif recipe_detail then
        local back=tr("< 返回配方","< Recipes")
        local confirm=tr("确认制造","Confirm craft")
        if shopping then
            back,confirm=tr("< 产物转化","< Storm products"),tr("确认加工","Process")
        elseif spells then
            back,confirm="< "..spellGroup.name,tr("合成法术","Craft spell")
        elseif alchemy then
            if alchemy_mode=="synthesis" then
                back,confirm=tr("< 炼成","< Synthesis"),tr("确认炼成","Synthesize")
            elseif alchemy_mode=="rubedo" then
                back,confirm=tr("< 红化","< Rubedo"),tr("确认红化","Transmute")
            elseif alchemy_mode=="logistics" then
                back,confirm=tr("< 后勤资源包","< Logistics packs"),tr("制作资源包","Craft packs")
            else
                back,confirm=tr("< 分解","< Decomposition"),tr("确认分解","Decompose")
            end
        end
        if button(240,6,body,back) then selected_entry=nil; return hover end
        scroll_body("recipe/"..selected.id,body+13,12)
        local x=recipe_icon(610,body+14,preview,16)
        label(body+(preview and 17 or 14),show_outputs and selected.name or selected.name.." ×"..selected.output,available(selected) and green or white,x)
        local y=body+(preview and 32 or 27)
        value_row(y,tr("交付","Delivery"),tr("即时完成","Instant"),white)
        if outputs and outputs[1] and outputs[1].stock then
            y=y+13
            value_row(y,tr("成品库存","In storage"),compact(outputs[1].stock),white,string.format("%.0f",outputs[1].stock))
        end
        y=y+13
        if spells then
            local names=spell_types[selected.spellType]
            label(y,tr(names[1],names[2])..tr(" -> 法术仓库"," -> Spell storage"),muted)
            y=y+13
            if selected.refundKey then
                local family=NHEssences.types[selected.refundKey]
                label(y,tr("拆解得 ","Extracts to ")..selected.refundAmount.." "..tr(family.zh,family.en),family.color)
                y=y+13
            end
        end
        label(y,tr("原料  库存 / 所需","Ingredients  stock / cost"),muted)
        for _,input in ipairs(selected.inputs) do
            y=y+12
            cost(y,input.name,input.available,input.amount,input.detail,input.essence)
        end
        if catalyst_count>0 then
            y=y+13
            label(y,tr("催化剂（完工归还）","Catalyst (returned)"),muted)
            local detail=tr("开工时暂存，完成后原数归还。","Held when the batch starts and returned in full at completion.")
            for _,sample in ipairs(catalysts) do
                y=y+12
                if sample.held and sample.held>0 then
                    local held=tr("暂存 ","Held ")..string.format("%.0f",sample.held)
                    value_row(y,sample.name,held,green,held,tr("当前库存 ","Stock ")..string.format("%.0f",sample.available).."\n"..detail)
                else
                    cost(y,sample.name,sample.available,sample.amount,detail)
                end
            end
        end
        if show_outputs then
            y=y+13
            label(y,catalyst_count>0 and tr("净产出","Net output") or tr("每批产出","Batch output"),muted)
            for _,result in ipairs(outputs) do
                y=y+12
                value_row(y,result.name,"×"..compact(result.amount),white,result.name.." ×"..result.amount)
            end
        end
        if selected.medkit then
            y=y+13
            value_row(y,tr("使用次数","Uses"),tostring(selected.medkit.uses),white)
            y=y+13
            value_row(y,tr("每次回血","Healing per use"),selected.medkit.healPercent..tr("% 最大生命","% max HP"),white)
            if selected.medkit.castFrames then
                y=y+13
                value_row(y,tr("使用时间","Use time"),(selected.medkit.castFrames/60)..tr(" 秒"," s"),white)
            end
            if NHSurgeryKits.types[selected.id] then
                y=y+13
                label(y,tr("清除负面状态","Clears harmful conditions"),white)
                y=y+13
                label(y,tr("受伤时仍可继续手术","Surgery continues through damage."),muted)
            end
        elseif foods[selected.id] then
            local food=foods[selected.id]
            y=y+13
            label(y,tr("每份 "..food.uses.." 口",food.uses.." bites per portion"),white)
            for _,line in ipairs(tr(food.notesZh,food.notesEn)) do
                y=y+13
                label(y,line,muted)
            end
        elseif selected.note then
            if wrappedNote then
                for _,line in ipairs(wrappedNote) do
                    y=y+13
                    label(y,line,muted)
                end
            else
                y=y+13
                label(y,selected.note,muted)
            end
        end
        y=y+15
        if model.order_active then
            order_status(y)
            if selected.unlocked==false then
                y=y+13
                label(y,selected.reason,muted)
            end
        elseif available(selected) then
            if button(214,6,y,confirm,green) then dispatch("craft",{id=selected.id}) end
        else label(y,selected.reason or tr("材料或空位不足","Need stock or space"),muted) end
    elseif shopping and selected and selected.materialTrade then
        if button(240,6,body,tr("< 返回列表","< Offers")) then selected_entry=nil; return hover end
        scroll_body(viewKey,body+13,12)
        local tierTag=selected.isMeta and tr(" · 超材料"," · Meta") or tr(" · 通常材料"," · Standard")
        label(body+14,selected.name..tierTag,selected.color or white,recipe_icon(610,body+14,selected.icon,12))
        value_row(body+28,tr("藏身处库存","Hideout stock"),compact(selected.stock),selected.stock>0 and white or muted)
        local surgeColor=selected.multiplier>1 and warning or gold
        local buyPriceStr=selected.multiplier>1
            and string.format("%d %s (×%.2g)",selected.unitBuy,tr("金","g"),selected.multiplier)
            or string.format("%d %s (1.0×)",selected.unitBuy,tr("金","g"))
        value_row(body+41,tr("当前买价","Buy unit"),buyPriceStr,surgeColor,
            tr("基础买价为收购价 4 倍，同轮风暴大量购入触发稀缺溢价","Base buy price is 4x sell price; bulk buying surges per storm cycle"))
        local surgeStatus=selected.tierIndex>=selected.maxTier
            and tr("已达溢价上限 2.5× · 风暴结束重置","Max surge 2.5x · resets after storm")
            or string.format(tr("本轮已购 %d · 距涨价余 %d（风暴后重置）","Bought %d · %d to next tier (resets after storm)"),selected.purchased,selected.nextStepRemaining)
        label(body+54,surgeStatus,selected.multiplier>1 and warning or muted)
        local bx=6
        for bi,b in ipairs(selected.buyBatches or {}) do
            local cap=string.format(tr("买×%d","+%d"),b.qty)
            local tip=string.format(tr("购入 %s ×%d\n耗金 %d（含跨档溢价）","Buy %s x%d\nCost %dg (marginal surge)"),selected.name,b.qty,b.cost)
            if button(7600+bi,bx,body+68,cap,b.canBuy and green or muted,tip) and b.canBuy then
                dispatch("trade_material",{mode="buy",key=selected.key,quantity=b.qty})
                return hover
            end
            bx=bx+GuiGetTextDimensions(gui,cap,scale)/scale+8
        end
        value_row(body+84,tr("收购单价","Sell unit"),string.format("%d %s",selected.sellPrice,tr("金","g")),green)
        local sx=6
        for si,s in ipairs(selected.sellBatches or {}) do
            local cap=string.format(tr("卖×%d","-%d"),s.qty)
            local tip=string.format(tr("出售 %s ×%d\n入账 +%d 金","Sell %s x%d\nGain +%dg"),selected.name,s.qty,s.gold)
            if button(7610+si,sx,body+98,cap,s.canSell and gold or muted,tip) and s.canSell then
                dispatch("trade_material",{mode="sell",key=selected.key,quantity=s.qty})
                return hover
            end
            sx=sx+GuiGetTextDimensions(gui,cap,scale)/scale+8
        end
        if selected.stock>0 then
            local allCap=tr("全卖","All")
            local allTip=string.format(tr("出售全部 %d 件\n入账 +%d 金","Sell all %d\nGain +%dg"),selected.stock,selected.sellAllGold)
            if button(7620,sx,body+98,allCap,selected.canSellAll and gold or muted,allTip) and selected.canSellAll then
                dispatch("trade_material",{mode="sell",key=selected.key,quantity=selected.stock})
                return hover
            end
        end
        if selected.walletPaused then
            label(body+113,selected.reason or tr("等待钱包同步。","Waiting for wallet settlement."),gold)
        end
    elseif shopping and selected and selected.yield then
        if button(240,6,body,tr("< 返回列表","< Offers")) then selected_entry=nil; return hover end
        scroll_body(viewKey,body+13,12)
        label(body+14,selected.name,white,recipe_icon(610,body+14,selected.icon,12))
        label(body+27,tr("资源  库存 / 所需","Resource  stock / cost"),muted)
        cost(body+39,selected.resourceName,selected.resourceStock,selected.quantity)
        local y=body+52
        value_row(y,tr("存钱罐金币","Bank gold"),tostring(selected.yield.gold),green)
        y=y+13
        if available(selected) then
            if button(258,6,y,tr("确认出售","Sell"),green) then dispatch("shop_buy",{id=selected.id}) end
        else label(y,selected.reason,gold) end
    elseif shopping and selected then
        if button(240,6,body,tr("< 返回列表","< Offers")) then selected_entry=nil; return hover end
        scroll_body(viewKey,body+13,12)
        label(body+14,selected.name,white)
        value_row(body+27,tr("数量","Quantity"),string.format("%.0f",selected.quantity),white)
        local destination=selected.category=="materials" and tr("物料","Materials") or tr("消耗品","Supplies")
        local animal=NHLivestock.species[selected.id]
        if animal then destination=tr(animal.pen[1],animal.pen[2]) end
        if selected.scrap then
            value_row(body+40,tr("奥术物质","Arcane matter"),tostring(selected.scrap),white)
        else value_row(body+40,animal and tr("送往","Destination") or tr("入库","Warehouse"),destination,white) end
        if selected.scrap then
            value_row(body+53,tr("保单","Policy"),selected.insured and tr("已投保","Active") or tr("未投保","Uninsured"),gold)
        else value_row(body+53,tr("耗金","Gold cost"),string.format("%.0f",selected.price),gold) end
        local confirm_y=body+70
        if selected.scrap then
            label(confirm_y,tr("致命伤时返回出生点，随身金留在原地。","Return to spawn on lethal damage. Carried gold stays behind."),muted)
            confirm_y=confirm_y+14
        end
        if animal then
            local pen=find_pen(model.farm,selected.id)
            local count,capacity=pen and pen.count or 0,pen and pen.capacity or 0
            value_row(confirm_y,tr("已用 / 容量","Used / capacity"),count.." / "..capacity,white)
            confirm_y=confirm_y+13
            if animal.growth>0 then
                value_row(confirm_y,selected.id=="dragon_egg" and tr("孵化时间","Incubation") or tr("成长时间","Growth time"),time_text(animal.growth/60),white)
                confirm_y=confirm_y+13
            end
            local current=pen and pen.effectivePeriod
            local petPen=selected.id=="dog" or selected.id=="cat"
            value_row(confirm_y,petPen and tr("同伴卡抽取间隔","Companion card interval") or tr("当前抽取间隔","Reward roll interval"),current and time_text(current) or tr("未生产","Idle"),white)
            confirm_y=confirm_y+13
            if count<capacity then
                local period=time_text(animal.period/60/(count+1))
                value_row(confirm_y,tr("转化后全部成熟","Once all mature"),period,green,
                    petPen and tr("全部成熟后的同伴卡抽取间隔","Companion card interval once all are mature")
                        or tr("全部成熟后的抽取间隔","Roll interval once all are mature"))
                confirm_y=confirm_y+13
            end
            if pen then
                value_row(confirm_y,tr("每分 ","/min ")..pen.rateLabel,pen.rateValue,white,tr("当前每分钟产量","Current output per minute"),pen.rateLabel.."   "..pen.rateValue)
            end
            confirm_y=show_forage(selected.id,confirm_y+13,tr,value_row)
        end
        if available(selected) then
            if button(258,6,confirm_y,selected.scrap and tr("投保","Insure") or tr("确认转化","Convert gold"),green) then
                dispatch("shop_buy",{id=selected.id,pen=selected.pen})
            end
        else label(confirm_y,selected.reason,gold) end
    elseif selected then
        if button(240,6,body,tr("< 返回列表","< Projects")) then selected_entry=nil; return hover end
        scroll_body(viewKey,body+13,12)
        label(body+14,selected.name,available(selected) and green or white)
        label(body+27,tr("当前：","Now: ")..selected.current)
        if selected.next then label(body+39,tr("升级后：","Next: ")..selected.next) end
        local y=body+51
        if selected.id=="support" and model.bombardmentText then
            label(y,model.bombardmentText,gold)
            y=y+13
        end
        if #selected.costs>0 then
            label(y,tr("物料  库存 / 所需","Materials  stock / cost"),muted)
            for _,input in ipairs(selected.costs) do
                y=y+12
                cost(y,input.name,input.available,input.amount,input.detail,input.key)
            end
            y=y+13
        end
        if selected.canBuy then
            local confirm=tab=="expansion" and tr("确认扩建","Confirm build") or tr("确认升级","Confirm upgrade")
            if button(241,6,y,confirm,green) then
                dispatch("buy_upgrade",{id=selected.id,level=selected.level})
                selected_entry=nil
            end
        elseif selected.planned then label(y,tr("尚未开放","In development"),muted)
        elseif selected.maxed then label(y,tr("已完成","Complete"),muted)
        elseif selected.id=="agri_equipment" and model.farm and #model.farm.plots==0 then
            label(y,tr("先开垦一块田","Build a field first"),muted)
        else label(y,tr("所需物料不足","Insufficient stock"),gold) end
    elseif gunsmith then
        NHUI._drawGunsmith({left=left,getTop=function() return top end,getWidth=function() return width end,
            body=body,scale=scale,tr=tr,label=label,value_row=value_row,button=button,cost=cost,
            visibleDetail=visibleDetail,scroll_body=scroll_body,dispatch=dispatch,model=model})
    elseif mechHangar then
        NHUI._drawMechHangar({left=left,getTop=function() return top end,getWidth=function() return width end,
            body=body,scale=scale,tr=tr,label=label,value_row=value_row,button=button,cost=cost,
            visibleDetail=visibleDetail,scroll_body=scroll_body,dispatch=dispatch,model=model})
    elseif masteryBoard then
        NHUI._drawMasteryBoard({left=left,top=top,width=width,body=body,scale=scale,tr=tr,
            visibleDetail=visibleDetail,model=model})
    elseif menu then
        local y=body
        if spells and spell_family then
            if button(226,6,y,"< "..spellGroup.name,spellGroup.color or gold,tr("返回法术分类","Back to spell groups")) then
                spell_family=nil
                return hover
            end
            y=y+13
        end
        if crafting and model.order_active then
            order_status(y)
            y=y+15
        end
        if crafting and #menu==0 then label(y,tr("暂无配方","No recipes yet"),muted) end
        if shopping and #menu==0 then label(y,tr("暂无商品","No goods for sale"),muted) end
        local first,count=0,#menu
        if rowList then
            local room=height-y-3
            local visible=math.max(1,math.floor(room/13))
            first=scrollMenu.rows(gui,tab.."/"..section,7100,#menu,visible,left,top+y*scale,width*scale,room*scale,scale,mx,my,nil,drag)
            count=math.min(count,visible)
            if #menu>visible then width=width-5 end
        end
        for i=1,count do
            local item=menu[first+i]
            local row_y=y+(i-1)*13
            local color=available(item) and green or white
            if item.planned or item.maxed or item.unlocked==false then color=muted end
            if spells and not spell_family then color=item.color or gold end
            local x=(crafting or shopping) and recipe_icon(600+i,row_y,item.icon,10) or 6
            if item.materialTrade and item.listRight then
                local rw=GuiGetTextDimensions(gui,item.listRight,0.85*scale)
                local rx=left+(width-5)*scale-rw
                if visibleDetail(row_y) then
                    tint(item.multiplier>1 and warning or muted)
                    GuiText(gui,rx,top+(row_y+1)*scale,item.listRight,0.85*scale)
                end
            end
            if button(i<=5 and 243+i or 7200+i,x,row_y,item.name,color,item.actionId and item.name,item.actionId) then
                if spells and not spell_family then spell_family=item.id else selected_entry=item.id end
                return hover
            end
        end
    else
        if button(216,6,body+3,tr("生成测试魔杖和混合瓶","Spawn wand and flask")) then dispatch("preview_items") end
        label(body+17,tr("在脚边拾取样品","Pick up the samples at your feet"),muted)
        if button(217,6,body+33,tr("重发测试针剂包","Reissue test pouch"),gold,
            tr("替换现有针剂包，内含两支激活剂。","Replace the current pouch with two doses.")) then dispatch("restock") end
        if button(480,6,body+49,tr("领取全部召唤卡","Claim all summon cards"),gold,
            string.format(tr("共 %d 种召唤卡，每种各发一张满耐久卡。","One full-charge card for each of the %d companions."),#NHCompanions.order)) then
            warehouse_tab,transfer_slot="collection",1
            dispatch("test_cards")
        end
        if button(481,6,body+65,tr("领取空卡片夹","Claim empty card wallet"),gold) then
            warehouse_tab,transfer_slot="equipment",1
            dispatch("test_wallet")
        end
    end
    return hover
end

local function draw_surgery(cast,tr,x,y,width,scale)
    local isDose=cast.kind=="dose"
    local d=isDose and NHInjectors.get(cast.subtype) or nil
    local format=isDose and (d and (tr(d.zh,d.en).." %.1fs") or tr("注射中 %.1f 秒","Injecting %.1f s"))
        or NHFirearms.packs[cast.kind] and tr("补弹中  %.1f 秒","Resupply  %.1f s")
        or NHShields.chargers[cast.kind] and tr("充能中  %.1f 秒","Charging  %.1f s")
        or NHMedkits.types[cast.kind] and tr("治疗中  %.1f 秒","Treating  %.1f s")
        or tr("手术中  %.1f 秒","Surgery  %.1f s")
    local caption=string.format(format,math.ceil((cast.total-cast.elapsed)/6)/10)
    local factor=math.min(scale,width/GuiGetTextDimensions(gui,caption))
    local barCol=isDose and (d and d.color or {0.32,0.92,1.0})
        or NHSurgeryKits.types[cast.kind] and {0.26,0.90,0.95}
        or NHFirearms.packs[cast.kind] and gold
        or NHShields.chargers[cast.kind] and {0.34,0.80,1.0}
        or (cast.kind=="bandage" and white or green)
    tint(white)
    GuiText(gui,x,y,caption,factor)
    local pixel="data/ui_gfx/1px_white.png"
    tint(muted)
    GuiImage(gui,5031,x,y+12*scale,pixel,0.4,width,2*scale)
    if cast.elapsed>0 then
        GuiZSetForNextWidget(gui,-81)
        tint(barCol)
        GuiImage(gui,5032,x,y+12*scale,pixel,1,width*cast.elapsed/cast.total,2*scale)
    end
end

local function slot_uses(slot,doseCapacity)
    local kind=slot.kind
    local view=slot.view or slot
    local red=NHRedRelics.types[kind]
    if red and view.remaining~=nil then return view.remaining,red.item.remaining end
    if NHFirearms.rigs[kind] then return view.reserve or 0,NHFirearms.rigs[kind].capacity end
    local blade=NHKatanas.types[kind]
    if blade and blade.magazine then return view.rounds or blade.magazine,blade.magazine end
    local firearm=NHFirearms.items[kind]
    if firearm and firearm.magazine and view.rounds~=nil then return view.rounds,firearm.magazine end

    local capacity=NHMedkits.capacity(kind)
    if guns[kind] then capacity=guns[kind].capacity
    elseif foods[kind] then capacity=foods[kind].uses
    elseif NHEquipment.links[kind] then capacity=NHEquipment.links[kind].uses
    elseif kind=="summon_card" then capacity=NHCompanions.cardCapacity(view.species or slot.species)
    elseif kind=="dose" then capacity=doseCapacity end
    return slot.remaining or capacity,capacity
end

local function draw_travel_panel(v,layout,scale,sh,tr,dispatch,mx,my,panels,fresh)
    if not travelSession.entries then
        local entries={}
        for _,group in ipairs(v.groups) do
            entries[#entries+1]=group
            if travelSession.expanded[group.world] then
                for _,route in ipairs(group.routes) do entries[#entries+1]=route end
            end
        end
        travelSession.entries=entries
    end
    local entries=travelSession.entries
    local pitch,header=22,27
    local bottom=layout.bottomY or (sh-5)
    local topLimit=layout.travelBottom or (bottom-24*scale)
    local maxH=math.max(header+pitch+4,math.min(layout.panelHeight-24,math.floor((topLimit-5)/scale)))
    local visible=math.min(#entries,math.max(1,math.floor((maxH-header-4)/pitch)))
    local left,width=layout.middle,layout.bench*scale
    local height=(header+visible*pitch+4)*scale
    local top=math.max(5,topLimit-height)
    panels[#panels+1]={x=left,y=top,w=width,h=height,slot={key="panel"}}
    dmz.panel(gui,7350,left,top,width,height,0.78,dmz.colors.accentGold,-79)
    local function line(x,y,value,color,size,room,detail)
        size=math.max(size*0.85,math.min(size,room/math.max(1,GuiGetTextDimensions(gui,value,1))))
        local text,short=fit(value,room,size)
        tint(color)
        GuiText(gui,x,y,text,size)
        if short or detail then GuiTooltip(gui,value,detail or "") end
    end
    local x,y=left+5*scale,top+header*scale
    local w=width-10*scale
    line(x,top+3*scale,tr("旅行终端","Travel terminal"),gold,scale,w)
    line(x,top+15*scale,tr("点击航点开启传送门","Click a stop to open its portal"),muted,0.85*scale,w)
    local arrived=travelSession.frame==GameGetFrameNum()
    local first=scrollMenu.rows(gui,"travel/routes",7352,#entries,visible,x,y,w,pitch*visible*scale,scale,mx,my,arrived and 0 or nil,drag)
    if #entries>visible then w=w-6*scale end
    for slot=1,visible do
        local row=entries[first+slot]
        local hovered=mx>=x and mx<x+w and my>=y and my<y+pitch*scale
        local clicked=hovered and not drag and not fresh and not arrived and InputIsMouseButtonJustDown(1)
        local active=row.kind and row.kind==v.gateKind and row.x==v.gateX and row.y==v.gateY
        if hovered or active then
            GuiZSetForNextWidget(gui,-79)
            GuiImage(gui,7360+slot,x,y,"data/ui_gfx/1px_white.png",hovered and 0.17 or 0.09,w,pitch*scale)
        end
        if row.routes then
            local world=row.world
            local name=tr("主世界","Main world")
            if world<0 then name=tr("西 %d 平行世界","West world %d"):format(-world)
            elseif world>0 then name=tr("东 %d 平行世界","East world %d"):format(world) end
            local expanded=travelSession.expanded[world]
            local title=(expanded and "[-] " or "[+] ")..name
            line(x+2*scale,y,title,gold,scale,w-4*scale)
            line(x+5*scale,y+11*scale,tr("已解锁 %d 站","Stops unlocked: %d"):format(#row.routes),muted,0.85*scale,w-7*scale)
            if clicked then
                travelSession.expanded[world]=not expanded
                travelSession.entries=nil
            end
        else
            local name,detail=travelRoutes.label(row,tr)
            local pos=("(%d, %d)"):format(row.x,row.y)
            line(x+5*scale,y,(active and "> " or "")..name,active and green or white,scale,w-7*scale,pos)
            line(x+5*scale,y+11*scale,detail~="" and detail or pos,muted,0.85*scale,w-7*scale)
            if clicked then dispatch("travel_to",row.index) end
        end
        y=y+pitch*scale
    end
end

-- === Gunsmith & Layered Primary Weapon Rendering (zero extra upvalues in draw_case/draw_workshop) ===
NHUI._gunsmith = {
    kind = "primary_ar",
    build = { p = 0, a = 0, b = 0, m = 0, slotA = nil, slotB = nil, slotC = nil },
}

function NHUI.gunsmithState()
    return NHUI._gunsmith
end

function NHUI._drawMechHangar(ctx)
    ctx.gui = gui
    ctx.dmz = dmz
    ctx.tint = tint
    ctx.fit = fit
    ctx.drag = drag
    ctx.colors = { white = white, gold = gold, green = green, muted = muted, warning = warning }
    return NHUI._mechUI.draw(ctx)
end

function NHUI._drawPrimaryLayers(guiObj, baseId, cx, cy, boxW, boxH, kind, build, alpha, z)
    local def = NHPrimaryWeapons and NHPrimaryWeapons.chassis[kind]
    if not def then return false end
    local layerList, tipX = NHPrimaryWeapons.layers(kind, build)
    if not layerList or #layerList == 0 then return false end
    local cw = def.canvasW or 112
    local ch = def.canvasH or 56
    local vw = math.max(cw, (tipX or cw) + 2)
    local vh = ch
    local zoom = math.min(boxW / vw, boxH / vh)
    if zoom <= 0 then return false end
    local x0 = cx - vw * zoom * 0.5
    local y0 = cy - vh * zoom * 0.5
    local baseZ = z or -83
    local baseAlpha = alpha or 1
    for li, L in ipairs(layerList) do
        GuiZSetForNextWidget(guiObj, baseZ + (L.dz or 0))
        if L.r ~= 1 or L.g ~= 1 or L.b ~= 1 then
            GuiColorSetForNextWidget(guiObj, L.r, L.g, L.b, 1)
        end
        GuiImage(guiObj, baseId + li, x0 + L.ox * zoom, y0 + L.oy * zoom, L.image, baseAlpha * (L.a or 1), zoom)
    end
    return true
end

local function gunsmithCostList(kind, build, resources, tr)
    local resCost, sellValue, fee = NHPrimaryWeapons.buildCost(kind, build)
    local rows = {}
    local affordable = true
    local function push(key, def)
        local amt = resCost and resCost[key]
        if amt and amt > 0 and def then
            local avail = (resources and resources[key]) or 0
            if avail < amt then affordable = false end
            rows[#rows + 1] = { key = key, name = tr(def.zh, def.en), amount = amt, available = avail }
        end
    end
    for _, key in ipairs(NHMaterials.order) do push(key, NHMaterials.types[key]) end
    for _, key in ipairs(NHEssences.order) do push(key, NHEssences.types[key]) end
    return rows, affordable, sellValue or 0, fee or 10
end

function NHUI._gunsmithHeight()
    local gs = NHUI._gunsmith
    local resCost = NHPrimaryWeapons and NHPrimaryWeapons.buildCost(gs.kind, gs.build) or {}
    local nCost = 0
    for _, amt in pairs(resCost) do if amt and amt > 0 then nCost = nCost + 1 end end
    return 181 + 11 * math.max(1, nCost)
end

function NHUI._drawPrimarySalvage(ctx, salvage, salvageTarget, closeSalvage)
    local ps = salvage.primary_salvage
    local tr, scale, body = ctx.tr, ctx.scale, ctx.body
    ctx.label(body, tr("无损拆解主武器", "Lossless primary salvage"), gold)
    ctx.scroll_body("salvage/primary", body + 13, 12)
    local y = body + 14
    local w = ctx.getWidth()
    local topY = ctx.getTop()
    if ctx.visibleDetail(y, 32) then
        local qCol = (salvage.primaryQuality and salvage.primaryQuality.color) or dmz.colors.accentCyan
        dmz.rect(gui, 8750, ctx.left + 6 * scale, topY + y * scale, (w - 12) * scale, 30 * scale, 0.06, 0.08, 0.11, 0.85, -80)
        dmz.border(gui, 8751, ctx.left + 6 * scale, topY + y * scale, (w - 12) * scale, 30 * scale, qCol[1], qCol[2], qCol[3], 0.72, -81)
        NHUI._drawPrimaryLayers(gui, 8760, ctx.left + w * 0.5 * scale, topY + (y + 15) * scale, (w - 20) * scale, 26 * scale, salvage.kind, salvage.build, 1, -83)
    end
    y = y + 33
    ctx.label(y, salvage.name, (salvage.primaryQuality and salvage.primaryQuality.color) or white)
    y = y + 13
    ctx.value_row(y, tr("5% 拆解工费（存钱罐）", "5% fee (piggy bank)"), "-" .. NHUI._formatGold(ps.goldFee) .. tr(" 金", "g"),
        ps.canPayGold and gold or warning)
    y = y + 13
    ctx.label(y, tr("100% 无损返还材料与精华", "100% lossless refund"), muted)
    y = y + 12
    for _, entry in ipairs(ps.yields or {}) do
        ctx.value_row(y, entry.name, "+" .. string.format("%.0f", entry.amount), green)
        y = y + 12
    end
    if ps.ready then
        if ctx.button(260, 6, y + 3, tr("确认无损拆解", "Confirm dismantle"), green) then
            local req = { id = salvageTarget.id, kind = salvageTarget.kind, slot = salvageTarget.slot,
                revision = salvageTarget.revision, mode = "primary" }
            closeSalvage()
            ctx.dispatch("salvage_primary", req)
            return
        end
    else
        ctx.label(y + 3, not ps.canPayGold and tr("存钱罐金币不足", "Not enough stored gold")
            or tr("资源库存空间不足", "Resource storage full"), warning)
    end
    if ctx.button(261, 6, y + 17, tr("取消", "Cancel")) then closeSalvage() end
end

function NHUI._drawGunsmith(ctx)
    local gs = NHUI._gunsmith
    local b = gs.build
    local model, tr, scale = ctx.model, ctx.tr, ctx.scale
    local stationLv = model.weaponStationLevel or 0
    local maxTrackLv = NHPrimaryWeapons.maxTrackLevel(stationLv)
    local lang = model.lang or "en"

    -- Clamp draft build automatically if user switches to a lower-level save.
    for _, tk in ipairs({ "p", "a", "b", "m" }) do
        if (b[tk] or 0) > maxTrackLv then b[tk] = maxTrackLv end
    end
    if stationLv < 1 then b.slotA = nil end
    if stationLv < 2 then b.slotB = nil end
    if stationLv < 3 then b.slotC = nil end

    -- === PINNED HEADER (never scrolls off-screen, always keeps Forge & Preview visible!) ===
    local y = ctx.body
    local left, pinnedTop, pinnedW = ctx.left, ctx.getTop(), ctx.getWidth()

    -- 1. Five Chassis Selector Buttons (native scale for exact CJK/ASCII metric parity)
    local cx = 6
    local chGap = 2
    local chW = math.floor((pinnedW - 12 - chGap * 4) / 5)
    for ci, kind in ipairs(NHPrimaryWeapons.order) do
        local def = NHPrimaryWeapons.chassis[kind]
        local active = gs.kind == kind
        local lbl = def.code
        local bx = left + cx * scale
        local by = pinnedTop + y * scale
        if active then
            dmz.rect(gui, 8600 + ci, bx - 1, by - 1, chW * scale, 11 * scale, 0.14, 0.28, 0.36, 0.85, -80)
        end
        GuiZSetForNextWidget(gui, -82)
        tint(active and gold or muted)
        if GuiButton(gui, 8610 + ci, bx + 2 * scale, by, lbl, scale) and not drag then
            gs.kind = kind
        end
        local mInfo
        for _, entry in ipairs(model.masteryOverview or {}) do
            if entry.id == def.mastery then mInfo = entry; break end
        end
        local mBadge = mInfo
            and string.format(tr("Lv%d (%.1f×)", "Lv%d (%.1fx)"), mInfo.level, mInfo.factor)
            or tr("Lv0 (1.0×)", "Lv0 (1.0x)")
        GuiTooltip(gui, tr(def.zh, def.en) .. "  " .. mBadge,
            string.format(tr("熟练度：%s · 弹挂 1:%g 发", "Mastery: %s | 1:%g rds/pt"),
                tr(NHStore.mastery.names[def.mastery][1], NHStore.mastery.names[def.mastery][2]), def.ammoRatio))
        cx = cx + chW + chGap
    end
    y = y + 11

    -- 2. Live 112x56 Layered Tactical Blueprint Preview (pinned above scroll fold)
    local q = NHPrimaryWeapons.quality(b)
    local qCol = q.color or white
    local gunName = NHPrimaryWeapons.displayName(gs.kind, b, lang)
    local previewH = 32
    do
        local px = left + 6 * scale
        local py = pinnedTop + y * scale
        local pw = (pinnedW - 12) * scale
        local ph = previewH * scale
        dmz.rect(gui, 8620, px, py, pw, ph, 0.05, 0.07, 0.10, 0.90, -80)
        dmz.border(gui, 8621, px, py, pw, ph, qCol[1], qCol[2], qCol[3], 0.78, -81)
        -- Top strip: quality + procedural name on left, station level badge on right (full native scale!)
        local lvTag = string.format("Lv%d/3", stationLv)
        local lw = GuiGetTextDimensions(gui, lvTag, scale)
        local nameTxt = fit("[" .. tr(q.zh, q.en) .. "] " .. gunName, math.max(24 * scale, pw - lw - 10 * scale), scale)
        GuiZSetForNextWidget(gui, -84)
        GuiColorSetForNextWidget(gui, qCol[1], qCol[2], qCol[3], 1)
        GuiText(gui, px + 3 * scale, py + 1 * scale, nameTxt, scale)
        GuiZSetForNextWidget(gui, -84)
        tint(stationLv >= 3 and green or (stationLv >= 1 and gold or warning))
        GuiText(gui, px + pw - lw - 3 * scale, py + 1 * scale, lvTag, scale)
        -- Bottom 20px inside preview box: live layered 112x56 sprite strictly below title text!
        NHUI._drawPrimaryLayers(gui, 8630, px + pw * 0.5, py + 21 * scale, pw - 10 * scale, 20 * scale, gs.kind, b, 1, -83)
    end
    y = y + previewH + 2

    -- 3. Pinned Primary Forge Action Bar + Reset Button (ALWAYS visible; no missing Unicode glyphs!)
    local costRows, affordable, _, salvageFee = gunsmithCostList(gs.kind, b, model.resources, tr)
    local canForge = stationLv >= 1 and affordable and not model.warehouseWandFull
    do
        local tipLines = {}
        for _, row in ipairs(costRows) do
            tipLines[#tipLines + 1] = string.format("%s  %d / %d", row.name, row.available, row.amount)
        end
        tipLines[#tipLines + 1] = string.format(tr("铸造后存入魔杖库 · 拆解台 5%% 工费：%d 金", "Forges to Wand storage · 5%% salvage fee: %dg"), salvageFee)
        local costDetail = table.concat(tipLines, "\n")
        local resetLbl = tr("[重置]", "[Reset]")
        local rw = GuiGetTextDimensions(gui, resetLbl, scale)
        local resetX = left + (pinnedW - 6) * scale - rw
        local btnY = pinnedTop + y * scale
        local forgeMaxW = math.max(30 * scale, resetX - (left + 6 * scale) - 4 * scale)
        if canForge then
            local forgeLbl = fit(tr("[确认铸造主武器]", "[Forge primary]"), forgeMaxW, scale)
            local fw = GuiGetTextDimensions(gui, forgeLbl, scale)
            dmz.rect(gui, 8709, left + 5 * scale, btnY - 1, fw + 2 * scale, 10 * scale, 0.08, 0.24, 0.16, 0.82, -80)
            GuiZSetForNextWidget(gui, -82)
            tint(green)
            if GuiButton(gui, 8710, left + 6 * scale, btnY, forgeLbl, scale) and not drag then
                local copyB = {}
                for k, v in pairs(b) do copyB[k] = v end
                ctx.dispatch("craft_primary", { kind = gs.kind, build = copyB })
            end
            GuiTooltip(gui, gunName, costDetail)
        else
            local reason = stationLv < 1 and tr("需建造 武器工位", "Build Weapon station")
                or model.warehouseWandFull and tr("魔杖库已满", "Wand storage full")
                or tr("制造资源不足", "Insufficient stock")
            tint(warning)
            GuiText(gui, left + 6 * scale, btnY, fit(reason, forgeMaxW, scale), scale)
            GuiTooltip(gui, reason, costDetail)
        end
        tint(muted)
        if GuiButton(gui, 8645, resetX, btnY, resetLbl, scale) and not drag then
            gs.build = { p = 0, a = 0, b = 0, m = 0, slotA = nil, slotB = nil, slotC = nil }
            b = gs.build
        end
        -- Crisp separator hairline dividing pinned forge header from scrollable config/cost body
        dmz.rect(gui, 8646, left + 6 * scale, pinnedTop + (y + 11) * scale, (pinnedW - 12) * scale, math.max(1, 0.6 * scale), 0.28, 0.56, 0.68, 0.45, -80)
    end
    y = y + 13

    -- === SINGLE SCROLLABLE BODY (strictly below pinned header; zero double-scroll or top overflow!) ===
    ctx.scroll_body("gunsmith/" .. gs.kind, y, 11)
    local topY, w = ctx.getTop(), ctx.getWidth()

    -- 4. Live Stats Summary (2 crisp lines)
    local st = NHPrimaryWeapons.stats(gs.kind, b)
    local dmgTxt = st.pellets > 1 and string.format("%g×%d", st.damage, st.pellets) or string.format("%g", st.damage)
    ctx.label(y, string.format(tr("威力 %s  射速 %d/分  穿透 %d  弹匣 %d(1:%g)", "DMG %s  %d RPM  Prc %d  Mag %d(1:%g)"),
        dmgTxt, st.rpm, st.pierce, st.magazine, st.ammoRatio), white)
    y = y + 10
    ctx.label(y, string.format(tr("散布 %.1f°  上跳 %.1f°  初速 %d  射程 %.0f", "Spr %.1f deg  Clb %.1f deg  Vel %d  Rng %.0f"),
        st.baseSpread, st.shotClimb, st.speed, st.speed * st.life / 60), muted)
    y = y + 10

    -- 5. Four Attribute Upgrade Rails (1:1 mirror of 4 Standard + 4 Metamaterials; native scale spacing!)
    for ti, trackName in ipairs(NHPrimaryWeapons.trackOrder) do
        local trk = NHPrimaryWeapons.tracks[trackName]
        local cur = b[trk.key] or 0
        local rowId = 8650 + ti * 4
        if ctx.visibleDetail(y, 10) then
            local rowY = topY + y * scale
            local rightX = left + (w - 6) * scale
            local plusW = GuiGetTextDimensions(gui, "[+]", scale)
            local lvTxt = string.format("Lv%d/%d", cur, maxTrackLv)
            local lvW = GuiGetTextDimensions(gui, lvTxt, scale)
            local minusW = GuiGetTextDimensions(gui, "[-]", scale)
            local plusX = rightX - plusW
            local lvX = plusX - lvW - 3 * scale
            local minusX = lvX - minusW - 3 * scale

            local matDef = NHMaterials.types[cur >= 3 and trk.metaMat or trk.stdMat]
            local matShort = matDef and tr(matDef.shortZh, matDef.shortEn) or ""
            local leftAvail = math.max(20 * scale, minusX - (left + 6 * scale) - 4 * scale)
            tint(white)
            GuiText(gui, left + 6 * scale, rowY, fit(tr(trk.zh, trk.en) .. " (" .. matShort .. ")", leftAvail, scale), scale)
            GuiTooltip(gui, tr(trk.zh, trk.en), tr(trk.descZh, trk.descEn))

            local canPlus = cur < maxTrackLv
            tint(canPlus and green or muted)
            if GuiButton(gui, rowId + 2, plusX, rowY, "[+]", scale) and canPlus and not drag then
                b[trk.key] = cur + 1
            end
            if not canPlus and cur < 5 then
                GuiTooltip(gui, tr("需要升级武器工位", "Upgrade Weapon station"),
                    cur >= 3 and tr("3 级武器工位解锁 Lv4-5 超材强化", "Weapon station Lv3 unlocks Lv4-5")
                        or (stationLv == 0 and tr("先建造 1 级武器工位", "Build Weapon station Lv1 first")
                            or tr("2 级武器工位解锁 Lv3 强化", "Weapon station Lv2 unlocks Lv3")))
            end
            tint(cur >= 4 and gold or (cur >= 2 and green or white))
            GuiText(gui, lvX, rowY, lvTxt, scale)
            tint(cur > 0 and gold or muted)
            if GuiButton(gui, rowId + 1, minusX, rowY, "[-]", scale) and cur > 0 and not drag then
                b[trk.key] = cur - 1
            end
        end
        y = y + 11
    end
    y = y + 1

    -- 6. Three Orthogonal Module Slots (A / B / C — both [<] and [>] strictly fit at native scale!)
    local slotMeta = {
        { key = "slotA", req = 1, zh = "A 弹头", en = "A Core" },
        { key = "slotB", req = 2, zh = "B 弹道", en = "B Ball." },
        { key = "slotC", req = 3, zh = "C 右键", en = "C RMB" },
    }
    for si, sm in ipairs(slotMeta) do
        local locked = stationLv < sm.req
        local order = NHPrimaryWeapons.moduleOrder[sm.key]
        local curId = b[sm.key]
        local curMod = curId and NHPrimaryWeapons.modules[sm.key][curId]
        local rowId = 8680 + si * 4
        if ctx.visibleDetail(y, 10) then
            local rowY = topY + y * scale
            local slotLbl = tr(sm.zh, sm.en)
            local slotW = GuiGetTextDimensions(gui, slotLbl, scale)
            tint(locked and muted or gold)
            GuiText(gui, left + 6 * scale, rowY, slotLbl, scale)
            local rightX = left + (w - 6) * scale
            if locked then
                local lockTxt = string.format(tr("需工位 Lv%d", "Bench Lv%d"), sm.req)
                local lw = GuiGetTextDimensions(gui, lockTxt, scale)
                tint(muted)
                GuiText(gui, rightX - lw, rowY, lockTxt, scale)
            else
                local function cycle(delta)
                    local idx = 0
                    for k, id in ipairs(order) do if id == curId then idx = k; break end end
                    local nextIdx = (idx + delta) % (#order + 1)
                    b[sm.key] = nextIdx == 0 and nil or order[nextIdx]
                end
                local nextW = GuiGetTextDimensions(gui, "[>]", scale)
                local prevW = GuiGetTextDimensions(gui, "[<]", scale)
                local nextX = rightX - nextW
                local modLabel = curMod and tr(curMod.zh, curMod.en) or tr("无模块", "None")
                local maxNameW = math.max(20 * scale, nextX - (left + 6 * scale + slotW + prevW + 10 * scale))
                local fittedMod = fit(modLabel, maxNameW, scale)
                local mw = GuiGetTextDimensions(gui, fittedMod, scale)
                local modX = nextX - mw - 3 * scale
                local prevX = modX - prevW - 3 * scale

                tint(gold)
                if GuiButton(gui, rowId + 2, nextX, rowY, "[>]", scale) and not drag then cycle(1) end
                tint(curMod and (curMod.tier == "meta" and gold or green) or muted)
                GuiText(gui, modX, rowY, fittedMod, scale)
                if curMod then
                    GuiTooltip(gui, tr(curMod.zh, curMod.en), tr(curMod.descZh, curMod.descEn))
                end
                tint(gold)
                if GuiButton(gui, rowId + 1, prevX, rowY, "[<]", scale) and not drag then cycle(-1) end
            end
        end
        y = y + 11
    end
    y = y + 2

    -- 7. Itemized Material + Essence Cost Breakdown (scrollable below modules)
    ctx.label(y, tr("总造价  库存 / 所需", "Total cost  stock / need"), muted)
    y = y + 11
    for _, row in ipairs(costRows) do
        ctx.cost(y, row.name, row.available, row.amount, nil, row.key)
        y = y + 11
    end
    ctx.label(y, string.format(tr("拆解台 5%% 无损拆解工费：%d 金", "5%% lossless salvage fee: %dg"), salvageFee), muted)
end

-- Compact 2-column x 6-row 12-family Weapon Mastery Board inside Hideout -> Upgrades -> Mastery.
function NHUI._drawMasteryBoard(ctx)
    local model, tr, scale = ctx.model, ctx.tr, ctx.scale
    local left, top, width, body = ctx.left, ctx.top, ctx.width, ctx.body
    local entries = model.masteryOverview
    if not entries or #entries == 0 then
        if NHStore and NHStore.mastery and NHStore.mastery.overview then
            entries = NHStore.mastery.overview(nil, model.lang or "en")
        else
            return
        end
    end

    local padX = 5
    local colGap = 4
    local cardW = math.floor((width - padX * 2 - colGap) * 0.5)
    local cardH = 19
    local rowGap = 2
    local groupColor = {
        primary = dmz.colors.accentCyan,
        versatile = dmz.colors.accentGreen,
        special = dmz.colors.accentGold,
        survival = { 0.30, 0.92, 0.72 },
    }

    local y = body + 1
    if ctx.visibleDetail(y, 10) then
        local hdr = tr("14 类武器与生存熟练度（悬停看明细）", "14 Weapon & Survival Masteries (hover for details)")
        local fitted = fit(hdr, (width - 10) * scale, scale)
        tint(muted)
        GuiText(gui, left + padX * scale, top + y * scale, fitted, scale)
    end
    y = y + 11

    for idx, entry in ipairs(entries) do
        local col = (idx - 1) % 2
        local row = math.floor((idx - 1) / 2)
        local cy = y + row * (cardH + rowGap)
        if ctx.visibleDetail(cy, cardH) then
            local cx = left + (padX + col * (cardW + colGap)) * scale
            local sy = top + cy * scale
            local sw = cardW * scale
            local sh = cardH * scale
            local acc = groupColor[entry.group] or dmz.colors.accentCyan
            local trained = (entry.level or 0) > 0
            local maxed = (entry.level or 0) >= 30
            local idBase = 8800 + idx * 10

            local lvTxt = "Lv" .. tostring(entry.level or 0)
            local tipHead = string.format("%s  %s", entry.name or entry.id, lvTxt)
            local tipBody = entry.detail or ""
            dmz.rect(gui, idBase, cx, sy, sw, sh, 0.06, 0.09, 0.13, 0.84, -80)
            GuiTooltip(gui, tipHead, tipBody)
            dmz.border(gui, idBase + 1, cx, sy, sw, sh, acc[1], acc[2], acc[3], maxed and 0.92 or (trained and 0.62 or 0.30), -81)
            dmz.rect(gui, idBase + 5, cx + 1, sy + 1, math.max(1, 1.5 * scale), sh - 2, acc[1], acc[2], acc[3], trained and 0.92 or 0.42, -81)

            local lvW = GuiGetTextDimensions(gui, lvTxt, scale)
            local nameRoom = math.max(12 * scale, sw - lvW - 8 * scale)
            local nameTxt = fit(entry.name or entry.id, nameRoom, scale)
            GuiZSetForNextWidget(gui, -82)
            tint(maxed and gold or (trained and white or muted))
            GuiText(gui, cx + 4 * scale, sy + 1 * scale, nameTxt, scale)
            GuiTooltip(gui, tipHead, tipBody)

            GuiZSetForNextWidget(gui, -82)
            tint(maxed and gold or (trained and green or muted))
            GuiText(gui, cx + sw - lvW - 2 * scale, sy + 1 * scale, lvTxt, scale)
            GuiTooltip(gui, tipHead, tipBody)

            -- Bottom row: XP bar + compact damage multiplier readout
            local mulTxt = maxed and "MAX" or string.format(tr("%.1f×", "%.1fx"), entry.factor or 1.0)
            local mulScale = 0.72 * scale
            local mulW = GuiGetTextDimensions(gui, mulTxt, mulScale)
            local barX = cx + 4 * scale
            local barY = sy + (cardH - 5) * scale
            local barW = math.max(8 * scale, sw - mulW - 9 * scale)
            local barH = math.max(1.5, 2 * scale)
            dmz.rect(gui, idBase + 6, barX, barY, barW, barH, 0.16, 0.21, 0.27, 0.85, -81)
            local fillW = math.floor(barW * math.max(0, math.min(1, entry.ratio or 0)) + 0.5)
            if fillW > 0 then
                local fc = maxed and gold or acc
                dmz.rect(gui, idBase + 7, barX, barY, fillW, barH, fc[1], fc[2], fc[3], 0.95, -82)
            end
            GuiZSetForNextWidget(gui, -82)
            tint(maxed and gold or (trained and acc or muted))
            GuiText(gui, cx + sw - mulW - 2 * scale, sy + (cardH - 8) * scale, mulTxt, mulScale)
        end
    end
end

function NHUI._formatGold(n)
    local s = tostring(math.max(0, math.floor((n or 0) + 0.5)))
    local k
    repeat
        s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
    until k == 0
    return s
end

-- Quality / rarity framing on Primary Weapons (full 4-edge quality border) & Industrial/Vital slots.
function NHUI._drawSlotRarity(i, v, cellW, cellH, scale, zBadge)
    local isPrimary = NHPrimaryWeapons and NHPrimaryWeapons.chassis[v.kind] ~= nil
    local c = v.view and v.view.rarityColor
    if not c then
        if isPrimary then
            local q = NHPrimaryWeapons.quality(v.view and v.view.build or v.build)
            c = q and q.color
        else
            local ind = NHIndustrialGoods and NHIndustrialGoods.types[v.kind]
            if ind then c = ind.rarityColor
            elseif NHVitalPickups and NHVitalPickups.types[v.kind] then
                c = NHIndustrialGoods and NHIndustrialGoods.rarities[5].color or gold
            end
        end
    end
    if c then
        if isPrimary then
            dmz.border(gui, 57000 + i * 4, v.x + 0.5, v.y + 0.5, cellW - 1, cellH - 1, c[1], c[2], c[3], 0.86, zBadge)
        end
        dmz.rect(gui, 54800 + i, v.x + 1, v.y + cellH - math.max(1.5, 1.5 * scale), cellW - 2, math.max(1.5, 1.5 * scale), c[1], c[2], c[3], 0.88, zBadge)
    end
end

-- Draws the Hideout / Access-Point / Remote-Terminal One-Click Full Restock button
-- right-aligned in the Stash panel header bar (always reachable even when Stash is folded).
function NHUI._drawRestockButton(model, left, top, width, scale, tr, dragActive, dispatch)
    local r = model.restock
    if not r then return end
    local isZh = tr("zh", "en") == "zh"
    local fieldRate = (r.rateMult or 1.0) > 1.01
    local lbl
    if not r.needed then
        lbl = tr("[状态已满]", "[Full]")
    elseif fieldRate then
        lbl = tr("[野外整备 %sg]", "[Field %sg]"):format(NHUI._formatGold(r.total))
    else
        lbl = tr("[一键整备 %sg]", "[Restock %sg]"):format(NHUI._formatGold(r.total))
    end
    local btnScale = isZh and scale or (0.88 * scale)
    local wMeasure = GuiGetTextDimensions(gui, lbl, btnScale)
    if isZh then
        local wFull = GuiGetTextDimensions(gui, lbl, 1)
        if wFull > wMeasure then wMeasure = wFull end
    end
    local maxRightW = math.max(24 * scale, (width - 78) * scale)
    if wMeasure > maxRightW and not isZh then
        btnScale = btnScale * (maxRightW / math.max(1, wMeasure))
        wMeasure = maxRightW
    end
    local rx = left + (width - 6) * scale - wMeasure
    local ry = top + 3 * scale

    local tipTitle = fieldRate
        and tr("一键野外整备 (1.2倍费率)", "Field full restock (1.2x rate)")
        or tr("藏身处一键整备", "Hideout full restock")
    local tipBody
    if not r.needed then
        tipBody = tr("生命、状态、护盾与弹挂均为满态，无需整备。", "HP, status, shield and ammo rig are already at full condition.")
    else
        local lines = {}
        if (r.hpCost or 0) > 0 then
            lines[#lines + 1] = tr("生命恢复 (+%d): %sg", "Restore HP (+%d): %sg"):format(r.hpMissing or 0, NHUI._formatGold(r.hpCost))
        end
        if (r.cleanseCost or 0) > 0 then
            lines[#lines + 1] = tr("异常净化 (含裂解污染): %sg", "Status and fission cleanse: %sg"):format(NHUI._formatGold(r.cleanseCost))
        end
        if (r.shieldCost or 0) > 0 then
            lines[#lines + 1] = tr("护盾满充与修格 (+%.2f格): %sg", "Full shield and cell repair (+%.2fc): %sg"):format(r.shieldMissingCells or 0, NHUI._formatGold(r.shieldCost))
        end
        if (r.ammoCost or 0) > 0 then
            if (r.ammoMissing or 0) > 0 then
                lines[#lines + 1] = tr("弹挂满弹 (+%d点，压满弹匣): %sg", "Refill ammo rig (+%d pts + mag): %sg"):format(r.ammoMissing, NHUI._formatGold(r.ammoCost))
            else
                lines[#lines + 1] = tr("压满枪械弹匣: %sg", "Top off weapon magazine: %sg"):format(NHUI._formatGold(r.ammoCost))
            end
        end
        lines[#lines + 1] = tr("合计: %sg (随身优先，不足自动扣银行)", "Total: %sg (wallet first, bank covers rest)"):format(NHUI._formatGold(r.total))
        if not r.canAfford then
            lines[#lines + 1] = tr("资金不足，无法执行整备。", "Insufficient gold.")
        end
        tipBody = table.concat(lines, "\n")
    end

    GuiZSetForNextWidget(gui, -81)
    tint((not r.needed) and muted or (r.canAfford and green or warning))
    if GuiButton(gui, 7084, rx, ry, lbl, btnScale) and not dragActive then
        if r.needed then
            dispatch("hideout_restock", {})
        end
    end
    GuiTooltip(gui, tipTitle, tipBody)
end

-- Draws the green "Sell All (+Xg)" button in the Industrial warehouse tab footer.
function NHUI._drawIndustrialSellAll(model, leftX, sortX, footerY, scale, tr, dragActive, dispatch)
    local summary = model.industrialSummary
    local totalGold = summary and summary.totalGold or 0
    local totalItems = summary and summary.totalItems or 0
    local room = sortX - leftX - 4 * scale
    if room < 18 * scale then return end
    local caption = totalGold > 0
        and tr("全卖(+%s)","Sell all(+%s)"):format(NHUI._formatGold(totalGold))
        or tr("一键全卖","Sell all")
    local btnScale = math.min(scale, room / math.max(1, GuiGetTextDimensions(gui, caption)))
    tint(totalGold > 0 and green or muted)
    if GuiButton(gui, 7082, leftX, footerY, caption, btnScale) and totalGold > 0 and not dragActive then
        dispatch("industrial_trade", { mode = "sell_all" })
    end
    GuiTooltip(gui, tr("一键出售全部战利品","Sell all loot"),
        totalGold > 0
            and tr("出售战利品库中全部 %d 件物品，共入账 +%s 金。","Sell all %d loot items for +%s gold."):format(totalItems, NHUI._formatGold(totalGold))
            or tr("战利品库当前为空。","No loot items in storage."))
end

-- Bottom-Right Extraction & Logistics Strip docked directly ABOVE the Storm Cycle Timer bar.
-- Consolidates Backpack slot occupancy, Risk-only Backpack Value (with rolling animation & green +delta pop),
-- and Insurance policy status (with hover tooltip) in one cohesive bottom-right panel matching the Storm bar.
NHUI._bvState = { shown = 0, lastTarget = nil, popDelta = 0, popTimer = 0 }
function NHUI._drawExtractionStrip(model, sw, sh, tr)
    local hasValue = model.backpackValue ~= nil
    local hasSlots = model.backpackSlots ~= nil
    local hasRescue = model.rescue ~= nil
    if not hasValue and not hasSlots and not hasRescue then
        return model.stormInset or 0
    end

    -- 1) Update rolling Backpack Value & green pickup pop state
    local st = NHUI._bvState
    if hasValue then
        local value = model.backpackValue
        if st.lastTarget == nil then
            st.shown, st.lastTarget = value, value
        elseif value ~= st.lastTarget then
            local diff = value - st.lastTarget
            if diff > 0 then
                st.popDelta = (st.popTimer > 0 and st.popDelta or 0) + diff
                st.popTimer = 95
            end
            st.lastTarget = value
        end
        if st.shown ~= value then
            local gap = value - st.shown
            local step = math.ceil(math.abs(gap) * 0.22)
            if math.abs(gap) <= step then st.shown = value
            else st.shown = st.shown + (gap > 0 and step or -step) end
        end
        if st.popTimer > 0 then st.popTimer = st.popTimer - 1 end
    end

    -- 2) Anchor cleanly right above Storm Cycle Timer bar (tracks Storm bar even when yielded left on Tab!)
    local sb = model.stormBox
    local stormInset = model.stormInset or 0
    local stripH = 12
    local boxW, boxX, stripY
    if sb and (sb.width or 0) > 40 and (sb.y or 0) > stripH + 6 then
        boxW = sb.width
        boxX = sb.x
        stripY = sb.y - stripH - 2
    elseif model.open then
        -- When Tab is open without an active storm box, dock bottom-left clear of right-side DMZ panel
        boxW = math.min(sw - 16, 206)
        boxX = 8
        stripY = sh - stripH - 6
    else
        boxW = math.min(sw - 16, 206)
        boxX = sw - boxW - 5
        local baseInset = stormInset > 0 and (stormInset + 2) or 6
        stripY = sh - baseInset - stripH
    end

    -- Assemble 3 cleanly separated roles: Left (Backpack Slots) | Center (Backpack Value) | Right (Insurance)
    local isZh = tr("zh", "en") == "zh"
    local scale = isZh and 1.0 or 0.76
    local function realW(txt)
        local ws = GuiGetTextDimensions(gui, txt, scale)
        if isZh then
            local wf = GuiGetTextDimensions(gui, txt, 1)
            if wf > ws then return wf end
        end
        return ws
    end

    local leftSeg, midSeg, rightSeg
    if hasSlots then
        local bs = model.backpackSlots
        if bs.equipped and (bs.capacity or 0) > 0 then
            local used = bs.used or 0
            local cap = bs.capacity
            local full = used >= cap
            local near = used >= math.max(1, cap - 2)
            leftSeg = {
                text = tr("背包 %d/%d", "Pack %d/%d"):format(used, cap),
                col = full and { 1.0, 0.36, 0.32 } or near and { 1.0, 0.78, 0.30 } or { 0.44, 0.88, 1.0 },
            }
        else
            leftSeg = {
                text = tr("无背包", "No pack"),
                col = { 0.58, 0.64, 0.70 },
            }
        end
        leftSeg.w = realW(leftSeg.text)
    end
    if hasValue then
        midSeg = {
            kind = "value",
            text = tr("背包价值 ", "Pack value ") .. NHUI._formatGold(st.shown) .. "g",
            col = st.shown > 0 and { 1.0, 0.86, 0.36 } or { 0.66, 0.72, 0.78 },
        }
        midSeg.w = realW(midSeg.text)
    end
    if hasRescue then
        local r = model.rescue
        local rText = tr("保险 ", "Ins ") .. (r.insured and tr("已投保", "Active") or tr("未投保", "Off"))
        if r.species then
            rText = rText .. tr(" · 保金 ", " - Keep ") .. string.format("%.0f", r.kept or 0)
        end
        local species = r.species and NHCompanions and NHCompanions.species and NHCompanions.species[r.species]
        local detail = tr("同行：", "Companion: ") .. (species and tr(species.zh, species.en) or tr("无", "None"))
            .. "\n" .. tr("本次保金：", "Gold kept: ") .. string.format("%.0f", r.kept or 0)
            .. "\n" .. tr("保金上限：", "Gold limit: ") .. string.format("%.0f", r.limit or 0)
        rightSeg = {
            kind = "rescue",
            text = rText,
            col = r.insured and { 0.42, 0.94, 0.58 } or { 0.58, 0.64, 0.70 },
            tipTitle = rText,
            tipBody = detail,
        }
        rightSeg.w = realW(rightSeg.text)
    end

    -- Guarantee zero overlap at true 1.0x CJK rendered widths:
    -- Left flush to left border, Right flush to right border, Middle strictly centered between them!
    local padX = 6
    local minGap = 10
    local wL = leftSeg and leftSeg.w or 0
    local wM = midSeg and midSeg.w or 0
    local wR = rightSeg and rightSeg.w or 0
    local countSegs = (leftSeg and 1 or 0) + (midSeg and 1 or 0) + (rightSeg and 1 or 0)
    local reqW = padX * 2 + wL + wM + wR + math.max(0, countSegs - 1) * minGap
    local finalW = math.max(boxW, math.min(sw - 12, math.ceil(reqW)))
    local finalX
    if (sb and sb.yielded) or (model.open and not sb) then
        finalX = math.max(4, math.min(sw - finalW - 4, boxX))
    else
        finalX = math.max(4, (boxX + boxW) - finalW)
    end

    local pixel = "data/ui_gfx/1px_white.png"
    local z = -9010
    -- Translucent dark slate bar matching storm/hud.lua styling
    GuiZSetForNextWidget(gui, z + 1)
    GuiColorSetForNextWidget(gui, 0.05, 0.08, 0.12, 1)
    GuiImage(gui, 5780, finalX, stripY, pixel, 0.84, finalW, stripH)
    GuiZSetForNextWidget(gui, z)
    GuiColorSetForNextWidget(gui, 0.34, 0.50, 0.64, 1)
    GuiImage(gui, 5781, finalX, stripY, pixel, 0.62, finalW, 1)
    GuiZSetForNextWidget(gui, z)
    GuiColorSetForNextWidget(gui, 0.94, 0.78, 0.36, 1)
    GuiImage(gui, 5782, finalX, stripY, pixel, 0.85, 2, stripH)

    local leftBound = finalX + padX
    local rightBound = finalX + finalW - padX
    local midStart = leftBound
    local midEnd = rightBound

    -- 1) Left segment: flush left against inner border
    if leftSeg then
        GuiZSetForNextWidget(gui, z - 1)
        GuiColorSetForNextWidget(gui, leftSeg.col[1], leftSeg.col[2], leftSeg.col[3], 0.98)
        GuiText(gui, leftBound, stripY + 1, leftSeg.text, scale)
        midStart = leftBound + leftSeg.w + 4
    end

    -- 2) Right segment: flush right against inner border
    if rightSeg then
        local rx = math.max(midStart + (midSeg and (midSeg.w + 4) or 0), rightBound - rightSeg.w)
        GuiZSetForNextWidget(gui, z - 1)
        GuiColorSetForNextWidget(gui, rightSeg.col[1], rightSeg.col[2], rightSeg.col[3], 0.98)
        GuiText(gui, rx, stripY + 1, rightSeg.text, scale)
        if rightSeg.tipTitle and rightSeg.tipBody then
            GuiTooltip(gui, rightSeg.tipTitle, rightSeg.tipBody)
        end
        midEnd = rx - 4
    end

    -- 3) Center segment: strictly centered in the clean open span between Left and Right
    local valueX = math.floor(finalX + finalW * 0.5)
    if midSeg then
        local idealCenter = math.floor(finalX + (finalW - midSeg.w) * 0.5 + 0.5)
        local mx = math.max(midStart, math.min(midEnd - midSeg.w, idealCenter))
        if midEnd - midStart < midSeg.w then
            mx = math.floor(midStart + (midEnd - midStart - midSeg.w) * 0.5 + 0.5)
        end
        valueX = mx
        GuiZSetForNextWidget(gui, z - 1)
        GuiColorSetForNextWidget(gui, midSeg.col[1], midSeg.col[2], midSeg.col[3], 0.98)
        GuiText(gui, mx, stripY + 1, midSeg.text, scale)
        -- Subtle vertical dividers when generous breathing room exists
        if leftSeg and (mx - (leftBound + leftSeg.w)) >= 10 then
            local dx = math.floor((leftBound + leftSeg.w + mx) * 0.5)
            GuiZSetForNextWidget(gui, z - 1)
            GuiColorSetForNextWidget(gui, 0.42, 0.50, 0.58, 1)
            GuiImage(gui, 5785, dx, stripY + 3, pixel, 0.50, 1, stripH - 6)
        end
        if rightSeg and (midEnd + 4 - (mx + midSeg.w)) >= 10 then
            local dx = math.floor((mx + midSeg.w + midEnd + 4) * 0.5)
            GuiZSetForNextWidget(gui, z - 1)
            GuiColorSetForNextWidget(gui, 0.42, 0.50, 0.58, 1)
            GuiImage(gui, 5786, dx, stripY + 3, pixel, 0.50, 1, stripH - 6)
        end
    end

    -- Floating green "+4,600" loot value pop cleanly above the centered Backpack Value segment
    if hasValue and st.popTimer > 0 and st.popDelta > 0 then
        local alpha = math.min(1, st.popTimer / 25)
        local popText = "+" .. NHUI._formatGold(st.popDelta)
        local popScale = isZh and 1.0 or 0.74
        local popW = realW(popText)
        local px = math.max(4, math.min(sw - popW - 4, valueX))
        GuiZSetForNextWidget(gui, z - 2)
        GuiColorSetForNextWidget(gui, 0.40, 0.96, 0.56, alpha)
        GuiText(gui, px, stripY - 10, popText, popScale)
    end

    return sh - stripY + 2
end

-- Backwards-compatible wrapper for direct callers
function NHUI._drawBackpackValue(value, sw, tr, shieldLabelRight)
    return NHUI._drawExtractionStrip({ backpackValue = value, open = false }, sw, 360, tr)
end

-- DMZ Searchable Container Panel with MW4 sequential rarity-scaled reveal animation.
-- Docks cleanly immediately left of the Tactical Panel (zero overlap with vanilla wand editor).
function NHUI._drawLootContainer(model, ox, oy, pw, ph, scale, sw, sh, tr, mx, my, rawMx, rawMy, fresh, source, dispatch, spriteFn, cornerFn, usesFn, detailsFn, popupBounds)
    local lc = model.nearLoot
    if not lc or not lc.slots then return nil end
    local qw, qh = 20, 20
    local cols, rows = lc.cols or 3, lc.rows or 2
    local cW = cols * qw + 12
    local cH = rows * qh + 34
    local cX, cY
    if model.near then
        cX = math.max(4, ox)
        cY = math.max(4, oy - (cH + 4) * scale)
    else
        cX = math.max(4, ox - (cW + 5) * scale)
        cY = oy + math.max(0, (ph - cH) * 0.15) * scale
        if popupBounds then
            local below = popupBounds.y + popupBounds.h + 4 * scale
            if below + cH * scale <= sh - 4 then
                cY = below
            else
                cY = math.max(4, popupBounds.y - (cH + 4) * scale)
            end
        end
    end
    local accent = lc.accent or dmz.colors.accentCyan
    dmz.panel(gui, 7500, cX, cY, cW * scale, cH * scale, 0.88, accent, -85)
    local extraPacks = math.max(0, (lc.nearbyCount or 1) - 1)
    local extraW = 0
    if extraPacks > 0 then
        local extraTxt = tr("余%d包", "+%d"):format(extraPacks)
        local extraScale = 0.72 * scale
        extraW = GuiGetTextDimensions(gui, extraTxt, extraScale)
        if tr("zh", "en") == "zh" then
            local wf = GuiGetTextDimensions(gui, extraTxt, 1)
            if wf > extraW then extraW = wf end
        end
        GuiZSetForNextWidget(gui, -86)
        tint(dmz.colors.accentCyan)
        GuiText(gui, cX + (cW - 6) * scale - extraW, cY + 3.5 * scale, extraTxt, extraScale)
    end
    GuiZSetForNextWidget(gui, -86)
    GuiColorSetForNextWidget(gui, accent[1], accent[2], accent[3], 1)
    local title = fit(lc.name or tr("战利品容器","Container"), math.max(24 * scale, (cW - 12) * scale - (extraW > 0 and (extraW + 4 * scale) or 0)), 0.85 * scale)
    GuiText(gui, cX + 6 * scale, cY + 3 * scale, title, 0.85 * scale)

    local scanning = lc.scan and lc.scan.scanning
    local hasTakeable = false
    for _, sl in ipairs(lc.slots) do
        if sl.revealed and not sl.taken then hasTakeable = true; break end
    end
    GuiZSetForNextWidget(gui, -86)
    if hasTakeable then
        tint(green)
        local btnLbl = tr("[一键装包]", "[Loot all]")
        if GuiButton(gui, 7501, cX + 6 * scale, cY + 14 * scale, btnLbl, 0.82 * scale) and not fresh and not drag then
            dispatch("loot_all_container", { cid = lc.cid })
        end
    else
        tint(scanning and gold or muted)
        local statusTxt = scanning and tr("正在搜检...", "Searching...") or (lc.remainingCount == 0 and tr("已搜空", "Empty") or tr("待搜检", "Ready"))
        GuiText(gui, cX + 6 * scale, cY + 14 * scale, statusTxt, 0.80 * scale)
    end

    local gridTopY = cY + 27 * scale
    local hoverTip
    local flashes = lc.scan and lc.scan.flashes or {}
    for i = 1, cols * rows do
        local sl = lc.slots[i]
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)
        local cellX = cX + (6 + col * qw) * scale
        local cellY = gridTopY + row * qh * scale
        GuiZSetForNextWidget(gui, -86)
        GuiImage(gui, 7510 + i, cellX, cellY, dmz.slotSprite, (sl and sl.taken) and 0.48 or 0.92, scale)
        local isHov = dragEngine.probePrevious(gui, cellX, cellY, qw * scale, qh * scale, mx, my, rawMx, rawMy)
        if sl then
            local isScanning = scanning and lc.scan.slotIndex == i
            if isScanning then
                -- Animated MW4 scanning progress bar (slow sweep = high rarity anticipation!)
                local prog = lc.scan.progress or 0
                local barW = math.max(1, (qw - 4) * scale * prog)
                local rCol = prog > 0.65 and dmz.colors.accentGold or dmz.colors.accentCyan
                dmz.rect(gui, 7540 + i, cellX + 2 * scale, cellY + (qh - 4) * scale, (qw - 4) * scale, 2 * scale, 0.14, 0.18, 0.24, 0.90, -87)
                dmz.rect(gui, 7560 + i, cellX + 2 * scale, cellY + (qh - 4) * scale, barW, 2 * scale, rCol[1], rCol[2], rCol[3], 0.96, -88)
                -- Moving scanner sweep line across cell
                local sweepY = cellY + (2 + ((GameGetFrameNum() * 0.7) % (qh - 6))) * scale
                dmz.rect(gui, 7580 + i, cellX + 2 * scale, sweepY, (qw - 4) * scale, math.max(1, scale), rCol[1], rCol[2], rCol[3], 0.55, -87)
                GuiZSetForNextWidget(gui, -88)
                GuiColorSetForNextWidget(gui, rCol[1], rCol[2], rCol[3], 0.95)
                GuiText(gui, cellX + 6 * scale, cellY + 4 * scale, "...", 0.85 * scale)
            elseif not sl.revealed and not sl.taken then
                GuiZSetForNextWidget(gui, -87)
                GuiColorSetForNextWidget(gui, 0.50, 0.58, 0.66, 0.75)
                GuiText(gui, cellX + 7 * scale, cellY + 4 * scale, "?", 0.90 * scale)
            elseif sl.revealed and not sl.taken then
                local rc = sl.rarityColor or dmz.colors.accentCyan
                dmz.rect(gui, 7540 + i, cellX + 1, cellY + (qh - 1.5) * scale, (qw - 2) * scale, math.max(1.5, 1.5 * scale), rc[1], rc[2], rc[3], 0.90, -88)
                if sl.type == "material" then
                    -- Overflow material remaining in container (cap full)
                    local fakeMat = { x = cellX, y = cellY, kind = "field_material", name = sl.name, icon = sl.icon, count = sl.remaining }
                    spriteFn(fakeMat, 7560 + i, cellX + qw * scale * 0.5, cellY + qh * scale * 0.5, 0.92, -87)
                    cornerFn(fakeMat, 18000 + i * 32, ("x%.0f"):format(sl.remaining), true, -88)
                    if sl.capFull then
                        dmz.highlight(gui, 7580 + i, cellX, cellY, qw * scale, qh * scale, dmz.colors.accentRed, 0.75, -88)
                    end
                    if isHov and not source then
                        hoverTip = {
                            string.format("%s ×%d", sl.name, sl.remaining),
                            tr("随身材料仓已满，未能全部吸收", "Carried material cap full - overflow kept safely here"),
                            tr("左键重试吸收", "Click to retry absorbing"),
                        }
                        if not fresh and not drag and InputIsMouseButtonJustDown(1) then
                            dispatch("take_container_slot", { cid = lc.cid, slotIndex = i })
                        end
                    end
                elseif sl.type == "loose_ammo" then
                    local fakeAmmo = { x = cellX, y = cellY, kind = "loose_ammo", name = sl.name, icon = sl.icon, count = sl.remaining }
                    spriteFn(fakeAmmo, 7560 + i, cellX + qw * scale * 0.5, cellY + qh * scale * 0.5, 0.96, -87)
                    cornerFn(fakeAmmo, 18000 + i * 32, ("x%.0f"):format(sl.remaining), true, -88)
                    if sl.capFull then
                        dmz.highlight(gui, 7580 + i, cellX, cellY, qw * scale, qh * scale, dmz.colors.accentGold, 0.78, -88)
                    end
                    if isHov and not source then
                        local shint = sl.scrapHint or tr("金属与活性", "metal and bio")
                        hoverTip = {
                            string.format("%s x%d", sl.name, sl.remaining),
                            tr("弹挂已满或未装备弹挂，余量暂留格内", "Ammo rig full or unequipped - spare kept here"),
                            tr("左键重试补充，或拆解为%s材料以清包", "Click to retry refill or scrap into %s"):format(shint),
                        }
                        if not fresh and not drag and InputIsMouseButtonJustDown(1) then
                            dispatch("take_container_slot", { cid = lc.cid, slotIndex = i })
                        end
                    end
                elseif sl.type == "used_battery" then
                    local fakeBat = { x = cellX, y = cellY, kind = "used_battery", name = sl.name, icon = sl.icon, count = sl.remaining }
                    spriteFn(fakeBat, 7560 + i, cellX + qw * scale * 0.5, cellY + qh * scale * 0.5, 0.96, -87)
                    local pct = math.max(1, math.floor((sl.remaining or 0) * 100 / ((NHShields and NHShields.cell) or 60000) + 0.5))
                    cornerFn(fakeBat, 18000 + i * 32, ("%d"):format(pct), true, -88)
                    if sl.capFull then
                        dmz.highlight(gui, 7580 + i, cellX, cellY, qw * scale, qh * scale, dmz.colors.accentCyan, 0.78, -88)
                    end
                    if isHov and not source then
                        local shint = sl.scrapHint or tr("陶瓷与金属", "ceramic and metal")
                        hoverTip = {
                            string.format("%s (%s %s)", sl.name, sl.cellsText or "0.40", tr("格盾", "cells")),
                            tr("护盾已满或未装备护盾，余量暂留格内", "Shield full or unequipped - spare kept here"),
                            tr("左键重试充能，或拆解为%s材料以清包", "Click to retry charge or scrap into %s"):format(shint),
                        }
                        if not fresh and not drag and InputIsMouseButtonJustDown(1) then
                            dispatch("take_container_slot", { cid = lc.cid, slotIndex = i })
                        end
                    end
                elseif sl.view then
                    local v = sl.view
                    local isPrimary = NHPrimaryWeapons and NHPrimaryWeapons.chassis[v.kind] ~= nil
                    if isPrimary then
                        local qc = v.rarityColor or rc
                        dmz.border(gui, 7610 + i * 4, cellX + 0.5, cellY + 0.5, qw * scale - 1, qh * scale - 1, qc[1], qc[2], qc[3], 0.90, -88)
                    end
                    local fakeSlot = {
                        x = cellX, y = cellY, kind = v.kind, name = v.name, icon = v.icon,
                        view = v, remaining = v.remaining, count = v.count, subtype = v.subtype, species = v.species,
                    }
                    spriteFn(fakeSlot, 7560 + i, cellX + qw * scale * 0.5, cellY + qh * scale * 0.5, 1, -87)
                    local current, maximum = usesFn(fakeSlot, model.maxUses)
                    local gBase = 18000 + i * 64
                    if maximum then cornerFn(fakeSlot, gBase, ("%d/%d"):format(current, maximum), false, -88) end
                    if (v.count or 1) > 1 then
                        cornerFn(fakeSlot, gBase + 32, ("x%.0f"):format(v.count), true, -88)
                    end
                    if isHov and not source then
                        dmz.highlight(gui, 7580 + i, cellX, cellY, qw * scale, qh * scale, rc, 0.90, -88)
                        hoverTip = detailsFn(fakeSlot, model, tr)
                        hoverTip[#hoverTip + 1] = isPrimary
                            and tr("左键装备/装包 · 右键直入安全箱", "Click to Equip/Pack | Right-click to Secure Case")
                            or tr("左键收入背包 · 右键直入安全箱", "Click to Backpack | Right-click to Secure Case")
                        if not fresh and not drag then
                            if InputIsMouseButtonJustDown(1) then
                                dispatch("take_container_slot", { cid = lc.cid, slotIndex = i })
                            elseif InputIsMouseButtonJustDown(2) then
                                dispatch("take_container_slot", { cid = lc.cid, slotIndex = i, dest = "safe" })
                            end
                        end
                    end
                end
            end
        end
        -- Brief emerald absorb flash over auto-collected material slots
        for _, fl in ipairs(flashes) do
            if fl.cid == lc.cid and fl.slotIndex == i then
                local a = math.min(1, fl.ttl / 18)
                local fc = fl.isFull and dmz.colors.accentRed or dmz.colors.accentGreen
                dmz.rect(gui, 7590 + i, cellX + 1, cellY + 1, (qw - 2) * scale, (qh - 2) * scale, fc[1], fc[2], fc[3], 0.28 * a, -88)
                GuiZSetForNextWidget(gui, -89)
                GuiColorSetForNextWidget(gui, fc[1], fc[2], fc[3], a)
                local fs = 0.62 * scale
                local fw = GuiGetTextDimensions(gui, fl.text, fs)
                GuiText(gui, cellX + (qw * scale - fw) * 0.5, cellY + 4 * scale - (45 - fl.ttl) * 0.08 * scale, fl.text, fs)
            end
        end
    end
    return hoverTip
end

-- Draws the always-visible compact 8x1 single-row carried materials strip between Backpack and Secure Case.
-- Each column shows 1 mini icon + two stacked 3-digit counters (000) using crisp pixel digits:
--   top = backpack risk (cyan), bottom = safe case protected (gold);
--   unused leading zeros render in dim grey while active digits highlight brightly.
function NHUI._drawFieldMaterials(model, ox, oy, curY, boxPadX, boxW, railW, contentX, scale, mx, my, tr)
    local catalog = NHMaterials or dofile("mods/noita_hideout/files/materials_catalog.lua")
    local fm = model.fieldMaterials
    if not fm or not fm.entries or #fm.entries == 0 then
        local defEntries = {}
        for _, key in ipairs(catalog.order) do
            local d = catalog.types[key]
            defEntries[#defEntries + 1] = {
                key = key, name = tr(d.zh, d.en), short = tr(d.shortZh, d.shortEn),
                icon = d.icon, color = d.color, amount = 0, safe = 0, risk = 0, stock = 0,
                full = false, packFull = false, safeFull = false, isMeta = d.isMeta, sellPrice = d.sellPrice,
            }
        end
        fm = { safeCap = 10, backpackCap = 0, totalCap = 10, atRiskValue = 0, entries = defEntries }
    end
    local matInnerH = 22
    local matBoxH = matInnerH + 4
    local rail = model.lang == "zh" and {"材", "料"} or {"M", "T"}
    dmz.zoneBox(gui, 5180, ox + boxPadX * scale, oy + curY * scale, boxW * scale, matBoxH * scale,
        railW * scale, dmz.colors.lineSteel, rail, dmz.colors.hoverLight, scale, -80)
    local stripW = boxW - railW - 5
    local sepGap = 2
    local colW = math.max(12, math.floor((stripW - sepGap) / 8))
    local totalW = colW * 8 + sepGap
    local startX = contentX + math.floor((stripW - totalW) * 0.5)
    local matInnerY = curY + 2
    -- Subtle vertical hairline separating the 4 standard materials (left) and 4 metamaterials (right)
    dmz.rect(gui, 5190, ox + (startX + colW * 4 + 0.5) * scale, oy + matInnerY * scale,
        math.max(1, 0.5 * scale), matInnerH * scale, 0.45, 0.60, 0.72, 0.42, -80)

    local dimGrey = { 0.40, 0.44, 0.50 }
    local brightCyan = { 0.36, 0.90, 1.00 }
    local brightGold = { 1.00, 0.88, 0.46 }
    local digitZoom = math.min(0.50, (colW - 2) / 20) * scale
    local digitsW = 20 * digitZoom
    local hasBackpack = (fm.backpackCap or 0) > 0
    local function draw3Digits(baseId, rx, ry, val, activeCol, dimAlpha)
        local clamped = math.max(0, math.min(999, math.floor(val or 0)))
        local str = string.format("%03d", clamped)
        local firstSig = clamped == 0 and 4 or (clamped < 10 and 3 or (clamped < 100 and 2 or 1))
        for d = 1, 3 do
            local active = d >= firstSig
            local c = active and activeCol or dimGrey
            local a = active and 1.0 or dimAlpha
            GuiZSetForNextWidget(gui, -81)
            GuiColorSetForNextWidget(gui, c[1], c[2], c[3], 1)
            GuiImage(gui, baseId + d - 1, rx + (d - 1) * 7 * digitZoom, ry,
                "mods/noita_hideout/files/slot_digits.xml", a, digitZoom, digitZoom, 0, 1, str:sub(d, d))
        end
    end

    local hoverTip
    for idx = 1, math.min(8, #fm.entries) do
        local entry = fm.entries[idx]
        local relX = startX + (idx - 1) * colW + (idx > 4 and sepGap or 0)
        local cellX = ox + relX * scale
        local cellY = oy + matInnerY * scale
        local cellW = colW * scale
        local cellH = matInnerH * scale
        local cellHover = mx >= cellX and mx < cellX + cellW and my >= cellY and my < cellY + cellH
        if cellHover then
            dmz.rect(gui, 5191, cellX, cellY, cellW - 0.5 * scale, cellH, 0.78, 0.90, 0.98, 0.16, -80)
        end
        local iw, ih = GuiGetImageDimensions(gui, entry.icon)
        if iw > 0 and ih > 0 then
            local iconSize = 9 * scale
            local iconZoom = iconSize / math.max(iw, ih)
            GuiZSetForNextWidget(gui, -81)
            GuiImage(gui, 7630 + idx, cellX + (cellW - iw * iconZoom) * 0.5, cellY + 0.5 * scale, entry.icon, 1, iconZoom)
        end
        local riskAmt = entry.risk or 0
        local safeAmt = entry.safe or math.min(entry.amount or 0, fm.safeCap or 10)
        local topCol = (entry.packFull and riskAmt > 0) and warning or brightCyan
        local botCol = (entry.safeFull and safeAmt > 0) and brightGold or gold
        local dx = cellX + (cellW - digitsW) * 0.5
        local baseDigitId = 19200 + (idx - 1) * 64
        draw3Digits(baseDigitId, dx, cellY + 10.5 * scale, riskAmt, topCol, hasBackpack and 0.68 or 0.40)
        draw3Digits(baseDigitId + 32, dx, cellY + 16.5 * scale, safeAmt, botCol, 0.68)
        if cellHover then
            local tierStr = entry.isMeta and tr("超材料", "Metamaterial") or tr("通常材料", "Standard material")
            local packLine = hasBackpack
                and string.format(tr("上 · 背包（风险）：%d / %d", "Top · Backpack (at risk): %d / %d"), riskAmt, fm.backpackCap)
                or tr("上 · 背包（风险）：0 / 0（未装备背包）", "Top · Backpack (at risk): 0 / 0 (no pack)")
            local safeLine = string.format(tr("下 · 安全箱（保底）：%d / %d", "Bottom · Secure case (safe): %d / %d"), safeAmt, fm.safeCap or 10)
            local sumLine = string.format(tr("随身合计：%d / %d · 藏身处库存：%d", "Carried: %d / %d · Hideout stock: %d"),
                entry.amount or 0, fm.totalCap or 10, entry.stock or 0)
            local riskVal = riskAmt * (entry.sellPrice or 0)
            local tailLine = riskVal > 0
                and string.format(tr("此项风险估值：%d 金 · 抵达存取点自动入库", "At-risk value: %d g · Auto-deposited at Hideout"), riskVal)
                or tr("抵达任意藏身处存取点自动入库", "Auto-deposited at any Hideout access point")
            hoverTip = { entry.name .. " · " .. tierStr, packLine, safeLine, sumLine, tailLine }
        end
    end
    return matBoxH, hoverTip, fm.safeCap or 10
end

local function draw_case(model, ox, oy, scale, sw, sh, tr, label, dispatch,layout,pw,ph,popupHeight,collapsed,bottomY)
    local frame = GameGetFrameNum()
    local fresh = last_case_frame ~= frame - 1
    if fresh then drag,loading,dismantle_mode=nil,nil,false end
    last_case_frame = frame
    local wx, wy = DEBUG_GetMouseWorld()
    local cx, cy, cw, ch = GameGetCameraBounds()
    local mx, my, rawMx, rawMy = dragEngine.cursor(sw, sh, wx, wy, cx, cy, cw, ch)
    local slots = {}
    local panels={}
    local reservedHoverTip
    -- Container rows advance by the native tile width (20x20 seamless cells = zero grid cracks).
    local qw,qh = GuiGetImageDimensions(gui,tile)
    local function slot(column,y,key,kind,name,icon,entity,left,top,customX)
        local x = customX ~= nil and customX or (8 + column * qw)
        slots[#slots+1] = {x=(left or ox)+x*scale, y=(top or oy)+y*scale, key=key, kind=kind,
            name=name, icon=icon, entity=entity, pouchId=kind=="pouch" and entity or nil,
            walletId=kind=="card_wallet" and entity or nil}
        return slots[#slots]
    end

    local standalone = model.mode=="container"
    local popupW = math.max(120, 16 + 4 * qw)
    local popupX, popupYAbs = ox, oy
    local popupBounds
    if model.popup and not standalone and not collapsed then
        popupX = math.max(5, ox - (popupW + 4) * scale)
        local maxTop = math.max(5, bottomY - popupHeight * scale)
        popupYAbs = math.max(5, math.min(maxTop, oy))
        popupBounds = {x = popupX, y = popupYAbs, w = popupW * scale, h = popupHeight * scale}
    end

    -- === Compact DMZ Tactical Loadout Panel (Top -> Bottom, vertical side-rail labels + 1px low-profile frames):
    -- 1) Topmost: Reserved Backpack 6x2 dashed preview grid (future loot & materials grid)
    -- 2) Middle:  Secure Case (6 columns x 1~2 visible rows, amber-gold hairline frame)
    -- 3) Bottom:  Weapons (Left: 3 stacked 61x13 flat weapon bays = 43px) + Gear (Right: 2x3 grid = 43px):
    --             Row 1: [Backpack(Reserved)] -- [Ammo Rig] -- [Ammo Box]
    --             Row 2: [Data Link]          -- [Shield]   -- [Charger]
    if not standalone and not collapsed then
        local boxPadX = 4
        local railW = 10
        local boxW = pw - 2 * boxPadX
        local contentX = boxPadX + railW + 3
        local curY = model.surgery and 15 or 12
        local function railChars(zhList, enList)
            return model.lang == "zh" and zhList or enList
        end

        if model.gear then
            -- 1) Topmost: Tactical Backpack (live 6x1..6x4 grid when equipped, slim unequipped bar when empty)
            local bpCap = model.backpackCapacity or 0
            local bpRows = bpCap > 0 and math.min(4, math.ceil(bpCap / case_columns)) or 0
            local bpBoxH = bpRows > 0 and (bpRows * qh + 4) or 16
            local bpFrameCol = bpRows > 0 and dmz.colors.accentCyan or dmz.colors.lineSteel
            local bpRail = bpRows > 0 and railChars({"背", "包"}, {"B", "P"}) or railChars({"背"}, {"B"})
            local safeMatCap = (model.fieldMaterials and model.fieldMaterials.safeCap) or 10
            dmz.zoneBox(gui, 5140, ox + boxPadX * scale, oy + curY * scale, boxW * scale, bpBoxH * scale,
                railW * scale, bpFrameCol, bpRail, bpFrameCol, scale, -80)
            if bpRows > 0 then
                local bpGridY = curY + 2
                for i = 1, bpCap do
                    local v = (model.backpack_loot and model.backpack_loot[i]) or {}
                    local col = (i - 1) % case_columns
                    local r = math.floor((i - 1) / case_columns)
                    local entry = slot(col, bpGridY + r * qh, "backpack", v.kind, v.name or tr("空格", "Empty slot"), v.icon, v.id, ox, oy, contentX + col * qw)
                    entry.safeSlot, entry.dockSlot, entry.view = i, v.dockSlot, v
                    entry.remaining, entry.count, entry.subtype, entry.species = v.remaining, v.count, v.subtype, v.species
                end
            else
                local hintText = tr("未装备背包 · 拖入右下角背包槽", "No backpack · Equip in Pack slot")
                local hintAvail = (boxW - railW - 8) * scale
                local hintScale = math.min(0.72 * scale, hintAvail / math.max(1, GuiGetTextDimensions(gui, hintText)))
                local htw, hth = GuiGetTextDimensions(gui, hintText, hintScale)
                GuiZSetForNextWidget(gui, -81)
                tint(muted)
                GuiText(gui, ox + (contentX + (boxW - railW - 6) * 0.5) * scale - htw * 0.5,
                    oy + (curY + 8) * scale - hth * 0.5, hintText, hintScale)
                if mx >= ox + boxPadX * scale and mx < ox + (boxPadX + boxW) * scale
                    and my >= oy + curY * scale and my < oy + (curY + 16) * scale then
                    reservedHoverTip = {
                        tr("战术背包（未装备）", "Tactical backpack (Unequipped)"),
                        tr("在工坊 [装备] 页合成 1~3 级背包后，拖入右下角 [背包] 槽展开 12~24 格并扩容材料上限。", "Craft Tier 1-3 backpacks in Workshop > Equipment for 12-24 slots and extra material capacity."),
                        string.format(tr("当前安全箱保底材料额度：每类 %d 件（死亡与救援不掉落）。", "Current safe-case material quota: %d per material (never drops)."), safeMatCap),
                    }
                end
            end
            curY = curY + bpBoxH + 3

            -- 2) Between Backpack & Secure Case: Always-visible 8-material bar (4x2: single icon + dual stacked counts)
            local matBoxH, matTip = NHUI._drawFieldMaterials(model, ox, oy, curY, boxPadX, boxW, railW, contentX, scale, mx, my, tr)
            if matTip then reservedHoverTip = matTip end
            curY = curY + matBoxH + 3
        end

        -- 2) Middle: Secure Case (6 columns x 1~2 visible rows, amber-gold hairline frame + vertical side rail)
        local totalRows = math.max(1, math.ceil(model.capacity / case_columns))
        local visibleRows = math.min(case_rows, totalRows)
        local gridHeight = visibleRows * qh
        local safeBoxH = gridHeight + 4
        local safeChars = visibleRows == 1 and railChars({"安", "全"}, {"S", "F"}) or railChars({"安", "全", "箱"}, {"S", "F"})
        dmz.zoneBox(gui, 5150, ox + boxPadX * scale, oy + curY * scale, boxW * scale, safeBoxH * scale,
            railW * scale, dmz.colors.safeGold, safeChars, dmz.colors.accentGold, scale, -80)
        local gridY = curY + 2
        local safeLeft = contentX
        local row = scrollMenu.rows(gui, "safe", 7110, totalRows, case_rows,
            ox + (safeLeft - 1) * scale, oy + gridY * scale,
            (math.min(case_columns, math.max(4, model.capacity)) * qw + 8) * scale, gridHeight * scale, scale, mx, my, revealSafe, drag)
        revealSafe = nil
        local start = row * case_columns
        for i = 1, math.min(visible_case_slots, model.capacity - start) do
            local n = start + i
            local v = model.secure_loot[n] or {}
            local col = (i - 1) % case_columns
            local entry = slot(col, gridY + math.floor((i - 1) / case_columns) * qh, "valuable", v.kind, v.name or tr("空格","Empty slot"), v.icon, v.id, ox, oy, safeLeft + col * qw)
            entry.safeSlot, entry.dockSlot, entry.view = n, v.dockSlot, v
            entry.remaining, entry.count, entry.subtype, entry.species = v.remaining, v.count, v.subtype, v.species
        end
        curY = curY + safeBoxH + 3

        if model.gear and not model.surgery then
            local rigCap = model.rigCapacity or 2
            local rigUsed = 0
            for _, v in pairs(model.rig_loot or {}) do if v and v.kind then rigUsed = rigUsed + 1 end end
            local wKey = model.quickWheelKeyName or "G"
            local rigTag = model.rigPopup
                and tr(("[快捷 %d/%d]"):format(rigUsed, rigCap), ("[Quick %d/%d]"):format(rigUsed, rigCap))
                or tr(("快捷 %d/%d"):format(rigUsed, rigCap), ("Quick %d/%d"):format(rigUsed, rigCap))
            local btnScale = 0.80 * scale
            local btnW, btnH = GuiGetTextDimensions(gui, rigTag, btnScale)
            local btnX = ox + (pw - 5) * scale - btnW
            local btnY = oy + 1.5 * scale
            local overRigBtn = mx >= btnX - 2 and mx <= btnX + btnW + 2 and my >= btnY - 1 and my <= btnY + btnH + 2
            GuiZSetForNextWidget(gui, -81)
            if model.rigPopup then
                GuiColorSetForNextWidget(gui, 0.34, 0.96, 0.68, 1)
            elseif rigUsed > 0 or overRigBtn then
                tint(green)
            else
                tint(muted)
            end
            if GuiButton(gui, 40, btnX, btnY, rigTag, btnScale) and not drag then
                dispatch(model.rigPopup and "close_container" or "open_container", {kind = "rig"})
                return
            end
            if overRigBtn and drag and not model.rigPopup and NHRigPockets and NHRigPockets.accepts(drag.source.kind) then
                dispatch("open_container", {kind = "rig"})
                return
            end
            if overRigBtn and not drag then
                reservedHoverTip = {
                    tr(("弹挂快捷栏 (%d/%d)"):format(rigUsed, rigCap), ("Quick pockets (%d/%d)"):format(rigUsed, rigCap)),
                    tr(("绑定 [%s] 中央快捷轮盘 · 装备 1~3 级弹挂扩容至 4/6/8 格"):format(wKey),
                        ("Bound to [%s] Quick Wheel | Lv1-3 Ammo Rig expands to 4/6/8"):format(wKey)),
                    tr("左键展开/关闭弹窗 · 拖拽消耗品至此自动展开", "Click to toggle popup | Drag consumable here to auto-open"),
                }
            end
        end

        if model.gear then
            -- 3) Bottommost: 3 flat weapon bays (Left, 61x43) + 2x3 tactical gear grid (Right, 64x43)
            local gearColGap = 2
            local gearRowGap = 3
            local innerH = 2 * qh + gearRowGap
            local gearBoxH = innerH + 4
            local innerY = curY + 2
            dmz.zoneBox(gui, 5160, ox + boxPadX * scale, oy + curY * scale, boxW * scale, gearBoxH * scale,
                railW * scale, dmz.colors.accentCyan, railChars({"装", "备"}, {"E", "Q"}), dmz.colors.accentCyan, scale, -80)

            -- Right: 2 rows x 3 columns Gear Grid (64x43 exact match!)
            -- Drawn into `slots` first so existing Gear slot indices stay stable.
            -- Row 1: [Backpack]  -- [Ammo Rig] -- [Ammo Box]
            -- Row 2: [Data Link] -- [Shield]   -- [Charger]
            local bayW = 61
            local bayGap = 2
            local bayH = math.floor((innerH - 2 * bayGap) / 3)
            local gearStartX = contentX + bayW + 4
            local colPitch = qw + gearColGap
            local row1Y = innerY
            local row2Y = innerY + qh + gearRowGap
            local connLeft = ox + (gearStartX + qw * 0.5) * scale
            local connRight = ox + (gearStartX + 2 * colPitch + qw * 0.5) * scale
            dmz.rowConnect(gui, 5175, connLeft, connRight, oy + (row1Y + qh * 0.5) * scale, -80)
            dmz.rowConnect(gui, 5176, connLeft, connRight, oy + (row2Y + qh * 0.5) * scale, -80)

            local gearNodes = {
                -- Row 1: Backpack - Rig - AmmoBox
                {row = 0, col = 0, field = "backpack", safeSlot = 6, shortZh = "背包", shortEn = "Pack", titleZh = "背包",   titleEn = "Backpack"},
                {row = 0, col = 1, field = "rig",      safeSlot = 3, shortZh = "弹挂", shortEn = "Rig",  titleZh = "弹挂",   titleEn = "Ammo rig"},
                {row = 0, col = 2, field = "ammo",     safeSlot = 4, shortZh = "弹药", shortEn = "Ammo", titleZh = "弹药盒", titleEn = "Ammo box"},
                -- Row 2: DataLink - Shield - Charger
                {row = 1, col = 0, field = "link",     safeSlot = 5, shortZh = "数据", shortEn = "Link", titleZh = "数据链", titleEn = "Data link"},
                {row = 1, col = 1, field = "shield",   safeSlot = 1, shortZh = "护盾", shortEn = "Shld", titleZh = "护盾",   titleEn = "Shield"},
                {row = 1, col = 2, field = "charger",  safeSlot = 2, shortZh = "充能", shortEn = "Chg",  titleZh = "充能器", titleEn = "Charger"},
            }
            for _, node in ipairs(gearNodes) do
                local nx = gearStartX + node.col * colPitch
                local ny = node.row == 0 and row1Y or row2Y
                local shortText = tr(node.shortZh, node.shortEn)
                local v = model.gear[node.field] or {}
                local entry = slot(node.col, ny, "gear", v.kind, v.name or tr(node.titleZh, node.titleEn), v.icon, v.id, ox, oy, nx)
                entry.safeSlot, entry.view, entry.count, entry.remaining = node.safeSlot, v, v.count, v.remaining
                entry.watermark = shortText
                if node.safeSlot == 3 then
                    local wKey = model.quickWheelKeyName or "G"
                    entry.emptyTip = {
                        tr("弹挂槽 · 绑定快捷栏", "Ammo rig bay | Quick pockets"),
                        tr("左键点击打开 2 格基础快捷栏弹窗，装备 1~3 级弹挂后扩至 4/6/8 格并扩容备弹。",
                            "Click to open 2-slot quick pockets; Lv1-3 Ammo Rigs expand to 4/6/8 slots + ammo reserve."),
                        tr(("按住 [%s] 唤出屏幕中央快捷轮盘"):format(wKey), ("Hold [%s] for center Quick Wheel"):format(wKey)),
                    }
                end
            end

            -- Left: 3 stacked flat horizontal weapon bays (61x13 each, 2px gap -> 43px exact match!)
            -- All 3 weapon bays (Primary, Multi-role, Support) are live interactive tactical weapon slots!
            local bays = {
                {field = "weaponPrimary", safeSlot = 7, keyTag = "[1]",
                    zh = "主武器", en = "Primary",
                    tipZh = "主武器槽", tipEn = "Primary weapon bay",
                    descZh = "拖入枪匠定制主武器（突击步枪/冲锋枪/霰弹/狙击/轻机枪），按 Q 切入战术模式使用。", descEn = "Equip a Gunsmith primary weapon (AR/SMG/SG/SR/LMG); press Q for Tactical Mode."},
                {field = "weaponMulti", safeSlot = 8, keyTag = "[2]",
                    zh = "多功能", en = "Multi-role",
                    tipZh = "多功能武器槽", tipEn = "Multi-role weapon bay",
                    descZh = "拖入左轮、步枪、猎杀弓、武装法杖或太刀，按 Q 切入战术模式使用。", descEn = "Equip revolver, rifle, bow, battle staff or katana; press Q for Tactical Mode."},
                {field = "weaponSupport", safeSlot = 9, keyTag = "[3]",
                    zh = "支援武器", en = "Support",
                    tipZh = "支援武器槽", tipEn = "Support weapon bay",
                    descZh = "拖入重型支援武器，或地面拾取自动装配并切入战术模式。", descEn = "Equip heavy support ordnance, or pick up from ground to auto-draw in Tactical Mode."},
            }
            for bi, bay in ipairs(bays) do
                local bxRel = contentX
                local byRel = innerY + (bi - 1) * (bayH + bayGap)
                local v = model.gear[bay.field]
                if bay.reservedOnly and not v then
                    local bx = ox + bxRel * scale
                    local by = oy + byRel * scale
                    GuiZSetForNextWidget(gui, -80)
                    GuiImage(gui, 5170 + bi, bx, by, dmz.weaponBaySprite, 0.72, (bayW / 61) * scale, (bayH / 13) * scale)
                    local bHover = dragEngine.probePrevious(gui, bx, by, bayW * scale, bayH * scale, mx, my, rawMx, rawMy)
                    local bTitle = bay.keyTag .. " " .. tr(bay.zh, bay.en)
                    local bTextScale = math.min(0.64 * scale, (bayW - 6) * scale / math.max(1, GuiGetTextDimensions(gui, bTitle)))
                    local btw, bth = GuiGetTextDimensions(gui, bTitle, bTextScale)
                    GuiZSetForNextWidget(gui, -81)
                    tint(bHover and white or muted)
                    GuiText(gui, bx + (bayW * scale - btw) * 0.5, by + (bayH * scale - bth) * 0.5, bTitle, bTextScale)
                    if bHover then
                        reservedHoverTip = {tr(bay.tipZh, bay.tipEn), tr(bay.descZh, bay.descEn)}
                    end
                else
                    local data = v or {}
                    local entry = slot(0, byRel, "gear", data.kind, data.name or tr(bay.tipZh, bay.tipEn), data.icon, data.id, ox, oy, bxRel)
                    entry.safeSlot = bay.safeSlot
                    entry.view = data
                    entry.count = data.count
                    entry.remaining = data.remaining
                    entry.rounds = data.rounds
                    entry.wide = true
                    entry.w = bayW
                    entry.h = bayH
                    entry.bayKey = bay.keyTag
                    entry.watermark = bay.keyTag .. " " .. tr(bay.zh, bay.en)
                    entry.emptyTip = {tr(bay.tipZh, bay.tipEn), tr(bay.descZh, bay.descEn)}
                    entry.bayAccent = bay.safeSlot == 9 and dmz.colors.accentGold or dmz.colors.accentCyan
                end
            end
        end
    end

    local popupPanelBox
    if model.popup and not collapsed then
        local pX = standalone and ox or popupX
        local pY = standalone and oy or popupYAbs
        local pW = standalone and pw or popupW
        if not standalone then
            local pAccent = model.rigPopup and {0.26, 0.84, 0.60} or dmz.colors.accentCyan
            dmz.panel(gui,37,pX,pY,pW*scale,popupHeight*scale,0.88,pAccent,-85)
            popupPanelBox={x=pX,y=pY,w=pW*scale,h=popupHeight*scale,slot={key="panel"}}
        end
        GuiZSetForNextWidget(gui,-86)
        local pTitle = fit(model.pouchName,(pW-43)*scale,scale)
        if model.rigPopup then GuiColorSetForNextWidget(gui,0.34,0.96,0.68,1) else tint(white) end
        GuiText(gui,pX+8*scale,pY+5*scale,pTitle,scale)
        GuiZSetForNextWidget(gui,-86)
        if GuiButton(gui,38,pX+(pW-34)*scale,pY+5*scale,tr("关闭","Close"),scale) then
            drag=nil
            dispatch("close_container")
            return
        end
        for i=1,(model.walletId and model.walletCapacity or model.pouchCapacity) do
            local col=(i-1)%4
            local rowY=23+math.floor((i-1)/4)*qh
            local cell=model.cells[i]
            local v
            if model.rigPopup then
                local data = cell or {}
                v=slot(col,rowY,"rig",data.kind,data.name or tr("快捷槽","Quick slot"),data.icon,data.id,pX,pY)
                v.safeSlot,v.dockSlot,v.view=i,data.dockSlot,data
                v.remaining,v.count,v.subtype,v.species=data.remaining,data.count,data.subtype,data.species
            elseif model.gunId then
                local title=i==1 and tr("命中","Impact") or tr("弹道","Flight")
                v=slot(col,rowY,"gun_socket",cell and "spell",cell and tr(cell.zh,cell.en) or title,cell and cell.icon,cell and cell.id,pX,pY)
                v.gunId=model.gunId
                GuiZSetForNextWidget(gui,-86)
                tint(muted)
                GuiText(gui,pX+(8+col*qw)*scale,pY+(rowY+qh)*scale,fit(title,qw*scale,scale),scale)
            elseif model.chainId then
                v=slot(col,rowY,"relic_cell",cell and "relic",cell and cell.name or tr("遗物插槽","Relic socket"),cell and cell.icon,cell and cell.id,pX,pY)
                v.chainId,v.view=model.chainId,cell
            elseif model.walletId then
                local species=cell and NHCompanions.cardDefinition(cell.species)
                v=slot(col,rowY,"card_cell",cell and "summon_card",species and tr(species.zh,species.en) or tr("空格","Empty slot"),cell and cell.icon,nil,pX,pY)
            else
                local d=cell and NHInjectors.get(cell.subtype)
                v=slot(col,rowY,"dose",cell and "dose",d and tr(d.zh,d.en) or tr("空格","Empty slot"),d and d.icon,nil,pX,pY)
            end
            v.popupSlot=not standalone
            v.cell,v.pouchId,v.walletId=i,model.pouchId,model.walletId
            if cell and not model.rigPopup then v.remaining,v.count,v.subtype,v.species=cell.remaining,cell.count,cell.subtype,cell.species end
        end
        if model.rigPopup then
            local wKey = model.quickWheelKeyName or "G"
            local cap = model.pouchCapacity or 2
            local foot = cap < 8
                and tr(("[%s]轮盘 · 装弹挂扩至4/6/8格"):format(wKey), ("[%s]Wheel | Rig: 4/6/8"):format(wKey))
                or tr(("[%s]中央快捷轮盘 · 满容8格"):format(wKey), ("[%s]Quick Wheel | 8 slots"):format(wKey))
            local fScale = math.min(0.72 * scale, (pW - 14) * scale / math.max(1, GuiGetTextDimensions(gui, foot)))
            GuiZSetForNextWidget(gui, -86)
            tint(muted)
            GuiText(gui, pX + 8 * scale, pY + (popupHeight - 13) * scale, foot, fScale)
        end
    end

    local crateLayout
    if model.nearCrate and model.nearCrate.entries and not standalone and not collapsed then
        local entries = model.nearCrate.entries
        local cCols = 6
        local cRows = math.min(4, math.max(1, math.ceil(#entries / cCols)))
        local cW = cCols * qw + 12
        local cH = 30 + cRows * qh + 4
        local cX, cY
        if layout then
            cX = ox + (pw - cW) * scale
            cY = math.max(5, oy - (cH + 4) * scale)
        else
            cX = math.max(5, ox - (cW + 4) * scale)
            cY = math.max(5, bottomY - cH * scale)
            if popupBounds then
                cY = math.max(5, popupBounds.y - (cH + 4) * scale)
            end
        end
        crateLayout = {x = cX, y = cY, w = cW, h = cH, cols = cCols, rows = cRows, crate = model.nearCrate}
        panels[#panels + 1] = {x = cX, y = cY, w = cW * scale, h = cH * scale, slot = {key = "panel"}}
    end

    local perk_top
    if not standalone and not collapsed then
        perk_top=NHPerks.draw(gui,model,ox,oy,scale,pw,qw,qh,0,tr,slot,slots,function(action,args)
            if not fresh and not drag then dispatch(action,args) end
        end)
    end

    local stock_tip
    if layout then
        local showTravel=travelSession and workshop_folded and folded
        local stashHeight = folded and 20 or layout.panelHeight
        local stashTop = bottomY - stashHeight * scale
        if workshop_folded then
            layout.workshopBarTop = stashTop - 23 * scale
            layout.travelBottom = layout.workshopBarTop - 3 * scale
        else
            layout.workshopBarTop = nil
            layout.travelBottom = nil
        end
        draw_workshop(model,layout,scale,sh,tr,dispatch,mx,my,panels)
        if showTravel and workshop_folded and folded then
            draw_travel_panel(model.travel,layout,scale,sh,tr,dispatch,mx,my,panels,fresh)
        end
        local left,width=layout.stashX,layout.stash
        local cols=math.max(1,math.min(10,math.floor((width-16)/qw)))
        local tabs,grid_y=layout.tabs,layout.gridY
        local content_height=layout.contentHeight
        local height=folded and 20 or layout.panelHeight
        local top = folded and (not workshop_folded and (bottomY - layout.panelHeight * scale - 23 * scale) or (bottomY - height * scale)) or (bottomY - height * scale)
        local warehouse_hover=mx>=left and mx<left+width*scale and my>=top and my<top+height*scale
        panels[#panels+1]={x=left,y=top,w=width*scale,h=height*scale,slot={key="panel"}}
        -- Dragging over the folded Stash bar automatically opens Stash so you can drop straight in!
        if warehouse_hover and drag and folded then
            folded,workshop_folded=false,true
        end
        if warehouse_hover and drag and not folded then
            local src=drag.source
            if src.key=="gear" then warehouse_tab=NHStore.category(src.kind)
            elseif src.key=="gun_socket" then warehouse_tab="spell"
            elseif src.key=="dose" then warehouse_tab="supplies"
            elseif src.key=="card_cell" or ((src.key=="valuable" or src.key=="backpack" or src.key=="rig") and NHStore.category(src.kind)=="collection") then warehouse_tab="collection"
            elseif (src.key=="valuable" or src.key=="backpack" or src.key=="rig" or src.key=="relic_cell") and NHStore.category(src.kind)=="equipment" then warehouse_tab="equipment"
            elseif (src.key=="valuable" or src.key=="backpack" or src.key=="rig") and NHFirearms.items[src.kind] then warehouse_tab=NHStore.category(src.kind)
            elseif src.key=="native" and src.kind~="other" and (warehouse_tab~="materials" or src.kind~="potion") then
                warehouse_tab=NHStore.category(src.kind)
            end
        end
        dmz.panel(gui,70,left,top,width*scale,height*scale,0.78,dmz.colors.accentGold,-79)
        tint(gold)
        local stash_name=model.remote_linked and tr("仓库 · 远程","Stash · Remote") or tr("仓库","Stash")
        if GuiButton(gui,71,left+6*scale,top+3*scale,(folded and "[+] " or "[-] ")..stash_name,scale) and not drag then
            folded,loading,dismantle_mode=not folded,nil,false
            if not folded then workshop_folded=true end
            return
        end
        NHUI._drawRestockButton(model,left,top,width,scale,tr,drag~=nil,dispatch)
        if not folded then
            for i,t in ipairs(warehouse_tabs) do
                local pos=tabs[i]
                tint(t.key==warehouse_tab and gold or muted)
                local bx,by=left+pos.x*scale,top+warehouse_tabs_y*scale
                local clicked=GuiButton(gui,t.id,bx,by,pos.name,pos.scale)
                if pos.name~=pos.full and not drag then GuiTooltip(gui,pos.full,"") end
                local cross=drag and drag.source.kind=="potion" and
                    ((drag.source.key=="warehouse" and t.key=="materials") or (drag.source.key=="docks" and t.key=="containers"))
                local over=cross and mx>=bx and mx<bx+pos.w*scale and my>=by and my<by+10*scale
                if (clicked and not drag or over) and warehouse_tab~=t.key then
                    warehouse_tab,loading,dismantle_mode=t.key,nil,false
                    return
                end
            end
            local bulk=warehouse_tab=="materials"
            local essences=warehouse_tab=="essences"
            local footerY=top+(height-14)*scale
            local sortLabel=tr("一键整理","Sort")
            local sortWidth=GuiGetTextDimensions(gui,sortLabel,scale)
            local sortX=left+(width-6)*scale-sortWidth
            tint(gold)
            if GuiButton(gui,7080,sortX,footerY,sortLabel,scale) and not drag then
                transfer_slot=1
                if bulk or essences then sorted_stock[warehouse_tab]={}
                else dispatch("organize_warehouse",{category=warehouse_tab}) end
            end
            GuiTooltip(gui,sortLabel,(bulk or essences) and tr("按库存量从多到少排列","Sort by amount, highest first")
                or tr("同类物品排在一起，空格移到末尾","Group similar items and move empty slots to the end"))
            if warehouse_tab=="containers" or warehouse_tab=="spell" or warehouse_tab=="wand" or warehouse_tab=="supplies" or warehouse_tab=="industrial" then
                local spellTab=warehouse_tab=="spell"
                local wandTab=warehouse_tab=="wand"
                local supplies=warehouse_tab=="supplies"
                local indTab=warehouse_tab=="industrial"
                local enabled=supplies or indTab or model.salvage_enabled
                if not enabled or dismantle_mode~=warehouse_tab then dismantle_mode=false end
                local caption=(dismantle_mode and "[x] " or "[ ] ")..(indTab and tr("快售","Quick sell")
                    or supplies and tr("快售/转化","Sell / convert")
                    or wandTab and tr("快速拆解","Quick dismantle") or spellTab and tr("快速提取","Quick extract") or tr("存放并拆解","Store and dismantle"))
                local x=left+6*scale
                local maxQuickW=indTab and math.min((sortX-x)*0.42,GuiGetTextDimensions(gui,caption,scale)) or (sortX-x-5*scale)
                local buttonScale=math.min(scale,maxQuickW/math.max(1,GuiGetTextDimensions(gui,caption)))
                tint(enabled and (dismantle_mode and green or white) or muted)
                if GuiButton(gui,7081,x,footerY,caption,buttonScale) and enabled and not drag then
                    dismantle_mode=not dismantle_mode and warehouse_tab
                    salvage_target=nil
                end
                GuiTooltip(gui,caption,indTab and tr("左键出售单件战利品，按住 Shift 出售整组。右键可查看拆解选项。","Click to sell 1 loot item, Shift-click for stack. Right-click to dismantle.")
                    or supplies and tr("左键出售普通消耗品，或将风暴产物转为资源。按住 Shift 处理整组。","Click to sell a supply or convert a storm product to resources. Hold Shift for the stack.")
                    or model.salvage_enabled and (wandTab and tr("左键拆解整杖和其中的法术。","Click to dismantle the wand and its spells.")
                        or spellTab and tr("左键提取整叠法术，失效法术也会被回收。","Click to extract a stack, including incompatible spells.")
                        or tr("左键存入可用物料，丢弃未加载物料，并拆解空壳。","Click to store usable contents, discard unloaded materials and dismantle the shell."))
                    or tr("需要先建造拆解台","Build the dismantling station first"))
                if indTab then
                    local sellAllX=x+GuiGetTextDimensions(gui,caption,buttonScale)+4*scale
                    NHUI._drawIndustrialSellAll(model,sellAllX,sortX,footerY,scale,tr,drag,dispatch)
                end
                local risk=dismantle_mode and (quick_check_pending(warehouse_tab,model) and tr("等待检查库存","Checking stored items")
                    or spellTab and model.hasMissingSpells and tr("失效法术将直接拆解","Incompatible spells will be dismantled")
                    or wandTab and model.hasMissingWands and tr("失效魔杖及法术将直接拆解","Incompatible wands and spells will be dismantled")
                    or warehouse_tab=="containers" and model.hasMissingContainerMaterials and tr("未加载物料将丢弃","Unloaded contents will be discarded"))
                if risk then
                    local message="! "..risk
                    local zoom=math.min(scale,(width-12)*scale/GuiGetTextDimensions(gui,message))
                    tint(warning)
                    GuiText(gui,x,footerY-12*scale,message,zoom)
                    content_height=content_height-12
                end
            else dismantle_mode=false end
            local capacity=essences and #model.essences or model.warehouse_capacity[warehouse_tab]
            local columns=essences and essence_columns or (bulk and 2 or cols)
            local visibleRows=essences and essence_rows or (bulk and material_rows or math.floor(content_height/qh))
            local count=bulk and #model.materials or capacity
            local listY=bulk and grid_y+qh+26 or grid_y
            local pitch=bulk and 11 or (essences and ((width-8)/essence_columns<50 and 18 or 14) or qh)
            local row=scrollMenu.rows(gui,"stash/"..warehouse_tab,7112,math.ceil(count/columns),visibleRows,
                left,top+listY*scale,width*scale,visibleRows*pitch*scale,scale,mx,my,
                transfer_slot and math.floor((transfer_slot-1)/columns),drag)
            transfer_slot=nil
            local start,visible=row*columns,visibleRows*columns
            if essences then
                stock_tip=draw_essences(stock_rows(warehouse_tab,model.essences),start+1,visible,left,top+grid_y*scale,width,scale,mx,my)
            elseif bulk then
                local docks,materials=model.docks,stock_rows(warehouse_tab,model.materials)
                local column_width=math.floor((width-12)/2)
                for n=1,2 do
                    local dock=docks[n] or {}
                    local x0=left+(n-1)*column_width*scale
                    local title=n==1 and tr("药瓶","Flask") or tr("粉末袋","Powder pouch")
                    local entry=slot(0,grid_y,"docks",dock.kind,dock.name or title,dock.icon,dock.id,x0,top)
                    entry.safeSlot,entry.view=n,dock
                    local x=x0+(qw+10)*scale
                    local title_fit=fit(title,(column_width-qw-10)*scale,scale)
                    GuiText(gui,x,top+grid_y*scale,title_fit,scale)
                    if dock.id then
                        GuiText(gui,x,top+(grid_y+10)*scale,compact(dock.used).."/"..compact(dock.capacity),0.85*scale)
                        tint(dock.used>0 and gold or muted)
                        if GuiButton(gui,180+n,x0+8*scale,top+(grid_y+qh+1)*scale,tr("全部卸入","Unload all"),scale)
                            and not drag and dock.used>0 then
                            dispatch("material_transfer",{container="docks",slot=n,storedId=dock.id,unload=true})
                            return
                        end
                    end
                end
                local y=grid_y+qh+15
                local stockLabel=tr("库存 ","Stock ")..#materials.."/"..capacity
                GuiText(gui,left+8*scale,top+y*scale,stockLabel,scale)
                for _,mat in ipairs(materials) do
                    if mat.unloaded then
                        local x=left+12*scale+GuiGetTextDimensions(gui,stockLabel,scale)
                        tint(warning)
                        GuiText(gui,x,top+y*scale,tr("! 当前未加载","! Unloaded"),scale)
                        break
                    end
                end
                if #materials==0 then
                    tint(muted)
                    GuiText(gui,left+8*scale,top+(y+13)*scale,tr("库存为空","Empty"),scale)
                end
                local held_target
                for i=1,visible do
                    local mat=materials[start+i]
                    if mat then
                        local col=(i-1)%2
                        local row=math.floor((i-1)/2)+1
                        local row_y=top+(y+11*row)*scale
                        local start_x=left+(8+col*column_width)*scale
                        local end_x=start_x+(column_width-4)*scale
                        local dock=docks[mat.slot]
                        local enabled=not mat.unloaded and dock and dock.used<dock.capacity
                        local amount=compact(mat.amount)
                        local bx=end_x-9*scale
                        local count_x=bx-4*scale-GuiGetTextDimensions(gui,amount,scale)
                        local status=tr("当前未加载","Unloaded")
                        local name=fit(mat.unloaded and mat.key or mat.name,count_x-start_x-3*scale,scale)
                        if mat.unloaded then tint(warning) end
                        GuiText(gui,start_x,row_y,name,scale)
                        GuiText(gui,count_x,row_y,amount,scale)
                        tint(mat.unloaded and warning or enabled and gold or muted)
                        if not mat.hideout then GuiButton(gui,186+i,bx,row_y,mat.unloaded and "!" or "+",scale) end
                        local hover=mx>=start_x and mx<end_x and my>=row_y and my<row_y+11*scale
                        if hover then
                            local tip=mat.unloaded and (status.." · "..tr("点击核对并清理","Click to review and clear")) or enabled and tr("点按 1 单位，按住加速","Click for 1 unit; hold to load faster")
                                or (mat.hideout and tr("藏身处专用材料，用于工坊配方。","Hideout material for workshop recipes.")
                                or (not mat.slot and tr("无匹配容器","No compatible container")
                                or (dock and tr("容器已满","Container full") or tr("请先放入对应容器","Dock a compatible container first"))))
                            stock_tip={(mat.unloaded and mat.key or mat.name).."  "..string.format("%.0f",mat.amount),tip}
                        end
                        if mat.unloaded and hover and not drag and not fresh and InputIsMouseButtonJustDown(1) then
                            salvage_target={mode="purge_material",key=mat.key,amount=mat.amount,revision=model.profile_revision or model.revision,returnToStash=true}
                            workshop_folded,folded=false,true
                        elseif enabled and hover and not drag and not fresh then
                            if InputIsMouseButtonJustDown(1) then
                                loading={name=mat.key,id=dock.id,start=frame}
                            end
                            if loading and loading.name==mat.key and loading.id==dock.id and InputIsMouseButtonDown(1) then
                                held_target=true
                                local batch=transfer_batch(frame-loading.start,100)
                                if batch then
                                    dispatch("material_transfer",{container="docks",slot=mat.slot,storedId=dock.id,material=mat.key,amount=batch})
                                end
                            end
                        end
                    end
                end
                if not held_target then loading=nil end
            else
                local rows=model.warehouse[warehouse_tab] or {}
                for i=0,math.min(visible,capacity-start)-1 do
                    local n=start+i+1
                    local v=rows[n] or {}
                    local target=slot(i%cols,grid_y+math.floor(i/cols)*qh,"warehouse",v.kind,v.name or tr("空格","Empty slot"),v.icon,v.id,left,top)
                    target.view=v
                    target.dismantle=dismantle_mode
                    target.subtype,target.species=v.subtype,v.species
                    target.safeSlot,target.remaining,target.count,target.dockSlot=n,v.remaining,v.count,v.dockSlot
                end
            end
        end
    else
        loading,dismantle_mode=nil,false
        if drag and (drag.source.key=="warehouse" or drag.source.key=="docks") then drag=nil end
    end

    local native_x = tonumber(MagicNumbersGetValue("UI_BARS_POS_X"))
    local native_y = tonumber(MagicNumbersGetValue("UI_BARS_POS_Y"))
    local full_offset = tonumber(MagicNumbersGetValue("UI_FULL_INVENTORY_OFFSET_X"))
    local fw,fh = GuiGetImageDimensions(gui,full_tile)
    -- Pass 1: Draw all mod slot glass tiles & query native engine pixel-exact hover via GuiGetPreviousWidgetInfo.
    local boxes={width=sw,height=sh,frame=frame}
    for _, v in ipairs(model.native_slots) do
        local full = v.lane=="spell"
        local w,h = full and fw or qw,full and fh or qh
        local x = native_x + (full and full_offset or 0) + v.col*w
        local y = native_y + v.yslot*h
        if not standalone or not full then
            boxes[#boxes+1]={x=x,y=y,w=w,h=h,slot=v}
        end
    end
    local panel_top=perk_top or oy
    panels[#panels+1]={x=ox,y=panel_top,w=pw*scale,h=oy+ph*scale-panel_top,slot={key="panel"}}
    for _,box in ipairs(panels) do boxes[#boxes+1]=box end

    local slotBoxes={}
    local popupBoxes={}
    local directBox
    local cursorInPopup = popupBounds and mx >= popupBounds.x and mx < popupBounds.x + popupBounds.w
        and my >= popupBounds.y and my < popupBounds.y + popupBounds.h
    for i,v in ipairs(slots) do
        local zBase = v.popupSlot and -86 or -81
        local cellW = (v.w or qw) * scale
        local cellH = (v.h or qh) * scale
        GuiZSetForNextWidget(gui, zBase)
        if v.wide then
            GuiImage(gui, 1000+i, v.x, v.y, dmz.weaponBaySprite, 0.92, (v.w / 61) * scale, (v.h / 13) * scale)
        else
            GuiImage(gui, 1000+i, v.x, v.y, dmz.slotSprite, 0.92, scale)
        end
        local isHov, bx, by, bw, bh = dragEngine.probePrevious(gui, v.x, v.y, cellW, cellH, mx, my, rawMx, rawMy)
        local occluded = cursorInPopup and not v.popupSlot
        local box = {
            x=bx, y=by, w=bw, h=bh,
            hitX=bx, hitY=by + (v.hitYOffset or 0),
            hitW=bw, hitH=bh + (v.hitExtraH or 0),
            slot=v,
        }
        if v.popupSlot then
            popupBoxes[#popupBoxes+1] = box
        else
            boxes[#boxes+1] = box
        end
        if not occluded then
            slotBoxes[#slotBoxes+1] = box
            if isHov then directBox = box end
        end
    end
    if popupPanelBox then boxes[#boxes+1] = popupPanelBox end
    for _,box in ipairs(popupBoxes) do boxes[#boxes+1] = box end
    -- Re-read calibrated cursor after native probe updates!
    mx, my = dragEngine.cursor(sw, sh, wx, wy, cx, cy, cw, ch)
    -- Fallback check respects panel occlusion over native slots while preserving exact native hover.
    local hovered, hoverBox
    if directBox then
        hovered, hoverBox = directBox.slot, directBox
        boxes.directSlot, boxes.directRawX, boxes.directRawY = directBox.slot, rawMx, rawMy
    else
        hovered, hoverBox = slot_at(boxes, mx, my)
        if not hovered or hovered.key == "native" then
            local rawHov, rawBox = slot_at(boxes, rawMx, rawMy)
            if rawHov and rawHov.key == "native" then
                hovered, hoverBox = rawHov, rawBox
            end
        end
        if hovered and hovered.key == "native" then directBox = hoverBox end
    end
    last_inventory_layout=boxes

    if drag and (model.revision~=drag.revision or model.pouchId~=drag.pouchId or model.walletId~=drag.walletId or model.chainId~=drag.chainId or model.gunId~=drag.gunId or (drag.source and drag.source.key=="rig" and not model.rigPopup)) then drag=nil end
    -- Right-click immediately cancels an active drag (Tarkov / Delta Force safety escape).
    if drag and InputIsMouseButtonJustDown(2) then drag=nil end

    local prepared,pending_use=model.rightUse
    if prepared then
        model.rightUse=nil
        if not fresh and not drag and not InputIsMouseButtonDown(1) then
            local source=use_source(hovered)
            if same_use(source,prepared) then
                if source.preview then
                    local mode=(NHVitalPickups and NHVitalPickups.types[source.kind]) and "vital" or "collectible"
                    salvage_target={id=source.storedId,kind=source.kind,slot=source.slot,mode=mode,returnToStash=true}
                    workshop_folded,folded=false,true
                else pending_use=source end
            end
        end
    elseif hovered and not hovered.dismantle and hovered.key=="warehouse" and hovered.view
        and NHIndustrialGoods and NHIndustrialGoods.types[hovered.kind]
        and not fresh and not drag and InputIsMouseButtonJustDown(2) then
        salvage_target={id=hovered.entity,kind=hovered.kind,slot=hovered.safeSlot,mode="industrial",returnToStash=true}
        workshop_folded,folded=false,true
    elseif hovered and not hovered.dismantle and hovered.key=="warehouse" and hovered.view
        and not NHRedRelics.types[hovered.kind] and model.salvage_enabled
        and (hovered.view.salvage_yield or hovered.kind=="wand" or hovered.view.primary_salvage)
        and not fresh and not drag and InputIsMouseButtonJustDown(2) then
        salvage_target={id=hovered.entity,kind=hovered.kind,slot=hovered.safeSlot,
            expected=hovered.view.missingMaterials,revision=model.profile_revision or model.revision,
            mode=hovered.view.primary_salvage and "primary"
                or hovered.kind=="wand" and "wand_contents"
                or hovered.view.store_contents and "store_contents"
                or hovered.view.essence and "essence" or "scrap",
            returnToStash=true}
        workshop_folded,folded=false,true
    end
    local function open_spell_compat(slot)
        salvage_target={id=slot.entity,kind=slot.kind,slot=slot.safeSlot,mode="spell_compat",
            expected=slot.view.spellCompat,revision=model.profile_revision or model.revision,returnToStash=true}
        workshop_folded,folded=false,true
    end
    if hovered and hovered.dismantle then
        if warehouse_tab=="industrial" and not fresh and not drag then
            if NHIndustrialGoods and NHIndustrialGoods.types[hovered.kind] and InputIsMouseButtonJustDown(1) then
                dispatch("industrial_trade",{mode="sell",kind=hovered.kind,slot=hovered.safeSlot,id=hovered.entity,
                    quantity=NHUI.shiftDown() and "all" or 1})
            end
        elseif warehouse_tab=="supplies" and not fresh and not drag then
            local q=hovered.view.trade
            if q and InputIsMouseButtonJustDown(1) then
                dispatch("supply_trade",{kind=hovered.kind,slot=hovered.safeSlot,id=hovered.entity,count=q.count,remaining=q.remaining,
                    quantity=NHUI.shiftDown() and q.count or 1,mode=q.resource and "convert" or "sell"})
            end
        elseif not fresh and not drag and not NHUI.shiftDown() and InputIsMouseButtonJustDown(1) and not quick_check_pending(warehouse_tab,model) then
            local view=hovered.view
            local mode
            if hovered.kind=="wand" and view.wand_salvage_ready then mode="wand_contents"
            elseif view.primary_salvage and view.primary_salvage.ready then mode="primary"
            elseif hovered.kind=="potion" and view.salvage_yield and view.quick_materials_fit~=false and not view.quick_materials_unknown then
                mode=view.missingMaterials and "quick_incompatible_contents" or "store_contents"
            elseif hovered.kind=="spell" then
                if view.spellCompat then mode=view.quickIncompatibleMode and "quick_incompatible"
                elseif view.quick_essence then mode="quick_essence" end
            end
            if mode then
                dispatch("salvage",{kind=hovered.kind,slot=hovered.safeSlot,id=hovered.entity,mode=mode,
                    expected=view.spellCompat or view.missingMaterials,revision=model.profile_revision or model.revision})
            end
        end
    elseif not fresh and not drag and model.mode=="case" and NHUI.shiftDown() and quick_source(hovered)
        and hovered.key~="native" and InputIsMouseButtonJustDown(1) and not model.quickHandled then
        dispatch("quick_transfer", hovered)
    elseif not fresh and not drag and model.mode=="case" and InputIsMouseButtonJustDown(1)
        and hovered and hovered.key=="gear" and hovered.safeSlot==3 and not hovered.kind then
        dispatch(model.rigPopup and "close_container" or "open_container", {kind="rig"})
    elseif not fresh and InputIsMouseButtonJustDown(1) and hovered and hovered.kind and hovered.kind~="reserved"
        and not (model.mode=="case" and NHUI.shiftDown() and quick_source(hovered)) then
        drag={source=hovered,gunId=model.gunId,revision=model.revision,pouchId=model.pouchId,walletId=model.walletId,chainId=model.chainId,x=mx,y=my}
    end
    if drag and ((mx-drag.x)^2+(my-drag.y)^2)>dragEngine.dragThreshold^2*scale^2 then drag.moved=true end
    if drag and directBox and not dragEngine.sameSlot(drag.source,directBox.slot) then drag.moved=true end
    local source=drag and drag.source
    local function drop(target)
        if not source or not target then return end
        if target.key=="backpack" and backpacks.types[source.kind] then return end
        if source.key=="backpack" and target.key~="backpack" and target.kind and backpacks.types[target.kind] then return end
        if target.key=="rig" and not (NHRigPockets and NHRigPockets.accepts(source.kind)) then return end
        if source.key=="rig" and target.key~="rig" and target.kind and not (NHRigPockets and NHRigPockets.accepts(target.kind)) then return end
        if source.key=="gear" and source.safeSlot==3 and target.key=="gear" and target.safeSlot==3 and not drag.moved then
            return "open_container", {kind="rig"}
        end
        if (source.kind=="pouch" or source.kind=="card_wallet" or (source.kind=="relic_chain" and source.key=="valuable") or ((storage_key(source.key) or source.key=="gear") and NHFirearms.modes.guns[source.kind])) and source.key==target.key and source.entity==target.entity
            and source.safeSlot==target.safeSlot and not drag.moved then
            return "open_container",source,source.safeSlot
        end
        local from_store=source.key=="valuable" or source.key=="backpack" or source.key=="rig" or source.key=="warehouse"
        local to_store=target.key=="valuable" or target.key=="backpack" or target.key=="rig" or target.key=="warehouse"
        local free_grid=target.key=="valuable" or target.key=="backpack" or target.key=="rig"
        if target.key=="gun_socket" and not target.kind and from_store and source.view then
            local d=NHFirearms.mods.byAction[source.view.actionId]
            if d and d.slot==target.cell then return "move_gun_attachment",source end
        elseif source.key=="gun_socket" and to_store and not target.kind and (free_grid or warehouse_tab=="spell") then
            return "move_gun_attachment",source,target.safeSlot
        end
        if target.key=="gear" and target.safeSlot==NHShields.slot(source.kind) then
            local supportStack=NHTacticalWeapons.stackableCapacity(source.kind) and (source.count or 1)>1
            if source.key=="native" and not target.kind then return "place",source,target.safeSlot end
            if from_store and (not target.kind or (not NHShields.supply(source.kind) and not supportStack)) then return "move_gear",source,target.safeSlot end
        end
        if source.key=="gear" then
            if target.key=="native" and not target.entity and target.lane=="tool" and not NHTacticalWeapons.isTacticalWeapon(source.kind) then return "take_gear",target,source.safeSlot,source.entity end
            local stackable=NHShields.supply(source.kind) or NHTacticalWeapons.stackableCapacity(source.kind)
            if to_store and (free_grid or warehouse_tab==NHStore.category(source.kind)) and
                (not target.kind or (stackable and target.kind==source.kind)) then return "move_gear",source,target.safeSlot end
            return
        end
        local storm=stormProducts.types[source.kind]
        local ind=NHIndustrialGoods and NHIndustrialGoods.types[source.kind]
        local cappedLimit=storm and stormProducts.stackLimit or (ind and NHIndustrialGoods.stackLimit)
        if (NHMedkits.capacity(source.kind) or foods[source.kind] or bags[source.kind] or guns[source.kind] or turrets[source.kind] or storm or ind) and to_store and (not target.kind or target.kind==source.kind)
            and (not target.kind or not cappedLimit or (target.count or 1)+(from_store and 1 or source.count or 1)<=cappedLimit)
            and (not target.kind or not guns[source.kind] or
                gunCatalog.canCombine(guns[source.kind],source.remaining,target.remaining))
            and (not target.kind or not NHMedkits.capacity(source.kind) or NHMedkits.canCombine(source.kind,NHMedkits.charges(source),NHMedkits.charges(target)))
            and (not target.kind or not turrets[source.kind] or (source.count or 1)+(target.count or 1)
                <=turretCatalog.slotLimit(source.kind,target.safeSlot,target.key=="warehouse" and model.workshopOutput))
            and (free_grid or warehouse_tab==NHStore.category(source.kind)) then
            if source.key=="native" then return "place",source,target.safeSlot end
            if from_store and (source.key~=target.key or source.safeSlot~=target.safeSlot) then
                return "move_food",source,target.safeSlot
            end
        end
        if source.kind=="relic" then
            if target.key=="relic_cell" and not target.kind then
                if source.key=="native" then return "place",source end
                if from_store or source.key=="relic_cell" then return "move_chain_relic",source end
            end
            if source.key=="relic_cell" and not target.kind then
                if to_store and (free_grid or warehouse_tab=="equipment") then return "move_chain_relic",source,target.safeSlot end
                if target.key=="native" and not target.entity and target.lane=="tool" then return "take_relic",target,nil,source.entity end
            end
        end
        if ((NHFirearms.items[source.kind] and not NHFirearms.packs[source.kind]) or (NHPrimaryWeapons and NHPrimaryWeapons.chassis[source.kind]))
            and from_store and to_store and not target.kind
            and (free_grid or warehouse_tab==NHStore.category(source.kind)) then return "move_firearm",source,target.safeSlot end
        if (source.kind=="relic" or source.kind=="relic_chain" or source.kind=="tablet" or source.kind=="native_valuable" or NHRedRelics.types[source.kind] or (NHVitalPickups and NHVitalPickups.types[source.kind])) and from_store and to_store and not target.kind
            and (free_grid or warehouse_tab==NHStore.category(source.kind)) then return "move_relic",source,target.safeSlot end
        if source.kind=="summon_card" then
            local accepts=not target.kind or (target.kind=="summon_card" and NHCompanions.canStack(target,source))
            if target.key=="card_cell" and accepts then
                if source.key=="native" then return "place",source end
                if from_store or (source.key=="card_cell" and source.cell~=target.cell) then return "move_wallet_card",source end
            end
            if to_store and accepts and (free_grid or warehouse_tab=="collection") then
                if source.key=="card_cell" then return "move_wallet_card",source,target.safeSlot end
                if from_store and (source.key~=target.key or source.safeSlot~=target.safeSlot) then return "move_stored_card",source,target.safeSlot end
                if source.key=="native" then return "place",source,target.safeSlot end
            end
            if source.key=="card_cell" and target.key=="native" and not target.entity and target.lane=="tool" then return "take_card",target end
        end
        if (source.kind=="card_wallet" or NHEquipment.links[source.kind]) and from_store and to_store and not target.kind
            and (free_grid or warehouse_tab=="equipment") and (source.key~=target.key or source.safeSlot~=target.safeSlot) then
            return source.kind=="card_wallet" and "move_wallet" or "move_terminal",source,target.safeSlot
        end
        if model.mode=="case" and source.kind=="perk" and not target.kind then
            if from_store and target.key=="perk" then return "equip_stored_perk",source end
            if source.key=="perk" and to_store and (free_grid or warehouse_tab=="supplies") then
                return "store_equipped_perk",source
            end
        end
        if source.kind=="pouch" and from_store and to_store and not target.kind
            and (free_grid or warehouse_tab=="equipment") then
            return "move_pouch",source,target.safeSlot
        end
        if target.key=="docks" and not target.kind and source.kind=="potion" and source.dockSlot==target.safeSlot then
            if source.key=="native" then return "place",source,target.safeSlot end
            if from_store then return "move_dock",source,target.safeSlot end
        end
        if source.key=="docks" and to_store and not target.kind and (free_grid or warehouse_tab=="containers") then
            return "move_dock",source,target.safeSlot
        end
        local canStack = source.kind=="dose" and target.kind=="dose"
            and (source.subtype or "fire")==(target.subtype or "fire")
            and (source.remaining or model.maxUses)==model.maxUses and (target.remaining or model.maxUses)==model.maxUses
        if from_store and source.kind=="dose" and source.key==target.key
            and source.safeSlot~=target.safeSlot and (not target.kind or canStack) then
            return "move_safe_dose",source,target.safeSlot
        end
        local function isReservedOutput(s)
            local out = model.workshopOutput
            return out and s.key=="warehouse" and s.safeSlot==out.slot and out.item and NHStore.category(out.item.kind)==warehouse_tab
        end
        if from_store and to_store and not target.kind and source.entity and not isReservedOutput(source) and not isReservedOutput(target)
            and (source.key~=target.key or source.safeSlot~=target.safeSlot)
            and (free_grid or NHStore.category(source.kind)==warehouse_tab) then
            return "move_warehouse",source,target.safeSlot
        end
        if source.key=="dose" and target.key=="dose" and source.cell~=target.cell then
            if not target.kind or canStack then return "move_cell",source end
            if target.kind=="dose" then return "swap_cell",source end
        end
        if source.key=="dose" and to_store and (target.key~="warehouse" or warehouse_tab=="supplies") and (not target.kind or canStack) then
            return "unpack_dose",source,target.safeSlot
        end
        if from_store and source.kind=="dose" and target.key=="dose" and (not target.kind or canStack) then
            return "pack_dose",source,source.safeSlot
        end
        -- Tarkov / Delta Force-style Swap between two occupied slots in Backpack / Safe / Warehouse.
        local sameStackable = source.kind==target.kind and (turrets[source.kind] or stormProducts.types[source.kind]
            or NHMedkits.capacity(source.kind) or foods[source.kind] or bags[source.kind] or guns[source.kind])
        if from_store and to_store and target.kind and target.kind~="reserved" and source.entity and target.entity
            and not sameStackable and not isReservedOutput(source) and not isReservedOutput(target)
            and (source.key~=target.key or source.safeSlot~=target.safeSlot) then
            local srcCat = NHStore.category(source.kind)
            local tgtCat = NHStore.category(target.kind)
            if source.key==target.key then
                if source.key=="valuable" or source.key=="backpack" or source.key=="rig" or srcCat==tgtCat then
                    return "swap_stored",source,target.safeSlot
                end
            else
                local toWarehouseOk = target.key~="warehouse" or srcCat==warehouse_tab
                local fromWarehouseOk = source.key~="warehouse" or tgtCat==warehouse_tab
                if toWarehouseOk and fromWarehouseOk then
                    return "swap_stored",source,target.safeSlot
                end
            end
        end
        if source.key=="native" then
            if target.key=="relic_cell" then return "reject_relic",source end
            if target.key=="perk" and not target.kind and source.kind=="perk" then return "equip_perk",source,target.perkSlot end
            if target.key=="dose" and model.popup and source.kind=="dose" and (not target.kind or canStack) then return "place",source end
            if to_store and (not target.kind or canStack) and source.kind~="other"
                and (target.key~="warehouse" or NHStore.category(source.kind)==warehouse_tab) then
                return "place",source,target.safeSlot
            end
            if target.key~="native" then return "cancel_native",source end
        elseif target.key=="native" and not target.entity then
            if NHTacticalWeapons.isTacticalWeapon(source.kind) or (NHVitalPickups and NHVitalPickups.types[source.kind]) then return end
            local lane=NHFirearms.lane(source.kind)
            if target.lane~=lane then return end
            if source.key=="perk" then return "unequip_perk",target,source.perkSlot,source.entity end
            if source.kind=="pouch" then return "take_pouch",target,source.safeSlot end
            if from_store or source.key=="docks" then return "secure_withdraw",target,source.safeSlot,source.entity end
            if source.key=="dose" then return "take_dose",target end
        end
    end
    local function sprite(v,id,x,y,alpha,zOverride,scaleMul)
        if NHPrimaryWeapons and NHPrimaryWeapons.chassis[v.kind] then
            local b = (v.view and v.view.build) or v.build
            local m = scaleMul or 1
            NHUI._drawPrimaryLayers(gui, 55000 + (id % 200) * 8, x, y, (qw - 2) * scale * m, (qh - 2) * scale * m, v.kind, b, alpha, zOverride or -83)
            return
        end
        local gun=NHGuns.types[v.kind]
        if v.kind=="spell" and v.view and v.view.spellCompat and #v.view.spellCompat.missing>0 then return end
        local displayArt=gun and gun.displaySprite or NHRedRelics.types[v.kind] and NHRedRelics.types[v.kind].item.icon
        local image = displayArt or (v.kind=="summon_card" and v.species and NHCompanions.cardIcon(v.species)) or v.icon
        if type(image) ~= "string" or not image:match("%.png$") then image=icons[v.kind] end
        if not image then
            GuiZSetForNextWidget(gui, zOverride or -83)
            GuiText(gui,x-2*scale,y-4*scale,"?",scale)
            return
        end
        local w,h = GuiGetImageDimensions(gui,image)
        if not w or not h or w<=0 or h<=0 then return end
        local maxZoom=displayArt and 16/math.max(w,h) or 1
        local slotBox=(w==24 and h==24) and math.min(16,qw-3) or (qw-3)
        local zoom = math.min(maxZoom,slotBox/w,slotBox/h)*scale*(scaleMul or 1)
        GuiZSetForNextWidget(gui, zOverride or -83)
        local view=v.view
        if view and view.potion then
            if view.tint==nil then view.tint=NHPotion.contentsColor(view.potion) or false end
            if view.tint then
                local c=view.tint
                GuiColorSetForNextWidget(gui,c%256/255,math.floor(c/256)%256/255,math.floor(c/65536)%256/255,1)
            end
        end
        GuiImage(gui,id,x-w*zoom/2,y-h*zoom/2,image,alpha,zoom)
    end
    local function corner_label(v,id,text,bottomRight,zOverride)
        local width=7*#text-1
        local pad=2*scale
        local zoom=scale*math.min(0.5,(qw-4)/width)
        local x,y=v.x+pad,v.y+pad
        if bottomRight then
            x,y=v.x+qw*scale-pad-width*zoom,v.y+qh*scale-pad-10*zoom
        end
        for i=1,#text do
            local char=text:sub(i,i)
            local frameName=char=="/" and "slash" or char=="x" and "times" or char
            GuiZSetForNextWidget(gui, zOverride or -84)
            tint(bottomRight and gold or white)
            GuiImage(gui,id+i-1,x+(i-1)*7*zoom,y,"mods/noita_hideout/files/slot_digits.xml",
                1,zoom,zoom,0,1,frameName)
        end
    end

    -- Resolve Tarkov / Delta Force precision drop target BEFORE drawing highlights & sprites.
    local resolved = source and dragEngine.resolveDrop(source, directBox, mx, my, slotBoxes, drop, scale)

    for i,v in ipairs(slots) do
        local zSprite = v.popupSlot and -87 or -83
        local zBadge  = v.popupSlot and -88 or -84
        local zHl     = v.popupSlot and -89 or -85
        local cellW   = (v.w or qw) * scale
        local cellH   = (v.h or qh) * scale
        -- Subtle compatibility cue when dragging (dim emerald edge so the active target cell pops sharply).
        if source and not dragEngine.sameSlot(source, v) and (not resolved or resolved.target ~= v) then
            local act = drop(v)
            local cls = dragEngine.classify(source, v, act)
            if cls == "place" or cls == "stack" then
                dmz.rect(gui, 54000 + i, v.x + 1, v.y + 1, cellW - 2, 1, dmz.colors.accentGreen[1], dmz.colors.accentGreen[2], dmz.colors.accentGreen[3], 0.35, zHl)
            elseif cls == "swap" then
                dmz.rect(gui, 54000 + i, v.x + 1, v.y + 1, cellW - 2, 1, dmz.colors.accentCyan[1], dmz.colors.accentCyan[2], dmz.colors.accentCyan[3], 0.30, zHl)
            end
        end
        if v.wide then
            local dimmed = source and dragEngine.sameSlot(source, v)
            if v.kind then
                -- Left accent bar + quality border (for primary weapons) + fitted icon + name + rounds inside 61x13 bay!
                local isPrimary = NHPrimaryWeapons and NHPrimaryWeapons.chassis[v.kind] ~= nil
                local pQual = isPrimary and NHPrimaryWeapons.quality(v.view and v.view.build or v.build) or nil
                local acc = (pQual and pQual.color) or v.bayAccent or dmz.colors.accentCyan
                if pQual then
                    dmz.border(gui, 54500 + i * 4, v.x + 0.5, v.y + 0.5, cellW - 1, cellH - 1, acc[1], acc[2], acc[3], dimmed and 0.30 or 0.78, zSprite)
                end
                dmz.rect(gui, 54400 + i, v.x + 1, v.y + 1, 1.5 * scale, cellH - 2, acc[1], acc[2], acc[3], dimmed and 0.35 or 0.92, zSprite)
                if isPrimary then
                    NHUI._drawPrimaryLayers(gui, 55800 + i * 8, v.x + 13 * scale, v.y + cellH * 0.5, 21 * scale, 10 * scale, v.kind, v.view and v.view.build, dimmed and 0.32 or 1, zSprite)
                else
                    sprite(v, 2000 + i, v.x + 9 * scale, v.y + cellH * 0.5, dimmed and 0.32 or 1, zSprite, 0.56)
                end
                local statText
                local firearmDef = NHFirearms.items[v.kind]
                local katanaDef = NHKatanas and NHKatanas.types[v.kind]
                local gunDef = guns[v.kind]
                if isPrimary then
                    local maxR = (v.view and v.view.maxRounds) or NHPrimaryWeapons.stats(v.kind, v.view and v.view.build).magazine
                    statText = ("%d/%d"):format(v.rounds or 0, maxR)
                elseif firearmDef and firearmDef.magazine then
                    statText = ("%d/%d"):format(v.rounds or 0, firearmDef.magazine)
                elseif katanaDef and katanaDef.magazine then
                    statText = ("%d/%d"):format(v.rounds or 0, katanaDef.magazine)
                elseif katanaDef and katanaDef.durability then
                    statText = ("%d/%d"):format(v.remaining or 0, katanaDef.durability)
                elseif gunDef then
                    statText = ("%d/%d"):format(v.remaining or 0, gunDef.capacity)
                end
                local statScale = 0.62 * scale
                local statW = statText and GuiGetTextDimensions(gui, statText, statScale) or 0
                local iconPad = isPrimary and 24 or 16
                local nameLeft = v.x + iconPad * scale
                local nameRoom = math.max(10 * scale, cellW - (iconPad + 2) * scale - (statW > 0 and (statW + 3 * scale) or 0))
                local nameScale = 0.64 * scale
                local fittedName = fit(v.name or v.kind, nameRoom, nameScale)
                local _, nth = GuiGetTextDimensions(gui, fittedName, nameScale)
                GuiZSetForNextWidget(gui, zBadge)
                local nameCol = pQual and acc or {0.94, 0.97, 1.0}
                GuiColorSetForNextWidget(gui, nameCol[1], nameCol[2], nameCol[3], dimmed and 0.35 or 1)
                GuiText(gui, nameLeft, v.y + (cellH - nth) * 0.5, fittedName, nameScale)
                if statText then
                    local _, sth = GuiGetTextDimensions(gui, statText, statScale)
                    GuiZSetForNextWidget(gui, zBadge)
                    GuiColorSetForNextWidget(gui, acc[1], acc[2], acc[3], dimmed and 0.35 or 1)
                    GuiText(gui, v.x + cellW - 2 * scale - statW, v.y + (cellH - sth) * 0.5, statText, statScale)
                end
            elseif v.watermark then
                local ws = math.min(0.64 * scale, (v.w - 6) * scale / math.max(1, GuiGetTextDimensions(gui, v.watermark)))
                local tw, th = GuiGetTextDimensions(gui, v.watermark, ws)
                local isHov = directBox and directBox.slot == v
                GuiZSetForNextWidget(gui, zSprite)
                GuiColorSetForNextWidget(gui, isHov and 0.85 or 0.56, isHov and 0.94 or 0.68, isHov and 1.0 or 0.78, 1)
                GuiText(gui, v.x + (cellW - tw) * 0.5, v.y + (cellH - th) * 0.5, v.watermark, ws)
            end
        else
            if v.kind=="reserved" then
                GuiZSetForNextWidget(gui, zSprite)
                GuiText(gui,v.x+5*scale,v.y+3*scale,"...",scale)
            elseif v.kind then
                local dimmed = source and dragEngine.sameSlot(source, v)
                NHUI._drawSlotRarity(i, v, cellW, cellH, scale, zBadge)
                sprite(v, 2000+i, v.x+qw*scale/2, v.y+qh*scale/2, dimmed and 0.32 or 1, zSprite)
            elseif v.watermark then
                local ws = math.min(0.62 * scale, (qw - 3) * scale / math.max(1, GuiGetTextDimensions(gui, v.watermark)))
                local tw, th = GuiGetTextDimensions(gui, v.watermark, ws)
                local isHov = directBox and directBox.slot == v
                GuiZSetForNextWidget(gui, zSprite)
                GuiColorSetForNextWidget(gui, isHov and 0.85 or 0.56, isHov and 0.94 or 0.68, isHov and 1.0 or 0.78, 1)
                GuiText(gui, v.x + (qw * scale - tw) * 0.5, v.y + (qh * scale - th) * 0.5, v.watermark, ws)
            end
            if v.view and (v.view.spellCompat or v.view.missingMaterials or v.view.wandBodyMissing) then
                GuiZSetForNextWidget(gui, zBadge)
                tint(gold)
                GuiText(gui,v.x+3*scale,v.y+scale,"!",scale)
            end
            if v.kind then
                local current,maximum=slot_uses(v,model.maxUses)
                local firstGlyph=8192+i*64
                local isPctSlot=maximum==100 and (v.kind=="dose" or (NHMedkits.isPercent and NHMedkits.isPercent(v.kind)))
                if maximum then
                    corner_label(v,firstGlyph,isPctSlot and tostring(current) or ("%d/%d"):format(current,maximum),false,zBadge)
                    if isPctSlot then
                        local ratio=math.max(0,math.min(1,current/100))
                        local bw=(v.w or qw)*scale-4*scale
                        local barC=ratio<0.30 and {0.95,0.28,0.28} or (ratio<0.60 and gold or green)
                        dmz.rect(gui,firstGlyph+28,v.x+2*scale,v.y+(v.h or qh)*scale-2.5*scale,bw,1.5*scale,0.03,0.05,0.07,0.75,zBadge)
                        dmz.rect(gui,firstGlyph+29,v.x+2*scale,v.y+(v.h or qh)*scale-2.5*scale,math.max(1,bw*ratio),1.5*scale,barC[1],barC[2],barC[3],0.95,zBadge-1)
                    end
                end
                if (v.count or 1)>1 then
                    corner_label(v,firstGlyph+32,("x%.0f"):format(v.count),true,zBadge)
                end
            end
        end
        -- Normal hover highlight when not dragging
        if not source and directBox and directBox.slot == v then
            dmz.highlight(gui, 55000, v.x, v.y, cellW, cellH, dmz.colors.hoverLight, 0.55, zHl)
        end
    end

    -- Crisp Tarkov / Delta Force 3-color highlight + translucent placement ghost on exact resolved target!
    if resolved and resolved.box and resolved.state ~= "origin" then
        local rb = resolved.box
        local zHl = (resolved.target and resolved.target.popupSlot) and -90 or -89
        local hlColor = resolved.state == "invalid" and dmz.colors.accentRed
            or resolved.state == "swap" and dmz.colors.accentCyan
            or dmz.colors.accentGreen
        dmz.highlight(gui, 55100, rb.x, rb.y, rb.w, rb.h, hlColor, 0.96, zHl)
        if (resolved.state == "place" or resolved.state == "stack") and source.key ~= "native" and not resolved.target.kind then
            sprite(source, 3005, rb.x + rb.w * 0.5, rb.y + rb.h * 0.5, 0.42, zHl - 1)
        end
    end

    -- DMZ Lost Loadout Crate recovery panel (docks cleanly left of Tactical Panel in field, above at Hideout).
    local crateHoverTip
    if crateLayout then
        local cX, cY, cW, cH = crateLayout.x, crateLayout.y, crateLayout.w, crateLayout.h
        local crate = crateLayout.crate
        local entries = crate.entries
        local cCols, cRows = crateLayout.cols, crateLayout.rows
        dmz.panel(gui, 7400, cX, cY, cW * scale, cH * scale, 0.86, dmz.colors.accentGold, -85)
        GuiZSetForNextWidget(gui, -86)
        tint(gold)
        local cTitle = fit(tr("遗落战备箱","Lost loadout crate") .. " (" .. #entries .. ")", (cW - 12) * scale, 0.85 * scale)
        GuiText(gui, cX + 6 * scale, cY + 3 * scale, cTitle, 0.85 * scale)
        GuiZSetForNextWidget(gui, -86)
        tint(green)
        local lootBtn = tr("[一键穿回并取走]", "[Loot all & equip]")
        if GuiButton(gui, 7401, cX + 6 * scale, cY + 14 * scale, lootBtn, 0.85 * scale) and not fresh and not drag then
            dispatch("loot_all_crate", {crateId = crate.id})
        end
        local totalCrateRows = math.max(1, math.ceil(#entries / cCols))
        local gridTopY = cY + 28 * scale
        local firstCrateRow = scrollMenu.rows(gui, "crate/" .. crate.id, 7402, totalCrateRows, cRows,
            cX + 5 * scale, gridTopY, (cCols * qw + 6) * scale, cRows * qh * scale, scale, mx, my, nil, drag)
        local startIdx = firstCrateRow * cCols
        for i = 1, cCols * cRows do
            local entry = entries[startIdx + i]
            local col = (i - 1) % cCols
            local row = math.floor((i - 1) / cCols)
            local cellX = cX + (6 + col * qw) * scale
            local cellY = gridTopY + row * qh * scale
            GuiZSetForNextWidget(gui, -86)
            GuiImage(gui, 7410 + i, cellX, cellY, dmz.slotSprite, 0.92, scale)
            local cHov = dragEngine.probePrevious(gui, cellX, cellY, qw * scale, qh * scale, mx, my, rawMx, rawMy)
            if entry then
                local fakeSlot = {x = cellX, y = cellY, kind = entry.kind, name = entry.name, icon = entry.icon,
                    view = entry, remaining = entry.remaining, count = entry.count, subtype = entry.subtype, species = entry.species}
                sprite(fakeSlot, 7450 + i, cellX + qw * scale * 0.5, cellY + qh * scale * 0.5, 1, -87)
                local current, maximum = slot_uses(fakeSlot, model.maxUses)
                local glyphBase = 15000 + i * 64
                local isPctCell = maximum == 100 and (entry.kind == "dose" or (NHMedkits.isPercent and NHMedkits.isPercent(entry.kind)))
                if maximum then corner_label(fakeSlot, glyphBase, isPctCell and tostring(current) or ("%d/%d"):format(current, maximum), false, -88) end
                if (entry.count or 1) > 1 then
                    corner_label(fakeSlot, glyphBase + 32, ("x%.0f"):format(entry.count), true, -88)
                end
                if cHov and not source then
                    dmz.highlight(gui, 7490, cellX, cellY, qw * scale, qh * scale, dmz.colors.accentGold, 0.85, -88)
                    crateHoverTip = item_details(fakeSlot, model, tr)
                    crateHoverTip[#crateHoverTip + 1] = tr("左键立即取回", "Click to recover item")
                    if not fresh and not drag and InputIsMouseButtonJustDown(1) then
                        dispatch("take_crate_item", {crateId = crate.id, entryType = entry.entryType, key = entry.entryKey})
                    end
                end
            end
        end
    elseif model.nearLoot then
        crateHoverTip = NHUI._drawLootContainer(model, ox, oy, pw, ph, scale, sw, sh, tr, mx, my, rawMx, rawMy, fresh, source, dispatch, sprite, corner_label, slot_uses, item_details, popupBounds)
    end

    local tip=stock_tip or crateHoverTip or reservedHoverTip
    if source then
        if source.key~="native" then sprite(source,3000,mx,my,0.96,-91,1.08) end
        local action = resolved and resolved.action
        local st = resolved and resolved.state
        if source.key~="native" or resolved or (hovered and hovered.key~="native") then
            tip={action=="reject_relic" and tr("无法装入这个遗物插槽","Cannot place in this relic socket")
                or st=="swap" and tr("松开互换位置","Release to swap")
                or st=="stack" and tr("松开合并堆叠","Release to stack")
                or st=="place" and tr("松开放置","Release to place")
                or st=="invalid" and tr("槽位不兼容","Incompatible slot")
                or tr("拖至高亮格 · 右键取消","Drag to target · RMB cancel")}
        end
    elseif hovered and hovered.key=="native" and model.masteryText then
        local mastery=model.masteryText(hovered.kind)
        if mastery then hoverTips.nativeRow(mastery,hoverBox,sw,sh,scale) end
    elseif hovered and not hovered.kind and hovered.emptyTip then
        tip=hovered.emptyTip
    elseif hovered and hovered.kind and hovered.key~="native" then
        tip=item_details(hovered,model,tr)
        local mastery=model.masteryText and model.masteryText(hovered.kind)
        if mastery then table.insert(tip,2,mastery) end
        if hovered.view and hovered.view.wandBodyMissing then tip[#tip+1]=tr("杖体依赖未加载","Wand dependency unloaded") end
        if hovered.view and hovered.view.spellCompat then
            local issues=hovered.view.spellCompat
            local id=issues.missing[1] or issues.changed[1]
            tip[#tip+1]=(#issues.missing>0 and tr("缺失法术 · ","Missing spell · ") or tr("法术状态失效 · ","Incompatible spell state · "))..id
            if not hovered.dismantle then tip[#tip+1]=tr("左键查看转换选项","Click for conversion options") end
        end
        if hovered.dismantle then
            if quick_check_pending(warehouse_tab,model) then
                tip[#tip+1]=tr("等待检查库存","Checking stored items")
            elseif warehouse_tab=="wand" and hovered.kind=="wand" then
                for _,entry in ipairs(hovered.view.wand_yields or {}) do
                    tip[#tip+1]=entry.name.." +"..string.format("%.0f",entry.amount)
                end
                tip[#tip+1]=hovered.view.wand_salvage_ready and tr("左键拆解整杖","Click to dismantle the entire wand")
                    or hovered.view.wand_salvage_reason or (hovered.view.wand_yields and tr("资源库存空间不足","Resource storage full"))
                    or tr("当前无法拆解","Dismantling unavailable")
            elseif warehouse_tab=="wand" and hovered.view.primary_salvage then
                local ps=hovered.view.primary_salvage
                tip[#tip+1]=string.format(tr("5%% 无损拆解工费：-%d 金（100%% 返还材料与精华）","5%% lossless fee: -%dg (100%% refund)"),ps.goldFee)
                tip[#tip+1]=ps.ready and tr("左键无损拆解","Click to dismantle (100% refund)")
                    or (not ps.canPayGold and tr("存钱罐金币不足","Not enough stored gold") or tr("资源库存空间不足","Resource storage full"))
            elseif warehouse_tab=="industrial" then
                local def=NHIndustrialGoods and NHIndustrialGoods.types[hovered.kind]
                if def then
                    local all=NHUI.shiftDown()
                    local cnt=hovered.count or 1
                    local n=all and cnt or 1
                    tip[#tip+1]=string.format(tr("左键出售 %d 件 · +%d 金","Click to sell %d · +%dg"),n,def.sellPrice*n)
                    if cnt>1 then tip[#tip+1]=tr("按住 Shift 出售整组","Hold Shift to sell stack") end
                end
            elseif warehouse_tab=="supplies" then
                local q=hovered.view.trade
                if q then
                    local all=NHUI.shiftDown()
                    local n=all and q.count or 1
                    if q.resource then
                        local name=NHStore.alchemyResources[q.resource]
                        tip[#tip+1]=string.format(tr("左键转化 %d 件 · %s +%d","Convert %d / %s +%d"),n,tr(name.zh,name.en),q.units*n)
                    else
                        tip[#tip+1]=string.format(tr("左键出售 %d 件 · %g 金","Click to sell %d / %g gold"),n,all and q.allGold or q.oneGold)
                    end
                    if q.count>1 then tip[#tip+1]=tr("按住 Shift 处理整组","Hold Shift for the stack") end
                elseif bags[hovered.kind] then tip[#tip+1]=tr("仅限右键开启","Right-click to open only")
                else tip[#tip+1]=tr("此物品无法回收","No trade value") end
            elseif warehouse_tab=="spell" then
                local view=hovered.view
                local e=view.essence
                if view.spellCompat and view.quickIncompatibleMode=="scrap" then
                    tip[#tip+1]=tr("左键拆解 · ","Click to dismantle · ")..view.salvage_name.." +"..view.salvage_yield
                elseif (view.spellCompat and view.quickIncompatibleMode=="essence" or not view.spellCompat and view.quick_essence) and e then
                    tip[#tip+1]=tr("左键提取：","Click to extract: ")..e.name.." +"..e.amount
                else tip[#tip+1]=tr("此法术无法快速提取","Quick extraction unavailable") end
            elseif hovered.view.quick_materials_unknown then tip[#tip+1]=tr("暂时无法检查物料","Material check unavailable")
            elseif hovered.view.quick_materials_fit==false then tip[#tip+1]=tr("物料库空间不足","Material storage full")
            elseif hovered.view.missingMaterials then tip[#tip+1]=tr("左键丢弃未加载物料，保留其余物料并拆壳","Click to discard unloaded contents, store the rest and dismantle")
            elseif hovered.view.salvage_yield then
                local mBonus=hovered.view.salvage_matrix_bonus or 0
                local mTail=hovered.view.salvage_matrix_target and (mBonus>0 and tr(" · 炼金基质 +1！"," · +1 matrix!")
                    or string.format(tr(" · 基质 %d/%d"," · matrix %d/%d"),(hovered.view.salvage_matrix_progress or 0)+1,hovered.view.salvage_matrix_target)) or ""
                local prefix=hovered.view.store_contents and tr("左键存放并拆解 · ","Click to store and dismantle · ") or tr("左键拆解 · ","Click to dismantle · ")
                tip[#tip+1]=prefix..hovered.view.salvage_name.." +"..hovered.view.salvage_yield..mTail
            else tip[#tip+1]=tr("此物品无法拆解","This item cannot be dismantled") end
        elseif hovered.key=="warehouse" and NHIndustrialGoods and NHIndustrialGoods.types[hovered.kind] then
            tip[#tip+1]=tr("右键打开出售/拆解面板","Right-click to sell or dismantle")
        elseif hovered.key=="warehouse" and NHVitalPickups and NHVitalPickups.types[hovered.kind] then
            tip[#tip+1]=tr("右键立即激活 · Shift + 右键预览分解","Right-click to activate · Shift + right-click to preview dismantling")
        elseif hovered.key=="warehouse" and NHRedRelics.types[hovered.kind] then
            tip[#tip+1]=tr("Shift + 右键预览拆解","Shift + right-click to preview dismantling")
        elseif hovered.key=="warehouse" and model.salvage_enabled and (hovered.view.salvage_yield or hovered.kind=="wand" or hovered.view.primary_salvage) then
            tip[#tip+1]=hovered.view.primary_salvage and tr("右键预览 5% 无损拆解","Right-click to preview 5% lossless salvage")
                or tr("右键预览拆解","Right-click to preview dismantling")
        elseif hovered.key=="warehouse" and not model.salvage_enabled and hovered.view.primary_salvage then
            tip[#tip+1]=tr("建造拆解台后可付 5% 工费无损拆解","Build Salvage bench for 5% lossless salvage")
        elseif not NHRedRelics.types[hovered.kind] and hovered.kind~="pouch" and hovered.kind~="card_wallet" and hovered.kind~="relic_chain" and use_source(hovered) then
            tip[#tip+1]=tr("右键使用","Right-click to use")
        end
    end
    if tip and not source and model.mode=="case" and quick_source(hovered) then
        tip[#tip+1]=hovered.key=="warehouse" and tr("Shift + 左键取出一件","Shift + click to transfer one")
            or tr("Shift + 左键快速转移","Shift + click to transfer")
    end
    if tip then
        local katana=not source and hovered and hovered.key~="native" and NHKatanas.types[hovered.kind]
        hoverTips.atCursor(tip,mx,my,sw,sh,scale,katana)
    end
    if standalone and model.surgery then
        draw_surgery(model.surgery,tr,ox+8*scale,oy+49*scale,(pw-16)*scale,scale)
    elseif standalone then
        label(8,56,tr("拖动物品以存取","Drag items to transfer"),pw-16,muted)
    end
    if pending_use then
        if pending_use.kind=="pouch" or pending_use.kind=="card_wallet" or pending_use.kind=="relic_chain" then secure_folded=false end
        dispatch("use_inventory",pending_use)
    elseif drag and InputIsMouseButtonJustUp(1) then
        local dropTarget = resolved and resolved.target or hovered
        local action, arg, safeSlot, storedId
        if resolved and resolved.action then
            action, arg, safeSlot, storedId = resolved.action, resolved.arg, resolved.safeSlot, resolved.storedId
        else
            action, arg, safeSlot, storedId = drop(dropTarget)
        end
        if not drag.moved and dropTarget and dropTarget.key=="warehouse" and source.key=="warehouse" and dropTarget.safeSlot==source.safeSlot
            and dropTarget.entity==source.entity and source.view and source.view.spellCompat then
            open_spell_compat(source)
            drag=nil
            return
        end
        drag=nil
        if action=="swap_stored" and dropTarget then
            dispatch("swap_stored",{
                source=storage_key(source.key), destination=storage_key(dropTarget.key),
                from=source.safeSlot, safeSlot=dropTarget.safeSlot,
                kind=source.kind, entity=source.entity,
                targetKind=dropTarget.kind, targetEntity=dropTarget.entity,
            })
            return
        end
        if action=="swap_cell" and dropTarget then
            dispatch("swap_cell",{
                pouchId=source.pouchId or dropTarget.pouchId,
                sourceCell=source.cell, targetCell=dropTarget.cell,
            })
            return
        end
        if action=="move_gear" and dropTarget then
            dispatch(action,{source=storage_key(source.key) or "gear",destination=storage_key(dropTarget.key) or "gear",
                container=storage_key(source.key) or storage_key(dropTarget.key) or "safe",kind=source.kind,
                entity=source.entity,from=source.safeSlot,safeSlot=safeSlot})
            return
        end
        if (action=="equip_stored_perk" or action=="store_equipped_perk") and dropTarget then
            dispatch(action,{entity=source.entity,container=storage_key(source.key) or storage_key(dropTarget.key),
                storageSlot=source.safeSlot or dropTarget.safeSlot,perkSlot=source.perkSlot or dropTarget.perkSlot})
            return
        end
        if action and dropTarget then
            if action=="open_container" then secure_folded=false end
            local request = {parent=arg.parent,lane=arg.lane,xslot=arg.xslot,yslot=arg.yslot,
                entity=arg.entity,safeSlot=safeSlot,storedId=storedId,from=arg.safeSlot,kind=source.kind,
                source=storage_key(source.key),destination=storage_key(dropTarget.key),
                intoGear=dropTarget.key=="gear",
                container=(source.key=="docks" or dropTarget.key=="docks") and "docks"
                    or (source.key=="gear" and dropTarget.key=="gear") and "gear"
                    or storage_key(source.key) or storage_key(dropTarget.key) or "safe",
                sourceCell=source.cell,targetCell=dropTarget and dropTarget.cell,
                gunId=source.gunId or dropTarget.gunId,chainId=source.chainId or dropTarget.chainId,pouchId=source.pouchId or dropTarget.pouchId,walletId=source.walletId or dropTarget.walletId,
                species=source.species,remaining=source.remaining,count=source.kind=="summon_card" and (source.count or 1) or source.count,
                intoContainer=dropTarget and dropTarget.key=="dose"}
            dispatch(action,request)
        end
    elseif not InputIsMouseButtonDown(1) then drag=nil end
end

local function shield_points(n)
    if n>=1000000 then return ("%.3g"):format(n) end
    if n>0 and n<0.1 then return "<0.1" end
    return (("%.1f"):format(n):gsub("%.0$",""))
end

local function draw_shield(shield,screenWidth,shFb)
    if not shield.maxHp or shield.maxHp<=0 then return end
    local right=screenWidth+(tonumber(MagicNumbersGetValue("UI_BARS2_OFFSET_X")) or -40)-1
    local y=(tonumber(MagicNumbersGetValue("UI_BARS_POS_Y")) or 20)+1
    local height=math.max(1,math.floor(4*(tonumber(MagicNumbersGetValue("UI_BARS_SCALE")) or 1)+0.5))
    local cellPoints=NHShields.chargePoints(NHShields.cell,shield.maxHp)
    local live=math.ceil(shield.charge/NHShields.cell)
    local spare=math.max(0,live-1)
    local current=shield.charge/NHShields.cell-spare
    local label=("[%s]+[%s]"):format(shield_points(spare*cellPoints),shield_points(current*cellPoints))
    local labelW,labelH=GuiGetTextDimensions(gui,label)
    -- Native HP uses a fixed 40px track; health points must not stretch it.
    -- Every two shield cells span one health track, including native bar scaling.
    local maxWidth=math.floor((right-4)/shield.cells)
    local cellWidth=math.max(2,math.min(math.max(3,math.floor(20*(tonumber(MagicNumbersGetValue("UI_BARS_SCALE")) or 1)+0.5)),maxWidth))
    local pixel="data/ui_gfx/1px_white.png"
    local ghostCharge=shFb and shFb.ghost and shFb.ghost.charge or nil
    local ghostAlpha=shFb and shFb.ghost and shFb.ghost.alpha or 0
    local barEv=shFb and shFb.bar or nil
    local barHitFlash=barEv and (barEv.kind=="hit" or barEv.kind=="cell_break") and barEv.age<5
    local barBreakAlert=barEv and barEv.kind=="full_break" and ((math.floor(barEv.age/6)%2)==0)
    local barSweepWave=barEv and (barEv.kind=="full_charge" or barEv.kind=="cell_full") and barEv.progress or nil
    local frameNow=GameGetFrameNum()
    GuiZSet(gui,-9010)
    for i=1,shield.cells do
        local edge=right-(i-1)*cellWidth
        local span=cellWidth-(i==shield.cells and 0 or 1)
        local filled=math.min(1,math.max(0,shield.charge/NHShields.cell-i+1))
        -- Smooth bright cyan-white drain ghost segment trailing behind lost shield charge
        if ghostCharge and ghostCharge>shield.charge then
            local gFill=math.min(1,math.max(0,ghostCharge/NHShields.cell-i+1))
            if gFill>filled then
                local gw=math.max(1,math.floor(span*gFill+0.5))
                local fw=filled>0 and math.max(1,math.floor(span*filled+0.5)) or 0
                local segW=gw-fw
                if segW>0 then
                    GuiZSetForNextWidget(gui,-9010)
                    GuiColorSetForNextWidget(gui,0.72,0.95,1,1)
                    GuiImage(gui,5740+i,edge-gw,y,pixel,ghostAlpha,segW,height)
                end
            end
        end
        if filled>0 then
            local w=math.max(1,math.floor(span*filled+0.5))
            if barHitFlash then
                GuiColorSetForNextWidget(gui,0.68,0.94,1,1)
            else
                GuiColorSetForNextWidget(gui,0.24,0.48,1,1)
            end
            GuiImage(gui,5710+i,edge-w,y,pixel,barHitFlash and 0.96 or 0.82,w,height)
            -- Clip diagonal bands to the current fill, leaving broken cells clear.
            GuiIdPushString(gui,"shield_stripes_"..i)
            local stripe=0
            for row=0,height-1 do
                local phase=(row-(edge-w))%6
                for column=-6+phase,w-1,6 do
                    local first,last=math.max(0,column),math.min(w,column+3)
                    if last>first then
                        GuiZSetForNextWidget(gui,-9011)
                        GuiColorSetForNextWidget(gui,0.64,0.32,0.94,1)
                        GuiImage(gui,stripe,edge-w+first,y+row,pixel,0.85,last-first,1)
                        stripe=stripe+1
                    end
                end
            end
            GuiIdPop(gui)
            GuiZSetForNextWidget(gui,-9012)
            GuiColorSetForNextWidget(gui,0.76,0.82,1,1)
            GuiImage(gui,5720+i,edge-w,y,pixel,0.92,w,1)
            -- Active recharge traveling cyan glow bar on the refilling cell
            if shield.recharging and i==live and filled<1 then
                local pulseX=edge-w+math.floor(((frameNow%24)/24)*math.max(1,w-2))
                GuiZSetForNextWidget(gui,-9013)
                GuiColorSetForNextWidget(gui,0.68,0.98,1,1)
                GuiImage(gui,5750+i,pulseX,y,pixel,0.88,math.min(3,w),height)
            end
        end
        -- Full-break crimson alert rail OR cell-break flash OR standard cyan bottom rail
        local cellBrokeFlash=barEv and barEv.kind=="cell_break" and barEv.brokenCell==i and barEv.age<10
        if barBreakAlert or cellBrokeFlash then
            GuiColorSetForNextWidget(gui,1,0.30,0.28,1)
            GuiImage(gui,5700+i,edge-span,y+height-1,pixel,0.95,span,1)
            GuiZSetForNextWidget(gui,-9012)
            GuiColorSetForNextWidget(gui,1,0.34,0.30,1)
            GuiImage(gui,5760+i,edge-span,y,pixel,0.65,span,1)
        else
            GuiColorSetForNextWidget(gui,0.64,0.91,1,1)
            GuiImage(gui,5700+i,edge-span,y+height-1,pixel,0.55,span,1)
        end
        if i==live+1 and shield.repair>0 then
            local w=math.max(1,math.floor(span*shield.repair/360))
            GuiZSetForNextWidget(gui,-9011)
            tint(gold)
            GuiImage(gui,5730+i,edge-w,y+height-1,pixel,0.85,w,1)
        end
    end
    -- Right-to-left bright white-cyan completion wave across the whole shield bar on cell/full recharge
    if barSweepWave then
        local totalW=shield.cells*cellWidth
        local waveW=math.max(4,math.floor(totalW*0.24))
        local wx=right-math.floor(barSweepWave*(totalW+waveW))
        local leftBound=right-totalW
        local c0=math.max(leftBound,wx)
        local c1=math.min(right,wx+waveW)
        if c1>c0 then
            GuiZSetForNextWidget(gui,-9014)
            GuiColorSetForNextWidget(gui,0.86,0.98,1,1)
            GuiImage(gui,5770,c0,y,pixel,0.85*(1-barSweepWave*0.5),c1-c0,height)
        end
    end
    GuiColorSetForNextWidget(gui,barBreakAlert and 1 or 0.82,barBreakAlert and 0.42 or 0.9,barBreakAlert and 0.38 or 1,1)
    GuiText(gui,math.max(2,right-labelW),math.max(0,y-labelH-3),label)
    GuiZSet(gui,-80)
    return right-shield.cells*cellWidth-3
end

-- Notifications are independent of the equipment window and survive closing it.
local notices={}
function NHUI.notify(message,isError)
    if not message or message=="" then return end
    local frame=GameGetFrameNum()
    local last=notices[#notices]
    if last and last.text==message then last.frame,last.error=frame,isError; return end
    notices[#notices+1]={text=message,frame=frame,error=isError}
    if #notices>3 then table.remove(notices,1) end
end
local function draw_notices(sw,sh,extraLift)
    local now=GameGetFrameNum()
    for i=#notices,1,-1 do
        local age=now-notices[i].frame
        if age<0 or age>=300 then table.remove(notices,i) end
    end
    GuiZSet(gui,-9020)
    local lift=extraLift or 0
    for i,n in ipairs(notices) do
        local alpha=math.min(1,(300-(now-n.frame))/60)
        local text=fit(n.text,math.max(40,sw-30),0.8)
        local w=GuiGetTextDimensions(gui,text,0.8)
        local x,y=math.floor((sw-w)/2),sh-43-lift-(#notices-i)*15
        GuiColorSetForNextWidget(gui,0.08,0.10,0.12,1)
        GuiImage(gui,5800+i,x-5,y-2,"data/ui_gfx/1px_white.png",alpha*0.86,w+10,13)
        local color=n.error and {1,0.55,0.45} or {0.76,0.96,0.83}
        GuiColorSetForNextWidget(gui,color[1],color[2],color[3],alpha)
        GuiText(gui,x,y,text,0.8)
        GuiTooltip(gui,n.text,"")
    end
    GuiZSet(gui,-80)
end
local function draw_fission(f,sw,tr,shieldLabelRight)
    local line,r,g,b
    if f.mode=="immune" then
        line=tr("裂解区 · 三级护盾阻隔","Fission zone · Shield immune")
        r,g,b=0.45,0.96,0.78
    elseif f.mode=="drain" then
        line=tr("裂解区 · 二级护盾过滤(耗盾)","Fission zone · Shield draining")
        r,g,b=0.98,0.82,0.36
    elseif f.mode=="exposed" then
        line=tr(("[!] 裂解污染侵蚀 %d%%"):format(math.floor((f.exposure or 0)+0.5)),
            ("Fission exposure %d%%"):format(math.floor((f.exposure or 0)+0.5)))
        local pulse=GameGetFrameNum()%20<10
        r,g,b=pulse and 0.45 or 1.0,pulse and 1.0 or 0.36,pulse and 0.55 or 0.32
    else
        line=tr(("裂解残留 %d%%"):format(math.floor((f.exposure or 0)+0.5)),
            ("Fission residue %d%%"):format(math.floor((f.exposure or 0)+0.5)))
        r,g,b=0.52,0.88,0.72
    end
    local right=shieldLabelRight or sw+(tonumber(MagicNumbersGetValue("UI_BARS2_OFFSET_X")) or -40)-44
    local y=(tonumber(MagicNumbersGetValue("UI_BARS_POS_Y")) or 20)+34
    local scale=math.min(0.8,math.max(0.4,(right-5)/math.max(1,GuiGetTextDimensions(gui,line))))
    local w=GuiGetTextDimensions(gui,line,scale)
    GuiZSet(gui,-9010)
    GuiColorSetForNextWidget(gui,r,g,b,1)
    GuiText(gui,right-w,y,line,scale)
    GuiZSet(gui,-80)
end
local function draw_crate_compass(crates,sw,tr,shieldLabelRight,hasFission)
    local nearest=crates[1]
    if not nearest then return end
    local dirs={
        {zh="右侧",en="E"},{zh="右下",en="SE"},{zh="下方",en="S"},{zh="左下",en="SW"},
        {zh="左侧",en="W"},{zh="左上",en="NW"},{zh="上方",en="N"},{zh="右上",en="NE"},
    }
    local oct=math.floor((math.atan2(nearest.dy,nearest.dx)/(math.pi/4))+0.5)%8+1
    local dir=dirs[oct]
    local extra=#crates>1 and (" (+"..(#crates-1)..")") or ""
    local line=tr("遗落战备箱 · ","Loadout crate · ")..tr(dir.zh,dir.en).." "..compact(nearest.dist).."px"..extra
    local right=shieldLabelRight or sw+(tonumber(MagicNumbersGetValue("UI_BARS2_OFFSET_X")) or -40)-44
    local y=(tonumber(MagicNumbersGetValue("UI_BARS_POS_Y")) or 20)+(hasFission and 44 or 34)
    local scale=math.min(0.8,math.max(0.4,(right-5)/math.max(1,GuiGetTextDimensions(gui,line))))
    local w=GuiGetTextDimensions(gui,line,scale)
    GuiZSet(gui,-9010)
    tint(gold)
    GuiText(gui,right-w,y,line,scale)
    GuiZSet(gui,-80)
end
local draw_fire_support=dofile("mods/noita_hideout/files/fire_support_hud.lua")
local drawReticleAmmo=dofile("mods/noita_hideout/files/reticle_ammo.lua")
local mimicLabels={ready={"可拟态","Mimic ready"},unsupported={"未收录形态","Unsupported form"},boss={"首领不可拟态","Boss: cannot mimic"},friendly={"非敌对目标","Not hostile"},
    unstable={"形态不稳定 · 已禁用","Unstable form: disabled"},
    ammo={"弹药不足","Low ammo"},reload={"装填中","Reloading"},
    cooldown={"冷却中","Cooling down"},immune={"自身变形免疫","Polymorph immunity"}}
local function drawMimicTarget(target,sw,sh,tr)
    local cx,cy,cw,ch=GameGetCameraBounds()
    if cw<=0 or ch<=0 then return end
    local x,y=(target.x-cx)*sw/cw,(target.y-cy)*sh/ch
    if x<0 or x>sw or y<0 or y>sh then return end
    local label=tr(unpack(mimicLabels[target.status]))
    if target.substitute then
        local key="$animal_"..target.substitute
        local name=GameTextGetTranslatedOrNot(key)
        label=label..tr(" · 替代："," · Proxy: ")..(name and name~="" and name~=key and name or target.substitute)
    end
    local width,height=GuiGetTextDimensions(gui,label,0.85)
    if target.status=="ready" then tint(green) elseif target.form then tint(gold) else GuiColorSetForNextWidget(gui,1,0.55,0.5,1) end
    GuiText(gui,math.max(0,math.min(sw-width,x-width/2)),math.max(0,math.min(sh-height,y-height-7)),label,0.85)
end
local function draw_deployment(p,sw,sh)
    local d=turrets[p.kind]
    local icon=p.icon or (d and d.icon)
    if not icon then return end
    local cx,cy,cw,ch=GameGetCameraBounds()
    if cw<=0 or ch<=0 then return end
    local sx,sy=sw/cw,sh/ch
    local x,y=(p.x-cx)*sx,(p.y-cy)*sy
    if x<0 or x>sw or y<0 or y>sh then return end
    local color=p.valid and {0.25,1,0.4} or {1,0.25,0.25}
    local function rect(id,rx,ry,w,h,alpha)
        GuiColorSetForNextWidget(gui,color[1],color[2],color[3],1)
        GuiImage(gui,id,rx,ry,"data/ui_gfx/1px_white.png",alpha,w,h)
    end
    GuiZSet(gui,-70)
    local left,top,w,h=x-(p.offsetX or 10)*sx,y-(p.offsetY or 16)*sy,(p.width or 20)*sx,(p.height or 20)*sy
    rect(5830,left,top,w,h,0.16)
    rect(5831,left,top,w,sy,0.85)
    rect(5832,left,top,sx,h,0.85)
    rect(5833,left+w-sx,top,sx,h,0.85)
    rect(5834,left,top+h-sy,w,sy,0.85)
    local iw,ih=GuiGetImageDimensions(gui,icon)
    GuiColorSetForNextWidget(gui,color[1],color[2],color[3],1)
    if p.icon then
        local iconX=x-(p.iconOffsetX or p.offsetX or 10)*sx
        local iconY=y-(p.iconOffsetY or p.offsetY or 16)*sy
        GuiImage(gui,5835,iconX,iconY,icon,0.65,(p.iconWidth or p.width or 20)*sx/iw,(p.iconHeight or p.height or 20)*sy/ih)
    else
        GuiImage(gui,5835,x-8*sx,y-12*sy,icon,0.65,16*sx/iw,16*sy/ih)
    end
    GuiZSet(gui,-80)
end

local function drawModeWheel(a,sw,sh,tr)
    local positions={{0,-28},{66,0},{0,28},{-66,0}}
    GuiZSetForNextWidget(gui,-80)
    GuiImageNinePiece(gui,7810,sw/2-114,sh/2-37,228,77,0.94)
    for index,entry in ipairs(a.modes) do
        local label=tr(entry.zh,entry.en)
        if not a.powered then label=label.." · "..(entry.costs and table.concat(entry.costs,"/") or entry.cost) end
        if entry.interval then label=label..tr("/秒","/s") end
        if index==a.hover then label="> "..label.." <" end
        GuiZSetForNextWidget(gui,-81)
        tint(index==a.hover and gold or index==a.index and green or white)
        GuiText(gui,sw/2+positions[index][1]-GuiGetTextDimensions(gui,label)/2,sh/2+positions[index][2]-3,label)
    end
    local center=tr("松开确认","Release")
    GuiZSetForNextWidget(gui,-81)
    tint(muted)
    GuiText(gui,(sw-GuiGetTextDimensions(gui,center))/2,sh/2-3,center)
end

local function drawKatana(k,a,sw,tr)
    local d=NHKatanas.types[k.kind]
    local mode=a and a.modes[a.index]
    local title,details
    if mode then
        title=("%s  %d/%d  ·  %s %d"):format(tr(mode.zh,mode.en),a.rounds,a.max,tr("备弹","Reserve"),a.reserve)
        details=mode.interval and tr("%d 点/秒","%d ammo/s"):format(mode.cost) or tr("%d 点/次","%d ammo/use"):format(mode.cost)
    elseif d.durability then
        title=tr("时停冲刺","Stasis dash")..tr("  ·  耐久 %d/%d","  ·  Durability %d/%d"):format(k.remaining or 0,d.durability)
    else title=tr(d.zh,d.en) end
    local parts={}
    if k.preparing and k.charge and k.charge*(k.chargeFrames or NHKatanas.zandatsu.chargeFrames)>=6 then
        parts[1]=d.durability and tr("1 耐久","1 durability") or tr("半格护盾","Half a shield cell")
    elseif details then parts[1]=details end
    if a and a.loading then parts[#parts+1]=tr("装填 %.1f 秒","Reload %.1fs"):format(a.loading/60) end
    if k.plunder then parts[#parts+1]=tr("斩夺 %.1f 秒","Blade Mode %.1fs"):format(k.plunder/60)
    elseif k.stasis then parts[#parts+1]=tr("静滞 %.1f 秒","Stasis %.1fs"):format(k.stasis/60)
    elseif k.flurry then parts[#parts+1]=tr("乱舞中","Flurry active")
    elseif k.charge and k.charge*(k.chargeFrames or d.chargeFrames)>=6 then
        local label=k.preparing and tr("斩夺","Blade Mode") or tr("蓄力","Charge")
        parts[#parts+1]=("%s %d%%"):format(label,math.floor(k.charge*100))
    end
    if k.aura then parts[#parts+1]=tr("剑气 %d 秒","Aura %ds"):format(math.ceil(k.aura/60)) end
    if k.slaying then
        parts[#parts+1]=k.plunder and tr("斩龙","Dragon Slayer") or tr("斩龙 %d 秒","Dragon Slayer %ds"):format(math.ceil(k.slaying/60))
    end
    tint(white)
    GuiText(gui,sw-10-GuiGetTextDimensions(gui,title),62,title)
    if #parts>0 then
        local line=table.concat(parts,"  ·  ")
        tint(k.plunder and green or gold)
        GuiText(gui,sw-10-GuiGetTextDimensions(gui,line),73,line)
    end
end

function NHUI.draw(model, dispatch)
    last_inventory_layout=nil
    local at_home=model.open and model.near and model.mode=="case"
    if at_home and model.travel and model.travel.groups then
        if not travelSession then
            travelSession={folded=workshop_folded,stashFolded=folded,expanded={[0]=true},frame=GameGetFrameNum()}
            workshop_folded,folded=true,true
        end
        if travelSession.groups~=model.travel.groups then
            travelSession.groups,travelSession.entries=model.travel.groups,nil
        end
    elseif travelSession then
        workshop_folded,folded,travelSession=travelSession.folded,travelSession.stashFolded,nil
    end
    if at_home and not homeWasOpen then open_shop() end
    homeWasOpen=at_home
    if not model.open then drag,last_case_frame,salvage_target=nil,nil,nil end
    if not gui then
        dofile_once("data/scripts/lib/utilities.lua")
        gui = GuiCreate()
    end
    GuiStartFrame(gui)
    GuiZSet(gui, -80)

    local sw, sh = GuiGetScreenDimensions(gui)
    scrollMenu.begin()
    if model.terminals and #model.terminals>0 then
        local cx,cy,cw,ch=GameGetCameraBounds()
        if cw>0 and ch>0 then
            for _,v in ipairs(model.terminals) do
                local x,y=(v.x-cx)*sw/cw,(v.y-cy)*sh/ch
                if x>=0 and x<=sw and y>=0 and y<=sh then
                    GuiColorSetForNextWidget(gui,1,v.warning and 0.2 or 1,v.warning and 0.2 or 1,v.alpha)
                    GuiText(gui,x-GuiGetTextDimensions(gui,v.text,0.75)/2,y,v.text,0.75)
                end
            end
        end
    end
    local function tr(zh, en) return model.lang == "zh" and zh or en end
    if model.turretStatus then worldBars.drawTurret(gui,model.turretStatus,sw,sh,tr) end
    if model.mimicFrames then
        local seconds=math.ceil(model.mimicFrames/60)
        local caption=tr("拟态剩余 %d 秒","Mimic: %ds"):format(seconds)
        tint(seconds<=5 and gold or green)
        GuiText(gui,sw-10-GuiGetTextDimensions(gui,caption),62,caption)
        return
    end
    if model.fireSupport then draw_fire_support(gui,model.fireSupport,sw,sh,tr) end
    if model.reticlePlayer then
        if model.tactical and model.tactical.active then
            tacticalHud.drawReticle(gui,model.reticlePlayer,model.tactical,model.ammo,model.katana,model.fireSupport,sw,sh,tr,model.combatFeedback)
        else
            drawReticleAmmo(gui,model.reticlePlayer,model.ammo,model.fireSupport,sw,sh,model.tactical)
        end
    end
    if model.travel and not model.travel.rows and not model.open then drawTravel(gui,model.travel,sw,sh,tr) end
    local tacticalBarActive = not model.open and model.tactical and model.tactical.active and model.tactical.slots ~= nil
    if model.katana and not model.open then
        if not tacticalBarActive then drawKatana(model.katana,model.ammo,sw,tr) end
        if model.ammo and model.ammo.menu then drawModeWheel(model.ammo,sw,sh,tr) end
    end
    if model.ammo and not model.ammo.katana then
        local a=model.ammo
        if a.modes and a.modes[a.index] then
            if a.mimicTarget then drawMimicTarget(a.mimicTarget,sw,sh,tr) end
            if a.menu then drawModeWheel(a,sw,sh,tr) end
        end
        if not tacticalBarActive then
            if a.primary then
                local p=a.primary
                local gunLabel=NHPrimaryWeapons and NHPrimaryWeapons.displayName(p.kind,p.build,model.lang) or tostring(a.kind or "")
                local status=p.stabilizerDry and tr("制退燃料耗尽","Stabilizer dry")
                    or p.stabilizer and tr("主动制退","Stabilizer")
                    or p.overclock and tr("过载爆发","Overclock")
                    or a.powered and tr("堆芯供弹","Reactor feed")
                    or p.hover and tr("ADS 悬停","ADS Hover")
                    or ((p.adsChargeRatio or 0)>=0.999) and tr("稳瞄蓄满","Charged")
                    or p.sustained and tr("压制锁定","Braced")
                    or p.ads and tr("ADS 瞄准","ADS")
                    or string.format(tr("1:%g 换算","1:%g ratio"),p.ammoRatio or 1)
                local line=("%s  %d/%d  %s"):format(gunLabel,a.rounds or 0,a.max or 0,status)
                tint(p.stabilizerDry and warning or p.overclock and gold or p.stabilizer and green or white)
                GuiText(gui,sw-10-GuiGetTextDimensions(gui,line),62,line)
                local hint
                if a.loading then
                    hint=tr("装填 %.1fs","Reload %.1fs"):format(a.loading/60)
                elseif not p.slotC then
                    hint=tr("[右键] 瞄准/悬停","[RMB] ADS/Hover")
                elseif p.slotC=="tactical_overclock" then
                    hint=tr("[按住右键] 过载射速","[Hold RMB] Overclock")
                elseif p.slotC=="tactical_stabilizer" then
                    hint=tr("[按住右键] 耗油稳枪","[Hold RMB] Stabilizer")
                else
                    local modC=NHPrimaryWeapons and NHPrimaryWeapons.modules.slotC[p.slotC]
                    local modLabel=modC and tr(modC.tagZh,modC.tagEn) or tr("下挂","UB")
                    if (p.tacticalCd or 0)>0 then
                        hint=tr("[%s] 冷却 %.1fs","[%s] CD %.1fs"):format(modLabel,p.tacticalCd/60)
                    else
                        hint=tr("[右键] %s就绪","[RMB] %s Ready"):format(modLabel)
                    end
                end
                if not a.loading and not a.powered then hint=hint..tr("   [R] 换弹","   [R] Reload") end
                hint=hint..tr("  备弹 ","  Reserve ")..(a.reserve or 0)
                tint(gold)
                GuiText(gui,sw-10-GuiGetTextDimensions(gui,hint),72,hint)
            elseif a.modes and a.modes[a.index] then
                local mode=a.modes[a.index]
                local status
                if a.powered then
                    status=tr("堆芯供弹","Reactor feed")
                elseif mode.costs then
                    local level=a.charge or 0
                    status=tr("蓄力 %d/%d · %d 点","Draw %d/%d · %d ammo"):format(level,#mode.costs-1,mode.costs[level+1])
                    if mode.spells then status=tr(unpack(mode.spells[level+1])).." · "..status end
                elseif mode.cost==0 then
                    status=a.charge and tr("蓄力 %d/3","Charge %d/3"):format(a.charge) or tr("无需弹药","No ammo needed")
                else status=tr("可射 %d 次","%d shots"):format(math.floor(a.rounds/mode.cost)) end
                local line=("%s  %d/%d  ·  %s"):format(tr(mode.zh,mode.en),a.rounds,a.max,status)
                tint(white)
                GuiText(gui,sw-10-GuiGetTextDimensions(gui,line),62,line)
                local hint=("[%s] %s"):format(a.keyName,tr("模式","Mode"))
                if a.loading then hint=tr("装填 %.1fs","Reload %.1fs"):format(a.loading/60)
                elseif not a.powered then hint=hint..tr("   [R] 换弹","   [R] Reload") end
                hint=hint..tr("  备弹 ","  Reserve ")..a.reserve
                tint(gold)
                GuiText(gui,sw-10-GuiGetTextDimensions(gui,hint),72,hint)
            end
        end
    end
    if model.shieldFeedback and NHShieldFeedback and NHShieldFeedback.drawOverlay then
        NHShieldFeedback.drawOverlay(gui,model.shieldFeedback,sw,sh)
    end
    if model.consumablePulse and NHConsumableFx and NHConsumableFx.drawOverlay then
        NHConsumableFx.drawOverlay(gui,model.consumablePulse,sw,sh)
    end
    if model.perceptionCompass and NHConsumableFx and NHConsumableFx.drawPerception then
        NHConsumableFx.drawPerception(gui,model.perceptionCompass,sw,sh,tr)
    end
    local shieldLabelRight=model.shield and draw_shield(model.shield,sw,model.shieldFeedback)
    local rightBottomInset=NHUI._drawExtractionStrip(model,sw,sh,tr)
    if model.fission then draw_fission(model.fission,sw,tr,shieldLabelRight) end
    if model.crateCompass and not model.open then draw_crate_compass(model.crateCompass,sw,tr,shieldLabelRight,model.fission~=nil) end
    if model.deployment and not model.open then draw_deployment(model.deployment,sw,sh) end
    if model.mechHud and model.mechHud.piloting and NHMechHud and NHMechHud.draw then
        NHMechHud.draw(gui,model.mechHud,sw,sh,tr)
    elseif tacticalBarActive then
        tacticalHud.drawWeaponBar(gui,model.tactical,model.ammo,model.katana,sw,sh,tr,model.stormInset)
    end
    if model.mechHud and not model.mechHud.piloting and NHMechHud and NHMechHud.draw then
        NHMechHud.draw(gui,model.mechHud,sw,sh,tr)
    end
    if model.quickWheel and NHQuickWheel and NHQuickWheel.draw then
        NHQuickWheel.draw(gui,model.quickWheel,sw,sh,tr)
    end
    if model.combatFeedback then
        tacticalHud.drawCombatFeedback(gui,model.reticlePlayer,model.combatFeedback,sw,sh,tr,rightBottomInset,tacticalBarActive,model.open)
    end
    draw_notices(sw,sh,0)
    if model.ewDeposit then
        local pending=model.ewDeposit
        local label=pending.canCancel and tr("正在入库","Deposit pending")
            or pending.phase=="return" and tr("请腾出一个栏位取回物品","Free a slot to retrieve the item")
            or pending.phase=="cancel" and tr("正在撤销入库","Cancelling deposit")
            or tr("正在核对入库记录","Checking deposit")
        local cancel=model.open and pending.canCancel and tr("取消入库","Cancel deposit")
        local width=GuiGetTextDimensions(gui,label)
        local cancelWidth=cancel and GuiGetTextDimensions(gui,cancel)+12 or 0
        local x,y=math.floor((sw-width-cancelWidth)/2),sh-27
        GuiZSetForNextWidget(gui,-9021)
        GuiImageNinePiece(gui,5810,x-4,y-2,width+cancelWidth+8,14,0.95)
        GuiZSetForNextWidget(gui,-9022)
        tint(gold)
        GuiText(gui,x,y,label)
        if cancel then
            GuiZSetForNextWidget(gui,-9022)
            if GuiButton(gui,5811,x+width+6,y,cancel) then dispatch("cancel_deposit",pending.tx) end
        end
    end
    if not model.open then
        if model.surgery then
            local w=88
            local x,y=math.floor((sw-w)/2),sh-25
            GuiZSetForNextWidget(gui,-79)
            GuiImageNinePiece(gui,1,x,y,w,19,0.96)
            draw_surgery(model.surgery,tr,x+5,y+1,w-10,1)
            return
        end
        if not model.near and not model.remote_linked and not model.nearCrate and not model.nearLoot then return end
        local caption = model.nearCrate and tr("遗落战备箱 · 打开物品栏取回","Lost loadout crate · Open inventory to recover")
            or model.nearLoot and ((model.nearLoot.name or tr("容器","Container"))
                ..((model.nearLoot.nearbyCount or 1)>1 and (" (+"..tostring(model.nearLoot.nearbyCount-1)..")") or "")
                ..tr(" · 按 Tab 搜索"," - Press Tab to search"))
            or model.travel and model.travel.rows and tr("旅行终端 · 打开物品栏","Travel terminal · Open inventory")
            or model.landmarkName and tr(unpack(model.landmarkName))..tr(" · 打开物品栏"," · Open inventory")
            or model.remote_linked and tr("小型终端 · 打开物品栏","Small terminal · Open inventory")
            or model.at_station and tr("圣山存取点 · 打开物品栏","Hideout access · Open inventory")
            or tr("打开物品栏：仓库和工坊", "Open inventory for stash and workshop")
        local text_w = GuiGetTextDimensions(gui, caption)
        local x = math.floor((sw - text_w) / 2)
        local y = sh - 20
        GuiZSetForNextWidget(gui, -79)
        GuiImageNinePiece(gui, 1, x - 5, y - 2, text_w + 10, 15, 0.96)
        tint(gold)
        GuiText(gui, x, y, caption)
        return
    end

    local pw,ph=154,54
    local qw,qh=GuiGetImageDimensions(gui,tile)
    local popupHeight=0
    if model.popup then
        local capacity=model.walletId and model.walletCapacity or model.pouchCapacity
        popupHeight=61+math.floor((capacity-1)/4)*qh
    end
    local collapsed=model.mode=="case" and secure_folded
    if model.mode=="case" and model.gear then
        local rows=math.min(case_rows,math.max(1,math.ceil(model.capacity/case_columns)))
        local bpCap=model.backpackCapacity or 0
        local bpRows=bpCap>0 and math.min(4,math.ceil(bpCap/case_columns)) or 0
        local bpBoxH=bpRows>0 and (bpRows*qh+4) or 16
        local matBoxH=26
        local contentW=math.max(case_columns*qw+9,61+4+3*qw+4)
        pw=10+1+4+contentW+2+8
        local hdrH=model.surgery and 15 or 12
        -- Header(12) + Backpack + 3 + Materials(26) + 3 + Safe + 3 + Weapons&Gear(2*qh+7) + 4
        ph=hdrH+bpBoxH+3+matBoxH+3+(rows*qh+4)+3+(2*qh+7)+4
    elseif model.mode=="case" then
        local rows=math.min(case_rows,math.max(1,math.ceil(model.capacity/case_columns)))
        local cols=math.min(case_columns,math.max(4,model.capacity))
        local hdrH=model.surgery and 15 or 12
        pw=10+1+4+(cols*qw+6)+2+8
        ph=math.max(44,hdrH+(rows*qh+4)+4)
    end
    if collapsed then ph=20 end
    local stormInset=(model.stormInset and model.stormInset>0) and (model.stormInset+4) or 5
    local bottomY=sh-stormInset
    local usableH=math.max(80,bottomY-6)
    local secureHeight=ph
    if model.mode=="container" then
        pw=math.max(120,16+4*qw)
        ph=math.max(72,popupHeight)
        secureHeight=ph
    elseif not collapsed then
        secureHeight=secureHeight+NHPerks.panelSpace(model,qh)
    end
    local s=math.min(1,(sw-10)/(at_home and (pw+172) or pw),usableH/math.max(at_home and 160 or 0,secureHeight))
    if s<=0 then return end
    local layout
    if at_home then
        local content_height=qh+30+material_rows*11
        local function measure_home(scale)
            local panels=home_layout(sw,scale,qw,pw,bottomY)
            panels.tabs,panels.gridY=stash_tabs(panels.stash,scale,tr)
            panels.workTabs,panels.navEnd=position_work_tabs(work_tabs,18,panels.bench,scale,tr,model.debug)
            panels.contentHeight=content_height
            panels.panelHeight=math.max(panels.gridY,panels.navEnd)+content_height+18
            local _,recipesEnd=position_work_tabs(recipe_tabs,panels.navEnd,panels.bench,scale,tr)
            local _,alchemyEnd=position_work_tabs(alchemy_tabs,recipesEnd,panels.bench,scale,tr)
            local _,shopEnd=position_work_tabs(shop_tabs,panels.navEnd+bankRowHeight,panels.bench,scale,tr)
            local alchemyHeight=math.min(alchemyEnd+15+42,usableH/scale)
            panels.panelHeight=math.max(178,panels.panelHeight,alchemyHeight,recipesEnd+70,shopEnd+55)
            return panels
        end
        layout=measure_home(s)
        local fit_scale=usableH/(layout.panelHeight+24)
        if fit_scale<s then
            s=fit_scale
            layout=measure_home(s)
        end
    end
    if collapsed then pw=math.min(pw,96) end
    -- Always anchor Tactical Loadout panel to the far-right above the Storm Bar (zero left-side wand editing overlap!).
    local ox=sw-5-pw*s
    local oy=bottomY-ph*s
    dmz.panel(gui,10,ox,oy,pw*s,ph*s,0.78,dmz.colors.accentGold,-79)

    local function label(x, y, value, w, color)
        local txt, truncated = fit(value, w * s, s)
        tint(color or white)
        GuiText(gui, ox + x * s, oy + y * s, txt, s)
        if truncated then GuiTooltip(gui, tostring(value), "") end
    end
    if model.mode=="case" then
        local caption=(collapsed and "[+] " or "[-] ")..tr("战术配装","Loadout")
        if model.surgery and not collapsed then caption="[-]" end
        local hdrScale=collapsed and s or (0.85*s)
        if GuiButton(gui,39,ox+5*s,oy+(collapsed and 3 or 1)*s,caption,hdrScale) and not drag then
            secure_folded=not secure_folded
        end
        if model.surgery and not collapsed then
            local width=pw-30
            draw_surgery(model.surgery,tr,ox+22*s,oy+2*s,width*s,0.85*s)
        end
    end
    draw_case(model,ox,oy,s,sw,sh,tr,label,dispatch,layout,pw,ph,popupHeight,collapsed,bottomY)
end
