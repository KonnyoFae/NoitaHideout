-- In-world targeting beacon: pulsing light, rising signal sparks, contracting
-- focus ring, and a 0.5 s pre-launch aperture cue at the incoming launch port.
local id=GetUpdatedEntityID()
local data=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent","nh_beacon_data")
if not data then return end

local style=ComponentGetValue2(data,"name") or "fire"
local due=ComponentGetValue2(data,"value_int") or 0
local radius=math.max(12,tonumber(ComponentGetValue2(data,"value_float")) or 32)
local total=math.max(1,tonumber(ComponentGetValue2(data,"value_string")) or 90)
local frame=GameGetFrameNum()
local remaining=math.max(0,due-frame)
local progress=math.min(1,math.max(0,1-remaining/total))
local x,y=EntityGetTransform(id)

local plasma=style=="plasma"
local fission=style=="fission"
local primary=fission and "spark_teal" or (plasma and "spark_blue" or "spark_red")
local accent=fission and "spark_teal" or (plasma and "plasma_fading" or "spark_yellow")
local light=EntityGetFirstComponentIncludingDisabled(id,"LightComponent","nh_beacon_light")
if light then
    local pulse=0.5+0.5*math.sin(frame*(0.22+0.35*progress))
    if fission then
        ComponentSetValue2(light,"r",25)
        ComponentSetValue2(light,"g",255)
        ComponentSetValue2(light,"b",185)
    elseif plasma then
        ComponentSetValue2(light,"r",100)
        ComponentSetValue2(light,"g",200)
        ComponentSetValue2(light,"b",255)
    else
        ComponentSetValue2(light,"r",255)
        ComponentSetValue2(light,"g",95+math.floor(40*pulse))
        ComponentSetValue2(light,"b",45)
    end
    ComponentSetValue2(light,"radius",math.floor(18+16*pulse+8*progress))
end

if GameCreateCosmeticParticle then
    if frame%3==0 then
        GameCreateCosmeticParticle(primary,x,y-2,1,0,-90,0,0.22,0.44,false,true,false,true,0,-12)
        GameCreateCosmeticParticle(accent,x,y-1,1,0,-55,0,0.12,0.24,false,true,false,true,0,0)
    end
    if frame%4==0 then
        local ringR=math.max(6,math.min(radius,120)*(1-0.84*progress))
        local offset=frame*0.09
        for i=0,7 do
            local a=offset+i*math.pi/4
            local dx,dy=math.cos(a),math.sin(a)
            GameCreateCosmeticParticle(primary,x+dx*ringR,y+dy*ringR,1,-dx*14,-dy*14,0,0.08,0.14,false,true,false,false,0,0)
        end
    end
end

local port=EntityGetFirstComponentIncludingDisabled(id,"VariableStorageComponent","nh_beacon_port")
if port and remaining<=30 and ComponentGetValue2(port,"value_int")==0 then
    ComponentSetValue2(port,"value_int",1)
    local sx=tonumber(ComponentGetValue2(port,"value_float")) or x
    local sy=tonumber(ComponentGetValue2(port,"value_string")) or (y-72)
    if GamePlaySound then
        GamePlaySound("data/audio/Desktop/misc.bank","game_effect/teleport/tick",sx,sy)
    end
    if GameCreateCosmeticParticle then
        local dx,dy=x-sx,y-sy
        local len=math.sqrt(dx*dx+dy*dy)
        local ux,uy=len>0.01 and dx/len or 0,len>0.01 and dy/len or 1
        for i=0,11 do
            local a=i*math.pi/6
            local rx,ry=math.cos(a),math.sin(a)
            GameCreateCosmeticParticle(accent,sx+rx*4,sy+ry*4,1,ux*65+rx*28,uy*65+ry*28,0,0.12,0.24,false,true,false,false,0,0)
        end
    end
end
