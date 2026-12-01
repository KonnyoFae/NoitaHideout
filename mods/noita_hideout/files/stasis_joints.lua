-- PhysicsSetStatic only stops the main body of jointed enemies. Match the
-- other pieces to their own saved poses without taking ownership of an
-- external body on the far side of a joint.
local M={}
local tag="nh_stasis_joint_pose"
local kinds={"PhysicsBodyComponent","PhysicsBody2Component"}
local lastFrame=-1
local current,previous={},{}

local function owned(entity)
    local bodies={}
    for _,kind in ipairs(kinds) do
        for _,c in ipairs(EntityGetComponentIncludingDisabled(entity,kind) or {}) do
            if ComponentGetIsEnabled(c) and not ComponentGetValue2(c,"is_static") then
                for _,id in ipairs(PhysicsBodyIDGetFromEntity(entity,c) or {}) do
                    local x,y,r,vx,vy,spin=PhysicsBodyIDGetTransform(id)
                    if x then bodies[tostring(id)]={id=id,x=x,y=y,r=r,vx=vx,vy=vy,spin=spin} end
                end
            end
        end
    end
    return bodies
end

local function remember(entity,body)
    return EntityAddComponent2(entity,"VariableStorageComponent",{_tags=tag,name=tostring(body.id),
        value_string=table.concat({body.x,body.y,body.r,body.vx,body.vy,body.spin},",")})
end

function M.update(entity,releasing)
    local records=EntityGetComponentIncludingDisabled(entity,"VariableStorageComponent",tag) or {}
    if releasing and #records==0 then return end
    local bodies=owned(entity)
    if not releasing and #records>0 and not next(bodies) then return true end -- physics still initializing after load
    if not releasing and #records==0 then
        local first=next(bodies)
        if not first or not next(bodies,first) then return false end
    end
    local frame=GameGetFrameNum()
    if frame~=lastFrame then
        previous=frame==lastFrame+1 and current or {}
        current={}
        lastFrame=frame
    end
    -- IDs can change across a reload. Reserve all exact matches first, then
    -- rebind unmatched records only to a nearby piece of this same entity.
    local unmatched={}
    local function bind(slot,body)
        local key=tostring(body.id)
        bodies[key]=nil
        if releasing then
            PhysicsBodyIDSetTransform(body.id,body.x,body.y,body.r,slot.vx,slot.vy,slot.spin)
        else
            current[slot.c]=body.id
            if ComponentGetValue2(slot.c,"name")~=key then ComponentSetValue2(slot.c,"name",key) end
            PhysicsBodyIDSetTransform(body.id,slot.x,slot.y,slot.r,0,0,0)
        end
    end
    for _,c in ipairs(records) do
        local x,y,r,vx,vy,spin=ComponentGetValue2(c,"value_string"):match("^([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+)$")
        if spin then
            local slot={c=c,x=tonumber(x),y=tonumber(y),r=tonumber(r),vx=tonumber(vx),vy=tonumber(vy),spin=tonumber(spin)}
            local body=bodies[ComponentGetValue2(c,"name")]
            if body and (current[c]==body.id or previous[c]==body.id or (body.x-slot.x)^2+(body.y-slot.y)^2<=0.1^2) then bind(slot,body)
            else unmatched[#unmatched+1]=slot end
        end
    end
    for _,slot in ipairs(unmatched) do
        local closest,best=nil,0.1^2 -- Box2D units, not world pixels.
        for _,body in pairs(bodies) do
            local d=(slot.x-body.x)^2+(slot.y-body.y)^2
            if d<=best then closest,best=body,d end
        end
        if closest then bind(slot,closest)
        elseif not releasing then EntityRemoveComponent(entity,slot.c) end
    end
    if releasing then
        for _,c in ipairs(records) do EntityRemoveComponent(entity,c) end
    else
        for _,body in pairs(bodies) do
            local c=remember(entity,body)
            if c and c~=0 then
                current[c]=body.id
                PhysicsBodyIDSetTransform(body.id,body.x,body.y,body.r,0,0,0)
            end
        end
    end
    return true
end
return M
