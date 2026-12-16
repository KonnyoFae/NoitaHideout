local realDofile=dofile
function dofile(path)
    assert(path=="data/scripts/lib/mod_settings.lua")
    MOD_SETTING_SCOPE_NEW_GAME=0
    MOD_SETTING_SCOPE_RUNTIME_RESTART=1
    MOD_SETTING_SCOPE_RUNTIME=2
end
realDofile("mods/noita_hideout/settings.lua")
dofile=realDofile
local settings={}
local function collect(list)
    for _,setting in ipairs(list) do
        if setting.category_id then
            assert(setting.category_id=="development" and setting.foldable and setting._folded)
            collect(setting.settings)
        else
            assert(type(setting.scope)=="number","A setting must use a scope supplied by the official framework")
            settings[setting.id]=setting
        end
    end
end
collect(mod_settings)
assert(settings.developer_tools and settings.developer_tools.value_default==false)
assert(not settings.test_tools,"The legacy default-on key must not be reused")
assert(settings.ew_rescue_mode.scope==MOD_SETTING_SCOPE_RUNTIME_RESTART)
assert(settings.return_key.value_default=="11" and settings.quick_wheel_key.value_default=="10" and settings.ammo_key.value_default=="5" and settings.mech_cruise_key.value_default=="25")
print("Settings: folded developer tools, default-hidden test entrance and valid scopes passed.")
