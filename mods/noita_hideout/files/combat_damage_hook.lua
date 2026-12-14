-- Zero-polling enemy damage_received callback for Tactical Hitmarkers, Killfeed & Kill Streak HUD.
function damage_received(damage, message, entity_thats_responsible, is_fatal, projectile_thats_responsible)
    if (damage or 0) <= 0 then return end
    local victim = GetUpdatedEntityID()
    if not victim or victim == 0 then return end
    local fb = NHCombatFeedback or dofile_once("mods/noita_hideout/files/combat_feedback.lua")
    fb.onEnemyDamage(victim, damage, message, entity_thats_responsible, is_fatal, projectile_thats_responsible)
end
