-- Storage observations must not imply a disk flush, mutate settings, or make
-- a successfully published transaction fail because its extra marker failed.
local settings,flags,calls,blocked,markerFailure
local root="mods/noita_hideout/files/"
local marker="noita_hideout_profile_1_committed_v1"
local function installApis()
    function ModSettingGet(key) calls.read=calls.read+1;return settings[key] end
    function ModSettingSet(key,value)
        calls.write=calls.write+1
        if key==blocked then error("injected setting failure") end
        settings[key]=value
    end
    function HasFlagPersistent(key) calls.flagRead=calls.flagRead+1;return flags[key]==true end
    function AddFlagPersistent(key)
        calls.flagWrite=calls.flagWrite+1
        if key:find("_committed_v1",1,true) and markerFailure then
            if markerFailure=="after" then flags[key]=true end
            error("injected marker failure")
        end
        flags[key]=true
    end
end
local function reset()
    settings,flags,calls,blocked,markerFailure={},{},{read=0,write=0,flagRead=0,flagWrite=0},nil,nil
    installApis()
    dofile(root.."store.lua")
end
local function clone(t)
    local result={}
    for k,v in pairs(t) do result[k]=type(v)=="table" and clone(v) or v end
    return result
end
local function equal(a,b)
    for k,v in pairs(a) do
        if type(v)=="table" then assert(type(b[k])=="table");equal(v,b[k]) else assert(b[k]==v,tostring(k)) end
    end
    for k in pairs(b) do assert(a[k]~=nil,tostring(k)) end
end
local function load() return assert(NHStore.load()) end
local function save(s) assert(NHStore.commit(s));return load() end
local function committed()
    local s=load()
    s.bankGold=321
    s.materials.water=20
    s.warehouse={{slot=1,id=s.nextItemId,item={kind="potion",name="kept",materials={water=10}}}}
    s.nextItemId=s.nextItemId+1
    s=save(s)
    s.bankGold=456
    return save(s)
end

reset()
local untouched=clone(calls)
assert(NHStore.health().state=="unobserved")
equal(calls,untouched)
local s=load()
local h=NHStore.health()
assert(h.state=="new" and h.profile==1 and h.revision==0 and h.payload_bytes==0)
assert(h.free_bytes==h.max_bytes and h.marker=="unmarked" and not flags[marker])
s=committed()
h=NHStore.health()
assert(h.state=="ready" and h.revision==2 and h.marker=="verified" and flags[marker])
assert(h.slots.a.valid and h.slots.a.revision==1 and not h.slots.a.committed)
assert(h.slots.b.valid and h.slots.b.revision==2 and h.slots.b.committed)
local payload=settings["noita_hideout.p1_b"]:match("^NH1:%d+:(.*)$")
assert(h.payload_bytes==#payload and h.reserve_bytes==0 and h.free_bytes==h.max_bytes-#payload)
local settingsBefore,flagsBefore,callsBefore=clone(settings),clone(flags),clone(calls)
h.slots.b.valid=false;h.last_error={kind="fake"};h.payload_bytes=1
assert(NHStore.health().slots.b.valid and NHStore.health().last_error==nil)
-- A UI health query must remain safe even if all game APIs are unavailable.
function ModSettingGet() error("health read settings") end
function ModSettingSet() error("health wrote settings") end
function HasFlagPersistent() error("health read flags") end
function AddFlagPersistent() error("health wrote flags") end
assert(NHStore.health().payload_bytes==#payload)
equal(settings,settingsBefore);equal(flags,flagsBefore);equal(calls,callsBefore)
installApis()

-- An old NH1 profile is enrolled without rewriting any existing setting.
flags[marker]=nil
settingsBefore=clone(settings)
local writes=calls.write
dofile(root.."store.lua")
s=load()
assert(s.bankGold==456 and s.materials.water==20 and s.warehouse[1].item.name=="kept")
assert(flags[marker] and NHStore.health().marker=="verified" and calls.write==writes)
equal(settings,settingsBefore)

-- Once enrolled, losing every pN key must never create a fresh warehouse.
settings["noita_hideout.p1_a"],settings["noita_hideout.p1_b"],settings["noita_hideout.p1_revision"]=nil,nil,nil
settingsBefore,flagsBefore=clone(settings),clone(flags)
local absent,why=NHStore.load()
assert(not absent and why:find("Committed hideout data missing",1,true))
h=NHStore.health()
assert(h.state=="error" and h.last_error.kind=="missing" and not h.slots.a.present and not h.slots.b.present)
equal(settings,settingsBefore);equal(flags,flagsBefore)
assert(not NHStore.commit(s));equal(settings,settingsBefore)

reset();s=committed()
settings["noita_hideout.p1_revision"]=0
assert(not NHStore.load() and NHStore.health().last_error.kind=="missing")
settings["noita_hideout.p1_revision"]=2
settings["noita_hideout.p1_b"]="bad current snapshot"
assert(not NHStore.load())
h=NHStore.health()
assert(h.last_error.kind=="corrupt" and h.slots.a.valid and not h.slots.b.valid)
assert(not h.slots.a.committed) -- The valid older copy is never silently adopted.

-- A first attempt interrupted before the head is published is still empty.
reset();s=load();s.bankGold=10
blocked="noita_hideout.p1_revision"
assert(not NHStore.commit(s) and not flags[marker])
h=NHStore.health();assert(h.last_error.kind=="readback" and h.last_error.stage=="initialize_head")
blocked=nil
s=load();assert(s.revision==0 and s.bankGold==0)
-- Once the zero head exists, an unpublished complete snapshot remains staged.
settings["noita_hideout.p1_revision"]=0
s.bankGold=11;blocked="noita_hideout.p1_revision"
assert(not NHStore.commit(s) and not flags[marker])
h=NHStore.health()
assert(h.last_error.stage=="publish_head" and h.slots.a.valid and not h.slots.a.committed)
blocked=nil
assert(load().revision==0 and load().bankGold==0)

-- Marker errors happen after the commit boundary and cannot undo delivery.
reset();s=load();s.bankGold=77;markerFailure="before"
assert(NHStore.commit(s) and s.revision==1 and settings["noita_hideout.p1_revision"]==1)
h=NHStore.health()
assert(h.state=="ready" and h.marker=="warning" and h.warning.kind=="marker" and not h.last_error)
assert(not flags[marker])
markerFailure=nil
s=load()
assert(s.bankGold==77 and s.revision==1 and flags[marker])
assert(NHStore.health().marker=="verified" and NHStore.health().warning==nil)
reset();s=load();markerFailure="after"
assert(NHStore.commit(s) and flags[marker] and NHStore.health().marker=="verified")

-- Report the current committed payload, not an oversized rejected draft.
reset();s=committed();h=NHStore.health()
local oldBytes,oldRevision=h.payload_bytes,h.revision
s.warehouse[1].item.name=string.rep("x",1024*1024)
settingsBefore=clone(settings)
assert(not NHStore.commit(s))
h=NHStore.health()
assert(h.last_error.kind=="capacity" and h.last_error.stage=="encode")
assert(h.payload_bytes==oldBytes and h.revision==oldRevision)
equal(settings,settingsBefore)
s=load()
s.ewActive="ROOM_A"
s.ewDepositPending={world="ROOM_A",issuer="PLAYER1",tx="2",phase="cancel",keys={"g/123"},reserved=true}
s=save(s)
h=NHStore.health()
assert(h.reserve_bytes==768 and h.free_bytes==h.max_bytes-h.payload_bytes-768)
-- Freeing stored content stays possible while reserved settlement space exists.
s.warehouse={};s=save(s)
assert(NHStore.health().payload_bytes<h.payload_bytes and s.ewDepositPending.reserved)

print("Storage health: read-only observations, NH1 enrollment, missing-data lock, staged writes, marker failures and capacity passed.")
