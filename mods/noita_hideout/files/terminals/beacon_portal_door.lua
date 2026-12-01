-- The original periodic script runs for doors streamed from old saves, too.
local door=GetUpdatedEntityID()
if not EntityHasTag(door,"nh_beacon_portal_door") then EntityAddTag(door,"nh_beacon_portal_door") end
