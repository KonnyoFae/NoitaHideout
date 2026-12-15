-- Verifies 0.55.0 DMZ translucent right-half layout, exact 4-layer Tactical Loadout ordering,
-- Delta Force / Tarkov click-drag engine (native hover drift elimination, strict direct priority,
-- 8px outer-rim compatible snap, 3-color live target highlights, RMB cancel), atomic Swap
-- (swap_stored & swap_cell), and Storm HUD + active card/companion details coexistence on Tab.

local width, height = 640, 360
local frame = 1
local pointer = {x = 0, y = 0}
local camDriftX, camDriftY = 0, 0
local nativeHoverId = nil
local lastImageRect = nil

local drawn, panels, images, imageColors, texts, buttons = {}, {}, {}, {}, {}, {}

function GameGetFrameNum() return frame end
function InputIsMouseButtonDown(which) return which == 1 and pointer.down == true end
function InputIsMouseButtonJustDown(which)
    if which == 1 then return pointer.pressed == true end
    if which == 2 then return pointer.right == true end
    return which == pointer.wheel
end
function InputIsMouseButtonJustUp(which) return which == 1 and pointer.released == true end
function GameGetCameraBounds() return camDriftX, camDriftY, width, height end
function DEBUG_GetMouseWorld() return pointer.x, pointer.y end
function GuiCreate() return {} end
function GuiStartFrame()
    drawn, panels, images, imageColors, texts, buttons = {}, {}, {}, {}, {}, {}
    lastImageRect = nil
end
function GuiGetScreenDimensions() return width, height end
function GuiZSet() end
function GuiZSetForNextWidget() end
function dofile_once(path)
    if path == "data/scripts/lib/utilities.lua" then
        GUI_OPTION = {AlwaysClickable = 3, NoPositionTween = 6, Layout_NoLayouting = 15}
    end
end
function GuiOptionsAddForNextWidget() end
function GuiOptionsAdd() end
function GuiOptionsRemove() end
function GuiAnimateBegin() end
function GuiAnimateAlphaFadeIn() end
function GuiAnimateEnd() end
function GuiIdPushString() end
function GuiIdPop() end
function GuiBeginScrollContainer() end
function GuiEndScrollContainer() end

local nextColor
function GuiColorSetForNextWidget(_, r, g, b, a) nextColor = {r, g, b, a} end
function GuiImageNinePiece(_, id, x, y, w, h, alpha, sprite)
    panels[id] = {x = x, y = y, w = w, h = h, alpha = alpha, sprite = sprite}
    if sprite then drawn[sprite] = true end
end
function GuiImage(_, id, x, y, sprite, alpha, scale, scaleY, _, _, anim)
    local w = sprite == "data/ui_gfx/1px_white.png" and (scale or 1) or (sprite == "mods/noita_hideout/files/ui_dmz_weapon_bay.png" and 61 * (scale or 1) or 20 * (scale or 1))
    local h = sprite == "data/ui_gfx/1px_white.png" and (scaleY or scale or 1) or (sprite == "mods/noita_hideout/files/ui_dmz_weapon_bay.png" and 13 * (scaleY or scale or 1) or 20 * (scaleY or scale or 1))
    images[id] = {x = x, y = y, w = w, h = h, sprite = sprite, alpha = alpha, scale = scale, color = nextColor, anim = anim}
    imageColors[id] = nextColor
    nextColor = nil
    drawn[sprite] = true
    if anim then drawn["anim:" .. tostring(anim)] = true end
    lastImageRect = {id = id, x = x, y = y, w = w, h = h}
end
function GuiGetPreviousWidgetInfo()
    if not lastImageRect then return false, false, false, 0, 0, 0, 0 end
    local r = lastImageRect
    local hov
    if nativeHoverId ~= nil then
        hov = (r.id == nativeHoverId)
    else
        hov = pointer.x >= r.x and pointer.x < r.x + r.w and pointer.y >= r.y and pointer.y < r.y + r.h
    end
    return false, false, hov, r.x, r.y, r.w, r.h
end
function GuiTooltip() end
function GuiGetImageDimensions(_, sprite)
    if sprite == "mods/noita_hideout/files/ui_dmz_weapon_bay.png" then return 61, 13 end
    return 20, 20
end
function MagicNumbersGetValue(k)
    local t = {UI_BARS_POS_X = 20, UI_BARS_POS_Y = 20, UI_FULL_INVENTORY_OFFSET_X = 170, UI_BARS2_OFFSET_X = -40, UI_BARS_SCALE = 1, GUI_HP_MULTIPLIER = 25}
    return tostring(t[k] or 20)
end
function GuiGetTextDimensions(_, value, scale)
    local w = 0
    for letter in tostring(value or ""):gmatch("[^\128-\191][\128-\191]*") do
        w = w + (#letter > 1 and 8 or 4)
    end
    return w * (scale or 1), 9 * (scale or 1)
end
function GuiText(_, x, y, value, scale)
    drawn[value] = true
    texts[value] = {x = x, y = y, scale = scale or 1, color = nextColor}
    nextColor = nil
end
local clickId
function GuiButton(_, id, x, y, value, scale)
    buttons[id] = {x = x, y = y, name = value, scale = scale or 1, color = nextColor}
    nextColor = nil
    drawn[value] = true
    return id == clickId
end

dofile("mods/noita_hideout/files/store.lua")
dofile("mods/noita_hideout/files/potion.lua")
function CellFactory_GetType() return -1 end
dofile("mods/noita_hideout/files/transfers.lua")
dofile("mods/noita_hideout/files/perks.lua")
NHInventoryUse = dofile("mods/noita_hideout/files/inventory_use.lua")
dofile("mods/noita_hideout/files/native_items.lua")
dofile("mods/noita_hideout/files/ui.lua")
local dragEngine = dofile("mods/noita_hideout/files/ui_drag.lua")

local function render(model, widget)
    frame = frame + 1
    clickId = widget
    local act, arg
    NHUI.draw(model, function(c, a)
        assert(not act, "multiple dispatches in one frame")
        act, arg = c, a
    end)
    clickId = nil
    return act, arg
end

local function point(model, x, y, ev)
    pointer = {x = x, y = y, down = ev == "press" or ev == "hold", pressed = ev == "press", released = ev == "release", right = ev == "right"}
    return render(model)
end

-- === 1. Exact DMZ Right-Half Geometry & 4-Layer Top->Bottom Ordering ===
do
    local model = {
        open = true, near = true, mode = "case", lang = "zh",
        capacity = 4, backpackCapacity = 12, backpack_loot = {}, revision = 1, maxUses = 3, stormInset = 34,
        secure_loot = {
            [1] = {id = 10, kind = "wand", name = "Starter wand"},
            [2] = {id = 11, kind = "potion", name = "Water flask"},
        },
        gear = {
            charger = {id = 20, kind = "shield_charger", name = "充能器", remaining = 6, count = 1},
            shield  = {id = 21, kind = "shield_fire", name = "火焰护盾", charge = 3 * NHShields.cell},
            rig     = {id = 22, kind = "ammo_rig", name = "弹挂", reserve = 120},
            ammo    = {id = 23, kind = "ammo_pack", name = "弹药盒", remaining = 4, count = 1},
            link    = {id = 24, kind = "data_link", name = "数据链", count = 1},
        },
        native_slots = {
            {key = "native", lane = "wand", col = 0, xslot = 0, yslot = 0, entity = 90, kind = "wand", parent = 2},
            {key = "native", lane = "spell", col = 0, xslot = 0, yslot = 0, entity = 91, kind = "spell", parent = 3},
        },
        warehouse = {
            wand = {[1] = {id = 30, kind = "wand", name = "Stored wand"}},
            supplies = {[1] = {id = 31, kind = "bandage", name = "绷带", count = 3}},
        },
        warehouse_capacity = {wand = 16, spell = 16, containers = 16, supplies = 16, equipment = 16, collection = 16, materials = 16},
        docks = {}, materials = {}, essences = {},
        progression = {expansion = {}, upgrade = {}}, recipes = {}, shopGoods = {},
    }

    for _, size in ipairs({{640, 360}, {427, 240}, {320, 180}}) do
        width, height = size[1], size[2]
        pointer = {x = 0, y = 0}
        render(model)

        local tac = assert(panels[10], "missing DMZ tactical panel")
        local stash = assert(panels[70], "missing DMZ stash console")
        local bench = assert(panels[210], "missing folded hideout bar")

        -- Translucent DMZ glass panels (not opaque 1.0 brown frames)
        assert(tac.sprite == "mods/noita_hideout/files/ui_dmz_panel.png" and tac.alpha < 0.9)
        assert(stash.sprite == "mods/noita_hideout/files/ui_dmz_panel.png" and stash.alpha < 0.9)

        -- Right-half anchoring & Storm Bar clearance
        assert(math.abs(tac.x + tac.w - (width - 5)) < 0.01, "Tactical panel must dock at far right")
        assert(stash.x + stash.w < tac.x, "Hideout console must sit cleanly left of Tactical panel")
        assert(tac.y + tac.h <= height - model.stormInset - 3.9, "Tactical panel must dock above Storm Bar")
        assert(stash.y + stash.h <= height - model.stormInset - 3.9, "Stash console must dock above Storm Bar")
        if width == 640 then
            assert(stash.x >= 285, "At 640x360 entire mod UI must stay clear of left vanilla wand editing (x < 285)")
        end

        -- Compact DMZ Panel (vertical side-rail labels + low-profile 1px frames, Top -> Bottom):
        -- 1) Topmost: Live 6x2 Tactical Backpack grid (1001..1012) inside cyan frame (5140..5145)
        -- 2) Middle:  6-column Secure Case (1013..1016) inside amber frame (5150..5155)
        -- 3) Bottom:  3 stacked 61x13 flat weapon bays (Primary=1023, Multi=1024, Support=1025) on LEFT
        --             + 2x3 live gear grid on RIGHT (5160..5165):
        --             Row 1: Backpack(1017) -- Rig(1018)    -- Ammo(1019)
        --             Row 2: Link(1020)     -- Shield(1021) -- Charger(1022)
        -- (Rig Quick-Slots open as a floating container popup to the LEFT of the Backpack via header [快捷] button or Rig slot!)
        local bpFirst, bpLast = assert(images[1001]), assert(images[1012])
        local safe1 = assert(images[1013])
        local wPrim, wMulti, wSupp = assert(images[1023]), assert(images[1024]), assert(images[1025])
        local gBp, gRig, gAmmo = assert(images[1017]), assert(images[1018]), assert(images[1019])
        local gLink, gShld, gChg = assert(images[1020]), assert(images[1021]), assert(images[1022])

        -- Verify all 12 live backpack slots (6x2) & alignment with Secure Case columns
        for bi = 1, 12 do assert(images[1000 + bi], "Missing live 6x2 backpack slot " .. bi) end
        assert(math.abs(bpFirst.x - safe1.x) < 0.05, "Backpack grid and Secure Case must share identical 6-column alignment")
        assert(bpLast.y + bpLast.h < safe1.y, "1. Live Backpack grid must sit topmost above Secure Case")
        assert(safe1.y + safe1.h < wPrim.y, "2. Secure Case must sit above bottom Weapons + Gear box")
        assert(buttons[40], "Loadout header must render Quick Pockets toggle button (id 40)")

        -- Left 3 stacked flat weapon bays vs Right 2x3 gear grid: exact pixel-matched height (43px == 43px)!
        assert(math.abs(wPrim.x - wMulti.x) < 0.05 and math.abs(wMulti.x - wSupp.x) < 0.05, "3. Weapon bays stack vertically on the left")
        assert(wPrim.y < wMulti.y and wMulti.y < wSupp.y, "3. Weapon bay order top->bottom: Primary, Multi-role, Support")
        assert(wPrim.x + wPrim.w < gBp.x and wPrim.x + wPrim.w < gLink.x, "3. Weapon bays sit cleanly left of 2x3 gear grid")
        assert(math.abs(wPrim.y - gBp.y) < 0.05, "3. Top weapon bay aligns flush with Gear Row 1")
        assert(math.abs((wSupp.y + wSupp.h) - (gLink.y + gLink.h)) < 0.15, "3. Bottom weapon bay aligns flush with Gear Row 2")

        -- Gear 2x3 exact topology: Row 1 [BP-Rig-Ammo], Row 2 [Link-Shield-Charger]
        assert(gBp.y == gRig.y and gRig.y == gAmmo.y, "4. Gear Row 1 horizontal alignment")
        assert(gLink.y == gShld.y and gShld.y == gChg.y and gLink.y > gBp.y, "4. Gear Row 2 horizontal alignment")
        assert(gBp.x < gRig.x and gRig.x < gAmmo.x, "4. Row 1 order: Backpack - Rig - Ammo")
        assert(gLink.x < gShld.x and gShld.x < gChg.x, "4. Row 2 order: DataLink - Shield - Charger")
        assert(math.abs(gBp.x - gLink.x) < 0.05 and math.abs(gRig.x - gShld.x) < 0.05 and math.abs(gAmmo.x - gChg.x) < 0.05)
        assert(images[5141] and images[5151] and images[5161], "Low-profile 1px zone box borders must render")
        assert(images[5175] and images[5176], "Gear row horizontal connectors must render")
        assert(drawn["背"] and drawn["包"] and drawn["安"] and drawn["全"] and drawn["装"] and drawn["备"], "Vertical side-rail labels must render")
        -- Vertical side-rail glyphs must be top-aligned with natural tight spacing (not vertically stretched apart).
        assert(texts["背"].y <= images[5141].y + 4 and (texts["包"].y - texts["背"].y) < 12, "Backpack rail label must be top-aligned and tightly stacked")
        assert(texts["装"].y <= images[5161].y + 4 and (texts["备"].y - texts["装"].y) < 12, "Gear rail label must be top-aligned and tightly stacked")
        assert(bench.y + bench.h < stash.y, "Folded Hideout bar sits cleanly above open Stash")
    end

    -- Hovering live empty Primary weapon bay shows bilingual explanation tooltip; unequipped backpack collapses to slim hint bar
    width, height = 640, 360
    render(model)
    local wPrim = assert(images[1023])
    point(model, wPrim.x + 6, wPrim.y + 6)
    assert(drawn["主武器槽"], "Hovering empty Primary weapon bay must show live description")
    -- Clicking [快捷] header toggle (id 40) dispatches open_container {kind="rig"}, and rendering rigPopup docks cleanly LEFT of Backpack!
    local act, arg = render(model, 40)
    assert(act == "open_container" and arg and arg.kind == "rig", "Header Quick Pockets button must open rig container popup")
    model.popup, model.rigPopup, model.pouchCapacity, model.pouchName = true, true, 4, "弹挂快捷栏"
    model.cells = { [1] = { id = 801, kind = "medkit", name = "小医疗包", remaining = 85, count = 1 } }
    render(model)
    local rigPanel = assert(panels[37], "Rig Quick-Slots popup must render as container popup (id 37)")
    assert(rigPanel.x + rigPanel.w < panels[10].x, "Rig Quick-Slots popup must dock cleanly LEFT of Backpack/Loadout panel")
    assert(math.abs(rigPanel.y - panels[10].y) < 1, "Rig Quick-Slots popup must top-align with Backpack/Loadout panel")
    assert(drawn["弹挂快捷栏"] and drawn["mods/noita_hideout/files/slot_digits.xml"] and drawn["anim:8"] and drawn["anim:5"],
        "Rig Quick-Slots popup must display title and percentage durability")
    model.popup, model.rigPopup, model.cells = false, nil, nil
    model.backpackCapacity = 0
    render(model)
    local bpBorder = assert(images[5141])
    point(model, bpBorder.x + 20, bpBorder.y + 6)
    assert(drawn["战术背包（未装备）"], "Hovering collapsed unequipped backpack bar must show instructions")
end
print("DMZ Compact Layout: live 6x2 backpack, 6-col safe, 3 flat weapon bays + live 2x3 gear (43px==43px) and vertical side rails passed.")

-- === 2. Delta Force / Tarkov Click-Drag Engine (Native Drift, Direct Priority, 8px Snap, 3-Color, RMB Cancel, Swap) ===
do
    width, height = 640, 360
    dragEngine.resetCalibration()

    local model = {
        open = true, near = true, mode = "case", lang = "zh",
        capacity = 4, revision = 1, maxUses = 3, stormInset = 30,
        secure_loot = {
            [1] = {id = 10, kind = "wand", name = "Wand A"},
            [2] = {id = 11, kind = "potion", name = "Flask B"},
        },
        gear = {},
        native_slots = {
            {key = "native", lane = "wand", col = 0, xslot = 0, yslot = 0, entity = 90, kind = "wand", parent = 2},
            {key = "native", lane = "wand", col = 1, xslot = 1, yslot = 0, parent = 2},
            {key = "native", lane = "spell", col = 0, xslot = 0, yslot = 0, entity = 91, kind = "spell", parent = 3},
        },
        warehouse = {
            wand = {[1] = {id = 30, kind = "wand", name = "Stored wand C"}},
        },
        warehouse_capacity = {wand = 8, spell = 8, containers = 8, supplies = 8, equipment = 8, collection = 8, materials = 8},
        docks = {}, materials = {}, essences = {},
        progression = {expansion = {}, upgrade = {}}, recipes = {}, shopGoods = {},
    }
    pointer = {x = 0, y = 0}
    render(model)
    local s1, s2, s3 = images[1001], images[1002], images[1003]
    local gShld = images[1009] -- Row 2 Col 2 shield gear slot (incompatible with wand!)
    local w1 = images[1014]    -- first warehouse wand slot (after 4 safe + 6 gear + 3 live weapon bays)

    -- 2a) Native GuiGetPreviousWidgetInfo zero-drift hover even under heavy GameGetCameraBounds drift!
    camDriftX, camDriftY = 14, -10
    nativeHoverId = 1001
    point(model, s1.x + 10, s1.y + 10, "press")
    nativeHoverId = 1003
    point(model, s3.x + 10, s3.y + 10, "hold")
    -- Highlight 55100 must be Green (place) on exact empty safe slot 3 + translucent ghost 3005!
    local hl = assert(images[55100], "drag must draw live target highlight")
    assert(hl.color[2] > 0.8 and hl.color[1] < 0.5, "Empty compatible slot must highlight emerald green")
    assert(images[3005], "Empty compatible target must render translucent placement ghost")
    local cmd, req = point(model, s3.x + 10, s3.y + 10, "release")
    assert(cmd == "move_warehouse" and req.source == "safe" and req.destination == "safe" and req.from == 1 and req.safeSlot == 3 and req.entity == 10,
        "Dragging wand from Safe[1] to empty Safe[3] must dispatch move_warehouse cleanly even under camera drift")
    -- Reset drift & test clean Swap (Safe[1] Wand <-> Safe[2] Potion = Cyan highlight + swap_stored)
    camDriftX, camDriftY, nativeHoverId = 0, 0, nil
    dragEngine.resetCalibration()
    render(model)

    point(model, s1.x + 8, s1.y + 8, "press")
    point(model, s2.x + 8, s2.y + 8, "hold")
    local swapHl = assert(images[55100])
    assert(swapHl.color[3] > 0.85 and swapHl.color[2] > 0.7 and swapHl.color[1] < 0.5, "Swap target must highlight tactical cyan")
    assert(drawn["松开互换位置"], "Swap hover tooltip must clearly announce swap")
    cmd, req = point(model, s2.x + 8, s2.y + 8, "release")
    assert(cmd == "swap_stored" and req.source == "safe" and req.destination == "safe"
        and req.from == 1 and req.safeSlot == 2 and req.entity == 10 and req.targetEntity == 11)

    -- 2b) Cross-container Swap (Safe[1] Wand <-> Warehouse.wand[1] Stored wand C)
    point(model, s1.x + 8, s1.y + 8, "press")
    cmd, req = point(model, w1.x + 8, w1.y + 8, "release")
    assert(cmd == "swap_stored" and req.source == "safe" and req.destination == "warehouse"
        and req.from == 1 and req.safeSlot == 1 and req.entity == 10 and req.targetEntity == 30)

    -- 2c) Strict direct-hit priority: hovering directly on incompatible Gear Shield slot stays RED and NEVER steals to nearby slot!
    point(model, s1.x + 8, s1.y + 8, "press")
    point(model, gShld.x + 8, gShld.y + 8, "hold")
    local badHl = assert(images[55100])
    assert(badHl.color[1] > 0.9 and badHl.color[2] < 0.4, "Incompatible direct slot must highlight crimson red")
    assert(drawn["槽位不兼容"], "Incompatible hover must announce incompatibility")
    assert(not point(model, gShld.x + 8, gShld.y + 8, "release"), "Direct incompatible slot must never snap to neighbor")

    -- 2d) Forgiving 8px outer-rim snap: drag native wand(90) and release 5px below Safe[3] (empty, not on any slot) -> snaps into Safe[3]!
    point(model, 28, 28, "press")
    point(model, s3.x + 10, s3.y + s3.h + 5, "hold")
    local snapHl = assert(images[55100], "Outer rim within 8px must show live green snap highlight before release")
    assert(math.abs(snapHl.x - (s3.x + 1)) < 0.5 and snapHl.color[2] > 0.8)
    cmd, req = point(model, s3.x + 10, s3.y + s3.h + 5, "release")
    assert(cmd == "place" and req.entity == 90 and req.safeSlot == 3, "5px outer-rim release must gently snap into slot 3")

    -- 2e) Right-click mid-drag cancels cleanly (Tarkov safety escape)
    point(model, s1.x + 8, s1.y + 8, "press")
    point(model, s2.x + 8, s2.y + 8, "hold")
    point(model, s2.x + 8, s2.y + 8, "right")
    assert(not point(model, s2.x + 8, s2.y + 8, "release"), "Right-click must cancel active drag cleanly")

    -- 2f) Dragging over folded Stash bar auto-opens Stash so you can drop straight in
    render(model, 211) -- open Workshop (folds Stash)
    render(model)
    local foldedStash = assert(panels[70])
    assert(foldedStash.h < panels[210].h)
    point(model, 28, 28, "press")
    point(model, foldedStash.x + 10, foldedStash.y + 6, "hold")
    render(model)
    assert(panels[70].h > panels[210].h, "Dragging over folded Stash bar must auto-open Stash")
    point(model, 0, 0, "right")
end
print("Tarkov Drag Engine: native drift calibration, direct-hit priority, 8px rim snap, 3-color highlights, RMB cancel and Swap passed.")

-- === 3. NHDoses.swapCell Atomic Pouch Swap ===
do
    dofile("mods/noita_hideout/files/doses.lua")
    local oldCommit = NHStore.commit
    NHStore.commit = function(changed) changed.revision = (changed.revision or 1) + 1; return true end
    local state = {
        profile = 1, revision = 1, runSerial = 2, closedThrough = 1, nextItemId = 100,
        warehouse = {}, safe = {}, issuedDoses = {},
        pouches = {[55] = {
            id = 55, tier = 1, location = "safe", slot = 1, doses = 3,
            cells = {
                [1] = {subtype = "fire", remaining = 3, count = 2},
                [4] = {subtype = "frost", remaining = 2, count = 1},
            },
        }},
    }
    assert(not NHDoses.swapCell(state, 1, 1, 55), "Cannot swap cell with itself")
    assert(not NHDoses.swapCell(state, 1, 2, 55), "Cannot swap with empty cell (moveCell handles empty)")
    assert(NHDoses.swapCell(state, 1, 4, 55), "Swapping two occupied pouch cells must succeed")
    assert(state.pouches[55].cells[1].subtype == "frost" and state.pouches[55].cells[1].remaining == 2)
    assert(state.pouches[55].cells[4].subtype == "fire" and state.pouches[55].cells[4].count == 2)
    NHStore.commit = oldCommit
end
print("Pouch swapCell: atomic cell swap and guard rails passed.")

-- === 4. Storm Bar & Active Card / Companion / Effect Details Coexistence when Tab Open ===
do
    local globals = {
        noita_hideout_affinity_cat = tostring(NHAffinity.framesPerPoint * 450),
        noita_hideout_affinity_floor_cat = "0",
    }
    function GlobalsGetValue(k, d) return globals[k] or d end
    function EntityGetAllChildren() return {} end
    function EntityGetWithTag() return {} end
    function EntityGetFirstComponentIncludingDisabled(e, ctype, tag)
        if tag == "nh_tarot_sun" then return "sun_var" end
    end
    function ComponentGetValue2(c, field)
        if c == "sun_var" and field == "value_int" then return 60 * 95 end
        if c == "sun_var" and field == "value_float" then return frame end
    end
    function GameTextGetTranslatedOrNot(s) return s end
    function GameTextGet() return "简体中文" end
    local oldActive = NHCompanions.active
    NHCompanions.active = function() return "cat", 1, 60 * 300 end
    NHSalvageBell = {remaining = function() return 0 end}
    NHRewind = {remaining = function() return 0 end}

    local effectsFn = dofile("mods/noita_hideout/files/storm/effects.lua")
    local stormHud = dofile("mods/noita_hideout/files/storm/hud.lua")
    local weather = dofile("mods/noita_hideout/files/storm/weather.lua")
    local locations = {remaining = function() return 0 end, markers = function() return {} end}
    local stations = {
        available = function() return false, false, false, false, false, false end,
        rigProgress = function() return false, 0, 0, 0 end,
        wellProgress = function() return 0, 0, 0 end,
    }

    width, height = 640, 360
    frame = frame + 30
    local rows = effectsFn(1, "zh", frame, locations)
    assert(#rows >= 2, "Should report active companion and timed tarot card")
    assert(rows[1].details and #rows[1].details >= 3, "Active companion must include combat, aura, affinity & gift details")
    assert(rows[2].details and #rows[2].details >= 1, "Timed tarot card must include concrete effect description")

    -- Combat mode (inventoryOpen = false): bottom-right Storm HUD hides cleanly under cursor
    pointer = {x = 600, y = 345}
    local combatBox = stormHud(weather, 1, 600, 1200, stations, nil, rows, false)
    assert(combatBox and combatBox.bottomInset > 0 and not combatBox.yielded)
    assert(not images[10001], "Combat mode hides Storm HUD under cursor")

    -- Tab open in Field: Storm HUD yields to left of Tactical Panel (bottomInset == 0!) and stays visible on hover
    local fieldBox = stormHud(weather, 1, 600, 1200, stations, nil, rows, true, "field")
    assert(fieldBox and fieldBox.yielded and fieldBox.bottomInset == 0, "Field Tab must yield Storm HUD clear of Tactical Panel")
    assert(fieldBox.x + fieldBox.width <= width - 160, "Field Storm HUD must sit completely left of 154px Tactical Panel")
    local catCell = assert(images[10001], "Tab open must keep Storm HUD timer icons visible when hovered")
    local sunCell = assert(images[10002], "Active Sun tarot timer icon must be visible")

    -- Hover directly over the companion timer cell -> shows full DMZ detail card
    pointer = {x = catCell.x + 2, y = catCell.y + 2}
    stormHud(weather, 1, 600, 1200, stations, nil, rows, true, "field")
    assert(images[10001] and images[11001], "Tab open must keep Storm HUD visible and highlight hovered effect cell")
    assert(drawn["猫娘  (05:00)"], "Hovering companion timer must show title + remaining clock")
    assert(drawn["好感度 450 · 救援保金 450"], "Hovering active companion timer must reveal live affinity & rescue gold")
    assert(drawn["黑焰之道，诅咒靠近玩家的敌人"], "Hovering active companion timer must reveal combat effect")

    -- Hover over the second cell (Sun tarot card) -> shows tarot effect note
    pointer = {x = sunCell.x + 2, y = sunCell.y + 2}
    stormHud(weather, 1, 600, 1200, stations, nil, rows, true, "field")
    assert(drawn[NHTarot.types.tarot_sun.noteZh], "Hovering active tarot card timer must reveal concrete card effect")

    -- Tab open at Hideout (home): Storm HUD yields to bottom-left (bottomInset == 0!) clear of both Stash and Tactical Panel
    pointer = {x = 0, y = 0}
    local homeBox = stormHud(weather, 1, 600, 1200, stations, nil, rows, true, "home")
    assert(homeBox and homeBox.yielded and homeBox.bottomInset == 0, "Home Tab must yield Storm HUD to bottom-left")
    assert(homeBox.x <= 10 and homeBox.x + homeBox.width < 290, "Home Storm HUD must stay in bottom-left clear of right-half Hideout UI")

    NHCompanions.active = oldActive
end
print("Storm HUD Tab Yield & Coexistence: field/home relocation, bottomInset=0, hover detail cards passed.")

-- === 5. Shift+Click Quick-Transfer Regression (No Cross-Corner Drift Pollution, DirectSlot Priority, Zero-Width Guard, Fallback) ===
do
    width, height = 640, 360
    dragEngine.resetCalibration()
    camDriftX, camDriftY, nativeHoverId = 0, 0, nil

    local model = {
        open = true, near = true, mode = "case", lang = "zh",
        capacity = 4, revision = 1, maxUses = 3, stormInset = 30,
        secure_loot = {
            [1] = {id = 10, kind = "wand", name = "Wand Safe"},
        },
        gear = {
            weaponMulti = {id = 55, kind = "hf_blade", name = "高频振动刀"},
        },
        native_slots = {
            {key = "native", lane = "wand", col = 0, xslot = 0, yslot = 0, entity = 90, kind = "wand", parent = 2},
            {key = "native", lane = "wand", col = 1, xslot = 1, yslot = 0, parent = 2},
        },
        warehouse = {
            wand = {[1] = {id = 30, kind = "wand", name = "Wand Stash"}},
        },
        warehouse_capacity = {wand = 8, spell = 8, containers = 8, supplies = 8, equipment = 8, collection = 8, materials = 8},
        docks = {}, materials = {}, essences = {},
        progression = {expansion = {}, upgrade = {}}, recipes = {}, shopGoods = {},
    }
    pointer = {x = 0, y = 0}
    render(model)
    local s1 = assert(images[1001])
    local multiBay = assert(images[1012])

    -- 5a) Train heavy bottom-right calibration (+18, +14) by hovering bottom-right Safe[1] repeatedly,
    -- then move cursor to top-left vanilla Wand[0] at (28, 28) -> MUST NOT shift off the wand!
    camDriftX, camDriftY = -18, -14
    nativeHoverId = 1001
    for _ = 1, 8 do
        point(model, s1.x + 10, s1.y + 10)
    end
    camDriftX, camDriftY, nativeHoverId = 0, 0, nil
    pointer = {x = 28, y = 28}
    local qtNative = NHUI.quickTarget()
    assert(qtNative and qtNative.key == "native" and qtNative.entity == 90 and qtNative.kind == "wand",
        "Bottom-right calibration MUST NOT pollute top-left vanilla wand Shift+Click targeting!")

    -- 5b) Hovering mod slot under heavy camera drift via GuiGetPreviousWidgetInfo -> NHUI.quickTarget() honors directSlot!
    camDriftX, camDriftY = 22, -16
    nativeHoverId = 1001
    point(model, s1.x + 10, s1.y + 10)
    local qtMod = NHUI.quickTarget()
    assert(qtMod and qtMod.key == "valuable" and qtMod.entity == 10 and qtMod.kind == "wand",
        "NHUI.quickTarget() must honor engine-verified directSlot even under 22px camera drift!")

    -- 5c) Shift+Click on mod slot when PreUpdate missed (quickHandled falsy) dispatches quick_transfer ONCE on press;
    -- when PreUpdate already handled (quickHandled = true), MUST NOT double-dispatch on press OR on mouse release (even if GuiGetPreviousWidgetInfo reports left_click = true)!
    local prevKeyDown = InputIsKeyDown
    InputIsKeyDown = function(k) return k == 225 end
    local cmd, req = point(model, s1.x + 10, s1.y + 10, "press")
    assert(cmd == "quick_transfer" and req and req.key == "valuable" and req.entity == 10,
        "Mod-slot Shift+Click must dispatch quick_transfer fallback if PreUpdate did not handle it")
    model.quickHandled = true
    cmd = point(model, s1.x + 10, s1.y + 10, "press")
    assert(not cmd, "draw_case must NOT double-dispatch quick_transfer when PreUpdate already handled it")
    model.quickHandled = nil
    -- Simulate mouse release where Noita's GuiGetPreviousWidgetInfo returns left_click = true on mouse-up!
    local prevInfo = GuiGetPreviousWidgetInfo
    GuiGetPreviousWidgetInfo = function()
        local _, r, h, bx, by, bw, bh = prevInfo()
        return h, r, h, bx, by, bw, bh
    end
    cmd = point(model, s1.x + 10, s1.y + 10, "release")
    GuiGetPreviousWidgetInfo = prevInfo
    assert(not cmd, "Mouse release (GuiGetPreviousWidgetInfo left_click=true) MUST NOT trigger a second Shift+Click transfer!")

    -- 5d) Shift+Click on equipped gear bay (weaponMulti) targets gear slot cleanly!
    nativeHoverId = 1012
    point(model, multiBay.x + 10, multiBay.y + 6)
    local qtGear = NHUI.quickTarget()
    assert(qtGear and qtGear.key == "gear" and qtGear.entity == 55 and qtGear.kind == "hf_blade",
        "NHUI.quickTarget() must support equipped gear bays for quick-unequip")
    InputIsKeyDown = prevKeyDown

    -- 5e) Zero-width GuiGetPreviousWidgetInfo (0,0,0,0) must fall back to (rx,ry,rw,rh), NEVER (0,0)!
    local prevProbe = GuiGetPreviousWidgetInfo
    GuiGetPreviousWidgetInfo = function() return false, false, true, 0, 0, 0, 0, 0, 0, 0, 0 end
    local hov, bx, by, bw, bh = dragEngine.probePrevious(1, 500, 260, 20, 20, 510, 270, 510, 270)
    GuiGetPreviousWidgetInfo = prevProbe
    assert(hov and bx == 500 and by == 260 and bw == 20 and bh == 20,
        "Zero-width GuiGetPreviousWidgetInfo must fall back to layout rect (500,260,20,20), not (0,0)")

    camDriftX, camDriftY, nativeHoverId = 0, 0, nil
    dragEngine.resetCalibration()
end
print("Shift+Click Quick-Transfer Regression: zero cross-corner drift, directSlot priority, gear unequip & zero-width guard passed.")
