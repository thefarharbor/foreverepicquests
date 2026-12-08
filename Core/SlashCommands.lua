local _, FEQ = ...

SLASH_FOREVEREPICQUESTS1 = "/feq"
SLASH_FOREVEREPICQUESTS2 = "/foreverquests"

local function PrintHelp()
    FEQ:Print("Commandes disponibles :")
    FEQ:Print("  |cffffd100/feq|r - Ouvre ou ferme le journal des campagnes")
    FEQ:Print("  |cffffd100/feq coords|r - Affiche votre mapID et vos coordonnees (x, y)")
    FEQ:Print("  |cffffd100/feq check|r - Diagnostique la zone et la distance des objectifs actifs")
    FEQ:Print("  |cffffd100/feq npc|r - Affiche le nom et l'npcID de votre cible actuelle")
    FEQ:Print("  |cffffd100/feq status|r - Resume votre progression actuelle")
    FEQ:Print("  |cffffd100/feq debug|r - Active/desactive les logs de debug")
    FEQ:Print("  |cffffd100/feq reset|r - Reinitialise la progression du personnage")
end

SlashCmdList["FOREVEREPICQUESTS"] = function(msg)
    local cmd = string.lower(strtrim(msg or ""))

    if cmd == "" or cmd == "journal" then
        if FEQ.JournalFrame then
            FEQ.JournalFrame:Toggle()
        end
    elseif cmd == "coords" then
        local mapID, x, y = FEQ:GetPlayerPosition()
        local realZone = GetRealZoneText and GetRealZoneText() or "?"
        if mapID and x and y then
            local mapInfo = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
            local mapName = (mapInfo and mapInfo.name) or "Inconnue"
            FEQ:Print(string.format("Carte : %s (Zone : %s) | mapID = |cffffd100%d|r | x = |cffffd100%.2f|r, y = |cffffd100%.2f|r", mapName, realZone, mapID, x, y))
        else
            FEQ:Print("Impossible de recuperer les coordonnees ici (Zone : " .. realZone .. ").")
        end
    elseif cmd == "check" then
        local mapID, x, y = FEQ:GetPlayerPosition()
        local mapInfo = mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
        local mapName = (mapInfo and mapInfo.name) or "?"
        local realZone = GetRealZoneText and GetRealZoneText() or "?"
        FEQ:Print(string.format("Position : mapID=%s (%s) | realZone=%s | x=%.2f, y=%.2f | ticker=%s",
            tostring(mapID), mapName, realZone, x or 0, y or 0, FEQ.TriggerEngine and FEQ.TriggerEngine.ticker and "OK" or "OFF"))
        if FEQ.TriggerEngine and mapID and x and y then
            FEQ.TriggerEngine:EvaluateCoordinates(mapID, x, y)
        end
        for _, entry in ipairs(FEQ.CampaignManager:GetActiveQuests()) do
            local step = FEQ.CampaignManager:GetCurrentStep(entry.campaign.id, entry.quest.id)
            if step and step.objectives then
                for _, obj in ipairs(step.objectives) do
                    if obj.type == "coords" then
                        local matched, mx, my = FEQ:ResolveMatchingPosition(obj, mapID, x, y)
                        local distStr = "?"
                        if matched and mx and my then
                            local dx = mx - tonumber(obj.x)
                            local dy = my - tonumber(obj.y)
                            distStr = string.format("%.2f (rayon %.2f)", math.sqrt(dx * dx + dy * dy), tonumber(obj.radius) or 1.5)
                        end
                        FEQ:Print(string.format("Objectif [%s] : match=%s | dist=%s", obj.id, tostring(matched), distStr))
                    elseif obj.type == "kill" then
                        FEQ:Print(string.format("Objectif [%s] : kill npcID=%s (%s)", obj.id, tostring(obj.npcID), tostring(obj.npcName)))
                    end
                end
            end
        end
        if UnitExists("target") then
            local tName = UnitName("target")
            local tGuid = UnitGUID("target")
            local tNpcID = FEQ:GetNPCIDFromGUID(tGuid)
            local okDead, tDead = pcall(UnitIsDead, "target")
            local d1 = CheckInteractDistance("target", 1)
            local d2 = CheckInteractDistance("target", 2)
            local dSq = UnitDistanceSquared and select(2, pcall(UnitDistanceSquared, "target")) or nil
            FEQ:Print(string.format("Cible : %s | npcID=%s | dead=%s | distSq=%s | d1=%s d2=%s",
                tostring(tName), tostring(tNpcID), tostring(okDead and tDead), tostring(dSq), tostring(d1), tostring(d2)))
        end
    elseif cmd == "npc" then
        if not UnitExists("target") then
            FEQ:Print("Ciblez d'abord un PNJ.")
            return
        end
        local name = UnitName("target") or "Inconnu"
        local npcID = FEQ:GetNPCIDFromGUID(UnitGUID("target"))
        local mapID, x, y = FEQ:GetPlayerPosition()
        if npcID then
            FEQ:Print(string.format("PNJ : %s | npcID = |cffffd100%d|r", name, npcID))
        else
            FEQ:Print("La cible (" .. name .. ") n'est pas un PNJ avec un npcID.")
        end
        if mapID and x and y then
            FEQ:Print(string.format("Position joueur : mapID = %d, x = %.2f, y = %.2f", mapID, x, y))
        end
    elseif cmd == "status" then
        local campaigns = FEQ.CampaignManager:GetOrderedCampaigns()
        if #campaigns == 0 then
            FEQ:Print("Aucune campagne enregistree pour le moment.")
            return
        end
        for _, c in ipairs(campaigns) do
            local done, total, pct = FEQ.CampaignManager:GetCampaignProgress(c.id)
            local stateLabel = FEQ.CampaignManager:IsCampaignCompleted(c.id) and "Terminee"
                or (FEQ.CampaignManager:IsCampaignUnlocked(c.id) and "Debloquee" or "Verrouillee")
            FEQ:Print(string.format("[%s] %s : %d/%d (%d%%)", stateLabel, c.title or c.id, done, total, pct))
        end
    elseif cmd == "debug" then
        FEQ.db.debug = not FEQ.db.debug
        FEQ:Print("Mode debug : " .. (FEQ.db.debug and "|cff00ff96ACTIF|r" or "|cffff5555INACTIF|r"))
    elseif cmd == "reset" then
        FEQ.CampaignManager:ResetAllProgression()
    else
        PrintHelp()
    end
end
