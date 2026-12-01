-- Append stable weapon IDs here. Each descriptor lives beside this file.
local catalog={order={},items={},guns={}}
local projectileIds={}
local function whole(value,minimum)
    return type(value)=="number" and value>=minimum and value==math.floor(value)
end
local nativeBehaviors={bullet=true,sniper=true,missile=true,spray=true,beam=true}
function catalog.add(kind,d)
    assert(type(kind)=="string" and kind:match("^[a-z][a-z0-9_]*$"),"Invalid weapon ID")
    assert(not catalog.items[kind],"Duplicate weapon: "..kind)
    assert(d.zh and d.en and d.noteZh and d.noteEn and d.icon,kind..": missing item text or icon")
    assert(whole(d.magazine,1) and whole(d.loadFrames,1) and whole(d.scrap,1),kind..": invalid magazine, reload time or recipe")
    assert(#d.modes>=1 and #d.modes<=4,kind..": the mode wheel has four positions")
    local ids={}
    for _,mode in ipairs(d.modes) do
        assert(type(mode.id)=="string" and mode.id:match("^[a-z][a-z0-9_]*$"),kind..": invalid mode ID")
        local label=kind.."/"..mode.id
        assert(not ids[mode.id] and mode.zh and mode.en,label..": invalid mode name or duplicate ID")
        ids[mode.id]=true
        if d.controller then
            assert(mode.costs and #mode.costs>0,label..": missing charge costs")
            assert(not mode.chargeFrames or whole(mode.chargeFrames,1),label..": invalid frames per tier")
            for _,cost in ipairs(mode.costs) do assert(whole(cost,0) and cost<=d.magazine,label..": invalid tier cost") end
            assert(not mode.spells or #mode.spells==#mode.costs,label..": expected one spell label per tier")
            mode.cost=mode.costs[1]
            mode.minCost=math.min(unpack(mode.costs))
        else
            assert(whole(mode.cost,1) and mode.cost<=d.magazine and mode.sound,label..": invalid native cost or sound")
            assert(type(mode.damage)=="number" and mode.damage>=0 and whole(mode.wait,1) and whole(mode.speed,1)
                and whole(mode.life,1),label..": invalid native ballistics")
            assert(nativeBehaviors[mode.behavior or "bullet"],label..": unknown projectile behavior")
            assert(not mode.pellets or whole(mode.pellets,1),label..": invalid pellet count")
            assert(not mode.blast or (type(mode.blast)=="number" and mode.blast>=0 and whole(mode.radius,1)),
                label..": invalid explosion damage or radius")
            assert(not projectileIds[mode.id],label..": duplicate generated projectile path")
        end
    end
    d.action="NH_"..kind:upper()
    d.actionIcon=d.actionIcon or d.icon
    d.fixed=d.controller~=nil
    catalog.items[kind]=d
    catalog.order[#catalog.order+1]=kind
    if not d.controller then
        catalog.guns[kind]=d.modes
        for id in pairs(ids) do projectileIds[id]=true end
    end
end
for _,kind in ipairs({"scatter_revolver","marksman_rifle","battle_staff","hunting_bow"}) do
    catalog.add(kind,dofile("mods/noita_hideout/files/weapons/"..kind..".lua"))
end
return catalog
