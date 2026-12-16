-- Two revisioned snapshots in Noita's normal mod settings. A complete
-- readback checks the settings API; it does not force the engine to flush.
NHStore = {}
local ew=NHEW or dofile("mods/noita_hideout/files/ew.lua")
local depositHistory=dofile("mods/noita_hideout/files/ew_deposit_history.lua")
NHStormProducts=dofile("mods/noita_hideout/files/storm_products.lua")
NHStore.supplyTrade=dofile("mods/noita_hideout/files/supply_trade.lua")
NHStore.alchemyResources=dofile("mods/noita_hideout/files/alchemy_resources.lua")
NHMaterials=dofile("mods/noita_hideout/files/materials_catalog.lua")
NHWandSalvage=dofile("mods/noita_hideout/files/wand_salvage.lua")
NHIndustrialGoods=dofile("mods/noita_hideout/files/industrial_goods.lua")
NHVitalPickups=dofile("mods/noita_hideout/files/vital_pickups.lua")
NHLootContainers=dofile("mods/noita_hideout/files/loot_containers.lua")
NHFirearms=dofile("mods/noita_hideout/files/firearms.lua")
NHKatanas=dofile("mods/noita_hideout/files/katanas.lua")
NHBackpacks=dofile("mods/noita_hideout/files/backpacks.lua")
NHRigPockets=dofile("mods/noita_hideout/files/rig_pockets.lua")
NHGuns=dofile("mods/noita_hideout/files/guns.lua")
NHPrimaryWeapons=dofile("mods/noita_hideout/files/primary_weapons.lua")
NHMechCatalog=dofile("mods/noita_hideout/files/mech_catalog.lua")
NHMechState=dofile("mods/noita_hideout/files/mech_state.lua")
NHTacticalWeapons=dofile("mods/noita_hideout/files/tactical_weapons.lua")
NHDeathDrop=dofile("mods/noita_hideout/files/death_drop.lua")
NHShields=dofile("mods/noita_hideout/files/shields.lua")
NHTurrets=dofile("mods/noita_hideout/files/turrets.lua")
NHLootBags=dofile("mods/noita_hideout/files/loot_bags.lua")
NHFoods=dofile("mods/noita_hideout/files/cooking.lua")
NHEquipment=dofile("mods/noita_hideout/files/equipment.lua")
dofile("mods/noita_hideout/files/companions.lua")
dofile("mods/noita_hideout/files/affinity.lua")
NHStore.mastery=dofile("mods/noita_hideout/files/weapon_mastery.lua")
dofile("mods/noita_hideout/files/card_wallets.lua")
dofile("mods/noita_hideout/files/relics.lua")
NHTablets=dofile("mods/noita_hideout/files/tablets.lua")
NHNativeValuables=dofile("mods/noita_hideout/files/native_valuables.lua")
NHRedRelics=dofile("mods/noita_hideout/files/red_relics.lua")
NHInjectors=dofile("mods/noita_hideout/files/injectors.lua")
NHMedkits=dofile("mods/noita_hideout/files/medkits.lua")
NHSurgeryKits=dofile("mods/noita_hideout/files/surgery_kits.lua")
NHThrowables=dofile("mods/noita_hideout/files/throwables.lua")
NHDragonLoot=dofile("mods/noita_hideout/files/dragon_loot.lua")
NHGelPool=dofile("mods/noita_hideout/files/gel_pool.lua")
dofile("mods/noita_hideout/files/farming.lua")
dofile("mods/noita_hideout/files/essences.lua")
dofile("mods/noita_hideout/files/pouches.lua")
local progression=dofile("mods/noita_hideout/files/progression.lua")
local max_bytes = 1024 * 1024
local max_depth = 40
local max_safe_integer = 9007199254740991
local profile_counter = "noita_hideout.profile_count"
local profile_flag = "noita_hideout_profile_"
local cached_profile
local spellRecipes={}

NHStore.doseDurability = NHInjectors.uses
NHStore.checkpointFrames = 60 * 60
NHStore.maxGold = max_safe_integer
NHStore.maxMaterialAmount = max_safe_integer
NHStore.maxResourceAmount = max_safe_integer
NHStore.containerSalvageStep = 10
NHStore.containerSalvageYield = 2

function NHStore.productionFrames(recipe)
    -- Pre-timer saves used the original two-minute batch when converting progress to frames.
    local frames=(recipe and recipe.durationFrames) or 2 * 60 * 60
    return math.min(frames, 3 * 60 * 60)
end

local function fresh(profile)
    local s={
        durabilityPctV1=true,threeTierBackpacks=true,pheromoneMagazines=20,supportAmmoExpanded=true,railgunAmmoExpanded=true,ammoPoints=true,multimodeMagazines=true,durableChargers=true, fiveDoseUses=true, medicalStacks=true, foodPortions=true, version = 1, profile = profile, revision = 0,
        runSerial = 0, closedThrough = 0, checkpoints = {},
        nextItemId = 1, materials = {}, fieldMaterials = {}, docks = {}, warehouse = {}, safe = {}, backpack = {}, rig = {}, lostCrates = {}, safeCapacity = 2, sharedSlots = true, collectionSlots=true,
        pouches = {},
        order = false, finished = 0, levels = {}, storageBase = {}, resources = {}, farm={time=0,plots={},passive=true}, bankGold = 0, bankWalletNet = 0,
        mech = NHMechState.empty(),
    }
    s.starterPouchId=NHPouches.create(s,"safe",2,2)
    return s
end

local function whole(n)
    return type(n) == "number" and n >= 0 and n <= max_safe_integer and n == math.floor(n)
end

function NHStore.validBandageCount(n)
    -- The physical item stores the rolls in ItemComponent.uses_remaining (int32).
    return whole(n) and n>=1 and n<=2147483647
end

-- Mutate the same detached profile draft as the transfer or shop purchase.
function NHStore.creditGold(s,amount)
    if not whole(amount) or amount==0 then return false,"Invalid gold amount." end
    if amount>NHStore.maxGold-s.bankGold then return false,"Piggy bank is full." end
    s.bankGold=s.bankGold+amount
    return true
end

function NHStore.spendGold(s,amount)
    if not whole(amount) or amount==0 then return false,"Invalid gold amount." end
    if amount>s.bankGold then return false,"Not enough stored gold." end
    s.bankGold=s.bankGold-amount
    return true
end

function NHStore.safeCapacity(s)
    return s.safeCapacity or 1
end

-- Call on the same draft as the upgrade payment, then commit both together.
function NHStore.expandSafe(s, capacity)
    if not whole(capacity) or capacity < NHStore.safeCapacity(s) then
        return false, "Invalid secure inventory upgrade."
    end
    s.safeCapacity = capacity
    return true
end

function NHStore.safeIndex(s, slot)
    for index, row in ipairs(s.safe) do
        if (row.slot or 1) == slot then return index end
    end
end

function NHStore.freeSafeSlot(s, preferred)
    local capacity = NHStore.safeCapacity(s)
    if preferred and (not whole(preferred) or preferred<1 or preferred>capacity) then return nil end
    for i=preferred or 1,preferred or capacity do
        if not NHStore.safeIndex(s,i) and not NHPouches.at(s,"safe",i) then return i end
    end
end

function NHStore.backpackCapacity(s)
    return NHBackpacks.capacity(s)
end

function NHStore.backpackIndex(s, slot)
    for index, row in ipairs(s.backpack or {}) do
        if (row.slot or 1) == slot then return index end
    end
end

function NHStore.freeBackpackSlot(s, preferred, kind)
    if kind and NHBackpacks.types[kind] then return nil end
    local capacity = NHStore.backpackCapacity(s)
    if capacity <= 0 then return nil end
    if preferred and (not whole(preferred) or preferred<1 or preferred>capacity) then return nil end
    for i=preferred or 1,preferred or capacity do
        if not NHStore.backpackIndex(s,i) and not NHPouches.at(s,"backpack",i) then return i end
    end
end

function NHStore.rigCapacity(s)
    return NHRigPockets.capacity(s)
end

function NHStore.rigIndex(s, slot)
    for index, row in ipairs(s.rig or {}) do
        if (row.slot or 1) == slot then return index end
    end
end

function NHStore.freeRigSlot(s, preferred, kind)
    if kind and not NHRigPockets.accepts(kind) then return nil end
    local capacity = NHStore.rigCapacity(s)
    if capacity <= 0 then return nil end
    if preferred and (not whole(preferred) or preferred<1 or preferred>capacity) then return nil end
    for i=preferred or 1,preferred or capacity do
        if not NHStore.rigIndex(s,i) then return i end
    end
end

-- Each item kind resolves to one warehouse grid for both live items and saved rows.
NHStore.itemCategories={wand="wand",spell="spell",potion="containers",pouch="equipment",summon_card="collection"}
NHStore.itemCategories.relic_chain="equipment"
NHStore.itemCategories.relic="equipment"
NHStore.itemCategories.tablet="equipment"
NHStore.itemCategories.native_valuable="equipment"
for kind in pairs(NHRedRelics.types) do NHStore.itemCategories[kind]="collection" end
for _,kind in ipairs(NHVitalPickups.order) do NHStore.itemCategories[kind]="collection" end
for _,kind in ipairs(NHIndustrialGoods.order) do NHStore.itemCategories[kind]="industrial" end
NHStore.itemCategories.card_wallet="equipment"
for kind in pairs(NHEquipment.links) do NHStore.itemCategories[kind]="equipment" end
for _,kind in ipairs(NHShields.order) do NHStore.itemCategories[kind]="equipment" end
for _,kind in ipairs(NHShields.chargerOrder) do NHStore.itemCategories[kind]="equipment" end
for _,kind in ipairs(NHBackpacks.order) do NHStore.itemCategories[kind]="equipment" end
for _,kind in ipairs(NHFirearms.order) do
    NHStore.itemCategories[kind]=NHFirearms.items[kind].magazine and "wand" or "equipment"
end
for _,kind in ipairs(NHKatanas.order) do NHStore.itemCategories[kind]=NHKatanas.types[kind].warehouseCategory or "wand" end
for _,kind in ipairs(NHPrimaryWeapons.order) do NHStore.itemCategories[kind]="wand" end
function NHStore.category(kind)
    return NHStore.itemCategories[kind] or "supplies"
end

local function warehouse_grids()
    return {wand={},spell={},containers={},supplies={},equipment={},collection={},industrial={}}
end

function NHStore.organizeWarehouse(s,request)
    local category=request.category
    if not warehouse_grids()[category] then return false,"Invalid warehouse category." end
    local output=s.order and s.order.output
    local reserved=output and output.item and NHStore.category(output.item.kind)==category and output.slot
    local entries={}
    local function collect(row,kind,variant,tier,slot)
        if slot~=reserved then
            entries[#entries+1]={row=row,kind=kind,variant=variant or "",tier=tier or 1,slot=slot}
        end
    end
    for i,row in ipairs(s.warehouse) do
        local item=row.item
        if NHStore.category(item.kind)==category then
            local variant=item.card and item.card.id or item.variant or item.subtype or item.species or item.relic
                or (item.build and NHPrimaryWeapons.encodeGene(item.build)) or item.name
            collect(row,item.kind,variant,item.tier,row.slot or i)
        end
    end
    if category=="equipment" then
        for _,pouch in pairs(s.pouches) do
            if pouch.location=="warehouse" then collect(pouch,"pouch",nil,pouch.tier,pouch.slot) end
        end
    end
    table.sort(entries,function(a,b)
        if a.kind~=b.kind then return a.kind<b.kind end
        if a.variant~=b.variant then return a.variant<b.variant end
        if a.tier~=b.tier then return a.tier<b.tier end
        return a.slot<b.slot
    end)
    local slot=1
    for _,entry in ipairs(entries) do
        if slot==reserved then slot=slot+1 end
        entry.row.slot=slot
        slot=slot+1
    end
    return true
end

function NHStore.slotIndex(s,container,slot,kind)
    if container=="safe" then return NHStore.safeIndex(s,slot) end
    if container=="backpack" then return NHStore.backpackIndex(s,slot) end
    if container=="rig" then return NHStore.rigIndex(s,slot) end
    if container=="docks" then
        for i,row in ipairs(s.docks or {}) do if row.slot==slot then return i end end
        return
    end
    local category=NHStore.category(kind)
    for index,row in ipairs(s.warehouse) do
        if NHStore.category(row.item.kind)==category and (row.slot or index)==slot then return index end
    end
end

function NHStore.freeSlot(s,container,preferred,kind)
    if container=="safe" then return NHStore.freeSafeSlot(s,preferred) end
    if container=="backpack" then return NHStore.freeBackpackSlot(s,preferred,kind) end
    if container=="rig" then return NHStore.freeRigSlot(s,preferred,kind) end
    if container=="docks" then
        if kind=="potion" and (preferred==1 or preferred==2) and not NHStore.slotIndex(s,"docks",preferred) then return preferred end
        return
    end
    local occupied={}
    local category=NHStore.category(kind)
    if category=="equipment" then
        for _,pouch in pairs(s.pouches) do
            if pouch.location=="warehouse" then occupied[pouch.slot]=true end
        end
    end
    for i,row in ipairs(s.warehouse) do
        if NHStore.category(row.item.kind)==category then occupied[row.slot or i]=true end
    end
    local output=s.order and s.order.output
    if output and output.item and NHStore.category(output.item.kind)==category then occupied[output.slot]=true end
    local capacity=NHStore.warehouseCapacity(s,category)
    if preferred then
        if whole(preferred) and preferred>=1 and preferred<=capacity and not occupied[preferred] then return preferred end
        return nil
    end
    local slot=1
    while occupied[slot] do slot=slot+1 end
    if slot<=capacity then return slot end
end

-- Persistent flags belong to the game's save slot. Mod settings can be shared.
-- Bind a separate settings namespace to each save at its first visit.
local function active_profile()
    if cached_profile and HasFlagPersistent(profile_flag .. cached_profile) then return cached_profile end
    local count = ModSettingGet(profile_counter)
    if count == nil then count = 0 end
    assert(whole(count) and count <= 10000, "Invalid hideout profile directory")
    for id = 1, count do
        if HasFlagPersistent(profile_flag .. id) then
            cached_profile = id
            return id
        end
    end
    -- Do not silently allocate a blank warehouse when shared settings were restored
    -- from an older backup but this save still remembers an existing profile.
    assert(not HasFlagPersistent(profile_flag .. "bound"), "Save profile directory missing. Restore matching settings.")
    local id = count + 1
    assert(id <= 10000, "Hideout profile directory full")
    ModSettingSet(profile_counter, id)
    assert(ModSettingGet(profile_counter) == id, "Cannot reserve a hideout profile")
    AddFlagPersistent(profile_flag .. id)
    assert(HasFlagPersistent(profile_flag .. id), "Cannot bind this Noita save")
    AddFlagPersistent(profile_flag .. "bound")
    assert(HasFlagPersistent(profile_flag .. "bound"), "Cannot verify this Noita save")
    cached_profile = id
    return id
end

local function validateDeposit(p,activeWorld)
    local err="Invalid pending multiplayer deposit"
    assert(type(p)=="table" and type(p.world)=="string" and #p.world<=170 and p.world:match("^[%w_-]+$")
        and (not activeWorld or p.world==activeWorld) and type(p.issuer)=="string" and #p.issuer<=40 and p.issuer:match("^%w+$")
        and type(p.tx)=="string" and #p.tx<=15 and p.tx:match("^[1-9]%d*$") and (p.reserved==nil or p.reserved==true),err)
    assert((p.phase=="prepare" or p.phase=="cancel" or p.phase=="verify" or p.phase=="return")
        and (p.phase~="return" or p.outcome=="cancelled" or p.outcome=="denied"),err)
    if p.intent~=nil or p.phase=="prepare" then
        assert(whole(p.run) and type(p.hadItem)=="boolean" and type(p.original)=="boolean"
            and (p.source==nil or type(p.source)=="string") and type(p.intent)=="table"
            and type(p.intent.route)=="string" and type(p.intent.dest)=="string" and type(p.record)=="table",err)
    else
        assert(p.run==nil and p.record==nil and p.slot==nil and p.source==nil and p.original==nil and p.hadItem==nil
            and (p.reason==nil or (type(p.reason)=="string" and #p.reason<=96)),err)
        if p.phase=="return" then assert(p.keys==nil,err);return end
    end
    if p.slot~=nil then
        local slot=p.slot
        assert(type(slot)=="table" and (slot.bag=="attached" or ((slot.bag=="inventory_quick" or slot.bag=="inventory_full")
            and type(slot.x)=="number" and whole(math.abs(slot.x)) and type(slot.y)=="number" and whole(math.abs(slot.y)))),err)
    end
    assert(type(p.keys)=="table" and type(p.keys[1])=="string",err)
    for index,key in pairs(p.keys) do
        assert((index==1 or index==2) and type(key)=="string" and #key<=156 and (index==1 or key>p.keys[1]),err)
        local gid=key:match("^g/(%d+)$")
        assert((gid and #gid<=20) or key:match("^t/ew/%w+/r/%d+/%d+/%d+/%d+/%d+/%d+$"),err)
    end
end

function NHStore.reinforcementOrder(order,activeWorld)
    if type(order)~="string" or #order>370 then return end
    local world,caller,tx,target,ep,x,y=order:match("^([%w_-]+)|(%w+)|([1-9]%d*)|(%w+)|([1-9]%d*)|(-?%d+)|(-?%d+)$")
    if world and world==activeWorld and #world<=170 and #caller<=40 and #target<=40 and caller~=target
        and #tx<=15 and #ep<=15 and math.abs(tonumber(x))<1073741824 and math.abs(tonumber(y))<1073741824 then
        return caller,tx,target
    end
end

local function validate(s)
    assert(type(s) == "table" and s.version == 1, "Unknown profile version")
    for _, k in ipairs({"profile","revision","runSerial","closedThrough","nextItemId","finished"}) do
        assert(whole(s[k]), "Invalid profile field: " .. k)
    end
    assert(s.profile >= 1 and s.closedThrough <= s.runSerial
        and s.nextItemId >= 1, "Invalid profile counters")
    assert(whole(s.pendingChargerUses or 0),"Invalid legacy charger balance")
    if s.katanaRewardToken~=nil or s.katanaRewardSeen~=nil then
        assert(type(s.katanaRewardToken)=="string" and #s.katanaRewardToken>0 and #s.katanaRewardToken<=160
            and whole(s.katanaRewardSeen) and s.katanaRewardSeen<=2147483647,"Invalid katana reward receipt")
    end
    if s.ewDepositPending~=nil then validateDeposit(s.ewDepositPending,s.ewActive) end
    if s.ewDepositReceipt~=nil then
        local world,owner,seq=tostring(s.ewDepositReceipt):match("^([%w_-]+)|(%w+)|([1-9]%d*)$")
        assert(world and #world<=170 and #owner<=40 and #seq<=15 and (not s.ewActive or world==s.ewActive),
            "Invalid multiplayer deposit receipt")
    end
    if s.ewReinforcePending then
        assert(type(s.ewReinforcePending)=="table" and next(s.ewReinforcePending),"Invalid pending reinforcement list")
        for teammate,request in pairs(s.ewReinforcePending) do
            local _,_,target=NHStore.reinforcementOrder(request,s.ewActive)
            assert(target==teammate,"Invalid pending reinforcement")
        end
    end
    if s.ewReinforceSponsors then
        assert(type(s.ewReinforceSponsors)=="table","Invalid reinforcement payments")
        for order,payment in pairs(s.ewReinforceSponsors) do
            assert(NHStore.reinforcementOrder(order,s.ewActive) and type(payment)=="string"
                and #payment<=15 and payment:match("^[1-9]%d*$"),"Invalid reinforcement payment")
        end
    end
    assert(whole(s.bankGold),"Invalid piggy bank balance")
    assert(type(s.bankWalletNet)=="number" and whole(math.abs(s.bankWalletNet)),"Invalid wallet transfer total")
    assert(type(s.checkpoints)=="table","Invalid Holy Mountain checkpoints")
    if s.discoveredSpells~=nil then
        assert(type(s.discoveredSpells)=="table","Invalid spell discoveries")
        for id,found in pairs(s.discoveredSpells) do
            assert(type(id)=="string" and id~="" and found==true,"Invalid spell discovery")
        end
    end
    NHCompanions.validate(s,whole)
    NHDragonLoot.validate(s,whole)
    NHGelPool.validate(s,whole)
    assert(s.insuranceActive==nil or type(s.insuranceActive)=="boolean","Invalid insurance state")
    assert(s.insuranceSerial==nil or (whole(s.insuranceSerial) and s.insuranceSerial>0 and s.insuranceSerial<=2147483647),"Invalid insurance policy")
    assert(not s.insuranceActive or s.insuranceSerial,"Missing insurance policy")
    assert(s.companionIncomeSeed==nil or (whole(s.companionIncomeSeed) and s.companionIncomeSeed>0 and s.companionIncomeSeed<2147483647),"Invalid companion income sequence")
    NHAffinity.validate(s,whole)
    NHStore.mastery.validate(s,whole)
    for key,visited in pairs(s.checkpoints) do
        assert(type(key)=="string" and key~="" and visited==true,"Invalid Holy Mountain checkpoint")
    end
    assert(type(s.warehouse) == "table" and type(s.safe) == "table", "Invalid inventory")
    assert(type(s.materials)=="table" and type(s.docks)=="table","Invalid bulk storage")
    progression.validate(s,whole)
    NHFarm.validate(s,whole)
    local function validateConsumable(item)
        if NHPrimaryWeapons.chassis[item.kind] then
            assert(NHPrimaryWeapons.valid(item),"Invalid primary weapon")
        elseif NHKatanas.types[item.kind] then
            assert(NHKatanas.valid(item),"Invalid katana")
        elseif NHFirearms.items[item.kind] then
            assert(NHFirearms.valid(item),"Invalid firearm equipment")
        elseif NHShields.types[item.kind] or NHShields.chargers[item.kind] then
            assert(NHShields.valid(item),"Invalid shield equipment")
        elseif NHFoods.byId[item.kind] then
            assert(NHFoods.bites(item),"Invalid food stack.")
        elseif NHMedkits.capacity(item.kind) then
            assert(NHMedkits.charges(item),"Invalid medkit.")
        elseif NHGuns.types[item.kind] then
            assert(NHGuns.rounds(item),"Invalid ammunition count.")
        elseif NHTurrets.types[item.kind] then
            assert(NHTurrets.validCount(item.count or 1),"Invalid deployment stack.")
        elseif NHStormProducts.types[item.kind] then
            assert(NHStormProducts.count(item.count),"Invalid storm product stack.")
        elseif NHIndustrialGoods.types[item.kind] then
            assert(NHIndustrialGoods.valid(item),"Invalid industrial goods stack.")
        elseif NHVitalPickups.types[item.kind] then
            assert(NHVitalPickups.valid(item),"Invalid vital collectible.")
        elseif NHLootBags.types[item.kind] then
            assert(NHStore.validBandageCount(item.count or 1),"Invalid loot stack.")
        elseif NHThrowables.types[item.kind] then
            assert(NHThrowables.validCount(NHThrowables.count(item)),"Invalid throwable count.")
        elseif item.kind=="relic" or item.kind=="relic_chain" then
            assert(NHRelics.valid(item),"Invalid relic or chain.")
        elseif item.kind=="tablet" then
            assert(NHTablets.valid(item),"Invalid tablet.")
        elseif NHRedRelics.types[item.kind] then
            assert(NHRedRelics.valid(item),"Invalid collectible durability.")
        elseif item.kind=="native_valuable" then
            assert(NHNativeValuables.valid(item),"Invalid native valuable.")
        elseif NHEquipment.links[item.kind] then
            assert(NHShields.valid(item),"Invalid data link.")
        elseif NHBackpacks.types[item.kind] then
            assert(NHBackpacks.valid(item),"Invalid backpack equipment.")
        end
    end
    for _,field in ipairs(NHShields.fields) do
        local row=s[field]
        if row then
            assert(whole(row.id) and row.id>0 and row.id<s.nextItemId and NHShields.field(row.item.kind)==field and NHShields.valid(row.item)
                and (not NHShields.supply(row.item.kind) or row.item.count==1),"Invalid equipped item")
        end
    end
    for _,rows in ipairs({s.safe,s.warehouse}) do
        for _,row in ipairs(rows) do
            if row.item.kind=="card_wallet" then assert(NHCardWallets.valid(row.item),"Invalid card wallet") end
            validateConsumable(row.item)
        end
    end
    if s.transit then
        for ticket,kind in pairs(s.transit.delivered or {}) do
            assert(s.ewActive and type(ticket)=="string" and ticket:match("^ew/%w+/r/%d+/%d+/%d+/%d+/%d+/%d+$")
                and type(kind)=="string" and kind~="card_wallet" and kind~="relic_chain"
                and not s.transit.issued[ticket] and not s.transit.retired[ticket],"Invalid delivered multiplayer item")
        end
        for _,release in pairs(s.transit.issued) do
            if release.row.item.kind=="card_wallet" then assert(NHCardWallets.valid(release.row.item),"Invalid issued card wallet") end
            validateConsumable(release.row.item)
        end
    end
    for name,amount in pairs(s.materials) do
        assert(type(name)=="string" and name~="" and whole(amount) and amount>0,"Invalid material stock")
    end
    local occupied={}
    for _,row in ipairs(s.docks) do
        assert((row.slot==1 or row.slot==2) and row.slot==NHPotion.dockSlot(row.item) and not occupied[row.slot],"Invalid docked container")
        occupied[row.slot]=true
    end
    local capacity, seen = NHStore.safeCapacity(s), {}
    assert(whole(capacity) and capacity>=1, "Invalid secure inventory capacity")
    for _,row in ipairs(s.safe) do
        local slot = row.slot or 1
        if row.item.kind=="summon_card" then assert(NHCompanions.validCard(row.item),"Invalid summon card") end
        assert(row.item.kind~="pouch" and whole(slot) and slot>=1 and slot<=capacity and not seen[slot],"Invalid secure inventory slot")
        seen[slot]=true
    end
    local function validDose(remaining,count,subtype)
        return (subtype==nil or NHInjectors.types[subtype]~=nil)
            and whole(remaining) and remaining>=1 and remaining<=NHStore.doseDurability
            and whole(count) and count>=1 and (remaining==NHStore.doseDurability or count==1)
    end
    NHPouches.validate(s,whole,validDose)
    NHDeathDrop.validate(s,whole,validateConsumable,validDose)
    NHMaterials.validate(s,whole)
    NHLootContainers.validate(s,whole)
    assert(s.containerSalvageProgress==nil or (whole(s.containerSalvageProgress) and s.containerSalvageProgress<NHStore.containerSalvageStep),"Invalid container salvage progress")
    for _,row in ipairs(s.safe) do
        if row.item.kind=="dose" then assert(validDose(row.item.remaining or NHStore.doseDurability,row.item.count or 1,row.item.subtype),"Invalid stored injector") end
    end
    local warehouseSlots=warehouse_grids()
    for _,pouch in pairs(s.pouches) do
        if pouch.location=="warehouse" then warehouseSlots.equipment[pouch.slot]=true
        elseif s.sharedSlots and pouch.location=="safe" then
            assert(not seen[pouch.slot],"Secure slot already occupied")
        elseif pouch.location=="backpack" then
            assert(not NHStore.backpackIndex(s,pouch.slot),"Backpack slot already occupied")
        end
    end
    for i,row in ipairs(s.warehouse) do
        local slot=row.slot or i
        local used=warehouseSlots[NHStore.category(row.item.kind)]
        if row.item.kind=="summon_card" then assert(NHCompanions.validCard(row.item),"Invalid summon card") end
        assert(row.item.kind~="pouch" and whole(slot) and slot>=1 and slot<=NHStore.warehouseCapacity(s,NHStore.category(row.item.kind)) and not used[slot],"Invalid warehouse slot")
        used[slot]=true
        if row.item.kind=="dose" then assert(validDose(row.item.remaining or NHStore.doseDurability,row.item.count or 1,row.item.subtype),"Invalid warehouse injector") end
    end
    for _,record in pairs(s.issuedDoses or {}) do
        assert(validDose(record.remaining or NHStore.doseDurability,1,record.subtype),"Invalid issued injector")
    end
    if s.order ~= false then
        assert(type(s.order) == "table" and s.order.id==s.finished+1 and whole(s.order.progress) and whole(s.order.required)
            and s.order.progress < s.order.required and type(s.order.output) == "table", "Invalid production order")
        local output=s.order.output
        if output.item then
            validateConsumable(output.item)
            if output.item.kind=="pouch" or output.item.kind=="card_wallet" then
                assert(NHEquipment.get(output.item.kind,output.item.tier),"Invalid equipment output tier")
            end
            if output.item.kind=="dose" then
                assert(validDose(output.item.remaining or NHStore.doseDurability,output.item.count or 1,output.item.subtype),"Invalid injector output")
            end
            local category=NHStore.category(output.item.kind)
            assert(type(output.item.kind)=="string" and not output.materials and not output.resources and whole(output.slot) and output.slot>=1
                and output.slot<=NHStore.warehouseCapacity(s,category) and (not warehouseSlots[category][output.slot] or NHStore.stackSlot(s,"warehouse",output.item,output.slot)),
                "Invalid reserved production slot")
        else
            assert((output.materials and next(output.materials)) or (output.resources and next(output.resources)),"Missing order yield")
            for name,amount in pairs(output.materials or {}) do
                assert(type(name)=="string" and whole(amount) and amount>0,"Invalid order yield")
            end
            for name,amount in pairs(output.resources or {}) do
                assert(NHStore.alchemyResources[name] and whole(amount) and amount>0
                    and amount<=max_safe_integer-(s.resources[name] or 0),"Invalid resource yield")
            end
        end
        if s.order.catalysts then
            assert(type(s.order.catalysts)=="table" and type(output.materials)=="table","Invalid held catalyst")
            for name,amount in pairs(s.order.catalysts) do
                assert(whole(amount) and amount>0 and (output.materials[name] or 0)>=amount,"Invalid held catalyst")
            end
        end
    end
    if s.mech ~= nil then NHMechState.validate(s) end
end

local function copy_tree(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, child in pairs(value) do copy[key] = copy_tree(child) end
    return copy
end

local function same_tree(value, snapshot)
    if rawequal(value, snapshot) then
        -- %.17g preserves the sign of zero in the NH1 number token.
        return value ~= 0 or 1 / value == 1 / snapshot
    end
    if type(value) ~= "table" or type(snapshot) ~= "table" then return false end
    for key, child in pairs(value) do
        if not same_tree(child, rawget(snapshot, key)) then return false end
    end
    for key in pairs(snapshot) do
        if rawget(value, key) == nil then return false end
    end
    return true
end

-- NH1 length-prefixes text in bytes. A cached row contains exactly the bytes
-- produced by this encoder, including all of its item and slot metadata.
local function encode(root, previous_rows)
    local parts, visiting, bytes = {}, {}, 0
    local next_rows = previous_rows and {}
    local function add(fragment)
        bytes = bytes + #fragment
        assert(bytes <= max_bytes, "Prototype profile exceeds 1 MiB")
        parts[#parts + 1] = fragment
    end
    local put
    local function put_row(row, depth)
        local id = type(row) == "table" and rawget(row, "id")
        if not whole(id) then return put(row, depth) end
        local previous = previous_rows[id]
        if previous and same_tree(row, previous.row) then
            add(previous.bytes)
            next_rows[id] = previous
        else
            local start = #parts + 1
            put(row, depth)
            next_rows[id] = {row = copy_tree(row), bytes = table.concat(parts, "", start, #parts)}
        end
    end
    put = function(value, depth)
        assert(depth <= max_depth, "Profile nesting too deep")
        local kind = type(value)
        if kind == "table" then
            assert(not visiting[value], "Cyclic inventory data")
            visiting[value] = true
            add("{")
            local write_value = previous_rows and depth == 1 and rawequal(value, root.warehouse) and put_row or put
            for k, v in pairs(value) do
                assert(type(k) == "number" or type(k) == "string", "Unsupported inventory key")
                put(k, depth + 1)
                write_value(v, depth + 1)
            end
            add("}")
            visiting[value] = nil
        elseif kind == "string" then
            add("s" .. #value .. ":")
            add(value)
        elseif kind == "number" then
            assert(value == value and math.abs(value) < math.huge, "Invalid inventory number")
            local token = string.format("%.17g", value)
            add("n" .. #token .. ":" .. token)
        elseif kind == "boolean" then
            add(value and "t" or "f")
        else
            error("Unsupported inventory data: " .. kind)
        end
    end
    put(root, 0)
    return table.concat(parts), next_rows
end

local function decode(payload)
    assert(#payload <= max_bytes, "Profile exceeds size limit")
    local pos = 1
    local function read(depth)
        assert(depth <= max_depth, "Profile nesting too deep")
        local tag = payload:sub(pos, pos)
        pos = pos + 1
        if tag == "s" or tag == "n" then
            local first, last, len = payload:find("^(%d+):", pos)
            assert(first and #len <= 8, "Invalid field length")
            len = tonumber(len)
            assert(last + len <= #payload, "Truncated inventory field")
            local data = payload:sub(last + 1, last + len)
            pos = last + len + 1
            if tag == "s" then return data end
            local n = tonumber(data)
            assert(n and n == n and math.abs(n) < math.huge, "Invalid saved number")
            return n
        elseif tag == "{" then
            local t = {}
            while payload:sub(pos, pos) ~= "}" do
                local key = read(depth + 1)
                assert(type(key) == "number" or type(key) == "string", "Invalid saved key")
                assert(t[key] == nil, "Duplicate saved key")
                t[key] = read(depth + 1)
            end
            pos = pos + 1
            return t
        elseif tag == "t" or tag == "f" then
            return tag == "t"
        end
        error("Damaged inventory data")
    end
    local value = read(0)
    assert(pos == #payload + 1, "Trailing saved data")
    return value
end

local function checksum(data)
    local a, b = 1, 0
    for i = 1, #data do
        a = (a + data:byte(i)) % 65521
        b = (b + a) % 65521
    end
    return tostring(b * 65536 + a)
end

local function migrateChargers(s)
    -- Legacy chargers stored one use per unit. Preserve that total even if
    -- the new one-stick slot or four-stick stack cannot hold it all.
    local function repackCharger(item,limit)
        if not item or item.kind~=NHShields.charger or item.remaining~=nil then return 0 end
        local uses=item.count or 1
        assert(NHStore.validBandageCount(uses),"Invalid legacy charger count")
        assert(NHMedkits.unpack(item,math.min(uses,limit)))
        return math.max(0,uses-limit)
    end
    local pending=s.pendingChargerUses or 0
    if s.gearCharger then pending=pending+repackCharger(s.gearCharger.item,8) end
    for _,rows in ipairs({s.safe,s.warehouse}) do
        for _,row in ipairs(rows) do pending=pending+repackCharger(row.item,32) end
    end
    for _,release in pairs(s.transit and s.transit.issued or {}) do
        local excess=repackCharger(release.row.item,release.container=="gear" and 8 or 32)
        if excess>0 then release.chargerOverflow=excess end
    end
    local output=s.order and s.order.output
    if output and output.item and output.item.kind==NHShields.charger and output.item.remaining==nil then
        pending=pending+repackCharger(output.item,32)
        local index=NHStore.slotIndex(s,"warehouse",output.slot,NHShields.charger)
        if index and not NHStore.stackSlot(s,"warehouse",output.item,output.slot) then
            pending=pending+NHMedkits.charges(table.remove(s.warehouse,index).item)
        end
    end
    if pending>0 then s.pendingChargerUses=pending end
end

local function unpack_slot(raw)
    assert(type(raw) == "string" and #raw <= max_bytes + 32, "Invalid snapshot")
    local first, last, expected = raw:find("^NH1:(%d+):")
    assert(first, "Invalid snapshot header")
    local payload = raw:sub(last + 1)
    assert(expected == checksum(payload), "Snapshot checksum mismatch")
    local s = decode(payload)
    if s.bankGold==nil then s.bankGold=0 end
    if s.bankWalletNet==nil then s.bankWalletNet=0 end
    if s.checkpoints==nil then
        -- The previous format counted one world clear per order. Keep its already
        -- paid output and reservation while converting that unit into gameplay frames.
        if s.order then
            local order=s.order
            assert(whole(order.required) and whole(order.progress) and order.progress<order.required,"Invalid legacy order")
            local duration=NHStore.productionFrames()
            order.id=s.finished+1
            order.progress=math.floor(duration*order.progress/order.required)
            order.required=duration
        end
        s.checkpoints={}
        s.rewardedThrough=nil
    end
    s.materials,s.docks=s.materials or {},s.docks or {}
    s.fieldMaterials=s.fieldMaterials or {}
    s.backpack,s.rig,s.lostCrates=s.backpack or {},s.rig or {},s.lostCrates or {}
    if not s.threeTierBackpacks then
        NHBackpacks.migrateThreeTiers(s)
        s.threeTierBackpacks=true
    end
    NHPouches.adopt(s)
    -- Old warehouse records had only a list order. Give them stable grid positions.
    local used=warehouse_grids()
    for _,pouch in pairs(s.pouches) do
        if pouch.location=="warehouse" then used.equipment[pouch.slot]=true end
    end
    for _,row in ipairs(s.warehouse) do
        if row.slot then used[NHStore.category(row.item.kind)][row.slot]=true end
    end
    local cursor={}
    for _,row in ipairs(s.warehouse) do
        if not row.slot then
            local category=NHStore.category(row.item.kind)
            local slot=cursor[category] or 1
            while used[category][slot] do slot=slot+1 end
            row.slot,used[category][slot],cursor[category]=slot,true,slot+1
        end
    end
    progression.adopt(s)
    -- Migrate both balances and already-paid Rubedo orders on first read.
    for _,key in ipairs({"nh_philosopher_stone","nh_elixir_of_immortality"}) do
        if s.materials[key] then
            s.resources[key]=(s.resources[key] or 0)+s.materials[key]
            s.materials[key]=nil
        end
        local output=s.order and s.order.output
        if output and output.materials and output.materials[key] then
            output.resources=output.resources or {}
            output.resources[key]=(output.resources[key] or 0)+output.materials[key]
            output.materials[key]=nil
            if not next(output.materials) then output.materials=nil end
        end
    end
    if not s.collectionSlots then
        -- Previous cards occupied equipment slots. Preserve every card's ID and
        -- actual charges, including profiles with an expanded equipment grid.
        local n=0
        for _,row in ipairs(s.warehouse) do
            if row.item.kind=="summon_card" then n=n+1; row.slot=n end
        end
        if n>NHStore.warehouseCapacity(s,"collection") then s.storageBase.collection=n end
        s.collectionSlots=true
    end
    if s.farm==nil then s.farm={time=0,plots={}} end
    if not s.foodPortions then
        -- Old world items already encode total bites. Repack stored items
        -- from the same two-bite format without changing their usable total.
        local function repack(item)
            if NHFoods.byId[item.kind] then
                local total=((item.count or 1)-1)*2+(item.remaining or 2)
                assert(NHStore.validBandageCount(total),"Invalid legacy food stack.")
                NHFoods.setBites(item,total)
            end
        end
        for _,rows in ipairs({s.warehouse,s.safe}) do
            for _,row in ipairs(rows) do repack(row.item) end
        end
        for _,release in pairs(s.transit and s.transit.issued or {}) do repack(release.row.item) end
        s.foodPortions=true
    end
    if not s.fiveDoseUses then
        local function update(record)
            if record.remaining==3 or record.remaining==nil then record.remaining=NHStore.doseDurability end
        end
        for _,rows in ipairs({s.safe,s.warehouse}) do
            for _,row in ipairs(rows) do if row.item.kind=="dose" then update(row.item) end end
        end
        for _,pouch in pairs(s.pouches) do for _,cell in pairs(pouch.cells or {}) do update(cell) end end
        for _,dose in pairs(s.issuedDoses or {}) do update(dose) end
        if s.order and s.order.output.item and s.order.output.item.kind=="dose" then update(s.order.output.item) end
        s.fiveDoseUses=true
    end
    if not s.medicalStacks then
        local function repack(item)
            if item and not NHShields.chargers[item.kind] and NHMedkits.capacity(item.kind) then
                local old=item.kind=="bandage" and (item.count or 1) or (item.remaining or 3)
                assert(NHMedkits.unpack(item,old),"Invalid legacy medical stack.")
            end
        end
        for _,rows in ipairs({s.safe,s.warehouse}) do for _,row in ipairs(rows) do repack(row.item) end end
        for _,release in pairs(s.transit and s.transit.issued or {}) do repack(release.row.item) end
        if s.order then repack(s.order.output.item) end
        s.medicalStacks=true
    end
    if not s.durabilityPctV1 then
        local function scaleDose(rec)
            if type(rec)~="table" then return end
            local rem=rec.remaining
            if rem==nil then rec.remaining=100
            elseif rem>=1 and rem<=5 then rec.remaining=math.min(100,rem*20) end
        end
        local function scaleMedical(item)
            if type(item)~="table" then return end
            if item.kind=="dose" then scaleDose(item); return end
            local kit=NHMedkits.kitOf and NHMedkits.kitOf(item.kind)
            if not kit or not kit.isPercent then return end
            local oldCap=kit.legacyUses or 6
            local rem=item.remaining or oldCap
            if rem>=1 and rem<=oldCap then
                item.remaining=math.max(1,math.min(100,math.ceil(rem*100/oldCap)))
            elseif rem<1 or rem>100 then
                item.remaining=100
            end
        end
        local function migrateScope(sc)
            if type(sc)~="table" then return end
            for _,rows in ipairs({sc.safe or {},sc.warehouse or {},sc.backpack or {},sc.rig or {}}) do
                for _,row in ipairs(rows) do scaleMedical(row.item) end
            end
            for _,pouch in pairs(sc.pouches or {}) do
                for _,cell in pairs(pouch.cells or {}) do scaleDose(cell) end
            end
            for _,dose in pairs(sc.issuedDoses or {}) do scaleDose(dose) end
            for _,crate in pairs(sc.lostCrates or {}) do
                for _,row in ipairs(crate.items or {}) do scaleMedical(row.item) end
            end
            for _,release in pairs(sc.transit and sc.transit.issued or {}) do
                if release.row then scaleMedical(release.row.item) end
            end
            if sc.ewDepositPending then scaleMedical(sc.ewDepositPending.record) end
            if sc.order and sc.order.output then scaleMedical(sc.order.output.item) end
        end
        migrateScope(s)
        for _,exp in pairs(s.ewExpeditions or {}) do migrateScope(exp) end
        s.durabilityPctV1=true
    end
    if not s.multimodeMagazines then
        NHFirearms.migrateMagazines(s)
        s.multimodeMagazines=true
    end
    if not s.ammoPoints then
        NHFirearms.migratePoints(s)
        s.ammoPoints=true
    end
    if not s.supportAmmoExpanded or not s.railgunAmmoExpanded then
        -- Physical items already store total rounds. Preserve that same total in saved stacks.
        local formerCapacity={}
        if not s.supportAmmoExpanded then formerCapacity={heavy_mg=80,auto_grenade=12,missile_launcher=4} end
        if not s.railgunAmmoExpanded then formerCapacity.railgun=5 end
        local function repack(item)
            local old=item and formerCapacity[item.kind]
            if old then
                local total=((item.count or 1)-1)*old+item.remaining
                assert(NHStore.validBandageCount(total),"Invalid legacy ammunition count.")
                NHGuns.unpack(item,total)
            end
        end
        for _,rows in ipairs({s.safe,s.warehouse}) do
            for _,row in ipairs(rows) do repack(row.item) end
        end
        for _,release in pairs(s.transit and s.transit.issued or {}) do repack(release.row.item) end
        if s.order then repack(s.order.output.item) end
        s.supportAmmoExpanded=true
        s.railgunAmmoExpanded=true
    end
    if not s.durableChargers then
        migrateChargers(s)
        s.durableChargers=true
    end
    if s.pheromoneMagazines~=20 then
        -- 'true' identifies the four-round format. Earlier single-use signal
        -- guns retain their original exchange of four rounds per gun.
        assert(not s.pheromoneMagazines or s.pheromoneMagazines==true,"Unknown pheromone magazine format")
        local function repack(item)
            if not item or item.kind~="flare_gun" then return end
            local count=item.count or 1
            assert(NHStore.validBandageCount(count),"Invalid legacy flare count")
            local rounds
            if s.pheromoneMagazines then
                assert(NHStore.validBandageCount(item.remaining) and item.remaining<=4,"Invalid legacy pheromone magazine")
                rounds=(count-1)*4+item.remaining
            else
                assert(item.remaining==1,"Invalid legacy flare gun")
                rounds=NHGuns.convertFlares(count)
            end
            assert(NHStore.validBandageCount(rounds),"Invalid legacy ammunition count")
            NHGuns.unpack(item,rounds)
        end
        local function expedition(slot)
            for _,release in pairs(slot.transit and slot.transit.issued or {}) do repack(release.row.item) end
            if slot.ewDepositPending then repack(slot.ewDepositPending.record) end
        end
        for _,rows in ipairs({s.safe,s.warehouse}) do
            for _,row in ipairs(rows) do repack(row.item) end
        end
        if s.order then repack(s.order.output.item) end
        expedition(s)
        for _,slot in pairs(s.ewExpeditions or {}) do expedition(slot) end
        s.pheromoneMagazines=20
    end
    NHFarm.adopt(s.farm)
    NHMechState.adopt(s)
    if not s.sharedSlots then
        s.safeCapacity = NHStore.safeCapacity(s)+1
        s.sharedSlots = true
        local starter=s.pouches[s.starterPouchId]
        if starter and starter.location=="safe" then starter.slot=s.safeCapacity end
    end
    s.ewDepositHistory=depositHistory.compact(s.ewDepositHistory,s.ewActive)
    for world,slot in pairs(s.ewExpeditions or {}) do
        slot.ewDepositHistory=depositHistory.compact(slot.ewDepositHistory,world)
    end
    validate(s)
    return s
end

-- The settings and head remain authoritative. Only the active profile is
-- cached; a superseded slot keeps its verified revision without its tree.
local snapshot_profile, verified_slots, warehouse_rows
local draft_sources = setmetatable({}, {__mode = "k"})
local depositReserve
local operation_stage, operation_kind = "idle", "storage"
local storage_health = {
    state="unobserved",payload_bytes=0,reserve_bytes=0,max_bytes=max_bytes,free_bytes=max_bytes,
    slots={a={present=false,valid=false,committed=false,status="missing"},
           b={present=false,valid=false,committed=false,status="missing"}},marker="unmarked",
}

-- A snapshot of observations, not a disk-flush acknowledgement. In particular,
-- this accessor neither binds a profile nor touches settings/persistent flags.
function NHStore.health()
    return copy_tree(storage_health)
end

local function phase(stage,kind)
    operation_stage,operation_kind=stage,kind or "storage"
end

local function record_storage_error(message)
    local kind=operation_kind
    if operation_stage=="encode" and tostring(message):find("exceeds 1 MiB",1,true) then kind="capacity" end
    storage_health.state="error"
    storage_health.last_error={kind=kind,stage=operation_stage,message=tostring(message)}
end

local function committedFlag(profile)
    return profile_flag..profile.."_committed_v1"
end

-- Enrol old valid NH1 profiles gradually. Failure to add this extra loss
-- detector cannot undo a transaction whose head was already published.
local function mark_committed(profile)
    local ok,err=pcall(function()
        local flag=committedFlag(profile)
        if not HasFlagPersistent(flag) then
            local written,reason=pcall(AddFlagPersistent,flag)
            assert(HasFlagPersistent(flag),written and "Cannot verify the hideout data-loss marker." or tostring(reason))
        end
    end)
    if ok then
        storage_health.marker,storage_health.warning="verified",nil
    else
        storage_health.marker="warning"
        storage_health.warning={kind="marker",stage="mark_committed",message=tostring(err)}
    end
end

local function observed_capacity(state,bytes)
    storage_health.profile,storage_health.revision=state.profile,state.revision
    storage_health.payload_bytes=bytes
    storage_health.reserve_bytes=depositReserve(state)
    storage_health.free_bytes=math.max(0,max_bytes-bytes-storage_health.reserve_bytes)
    storage_health.state=state.revision>0 and "ready" or "new"
end

local function slot_health(cached,head)
    return {present=true,valid=cached.valid,revision=cached.revision,
        committed=cached.valid and cached.revision==head or false,status=cached.status}
end

local function read_slot(index, raw, profile, head)
    local cached = verified_slots[index]
    if cached and cached.raw == raw then
        if not cached.valid then return nil,slot_health(cached,head) end
        if cached.revision ~= head then
            cached.state = nil
            return nil,slot_health(cached,head)
        end
        if cached.state then return cached.state,slot_health(cached,head) end
    end
    verified_slots[index] = nil
    local ok, state = pcall(unpack_slot, raw)
    if ok and state.profile == profile then
        local winner = state.revision == head and state or nil
        local start=raw:match("^NH1:%d+:()")
        cached={raw=raw,revision=state.revision,state=winner,valid=true,status="valid",bytes=#raw-start+1}
        verified_slots[index]=cached
        return winner,slot_health(cached,head)
    end
    cached={raw=raw,valid=false,status=ok and "foreign" or "invalid"}
    verified_slots[index]=cached
    return nil,slot_health(cached,head)
end

local function revisionKey(profile) return "noita_hideout.p"..profile.."_revision" end

function NHStore.publishedRevision(profile)
    return ModSettingGet(revisionKey(profile)) or 0
end

local function read_slots()
    phase("profile","profile")
    local profile = active_profile()
    if profile ~= snapshot_profile then
        snapshot_profile, verified_slots, warehouse_rows = profile, {}, {}
        storage_health.last_error,storage_health.warning=nil,nil
    end
    storage_health.profile=profile
    storage_health.payload_bytes,storage_health.reserve_bytes,storage_health.free_bytes=0,0,max_bytes
    storage_health.slots={a={present=false,valid=false,committed=false,status="unobserved"},
        b={present=false,valid=false,committed=false,status="unobserved"}}
    local prefix = "noita_hideout.p" .. profile
    local slots = {prefix .. "_a", prefix .. "_b"}
    local head_key = revisionKey(profile)
    phase("read_revision","corrupt")
    local head = ModSettingGet(head_key)
    storage_health.revision=head
    assert(head == nil or whole(head), "Invalid hideout revision")
    phase("read_marker","profile")
    local marked=HasFlagPersistent(committedFlag(profile))
    storage_health.marker=marked and "verified" or "unmarked"
    if marked then storage_health.warning=nil end
    local winner, index = nil, nil
    local missing_head,newer=false,false
    for i, key in ipairs(slots) do
        phase("read_snapshot","corrupt")
        local raw = ModSettingGet(key)
        local label=i==1 and "a" or "b"
        if raw ~= nil then
            missing_head=missing_head or head==nil
            local version
            if type(raw) == "string" then
                version = raw:match("^NH(%d+):")
            end
            if version and version~="1" then
                newer=true
                storage_health.slots[label]={present=true,valid=false,committed=false,status="newer"}
                verified_slots[i]=nil
            else
                local state,detail = read_slot(i, raw, profile, head)
                storage_health.slots[label]=detail
                if state then winner, index = state, i end
            end
        else
            verified_slots[i] = nil
            storage_health.slots[label]={present=false,valid=false,committed=false,status="missing"}
        end
    end
    phase("read_revision","missing")
    assert(not missing_head, "Hideout revision missing; restore a matching backup")
    phase("read_snapshot","format")
    assert(not newer,"Newer hideout profile. Update the mod.")
    phase("read_revision","missing")
    assert(not marked or (head~=nil and head>0),
        "Committed hideout data missing; restore matching settings and save data.")
    phase("read_snapshot","corrupt")
    assert(head == nil or head == 0 or winner,
        "Latest committed hideout snapshot unavailable; restore a matching backup")
    local state=winner or fresh(profile)
    observed_capacity(state,index and verified_slots[index].bytes or 0)
    if winner and head>0 then mark_committed(profile) end
    return state, index and verified_slots[index].raw, index, slots, head_key
end

-- A discovery belongs to the same snapshot as the card or wand deposit.
-- Transfer drafts may share their discovery table with the live profile.
local function registerStoredSpells(state)
    local known=state.discoveredSpells
    local updated
    local function register(card)
        local recipe=type(card)=="table" and spellRecipes[card.id]
        if recipe and recipe.requiresDiscovery and not (known and known[card.id]) then
            updated=updated or copy_tree(known or {})
            updated[card.id]=true
        end
    end
    local function visit(rows)
        for _,row in ipairs(rows) do
            local item=row.item
            if item.kind=="spell" then register(item.card)
            elseif item.kind=="wand" and type(item.cards)=="table" then
                for _,card in pairs(item.cards) do register(card) end
            end
        end
    end
    visit(state.warehouse)
    visit(state.safe)
    visit(state.backpack or {})
    visit(state.rig or {})
    state.discoveredSpells=updated or known
end

function NHStore.load()
    local ok, state, raw = pcall(read_slots)
    if not ok then record_storage_error(state);return nil, tostring(state) end
    local draft = raw and copy_tree(state) or state
    if not draft.discoveredSpells then registerStoredSpells(draft) end
    draft_sources[draft] = raw or false
    return draft
end

-- EW may recover a transaction by reading its durable receipt and adopting
-- that exact draft in place, since other controllers still hold target.
function NHStore.adoptSnapshot(target, snapshot)
    if target == snapshot then return end
    for key in pairs(target) do target[key] = nil end
    for key, value in pairs(snapshot) do target[key] = value end
    draft_sources[target] = draft_sources[snapshot]
end

local function write_verified(key, value)
    -- A setter can fail before or after applying its write. Its observed value
    -- determines whether this operation committed.
    local ok, err = pcall(ModSettingSet, key, value)
    assert(ModSettingGet(key) == value, ok and "Settings readback failed" or tostring(err))
end

-- EW does not recreate missing ordinary equipment from the issuer's profile.
-- Once delivery is confirmed, its ticket and kind suffice for redeposit.
-- Private containers and split remainders still need their complete payload.
local function compactEWReleases(s,saved)
    local j,prior=s.transit,saved.transit
    if not s.ewActive or s.ewActive~=saved.ewActive or not j or not prior or j.run~=prior.run or j.run~=s.runSerial
        or not next(j.issued) or not ew.world or ew.world()~=s.ewActive then return end
    local owner=ew.issuer()
    if not owner then return end
    local issued,delivered
    local prefix="ew/"..owner.."/r/"..s.profile.."/"..j.run.."/"
    for ticket,release in pairs(j.issued) do
        local kind=release.row.item.kind
        local container=release.container
        if type(ticket)=="string" and ticket:sub(1,#prefix)==prefix and ticket:sub(#prefix+1):match("^%d+/%d+/%d+/%d+$")
            and (container=="warehouse" or container=="safe" or container=="backpack" or container=="rig" or container=="gear" or container=="docks")
            and kind~="card_wallet" and kind~="relic_chain" and not release.splitDeposit and not release.chargerOverflow
            and ((prior.delivered and prior.delivered[ticket]==kind) or
                (prior.issued[ticket] and prior.issued[ticket].row.item.kind==kind
                    and GlobalsGetValue("noita_hideout.delivered."..ticket,"")=="1")) then
            if not issued then
                issued,delivered={},{}
                for k,v in pairs(j.issued) do issued[k]=v end
                for k,v in pairs(j.delivered or {}) do delivered[k]=v end
            end
            issued[ticket],delivered[ticket]=nil,kind
        end
    end
    if issued then s.transit={run=j.run,retired=j.retired,issued=issued,delivered=delivered} end
end

local function stageDeliveries(next_state)
    if (next_state.pendingChargerUses or 0)>0 then
        local rows={}
        for i,row in ipairs(next_state.warehouse) do rows[i]=row end
        next_state.warehouse=rows
        local kind=NHShields.charger
        while next_state.pendingChargerUses>0 and next_state.nextItemId<max_safe_integer do
            local slot=NHStore.freeSlot(next_state,"warehouse",nil,kind)
            if not slot then break end
            local n=math.min(32,next_state.pendingChargerUses)
            local item={kind=kind,name="$nh_hideout_"..kind,icon=NHShields.chargers[kind].icon}
            NHMedkits.unpack(item,n)
            rows[#rows+1]={id=next_state.nextItemId,slot=slot,item=item}
            next_state.nextItemId=next_state.nextItemId+1
            next_state.pendingChargerUses=next_state.pendingChargerUses-n
        end
    end
    NHCompanions.stageDelivery(next_state)
    NHDragonLoot.stageDelivery(next_state)
    NHGelPool.stageDelivery(next_state)
end

-- A new history group, the world/issuer/transaction identifiers and two
-- maximum-length item keys fit in 768 encoded bytes, including table lengths,
-- revision growth and a short return reason. Parked orders share this profile.
local function depositHeadroom(pending)
    if not pending then return 0 end
    if pending.reserved then return 768 end
    -- Original orders could occupy the last byte. Once shrunk, keep enough
    -- of the freed space for a host acknowledgement and revision rollover.
    return pending.intent and 0 or 96
end
depositReserve=function(state,settling)
    local bytes=settling and 0 or depositHeadroom(state.ewDepositPending)
    for _,expedition in pairs(state.ewExpeditions or {}) do
        bytes=bytes+depositHeadroom(expedition.ewDepositPending)
    end
    return bytes
end

-- Transfers edit a separate draft and advance their live base on success.
-- Check that base's source bytes and publish its new source at the same boundary.
function NHStore.commit(state,settlingDeposit,base)
    local ok, result = pcall(function()
        phase("validate","validation")
        validate(state)
        local saved, source, active, slots, head_key = read_slots()
        phase("compare","conflict")
        assert(saved.profile == state.profile, "Save slot changed. Reload the hideout.")
        local expected = draft_sources[base or state]
        assert(saved.revision == state.revision and (expected == nil or expected == (source or false))
            and (not base or (base.profile == saved.profile and base.revision == saved.revision)),
            "Profile changed. Reload and retry.")
        local next_state = {}
        for k, v in pairs(state) do next_state[k] = v end
        next_state.revision = saved.revision + 1
        local previous,pending=saved.ewDepositPending,next_state.ewDepositPending
        local settling=settlingDeposit and previous and previous.world==next_state.ewActive
            and (not pending or (pending.world==previous.world and pending.issuer==previous.issuer and pending.tx==previous.tx))
        if not settling then stageDeliveries(next_state) end
        registerStoredSpells(next_state)
        compactEWReleases(next_state,saved)
        phase("validate","validation")
        validate(next_state)
        phase("encode","validation")
        local payload, next_rows = encode(next_state, warehouse_rows)
        phase("capacity","capacity")
        assert(#payload+depositReserve(next_state,settling)<=max_bytes,"Hideout profile needs room to finish its deposit (1 MiB)")
        local raw = "NH1:" .. checksum(payload) .. ":" .. payload
        local next_index=active==1 and 2 or 1
        local key = slots[next_index]
        -- On the very first write, publish the empty revision first. An orphan
        -- first snapshot can then never be mistaken for a successful commit.
        phase("initialize_head","readback")
        if saved.revision == 0 and ModSettingGet(head_key) == nil then write_verified(head_key, 0) end
        phase("write_snapshot","readback")
        local label=next_index==1 and "a" or "b"
        storage_health.slots[label]={present=false,valid=false,committed=false,status="unverified"}
        write_verified(key, raw)
        storage_health.slots[label]={present=true,valid=true,revision=next_state.revision,committed=false,status="valid"}
        -- This pointer is the commit boundary; a newer unpointed snapshot is staged.
        phase("publish_head","readback")
        write_verified(head_key, next_state.revision)
        warehouse_rows, draft_sources[state] = next_rows, raw
        if base then draft_sources[base] = raw end
        observed_capacity(next_state,#payload)
        for _,detail in pairs(storage_health.slots) do detail.committed=false end
        storage_health.slots[next_index==1 and "a" or "b"]={present=true,valid=true,
            revision=next_state.revision,committed=true,status="valid"}
        storage_health.last_error=nil
        mark_committed(next_state.profile)
        return next_state
    end)
    if not ok then record_storage_error(result);return nil, tostring(result) end
    state.pendingChargerUses=result.pendingChargerUses
    state.revision,state.nextItemId=result.revision,result.nextItemId
    state.warehouse,state.summons,state.dragonLoot=result.warehouse,result.summons,result.dragonLoot
    state.discoveredSpells=result.discoveredSpells
    state.gelBonus,state.resources=result.gelBonus,result.resources
    state.transit=result.transit
    return true
end

function NHStore.newRun(state)
    NHStore.endRun(state, state.runSerial)
    state.runSerial = state.runSerial + 1
    state.bankWalletNet = 0
    state.checkpoints = {}
    state.transit = nil
    state.issuedDoses = nil
    state.lootContainers = nil
    return state.runSerial
end

function NHStore.endRun(state, run_id)
    local id = tonumber(run_id)
    if not id or id ~= state.runSerial or id <= state.closedThrough then
        return false, "Run already closed or inactive."
    end
    state.closedThrough = id
    NHPouches.endRun(state)
    NHDeathDrop.clearOnEndRun(state)
    state.lootContainers = nil
    return true, "Run closed."
end

-- Replace cell records on edits so a failed commit cannot mutate a live stack.
function NHStore.acceptsDose(cell, remaining, subtype)
    return not cell or ((cell.subtype or "fire")==(subtype or "fire") and remaining==NHStore.doseDurability
        and (cell.remaining or NHStore.doseDurability)==remaining and (cell.count or 1)<max_safe_integer)
end

function NHStore.putPouchDose(pouch, remaining, slot, subtype)
    if pouch.location=="lost" then return false end
    local capacity=NHEquipment.get("pouch",pouch.tier).capacity
    if slot==nil then
        for i=1,capacity do
            if pouch.cells[i] and NHStore.acceptsDose(pouch.cells[i],remaining,subtype) then slot=i; break end
        end
        if not slot then
            for i=1,capacity do if not pouch.cells[i] then slot=i; break end end
        end
    end
    if not whole(slot) or slot<1 or slot>capacity then return false end
    local cell=pouch.cells[slot]
    if not NHStore.acceptsDose(cell,remaining,subtype) then return false end
    pouch.cells[slot]={remaining=remaining,subtype=subtype,count=(cell and cell.count or 0)+1}
    pouch.doses=pouch.doses+1
    return true,slot
end

function NHStore.takePouchDose(pouch,slot)
    local cell=pouch.cells[slot]
    if not cell or pouch.location=="lost" then return nil end
    pouch.cells[slot]=cell.count>1 and {count=cell.count-1,remaining=cell.remaining,subtype=cell.subtype} or nil
    pouch.doses=pouch.doses-1
    return cell.remaining,cell.subtype
end

NHStore.restock=NHPouches.restock

-- Scale every part of a reversible reaction together so splitting the full
-- output returns the exact amount purchased, including for small rare batches.
local function alchemyBatch(id,zh,en,product,ingredients,units,seconds)
    local inputs={}
    for _,name in ipairs(ingredients) do
        inputs[#inputs+1]={name=name,amount=units}
    end
    local yield=units*#inputs
    return {id=id,category="alchemy",alchemyMode="synthesis",zh=zh,en=en,inputs=inputs,
        materials={[product]=yield},count=yield,reversible=true,durationFrames=seconds*60}
end

local function catalyticBatch(id,zh,en,ingredient,catalyst,product,units,seconds)
    return {id=id,category="alchemy",alchemyMode="synthesis",zh=zh,en=en,
        inputs={{name=ingredient,amount=units}},catalysts={{name=catalyst,amount=1}},
        materials={[product]=units},count=units,durationFrames=seconds*60}
end

local function farmItem(kind)
    return {kind=kind,name="$nh_hideout_"..kind,icon="mods/noita_hideout/files/items/"..kind..".png"}
end
local medkit=NHMedkits.item("medkit",4)
local medkit_frames=5 * 60
local bandage_bundle=NHMedkits.item("bandage",4)

-- Inputs and the paid order are committed together. Only loose stock is spendable.
NHStore.recipes={
    alchemyBatch("stable","稳定传送液","Teleportatium","magic_liquid_teleportation",
        {"magic_liquid_unstable_teleportation","slime"},250,8),
    alchemyBatch("flummoxium","除草基质","Flummoxium","material_confusion",
        {"magic_liquid_worm_attractor","blood_worm"},100,10),
    alchemyBatch("pheromone","费洛蒙","Pheromone","magic_liquid_charm",
        {"material_confusion","magic_liquid_berserk"},100,15),
    -- Copper is a powder in the vanilla [sand_metal] group. Naming one metal
    -- keeps the recovered ingredient unambiguous when a batch is decomposed.
    alchemyBatch("levitatium","漂浮基质","Levitatium","magic_liquid_faster_levitation",
        {"material_confusion","copper"},100,15),
    {id="levitatium_metals",category="alchemy",alchemyMode="synthesis",zh="漂浮基质（替代金属粉）",en="Levitatium (metal powders)",
        inputs={{name="material_confusion",amount=100},{name="metal_sand",amount=100,
            alternatives={"metal_sand","steel_sand","brass","silver","gold_radioactive","gold","diamond"},
            labelZh="替代金属粉",labelEn="Metal powders"}},
        materials={magic_liquid_faster_levitation=200},count=200,durationFrames=15*60,
        noteZh="分解漂浮基质固定返还除草基质和铜。",noteEn="Decomposition always returns flummoxium and copper."},
    alchemyBatch("hastium","迅速基质","Hastium","magic_liquid_faster_levitation_and_movement",
        {"magic_liquid_faster_levitation","magic_liquid_movement_faster"},100,30),
    alchemyBatch("unstable_polymorphine","不稳变形魔药","Unstable polymorphine","magic_liquid_unstable_polymorph",
        {"material_confusion","blood","oil"},100,30),
    alchemyBatch("diminution","缩小","Diminution","magic_liquid_weakness",
        {"vomit","bone"},100,8),
    {id="ambrosia",category="alchemy",alchemyMode="synthesis",zh="灵丹妙药",en="Ambrosia",
        inputs={{name="honey",amount=50},{name="diamond",amount=50}},
        materials={magic_liquid_protection_all=50,poison=50},count=100,reversible=true,durationFrames=90*60},
    catalyticBatch("mana","扩制汇聚法力","Multiply concentrated mana",
        "water","magic_liquid_mana_regeneration","magic_liquid_mana_regeneration",100,8),
    catalyticBatch("chaotic_polymorphine","混乱变形魔药","Chaotic polymorphine",
        "magic_liquid_polymorph","radioactive_liquid","magic_liquid_random_polymorph",100,45),
    catalyticBatch("midas","扩制点金之水","Multiply Draught of Midas",
        "midas_precursor","midas","midas",100,180),
    alchemyBatch("purifying_powder","净化粉末","Purifying powder","purifying_powder",{"brass","diamond"},50,45),
    {id="purifying_powder_silver",category="alchemy",alchemyMode="synthesis",zh="净化粉末（银）",en="Purifying powder (silver)",
        inputs={{name="diamond",amount=50},{name="silver",amount=50},{name="blood_worm",amount=50}},
        materials={purifying_powder=50},count=50,durationFrames=60*60,
        noteZh="烟雾在反应中逸散。",noteEn="Smoke dissipates during the reaction."},
    {id="guiding_powder",category="alchemy",alchemyMode="synthesis",zh="导引粉末",en="Guiding powder",
        inputs={{name="material_confusion",amount=100},{name="magic_liquid_unstable_teleportation",amount=100}},
        materials={orb_powder=100},count=100,durationFrames=30*60,
        noteZh="反应产生的火焰会消散。",noteEn="Fire dissipates during the reaction."},
    {id="void_diamond",category="alchemy",alchemyMode="synthesis",zh="虚无液体（钻石）",en="Void liquid (diamond)",
        inputs={{name="diamond",amount=50},{name="magic_liquid_random_polymorph",amount=50},{name="radioactive_liquid",amount=50}},
        materials={void_liquid=150},count=150,durationFrames=120*60},
    {id="void_fungus",category="alchemy",alchemyMode="synthesis",zh="虚无液体（怪异真菌）",en="Void liquid (weird fungus)",
        inputs={{name="radioactive_liquid",amount=50},{name="blood_worm",amount=50},{name="fungi",amount=50}},
        materials={void_liquid=100},count=100,durationFrames=120*60,
        noteZh="每三份原料回收两份液体。",noteEn="Three parts of ingredients yield two parts of liquid."},
    {id="medical",category="medical",facility="medical",zh=NHMedkits.types.medkit.zh,en=NHMedkits.types.medkit.en,durationFrames=medkit_frames,
        inputs={},resources={mat_bioactive=12,mat_resin=8},item=medkit,count=4,
        noteZh=NHMedkits.types.medkit.noteZh,noteEn=NHMedkits.types.medkit.noteEn},
    {id="bandage",category="medical",facility="medical",zh="绷带",en="Bandage",durationFrames=3 * 60,
        inputs={},resources={fiber=4,sugar=2},item=bandage_bundle,count=bandage_bundle.count,
        noteZh=NHMedkits.types.bandage.noteZh,noteEn=NHMedkits.types.bandage.noteEn},
    {id="field_medkit",category="medical",facility="medical",zh="小医疗包（绷带与草药）",en="Medkit (bandage and herbs)",durationFrames=medkit_frames,
        inputs={},resources={herb=2},storedIngredient="bandage",item=medkit,count=4,
        noteZh=NHMedkits.types.medkit.noteZh,noteEn=NHMedkits.types.medkit.noteEn},
    NHMedkits.upgradeRecipe("tactical_medkit","medkit",4,2,60),
    NHMedkits.upgradeRecipe("advanced_medkit","tactical_medkit",8,3,180),
    NHSurgeryKits.recipe("field_surgery_kit"),
    NHSurgeryKits.recipe("tactical_surgery_kit"),
    NHSurgeryKits.recipe("advanced_surgery_kit"),
    NHGuns.recipe("magic_tube","grenade",{},{mat_ceramic=12,mat_resin=10,mat_metal=8}),
    NHGuns.recipe("magic_tube","grenade_essence",{},{mat_ceramic=20,mat_resin=16,essence_high_energy=4},4,"封堵发射器（高能精华）","Cement launcher (high-energy essence)"),
    NHGuns.recipe("fire_tube","fire_grenade",{},{mat_ceramic=20,mat_metal=16,essence_fire=6},4),
    NHGuns.recipe("frost_tube","frost_grenade",{},{mat_ceramic=20,mat_resin=16,essence_frost=6},4),
    NHGuns.recipe("shock_tube","shock_grenade",{},{mat_ceramic=20,mat_metal=16,essence_lightning=6},4),
    NHGuns.recipe("flare_gun"),
    NHGuns.recipe("sedative_launcher"),
    NHGuns.recipe("derringer"),
}
for _,kind in ipairs(NHTurrets.order) do NHStore.recipes[#NHStore.recipes+1]=NHTurrets.recipe(kind) end
for _,id in ipairs(NHInjectors.order) do
    NHStore.recipes[#NHStore.recipes+1]=NHInjectors.recipe(id)
end
for _,kind in ipairs({"pouch","card_wallet"}) do
    for _,d in ipairs(NHEquipment[kind]) do
        local isPouch=kind=="pouch"
        NHStore.recipes[#NHStore.recipes+1]={id=d.filename,category="containers",facility=isPouch and "injector" or "farmland",
            zh="空"..d.zh,en="Empty "..d.en:gsub("^%u",string.lower),durationFrames=d.workSeconds*60,
            inputs={},
            resources={[d.ingredient]=d.amount,container_scrap=d.containerScrap},
            item=isPouch and {kind=kind,tier=d.tier,icon=d.icon,name=d.name} or NHCardWallets.empty(d.tier),
            noteZh=d.capacity.." 格，制作完成后空容器存入装备库。",
            noteEn=d.capacity.." slots. Delivered empty to equipment storage."}
    end
end
NHStore.recipes[#NHStore.recipes+1]={id="relic_chain",category="equipment",zh="遗物链",en="Relic chain",
    inputs={},resources={fiber=2},goldCost=25,durationFrames=10*60,item=NHRelics.empty(),
    noteZh="放入安全箱后打开，装入遗物即可持续获得手持效果。",noteEn="Open inside the secure case. Socket relics to activate their held effects."}
for _,d in ipairs(NHFirearms.mods.order) do
    local zh,en=NHFirearms.mods.description(d)
    table.insert(NHStore.recipes,{id="ammo_mod_"..d.id,category="weapons",zh=d.zh,en=d.en,inputs={},
        resources={mat_metal=10,mat_ceramic=10,arcane_scrap=1},goldCost=10,durationFrames=240,item=NHFirearms.mods.card(d),noteZh=zh,noteEn=en})
end
for _,kind in ipairs(NHFirearms.order) do NHStore.recipes[#NHStore.recipes+1]=NHFirearms.recipe(kind) end
for _,kind in ipairs(NHKatanas.order) do
    local recipe=NHKatanas.recipe(kind)
    if recipe then NHStore.recipes[#NHStore.recipes+1]=recipe end
end
for _,kind in ipairs(NHShields.order) do NHStore.recipes[#NHStore.recipes+1]=NHShields.recipe(NHShields.types[kind]) end
for _,kind in ipairs(NHShields.chargerOrder) do NHStore.recipes[#NHStore.recipes+1]=NHShields.recipe(NHShields.chargers[kind]) end
for _,kind in ipairs(NHBackpacks.order) do NHStore.recipes[#NHStore.recipes+1]=NHBackpacks.recipe(NHBackpacks.types[kind]) end
local linkRecipes={
    {resources={mat_metal=15,mat_ceramic=15,arcane_scrap=1},goldCost=100},
    {resources={mat_metal=30,mat_ceramic=25,mat_metametal=2,arcane_scrap=3,container_scrap=2},goldCost=500},
    {resources={mat_metametal=4,arcane_scrap=4,container_scrap=2,nh_philosopher_stone=1}},
}
for tier,kind in ipairs(NHEquipment.linkOrder) do
    local link=NHEquipment.links[kind]
    local cost=linkRecipes[tier]
    NHStore.recipes[#NHStore.recipes+1]={id=kind,category="equipment",zh=link.zh,en=link.en,
        inputs=cost.inputs or {},resources=cost.resources,goldCost=cost.goldCost,durationFrames=30*60,
        item=NHEquipment.remoteItem(kind),noteZh=link.noteZh,noteEn=link.noteEn}
end
for _,food in ipairs(NHFoods) do
    NHStore.recipes[#NHStore.recipes+1]={id=food.id,category="food",facility=food.facility,zh=food.zh,en=food.en,
        durationFrames=food.workSeconds*60,inputs={},resources=food.resources,item=farmItem(food.id),noteZh=food.noteZh,noteEn=food.noteEn}
end
for _,recipe in ipairs({
    {id="philosopher_stone",category="alchemy",alchemyMode="rubedo",zh="贤者之石",en="Philosopher's stone",
        inputs={{name="midas",amount=1}},resources={arcane_scrap=1,container_scrap=1},goldCost=5000,
        resourceYield={nh_philosopher_stone=10},count=10,durationFrames=60},
    {id="rubedo_midas",category="alchemy",alchemyMode="rubedo",zh="红化：点金水",en="Rubedo: Draught of Midas",
        inputs={{name="water",amount=100}},resources={nh_philosopher_stone=1},
        materials={midas=100},count=100,durationFrames=60},
    {id="rubedo_immortality",category="alchemy",alchemyMode="rubedo",zh="红化：不死药",en="Rubedo: Elixir of immortality",
        inputs={{name="water",amount=100}},resources={nh_philosopher_stone=1},
        resourceYield={nh_elixir_of_immortality=100},count=100,durationFrames=60},
    {id="supply_logistics",category="alchemy",alchemyMode="logistics",zh="补给资源包",en="Supply logistics pack",
        inputs={{name="midas",amount=10}},resources={nh_elixir_of_immortality=10,grain=100,sugar=100,herb=100},
        resourceYield={supply_logistics=50},count=50,durationFrames=60},
    {id="strike_logistics",category="alchemy",alchemyMode="logistics",zh="轰炸资源包",en="Strike logistics pack",
        inputs={{name="midas",amount=20}},resources={mat_metal=20,mat_bioactive=15,fiber=200},
        resourceYield={strike_logistics=50},count=50,durationFrames=60},
    {id="reinforcement_logistics",category="alchemy",alchemyMode="logistics",zh="增援资源包",en="Reinforcement logistics pack",
        inputs={},resources={nh_elixir_of_immortality=20,fiber=100,spice=100},goldCost=100,
        resourceYield={reinforcement_logistics=50},count=50,durationFrames=60},
    {id="intel_logistics",category="alchemy",alchemyMode="logistics",zh="情报资源包",en="Intel logistics pack",
        inputs={{name="midas",amount=10}},resources={arcane_scrap=1,spice=100},goldCost=200,
        resourceYield={intel_logistics=50},count=50,durationFrames=60},
}) do NHStore.recipes[#NHStore.recipes+1]=recipe end
NHStore.recipe=NHStore.recipes[1]
for _,recipe in ipairs(NHStormProducts.recipes) do table.insert(NHStore.recipes,recipe) end

-- A reversible material recipe spends the entire original yield and returns
-- exactly one batch of its original ingredients. Items are never disassembled here.
local function reverseRecipe(recipe)
    assert(recipe.category=="alchemy" and not recipe.item and not recipe.emptyContainers and not recipe.catalysts
        and type(recipe.materials)=="table" and next(recipe.materials) and #recipe.inputs>0,
        "Only bulk alchemy recipes can be reversed")
    local inputs={}
    for name,amount in pairs(recipe.materials) do
        inputs[#inputs+1]={name=name,amount=amount}
    end
    table.sort(inputs,function(a,b) return a.name<b.name end)
    local materials,count={},0
    for _,input in ipairs(recipe.inputs) do
        materials[input.name]=(materials[input.name] or 0)+input.amount
        count=count+input.amount
    end
    return {id="reverse_"..recipe.id,reverseOf=recipe.id,category=recipe.category,alchemyMode="decomposition",facility=recipe.facility,
        zh="分解"..recipe.zh,en="Decompose "..recipe.en,inputs=inputs,materials=materials,count=count,
        durationFrames=recipe.durationFrames}
end

for i=1,#NHStore.recipes do
    local recipe=NHStore.recipes[i]
    if recipe.reversible then table.insert(NHStore.recipes,reverseRecipe(recipe)) end
end

table.insert(NHStore.recipes,{
    id="separate_gunpowder",category="alchemy",alchemyMode="decomposition",zh="分解火药",en="Separate gunpowder",
    inputs={{name="gunpowder",amount=200}},
    materials={magic_liquid_hp_regeneration=100,purifying_powder=100},count=200,durationFrames=90*60,
})

for _,recipe in ipairs(dofile("mods/noita_hideout/files/spell_recipes.lua")) do
    NHStore.recipes[#NHStore.recipes+1]=recipe
    spellRecipes[recipe.item.card.id]=recipe
end
NHStore.spellRecipes=spellRecipes

function NHStore.canRecraftSpell(item,state)
    local recipe=item.kind=="spell" and item.card and spellRecipes[item.card.id]
    if not recipe then return false,"Spell recipe unavailable." end
    if recipe.unlockFlag and not HasFlagPersistent(recipe.unlockFlag) then return false,"Spell not unlocked in this save." end
    local present=NHSpellCompat and NHSpellCompat.present(item.card.id)
    if present==nil then return false,"Spell catalog is not ready." end
    if not present then return false,"Spell is not loaded." end
    if recipe.requiresDiscovery and not (state and state.discoveredSpells and state.discoveredSpells[item.card.id]) then
        return false,"Store this spell loose or on a wand to discover it."
    end
    return true
end

local function findRecipe(id)
    for _,recipe in ipairs(NHStore.recipes) do if recipe.id==id then return recipe end end
end

local function materialGood(material,zh,en,price)
    return {id=material,material=material,zh=zh,en=en,category="materials",price=price,quantity=250}
end

local function supplyGood(id,recipeId)
    local recipe=findRecipe(recipeId)
    local item={}
    for key,value in pairs(recipe.item) do item[key]=value end
    item.count=1
    return {id=id,item=item,zh=recipe.zh,en=recipe.en,category="supplies",price=assert(NHStore.supplyTrade.price(item)),quantity=1}
end

NHStore.shopGoods={
    {id="rescue_policy",insurance=true,zh="单次救援保险",en="Rescue insurance",category="services",scrap=1,quantity=1},
    materialGood("water","水","Water",5),
    materialGood("sand","沙","Sand",10),
    materialGood("oil","油","Oil",10),
    materialGood("slime","黏液","Slime",15),
    supplyGood("medkit","medical"),
    supplyGood("injector","injector"),
    supplyGood("bandage","bandage"),
    supplyGood("hard_bread","hard_bread"),
    supplyGood("cheese","cheese"),
    supplyGood("injector_quick_heal","injector_quick_heal"),
    {id="cat",animal="cat",zh="幼猫",en="Kitten",category="livestock",price=240,quantity=1},
    {id="dog",animal="dog",zh="幼犬",en="Puppy",category="livestock",price=100,quantity=1},
    {id="chick",animal="chick",zh="小鸡",en="Chick",category="livestock",price=120,quantity=1},
    {id="calf",animal="calf",zh="牛犊",en="Calf",category="livestock",price=240,quantity=1},
    {id="queen_bee",animal="queen_bee",zh="女王蜂",en="Queen bee",category="livestock",price=480,quantity=1},
    {id="dragon_egg",animal="dragon_egg",zh="龙蛋",en="Dragon egg",category="livestock",price=3000,quantity=1},
    {id="gel_pool",animal="gel_pool",zh="凝胶幼体",en="Gel hatchling",category="livestock",price=320,quantity=1},
}

for _,offer in ipairs(NHStormProducts.offers) do NHStore.shopGoods[#NHStore.shopGoods+1]=offer end

function NHStore.stockDoseSlot(state,subtype)
    for index,row in ipairs(state.warehouse) do
        if row.item.kind=="dose" and NHStore.acceptsDose(row.item,NHStore.doseDurability,subtype) then
            return row.slot or index,index
        end
    end
    if state.nextItemId<max_safe_integer then return NHStore.freeSlot(state,"warehouse",nil,"dose") end
end

function NHStore.canBuyGood(state,good)
    if good.resource then
        if (state.resources[good.resource] or 0)<good.quantity then return false,"Not enough hideout resources." end
        if good.yield.gold>NHStore.maxGold-state.bankGold then return false,"Piggy bank is full." end
        return true
    end
    if good.insurance then
        if not ew.rescueAllowed() then return false,"Entangled Worlds handles player death." end
        if state.insuranceActive then return false,"Already insured." end
        if (state.resources.arcane_scrap or 0)<good.scrap then return false,"Not enough arcane scrap." end
        return true
    end
    if good.animal then
        local slot,reason=NHLivestock.freePen(state,good.animal)
        if not slot then return false,reason end
        if state.bankGold<good.price then return false,"Not enough stored gold." end
        return true,slot
    end
    if state.bankGold<good.price then return false,"Not enough stored gold." end
    if good.material then
        local incoming={[good.material]=good.quantity}
        if not NHStore.canStockMaterials(state,incoming) then return false,"Material storage is full." end
        return true
    end
    local kind=good.item.kind
    if kind=="dose" then
        local slot,index=NHStore.stockDoseSlot(state,good.item.subtype)
        if slot then return true,slot,index and state.warehouse[index] end
        return false,"Supplies storage is full."
    end
    local stackSlot,index=NHStore.stackSlot(state,"warehouse",good.item)
    if index then return true,stackSlot,state.warehouse[index] end
    local slot=NHStore.freeSlot(state,"warehouse",nil,kind)
    if not slot or state.nextItemId>=max_safe_integer then return false,"Supplies storage is full." end
    return true,slot
end

function NHStore.stackUnits(item)
    if NHStormProducts.types[item.kind] then return NHStormProducts.count(item.count) end
    if NHIndustrialGoods.types[item.kind] then return NHIndustrialGoods.count(item.count) end
    if NHMedkits.capacity(item.kind) then return NHMedkits.charges(item) end
    if NHGuns.types[item.kind] then return NHGuns.rounds(item) end
    if NHLootBags.types[item.kind] or NHTurrets.types[item.kind] then return item.count or 1 end
    return NHFoods.bites(item)
end

function NHStore.mergeStack(target,source)
    local total=NHStore.stackUnits(target)+NHStore.stackUnits(source)
    if NHMedkits.capacity(target.kind) then NHMedkits.unpack(target,total)
    elseif NHGuns.types[target.kind] then NHGuns.unpack(target,total)
    elseif NHLootBags.types[target.kind] or NHTurrets.types[target.kind] or NHStormProducts.types[target.kind] or NHIndustrialGoods.types[target.kind] then target.count=total
    else NHFoods.setBites(target,total) end
end

function NHStore.stackSlot(state,container,item,preferred)
    local gun=NHGuns.types[item.kind]
    local medical=NHMedkits.capacity(item.kind)
    if not NHStore.stackUnits(item) or (container~="warehouse" and container~="safe" and container~="backpack" and container~="rig") then return end
    if container=="rig" and not NHRigPockets.accepts(item.kind) then return end
    local limit=NHStormProducts.types[item.kind] and NHStormProducts.stackLimit
        or (NHIndustrialGoods.types[item.kind] and NHIndustrialGoods.stackLimit) or 2147483647
    -- A paid four-round production order may already share its reserved slot
    -- with another former full gun. Both become partial after the capacity change.
    local order=state.order and state.order.output
    local reservedPheromone=container=="warehouse" and item.kind=="flare_gun" and order
        and order.item==item and preferred==order.slot
    local reservation=container=="warehouse" and order and order.item~=item and order
    for i,row in ipairs(state[container]) do
        local slot=row.slot or i
        if row.item.kind==item.kind and (not preferred or preferred==slot)
            and (not medical or NHMedkits.canCombine(item.kind,NHMedkits.charges(item),NHMedkits.charges(row.item)))
            and (not gun or reservedPheromone or NHGuns.canCombine(gun,item.remaining,row.item.remaining))
            and NHStore.stackUnits(row.item)+NHStore.stackUnits(item)<=(NHTurrets.types[item.kind] and NHTurrets.slotLimit(item.kind,slot,reservation) or limit) then
            return slot,i
        end
    end
end

local function stockItem(state,slot,item)
    table.insert(state.warehouse,{id=state.nextItemId,slot=slot,item=item})
    state.nextItemId=state.nextItemId+1
end

function NHStore.grantTestWallet(state)
    local slot=NHStore.freeSlot(state,"warehouse",nil,"card_wallet")
    if not slot then return false,"Equipment storage is full." end
    if state.nextItemId>=max_safe_integer then return false,"Item ID limit reached." end
    stockItem(state,slot,NHCardWallets.empty())
    return true
end

function NHStore.tradeMaterial(state,request,cycleId)
    if type(request)~="table" then return false,"Unknown material trade." end
    if request.mode=="buy" then
        return NHMaterials.buy(state,request.key,request.quantity,cycleId)
    elseif request.mode=="sell" then
        return NHMaterials.sell(state,request.key,request.quantity)
    end
    return false,"Unknown material trade."
end

function NHStore.tradeIndustrial(state,request)
    if type(request)~="table" then return false,"Invalid industrial trade." end
    if request.mode=="sell" then
        return NHIndustrialGoods.sell(state,request)
    elseif request.mode=="dismantle" then
        return NHIndustrialGoods.dismantle(state,request)
    elseif request.mode=="sell_all" then
        return NHIndustrialGoods.sellAll(state)
    end
    return false,"Invalid industrial trade."
end

local stormSellValues={
    storm_mercury=500,
    storm_mercury_pressure=25000,
    storm_mana=4500,
    storm_mana_pure=225000,
}

-- Live sell-value estimate of at-risk backpack assets ONLY:
--   - Excess carried materials above safeCap (at P_sell: 10g standard / 200g meta)
--   - Sellable items currently in state.backpack (industrial goods, vital pickups, storm products, supplies)
-- Strictly excludes Secure Case items and safeCap-protected materials.
function NHStore.backpackRiskValue(s)
    if not s then return 0 end
    local total=NHMaterials and NHMaterials.atRiskValue(s) or 0
    for _,rows in ipairs({s.backpack or {}, s.rig or {}}) do
        for _,row in ipairs(rows) do
            local item=row.item
            if item then
                if NHIndustrialGoods and NHIndustrialGoods.types[item.kind] then
                    total=total+NHIndustrialGoods.sellValue(item)
                elseif NHVitalPickups and NHVitalPickups.types[item.kind] then
                    total=total+NHVitalPickups.sellValue(item)
                elseif stormSellValues[item.kind] then
                    total=total+stormSellValues[item.kind]*(NHStormProducts.count(item.count) or 1)
                elseif NHPrimaryWeapons and NHPrimaryWeapons.chassis[item.kind] then
                    local q=NHPrimaryWeapons.salvageQuote(item)
                    if q then total=total+math.max(0,(q.sellValue or 0)-(q.goldFee or 0)) end
                elseif NHStore.supplyTrade then
                    local q=NHStore.supplyTrade.quote(item)
                    if q and q.allGold then total=total+q.allGold end
                end
            end
        end
    end
    return total
end

-- The request names the offer. Price, quantity and destination come from the
-- catalog and are checked on the same draft that pays and receives the goods.
function NHStore.buyGood(state,request,now)
    if type(request)~="table" then return false,"Unknown shop item." end
    local good
    for _,offer in ipairs(NHStore.shopGoods) do
        if offer.id==request.id then good=offer; break end
    end
    if not good then return false,"Unknown shop item." end
    local ready,slot,stack=NHStore.canBuyGood(state,good)
    if not ready then return false,slot end
    if good.resource then
        local paid,reason=NHStore.creditGold(state,good.yield.gold)
        if not paid then return false,reason end
        NHStore.deductStock(state.resources,{[good.resource]=good.quantity})
        return true
    end
    if good.animal then
        if request.pen~=nil and request.pen~=slot then return false,"Livestock collection changed." end
        if not NHLivestock.deliver(state,good.animal,slot,now) then return false,"Livestock collection changed." end
        return NHStore.spendGold(state,good.price)
    end
    if good.insurance then
        state.resources.arcane_scrap=state.resources.arcane_scrap-good.scrap
        state.insuranceSerial=(state.insuranceSerial or 0)+1
        state.insuranceActive=true
        return true
    end
    local paid,reason=NHStore.spendGold(state,good.price)
    if not paid then return false,reason end
    if good.material then
        state.materials[good.material]=(state.materials[good.material] or 0)+good.quantity
    elseif stack and good.item.kind=="dose" then
        stack.item={kind="dose",subtype=good.item.subtype,remaining=NHStore.doseDurability,count=(stack.item.count or 1)+1}
    elseif stack then
        NHStore.mergeStack(stack.item,good.item)
    else
        local item={}
        for key,value in pairs(good.item) do item[key]=value end
        stockItem(state,slot,item)
    end
    return true
end

-- Only recipe costs share these stocks. Stored materials and outputs keep their own IDs.
local gunpowderGroup={alternatives={"gunpowder_unstable","gunpowder"},labelZh="火药",labelEn="Gunpowder"}
local defaultIngredientGroups={gunpowder=gunpowderGroup,gunpowder_unstable=gunpowderGroup}
-- Construction and finished goods use physical supplies. Alchemy keeps the
-- material IDs of its reactions and returns, except for explicit substitutes.
local bulkSupplies={
    sand={alternatives={"sand","sandstone","sandstone_surface","sand_surface","sand_petrify","sand_blue"},
        labelZh="砂石",labelEn="Sand and sandstone"},
    soil={alternatives={"soil","soil_lush","soil_lush_dark"},labelZh="泥土",labelEn="Soil"},
    water={alternatives={"water","water_fading","water_temp"},labelZh="清水",labelEn="Fresh water"},
    slime={alternatives={"slime","slime_green","slime_yellow"},labelZh="黏液",labelEn="Slime"},
    blood={alternatives={"blood","blood_fading"},labelZh="血液",labelEn="Blood"},
}

function NHStore.ingredientSources(input,category)
    local group=input.alternatives and input or defaultIngredientGroups[input.name]
        or (category and category~="alchemy" and bulkSupplies[input.name]) or input
    return group.alternatives or {input.name},input.labelZh or group.labelZh,input.labelEn or group.labelEn
end

function NHStore.ingredientStock(state,input,category)
    local total=0
    for _,name in ipairs(NHStore.ingredientSources(input,category)) do
        total=total+math.min(state.materials[name] or 0,max_safe_integer-total)
    end
    return total
end

function NHStore.allocateIngredient(stock,sources,needed,payment)
    for _,name in ipairs(sources) do
        local allocated=payment[name] or 0
        local take=math.min(needed,(stock[name] or 0)-allocated)
        if take>0 then payment[name]=allocated+take end
        needed=needed-take
        if needed==0 then return true end
    end
    return false
end

-- If the preferred payment cannot free room, consuming the smallest stocks
-- first clears the most alternative type slots for a given ingredient amount.
local function smallestFirst(stock,sources,payment)
    local sorted,priority={},{}
    for i,name in ipairs(sources) do sorted[i],priority[name]=name,i end
    table.sort(sorted,function(a,b)
        local left=(stock[a] or 0)-(payment[a] or 0)
        local right=(stock[b] or 0)-(payment[b] or 0)
        if left==right then return priority[a]<priority[b] end
        return left<right
    end)
    return sorted
end

local function batchPayment(stock,recipe,held,freeSlots)
    local payment,alternative={},false
    for name,amount in pairs(held or {}) do payment[name]=amount end
    for _,input in ipairs(recipe.inputs) do
        local sources=NHStore.ingredientSources(input,recipe.category)
        if #sources>1 then
            alternative=true
            if freeSlots then sources=smallestFirst(stock,sources,payment) end
        end
        if not NHStore.allocateIngredient(stock,sources,input.amount,payment) then return nil end
    end
    return payment,alternative
end

function NHStore.warehouseIngredientCount(state,kind)
    local count,firstIndex,firstSlot,bestRank=0,nil,nil,nil
    local kit=NHMedkits.types[kind]
    for i,row in ipairs(state.warehouse) do
        local remaining=kit and NHMedkits.remaining(row.item)
        if row.item.kind==kind and (not kit or NHMedkits.validUses(kind,remaining)) then
            local quantity=row.item.count or 1
            count=count+quantity
            local slot=row.slot or i
            -- Use worn kits first. For bandages, finish the smallest bundle first.
            local rank=(remaining or 1)*8+math.min(quantity,7)
            if not bestRank or rank<bestRank or (rank==bestRank and slot<firstSlot) then
                firstIndex,firstSlot,bestRank=i,slot,rank
            end
        end
    end
    return count,firstIndex
end

function NHStore.canStartBatch(state,recipe)
    recipe=recipe or NHStore.recipe
    if recipe.facility and NHStore.level(state,recipe.facility)<(recipe.facilityLevel or 1) then return false,"Facility is locked." end
    if recipe.category=="spell" then
        local available,reason=NHStore.canRecraftSpell(recipe.item,state)
        if not available then return false,reason end
    end
    if state.order then return false,"Another order is active." end
    if recipe.goldCost and state.bankGold<recipe.goldCost then return false,"Not enough stored gold." end
    for key,amount in pairs(recipe.resources or {}) do
        if (state.resources[key] or 0)<amount then return false,"Not enough workshop resources." end
    end
    local delivery=recipe.materials
    local held
    if recipe.catalysts then
        delivery,held={},{}
        for name,amount in pairs(recipe.materials) do delivery[name]=amount end
        -- Remove the sample from available stock while the batch runs.
        -- The paid order records every particle owed, even after a reload.
        for _,sample in ipairs(recipe.catalysts) do
            if not NHStore.allocateIngredient(state.materials,{sample.name},sample.amount,held) then return false,"Missing catalyst." end
            delivery[sample.name]=(delivery[sample.name] or 0)+sample.amount
        end
    end
    local payment,alternative=batchPayment(state.materials,recipe,held)
    if not payment then return false,"Not enough bulk ingredients." end
    if recipe.emptyContainers and NHStore.emptyContainerCount(state)<recipe.emptyContainers then
        return false,"Not enough empty containers."
    end
    if recipe.item then
        local slot,ingredientIndex
        if recipe.storedIngredient then
            local count
            count,ingredientIndex=NHStore.warehouseIngredientCount(state,recipe.storedIngredient)
            if count==0 then return false,"Missing stored ingredient." end
            local row=state.warehouse[ingredientIndex]
            if (row.item.count or 1)==1 and NHStore.category(recipe.storedIngredient)==NHStore.category(recipe.item.kind) then
                slot=row.slot or ingredientIndex
            end
        end
        slot=slot or NHStore.stackSlot(state,"warehouse",recipe.item) or NHStore.freeSlot(state,"warehouse",nil,recipe.item.kind)
        if not slot then return false,"Product storage is full." end
        return true,slot,payment,nil,nil,ingredientIndex
    end
    if recipe.resourceYield then
        for key,amount in pairs(recipe.resourceYield) do
            if amount>NHStore.maxResourceAmount-(state.resources[key] or 0) then return false,"Resource storage is full." end
        end
        if not delivery then return true,nil,payment end
    end
    if NHStore.canStockMaterials(state,delivery,payment) then return true,nil,payment,delivery,held end
    if alternative then
        local swapped=batchPayment(state.materials,recipe,held,true)
        if swapped and NHStore.canStockMaterials(state,delivery,swapped) then return true,nil,swapped,delivery,held end
    end
    return false,"Material storage is full."
end

function NHStore.deductStock(stock,costs)
    for key,amount in pairs(costs) do
        local remaining=stock[key]-amount
        stock[key]=remaining>0 and remaining or nil
    end
end

function NHStore.startOrder(state,id)
    local recipe=findRecipe(id or "stable")
    if not recipe then return false,"Unknown recipe." end
    local ready,slot,payment,delivery,held,ingredientIndex=NHStore.canStartBatch(state,recipe)
    if not ready then return false,slot end
    if recipe.emptyContainers then
        local ok,reason=NHStore.spendEmptyContainers(state,recipe.emptyContainers)
        if not ok then return false,reason end
    end
    if recipe.goldCost then
        local ok,reason=NHStore.spendGold(state,recipe.goldCost)
        if not ok then return false,reason end
    end
    -- The paid order owns its item, including a spell's nested native card fields.
    local output={item=recipe.item and decode(encode(recipe.item)),slot=slot,materials=delivery,resources=recipe.resourceYield}
    if ingredientIndex then
        local item=state.warehouse[ingredientIndex].item
        if (item.count or 1)>1 then
            item.count=item.count-1
            if NHMedkits.capacity(item.kind) then item.remaining=NHMedkits.capacity(item.kind) end
        else table.remove(state.warehouse,ingredientIndex) end
    end
    NHStore.deductStock(state.materials,payment)
    if recipe.resources then NHStore.deductStock(state.resources,recipe.resources) end
    state.order={id=state.finished+1,recipe=recipe.id,progress=0,required=NHStore.productionFrames(recipe),output=output,catalysts=held}
    return true
end

function NHStore.containerSalvageMaterial(item)
    if type(item)=="table" and (item.variant=="powder_stash" or tostring(item.icon or ""):find("material_pouch",1,true)) then
        return "mat_resin"
    end
    return "mat_ceramic"
end

function NHStore.containerSalvageYields(state,item,mode)
    if type(item)~="table" or item.kind~="potion" then return nil end
    local ok
    if mode=="store_contents" then ok=NHPotion.isMaterialContainer(item)
    elseif mode==nil or mode=="scrap" then ok=NHPotion.isEmptyContainer(item) end
    if not ok then return nil end
    local matKey=NHStore.containerSalvageMaterial(item)
    local cur=(state and state.containerSalvageProgress) or 0
    local nextRaw=cur+1
    local bonus=math.floor(nextRaw/NHStore.containerSalvageStep)
    local nextProgress=nextRaw%NHStore.containerSalvageStep
    local yields={[matKey]=NHStore.containerSalvageYield}
    if bonus>0 then yields.container_scrap=bonus end
    return yields,nextProgress,matKey,bonus
end

function NHStore.salvageYield(item,mode)
    if mode=="store_contents" then
        if NHPotion.isMaterialContainer(item) then
            return NHStore.containerSalvageYield,NHStore.containerSalvageMaterial(item)
        end
        return
    end
    if mode~=nil and mode~="scrap" and mode~="essence" then return end
    if item.kind=="spell" then
        local card=item.card
        if type(card)~="table" then return end
        local amount=card.stack or 1
        if not whole(amount) or amount<1 then return end
        if mode=="essence" then
            local resource=NHEssences.byAction[card.id]
            if not resource then return end
            local perCard=NHEssences.values[card.id]
            return amount*perCard,resource
        end
        return amount,"arcane_scrap"
    end
    if mode=="essence" then return end
    -- Single-resource callers use the primary body material; full wand salvage uses wandSalvageYields.
    if item.kind=="wand" then
        local body=NHWandSalvage.bodyYields(item)
        return body.mat_metal or 1,"mat_metal"
    end
    if item.kind=="potion" and NHPotion.isEmptyContainer(item) then
        return NHStore.containerSalvageYield,NHStore.containerSalvageMaterial(item)
    end
end

function NHStore.quickIncompatibleMode(item,state)
    if item.kind~="spell" or not NHSpellCompat then return end
    local issues=NHSpellCompat.inspect(item)
    if not issues then return end
    if #issues.missing==0 and NHStore.canRecraftSpell(item,state) then return "essence",issues end
    return "scrap",issues
end

function NHStore.storedWandCards(item)
    if item.discovery then
        -- Old dragon rewards restore the deck from their preset.
        local preset=NHDragonLoot.wandItem(item.discovery)
        if not preset then return nil,"Unknown dragon nest wand." end
        return preset.cards
    end
    return item.cards
end

function NHStore.wandSalvageYields(item)
    if item.kind~="wand" then return nil,"Unsupported salvage item." end
    local cards,err=NHStore.storedWandCards(item)
    if err then return nil,err end
    local yields=NHWandSalvage.bodyYields(item)
    if cards==nil then return yields end
    if type(cards)~="table" then return nil,"Invalid stored wand deck." end
    for slot,card in pairs(cards) do
        if not whole(slot) or slot<1 or type(card)~="table" or type(card.id)~="string" or card.id=="" then
            return nil,"Invalid stored wand deck."
        end
        local count=card.stack or 1
        if not whole(count) or count==0 then return nil,"Invalid stored wand deck." end
        local resource,perCard="arcane_scrap",1
        local family=NHEssences.byAction[card.id]
        if family then
            local present=NHSpellCompat and NHSpellCompat.present(card.id)
            if present==nil then return nil,"Spell catalog is not ready." end
            if present then resource,perCard=family,NHEssences.values[card.id] end
        end
        local accumulated=yields[resource] or 0
        if count>math.floor((max_safe_integer-accumulated)/perCard) then return nil,"Resource storage is full." end
        yields[resource]=accumulated+count*perCard
    end
    return yields
end

function NHStore.canReceiveSalvage(state,yields)
    for resource,amount in pairs(yields) do
        if amount>max_safe_integer-(state.resources[resource] or 0) then return false end
    end
    return true
end

function NHStore.salvage(state,request)
    if NHStore.level(state,"salvage")==0 then return false,"Facility is locked." end
    local index=NHStore.slotIndex(state,"warehouse",request.slot,request.kind)
    local row=index and state.warehouse[index]
    if not row or row.id~=request.id or row.item.kind~=request.kind then return false,"Inventory slot changed." end
    local mode=request.mode
    if (request.revision~=nil and request.revision~=state.revision)
        or (not row.id and not request.revision and (mode=="wand_contents" or mode=="quick_incompatible")) then
        return false,"Inventory slot changed."
    end
    if row.item.kind=="wand" and (mode==nil or mode=="scrap" or mode=="wand_contents") then
        local yields,err=NHStore.wandSalvageYields(row.item)
        if not yields then return false,err end
        if not NHStore.canReceiveSalvage(state,yields) then return false,"Resource storage is full." end
        table.remove(state.warehouse,index)
        for resource,amount in pairs(yields) do state.resources[resource]=(state.resources[resource] or 0)+amount end
        return true
    end
    if NHPrimaryWeapons.chassis[row.item.kind] and (mode==nil or mode=="primary" or mode=="scrap") then
        return NHStore.salvagePrimary(state,request)
    end
    if row.item.kind=="potion" and (mode==nil or mode=="scrap" or mode=="store_contents") then
        local yields,nextProgress,_,bonus=NHStore.containerSalvageYields(state,row.item,mode)
        if not yields then
            if mode~=nil and mode~="scrap" and mode~="store_contents" then return false,"Invalid salvage mode." end
            return false,"Only empty containers can be dismantled."
        end
        if not NHStore.canReceiveSalvage(state,yields) then return false,"Resource storage is full." end
        if mode=="store_contents" then
            local ok,err=NHPotion.storeContents(state,row.item)
            if not ok then return false,err end
        end
        table.remove(state.warehouse,index)
        for resource,amount in pairs(yields) do state.resources[resource]=(state.resources[resource] or 0)+amount end
        state.containerSalvageProgress=nextProgress>0 and nextProgress or nil
        return true,bonus>0 and "matrix_bonus" or nil
    end
    if mode=="quick_incompatible" then
        local expected=request.expected
        local resolved,issues=NHStore.quickIncompatibleMode(row.item,state)
        if not resolved or (expected and (type(expected)~="table" or type(expected.missing)~="table"
            or type(expected.changed)~="table" or expected.missing[1]~=issues.missing[1]
            or expected.changed[1]~=issues.changed[1])) then
            return false,"Spell compatibility has changed. Reopen this item."
        end
        mode=resolved
    end
    if mode=="quick_essence" then
        if NHSpellCompat and (not NHSpellCompat.ready() or NHSpellCompat.inspect(row.item)) then
            return false,"Spell compatibility has changed. Reopen this item."
        end
        if not NHStore.canRecraftSpell(row.item,state) then return false,"Spell recipe unavailable." end
        mode="essence"
    end
    local amount,resource=NHStore.salvageYield(row.item,mode)
    if not amount then
        if request.mode=="essence" then return false,"No essence for this spell." end
        if request.mode~=nil and request.mode~="scrap" then return false,"Invalid salvage mode." end
        return false,row.item.kind=="potion" and "Only empty containers can be dismantled." or "Unsupported salvage item."
    end
    local stock=state.resources[resource] or 0
    if amount>NHStore.maxResourceAmount-stock then return false,"Resource storage is full." end
    if request.mode=="store_contents" then
        local ok,err=NHPotion.storeContents(state,row.item)
        if not ok then return false,err end
    end
    table.remove(state.warehouse,index)
    state.resources[resource]=stock+amount
    return true
end

-- The caller submits the absolute progress for this order, so retrying a save
-- cannot award the same elapsed frames again. The checkpoint receipt and the
-- output are committed with the order in the same detached profile.
function NHStore.advanceProduction(state,request)
    local order=state.order
    if request.run~=state.runSerial or request.run<=state.closedThrough
        or request.orderId~=(order and order.id or false) then return false,false end
    local key=request.checkpoint
    local target=request.progress or 0
    if not whole(target) or (key~=nil and (type(key)~="string" or key=="")) then return false,false end
    local firstVisit=key~=nil and not state.checkpoints[key]
    if firstVisit then state.checkpoints[key]=true end
    if not order then return firstVisit,false end
    local progress=math.max(target,order.progress)
    if firstVisit then progress=progress+NHStore.checkpointFrames end
    if progress==order.progress then return false,false end
    if progress<order.required then
        order.progress=progress
        return true,false
    end
    local output=order.output
    if output.item and output.item.kind=="pouch" then
        NHPouches.create(state,"warehouse",output.slot,0,output.item.tier)
    elseif output.item and output.item.kind=="card_wallet" then
        stockItem(state,output.slot,NHCardWallets.empty(output.item.tier))
    elseif output.item then
        local _,index=NHStore.stackSlot(state,"warehouse",output.item,output.slot)
        if index then
            local item=state.warehouse[index].item
            NHStore.mergeStack(item,output.item)
        else stockItem(state,output.slot,output.item) end
    else
        for name,amount in pairs(output.materials or {}) do state.materials[name]=(state.materials[name] or 0)+amount end
        for name,amount in pairs(output.resources or {}) do state.resources[name]=(state.resources[name] or 0)+amount end
    end
    state.order=false
    state.finished=state.finished+1
    return true,true
end

-- Current workshop actions settle payment and delivery in one profile transaction.
-- Retain startOrder/advanceProduction for older saves with already-paid orders.
function NHStore.craft(state,id)
    if state.runSerial<=state.closedThrough then return false,"The run is closed." end
    local ok,reason=NHStore.startOrder(state,id)
    if not ok then return false,reason end
    local changed,done=NHStore.advanceProduction(state,{run=state.runSerial,
        orderId=state.order.id,progress=state.order.required})
    return changed and done
end

-- Gunsmith procedural primary weapon forging (instant atomic deduction & delivery).
function NHStore.craftPrimary(state,request)
    if state.runSerial<=state.closedThrough then return false,"The run is closed." end
    if type(request)~="table" or not NHPrimaryWeapons.chassis[request.kind] then
        return false,"Unknown primary weapon chassis."
    end
    local stationLv=NHStore.level(state,"grenade")
    if stationLv<1 then return false,"Facility is locked." end
    local build=NHPrimaryWeapons.normalizeBuild(request.build)
    local okBuild,buildErr=NHPrimaryWeapons.canBuildAtLevel(build,stationLv)
    if not okBuild then return false,buildErr end
    local resCost=NHPrimaryWeapons.buildCost(request.kind,build)
    for k,qty in pairs(resCost or {}) do
        if (state.resources[k] or 0)<qty then return false,"Not enough workshop resources." end
    end
    local slot=NHStore.freeSlot(state,"warehouse",nil,request.kind)
    if not slot then return false,"Product storage is full." end
    if state.nextItemId>=max_safe_integer then return false,"Item ID limit reached." end
    NHStore.deductStock(state.resources,resCost)
    local item=NHPrimaryWeapons.item(request.kind,build)
    stockItem(state,slot,item)
    return true,slot,item
end

-- Lossless primary weapon salvage gated by Salvage Bench (5% material sell-value gold fee -> 100% refund).
function NHStore.salvagePrimary(state,request)
    if NHStore.level(state,"salvage")==0 then return false,"Facility is locked." end
    if type(request)~="table" or not NHPrimaryWeapons.chassis[request.kind] then
        return false,"Unsupported salvage item."
    end
    local index=NHStore.slotIndex(state,"warehouse",request.slot,request.kind)
    local row=index and state.warehouse[index]
    if not row or row.id~=request.id or row.item.kind~=request.kind then return false,"Inventory slot changed." end
    if request.revision~=nil and request.revision~=state.revision then return false,"Inventory slot changed." end
    local quote=NHPrimaryWeapons.salvageQuote(row.item)
    if not quote then return false,"Unsupported salvage item." end
    if state.bankGold<quote.goldFee then return false,"Not enough stored gold." end
    if not NHStore.canReceiveSalvage(state,quote.resources) then return false,"Resource storage is full." end
    local paid,payErr=NHStore.spendGold(state,quote.goldFee)
    if not paid then return false,payErr end
    table.remove(state.warehouse,index)
    for resource,amount in pairs(quote.resources) do
        state.resources[resource]=(state.resources[resource] or 0)+amount
    end
    return true,quote
end

-- Mech Hangar transactional entry points (run inside NHStore.commit drafts).
function NHStore.mechUnlock(state,partId)
    if state.runSerial<=state.closedThrough then return false,"The run is closed." end
    return NHMechState.unlockBlueprint(state,partId)
end

function NHStore.mechCraft(state,partId,qty)
    if state.runSerial<=state.closedThrough then return false,"The run is closed." end
    return NHMechState.craftPart(state,partId,qty)
end

function NHStore.mechSetDraft(state,slot,partId)
    if state.runSerial<=state.closedThrough then return false,"The run is closed." end
    return NHMechState.setDraftSlot(state,slot,partId)
end

function NHStore.mechRepairGold(state)
    if state.runSerial<=state.closedThrough then return false,"The run is closed." end
    return NHMechState.repairWithGold(state)
end

function NHStore.mechRepairLogistics(state)
    if state.runSerial<=state.closedThrough then return false,"The run is closed." end
    return NHMechState.emergencyRepairWithLogistics(state)
end

function NHStore.mechRetire(state)
    if state.runSerial<=state.closedThrough then return false,"The run is closed." end
    return NHMechState.retireActive(state)
end

function NHStore.mechPrepareSummon(state,options)
    if state.runSerial<=state.closedThrough then return false,"The run is closed." end
    return NHMechState.prepareSummon(state,options)
end
