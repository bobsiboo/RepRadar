-- =============================================================================
-- RepRadar — MapPins.lua  (Midnight 12.0.1)
--
-- Pins are parented to WorldMapFrame so strata is unaffected by the canvas.
--
-- Positioning uses the scroll container's normalized center-point + scale:
--   pinX = vpW/2 + (nx * canvasW - scrollCenterX) * scale
--   pinY = vpH/2 + (ny * canvasH - scrollCenterY) * scale
--
-- Glow: solid green circle drawn via CreateMaskTexture with the portrait
-- alpha mask, plus a larger soft outer ring for the glow halo.
-- =============================================================================

local ADDON_NAME, RR_NS = ...
local RR = RR_NS.RR

-- ---------------------------------------------------------------------------
-- Pin Mixin
-- ---------------------------------------------------------------------------

RepRadar_MapPinMixin = {}

function RepRadar_MapPinMixin:OnLoad()
    self:EnableMouse(true)
    self:SetFrameStrata("TOOLTIP")
    self:SetFrameLevel(1)
    self:SetSize(24, 24)

    -- Outer halo: no mask, edges bleed softly = natural glow bloom
    local halo = self:CreateTexture(nil, "BACKGROUND", nil, -1)
    halo:SetSize(54, 54)
    halo:SetPoint("CENTER")
    halo:SetColorTexture(1, 0.05, 0.05, 0)
    self.Halo = halo

    -- Inner halo
    local halo2 = self:CreateTexture(nil, "BACKGROUND", nil, 0)
    halo2:SetSize(36, 36)
    halo2:SetPoint("CENTER")
    halo2:SetColorTexture(1, 0.2, 0.2, 0)
    self.Halo2 = halo2

    -- Quest "!" mark tinted red
    local mark = self:CreateTexture(nil, "ARTWORK", nil, 1)
    mark:SetSize(22, 22)
    mark:SetPoint("CENTER")
    mark:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
    mark:SetVertexColor(1, 0.1, 0.1, 1)
    self.Mark = mark

    -- Pulse: both halos breathe together
    local ag = halo:CreateAnimationGroup()
    ag:SetLooping("REPEAT")
    local grow = ag:CreateAnimation("Alpha")
    grow:SetOrder(1); grow:SetDuration(0.5)
    grow:SetFromAlpha(0); grow:SetToAlpha(0.65)
    grow:SetSmoothing("IN")
    local shrink = ag:CreateAnimation("Alpha")
    shrink:SetOrder(2); shrink:SetDuration(0.9)
    shrink:SetFromAlpha(0.65); shrink:SetToAlpha(0)
    shrink:SetSmoothing("OUT")
    self._pulseAnim = ag

    local ag2 = halo2:CreateAnimationGroup()
    ag2:SetLooping("REPEAT")
    local grow2 = ag2:CreateAnimation("Alpha")
    grow2:SetOrder(1); grow2:SetDuration(0.5)
    grow2:SetFromAlpha(0); grow2:SetToAlpha(0.45)
    grow2:SetSmoothing("IN")
    local shrink2 = ag2:CreateAnimation("Alpha")
    shrink2:SetOrder(2); shrink2:SetDuration(0.9)
    shrink2:SetFromAlpha(0.45); shrink2:SetToAlpha(0)
    shrink2:SetSmoothing("OUT")
    self._pulseAnim2 = ag2

    -- Badge: number of alts still needing this
    local badge = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    badge:SetSize(16, 16)
    badge:SetPoint("TOPRIGHT", 6, 6)
    badge:SetTextColor(1, 1, 0)
    self.Badge = badge
end

function RepRadar_MapPinMixin:Setup(entry)
    self.entry = entry

    if self._pulseAnim  then self._pulseAnim:Play()  end
    if self._pulseAnim2 then self._pulseAnim2:Play() end

    if self.Badge then
        if RepRadar_AccountData and RepRadar_AccountData.pinShowCharBadge then
            local n = RR:NumCharsNeeding(entry)
            if n > 1 then
                self.Badge:SetText(tostring(n))
                self.Badge:Show()
            else
                self.Badge:Hide()
            end
        else
            self.Badge:Hide()
        end
    end
end

function RepRadar_MapPinMixin:Release()
    if self._pulseAnim  then self._pulseAnim:Stop()  end
    if self._pulseAnim2 then self._pulseAnim2:Stop() end
    self.entry = nil
    self:Hide()
    self:ClearAllPoints()
end

function RepRadar_MapPinMixin:OnMouseEnter()
    if not self.entry then return end
    local e = self.entry

    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(e.name, 0, 1, 0.2, true)   -- storyline name in green
    GameTooltip:AddLine(e.zone, 0.7, 0.7, 0.7)
    GameTooltip:AddLine(" ")

    -- Show the quest title the player should pick up next
    local questToShow = e.startQuestID
    if questToShow then
        local questTitle = C_QuestLog.GetTitleForQuestID(questToShow)
        if questTitle then
            GameTooltip:AddLine("|cffFFD100Quest to pick up:|r")
            GameTooltip:AddLine("  " .. questTitle, 1, 1, 1)
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("|cff00ff00Reputation Reward:|r")
    GameTooltip:AddLine(string.format("  %s — %d rep", e.faction, e.repAmount or 250), 0.7, 0.85, 1)
    GameTooltip:AddLine("|cffaaaaaa(Pin marks the chain start NPC)|r")

    local statuses = RR:GetEntryStatusAcrossChars(e)
    if #statuses > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cffaaaaaaCharacter Status:|r")
        for _, s in ipairs(statuses) do
            local col = RAID_CLASS_COLORS and RAID_CLASS_COLORS[s.class]
            local nm  = col and string.format("|c%s%s|r", col.colorStr, s.charName) or s.charName
            local st  = s.completed and "|cff00ff00✓ Done|r" or "|cffff5555✗ Needed|r"
            GameTooltip:AddDoubleLine("  " .. nm, st, 1, 1, 1, 1, 1, 1)
        end
    end
    GameTooltip:Show()
end

function RepRadar_MapPinMixin:OnMouseLeave()
    GameTooltip:Hide()
end

-- ---------------------------------------------------------------------------
-- Pin pool
-- ---------------------------------------------------------------------------

local activePins = {}
local sparePins  = {}

local function AcquirePin()
    local pin = table.remove(sparePins)
    if not pin then
        pin = CreateFrame("Frame", nil, WorldMapFrame, "RepRadar_MapPinTemplate")
    else
        pin:SetParent(WorldMapFrame)
    end
    pin:Show()
    return pin
end

local function ReleaseAll()
    for i = #activePins, 1, -1 do
        activePins[i].pin:Release()
        table.insert(sparePins, activePins[i].pin)
        activePins[i] = nil
    end
end

-- ---------------------------------------------------------------------------
-- Positioning — accounts for zoom scale and normalized scroll center
-- ---------------------------------------------------------------------------

local function RepositionPin(record)
    local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
    if not sc then return end
    local canvas = sc.Child
    if not canvas then return end

    local canvasW = canvas:GetWidth()
    local canvasH = canvas:GetHeight()
    if canvasW == 0 or canvasH == 0 then return end

    local vpW = sc:GetWidth()
    local vpH = sc:GetHeight()

    -- In Midnight 12.0 the scroll container stores a normalized CENTER point
    -- (0-1) and a scale factor, not raw pixel offsets.
    local scale    = sc.currentScale    or 1
    local scrollCX = (sc.currentScrollX or 0.5) * canvasW
    local scrollCY = (sc.currentScrollY or 0.5) * canvasH

    local pinX = vpW / 2 + (record.nx * canvasW - scrollCX) * scale
    local pinY = vpH / 2 + (record.ny * canvasH - scrollCY) * scale

    -- Hide if outside the visible viewport
    if pinX < -20 or pinX > vpW + 20 or pinY < -20 or pinY > vpH + 20 then
        record.pin:Hide()
    else
        record.pin:ClearAllPoints()
        record.pin:SetPoint("CENTER", sc, "TOPLEFT", pinX, -pinY)
        record.pin:Show()
    end
end

local function RepositionAll()
    for _, record in ipairs(activePins) do
        RepositionPin(record)
    end
end

-- ---------------------------------------------------------------------------
-- Refresh
-- ---------------------------------------------------------------------------

local function GetCurrentMapID()
    if WorldMapFrame then
        local sc = WorldMapFrame.ScrollContainer
        if sc and sc.mapID then return sc.mapID end
        if WorldMapFrame.GetMapID then
            local id = WorldMapFrame:GetMapID()
            if id then return id end
        end
    end
    return C_Map.GetBestMapForUnit("player")
end

local function RefreshPins()
    ReleaseAll()
    if not RepRadar_AccountData or not RepRadar_AccountData.showMapPins then return end
    if not WorldMapFrame or not WorldMapFrame:IsShown() then return end

    local sc = WorldMapFrame.ScrollContainer
    if not sc or not sc.Child then return end

    local mapID = GetCurrentMapID()
    if not mapID then return end

    for _, entry in ipairs(RR_DB) do
        if entry.mapID == mapID and RR:ShouldShowEntry(entry) then
            -- If the player is currently ON this quest, skip the map pin —
            -- the objective tracker already shows them where to go.
            -- QuestLogHook.lua colors that tracker entry red instead.
            if not RR:IsEntryActiveInLog(entry) then
                local ex = entry.x or entry[2]
                local ey = entry.y or entry[1]
                if ex and ey then
                    local pin = AcquirePin()
                    pin:Setup(entry)
                    local record = { pin = pin, nx = ex / 100, ny = ey / 100 }
                    table.insert(activePins, record)
                    RepositionPin(record)
                end
            end
        end
    end
end

RR_NS.MapPins = { Refresh = RefreshPins }

-- ---------------------------------------------------------------------------
-- Hook WorldMapFrame
-- ---------------------------------------------------------------------------

local hooked = false
local throttle = 0

local function HookWorldMap()
    if hooked or not WorldMapFrame then return end
    hooked = true

    WorldMapFrame:HookScript("OnShow", RefreshPins)
    WorldMapFrame:HookScript("OnHide", ReleaseAll)

    hooksecurefunc(WorldMapFrame, "SetMapID", function()
        C_Timer.After(0.05, RefreshPins)
    end)

    -- Reposition on every frame while map is open (handles pan + zoom smoothly)
    WorldMapFrame:HookScript("OnUpdate", function(_, elapsed)
        throttle = throttle + elapsed
        if throttle > 0.05 then
            throttle = 0
            RepositionAll()
        end
    end)
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("QUEST_TURNED_IN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")

eventFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == "Blizzard_WorldMap" or arg1 == ADDON_NAME then
            HookWorldMap()
        end
    elseif event == "QUEST_TURNED_IN" or event == "PLAYER_ENTERING_WORLD" then
        if WorldMapFrame and WorldMapFrame:IsShown() then
            C_Timer.After(0.1, RefreshPins)
        end
    end
end)
