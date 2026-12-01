-- The EW VM owns the connection and its grants. Some CrossCall wrappers
-- discard return values, so read the result of this exact synchronous call.
local B={}
local reply="nh_ew.beacon_reply"
local function call(action,room,world,site,plan)
    if not CrossCall or not room then return end
    -- EW only nominates existing floors. A shelf-only offer can still query
    -- a previously chosen site without requesting a material write.
    local packed=plan and not plan.platform and ("%d,%d"):format(plan.x,plan.y) or ""
    GlobalsSetValue(reply,"")
    CrossCall("ew_hideout_beacon",room,world,site,action,packed)
    local mode,x,y=GlobalsGetValue(reply,""):match("^(%a+)|(-?%d+),(-?%d+)$")
    if mode=="done" or mode=="build" then
        return mode,{x=tonumber(x),y=tonumber(y)}
    end
end
function B.request(room,world,site,plan) return call("ask",room,world,site,plan) end
function B.complete(room,world,site,plan) call("built",room,world,site,plan) end
function B.release(room,world,site,plan) call("reject",room,world,site,plan) end
return B
