-- Vanilla Heart & Spell Refresher itemization (Phase 2 / Q8):
--   - Patches the 5 vanilla pickup XMLs (heart, heart_better, heart_fullhp, heart_fullhp_temple,
--     spell_refresh — explicitly EXCLUDING heart_evil) so walking over them no longer auto-consumes.
--   - Pressing E near them itemizes into Backpack -> Secure Case; when BOTH are full, triggers the
--     exact vanilla effect immediately on the spot!
--   - Right-click in Backpack / Secure Case / Collection activates the exact vanilla effect anytime.
--   - Dismantle in Hideout Collection yields random Companion / Tarot cards + 4 Standard + 4 Meta
--     materials in a 10:1 rarity ratio (Small Heart: 1 card + 100/10; Big/Full/Temple/Refresh: 2 cards + 200/20).
local M = {
    order = {},
    types = {},
    byVanillaFile = {},
    byVanillaScript = {},
}

local itemRoot = "mods/noita_hideout/files/items/"

local function define(kind, vanillaFile, vanillaScript, zh, en, effect, hpDelta, cardPool, cardCount, stdAmt, metaAmt, sellValue, noteZh, noteEn)
    local def = {
        kind = kind,
        id = kind,
        vanillaFile = vanillaFile,
        vanillaScript = vanillaScript,
        tag = "nh_vital_" .. kind,
        zh = zh,
        en = en,
        icon = itemRoot .. kind .. ".png",
        effect = effect,
        hpDelta = hpDelta,
        cardPool = cardPool,
        cardCount = cardCount,
        standardAmount = stdAmt,
        metaAmount = metaAmt,
        sellValue = sellValue,
        noteZh = noteZh,
        noteEn = noteEn,
        rarity = 5,
    }
    M.order[#M.order + 1] = kind
    M.types[kind] = def
    M.byVanillaFile[vanillaFile] = def
    M.byVanillaScript[vanillaScript] = def
end

define(
    "vital_heart",
    "data/entities/items/pickup/heart.xml",
    "data/scripts/items/heart.lua",
    "生命之心（小红心）", "Heart (+25 HP)",
    "extra_hp", 1, "companion", 1, 100, 10, 12000,
    "右键立即增加 +25 最大生命值（受心之加倍等特质影响）。藏身处藏品库可分解为 1 张随机同伴卡 + 4 通常各 100 + 4 超材料各 10。",
    "Right-click for +25 max HP (respects perks). Dismantle in Collection for 1 random companion card + 100 each standard + 10 each metamaterial."
)
define(
    "vital_heart_better",
    "data/entities/items/pickup/heart_better.xml",
    "data/scripts/items/heart_better.lua",
    "强化生命之心（大红心）", "Large Heart (+50 HP)",
    "extra_hp", 2, "companion", 2, 200, 20, 24000,
    "右键立即增加 +50 最大生命值（受心之加倍等特质影响）。藏身处藏品库可分解为 2 张随机同伴卡 + 4 通常各 200 + 4 超材料各 20。",
    "Right-click for +50 max HP (respects perks). Dismantle in Collection for 2 random companion cards + 200 each standard + 20 each metamaterial."
)
define(
    "vital_heart_fullhp",
    "data/entities/items/pickup/heart_fullhp.xml",
    "data/scripts/items/heart_fullhp.lua",
    "再生之心（全恢复）", "Full Heal Heart",
    "full_hp", 0, "companion", 2, 200, 20, 24000,
    "右键立即回满当前生命值。藏身处藏品库可分解为 2 张随机同伴卡 + 4 通常各 200 + 4 超材料各 20。",
    "Right-click to restore full HP. Dismantle in Collection for 2 random companion cards + 200 each standard + 20 each metamaterial."
)
define(
    "vital_heart_temple",
    "data/entities/items/pickup/heart_fullhp_temple.xml",
    "data/scripts/items/heart_fullhp_temple.lua",
    "圣山之心（全恢复+上限）", "Holy Mountain Heart",
    "temple_hp", 0.4, "companion", 2, 200, 20, 24000,
    "右键立即回满生命值并增加 +10 最大生命值。藏身处藏品库可分解为 2 张随机同伴卡 + 4 通常各 200 + 4 超材料各 20。",
    "Right-click to restore full HP and +10 max HP. Dismantle in Collection for 2 random companion cards + 200 each standard + 20 each metamaterial."
)
define(
    "vital_spell_refresh",
    "data/entities/items/pickup/spell_refresh.xml",
    "data/scripts/items/spell_refresh.lua",
    "法术装填核", "Spell Refresher",
    "spell_refresh", 0, "tarot", 2, 200, 20, 24000,
    "右键立即刷新全部法杖与法术的剩余使用次数。藏身处藏品库可分解为 2 张随机塔罗牌 + 4 通常各 200 + 4 超材料各 20。",
    "Right-click to refresh all spell charges. Dismantle in Collection for 2 random tarot cards + 200 each standard + 20 each metamaterial."
)

function M.valid(item)
    return type(item) == "table" and M.types[item.kind] ~= nil
        and (item.count == nil or item.count == 1)
        and (item.remaining == nil or item.remaining == 1)
end

function M.itemRecord(kind)
    local def = M.types[kind]
    if not def then return nil end
    return { kind = kind, name = def.zh, icon = def.icon, remaining = 1 }
end

function M.sellValue(item)
    local def = item and M.types[item.kind]
    return def and def.sellValue or 0
end

-- Patch vanilla pickup XMLs at OnModInit:
--   1. Disable auto_pickup & native ItemComponent pickup so the engine never eats them prematurely.
--   2. Strip native script_item_picked_up & heart_fullhp_temple's polymorphed_player collision trigger.
--   3. Stamp `nh_vital_pickup,<def.tag>` and an InteractableComponent prompt so pressing E routes
--      deterministically through pickup.lua (itemize into Backpack->Safe, or activate on spot if full).
function M.patchVanillaXmls()
    if not ModTextFileGetContent or not ModTextFileSetContent then return end
    for _, kind in ipairs(M.order) do
        local def = M.types[kind]
        local xml = ModTextFileGetContent(def.vanillaFile)
        if xml and not xml:find("nh_vital_pickup", 1, true) then
            -- Add tags to root <Entity ...>
            local patched = xml:gsub('(<Entity[^>]-tags="[^"]*)(")', '%1,nh_vital_pickup,' .. def.tag .. '%2', 1)
            if patched == xml then
                patched = xml:gsub("<Entity", '<Entity tags="nh_vital_pickup,' .. def.tag .. '"', 1)
            end
            -- Disable auto_pickup and is_pickable on ItemComponent
            patched = patched:gsub('auto_pickup%s*=%s*"1"', 'auto_pickup="0" is_pickable="0"')
            -- Neutralize vanilla pickup script triggers (our E-handler runs exact vanilla logic on demand)
            patched = patched:gsub('script_item_picked_up%s*=%s*"[^"]*"', 'script_item_picked_up=""')
            -- Isolate heart_fullhp_temple's polymorphed_player collision trigger
            if kind == "vital_heart_temple" then
                patched = patched:gsub('script_collision_trigger_hit%s*=%s*"[^"]*"', 'script_collision_trigger_hit=""')
                patched = patched:gsub("<CollisionTriggerComponent", '<CollisionTriggerComponent _enabled="0"')
            else
                -- Add clean InteractableComponent prompt (heart_fullhp_temple inherits it from heart_fullhp.xml)
                local interact = '<InteractableComponent _tags="enabled_in_world,nh_vital_interact" radius="20" ui_text="$nh_vital_pickup_hint" />'
                patched = patched:gsub("</Entity>(%s*)$", interact .. "</Entity>%1", 1)
            end
            ModTextFileSetContent(def.vanillaFile, patched)
        end
    end
end

-- Hot-patches already-loaded legacy hearts / spell refreshers in an ongoing save.
function M.patchLiveEntities(player)
    if not player or not EntityGetInRadiusWithTag then return end
    local px, py = EntityGetTransform(player)
    local candidates = EntityGetInRadiusWithTag(px, py, 420, "item_pickup") or {}
    for _, id in ipairs(candidates) do
        if EntityGetRootEntity(id) == id and not EntityHasTag(id, "nh_vital_pickup") then
            local matched
            for _, c in ipairs(EntityGetComponentIncludingDisabled(id, "LuaComponent") or {}) do
                local src = ComponentGetValue2(c, "script_item_picked_up")
                if src and M.byVanillaScript[src] then
                    if not matched or M.byVanillaScript[src].kind == "vital_heart_temple" then
                        matched = M.byVanillaScript[src]
                    end
                    ComponentSetValue2(c, "script_item_picked_up", "")
                end
                local hitSrc = ComponentGetValue2(c, "script_collision_trigger_hit")
                if hitSrc and M.byVanillaScript[hitSrc] then
                    if not matched or M.byVanillaScript[hitSrc].kind == "vital_heart_temple" then
                        matched = M.byVanillaScript[hitSrc]
                    end
                    ComponentSetValue2(c, "script_collision_trigger_hit", "")
                end
            end
            if not matched and EntityGetFilename then
                local fn = EntityGetFilename(id)
                if fn and M.byVanillaFile[fn] then matched = M.byVanillaFile[fn] end
            end
            if matched then
                EntityAddTag(id, "nh_vital_pickup")
                EntityAddTag(id, matched.tag)
                local item = EntityGetFirstComponentIncludingDisabled(id, "ItemComponent")
                if item then
                    ComponentSetValue2(item, "auto_pickup", false)
                    ComponentSetValue2(item, "is_pickable", false)
                end
                if matched.kind == "vital_heart_temple" then
                    for _, c in ipairs(EntityGetComponentIncludingDisabled(id, "CollisionTriggerComponent") or {}) do
                        EntitySetComponentIsEnabled(id, c, false)
                    end
                end
                if not EntityGetFirstComponentIncludingDisabled(id, "InteractableComponent", "nh_vital_interact") then
                    EntityAddComponent2(id, "InteractableComponent", {
                        _tags = "enabled_in_world,nh_vital_interact",
                        radius = 20,
                        ui_text = "$nh_vital_pickup_hint",
                    })
                end
            end
        end
    end
end

-- Detects which of the 5 supported vital pickups an entity represents (excludes heart_evil!).
function M.detectEntity(id)
    if not id or id == 0 then return nil end
    -- Check specific tags first; vital_heart_temple inherits heart_fullhp.xml so check temple before fullhp!
    for _, kind in ipairs({ "vital_heart_temple", "vital_heart_better", "vital_heart_fullhp", "vital_heart", "vital_spell_refresh" }) do
        if EntityHasTag(id, M.types[kind].tag) then return kind end
    end
    if EntityGetFilename then
        local fn = EntityGetFilename(id)
        if fn and M.byVanillaFile[fn] then return M.byVanillaFile[fn].kind end
    end
    if EntityGetComponentIncludingDisabled then
        for _, c in ipairs(EntityGetComponentIncludingDisabled(id, "LuaComponent") or {}) do
            local src = ComponentGetValue2(c, "script_item_picked_up")
            if src and M.byVanillaScript[src] then return M.byVanillaScript[src].kind end
        end
    end
    return nil
end

-- Applies the exact vanilla effect of a Heart or Spell Refresher directly to `player`.
function M.applyEffect(kind, player, x, y)
    local def = M.types[kind]
    if not def or not player or player == 0 then return false, "Item unavailable." end
    if not x or not y then x, y = EntityGetTransform(player) end
    local frame = GameGetFrameNum and GameGetFrameNum() or 0

    if def.effect == "extra_hp" then
        local multiplier = tonumber(GlobalsGetValue and GlobalsGetValue("HEARTS_MORE_EXTRA_HP_MULTIPLIER", "1") or "1") or 1
        local models = EntityGetComponent and EntityGetComponent(player, "DamageModelComponent") or {}
        local maxHpOld, maxHp = 0, 0
        for _, dm in ipairs(models) do
            maxHp = tonumber(ComponentGetValue2(dm, "max_hp")) or 0
            maxHpOld = maxHp
            maxHp = maxHp + def.hpDelta * multiplier
            local cap = tonumber(ComponentGetValue2(dm, "max_hp_cap")) or 0
            if cap > 0 then maxHp = math.min(maxHp, cap) end
            ComponentSetValue2(dm, "max_hp_old", maxHpOld)
            ComponentSetValue2(dm, "max_hp", maxHp)
            ComponentSetValue2(dm, "mLastMaxHpChangeFrame", frame)
        end
        if EntityLoad then
            EntityLoad("data/entities/particles/image_emitters/heart_effect.xml", x, y - 12)
            EntityLoad("data/entities/particles/heart_out.xml", x, y - 8)
        end
        if GamePrintImportant and GameTextGet then
            local logTitle = kind == "vital_heart_better" and "$log_heart_better" or "$log_heart"
            local descKey = maxHp == maxHpOld and "$logdesc_heart_blocked"
                or (kind == "vital_heart_better" and "$logdesc_heart_better" or "$logdesc_heart")
            GamePrintImportant(logTitle, GameTextGet(descKey, tostring(math.floor(maxHp * 25))))
        end
        if GameTriggerMusicCue then GameTriggerMusicCue("item") end
        return true
    elseif def.effect == "full_hp" then
        local models = EntityGetComponent and EntityGetComponent(player, "DamageModelComponent") or {}
        local maxHp, healing = 0, 0
        for _, dm in ipairs(models) do
            maxHp = tonumber(ComponentGetValue2(dm, "max_hp")) or 0
            local hp = tonumber(ComponentGetValue2(dm, "hp")) or 0
            healing = math.max(0, maxHp - hp)
            ComponentSetValue2(dm, "hp", maxHp)
        end
        if EntityLoad then
            EntityLoad("data/entities/particles/image_emitters/heart_fullhp_effect.xml", x, y - 12)
            EntityLoad("data/entities/particles/heart_out.xml", x, y - 8)
        end
        if GamePrintImportant and GameTextGet then
            GamePrintImportant("$log_heart_fullhp",
                GameTextGet("$logdesc_heart_fullhp", tostring(math.floor(maxHp * 25)), tostring(math.floor(healing * 25))))
        end
        return true
    elseif def.effect == "temple_hp" then
        local models = EntityGetComponent and EntityGetComponent(player, "DamageModelComponent") or {}
        local add = def.hpDelta
        local maxHp, healing = 0, 0
        for _, dm in ipairs(models) do
            maxHp = (tonumber(ComponentGetValue2(dm, "max_hp")) or 0) + add
            local cap = tonumber(ComponentGetValue2(dm, "max_hp_cap")) or 0
            if cap > 0 then cap = math.max(maxHp, cap) end
            local hp = tonumber(ComponentGetValue2(dm, "hp")) or 0
            healing = math.max(0, maxHp - hp)
            ComponentSetValue2(dm, "max_hp_cap", cap)
            ComponentSetValue2(dm, "max_hp", maxHp)
            ComponentSetValue2(dm, "hp", maxHp)
        end
        if EntityLoad then
            EntityLoad("data/entities/particles/image_emitters/heart_fullhp_effect.xml", x, y - 12)
            EntityLoad("data/entities/particles/heart_out.xml", x, y - 8)
        end
        if GamePrintImportant and GameTextGet then
            GamePrintImportant("$log_heart_fullhp_temple",
                GameTextGet("$logdesc_heart_fullhp_temple", tostring(math.floor(add * 25)),
                    tostring(math.floor(maxHp * 25)), tostring(math.floor(healing * 25))))
        end
        return true
    elseif def.effect == "spell_refresh" then
        if EntityLoad then
            EntityLoad("data/entities/particles/image_emitters/spell_refresh_effect.xml", x, y - 12)
        end
        if GamePrintImportant then
            GamePrintImportant("$itemtitle_spell_refresh", "$itemdesc_spell_refresh")
        end
        if GameRegenItemActionsInPlayer then
            GameRegenItemActionsInPlayer(player)
        end
        return true
    end
    return false, "Item unavailable."
end

function M.activateStored(state, player, item, pay)
    if not item or not M.valid(item) or not pay then return false, "Item unavailable." end
    if not pay() then return false, "Inventory slot changed." end
    local px, py = EntityGetTransform(player)
    return M.applyEffect(item.kind, player, px, py)
end

-- Direct local collection path used in EW multiplayer where ground entities cannot
-- enter the vanilla quickbar first (since vital pickups set is_pickable=0).
function M.collectDirect(state, player, id, kind, toSafe)
    if not EntityGetIsAlive(id) or EntityGetRootEntity(id) ~= id or EntityGetFirstComponentIncludingDisabled(id, "ItemCostComponent") then
        return nil, "Slot unavailable."
    end
    local record = M.itemRecord(kind)
    if not record then return nil, "Item unavailable." end
    local hasBackpack = NHBackpacks and NHBackpacks.capacity(state) > 0
    local targets = toSafe and { "safe" } or (hasBackpack and { "backpack", "safe" } or { "safe" })
    local dest, slot
    for _, container in ipairs(targets) do
        local s = NHStore.freeSlot(state, container, nil, kind)
        if s then dest, slot = container, s; break end
    end
    if not dest then
        local ix, iy = EntityGetTransform(id)
        local applied, err = M.applyEffect(kind, player, ix, iy)
        if applied then
            EntityKill(id)
            return true, nil, "vital_used"
        end
        return nil, err
    end
    local changed = {}
    for k, v in pairs(state) do changed[k] = v end
    changed[dest] = {}
    for i, row in ipairs(state[dest] or {}) do changed[dest][i] = row end
    local newId = changed.nextItemId
    if newId >= NHStore.maxResourceAmount then return nil, "Item ID limit reached." end
    changed.nextItemId = newId + 1
    table.insert(changed[dest], { id = newId, slot = slot, item = record })
    local ok, err = NHStore.commit(changed, nil, state)
    if not ok then return nil, err end
    state.revision, state.nextItemId = changed.revision, changed.nextItemId
    state[dest] = changed[dest]
    EntityKill(id)
    return true, nil, dest
end

-- Computes exact Hideout decomposition yields for a vital collectible.
function M.decomposePreview(kind)
    local def = M.types[kind]
    if not def then return nil end
    local materials = {}
    for _, k in ipairs(NHMaterials.standardOrder) do materials[k] = def.standardAmount end
    for _, k in ipairs(NHMaterials.metaOrder) do materials[k] = def.metaAmount end
    return {
        cardPool = def.cardPool,
        cardCount = def.cardCount,
        standardAmount = def.standardAmount,
        metaAmount = def.metaAmount,
        materials = materials,
    }
end

-- Dismantles a vital collectible in Hideout Collection storage.
-- Grants random Companion / Tarot cards + 4 Standard + 4 Meta materials atomically.
function M.decompose(state, request, rollFn)
    local def = type(request) == "table" and M.types[request.kind]
    local index = def and NHStore.slotIndex(state, "warehouse", request.slot, request.kind)
    local row = index and state.warehouse[index]
    if not row or row.id ~= request.id or row.item.kind ~= request.kind or not M.valid(row.item) then
        return false, "Inventory slot changed."
    end
    local preview = M.decomposePreview(def.kind)
    local reserved = state.order and state.order.output and state.order.output.resources
    state.resources = state.resources or {}
    for matKey, amount in pairs(preview.materials) do
        if amount > NHStore.maxResourceAmount - (state.resources[matKey] or 0) - (reserved and reserved[matKey] or 0) then
            return false, "Resource storage is full."
        end
    end

    -- Build a detached draft releasing the dismantled slot (and shallow-copying rows/items
    -- so stacking failure on card 2 never leaks a partial count bump onto `state.warehouse`).
    local draft = setmetatable({ warehouse = {}, nextItemId = state.nextItemId }, { __index = state })
    for i, entry in ipairs(state.warehouse) do
        if i ~= index then
            local saved = {}
            for k, v in pairs(entry) do saved[k] = v end
            if not saved.slot then saved.slot = i end
            if type(entry.item) == "table" then
                local itemCopy = {}
                for k, v in pairs(entry.item) do itemCopy[k] = v end
                saved.item = itemCopy
            end
            draft.warehouse[#draft.warehouse + 1] = saved
        end
    end

    local pool = def.cardPool == "tarot" and NHTarot.order or NHCompanions.order
    local grantedCards = {}
    local frame = GameGetFrameNum and GameGetFrameNum() or 0
    for i = 1, def.cardCount do
        local pickIdx
        if rollFn then
            pickIdx = rollFn(#pool, i)
        elseif ProceduralRandomi then
            pickIdx = ProceduralRandomi(frame + state.revision * 31 + row.id * 97 + i * 137, state.nextItemId + i * 53, 1, #pool)
        else
            pickIdx = ((state.revision * 7 + row.id * 13 + i * 29 + frame) % #pool) + 1
        end
        pickIdx = math.max(1, math.min(#pool, math.floor(pickIdx)))
        local species = pool[pickIdx]
        local card = NHCompanions.withCount({ species = species, remaining = NHCompanions.cardCapacity(species) }, 1)
        local slot, stack = NHCompanions.cardSlot(draft, "warehouse", nil, card)
        if not NHCompanions.put(draft, "warehouse", slot, stack, card) then
            return false, "Collection needs room for the reward cards."
        end
        grantedCards[#grantedCards + 1] = species
    end

    state.warehouse, state.nextItemId = draft.warehouse, draft.nextItemId
    for matKey, amount in pairs(preview.materials) do
        state.resources[matKey] = (state.resources[matKey] or 0) + amount
    end
    return true, grantedCards, preview.materials
end

function M.register()
    for _, kind in ipairs(M.order) do
        local id, def = kind, M.types[kind]
        NHTransfers.registerItem(id, function(e) return M.detectEntity(e) == id end, {
            warehouseCategory = "collection",
            capture = function(e)
                if EntityGetFirstComponentIncludingDisabled(e, "ItemCostComponent") then return nil, "Item unavailable." end
                return M.itemRecord(id)
            end,
            restore = function(record, x, y)
                if not M.valid(record) or record.kind ~= id then return nil, "Item unavailable." end
                local e = EntityLoad(def.vanillaFile, x, y)
                if not e or e == 0 then return nil, "Item unavailable." end
                -- Ensure patched flags even if restored in a test environment without XML patching
                EntityAddTag(e, "nh_vital_pickup")
                EntityAddTag(e, def.tag)
                local item = EntityGetFirstComponentIncludingDisabled(e, "ItemComponent")
                if item then
                    ComponentSetValue2(item, "auto_pickup", false)
                    ComponentSetValue2(item, "is_pickable", false)
                end
                return e
            end,
        })
    end
end

return M
