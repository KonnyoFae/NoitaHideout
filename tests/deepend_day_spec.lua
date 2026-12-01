local file="mods/noita_hideout/files/deepend_day.lua"
local challenge="data/scripts/buildings/workshop_trigger_check_stats.lua"
local stamp="DEEP_END_MOD_INITIALIZED_ONLY_ONCE"
local offset="noita_hideout.deepend_day_offset"
local source,world,state,config,globals
local writes,patches=0,0
local formula="local adjusted_time = time_total * tc_factor / time_speed"
local fixture=[[
function DEEP_END_speed_run_bonus( x, y, better ) end
return function(time_total,tc_factor,time_speed)
]]..formula.."\nreturn adjusted_time end"
-- The upstream body reads both fields; include its exact field names here.
fixture="-- reads time_total and time_dt from the WorldStateComponent\n"..fixture
function ModTextFileGetContent(path) assert(path==challenge); return source end
function ModTextFileSetContent(path,body) assert(path==challenge); patches=patches+1; source=body end
function GameGetWorldStateEntity() return world end
function EntityGetFirstComponentIncludingDisabled(e,kind) assert(e==world and kind=="WorldStateComponent"); return state end
function ComponentGetValue2(s,key) assert(s==state); return s[key] end
function ComponentSetValue2(s,key,v) assert(s==state and key=="time_dt"); writes=writes+1; s[key]=v end
function GlobalsGetValue(key,default) return globals[key] or default end
function GlobalsSetValue(key,value) assert(key==offset); globals[key]=value end
function ModSettingGet(key) assert(key=="DEEP_END.TIME"); return config end
local function reset(rate,total,speed,script)
    world,state,config,globals=1,{time_dt=rate,time_total=total,time=0.608812,fog_target_extra=0.3},speed,{}
    writes,patches,source=0,0,script or fixture
    return dofile(file)
end

local day=reset(240,1504.49,"240")
day.patchRewards(); day.patchRewards()
assert(patches==1)
assert(not day.update() and writes==0)
globals[stamp]="oh yeah"
local savedState=state
world=0
assert(not day.update())
world,state=1,nil
assert(not day.update())
state=savedState
local adjusted=assert(loadstring(source))()
assert(adjusted(state.time_total,100,state.time_dt)==state.time_total*100/240)
assert(day.update() and writes==1 and state.time_dt==1 and state.time==0.608812 and state.time_total==1504.49 and state.fog_target_extra==0.3)
local oldTime=1504.49/240
assert(math.abs(adjusted(state.time_total,100,1)-oldTime*100)<1e-9)
state.time_total=state.time_total+2
assert(math.abs(adjusted(state.time_total,100,1)-(oldTime+2)*100)<1e-9)
-- Continuing after another mod deliberately changes the rate doesn't reapply
-- the correction or replace the saved offset.
local savedOffset=globals[offset]
state.time_dt=240
day=dofile(file); day.patchRewards()
assert(day.update() and state.time_dt==240 and globals[offset]==savedOffset and writes==1)

for _,case in ipairs({{0,240},{0.5,240},{1,1},{12,240},{75,"bad"}}) do
    day=reset(case[1],183,case[2])
    globals[stamp]="yes"
    day.patchRewards()
    assert(day.update() and writes==0 and state.time_dt==case[1] and not globals[offset])
end
-- Deepend clamps the new-game setting and writes it through a float.
for _,case in ipairs({{600,700},{2.76999998,"2.77"}}) do
    day=reset(case[1],0,case[2]); globals[stamp]="yes"; day.patchRewards()
    assert(day.update() and state.time_dt==1 and tonumber(globals[offset])==0)
end

local alternatives={
    "-- foreign stats module reads time_total/time_dt\nreturn nil",
    fixture.."\n-- "..formula,
    (fixture:gsub("time_total %* tc_factor","(time_total + 42) * tc_factor")),
}
-- Test both mod orders: the unknown challenge is final regardless of whether
-- a foreign writer supplied it before or after our content patch.
for _,script in ipairs(alternatives) do
    for _,late in ipairs({false,true}) do
        day=reset(240,16,240,late and fixture or script)
        day.patchRewards()
        if late then source=script end
        globals[stamp]="yes"
        assert(day.update() and writes==0 and not globals[offset] and source==script)
    end
end
-- A replacement without the Deepend speedrun calculation needs no adjustment.
day=reset(240,12,240,"return true"); day.patchRewards(); globals[stamp]="yes"
assert(day.update() and patches==0 and state.time_dt==1)

local installed=os.getenv("NH_TEST_DEEPEND_STATS")
if installed then
    local f=assert(io.open(installed,"rb")); local original=f:read("*a"); f:close()
    day=reset(240,1504.49,240,original); day.patchRewards(); day.patchRewards()
    assert(patches==1 and assert(loadstring(source)))
    globals[stamp]="oh yeah"; assert(day.update() and state.time_dt==1)
    local migrated=assert(source:match("local adjusted_time = ([^\r\n]+)"))
    adjusted=assert(loadstring("return function(time_total,tc_factor,time_speed) return "..migrated.." end"))()
    assert(math.abs(adjusted(1504.49,100,1)-oldTime*100)<1e-9)
end
print("Deepend daylight: spawn order, continued worlds, endings, foreign rates and Holy Mountain challenge time passed.")
