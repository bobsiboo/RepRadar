-- =============================================================================
-- RepRadar — QuestLogHook.lua
-- WoW Midnight 12.0.1
--
-- Two modes for rep quests:
--   ACTIVE  (quest is in your log right now):
--       → Map pin suppressed, quest colored RED in tracker + quest log
--   AVAILABLE (you haven't picked it up yet):
--       → Map pin shown, quest colored with zone tint if visible in log
--
-- "Folded" tracker: we hook into ObjectiveTracker's own Update calls so
-- our coloring only applies to what's currently rendered — if the tracker
-- is collapsed, nothing is rendered, so nothing gets colored. No cleanup needed.
-- =============================================================================

local ADDON_NAME, RR_NS = ...
local RR = RR_NS.RR

local QuestLogHook = {}
RR_NS.QuestLogHook = QuestLogHook

-- Colors
local RED           = { r=1.0, g=0.1, b=0.1 }   -- active: in your log
local DEFAULT_GOLD  = { r=1.0, g=0.82, b=0.0 }  -- normal quest title color
local ZONE_COLORS   = {
    ["Eversong Woods"] = { r=0.2,  g=0.9,  b=1.0 },
    ["Silvermoon City"]= { r=0.2,  g=0.9,  b=1.0 },
    ["Zul'Aman"]       = { r=0.2,  g=0.8,  b=0.2 },
    ["Harandar"]       = { r=0.95, g=0.6,  b=0.1 },
    ["Voidstorm"]      = { r=0.7,  g=0.3,  b=1.0 },
}

local hookedButtons = {}

local function GetEntryForQuest(questID)
    return RR_DB_ByQuestID and RR_DB_ByQuestID[questID]
end

-- Returns the color to use for a rep quest button/block:
--   RED   if the quest is actively in the player's log
--   zone  if it's an available rep quest not yet picked up
--   nil   if we shouldn't highlight at all
local function GetHighlightColor(entry)
    if not entry then return nil end
    if not RepRadar_AccountData then return nil end
    if not RepRadar_AccountData.highlightQuestLog then return nil end
    if not RR:ShouldShowEntry(entry) then return nil end

    if RR:IsEntryActiveInLog(entry) then
        return RED
    end
    return ZONE_COLORS[entry.zone] or { r=0.7, g=0.9, b=0.7 }
end

-- ---------------------------------------------------------------------------
-- Quest log button highlight (QuestMapFrame / side panel)
-- ---------------------------------------------------------------------------

local function ApplyButtonHighlight(button)
    if not button or not button.questID then return end
    local entry = GetEntryForQuest(button.questID)
    local col   = GetHighlightColor(entry)
    local displayCol = col or DEFAULT_GOLD

    for _, key in ipairs({ "Text", "NormalText", "questName" }) do
        if button[key] then
            button[key]:SetTextColor(displayCol.r, displayCol.g, displayCol.b)
        end
    end

    -- Small indicator dot to the right
    if col then
        if not button._rrIcon then
            local tex = button:CreateTexture(nil, "OVERLAY")
            tex:SetSize(13, 13)
            tex:SetPoint("RIGHT", button, "RIGHT", -6, 0)
            tex:SetTexture("Interface\\COMMON\\Indicator-Yellow")
            button._rrIcon = tex
        end
        button._rrIcon:SetVertexColor(col.r, col.g, col.b)
        button._rrIcon:Show()
    else
        if button._rrIcon then button._rrIcon:Hide() end
    end

    -- Tooltip addition (hooked once per button)
    if col and not hookedButtons[button] then
        hookedButtons[button] = true
        button:HookScript("OnEnter", function(self)
            if not self.questID then return end
            local e = GetEntryForQuest(self.questID)
            if not e then return end
            local c = GetHighlightColor(e) or DEFAULT_GOLD
            GameTooltip:AddLine(" ")
            if RR:IsEntryActiveInLog(e) then
                GameTooltip:AddLine("|cffff3333Rep Quest — in your log:|r")
                local title = C_QuestLog.GetTitleForQuestID(self.questID)
                if title then GameTooltip:AddLine("  " .. title, 1, 1, 1) end
            else
                GameTooltip:AddLine("|cff00ff00Rep Reward (RepRadar):|r")
                local title = C_QuestLog.GetTitleForQuestID(self.questID)
                if title then GameTooltip:AddLine("  " .. title, 1, 1, 1) end
            end
            GameTooltip:AddLine(string.format("  %s — %d rep", e.faction, e.repAmount or 250), c.r, c.g, c.b)
            local statuses = RR:GetEntryStatusAcrossChars(e)
            if #statuses > 0 then
                GameTooltip:AddLine(" ")
                for _, s in ipairs(statuses) do
                    local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[s.class]
                    local nm = cc and string.format("|c%s%s|r", cc.colorStr, s.charName) or s.charName
                    local done = s.completed and "|cff00ff00✓|r" or "|cffff5555✗|r"
                    GameTooltip:AddDoubleLine("  " .. nm, done, 1,1,1,1,1,1)
                end
            end
            GameTooltip:Show()
        end)
    end
end

-- ---------------------------------------------------------------------------
-- Hook QuestMapFrame (the full quest log panel)
-- ---------------------------------------------------------------------------

local function HookQuestMapFrame()
    if not QuestMapFrame then return end
    if QuestMapFrame.QuestLog and QuestMapFrame.QuestLog.ScrollBox then
        hooksecurefunc(QuestMapFrame.QuestLog, "Update", function(self)
            self.ScrollBox:ForEachFrame(function(frame)
                if frame.questID then ApplyButtonHighlight(frame) end
            end)
        end)
    end
    if QuestMapFrame_UpdateAll then
        hooksecurefunc("QuestMapFrame_UpdateAll", function()
            local sc = QuestMapFrame.listScroll and QuestMapFrame.listScroll.scrollChild
            if sc then
                for _, child in ipairs({ sc:GetChildren() }) do
                    if child.questID then ApplyButtonHighlight(child) end
                end
            end
        end)
    end
end

-- ---------------------------------------------------------------------------
-- Hook ObjectiveTracker (side of screen + minimap tracker)
-- Colors the quest title red when actively in log.
-- Because we hook into the tracker's own Update/render path, coloring
-- is automatically absent when the tracker is collapsed (nothing rendered).
-- ---------------------------------------------------------------------------

local function ColorTrackerBlock(block)
    if not block or not block.id then return end
    if not RepRadar_AccountData or not RepRadar_AccountData.highlightQuestLog then return end

    local entry = GetEntryForQuest(block.id)
    if not entry or not RR:ShouldShowEntry(entry) then return end

    local col = GetHighlightColor(entry)
    if not col then return end

    -- Color the quest title
    if block.HeaderText then
        block.HeaderText:SetTextColor(col.r, col.g, col.b)
    end

    -- Color only the icon texture inside poiButton, not the background circle.
    -- The background is the largest texture; smaller textures are the "!" / "?" mark.
    local pb = block.poiButton
    if pb then
        local pbW = pb:GetWidth()
        for _, region in ipairs({ pb:GetRegions() }) do
            if region:IsObjectType("Texture") then
                local rW = region:GetWidth()
                -- Skip the background circle (same size or larger than the button)
                if rW < pbW * 0.9 then
                    region:SetVertexColor(col.r, col.g, col.b, 1)
                end
            end
        end
        -- Also check named children (some versions have button.Icon)
        for _, child in ipairs({ pb:GetChildren() }) do
            for _, region in ipairs({ child:GetRegions() }) do
                if region:IsObjectType("Texture") then
                    local rW = region:GetWidth()
                    if rW < pbW * 0.9 then
                        region:SetVertexColor(col.r, col.g, col.b, 1)
                    end
                end
            end
        end
    end
end

local function RefreshTracker()
    if not QuestObjectiveTracker then return end
    QuestObjectiveTracker:EnumerateActiveBlocks(function(block)
        ColorTrackerBlock(block)
    end)
end

local function TryHookModule(mod)
    if not mod then return false end
    if mod.UpdateSingle then
        hooksecurefunc(mod, "UpdateSingle", function(self, block)
            ColorTrackerBlock(block)
        end)
        return true
    end
    if mod.LayoutBlock then
        hooksecurefunc(mod, "LayoutBlock", function(self, block)
            ColorTrackerBlock(block)
        end)
        return true
    end
    return false
end

local function HookObjectiveTracker()
    TryHookModule(QuestObjectiveTracker)

    -- Belt-and-suspenders: also hook EndLayout which fires after all blocks are placed
    if QuestObjectiveTracker and QuestObjectiveTracker.EndLayout then
        hooksecurefunc(QuestObjectiveTracker, "EndLayout", function()
            RefreshTracker()
        end)
    end
end

-- ---------------------------------------------------------------------------
-- Gossip frame hook
--
-- Strategy: C_GossipInfo returns quests in display order. The Button-type
-- frames in GreetingPanel.ScrollBox appear in the same order. We collect
-- quest buttons in order, build a parallel list from C_GossipInfo, and
-- color by index. No title-text matching needed.
--
-- Colors:
--   RED    = this quest directly gives rep (in RR_DB)
--   ORANGE = lead quest (NPC also has a rep quest, this unlocks it)
-- ---------------------------------------------------------------------------

local gossipHooked = false

local function ColorButton(button, isLead)
    local col = isLead and { r=1, g=0.5, b=0.0 } or RED

    -- Color the Icon child
    if button.Icon then
        button.Icon:SetVertexColor(col.r, col.g, col.b, 1)
    end

    -- Color every texture region (catches icon variants)
    for _, region in ipairs({ button:GetRegions() }) do
        if region:IsObjectType("Texture") then
            region:SetVertexColor(col.r, col.g, col.b, 1)
        end
        -- Color any FontString regions (quest title text)
        if region:IsObjectType("FontString") then
            region:SetTextColor(col.r, col.g, col.b)
        end
    end

    -- Also walk named frame children for text
    for _, child in ipairs({ button:GetChildren() }) do
        if child:IsObjectType("FontString") then
            child:SetTextColor(col.r, col.g, col.b)
        end
        -- Some versions nest text one level deeper
        for _, grandchild in ipairs({ child:GetRegions() }) do
            if grandchild:IsObjectType("FontString") then
                grandchild:SetTextColor(col.r, col.g, col.b)
            end
        end
    end
end

local function RefreshGossipFrame()
    if not GossipFrame then return end
    local sb = GossipFrame.GreetingPanel and GossipFrame.GreetingPanel.ScrollBox
    if not sb then return end
    if not RepRadar_AccountData or not RepRadar_AccountData.highlightQuestLog then return end

    -- ALL quests in display order — available first, then active (in-progress)
    local allQuests = {}
    for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
        table.insert(allQuests, q.questID)
    end
    for _, q in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
        table.insert(allQuests, q.questID)
    end
    if #allQuests == 0 then return end

    -- Build questID → rep data lookup (confirmed rep quests only)
    local repByID = {}
    for _, qID in ipairs(allQuests) do
        if RR_DB_ByQuestID and RR_DB_ByQuestID[qID] then
            repByID[qID] = { entry = RR_DB_ByQuestID[qID], isLead = false }
        end
    end
    if not next(repByID) then return end

    -- Collect Button-type frames in scroll order — one per quest, same order as allQuests
    local buttons = {}
    sb:ForEachFrame(function(f)
        if f:GetObjectType() == "Button" then
            table.insert(buttons, f)
        end
    end)

    -- buttons[i] corresponds to allQuests[i]
    for i, qID in ipairs(allQuests) do
        local data = repByID[qID]
        if data and buttons[i] then
            ColorButton(buttons[i], data.isLead)
        end
    end
end

local function HookGossipFrame()
    if gossipHooked then return end
    if not GossipFrame then return end
    gossipHooked = true

    local gp = GossipFrame.GreetingPanel
    if gp then
        if gp.ScrollBox and gp.ScrollBox.layout then
            hooksecurefunc(gp.ScrollBox, "layout", function()
                C_Timer.After(0.05, RefreshGossipFrame)
            end)
        end
        if gp.Update then
            hooksecurefunc(gp, "Update", function()
                C_Timer.After(0.05, RefreshGossipFrame)
            end)
        end
    end
end

-- ---------------------------------------------------------------------------
-- DialogueUI compatibility
--
-- DialogueUI replaces GossipFrame entirely. Its quest buttons use:
--   button.questID  — the quest ID
--   button.Name     — FontString with quest title
--   button.Icon     — Texture for the quest icon
-- Hook points: DUIDialogOptionButtonMixin:SetAvailableQuest / SetActiveQuest
-- ---------------------------------------------------------------------------

local function ColorDUIButton(button)
    if not button or not button.questID then return end
    if not RepRadar_AccountData or not RepRadar_AccountData.highlightQuestLog then return end

    local entry = GetEntryForQuest(button.questID)
    if not entry or not RR:ShouldShowEntry(entry) then return end

    local col = GetHighlightColor(entry)
    if not col then return end

    if button.Name then
        button.Name:SetTextColor(col.r, col.g, col.b)
    end
    if button.Icon then
        button.Icon:SetVertexColor(col.r, col.g, col.b, 1)
    end
end

local duiHooked = false
local function HookDialogueUI()
    if duiHooked then return end
    if not DUIDialogOptionButtonMixin then return end
    duiHooked = true

    hooksecurefunc(DUIDialogOptionButtonMixin, "SetAvailableQuest", function(self)
        C_Timer.After(0.05, function() ColorDUIButton(self) end)
    end)
    hooksecurefunc(DUIDialogOptionButtonMixin, "SetActiveQuest", function(self)
        C_Timer.After(0.05, function() ColorDUIButton(self) end)
    end)
end


function QuestLogHook:Refresh()
    if QuestMapFrame and QuestMapFrame:IsShown() then
        if QuestMapFrame_UpdateAll then QuestMapFrame_UpdateAll() end
        if QuestMapFrame.QuestLog and QuestMapFrame.QuestLog.Update then
            QuestMapFrame.QuestLog:Update()
        end
    end
    RefreshTracker()
end

-- ---------------------------------------------------------------------------
-- Init
-- ---------------------------------------------------------------------------

local hf = CreateFrame("Frame")
hf:RegisterEvent("ADDON_LOADED")
hf:RegisterEvent("PLAYER_LOGIN")
hf:RegisterEvent("QUEST_ACCEPTED")
hf:RegisterEvent("QUEST_TURNED_IN")
hf:RegisterEvent("GOSSIP_SHOW")      -- color rep quests in NPC dialog
hf:SetScript("OnEvent", function(self, event, addon)
    if event == "ADDON_LOADED" then
        if addon == "Blizzard_QuestLog" or addon == "Blizzard_WorldMap" then
            HookQuestMapFrame()
        end
        if addon == "Blizzard_ObjectiveTracker" then
            HookObjectiveTracker()
        end
        if addon == "Blizzard_GossipUI" or addon == "Blizzard_TalkingHead" then
            HookGossipFrame()
        end
        if addon == "DialogueUI" then
            HookDialogueUI()
        end
    elseif event == "PLAYER_LOGIN" then
        HookQuestMapFrame()
        HookObjectiveTracker()
        HookGossipFrame()
        HookDialogueUI()
        self:UnregisterEvent("PLAYER_LOGIN")
    elseif event == "QUEST_ACCEPTED" or event == "QUEST_TURNED_IN" then
        C_Timer.After(0.1, function() QuestLogHook:Refresh() end)
    elseif event == "GOSSIP_SHOW" then
        -- Small delay so Blizzard finishes populating the list first
        C_Timer.After(0.05, RefreshGossipFrame)
    end
end)
