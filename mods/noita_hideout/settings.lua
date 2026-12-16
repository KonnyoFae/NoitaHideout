dofile("data/scripts/lib/mod_settings.lua")

local mod_id = "noita_hideout"
mod_settings_version = 2
mod_settings = {
    {
        id = "ew_rescue_mode",
        ui_name = "EW 联机救援方式（房主） / EW rescue mode (host)",
        ui_description = "重启联机后全房生效。增援模式下死亡后直接等待空投，原生模式下由队友击败替身复活。\nApplies to the lobby on restart. Wait for a drop pod in reinforcement mode, or defeat the Notplayer to revive in EW mode.",
        value_default = "pod",
        values = {{"pod","呼叫增援 / Call Reinforcements"},{"native","EW 原生救援 / EW revival"}},
        scope = MOD_SETTING_SCOPE_RUNTIME_RESTART,
    },
    {
        id = "return_key",
        ui_name = "终端返航（长按） · Recall (hold)",
        value_default = "11",
        values = {{"11","H"},{"13","J"},{"10","G"}},
        scope = MOD_SETTING_SCOPE_RUNTIME,
    },
    {
        id = "quick_wheel_key",
        ui_name = "快捷轮盘（按住） / Quick-use wheel (hold)",
        ui_description = "按住在屏幕中央展开弹挂快捷轮盘，快速使用消耗品与战术工具。\nHold to open the center rig quick-use radial wheel for consumables and tools.",
        value_default = "10",
        values = {{"10","G"},{"226","Left Alt"},{"25","V"},{"6","C"},{"27","X"},{"23","T"}},
        scope = MOD_SETTING_SCOPE_RUNTIME,
    },
    {
        id = "ammo_key",
        ui_name = "开火模式（点按/长按） / Fire modes (tap/hold)",
        value_default = "5",
        values = {{"5","B"},{"25","V"},{"27","X"}},
        scope = MOD_SETTING_SCOPE_RUNTIME,
    },
    {
        id = "tactical_key",
        ui_name = "战术模式切换 / Tactical mode toggle",
        ui_description = "在施法模式（原版法杖与道具栏）和战术模式（三槽位模组武器）之间快速切换。\nToggle between Casting Mode (vanilla wands/items) and Tactical Mode (mod weapons).",
        value_default = "20",
        values = {{"20","Q"},{"27","X"},{"6","C"},{"25","V"}},
        scope = MOD_SETTING_SCOPE_RUNTIME,
    },
    {
        id = "mech_cruise_key",
        ui_name = "机甲巡航模式 / Mech cruise flight",
        ui_description = "驾驶机甲时切换巡航模式：关闭武器与主动系统，低能耗长时间高速全向飞行。\nToggle Mech Cruise Mode while piloting: stows weapons for low-drain high-speed flight.",
        value_default = "25",
        values = {{"25","V"},{"27","X"},{"29","Z"},{"226","Left Alt"}},
        scope = MOD_SETTING_SCOPE_RUNTIME,
    },
    {
        category_id = "development",
        ui_name = "开发与测试 / Development and testing",
        ui_description = "测试入口默认隐藏，开启不会重置已有存档。 / Test tools are hidden by default; enabling them does not reset your save.",
        foldable = true,
        _folded = true,
        settings = {
            {
                id = "developer_tools",
                ui_name = "显示测试物资页 / Show test supplies",
                ui_description = "仅在需要测试时开启。出生点或圣山终端将显示测试物资页，提供测试针剂包、召唤卡和样品。\nEnable only for testing. Adds test supplies to the hideout panel at a terminal.",
                value_default = false,
                scope = MOD_SETTING_SCOPE_RUNTIME,
            },
        },
    },
}

function ModSettingsUpdate(init_scope)
    mod_settings_update(mod_id, mod_settings, init_scope)
end

function ModSettingsGuiCount()
    return mod_settings_gui_count(mod_id, mod_settings)
end

function ModSettingsGui(gui, in_main_menu)
    mod_settings_gui(mod_id, mod_settings, gui, in_main_menu)
end
