-- Hideout Mech Hangar Tab UI (Stage 1: Assembly, R&D/Craft, Service & Repair).
-- Strictly single-scrollbar below a pinned header (zero double-scroll, zero top overflow),
-- bilingual ZH/EN with zero missing notosans_zhcn glyphs.

local M = {
    state = {
        subtab = "assembly", -- "assembly" | "rd" | "service"
        category = "body",
        retireConfirm = false,
    },
}

local subtabs = {
    { key = "assembly", id = 9101, zh = "整备装配", en = "Assembly" },
    { key = "rd", id = 9102, zh = "研发制造", en = "R&D / Craft" },
    { key = "service", id = 9103, zh = "服役修复", en = "Service" },
}

local catButtons = {
    { key = "body", id = 9111, zh = "机身", en = "Body" },
    { key = "arms", id = 9112, zh = "手部", en = "Arms" },
    { key = "legs", id = 9113, zh = "腿部", en = "Legs" },
    { key = "booster", id = 9114, zh = "推进", en = "Boost" },
    { key = "core", id = 9115, zh = "核心", en = "Core" },
    { key = "hand_weapon", id = 9116, zh = "手武", en = "HandW" },
    { key = "shoulder", id = 9117, zh = "肩武", en = "ShldW" },
}

local function resourceName(key, tr)
    if NHMaterials and NHMaterials.types and NHMaterials.types[key] then
        local d = NHMaterials.types[key]
        return tr(d.zh, d.en)
    end
    if NHEssences and NHEssences.types and NHEssences.types[key] then
        local d = NHEssences.types[key]
        return tr(d.zh, d.en)
    end
    if NHStore and NHStore.alchemyResources and NHStore.alchemyResources[key] then
        local d = NHStore.alchemyResources[key]
        return tr(d.zh, d.en)
    end
    return key
end

local function costSummary(costMap, resources, tr)
    local parts, affordable = {}, true
    local keys = {}
    for k, amt in pairs(costMap or {}) do
        if amt and amt > 0 then keys[#keys + 1] = k end
    end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local need = costMap[k]
        local have = (resources and resources[k]) or 0
        if have < need then affordable = false end
        parts[#parts + 1] = string.format("%s %d/%d", resourceName(k, tr), have, need)
    end
    return table.concat(parts, "  "), affordable
end

local function partShortSummary(part, tr)
    if part.category == "body" then
        return string.format(tr("甲%d 盾%d Q:%s", "Arm %d Shd %d Q:%s"),
            part.armor, part.shield, tr(part.active.zh, part.active.en))
    elseif part.category == "arms" then
        return string.format(tr("散布x%.2f 右键:%s", "Spr x%.2f RMB:%s"),
            part.spreadMult, tr(part.active.zh, part.active.en))
    elseif part.category == "legs" then
        return tr(part.traitZh, part.traitEn)
    elseif part.category == "booster" then
        return tr(part.traitZh, part.traitEn)
    elseif part.category == "core" then
        return string.format(tr("上限%d EN%d C:%s", "Cap %d EN %d C:%s"),
            part.outputCap, part.enMax, tr(part.coreAbility.zh, part.coreAbility.en))
    elseif part.category == "hand_weapon" then
        local dmg = part.pellets > 1 and string.format("%dx%d", part.damage, part.pellets) or tostring(part.damage)
        local ammo = part.ammoType == "energy" and tr("耗EN", "EN") or string.format(tr("弹%d", "Ammo %d"), part.reserveMax)
        return string.format(tr("伤%s %d/分 %s", "DMG %s %d RPM %s"), dmg, part.rpm, ammo)
    elseif part.category == "shoulder" then
        return tr(part.noteZh, part.noteEn)
    end
    return ""
end

local function partTooltip(part, tr)
    local title = tr(part.zh, part.en) .. " (Lv" .. tostring(part.tier) .. ")"
    local lines = {}
    if part.category == "core" then
        lines[#lines + 1] = string.format(tr("总出力上限: %d  气槽: %d  基础回气: %d/秒",
            "EN Output Cap: %d | EN Pool: %d | Base Regen: %d/s"), part.outputCap, part.enMax, part.enRegen)
        lines[#lines + 1] = tr("C 键核心大招: ", "C Core Ultimate: ") .. tr(part.coreAbility.zh, part.coreAbility.en)
        lines[#lines + 1] = tr(part.coreAbility.descZh, part.coreAbility.descEn)
    else
        lines[#lines + 1] = string.format(tr("占用出力: %d", "EN Load: %d"), part.enLoad or 0)
        if part.active then
            local keyLbl = part.category == "body" and "Q" or tr("右键", "RMB")
            lines[#lines + 1] = string.format(tr("%s 主动: %s (CD %.0f秒)", "%s Active: %s (CD %.0fs)"),
                keyLbl, tr(part.active.zh, part.active.en), part.active.cooldown)
            lines[#lines + 1] = tr(part.active.descZh, part.active.descEn)
        elseif part.traitZh then
            lines[#lines + 1] = tr(part.traitZh, part.traitEn)
        elseif part.noteZh then
            lines[#lines + 1] = tr(part.noteZh, part.noteEn)
        end
    end
    return title, table.concat(lines, "\n")
end

function M.height(model)
    local st = M.state
    local mech = model and model.mech
    if st.subtab == "rd" then
        local list = NHMechCatalog.byCategory[st.category] or {}
        return 36 + math.max(1, #list) * 44
    elseif st.subtab == "service" then
        if not mech or not mech.active then return 130 end
        return 254
    end
    -- Assembly view: pinned output bar + live 8-layer preview + stats + 8 slots
    return 222
end

-- Live 8-layer decoupled ACV mech preview renderer (reuses exact calibrated mech_catalog anchors).
function M.drawPreview(gui, dmz, baseId, boxX, boxY, boxW, boxH, loadout, z)
    dmz.rect(gui, baseId, boxX, boxY, boxW, boxH, 0.04, 0.06, 0.09, 0.92, z)
    dmz.border(gui, baseId + 1, boxX, boxY, boxW, boxH, 0.28, 0.64, 0.78, 0.70, z - 1)
    if type(loadout) ~= "table" then return end
    local body = loadout.body and NHMechCatalog.get(loadout.body)
    local legs = loadout.legs and NHMechCatalog.get(loadout.legs)
    local arms = loadout.arms and NHMechCatalog.get(loadout.arms)
    local boost = loadout.booster and NHMechCatalog.get(loadout.booster)
    local sh = loadout.shoulder and NHMechCatalog.get(loadout.shoulder)
    local hw = loadout.handPrimary and NHMechCatalog.get(loadout.handPrimary)
    local bay = loadout.handBay and NHMechCatalog.get(loadout.handBay)
    if not body and not legs then return end

    -- Total assembled mech height spans ~106 source px; scale cleanly to fit inside boxH - 4
    local s = math.min((boxH - 4) / 108, (boxW - 6) / 118)
    local waistX = boxX + boxW * 0.46
    local waistY = boxY + boxH * 0.56
    local bw = body and body.anchors and body.anchors.waist or { 32, 54 }
    local bodyTLX = waistX - bw[1] * s
    local bodyTLY = waistY - bw[2] * s

    local function put(id, sprite, ax, ay, wx, wy, sc, dz, rotRad)
        if not sprite then return end
        GuiZSetForNextWidget(gui, z - dz)
        GuiImage(gui, id, wx - ax * sc, wy - ay * sc, sprite, 1, sc, sc, rotRad or 0)
    end

    if boost and boost.sprite and body and body.anchors.boosterMount then
        local bm = body.anchors.boosterMount
        local ba = boost.anchors.mount
        put(baseId + 2, boost.sprite, ba[1], ba[2], bodyTLX + bm[1] * s, bodyTLY + bm[2] * s, s, 2)
    end
    if bay and bay.sprite and body and body.anchors.bayMount then
        local bm = body.anchors.bayMount
        local ga = bay.anchors.grip
        put(baseId + 3, bay.sprite, ga[1], ga[2], bodyTLX + bm[1] * s, bodyTLY + bm[2] * s, s * 0.72, 3, -0.78)
    end
    if legs and legs.sprite then
        local lw = legs.anchors.waist
        put(baseId + 4, legs.sprite, lw[1], lw[2], waistX, waistY, s, 4)
    end
    if body and body.sprite then
        put(baseId + 5, body.sprite, bw[1], bw[2], waistX, waistY, s, 5)
    end
    if sh and sh.sprite and body and body.anchors.shoulderMount then
        local sm = body.anchors.shoulderMount
        local sa = sh.anchors.mount
        put(baseId + 6, sh.sprite, sa[1], sa[2], bodyTLX + sm[1] * s, bodyTLY + sm[2] * s, s * (sh.shoulderScale or 0.88), 6)
    end
    if arms and arms.sprite and body and body.anchors.shoulderPivot then
        local sp = body.anchors.shoulderPivot
        local ap = arms.anchors.shoulderPivot
        local armSc = s * (arms.armScale or 0.88)
        local pivX = bodyTLX + sp[1] * s
        local pivY = bodyTLY + sp[2] * s
        put(baseId + 7, arms.sprite, ap[1], ap[2], pivX, pivY, armSc, 7)
        if hw and hw.sprite then
            local hg = arms.anchors.handGrip
            local gp = hw.anchors.grip
            local gripX = pivX + (hg[1] - ap[1]) * armSc
            local gripY = pivY + (hg[2] - ap[2]) * armSc
            put(baseId + 8, hw.sprite, gp[1], gp[2], gripX, gripY, s * (hw.weaponScale or 0.88), 8)
        end
    end
end

function M.reset()
    M.state.retireConfirm = false
end

function M.draw(ctx)
    local gui = ctx.gui
    local dmz = ctx.dmz
    local model, tr, scale = ctx.model, ctx.tr, ctx.scale
    local tint, fit, drag = ctx.tint, ctx.fit, ctx.drag
    local white, gold, green, muted, warning = ctx.colors.white, ctx.colors.gold, ctx.colors.green, ctx.colors.muted, ctx.colors.warning
    local mech = model.mech or { hangarLevel = 0, unlocked = {}, stock = {}, draft = {}, assembly = NHMechCatalog.evaluate({}) }
    local st = M.state
    local hangarLv = mech.hangarLevel or 0

    local left, pinnedTop, pinnedW = ctx.left, ctx.getTop(), ctx.getWidth()
    local y = ctx.body

    -- === PINNED HEADER (sub-tabs + EN Output / Hangar Level strip; never scrolls) ===
    local sx = 6
    for _, t in ipairs(subtabs) do
        local name = tr(t.zh, t.en)
        local active = st.subtab == t.key
        local tw = GuiGetTextDimensions(gui, name, scale) / scale
        if active then
            dmz.rect(gui, t.id + 50, left + (sx - 1) * scale, pinnedTop + (y - 1) * scale, (tw + 2) * scale, 10 * scale, 0.14, 0.28, 0.36, 0.85, -80)
        end
        GuiZSetForNextWidget(gui, -82)
        tint(active and gold or muted)
        if GuiButton(gui, t.id, left + sx * scale, pinnedTop + y * scale, name, scale) and not drag then
            st.subtab = t.key
            st.retireConfirm = false
        end
        sx = sx + tw + 7
    end
    local lvTag = string.format("Lv%d/3", hangarLv)
    local lvW = GuiGetTextDimensions(gui, lvTag, scale)
    GuiZSetForNextWidget(gui, -82)
    tint(hangarLv >= 3 and green or (hangarLv >= 1 and gold or warning))
    GuiText(gui, left + (pinnedW - 6) * scale - lvW, pinnedTop + y * scale, lvTag, scale)
    y = y + 12

    if st.subtab == "rd" then
        -- Pinned 7-category filter row
        local cx = 6
        for _, c in ipairs(catButtons) do
            local lbl = tr(c.zh, c.en)
            local cw = GuiGetTextDimensions(gui, lbl, scale) / scale
            if cx > 6 and cx + cw > pinnedW - 6 then
                cx, y = 6, y + 11
            end
            local act = st.category == c.key
            GuiZSetForNextWidget(gui, -82)
            tint(act and gold or muted)
            if GuiButton(gui, c.id, left + cx * scale, pinnedTop + y * scale, lbl, scale) and not drag then
                st.category = c.key
            end
            cx = cx + cw + 5
        end
        y = y + 12
    else
        -- Pinned EN Output Budget Bar (live feedback for draft or active mech)
        local eval = (st.subtab == "service" and mech.active and mech.active.eval)
            or (mech.assembly and mech.assembly.eval)
            or NHMechCatalog.evaluate(mech.draft)
        local barX = left + 6 * scale
        local barY = pinnedTop + y * scale
        local barW = (pinnedW - 12) * scale
        local barH = 19 * scale
        local over = eval.overloaded
        dmz.rect(gui, 9130, barX, barY, barW, barH, 0.05, 0.07, 0.10, 0.90, -80)
        dmz.border(gui, 9131, barX, barY, barW, barH, over and 0.95 or 0.30, over and 0.30 or 0.72, over and 0.25 or 0.85, 0.75, -81)
        local cap = math.max(1, eval.outputCap or 0)
        local fillRatio = math.min(1, (eval.totalLoad or 0) / cap)
        local fillW = math.max(0, (barW - 4 * scale) * fillRatio)
        dmz.rect(gui, 9132, barX + 2 * scale, barY + 13 * scale, barW - 4 * scale, 4 * scale, 0.14, 0.17, 0.22, 0.90, -81)
        if fillW > 0 then
            dmz.rect(gui, 9133, barX + 2 * scale, barY + 13 * scale, fillW, 4 * scale,
                over and 0.92 or 0.28, over and 0.26 or 0.78, over and 0.22 or 0.62, 0.92, -82)
        end
        local enTxt
        if eval.outputCap <= 0 then
            enTxt = tr("未装动力核心", "No power core")
        elseif over then
            enTxt = string.format(tr("出力超载 %d/%d", "OVERLOAD %d/%d"), eval.totalLoad, eval.outputCap)
        else
            local regenBonus = math.floor((eval.enRegenMult - 1) * 100 + 0.5)
            local cdBonus = math.floor((eval.cooldownSpeedMult - 1) * 100 + 0.5)
            enTxt = string.format(tr("出力 %d/%d  回气+%d%% 轮转+%d%%", "EN %d/%d  Reg+%d%% CD+%d%%"),
                eval.totalLoad, eval.outputCap, regenBonus, cdBonus)
        end
        GuiZSetForNextWidget(gui, -83)
        tint(over and warning or (eval.surplusRatio >= 0.20 and green or white))
        GuiText(gui, barX + 3 * scale, barY + 2 * scale, fit(enTxt, barW - 6 * scale, scale), scale)
        y = y + 21
    end

    dmz.rect(gui, 9139, left + 6 * scale, pinnedTop + y * scale, (pinnedW - 12) * scale, math.max(1, 0.6 * scale), 0.28, 0.56, 0.68, 0.45, -80)
    y = y + 3

    -- === SINGLE SCROLLABLE BODY ===
    ctx.scroll_body("mech/" .. st.subtab .. "/" .. st.category, y, 11)

    if hangarLv < 1 then
        ctx.label(y, tr("需先在[扩建 - 工坊]建造 机甲整备库 Lv1。", "Build Mech hangar Lv1 under Build > Workshop first."), warning)
        y = y + 12
        ctx.label(y, tr("建成后可研发蓝图、制造模块并装配 5+3 机甲。", "Unlocks blueprint R&D, parts crafting, and 5+3 mech assembly."), muted)
        return
    end

    -- === SUBTAB 1: ASSEMBLY (5 Chassis + 3 Weapons) ===
    if st.subtab == "assembly" then
        local asm = mech.assembly or { eval = NHMechCatalog.evaluate(mech.draft), needed = {}, missingStock = {} }
        local eval = asm.eval
        -- Active mech status banner
        if mech.active then
            local a = mech.active
            local sTxt = a.status == "ready" and tr("现役机甲: 完好待命", "Active Mech: Ready")
                or a.status == "damaged" and string.format(tr("现役机甲: 受损 甲%d/%d", "Active Mech: Damaged %d/%d"), a.armor, a.maxArmor)
                or string.format(tr("现役机甲: 大破 修复%d%%", "Active Mech: Disabled %d%%"), a.repairProgress)
            ctx.label(y, sTxt, a.status == "ready" and green or (a.status == "damaged" and gold or warning))
            y = y + 10
        else
            local rTxt = asm.ready and tr("备件齐备: 战地初次空降时扣除本套模块入役", "Parts ready: consumed on first field drop")
                or tr("待整备: ", "Not ready: ") .. (asm.reason == "EN output overloaded." and tr("出力超载", "EN overloaded")
                    or asm.reason == "Missing manufactured mech modules." and tr("存在未制造模块", "Missing stocked parts")
                    or tr("请补齐必填槽位", "Fill required slots"))
            ctx.label(y, rTxt, asm.ready and green or gold)
            y = y + 10
        end

        -- Live 8-Layer Modular Mech Blueprint Preview + Compact Stats beside it
        if ctx.visibleDetail(y, 44) then
            local topY = ctx.getTop()
            local rowW = ctx.getWidth()
            local pvW = 54 * scale
            local pvH = 44 * scale
            M.drawPreview(gui, dmz, 9160, left + 6 * scale, topY + y * scale, pvW, pvH, mech.draft, -80)
            local tx = 64
            local corePart = eval.parts and eval.parts.core
            local coreName = corePart and tr(corePart.coreAbility.zh, corePart.coreAbility.en) or "-"
            ctx.label(y + 1, string.format(tr("甲%d 盾%d", "Arm %d Shd %d"), eval.maxArmor, eval.maxShield), white, tx)
            ctx.label(y + 11, string.format(tr("EN%d (%.0f/秒) 冲%d", "EN %d (%.0f/s) D%d"), eval.enMax, eval.enRegen, eval.dashCharges), white, tx)
            ctx.label(y + 21, string.format(tr("巡航%.1fx (%.1f/秒)", "Crs %.1fx (%.1f/s)"), eval.cruiseSpeed, eval.cruiseEnPerSec), muted, tx)
            ctx.label(y + 31, "C: " .. coreName, gold, tx)
            if rowW < 100 then end
        end
        y = y + 46

        -- 5 Chassis + 3 Weapon Slot Selector Rows
        for idx, slot in ipairs(NHMechCatalog.allSlots) do
            local sLbl = NHMechCatalog.slotLabels[slot]
            local cat = NHMechCatalog.slotToCategory[slot]
            local curId = mech.draft and mech.draft[slot]
            local curPart = curId and NHMechCatalog.get(curId)
            local opts = {}
            if not NHMechCatalog.requiredSlots[slot] then opts[#opts + 1] = false end
            for _, p in ipairs(NHMechCatalog.byCategory[cat] or {}) do
                if mech.unlocked and mech.unlocked[p.id] then
                    opts[#opts + 1] = p.id
                end
            end
            local curIdx = 1
            for oi, oid in ipairs(opts) do
                if (oid == false and curId == nil) or oid == curId then curIdx = oi; break end
            end
            local valTxt
            local valCol = muted
            if curPart then
                local have = (mech.stock and mech.stock[curPart.id]) or 0
                local need = (asm.needed and asm.needed[curPart.id]) or 1
                valTxt = string.format("%s [x%d]", tr(curPart.shortZh, curPart.shortEn), have)
                valCol = have >= need and green or warning
            elseif #opts == 0 or (#opts == 1 and opts[1] == false) then
                valTxt = tr("未解锁蓝图", "Locked")
                valCol = muted
            else
                valTxt = tr("空(省出力)", "Empty")
                valCol = muted
            end
            local tipTitle, tipBody
            if curPart then tipTitle, tipBody = partTooltip(curPart, tr) end
            if ctx.visibleDetail(y) then
                local rowW = ctx.getWidth()
                local topY = ctx.getTop()
                local slotTxt = tr(sLbl.zh, sLbl.en)
                tint(idx <= 5 and white or gold)
                GuiText(gui, left + 6 * scale, topY + y * scale, slotTxt, scale)
                local btnR = left + (rowW - 6) * scale
                local nextW = GuiGetTextDimensions(gui, "[>]", scale)
                local prevW = GuiGetTextDimensions(gui, "[<]", scale)
                local canCycle = #opts > 1 or (#opts == 1 and opts[1] ~= false and curId == nil)
                if canCycle then
                    tint(gold)
                    if GuiButton(gui, 9200 + idx * 2, btnR - nextW, topY + y * scale, "[>]", scale) and not drag then
                        local nxt = opts[(curIdx % #opts) + 1]
                        ctx.dispatch("mech_hangar", { op = "set_draft", slot = slot, partId = nxt or false })
                    end
                    tint(gold)
                    if GuiButton(gui, 9201 + idx * 2, btnR - nextW - prevW - 2 * scale, topY + y * scale, "[<]", scale) and not drag then
                        local prv = opts[((curIdx - 2) % #opts) + 1]
                        ctx.dispatch("mech_hangar", { op = "set_draft", slot = slot, partId = prv or false })
                    end
                end
                local nameX = left + 56 * scale
                local nameMax = math.max(24 * scale, (btnR - nextW - prevW - 6 * scale) - nameX)
                tint(valCol)
                GuiText(gui, nameX, topY + y * scale, fit(valTxt, nameMax, scale), scale)
                if tipTitle then GuiTooltip(gui, tipTitle, tipBody) end
            end
            y = y + 11
        end
        return
    end

    -- === SUBTAB 2: R&D UNLOCK & CONSUMABLE CRAFTING ===
    if st.subtab == "rd" then
        local list = NHMechCatalog.byCategory[st.category] or {}
        for idx, part in ipairs(list) do
            local unlocked = mech.unlocked and mech.unlocked[part.id] == true
            local tierOk = hangarLv >= part.tier
            local stock = (mech.stock and mech.stock[part.id]) or 0
            local costMap = unlocked and part.craftCost or part.unlockCost
            local costTxt, affordable = costSummary(costMap, model.resources, tr)
            local loadTag = part.category == "core"
                and string.format(tr("上限%d", "Cap %d"), part.outputCap)
                or string.format(tr("出力%d", "Load %d"), part.enLoad)
            local header = string.format("%s (Lv%d %s)", tr(part.zh, part.en), part.tier, loadTag)
            if unlocked then header = header .. string.format(" [x%d]", stock) end
            local tipTitle, tipBody = partTooltip(part, tr)

            ctx.label(y, header, unlocked and green or (tierOk and white or muted))
            y = y + 10
            ctx.label(y, partShortSummary(part, tr), muted)
            y = y + 10
            ctx.label(y, (unlocked and tr("制造: ", "Craft: ") or tr("解锁: ", "R&D: ")) .. costTxt, affordable and white or warning)
            y = y + 11

            local btnId = 9300 + idx
            if not tierOk then
                ctx.label(y, string.format(tr("需 机甲整备库 Lv%d", "Requires Mech hangar Lv%d"), part.tier), warning)
            elseif not unlocked then
                if ctx.button(btnId, 6, y, tr("[研发解锁蓝图]", "[Unlock blueprint]"), affordable and gold or muted, tipTitle, tipBody) then
                    if affordable then ctx.dispatch("mech_hangar", { op = "unlock", partId = part.id }) end
                end
            else
                if ctx.button(btnId, 6, y, tr("[制造消耗性部件 x1]", "[Manufacture part x1]"), affordable and green or muted, tipTitle, tipBody) then
                    if affordable then ctx.dispatch("mech_hangar", { op = "craft", partId = part.id, qty = 1 }) end
                end
            end
            y = y + 13
        end
        return
    end

    -- === SUBTAB 3: ACTIVE SERVICE & TIERED REPAIR ===
    if st.subtab == "service" then
        local a = mech.active
        if not a then
            ctx.label(y, tr("当前无现役机甲", "No active mech in service"), gold)
            y = y + 12
            ctx.label(y, tr("在[整备装配]配齐 5+3 部件并满足出力上限后，", "Configure 5+3 parts within EN cap under Assembly,"), muted)
            y = y + 11
            ctx.label(y, tr("战地初次空降召唤时自动扣除部件并进入现役。", "then first field drop consumes parts to enter service."), muted)
            y = y + 14
            if mech.hasFallbackLoadout then
                local canFab = mech.canEmergencyFabricate == true
                local fLbl = tr("[4x10 支援包按前序配置紧急重构]", "[Emergency fabricate from last config (4x10 packs)]")
                if ctx.button(9403, 6, y, fLbl, canFab and gold or muted,
                    tr("无需多余部件库存，消耗四种支援包各 10 件直接按原配置重建满态机甲。",
                        "Rebuilds a full-health mech from previous/draft config using 10 of each logistics pack (no spare parts needed)."))
                    and canFab then
                    ctx.dispatch("mech_hangar", { op = "repair_logistics" })
                end
            end
            return
        end
        local statusLbl = a.status == "ready" and tr("完好待命 (再次召唤零部件消耗)", "Intact Ready (free redeploy)")
            or a.status == "damaged" and tr("受损服役中 (可继续免费召唤)", "Damaged (free redeploy with current HP)")
            or string.format(tr("大破待修 (修复进度 %d%%)", "Disabled (overhaul %d%%)"), a.repairProgress)
        ctx.label(y, statusLbl, a.status == "ready" and green or (a.status == "damaged" and gold or warning))
        y = y + 11
        ctx.label(y, string.format(tr("装甲 %d/%d  护盾 %d/%d  核心 %d%%", "Armor %d/%d  Shield %d/%d  Core %d%%"),
            a.armor, a.maxArmor, a.shield, a.maxShield, a.coreCharge), white)
        y = y + 10
        ctx.label(y, string.format(tr("备弹 主:%d/%d 备:%d/%d 肩:%d/%d", "Ammo Pri:%d/%d Bay:%d/%d Shd:%d/%d"),
            a.ammo.primary, a.ammoMax.primary, a.ammo.bay, a.ammoMax.bay, a.ammo.shoulder, a.ammoMax.shoulder), muted)
        y = y + 10
        ctx.label(y, string.format(tr("战地杀敌修复累计: %d 击杀", "Kill-repair credits: %d kills"), a.killsCredited or 0), muted)
        y = y + 12

        if a.status ~= "ready" then
            local gq = a.goldQuote
            if gq and gq.needed then
                local canGold = (model.bankGold or 0) >= gq.cost
                local lbl = string.format(tr("[藏身处金币满修 (%d 金)]", "[Hideout gold repair (%dg)]"), gq.cost)
                if ctx.button(9401, 6, y, lbl, canGold and green or warning) and canGold then
                    ctx.dispatch("mech_hangar", { op = "repair_gold" })
                end
                y = y + 12
            end
            local canLog = a.canEmergencyLogistics == true
            local lLbl = tr("[4x10 支援包立刻抢修满态]", "[Emergency repair (10x each logistics)]")
            if ctx.button(9402, 6, y, lLbl, canLog and gold or muted) and canLog then
                ctx.dispatch("mech_hangar", { op = "repair_logistics" })
            end
            y = y + 13
        end

        if not st.retireConfirm then
            if ctx.button(9410, 6, y, tr("[退役当前现役机甲]", "[Retire active mech]"), warning,
                tr("退役将销毁现役机体与已装部件，不返还部件，但保留所有蓝图。",
                    "Scraps the active mech and its mounted parts without refund. Blueprints remain unlocked.")) then
                st.retireConfirm = true
            end
            y = y + 12
        else
            ctx.label(y, tr("确认退役现役机甲? (已装部件不返还)", "Confirm retire? Mounted parts are not refunded."), warning)
            y = y + 11
            if ctx.button(9411, 6, y, tr("[确认退役]", "[Confirm retire]"), warning) then
                st.retireConfirm = false
                ctx.dispatch("mech_hangar", { op = "retire" })
            end
            if ctx.button(9412, 82, y, tr("[取消]", "[Cancel]"), muted) then
                st.retireConfirm = false
            end
            y = y + 12
        end

        ctx.label(y, tr("当前现役搭载:", "Mounted active modules:"), white)
        y = y + 10
        for _, slot in ipairs(NHMechCatalog.allSlots) do
            local pid = a.loadout and a.loadout[slot]
            local part = pid and NHMechCatalog.get(pid)
            local sLbl = NHMechCatalog.slotLabels[slot]
            ctx.label(y, tr(sLbl.zh, sLbl.en) .. ": " .. (part and tr(part.shortZh, part.shortEn) or tr("空", "Empty")), muted)
            y = y + 10
        end
    end
end

return M
