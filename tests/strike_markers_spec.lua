-- Verification of the unified Dynamic Tracking Marker system (strike_markers.lua):
-- 1) Distinct target assignment across multiple enemies.
-- 2) Stacked lock concentration when fewer enemies are present (Boss focus-fire).
-- 3) Dynamic rebalancing when new enemies walk into the acquire ring.
-- 4) Heaviest-HP priority for rail_snipe decapitation strikes.
-- 5) Chase leash drop + reacquisition + friendly protection + beacon lifecycle.
local root="mods/noita_hideout/files/"

local function harness(entities)
    local beacons,nextBeacon,killed={},900,0
    local env
    env={
        GameGetFrameNum=function() return 100 end,
        EntityGetIsAlive=function(id)
            if beacons[id] then return beacons[id].alive end
            return entities[id] and entities[id].alive~=false or false
        end,
        EntityHasTag=function(id,tag)
            if beacons[id] then return tag=="nh_strike_beacon" and beacons[id].alive end
            return entities[id] and entities[id].tags and entities[id].tags[tag] or false
        end,
        EntityGetFirstComponentIncludingDisabled=function(id,kind,tag)
            if beacons[id] and kind=="VariableStorageComponent" then
                beacons[id][tag]=beacons[id][tag] or {}
                return beacons[id][tag]
            end
            local e=entities[id]; if not e then return nil end
            if kind=="DamageModelComponent" and e.hp~=nil then return {hp=e.hp,max_hp=e.maxHp or e.hp} end
            if kind=="GenomeDataComponent" and e.herd then return {herd_id=e.herd} end
        end,
        ComponentGetValue2=function(c,k) return c[k] end,
        ComponentSetValue2=function(c,k,v) c[k]=v end,
        EntityGetFirstHitboxCenter=function(id) local e=entities[id]; if e then return e.x,e.y end end,
        EntityGetTransform=function(id) local e=entities[id]; if e then return e.x,e.y end end,
        EntitySetTransform=function(id,x,y) if beacons[id] then beacons[id].x,beacons[id].y=x,y end end,
        EntityGetInRadiusWithTag=function(x,y,r,tag)
            local out={}
            for id,e in pairs(entities) do
                if e.alive~=false and e.tags and e.tags[tag] and (e.x-x)^2+(e.y-y)^2<=r*r then out[#out+1]=id end
            end
            return out
        end,
        DoesWorldExistAt=function() return true end,
        GameGetGameEffectCount=function() return 0 end,
        EntityGetHerdRelationSafe=function(a,b)
            local ea,eb=entities[a],entities[b]
            return ea and eb and ea.herd==eb.herd and 100 or 0
        end,
        EntityLoad=function(path,x,y)
            assert(path==root.."strike_beacon.xml")
            nextBeacon=nextBeacon+1
            beacons[nextBeacon]={alive=true,x=x,y=y}
            return nextBeacon
        end,
        EntityKill=function(id)
            if beacons[id] and beacons[id].alive then beacons[id].alive=false; killed=killed+1 end
        end,
        dofile_once=function(path) local f=assert(loadfile(path)); setfenv(f,setmetatable(env,{__index=_G})); return f() end,
        dofile=function(path) local f=assert(loadfile(path)); setfenv(f,setmetatable(env,{__index=_G})); return f() end,
    }
    local markers=env.dofile(root.."strike_markers.lua")
    return markers,beacons,function() return killed end
end

-- 1. Stacked lock on single Boss -> dynamic rebalance when new enemies enter -> distinct split -> chase leash.
do
    local entities={
        [1]={x=0,y=0,tags={player_unit=true},hp=10,herd=9},
        [2]={x=12,y=0,tags={nh_deployed_turret=true},hp=50,herd=9}, -- friendly turret must never be locked
        [10]={x=30,y=0,tags={enemy=true},hp=500,maxHp=500,herd=45}, -- Boss
    }
    local markers,beacons,getKilled=harness(entities)
    local spec={markers=6,acquireRadius=100,chaseRadius=140,fallbackSpread=40}
    local g=markers.create(0,0,0,0,spec,7,1)

    -- Only 1 Boss in zone: all 6 markers stack onto Boss (stackTotal == 6)!
    for i,slot in ipairs(g.slots) do
        assert(slot.target==10 and slot.stackTotal==6 and slot.stackIndex==i and slot.x==30)
    end

    -- Boss moves to x=45; markers follow live.
    entities[10].x=45
    markers.update(g,1)
    for _,slot in ipairs(g.slots) do assert(slot.x==45) end

    -- Two new enemies walk into the acquire ring: stacked markers rebalance to cover all 3 enemies!
    entities[11]={x=-20,y=10,tags={enemy=true},hp=40,herd=45}
    entities[12]={x=10,y=-25,tags={enemy=true},hp=40,herd=45}
    markers.update(g,1)
    local counts={}
    for _,slot in ipairs(g.slots) do counts[slot.target]=(counts[slot.target] or 0)+1 end
    assert(counts[10]==4 and counts[11]==1 and counts[12]==1,"rebalances excess stacked locks onto new enemies")

    -- Add 3 more enemies (6 total) and unlock all slots to verify fresh distinct 1:1 split.
    entities[13]={x=50,y=20,tags={enemy=true},hp=40,herd=45}
    entities[14]={x=-40,y=-15,tags={enemy=true},hp=40,herd=45}
    entities[15]={x=20,y=50,tags={enemy=true},hp=40,herd=45}
    local g6=markers.create(0,0,0,0,spec,7,1)
    local seen={}
    for _,slot in ipairs(g6.slots) do
        assert(slot.target and not seen[slot.target] and slot.stackTotal==1,"6 enemies -> 6 distinct locks")
        seen[slot.target]=true
    end

    -- Sync beacons: deduplicated to 1 beacon per unique locked enemy (3 enemies -> 3 beacons), only 1 plays audio cue.
    markers.syncBeacons(g,200,90,26,"fission",{sx=0,sy=-100})
    local aliveCount,soundEnabled=0,0
    for _,b in pairs(beacons) do
        if b.alive then
            aliveCount=aliveCount+1
            if (b.nh_beacon_port and b.nh_beacon_port.value_int or 0)==0 then soundEnabled=soundEnabled+1 end
        end
    end
    assert(aliveCount==3 and soundEnabled==1,"3 unique enemies -> 3 deduplicated beacons, only 1 plays audio cue")

    -- Consume slot 1 -> kills its beacon; clearBeacons kills the rest.
    local spent=markers.consume(g,1)
    assert(spent.spent and getKilled()==1)
    markers.clearBeacons(g)
    assert(getKilled()==3)

    -- Chase leash: if enemy 10 runs past chaseRadius (140), single marker drops it and reacquires inside acquireRadius.
    local g1=markers.create(0,0,0,0,{markers=1,acquireRadius=80,chaseRadius=120},1,1)
    assert(g1.slots[1].target==11 or g1.slots[1].target==12)
    local lockedId=g1.slots[1].target
    entities[lockedId].x=250 -- beyond chase leash
    markers.update(g1,1)
    assert(g1.slots[1].target~=lockedId and g1.slots[1].target~=nil,"drops leashed runner and reacquires")
end

-- 2. Heaviest-HP priority (rail_snipe) picks Boss over closer grunt; idle fallback when empty.
do
    local entities={
        [1]={x=0,y=0,tags={player_unit=true},hp=10,herd=9},
        [20]={x=10,y=0,tags={enemy=true},hp=20,maxHp=20,herd=45}, -- very close grunt
        [21]={x=85,y=0,tags={enemy=true},hp=400,maxHp=800,herd=45}, -- farther Boss
    }
    local markers=harness(entities)
    local rail=markers.create(0,0,0,0,{markers=1,acquireRadius=110,chaseRadius=170,priority="heaviest"},1,1)
    assert(rail.slots[1].target==21 and rail.slots[1].x==85,"rail_snipe locks heaviest enemy in zone")

    -- When all enemies die, marker stays at last known position rather than snapping away.
    entities[20].alive=false; entities[21].alive=false
    markers.update(rail,1)
    assert(not rail.slots[1].target and rail.slots[1].x==85,"keeps last locked position after kill")
end

print("Strike markers: distinct split, Boss stacked lock, dynamic rebalance, heaviest priority, leash and beacons passed.")
