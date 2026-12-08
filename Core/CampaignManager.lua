local _, FEQ = ...

local CampaignManager = {}
FEQ.CampaignManager = CampaignManager

-- Registre des campagnes en memoire (ordonne + indexe par id)
CampaignManager.campaignsById = {}
CampaignManager.orderedCampaigns = {}

-- ============================================================================
-- Enregistrement et validation
-- ============================================================================
function CampaignManager:RegisterCampaign(campaignDef)
    assert(type(campaignDef) == "table", "RegisterCampaign attend une table.")
    assert(type(campaignDef.id) == "string" and campaignDef.id ~= "", "Chaque campagne doit avoir un 'id' unique.")
    assert(not self.campaignsById[campaignDef.id], "Campagne deja enregistree: " .. tostring(campaignDef.id))

    campaignDef.order = tonumber(campaignDef.order) or (#self.orderedCampaigns + 1)
    campaignDef.quests = campaignDef.quests or {}
    campaignDef.questsById = {}

    for index, quest in ipairs(campaignDef.quests) do
        assert(type(quest.id) == "string" and quest.id ~= "", "Chaque quete doit avoir un 'id' unique.")
        assert(not campaignDef.questsById[quest.id], "Quete en double dans " .. campaignDef.id .. ": " .. quest.id)
        quest._index = index
        quest._campaignId = campaignDef.id
        quest.steps = quest.steps or {}
        campaignDef.questsById[quest.id] = quest
    end

    self.campaignsById[campaignDef.id] = campaignDef
    table.insert(self.orderedCampaigns, campaignDef)

    table.sort(self.orderedCampaigns, function(a, b)
        if a.order == b.order then
            return a.id < b.id
        end
        return a.order < b.order
    end)

    FEQ:Debug("Campagne enregistree: " .. campaignDef.id .. " (ordre " .. campaignDef.order .. ")")
    return campaignDef
end

-- Expose dans l'API publique
function FEQ.API:RegisterCampaign(campaignDef)
    return CampaignManager:RegisterCampaign(campaignDef)
end

function CampaignManager:GetCampaign(campaignId)
    return self.campaignsById[campaignId]
end

function CampaignManager:GetOrderedCampaigns()
    return self.orderedCampaigns
end

function CampaignManager:GetQuest(campaignId, questId)
    local campaign = self.campaignsById[campaignId]
    if not campaign then
        return nil
    end
    return campaign.questsById[questId]
end

-- ============================================================================
-- Etat persistant et deblocage sequentiel
-- ============================================================================
function CampaignManager:EnsureCampaignState(campaignId)
    if not FEQ.charDB then
        return nil
    end
    local campaignsDB = FEQ.charDB.campaigns
    if not campaignsDB[campaignId] then
        campaignsDB[campaignId] = {
            unlocked = false,
            completed = false,
            startedAt = nil,
            completedAt = nil,
            activeQuestId = nil,
            completedQuests = {},
            questStates = {},
        }
    end
    return campaignsDB[campaignId]
end

function CampaignManager:IsCampaignCompleted(campaignId)
    local state = self:EnsureCampaignState(campaignId)
    return state and state.completed or false
end

function CampaignManager:CanUnlockCampaign(campaignDef)
    if not campaignDef then
        return false
    end

    -- Niveau minimum eventuel
    if campaignDef.minLevel and UnitLevel("player") < campaignDef.minLevel then
        return false
    end

    -- Prerequis explicites
    if type(campaignDef.requires) == "table" and #campaignDef.requires > 0 then
        for _, reqId in ipairs(campaignDef.requires) do
            if not self:IsCampaignCompleted(reqId) then
                return false
            end
        end
        return true
    end

    -- Sinon : deblocage sequentiel automatique par ordre dans orderedCampaigns
    local prevCampaign = nil
    for _, c in ipairs(self.orderedCampaigns) do
        if c.id == campaignDef.id then
            break
        end
        prevCampaign = c
    end

    if not prevCampaign then
        return true -- Premiere campagne de la liste
    end

    return self:IsCampaignCompleted(prevCampaign.id)
end

function CampaignManager:IsCampaignUnlocked(campaignId)
    local state = self:EnsureCampaignState(campaignId)
    return state and state.unlocked or false
end

function CampaignManager:RefreshUnlocks()
    local newlyUnlocked = {}
    for _, campaign in ipairs(self.orderedCampaigns) do
        local state = self:EnsureCampaignState(campaign.id)
        if state and not state.unlocked and self:CanUnlockCampaign(campaign) then
            state.unlocked = true
            table.insert(newlyUnlocked, campaign.id)
            FEQ:FireCallback("CAMPAIGN_UNLOCKED", campaign.id)
            FEQ:Print("Nouvelle campagne debloquee : |cffffd100" .. (campaign.title or campaign.id) .. "|r")
        end
    end
    return newlyUnlocked
end

function CampaignManager:InitializeProgression()
    for _, campaign in ipairs(self.orderedCampaigns) do
        self:EnsureCampaignState(campaign.id)
    end
    self:RefreshUnlocks()
    FEQ:FireCallback("PROGRESSION_UPDATED")
end

-- ============================================================================
-- Gestion des quetes et etapes dans une campagne
-- ============================================================================
function CampaignManager:GetQuestState(campaignId, questId)
    local cState = self:EnsureCampaignState(campaignId)
    if not cState then
        return nil
    end
    if not cState.questStates[questId] then
        cState.questStates[questId] = {
            status = "locked",
            currentStepIndex = 0,
            objectives = {},
        }
    end
    return cState.questStates[questId]
end

function CampaignManager:IsQuestCompleted(campaignId, questId)
    local cState = self:EnsureCampaignState(campaignId)
    return cState and cState.completedQuests and cState.completedQuests[questId] == true
end

function CampaignManager:IsQuestAvailable(campaignId, questId)
    if not self:IsCampaignUnlocked(campaignId) then
        return false
    end

    local campaign = self:GetCampaign(campaignId)
    local quest = self:GetQuest(campaignId, questId)
    if not campaign or not quest then
        return false
    end

    local cState = self:EnsureCampaignState(campaignId)
    if cState.completed or cState.completedQuests[questId] then
        return false
    end

    local qState = self:GetQuestState(campaignId, questId)
    if qState.status == "active" or qState.status == "completed" then
        return false
    end

    if quest.minLevel and UnitLevel("player") < quest.minLevel then
        return false
    end

    if quest.requiresQuest then
        return self:IsQuestCompleted(campaignId, quest.requiresQuest)
    end

    -- Deblocage sequentiel par defaut au sein de la campagne
    if quest._index > 1 and campaign.sequentialQuests ~= false then
        local prevQuest = campaign.quests[quest._index - 1]
        if prevQuest and not self:IsQuestCompleted(campaignId, prevQuest.id) then
            return false
        end
    end

    return true
end

function CampaignManager:AcceptQuest(campaignId, questId)
    if not self:IsQuestAvailable(campaignId, questId) then
        return false, "Quete non disponible."
    end

    local campaign = self:GetCampaign(campaignId)
    local quest = self:GetQuest(campaignId, questId)
    local cState = self:EnsureCampaignState(campaignId)
    local qState = self:GetQuestState(campaignId, questId)

    if not cState.startedAt then
        cState.startedAt = time()
    end

    cState.activeQuestId = questId
    qState.status = "active"
    qState.currentStepIndex = (#quest.steps > 0) and 1 or 0
    qState.objectives = {}

    if qState.currentStepIndex > 0 then
        self:InitializeStepObjectives(qState, quest.steps[qState.currentStepIndex])
    end

    FEQ:PlaySafeSound("IG_QUEST_LIST_OPEN")
    FEQ:Print("Quete acceptee : |cffffd100" .. (quest.title or quest.id) .. "|r (" .. (campaign.title or campaign.id) .. ")")
    FEQ:FireCallback("QUEST_ACCEPTED", campaignId, questId)
    FEQ:FireCallback("PROGRESSION_UPDATED")
    return true
end

function CampaignManager:InitializeStepObjectives(qState, step)
    if not step or not step.objectives then
        return
    end
    for _, obj in ipairs(step.objectives) do
        if not qState.objectives[obj.id] then
            qState.objectives[obj.id] = {
                progress = 0,
                completed = false,
            }
        end
    end
end

function CampaignManager:GetCurrentStep(campaignId, questId)
    local quest = self:GetQuest(campaignId, questId)
    local qState = self:GetQuestState(campaignId, questId)
    if not quest or not qState or qState.status ~= "active" then
        return nil, 0
    end
    return quest.steps[qState.currentStepIndex], qState.currentStepIndex
end

function CampaignManager:UpdateObjectiveProgress(campaignId, questId, objectiveId, amount, isAbsolute)
    local quest = self:GetQuest(campaignId, questId)
    local qState = self:GetQuestState(campaignId, questId)
    if not quest or not qState or qState.status ~= "active" then
        return false
    end

    local step = quest.steps[qState.currentStepIndex]
    if not step or not step.objectives then
        return false
    end

    local targetObj = nil
    for _, obj in ipairs(step.objectives) do
        if obj.id == objectiveId then
            targetObj = obj
            break
        end
    end
    if not targetObj then
        return false
    end

    local required = tonumber(targetObj.requiredCount) or 1
    local objState = qState.objectives[objectiveId] or { progress = 0, completed = false }
    if objState.completed then
        return false
    end

    local newProgress = isAbsolute and (amount or 0) or (objState.progress + (amount or 1))
    if newProgress >= required then
        newProgress = required
        objState.completed = true
    end
    objState.progress = newProgress
    qState.objectives[objectiveId] = objState

    FEQ:FireCallback("OBJECTIVE_UPDATED", campaignId, questId, objectiveId, newProgress, required)
    FEQ:FireCallback("PROGRESSION_UPDATED")

    if self:AreStepObjectivesComplete(qState, step) then
        self:AdvanceQuestStep(campaignId, questId)
    end

    return true
end

function CampaignManager:AreStepObjectivesComplete(qState, step)
    if not step or not step.objectives or #step.objectives == 0 then
        return true
    end
    for _, obj in ipairs(step.objectives) do
        local objState = qState.objectives[obj.id]
        if not objState or not objState.completed then
            return false
        end
    end
    return true
end

function CampaignManager:AdvanceQuestStep(campaignId, questId)
    local quest = self:GetQuest(campaignId, questId)
    local qState = self:GetQuestState(campaignId, questId)
    if not quest or not qState or qState.status ~= "active" then
        return
    end

    local nextIndex = qState.currentStepIndex + 1
    if nextIndex <= #quest.steps then
        qState.currentStepIndex = nextIndex
        self:InitializeStepObjectives(qState, quest.steps[nextIndex])
        FEQ:Print("Etape suivante : |cff00ff96" .. (quest.steps[nextIndex].title or ("Etape " .. nextIndex)) .. "|r")
        FEQ:FireCallback("QUEST_STEP_ADVANCED", campaignId, questId, nextIndex)
        FEQ:FireCallback("PROGRESSION_UPDATED")
    else
        self:CompleteQuest(campaignId, questId)
    end
end

function CampaignManager:CompleteQuest(campaignId, questId)
    local campaign = self:GetCampaign(campaignId)
    local quest = self:GetQuest(campaignId, questId)
    local cState = self:EnsureCampaignState(campaignId)
    local qState = self:GetQuestState(campaignId, questId)
    if not campaign or not quest or not cState or not qState then
        return false
    end

    qState.status = "completed"
    cState.completedQuests[questId] = true
    if cState.activeQuestId == questId then
        cState.activeQuestId = nil
    end

    FEQ:PlaySafeSound("IG_QUEST_LIST_COMPLETE")
    FEQ:Print("Quete terminee : |cffffd100" .. (quest.title or quest.id) .. "|r")
    FEQ:FireCallback("QUEST_COMPLETED", campaignId, questId)

    -- Verifie si toute la campagne est terminee
    local allDone = true
    for _, q in ipairs(campaign.quests) do
        if not cState.completedQuests[q.id] then
            allDone = false
            break
        end
    end

    if allDone and #campaign.quests > 0 then
        cState.completed = true
        cState.completedAt = time()
        FEQ:Print("Campagne terminee : |cff00ff96" .. (campaign.title or campaign.id) .. "|r !")
        FEQ:FireCallback("CAMPAIGN_COMPLETED", campaignId)
        self:RefreshUnlocks()
    end

    FEQ:FireCallback("PROGRESSION_UPDATED")
    return true
end

-- ============================================================================
-- Lecture de progression
-- ============================================================================
function CampaignManager:GetCampaignProgress(campaignId)
    local campaign = self:GetCampaign(campaignId)
    local cState = self:EnsureCampaignState(campaignId)
    if not campaign or not cState then
        return 0, 0, 0
    end

    local total = #campaign.quests
    if total == 0 then
        return 0, 0, cState.completed and 100 or 0
    end

    local completed = 0
    for _, q in ipairs(campaign.quests) do
        if cState.completedQuests[q.id] then
            completed = completed + 1
        end
    end

    local percent = math.floor((completed / total) * 100)
    return completed, total, percent
end

function CampaignManager:GetActiveQuests()
    local active = {}
    for _, campaign in ipairs(self.orderedCampaigns) do
        local cState = self:EnsureCampaignState(campaign.id)
        if cState and cState.unlocked and not cState.completed then
            for _, quest in ipairs(campaign.quests) do
                local qState = self:GetQuestState(campaign.id, quest.id)
                if qState and qState.status == "active" then
                    table.insert(active, {
                        campaign = campaign,
                        quest = quest,
                        questState = qState,
                    })
                end
            end
        end
    end
    return active
end

function CampaignManager:ResetAllProgression()
    if not FEQ.charDB then
        return
    end
    FEQ.charDB.campaigns = {}
    FEQ.charDB.seenPopups = {}
    self:InitializeProgression()
    FEQ:Print("Progression reinitialisee pour ce personnage.")
end
