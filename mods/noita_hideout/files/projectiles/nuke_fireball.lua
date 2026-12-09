-- Rising nuclear fireball animation: blinding ignition expansion -> buoyant rise -> cooling fade.
local id = GetUpdatedEntityID()
local cfg = EntityGetFirstComponentIncludingDisabled(id, "VariableStorageComponent", "nh_fireball_cfg")
if not cfg then EntityKill(id); return end

local style = ComponentGetValue2(cfg, "name") or "fission"
local duration = math.max(20, ComponentGetValue2(cfg, "value_int") or 135)
local baseRadius = math.max(24, ComponentGetValue2(cfg, "value_float") or 125)
local raw = ComponentGetValue2(cfg, "value_string") or "95:0"
local riseDist, age = raw:match("^([^:]+):([^:]+)$")
riseDist = tonumber(riseDist) or 95
age = (tonumber(age) or 0) + 1

if age > duration then
    EntityKill(id)
    return
end
ComponentSetValue2(cfg, "value_string", string.format("%.2f:%d", riseDist, age))

local t = age / duration
local x, y, rot = EntityGetTransform(id)

-- Buoyant vertical rise: rapid initial thermal lift that gradually slows as the fireball cools.
local dy = -(riseDist / duration) * (1.65 - 1.15 * t)
local dx = math.sin(age * 0.21) * 0.22
EntitySetTransform(id, x + dx, y + dy, (rot or 0) + 0.012)

-- Scale curve: fast blinding flash (0..0.15) -> buoyant swell (0.15..1.0), elongating gently vertically.
local targetScale = baseRadius / 32
local scale
if t < 0.15 then
    local k = t / 0.15
    scale = targetScale * (0.30 + 0.85 * (1 - (1 - k) * (1 - k)))
else
    local k = (t - 0.15) / 0.85
    scale = targetScale * (1.15 + 0.42 * math.sqrt(k))
end
local scaleX = scale * (1.0 - 0.06 * t)
local scaleY = scale * (1.0 + 0.10 * t)

-- Alpha curve: intense hold while rising, smooth cooling fade in the final third.
local alpha
if t < 0.62 then
    alpha = 0.96 - 0.14 * (t / 0.62)
else
    alpha = 0.82 * (1 - (t - 0.62) / 0.38)
end
alpha = math.max(0, math.min(1, alpha))

local sprite = EntityGetFirstComponentIncludingDisabled(id, "SpriteComponent", "nh_fireball_sprite")
if sprite then
    ComponentSetValue2(sprite, "special_scale_x", scaleX)
    ComponentSetValue2(sprite, "special_scale_y", scaleY)
    ComponentSetValue2(sprite, "alpha", alpha)
    if EntityRefreshSprite then EntityRefreshSprite(id, sprite) end
end

local light = EntityGetFirstComponentIncludingDisabled(id, "LightComponent", "nh_fireball_light")
if light then
    local lightRadius = math.floor(baseRadius * 3.1 * (1 - 0.85 * t) + 0.5)
    ComponentSetValue2(light, "radius", math.max(12, lightRadius))
end

-- Budgeted buoyant glowing embers & thermal wisps (15-arg GameCreateCosmeticParticle, force_create=false).
if GameCreateCosmeticParticle and age % 3 == 0 and t < 0.88 then
    local palettes = {
        fission = {"spark_green", 0xffa8ffd8, 0xff52ff9a},
        fusion  = {"spark_yellow", 0xff98ecff, 0xff55b8ff},
        dust    = {"spark_green", 0xff70ff88, 0xff45d07a},
        mini    = {"spark_yellow", 0xffa8ffe0, 0xff55c8ff},
    }
    local pal = palettes[style] or palettes.fission
    local visualR = baseRadius * (0.65 + 0.45 * t)
    local count = baseRadius >= 90 and 4 or 3
    for i = 1, count do
        local ang = age * 0.43 + i * (math.pi * 2 / count)
        local r = visualR * (0.45 + 0.45 * ((i % 2) * 0.6 + 0.4))
        local px = x + math.cos(ang) * r
        local py = y + math.sin(ang) * r
        local col = (i % 2 == 0) and pal[2] or pal[3]
        GameCreateCosmeticParticle(pal[1], px, py, 1,
            math.cos(ang) * 26, -32 - (i * 8), col,
            0.28, 0.62, false, true, false, true, 0, -24)
    end
end
