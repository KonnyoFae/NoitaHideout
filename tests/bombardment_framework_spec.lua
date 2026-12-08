-- End-to-end verification of Stage 2 bombardment framework:
-- strike_impact (enemy mastery scaling, unscaled caller self-damage down to 0% at Lv30,
-- friendly safety, shield drain, rollback guard), strike_beacon, and strike_fx.
local root="mods/noita_hideout/files/"
local impactScript=assert(loadfile(root.."projectiles/strike_impact.lua"))
local beaconScript=assert(loadfile(root.."strike_beacon.lua"))
local fxScript=assert(loadfile(root.."projectiles/strike_fx.lua"))

-- 1. strike_impact: Lv0 vs Lv15 vs Lv30 dual-radius blast + shrapnel scaling & anti-inflation self-damage
for _,case in ipairs({
    {name="Lv0",enemyFactor=1.0,selfFactor=1.0},
    {name="Lv15",enemyFactor=2.5,selfFactor=0.5},
    {name="Lv30",enemyFactor=4.0,selfFactor=0.0},
}) do
    local hits,byType,fxLoaded,fxCfg,impactSounds={},{},0,{},{}
    local shields={[501]={host=20,energy=2.5},[502]={host=30,energy=2.5}}
    local entities={
        [1]={x=10,y=0,tags={player_unit=true},hp=10,herd=9}, -- caller inside core blast (edge dist 6)
        [20]={x=15,y=0,tags={enemy=true,mortal=true},hp=100,herd=45}, -- hostile inside core blast (edge dist 11)
        [21]={x=60,y=0,tags={enemy=true,mortal=true},hp=100,herd=45}, -- hostile outside shrapnel radius (40)
        [22]={x=36,y=0,tags={enemy=true,mortal=true},hp=100,herd=45}, -- hostile in outer shrapnel-only ring (edge dist 32: >26, <=40)
        [30]={x=8,y=0,tags={nh_reinforcement=true,mortal=true},hp=50,herd=9}, -- friendly ally in radius
        [99]={x=0,y=0,proj={mWhoShot=1},strike={name="rail_snipe",value_float=case.enemyFactor,value_string=tostring(case.selfFactor)}},
    }
    local env
    env={
        GetUpdatedEntityID=function() return 99 end,
        EntityGetFirstComponentIncludingDisabled=function(id,kind,tag)
            if id==800 and tag=="nh_strike_fx" then return fxCfg end
            local e=entities[id]
            if not e then return nil end
            if kind=="ProjectileComponent" then return e.proj end
            if kind=="VariableStorageComponent" and tag=="nh_strike_mastery" then return e.strike end
            if kind=="DamageModelComponent" and e.hp then return {hp=e.hp} end
            if kind=="GenomeDataComponent" and e.herd then return {herd_id=e.herd} end
        end,
        EntityGetFirstComponent=function(id,kind)
            if shields[id] and kind=="EnergyShieldComponent" then return shields[id] end
            local e=entities[id]
            if not e then return nil end
            if kind=="DamageModelComponent" and e.hp then return {hp=e.hp} end
            if kind=="HitboxComponent" then return {aabb_min_x=-4,aabb_max_x=4,aabb_min_y=-4,aabb_max_y=4} end
        end,
        ComponentGetValue2=function(c,k) return c[k] end,
        ComponentSetValue2=function(c,k,v) c[k]=v end,
        EntityGetTransform=function(id) local e=entities[id]; return e.x,e.y end,
        EntityGetFirstHitboxCenter=function(id) local e=entities[id]; return e.x,e.y end,
        EntityGetRootEntity=function(id) return shields[id] and shields[id].host or id end,
        EntityGetIsAlive=function(id) return entities[id]~=nil end,
        EntityHasTag=function(id,tag) return entities[id] and entities[id].tags and entities[id].tags[tag] or false end,
        EntityGetInRadiusWithTag=function(x,y,r,tag)
            if tag=="energy_shield" then return {501,502} end
            local list={}
            for id,e in pairs(entities) do
                if e.tags and e.tags[tag] and (e.x-x)^2+(e.y-y)^2<=r*r then list[#list+1]=id end
            end
            return list
        end,
        GameGetGameEffectCount=function() return 0 end,
        EntityGetHerdRelationSafe=function(a,b) return entities[a].herd==entities[b].herd and 100 or 0 end,
        DoesWorldExistAt=function() return true end,
        RaytraceSurfaces=function() return false end,
        ModIsEnabled=function() return false end,
        EntityLoad=function(path) assert(path==root.."projectiles/strike_fx.xml"); fxLoaded=fxLoaded+1; return 800 end,
        GamePlaySound=function(bank,ev) impactSounds[#impactSounds+1]={bank,ev} end,
        EntityInflictDamage=function(target,amount,dmgType,msg)
            hits[target]=(hits[target] or 0)+amount
            byType[target]=byType[target] or {}
            byType[target][dmgType]=(byType[target][dmgType] or 0)+amount
            assert((dmgType=="DAMAGE_EXPLOSION" or dmgType=="DAMAGE_SLICE" or dmgType=="DAMAGE_DRILL")
                and msg=="$nh_hideout_strike_rail_snipe")
        end,
        dofile_once=function(path) local f=assert(loadfile(path)); setfenv(f,setmetatable(env,{__index=_G})); return f() end,
    }
    setfenv(impactScript,setmetatable(env,{__index=_G}))
    impactScript()
    assert(fxLoaded==1 and fxCfg.name=="plasma" and fxCfg.value_float==40,case.name)
    assert(#impactSounds==3 and impactSounds[1][2]=="explosions/magic_glass_cannon" and impactSounds[2][2]=="explosions/electric",case.name.." layered impact sounds")
    -- Core enemy takes main explosion (36) + full AP shrapnel (20 = 7 slice + 13 drill), all scaled by enemyFactor.
    assert(math.abs((byType[20].DAMAGE_EXPLOSION or 0)-36*case.enemyFactor)<0.001,case.name.." core enemy blast")
    assert(math.abs((byType[20].DAMAGE_SLICE or 0)-20*0.35*case.enemyFactor)<0.001,case.name.." core enemy slice")
    assert(math.abs((byType[20].DAMAGE_DRILL or 0)-20*0.65*case.enemyFactor)<0.001,case.name.." core enemy drill")
    -- Outer ring enemy (edge dist 32 > blastRadius 26, <= shrapnelRadius 40) takes ONLY attenuated AP shrapnel, 0 blast.
    local outerFalloff=1-0.7*((32-40*0.4)/(40*0.6))
    assert(not byType[22].DAMAGE_EXPLOSION,case.name.." outer enemy takes no core blast")
    assert(math.abs((byType[22].DAMAGE_SLICE or 0)-20*0.35*case.enemyFactor*outerFalloff)<0.001,case.name.." outer enemy slice")
    assert(math.abs((byType[22].DAMAGE_DRILL or 0)-20*0.65*case.enemyFactor*outerFalloff)<0.001,case.name.." outer enemy drill")
    -- Caller takes unscaled base blast (30) + unscaled base shrapnel (20) multiplied by selfFactor (0 at Lv30).
    assert(math.abs((hits[1] or 0)-(30+20)*case.selfFactor)<0.001,case.name.." unscaled decoupled self damage")
    assert(not hits[21] and not hits[30],case.name.." out-of-range and ally untouched")
    assert(math.abs(shields[501].energy-0.5)<0.001 and shields[502].energy==2.5,case.name.." shield drain")

    -- Rollback guard: removing ProjectileComponent before kill prevents blast, shrapnel, audio and FX.
    entities[99].proj=nil; hits,byType,fxLoaded,impactSounds={},{},0,{}
    impactScript()
    assert(fxLoaded==0 and #impactSounds==0 and not next(hits),case.name.." rollback silent")
end

-- 2. strike_beacon: light pulse, focus ring, and 0.5 s pre-launch aperture flash + sound
do
    local frame,sounds,particles=100,0,{}
    local data={name="plasma",value_int=190,value_float=40,value_string="90"}
    local port={value_int=0,value_float=10,value_string="-120"}
    local light={r=0,g=0,b=0,radius=24}
    local env
    env={
        GetUpdatedEntityID=function() return 700 end,
        GameGetFrameNum=function() return frame end,
        EntityGetTransform=function() return 10,20 end,
        EntityGetFirstComponentIncludingDisabled=function(_,kind,tag)
            if tag=="nh_beacon_data" then return data end
            if tag=="nh_beacon_port" then return port end
            if tag=="nh_beacon_light" then return light end
        end,
        ComponentGetValue2=function(c,k) return c[k] end,
        ComponentSetValue2=function(c,k,v) c[k]=v end,
        GamePlaySound=function(bank,ev) assert(bank=="data/audio/Desktop/misc.bank" and ev=="game_effect/teleport/tick"); sounds=sounds+1 end,
        GameCreateCosmeticParticle=function(mat,x,y) particles[#particles+1]={mat=mat,x=x,y=y} end,
    }
    setfenv(beaconScript,setmetatable(env,{__index=_G}))
    frame=108; beaconScript() -- divisible by 3 and 4: sparks + focus ring, no port flash yet
    assert(sounds==0 and port.value_int==0 and light.b==255 and #particles==10)
    frame=160; beaconScript() -- remaining == 30 (and %4==0): 8 focus ring sparks + 12 port flash sparks
    assert(sounds==1 and port.value_int==1 and #particles==30)
    frame=161; beaconScript() -- does not repeat port flash
    assert(sounds==1)
end

-- 3. strike_fx: shockwave expansion, screenshake, and battlefield smoke/ember afterglow
--    Plus guard that no bombardment payload invokes an AudioLoopComponent or sky-horn drone event.
do
    local payloads=dofile(root.."strike_payloads.lua")
    for id,p in pairs(payloads) do
        for _,list in ipairs({p.launchSounds or {},p.impactSounds or {}}) do
            for _,cue in ipairs(list) do
                assert(not cue[2]:find("passby",1,true),id.." must not call looping passby via GamePlaySound")
                assert(cue[2]~="misc/beam_from_sky_start",id.." must not call uncancelled beam_from_sky_start")
            end
        end
    end
    for _,style in ipairs({"fire","plasma","fission"}) do
        local data={name=style,value_int=0,value_float=54,value_string="18"}
        local rings={
            nh_strike_ring_fire={enabled=false,special_scale_x=0.15,special_scale_y=0.15,alpha=0.92},
            nh_strike_ring_plasma={enabled=false,special_scale_x=0.15,special_scale_y=0.15,alpha=0.92},
            nh_strike_ring_fission={enabled=false,special_scale_x=0.15,special_scale_y=0.15,alpha=0.92},
        }
        local light={enabled=true,r=0,g=0,b=0,radius=48}
        local shakes,particles=0,{}
        local env
    env={
            GetUpdatedEntityID=function() return 800 end,
            EntityGetTransform=function() return 50,60 end,
            EntityGetFirstComponentIncludingDisabled=function(_,kind,tag)
                if tag=="nh_strike_fx" then return data end
                if tag=="nh_strike_light" then return light end
                return rings[tag]
            end,
            EntitySetComponentIsEnabled=function(_,c,en) c.enabled=en end,
            EntityRefreshSprite=function() end,
            ComponentGetValue2=function(c,k) return c[k] end,
            ComponentSetValue2=function(c,k,v) c[k]=v end,
            GameScreenshake=function(s) assert(s==18); shakes=shakes+1 end,
            GameCreateCosmeticParticle=function(mat,x,y,howMany,vx,vy,color,lmin,lmax,force)
                assert(howMany==1 and force==false,"strike_fx particles must stay budgeted")
                particles[#particles+1]=mat
            end,
        }
        setfenv(fxScript,setmetatable(env,{__index=_G}))
        fxScript()
        local activeRing=rings["nh_strike_ring_"..style]
        assert(shakes==1 and activeRing.enabled and #particles==12)
        for tag,ring in pairs(rings) do
            if tag~="nh_strike_ring_"..style then assert(not ring.enabled) end
        end
        for _=1,16 do fxScript() end
        assert(not activeRing.enabled and not light.enabled and activeRing.special_scale_x==1 and activeRing.alpha==0)
        local beforeAfterglow=#particles
        for _=1,30 do fxScript() end
        assert(#particles>beforeAfterglow,"afterglow emits smoke/embers after shockwave finishes")
    end
end

print("Bombardment framework: decoupled mastery/self-damage, shield drain, rollback guard, beacon cue and shockwave afterglow passed.")
