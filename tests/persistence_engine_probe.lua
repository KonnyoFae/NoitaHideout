-- Real-engine persistence observer. Installed only in a disposable QA copy.
-- The engine's settings, persistent flags, callbacks and saves are not mocked.
local probe = {}

function probe.install(context)
    local config = dofile("mods/noita_hideout/persistence_phase.lua")
    local phase, token = config.phase, config.token
    local seeded, started, death_sent, verified_new = false, nil, false, false
    local seed_run = phase == "death" and ModSettingGet("noita_hideout.qa_death_run") or nil
    death_sent = seed_run ~= nil
    local function report(label, status, s, extra)
        local entity = EntityCreateNew("Persistence acceptance " .. label)
        local function add(k, v)
            EntityAddComponent2(entity, "VariableStorageComponent", {name=k, value_string=tostring(v)})
        end
        add("result", status); add("phase", phase); add("token", token)
        add("frame", GameGetFrameNum())
        if s then
            add("profile", s.profile); add("revision", s.revision)
            add("runSerial", s.runSerial); add("closedThrough", s.closedThrough)
            add("gold", s.bankGold); add("warehouseCount", #s.warehouse); add("safeCount", #s.safe)
            add("warehouseName", s.warehouse[1] and s.warehouse[1].item.name or "")
            add("safeName", s.safe[1] and s.safe[1].item.name or "")
            add("farmland", s.levels.farmland or 0); add("equipment", s.levels.agri_equipment or 0)
            add("farmTime", s.farm.time); add("herbs", s.resources.active_herb or 0)
            add("plant", s.farm.plots[1] and s.farm.plots[1].crop or "")
            add("runToken", GlobalsGetValue("noita_hideout_run_v1", ""))
        end
        for k,v in pairs(extra or {}) do add(k,v) end
        EntitySave(entity, "debug/persistence_" .. phase .. "_" .. label .. ".xml")
        EntityKill(entity)
        print("PERSISTENCE " .. phase .. " " .. label .. " " .. status)
    end
    local function verify(s)
        assert(s, "No readable profile")
        assert(s.bankGold == 12345, "Bank balance mismatch")
        assert(#s.warehouse == 1 and s.warehouse[1].item.name == "QA warehouse " .. token, "Warehouse mismatch")
        assert(#s.safe == 1 and s.safe[1].item.name == "QA safe " .. token, "Safe mismatch")
        assert(s.levels.farmland == 1 and s.levels.agri_equipment == 1, "Facility mismatch")
        assert(s.farm.plots[1] and s.farm.plots[1].crop == "active_herb", "Farm plot mismatch")
        if config.profile then assert(s.profile == config.profile, "Profile identity changed") end
        if config.minimumFarmTime then assert(s.farm.time >= config.minimumFarmTime, "Farm progress rewound") end
        if config.minimumRun then assert(s.runSerial >= config.minimumRun, "Run serial rewound") end
    end
    local old_spawn = OnPlayerSpawned
    function OnPlayerSpawned(player)
        -- Read first, before the production controller can create/commit a run.
        if phase ~= "seed" then
            local s, err = NHStore.load()
            local ok, why = pcall(verify, s)
            report("first_read", ok and "PASS" or "FAILED " .. tostring(why or err), s)
            if not ok then return old_spawn(player) end
            seed_run = seed_run or s.runSerial
        end
        old_spawn(player)
        if phase == "death" and death_sent then
            local s = assert(NHStore.load())
            local ok, why = pcall(function()
                verify(s)
                assert(s.runSerial > seed_run, "New game did not advance run serial")
                assert(s.closedThrough >= seed_run, "Previous run was not closed")
            end)
            report("new_run", ok and "PASS" or "FAILED " .. tostring(why), s)
            verified_new = ok
        end
        started = GameGetFrameNum()
    end
    local old_update = OnWorldPostUpdate
    function OnWorldPostUpdate(...)
        old_update(...)
        if not started or GameGetFrameNum() - started < 90 then return end
        if phase == "seed" and not seeded then
            seeded = true
            local ok, why = pcall(function()
                local s = assert(NHStore.load())
                assert(s.bankGold == 0 and #s.warehouse == 0 and #s.safe == 0, "Fixture was not clean")
                s.bankGold = 12345
                s.warehouse = {{id=s.nextItemId, slot=1, item={kind="wand", name="QA warehouse " .. token}}}
                s.nextItemId = s.nextItemId + 1
                s.safe = {{id=s.nextItemId, slot=1, item={kind="wand", name="QA safe " .. token}}}
                s.nextItemId = s.nextItemId + 1
                s.levels.farmland, s.levels.agri_equipment = 1, 1
                assert(NHFarm.plant(s, {plot=1,token=0,crop="active_herb"}, s.farm.time))
                assert(context.save(s), "Seed commit failed")
                local stored = assert(NHStore.load())
                verify(stored)
                report("seeded", "PASS", stored)
            end)
            if not ok then report("seeded", "FAILED " .. tostring(why)) end
        elseif phase == "death" and not death_sent and not verified_new then
            local player = (EntityGetWithTag("player_unit") or {})[1]
            if player then
                death_sent = true
                local s = assert(NHStore.load())
                seed_run = s.runSerial
                ModSettingSet("noita_hideout.qa_death_run", seed_run)
                report("before_death", "PASS", s)
                EntityInflictDamage(player, 1000000, "DAMAGE_CURSE", "Persistence acceptance", "NONE", 0, 0, 0)
            end
        end
    end
    local old_pause = OnPausedChanged
    function OnPausedChanged(paused, inventory_pause)
        if old_pause then old_pause(paused, inventory_pause) end
        if paused and not inventory_pause then
            local s, err = NHStore.load()
            local ok, why = pcall(verify, s)
            report("paused", ok and "PASS" or "FAILED " .. tostring(why or err), s)
        end
    end
    local old_died = OnPlayerDied
    function OnPlayerDied(...)
        if old_died then old_died(...) end
        local s, err = NHStore.load()
        local ok, why = pcall(verify, s)
        report("died", ok and "PASS" or "FAILED " .. tostring(why or err), s)
    end
end

return probe
