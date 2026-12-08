local addonName, FEQ = ...

FEQ.Name = addonName
FEQ.Version = "0.1.0"

-- API publique optionnelle pour enregistrer des campagnes depuis d'autres modules
_G.ForeverEpicQuests = _G.ForeverEpicQuests or {}
FEQ.API = _G.ForeverEpicQuests

-- ============================================================================
-- Valeurs par defaut des SavedVariables
-- ============================================================================
local DEFAULT_ACCOUNT_DB = {
    debug = false,
    popup = {
        soundEnabled = true,
        autoShowJournalOnAccept = false,
        point = nil,
    },
    journal = {
        point = nil,
    },
}

local DEFAULT_CHAR_DB = {
    campaigns = {
        -- [campaignId] = {
        --     unlocked = boolean,
        --     completed = boolean,
        --     startedAt = timestamp,
        --     completedAt = timestamp,
        --     activeQuestId = string|nil,
        --     completedQuests = { [questId] = true },
        --     questStates = {
        --         [questId] = {
        --             status = "available" | "active" | "completed",
        --             currentStepIndex = number,
        --             objectives = { [objectiveId] = { progress = number, completed = boolean } },
        --         }
        --     },
        -- }
    },
    seenPopups = {
        -- [triggerId] = timestamp
    },
}

-- ============================================================================
-- Utilitaires
-- ============================================================================
function FEQ:DeepCopyDefaults(target, defaults)
    if type(target) ~= "table" then
        target = {}
    end
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            target[k] = self:DeepCopyDefaults(target[k], v)
        elseif target[k] == nil then
            target[k] = v
        end
    end
    return target
end

function FEQ:Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff00d1b2[ForeverEpicQuests]|r " .. tostring(msg))
end

function FEQ:Debug(msg)
    if self.db and self.db.debug then
        DEFAULT_CHAT_FRAME:AddMessage("|cff888888[FEQ Debug]|r " .. tostring(msg))
    end
end

function FEQ:PlaySafeSound(soundKitKey)
    if not (self.db and self.db.popup and self.db.popup.soundEnabled) then
        return
    end
    if PlaySound and SOUNDKIT and SOUNDKIT[soundKitKey] then
        PlaySound(SOUNDKIT[soundKitKey])
    end
end

function FEQ:GetNPCIDFromGUID(guid)
    if type(guid) ~= "string" then
        return nil
    end
    local unitType, _, _, _, _, npcID = strsplit("-", guid)
    if unitType == "Creature" or unitType == "Vehicle" then
        return tonumber(npcID)
    end
    return nil
end

function FEQ:MatchesMapID(def, mapID)
    if not def or not mapID then
        return false
    end
    if type(def.mapIDs) == "table" then
        for _, id in ipairs(def.mapIDs) do
            if tonumber(id) == mapID then
                return true
            end
        end
    end
    return def.mapID ~= nil and tonumber(def.mapID) == mapID
end

function FEQ:MatchesZoneName(def, name)
    if not def or type(def.zoneNames) ~= "table" or type(name) ~= "string" or name == "" then
        return false
    end
    local lowerName = string.lower(name)
    for _, zn in ipairs(def.zoneNames) do
        if type(zn) == "string" and string.lower(zn) == lowerName then
            return true
        end
    end
    return false
end

function FEQ:MatchesMap(def, mapID)
    if not def or not mapID then
        return false
    end
    if self:MatchesMapID(def, mapID) then
        return true
    end
    if C_Map and C_Map.GetMapInfo then
        local info = C_Map.GetMapInfo(mapID)
        if info and self:MatchesZoneName(def, info.name) then
            return true
        end
    end
    if GetRealZoneText and self:MatchesZoneName(def, GetRealZoneText()) then
        return true
    end
    if GetZoneText and self:MatchesZoneName(def, GetZoneText()) then
        return true
    end
    return false
end

function FEQ:ResolveMatchingPosition(def, currentMapID, px, py)
    if not def or not currentMapID then
        return false, nil, nil
    end

    if self:MatchesMapID(def, currentMapID) and px and py then
        return true, px, py
    end

    -- Verifie la carte courante et ses cartes parentes (cas d'une sous-zone ou mapID custom)
    if C_Map and C_Map.GetMapInfo and C_Map.GetPlayerMapPosition then
        local checkID = currentMapID
        for _ = 1, 4 do
            if not checkID then
                break
            end
            local info = C_Map.GetMapInfo(checkID)
            local isMatch = self:MatchesMapID(def, checkID) or (info and self:MatchesZoneName(def, info.name))
            if isMatch then
                local pos = C_Map.GetPlayerMapPosition(checkID, "player")
                if pos then
                    local x, y = pos:GetXY()
                    if x and y then
                        return true, x * 100, y * 100
                    end
                end
            end
            checkID = info and info.parentMapID or nil
        end
    end

    -- Fallback par nom de zone client si les coordonnees courantes existent
    if px and py and ((GetRealZoneText and self:MatchesZoneName(def, GetRealZoneText()))
        or (GetZoneText and self:MatchesZoneName(def, GetZoneText()))) then
        return true, px, py
    end

    return false, nil, nil
end

local function NormalizeNPCName(name)
    if type(name) ~= "string" then
        return ""
    end
    local s = string.lower(name)
    s = s:gsub("’", "'"):gsub("%-", " "):gsub("%s+", " ")
    return strtrim(s)
end

function FEQ:MatchesNPC(def, npcID, unitName)
    if not def then
        return false
    end
    if def.npcID and npcID and tonumber(def.npcID) == npcID then
        return true
    end
    local normUnit = NormalizeNPCName(unitName)
    if normUnit == "" then
        return false
    end
    if def.npcName and NormalizeNPCName(def.npcName) == normUnit then
        return true
    end
    if type(def.npcNames) == "table" then
        for _, candidate in ipairs(def.npcNames) do
            if NormalizeNPCName(candidate) == normUnit then
                return true
            end
        end
    end
    return false
end

function FEQ:GetPlayerPosition()
    if not C_Map or not C_Map.GetBestMapForUnit or not C_Map.GetPlayerMapPosition then
        return nil, nil, nil
    end
    local mapID = C_Map.GetBestMapForUnit("player")
    if not mapID then
        return nil, nil, nil
    end
    local pos = C_Map.GetPlayerMapPosition(mapID, "player")
    if not pos then
        return mapID, nil, nil
    end
    local x, y = pos:GetXY()
    if not x or not y then
        return mapID, nil, nil
    end
    -- Coordonnees normalisees en pourcentage (0-100) pour faciliter l'auteur de quetes
    return mapID, x * 100, y * 100
end

-- ============================================================================
-- Bus d'evenements interne (Observer leger)
-- ============================================================================
FEQ._callbacks = {}

function FEQ:RegisterCallback(eventName, fn)
    if not self._callbacks[eventName] then
        self._callbacks[eventName] = {}
    end
    table.insert(self._callbacks[eventName], fn)
end

function FEQ:FireCallback(eventName, ...)
    local list = self._callbacks[eventName]
    if not list then
        return
    end
    for _, fn in ipairs(list) do
        local ok, err = pcall(fn, ...)
        if not ok then
            self:Debug("Erreur callback [" .. tostring(eventName) .. "]: " .. tostring(err))
        end
    end
end

-- ============================================================================
-- Cycle de vie de l'addon
-- ============================================================================
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("ADDON_LOADED")
initFrame:RegisterEvent("PLAYER_LOGIN")

initFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        ForeverEpicQuestsDB = FEQ:DeepCopyDefaults(ForeverEpicQuestsDB, DEFAULT_ACCOUNT_DB)
        ForeverEpicQuestsCharDB = FEQ:DeepCopyDefaults(ForeverEpicQuestsCharDB, DEFAULT_CHAR_DB)

        FEQ.db = ForeverEpicQuestsDB
        FEQ.charDB = ForeverEpicQuestsCharDB

        FEQ:FireCallback("ADDON_INITIALIZED")
    elseif event == "PLAYER_LOGIN" then
        if FEQ.CampaignManager then
            FEQ.CampaignManager:InitializeProgression()
        end
        if FEQ.TriggerEngine then
            FEQ.TriggerEngine:Start()
        end
        FEQ:FireCallback("PLAYER_READY")
        FEQ:Debug("Addon charge (v" .. FEQ.Version .. ").")
    end
end)
