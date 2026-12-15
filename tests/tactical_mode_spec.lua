-- Comprehensive test suite for 0.57.0 Tactical Mode vs Casting Mode + Three-Slot Weapons System.
local settings, flags, world = {}, {}, {}
local frame, keys, inventory_open = 1, {}, false
local left_mouse, right_mouse = false, false
local opened_click, model = nil, nil
local player, quick = 1, 2
local entities, next_id, held
local spawnedProjectiles = {}
local sounds = {}

local function reset_entities()
    entities = {
        [player] = {tags = {player_unit = true}, x = 227, y = -85, parent = 0, comps = {}},
        [3] = {tags = {}, x = 0, y = 0, parent = player, name = "inventory_full", comps = {}},
        [quick] = {tags = {}, x = 0, y = 0, parent = player, name = "inventory_quick", comps = {}},
    }
    next_id, held = 100, 0
    spawnedProjectiles = {}
    sounds = {}
end
reset_entities()

function ModSettingGet(k) return settings[k] end
function ModSettingSet(k, v) settings[k] = v end
function HasFlagPersistent(k) return flags[k] == true end
function AddFlagPersistent(k) flags[k] = true end
function GlobalsGetValue(k, d) return world[k] or d end
function GlobalsSetValue(k, v) world[k] = v end
function GameSetPostFxParameter() end
function GameGetFrameNum() return frame end
function SessionNumbersGetValue() return "0" end
function GameIsIntroPlaying() return true end
function GameTextGet() return "English" end
function GameTextGetTranslatedOrNot(k) return k end
function CellFactory_GetType() return -1 end
function ModTextFileGetContent() return nil end
function ModTextFileSetContent() end
function ModIsEnabled() return false end
function GamePrint() end
function GamePlaySound(bank, event, x, y) sounds[#sounds + 1] = {bank = bank, event = event, x = x, y = y} end
function GameEntityPlaySoundLoop() end
function GameScreenshake() end
function GameCreateCosmeticParticle() end
function GameCreateParticle() end
function ProceduralRandomi(_, _, lo) return lo end
function MagicNumbersGetValue(k)
    if k == "GUI_HP_MULTIPLIER" then return "25" end
    if k == "UI_BARS_POS_X" then return "20" end
    if k == "UI_BARS_POS_Y" then return "20" end
    if k == "UI_FULL_INVENTORY_OFFSET_X" then return "170" end
    return k:sub(-1) == "X" and "227" or "-85"
end
function DoesWorldExistAt() return true end
function LoadPixelScene() end
function RaytraceSurfaces() return false end
function RaytracePlatforms() return false end
function RaytraceSurfacesAndLiquiform() return false end
function EntityRefreshSprite() end
function GameGetCameraBounds() return 0, 0, 640, 360 end
function GameGetIsGamepadConnected() return false end
function DEBUG_GetMouseWorld()
    local x, y = EntityGetTransform(player)
    return x + 100, y
end
function InputIsKeyJustDown(key) return keys[key] == true end
function InputIsKeyDown(key) return keys[key] == true end
function InputIsMouseButtonDown(button) return (button == 1 and left_mouse) or (button == 2 and right_mouse) or false end
function InputIsMouseButtonJustDown() return false end
function InputIsMouseButtonJustUp() return false end
function GameIsInventoryOpen() return inventory_open end
function GameHasFlagRun() return false end
function BiomeMapGetName() return "$biome_coalmine" end
function BiomeMapGetSize() return 70, 48 end
function GetParallelWorldPosition() return 0, 0 end
function dofile_once(path)
    if path == "data/scripts/lib/utilities.lua" then return end
    return dofile(path)
end

function EntityGetTransform(id)
    local e = entities[id]
    if not e then return 0, 0, 0, 1, 1 end
    return e.x, e.y, e.rotation or 0, e.scaleX or 1, e.scaleY or 1
end
function EntitySetTransform(id, x, y, r, sx, sy)
    local e = entities[id]
    if not e then return end
    e.x, e.y, e.rotation, e.scaleX, e.scaleY = x, y or 0, r or 0, sx or 1, sy or 1
end
function EntityApplyTransform(id, x, y, r, sx, sy) EntitySetTransform(id, x, y, r, sx, sy) end
function EntityHasTag(id, tag) return entities[id] ~= nil and entities[id].tags[tag] == true end
function EntityAddTag(id, tag) if entities[id] then entities[id].tags[tag] = true end end
function EntityRemoveTag(id, tag) if entities[id] then entities[id].tags[tag] = nil end end
function EntityGetIsAlive(id) return id ~= nil and entities[id] ~= nil end
function EntityGetParent(id) return entities[id] and entities[id].parent or 0 end
function EntityRemoveFromParent(id) if entities[id] then entities[id].parent = 0 end end
function EntityAddChild(p, id) if entities[id] then entities[id].parent = p end end
function EntityGetName(id) return entities[id] and entities[id].name or "" end
function EntityGetFilename(id) return entities[id] and entities[id].file or "" end
function EntityGetTags(id)
    local list = {}
    if entities[id] then for t in pairs(entities[id].tags) do list[#list + 1] = t end end
    return table.concat(list, ",")
end
function EntityGetRootEntity(id)
    if not entities[id] or entities[id].parent == 0 then return id end
    return EntityGetRootEntity(entities[id].parent)
end
function EntityCreateNew(name)
    next_id = next_id + 1
    entities[next_id] = {name = name or "", x = 0, y = 0, parent = 0, tags = {}, comps = {}, tagState = {}}
    return next_id
end
function EntityGetWithTag(tag)
    local list = {}
    for id in pairs(entities) do if EntityHasTag(id, tag) then list[#list + 1] = id end end
    table.sort(list)
    return list
end
function EntityGetInRadius(x, y, r)
    local list = {}
    for id, e in pairs(entities) do
        if (x - e.x)^2 + (y - e.y)^2 <= r * r then list[#list + 1] = id end
    end
    table.sort(list)
    return list
end
function EntityGetInRadiusWithTag(x, y, r, tag)
    local list = {}
    for _, id in ipairs(EntityGetWithTag(tag)) do
        local ex, ey = EntityGetTransform(id)
        if (ex - x)^2 + (ey - y)^2 <= r * r then list[#list + 1] = id end
    end
    return list
end
function EntityGetClosestWithTag(x, y, tag)
    local closest, best = 0, math.huge
    for _, id in ipairs(EntityGetWithTag(tag)) do
        local ex, ey = EntityGetTransform(id)
        local d = (ex - x)^2 + (ey - y)^2
        if d < best then closest, best = id, d end
    end
    return closest
end
function EntityGetAllChildren(parent, tag)
    local list = {}
    for id, e in pairs(entities) do
        if e.parent == parent and (not tag or e.tags[tag]) then list[#list + 1] = id end
    end
    table.sort(list)
    return list
end
function GameGetAllInventoryItems() return EntityGetAllChildren(quick) end
function GamePickUpInventoryItem(_, id) entities[id].parent = quick end
function EntityKill(id)
    entities[id] = nil
    if held == id then held = 0 end
end
function GameKillInventoryItem(p, id) assert(EntityGetRootEntity(id) == p); EntityKill(id) end
function EntitySetComponentsWithTagEnabled(id, tag, enabled)
    if entities[id] then
        entities[id].tagState = entities[id].tagState or {}
        entities[id].tagState[tag] = enabled
    end
end
function EntityAddComponent2(id, kind, fields)
    fields = fields or {}
    if kind == "VariableStorageComponent" and fields.value_int == nil then fields.value_int = 0 end
    if kind == "VariableStorageComponent" and fields.value_float == nil then fields.value_float = 0 end
    fields._type = kind
    entities[id].comps[kind .. (fields._tags or "")] = fields
    entities[id].compList = entities[id].compList or {}
    entities[id].compList[#entities[id].compList + 1] = {kind = kind, fields = fields}
    return fields
end
function EntityGetAllComponents(id)
    local out = {}
    local e = entities[id]
    if not e or not e.compList then return out end
    for _, entry in ipairs(e.compList) do
        if not entry.removed then out[#out + 1] = entry.fields end
    end
    return out
end
function ComponentGetTypeName(c) return c and c._type or "" end
function ComponentGetTags(c) return c and c._tags or "" end
function EntityRemoveComponent(id, c)
    if not entities[id] then return end
    for k, v in pairs(entities[id].comps) do
        if v == c then entities[id].comps[k] = nil end
    end
    for _, entry in ipairs(entities[id].compList or {}) do
        if entry.fields == c then entry.removed = true end
    end
end

local controls = {}
local invComp = {mActiveItem = 0, mActualActiveItem = 0, mDesiredActiveItem = 0, full_inventory_slots_x = 16, full_inventory_slots_y = 1}
function EntityGetFirstComponentIncludingDisabled(id, kind, tag)
    if id == player and kind == "ControlsComponent" then return controls end
    if id == player and kind == "Inventory2Component" then
        invComp.mActiveItem = held
        return invComp
    end
    local e = entities[id]
    if not e then return nil end
    local direct = e.comps[kind .. (tag or "")]
    if direct then return direct end
    if e.compList then
        for _, entry in ipairs(e.compList) do
            if not entry.removed and entry.kind == kind then
                if not tag then return entry.fields end
                local tags = entry.fields._tags or ""
                if ("," .. tags .. ","):find("," .. tag .. ",", 1, true) then return entry.fields end
            end
        end
    end
    return nil
end
function EntityGetFirstComponent(id, kind, tag)
    return EntityGetFirstComponentIncludingDisabled(id, kind, tag)
end
function EntityGetComponentIncludingDisabled(id, kind, tag)
    local c = EntityGetFirstComponentIncludingDisabled(id, kind, tag)
    return c and {c} or {}
end
function ComponentGetValue2(c, key)
    if c == controls then return controls[key] or false end
    if key == "inventory_slot" then return c.slotX or 0, c.slotY or 0 end
    if key == "mVelocity" then return c.vx or 0, c.vy or 0 end
    if key == "offset" then return c.ox or 0, c.oy or 0 end
    return c[key]
end
function ComponentSetValue2(c, key, v, y)
    if key == "inventory_slot" then c.slotX, c.slotY = v, y
    elseif key == "mVelocity" then c.vx, c.vy = v, y
    elseif key == "offset" then c.ox, c.oy = v, y
    else
        c[key] = v
        if c == invComp and key == "mActiveItem" then held = v end
    end
end
function ComponentObjectGetValue2(c, k, m) return c[k] and c[k][m] end
function ComponentObjectSetValue2(c, k, m, v) c[k] = c[k] or {}; c[k][m] = v end
function ComponentObjectGetMembers(c, k) return c and c[k] or {} end
function ComponentGetMembers(c) return c or {} end
function EntityGetTags(id)
    local out = {}
    local e = entities[id]
    if e and e.tags then for t in pairs(e.tags) do out[#out + 1] = t end end
    return table.concat(out, ",")
end
function EntitySetName(id, name) if entities[id] then entities[id].name = name end end
function EntityRefreshSprite() end
function ComponentHasTag(c, tag) return c.tags and c.tags[tag] or false end
function ComponentAddTag(c, tag) c.tags = c.tags or {}; c.tags[tag] = true end
function ComponentRemoveTag(c, tag) if c.tags then c.tags[tag] = nil end end
function EntitySetComponentIsEnabled(_, c, enabled) c.disabled = not enabled end
function ComponentGetIsEnabled(c) return not c.disabled end
function EntityLoadToEntity(path, target)
    entities[target].loadedExtra = entities[target].loadedExtra or {}
    entities[target].loadedExtra[#entities[target].loadedExtra + 1] = path
end
function CreateItemActionEntity(action_id, x, y)
    next_id = next_id + 1
    entities[next_id] = {x = x or 0, y = y or 0, parent = 0, tags = {card_action = true}, comps = {}, tagState = {}}
    EntityAddComponent2(next_id, "ItemActionComponent", {action_id = action_id})
    EntityAddComponent2(next_id, "ItemComponent", {is_frozen = false, permanently_attached = false, uses_remaining = -1})
    return next_id
end
function GameShootProjectile(shooter, sx, sy, tx, ty, proj)
    entities[proj].shotBy = shooter
    entities[proj].shotFrom = {sx, sy}
    entities[proj].shotTarget = {tx, ty}
    spawnedProjectiles[#spawnedProjectiles + 1] = proj
end
function PhysicsBodyIDQueryBodies() return {} end
function PhysicsBodyIDGetFromEntity() return {} end
function RaytracePlatforms() return false end
function RaytraceSurfaces() return false end
function EntityGetFirstHitboxCenter(id) local e = entities[id]; return e and e.x or 0, e and e.y or 0 end
function EntityGetInRadiusWithTag(x, y, radius, tag)
    local out = {}
    local r2 = (radius or 0) ^ 2
    for id, e in pairs(entities) do
        if e.tags and e.tags[tag] then
            local dx, dy = (e.x or 0) - (x or 0), (e.y or 0) - (y or 0)
            if dx * dx + dy * dy <= r2 then out[#out + 1] = id end
        end
    end
    return out
end

function EntityLoad(path, x, y)
    local file = path:match("([^/]+)%.xml$") or path
    next_id = next_id + 1
    entities[next_id] = {file = path, x = x or 0, y = y or 0, parent = 0, tags = {["noita_hideout_" .. file] = true}, comps = {}, tagState = {}}
    if file == "scatter_revolver" or file == "marksman_rifle" or file == "battle_staff" or file == "hunting_bow" then
        local size = ({battle_staff = 120, hunting_bow = 60, scatter_revolver = 36, marksman_rifle = 60})[file]
        EntityAddTag(next_id, "wand")
        EntityAddTag(next_id, "nh_firearm")
        EntityAddComponent2(next_id, "ItemComponent", {item_name = file, ui_sprite = file .. ".png", is_pickable = true, next_frame_pickable = 0, item_pickup_radius = 16})
        EntityAddComponent2(next_id, "AbilityComponent", {mana = size, use_gun_script = true})
        EntityAddComponent2(next_id, "VariableStorageComponent", {_tags = "nh_magazine", name = file, value_int = size, value_float = 1, value_string = "-1"})
        if file == "battle_staff" then EntityAddComponent2(next_id, "VariableStorageComponent", {_tags = "nh_staff_clock", value_int = 0}) end
        if file == "hunting_bow" then EntityAddComponent2(next_id, "VariableStorageComponent", {_tags = "nh_bow_clock", value_int = 0}) end
    elseif file == "hf_blade" or file == "hf_murasama" or file == "dragon_king" then
        EntityAddTag(next_id, "wand")
        EntityAddTag(next_id, "nh_katana")
        EntityAddTag(next_id, "noita_hideout_katana")
        local dur = file == "dragon_king" and 90 or -1
        EntityAddComponent2(next_id, "ItemComponent", {item_name = file, ui_sprite = file .. ".png", uses_remaining = dur, is_pickable = true, next_frame_pickable = 0, item_pickup_radius = 16})
        EntityAddComponent2(next_id, "AbilityComponent", {mana = 60, use_gun_script = true})
        EntityAddComponent2(next_id, "SpriteComponent", {_tags = "enabled_in_hand", image_file = file .. "_sprite.xml", visible = true, z_index = -1.5})
        if file ~= "dragon_king" then
            local magSize = file == "hf_murasama" and 90 or 60
            EntityAddComponent2(next_id, "VariableStorageComponent", {_tags = "nh_magazine", name = file, value_int = magSize, value_float = 1})
        end
    elseif file == "wand_level_01" then
        entities[next_id].tags = {wand = true, item = true}
        EntityAddComponent2(next_id, "ItemComponent", {
            item_name = "$item_wand", ui_sprite = "data/items_gfx/wands/wand_0001.png", ui_description = "",
            always_use_item_name_in_ui = false, is_frozen = false, is_identified = true, uses_remaining = -1,
            is_pickable = true, next_frame_pickable = 0, item_pickup_radius = 16, has_been_picked_by_player = true,
        })
        EntityAddComponent2(next_id, "AbilityComponent", {
            ui_name = "$item_wand", sprite_file = "data/items_gfx/wands/wand_0001.png", use_gun_script = true,
            click_to_use = true, throw_as_item = false, mana = 100, mana_max = 100, mana_charge_speed = 20,
            stat_times_player_has_shot = 0, stat_times_player_has_edited = 0, gun_level = 1, never_reload = false,
            item_recoil_recovery_speed = 15, item_recoil_max = 1, rotate_in_hand = true, rotate_in_hand_amount = 1,
            rotate_hand_amount = 0.7, current_slot_durability = -1, swim_propel_amount = 0, mReloadFramesLeft = 0,
            mNextFrameUsable = 0, mReloadNextFrameUsable = 0,
            gun_config = {actions_per_round = 1, deck_capacity = 4, reload_time = 20, shuffle_deck_when_empty = false},
            gunaction_config = {fire_rate_wait = 10, spread_degrees = 0, speed_multiplier = 1},
        })
        EntityAddComponent2(next_id, "SpriteComponent", {
            _tags = "item,enabled_in_hand", image_file = "data/items_gfx/wands/wand_0001.png",
            offset_x = 0, offset_y = 0, rect_animation = "", next_rect_animation = "", visible = true,
        })
        EntityAddComponent2(next_id, "HotspotComponent", {_tags = "shoot_pos", ox = 8, oy = 0})
    elseif file == "katana_field" then
        EntityAddTag(next_id, "nh_katana_field")
        EntityAddComponent2(next_id, "VariableStorageComponent", {_tags = "nh_katana_field_clock", value_int = 0, value_float = 0, value_string = "", name = ""})
        EntityAddComponent2(next_id, "SpriteComponent", {_tags = "nh_katana_boundary", special_scale_x = 1, special_scale_y = 1})
    elseif NHGuns and NHGuns.types[file] then
        local g = NHGuns.types[file]
        if g.muzzle then
            EntityAddTag(next_id, "nh_support_weapon")
            EntityAddTag(next_id, "nh_loaded_gun")
        else
            EntityAddTag(next_id, "nh_loaded_gun")
        end
        EntityAddComponent2(next_id, "PhysicsBodyComponent", {_tags = "enabled_in_world"})
        EntityAddComponent2(next_id, "PhysicsImageShapeComponent", {image_file = file .. ".png"})
        EntityAddComponent2(next_id, "PhysicsKeepInWorldComponent", {})
        EntityAddComponent2(next_id, "PhysicsThrowableComponent", {})
        EntityAddComponent2(next_id, "VelocityComponent", {_tags = "enabled_in_world"})
        EntityAddComponent2(next_id, "AbilityComponent", {click_to_use = false, throw_as_item = false, rotate_in_hand = true})
        EntityAddComponent2(next_id, "ItemComponent", {item_name = file, ui_sprite = file .. ".png", uses_remaining = g.capacity, is_pickable = true, next_frame_pickable = 0, item_pickup_radius = 16})
        EntityAddComponent2(next_id, "SpriteComponent", {_tags = "enabled_in_hand", image_file = file .. ".png"})
    elseif file == "lost_loadout_crate" then
        EntityAddTag(next_id, "nh_lost_crate")
        EntityAddComponent2(next_id, "VariableStorageComponent", {_tags = "nh_crate_id", value_int = 0, value_string = ""})
    elseif file:match("^multi_") or file:match("^ammo_") or path:find("/projectiles/", 1, true) then
        EntityAddComponent2(next_id, "ProjectileComponent", {mWhoShot = 0, mShooterHerdId = 0, damage_game_effect_entities = ""})
        EntityAddComponent2(next_id, "VelocityComponent", {vx = 0, vy = 0})
    elseif file == "lost_gold_case" then
        EntityAddComponent2(next_id, "VariableStorageComponent", {_tags = "nh_lost_gold", value_string = ""})
    else
        EntityAddComponent2(next_id, "ItemComponent", {item_name = file, ui_sprite = file .. ".png", uses_remaining = 1, is_pickable = true, next_frame_pickable = 0, item_pickup_radius = 16})
    end
    return next_id
end

dofile("mods/noita_hideout/init.lua")
local realDraw = NHUI.draw
NHUI.draw = function(m, dispatch)
    model = m
    if opened_click then dispatch(unpack(opened_click)) end
end
NHUI.shiftDown = function() return false end

local function state() return assert(NHStore.load()) end
local function boot()
    settings, flags, world = {}, {}, {}
    frame = 1
    reset_entities()
    EntityAddComponent2(player, "DamageModelComponent", {hp = 4, max_hp = 4})
    EntityAddComponent2(player, "WalletComponent", {money = 500, mHasReachedInf = false})
    EntityAddComponent2(player, "GenomeDataComponent", {herd_id = 0})
    OnWorldInitialized()
    OnPlayerSpawned(player)
end
local function reloadProfile()
    OnWorldInitialized()
    OnPlayerSpawned(player)
end
local function tick(key, action, arg, button)
    frame = frame + 1
    keys = key and {[key] = true} or {}
    local left = button == "left"
    local right = button == "right"
    left_mouse, right_mouse = left, right
    controls.mButtonDownFire = left
    controls.mButtonDownLeftClick = left
    controls.mButtonDownThrow = right
    controls.mButtonDownRightClick = right
    controls.mButtonDownFire2 = right
    if left then controls.mButtonFrameFire = frame end
    if right then controls.mButtonFrameThrow = frame end
    model = nil
    opened_click = action and {action, arg} or nil
    OnWorldPreUpdate()
    OnWorldPostUpdate()
    return model
end

-- === 1. Catalog, Slot Mapping, Validation & Stacked Support Weapon Equip/Swap/Unequip ===
do
    for _, k in ipairs({"scatter_revolver", "marksman_rifle", "hunting_bow", "battle_staff", "hf_blade", "hf_murasama", "dragon_king"}) do
        assert(NHTacticalWeapons.bayOf(k) == "weaponMulti" and NHTacticalWeapons.slot(k) == 8, "Expected multi bay for " .. k)
        assert(NHTacticalWeapons.isTacticalWeapon(k))
    end
    for _, k in ipairs({"heavy_mg", "auto_grenade", "missile_launcher", "railgun", "heavy_plasma", "bfg", "mini_nuke_launcher"}) do
        assert(NHTacticalWeapons.bayOf(k) == "weaponSupport" and NHTacticalWeapons.slot(k) == 9, "Expected support bay for " .. k)
        assert(NHTacticalWeapons.isSupportWeapon(k))
    end
    for _, k in ipairs({"derringer", "flare_gun", "sedative_launcher", "magic_tube", "fire_tube", "frost_tube", "shock_tube"}) do
        assert(not NHTacticalWeapons.isTacticalWeapon(k), "Small tool launcher must stay in Casting Mode: " .. k)
    end
    assert(#NHTacticalWeapons.primaryOrder == 5, "Primary bay now hosts all 5 Gunsmith chassis")
    for _, k in ipairs({"primary_ar", "primary_smg", "primary_sg", "primary_sr", "primary_lmg"}) do
        assert(NHTacticalWeapons.bayOf(k) == "weaponPrimary" and NHTacticalWeapons.slot(k) == 7, "Expected primary bay for " .. k)
        assert(NHTacticalWeapons.isPrimaryWeapon(k) and NHTacticalWeapons.isTacticalWeapon(k))
    end

    boot()
    local s = state()
    local mgCap = NHGuns.types.heavy_mg.capacity
    s.warehouse[#s.warehouse + 1] = {id = s.nextItemId, slot = 1, item = {kind = "heavy_mg", name = "$nh_hideout_heavy_mg", icon = NHProducts.icons.heavy_mg, remaining = mgCap, count = 2}}
    s.nextItemId = s.nextItemId + 1
    local mgRowId = s.warehouse[#s.warehouse].id
    assert(NHShields.move(s, {source = "warehouse", destination = "gear", kind = "heavy_mg", from = 1, entity = mgRowId}))
    assert(s.weaponSupport and s.weaponSupport.item.kind == "heavy_mg" and s.weaponSupport.item.count == 1 and s.weaponSupport.item.remaining == mgCap)
    -- Remaining 1 unit stays in warehouse!
    local remainIdx = assert(NHStore.slotIndex(s, "warehouse", 1, "heavy_mg"))
    assert(s.warehouse[remainIdx].item.count == 1 and s.warehouse[remainIdx].item.remaining == mgCap)
    -- Unequip back onto warehouse slot 1 merges cleanly back to count = 2!
    assert(NHShields.move(s, {source = "gear", destination = "warehouse", kind = "heavy_mg", entity = s.weaponSupport.id, safeSlot = 1}))
    assert(not s.weaponSupport and s.warehouse[remainIdx].item.count == 2)
    assert(NHStore.commit(s))
end
print("1. Tactical weapon catalog, 7 tool launcher exclusion, reserved Primary bay, and stacked support move passed.")

-- === 2. Toggle, Bay Switching, Vanilla Suppression/Restore, Strict Isolation & Equipped Gun Attachments ===
do
    boot()
    -- Pressing Q with no equipped weapons stays in Casting Mode!
    tick(20)
    assert(not NHTactical.isActive(), "Must not enter Tactical Mode when all 3 weapon bays are empty")

    -- Equip a vanilla wand + water flask in Casting Mode + scatter_revolver in Multi bay + railgun in Support bay
    local vanillaWand = EntityCreateNew("vanilla_wand")
    EntityAddTag(vanillaWand, "wand")
    EntityAddComponent2(vanillaWand, "ItemComponent", {item_name = "wand", ui_sprite = "wand.png"})
    local wandAbility = EntityAddComponent2(vanillaWand, "AbilityComponent", {use_gun_script = true, click_to_use = true, throw_as_item = false, mNextFrameUsable = 0})
    EntityAddChild(quick, vanillaWand)
    local vanillaFlask = EntityCreateNew("vanilla_flask")
    EntityAddComponent2(vanillaFlask, "ItemComponent", {item_name = "flask", ui_sprite = "potion.png"})
    local flaskAbility = EntityAddComponent2(vanillaFlask, "AbilityComponent", {use_gun_script = false, click_to_use = false, throw_as_item = true, mNextFrameUsable = 0})
    local flaskPotion = EntityAddComponent2(vanillaFlask, "PotionComponent", {})
    EntityAddChild(quick, vanillaFlask)
    held = vanillaWand

    local s = state()
    local revId = s.nextItemId; s.nextItemId = s.nextItemId + 1
    local railId = s.nextItemId; s.nextItemId = s.nextItemId + 1
    local modId = s.nextItemId; s.nextItemId = s.nextItemId + 1
    s.weaponMulti = {id = revId, item = {kind = "scatter_revolver", name = "$nh_hideout_scatter_revolver", icon = NHFirearms.items.scatter_revolver.icon, rounds = 36, mode = 1}}
    s.weaponSupport = {id = railId, item = {kind = "railgun", name = "$nh_hideout_railgun", icon = NHProducts.icons.railgun, remaining = 4, count = 1}}
    s.gearRig = {id = s.nextItemId, item = {kind = "ammo_rig", name = "$nh_hideout_ammo_rig", icon = NHFirearms.rigs.ammo_rig.icon, reserve = 120, pointsVersion = 1}}
    s.nextItemId = s.nextItemId + 1
    s.safe[#s.safe + 1] = {id = modId, slot = 1, item = NHFirearms.mods.card(NHFirearms.mods.byId.blast)}
    assert(NHStore.commit(s))
    reloadProfile()

    -- Test custom tactical_key (X = 27)
    settings["noita_hideout.tactical_key"] = "27"
    tick(20) -- Q ignored when bound to X
    assert(not NHTactical.isActive())
    tick(27) -- X enters Tactical Mode!
    assert(NHTactical.isActive() and NHTactical.activeBay() == "weaponMulti")
    local virtualRev = assert(NHTactical.activeWeapon(player))
    assert(EntityHasTag(virtualRev, "nh_tactical_held"))
    assert(entities[vanillaWand].tagState["enabled_in_hand"] == false, "Vanilla held sprite must hide in Tactical Mode")
    assert(wandAbility.click_to_use == false and wandAbility.mNextFrameUsable >= frame + 2, "Vanilla wand must be guarded from casting in Tactical Mode")
    assert(flaskAbility.throw_as_item == false and flaskPotion.disabled == true, "Vanilla flask must be guarded from spraying/throwing in Tactical Mode")
    assert(held == vanillaWand, "Vanilla mActiveItem must remain untouched")

    -- Press left mouse while in Tactical Mode: controls + delay lines suppressed AND wand guarded, while virtual revolver fires!
    spawnedProjectiles = {}
    controls.mButtonDownDelayLineFire = 1
    tick(nil, nil, nil, "left")
    assert(controls.mButtonDownFire == false and controls.mButtonDownLeftClick == false and controls.mButtonDownDelayLineFire == 0, "Vanilla fire + delay line must be suppressed in Tactical Mode")
    assert(#spawnedProjectiles == 1 and model.ammo.rounds == 35 and NHTactical.bloom() > 0)

    -- Switch to Support bay via key [3] (scancode 32)
    tick(32)
    assert(NHTactical.activeBay() == "weaponSupport")
    local virtualRail = assert(NHTactical.activeWeapon(player))
    assert(EntityHasTag(virtualRail, "noita_hideout_railgun"))

    -- Switch back to Multi bay via real Noita wheel action (ChangeItemR)
    controls.mButtonDownChangeItemR = true
    controls.mButtonFrameChangeItemR = frame + 1
    tick()
    controls.mButtonDownChangeItemR = false
    assert(NHTactical.activeBay() == "weaponMulti")

    -- ESC Pause restores vanilla wand/flask cleanly and despawns virtual proxy (safe Save & Quit!), then unpause seamlessly restores Tactical Mode!
    OnPausedChanged(true, false)
    assert(wandAbility.click_to_use == true and flaskAbility.throw_as_item == true and not flaskPotion.disabled, "Pause must restore pristine vanilla wand/flask before Save & Quit")
    assert(not NHTactical.activeWeapon(player), "Pause must detach virtual held proxy before Save & Quit")
    tick()
    assert(NHTactical.isActive() and NHTactical.activeWeapon(player) and wandAbility.click_to_use == false, "Resuming from pause restores Tactical Mode seamlessly")

    -- Exit Tactical Mode (X = 27): restores vanilla sprite & wand/flask guards immediately on Frame 0!
    tick(27)
    assert(not NHTactical.isActive() and not NHTactical.activeWeapon(player))
    assert(entities[vanillaWand].tagState["enabled_in_hand"] == true, "Vanilla held sprite must restore on exit")
    assert(wandAbility.click_to_use == true and wandAbility.mNextFrameUsable <= frame, "Vanilla wand must be immediately castable on Frame 0 after exiting Tactical Mode")
    assert(flaskAbility.throw_as_item == true and not flaskPotion.disabled, "Vanilla flask must restore cleanly on exit")
    assert(held == vanillaWand)

    -- Strict vanilla isolation: secure_withdraw & take_gear refuse moving tactical weapons into inventory_quick!
    settings["noita_hideout.tactical_key"] = "20"
    inventory_open = true
    tick()
    tick(nil, "take_gear", {parent = quick, lane = "wand", xslot = 1, yslot = 0, storedId = revId, kind = "scatter_revolver"})
    assert(state().weaponMulti and state().weaponMulti.id == revId, "take_gear must block tactical weapons entering vanilla quickbar")

    -- Open Gun Attachments popup directly on equipped weaponMulti (container = "gear", safeSlot = 8) and socket blast core!
    tick(nil, "open_container", {container = "gear", entity = revId, kind = "scatter_revolver", safeSlot = 8})
    assert(tick().gunId == revId)
    tick(nil, "move_gun_attachment", {gunId = revId, container = "safe", entity = modId, from = 1, targetCell = 1})
    assert(state().weaponMulti.item.configured == "blast/", "Equipped tactical firearm must accept ammo attachment directly!")
    inventory_open = false
    tick()
end
print("2. Tactical Mode toggle/keybind, bay switch, vanilla suppression/restore, strict isolation and gear gun attachments passed.")

-- === 3. Pure-Lua Ballistics: Speed Mod, Frost Status, Blast Impact Spawn & Tarot Refill ===
do
    boot()
    local s = state()
    local revId = s.nextItemId; s.nextItemId = s.nextItemId + 1
    s.weaponMulti = {id = revId, item = {kind = "scatter_revolver", name = "$nh_hideout_scatter_revolver",
        icon = NHFirearms.items.scatter_revolver.icon, rounds = 36, mode = 1, configured = "frost/speed"}}
    assert(NHStore.commit(s))
    reloadProfile()
    tick(20) -- Enter Tactical Mode
    spawnedProjectiles = {}
    tick(nil, nil, nil, "left")
    assert(#spawnedProjectiles == 1)
    local proj = spawnedProjectiles[1]
    local vel = EntityGetFirstComponentIncludingDisabled(proj, "VelocityComponent")
    local vx, vy = ComponentGetValue2(vel, "mVelocity")
    local speed = math.sqrt(vx * vx + vy * vy)
    assert(math.abs(speed - 640 * 1.5) < 2, "Speed flight mod must boost velocity by 1.5x, got " .. tostring(speed))
    local shot = EntityGetFirstComponentIncludingDisabled(proj, "ProjectileComponent")
    assert(shot.damage_game_effect_entities:find("effect_frozen.xml", 1, true), "Frost core must attach freeze status")
    local imp = EntityGetFirstComponentIncludingDisabled(proj, "VariableStorageComponent", "nh_ammo_impact")
    assert(imp and imp.value_string:find("ammo_frost.xml", 1, true), "Core must attach impact trigger")

    -- Simulate projectile removal -> ammo_impact_spawn.lua spawns ammo_frost.xml owned by player!
    local beforeCount = #spawnedProjectiles
    GetUpdatedEntityID = function() return proj end
    dofile("mods/noita_hideout/files/projectiles/ammo_impact_spawn.lua")
    assert(#spawnedProjectiles == beforeCount + 1)
    local impactEntity = spawnedProjectiles[#spawnedProjectiles]
    assert(entities[impactEntity].file:find("ammo_frost.xml", 1, true) and entities[impactEntity].shotBy == player)

    -- Tarot refillDraft refills equipped weaponMulti magazine!
    local draft = state()
    draft.weaponMulti.item.rounds = 10
    assert(NHTarot.refillDraft(draft))
    assert(draft.weaponMulti.item.rounds == 36, "Tarot refillDraft must top up equipped tactical firearm magazine")
end
print("3. Pure-Lua ballistics (1.5x speed, status effects, impact core script) and Tarot refill passed.")

-- === 4. Ground Heavy Support Pickup Auto-Draw, Swap-Out & Last-Shot Depletion ===
do
    boot()
    local s = state()
    s.gearBackpack = {id = s.nextItemId, item = {kind = "backpack_1", name = "$nh_hideout_backpack_1", icon = NHBackpacks.types.backpack_1.icon}}
    s.nextItemId = s.nextItemId + 1
    assert(NHStore.commit(s))
    reloadProfile()
    tick()
    assert(not NHTactical.isActive())

    -- Drop a ground mini_nuke_launcher (3 rounds) right beside player and press E!
    local nukeGround = EntityLoad("mods/noita_hideout/files/items/mini_nuke_launcher.xml", 230, -85)
    controls.mButtonDownInteract = true
    controls.mButtonFrameInteract = frame + 1
    tick()
    controls.mButtonDownInteract = false
    assert(not EntityGetIsAlive(nukeGround), "Ground support weapon must be picked up")
    assert(state().weaponSupport and state().weaponSupport.item.kind == "mini_nuke_launcher" and state().weaponSupport.item.remaining == 3)
    assert(NHTactical.isActive() and NHTactical.activeBay() == "weaponSupport", "Picking up support weapon must AUTO-ENTER Tactical Mode and draw Support!")

    -- Fire 1 mini nuke (3 -> 2 remaining live in memory; persisted cleanly on swap/pause/depletion!)
    spawnedProjectiles = {}
    tick(nil, nil, nil, "left")
    assert(#spawnedProjectiles == 1 and model.tactical.supportRemaining == 2)

    -- Pick up a second ground support weapon (railgun) while mini_nuke_launcher is equipped:
    -- old mini_nuke_launcher (2 rounds left!) moves cleanly to Backpack, railgun equips & stays drawn!
    local railGround = EntityLoad("mods/noita_hideout/files/items/railgun.xml", 230, -85)
    controls.mButtonDownInteract = true
    controls.mButtonFrameInteract = frame + 1
    tick()
    controls.mButtonDownInteract = false
    assert(not EntityGetIsAlive(railGround))
    assert(state().weaponSupport and state().weaponSupport.item.kind == "railgun" and state().weaponSupport.item.remaining == NHGuns.types.railgun.capacity)
    assert(NHTactical.isActive() and NHTactical.activeBay() == "weaponSupport")
    local bpIdx = assert(NHStore.slotIndex(state(), "backpack", 1, "mini_nuke_launcher"))
    assert(state().backpack[bpIdx].item.remaining == 2, "Swapped-out support weapon must preserve exact remaining rounds in backpack!")

    -- Fire all 4 railgun rounds (semiCooldown = 12 or charge = 18; railgun has charge = 18, let's check!)
    -- Actually let's set uses_remaining = 1 on the active railgun entity and fire the final shot to test atomic depletion!
    local railHeld = assert(NHTactical.activeWeapon(player))
    local ic = EntityGetFirstComponentIncludingDisabled(railHeld, "ItemComponent")
    ComponentSetValue2(ic, "uses_remaining", 1)
    -- Railgun has charge = 36 frames: hold left mouse for 38 frames to fire final round!
    for i = 1, 38 do tick(nil, nil, nil, "left") end
    tick()
    assert(not state().weaponSupport, "Depleted support weapon must be removed cleanly from state.weaponSupport")
    assert(not NHTactical.isActive(), "Depleting last equipped tactical weapon must cleanly exit Tactical Mode")
end
print("4. Ground support weapon auto-draw, live swap-out to backpack, and last-round depletion passed.")

-- === 5. Legacy inventory_quick Auto-Migration & Rescue/True Death Drops ===
do
    boot()
    -- Place a legacy katana + heavy_mg directly inside vanilla inventory_quick (simulating an old pre-0.57.0 save)
    local legacyBlade = EntityLoad("mods/noita_hideout/files/items/hf_blade.xml", 227, -85)
    local legacyMg = EntityLoad("mods/noita_hideout/files/items/heavy_mg.xml", 227, -85)
    EntityAddChild(quick, legacyBlade)
    EntityAddChild(quick, legacyMg)
    frame = 59
    tick() -- frame 60 triggers migration!
    assert(not EntityGetIsAlive(legacyBlade) and not EntityGetIsAlive(legacyMg), "Legacy mod weapons must migrate out of vanilla quickbar")
    assert(state().weaponMulti and state().weaponMulti.item.kind == "hf_blade")
    assert(state().weaponSupport and state().weaponSupport.item.kind == "heavy_mg")

    -- Rescue drop packs weaponMulti + weaponSupport into Lost Loadout Crate, preserves gearLink & safe!
    local s = state()
    s.insuranceActive, s.insuranceSerial = true, 1
    s.gearLink = {id = s.nextItemId, item = {kind = "remote_terminal", name = "$nh_hideout_remote_terminal", icon = NHProducts.icons.remote_terminal, remaining = 5}}
    s.nextItemId = s.nextItemId + 1
    assert(NHStore.commit(s))
    tick()
    local crateId = NHDeathDrop.packRescueCrate(s, 300, -40)
    assert(crateId and not s.weaponMulti and not s.weaponSupport and s.gearLink ~= nil)
    assert(s.lostCrates[crateId].gear.weaponMulti.item.kind == "hf_blade")
    assert(s.lostCrates[crateId].gear.weaponSupport.item.kind == "heavy_mg")

    -- One-click Loot All re-equips both weapons!
    local ok, emptied, moved = NHDeathDrop.lootAll(s, crateId)
    assert(ok and emptied and moved == 2)
    assert(s.weaponMulti.item.kind == "hf_blade" and s.weaponSupport.item.kind == "heavy_mg")

    -- True death (endRun) permanently clears all equipped weapons!
    assert(NHStore.endRun(s, s.runSerial))
    assert(not s.weaponPrimary and not s.weaponMulti and not s.weaponSupport and s.gearLink ~= nil)
end
print("5. Legacy inventory_quick migration, rescue crate weapon recovery, and true death permanent loss passed.")

-- === 6. Dedicated Tactical Mode HUD, Crosshairs & Live DMZ Weapon Bays ===
do
    local uiImages, uiTexts = {}, {}
    GUI_OPTION = {NonInteractive = 1, NoPositionTween = 2}
    function GuiCreate() return 1 end
    function GuiStartFrame() uiImages, uiTexts = {}, {} end
    function GuiZSet() end
    function GuiZSetForNextWidget() end
    function GuiOptionsAddForNextWidget() end
    function GuiColorSetForNextWidget() end
    function GuiGetScreenDimensions() return 640, 360 end
    function GuiGetImageDimensions(_, path)
        if path and path:find("weapon_bay", 1, true) then return 61, 13 end
        return 20, 20
    end
    function GuiGetTextDimensions(_, text, scale) return #(text or "") * 5 * (scale or 1), 9 * (scale or 1) end
    function GuiImage(_, id, x, y, path, alpha, sx, sy)
        uiImages[id] = {id = id, x = x, y = y, path = path, alpha = alpha, sx = sx, sy = sy}
    end
    function GuiImageNinePiece(_, id, x, y, w, h) uiImages[id] = {id = id, x = x, y = y, w = w, h = h} end
    function GuiText(_, x, y, text) uiTexts[#uiTexts + 1] = {x = x, y = y, text = text} end
    function GuiButton() return false end
    function GuiTooltip() end
    function GuiIdPushString() end
    function GuiIdPop() end
    function GuiAnimateBegin() end
    function GuiAnimateEnd() end
    function GuiAnimateAlphaFadeIn() end
    function GuiBeginScrollContainer() end
    function GuiEndScrollContainer() end
    function GuiLayoutBeginVertical() end
    function GuiLayoutEnd() end
    function GuiGetPreviousWidgetInfo() return false, false, false, 0, 0, 0, 0 end

    local prevCam = GameGetCameraBounds
    GameGetCameraBounds = function() return 0, -200, 640, 360 end
    local tacticalHud = dofile("mods/noita_hideout/files/tactical_hud.lua")
    local reticleAmmo = dofile("mods/noita_hideout/files/reticle_ammo.lua")
    local tr = function(zh) return zh end

    -- Casting Mode (active = false): draws nothing!
    GuiStartFrame()
    tacticalHud.drawReticle(1, player, {active = false}, nil, nil, nil, 640, 360, tr)
    tacticalHud.drawWeaponBar(1, {active = false}, nil, nil, 640, 360, tr, 0)
    assert(next(uiImages) == nil and #uiTexts == 0, "Casting Mode must draw zero Tactical HUD elements")

    -- Tactical Mode: renders all 4 weapon family crosshairs + bottom 3-slot weapon bar, while reticle_ammo yields!
    for _, fam in ipairs({"firearm", "charge", "katana", "support"}) do
        GuiStartFrame()
        local tac = {
            active = true, bay = fam == "support" and "weaponSupport" or "weaponMulti",
            kind = fam == "support" and "railgun" or fam == "katana" and "hf_blade" or fam == "charge" and "hunting_bow" or "scatter_revolver",
            family = fam, keyName = "Q", bloom = 0.5, supportRemaining = fam == "support" and 3 or nil,
            slots = {
                {bay = "weaponPrimary", key = "1", zh = "主武器", en = "Primary", shortZh = "主", shortEn = "PRI", reserved = true, active = false},
                {bay = "weaponMulti", key = "2", zh = "多功能", en = "Multi-role", shortZh = "多", shortEn = "MUL", active = fam ~= "support", kind = "scatter_revolver", rounds = 30, max = 36, icon = NHFirearms.items.scatter_revolver.icon},
                {bay = "weaponSupport", key = "3", zh = "支援武器", en = "Support", shortZh = "支", shortEn = "SUP", active = fam == "support", kind = "railgun", remaining = 3, max = 4, icon = NHProducts.icons.railgun},
            },
        }
        local ammo = fam ~= "support" and {rounds = 30, max = 36, charge = fam == "charge" and 2 or nil, reloadProgress = fam == "firearm" and 0.5 or nil} or nil
        local katana = fam == "katana" and {kind = "hf_blade", charge = 0.6} or nil
        -- reticle_ammo yields cleanly in Tactical Mode!
        reticleAmmo(1, player, ammo, nil, 640, 360, tac)
        assert(not uiImages[7830], "reticle_ammo must yield in Tactical Mode (no double reticle)")
        -- tactical_hud draws distinct crosshair + 3-slot bar!
        tacticalHud.drawReticle(1, player, tac, ammo, katana, nil, 640, 360, tr)
        tacticalHud.drawWeaponBar(1, tac, ammo, katana, 640, 360, tr, 20)
        assert(uiImages[7850], "Expected Tactical Crosshair ticks for family " .. fam)
        assert(uiImages[7900] and uiImages[7924] and uiImages[7938] and uiImages[7952], "Expected Tactical Mode badge and 3 bay cards")
    end
    GameGetCameraBounds = prevCam
end
print("6. Tactical Mode HUD (4 crosshairs, 3-slot weapon bar, reticle_ammo yield) passed.")

-- === 7. Live DMZ Wide Weapon Bays Drag-Drop & Strict Vanilla Native Rejection ===
do
    local uiImages, uiTexts = {}, {}
    local mx, my = 0, 0
    local mDown, mJustDown, mJustUp = false, false, false
    local lastId
    function GuiStartFrame() uiImages, uiTexts, lastId = {}, {}, nil end
    function GuiImage(_, id, x, y, path, alpha, sx, sy)
        local iw, ih = 20, 20
        if path and path:find("weapon_bay", 1, true) then iw, ih = 61, 13
        elseif path and path:find("1px_white", 1, true) then iw, ih = 1, 1 end
        local w, h = iw * (sx or 1), ih * (sy or sx or 1)
        uiImages[id] = {id = id, x = x, y = y, w = w, h = h, path = path, alpha = alpha}
        lastId = id
    end
    function GuiGetPreviousWidgetInfo()
        local img = lastId and uiImages[lastId]
        if not img then return false, false, false, 0, 0, 0, 0 end
        local hov = mx >= img.x and mx < img.x + img.w and my >= img.y and my < img.y + img.h
        return false, false, hov, img.x, img.y, img.w, img.h
    end
    function DEBUG_GetMouseWorld() return mx, my end
    function GameGetCameraBounds() return 0, 0, 640, 360 end
    function InputIsMouseButtonDown(b) return b == 1 and mDown end
    function InputIsMouseButtonJustDown(b) return b == 1 and mJustDown end
    function InputIsMouseButtonJustUp(b) return b == 1 and mJustUp end

    local prevNHUI = NHUI
    local dragEngine = dofile("mods/noita_hideout/files/ui_drag.lua")
    dragEngine.resetCalibration()
    dofile("mods/noita_hideout/files/ui.lua")
    local drawFn = NHUI.draw

    local dispatched = {}
    local function dispatch(act, req) dispatched[#dispatched + 1] = {action = act, req = req} end
    local uiModel = {
        open = true, near = true, mode = "case", lang = "zh",
        capacity = 4, backpackCapacity = 0, revision = 1, maxUses = 5, stormInset = 0,
        secure_loot = {
            [1] = {id = 701, kind = "scatter_revolver", name = "多功能左轮", icon = NHFirearms.items.scatter_revolver.icon, rounds = 36, mode = 1},
        },
        backpack_loot = {},
        gear = {
            weaponSupport = {id = 702, kind = "heavy_mg", name = "重机枪", icon = NHProducts.icons.heavy_mg, remaining = 320, count = 1},
        },
        native_slots = {
            {key = "native", lane = "wand", col = 0, xslot = 0, yslot = 0, parent = quick},
            {key = "native", lane = "tool", col = 4, xslot = 0, yslot = 0, parent = quick},
        },
        warehouse = {wand = {}, supplies = {}, equipment = {}},
        warehouse_capacity = {wand = 8, spell = 8, containers = 8, supplies = 8, equipment = 8, collection = 8, materials = 8},
        docks = {}, materials = {}, essences = {},
        progression = {expansion = {}, upgrade = {}}, recipes = {}, shopGoods = {},
    }
    local function step(x, y, mode)
        frame = frame + 1
        mx, my = x, y
        mJustDown = mode == "press"
        mDown = mode == "press" or mode == "hold"
        mJustUp = mode == "release"
        dispatched = {}
        drawFn(uiModel, dispatch)
        return dispatched[1]
    end

    -- Warm up frame so `fresh` clears
    step(0, 0, "idle")
    step(0, 0, "idle")
    local safe1 = assert(uiImages[1001])
    local multiBay = assert(uiImages[1012])   -- 4 safe + 6 gear -> 1011 = weaponPrimary, 1012 = weaponMulti, 1013 = weaponSupport!
    local supportBay = assert(uiImages[1013])

    -- 7a. Drag scatter_revolver from Safe[1] onto live Multi-role Weapon Bay -> move_gear (safeSlot = 8)!
    step(safe1.x + 8, safe1.y + 8, "press")
    step(multiBay.x + 15, multiBay.y + 6, "hold")
    local res = step(multiBay.x + 15, multiBay.y + 6, "release")
    assert(res and res.action == "move_gear" and res.req.destination == "gear" and res.req.kind == "scatter_revolver" and res.req.safeSlot == 8,
        "Dragging revolver onto live Multi-role Weapon Bay must dispatch move_gear to slot 8")

    -- 7b. Drag scatter_revolver from Safe[1] onto empty vanilla native wand slot (20..40, 20..40) -> REJECTED!
    step(safe1.x + 8, safe1.y + 8, "press")
    step(28, 28, "hold")
    res = step(28, 28, "release")
    assert(not res, "Dragging tactical firearm onto vanilla quickbar must be rejected")

    -- 7c. Drag heavy_mg from live Support Weapon Bay onto empty vanilla native tool slot -> REJECTED!
    step(supportBay.x + 15, supportBay.y + 6, "press")
    step(108, 28, "hold")
    res = step(108, 28, "release")
    assert(not res, "Dragging support weapon from bay onto vanilla quickbar must be rejected")

    -- 7d. Clicking equipped scatter_revolver in Multi-role Weapon Bay dispatches open_container (container = "gear")!
    uiModel.gear.weaponMulti = {id = 701, kind = "scatter_revolver", name = "多功能左轮", icon = NHFirearms.items.scatter_revolver.icon, rounds = 36, mode = 1}
    uiModel.revision = 2
    step(0, 0, "idle")
    step(multiBay.x + 15, multiBay.y + 6, "press")
    res = step(multiBay.x + 15, multiBay.y + 6, "release")
    assert(res and res.action == "open_container" and res.req.container == "gear" and res.req.safeSlot == 8 and res.req.entity == 701,
        "Clicking equipped firearm in Multi-role Weapon Bay must open Gun Attachments with container='gear'")
    NHUI = prevNHUI
end
print("7. Live DMZ wide weapon bays (drag-to-equip, vanilla rejection, gear attachment click) passed.")

-- === 8. 0.57.2 Regressions: Support<->Multi Switching, Zero Tool Bleed-through, 360° Support Rotation ===
do
    -- Restore standard tactical_mode_spec mouse/world stubs after Section 7 UI drag tests
    local aimX, aimY = 327, -85
    local wheelJustDown = {}
    function DEBUG_GetMouseWorld() return aimX, aimY end
    function GameGetCameraBounds() return 0, 0, 640, 360 end
    function InputIsMouseButtonDown(button) return (button == 1 and left_mouse) or (button == 2 and right_mouse) or false end
    function InputIsMouseButtonJustDown(button) return wheelJustDown[button] == true end
    function InputIsMouseButtonJustUp() return false end

    boot()
    -- Put a vanilla wand (slot 1) AND a tactical tool launcher (derringer, slot 5) in vanilla quickbar
    local wand = EntityCreateNew("vanilla_wand")
    EntityAddTag(wand, "wand")
    EntityAddComponent2(wand, "ItemComponent", {item_name = "Wand", inventory_slot = 0, slotX = 0, slotY = 0})
    EntityAddComponent2(wand, "AbilityComponent", {click_to_use = true, throw_as_item = false, use_gun_script = true, mNextFrameUsable = 0})
    EntityAddChild(quick, wand)

    local tool = EntityLoad("mods/noita_hideout/files/items/derringer.xml", 227, -85)
    local toolIc = EntityGetFirstComponentIncludingDisabled(tool, "ItemComponent")
    ComponentSetValue2(toolIc, "inventory_slot", 4, 0)
    EntityAddChild(quick, tool)
    held = wand
    entities[wand].tagState.enabled_in_hand = true
    entities[tool].tagState.enabled_in_hand = false

    -- Equip BOTH Multi-role (scatter_revolver) AND Support (heavy_mg)
    local rev = EntityLoad("mods/noita_hideout/files/items/scatter_revolver.xml", 227, -85)
    EntityAddChild(quick, rev)
    assert(NHTransfers.deposit(state(), player, "gear", rev, 8))

    local hmg = EntityLoad("mods/noita_hideout/files/items/heavy_mg.xml", 227, -85)
    assert(NHTransfers.pickupTo(state(), player, hmg, "gear", 9))
    reloadProfile()

    -- Force-draw Support weapon (simulating picking up a ground heavy support weapon)
    assert(NHTactical.forceDraw(state(), player, "weaponSupport"))
    assert(NHTactical.isActive() and NHTactical.activeBay() == "weaponSupport")

    -- 8a. Mouse wheel scroll down + delayed C++ ControlsComponent ChangeItemR echo on Frame+1
    -- MUST switch Support -> Multi ONCE and NOT bounce back to Support!
    frame = frame + 1
    keys = {}
    wheelJustDown = {[5] = true}
    controls.mButtonCountChangeItemR = 1
    controls.mButtonDownChangeItemR = true
    controls.mButtonFrameChangeItemR = frame
    OnWorldPreUpdate()
    assert(NHTactical.activeBay() == "weaponMulti", "Single scroll down must switch Support -> Multi")
    assert(controls.mButtonCountChangeItemR == 0 and controls.mButtonCountChangeItemL == 0,
        "suppressControls must zero mButtonCountChangeItemR/L so vanilla quickbar never scrolls")
    OnWorldPostUpdate()
    assert(NHTactical.activeBay() == "weaponMulti")

    -- Frame+1: delayed ControlsComponent ChangeItemR echo arrives from C++ ControlsSystem
    frame = frame + 1
    wheelJustDown = {}
    controls.mButtonCountChangeItemR = 1
    controls.mButtonDownChangeItemR = true
    controls.mButtonFrameChangeItemR = frame
    OnWorldPreUpdate()
    OnWorldPostUpdate()
    assert(NHTactical.activeBay() == "weaponMulti",
        "Delayed ChangeItemR echo on Frame+1 must be swallowed, NOT bounce back to Support!")

    -- 8b. Direct bay keys (3 / numpad 3 -> Support, 2 / numpad 2 -> Multi) + gamepad ChangeItemR after cooldown
    tick(32) -- Key_3
    assert(NHTactical.activeBay() == "weaponSupport", "Key 3 must draw Support")
    tick(90) -- Numpad 2
    assert(NHTactical.activeBay() == "weaponMulti", "Numpad 2 must draw Multi-role")
    tick(91) -- Numpad 3
    assert(NHTactical.activeBay() == "weaponSupport", "Numpad 3 must draw Support")
    tick(31) -- Key_2
    assert(NHTactical.activeBay() == "weaponMulti", "Key 2 must draw Multi-role")

    -- Advance >3 frames so gamepad ChangeItemR path is open, then trigger gamepad RB once
    for _ = 1, 4 do tick() end
    frame = frame + 1
    wheelJustDown = {}
    controls.mButtonCountChangeItemR = 1
    controls.mButtonDownChangeItemR = true
    controls.mButtonFrameChangeItemR = frame
    OnWorldPreUpdate()
    OnWorldPostUpdate()
    assert(NHTactical.activeBay() == "weaponSupport", "Gamepad ChangeItemR after cooldown must cycle Multi -> Support")

    -- 8c. Support weapon Box2D/Ability stripping + 360° aim rotation (positive scale + special_scale_y flip)
    local supHeld = assert(NHTactical.activeWeapon(player))
    assert(not EntityGetFirstComponentIncludingDisabled(supHeld, "PhysicsBodyComponent"), "Box2D PhysicsBodyComponent must be stripped on nh_tactical_held")
    assert(not EntityGetFirstComponentIncludingDisabled(supHeld, "PhysicsImageShapeComponent"), "PhysicsImageShapeComponent must be stripped on nh_tactical_held")
    assert(not EntityGetFirstComponentIncludingDisabled(supHeld, "PhysicsKeepInWorldComponent"), "PhysicsKeepInWorldComponent must be stripped on nh_tactical_held")
    assert(not EntityGetFirstComponentIncludingDisabled(supHeld, "PhysicsThrowableComponent"), "PhysicsThrowableComponent must be stripped on nh_tactical_held")
    local supAb = EntityGetFirstComponentIncludingDisabled(supHeld, "AbilityComponent")
    assert(supAb and not ComponentGetIsEnabled(supAb), "AbilityComponent must be disabled on nh_tactical_held so C++ cannot reset rotation")

    local supSprite = assert(EntityGetFirstComponentIncludingDisabled(supHeld, "SpriteComponent", "enabled_in_hand"))
    assert(ComponentGetValue2(supSprite, "update_transform") == true and ComponentGetValue2(supSprite, "update_transform_rotation") == true)

    -- Aim upper-right -> angle ~ -atan2(50, 100), scale=(1,1), special_scale_y > 0
    aimX, aimY = 327, -135
    tick()
    local _, _, rotR, sxR, syR = EntityGetTransform(supHeld)
    assert(math.abs(rotR - math.atan2(-50, 100)) < 0.05, "Support weapon must rotate toward upper-right cursor")
    assert(sxR == 1 and syR == 1, "Support entity scale must remain positive (1,1)")
    assert(ComponentGetValue2(supSprite, "special_scale_y") > 0, "Right-facing support sprite must have positive special_scale_y")

    -- Aim lower-left -> angle ~ atan2(60, -100), scale=(1,1), special_scale_y < 0
    aimX, aimY = 127, -25
    tick()
    local _, _, rotL, sxL, syL = EntityGetTransform(supHeld)
    assert(math.abs(rotL - math.atan2(60, -100)) < 0.05, "Support weapon must rotate toward lower-left cursor")
    assert(sxL == 1 and syL == 1, "Left-facing support entity scale must remain positive (1,1)")
    assert(ComponentGetValue2(supSprite, "special_scale_y") < 0, "Left-facing support sprite must mirror via negative special_scale_y")
    assert(math.abs(rotL - rotR) > 1.5, "Support weapon rotation must actually change across directions")

    -- Also verify railgun (no displaySprite/heldSprite) gets has_special_scale + 360° rotation!
    local rail = EntityLoad("mods/noita_hideout/files/items/railgun.xml", 227, -85)
    controls.mButtonDownInteract = true
    controls.mButtonFrameInteract = frame + 1
    aimX, aimY = 127, -185 -- upper-left
    tick()
    controls.mButtonDownInteract = false
    assert(NHTactical.isActive() and NHTactical.activeBay() == "weaponSupport")
    local railHeld = assert(NHTactical.activeWeapon(player))
    local railSprite = assert(EntityGetFirstComponentIncludingDisabled(railHeld, "SpriteComponent", "enabled_in_hand"))
    local _, _, railRot, railSx, railSy = EntityGetTransform(railHeld)
    assert(math.abs(railRot - math.atan2(-100, -100)) < 0.05, "Railgun must rotate toward upper-left cursor")
    assert(railSx == 1 and railSy == 1, "Railgun entity scale must remain positive (1,1)")
    assert(ComponentGetValue2(railSprite, "has_special_scale") == true and ComponentGetValue2(railSprite, "special_scale_y") < 0,
        "Railgun must enable has_special_scale and mirror cleanly on left aim")

    -- 8d. Zero tactical tool bleed-through in Tactical Mode even when C++ Inventory2System flips mActiveItem mid-tick!
    frame = frame + 1
    keys = {[34] = true} -- Key_5 (vanilla tool slot 5)
    OnWorldPreUpdate()
    -- Simulate C++ Inventory2System switching mActiveItem to derringer and turning on its enabled_in_hand!
    held = tool
    entities[tool].tagState.enabled_in_hand = true
    entities[wand].tagState.enabled_in_hand = false
    OnWorldPostUpdate()
    assert(held == wand, "lockVanillaActiveItem must snap mActiveItem back to savedVanillaItem")
    assert(entities[tool].tagState.enabled_in_hand == false,
        "Tactical tool enabled_in_hand MUST be forced false before render (zero bleed-through!)")
    assert(entities[wand].tagState.enabled_in_hand == false,
        "Saved vanilla wand enabled_in_hand MUST also stay false in Tactical Mode")

    -- 8e. Exit Tactical Mode (Q) -> select derringer in Casting Mode -> fully visible & fires normally!
    tick(20) -- Q -> exit Tactical Mode
    assert(not NHTactical.isActive())
    assert(held == wand and entities[wand].tagState.enabled_in_hand == true, "Saved wand must restore on exit")
    assert(entities[tool].tagState.enabled_in_hand == false, "Non-active tool stays hidden until selected")
    -- Switch to derringer in Casting Mode and left-click fire
    held = tool
    entities[tool].tagState.enabled_in_hand = true
    entities[wand].tagState.enabled_in_hand = false
    aimX, aimY = 327, -85
    local beforeShot = #spawnedProjectiles
    tick(nil, nil, nil, "left")
    assert(#spawnedProjectiles == beforeShot + 1, "Tactical tool (derringer) must fire normally in Casting Mode after Tactical Mode")
end
print("8. 0.57.2 regressions (wheel echo dedup, 360° support rotation, zero tool bleed-through) passed.")

-- 9. Wand editing regression: NEVER spam Inventory2Component.mForceRefresh = true across frames!
-- Continuous mForceRefresh=true aborts Noita's vanilla spell-drag inside wands on the very next frame.
do
    boot()
    local function make_wand(slotX)
        local w = EntityCreateNew("vanilla_wand_" .. slotX)
        EntityAddTag(w, "wand")
        EntityAddComponent2(w, "ItemComponent", {item_name = "wand", ui_sprite = "wand.png", slotX = slotX, slotY = 0})
        EntityAddComponent2(w, "AbilityComponent", {use_gun_script = true, click_to_use = true, throw_as_item = false, mNextFrameUsable = 0})
        EntityAddChild(quick, w)
        return w
    end
    local wand1 = make_wand(0)
    local wand2 = make_wand(1)
    held = wand1
    local s = state()
    s.weaponMulti = {id = s.nextItemId, item = {kind = "scatter_revolver", name = "$nh_hideout_scatter_revolver", icon = NHFirearms.items.scatter_revolver.icon, rounds = 36, mode = 1}}
    s.nextItemId = s.nextItemId + 1
    assert(NHStore.commit(s))
    reloadProfile()

    local refreshCount = 0
    local origSet = ComponentSetValue2
    ComponentSetValue2 = function(c, key, v, y)
        if c == invComp and key == "mForceRefresh" and v == true then
            refreshCount = refreshCount + 1
        end
        return origSet(c, key, v, y)
    end

    -- 9a. Casting Mode (Tactical Mode OFF): 10 frames gameplay + 10 frames Tab open -> ZERO mForceRefresh!
    assert(not NHTactical.isActive())
    inventory_open = false
    for _ = 1, 10 do tick() end
    assert(refreshCount == 0, "Casting Mode gameplay must NEVER write mForceRefresh=true (got " .. refreshCount .. ")")

    inventory_open = true
    for _ = 1, 10 do tick(nil, nil, nil, "left") end
    assert(refreshCount == 0, "Casting Mode wand editing (Tab open) must NEVER write mForceRefresh=true (got " .. refreshCount .. ")")
    assert(controls.mButtonDownLeftClick == true and controls.mButtonDownFire == true,
        "Casting Mode wand editing must NOT suppress vanilla LeftClick/Fire drag state")
    inventory_open = false
    tick() -- Frame closes panel cleanly

    -- 9b. Tactical Mode ON -> open Tab -> restore runs ONCE on frame 0, then ZERO mForceRefresh across frames 1..10!
    tick(20) -- Enter Tactical Mode
    assert(NHTactical.isActive())
    refreshCount = 0
    inventory_open = true
    tick() -- Frame 0 of Tab opening: restores vanilla hand once
    assert(refreshCount == 1, "Opening Tab from Tactical Mode should restore vanilla hand exactly ONCE (got " .. refreshCount .. ")")

    refreshCount = 0
    for _ = 1, 10 do tick(nil, nil, nil, "left") end
    assert(refreshCount == 0, "Subsequent frames with Tab open in Tactical Mode must NEVER spam mForceRefresh (got " .. refreshCount .. ")")
    assert(controls.mButtonDownLeftClick == true and controls.mButtonDownFire == true,
        "Tactical Mode with Tab open must NOT suppress vanilla wand-spell LeftClick/Fire dragging")

    -- Switching vanilla wand while Tab is open must be respected when Tab closes!
    held = wand2
    inventory_open = false
    tick() -- Close Tab (panel closes on post-update)
    tick() -- Resume Tactical Mode -> adopts wand2 as savedVanillaItem
    assert(held == wand2, "Closing Tab must preserve the vanilla wand selected while editing wands")
    tick(20) -- Exit Tactical Mode -> restores wand2
    assert(not NHTactical.isActive() and held == wand2, "Exiting Tactical Mode must restore the updated vanilla wand")

    ComponentSetValue2 = origSet
end
print("9. Wand editing regression (zero mForceRefresh spam in Casting & Tactical Mode) passed.")

-- 10. Katana Tactical Mode regression: back-layer sheath pose + Zandatsu (Blade Mode) & stasis dash!
do
    boot()
    EntityAddComponent2(player, "SpriteComponent", {_tags = "character", z_index = 0.6})
    local wand = EntityCreateNew("vanilla_wand_k")
    EntityAddTag(wand, "wand")
    EntityAddComponent2(wand, "ItemComponent", {item_name = "wand", ui_sprite = "wand.png", slotX = 0, slotY = 0})
    EntityAddComponent2(wand, "AbilityComponent", {use_gun_script = true, click_to_use = true, throw_as_item = false, mNextFrameUsable = 0})
    EntityAddChild(quick, wand)
    held = wand

    local s = state()
    s.weaponMulti = {id = s.nextItemId, item = NHKatanas.item("hf_blade")}
    s.nextItemId = s.nextItemId + 1
    s.gearShield = {id = s.nextItemId, item = {kind = "shield_basic", name = "$nh_hideout_shield_basic", icon = NHShields.types.shield_basic.icon, charge = 2 * NHShields.cell, repair = 0, delay = 0}}
    s.nextItemId = s.nextItemId + 1
    assert(NHStore.commit(s))
    reloadProfile()

    -- Enter Tactical Mode with hf_blade
    tick(20)
    assert(NHTactical.isActive() and NHTactical.activeBay() == "weaponMulti")
    local blade = assert(NHTactical.activeWeapon(player))
    assert(EntityHasTag(blade, "nh_tactical_held") and EntityHasTag(blade, "noita_hideout_katana"))
    assert(held == wand and held ~= blade, "mActiveItem remains vanilla wand while katana is nh_tactical_held")

    -- Verify katana_visual mounted the blade behind player's body (z_index > 0.6) and hid front sprite!
    local frontSprite = assert(EntityGetFirstComponentIncludingDisabled(blade, "SpriteComponent", "enabled_in_hand"))
    assert(frontSprite.visible == false, "Katana front SpriteComponent must stay hidden while posed on back")
    local mounts = EntityGetAllChildren(blade, "nh_katana_mount")
    assert(#mounts == 1, "Katana must have nh_katana_mount back-layer child")
    local mountSprite = assert(EntityGetFirstComponentIncludingDisabled(mounts[1], "SpriteComponent"))
    assert(mountSprite.z_index > 0.6, "Katana mount must render BEHIND player body (z_index > 0.6, got " .. tostring(mountSprite.z_index) .. ")")

    -- Run the real katana_visual_tick.lua on nh_tactical_held -> must NOT kill nh_katana_mount or expose front sprite!
    local prevUpdated = GetUpdatedEntityID
    GetUpdatedEntityID = function() return blade end
    dofile("mods/noita_hideout/files/katana_visual_tick.lua")
    GetUpdatedEntityID = prevUpdated
    assert(EntityGetIsAlive(mounts[1]), "katana_visual_tick.lua MUST NOT kill nh_katana_mount on nh_tactical_held!")
    assert(frontSprite.visible == false, "katana_visual_tick.lua MUST NOT unhide front sprite in Tactical Mode!")

    -- Opening Tab hides nh_katana_mount cleanly; closing Tab re-mounts behind back
    inventory_open = true
    tick()
    assert(#(EntityGetAllChildren(blade, "nh_katana_mount") or {}) == 0, "Opening Tab must hide nh_katana_mount")
    inventory_open = false
    tick()
    tick()
    assert(#(EntityGetAllChildren(blade, "nh_katana_mount") or {}) == 1, "Closing Tab must restore nh_katana_mount")

    -- Hold RMB for 36 frames (0.6s) -> Zandatsu / Blade Mode MUST activate, spend 0.5 shield cell, and stay active!
    local katanaField = dofile("mods/noita_hideout/files/katana_field.lua")
    local chargeBefore = state().gearShield.item.charge
    for i = 1, 38 do
        tick(nil, nil, nil, "right")
    end
    assert(model and model.katana and model.katana.plunder and model.katana.plunder > 0,
        "Holding RMB 0.6s with hf_blade in Tactical Mode MUST activate Zandatsu / Blade Mode!")
    assert(state().gearShield.item.charge < chargeBefore, "Blade Mode must spend half a shield cell")
    local activeFields = EntityGetWithTag("nh_katana_field")
    assert(#activeFields == 1 and katanaField.active(activeFields[1]), "Katana field must stay active for nh_tactical_held!")
    -- Simulate separate-VM katana_field_tick.lua ticking on subsequent frames
    for _ = 1, 5 do
        tick()
        katanaField.tick(activeFields[1])
        assert(katanaField.active(activeFields[1]), "Blade Mode field must NOT cancel during Tactical Mode ticks!")
    end
    -- Right-click press exits Blade Mode cleanly
    tick(nil, nil, nil, "right")
    assert(not katanaField.active(activeFields[1]), "Second RMB press must exit Blade Mode")

    -- Dragon King in Tactical Mode: LMB 18f short stasis + RMB 36f Blade Mode + Q exit cancels field
    s = state()
    s.weaponMulti = {id = s.nextItemId, item = NHKatanas.item("dragon_king")}
    s.nextItemId = s.nextItemId + 1
    assert(NHStore.commit(s))
    reloadProfile()
    tick(20) -- Enter Tactical Mode with dragon_king
    assert(NHTactical.isActive())
    local dk = assert(NHTactical.activeWeapon(player))
    assert(EntityHasTag(dk, "nh_tactical_held"))
    for _ = 1, 20 do tick(nil, nil, nil, "left") end
    assert(model and model.katana and model.katana.stasis and model.katana.stasis > 0,
        "Holding LMB with dragon_king in Tactical Mode must open short stasis field")
    tick() -- release LMB -> dash & close short stasis
    for _ = 1, 38 do tick(nil, nil, nil, "right") end
    assert(model and model.katana and model.katana.plunder and model.katana.plunder > 0,
        "Holding RMB with dragon_king in Tactical Mode must activate Blade Mode")
    assert(ComponentGetValue2(EntityGetFirstComponentIncludingDisabled(dk, "ItemComponent"), "uses_remaining") == 89,
        "Dragon King Blade Mode must spend 1 durability (90 -> 89)")
    local dkField = assert(EntityGetWithTag("nh_katana_field")[1])
    assert(katanaField.active(dkField))
    tick() -- release RMB
    tick(20) -- Q -> exit Tactical Mode must immediately terminate Blade Mode field!
    assert(not NHTactical.isActive() and not katanaField.active(dkField),
        "Exiting Tactical Mode must immediately deactivate katana Blade Mode field")
end
print("10. Katana Tactical Mode regression (back-sheath pose, visual tick guard, Zandatsu & Dragon King stasis) passed.")

-- 11. End-to-end Shift+Click quick-transfer regression: vanilla wand <-> warehouse <-> backpack/safe & gear quick-unequip!
do
    boot()
    inventory_open = true
    local wand = EntityLoad("data/entities/items/wand_level_01.xml", 227, -85)
    local wandIc = EntityGetFirstComponentIncludingDisabled(wand, "ItemComponent")
    ComponentSetValue2(wandIc, "inventory_slot", 0, 0)
    EntityAddChild(quick, wand)
    held = wand

    local s = state()
    s.weaponMulti = {id = s.nextItemId, item = NHKatanas.item("hf_blade")}
    s.nextItemId = s.nextItemId + 1
    assert(NHStore.commit(s))
    reloadProfile()
    tick()

    local prevQuick = NHUI.quickTarget
    local prevShift = NHUI.shiftDown
    local shiftOn = false
    local quickTargetSlot = nil
    NHUI.shiftDown = function() return shiftOn end
    NHUI.quickTarget = function() return quickTargetSlot end

    -- 11a. Shift+Click vanilla wand near hideout -> deposits into warehouse
    local nativeWand
    for _, slot in ipairs(model.native_slots) do
        if slot.entity == wand then nativeWand = slot; break end
    end
    assert(nativeWand and nativeWand.kind == "wand")
    quickTargetSlot = nativeWand
    shiftOn = true
    tick(nil, nil, nil, "left")
    shiftOn = false
    quickTargetSlot = nil
    assert(not EntityGetIsAlive(wand) and #state().warehouse == 1 and state().warehouse[1].item.kind == "wand",
        "Shift+Click vanilla wand near hideout must deposit into warehouse")

    -- 11b. Shift+Click equipped hf_blade in gear bay -> unequips cleanly to warehouse!
    tick()
    local equippedRow = assert(state().weaponMulti)
    quickTargetSlot = {key = "gear", entity = equippedRow.id, kind = "hf_blade", safeSlot = 8}
    shiftOn = true
    tick(nil, nil, nil, "left")
    shiftOn = false
    quickTargetSlot = nil
    assert(state().weaponMulti == nil and #state().warehouse == 2,
        "Shift+Click equipped tactical weapon in gear bay must unequip cleanly to warehouse")

    -- 11c. Fallback quick_transfer dispatch (mod slot when PreUpdate missed) transfers wand warehouse -> native hand ONCE!
    tick()
    local storedWand = state().warehouse[1]
    tick(nil, "quick_transfer", {key = "warehouse", entity = storedWand.id, kind = "wand", safeSlot = storedWand.slot})
    assert(#state().warehouse == 1 and #(EntityGetAllChildren(quick) or {}) == 1,
        "quick_transfer fallback dispatch must withdraw warehouse wand cleanly into empty native wand slot")

    -- 11d. At a Holy Mountain / remote access station (where near_hideout returns nearby=true, at_station=true),
    -- Shift+Click native wand MUST NOT unpack at_station=true into quick_deposit's forceDest ("Unknown container.")!
    local stationX, stationY = 2500, 1200
    EntitySetTransform(player, stationX, stationY)
    local station = EntityCreateNew("remote_station")
    EntitySetTransform(station, stationX, stationY)
    EntityAddTag(station, "noita_hideout_mountain_storage")
    for _ = 1, 12 do tick() end
    local returnedWand = assert((EntityGetAllChildren(quick) or {})[1])
    local stationWandSlot
    for _, slot in ipairs(model.native_slots) do
        if slot.entity == returnedWand then stationWandSlot = slot; break end
    end
    assert(stationWandSlot and stationWandSlot.kind == "wand" and model.at_station == true)
    quickTargetSlot = stationWandSlot
    shiftOn = true
    tick(nil, nil, nil, "left")
    shiftOn = false
    quickTargetSlot = nil
    assert(not EntityGetIsAlive(returnedWand) and #state().warehouse == 2,
        "Shift+Click vanilla wand at a Holy Mountain station (at_station=true) must deposit cleanly without 'Unknown container.'!")

    NHUI.quickTarget = prevQuick
    NHUI.shiftDown = prevShift
    inventory_open = false
end
print("11. Shift+Click quick-transfer regression (wand native<->warehouse, gear quick-unequip, fallback dispatch) passed.")


