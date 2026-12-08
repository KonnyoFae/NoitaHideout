-- Stage 3 bombardment verification:
-- 1) SFW Sensor-Fuzed Weapons (carrier dispersal + spinning cone alignment ignition + homing).
-- 2) Railgun ionized beam trail (scale, fade, budgeted shock sparks).
-- 3) Orbital Laser (7 s heaviest tracking, composite SLICE+FIRE+DRILL, shield drain, Lv30 0% self, scorch).
-- 4) Magnetic Storm Mine (EMP shock, ELECTROCUTION stun, neighboring mine chain detonation).
-- 5) Multi-wave strike_markers.nextWave refresh & heaviest finisher pivot.
local root="mods/noita_hideout/files/"

-- 1. SFW carrier dispersal + spinning submunition sensor ignition
do
    local burst=assert(loadfile(root.."projectiles/strike_sfw_burst.lua"))
    local loaded,nextSub,fxCount,sounds={},500,0,{}
    local env
    env={
        GetUpdatedEntityID=function() return 99 end,
        EntityGetFirstComponentIncludingDisabled=function(id,kind,tag)
            if id==99 then
                if kind=="ProjectileComponent" then return {mWhoShot=1,mShooterHerdId=9} end
                if kind=="VelocityComponent" then return {mVelocity={0,200},mPrevVelocity={0,200}} end
                if kind=="VariableStorageComponent" and tag=="nh_strike_mastery" then
                    return {name="missile_barrage",value_float=2.5,value_string="0.5"}
                end
            end
            local sub=loaded[id]
            if not sub then return nil end
            if kind=="ProjectileComponent" then return sub.proj end
            if kind=="VelocityComponent" then return sub.vel end
            if kind=="VariableStorageComponent" and tag=="nh_sfw" then return sub.sfw end
        end,
        EntityAddComponent2=function(id,kind,fields)
            loaded[id].added=loaded[id].added or {}
            loaded[id].added[fields._tags or kind]=fields
            return fields
        end,
        ComponentGetValue2=function(c,k) if k=="mVelocity" or k=="mPrevVelocity" then return unpack(c[k]) end; return c[k] end,
        ComponentSetValue2=function(c,k,a,b) c[k]=b and {a,b} or a end,
        EntityGetTransform=function() return 100,200 end,
        DoesWorldExistAt=function() return true end,
        RaytraceSurfaces=function() return false end,
        GamePlaySound=function(b,e) sounds[#sounds+1]=e end,
        EntityLoad=function(path,x,y)
            if path==root.."projectiles/strike_fx.xml" then fxCount=fxCount+1; return 800 end
            assert(path==root.."projectiles/strike_submunition.xml")
            nextSub=nextSub+1
            local id=nextSub
            loaded[id]={x=x,y=y,proj={damage=16},vel={},sfw={}}
            return id
        end,
        dofile_once=function(path) local f=assert(loadfile(path)); setfenv(f,setmetatable(env,{__index=_G})); return f() end,
    }
    setfenv(burst,setmetatable(env,{__index=_G}))
    burst()
    local subCount=0
    for _,s in pairs(loaded) do
        subCount=subCount+1
        assert(s.proj.damage==40 and s.proj.mWhoShot==1)
        assert(s.added.nh_strike_mastery.name=="sfw_submunition" and s.added.nh_strike_mastery.value_float==2.5)
    end
    assert(subCount==4 and fxCount==1 and #sounds==2,"carrier deploys 4 SFW submunitions with mastery snapshot")

    -- Spinning tick: stays scanning while enemy is outside cone or blocked; ignites when aligned!
    local tick=assert(loadfile(root.."projectiles/strike_sfw_tick.lua"))
    local sfw={name="10",value_int=0,value_float=math.pi,value_string="0.2"}
    local proj={mWhoShot=1,lifetime=320,velocity_sets_rotation=false}
    local vel={mVelocity={0,0},air_friction=5.5,terminal_velocity=680}
    local added,tSounds,tSparks={},{},0
    local enemyAngle=0 -- directly to the right (+X, angle 0)
    local blocked=true
    local entities={
        [1]={x=40,y=0,tags={player_unit=true},hp=10,herd=9},
        [20]={x=80,y=0,tags={enemy=true},hp=100,herd=45},
        [99]={x=0,y=0},
    }
    local tEnv
    tEnv={
        GetUpdatedEntityID=function() return 99 end,
        EntityGetTransform=function(id) local e=entities[id]; return e.x,e.y end,
        EntitySetTransform=function(id,x,y,a) entities[id].a=a end,
        EntityGetFirstHitboxCenter=function(id) local e=entities[id]; return e.x,e.y end,
        EntityGetIsAlive=function(id) return entities[id]~=nil end,
        EntityHasTag=function(id,tag) return entities[id] and entities[id].tags and entities[id].tags[tag] or false end,
        EntityGetFirstComponentIncludingDisabled=function(id,kind,tag)
            if id==99 then
                if kind=="VariableStorageComponent" and tag=="nh_sfw" then return sfw end
                if kind=="ProjectileComponent" then return proj end
                if kind=="VelocityComponent" then return vel end
            end
        end,
        EntityGetFirstComponent=function(id,kind)
            local e=entities[id]
            if e and kind=="DamageModelComponent" then return {hp=e.hp} end
        end,
        EntityGetInRadiusWithTag=function() return {20} end,
        ComponentGetValue2=function(c,k) if k=="mVelocity" then return unpack(c[k]) end; return c[k] end,
        ComponentSetValue2=function(c,k,a,b) c[k]=b and {a,b} or a end,
        EntityAddComponent2=function(_,kind,fields) added[kind]=fields; return fields end,
        GameGetGameEffectCount=function() return 0 end,
        EntityGetHerdRelationSafe=function(a,b) return entities[a].herd==entities[b].herd and 100 or 0 end,
        RaytraceSurfaces=function() return blocked end,
        GamePlaySound=function(_,ev) tSounds[#tSounds+1]=ev end,
        GameCreateCosmeticParticle=function(_,_,_,hm,_,_,_,_,_,fc) assert(hm==1 and fc==false); tSparks=tSparks+1 end,
        dofile_once=function(path) local f=assert(loadfile(path)); setfenv(f,setmetatable(tEnv,{__index=_G})); return f() end,
    }
    setfenv(tick,setmetatable(tEnv,{__index=_G}))
    -- Facing pi (away from enemy at angle 0): does not ignite
    tick(); assert(sfw.value_int==1 and not added.HomingComponent)
    -- Facing enemy (angle ~0), but wall blocks sight: does not ignite
    sfw.value_float=-0.2; blocked=true
    tick(); assert(sfw.value_int==1 and not added.HomingComponent)
    -- Wall clear & nose aligned with enemy: IGNITE!
    sfw.value_float=-0.2; blocked=false
    tick()
    assert(sfw.value_int==2 and proj.velocity_sets_rotation==true and proj.lifetime==48)
    assert(vel.air_friction==-2.2 and vel.mVelocity[1]>350)
    assert(added.HomingComponent and added.HomingComponent.predefined_target==20)
    assert(#tSounds==2 and tSounds[1]=="game_effect/teleport/tick" and tSounds[2]=="projectiles/rocket/create")
    -- Subsequent ignited tick emits exhaust spark and does not re-trigger sound
    tick(); assert(#tSounds==2 and tSparks>6)
end

-- 2. Railgun ionized beam trail
do
    local trail=assert(loadfile(root.."projectiles/strike_rail_trail.lua"))
    local cfg={value_int=0,value_float=320,value_string="0"}
    local spr={special_scale_x=1,special_scale_y=1.25,alpha=0.96}
    local light={radius=80}
    local sparks=0
    local env={
        GetUpdatedEntityID=function() return 1 end,
        EntityGetTransform=function() return 10,20 end,
        EntityGetFirstComponentIncludingDisabled=function(_,kind,tag)
            if tag=="nh_rail_trail" then return cfg end
            if tag=="nh_rail_beam" then return spr end
            if tag=="nh_rail_light" then return light end
        end,
        ComponentGetValue2=function(c,k) return c[k] end,
        ComponentSetValue2=function(c,k,v) c[k]=v end,
        EntityRefreshSprite=function() end,
        GameCreateCosmeticParticle=function(mat,_,_,hm,_,_,_,_,_,fc)
            assert(mat=="spark_blue" and hm==1 and fc==false)
            sparks=sparks+1
        end,
    }
    setfenv(trail,setmetatable(env,{__index=_G}))
    trail()
    assert(spr.special_scale_x==10 and sparks>0 and light.radius==80)
    for _=1,40 do trail() end
    assert(spr.alpha==0 and light.radius==0)
end

-- 3. Orbital Laser: heaviest tracking, composite SLICE+FIRE+DRILL, shield drain, scorch, Lv30 0% self
do
    local orb=assert(loadfile(root.."projectiles/strike_orbital_laser.lua"))
    for _,case in ipairs({{enemyFactor=1,selfFactor=1},{enemyFactor=4,selfFactor=0}}) do
        local state={name="0",value_int=1,value_float=0,value_string="0"}
        local strike={name="orbital_laser",value_float=case.enemyFactor,value_string=tostring(case.selfFactor)}
        local beam={special_scale_x=1,special_scale_y=1,alpha=0}
        local light={radius=0}
        local shields={[501]={host=21,energy=1.0}}
        local entities={
            [1]={x=5,y=0,tags={player_unit=true},hp=10,herd=9},
            [20]={x=30,y=0,tags={enemy=true,mortal=true},hp=20,maxHp=20,herd=45}, -- lighter grunt
            [21]={x=4,y=0,tags={enemy=true,mortal=true},hp=200,maxHp=500,herd=45}, -- Boss under beam
            [99]={x=0,y=0},
        }
        local hits,scorchCount={},0
        local env
        env={
            GetUpdatedEntityID=function() return 99 end,
            EntityGetTransform=function(id)
                if id==501 then return 4,0 end
                local e=entities[id]; return e.x,e.y
            end,
            EntitySetTransform=function(id,x,y) entities[id].x,entities[id].y=x,y end,
            EntityGetFirstHitboxCenter=function(id) local e=entities[id]; return e.x,e.y end,
            EntityGetRootEntity=function(id) return shields[id] and shields[id].host or id end,
            EntityGetIsAlive=function(id) return entities[id]~=nil end,
            EntityHasTag=function(id,tag) return entities[id] and entities[id].tags and entities[id].tags[tag] or false end,
            EntityGetFirstComponentIncludingDisabled=function(id,kind,tag)
                if id==99 then
                    if tag=="nh_orbital_state" then return state end
                    if tag=="nh_strike_mastery" then return strike end
                    if tag=="nh_orbital_beam" then return beam end
                    if tag=="nh_orbital_light" then return light end
                end
                local e=entities[id]
                if e and kind=="DamageModelComponent" then return {hp=e.hp,max_hp=e.maxHp or e.hp} end
                if e and kind=="GenomeDataComponent" then return {herd_id=e.herd} end
            end,
            EntityGetFirstComponent=function(id,kind)
                if shields[id] and kind=="EnergyShieldComponent" then return shields[id] end
                local e=entities[id]
                if not e then return nil end
                if kind=="DamageModelComponent" then return {hp=e.hp,max_hp=e.maxHp or e.hp} end
                if kind=="HitboxComponent" then return {aabb_min_x=-4,aabb_max_x=4,aabb_min_y=-4,aabb_max_y=4} end
            end,
            EntityGetInRadiusWithTag=function(_,_,_,tag)
                if tag=="energy_shield" then return {501} end
                local out={}
                for id,e in pairs(entities) do if e.tags and e.tags[tag] then out[#out+1]=id end end
                return out
            end,
            ComponentGetValue2=function(c,k) return c[k] end,
            ComponentSetValue2=function(c,k,v) c[k]=v end,
            EntityRefreshSprite=function() end,
            DoesWorldExistAt=function() return true end,
            ModIsEnabled=function() return false end,
            GameGetGameEffectCount=function() return 0 end,
            EntityGetHerdRelationSafe=function(a,b) return entities[a].herd==entities[b].herd and 100 or 0 end,
            GameCreateCosmeticParticle=function(_,_,_,hm,_,_,_,_,_,fc) assert(hm==1 and fc==false) end,
            GameScreenshake=function() end,
            EntityLoad=function(path) assert(path==root.."projectiles/strike_laser_scorch.xml"); scorchCount=scorchCount+1; return 700 end,
            EntityInflictDamage=function(target,amount,dmgType,msg)
                assert(msg=="$nh_hideout_strike_orbital_laser")
                hits[target]=hits[target] or {}
                hits[target][dmgType]=(hits[target][dmgType] or 0)+amount
            end,
            dofile_once=function(path) local f=assert(loadfile(path)); setfenv(f,setmetatable(env,{__index=_G})); return f() end,
        }
        setfenv(orb,setmetatable(env,{__index=_G}))
        for _=1,12 do orb() end
        assert(state.value_float==21,"locks heaviest enemy (Boss)")
        assert(entities[99].x==4,"tracks smoothly onto Boss")
        assert(scorchCount==1,"melts terrain every 12 frames")
        assert(math.abs(shields[501].energy-0.3)<0.001,"drains shield across two damage ticks")
        assert(math.abs(hits[21].DAMAGE_SLICE-1.6*case.enemyFactor)<0.001)
        assert(math.abs(hits[21].DAMAGE_FIRE-1.2*case.enemyFactor)<0.001)
        assert(math.abs(hits[21].DAMAGE_DRILL-1.2*case.enemyFactor)<0.001)
        if case.selfFactor==0 then
            assert(not hits[1],"Lv30 orbital laser deals 0 self-damage")
        else
            assert(math.abs(hits[1].DAMAGE_FIRE-1.2)<0.001 and math.abs(hits[1].DAMAGE_SLICE-0.8)<0.001)
        end
    end
end

-- 4. Magnetic storm mine EMP stun + neighboring mine chain detonation
do
    local mineScript=assert(loadfile(root.."projectiles/mine_impact.lua"))
    local entities={
        [1]={x=50,y=0,tags={player_unit=true},hp=10,herd=9},
        [2]={x=10,y=0,tags={enemy=true,mortal=true},hp=100,herd=45},
        [80]={x=32,y=0,tags={nh_field_mine=true},hp=0.5}, -- neighboring mine within 44 px
        [99]={x=0,y=0,expl={},hp=0,sprites={{rect_animation="detonate"}}},
    }
    local stunned,chainHit={},false
    local env
    env={
        GetUpdatedEntityID=function() return 99 end,
        EntityGetFirstComponentIncludingDisabled=function(id,kind)
            local e=entities[id]; if not e then return nil end
            if kind=="ExplosionComponent" then return e.expl end
            if kind=="DamageModelComponent" and e.hp~=nil then return {hp=e.hp} end
            if kind=="GenomeDataComponent" and e.herd then return {herd_id=e.herd} end
        end,
        EntityGetFirstComponent=function(id,kind)
            local e=entities[id]; if not e then return nil end
            if kind=="DamageModelComponent" and e.hp~=nil then return {hp=e.hp} end
            if kind=="HitboxComponent" then return {aabb_min_x=0,aabb_max_x=0,aabb_min_y=0,aabb_max_y=0} end
        end,
        ComponentGetValue2=function(c,k) return c[k] end,
        ComponentSetValue2=function(c,k,v) c[k]=v end,
        EntityGetTransform=function(id) local e=entities[id]; return e.x,e.y end,
        EntityGetFirstHitboxCenter=function(id) local e=entities[id]; return e.x,e.y end,
        EntityGetRootEntity=function(id) return id end,
        EntityGetIsAlive=function(id) return entities[id]~=nil end,
        EntityHasTag=function(id,tag) return entities[id] and entities[id].tags and entities[id].tags[tag] or false end,
        EntityGetWithTag=function(tag) return tag=="player_unit" and {1} or {} end,
        EntityGetInRadiusWithTag=function(x,y,r,tag)
            local out={}
            for id,e in pairs(entities) do
                if e.tags and e.tags[tag] and (e.x-x)^2+(e.y-y)^2<=r*r then out[#out+1]=id end
            end
            return out
        end,
        GameGetGameEffectCount=function() return 0 end,
        GameGetGameEffect=function() return 0 end,
        GetGameEffectLoadTo=function(target,name) stunned[target]=name; return {frames=0} end,
        EntityGetHerdRelationSafe=function(a,b) return entities[a].herd==entities[b].herd and 100 or 0 end,
        DoesWorldExistAt=function() return true end,
        RaytraceSurfaces=function() return false end,
        ModIsEnabled=function() return false end,
        GlobalsGetValue=function() return "" end,
        GamePlaySound=function() end,
        GameCreateCosmeticParticle=function() end,
        EntityInflictDamage=function(target,amount,dmgType)
            if target==80 then chainHit=true end
        end,
        dofile_once=function(path) local f=assert(loadfile(path)); setfenv(f,setmetatable(env,{__index=_G})); return f() end,
    }
    setfenv(mineScript,setmetatable(env,{__index=_G}))
    mineScript()
    assert(stunned[2]=="ELECTROCUTION" and chainHit,"magnetic mine shocks enemy and chain-detonates neighbor")
end

-- 5. strike_markers.nextWave: wave refresh & finisher pivot to heaviest target
do
    local entities={
        [1]={x=0,y=0,tags={player_unit=true},hp=10,herd=9},
        [10]={x=15,y=0,tags={enemy=true},hp=30,maxHp=30,herd=45},
        [11]={x=50,y=0,tags={enemy=true},hp=500,maxHp=900,herd=45},
    }
    local env
    env={
        GameGetFrameNum=function() return 100 end,
        EntityGetIsAlive=function(id) return entities[id]~=nil end,
        EntityHasTag=function(id,tag) return entities[id] and entities[id].tags and entities[id].tags[tag] or false end,
        EntityGetFirstComponentIncludingDisabled=function(id,kind)
            local e=entities[id]; if not e then return nil end
            if kind=="DamageModelComponent" then return {hp=e.hp,max_hp=e.maxHp or e.hp} end
            if kind=="GenomeDataComponent" then return {herd_id=e.herd} end
        end,
        ComponentGetValue2=function(c,k) return c[k] end,
        ComponentSetValue2=function(c,k,v) c[k]=v end,
        EntityGetFirstHitboxCenter=function(id) local e=entities[id]; return e.x,e.y end,
        EntityGetTransform=function(id) local e=entities[id]; return e.x,e.y end,
        EntityGetInRadiusWithTag=function() return {10,11} end,
        DoesWorldExistAt=function() return true end,
        GameGetGameEffectCount=function() return 0 end,
        EntityGetHerdRelationSafe=function(a,b) return entities[a].herd==entities[b].herd and 100 or 0 end,
        dofile=function(path) local f=assert(loadfile(path)); setfenv(f,setmetatable(env,{__index=_G})); return f() end,
    }
    local markers=env.dofile(root.."strike_markers.lua")
    local g=markers.create(0,0,0,0,{markers=4,acquireRadius=120,chaseRadius=160},1,1)
    for i=1,4 do markers.consume(g,i) end
    assert(#markers.activeSlots(g)==0)
    -- Next wave reactivates 4 fresh markers; finisher switches to 1 heaviest marker (Boss 11).
    markers.nextWave(g,1,4)
    assert(#markers.activeSlots(g)==4)
    markers.nextWave(g,1,1,"heaviest")
    assert(#markers.activeSlots(g)==1 and g.slots[1].target==11,"finisher wave targets heaviest survivor")
end

print("Stage 3 bombardment: SFW submunitions, railgun trail, orbital laser, magnetic mines and multi-wave markers passed.")
