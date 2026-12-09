function interacting(player,box)
    if not EntityHasTag(player,"player_unit") then return end
    local name=GameTextGetTranslatedOrNot(EntityGetName(box) or "")
    local locale=GameTextGet("$nh_hideout_locale")
    if locale=="zh" or GameTextGet("$current_language")=="简体中文" or GameTextGet("$current_language")=="完全汉化" then
        GamePrint((name~="" and (name.." · ") or "").."请按 Tab 键打开 DMZ 搜刮面板。")
    else
        GamePrint((name~="" and (name.." · ") or "").."Press Tab to search this container.")
    end
end
