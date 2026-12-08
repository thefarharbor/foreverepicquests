local _, FEQ = ...

local JournalFrame = {}
FEQ.JournalFrame = JournalFrame

JournalFrame.frame = nil
JournalFrame.mode = "grid" -- "grid" | "detail"
JournalFrame.selectedCampaignId = nil
JournalFrame.selectedQuestId = nil
JournalFrame.filterMode = "all" -- "all" | "unlocked" | "completed" | "locked"
JournalFrame.searchQuery = ""
JournalFrame.cardPool = {}
JournalFrame.questBtnPool = {}

-- ============================================================================
-- Palette "Modern WoW Classic" (inspiree Dungeon Journal / DungeonQuestAtlas)
-- ============================================================================
local COLORS = {
    bgDark       = { 0.055, 0.045, 0.038, 0.97 },
    bgPanel      = { 0.085, 0.070, 0.055, 0.92 },
    bgHeader     = { 0.070, 0.056, 0.044, 0.98 },
    bgCard       = { 0.110, 0.090, 0.072, 0.96 },
    bgPill       = { 0.100, 0.082, 0.065, 0.95 },
    bgPillHover  = { 0.170, 0.135, 0.095, 0.98 },
    borderBronze = { 0.440, 0.340, 0.200, 0.90 },
    borderGold   = { 0.900, 0.720, 0.280, 1.00 },
    borderDim    = { 0.250, 0.200, 0.140, 0.75 },
    gold         = { 1.000, 0.820, 0.000 },
    cream        = { 0.920, 0.880, 0.780 },
    muted        = { 0.620, 0.580, 0.520 },
    green        = { 0.250, 0.900, 0.520 },
    teal         = { 0.000, 0.820, 0.700 },
    red          = { 0.900, 0.350, 0.320 },
}

local DEFAULT_BANNER_PALETTES = {
    { 0.16, 0.28, 0.24 }, -- Vert-bleu rives / foret
    { 0.34, 0.16, 0.12 }, -- Braise / forge
    { 0.18, 0.22, 0.32 }, -- Nuit / ruines
    { 0.28, 0.22, 0.12 }, -- Or / sable
}

local function ApplyModernBackdrop(frame, bgColor, borderColor, edgeSize)
    if not frame.SetBackdrop then
        return
    end
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false,
        edgeSize = edgeSize or 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    frame:SetBackdropColor(bgColor[1], bgColor[2], bgColor[3], bgColor[4] or 1)
    frame:SetBackdropBorderColor(borderColor[1], borderColor[2], borderColor[3], borderColor[4] or 1)
end

local function ApplyGradient(tex, orientation, r1, g1, b1, a1, r2, g2, b2, a2)
    if CreateColor and tex.SetGradient then
        local ok = pcall(tex.SetGradient, tex, orientation, CreateColor(r1, g1, b1, a1), CreateColor(r2, g2, b2, a2))
        if ok then
            return
        end
    end
    tex:SetColorTexture((r1 + r2) * 0.5, (g1 + g2) * 0.5, (b1 + b2) * 0.5, math.max(a1, a2) * 0.6)
end

local function CreatePillButton(parent, width, height, text, onClick)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, height)
    ApplyModernBackdrop(btn, COLORS.bgPill, COLORS.borderBronze, 1)

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("CENTER", btn, "CENTER", 0, 0)
    label:SetText(text or "")
    label:SetTextColor(COLORS.cream[1], COLORS.cream[2], COLORS.cream[3])
    btn.label = label

    btn:SetScript("OnEnter", function(selfBtn)
        if not selfBtn.isActive then
            ApplyModernBackdrop(selfBtn, COLORS.bgPillHover, COLORS.borderGold, 1)
        end
    end)
    btn:SetScript("OnLeave", function(selfBtn)
        if not selfBtn.isActive then
            ApplyModernBackdrop(selfBtn, COLORS.bgPill, COLORS.borderBronze, 1)
        end
    end)
    btn:SetScript("OnClick", function(selfBtn)
        if onClick then
            onClick(selfBtn)
        end
    end)

    function btn:SetActive(active)
        self.isActive = active and true or false
        if self.isActive then
            ApplyModernBackdrop(self, COLORS.bgPillHover, COLORS.borderGold, 1)
            self.label:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
        else
            ApplyModernBackdrop(self, COLORS.bgPill, COLORS.borderBronze, 1)
            self.label:SetTextColor(COLORS.cream[1], COLORS.cream[2], COLORS.cream[3])
        end
    end

    return btn
end

local function CreateCategoryCircle(parent, iconPath, tooltipText, filterKey)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(38, 38)
    btn.filterKey = filterKey

    local ring = btn:CreateTexture(nil, "BACKGROUND")
    ring:SetPoint("TOPLEFT", btn, "TOPLEFT", -3, 3)
    ring:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 3, -3)
    ring:SetTexture("Interface\\Buttons\\WHITE8X8")
    ring:SetVertexColor(COLORS.borderBronze[1], COLORS.borderBronze[2], COLORS.borderBronze[3], 0.9)
    btn.ring = ring

    local bg = btn:CreateTexture(nil, "BORDER")
    bg:SetAllPoints(btn)
    bg:SetColorTexture(0.05, 0.04, 0.03, 1)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
    icon:SetTexture(iconPath)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icon = icon

    local highlight = btn:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints(icon)
    highlight:SetColorTexture(1, 0.85, 0.3, 0.2)

    btn:SetScript("OnEnter", function(selfBtn)
        if GameTooltip then
            GameTooltip:SetOwner(selfBtn, "ANCHOR_BOTTOM")
            GameTooltip:SetText(tooltipText, 1, 0.82, 0)
            GameTooltip:Show()
        end
    end)
    btn:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)
    btn:SetScript("OnClick", function()
        JournalFrame.filterMode = filterKey
        JournalFrame.mode = "grid"
        JournalFrame:Refresh()
    end)

    function btn:SetSelected(selected)
        if selected then
            self.ring:SetVertexColor(COLORS.borderGold[1], COLORS.borderGold[2], COLORS.borderGold[3], 1)
            self.icon:SetVertexColor(1, 1, 1)
        else
            self.ring:SetVertexColor(COLORS.borderBronze[1], COLORS.borderBronze[2], COLORS.borderBronze[3], 0.65)
            self.icon:SetVertexColor(0.72, 0.70, 0.66)
        end
    end

    return btn
end

-- ============================================================================
-- Creation de la fenetre principale (style Dungeon Journal / Classic Moderne)
-- ============================================================================
function JournalFrame:CreateUI()
    if self.frame then
        return self.frame
    end

    local f = CreateFrame("Frame", "FEQ_JournalFrame", UIParent, "BackdropTemplate")
    f:SetSize(880, 560)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    f:Hide()
    ApplyModernBackdrop(f, COLORS.bgDark, COLORS.borderBronze, 2)

    -- Liseret dore interieur subtil
    local innerBorder = CreateFrame("Frame", nil, f, "BackdropTemplate")
    innerBorder:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -4)
    innerBorder:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 4)
    ApplyModernBackdrop(innerBorder, { 0, 0, 0, 0 }, COLORS.borderDim, 1)

    f:SetScript("OnDragStart", function(selfFrame)
        selfFrame:StartMoving()
    end)
    f:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        local point, _, relativePoint, xOfs, yOfs = selfFrame:GetPoint()
        if FEQ.db and FEQ.db.journal then
            FEQ.db.journal.point = { point, relativePoint, xOfs, yOfs }
        end
    end)
    table.insert(UISpecialFrames, "FEQ_JournalFrame")

    -- ------------------------------------------------------------------------
    -- Barre d'en-tete (Recherche a gauche, Titre au centre, Actions a droite)
    -- ------------------------------------------------------------------------
    local header = CreateFrame("Frame", nil, f, "BackdropTemplate")
    header:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -6)
    header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
    header:SetHeight(42)
    ApplyModernBackdrop(header, COLORS.bgHeader, COLORS.borderDim, 1)

    local closeBtn = CreateFrame("Button", nil, header, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", header, "TOPRIGHT", -2, -4)

    -- Barre de recherche
    local searchBoxWrap = CreateFrame("Frame", nil, header, "BackdropTemplate")
    searchBoxWrap:SetSize(240, 26)
    searchBoxWrap:SetPoint("LEFT", header, "LEFT", 12, 0)
    ApplyModernBackdrop(searchBoxWrap, { 0.035, 0.030, 0.025, 0.95 }, COLORS.borderBronze, 1)

    local searchIcon = searchBoxWrap:CreateTexture(nil, "ARTWORK")
    searchIcon:SetSize(14, 14)
    searchIcon:SetPoint("LEFT", searchBoxWrap, "LEFT", 8, 0)
    searchIcon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    searchIcon:SetVertexColor(0.75, 0.70, 0.60)

    local searchBox = CreateFrame("EditBox", "FEQ_SearchBox", searchBoxWrap)
    searchBox:SetPoint("LEFT", searchIcon, "RIGHT", 6, 0)
    searchBox:SetPoint("RIGHT", searchBoxWrap, "RIGHT", -8, 0)
    searchBox:SetHeight(22)
    searchBox:SetAutoFocus(false)
    searchBox:SetFontObject("GameFontHighlightSmall")
    searchBox:SetTextColor(COLORS.cream[1], COLORS.cream[2], COLORS.cream[3])

    local placeholder = searchBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    placeholder:SetPoint("LEFT", searchBox, "LEFT", 0, 0)
    placeholder:SetText("Rechercher une campagne...")
    f.searchPlaceholder = placeholder

    searchBox:SetScript("OnTextChanged", function(selfBox)
        local txt = selfBox:GetText() or ""
        placeholder:SetShown(txt == "")
        JournalFrame.searchQuery = string.lower(strtrim(txt))
        if JournalFrame.mode == "grid" then
            JournalFrame:Refresh()
        end
    end)
    searchBox:SetScript("OnEscapePressed", function(selfBox)
        selfBox:ClearFocus()
    end)
    searchBox:SetScript("OnEnterPressed", function(selfBox)
        selfBox:ClearFocus()
    end)
    f.searchBox = searchBox

    -- Titre central
    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("CENTER", header, "CENTER", 0, 0)
    title:SetText("Journal des campagnes")
    title:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    f.headerTitle = title

    -- Boutons d'action a droite du header
    local backBtn = CreatePillButton(header, 165, 24, "< Retour aux campagnes", function()
        JournalFrame.mode = "grid"
        JournalFrame:Refresh()
    end)
    backBtn:SetPoint("RIGHT", closeBtn, "LEFT", -8, 0)
    backBtn:Hide()
    f.backBtn = backBtn

    local resetBtn = CreatePillButton(header, 95, 24, "Reinitialiser", function()
        FEQ.CampaignManager:ResetAllProgression()
        JournalFrame:Refresh()
    end)
    resetBtn:SetPoint("RIGHT", closeBtn, "LEFT", -8, 0)
    f.resetBtn = resetBtn

    -- ------------------------------------------------------------------------
    -- Barre de filtres & categories (icones circulaires + pilules d'etat)
    -- ------------------------------------------------------------------------
    local filterBar = CreateFrame("Frame", nil, f)
    filterBar:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 6, -6)
    filterBar:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -6, -6)
    filterBar:SetHeight(48)

    local divLine = filterBar:CreateTexture(nil, "ARTWORK")
    divLine:SetHeight(1)
    divLine:SetPoint("BOTTOMLEFT", filterBar, "BOTTOMLEFT", 6, 0)
    divLine:SetPoint("BOTTOMRIGHT", filterBar, "BOTTOMRIGHT", -6, 0)
    divLine:SetColorTexture(COLORS.borderBronze[1], COLORS.borderBronze[2], COLORS.borderBronze[3], 0.6)

    f.catButtons = {}
    local categories = {
        { key = "all",       icon = "Interface\\Icons\\INV_Misc_Map_01",    tip = "Toutes les campagnes" },
        { key = "unlocked",  icon = "Interface\\Icons\\INV_Misc_Book_09",   tip = "Campagnes debloquees / en cours" },
        { key = "completed", icon = "Interface\\Icons\\INV_Crown_01",     tip = "Campagnes terminees" },
        { key = "locked",    icon = "Interface\\Icons\\INV_Misc_Key_03",    tip = "Campagnes verrouillees" },
    }
    for idx, cat in ipairs(categories) do
        local cBtn = CreateCategoryCircle(filterBar, cat.icon, cat.tip, cat.key)
        cBtn:SetPoint("LEFT", filterBar, "LEFT", 12 + (idx - 1) * 48, 2)
        f.catButtons[cat.key] = cBtn
    end

    -- Pilules de filtre + resume global a droite
    f.filterPills = {}
    local pillDefs = {
        { key = "all",       label = "Toutes",     w = 72 },
        { key = "unlocked",  label = "En cours",   w = 82 },
        { key = "completed", label = "Terminees",  w = 88 },
    }
    local rightAnchor = filterBar
    for i = #pillDefs, 1, -1 do
        local pd = pillDefs[i]
        local pBtn = CreatePillButton(filterBar, pd.w, 26, pd.label, function()
            JournalFrame.filterMode = pd.key
            JournalFrame.mode = "grid"
            JournalFrame:Refresh()
        end)
        if i == #pillDefs then
            pBtn:SetPoint("RIGHT", rightAnchor, "RIGHT", -12, 2)
        else
            pBtn:SetPoint("RIGHT", f.filterPills[pillDefs[i + 1].key], "LEFT", -8, 0)
        end
        f.filterPills[pd.key] = pBtn
    end

    local globalStats = filterBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    globalStats:SetPoint("RIGHT", f.filterPills["all"], "LEFT", -16, 2)
    globalStats:SetTextColor(COLORS.muted[1], COLORS.muted[2], COLORS.muted[3])
    f.globalStats = globalStats

    -- ------------------------------------------------------------------------
    -- Vue 1 : Grille de cartes campagnes (2 colonnes style Dungeon Journal)
    -- ------------------------------------------------------------------------
    local gridContainer = CreateFrame("Frame", nil, f)
    gridContainer:SetPoint("TOPLEFT", filterBar, "BOTTOMLEFT", 6, -10)
    gridContainer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)
    f.gridContainer = gridContainer

    local gridScroll = CreateFrame("ScrollFrame", "FEQ_GridScroll", gridContainer, "UIPanelScrollFrameTemplate")
    gridScroll:SetPoint("TOPLEFT", gridContainer, "TOPLEFT", 0, 0)
    gridScroll:SetPoint("BOTTOMRIGHT", gridContainer, "BOTTOMRIGHT", -24, 0)

    local gridContent = CreateFrame("Frame", nil, gridScroll)
    gridContent:SetSize(820, 420)
    gridScroll:SetScrollChild(gridContent)
    f.gridContent = gridContent

    local emptyLabel = gridContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    emptyLabel:SetPoint("CENTER", gridContainer, "CENTER", -12, 10)
    emptyLabel:SetWidth(520)
    emptyLabel:SetJustifyH("CENTER")
    emptyLabel:SetTextColor(COLORS.muted[1], COLORS.muted[2], COLORS.muted[3])
    emptyLabel:Hide()
    f.emptyLabel = emptyLabel

    -- ------------------------------------------------------------------------
    -- Vue 2 : Detail d'une campagne (Banniere + Quetes + Etapes/Objectifs)
    -- ------------------------------------------------------------------------
    local detailContainer = CreateFrame("Frame", nil, f)
    detailContainer:SetPoint("TOPLEFT", filterBar, "BOTTOMLEFT", 6, -10)
    detailContainer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)
    detailContainer:Hide()
    f.detailContainer = detailContainer

    -- En-tete banniere de campagne
    local detailBanner = CreateFrame("Frame", nil, detailContainer, "BackdropTemplate")
    detailBanner:SetPoint("TOPLEFT", detailContainer, "TOPLEFT", 4, 0)
    detailBanner:SetPoint("TOPRIGHT", detailContainer, "TOPRIGHT", -4, 0)
    detailBanner:SetHeight(104)
    ApplyModernBackdrop(detailBanner, COLORS.bgCard, COLORS.borderBronze, 1)
    f.detailBanner = detailBanner

    local bannerArt = detailBanner:CreateTexture(nil, "BACKGROUND")
    bannerArt:SetPoint("TOPLEFT", detailBanner, "TOPLEFT", 1, -1)
    bannerArt:SetPoint("BOTTOMRIGHT", detailBanner, "BOTTOMRIGHT", -1, 1)
    bannerArt:SetColorTexture(0.14, 0.22, 0.19, 0.6)
    f.detailBannerArt = bannerArt

    local bannerGrad = detailBanner:CreateTexture(nil, "BORDER")
    bannerGrad:SetAllPoints(bannerArt)
    ApplyGradient(bannerGrad, "HORIZONTAL", 0.04, 0.03, 0.02, 0.92, 0.04, 0.03, 0.02, 0.35)

    local detailIcon = detailBanner:CreateTexture(nil, "ARTWORK")
    detailIcon:SetSize(64, 64)
    detailIcon:SetPoint("LEFT", detailBanner, "LEFT", 16, 0)
    detailIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.detailIcon = detailIcon

    local detailTitle = detailBanner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    detailTitle:SetPoint("TOPLEFT", detailIcon, "TOPRIGHT", 14, 2)
    detailTitle:SetPoint("RIGHT", detailBanner, "RIGHT", -180, 0)
    detailTitle:SetJustifyH("LEFT")
    detailTitle:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    f.detailTitle = detailTitle

    local detailDesc = detailBanner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    detailDesc:SetPoint("TOPLEFT", detailTitle, "BOTTOMLEFT", 0, -4)
    detailDesc:SetPoint("RIGHT", detailBanner, "RIGHT", -20, 0)
    detailDesc:SetJustifyH("LEFT")
    detailDesc:SetTextColor(COLORS.cream[1], COLORS.cream[2], COLORS.cream[3])
    f.detailDesc = detailDesc

    local detailStatus = detailBanner:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    detailStatus:SetPoint("TOPRIGHT", detailBanner, "TOPRIGHT", -16, -14)
    f.detailStatus = detailStatus

    local detailBar = CreateFrame("StatusBar", nil, detailBanner, "BackdropTemplate")
    detailBar:SetPoint("BOTTOMLEFT", detailIcon, "BOTTOMRIGHT", 14, 2)
    detailBar:SetPoint("BOTTOMRIGHT", detailBanner, "BOTTOMRIGHT", -16, 12)
    detailBar:SetHeight(14)
    detailBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    detailBar:SetStatusBarColor(0.0, 0.72, 0.58)
    detailBar:SetMinMaxValues(0, 100)
    ApplyModernBackdrop(detailBar, { 0.02, 0.02, 0.02, 0.85 }, COLORS.borderDim, 1)

    local detailBarText = detailBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    detailBarText:SetPoint("CENTER", detailBar, "CENTER", 0, 0)
    f.detailBar = detailBar
    f.detailBarText = detailBarText

    -- Liste des quetes a gauche + details a droite
    local questListPanel = CreateFrame("Frame", nil, detailContainer, "BackdropTemplate")
    questListPanel:SetPoint("TOPLEFT", detailBanner, "BOTTOMLEFT", 0, -10)
    questListPanel:SetPoint("BOTTOMLEFT", detailContainer, "BOTTOMLEFT", 4, 0)
    questListPanel:SetWidth(295)
    ApplyModernBackdrop(questListPanel, COLORS.bgPanel, COLORS.borderDim, 1)

    local questListScroll = CreateFrame("ScrollFrame", "FEQ_QuestListScroll", questListPanel, "UIPanelScrollFrameTemplate")
    questListScroll:SetPoint("TOPLEFT", questListPanel, "TOPLEFT", 6, -8)
    questListScroll:SetPoint("BOTTOMRIGHT", questListPanel, "BOTTOMRIGHT", -24, 8)

    local questListContent = CreateFrame("Frame", nil, questListScroll)
    questListContent:SetSize(258, 300)
    questListScroll:SetScrollChild(questListContent)
    f.questListContent = questListContent

    local questDetailPanel = CreateFrame("Frame", nil, detailContainer, "BackdropTemplate")
    questDetailPanel:SetPoint("TOPLEFT", questListPanel, "TOPRIGHT", 10, 0)
    questDetailPanel:SetPoint("BOTTOMRIGHT", detailContainer, "BOTTOMRIGHT", -4, 0)
    ApplyModernBackdrop(questDetailPanel, COLORS.bgPanel, COLORS.borderDim, 1)

    local qTitle = questDetailPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    qTitle:SetPoint("TOPLEFT", questDetailPanel, "TOPLEFT", 16, -14)
    qTitle:SetPoint("TOPRIGHT", questDetailPanel, "TOPRIGHT", -16, -14)
    qTitle:SetJustifyH("LEFT")
    qTitle:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    f.qTitle = qTitle

    local qTriggerInfo = questDetailPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    qTriggerInfo:SetPoint("TOPLEFT", qTitle, "BOTTOMLEFT", 0, -4)
    qTriggerInfo:SetPoint("TOPRIGHT", questDetailPanel, "TOPRIGHT", -16, -36)
    qTriggerInfo:SetJustifyH("LEFT")
    f.qTriggerInfo = qTriggerInfo

    local qScroll = CreateFrame("ScrollFrame", "FEQ_QuestDetailScroll", questDetailPanel, "UIPanelScrollFrameTemplate")
    qScroll:SetPoint("TOPLEFT", qTriggerInfo, "BOTTOMLEFT", 0, -10)
    qScroll:SetPoint("BOTTOMRIGHT", questDetailPanel, "BOTTOMRIGHT", -28, 46)

    local qContent = CreateFrame("Frame", nil, qScroll)
    qContent:SetSize(480, 220)
    qScroll:SetScrollChild(qContent)

    local qBody = qContent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    qBody:SetPoint("TOPLEFT", qContent, "TOPLEFT", 0, 0)
    qBody:SetWidth(470)
    qBody:SetJustifyH("LEFT")
    qBody:SetJustifyV("TOP")
    f.qContent = qContent
    f.qBody = qBody

    local acceptBtn = CreatePillButton(questDetailPanel, 210, 28, "Accepter la quete", nil)
    acceptBtn:SetPoint("BOTTOMLEFT", questDetailPanel, "BOTTOMLEFT", 16, 12)
    acceptBtn:SetActive(true)
    acceptBtn:Hide()
    f.acceptBtn = acceptBtn

    if FEQ.db and FEQ.db.journal and FEQ.db.journal.point then
        local p = FEQ.db.journal.point
        f:ClearAllPoints()
        f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end

    FEQ:RegisterCallback("PROGRESSION_UPDATED", function()
        if f:IsShown() then
            JournalFrame:Refresh()
        end
    end)

    self.frame = f
    return f
end

-- ============================================================================
-- Cartes banniere de campagne (Grille 2 colonnes)
-- ============================================================================
function JournalFrame:GetOrCreateCard(index)
    if self.cardPool[index] then
        return self.cardPool[index]
    end

    local f = self.frame
    local card = CreateFrame("Button", nil, f.gridContent, "BackdropTemplate")
    card:SetSize(400, 118)
    ApplyModernBackdrop(card, COLORS.bgCard, COLORS.borderBronze, 1)

    -- Texture de fond (image custom, atlas ou degrade thematique)
    local bgArt = card:CreateTexture(nil, "BACKGROUND")
    bgArt:SetPoint("TOPLEFT", card, "TOPLEFT", 2, -2)
    bgArt:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -2, 2)
    card.bgArt = bgArt

    -- Texture de relief subtil (fond classique sombre garanti)
    local grain = card:CreateTexture(nil, "BACKGROUND", nil, 1)
    grain:SetAllPoints(bgArt)
    grain:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background-Dark")
    grain:SetAlpha(0.35)
    card.grain = grain

    -- Filigrane decoratif large a droite (donne de la profondeur a la carte)
    local watermark = card:CreateTexture(nil, "BACKGROUND", nil, 2)
    watermark:SetSize(114, 114)
    watermark:SetPoint("RIGHT", card, "RIGHT", -8, 0)
    watermark:SetTexCoord(0.12, 0.88, 0.12, 0.88)
    watermark:SetAlpha(0.18)
    card.watermark = watermark

    -- Degrade sombre gauche -> droite pour lisibilite parfaite
    local shadeH = card:CreateTexture(nil, "BORDER")
    shadeH:SetAllPoints(bgArt)
    ApplyGradient(shadeH, "HORIZONTAL", 0.03, 0.025, 0.02, 0.90, 0.03, 0.025, 0.02, 0.25)
    card.shadeH = shadeH

    -- Degrade sombre bas -> haut
    local shadeV = card:CreateTexture(nil, "BORDER", nil, 1)
    shadeV:SetAllPoints(bgArt)
    ApplyGradient(shadeV, "VERTICAL", 0.02, 0.02, 0.02, 0.82, 0.02, 0.02, 0.02, 0.10)
    card.shadeV = shadeV

    -- Embleme / icone de campagne a droite en filigrane encadre
    local iconFrame = CreateFrame("Frame", nil, card, "BackdropTemplate")
    iconFrame:SetSize(48, 48)
    iconFrame:SetPoint("RIGHT", card, "RIGHT", -16, -4)
    ApplyModernBackdrop(iconFrame, { 0.04, 0.03, 0.02, 0.85 }, COLORS.borderBronze, 1)
    card.iconFrame = iconFrame

    local icon = iconFrame:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", iconFrame, "TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", iconFrame, "BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    card.icon = icon

    -- Titre en haut a gauche
    local title = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -12)
    title:SetPoint("RIGHT", card, "RIGHT", -135, 0)
    title:SetJustifyH("LEFT")
    card.title = title

    -- Sous-titre / zone sous le titre
    local subtitle = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetPoint("RIGHT", iconFrame, "LEFT", -12, 0)
    subtitle:SetJustifyH("LEFT")
    subtitle:SetTextColor(0.80, 0.76, 0.68)
    card.subtitle = subtitle

    -- Icone statut + compteur de quetes en haut a droite (style "5/5 quetes")
    local questCount = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    questCount:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -14)
    questCount:SetTextColor(COLORS.cream[1], COLORS.cream[2], COLORS.cream[3])
    card.questCount = questCount

    local statusIcon = card:CreateTexture(nil, "OVERLAY")
    statusIcon:SetSize(16, 16)
    statusIcon:SetPoint("RIGHT", questCount, "LEFT", -5, 0)
    card.statusIcon = statusIcon

    -- Etiquette bas-gauche (style "LV 13-20")
    local levelLabel = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    levelLabel:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 14, 12)
    levelLabel:SetTextColor(0.85, 0.80, 0.68)
    card.levelLabel = levelLabel

    -- Barre de progression fine tout en bas de la carte
    local bar = CreateFrame("StatusBar", nil, card)
    bar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 2, 2)
    bar:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -2, 2)
    bar:SetHeight(4)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetMinMaxValues(0, 100)
    card.bar = bar

    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints(bar)
    barBg:SetColorTexture(0, 0, 0, 0.65)

    -- Hover border highlight
    card:SetScript("OnEnter", function(selfCard)
        ApplyModernBackdrop(selfCard, COLORS.bgCard, COLORS.borderGold, 1)
    end)
    card:SetScript("OnLeave", function(selfCard)
        local border = selfCard.isCompleted and { 0.25, 0.65, 0.42, 0.9 } or COLORS.borderBronze
        ApplyModernBackdrop(selfCard, COLORS.bgCard, border, 1)
    end)

    self.cardPool[index] = card
    return card
end

function JournalFrame:PassesFilter(campaign)
    local unlocked = FEQ.CampaignManager:IsCampaignUnlocked(campaign.id)
    local completed = FEQ.CampaignManager:IsCampaignCompleted(campaign.id)

    if self.filterMode == "unlocked" and (not unlocked or completed) then
        return false
    elseif self.filterMode == "completed" and not completed then
        return false
    elseif self.filterMode == "locked" and unlocked then
        return false
    end

    if self.searchQuery and self.searchQuery ~= "" then
        local hay = string.lower((campaign.title or "") .. " " .. (campaign.zoneLabel or "") .. " " .. (campaign.description or ""))
        if not hay:find(self.searchQuery, 1, true) then
            return false
        end
    end

    return true
end

function JournalFrame:RenderGrid()
    local f = self.frame
    f.gridContainer:Show()
    f.detailContainer:Hide()
    f.backBtn:Hide()
    f.resetBtn:Show()
    f.headerTitle:SetText("Journal des campagnes")

    for _, card in ipairs(self.cardPool) do
        card:Hide()
    end

    local allCampaigns = FEQ.CampaignManager:GetOrderedCampaigns()
    local filtered = {}
    for _, c in ipairs(allCampaigns) do
        if self:PassesFilter(c) then
            table.insert(filtered, c)
        end
    end

    if #allCampaigns == 0 then
        f.emptyLabel:SetText("Aucune campagne enregistree.\nAjoutez vos campagnes dans Campaigns/Registry.lua ou via un fichier dedie.")
        f.emptyLabel:Show()
        return
    elseif #filtered == 0 then
        f.emptyLabel:SetText("Aucune campagne ne correspond a ce filtre ou a cette recherche.")
        f.emptyLabel:Show()
        return
    end
    f.emptyLabel:Hide()

    local colWidth = 402
    local rowHeight = 128
    local cols = 2

    for i, campaign in ipairs(filtered) do
        local card = self:GetOrCreateCard(i)
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)

        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", f.gridContent, "TOPLEFT", 6 + col * (colWidth + 12), -2 - row * rowHeight)

        local unlocked = FEQ.CampaignManager:IsCampaignUnlocked(campaign.id)
        local completed = FEQ.CampaignManager:IsCampaignCompleted(campaign.id)
        local doneCount, totalCount, pct = FEQ.CampaignManager:GetCampaignProgress(campaign.id)

        card.isCompleted = completed
        card.title:SetText(campaign.title or campaign.id)
        card.subtitle:SetText(campaign.zoneLabel or campaign.description or "")

        local qLabel = (totalCount == 1) and "quete" or "quetes"
        card.questCount:SetText(string.format("%d/%d %s", doneCount, totalCount, qLabel))

        local levelStr = campaign.levelRange or ("Campagne #" .. (campaign.order or i))
        card.levelLabel:SetText(levelStr)

        -- Artwork / palette
        local pal = campaign.bannerColor or DEFAULT_BANNER_PALETTES[((i - 1) % #DEFAULT_BANNER_PALETTES) + 1]
        local hasCustomArt = false
        if campaign.bannerAtlas and card.bgArt.SetAtlas then
            pcall(card.bgArt.SetAtlas, card.bgArt, campaign.bannerAtlas)
            card.bgArt:SetTexCoord(0, 1, 0, 1)
            card.bgArt:SetVertexColor(1, 1, 1, unlocked and 0.95 or 0.45)
            hasCustomArt = true
        elseif campaign.bannerTexture then
            card.bgArt:SetTexture(campaign.bannerTexture)
            local tc = campaign.bannerTexCoord
            if type(tc) == "table" and #tc == 4 then
                card.bgArt:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
            else
                card.bgArt:SetTexCoord(0, 1, 0, 1)
            end
            card.bgArt:SetVertexColor(1, 1, 1, unlocked and 0.95 or 0.45)
            hasCustomArt = true
        else
            card.bgArt:SetTexCoord(0, 1, 0, 1)
            ApplyGradient(card.bgArt, "HORIZONTAL", pal[1] * 0.65, pal[2] * 0.65, pal[3] * 0.65, 0.95, pal[1] * 1.25, pal[2] * 1.25, pal[3] * 1.25, 0.95)
        end

        card.grain:SetShown(not hasCustomArt)
        if campaign.watermarkTexture and not hasCustomArt then
            card.watermark:SetTexture(campaign.watermarkTexture)
            card.watermark:Show()
        else
            card.watermark:Hide()
        end
        card.iconFrame:SetShown((not hasCustomArt) or campaign.showIconOnCard == true)

        local iconPath = campaign.icon or "Interface\\Icons\\INV_Misc_Map_01"
        card.icon:SetTexture(iconPath)
        if card.icon.SetDesaturated then
            pcall(card.icon.SetDesaturated, card.icon, not unlocked)
            pcall(card.watermark.SetDesaturated, card.watermark, not unlocked)
        end
        if card.bgArt.SetDesaturated then
            pcall(card.bgArt.SetDesaturated, card.bgArt, not unlocked)
        end

        -- Etat visuel (Terminee / Debloquee / Verrouillee)
        if completed then
            card.title:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
            card.statusIcon:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
            card.statusIcon:Show()
            card.bar:SetStatusBarColor(COLORS.green[1], COLORS.green[2], COLORS.green[3])
            ApplyModernBackdrop(card, COLORS.bgCard, { 0.25, 0.65, 0.42, 0.9 }, 1)
        elseif unlocked then
            card.title:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
            card.statusIcon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
            card.statusIcon:Show()
            card.bar:SetStatusBarColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
            ApplyModernBackdrop(card, COLORS.bgCard, COLORS.borderBronze, 1)
        else
            card.title:SetTextColor(COLORS.muted[1], COLORS.muted[2], COLORS.muted[3])
            card.statusIcon:SetTexture("Interface\\Icons\\INV_Misc_Key_03")
            card.statusIcon:Show()
            card.bar:SetStatusBarColor(0.35, 0.32, 0.28)
            ApplyModernBackdrop(card, { 0.07, 0.06, 0.05, 0.9 }, COLORS.borderDim, 1)
        end

        card.bar:SetValue(pct)

        card:SetScript("OnClick", function()
            JournalFrame.selectedCampaignId = campaign.id
            JournalFrame.selectedQuestId = nil
            JournalFrame.mode = "detail"
            JournalFrame:Refresh()
        end)
        card:Show()
    end

    local totalRows = math.ceil(#filtered / cols)
    f.gridContent:SetHeight(math.max(390, totalRows * rowHeight + 10))
end

-- ============================================================================
-- Vue detail d'une campagne (Selection de quetes + suivi d'etapes)
-- ============================================================================
function JournalFrame:GetOrCreateQuestButton(index)
    if self.questBtnPool[index] then
        return self.questBtnPool[index]
    end

    local f = self.frame
    local btn = CreateFrame("Button", nil, f.questListContent, "BackdropTemplate")
    btn:SetSize(256, 46)
    ApplyModernBackdrop(btn, COLORS.bgCard, COLORS.borderDim, 1)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("LEFT", btn, "LEFT", 10, 0)
    btn.icon = icon

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, 6)
    label:SetPoint("RIGHT", btn, "RIGHT", -8, 0)
    label:SetJustifyH("LEFT")
    btn.label = label

    local sub = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -2)
    sub:SetPoint("RIGHT", btn, "RIGHT", -8, 0)
    sub:SetJustifyH("LEFT")
    btn.sub = sub

    self.questBtnPool[index] = btn
    return btn
end

function JournalFrame:RenderDetail()
    local f = self.frame
    local campaign = self.selectedCampaignId and FEQ.CampaignManager:GetCampaign(self.selectedCampaignId)
    if not campaign then
        self.mode = "grid"
        self:RenderGrid()
        return
    end

    f.gridContainer:Hide()
    f.detailContainer:Show()
    f.backBtn:Show()
    f.resetBtn:Hide()
    f.headerTitle:SetText(campaign.title or campaign.id)

    local unlocked = FEQ.CampaignManager:IsCampaignUnlocked(campaign.id)
    local completed = FEQ.CampaignManager:IsCampaignCompleted(campaign.id)
    local doneCount, totalCount, pct = FEQ.CampaignManager:GetCampaignProgress(campaign.id)

    local pal = campaign.bannerColor or DEFAULT_BANNER_PALETTES[1]
    if campaign.bannerAtlas and f.detailBannerArt.SetAtlas then
        pcall(f.detailBannerArt.SetAtlas, f.detailBannerArt, campaign.bannerAtlas)
        f.detailBannerArt:SetTexCoord(0, 1, 0, 1)
        f.detailBannerArt:SetVertexColor(1, 1, 1, 0.9)
    elseif campaign.bannerTexture then
        f.detailBannerArt:SetTexture(campaign.bannerTexture)
        f.detailBannerArt:SetTexCoord(0, 1, 0.12, 0.88)
        f.detailBannerArt:SetVertexColor(1, 1, 1, 0.85)
    else
        f.detailBannerArt:SetTexCoord(0, 1, 0, 1)
        ApplyGradient(f.detailBannerArt, "HORIZONTAL", pal[1] * 0.7, pal[2] * 0.7, pal[3] * 0.7, 0.9, pal[1] * 1.2, pal[2] * 1.2, pal[3] * 1.2, 0.9)
    end

    f.detailIcon:SetTexture(campaign.icon or "Interface\\Icons\\INV_Misc_Map_01")
    f.detailTitle:SetText(campaign.title or campaign.id)
    f.detailDesc:SetText(campaign.description or "")

    if completed then
        f.detailStatus:SetText("|cff40e685Terminee|r")
        f.detailBar:SetStatusBarColor(COLORS.green[1], COLORS.green[2], COLORS.green[3])
    elseif unlocked then
        f.detailStatus:SetText("|cffffd100En cours|r")
        f.detailBar:SetStatusBarColor(COLORS.teal[1], COLORS.teal[2], COLORS.teal[3])
    else
        f.detailStatus:SetText("|cffff5a52Verrouillee|r")
        f.detailBar:SetStatusBarColor(0.45, 0.35, 0.30)
    end

    f.detailBar:SetValue(pct)
    f.detailBarText:SetText(string.format("%d%% (%d/%d quetes)", pct, doneCount, totalCount))

    -- Liste des quetes
    for _, btn in ipairs(self.questBtnPool) do
        btn:Hide()
    end

    if #campaign.quests == 0 then
        f.qTitle:SetText("Aucune quete")
        f.qTriggerInfo:SetText("")
        f.qBody:SetText("Cette campagne ne contient pas encore de quetes.")
        f.acceptBtn:Hide()
        return
    end

    -- Selection par defaut : quete active > disponible > premiere
    if not self.selectedQuestId or not FEQ.CampaignManager:GetQuest(campaign.id, self.selectedQuestId) then
        local fallbackId = campaign.quests[1].id
        for _, q in ipairs(campaign.quests) do
            local st = FEQ.CampaignManager:GetQuestState(campaign.id, q.id)
            if st and st.status == "active" then
                fallbackId = q.id
                break
            elseif FEQ.CampaignManager:IsQuestAvailable(campaign.id, q.id) then
                fallbackId = q.id
            end
        end
        self.selectedQuestId = fallbackId
    end

    for idx, quest in ipairs(campaign.quests) do
        local btn = self:GetOrCreateQuestButton(idx)
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", f.questListContent, "TOPLEFT", 0, -(idx - 1) * 52)

        local qState = FEQ.CampaignManager:GetQuestState(campaign.id, quest.id)
        local isDone = FEQ.CampaignManager:IsQuestCompleted(campaign.id, quest.id)
        local isAvail = FEQ.CampaignManager:IsQuestAvailable(campaign.id, quest.id)
        local isSelected = (quest.id == self.selectedQuestId)

        btn.label:SetText(idx .. ". " .. (quest.title or quest.id))
        if isDone then
            btn.icon:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
            btn.sub:SetText("|cff40e685Terminee|r")
            btn.label:SetTextColor(COLORS.cream[1], COLORS.cream[2], COLORS.cream[3])
        elseif qState and qState.status == "active" then
            btn.icon:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
            btn.sub:SetText("|cff00d1b2En cours|r")
            btn.label:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
        elseif isAvail then
            btn.icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
            btn.sub:SetText("|cffffd100Disponible|r")
            btn.label:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
        else
            btn.icon:SetTexture("Interface\\Icons\\INV_Misc_Key_03")
            btn.sub:SetText("|cff888888Verrouillee|r")
            btn.label:SetTextColor(COLORS.muted[1], COLORS.muted[2], COLORS.muted[3])
        end

        if isSelected then
            ApplyModernBackdrop(btn, COLORS.bgPillHover, COLORS.borderGold, 1)
        else
            ApplyModernBackdrop(btn, COLORS.bgCard, COLORS.borderDim, 1)
        end

        btn:SetScript("OnClick", function()
            JournalFrame.selectedQuestId = quest.id
            JournalFrame:Refresh()
        end)
        btn:Show()
    end
    f.questListContent:SetHeight(math.max(280, #campaign.quests * 52 + 8))

    -- Detail de la quete selectionnee
    local quest = FEQ.CampaignManager:GetQuest(campaign.id, self.selectedQuestId)
    local qState = FEQ.CampaignManager:GetQuestState(campaign.id, quest.id)
    local isDone = FEQ.CampaignManager:IsQuestCompleted(campaign.id, quest.id)
    local isAvail = FEQ.CampaignManager:IsQuestAvailable(campaign.id, quest.id)

    f.qTitle:SetText(quest.title or quest.id)

    local triggerHint = ""
    if quest.trigger then
        if quest.trigger.sourceLabel then
            triggerHint = "Declencheur : " .. quest.trigger.sourceLabel
        elseif quest.trigger.type == "coords" then
            triggerHint = string.format("Declencheur : Coordonnees (%.1f, %.1f)", quest.trigger.x or 0, quest.trigger.y or 0)
        elseif quest.trigger.type == "npc" then
            triggerHint = "Declencheur : PNJ " .. (quest.trigger.npcName or tostring(quest.trigger.npcID or ""))
        elseif quest.trigger.type == "auto" then
            triggerHint = "Declencheur : Automatique au deblocage"
        end
    end
    f.qTriggerInfo:SetText("|cff9e9585" .. triggerHint .. "|r")

    local lines = {}
    if quest.description and quest.description ~= "" then
        table.insert(lines, quest.description)
        table.insert(lines, "")
    end

    if quest.steps and #quest.steps > 0 then
        table.insert(lines, "|cffffd100Etapes & Objectifs :|r")
        for sIdx, step in ipairs(quest.steps) do
            local stepDone = isDone or (qState and qState.currentStepIndex > sIdx)
            local stepActive = (not isDone) and qState and qState.status == "active" and qState.currentStepIndex == sIdx
            local prefix = stepDone and "|cff40e685[OK]|r " or (stepActive and "|cff00d1b2[En cours]|r " or "|cff888888[-]|r ")
            table.insert(lines, prefix .. (step.title or ("Etape " .. sIdx)))

            if step.objectives then
                for _, obj in ipairs(step.objectives) do
                    local req = tonumber(obj.requiredCount) or 1
                    local cur = 0
                    if stepDone then
                        cur = req
                    elseif stepActive and qState.objectives and qState.objectives[obj.id] then
                        cur = qState.objectives[obj.id].progress or 0
                    end
                    local color = (cur >= req) and "|cff40e685" or "|cffffffff"
                    table.insert(lines, string.format("   %s• %s (%d/%d)|r", color, obj.text or obj.id, cur, req))
                end
            end
        end
    end

    f.qBody:SetText(table.concat(lines, "\n"))
    f.qContent:SetHeight(math.max(200, f.qBody:GetStringHeight() + 16))

    if isAvail then
        f.acceptBtn:SetScript("OnClick", function()
            FEQ.CampaignManager:AcceptQuest(campaign.id, quest.id)
            JournalFrame:Refresh()
        end)
        f.acceptBtn:Show()
    else
        f.acceptBtn:Hide()
    end
end

-- ============================================================================
-- Rafraichissement global & navigation
-- ============================================================================
function JournalFrame:Refresh()
    local f = self:CreateUI()

    for key, cBtn in pairs(f.catButtons) do
        cBtn:SetSelected(key == self.filterMode)
    end
    for key, pBtn in pairs(f.filterPills) do
        pBtn:SetActive(key == self.filterMode)
    end

    local all = FEQ.CampaignManager:GetOrderedCampaigns()
    local doneCampaigns = 0
    for _, c in ipairs(all) do
        if FEQ.CampaignManager:IsCampaignCompleted(c.id) then
            doneCampaigns = doneCampaigns + 1
        end
    end
    f.globalStats:SetText(string.format("%d / %d campagnes terminees", doneCampaigns, #all))

    if self.mode == "detail" and self.selectedCampaignId then
        self:RenderDetail()
    else
        self:RenderGrid()
    end
end

function JournalFrame:ShowCampaign(campaignId)
    self.selectedCampaignId = campaignId
    self.selectedQuestId = nil
    self.mode = "detail"
    local f = self:CreateUI()
    self:Refresh()
    f:Show()
end

function JournalFrame:Toggle()
    local f = self:CreateUI()
    if f:IsShown() then
        f:Hide()
    else
        self:Refresh()
        f:Show()
    end
end
