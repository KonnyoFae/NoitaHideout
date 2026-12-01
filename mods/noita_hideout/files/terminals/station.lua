local T={}
local root="mods/noita_hideout/files/terminals/"
local build=dofile(root.."beacon_build.lua")
local groundedTag="nh_grounded_tower_v5"
local home,homeMast
local function fitCabinetSprite(id)
    local sprite=EntityGetFirstComponentIncludingDisabled(id,"SpriteComponent")
    if not sprite then sprite=EntityAddComponent2(id,"SpriteComponent",{}) end
    if not sprite then return end
    ComponentSetValue2(sprite,"image_file",root.."comms_big.png")
    ComponentSetValue2(sprite,"offset_x",32)
    ComponentSetValue2(sprite,"offset_y",50)
    ComponentSetValue2(sprite,"has_special_scale",true)
    ComponentSetValue2(sprite,"special_scale_x",0.5)
    ComponentSetValue2(sprite,"special_scale_y",0.5)
    EntityRefreshSprite(id,sprite)
    return true
end

-- Adopt old steel lockers in place; keep their access coordinates and saved ID.
function T.upgrade(id)
    if EntityHasTag(id,"nh_terminal_v2") then return true end
    if not fitCabinetSprite(id) then return end
    if not EntityGetFirstComponentIncludingDisabled(id,"LuaComponent","nh_terminal_field") then
        EntityAddComponent2(id,"LuaComponent",{_tags="nh_terminal_field",script_source_file=root.."tick.lua",execute_every_n_frame=1})
    end
    local ring=EntityGetFirstComponentIncludingDisabled(id,"ParticleEmitterComponent","nh_terminal_ring")
    if not ring then
        ring=EntityAddComponent2(id,"ParticleEmitterComponent",{_tags="nh_terminal_ring",emitted_material_name="plasma_fading",
            count_min=8,count_max=8,lifetime_min=0.15,lifetime_max=0.25,
            render_on_grid=true,fade_based_on_lifetime=true,
            emission_interval_min_frames=6,emission_interval_max_frames=6,
            emit_cosmetic_particles=true,is_emitting=true})
    end
    if not ring or ring==0 then return end
    ComponentSetValue2(ring,"area_circle_radius",96,96)
    ComponentSetValue2(ring,"gravity",0,0)
    EntityAddTag(id,"nh_terminal_v1")
    EntityAddTag(id,"nh_terminal_v2")
    return true
end

function T.fitIndoor(id)
    if not T.upgrade(id) then return end
    local masts=EntityGetAllChildren(id,"nh_beacon_mast") or {}
    if not masts[1] and not EntityHasTag(id,"nh_comms_tower_fitted")
        and not EntityHasTag(id,"nh_waypoint_tower_v2") and not EntityHasTag(id,"nh_shop_tower_v3")
        and not EntityHasTag(id,"nh_shop_tower_v4") and not EntityHasTag(id,groundedTag) then
        return true
    end
    if not fitCabinetSprite(id) then return end
    for _,mast in ipairs(masts) do EntityKill(mast) end
    EntityRemoveTag(id,"nh_comms_tower_fitted")
    EntityRemoveTag(id,"nh_waypoint_tower_v2")
    EntityRemoveTag(id,"nh_shop_tower_v3")
    EntityRemoveTag(id,"nh_shop_tower_v4")
    EntityRemoveTag(id,groundedTag)
    return true
end

-- Seat the rigid footplate on the ledge without moving the saved access point.
local function seatTower(mast,x,floor)
    local shift=build.towerFloor(x,floor)-floor
    if shift==0 then return end
    local sprite=EntityGetFirstComponentIncludingDisabled(mast,"SpriteComponent")
    if sprite then
        local offset=ComponentGetValue2(sprite,"offset_y")
        ComponentSetValue2(sprite,"offset_y",offset-2*shift)
        EntityRefreshSprite(mast,sprite)
    end
    local light=EntityGetFirstComponentIncludingDisabled(mast,"LightComponent")
    if light then ComponentSetValue2(light,"offset_y",ComponentGetValue2(light,"offset_y")+shift) end
end

function T.fitWaypoint(id,tall)
    if not T.upgrade(id) then return end
    local previous=EntityGetAllChildren(id,"nh_beacon_mast") or {}
    if previous[1] and EntityHasTag(id,groundedTag) then return previous[1] end
    local console=EntityGetFirstComponentIncludingDisabled(id,"SpriteComponent")
    if not console then return end
    local x,y=EntityGetTransform(id)
    if not DoesWorldExistAt(x-24,y+2,x+7,y+12) then return end
    local mast=EntityLoad(root..(tall and "beacon_tall.xml" or "beacon_low.xml"),x,y)
    if not mast or mast==0 then return end
    EntityAddChild(id,mast)
    seatTower(mast,x,y+7)
    local consoleY=42
    if tall then
        local base=y+7
        local hit,_,floor=RaytracePlatforms(x+6,base-5,x+6,base+5)
        if hit then consoleY=math.floor(64-(floor-y)/0.3125+0.5) end
    end
    -- Keep the operating console to the right of the mast, at the saved station.
    ComponentSetValue2(console,"has_special_scale",true)
    ComponentSetValue2(console,"special_scale_x",0.3125)
    ComponentSetValue2(console,"special_scale_y",0.3125)
    ComponentSetValue2(console,"offset_x",12)
    ComponentSetValue2(console,"offset_y",consoleY)
    EntityRefreshSprite(id,console)
    for _,old in ipairs(previous) do EntityKill(old) end
    EntityAddTag(id,"nh_comms_tower_fitted")
    EntityAddTag(id,groundedTag)
    return mast
end

function T.reset() home,homeMast=nil,nil end
function T.home(player,x,y)
    if not x or not y then return end
    if home and homeMast and EntityGetIsAlive(home) and EntityGetIsAlive(homeMast) then return end
    local px,py=EntityGetTransform(player)
    if (px-x)^2+(py-y)^2>256^2 or not DoesWorldExistAt(x-32,y-32,x+64,y+96) then return end
    home=(EntityGetInRadiusWithTag(x,y,128,"nh_home_terminal") or {})[1]
    if not home then
        local hit,_,floor=RaytraceSurfaces(x+24,y-8,x+24,y+88)
        home=EntityLoad(root.."station.xml",x+24,hit and floor-7 or y)
    end
    homeMast=home and home~=0 and T.fitWaypoint(home,true) or nil
end
return T
