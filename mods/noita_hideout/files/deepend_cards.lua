-- Original and Deepend passive cards are made by CreateItemActionEntity. Keep their
-- gameplay state by value and get their code and attachments from that factory.
local D={}
local gun="data/scripts/gun/"
local projectile="data/scripts/projectiles/"
local quick="data/scripts/items/preferred_inventory_manager_quick.lua"
local full="data/scripts/items/preferred_inventory_manager_full.lua"
local activate=gun.."de_shield_activation.lua"
local ghost="data/scripts/animals/tiny_ghost_"
local intervals={
    [projectile.."card_laser_aim.lua"]=30,[projectile.."de_terraprisma_switch.lua"]=1,
    [projectile.."homing_perk_passive.lua"]=-1,[projectile.."knife_sprite_shot.lua"]=-1,
    [quick]=6,[full]=6,[gun.."de_plankter.lua"]=2,[activate]=3,
    [gun.."de_sniper_fire.lua"]=6,[gun.."de_sniper_aim.lua"]=1,[gun.."de_shield_satellite.lua"]=1,
    [projectile.."spore_pod_card.lua"]=45,[projectile.."revenge_swarm_wasp.lua"]=5,
    [ghost.."move.lua"]=1,[ghost.."shoot.lua"]=25,[ghost.."enabled_changed.lua"]=-1,
    [projectile.."touch_grass.lua"]=20,
}
local specs={
    DE_LASER_AIM={projectile.."card_laser_aim.lua"},
    DE_TR_PRISMA={projectile.."de_terraprisma_switch.lua",toggle="de_terraprisma_ai_disabled"},
    DE_HOMING_PASSIVE={projectile.."homing_perk_passive.lua",quick,full,toggle="card_action_lua_enabled"},
    DE_SAKUYA={projectile.."knife_sprite_shot.lua",quick,full,toggle="card_action_lua_enabled"},
    DE_FLOATING_WANNO={gun.."de_plankter.lua",counter=true},
    DE_SNIPERSCOPE={activate,children=1,scope=true},
    DE_ENERGY_SHIELD_BACK={activate,children=1,shields=1},
    DE_ENERGY_SHIELD_POD={activate,children=2,shields=2},
    DE_ENERGY_SHIELD_SATELLITE={activate,gun.."de_shield_satellite.lua",shields=1},
    SPORE_POD={projectile.."spore_pod_card.lua"}, SWARM_WASP={projectile.."revenge_swarm_wasp.lua"},
}
local native={
    ENERGY_SHIELD={native=true,shields=1}, ENERGY_SHIELD_SECTOR={native=true,shields=1},
    TORCH={native=true,children=1},
    TINY_GHOST={ghost.."move.lua",ghost.."shoot.lua",ghost.."enabled_changed.lua",native=true},
    TOUCH_GRASS={projectile.."touch_grass.lua",native=true,handMarker=true},
}
function D.spec(id)
    return native[id] or (specs[id] and ModIsEnabled and ModIsEnabled("deep_end") and specs[id])
end
local function check(ok,id)
    assert(ok,(native[id] and "Unsupported spell attachment: " or "Unsupported Deepend spell configuration: ")..id)
end
local function comps(e,t) return EntityGetComponentIncludingDisabled(e,t) or {} end
local function get(c,k) return ComponentGetValue2(c,k) end
local function same(a,b)
    if type(a)~="table" then return a==b end
    if type(b)~="table" then return false end
    for k,v in pairs(a) do if not same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
function D.script(spec,c)
    if not spec then return end
    local src,shot,changed=get(c,"script_source_file"),get(c,"script_shot"),get(c,"script_enabled_changed")
    for _,path in ipairs(spec) do if path==src or path==shot or path==changed then return path end end
end
function D.counter(spec,c)
    return spec and (spec.counter or spec.handMarker) and get(c,"name")=="" and ComponentGetTags(c)=="enabled_in_hand"
end

local function scriptSettings(c,file,id)
    local out={tags=ComponentGetTags(c) or ""}
    if out.tags=="" then out.enabled=ComponentGetIsEnabled(c) end
    local callbacks=0
    for k in pairs(ComponentGetMembers(c)) do
        if not k:match("^m[A-Z_]") and not k:match("^_") then
            local v=get(c,k)
            out[k]=v
            if k:match("^script_") and v and v~="" then
                check(v==file,id); callbacks=callbacks+1
            end
        end
    end
    local interval=intervals[file]
    local field=file==ghost.."enabled_changed.lua" and "script_enabled_changed" or (interval==-1 and "script_shot" or "script_source_file")
    check(callbacks==1 and out[field]==file and out.execute_every_n_frame==interval
        and not out.execute_on_added and not out.execute_on_removed and not out.remove_after_executed,id)
    return out
end

-- Only the native attachments present on the torch, shields and scope enter
-- this list. Unknown components and grandchildren invalidate the whole item.
local childFields={
    InheritTransformComponent={"use_root_parent","always_use_immediate_parent_rotation","parent_hotspot_tag","only_position","parent_sprite_id","rotate_based_on_x_scale"},
    ParticleEmitterComponent={"emitted_material_name","count_min","count_max","create_real_particles","emit_cosmetic_particles","render_on_grid",
        "area_circle_sector_degrees","gravity","area_circle_radius","velocity_always_away_from_center","lifetime_min","lifetime_max",
        "emission_interval_min_frames","emission_interval_max_frames","airflow_force","airflow_time","airflow_scale","cosmetic_force_create","fade_based_on_lifetime"},
    SpriteComponent={"image_file","has_special_scale","special_scale_x","special_scale_y","offset_x","offset_y"},
    MagicConvertMaterialComponent={"radius","steps_per_frame","loop","is_circle","temperature_reaction_temp","from_material","to_material","from_material_array","to_material_array"},
    EnergyShieldComponent={"radius","damage_multiplier","max_energy","energy_required_to_shield","recharge_speed","sector_degrees"},
}
local function signature(c,kind)
    local fields={ComponentGetTags(c) or ""}
    for _,k in ipairs(childFields[kind]) do
        local a,b=get(c,k)
        fields[#fields+1]=b==nil and tostring(a) or (tostring(a)..","..tostring(b))
    end
    return table.concat(fields,"|")
end
local function inspect(e,id,spec)
    local shape={scripts={},children={},shields={},components={}}
    local refs={shields={}}
    local ewSeen={}
    for _,c in ipairs(EntityGetAllComponents(e) or {}) do
        local kind=ComponentGetTypeName(c)
        -- The card codec checks added pickup scripts, stack counters and
        -- Unseen's hitbox copies separately, including their stored settings.
        if kind~="LuaComponent" and kind~="VariableStorageComponent" and not (kind=="HitboxComponent" and ComponentHasTag(c,"disabled_visual"))
            and not (NHEWItems and NHEWItems.metadata(c,kind,ewSeen)) then
            shape.components[kind]=(shape.components[kind] or 0)+1
        end
    end
    for _,c in ipairs(comps(e,"LuaComponent")) do
        local file=D.script(spec,c)
        if file then
            check(not shape.scripts[file],id)
            shape.scripts[file]=scriptSettings(c,file,id)
        end
    end
    for _,file in ipairs(spec) do check(shape.scripts[file],id) end
    for _,v in ipairs(comps(e,"VariableStorageComponent")) do
        if D.counter(spec,v) then
            check(not refs.counter and get(v,"value_string")=="" and get(v,"value_float")==0
                and not get(v,"value_bool"),id)
            refs.counter=v
        end
    end
    if spec.counter then check(refs.counter and EntityHasTag(e,"de_plankter_wand"),id) end
    if spec.handMarker then check(refs.counter and get(refs.counter,"value_int")==0,id) end
    for _,c in ipairs(comps(e,"EnergyShieldComponent")) do
        refs.shields[#refs.shields+1]=c
        shape.shields[#shape.shields+1]=signature(c,"EnergyShieldComponent")
    end
    local children=EntityGetAllChildren(e) or {}
    check(#children==(spec.children or 0),id)
    for i,child in ipairs(children) do
        check(not (EntityGetAllChildren(child) or {})[1],id)
        local parts={}; shape.children[i]=parts
        local seen={}
        for _,c in ipairs(EntityGetAllComponents(child) or {}) do
            local kind=ComponentGetTypeName(c)
            if NHEWItems and NHEWItems.metadata(c,kind,seen) then
                -- Network identities belong to the current world.
            elseif kind=="LuaComponent" and spec.scope then
                local src=get(c,"script_source_file")
                check(src==gun.."de_sniper_aim.lua" or src==gun.."de_sniper_fire.lua",id)
                check(not shape.scripts[src],id)
                shape.scripts[src]=scriptSettings(c,src,id)
                parts[#parts+1]=src
            elseif kind=="VariableStorageComponent" and spec.scope then
                check(not refs.scope and get(c,"name")=="wand_state" and get(c,"value_float")==0,id)
                local parent=get(c,"value_string")
                check(parent=="NULL_ENTITY" or tonumber(parent)~=nil,id)
                refs.scope=c
                parts[#parts+1]=kind
            else
                check(childFields[kind],id)
                parts[#parts+1]=kind.."|"..signature(c,kind)
                if kind=="EnergyShieldComponent" then refs.shields[#refs.shields+1]=c end
            end
        end
        table.sort(parts)
    end
    check(#refs.shields==(spec.shields or 0),id)
    if spec.scope then check(refs.scope and shape.scripts[gun.."de_sniper_aim.lua"] and shape.scripts[gun.."de_sniper_fire.lua"],id) end
    return shape,refs
end

local factory={}
local function verified(e,id,spec)
    if not factory[id] then
        local probe=CreateItemActionEntity(id,EntityGetTransform(e))
        check(probe and probe~=0,id)
        local ok,shape=pcall(inspect,probe,id,spec)
        EntityKill(probe)
        if not ok then error(shape,0) end
        factory[id]=shape
    end
    local shape,refs=inspect(e,id,spec)
    check(same(shape,factory[id]),id)
    return refs
end
function D.capture(e,id,spec)
    local refs=verified(e,id,spec)
    -- An armed scope has a pending shot tied to a live wand entity ID.
    -- Idle aim tracking rebinds to the new parent on its next update.
    if refs.scope then assert(not get(refs.scope,"value_bool"),"Deepend scope has a pending shot") end
    local state={version=1}
    if spec.toggle then state.toggle=EntityHasTag(e,spec.toggle) end
    if spec.counter then state.count=get(refs.counter,"value_int") end
    if spec.shields then
        state.energy={}
        for i,c in ipairs(refs.shields) do state.energy[i]=get(c,"energy") end
    end
    return state
end
function D.restore(e,id,state)
    local spec=D.spec(id)
    check(spec and type(state)=="table" and state.version==1,id)
    local refs=verified(e,id,spec)
    if refs.scope then
        -- The stock scope tracks a physical parent's ID and shot count.
        -- A restored idle scope must bind afresh, without firing on delivery.
        ComponentSetValue2(refs.scope,"value_int",0)
        ComponentSetValue2(refs.scope,"value_string","NULL_ENTITY")
        ComponentSetValue2(refs.scope,"value_bool",false)
    end
    if spec.toggle then
        if state.toggle then EntityAddTag(e,spec.toggle) else EntityRemoveTag(e,spec.toggle) end
    end
    if spec.counter then
        check(type(state.count)=="number" and state.count==math.floor(state.count) and state.count>=0,id)
        ComponentSetValue2(refs.counter,"value_int",state.count)
    end
    for i,c in ipairs(refs.shields) do
        local n=type(state.energy)=="table" and state.energy[i]
        check(type(n)=="number" and n>=0 and n<math.huge,id)
        ComponentSetValue2(c,"energy",n)
    end
    check(same(state,D.capture(e,id,spec)),id)
end
return D
