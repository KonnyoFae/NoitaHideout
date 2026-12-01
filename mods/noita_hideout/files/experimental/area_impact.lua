local effects = dofile_once("mods/noita_hideout/files/experimental/effects.lua")
local families = {
    fission = {material="spark_teal", color=0xffa0ff04},
    fusion = {material="spark_yellow", color=0xff0372ff},
}
local payloads = {
    -- The two original sniper keys also occur in entities saved by version 0.48.
    fission = {family="fission", radius=18, direct=50, splash=12.5},
    fusion = {family="fusion", radius=18, direct=150, splash=37.5},
    fission_rocket_swarm = {family="fission", radius=24, direct=20, splash=5, sound="explosions/magic_rocket_small"},
    fusion_rocket_swarm = {family="fusion", radius=24, direct=60, splash=15, sound="explosions/magic_rocket_small"},
    fission_missile = {family="fission", radius=32, direct=75, splash=25, sound="explosions/magic_rocket_mid"},
    fusion_missile = {family="fusion", radius=32, direct=225, splash=75, sound="explosions/magic_rocket_mid"},
}

return function(key, x, y, owner, direct)
    local payload = payloads[key]
    local family = families[payload.family]
    local radius = payload.radius
    if payload.sound then GamePlaySound("data/audio/Desktop/projectiles.bank", payload.sound, x, y) end
    -- Outward cosmetic sparks mark the area without creating cells or explosion damage.
    for i = 1, 16 do
        local angle = i * math.pi / 8
        local dx, dy = math.cos(angle), math.sin(angle)
        GameCreateCosmeticParticle(family.material, x, y, 2, dx*radius*5, dy*radius*5,
            family.color, 0.09, 0.17, true, true, true, false, 0, 0)
    end
    if not owner or owner == 0 or not EntityGetIsAlive(owner) then return end

    local apply = effects[payload.family]
    local lethal = false
    if direct and direct ~= 0 then
        apply(direct, owner, payload.direct)
        local model = EntityGetFirstComponent(direct, "DamageModelComponent")
        lethal = not EntityGetIsAlive(direct) or not model or ComponentGetValue2(model, "hp") <= 0
    end
    for _, target in ipairs(EntityGetInRadius(x, y, radius+8) or {}) do
        if target ~= direct and target ~= owner and EntityGetRootEntity(target) == target
            and EntityGetFirstComponent(target, "DamageModelComponent") then
            local tx, ty = EntityGetFirstHitboxCenter(target)
            if tx and (tx-x)^2 + (ty-y)^2 <= radius^2 then
                local blocked, bx, by = RaytraceSurfaces(x, y, tx, ty)
                -- A native kill can fill the origin with loose gore before the hit
                -- callback. The platform ray still stops on solid walls beside it.
                if blocked and lethal and (bx-x)^2 + (by-y)^2 <= 1 then
                    blocked = RaytracePlatforms(x, y, tx, ty)
                end
                if not blocked then apply(target, owner, payload.splash) end
            end
        end
    end
end
