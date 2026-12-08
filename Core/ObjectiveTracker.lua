local _, FEQ = ...

local ObjectiveTracker = {}
FEQ.ObjectiveTracker = ObjectiveTracker

-- ============================================================================
-- Verification des objectifs actifs selon les contextes (coords, PNJ, kill...)
-- ============================================================================
function ObjectiveTracker:CheckCoordinateObjectives(mapID, px, py)
    if not mapID or not px or not py then
        return
    end

    local activeQuests = FEQ.CampaignManager:GetActiveQuests()
    for _, entry in ipairs(activeQuests) do
        local step = FEQ.CampaignManager:GetCurrentStep(entry.campaign.id, entry.quest.id)
        if step and step.objectives then
            for _, obj in ipairs(step.objectives) do
                if obj.type == "coords" and obj.x and obj.y then
                    local matched, mx, my = FEQ:ResolveMatchingPosition(obj, mapID, px, py)
                    if matched and mx and my then
                        local radius = tonumber(obj.radius) or 1.5
                        local dx = mx - tonumber(obj.x)
                        local dy = my - tonumber(obj.y)
                        local dist = math.sqrt(dx * dx + dy * dy)
                        if dist <= radius then
                            FEQ.CampaignManager:UpdateObjectiveProgress(entry.campaign.id, entry.quest.id, obj.id, 1, true)
                        end
                    end
                end
            end
        end
    end
end

function ObjectiveTracker:CheckNPCObjectives(npcID, interactionKind, npcName)
    if not npcID and not npcName then
        return
    end

    local activeQuests = FEQ.CampaignManager:GetActiveQuests()
    for _, entry in ipairs(activeQuests) do
        local step = FEQ.CampaignManager:GetCurrentStep(entry.campaign.id, entry.quest.id)
        if step and step.objectives then
            for _, obj in ipairs(step.objectives) do
                if obj.type == "npc" and FEQ:MatchesNPC(obj, npcID, npcName) then
                    local requiredKind = obj.interaction or "any"
                    if requiredKind == "any" or requiredKind == interactionKind then
                        FEQ.CampaignManager:UpdateObjectiveProgress(entry.campaign.id, entry.quest.id, obj.id, 1, false)
                    end
                end
            end
        end
    end
end

function ObjectiveTracker:CheckKillObjectives(npcID, npcName)
    if not npcID and not npcName then
        return
    end

    local activeQuests = FEQ.CampaignManager:GetActiveQuests()
    for _, entry in ipairs(activeQuests) do
        local step = FEQ.CampaignManager:GetCurrentStep(entry.campaign.id, entry.quest.id)
        if step and step.objectives then
            for _, obj in ipairs(step.objectives) do
                if obj.type == "kill" and FEQ:MatchesNPC(obj, npcID, npcName) then
                    FEQ.CampaignManager:UpdateObjectiveProgress(entry.campaign.id, entry.quest.id, obj.id, 1, false)
                end
            end
        end
    end
end

function ObjectiveTracker:CheckCustomEventObjectives(eventName, payload)
    local activeQuests = FEQ.CampaignManager:GetActiveQuests()
    for _, entry in ipairs(activeQuests) do
        local step = FEQ.CampaignManager:GetCurrentStep(entry.campaign.id, entry.quest.id)
        if step and step.objectives then
            for _, obj in ipairs(step.objectives) do
                if obj.type == "custom" and obj.event == eventName then
                    if not obj.condition or obj.condition(payload) then
                        FEQ.CampaignManager:UpdateObjectiveProgress(entry.campaign.id, entry.quest.id, obj.id, 1, false)
                    end
                end
            end
        end
    end
end
