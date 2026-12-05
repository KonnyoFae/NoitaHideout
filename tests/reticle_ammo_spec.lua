local draw=dofile("mods/noita_hideout/files/reticle_ammo.lua")
local held,uses,shots,images,pad,usingPad=2,18
NHNative={held=function() return held end}
GUI_OPTION={NonInteractive=1,NoPositionTween=2}
function EntityHasTag(id,tag) return id==3 and tag=="nh_support_weapon" end
function EntityGetFirstComponentIncludingDisabled(_,name) return name end
function ComponentGetValue2(comp,field)
    if comp=="ItemComponent" and field=="uses_remaining" then return uses end
    if comp=="PlatformShooterPlayerComponent" and field=="mHasGamepadControlsPrev" then return usingPad end
    assert(comp=="ControlsComponent" and field=="mGamePadCursorInWorld")
    return 210,130
end
function GameGetIsGamepadConnected() return pad end
function DEBUG_GetMouseWorld() return 110,80 end
function GameGetCameraBounds() return 10,30,200,100 end
function GuiGetTextDimensions(_,label,scale,spacing,font)
    assert(font=="data/fonts/font_small_numbers.xml")
    return 4*#label,7
end
local options={}
function GuiOptionsAddForNextWidget(_,key) options[key]=true end
function GuiZSetForNextWidget() end
function GuiColorSetForNextWidget() end
local function verifyWidget()
    assert(options[1] and options[2])
    options={}
end
function GuiText(_,x,y,label)
    verifyWidget()
    shots[#shots+1]={x=x,y=y,label=label}
end
function GuiImage(_,id,x,y,path,alpha,w,h)
    verifyWidget()
    assert(x>=0 and y>=0 and x+w<=400 and y+h<=200)
    images[id]=w
end
local function render(ammo,support)
    shots,images={},{}
    draw(1,1,ammo,support,400,200)
    return shots[1]
end
local ammo={gun=2,rounds=5,reloadProgress=0}
local hit=render(ammo)
assert(hit.label=="5" and hit.x==208 and hit.y==106 and images[7831] and not images[7832])
ammo.reloadProgress=0.5
render(ammo)
assert(images[7832]==images[7831]/2)
ammo.powered,ammo.reloadProgress=true,nil
assert(render(ammo).label=="∞" and not images[7831])
pad,usingPad=true,false
assert(render(ammo).x==hit.x)
usingPad=true
assert(render(ammo).x<400 and shots[1].y<195)
ammo.menu=true
assert(not render(ammo))
ammo.menu=nil
assert(not render(ammo,{menu={}}) and not render(ammo,{call={selected=true}}))
assert(render(ammo,{call={selected=false}}))
held=3
assert(render(ammo).label=="18" and not images[7831])
uses=0
assert(not render(nil))
held=4
assert(not render(ammo))
held=nil
assert(not render(nil))
print("Reticle ammo: magazine, reactor, disposable stacks, modal capture and both cursor anchors passed.")
