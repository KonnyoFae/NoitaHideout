-- Verification of the Plasma -> Fission weapons overhaul:
-- 1) Support weapon heavy_plasma ("Fission rocket launcher"): 3-rocket auto-fire volley,
--    dual-radius blast + fission AP shrapnel + mastery-scaled resistance stripping & poison.
-- 2) Bombardment plasma_strafe ("Fission missile run"): teal fission missile XML,
--    dual-radius blast + fission AP shrapnel + mastery-scaled area fission stripping + teal FX/beacon.
local root="mods/noita_hideout/files/"

-- 1. Gun definition and XML wiring
do
    local guns=dofile(root.."guns.lua")
    local g=guns.types.heavy_plasma
    assert(g.zh=="裂解火箭发射器" and g.en=="Fission rocket launcher")
    assert(g.capacity==24 and g.interval==16 and g.volley==3 and g.spread>0)

    local function read(path)
        local f=assert(io.open(path,"rb"),"missing "..path)
        local s=f:read("*a"); f:close(); return s
    end
    local supportXml=read(root.."projectiles/support_plasma.xml")
    assert(supportXml:find("fission_rocket_swarm_sprite.xml",1,true))
    assert(supportXml:find("fission_rocket_impact.lua",1,true))
    assert(supportXml:find("shrapnel_burst.lua",1,true))
    assert(supportXml:find('explosion_radius="10"',1,true) and supportXml:find('value_int="16"',1,true))

    local strikeXml=read(root.."projectiles/strike_plasma.xml")
    assert(strikeXml:find("fission_missile_sprite.xml",1,true))
    assert(strikeXml:find("strike_impact.lua",1,true))
    assert(not strikeXml:find("plasma_cloud.xml",1,true))
end

-- 2. fission_rocket_impact.lua: resistance stripping + poison + mastery scaling + wall occlusion + rollback guard
do
    local script=assert(loadfile(root.."projectiles/fission_rocket_impact.lua"))
    local entities={
        [1]={x=4,y=0,tags={player_unit=true},hp=10,herd=9,mult={projectile=0.5,explosion=0.5}},
        [2]={x=12,y=0,tags={enemy=true,mortal=true},hp=100,herd=45,mult={projectile=0.2,explosion=0.2,melee=0.5}},
        [3]={x=-18,y=0,tags={enemy=true,mortal=true},hp=100,herd=45,mult={projectile=0.2}}, -- behind solid wall
        [99]={x=0,y=0,proj={mWhoShot=1,lifetime=20,on_lifetime_out_explode=true},mastery={value_float=2.0}},
    }
    local curses,poisons,sparks={},{},0
    local env
    env={
        GetUpdatedEntityID=function() return 99 end,
        EntityGetFirstComponentIncludingDisabled=function(id,kind,tag)
            local e=entities[id]; if not e then return nil end
            if kind=="ProjectileComponent" then return e.proj end
            if kind=="VariableStorageComponent" and tag=="nh_mastery_effect" then return e.mastery end
            if kind=="DamageModelComponent" then return e.mult and {hp=e.hp,mult=e.mult} end
            if kind=="GenomeDataComponent" then return {herd_id=e.herd} end
        end,
        EntityGetFirstComponent=function(id,kind)
            local e=entities[id]; if not e then return nil end
            if kind=="DamageModelComponent" then return e.mult and {hp=e.hp,mult=e.mult} end
            if kind=="HitboxComponent" then return {aabb_min_x=0,aabb_max_x=0,aabb_min_y=0,aabb_max_y=0} end
        end,
        ComponentGetValue2=function(c,k) return c[k] end,
        ComponentSetValue2=function(c,k,v) c[k]=v end,
        ComponentObjectGetValue2=function(c,obj,k) if obj=="damage_multipliers" then return c.mult[k] end end,
        ComponentObjectSetValue2=function(c,obj,k,v) if obj=="damage_multipliers" then c.mult[k]=v end end,
        EntityGetTransform=function(id) local e=entities[id]; return e.x,e.y end,
        EntityGetFirstHitboxCenter=function(id) local e=entities[id]; return e.x,e.y end,
        EntityGetRootEntity=function(id) return id end,
        EntityGetIsAlive=function(id) return entities[id]~=nil end,
        EntityHasTag=function(id,tag) return entities[id] and entities[id].tags and entities[id].tags[tag] or false end,
        EntityGetInRadiusWithTag=function(x,y,r,tag)
            local out={}
            for id,e in pairs(entities) do
                if e.tags and e.tags[tag] and (e.x-x)^2+(e.y-y)^2<=r*r then out[#out+1]=id end
            end
            return out
        end,
        GameGetGameEffectCount=function() return 0 end,
        GameGetGameEffect=function() return 0 end,
        GetGameEffectLoadTo=function(target,name) poisons[target]=name; return {frames=0} end,
        EntityGetHerdRelationSafe=function(a,b) return entities[a].herd==entities[b].herd and 100 or 0 end,
        DoesWorldExistAt=function() return true end,
        RaytraceSurfaces=function(_,_,tx) return tx<-10 end,
        ModIsEnabled=function() return false end,
        GameCreateCosmeticParticle=function(mat,x,y,howMany,vx,vy,color,lmin,lmax,force)
            assert(mat=="spark_teal" and howMany==1 and force==false)
            sparks=sparks+1
        end,
        EntityInflictDamage=function(target,amount,dmgType)
            assert(dmgType=="DAMAGE_CURSE")
            curses[target]=(curses[target] or 0)+amount
        end,
        dofile_once=function(path) local f=assert(loadfile(path)); setfenv(f,setmetatable(env,{__index=_G})); return f() end,
    }
    setfenv(script,setmetatable(env,{__index=_G}))
    script()
    -- Base load 22 * mastery 2.0 = 44 pts stripped from enemy 2's projectile resistance (0.2 -> 0.64)
    assert(sparks==10)
    assert(math.abs(entities[2].mult.projectile-0.64)<0.001,"44 resistance points stripped")
    assert(math.abs(curses[2]-(44*2/25))<0.001,"stripped resistance converts to curse damage")
    assert(poisons[2]=="POISON","fission rocket inflicts poison")
    assert(entities[1].mult.projectile==0.5 and not curses[1],"owner never fissioned")
    assert(entities[3].mult.projectile==0.2 and not curses[3],"wall blocks fission splash")

    -- Rollback guard
    entities[99].proj=nil; sparks=0
    script()
    assert(sparks==0,"rolled back rocket does not trigger fission impact")
end

-- 3. strike_impact.lua for plasma_strafe ("Fission missile run") + teal strike_fx / strike_beacon
do
    local impact=assert(loadfile(root.."projectiles/strike_impact.lua"))
    local entities={
        [1]={x=5,y=0,tags={player_unit=true},hp=10,herd=9,mult={projectile=0.3}},
        [2]={x=12,y=0,tags={enemy=true,mortal=true},hp=100,herd=45,mult={projectile=0.1,explosion=0.1}},
        [99]={x=0,y=0,proj={mWhoShot=1},strike={name="plasma_strafe",value_float=2.0,value_string="0"}},
    }
    local hits,fxCfg={},{}
    local env
    env={
        GetUpdatedEntityID=function() return 99 end,
        EntityGetFirstComponentIncludingDisabled=function(id,kind,tag)
            if id==800 and tag=="nh_strike_fx" then return fxCfg end
            local e=entities[id]; if not e then return nil end
            if kind=="ProjectileComponent" then return e.proj end
            if kind=="VariableStorageComponent" and tag=="nh_strike_mastery" then return e.strike end
            if kind=="DamageModelComponent" then return {hp=e.hp,mult=e.mult} end
            if kind=="GenomeDataComponent" then return {herd_id=e.herd} end
        end,
        EntityGetFirstComponent=function(id,kind)
            local e=entities[id]; if not e then return nil end
            if kind=="DamageModelComponent" then return {hp=e.hp,mult=e.mult} end
            if kind=="HitboxComponent" then return {aabb_min_x=0,aabb_max_x=0,aabb_min_y=0,aabb_max_y=0} end
        end,
        ComponentGetValue2=function(c,k) return c[k] end,
        ComponentSetValue2=function(c,k,v) c[k]=v end,
        ComponentObjectGetValue2=function(c,obj,k) if obj=="damage_multipliers" then return c.mult[k] end end,
        ComponentObjectSetValue2=function(c,obj,k,v) if obj=="damage_multipliers" then c.mult[k]=v end end,
        EntityGetTransform=function(id) local e=entities[id]; return e.x,e.y end,
        EntityGetFirstHitboxCenter=function(id) local e=entities[id]; return e.x,e.y end,
        EntityGetRootEntity=function(id) return id end,
        EntityGetIsAlive=function(id) return entities[id]~=nil end,
        EntityHasTag=function(id,tag) return entities[id] and entities[id].tags and entities[id].tags[tag] or false end,
        EntityGetInRadiusWithTag=function(x,y,r,tag)
            local out={}
            for id,e in pairs(entities) do
                if e.tags and e.tags[tag] and (e.x-x)^2+(e.y-y)^2<=r*r then out[#out+1]=id end
            end
            return out
        end,
        GameGetGameEffectCount=function() return 0 end,
        GameGetGameEffect=function() return 0 end,
        GetGameEffectLoadTo=function() return {frames=0} end,
        EntityGetHerdRelationSafe=function(a,b) return entities[a].herd==entities[b].herd and 100 or 0 end,
        DoesWorldExistAt=function() return true end,
        RaytraceSurfaces=function() return false end,
        ModIsEnabled=function() return false end,
        EntityLoad=function() return 800 end,
        GamePlaySound=function() end,
        GameCreateCosmeticParticle=function() end,
        EntityInflictDamage=function(target,amount,dmgType)
            hits[target]=hits[target] or {}
            hits[target][dmgType]=(hits[target][dmgType] or 0)+amount
        end,
        dofile_once=function(path) local f=assert(loadfile(path)); setfenv(f,setmetatable(env,{__index=_G})); return f() end,
    }
    setfenv(impact,setmetatable(env,{__index=_G}))
    impact()
    assert(fxCfg.name=="fission" and fxCfg.value_float==26)
    -- Base load 45 * 2.0 = 90 pts stripped -> projectile 0.1 -> 1.0 (90 pts consumed cleanly!)
    assert(math.abs(entities[2].mult.projectile-1.0)<0.001,"90 pts stripped from projectile resistance")
    assert(hits[2].DAMAGE_EXPLOSION==24 and hits[2].DAMAGE_SLICE>0 and hits[2].DAMAGE_DRILL>0 and hits[2].DAMAGE_CURSE>0)
    assert(not hits[1] and entities[1].mult.projectile==0.3,"Lv30 caller takes 0 blast, 0 shrapnel, 0 fission")
end

print("Fission overhaul: 3-rocket auto-fire launcher, fission missile run, resistance stripping, shrapnel and teal FX passed.")
