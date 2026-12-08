-- Self-contained landing shockwave and ground-skimming dust burst.
-- Safe for both local deliveries and EW remote ephemeral pod clones.
local id=GetUpdatedEntityID()
local state=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent","nh_pod_fx_age")
local age=state and ComponentGetValue2(state,"value_int") or 0
if state then ComponentSetValue2(state,"value_int",age+1) end

local x,y=EntityGetTransform(id)
if age==0 then
    if GameScreenshake then GameScreenshake(12,x,y) end
    if GamePlaySound then GamePlaySound("data/audio/Desktop/projectiles.bank","explosions/magic_rocket_small",x,y) end
    if GameCreateCosmeticParticle then
        local grounded,_,floorY=false
        if RaytracePlatforms then grounded,_,floorY=RaytracePlatforms(x,y,x,y+18) end
        if grounded then
            local gy=(floorY or y)-2
            for _,dir in ipairs({-1,1}) do
                GameCreateCosmeticParticle("smoke",x+dir*4,gy,8,dir*95,-14,0,0.28,0.62,true,true,true,true,0,-14)
                GameCreateCosmeticParticle("smoke",x+dir*2,gy,7,dir*44,-22,0,0.40,0.82,true,true,true,true,0,-18)
                GameCreateCosmeticParticle("spark_yellow",x+dir*3,gy,5,dir*78,-48,0,0.12,0.28,true,true,true,true,0,145)
            end
        else
            for i=0,7 do
                local a=i*math.pi/4
                local dx,dy=math.cos(a),math.sin(a)
                GameCreateCosmeticParticle("smoke",x+dx*3,y+dy*3,2,dx*52,dy*52,0,0.20,0.44,true,true,true,true,0,0)
                GameCreateCosmeticParticle("spark_yellow",x+dx*2,y+dy*2,1,dx*76,dy*76,0,0.10,0.22,true,true,true,true,0,40)
            end
        end
    end
    return
end

local t=math.min(1,age/15)
local ring=EntityGetFirstComponentIncludingDisabled(id,"SpriteComponent","nh_pod_ring")
if ring then
    local ease=1-(1-t)*(1-t)
    local scale=0.16+0.84*ease
    ComponentSetValue2(ring,"special_scale_x",scale)
    ComponentSetValue2(ring,"special_scale_y",scale)
    ComponentSetValue2(ring,"alpha",math.max(0,0.88*(1-t)))
    if EntityRefreshSprite then EntityRefreshSprite(id,ring) end
end
local light=EntityGetFirstComponentIncludingDisabled(id,"LightComponent","nh_pod_light")
if light then
    ComponentSetValue2(light,"radius",math.max(4,math.floor(42*(1-t))))
end
