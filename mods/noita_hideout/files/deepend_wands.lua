-- Known Deepend templates and the callbacks they install. Records describe
-- behavior by ID; script paths are always chosen here or by the game factory.
local D={templates={}}
local items="data/entities/items/"
local proc="data/scripts/gun/procedural/"
local tower=items.."wands/wand_good/wand_good_"
D.spin=proc.."wand_spin_by_speed.lua"
D.sword=items.."pickup/sword_wand.xml"
D.swordScript="data/scripts/items/sword_wand.lua"
D.choice=tower.."pickup.lua"
local towerPaths,initializers,legacy={}, {}, {}
local fixed={}
local oldProcedural
local swordVariables={always_cast_action_1="DE_F_T_L",always_cast_action_2="NOLLA",always_cast_action_3="DE_TELEPORT_PROJECTILE_GRENADE"}
local function register(path,script)
    D.templates[path]=true
    initializers[path]=script
end
register(items.."wand_level_100.xml",proc.."wand_level_100.lua")
register(items.."wand_empty.xml",proc.."wand_level_01.lua")
register(D.sword,proc.."wand_add_always_casts.lua")
for n=1,3 do
    local path=tower..n..".xml"
    register(path,tower..n..".lua")
    towerPaths[path]=true
    legacy["data/items_gfx/wands/custom/good_0"..n..".xml"]={path,"$item_wand_good_"..n}
end
for n=1,2 do
    local prefix=items.."wands/for_speed_run_"..n
    register(prefix..".xml",prefix..".lua")
    legacy["data/items_gfx/wands/custom/speed_run_"..n..".xml"]={prefix..".xml","$item_wand_experimental_"..n}
end
for _,wand in ipairs({{"007","0120","Shiny Rapid bolt wand",1},{"017","1000","Type a Rapid bolt wand",2}}) do
    local path=items.."wands/level_01/wand_"..wand[1]..".xml"
    D.templates[path]=true
    fixed["data/items_gfx/wands/wand_"..wand[2]..".png"]={path,wand[3],wand[4]}
end
function D.enabled() return ModIsEnabled and ModIsEnabled("deep_end") end
function D.required(data)
    return data.deepend and (data.deepend.spin or data.deepend.allSpellsBook or initializers[data.template]
        or data.tags.abyss_wand or data.tags.abyss_frozen_wand)
end
function D.initializer(path,file) return file~="" and initializers[path]==file end
function D.dormant(path,c)
    return path==items.."wand_empty.xml" and ComponentGetValue2(c,"script_source_file")==proc.."wand_level_01.lua"
        and not ComponentGetIsEnabled(c)
end
function D.legacy(entity,ability,item)
    if not D.enabled() then return end
    local sprite=ComponentGetValue2(ability,"sprite_file")
    local label=ComponentGetValue2(item,"item_name")
    local variant=legacy[sprite]
    if variant and label==variant[2] then return variant[1] end
    if sprite=="data/items_gfx/enchanted_crowbar.png" and EntityGetName(entity)=="enchanted crowbar" then
        for _,c in ipairs(EntityGetComponentIncludingDisabled(entity,"LuaComponent") or {}) do
            if ComponentGetValue2(c,"script_source_file")==D.swordScript then return D.sword end
        end
    end
    -- Deepend inserts these numbered vanilla wands as inline player children.
    -- On existing saves use their distinct native names, sprites and sound
    -- components together; procedural wands also use these numbered sprites.
    local entry=fixed[sprite]
    if entry and label=="" and ComponentGetValue2(ability,"ui_name")==entry[2]
        and #(EntityGetComponentIncludingDisabled(entity,"SpriteComponent") or {})==1
        and #(EntityGetComponentIncludingDisabled(entity,"HotspotComponent") or {})==1
        and #(EntityGetComponentIncludingDisabled(entity,"AudioLoopComponent") or {})==entry[3] then
        return entry[1]
    end
    return oldProcedural(entity,ability,sprite)
end

-- Some native members have blank string representations (for example
-- vm_type, count_min and gravity). Use typed values, including both vector
-- axes, when the engine exposes them; keep the raw representation otherwise.
local function settingsOf(c)
    local out={}
    for key,raw in pairs(assert(ComponentGetMembers(c))) do
        if not key:match("^m[A-Z_]") and not key:match("^_") then
            local a,b,d,e=ComponentGetValue2(c,key)
            if b~=nil then
                out[key]=table.concat({a,b,d,e},",")
            elseif a~=nil then out[key]=a
            else out[key]=raw end
        end
    end
    return out
end
local defaults
local function scriptMatches(c,file,tag,settings)
    assert((ComponentGetTags(c) or "")==tag,"Unsupported wand script: "..file.." (tags)")
    if not defaults then
        -- An empty LuaComponent provides this engine's defaults without
        -- running a script, even when a different mod changes the wand XML.
        local probe=EntityCreateNew()
        local ok,values=pcall(function()
            local component=assert(EntityAddComponent2(probe,"LuaComponent",{}))
            return settingsOf(component)
        end)
        EntityKill(probe)
        assert(ok and values,"Could not verify Deepend wand script")
        defaults=values
    end
    for k,raw in pairs(settingsOf(c)) do
        local expected=settings[k]
        if expected==nil then expected=defaults[k] end
        assert(raw==expected,"Unsupported wand script: "..file.." ("..k..")")
    end
end
-- Old saves can lose the source XML. These two templates share the native
-- tier shell. Deepend's superb generator uniquely sets gun_level=101 and a
-- red light; the empty shell instead retains a deliberately disabled native
-- level-01 generator. Never infer either just from its display name.
oldProcedural=function(entity,ability,sprite)
    if ComponentGetValue2(ability,"ui_name")~="Rapid bolt wand" or type(sprite)~="string" then return end
    local level100=ComponentGetValue2(ability,"gun_level")==101 and sprite:match("^data/items_gfx/wands/wand_%d+%.png$")
    local empty
    if not level100 then
        for _,c in ipairs(EntityGetComponentIncludingDisabled(entity,"LuaComponent") or {}) do
            if ComponentGetValue2(c,"script_source_file")==proc.."wand_level_01.lua" and not ComponentGetIsEnabled(c) then
                empty=c
                break
            end
        end
        if not empty then return end
    end
    for _,kind in ipairs({"Sprite","Hotspot","ItemAlchemy","Light","ManaReloader","MaterialAreaChecker","SpriteParticleEmitter","Velocity"}) do
        if #(EntityGetComponentIncludingDisabled(entity,kind.."Component") or {})~=1 then return end
    end
    local counts={["player_projectiles/digger/loop"]=0,["player_projectiles/spray/loop"]=0}
    for _,c in ipairs(EntityGetComponentIncludingDisabled(entity,"AudioLoopComponent") or {}) do
        local event=ComponentGetValue2(c,"event_name")
        if counts[event]==nil or ComponentGetValue2(c,"file")~="data/audio/Desktop/projectiles.bank" then return end
        counts[event]=counts[event]+1
    end
    for _,n in pairs(counts) do if n~=2 then return end end
    if empty then
        local file=proc.."wand_level_01.lua"
        scriptMatches(empty,file,"",{script_source_file=file,execute_on_added=true,remove_after_executed=true})
        return items.."wand_empty.xml"
    end
    local light=EntityGetFirstComponentIncludingDisabled(entity,"LightComponent")
    if ComponentGetValue2(light,"r")==255 and ComponentGetValue2(light,"g")==0 and ComponentGetValue2(light,"b")==0 then
        return items.."wand_level_100.xml"
    end
end
function D.script(c,path,seen)
    local file=ComponentGetValue2(c,"script_source_file")
    if D.dormant(path,c) then
        assert(not seen.dormant,"Unsupported wand script: "..file.." (duplicate)")
        scriptMatches(c,file,"",{script_source_file=file,execute_on_added=true,remove_after_executed=true})
        seen.dormant=true
        return true
    end
    local sword=file==D.swordScript and path==D.sword
    if file==D.spin or sword then
        assert(D.enabled(),"Deepend must be enabled to restore this wand.")
        local id=sword and "sword" or "spin"
        assert(not seen[id],"Unsupported wand script: "..file.." (duplicate)")
        scriptMatches(c,file,sword and "enabled_in_hand" or "enabled_in_world",{script_source_file=file,execute_every_n_frame=1})
        seen[id]=true
        return true
    end
    if towerPaths[path] and ComponentGetValue2(c,"script_item_picked_up")==D.choice then
        error("Pick up this item before storing it.")
    end
    return false
end
function D.variable(c,path,seen)
    if path~=D.sword then return false end
    local name=ComponentGetValue2(c,"name")
    if not swordVariables[name] then return false end
    assert(not seen[name] and ComponentGetTags(c)=="always_cast_action"
        and ComponentGetValue2(c,"value_string")==swordVariables[name]
        and ComponentGetValue2(c,"value_int")==0 and ComponentGetValue2(c,"value_float")==0
        and not ComponentGetValue2(c,"value_bool"),
        "Unsupported wand variable: "..name)
    seen[name]=true
    return true
end
local particleSettings
function D.particle(c,path,seen)
    if path~=D.sword then return false end
    assert(not seen.emitter and ComponentGetTags(c)=="enabled_in_hand","Unsupported wand component: ParticleEmitterComponent")
    if not particleSettings then
        local probe=assert(EntityLoad("mods/noita_hideout/files/deepend_sword_emitter.xml",0,0))
        local ok,values=pcall(function()
            return settingsOf(assert(EntityGetFirstComponentIncludingDisabled(probe,"ParticleEmitterComponent")))
        end)
        EntityKill(probe)
        assert(ok and values,"Could not verify Deepend sword particles")
        particleSettings=values
    end
    for k,v in pairs(settingsOf(c)) do assert(v==particleSettings[k],"Unsupported wand component: ParticleEmitterComponent ("..k..")") end
    seen.emitter=true
    return true
end
function D.finish(entity,path,seen)
    if towerPaths[path] and EntityHasTag(entity,"wand_good") then error("Pick up this item before storing it.") end
    if path==D.sword then
        assert(seen.sword and seen.emitter,"Deepend sword is missing its native behavior.")
        for k in pairs(swordVariables) do assert(seen[k],"Unsupported wand variable: "..k) end
    end
    local record={spin=seen.spin or false,dormant=seen.dormant}
    local _,_,_,sx,sy=EntityGetTransform(entity)
    if sx and sy and (math.abs(sx)~=1 or math.abs(sy)~=1) then
        record.scale={math.abs(sx),math.abs(sy)}
    end
    return record
end
function D.restore(entity,record,path)
    if not record then return end
    -- Never re-arm an absent stock hook. A prior save may legitimately have
    -- lost the visual; a present hook must come from the installed template.
    if not record.spin then
        for _,c in ipairs(EntityGetComponentIncludingDisabled(entity,"LuaComponent") or {}) do
            if ComponentGetValue2(c,"script_source_file")==D.spin then EntityRemoveComponent(entity,c) end
        end
    end
    if path==items.."wand_empty.xml" and not record.dormant then
        for _,c in ipairs(EntityGetComponentIncludingDisabled(entity,"LuaComponent") or {}) do
            if D.dormant(path,c) then EntityRemoveComponent(entity,c) end
        end
    end
    if record.scale then
        local x,y,r,sx,sy=EntityGetTransform(entity)
        local a,b=record.scale[1],record.scale[2]
        assert(type(a)=="number" and a>=0 and a<math.huge and type(b)=="number" and b>=0 and b<math.huge,
            "Invalid Deepend wand scale.")
        a,b=sx<0 and -a or a,sy<0 and -b or b
        EntitySetTransform(entity,x,y,r,a,b)
        EntityApplyTransform(entity,x,y,r,a,b)
    end
end
function D.tower(path) return towerPaths[path]==true end
return D
