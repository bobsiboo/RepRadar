-- =============================================================================
-- RepRadar — UI.lua
-- WoW Midnight 12.0.1
-- =============================================================================

local ADDON_NAME, RR_NS = ...
local RR = RR_NS.RR

local UI = {}
RR_NS.UI = UI

local mainFrame
local contentRows = {}
local checkboxes  = {}

local function ClassColorName(name, class)
    local col = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return col and string.format("|c%s%s|r", col.colorStr, name) or name
end

local BACKDROP_DEF = {
    bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile     = true, tileSize = 32, edgeSize = 32,
    insets   = { left=11, right=12, top=12, bottom=11 },
}

local function MakeCheckbox(parent, label, yOff, key)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, yOff)
    cb:SetChecked(RepRadar_AccountData and RepRadar_AccountData[key])
    cb.text:SetText(label)
    cb.text:SetTextColor(0.9, 0.9, 0.9)
    cb:SetScript("OnClick", function(self)
        if RepRadar_AccountData then RepRadar_AccountData[key] = self:GetChecked() end
        RR:RefreshAll()
    end)
    checkboxes[key] = cb
    return cb
end

local function BuildMainFrame()
    if mainFrame then return mainFrame end

    mainFrame = RepRadar_SettingsFrame
    if not mainFrame then
        mainFrame = CreateFrame("Frame", "RepRadar_SettingsFrame", UIParent, "BackdropTemplate")
        mainFrame:SetSize(420, 540)
        mainFrame:SetPoint("CENTER")
    end

    -- Apply drag/move on the actual frame regardless of XML vs Lua origin
    mainFrame:SetMovable(true)
    mainFrame:EnableMouse(true)
    mainFrame:RegisterForDrag("LeftButton")
    mainFrame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    mainFrame:SetScript("OnDragStop",  function(self) self:StopMovingOrSizing() end)

    mainFrame:SetBackdrop(BACKDROP_DEF)
    mainFrame:SetBackdropColor(0, 0, 0, 0.9)
    mainFrame:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
    mainFrame:SetFrameStrata("HIGH")
    mainFrame:Hide()

    local title = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    title:SetPoint("TOP", mainFrame, "TOP", 0, -16)
    title:SetText("|cff00ccffRepRadar|r  |cffaaaaaa— Rep Quest Tracker|r")

    local closeBtn = CreateFrame("Button", nil, mainFrame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", mainFrame, "TOPRIGHT", -4, -4)
    closeBtn:SetScript("OnClick", function() mainFrame:Hide() end)

    local optHdr = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    optHdr:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 14, -44)
    optHdr:SetText("Options")
    optHdr:SetTextColor(0.7, 0.7, 0.7)

    local yOff, step = -66, -26
    MakeCheckbox(mainFrame, "Show map pins for rep quests",              yOff, "showMapPins");        yOff=yOff+step
    MakeCheckbox(mainFrame, "Only pin quests not yet done on this char", yOff, "pinOnlyUncompleted"); yOff=yOff+step
    MakeCheckbox(mainFrame, "Show alt-count badge on map pins",          yOff, "pinShowCharBadge");   yOff=yOff+step
    MakeCheckbox(mainFrame, "Highlight rep quests in quest log",         yOff, "highlightQuestLog");  yOff=yOff+step

    local divY = yOff - 12
    local div = mainFrame:CreateTexture(nil, "ARTWORK")
    div:SetHeight(1)
    div:SetPoint("TOPLEFT",  mainFrame, "TOPLEFT",  12, divY)
    div:SetPoint("TOPRIGHT", mainFrame, "TOPRIGHT", -12, divY)
    div:SetColorTexture(0.5, 0.5, 0.5, 0.4)

    -- Summary line
    local summaryText = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    summaryText:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 14, divY - 16)
    mainFrame.summaryText = summaryText

    local qHdr = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    qHdr:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 14, divY - 34)
    qHdr:SetText("Pending Rep Storylines")
    qHdr:SetTextColor(0.7, 0.7, 0.7)

    local sf = CreateFrame("ScrollFrame", nil, mainFrame, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT",     mainFrame, "TOPLEFT",     10, divY - 58)
    sf:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -30, 32)

    local sc = CreateFrame("Frame", nil, sf)
    sc:SetWidth(360)
    sc:SetHeight(1)
    sf:SetScrollChild(sc)
    mainFrame.scrollChild = sc

    local rb = CreateFrame("Button", nil, mainFrame, "UIPanelButtonTemplate")
    rb:SetSize(80, 22)
    rb:SetPoint("BOTTOMLEFT", mainFrame, "BOTTOMLEFT", 12, 8)
    rb:SetText("Refresh")
    rb:SetScript("OnClick", function()
        RR:ScanCompletionState()
        UI:PopulateQuestList()
    end)

    return mainFrame
end

-- ---------------------------------------------------------------------------
-- Zone color map
-- ---------------------------------------------------------------------------

local ZONE_COLORS = {
    ["Eversong Woods"] = {0.2,  0.9,  1.0},
    ["Silvermoon City"]= {0.2,  0.9,  1.0},
    ["Zul'Aman"]       = {0.2,  0.8,  0.2},
    ["Harandar"]       = {0.95, 0.6,  0.1},
    ["Voidstorm"]      = {0.7,  0.3,  1.0},
}

local function GetZoneColor(zone)
    return unpack(ZONE_COLORS[zone] or {0.8, 0.8, 0.8})
end

-- ---------------------------------------------------------------------------
-- Populate
-- ---------------------------------------------------------------------------

function UI:PopulateQuestList()
    if not mainFrame or not mainFrame.scrollChild then return end
    local sc = mainFrame.scrollChild

    for _, row in ipairs(contentRows) do
        if row.Hide then row:Hide() end
    end
    contentRows = {}

    local yOff   = 0
    local pending = 0
    local total   = #RR_DB

    -- Group by zone
    local byZone = {}
    local zoneOrder = {}
    for _, entry in ipairs(RR_DB) do
        if RR:ShouldShowEntry(entry) then
            pending = pending + 1
            local z = entry.zone
            if not byZone[z] then
                byZone[z] = {}
                table.insert(zoneOrder, z)
            end
            table.insert(byZone[z], entry)
        end
    end

    -- Update summary
    if mainFrame.summaryText then
        mainFrame.summaryText:SetText(string.format(
            "|cffaaaaaa%d of %d storylines still need rep on this character|r",
            pending, total))
    end

    if pending == 0 then
        local nf = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        nf:SetPoint("TOPLEFT", sc, "TOPLEFT", 10, -8)
        nf:SetText("|cff00ff00All Sojourner storylines complete on this character!|r")
        sc:SetHeight(40)
        return
    end

    for _, zone in ipairs(zoneOrder) do
        -- Zone header
        local zh = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        zh:SetPoint("TOPLEFT", sc, "TOPLEFT", 0, -yOff)
        local r, g, b = GetZoneColor(zone)
        zh:SetTextColor(r, g, b)
        zh:SetText(zone)
        yOff = yOff + 22

        for _, entry in ipairs(byZone[zone]) do
            -- Storyline row
            local btn = CreateFrame("Button", nil, sc)
            btn:SetSize(350, 20)
            btn:SetPoint("TOPLEFT", sc, "TOPLEFT", 10, -yOff)

            local hl = btn:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1,1,1, 0.07)
            btn:SetHighlightTexture(hl)

            local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            fs:SetPoint("LEFT", btn, "LEFT", 0, 0)
            fs:SetTextColor(r, g, b)
            fs:SetText("★ " .. entry.name)

            local repStr = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            repStr:SetPoint("RIGHT", btn, "RIGHT", 0, 0)
            repStr:SetTextColor(0.6, 0.9, 0.6)
            repStr:SetText((entry.repAmount or 250) .. " " .. (entry.faction or ""))

            table.insert(contentRows, btn)
            yOff = yOff + 20

            -- Character status (compact)
            local statuses = RR:GetEntryStatusAcrossChars(entry)
            for _, s in ipairs(statuses) do
                local cl = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                cl:SetPoint("TOPLEFT", sc, "TOPLEFT", 22, -yOff)
                local done = s.completed and "|cff00ff00✓|r" or "|cffff5555✗|r"
                cl:SetText(done .. " " .. ClassColorName(s.charName, s.class))
                yOff = yOff + 14
            end
            yOff = yOff + 4
        end
        yOff = yOff + 8
    end

    sc:SetHeight(math.max(yOff + 10, 1))
end

function UI:SyncCheckboxes()
    if not RepRadar_AccountData then return end
    for key, cb in pairs(checkboxes) do
        cb:SetChecked(RepRadar_AccountData[key])
    end
end

function UI:Toggle()
    BuildMainFrame()
    if mainFrame:IsShown() then
        mainFrame:Hide()
    else
        UI:SyncCheckboxes()
        UI:PopulateQuestList()
        mainFrame:Show()
    end
end

-- Minimap button
local mmBtn = CreateFrame("Button", "RepRadar_MinimapButton", Minimap)
mmBtn:SetSize(26, 26)
mmBtn:SetFrameStrata("MEDIUM")
mmBtn:SetFrameLevel(8)
mmBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
local mmIcon = mmBtn:CreateTexture(nil, "BACKGROUND")
mmIcon:SetSize(20, 20)
mmIcon:SetPoint("CENTER")
mmIcon:SetTexture("Interface\\AddOns\\RepRadar\\MinimapIcon")
mmIcon:SetVertexColor(1, 1, 1)   -- no tint, show the image as-is
local mmAngle = 45
mmBtn:SetPoint("CENTER", Minimap, "CENTER",
    math.cos(math.rad(mmAngle)) * 80, math.sin(math.rad(mmAngle)) * 80)
mmBtn:SetScript("OnClick", function(_, btn)
    if btn == "LeftButton" then UI:Toggle() end
end)
mmBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("|cff00ccffRepRadar|r")
    GameTooltip:AddLine("Reputation quest tracker — all your characters.", 1,1,1,true)
    GameTooltip:AddLine("|cffaaaaaa/rr for commands|r")
    GameTooltip:Show()
end)
mmBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
