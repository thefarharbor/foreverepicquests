local _, FEQ = ...

local TriggerEngine = {}
FEQ.TriggerEngine = TriggerEngine

TriggerEngine.ticker = nil
TriggerEngine.cooldowns = {} -- [triggerKey] = GetTime() expiration
TriggerEngine.countedDeadGUIDs = {} -- [guid] = GetTime()
TriggerEngine.lastKillAt = 0

local DEFAULT_COOLDOWN_SECONDS = 30
local POLL_INTERVAL_SECONDS = 0.5

local function IsSafeString(val)
    if type(val) ~= "string" then
        return false
    end
    if issecretvalue and issecretvalue(val) then
        return false
    end
    return val ~= ""
end

local function IsUnitWithinTriggerRange(unit, trigger)
    if not unit or not UnitExists(unit) then
        return false
    end

    local maxYards = tonumber(trigger.maxDistance) or 15
    if UnitDistanceSquared then
        local ok, distSq = pcall(UnitDistanceSquared, unit)
        if ok and type(distSq) == "number" and (not issecretvalue or not issecretvalue(distSq)) then
            return distSq <= (maxYards * maxYards)
        end
    end

    -- CheckInteractDistance 2/3 pour PNJ amicaux, 1/4 (~28m) pour creatures neutres/hostiles
    if UnitIsFriend("player", unit) then
        local distIndex = tonumber(trigger.interactDistanceIndex) or 2
        return (CheckInteractDistance(unit, distIndex) or CheckInteractDistance(unit, 3)) and true or false
    end

    return (CheckInteractDistance(unit, 1) or CheckInteractDistance(unit, 4)) and true or false
end

function TriggerEngine:RecordUnitDeath(guid, npcID, npcName)
    if IsSafeString(guid) then
        local prev = self.countedDeadGUIDs[guid]
        if prev and (GetTime() - prev) < 120 then
            return false
        end
        self.countedDeadGUIDs[guid] = GetTime()
    end

    self.lastKillAt = GetTime()
    if FEQ.ObjectiveTracker then
        FEQ.ObjectiveTracker:CheckKillObjectives(npcID, IsSafeString(npcName) and npcName or nil)
    end
    return true
end

function TriggerEngine:CheckDeadUnit(unit)
    if not unit or not UnitExists(unit) then
        return
    end
    local okDead, isDead = pcall(UnitIsDead, unit)
    if not okDead or not isDead then
        return
    end
    local okTap, tapDenied = pcall(UnitIsTapDenied, unit)
    if okTap and tapDenied then
        return
    end

    local guid = UnitGUID(unit)
    local npcID = IsSafeString(guid) and FEQ:GetNPCIDFromGUID(guid) or nil
    local npcName = UnitName(unit)
    if npcID or IsSafeString(npcName) then
        self:RecordUnitDeath(guid, npcID, npcName)
    end
end

-- ============================================================================
-- Helpers internes
-- ============================================================================
local function GetTriggerKey(campaignId, questId)
    return campaignId .. "::" .. questId
end

function TriggerEngine:IsOnCooldown(triggerKey)
    local expiresAt = self.cooldowns[triggerKey]
    return expiresAt and GetTime() < expiresAt
end

function TriggerEngine:SetCooldown(triggerKey, seconds)
    self.cooldowns[triggerKey] = GetTime() + (seconds or DEFAULT_COOLDOWN_SECONDS)
end

function TriggerEngine:FireQuestPopup(campaign, quest)
    local triggerKey = GetTriggerKey(campaign.id, quest.id)
    local trigger = quest.trigger or {}

    if trigger.once and FEQ.charDB and FEQ.charDB.seenPopups[triggerKey] then
        return false
    end
    if self:IsOnCooldown(triggerKey) then
        return false
    end

    if not FEQ.CampaignManager:IsQuestAvailable(campaign.id, quest.id) then
        return false
    end

    if trigger.condition and type(trigger.condition) == "function" then
        local ok, result = pcall(trigger.condition, campaign, quest)
        if not ok or not result then
            return false
        end
    end

    self:SetCooldown(triggerKey, trigger.cooldown or DEFAULT_COOLDOWN_SECONDS)
    if trigger.once and FEQ.charDB then
        FEQ.charDB.seenPopups[triggerKey] = time()
    end

    if FEQ.PopupFrame then
        FEQ.PopupFrame:EnqueueQuestPopup(campaign, quest)
    end
    return true
end

-- ============================================================================
-- Evaluation des declencheurs disponibles
-- ============================================================================
function TriggerEngine:GetAvailableTriggeredQuests()
    local results = {}
    for _, campaign in ipairs(FEQ.CampaignManager:GetOrderedCampaigns()) do
        if FEQ.CampaignManager:IsCampaignUnlocked(campaign.id) and not FEQ.CampaignManager:IsCampaignCompleted(campaign.id) then
            for _, quest in ipairs(campaign.quests) do
                if quest.trigger and FEQ.CampaignManager:IsQuestAvailable(campaign.id, quest.id) then
                    table.insert(results, { campaign = campaign, quest = quest })
                end
            end
        end
    end
    return results
end

function TriggerEngine:EvaluateCoordinates(mapID, px, py)
    if not mapID or not px or not py then
        return
    end

    -- 1. Met a jour les objectifs de type "coords" des quetes actives
    if FEQ.ObjectiveTracker then
        FEQ.ObjectiveTracker:CheckCoordinateObjectives(mapID, px, py)
    end

    -- 2. Verifie les pop-ups declenches par coordonnees
    for _, entry in ipairs(self:GetAvailableTriggeredQuests()) do
        local trigger = entry.quest.trigger
        if (trigger.type == "coords" or (trigger.type == "npc" and (trigger.mapID or trigger.mapIDs or trigger.zoneNames) and trigger.x and trigger.y))
            and trigger.x and trigger.y
        then
            local matched, mx, my = FEQ:ResolveMatchingPosition(trigger, mapID, px, py)
            if matched and mx and my then
                local radius = tonumber(trigger.radius) or 2.0
                local dx = mx - tonumber(trigger.x)
                local dy = my - tonumber(trigger.y)
                if math.sqrt(dx * dx + dy * dy) <= radius then
                    self:FireQuestPopup(entry.campaign, entry.quest)
                end
            end
        end
    end
end

function TriggerEngine:EvaluateNPC(unit, interactionKind)
    if not unit or not UnitExists(unit) then
        return
    end

    local okDead, isDead = pcall(UnitIsDead, unit)
    if okDead and isDead then
        self:CheckDeadUnit(unit)
        return
    end

    local guid = UnitGUID(unit)
    local npcID = IsSafeString(guid) and FEQ:GetNPCIDFromGUID(guid) or nil
    local npcName = UnitName(unit)
    if not IsSafeString(npcName) then
        npcName = nil
    end
    if not npcID and not npcName then
        return
    end

    -- 1. Met a jour les objectifs de type "npc" des quetes actives
    if FEQ.ObjectiveTracker then
        FEQ.ObjectiveTracker:CheckNPCObjectives(npcID, interactionKind, npcName)
    end

    -- 2. Verifie les pop-ups declenches par approche/clic/interaction PNJ
    for _, entry in ipairs(self:GetAvailableTriggeredQuests()) do
        local trigger = entry.quest.trigger
        if trigger.type == "npc" and FEQ:MatchesNPC(trigger, npcID, npcName) then
            local canTrigger = false
            if interactionKind == "gossip" or interactionKind == "quest_greeting" then
                canTrigger = true
            elseif interactionKind == "target" and trigger.onTarget ~= false then
                canTrigger = true
            elseif interactionKind == "mouseover" and trigger.onMouseover ~= false then
                canTrigger = true
            elseif trigger.requireProximity == false then
                canTrigger = true
            else
                canTrigger = IsUnitWithinTriggerRange(unit, trigger)
            end

            if canTrigger then
                self:FireQuestPopup(entry.campaign, entry.quest)
            end
        end
    end
end

function TriggerEngine:EvaluateAutoTriggers(eventName, payload)
    for _, entry in ipairs(self:GetAvailableTriggeredQuests()) do
        local trigger = entry.quest.trigger
        if trigger.type == "auto" then
            self:FireQuestPopup(entry.campaign, entry.quest)
        elseif trigger.type == "event" and trigger.event == eventName then
            if not trigger.condition or trigger.condition(payload) then
                self:FireQuestPopup(entry.campaign, entry.quest)
            end
        end
    end
end

-- ============================================================================
-- Demarrage & ecouteurs d'evenements WoW
-- ============================================================================
local eventFrame = CreateFrame("Frame")

eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_TARGET_CHANGED" then
        TriggerEngine:EvaluateNPC("target", "target")
        TriggerEngine:CheckDeadUnit("target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        TriggerEngine:EvaluateNPC("mouseover", "mouseover")
        TriggerEngine:CheckDeadUnit("mouseover")
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        local unitToken = ...
        TriggerEngine:EvaluateNPC(unitToken, "nameplate")
    elseif event == "UNIT_HEALTH" then
        local unitToken = ...
        if unitToken and unitToken ~= "player" then
            TriggerEngine:CheckDeadUnit(unitToken)
        end
    elseif event == "PLAYER_REGEN_ENABLED" or event == "LOOT_OPENED" then
        TriggerEngine:CheckDeadUnit("target")
        TriggerEngine:CheckDeadUnit("mouseover")
    elseif event == "CHAT_MSG_COMBAT_HOSTILE_DEATH" or event == "CHAT_MSG_COMBAT_XP_GAIN" then
        local deathMsg = ...
        if IsSafeString(deathMsg) and (GetTime() - TriggerEngine.lastKillAt) > 1.5 and FEQ.CampaignManager then
            local lowerMsg = string.lower(deathMsg):gsub("’", "'"):gsub("%-", " ")
            for _, entry in ipairs(FEQ.CampaignManager:GetActiveQuests()) do
                local step = FEQ.CampaignManager:GetCurrentStep(entry.campaign.id, entry.quest.id)
                if step and step.objectives then
                    for _, obj in ipairs(step.objectives) do
                        if obj.type == "kill" then
                            local candidates = {}
                            if obj.npcName then table.insert(candidates, obj.npcName) end
                            if type(obj.npcNames) == "table" then
                                for _, n in ipairs(obj.npcNames) do table.insert(candidates, n) end
                            end
                            for _, cand in ipairs(candidates) do
                                local normCand = string.lower(cand):gsub("’", "'"):gsub("%-", " ")
                                if normCand ~= "" and lowerMsg:find(normCand, 1, true) then
                                    TriggerEngine:RecordUnitDeath(nil, nil, cand)
                                    break
                                end
                            end
                        end
                    end
                end
            end
        end
    elseif event == "GOSSIP_SHOW" then
        TriggerEngine:EvaluateNPC("npc", "gossip")
    elseif event == "QUEST_GREETING" then
        TriggerEngine:EvaluateNPC("npc", "quest_greeting")
    elseif event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD" then
        local mapID, px, py = FEQ:GetPlayerPosition()
        TriggerEngine:EvaluateCoordinates(mapID, px, py)
        TriggerEngine:EvaluateAutoTriggers(event)
    elseif event == "PLAYER_LEVEL_UP" then
        FEQ.CampaignManager:RefreshUnlocks()
        TriggerEngine:EvaluateAutoTriggers(event, ...)
    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" and CombatLogGetCurrentEventInfo then
        local ok, _, subEvent, _, _, _, _, _, destGUID, destName = pcall(CombatLogGetCurrentEventInfo)
        if ok and (subEvent == "PARTY_KILL" or subEvent == "UNIT_DIED") then
            local npcID = IsSafeString(destGUID) and FEQ:GetNPCIDFromGUID(destGUID) or nil
            if npcID or IsSafeString(destName) then
                TriggerEngine:RecordUnitDeath(destGUID, npcID, destName)
            end
        end
    end
end)

local function SafeRegisterEvent(frame, ev)
    pcall(frame.RegisterEvent, frame, ev)
end

function TriggerEngine:Start()
    SafeRegisterEvent(eventFrame, "PLAYER_TARGET_CHANGED")
    SafeRegisterEvent(eventFrame, "UPDATE_MOUSEOVER_UNIT")
    SafeRegisterEvent(eventFrame, "NAME_PLATE_UNIT_ADDED")
    SafeRegisterEvent(eventFrame, "UNIT_HEALTH")
    SafeRegisterEvent(eventFrame, "PLAYER_REGEN_ENABLED")
    SafeRegisterEvent(eventFrame, "LOOT_OPENED")
    SafeRegisterEvent(eventFrame, "CHAT_MSG_COMBAT_HOSTILE_DEATH")
    SafeRegisterEvent(eventFrame, "CHAT_MSG_COMBAT_XP_GAIN")
    SafeRegisterEvent(eventFrame, "GOSSIP_SHOW")
    SafeRegisterEvent(eventFrame, "QUEST_GREETING")
    SafeRegisterEvent(eventFrame, "ZONE_CHANGED_NEW_AREA")
    SafeRegisterEvent(eventFrame, "PLAYER_ENTERING_WORLD")
    SafeRegisterEvent(eventFrame, "PLAYER_LEVEL_UP")
    if CombatLogGetCurrentEventInfo then
        SafeRegisterEvent(eventFrame, "COMBAT_LOG_EVENT_UNFILTERED")
    end

    if not self.ticker and C_Timer and C_Timer.NewTicker then
        self.ticker = C_Timer.NewTicker(POLL_INTERVAL_SECONDS, function()
            local mapID, px, py = FEQ:GetPlayerPosition()
            pcall(TriggerEngine.EvaluateCoordinates, TriggerEngine, mapID, px, py)
            if UnitExists("target") then
                pcall(TriggerEngine.EvaluateNPC, TriggerEngine, "target", "proximity")
            end
            if C_NamePlate and C_NamePlate.GetNamePlates then
                local ok, plates = pcall(C_NamePlate.GetNamePlates)
                if ok and type(plates) == "table" then
                    for _, plate in ipairs(plates) do
                        local unit = plate and plate.namePlateUnitToken
                        if unit and UnitExists(unit) then
                            pcall(TriggerEngine.EvaluateNPC, TriggerEngine, unit, "proximity")
                        end
                    end
                end
            end
        end)
    end

    -- Re-evalue les declencheurs et objectifs apres acceptation, deblocage ou fin de quete
    FEQ:RegisterCallback("QUEST_ACCEPTED", function()
        local mapID, px, py = FEQ:GetPlayerPosition()
        TriggerEngine:EvaluateCoordinates(mapID, px, py)
    end)
    FEQ:RegisterCallback("CAMPAIGN_UNLOCKED", function(campaignId)
        TriggerEngine:EvaluateAutoTriggers("CAMPAIGN_UNLOCKED", campaignId)
    end)
    FEQ:RegisterCallback("QUEST_COMPLETED", function(campaignId, questId)
        TriggerEngine:EvaluateAutoTriggers("QUEST_COMPLETED", { campaignId = campaignId, questId = questId })
    end)

    -- Premier passage immediat
    local mapID, px, py = FEQ:GetPlayerPosition()
    self:EvaluateCoordinates(mapID, px, py)
    self:EvaluateAutoTriggers("PLAYER_READY")
end
