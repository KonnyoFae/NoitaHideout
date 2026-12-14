-- COD DMZ-inspired translucent tactical glass UI helpers.
local root = "mods/noita_hideout/files/"
local M = {
    panelSprite = root .. "ui_dmz_panel.png",
    tipSprite = root .. "ui_dmz_tip.png",
    slotSprite = root .. "ui_dmz_slot.png",
    reservedSprite = root .. "ui_dmz_slot_reserved.png",
    weaponBaySprite = root .. "ui_dmz_weapon_bay.png",
    pixel = "data/ui_gfx/1px_white.png",
    colors = {
        accentGold  = {0.95, 0.78, 0.36},
        accentCyan  = {0.34, 0.80, 0.92},
        accentGreen = {0.28, 0.95, 0.56},
        accentRed   = {1.00, 0.32, 0.30},
        lineSteel   = {0.38, 0.52, 0.62},
        hoverLight  = {0.78, 0.90, 0.98},
        safeGold    = {0.90, 0.72, 0.32},
    },
}

function M.rect(gui, id, x, y, w, h, r, g, b, alpha, z)
    if w <= 0 or h <= 0 then return end
    if z then GuiZSetForNextWidget(gui, z) end
    GuiColorSetForNextWidget(gui, r, g, b, 1)
    GuiImage(gui, id, x, y, M.pixel, alpha or 1, w, h)
end

function M.border(gui, baseId, x, y, w, h, r, g, b, alpha, z)
    if w <= 2 or h <= 2 then return end
    local a = alpha or 0.85
    M.rect(gui, baseId,     x,         y,         w, 1,     r, g, b, a, z)
    M.rect(gui, baseId + 1, x,         y + h - 1, w, 1,     r, g, b, a, z)
    M.rect(gui, baseId + 2, x,         y + 1,     1, h - 2, r, g, b, a, z)
    M.rect(gui, baseId + 3, x + w - 1, y + 1,     1, h - 2, r, g, b, a, z)
end

-- Renders a translucent dark-glass nine-piece panel with an optional 1px tactical accent stripe at top.
function M.panel(gui, id, x, y, w, h, alpha, accent, z)
    GuiZSetForNextWidget(gui, z or -79)
    GuiImageNinePiece(gui, id, x, y, w, h, alpha or 0.78, M.panelSprite, M.panelSprite)
    if accent and w > 4 then
        M.rect(gui, id + 90000, x + 1, y + 1, w - 2, 1, accent[1], accent[2], accent[3], 0.85, (z or -79) - 1)
    end
end

function M.tipBox(gui, id, x, y, w, h, z)
    GuiZSetForNextWidget(gui, z or -92)
    GuiImageNinePiece(gui, id, x, y, w, h, 0.94, M.tipSprite, M.tipSprite)
end

-- Crisp 4-sided highlight outline + subtle inner glow for Tarkov/Delta Force target slot feedback.
function M.highlight(gui, baseId, x, y, w, h, color, alpha, z)
    if not color or w <= 2 or h <= 2 then return end
    local a = alpha or 0.95
    local layer = z or -85
    -- Subtle inner tint fill
    M.rect(gui, baseId, x + 1, y + 1, w - 2, h - 2, color[1], color[2], color[3], a * 0.22, layer)
    -- Crisp 1px outer perimeter border
    M.rect(gui, baseId + 1, x, y, w, 1, color[1], color[2], color[3], a, layer - 1)
    M.rect(gui, baseId + 2, x, y + h - 1, w, 1, color[1], color[2], color[3], a, layer - 1)
    M.rect(gui, baseId + 3, x, y + 1, 1, h - 2, color[1], color[2], color[3], a, layer - 1)
    M.rect(gui, baseId + 4, x + w - 1, y + 1, 1, h - 2, color[1], color[2], color[3], a, layer - 1)
end

-- Draws a low-profile 1px framed zone box with a slim vertical side-rail label on the left.
-- Saves vertical height by replacing horizontal section headers and dividers with a crisp side rail.
function M.zoneBox(gui, baseId, x, y, w, h, railW, borderColor, chars, textColor, scale, z)
    if w <= 4 or h <= 4 then return end
    local c = borderColor or M.colors.lineSteel
    local layer = z or -80
    local rw = railW or (10 * (scale or 1))
    -- Subtle inner rail tint + faint box backdrop
    M.rect(gui, baseId, x + 1, y + 1, rw - 1, h - 2, c[1], c[2], c[3], 0.14, layer)
    -- Low-profile 1px perimeter border
    M.rect(gui, baseId + 1, x, y, w, 1, c[1], c[2], c[3], 0.60, layer - 1)
    M.rect(gui, baseId + 2, x, y + h - 1, w, 1, c[1], c[2], c[3], 0.60, layer - 1)
    M.rect(gui, baseId + 3, x, y + 1, 1, h - 2, c[1], c[2], c[3], 0.60, layer - 1)
    M.rect(gui, baseId + 4, x + w - 1, y + 1, 1, h - 2, c[1], c[2], c[3], 0.60, layer - 1)
    -- Inner vertical hairline between label rail and content grid
    M.rect(gui, baseId + 5, x + rw, y + 1, 1, h - 2, c[1], c[2], c[3], 0.38, layer - 1)
    if chars and #chars > 0 then
        local s = scale or 1
        local n = #chars
        local topPad = 2 * s
        local gap = 1 * s
        local availH = math.max(6, h - topPad * 2)
        local maxW = math.max(4, rw - 2)
        local maxGw, maxGh = 1, 1
        for _, ch in ipairs(chars) do
            local gw, gh = GuiGetTextDimensions(gui, ch)
            if gw > maxGw then maxGw = gw end
            if gh > maxGh then maxGh = gh end
        end
        local cs = math.min(0.75 * s, maxW / maxGw, math.max(0.2, (availH - (n - 1) * gap) / (n * maxGh)))
        local tc = textColor or c
        local curY = y + topPad
        for _, ch in ipairs(chars) do
            local dw, dh = GuiGetTextDimensions(gui, ch, cs)
            local cx = x + 1 + (rw - 1 - dw) * 0.5
            GuiZSetForNextWidget(gui, layer - 2)
            GuiColorSetForNextWidget(gui, tc[1], tc[2], tc[3], 1)
            GuiText(gui, cx, curY, ch, cs)
            curY = curY + dh + gap
        end
    end
end

-- Draws horizontal connector line between paired gear slots in a 2x3 row.
function M.rowConnect(gui, id, leftX, rightX, midY, z)
    if rightX <= leftX then return end
    local c = M.colors.lineSteel
    M.rect(gui, id, leftX, midY, rightX - leftX, 1, c[1], c[2], c[3], 0.65, z or -80)
end

-- Legacy symmetrical tree connector helper (retained for compatibility).
function M.gearTreeLines(gui, baseId, leftX, rightX, midY, centerX, trunkTopY, trunkBottomY, z)
    local c = M.colors.lineSteel
    local layer = z or -80
    if rightX > leftX then
        M.rect(gui, baseId, leftX, midY, rightX - leftX, 1, c[1], c[2], c[3], 0.72, layer)
    end
    if trunkBottomY > trunkTopY then
        M.rect(gui, baseId + 1, centerX, trunkTopY, 1, trunkBottomY - trunkTopY, c[1], c[2], c[3], 0.72, layer)
    end
end

return M
