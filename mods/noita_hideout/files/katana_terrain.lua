local M={}
local maxOffset=5 -- Pixels of clearance correction available in one movement frame.
local minSlide=0.2 -- Ignore very small tangential components on a head-on impact.
local corners={{-3,-6},{0,-6},{3,-6},{-3,-2},{0,-2},{3,-2},{-3,2},{0,2},{3,2}}

local function clearBody(tx,ty)
    if not DoesWorldExistAt(math.floor(tx)-4,math.floor(ty)-7,math.ceil(tx)+4,math.ceil(ty)+3) then return false end
    for row=-6,2 do
        if RaytracePlatforms(tx-3,ty+row,tx+3,ty+row) then return false end
    end
    -- Standable cells include the occupied pixels of solid physics props.
    -- A Box2D overlap alone also finds passable mushroom stalks and chains.
    return true
end

local function clearStep(x,y,tx,ty)
    if not clearBody(tx,ty) then return false end
    for _,p in ipairs(corners) do
        if RaytracePlatforms(x+p[1],y+p[2],tx+p[1],ty+p[2]) then return false end
    end
    return true
end

-- Resolve against the leading face first. Keep only the intended component
-- parallel to the surface when the other component is blocked.
local function slide(x,y,dx,dy,step,horizontal)
    if horizontal then dy=0 else dx=0 end
    if math.abs(dx)+math.abs(dy)<minSlide then return end
    local tx,ty=x+dx*step,y+dy*step
    if clearStep(x,y,tx,ty) then return tx,ty end
end

local function stepAround(x,y,dx,dy,step,remaining,allowance,horizontal)
    if horizontal then dy=0 else dx=0 end
    for pixels=1,math.min(allowance,math.ceil(remaining)-1) do
        local forward=math.min(step,remaining-pixels)
        for sign=-1,1,2 do
            local ox=horizontal and 0 or sign*pixels
            local oy=horizontal and sign*pixels or 0
            local ax,ay=x+ox,y+oy
            -- Require a clear full forward probe even when the budget runs
            -- out early. A flat wall must never permit a sideways-only step.
            if clearStep(ax,ay,ax+dx*step,ay+dy*step) then
                -- Native physics can leave the hull touching the starting
                -- pixel. A one-pixel retreat to a fully empty hull lets go
                -- of that contact; all further travel is swept normally.
                local firstX,firstY=x+ox/pixels,y+oy/pixels
                if clearBody(firstX,firstY) and (pixels==1 or clearStep(firstX,firstY,ax,ay)) then
                    return ax+dx*forward,ay+dy*forward,forward+pixels,ox,oy
                end
            end
        end
    end
end

-- The third result is the amount of this frame's drive spent. The last two
-- are clearance corrections, which should not impart sideways momentum.
function M.advance(x,y,dx,dy,distance,straightOnly)
    local spent,offsetX,offsetY,allowance=0,0,0,maxOffset
    local horizontal=math.abs(dx)>=math.abs(dy)
    while distance-spent>0.000001 do
        local remaining=distance-spent
        local step=math.min(2,remaining)
        local tx,ty=x+dx*step,y+dy*step
        if not clearStep(x,y,tx,ty) then
            if straightOnly then break end
            tx,ty=nil,nil
            if dx~=0 and dy~=0 then
                tx,ty=slide(x,y,dx,dy,step,horizontal)
                if not tx then tx,ty=slide(x,y,dx,dy,step,not horizontal) end
            end
            if not tx then
                local ox,oy
                tx,ty,step,ox,oy=stepAround(x,y,dx,dy,step,remaining,allowance,horizontal)
                -- At rest the native hull can already touch the wall or
                -- floor. Release its normal by one pixel to start sliding.
                if not tx and spent==0 and math.min(math.abs(dx),math.abs(dy))>=minSlide and not clearBody(x,y) then
                    tx,ty,step,ox,oy=stepAround(x,y,dx,dy,math.min(2,remaining),remaining,1,not horizontal)
                end
                if not tx then break end
                allowance=allowance-math.abs(ox)-math.abs(oy)
                offsetX,offsetY=offsetX+ox,offsetY+oy
            end
        end
        x,y,spent=tx,ty,spent+step
    end
    return x,y,spent,offsetX,offsetY
end

-- Remote physics may disagree about terrain. Bound the reported hand travel
-- by its aim components and the same paid perpendicular clearance as above.
local function validAxes(mx,my,nx,ny,distance)
    local forward=nx<0 and -mx or mx
    local across=ny<0 and -my or my
    local correction=math.max(0,-across,across-math.abs(ny)*distance)
    return forward>=-1 and correction<=maxOffset+1
        and forward<=math.abs(nx)*(distance-math.max(0,correction-1))+1
        and (correction<=1 or forward>0)
end

function M.validTravel(mx,my,nx,ny,distance,reach)
    if mx*mx+my*my>(distance+1)^2 then return false end
    if math.abs(ny)>math.abs(nx) then mx,my,nx,ny=my,mx,ny,nx end
    if validAxes(mx,my,nx,ny,distance) then return true end
    -- Quantized blade endpoints can exchange the leading axes at 45 degrees.
    return reach and math.abs(nx)-math.abs(ny)<=2/reach and validAxes(my,mx,ny,nx,distance)
end

return M
