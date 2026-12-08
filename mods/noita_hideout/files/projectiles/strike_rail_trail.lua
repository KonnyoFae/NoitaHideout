-- Persistent 0.67 s ionized electric-blue railgun beam trail + periodic shock rings along path.
local id=GetUpdatedEntityID()
local cfg=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent","nh_rail_trail")
if not cfg then return end

local age=ComponentGetValue2(cfg,"value_int") or 0
local length=math.max(16,tonumber(ComponentGetValue2(cfg,"value_float")) or 180)
local angle=tonumber(ComponentGetValue2(cfg,"value_string")) or 0
ComponentSetValue2(cfg,"value_int",age+1)

local maxAge=40
local t=math.min(1,age/maxAge)
local sprite=EntityGetFirstComponentIncludingDisabled(id,"SpriteComponent","nh_rail_beam")
if sprite then
    ComponentSetValue2(sprite,"special_scale_x",length/32)
    ComponentSetValue2(sprite,"special_scale_y",math.max(0.08,1.25*(1-t*0.88)))
    ComponentSetValue2(sprite,"alpha",math.max(0,0.96*(1-t*t)))
    if EntityRefreshSprite then EntityRefreshSprite(id,sprite) end
end
local light=EntityGetFirstComponentIncludingDisabled(id,"LightComponent","nh_rail_light")
if light then
    ComponentSetValue2(light,"radius",math.floor(math.max(0,80*(1-t))))
end

if age==0 and GameCreateCosmeticParticle then
    local x,y=EntityGetTransform(id)
    if x then
        local ux,uy=math.cos(angle),math.sin(angle)
        local px,py=-uy,ux
        local steps=math.min(14,math.max(3,math.floor(length/28)))
        for s=1,steps do
            local d=length*s/(steps+1)
            local cx,cy=x+ux*d,y+uy*d
            for side=-1,1,2 do
                GameCreateCosmeticParticle("spark_blue",cx+px*side*3,cy+py*side*3,1,px*side*55,py*side*55,0,0.16,0.34,false,true,false,false,0,0)
            end
        end
    end
end
