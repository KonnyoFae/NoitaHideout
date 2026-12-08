-- Verification of the unified Shrapnel Engine (shrapnel.lua), generic projectile wrapper
-- (shrapnel_burst.lua), minelayer settlement (mine_impact.lua), and dual-radius XML coverage.
local root="mods/noita_hideout/files/"

local function makeEnv(entities,opts)
    opts=opts or {}
    local hits,sparks={},{}
    local env
    env={
        GetUpdatedEntityID=function() return opts.selfId or 99 end,
        EntityGetFirstComponentIncludingDisabled=function(id,kind,tag)
            local e=entities[id]
            if not e then return nil end
            if kind=="ProjectileComponent" then return e.proj end
            if kind=="ExplosionComponent" then return e.expl end
            if kind=="DamageModelComponent" and e.hp~=nil then return {hp=e.hp} end
            if kind=="GenomeDataComponent" and e.herd then return {herd_id=e.herd} end
            if kind=="SpriteComponent" then return e.sprites and e.sprites[1] end
            if kind=="VariableStorageComponent" then
                if tag=="nh_shrapnel" then return e.shrapnel and e.shrapnel[1] end
                if tag=="nh_strike_mastery" then return e.strike end
                if tag=="nh_mastery_effect" then return e.mastery end
            end
        end,
        EntityGetComponentIncludingDisabled=function(id,kind,tag)
            local e=entities[id]
            if not e then return nil end
            if kind=="VariableStorageComponent" and tag=="nh_shrapnel" then return e.shrapnel end
            if kind=="SpriteComponent" then return e.sprites end
        end,
        EntityGetFirstComponent=function(id,kind)
            local e=entities[id]
            if not e then return nil end
            if kind=="DamageModelComponent" and e.hp~=nil then return {hp=e.hp} end
            if kind=="HitboxComponent" then return e.box or {aabb_min_x=0,aabb_max_x=0,aabb_min_y=0,aabb_max_y=0} end
        end,
        ComponentGetValue2=function(c,k) return c[k] end,
        ComponentSetValue2=function(c,k,v) c[k]=v end,
        EntityGetTransform=function(id) local e=entities[id]; if e then return e.x,e.y end end,
        EntityGetFirstHitboxCenter=function(id) local e=entities[id]; if e then return e.x,e.y end end,
        EntityGetRootEntity=function(id) return id end,
        EntityGetIsAlive=function(id) return entities[id]~=nil end,
        EntityHasTag=function(id,tag) return entities[id] and entities[id].tags and entities[id].tags[tag] or false end,
        EntityGetWithTag=function(tag)
            local out={}
            for id,e in pairs(entities) do if e.tags and e.tags[tag] then out[#out+1]=id end end
            table.sort(out)
            return out
        end,
        EntityGetInRadiusWithTag=function(x,y,r,tag)
            local out={}
            for id,e in pairs(entities) do
                if e.tags and e.tags[tag] and (e.x-x)^2+(e.y-y)^2<=r*r then out[#out+1]=id end
            end
            return out
        end,
        GameGetGameEffectCount=function() return 0 end,
        EntityGetHerdRelationSafe=function(a,b)
            local ea,eb=entities[a],entities[b]
            return ea and eb and ea.herd==eb.herd and 100 or 0
        end,
        DoesWorldExistAt=function() return opts.world~=false end,
        RaytraceSurfaces=opts.ray or function() return false end,
        ModIsEnabled=function() return false end,
        GlobalsGetValue=function(k) return opts.globals and opts.globals[k] or "" end,
        GameCreateCosmeticParticle=function(mat,x,y,howMany,vx,vy,color,lifeMin,lifeMax,forceCreate,drawFront,collide,randVel,gx,gy)
            assert(howMany==1,"4th arg must be how_many=1 (never velocity)")
            assert(type(vx)=="number" and type(vy)=="number" and type(lifeMin)=="number" and type(lifeMax)=="number" and lifeMax>=lifeMin)
            assert(forceCreate==false and drawFront==true and collide==true)
            if mat~="spark_electric" then assert(gy==140) end
            sparks[#sparks+1]={mat=mat,collide=collide}
        end,
        EntityInflictDamage=function(target,amount,dmgType,msg)
            hits[target]=hits[target] or {total=0,byType={},msg=msg}
            hits[target].total=hits[target].total+amount
            hits[target].byType[dmgType]=(hits[target].byType[dmgType] or 0)+amount
        end,
        dofile_once=function(path) local f=assert(loadfile(path)); setfenv(f,setmetatable(env,{__index=_G})); return f() end,
        dofile=function(path) local f=assert(loadfile(path)); setfenv(f,setmetatable(env,{__index=_G})); return f() end,
    }
    return env,hits,sparks
end

-- 1. Falloff curve, HE (60/40) vs AP (35/65) profiles, wall occlusion, self-safe weapon rule.
do
    local entities={
        [1]={x=5,y=0,tags={player_unit=true},hp=10,herd=9}, -- shooter in core
        [2]={x=8,y=0,tags={enemy=true,mortal=true},hp=50,herd=45}, -- enemy in 0-40% core (dist 8 <= 12)
        [3]={x=21,y=0,tags={enemy=true,mortal=true},hp=50,herd=45}, -- enemy at 70% outer ring (falloff 0.65)
        [4]={x=30,y=0,tags={enemy=true,mortal=true},hp=50,herd=45}, -- enemy at edge (falloff 0.30)
        [5]={x=31,y=0,tags={enemy=true,mortal=true},hp=50,herd=45}, -- outside radius
        [6]={x=-15,y=0,tags={enemy=true,mortal=true},hp=50,herd=45}, -- behind a solid wall (x < -10)
        [7]={x=6,y=0,tags={nh_deployed_turret=true,mortal=true},hp=50,herd=9}, -- friendly turret
    }
    local env,hits,sparks=makeEnv(entities,{ray=function(x,y,tx,ty) return tx<-10 end})
    local shrapnel=env.dofile(root.."shrapnel.lua")
    assert(shrapnel.falloff(0,30)==1 and shrapnel.falloff(12,30)==1)
    assert(math.abs(shrapnel.falloff(21,30)-0.65)<0.001)
    assert(math.abs(shrapnel.falloff(30,30)-0.30)<0.001)
    assert(shrapnel.falloff(31,30)==0)

    -- HE profile (60% SLICE, 40% DRILL), self-safe weapon (selfFactor=0), enemyFactor=2.0
    local res=shrapnel.detonate({x=0,y=0,owner=1,radius=30,damage=10,profile="he",enemyFactor=2,selfFactor=0,message="$nh_hideout_auto_grenade"})
    assert(res.enemies==3 and not res.selfHit)
    assert(#sparks>=8 and #sparks<=18 and sparks[1].mat=="spark_yellow" and sparks[1].collide==true)
    assert(math.abs(hits[2].byType.DAMAGE_SLICE-12)<0.001 and math.abs(hits[2].byType.DAMAGE_DRILL-8)<0.001)
    assert(math.abs(hits[3].total-20*0.65)<0.001)
    assert(math.abs(hits[4].total-20*0.30)<0.001)
    assert(not hits[1] and not hits[5] and not hits[6] and not hits[7],"player, out-of-range, occluded and ally safe")

    -- AP profile (35% SLICE, 65% DRILL), bombardment selfFactor=0.5 with wall occlusion on caller
    local env2,hits2,sparks2=makeEnv(entities,{ray=function(x,y,tx,ty) return tx<-10 end})
    local shrapnel2=env2.dofile(root.."shrapnel.lua")
    local res2=shrapnel2.detonate({x=0,y=0,owner=1,radius=30,damage=10,profile="ap",enemyFactor=3,selfFactor=0.5,selfDamage=10})
    assert(res2.selfHit)
    assert(sparks2[1].mat=="spark_white")
    assert(math.abs(hits2[2].byType.DAMAGE_SLICE-10.5)<0.001 and math.abs(hits2[2].byType.DAMAGE_DRILL-19.5)<0.001)
    assert(math.abs(hits2[1].total-5)<0.001 and math.abs(hits2[1].byType.DAMAGE_DRILL-3.25)<0.001)
    -- Wall blocks caller shrapnel when outside 10 px point-blank tolerance
    entities[1].x=-15
    local env3,hits3=makeEnv(entities,{ray=function(x,y,tx,ty) return tx<-10 end})
    local res3=env3.dofile(root.."shrapnel.lua").detonate({x=0,y=0,owner=1,radius=30,damage=10,profile="ap",enemyFactor=1,selfFactor=1,selfDamage=10})
    assert(not res3.selfHit and not hits3[1],"solid cover blocks caller shrapnel")
    -- Ownerless detonation still protects player and friendly turrets
    entities[1].x=5
    local env4,hits4=makeEnv(entities)
    env4.dofile(root.."shrapnel.lua").detonate({x=0,y=0,owner=0,radius=30,damage=10,profile="he"})
    assert(not hits4[1] and not hits4[7] and hits4[2],"ownerless shrapnel still protects allies")
end

-- 2. shrapnel_burst.lua: last-component override, mastery scaling, rollback, timeout & strike guards.
do
    local burst=assert(loadfile(root.."projectiles/shrapnel_burst.lua"))
    local entities={
        [1]={x=4,y=0,tags={player_unit=true},hp=10,herd=9},
        [2]={x=5,y=0,tags={enemy=true,mortal=true},hp=100,herd=45},
        [99]={
            x=0,y=0,
            proj={mWhoShot=1,lifetime=10,on_lifetime_out_explode=false},
            mastery={value_float=2.5},
            shrapnel={
                {name="ap",value_int=30,value_float=3.6,value_string="$nh_hideout_railgun"}, -- parent (support_rail)
                {name="plasma",value_int=16,value_float=1.2,value_string="$nh_hideout_battle_staff"}, -- child override (staff_rail)
            },
        },
    }
    local env,hits,sparks=makeEnv(entities)
    setfenv(burst,setmetatable(env,{__index=_G}))
    burst()
    assert(hits[2] and math.abs(hits[2].total-1.2*2.5)<0.001 and hits[2].msg=="$nh_hideout_battle_staff")
    assert(sparks[1].mat=="spark_blue" and not hits[1],"child override + mastery scaling + 0 self-damage")

    -- Timeout with on_lifetime_out_explode=false (patrol_dive / turret shell fizzle) must NOT trigger shrapnel.
    entities[99].proj.lifetime=0
    local env2,hits2=makeEnv(entities)
    setfenv(burst,setmetatable(env2,{__index=_G})); burst()
    assert(not next(hits2),"fizzled timeout skips shrapnel")

    -- Timeout with on_lifetime_out_explode=true (ammo_blast, lifetime=0) MUST trigger shrapnel.
    entities[99].proj.on_lifetime_out_explode=true
    local env3,hits3=makeEnv(entities)
    setfenv(burst,setmetatable(env3,{__index=_G})); burst()
    assert(hits3[2],"explode-on-timeout triggers shrapnel")

    -- Bombardment overlap guard: strike_rail / strike_plasma carry nh_strike_mastery and must be skipped.
    entities[99].strike={name="rail_snipe",value_float=1,value_string="1"}
    local env4,hits4=makeEnv(entities)
    setfenv(burst,setmetatable(env4,{__index=_G})); burst()
    assert(not next(hits4),"strike_mastery entities skip shrapnel_burst")

    -- Rollback guard: removed ProjectileComponent must be silent.
    entities[99].strike=nil; entities[99].proj=nil
    local env5,hits5=makeEnv(entities)
    setfenv(burst,setmetatable(env5,{__index=_G})); burst()
    assert(not next(hits5),"rolled back projectile skips shrapnel")
end

-- 3. mine_impact.lua: ignores off-screen despawn; settles dual-radius blast + HE shrapnel with Bombardment mastery.
do
    local mineScript=assert(loadfile(root.."projectiles/mine_impact.lua"))
    local entities={
        [1]={x=8,y=0,tags={player_unit=true},hp=10,herd=9},
        [2]={x=10,y=0,tags={enemy=true,mortal=true},hp=100,herd=45}, -- inside core blast (20 px) + core shrapnel
        [3]={x=26,y=0,tags={enemy=true,mortal=true},hp=100,herd=45}, -- outer HE shrapnel only (20..30 px)
        [99]={x=0,y=0,expl={},hp=0.5,sprites={{rect_animation="stand"}}},
    }
    -- Off-screen despawn (hp>0, rect_animation="stand") must NOT detonate.
    local env0,hits0=makeEnv(entities)
    setfenv(mineScript,setmetatable(env0,{__index=_G})); mineScript()
    assert(not next(hits0),"untriggered mine despawn stays silent")

    -- Triggered at Bombardment Lv0 (1.0x enemy, 100% self) vs Lv30 (4.0x enemy, 0% self)
    entities[99].sprites[1].rect_animation="detonate"
    local env1,hits1=makeEnv(entities,{globals={nh_weapon_mastery_run="1/1",noita_hideout_run_v1="1/1",nh_weapon_mastery_bombardment="0"}})
    setfenv(mineScript,setmetatable(env1,{__index=_G})); mineScript()
    assert(math.abs(hits1[2].byType.DAMAGE_EXPLOSION-5.0)<0.001 and math.abs(hits1[2].byType.DAMAGE_ELECTRICITY-3.2)<0.001)
    assert(math.abs(hits1[2].byType.DAMAGE_SLICE-2.8*0.6)<0.001 and math.abs(hits1[2].byType.DAMAGE_DRILL-2.8*0.4)<0.001)
    assert(not hits1[3].byType.DAMAGE_EXPLOSION and hits1[3].byType.DAMAGE_SLICE>0,"mine dual-radius outer shrapnel")
    assert(math.abs(hits1[1].total-(5.0+2.8))<0.001,"Lv0 mine full unscaled self-damage")

    -- Lv30 XP = 60*30 + 5*30*29 = 6150
    local env2,hits2=makeEnv(entities,{globals={nh_weapon_mastery_run="1/1",noita_hideout_run_v1="1/1",nh_weapon_mastery_bombardment="6150"}})
    setfenv(mineScript,setmetatable(env2,{__index=_G})); mineScript()
    assert(math.abs(hits2[2].byType.DAMAGE_EXPLOSION-20.0)<0.001 and math.abs(hits2[2].byType.DAMAGE_ELECTRICITY-12.8)<0.001 and math.abs(hits2[2].byType.DAMAGE_SLICE-2.8*0.6*4)<0.001)
    assert(not hits2[1],"Lv30 mine deals 0 self-damage")
end

-- 4. Static XML & firearm_modes generator parity check (all covered explosives + exclusions).
do
    local function read(path)
        local f=assert(io.open(path,"rb"),"missing "..path)
        local data=f:read("*a"); f:close(); return data
    end
    local cases={
        {root.."projectiles/support_grenade.xml",14,22,"he"},
        {root.."projectiles/support_missile.xml",10,15,"ap"},
        {root.."projectiles/support_rail.xml",20,30,"ap"},
        {root.."projectiles/support_plasma.xml",10,16,"fission"},
        {root.."projectiles/patrol_dive.xml",21,32,"he"},
        {root.."projectiles/ammo_blast.xml",11,16,"he"},
        {root.."bow/cluster.xml",13,20,"he"},
        {root.."bow/fragment.xml",8,12,"he"},
        {root.."projectiles/staff_rail.xml",11,16,"plasma"},
        {root.."turrets/chaingun_shell.xml",8,12,"ap"},
        {root.."turrets/missile_round.xml",11,16,"he"},
    }
    for _,c in ipairs(cases) do
        local xml=read(c[1])
        local blastR=tonumber(xml:match('explosion_radius="(%d+)"'))
        local shrapR=tonumber(xml:match('_tags="nh_shrapnel"[^>]*value_int="(%d+)"'))
        local prof=xml:match('_tags="nh_shrapnel"[^>]*name="([^"]+)"')
        assert(blastR==c[2] and shrapR==c[3] and blastR<shrapR and prof==c[4],c[1].." dual-radius parity")
    end
    local mineXml=read(root.."projectiles/field_mine.xml")
    assert(mineXml:find('explosion_radius="22"',1,true) and mineXml:find("mine_impact.lua",1,true))

    -- Exclusions requested by user must NOT have shrapnel hooks.
    for _,excluded in ipairs({root.."katana_draw_blast.xml",root.."projectiles/staff_orb.xml"}) do
        local xml=read(excluded)
        assert(not xml:find("nh_shrapnel",1,true) and not xml:find("shrapnel_burst.lua",1,true),excluded.." must remain excluded")
    end

    -- Verify firearm_modes.register generates dual-radius + scaled rank shrapnel XMLs.
    local generated={}
    ModTextFileSetContent=function(path,content) generated[path]=content end
    local modes=dofile(root.."firearm_modes.lua")
    local weaponMods=dofile(root.."ammo_mods.lua")
    modes.register(weaponMods)
    local m0=assert(generated[root.."projectiles/multi_missile0.xml"])
    local m30=assert(generated[root.."projectiles/multi_missile0_lv30.xml"])
    assert(m0:find('explosion_radius="17"',1,true) and m0:find('value_int="26"',1,true) and m0:find('shrapnel_burst.lua',1,true))
    assert(m30:find('value_float="9.6"',1,true),"missile Lv30 shrapnel = 4.8 * 0.5 * 4 = 9.6")
    local b0=assert(generated[root.."projectiles/multi_beam0.xml"])
    assert(b0:find('explosion_radius="8"',1,true) and b0:find('value_int="13"',1,true) and b0:find('name="plasma"',1,true))
    local ab30=assert(generated[root.."projectiles/ammo_blast_lv30.xml"])
    assert(ab30:find('value_float="2"',1,true) and ab30:find('value_int="16"',1,true))
end

print("Shrapnel engine: HE/AP/plasma splits, falloff, wall occlusion, mastery scaling, mine impact and XML dual-radius parity passed.")
