local createRoom=init
if createRoom then
    function init(x,y,w,h)
        local result=createRoom(x,y,w,h)
        EntityLoad("mods/noita_hideout/files/terminals/beacon_portal_origin.xml",x+252,y+242)
        return result
    end
end
