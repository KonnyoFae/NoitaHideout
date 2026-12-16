local files = "mods/noita_hideout/files/"

local function remoteCopy(mob)
    local tracked = EntityHasTag(mob, "ew_des")
    if not tracked and not (ModIsEnabled and ModIsEnabled("quant.ew")) then return false end
    dofile_once(files .. "ew_items.lua")
    local gid, invalid, owned = NHEWItems.gid(mob)
    -- DES tags both replicas and the simulation owner (which may be a guest).
    if gid then return owned ~= true end
    return invalid or tracked
end

function death(damage_type, message, responsible, drop_items)
    local mob = GetUpdatedEntityID()
    if drop_items == false or EntityHasTag(mob, "nh_loot_paid") or EntityHasTag(mob, "player_unit")
        or EntityHasTag(mob, "polymorphed_player") or EntityHasTag(mob, "ew_peer")
        or EntityHasTag(mob, "ew_client") or EntityHasTag(mob, "ew_notplayer")
        or EntityHasTag(mob, "nh_reinforcement") or remoteCopy(mob) then return end
    EntityAddTag(mob, "nh_loot_paid")
    local x, y = EntityGetTransform(mob)
    local seedX, seedY = x + mob, y + GameGetFrameNum()
    -- Each decision has its own deterministic draw; an empty pool or a missed
    -- bag cannot shift the tarot or collectible roll. Leave Noita's RNG alone.
    local function draw(lane, limit)
        return ProceduralRandomi(seedX, seedY + lane * 7919, 1, limit)
    end
    local function sample(lane) return (draw(lane, 10000000) - 1) / 10000000 end
    local model = EntityGetFirstComponentIncludingDisabled(mob, "DamageModelComponent")
    local drops = dofile_once(files .. "enemy_drops.lua")
    local bonus = not EntityHasTag(mob, "nh_decoy") and not EntityHasTag(mob, "summon_player")
        and not EntityHasTag(mob, "nh_no_rare_drop")
        and not EntityGetFirstComponentIncludingDisabled(mob, "VariableStorageComponent", "no_gold_drop")
    local rerolls, killer
    if bonus and responsible and responsible~=0 then
        local vitality=dofile_once(files.."tarot_vitality.lua")
        killer=vitality.killOwner(responsible)
        if killer then
            rerolls=dofile_once(files.."loot_bonuses.lua").rerolls(killer,"enemy_kill")
            vitality.rewardKill(killer)
        end
    end
    local maxHp = model and ComponentGetValue2(model, "max_hp")
    local isBoss = drops.isBoss(mob, maxHp)
    if bonus and GlobalsGetValue and GlobalsSetValue then
        local mechKiller = killer
        if not mechKiller and responsible and responsible ~= 0 and EntityHasTag(responsible, "nh_mech_chassis") then
            local ownerRec = EntityGetFirstComponentIncludingDisabled(responsible, "VariableStorageComponent", "nh_mech_owner")
            local oid = ownerRec and ComponentGetValue2(ownerRec, "value_int")
            if oid and oid > 0 and EntityGetIsAlive(oid) then mechKiller = oid end
        end
        if mechKiller and not EntityHasTag(mechKiller, "ew_client") and not EntityHasTag(mechKiller, "ew_notplayer") and not EntityHasTag(mechKiller, "nh_ew_waiting") then
            local tier = isBoss and "boss" or (type(maxHp) == "number" and (25 * maxHp) >= 250 and "elite" or "normal")
            local q = GlobalsGetValue("nh_mech_kill_queue", "")
            local count = 0
            for _ in q:gmatch("[^,]+") do count = count + 1 end
            if count < 32 then
                GlobalsSetValue("nh_mech_kill_queue", (q ~= "" and (q .. ",") or "") .. tier)
            end
        end
    end
    local pack, tarot, red = drops.rollPack(maxHp, isBoss, bonus, sample, rerolls)
    if pack then
        local faction = drops.detectFaction(mob)
        local visualSeed = math.floor(x) * 31 + math.floor(y) * 17 + mob + GameGetFrameNum()
        local ent = EntityLoad(drops.packEntityFile(pack, faction, visualSeed), x, y - 3)
        if ent and ent ~= 0 then
            local seq = (GlobalsGetValue and (tonumber(GlobalsGetValue("nh_ep_seq", "0")) or 0) or 0) + 1
            if GlobalsSetValue then GlobalsSetValue("nh_ep_seq", tostring(seq)) end
            local runKey = GlobalsGetValue and GlobalsGetValue("noita_hideout.run_id", "") or ""
            if runKey == "" then runKey = tostring(GameGetFrameNum()) end
            local cid = ("ep_%s_%d"):format(runKey, seq)
            local meta = EntityGetFirstComponentIncludingDisabled(ent, "VariableStorageComponent", "nh_container_meta")
            if meta then ComponentSetValue2(meta, "value_string", cid) end
            local fComp = EntityGetFirstComponentIncludingDisabled(ent, "VariableStorageComponent", "nh_ep_faction")
            if fComp then ComponentSetValue2(fComp, "value_string", faction) end
            local vel = EntityGetFirstComponentIncludingDisabled(ent, "VelocityComponent", "nh_ep_vel")
            if vel then
                local vx = ((math.floor(x) * 13 + mob * 7 + GameGetFrameNum()) % 31) - 15
                ComponentSetValue2(vel, "mVelocity", vx, -34)
            end
        end
    end
    if tarot then
        local cards = dofile_once(files .. "tarot.lua")
        EntityLoad(cards.dropFile(function(n) return draw(4, n) end), x - 6, y - 3)
    end
    if red and #drops.redPool > 0 then
        EntityLoad(drops.redPool[draw(5, #drops.redPool)].file, x + 6, y - 3)
    end
end
