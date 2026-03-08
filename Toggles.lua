-- =============================================================================
-- RepRadar — Toggles.lua
-- WoW Midnight 12.0.1
--
-- Inline toggle buttons on the WorldMapFrame and the QuestMapFrame.
-- =============================================================================

local ADDON_NAME, RR_NS = ...
local RR = RR_NS.RR

local Toggles = {}
RR_NS.Toggles = Toggles

-- ---------------------------------------------------------------------------
-- Appearance helpers
-- ---------------------------------------------------------------------------

local COL_ON  = { r=0.2,  g=0.9,  b=1.0,  a=1.0 }
local COL_OFF = { r=0.35, g=0.35, b=0.35, a=0.6  }

local function SetButtonAppearance(btn, isOn)
    if not btn or not btn.Icon then return end
    if isOn then
        btn.Icon:SetVertexColor(COL_ON.r, COL_ON.g, COL_ON.b, COL_ON.a)
        btn.BG:SetColorTexture(0.1, 0.5, 0.7, 0.35)
        btn.Border:SetVertexColor(0.2, 0.8, 1.0, 0.9)
    else
        btn.Icon:SetVertexColor(COL_OFF.r, COL_OFF.g, COL_OFF.b, COL_OFF.a)
        btn.BG:SetColorTexture(0.1, 0.1, 0.1, 0.35)
        btn.Border:SetVertexColor(0.4, 0.4, 0.4, 0.5)
    end
end

-- ---------------------------------------------------------------------------
-- Generic button factory
--
-- cfg = {
--   name       = "FrameName",
--   parent     = parentFrame,
--   size       = number,
--   tipOn      = "tooltip when ON",
--   tipOff     = "tooltip when OFF",
--   getState   = function() return bool end,
--   onClick    = function(btn) ... end,
-- }
-- ---------------------------------------------------------------------------

local function CreateToggleButton(cfg)
    local btn = CreateFrame("Button", cfg.name, cfg.parent)
    btn:SetSize(cfg.size, cfg.size)
    btn:EnableMouse(true)

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.1, 0.1, 0.1, 0.35)
    btn.BG = bg

    local border = btn:CreateTexture(nil, "BORDER")
    border:SetAllPoints()
    border:SetTexture("Interface\\Buttons\\UI-EmptySlot-Disabled")
    btn.Border = border

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(cfg.size - 6, cfg.size - 6)
    icon:SetPoint("CENTER")
    icon:SetTexture("Interface\\Icons\\achievement_quests_completed_dailyquests")
    btn.Icon = icon

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 1, 1)
    label:SetText("|cff00ccffRR|r")
    label:SetShadowOffset(1, -1)

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.12)
    btn:SetHighlightTexture(hl)

    btn._cfg = cfg

    btn:SetScript("OnClick", function(self)
        cfg.onClick(self)
    end)

    btn:SetScript("OnEnter", function(self)
        local isOn = cfg.getState()
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine("|cff00ccffRepRadar|r")
        GameTooltip:AddLine(isOn and cfg.tipOn or cfg.tipOff, 1, 1, 1, true)
        GameTooltip:AddLine("|cffaaaaaa(Click to toggle)|r")
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    return btn
end

-- ---------------------------------------------------------------------------
-- 1. World Map pin toggle
-- ---------------------------------------------------------------------------

local mapToggleBtn

local function BuildMapToggle()
    if mapToggleBtn then return end
    if not WorldMapFrame then return end

    mapToggleBtn = CreateToggleButton({
        name     = "RepRadar_MapToggleBtn",
        parent   = WorldMapFrame,
        size     = 28,
        tipOn    = "Map Pins ON — click to hide",
        tipOff   = "Map Pins OFF — click to show",
        getState = function()
            return RepRadar_AccountData and RepRadar_AccountData.showMapPins
        end,
        onClick  = function(self)
            if not RepRadar_AccountData then return end
            RepRadar_AccountData.showMapPins = not RepRadar_AccountData.showMapPins
            SetButtonAppearance(self, RepRadar_AccountData.showMapPins)
            if RR_NS.MapPins then RR_NS.MapPins:Refresh() end
            if RR_NS.UI then RR_NS.UI:SyncCheckboxes() end
        end,
    })

    mapToggleBtn:SetPoint("TOPRIGHT", WorldMapFrame, "TOPRIGHT", -36, -8)
    SetButtonAppearance(mapToggleBtn, RepRadar_AccountData and RepRadar_AccountData.showMapPins)
end

-- ---------------------------------------------------------------------------
-- 2. Quest log highlight toggle
-- ---------------------------------------------------------------------------

local questLogToggleBtn

local function BuildQuestLogToggle()
    if questLogToggleBtn then return end
    if not QuestMapFrame then return end

    questLogToggleBtn = CreateToggleButton({
        name     = "RepRadar_QuestLogToggleBtn",
        parent   = QuestMapFrame,
        size     = 28,
        tipOn    = "Quest Highlights ON — click to hide",
        tipOff   = "Quest Highlights OFF — click to show",
        getState = function()
            return RepRadar_AccountData and RepRadar_AccountData.highlightQuestLog
        end,
        onClick  = function(self)
            if not RepRadar_AccountData then return end
            RepRadar_AccountData.highlightQuestLog = not RepRadar_AccountData.highlightQuestLog
            SetButtonAppearance(self, RepRadar_AccountData.highlightQuestLog)
            if RR_NS.QuestLogHook then RR_NS.QuestLogHook:Refresh() end
            if RR_NS.UI then RR_NS.UI:SyncCheckboxes() end
        end,
    })

    questLogToggleBtn:SetPoint("TOPRIGHT", QuestMapFrame, "TOPRIGHT", -36, -8)
    SetButtonAppearance(questLogToggleBtn, RepRadar_AccountData and RepRadar_AccountData.highlightQuestLog)
end

-- ---------------------------------------------------------------------------
-- Public: sync button visuals after external SavedVar changes
-- ---------------------------------------------------------------------------

function Toggles:UpdateButtonStates()
    if mapToggleBtn and RepRadar_AccountData then
        SetButtonAppearance(mapToggleBtn, RepRadar_AccountData.showMapPins)
    end
    if questLogToggleBtn and RepRadar_AccountData then
        SetButtonAppearance(questLogToggleBtn, RepRadar_AccountData.highlightQuestLog)
    end
end

-- ---------------------------------------------------------------------------
-- Init after Blizzard frames are loaded
-- ---------------------------------------------------------------------------

local tf = CreateFrame("Frame")
tf:RegisterEvent("ADDON_LOADED")
tf:SetScript("OnEvent", function(self, event, addon)
    if addon == "Blizzard_WorldMap" then
        BuildMapToggle()
        C_Timer.After(0.1, BuildQuestLogToggle)
    end
    if addon == ADDON_NAME then
        C_Timer.After(1.5, function()
            BuildMapToggle()
            BuildQuestLogToggle()
        end)
    end
end)
