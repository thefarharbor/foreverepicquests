local _, FEQ = ...

local PopupFrame = {}
FEQ.PopupFrame = PopupFrame

PopupFrame.queue = {}
PopupFrame.currentEntry = nil
PopupFrame.frame = nil

-- ============================================================================
-- Creation de la fenetre Pop-up (BackdropTemplate compatible 1.60.1)
-- ============================================================================
function PopupFrame:CreateUI()
    if self.frame then
        return self.frame
    end

    local f = CreateFrame("Frame", "FEQ_PopupFrame", UIParent, "BackdropTemplate")
    f:SetSize(420, 290)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    f:Hide()

    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
            tile = true,
            tileSize = 32,
            edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
        f:SetBackdropColor(0.05, 0.05, 0.08, 0.94)
    end

    f:SetScript("OnDragStart", function(selfFrame)
        selfFrame:StartMoving()
    end)
    f:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        local point, _, relativePoint, xOfs, yOfs = selfFrame:GetPoint()
        if FEQ.db and FEQ.db.popup then
            FEQ.db.popup.point = { point, relativePoint, xOfs, yOfs }
        end
    end)

    -- Bouton fermer (croix)
    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
    closeBtn:SetScript("OnClick", function()
        PopupFrame:DismissCurrent()
    end)

    -- Badge campagne
    local campaignLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    campaignLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -18)
    campaignLabel:SetPoint("TOPRIGHT", f, "TOPRIGHT", -36, -18)
    campaignLabel:SetJustifyH("LEFT")
    campaignLabel:SetTextColor(0.0, 0.85, 0.72)
    f.campaignLabel = campaignLabel

    -- Titre de quete
    local titleLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    titleLabel:SetPoint("TOPLEFT", campaignLabel, "BOTTOMLEFT", 0, -6)
    titleLabel:SetPoint("TOPRIGHT", f, "TOPRIGHT", -24, -36)
    titleLabel:SetJustifyH("LEFT")
    titleLabel:SetTextColor(1, 0.82, 0)
    f.titleLabel = titleLabel

    -- Source du declencheur (PNJ / Lieu)
    local sourceLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sourceLabel:SetPoint("TOPLEFT", titleLabel, "BOTTOMLEFT", 0, -4)
    sourceLabel:SetPoint("TOPRIGHT", f, "TOPRIGHT", -24, -60)
    sourceLabel:SetJustifyH("LEFT")
    sourceLabel:SetTextColor(0.75, 0.75, 0.8)
    f.sourceLabel = sourceLabel

    -- Zone scrollable pour le texte narratif
    local scrollFrame = CreateFrame("ScrollFrame", "FEQ_PopupScrollFrame", f, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", sourceLabel, "BOTTOMLEFT", 0, -10)
    scrollFrame:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -32, 54)

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(350, 140)
    scrollFrame:SetScrollChild(content)

    local bodyText = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    bodyText:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    bodyText:SetWidth(345)
    bodyText:SetJustifyH("LEFT")
    bodyText:SetJustifyV("TOP")
    f.bodyText = bodyText
    f.scrollContent = content

    -- Bouton Accepter
    local acceptBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    acceptBtn:SetSize(145, 26)
    acceptBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 22, 18)
    acceptBtn:SetText("Accepter la quete")
    acceptBtn:SetScript("OnClick", function()
        PopupFrame:AcceptCurrent()
    end)
    f.acceptBtn = acceptBtn

    -- Bouton Plus tard
    local laterBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    laterBtn:SetSize(120, 26)
    laterBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -22, 18)
    laterBtn:SetText("Plus tard")
    laterBtn:SetScript("OnClick", function()
        PopupFrame:DismissCurrent()
    end)
    f.laterBtn = laterBtn

    if FEQ.db and FEQ.db.popup and FEQ.db.popup.point then
        local p = FEQ.db.popup.point
        f:ClearAllPoints()
        f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end

    self.frame = f
    return f
end

-- ============================================================================
-- Gestion de la file d'attente de pop-ups
-- ============================================================================
function PopupFrame:EnqueueQuestPopup(campaign, quest)
    if not campaign or not quest then
        return
    end

    if self.currentEntry and self.currentEntry.campaign.id == campaign.id and self.currentEntry.quest.id == quest.id then
        return
    end
    for _, item in ipairs(self.queue) do
        if item.campaign.id == campaign.id and item.quest.id == quest.id then
            return
        end
    end

    table.insert(self.queue, { campaign = campaign, quest = quest })
    if not self.currentEntry then
        self:ShowNext()
    end
end

function PopupFrame:ShowNext()
    if #self.queue == 0 then
        self.currentEntry = nil
        if self.frame then
            self.frame:Hide()
        end
        return
    end

    local nextEntry = table.remove(self.queue, 1)
    if not FEQ.CampaignManager:IsQuestAvailable(nextEntry.campaign.id, nextEntry.quest.id) then
        self:ShowNext()
        return
    end

    self.currentEntry = nextEntry
    local f = self:CreateUI()
    local campaign = nextEntry.campaign
    local quest = nextEntry.quest

    f.campaignLabel:SetText("CAMPAGNE : " .. (campaign.title or campaign.id))
    f.titleLabel:SetText(quest.title or quest.id)

    local sourceText = ""
    if quest.trigger then
        if quest.trigger.sourceLabel then
            sourceText = quest.trigger.sourceLabel
        elseif quest.trigger.type == "npc" then
            sourceText = "Approche d'un PNJ"
        elseif quest.trigger.type == "coords" then
            sourceText = "Lieu decouvert"
        elseif quest.trigger.type == "auto" then
            sourceText = "Evenement de campagne"
        end
    end
    f.sourceLabel:SetText(sourceText)

    local body = quest.description or ""
    if quest.steps and quest.steps[1] and quest.steps[1].description then
        body = body .. "\n\n|cffffd100Premier objectif :|r\n" .. quest.steps[1].description
    end
    f.bodyText:SetText(body)
    f.scrollContent:SetHeight(math.max(120, f.bodyText:GetStringHeight() + 12))

    FEQ:PlaySafeSound("IG_QUEST_LIST_OPEN")
    f:Show()
end

function PopupFrame:AcceptCurrent()
    if not self.currentEntry then
        return
    end
    local entry = self.currentEntry
    self.currentEntry = nil
    FEQ.CampaignManager:AcceptQuest(entry.campaign.id, entry.quest.id)

    if FEQ.db and FEQ.db.popup and FEQ.db.popup.autoShowJournalOnAccept and FEQ.JournalFrame then
        FEQ.JournalFrame:ShowCampaign(entry.campaign.id)
    end

    self:ShowNext()
end

function PopupFrame:DismissCurrent()
    self.currentEntry = nil
    self:ShowNext()
end
