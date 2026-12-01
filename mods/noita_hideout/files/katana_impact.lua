-- Find dynamic Box2D bodies by their occupied area, including a crate or
-- loose chunk whose origin lies outside the blade. Ignore solid terrain.
local M={}

local function sample(shape,seen,contacts)
    local dx,dy=shape.x2-shape.x1,shape.y2-shape.y1
    local square=dx*dx+dy*dy
    local radius=shape.width*0.5
    local function visit(left,top,right,bottom)
        local x,y=(left+right)*0.5,(top+bottom)*0.5
        local t=square>0 and math.max(0,math.min(1,((x-shape.x1)*dx+(y-shape.y1)*dy)/square)) or 0
        local width,height=right-left,bottom-top
        local half=math.sqrt(width*width+height*height)*0.5
        local distance=math.sqrt((shape.x1+t*dx-x)^2+(shape.y1+t*dy-y)^2)
        if distance>radius+half then return end
        local bodies=PhysicsBodyIDQueryBodies(left,top,right,bottom,false) or {}
        local inside=distance+half<=radius or half<=0.5
        for _,body in ipairs(bodies) do
            if not seen[body] and not contacts[body] then
                if inside then
                    local bx,by=PhysicsBodyIDGetWorldCenter(body)
                    if bx then
                        bx,by=PhysicsPosToGamePos(bx,by)
                        contacts[body]={x=math.max(left,math.min(right,bx)),y=math.max(top,math.min(bottom,by))}
                    end
                else
                    if width>height then
                        visit(left,top,x,bottom)
                        visit(x,top,right,bottom)
                    else
                        visit(left,top,right,y)
                        visit(left,y,right,bottom)
                    end
                    return
                end
            end
        end
    end
    visit(math.min(shape.x1,shape.x2)-radius,math.min(shape.y1,shape.y2)-radius,
        math.max(shape.x1,shape.x2)+radius,math.max(shape.y1,shape.y2)+radius)
end

function M.direction(nx,ny)
    local y=ny-0.28*math.abs(nx)
    local length=math.sqrt(nx*nx+y*y)
    return nx/length,y/length
end

function M.pushMotion(entity,nx,ny)
    local motion=EntityGetFirstComponent(entity,"CharacterDataComponent") or EntityGetFirstComponent(entity,"VelocityComponent")
    if motion then
        local vx,vy=ComponentGetValue2(motion,"mVelocity")
        local add=math.max(0,210-vx*nx-vy*ny)
        ComponentSetValue2(motion,"mVelocity",vx+nx*add,vy+ny*add)
    end
end

function M.bodies(nearby,hit,shape,oldBlade,newBlade,nx,ny,eligible,multiplayer)
    hit.bodies=hit.bodies or {}
    local contacts={}
    sample(shape,hit.bodies,contacts)
    if oldBlade then
        sample(oldBlade,hit.bodies,contacts)
        sample(newBlade,hit.bodies,contacts)
    end
    local touched={}
    if not next(contacts) then return touched,0 end
    local bodyKinds={"PhysicsBodyComponent","PhysicsBody2Component"}
    for _,id in ipairs(nearby) do
        for _,kind in ipairs(bodyKinds) do
            for _,component in ipairs(EntityGetComponentIncludingDisabled(id,kind) or {}) do
                for _,body in ipairs(PhysicsBodyIDGetFromEntity(id,component) or {}) do
                    local p=contacts[body]
                    if p then p.owner=id end
                end
            end
        end
    end
    local ix,iy=GameVecToPhysicsVec(nx*150,ny*150)
    local count=0
    for body,p in pairs(contacts) do
        if (p.owner and eligible(p.owner)) or (not p.owner and not multiplayer) then
            PhysicsBodyIDApplyLinearImpulse(body,ix,iy,p.x,p.y)
            if p.owner then touched[p.owner]=p end
            count=count+1
        end
        hit.bodies[body]=true
    end
    return touched,count
end

return M
