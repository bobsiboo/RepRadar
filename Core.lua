-- =============================================================================
-- RepRadar — Core.lua
-- WoW Midnight 12.0.1
-- =============================================================================

local ADDON_NAME, RR_NS = ...
local RR = {}
RR_NS.RR = RR

-- ---------------------------------------------------------------------------
-- Saved variable defaults
-- ---------------------------------------------------------------------------

local ACCOUNT_DEFAULTS = {
    characters         = {},  -- [realm][charName] = { completedQuests={}, class="" }
    showMapPins        = true,
    highlightQuestLog  = true,
    pinOnlyUncompleted = true,
    pinShowCharBadge   = true,
    trackWorldQuests   = false,
}

local CHAR_DEFAULTS = {
    -- Scanned on each login. questID = true means this char has completed it.
    completedQuests = {},
}

local function ApplyDefaults(target, defaults)
    for k, v in pairs(defaults) do
        if target[k] == nil then
            target[k] = type(v) == "table" and CopyTable(v) or v
        end
    end
end

-- ---------------------------------------------------------------------------
-- Init
-- ---------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame", "RepRadar_EventFrame")
RR.eventFrame = eventFrame

function RR:GetCharKey()
    return UnitName("player"), GetRealmName()
end

function RR:Init()
    if not RepRadar_AccountData then RepRadar_AccountData = CopyTable(ACCOUNT_DEFAULTS) end
    ApplyDefaults(RepRadar_AccountData, ACCOUNT_DEFAULTS)

    if not RepRadar_CharData then RepRadar_CharData = CopyTable(CHAR_DEFAULTS) end
    ApplyDefaults(RepRadar_CharData, CHAR_DEFAULTS)

    local char, realm = self:GetCharKey()
    local class = select(2, UnitClass("player"))

    if not RepRadar_AccountData.characters[realm] then
        RepRadar_AccountData.characters[realm] = {}
    end
    if not RepRadar_AccountData.characters[realm][char] then
        RepRadar_AccountData.characters[realm][char] = { class = class, completedQuests = {} }
    end

    -- Scan this character's completion state against the full database
    self:ScanCompletionState()

    print("|cff00ccff[RepRadar]|r Loaded. Type |cffffffcc/rr|r to open settings.")
end

-- ---------------------------------------------------------------------------
-- Core detection: scan all database entries using IsQuestFlaggedCompleted
-- This works WITHOUT quests being in your log. Called on every login.
-- ---------------------------------------------------------------------------

function RR:ScanCompletionState()
    local char, realm = self:GetCharKey()
    local charRow = RepRadar_AccountData.characters[realm][char]

    for _, entry in ipairs(RR_DB) do
        -- Check the final quest first (most accurate), fall back to start quest
        local checkID = entry.finalQuestID or entry.startQuestID
        if checkID then
            if C_QuestLog.IsQuestFlaggedCompleted(checkID) then
                RepRadar_CharData.completedQuests[checkID] = true
                charRow.completedQuests[checkID] = true
            end
            -- Also check start quest separately so we know if they're mid-chain
            if entry.startQuestID and entry.startQuestID ~= checkID then
                if C_QuestLog.IsQuestFlaggedCompleted(entry.startQuestID) then
                    RepRadar_CharData.completedQuests[entry.startQuestID] = true
                    charRow.completedQuests[entry.startQuestID] = true
                end
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Achievement-based check (account-wide supplement for Sojourner storylines)
-- Returns true if the achievement criteria for this entry's storyline is
-- satisfied on any character (account-wide in Midnight).
-- ---------------------------------------------------------------------------

function RR:IsStorylineDoneAccountWide(entry)
    if not entry.achievementID then return false end

    -- GetAchievementInfo returns: id, name, points, completed, month, day, year,
    --   description, flags, icon, rewardText, isGuild, wasEarnedByMe, earnedBy
    local _, _, _, completed = GetAchievementInfo(entry.achievementID)

    -- Full achievement done = all storylines in the zone complete
    if completed then return true end

    -- Check individual criteria (each criterion = one storyline)
    -- We match by name since we don't have criterion indices hardcoded
    local numCriteria = GetAchievementNumCriteria(entry.achievementID)
    for i = 1, numCriteria do
        local criteriaName, _, criteriaCompleted = GetAchievementCriteriaInfo(entry.achievementID, i)
        if criteriaCompleted and criteriaName == entry.name then
            return true
        end
    end

    return false
end

-- ---------------------------------------------------------------------------
-- Completion helpers
-- ---------------------------------------------------------------------------

-- Has this entry been fully completed by the CURRENT character?
function RR:IsCompletedOnCurrentChar(entry)
    local checkID = entry.finalQuestID or entry.startQuestID
    if not checkID then return false end
    -- Always use the live API rather than cache for current char
    return C_QuestLog.IsQuestFlaggedCompleted(checkID) == true
end

-- Has this entry been completed by a NAMED character?
function RR:IsCompletedOnChar(realm, charName, entry)
    local charRow = RepRadar_AccountData.characters[realm]
        and RepRadar_AccountData.characters[realm][charName]
    if not charRow then return false end
    local checkID = entry.finalQuestID or entry.startQuestID
    return charRow.completedQuests[checkID] == true
end

-- How many tracked characters have NOT completed this entry?
function RR:NumCharsNeeding(entry)
    local checkID = entry.finalQuestID or entry.startQuestID
    if not checkID then return 0 end
    local count = 0
    for _, chars in pairs(RepRadar_AccountData.characters) do
        for _, charData in pairs(chars) do
            if not charData.completedQuests[checkID] then
                count = count + 1
            end
        end
    end
    return count
end

-- Returns sorted list of { charName, realm, class, completed } for an entry
function RR:GetEntryStatusAcrossChars(entry)
    local checkID = entry.finalQuestID or entry.startQuestID
    local result = {}
    for realm, chars in pairs(RepRadar_AccountData.characters) do
        for charName, charData in pairs(chars) do
            table.insert(result, {
                charName  = charName,
                realm     = realm,
                class     = charData.class or "WARRIOR",
                completed = checkID and charData.completedQuests[checkID] == true,
            })
        end
    end
    table.sort(result, function(a, b)
        if a.completed ~= b.completed then return not a.completed end
        return a.charName < b.charName
    end)
    return result
end

-- ---------------------------------------------------------------------------
-- Should we show a pin / highlight for this database entry?
-- Priority: account-wide achievement check, then per-char quest flag check.
-- ---------------------------------------------------------------------------

function RR:ShouldShowEntry(entry)
    -- If the whole account has it done (achievement criteria), skip
    if self:IsStorylineDoneAccountWide(entry) then return false end

    -- If pinOnlyUncompleted: skip if this character specifically is done
    if RepRadar_AccountData.pinOnlyUncompleted then
        if self:IsCompletedOnCurrentChar(entry) then return false end
    end

    return true
end

-- Returns true if the current character has this quest actively in their log
-- (started but not yet turned in). Used to suppress the map pin and instead
-- highlight the quest red in the objective tracker.
function RR:IsEntryActiveInLog(entry)
    if not entry then return false end
    -- Check start quest
    if entry.startQuestID and C_QuestLog.IsOnQuest(entry.startQuestID) then
        return true
    end
    -- Check final quest (player may have finished early steps)
    if entry.finalQuestID and entry.finalQuestID ~= entry.startQuestID then
        if C_QuestLog.IsOnQuest(entry.finalQuestID) then
            return true
        end
    end
    return false
end

-- ---------------------------------------------------------------------------
-- On QUEST_TURNED_IN: mark that quest complete on the current character
-- ---------------------------------------------------------------------------

function RR:OnQuestTurnedIn(questID)
    local char, realm = self:GetCharKey()
    local charRow = RepRadar_AccountData.characters[realm]
        and RepRadar_AccountData.characters[realm][char]

    RepRadar_CharData.completedQuests[questID] = true
    if charRow then charRow.completedQuests[questID] = true end
end

-- ---------------------------------------------------------------------------
-- Global refresh
-- ---------------------------------------------------------------------------

function RR:RefreshAll()
    if RR_NS.MapPins and RR_NS.MapPins.Refresh then RR_NS.MapPins:Refresh() end
    if RR_NS.QuestLogHook and RR_NS.QuestLogHook.Refresh then RR_NS.QuestLogHook:Refresh() end
    if RR_NS.Toggles and RR_NS.Toggles.UpdateButtonStates then RR_NS.Toggles:UpdateButtonStates() end
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("QUEST_TURNED_IN")
eventFrame:RegisterEvent("QUEST_LOG_UPDATE")

eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" and ... == ADDON_NAME then
        RR:Init()
    elseif event == "PLAYER_LOGIN" then
        -- Re-scan on login in case SavedVars were out of date
        RR:ScanCompletionState()
        RR:RefreshAll()
    elseif event == "QUEST_TURNED_IN" then
        RR:OnQuestTurnedIn(...)
        RR:RefreshAll()
    elseif event == "QUEST_LOG_UPDATE" then
        if RR_NS.QuestLogHook and RR_NS.QuestLogHook.Refresh then
            RR_NS.QuestLogHook:Refresh()
        end
    end
end)

-- ---------------------------------------------------------------------------
-- Slash commands
-- ---------------------------------------------------------------------------

SLASH_REPRADAR1 = "/rr"
SLASH_REPRADAR2 = "/repradar"
SlashCmdList["REPRADAR"] = function(msg)
    msg = strtrim(msg or ""):lower()

    if msg == "pins" then
        RepRadar_AccountData.showMapPins = not RepRadar_AccountData.showMapPins
        print("|cff00ccff[RepRadar]|r Map pins: "
            .. (RepRadar_AccountData.showMapPins and "|cff00ff00ON|r" or "|cffff4444OFF|r"))
        RR:RefreshAll()

    elseif msg == "log" then
        RepRadar_AccountData.highlightQuestLog = not RepRadar_AccountData.highlightQuestLog
        print("|cff00ccff[RepRadar]|r Quest log highlight: "
            .. (RepRadar_AccountData.highlightQuestLog and "|cff00ff00ON|r" or "|cffff4444OFF|r"))
        RR:RefreshAll()

    elseif msg == "scan" then
        print("|cff00ccff[RepRadar]|r Rescanning completion state...")
        RR:ScanCompletionState()
        RR:RefreshAll()
        print("|cff00ccff[RepRadar]|r Done.")

    elseif msg == "trackerdbg" then
        -- Dump the objective tracker structure while a quest is tracked
        print("|cff00ccff[RepRadar]|r ObjectiveTrackerFrame:", ObjectiveTrackerFrame and "yes" or "NO")
        if ObjectiveTrackerFrame then
            for k,v in pairs(ObjectiveTrackerFrame) do
                if type(v)~="function" then
                    print("  OTF."..tostring(k).." = "..type(v))
                end
            end
        end
        -- Check known module names
        local mods = {
            "DEFAULT_OBJECTIVE_TRACKER_MODULE",
            "QUEST_TRACKER_MODULE",
            "QuestObjectiveTracker",
        }
        for _, name in ipairs(mods) do
            local m = _G[name]
            print("  "..name..":", m and "exists" or "nil")
            if m and m.usedBlocks then
                for block in pairs(m.usedBlocks) do
                    print("    block id:", block.id, "type:", block:GetObjectType())
                    for bk, bv in pairs(block) do
                        if type(bv)~="function" then
                            print("      "..tostring(bk).." = "..type(bv))
                        end
                    end
                    break -- just first block
                end
            end
        end

    elseif msg == "gossipdbg" then
        -- Print what C_GossipInfo sees right now (run while gossip window is open)
        local avail = C_GossipInfo.GetAvailableQuests()
        local active = C_GossipInfo.GetActiveQuests()
        print(string.format("|cff00ccff[RepRadar]|r Gossip available quests: %d", #(avail or {})))
        for _, q in ipairs(avail or {}) do
            local inDB = RR_DB_ByQuestID and RR_DB_ByQuestID[q.questID]
            print(string.format("  [%d] %s %s", q.questID, q.title or "?",
                inDB and "|cff00ff00(IN DB)|r" or ""))
        end
        print(string.format("|cff00ccff[RepRadar]|r Gossip active quests: %d", #(active or {})))
        for _, q in ipairs(active or {}) do
            local inDB = RR_DB_ByQuestID and RR_DB_ByQuestID[q.questID]
            print(string.format("  [%d] %s %s", q.questID, q.title or "?",
                inDB and "|cff00ff00(IN DB)|r" or ""))
        end

    elseif msg == "pintest" then
        -- Place a single test pin at the CENTER of the screen, no math involved.
        -- If this isn't visible, the frame itself has a problem.
        local test = CreateFrame("Frame", "RepRadar_TestPin", UIParent)
        test:SetSize(60, 60)
        test:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        test:SetFrameStrata("TOOLTIP")
        test:SetFrameLevel(999)
        local bg = test:CreateTexture(nil, "ARTWORK")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 1, 0, 1)   -- solid green, 100% opaque
        test:Show()
        print("|cff00ff00[RepRadar]|r Test pin placed at screen center — big green square. Type /rr pintestoff to remove.")

    elseif msg == "pintestoff" then
        if RepRadar_TestPin then RepRadar_TestPin:Hide() end

    elseif msg == "pinpos" then
        -- Report where we'd actually place the first Eversong entry
        local sc = WorldMapFrame and WorldMapFrame.ScrollContainer
        if not sc then print("NO ScrollContainer") return end
        local child = sc.Child
        if not child then print("NO Child") return end
        local scrollX = sc:GetHorizontalScroll() or 0
        local scrollY = sc:GetVerticalScroll()   or 0
        local cw = child:GetWidth()
        local ch = child:GetHeight()
        print(string.format("|cff00ccff[RepRadar]|r Canvas: %.0fx%.0f  Scroll: %.1f, %.1f", cw, ch, scrollX, scrollY))
        -- First Eversong entry: Theft Tracking at x=41.13, y=38.49
        local nx, ny = 0.4113, 0.3849
        local pinX = nx * cw - scrollX
        local pinY = ny * ch - scrollY
        local vpW, vpH = sc:GetWidth(), sc:GetHeight()
        print(string.format("  Pin pixel pos: %.1f, %.1f  (viewport: %.0fx%.0f)", pinX, pinY, vpW, vpH))
        print(string.format("  In viewport? %s", (pinX>=0 and pinX<=vpW and pinY>=0 and pinY<=vpH) and "YES" or "NO — CLIPPED"))

    elseif msg == "debug" then
        -- Show what would be pinned on the current map
        local mapID = C_Map.GetBestMapForUnit("player")
        print(string.format("|cff00ccff[RepRadar]|r Current mapID: %d", mapID or 0))
        local count = 0
        for _, entry in ipairs(RR_DB) do
            if entry.mapID == mapID then
                local show = RR:ShouldShowEntry(entry)
                print(string.format("  [%s] %s (start:%d final:%s)",
                    show and "|cff00ff00SHOW|r" or "|cffff5555HIDE|r",
                    entry.name,
                    entry.startQuestID or 0,
                    tostring(entry.finalQuestID)))
                count = count + 1
            end
        end
        if count == 0 then
            print("|cffaaaaaa  No database entries for this mapID. Try opening the world map and flying to a Midnight zone.|r")
        end
        print(string.format("|cff00ccff[RepRadar]|r WorldMap data provider active: %s",
            tostring(WorldMapFrame and WorldMapFrame.dataProviders ~= nil)))

    elseif msg == "status" then
        local pending, done = 0, 0
        for _, entry in ipairs(RR_DB) do
            if RR:ShouldShowEntry(entry) then
                pending = pending + 1
            else
                done = done + 1
            end
        end
        print(string.format("|cff00ccff[RepRadar]|r %d storylines still need rep. %d done.", pending, done))

    else
        if RR_NS.UI then RR_NS.UI:Toggle() end
        print("|cff00ccff[RepRadar]|r Commands:")
        print("  |cffffffcc/rr|r          – Open settings panel")
        print("  |cffffffcc/rr pins|r     – Toggle map pins")
        print("  |cffffffcc/rr log|r      – Toggle quest log highlight")
        print("  |cffffffcc/rr scan|r     – Force rescan completion state")
        print("  |cffffffcc/rr status|r   – Print pending/done count")
        print("  |cffffffcc/rr pintest|r  – Place a solid green square at screen center (frame visibility test)")
        print("  |cffffffcc/rr pinpos|r   – Show where the first Eversong pin would be placed")
        print("  |cffffffcc/rr debug|r    – Show what pins should appear on current map")
    end
end
