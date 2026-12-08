-- Self-contained bombardment shockwave ring, flash, screenshake, and cosmetic afterglow.
local id=GetUpdatedEntityID()
local data=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent","nh_strike_fx")
if not data then return end

local style=ComponentGetValue2(data,"name") or "fire"
local age=ComponentGetValue2(data,"value_int") or 0
local radius=math.max(16,tonumber(ComponentGetValue2(data,"value_float")) or 34)
local shake=tonumber(ComponentGetValue2(data,"value_string")) or 14
ComponentSetValue2(data,"value_int",age+1)

local x,y=EntityGetTransform(id)
local plasma=style=="plasma"
local fission=style=="fission"
local ringTag=fission and "nh_strike_ring_fission" or (plasma and "nh_strike_ring_plasma" or "nh_strike_ring_fire")
local targetScale=math.max(0.42,radius/54)
local ringFrames=16

if age==0 then
    local ring=EntityGetFirstComponentIncludingDisabled(id,"SpriteComponent",ringTag)
    if ring then
        EntitySetComponentIsEnabled(id,ring,true)
        local s=targetScale*0.15
        ComponentSetValue2(ring,"special_scale_x",s)
        ComponentSetValue2(ring,"special_scale_y",s)
        ComponentSetValue2(ring,"alpha",0.92)
        if EntityRefreshSprite then EntityRefreshSprite(id,ring) end
    end
    local light=EntityGetFirstComponentIncludingDisabled(id,"LightComponent","nh_strike_light")
    if light then
        if fission then
            ComponentSetValue2(light,"r",25)
            ComponentSetValue2(light,"g",255)
            ComponentSetValue2(light,"b",190)
        elseif plasma then
            ComponentSetValue2(light,"r",115)
            ComponentSetValue2(light,"g",215)
            ComponentSetValue2(light,"b",255)
        else
            ComponentSetValue2(light,"r",255)
            ComponentSetValue2(light,"g",165)
            ComponentSetValue2(light,"b",75)
        end
        ComponentSetValue2(light,"radius",math.floor(math.max(36,radius*1.6)))
    end
    if GameScreenshake and shake>0 then GameScreenshake(shake,x,y) end
    if GameCreateCosmeticParticle then
        local spark=fission and "spark_teal" or (plasma and "spark_blue" or "spark_yellow")
        local speed=math.max(85,radius*3.8)
        for i=0,11 do
            local a=i*math.pi/6
            local dx,dy=math.cos(a),math.sin(a)
            GameCreateCosmeticParticle(spark,x+dx*3,y+dy*3,1,dx*speed,dy*speed,0,0.10,0.24,false,true,true,true,0,(plasma or fission) and 20 or 90)
        end
    end
    return
end

if age<=ringFrames then
    local t=age/ringFrames
    local ease=1-(1-t)*(1-t)
    local ring=EntityGetFirstComponentIncludingDisabled(id,"SpriteComponent",ringTag)
    if ring then
        local s=targetScale*(0.15+0.85*ease)
        ComponentSetValue2(ring,"special_scale_x",s)
        ComponentSetValue2(ring,"special_scale_y",s)
        ComponentSetValue2(ring,"alpha",math.max(0,0.92*(1-t)))
        if age==ringFrames then EntitySetComponentIsEnabled(id,ring,false)
        elseif EntityRefreshSprite then EntityRefreshSprite(id,ring) end
    end
    local light=EntityGetFirstComponentIncludingDisabled(id,"LightComponent","nh_strike_light")
    if light then
        local lr=math.floor(math.max(0,math.max(36,radius*1.6)*(1-t)))
        ComponentSetValue2(light,"radius",lr)
        if age==ringFrames then EntitySetComponentIsEnabled(id,light,false) end
    end
elseif GameCreateCosmeticParticle and age%5==0 then
    local fade=1-(age-ringFrames)/(110-ringFrames)
    if fade>0.05 then
        local spread=math.max(4,radius*0.35)
        local ox=((age*37)%21-10)*spread/10
        local oy=((age*53)%13-6)*spread/12
        if fission then
            GameCreateCosmeticParticle("spark_teal",x+ox,y+oy,1,0,-24,0,0.16,0.34,false,true,false,true,0,-12)
            if age%10==0 then
                GameCreateCosmeticParticle("spark_teal",x-ox*0.6,y+oy,1,0,-38,0,0.10,0.22,false,true,false,true,0,20)
            end
        elseif plasma then
            GameCreateCosmeticParticle("plasma_fading",x+ox,y+oy,1,0,-18,0,0.16,0.34,false,true,false,true,0,-10)
            if age%10==0 then
                GameCreateCosmeticParticle("spark_blue",x-ox*0.6,y+oy,1,0,-32,0,0.10,0.22,false,true,false,true,0,30)
            end
        else
            GameCreateCosmeticParticle("smoke",x+ox,y+oy,1,0,-24,0,0.35,0.75,false,true,false,true,0,-14)
            if age%10==0 then
                GameCreateCosmeticParticle("spark_yellow",x-ox*0.5,y+oy,1,0,-40,0,0.18,0.38,false,true,false,true,0,25)
            end
        end
    end
end
