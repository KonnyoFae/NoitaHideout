local F={order={},items={},rigs={},packs={}}
F.mods=dofile("mods/noita_hideout/files/ammo_mods.lua")
F.modes=dofile("mods/noita_hideout/files/firearm_modes.lua")
local catalog=F.modes.catalog
F.weaponOrder=catalog.order
for _,kind in ipairs(F.weaponOrder) do
    F.order[#F.order+1]=kind
    F.items[kind]=catalog.items[kind]
end

function F.modeList(kind)
    local weapon=catalog.items[kind]
    return weapon and weapon.modes
end
function F.chargeTier(mode,elapsed)
    return math.min(#mode.costs-1,math.floor(elapsed/(mode.chargeFrames or 30)))
end
-- Older HUD and weapon scripts read these names.
F.staffModes=F.modeList("battle_staff")
F.bowModes=F.modeList("hunting_bow")

local function ammoTier(rigId,packId,zh,en,capacity,refill,rigScrap,packScrap,gold,rigRes,packRes,quickSlots)
    local art="mods/noita_hideout/files/items/"
    local rig={zh=zh.."弹挂",en=en.." ammo rig",icon=art..rigId..".png",capacity=capacity,quickSlots=quickSlots,scrap=rigScrap,resources=rigRes,
        noteZh=("携带 %d 点备弹，并扩展 %d 格弹挂快捷栏（按住轮盘键快速取用）。可通过敌人战利品包、弹药盒或藏身处整备补弹。"):format(capacity,quickSlots or 4),
        noteEn=("Stores %d ammo points and expands Rig Quick-Slots to %d (accessible via the Quick Wheel). Refill via enemy packs, ammo boxes, or Hideout restock."):format(capacity,quickSlots or 4)}
    local pack={zh=zh.."弹药盒",en=en.." ammo box",icon=art..packId..".png",refill=refill,scrap=packScrap,resources=packRes,gold=gold,uses=8,castFrames=120,
        noteZh=("右击使用 2 秒，向已装备的弹挂补入最多 %d 点备弹。每盒 8 次。"):format(refill),
        noteEn=("Use for 2 seconds to supply up to %d points to the equipped rig. Eight uses."):format(refill)}
    F.rigs[rigId],F.packs[packId]=rig,pack
    F.items[rigId],F.items[packId]=rig,pack
    table.insert(F.order,rigId)
    table.insert(F.order,packId)
end
ammoTier("ammo_rig","ammo_pack","基础","Basic",240,120,3,1,10,
    {mat_resin=18,mat_metal=18,arcane_scrap=1},{mat_metal=10,mat_bioactive=6},4)
ammoTier("improved_ammo_rig","improved_ammo_pack","进阶","Improved",480,240,6,2,20,
    {mat_resin=30,mat_metal=30,mat_metametal=2,arcane_scrap=2},{mat_metal=18,mat_bioactive=12,arcane_scrap=1},6)
ammoTier("advanced_ammo_rig","advanced_ammo_pack","高级","Advanced",720,360,9,3,30,
    {mat_resin=45,mat_metal=45,mat_metametal=5,arcane_scrap=3},{mat_metal=25,mat_bioactive=16,mat_metametal=1,arcane_scrap=1},8)

-- Carried entities from earlier saves can retain the original placeholder paths.
F.legacyIcons={ammo_rig="data/items_gfx/material_backbag.png",ammo_pack="data/items_gfx/pouch.png"}

function F.recipe(kind)
    local d=F.items[kind]
    local item={kind=kind,icon=d.icon,name="$nh_hideout_"..kind}
    if d.magazine then item.rounds,item.mode=d.magazine,1
    elseif d.capacity then item.reserve,item.pointsVersion=0,1
    else item.remaining,item.count=d.uses,4 end
    local res={}
    for k,v in pairs(d.resources or {arcane_scrap=d.scrap}) do res[k]=v end
    return {id=kind,zh=d.zh,en=d.en,category=d.magazine and "weapons" or "equipment",
        inputs={},resources=res,goldCost=d.gold,
        durationFrames=60*(d.uses and 4 or d.scrap),item=item,count=item.count,noteZh=d.noteZh,noteEn=d.noteEn}
end
function F.migratePoints(node)
    if type(node)~="table" then return end
    if F.rigs[node.kind] and node.pointsVersion==nil and type(node.reserve)=="number" then
        node.reserve,node.pointsVersion=node.reserve*10,1
    else
        for _,v in pairs(node) do if type(v)=="table" then F.migratePoints(v) end end
    end
end

function F.reserve(c)
    local n=ComponentGetValue2(c,"value_int")
    if ComponentGetValue2(c,"name")=="reserve_rounds" then
        n=n*10
        ComponentSetValue2(c,"value_int",n)
        ComponentSetValue2(c,"name","reserve_points")
    end
    return n
end

function F.migrateMagazines(node)
    if type(node)~="table" then return end
    local d=catalog.items[node.kind]
    if d and d.legacyMagazineScale and node.mode==nil and type(node.rounds)=="number" then
        node.rounds,node.mode,node.loaded=node.rounds*d.legacyMagazineScale,1,nil
    else
        for _,child in pairs(node) do if type(child)=="table" then F.migrateMagazines(child) end end
    end
end

function F.prepareMagazine(entity,mag)
    local mode=ComponentGetValue2(mag,"value_float") or 0
    if mode>=1 then return mode end
    local def=F.items[ComponentGetValue2(mag,"name")]
    local points=math.min(def.magazine,ComponentGetValue2(mag,"value_int")*(def.legacyMagazineScale or 1))
    ComponentSetValue2(mag,"value_float",1)
    ComponentSetValue2(mag,"value_int",points)
    local ability=EntityGetFirstComponentIncludingDisabled(entity,"AbilityComponent")
    if ability then
        ComponentSetValue2(ability,"mana_max",def.magazine)
        ComponentSetValue2(ability,"mana",points)
    end
    return 1
end

function F.profileComponent(entity)
    return EntityGetFirstComponentIncludingDisabled(entity,"VariableStorageComponent","nh_gun_profile") or
        EntityAddComponent2(entity,"VariableStorageComponent",{_tags="nh_gun_profile",name="",value_string=""})
end

function F.stored(s,ref)
    if not ref then return end
    if ref.container=="gear" then
        local field=NHShields and NHShields.fields[ref.slot]
        local row=field and s[field]
        if row and row.id==ref.id and F.modes.guns[row.item.kind] then return row.item end
        return
    end
    if ref.container~="safe" and ref.container~="backpack" and ref.container~="warehouse" then return end
    local i=NHStore.slotIndex(s,ref.container,ref.slot,"wand")
    local row=i and s[ref.container][i]
    if row and row.id==ref.id and F.modes.guns[row.item.kind] then return row.item end
end

function F.socket(s,ref,request)
    local gun=F.stored(s,ref)
    local container=request.container
    if not gun or request.gunId~=ref.id or (container~="warehouse" and container~="safe" and container~="backpack") then return false,"Inventory slot changed." end
    local a,b=F.mods.parse(gun.configured)
    local cells={a,b}
    local cell=request.targetCell or request.sourceCell
    if cell~=1 and cell~=2 then return false,"Inventory slot changed." end
    if request.targetCell then
        local i=NHStore.slotIndex(s,container,request.from,"spell")
        local row=i and s[container][i]
        local d=row and row.item.card and F.mods.byAction[row.item.card.id]
        if not d or row.id~=request.entity or d.slot~=cell or cells[cell] then return false,"Inventory slot changed." end
        local count=row.item.card.stack or 1
        if count==1 then table.remove(s[container],i) else row.item.card.stack=count-1 end
        cells[cell]=d
    else
        local d=cells[cell]
        if not d or d.id~=request.entity or not request.safeSlot or not NHStore.freeSlot(s,container,request.safeSlot,"spell") then return false,"Inventory slot changed." end
        table.insert(s[container],{id=s.nextItemId,slot=request.safeSlot,item=F.mods.card(d)})
        s.nextItemId=s.nextItemId+1
        cells[cell]=nil
    end
    gun.configured=F.mods.profile(cells[1] and cells[1].id,cells[2] and cells[2].id)
    return true
end

function F.valid(item)
    local d=F.items[item.kind]
    if not d then return false end
    if d.magazine and (not F.mods.valid(item.configured) or not F.modeList(item.kind)[item.mode or 1]) then return false end
    if d.uses then return NHMedkits.charges(item)~=nil end
    if d.capacity and (item.goldSeen~=nil or item.goldKey~=nil) then
        if type(item.goldKey)~="string" or type(item.goldSeen)~="number"
            or item.goldSeen<0 or item.goldSeen~=math.floor(item.goldSeen) then return false end
    end
    local n=item[d.magazine and "rounds" or "reserve"]
    return type(n)=="number" and n==math.floor(n) and n>=0 and n<=(d.magazine or d.capacity)
        and (item.count==nil or item.count==1)
end
function F.lane(kind)
    if kind=="spell" then return "spell" end
    if kind=="wand" or (F.items[kind] and F.items[kind].magazine) or (NHKatanas and NHKatanas.types[kind]) then return "wand" end
    return "tool"
end
function F.nativeLane(kind,entity)
    if kind=="battle_staff" then
        local ability=EntityGetFirstComponentIncludingDisabled(entity,"AbilityComponent")
        if ability and not ComponentGetValue2(ability,"use_gun_script") then return "tool" end
    end
    return F.lane(kind)
end

local mounts={
    battle_staff={art="mods/noita_hideout/files/items/staff_angles.xml",x=0,y=0,tipX=8,tipY=0},
    scatter_revolver={art=F.items.scatter_revolver.icon,x=4,y=8,tipX=6,tipY=-2},
    marksman_rifle={art="mods/noita_hideout/files/items/rifle.png",x=11,y=10,tipX=17,tipY=-3},
}
function F.repairGunSprite(entity,kind)
    local mount=mounts[kind]
    if not mount or EntityGetFirstComponentIncludingDisabled(entity,"LuaComponent","nh_equipment_mirror") then return end
    local script="mods/noita_hideout/files/equipment_sprite_mirror.lua"
    local old=EntityGetFirstComponentIncludingDisabled(entity,"LuaComponent","nh_revolver_mirror")
    if old then
        ComponentSetValue2(old,"script_source_file",script)
        ComponentAddTag(old,"nh_equipment_mirror")
        return
    end
    local sprite=EntityGetFirstComponentIncludingDisabled(entity,"SpriteComponent","enabled_in_hand")
    if not sprite then return end
    local art=mount.art
    local current=ComponentGetValue2(sprite,"image_file")
    if kind~="battle_staff" and current~=art and current~=F.items[kind].icon and not (kind=="scatter_revolver" and current=="mods/noita_hideout/files/items/scatter_revolver_world.png") then return end
    local ability=EntityGetFirstComponentIncludingDisabled(entity,"AbilityComponent")
    if ability then ComponentSetValue2(ability,"sprite_file",art) end
    ComponentSetValue2(sprite,"image_file",art)
    if kind=="battle_staff" then
        -- An older save can contain the original staff hidden by a pose child.
        ComponentSetValue2(sprite,"visible",true)
        ComponentSetValue2(sprite,"rect_animation","default")
        ComponentSetValue2(sprite,"next_rect_animation","default")
    end
    ComponentSetValue2(sprite,"has_special_scale",true)
    ComponentSetValue2(sprite,"special_scale_x",0.5)
    ComponentSetValue2(sprite,"special_scale_y",0.5)
    ComponentSetValue2(sprite,"offset_x",mount.x)
    ComponentSetValue2(sprite,"offset_y",mount.y)
    local muzzle=EntityGetFirstComponentIncludingDisabled(entity,"HotspotComponent","shoot_pos")
    if muzzle then ComponentSetValue2(muzzle,"offset",mount.tipX,mount.tipY) end
    EntityRefreshSprite(entity,sprite)
    EntityAddComponent2(entity,"LuaComponent",{_tags="enabled_in_hand,enabled_in_world,nh_equipment_mirror",
        script_source_file=script,execute_every_n_frame=1})
end

function F.repairStaff(entity,player)
    local ability=EntityGetFirstComponentIncludingDisabled(entity,"AbilityComponent")
    local item=EntityGetFirstComponentIncludingDisabled(entity,"ItemComponent")
    if not ability or not item then return end
    if not EntityGetFirstComponentIncludingDisabled(entity,"LuaComponent","nh_equipment_mirror") then
        F.repairGunSprite(entity,"battle_staff")
        ComponentSetValue2(item,"ui_sprite",F.items.battle_staff.icon)
    end
    if ComponentGetValue2(ability,"use_gun_script") then return end
    local parent=EntityGetParent(entity)
    if parent and parent~=0 and (EntityGetName(parent)~="inventory_quick" or EntityGetParent(parent)~=player) then return end
    if ComponentGetValue2(item,"is_frozen") then ComponentSetValue2(item,"is_frozen",false) end
    if parent and parent~=0 then
        local occupied={}
        for _,other in ipairs(EntityGetAllChildren(parent) or {}) do
            if other~=entity and F.nativeLane(NHTransfers.item_kind(other),other)=="wand" then
                local otherItem=EntityGetFirstComponentIncludingDisabled(other,"ItemComponent")
                if otherItem then local col=ComponentGetValue2(otherItem,"inventory_slot"); occupied[col]=true end
            end
        end
        local col=ComponentGetValue2(item,"inventory_slot")
        if col<0 or col>3 or occupied[col] then
            col=0
            while occupied[col] do col=col+1 end
            if col>3 then return end
        end
        ComponentSetValue2(item,"inventory_slot",col,0)
    end
    if not EntityGetFirstComponentIncludingDisabled(entity,"HotspotComponent","shoot_pos") then
        local muzzle=EntityAddComponent2(entity,"HotspotComponent",{_tags="shoot_pos"})
        if muzzle then ComponentSetValue2(muzzle,"offset",8,0) end
    end
    ComponentSetValue2(ability,"use_gun_script",true)
    local inventory=parent and parent~=0 and EntityGetFirstComponentIncludingDisabled(player,"Inventory2Component")
    if inventory then ComponentSetValue2(inventory,"mForceRefresh",true) end
end

local lockAction=dofile("mods/noita_hideout/files/weapons/builtin_action.lua")
function F.ensureBuiltInAction(entity,kind)
    local d=F.items[kind]
    return d and d.action and lockAction(entity,d.action) or false
end

function F.registerItems()
    for _,id in ipairs(F.order) do
        if not F.packs[id] then
            local kind=id
            local d=F.items[kind]
            local tag=d.magazine and "nh_magazine" or "nh_reserve"
            NHProducts.icons[kind]=d.icon
            NHTransfers.registerItem(kind,function(entity) return EntityHasTag(entity,"noita_hideout_"..kind) end,{
                warehouseCategory=d.magazine and "wand" or "equipment",
                capture=function(entity)
                    local c=EntityGetFirstComponentIncludingDisabled(entity,"VariableStorageComponent",tag)
                    if not c then return nil,"Equipment unavailable." end
                    local item={kind=kind,name="$nh_hideout_"..kind,icon=d.icon}
                    item[d.magazine and "rounds" or "reserve"]=ComponentGetValue2(c,"value_int")
                    if d.capacity then item.reserve,item.pointsVersion=F.reserve(c),1
                    else
                        local profile=F.profileComponent(entity)
                        item.configured=ComponentGetValue2(profile,"name")
                        item.mode=F.prepareMagazine(entity,c)
                        item.rounds=ComponentGetValue2(c,"value_int")
                    end
                    if not F.valid(item) then return nil,"Invalid ammunition count." end
                    return item
                end,
                restore=function(item,x,y)
                    if not F.valid(item) then return nil,"Invalid ammunition count." end
                    local entity=EntityLoad("mods/noita_hideout/files/items/"..kind..".xml",x,y)
                    if not entity or entity==0 then return nil,"Equipment unavailable." end
                    local c=EntityGetFirstComponentIncludingDisabled(entity,"VariableStorageComponent",tag)
                    if not c then EntityKill(entity); return nil,"Equipment unavailable." end
                    ComponentSetValue2(c,"value_int",item[d.magazine and "rounds" or "reserve"])
                    if d.capacity then ComponentSetValue2(c,"name","reserve_points") end
                    if d.magazine then
                        local profile=F.profileComponent(entity)
                        ComponentSetValue2(profile,"name",item.configured or "")
                        ComponentSetValue2(c,"value_float",item.mode or 1)
                        local ability=EntityGetFirstComponentIncludingDisabled(entity,"AbilityComponent")
                        if not ability or not F.ensureBuiltInAction(entity,kind) then
                            EntityKill(entity)
                            return nil,"Equipment unavailable."
                        end
                        ComponentSetValue2(ability,"mana",item.rounds)
                    end
                    return entity
                end,
            })
        end
    end
end
return F
