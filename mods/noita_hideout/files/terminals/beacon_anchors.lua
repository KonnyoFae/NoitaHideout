local A={}
local root="mods/noita_hideout/files/terminals/"

local function lakeEvidence(x,y,kind)
    if not DoesWorldExistAt(x-8,y-8,x+8,y+8) then return end
    for _,id in ipairs(EntityGetInRadius(x,y,8) or {}) do
        if kind=="return_gate" then
            local gate=EntityGetFirstComponentIncludingDisabled(id,"TeleportComponent")
            if gate then
                local tx,ty=ComponentGetValue2(gate,"target")
                if tx==7522 and ty==-133 then return EntityGetTransform(id) end
            end
        else
            for _,c in ipairs(EntityGetComponentIncludingDisabled(id,"LuaComponent") or {}) do
                if kind=="spirit" and ComponentGetValue2(c,"script_source_file")=="data/entities/animals/boss_spirit/spawner.lua"
                    or kind=="blood" and EntityGetFirstComponentIncludingDisabled(id,"MaterialAreaCheckerComponent")
                    and ComponentGetValue2(c,"script_material_area_checker_success")=="data/scripts/biomes/lake_statue.lua" then
                    return EntityGetTransform(id)
                end
            end
        end
    end
end

local function island(px,py)
    local marker=(EntityGetInRadiusWithTag(px,py,720,"nh_beacon_lake_origin") or {})[1]
    if marker then return EntityGetTransform(marker) end
    -- A continued world may have loaded the island before the mod. Probe only
    -- the tiny footprints of its three native witnesses, including a solved altar.
    if py < -450 or py > 900 then return end
    local world=GetParallelWorldPosition(px,0)
    local offset=world==0 and 0 or world*BiomeMapGetSize()*512
    local expected=offset-13677
    if math.abs(px-expected)>720 then return end
    local x,y=lakeEvidence(expected,93,"spirit")
    if not x then
        x,y=lakeEvidence(expected-383,374,"blood")
        if x then x,y=x+383,y-281 end
    end
    if not x then
        x,y=lakeEvidence(expected-383,74,"return_gate")
        if x then x,y=x+383,y+19 end
    end
    if x then
        EntityLoad(root.."beacon_lake_origin.xml",x,y)
        return x,y
    end
end

local function portalRoom(px,py)
    for _,door in ipairs(EntityGetInRadiusWithTag(px,py,512,"nh_beacon_portal_door") or {}) do
        -- Vanilla enables the six exits only after miniboss_fish. Read the
        -- actual exit so maps replacing that challenge retain their own rules.
        if EntityGetFirstComponent(door,"TeleportComponent") then
            local x,y=EntityGetTransform(door)
            local marker=(EntityGetInRadiusWithTag(x,y,272,"nh_beacon_portal_origin") or {})[1]
            if marker then
                local mx,my=EntityGetTransform(marker)
                return mx-252,my-242
            end
            -- A vanilla teleroom is a full biome cell. Its periodically tagged
            -- exits survive streaming even when generation preceded this mod.
            return math.floor(x/512)*512,math.floor(y/512)*512
        end
    end
end

local function attribute(tag,name)
    return tag:match("%s"..name.."%s*=%s*\"([^\"]+)\"") or tag:match("%s"..name.."%s*=%s*'([^']+)'")
end

local shopImage="data/biome_impl/the_end/the_end_shop.png"
local function readShopScenes(path,plus,seen,shops)
    if seen[path] then return end
    seen[path]=true
    local xml=ModTextFileGetContent(path)
    if not xml then return end
    xml=xml:gsub("<!%-%-.-%-%->","")
    for tag in xml:gmatch("<PixelScene%s[^>]*>") do
        if attribute(tag,"material_filename")==shopImage then
            local x,y=tonumber(attribute(tag,"pos_x")),tonumber(attribute(tag,"pos_y"))
            if x and y then
                local id=x..","..y
                local s=shops[id] or {key=y<0 and "skywork" or "hellwork",x=x,y=y}
                s[plus and "ng" or "normal"]=true
                shops[id]=s
            end
        end
    end
    for child in xml:gmatch("<File>%s*(.-)%s*</File>") do readShopScenes(child,plus,seen,shops) end
end

local function hasShelf(x,y)
    -- The fixed shop image has a long level brick shelf with seven-pixel
    -- thin overhangs at each end. Unrelated floors can pass the top test alone.
    if not DoesWorldExistAt(x+28,y+140,x+224,y+172) then return false end
    local tops=0
    for _,dx in ipairs({40,78,128,174,215}) do
        local hit,_,floor=RaytracePlatforms(x+dx,y+140,x+dx,y+158)
        if hit and floor and math.abs(floor-y-154)<=2 then tops=tops+1 end
    end
    if tops<3 then return false end
    for _,dx in ipairs({40,215}) do
        local hit,_,bottom=RaytraceSurfaces(x+dx,y+169,x+dx,y+156)
        if hit and bottom and math.abs(bottom-y-160)<=2 then return true end
    end
    return false
end

local shopScenes
function A.nearby(px,py)
    local result={}
    local x,y=island(px,py)
    if x then result[#result+1]={key="lakeisland",x=x,y=y} end
    x,y=portalRoom(px,py)
    if x then result[#result+1]={key="portalroom",x=x,y=y} end
    if not shopScenes then
        shopScenes={}
        if ModTextFileGetContent then
            readShopScenes("data/biome/_pixel_scenes.xml",false,{},shopScenes)
            readShopScenes("data/biome/_pixel_scenes_newgame_plus.xml",true,{},shopScenes)
        end
    end
    for _,s in pairs(shopScenes) do
        if math.abs(px-s.x-128)<=640 and math.abs(py-s.y-154)<=440 then
            local plus=(tonumber(SessionNumbersGetValue("NEW_GAME_PLUS_COUNT")) or 0)>0
            if s[plus and "ng" or "normal"] and hasShelf(s.x,s.y) then result[#result+1]=s end
        end
    end
    return result
end
return A
