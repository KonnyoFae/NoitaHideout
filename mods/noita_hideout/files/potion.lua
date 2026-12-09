NHPotion = {}

local empty_flask = "data/entities/items/pickup/potion_empty.xml"
local pickup="data/entities/items/pickup/"
local variants={
    powder_stash={icon="material_pouch",tag="powder_stash",zh="粉末袋",en="Powder pouch"},
    jar={icon="jar",zh="罐子",en="Jar"},
    jar_of_urine={icon="jar",zh="尿罐",en="Urine jar"},
    potion_aggressive={icon="potion_alchemist",tag="projectile_item",zh="炼金师药瓶",en="Alchemist flask"},
}
local fill_scripts={
    ["data/scripts/items/powder_stash.lua"]=true,
    ["data/scripts/items/potion.lua"]=true,
    ["data/scripts/items/potion_aggressive.lua"]=true,
}
local normal_flask_tag = "noita_hideout_standard_flask"
local unstable = "magic_liquid_unstable_teleportation"
local stable = "magic_liquid_teleportation"
local reagent_units = 250
local itemAI=dofile("mods/noita_hideout/files/item_ai_knowledge.lua")

-- These templates differ from the base flask only by their initial fill.
-- Distinct material containers retain their template; mimics remain world entities.
local normal_templates = {}
for _, suffix in ipairs({
    "", "_empty", "_starting", "_water", "_alcohol", "_beer", "_milk",
    "_porridge", "_random_material", "_secret", "_slime", "_vomit",
}) do
    normal_templates["data/entities/items/pickup/potion" .. suffix .. ".xml"] = true
end
normal_templates["data/entities/items/shop_potion.xml"] = true

local function component(entity, kind)
    local id = EntityGetFirstComponentIncludingDisabled(entity, kind)
    return id and id ~= 0 and id or nil
end

function NHPotion.isFlask(entity)
    return entity ~= nil and entity ~= 0 and (EntityHasTag(entity, "potion")
        or (component(entity, "PotionComponent") ~= nil
            and component(entity, "MaterialInventoryComponent") ~= nil))
end

local function normal_path(filename)
    local path = (filename or ""):lower():gsub("\\", "/"):gsub("^%./", "")
    -- EntityGetFilename may include the game directory.
    if path:match("^mods/") then return path end
    return path:match(".*/(mods/.*)") or path:match(".*/(data/entities/.*)") or path
end

local ordinary_art = {
    ["data/ui_gfx/items/potion.png"] = true,
    ["data/items_gfx/potion.png"] = true,
}
-- Installed art helps identify streamed flasks. Patched templates cannot tell
-- us which scripts or instance state the storage format can reconstruct.
function NHPotion.readTemplates()
    local seen = {}
    local function read(path)
        if seen[path] or not path:match("^data/") or not ModDoesFileExist(path) then return end
        seen[path] = true
        local xml = (ModTextFileGetContent(path) or ""):gsub("<!%-%-.-%-%->", "")
        for key, value in xml:gmatch([=[([%w_]+)%s*=%s*["']([^"']+)["']]=]) do
            if (key == "image_file" or key == "ui_sprite") and value:match("^data/[^/]*gfx/.*potion") then
                ordinary_art[value] = true
            end
        end
        for base in xml:gmatch([=[<Base%s+[^>]-file%s*=%s*["']([^"']+)["']]=]) do read(base) end
    end
    for path in pairs(normal_templates) do read(path) end
end

local function ordinary_flask(entity, item)
    if EntityHasTag(entity, "enemy") or component(entity, "AnimalAIComponent") then return false end
    local path = normal_path(EntityGetFilename(entity))
    if normal_templates[path] then return true end
    -- An explicit special or modded template takes precedence over shared art
    -- or tags that it may have inherited from the original bottle.
    if path:match("^mods/") or path:match("^data/entities/items/") or path:match("^data/entities/animals/") then
        return false
    end
    if EntityHasTag(entity, normal_flask_tag) then return true end
    -- Inline player inventory and streamed entities can report the enclosing
    -- file or an empty filename. Recognize the original bottle on the entity.
    if ordinary_art[ComponentGetValue2(item, "ui_sprite")] then return true end
    for _, sprite in ipairs(EntityGetComponentIncludingDisabled(entity, "SpriteComponent") or {}) do
        if ordinary_art[ComponentGetValue2(sprite, "image_file")] then return true end
    end
    for _, lua in ipairs(EntityGetComponentIncludingDisabled(entity, "LuaComponent") or {}) do
        local script = ComponentGetValue2(lua, "script_source_file")
        if script == "data/scripts/items/potion.lua" or script == "data/scripts/items/potion_starting.lua" then
            return true
        end
    end
    return EntityGetName(entity) == "$item_potion" or ComponentGetValue2(item, "item_name") == "$item_potion"
end

local function variant_for(entity,item)
    local path=normal_path(EntityGetFilename(entity))
    local name=path:match("^data/entities/items/pickup/([%w_]+)%.xml$")
    if name and variants[name] then return name end
    if path:match("^mods/") or path:match("^data/entities/items/") or path:match("^data/entities/animals/") then return end
    -- After a save the reported path may reference the player, not the item.
    for key in pairs(variants) do
        if EntityHasTag(entity,"noita_hideout_"..key) then return key end
    end
    local icon=ComponentGetValue2(item,"ui_sprite")
    if icon=="data/ui_gfx/items/material_pouch.png" and EntityHasTag(entity,"powder_stash") then return "powder_stash" end
    if icon=="data/ui_gfx/items/potion_alchemist.png" and EntityHasTag(entity,"projectile_item") then return "potion_aggressive" end
    if icon=="data/ui_gfx/items/jar.png" and ComponentGetValue2(item,"item_name")=="$item_jar" then
        for _,c in ipairs(EntityGetComponentIncludingDisabled(entity,"VariableStorageComponent") or {}) do
            if ComponentGetValue2(c,"name")=="potion_material" and ComponentGetValue2(c,"value_string")=="urine" then return "jar_of_urine" end
        end
        return "jar"
    end
end

local component_types = {
    PhysicsBodyComponent=true, PhysicsImageShapeComponent=true, PhysicsThrowableComponent=true,
    ProjectileComponent=true, VelocityComponent=true, PotionComponent=true, MaterialSuckerComponent=true,
    MaterialInventoryComponent=true, DamageModelComponent=true, ExplodeOnDamageComponent=true,
    PhysicsBodyCollisionDamageComponent=true, SpriteComponent=true, ItemComponent=true, AbilityComponent=true,
    UIInfoComponent=true, SpriteParticleEmitterComponent=true, AudioLoopComponent=true, AudioComponent=true,
    ItemCostComponent=true,
}
local flask_tags = {
    hittable=true, teleportable_NOT=true, item_physics=true, item_pickup=true, potion=true,
    item=true, item_shop=true, glue_NOT=true, extra_potion_capacity=true,
    noita_hideout_transfer_item=true, [normal_flask_tag]=true,
}
local initializers = {
    ["data/scripts/items/potion.lua"]=true, ["data/scripts/items/potion_starting.lua"]=true,
    ["data/scripts/items/potion_water.lua"]=true, ["data/scripts/items/potion_random_material.lua"]=true,
    ["data/scripts/items/potion_secret.lua"]=true,
}
local native_fill_materials = {alcohol=true, beer=true, milk=true, porridge=true, slime=true, vomit=true}
local script_defaults = {
    execute_on_removed=false, execute_every_n_frame=1, execute_times=0,
    limit_how_many_times_per_frame=-1, limit_to_every_n_frame=-1, limit_all_callbacks=false,
    enable_coroutines=false,
}

local function native_callback(field, script, variant)
    if field=="script_item_picked_up" then return script=="data/scripts/items/potion_effect.lua" end
    if field=="script_death" then
        if variant=="potion_aggressive" then return script=="data/scripts/items/potion_glass_break_temporary.lua" end
        return variant~="powder_stash" and script=="data/scripts/items/potion_glass_break.lua"
    end
    if field~="script_source_file" then return false end
    if variant=="powder_stash" or variant=="potion_aggressive" then
        return script=="data/scripts/items/"..variant..".lua"
    end
    if variant then return script=="data/scripts/items/potion.lua" end
    return initializers[script]
end

local function carried_break_hook(entity)
    local player=EntityGetRootEntity(entity)
    if NHEWItems and NHEWItems.enabled() then return NHEWItems.held(player,entity) end
    local bag=EntityGetParent(entity)
    return bag and bag~=0 and player and player~=0 and EntityHasTag(player,"player_unit")
        and EntityGetName(bag)=="inventory_quick" and EntityGetParent(bag)==player
end

local function check_script(c, variant, seen, entity)
    local members = assert(ComponentGetMembers(c), "Cannot inspect flask script")
    local hook, path
    for field in pairs(members) do
        if field:match("^script_") then
            local script = ComponentGetValue2(c,field)
            if script and script~="" then
                assert(native_callback(field,script,variant) and not hook and not seen[field],
                    "Unsupported flask script: "..script.." ("..field..")")
                hook,path = field,script
                seen[field] = true
            end
        end
    end
    if not hook then return end
    if hook~="script_source_file" and not ComponentGetIsEnabled(c) then
        -- Noita can disable the stock break callback on a flask saved in the quick inventory.
        assert(hook=="script_death" and carried_break_hook(entity), "Unsupported flask script: "..path.." (disabled)")
        seen.disabledBreak=true
    end
    -- Native fill and pickup scripts run once. A recurring copy of the same
    -- file has different behavior and would silently disappear on restore.
    for field in pairs(members) do
        local expected = script_defaults[field]
        if field=="execute_on_added" or field=="call_init_function" then expected = hook=="script_source_file" end
        if field=="remove_after_executed" then expected = hook~="script_death" end
        if expected~=nil then
            assert(ComponentGetValue2(c,field)==expected, "Unsupported flask script: "..path.." ("..field..")")
        end
    end
end

local function check_state(entity, variant)
    for tag in (EntityGetTags(entity) or ""):gmatch("[^,]+") do
        local variant_tag = variant and (tag=="noita_hideout_"..variant or tag==variants[variant].tag)
        assert(flask_tags[tag] or variant_tag or (NHEWItems and NHEWItems.runtimeTag(entity,tag)), "Unsupported flask tag: "..tag)
    end
    local seen = {}
    for _, c in ipairs(assert(EntityGetAllComponents(entity), "Cannot inspect flask components")) do
        local kind = ComponentGetTypeName(c)
        if NHEWItems and NHEWItems.metadata(c,kind,seen) then
            -- Transient DES data must not be serialized into the flask.
        elseif kind==itemAI.kind then
            seen.aiKnowledge=itemAI.capture(c,seen.aiKnowledge)
        elseif kind=="LuaComponent" then
            check_script(c,variant,seen,entity)
        elseif kind=="VariableStorageComponent" then
            local name = ComponentGetValue2(c,"name")
            -- potion_material selects the initial fill. Transfer receipts are recreated on issue.
            local value = ComponentGetValue2(c,"value_string")
            local known = (name=="noita_hideout_transfer_id" and ComponentHasTag(c,name))
                or (name=="potion_material" and (not variant and native_fill_materials[value]
                    or variant=="jar_of_urine" and value=="urine"))
            assert(known and not seen[name] and not ComponentGetValue2(c,"value_bool")
                and (ComponentGetValue2(c,"value_int") or 0)==0 and (ComponentGetValue2(c,"value_float") or 0)==0,
                "Unsupported flask state: "..tostring(name))
            seen[name]=true
        elseif kind~="SpriteComponent" or not ComponentHasTag(c,"shop_cost") then
            assert(component_types[kind] and not seen[kind], "Unsupported flask component: "..tostring(kind))
            seen[kind]=true
        end
    end
    return seen.disabledBreak,itemAI.forStorage(seen.aiKnowledge,"potion",entity,variant)
end

local function flask_components(entity)
    local parts = {}
    for _, kind in ipairs({"MaterialInventoryComponent", "MaterialSuckerComponent",
        "PotionComponent", "ItemComponent", "DamageModelComponent"}) do
        parts[kind] = component(entity, kind)
        assert(parts[kind], "Missing flask component: " .. kind)
    end
    return parts
end

local function whole_units(amount)
    return type(amount) == "number" and amount >= 0 and amount <= 2147483647
        and amount == math.floor(amount)
end

local function material_id(name)
    if NHPotion.materialAvailable(name)==false then error("Material unavailable: "..name) end
    local id = CellFactory_GetType(name)
    assert(type(id) == "number" and id >= 0 and CellFactory_GetName(id) == name,
        "Material unavailable: " .. name)
    return id
end

local function read_materials(inventory)
    local counts = ComponentGetValue2(inventory, "count_per_material_type")
    assert(type(counts) == "table", "Could not read flask contents")
    local materials = {}
    for slot, amount in pairs(counts) do
        -- Noita returns a one-indexed Lua array for its zero-indexed material IDs.
        assert(whole_units(amount), "Flask contains a quantity that cannot be restored exactly")
        if amount > 0 then
            local name = CellFactory_GetName(slot - 1)
            assert(type(name) == "string" and name ~= "" and material_id(name) == slot - 1,
                "Unrecognized flask material")
            materials[name] = amount
        end
    end
    return materials
end

local short_names = {
    water = {"水", "Water"},
    [unstable] = {"不稳定传送液", "Unstable teleportatium"},
    [stable] = {"稳定传送液", "Teleportatium"},
    slime = {"黏液", "Slime"},
    magic_liquid_hp_regeneration = {"生命基质", "Healthium"},
    purifying_powder = {"净化粉末", "Purifying powder"},
}

-- The base game gives several distinct warehouse stocks the same display name.
local variant_names={
    gunpowder={"普通火药","Regular gunpowder"},gunpowder_unstable={"炼金火药","Alchemical gunpowder"},
    sand_surface={"地表沙","Surface sand"},sand_petrify={"石化沙","Petrified sand"},
    sandstone_surface={"地表砂岩","Surface sandstone"},
    soil_lush={"肥沃泥土","Lush soil"},soil_lush_dark={"深色肥沃泥土","Dark lush soil"},
    water_fading={"短效水","Fading water"},water_temp={"临时水","Temporary water"},
    slime_green={"绿色黏液","Green slime"},slime_yellow={"黄色黏液","Yellow slime"},
    blood_fading={"短效血液","Fading blood"},
}
for name,label in pairs(variant_names) do short_names[name]=label end

function NHPotion.label(record, lang)
    local names = {}
    for name in pairs(record.materials) do names[#names + 1] = name end
    table.sort(names)
    local variant=variants[record.variant]
    local title=variant and variant[lang=="zh" and "zh" or "en"]
    if #names==0 and title then return title end
    if #names == 0 then return lang == "zh" and "空药瓶" or "Empty flask" end
    local parts = {}
    for _, name in ipairs(names) do
        local localized = short_names[name] and short_names[name][lang == "zh" and 1 or 2] or name
        parts[#parts + 1] = localized .. " " .. record.materials[name]
    end
    return (title and (title.." · ") or "")..table.concat(parts, " + ")
end

local function refresh_name(record)
    record.name = NHPotion.label(record, "en")
    record.label = record.name
    return record
end

function NHPotion.dockSlot(record)
    if record.kind=="potion" then return record.variant=="powder_stash" and 2 or 1 end
end

function NHPotion.carriedDockSlot(entity,item)
    return variant_for(entity,item)=="powder_stash" and 2 or 1
end

-- Only captured native containers with fully understood contents can be dismantled.
function NHPotion.isMaterialContainer(record)
    if not record or record.kind~="potion" or type(record.materials)~="table"
        or type(record.capacity)~="number" or record.capacity<=0
        or (record.variant~=nil and not variants[record.variant]) then return false end
    -- A newer adapter may serialize attachments or additional contents in another table.
    for key,value in pairs(record) do
        if key=="aiKnowledge" then
            if not itemAI.valid(value) then return false end
        elseif key~="materials" and type(value)=="table" and next(value) then return false end
    end
    for name,n in pairs(record.materials) do
        if type(name)~="string" or name=="" or not whole_units(n) or n<=0 then return false end
    end
    return true
end

function NHPotion.isEmptyContainer(record)
    return NHPotion.isMaterialContainer(record) and not next(record.materials)
end

function NHPotion.fillLevel(record)
    local used=0
    for _,n in pairs(record.materials) do used=used+n end
    local cap=record.capacity or 1000
    if record.max_capacity and record.max_capacity>=0 then cap=math.min(cap,record.max_capacity) end
    return used,math.max(0,math.floor(cap))
end

local alchemyResources=dofile("mods/noita_hideout/files/alchemy_resources.lua")
local material_slots,material_catalog,next_catalog_attempt
local resolutions,unknown={},{}

local function read_catalog(refresh)
    if material_catalog and not refresh then return material_catalog end
    local frame=GameGetFrameNum and GameGetFrameNum()
    if not refresh and frame and next_catalog_attempt and frame>=next_catalog_attempt-30 and frame<next_catalog_attempt then return end
    next_catalog_attempt=frame and frame+30
    material_catalog=nil
    local classes={CellFactory_GetAllLiquids,CellFactory_GetAllSands,CellFactory_GetAllGases,CellFactory_GetAllFires,CellFactory_GetAllSolids}
    local known,slots={},{}
    for i=1,5 do
        if not classes[i] then return end
        local ok,names=pcall(classes[i],true,true)
        if not ok or type(names)~="table" or not next(names) then return end
        for _,name in pairs(names) do
            if type(name)~="string" or name=="" then return end
            known[name]=true
            if i<=2 then slots[name]=i end
        end
    end
    -- Air (ID zero in Noita) is absent from the five factory lists. Verify
    -- the name in this engine so an invalid ID resolving to air is not accepted.
    if not CellFactory_GetName or not CellFactory_GetType or not known.water then return end
    local ok,air=pcall(CellFactory_GetName,0)
    if not ok or type(air)~="string" or air=="" then return end
    known[air]=true
    material_catalog,material_slots=known,slots
    return known
end

function NHPotion.materialsReady()
    return read_catalog()~=nil
end

local function available(known,name,recheck)
    if alchemyResources[name] then return true end -- Virtual workshop balances are never orphan cells.
    if not known then return end
    if known[name]~=nil then return known[name] end
    local cached=resolutions[name]
    if not recheck and cached~=nil then
        if cached~=unknown then return cached end
        return
    end
    -- Check an unlisted name once, including cells added by other mods. Never
    -- repeatedly query the engine about a missing name while drawing the UI.
    local ok,id=pcall(CellFactory_GetType,name)
    resolutions[name]=unknown
    if not ok or type(id)~="number" then return end
    if id<0 then resolutions[name]=false
    else
        local resolved,canonical=pcall(CellFactory_GetName,id)
        if not resolved or type(canonical)~="string" or canonical=="" then return end
        if canonical==name then resolutions[name]=true
        elseif id==0 then resolutions[name]=false
        else return end -- Ambiguous alias: never discard it.
    end
    return resolutions[name]
end

function NHPotion.materialAvailable(name)
    if type(name)~="string" or name=="" then return end
    return available(read_catalog(),name)
end

local function missing_contents(item,known,recheck)
    if not known or not NHPotion.isMaterialContainer(item) then return nil,false end
    local missing,identified=nil,true
    for name,amount in pairs(item.materials) do
        local present=available(known,name,recheck)
        if present==nil or alchemyResources[name] then identified=false
        elseif not present then
            missing=missing or {}
            missing[name]=amount
        end
    end
    return missing,identified
end

function NHPotion.inspectContents(item)
    return missing_contents(item,read_catalog())
end

function NHPotion.purgeMaterial(state,request)
    if type(request)~="table" or type(request.key)~="string" or request.key=="" or type(request.amount)~="number"
        or request.amount<=0 or request.revision~=state.revision or state.materials[request.key]~=request.amount then
        return false,"Material stock changed."
    end
    local present=available(read_catalog(true),request.key,true)
    if present==nil then return false,"Material catalog is not ready." end
    if present then return false,"Material is available in this game." end
    state.materials[request.key]=nil
    return true
end

function NHPotion.salvageMissingContainer(state,request)
    if NHStore.level(state,"salvage")==0 then return false,"Facility is locked." end
    if type(request)~="table" or request.kind~="potion" or request.revision~=state.revision then return false,"Inventory slot changed." end
    local index=NHStore.slotIndex(state,"warehouse",request.slot,"potion")
    local row=index and state.warehouse[index]
    if not row or row.id~=request.id or row.item.kind~="potion" then return false,"Inventory slot changed." end
    local missing,ready=missing_contents(row.item,read_catalog(true),true)
    if not ready then return false,"Material catalog is not ready." end
    if not missing or type(request.expected)~="table" then return false,"Container contents changed." end
    for name,amount in pairs(missing) do if request.expected[name]~=amount then return false,"Container contents changed." end end
    for name,amount in pairs(request.expected) do if missing[name]~=amount then return false,"Container contents changed." end end
    local incoming={}
    for name,amount in pairs(row.item.materials) do if not missing[name] then incoming[name]=amount end end
    if not NHStore.canStockMaterials(state,incoming) then return false,"Material storage is full." end
    local yields,nextProgress,_,bonus=NHStore.containerSalvageYields(state,row.item,"store_contents")
    if not yields then return false,"Unsupported salvage item." end
    if not NHStore.canReceiveSalvage(state,yields) then return false,"Resource storage is full." end
    for name,n in pairs(incoming) do state.materials[name]=(state.materials[name] or 0)+n end
    for resource,amt in pairs(yields) do state.resources[resource]=(state.resources[resource] or 0)+amt end
    state.containerSalvageProgress=nextProgress>0 and nextProgress or nil
    table.remove(state.warehouse,index)
    return true,bonus>0 and "matrix_bonus" or nil
end

function NHPotion.materialSlot(name)
    if alchemyResources[name] then return nil end
    if not material_slots then
        local liquidsOk,liquids=pcall(CellFactory_GetAllLiquids,true,true)
        local sandsOk,sands=pcall(CellFactory_GetAllSands,true,true)
        if not liquidsOk or not sandsOk or type(liquids)~="table" or type(sands)~="table"
            or not next(liquids) or not next(sands) then return end
        material_slots={}
        for _,liquid in ipairs(liquids) do material_slots[liquid]=1 end
        for _,powder in ipairs(sands) do material_slots[powder]=2 end
    end
    return material_slots[name]
end

function NHPotion.containerName(record,lang)
    local variant=variants[record.variant]
    if variant then return variant[lang=="zh" and "zh" or "en"] end
    return lang=="zh" and "药瓶" or "Flask"
end

function NHPotion.inventoryIcon(record)
    if record.icon and record.icon~="" then return record.icon end
    local variant=variants[record.variant]
    return "data/ui_gfx/items/"..(variant and variant.icon or "potion")..".png"
end

local pure_colors={}
function NHPotion.contentsColor(record)
    local first=next(record.materials)
    if not first then return end
    if record.color then return record.color end
    local pure=next(record.materials,first)==nil
    if pure and pure_colors[first] then return pure_colors[first] end
    for name in pairs(record.materials) do
        if NHPotion.materialAvailable(name)~=true or alchemyResources[name] then return end
    end
    -- The stored item has no live entity. Ask the same native colour mixer
    -- using only a material inventory, without physics, item scripts or spills.
    local probe=EntityCreateNew("noita_hideout_color_sample")
    if not probe or probe==0 then return end
    local ok,color=pcall(function()
        if not EntityAddComponent2(probe,"MaterialInventoryComponent",{on_death_spill=false,do_reactions=0}) then return end
        EntityAddComponent2(probe,"PotionComponent",{})
        for name,amount in pairs(record.materials) do
            AddMaterialInventoryMaterial(probe,name,amount)
        end
        return GameGetPotionColorUint(probe)
    end)
    EntityKill(probe)
    if ok and color then
        if pure then pure_colors[first]=color end
        return color
    end
end

function NHPotion.materialName(name,lang)
    local special=alchemyResources[name]
    if special then return lang=="zh" and special.zh or special.en end
    if lang and variant_names[name] then
        return variant_names[name][lang=="zh" and 1 or 2]
    end
    if NHPotion.materialAvailable(name)~=true then return name end
    local id=CellFactory_GetType(name)
    if id and id>=0 then
        local label=CellFactory_GetUIName(id)
        if label and label~="" then return GameTextGetTranslatedOrNot(label) end
    end
    return name
end

function NHPotion.storeContents(state,item)
    if not NHStore.canStockMaterials(state,item.materials) then return false,"Material storage is full." end
    for name,amount in pairs(item.materials) do
        state.materials[name]=(state.materials[name] or 0)+amount
    end
    item.materials={}
    item.color=nil
    return true
end

-- Both sides belong to a detached profile draft and are committed together.
function NHPotion.transferMaterial(state,request)
    local index=NHStore.slotIndex(state,"docks",request.slot)
    local row=index and state.docks[index]
    if not row or row.id~=request.storedId then return false,"Inventory slot changed." end
    local item,stock=row.item,state.materials
    if request.unload then
        if not next(item.materials) then return false,"Container is empty." end
        local ok,err=NHPotion.storeContents(state,item)
        if not ok then return false,err end
    else
        local name,n=request.material,request.amount
        if not whole_units(n) or n<1 or NHPotion.materialSlot(name)~=row.slot then return false,"Incompatible material." end
        local used,cap=NHPotion.fillLevel(item)
        n=math.min(n,stock[name] or 0,cap-used)
        if n<=0 then return false,"No stock or free capacity." end
        item.materials[name]=(item.materials[name] or 0)+n
        stock[name]=stock[name]-n
        if stock[name]==0 then stock[name]=nil end
    end
    item.color=nil
    refresh_name(item)
    return true
end

local function capture(entity)
    assert(entity and entity ~= 0, "Missing flask")
    local c = flask_components(entity)
    local variant=variant_for(entity,c.ItemComponent)
    assert(variant or ordinary_flask(entity, c.ItemComponent), "Only a recognized ordinary flask can be stored")
    assert(#(EntityGetAllChildren(entity) or {}) == 0, "This flask has attachments that cannot be restored")
    for _, price in ipairs(EntityGetComponentIncludingDisabled(entity, "ItemCostComponent") or {}) do
        local cost = ComponentGetValue2(price, "cost")
        assert(type(cost) == "number" and cost <= 0, "This flask still has a shop price")
    end
    local disabledBreak,aiKnowledge=check_state(entity,variant)
    local inv = c.MaterialInventoryComponent
    return refresh_name({
        kind = "potion", materials = read_materials(inv), variant=variant, disabledBreak=disabledBreak, aiKnowledge=aiKnowledge,
        -- Powder pouches disable native tinting. Sample their contents without that flag.
        color=variant~="powder_stash" and GameGetPotionColorUint(entity) or nil,
        icon=ComponentGetValue2(c.ItemComponent,"ui_sprite"),
        capacity = ComponentGetValue2(c.MaterialSuckerComponent, "barrel_size"),
        max_capacity = ComponentGetValue2(inv, "max_capacity"),
        reactions = ComponentGetValue2(inv, "do_reactions"),
        hp = ComponentGetValue2(c.DamageModelComponent, "hp"),
        picked = ComponentGetValue2(c.ItemComponent, "has_been_picked_by_player"),
        extra_capacity = EntityHasTag(entity, "extra_potion_capacity"),
    })
end

function NHPotion.snapshot(entity)
    local ok, value = pcall(capture, entity)
    if ok then return value end
    return nil, tostring(value)
end

NHPotion.capture = NHPotion.snapshot

-- Called only after the contents have a confirmed new owner or on failed spawn.
function NHPotion.discard(entity, owner)
    local inv = component(entity, "MaterialInventoryComponent")
    if inv then
        ComponentSetValue2(inv, "on_death_spill", false)
        RemoveMaterialInventoryMaterial(entity, "")
    end
    for _, kind in ipairs({"LuaComponent", "ExplodeOnDamageComponent"}) do
        for _, id in ipairs(EntityGetComponentIncludingDisabled(entity, kind) or {}) do
            EntityRemoveComponent(entity, id)
        end
    end
    if owner and owner ~= 0 then
        GameKillInventoryItem(owner, entity)
    else
        EntityKill(entity)
    end
end

function NHPotion.restore(record, x, y)
    local entity
    local ok, err = pcall(function()
        assert(record.kind == "potion" and type(record.materials) == "table", "Invalid flask record")
        for name, amount in pairs(record.materials) do
            assert(type(name) == "string" and whole_units(amount) and amount > 0, "Invalid material quantity")
            material_id(name)
        end
        assert(not record.variant or variants[record.variant],"Unknown material container template")
        entity = EntityLoad(record.variant and (pickup..record.variant..".xml") or empty_flask, x, y)
        assert(entity and entity ~= 0, "Empty flask failed to spawn")
        if record.disabledBreak then
            local found
            for _,lua in ipairs(EntityGetComponentIncludingDisabled(entity,"LuaComponent") or {}) do
                if native_callback("script_death",ComponentGetValue2(lua,"script_death"),record.variant) then
                    assert(not found,"Duplicate flask break callback")
                    EntitySetComponentIsEnabled(entity,lua,false)
                    found=true
                end
            end
            assert(found,"Could not restore flask break callback")
        end
        local c = flask_components(entity)
        local inv = c.MaterialInventoryComponent
        if record.capacity then ComponentSetValue2(c.MaterialSuckerComponent, "barrel_size", record.capacity) end
        if record.max_capacity then ComponentSetValue2(inv, "max_capacity", record.max_capacity) end
        if record.reactions ~= nil then ComponentSetValue2(inv, "do_reactions", record.reactions) end
        if record.hp then ComponentSetValue2(c.DamageModelComponent, "hp", record.hp) end
        if record.picked ~= nil then ComponentSetValue2(c.ItemComponent, "has_been_picked_by_player", record.picked) end
        if record.extra_capacity then EntityAddTag(entity, "extra_potion_capacity") end
        if record.variant then
            EntityAddTag(entity,"noita_hideout_"..record.variant)
            -- A newly loaded pouch or jar may still have its one-shot random fill pending.
            for _,lua in ipairs(EntityGetComponentIncludingDisabled(entity,"LuaComponent") or {}) do
                if fill_scripts[ComponentGetValue2(lua,"script_source_file")] then EntityRemoveComponent(entity,lua) end
            end
        else EntityAddTag(entity, normal_flask_tag) end
        -- Prevent a modified base template from contributing any extra liquid.
        RemoveMaterialInventoryMaterial(entity, "")
        for name, amount in pairs(record.materials) do
            AddMaterialInventoryMaterial(entity, name, amount)
        end
        local actual = read_materials(inv)
        for name, amount in pairs(record.materials) do
            assert(actual[name] == amount, "Failed to restore: " .. name)
            actual[name] = nil
        end
        assert(next(actual) == nil, "Unexpected material in restored flask")
        itemAI.restore(entity,record.aiKnowledge)
    end)
    if ok then return entity end
    if entity and entity ~= 0 then NHPotion.discard(entity) end
    return nil, tostring(err)
end

function NHPotion.sample(x, y)
    -- Vanilla bottles react while carried. Keep this test fixture stable so the
    -- same 250 + 250 units can be counted on both sides of a storage round-trip.
    return NHPotion.restore({
        kind = "potion", materials = {[unstable] = reagent_units, slime = reagent_units},
        capacity = 1000, reactions = 0,
    }, x, y)
end
