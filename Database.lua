-- =============================================================================
-- RepRadar — Database.lua
-- =============================================================================
--
-- HOW TO UPDATE THIS FILE WHEN NEW PATCHES ADD QUESTS
-- ====================================================
--
-- 1. FINDING QUEST IDs
--    Go to: wowhead.com/quests/midnight
--    Filter by "Rewards Reputation" on the left sidebar.
--    Each quest URL contains the ID: wowhead.com/quest=XXXXX/quest-name
--    In-game: install the Wowhead Looter addon — it auto-captures IDs as you play.
--    In-game (quick): while a quest is in your log, run:
--      /script local i=C_QuestLog.GetLogIndexForQuestID(GetQuestID()); print(C_QuestLog.GetInfo(i).questID)
--
-- 2. FINDING STORYLINE FINAL QUEST IDs
--    Go to the Sojourner achievement page for that zone, e.g.:
--      wowhead.com/achievement=61957/sojourner-of-eversong-woods
--    The comments section (by "varenne") lists every quest in each storyline in order.
--    The LAST quest listed for a storyline is the one that gives 250 rep.
--
-- 3. FINDING MAP IDs (mapID)
--    In-game: /script print(C_Map.GetBestMapForUnit("player"))
--    Run this while standing in the zone you want.
--
-- 4. FINDING FACTION IDs (factionID)
--    In-game: /script for i=1,100 do local name=GetFactionInfoByID(i) if name then print(i,name) end end
--    Or search: wowhead.com/factions/midnight — the URL contains the ID.
--    NOTE: Midnight uses a Renown system. FactionIDs marked TODO below need
--    to be confirmed in-game on launch. Use the slash command above.
--
-- 5. ADDING A NEW STORYLINE
--    Copy an existing entry block, fill in the fields, add it to the table.
--    Set finalQuestID = startQuestID if it's a single-quest storyline.
--    Set finalQuestID = nil if you only know the start quest for now —
--    the addon will fall back to checking the start quest for completion.
--
-- 6. ADDING A NEW ZONE (new patch)
--    Add a new block to RR_DB.zones at the bottom following the same pattern.
--    Add the achievementID from the new zone's Sojourner achievement page.
--
-- =============================================================================

local ADDON_NAME, RR_NS = ...

-- ---------------------------------------------------------------------------
-- Faction IDs
-- NOTE: Confirm these in-game with:
--   /script print(GetFactionInfoByID(ID))
-- These are best-guess based on Wowhead faction data at launch.
-- Update if they are wrong.
-- ---------------------------------------------------------------------------

local FACTION = {
    SILVERMOON_COURT = 2688,  -- TODO: confirm in-game
    AMANI_TRIBE      = 2689,  -- TODO: confirm in-game
    HARATI           = 2690,  -- TODO: confirm in-game
    THE_SINGULARITY  = 2691,  -- TODO: confirm in-game
}

-- ---------------------------------------------------------------------------
-- Map IDs (confirmed from Wowhead /way data)
-- ---------------------------------------------------------------------------

local MAP = {
    SILVERMOON_CITY  = 2393,
    EVERSONG_WOODS   = 2395,
    ZULAMAN          = 2403,  -- TODO: confirm with /script print(C_Map.GetBestMapForUnit("player"))
    HARANDAR         = 2413,
    VOIDSTORM        = 2405,
    VOIDSTORM_INNER  = 2444,  -- sub-zone seen in quest data
}

-- ---------------------------------------------------------------------------
-- Achievement IDs (Sojourner achievements — account-wide in Midnight)
-- These are used as a secondary check alongside IsQuestFlaggedCompleted.
-- ---------------------------------------------------------------------------

local ACH = {
    SOJOURNER_EVERSONG = 61957,
    SOJOURNER_ZULAMAN  = 61452,
    SOJOURNER_HARANDAR = 61739,
    SOJOURNER_VOIDSTORM = 61864,
}

-- ---------------------------------------------------------------------------
-- THE DATABASE
--
-- Each entry represents one Sojourner storyline (or campaign/weekly quest).
-- Fields:
--   name          Display name shown in tooltips and the UI panel
--   zone          Human-readable zone name
--   mapID         Map to place the pin on (use MAP constants above)
--   x, y          Coordinates of the FIRST quest pickup location (0-100 scale)
--   faction       Human-readable faction name
--   factionID     Numeric faction ID (use FACTION constants above)
--   repAmount     Rep given by the final quest (250 for Sojourner endings)
--   startQuestID  First quest in the chain — used for "has anyone started this?"
--   finalQuestID  Last quest in the chain — used for "is this fully complete?"
--                 Set equal to startQuestID for single-quest storylines.
--                 Set to nil if unknown — addon falls back to startQuestID.
--   achievementID The Sojourner achievement this storyline belongs to.
--                 Used as account-wide completion supplement.
-- ---------------------------------------------------------------------------

RR_DB = {

    -- =========================================================================
    -- EVERSONG WOODS
    -- Achievement: Sojourner of Eversong Woods (61957)
    -- Faction: Silvermoon Court
    -- Source: wowhead.com/achievement=61957/sojourner-of-eversong-woods
    -- =========================================================================

    {
        name         = "Theft Tracking",
        zone         = "Eversong Woods",
        mapID        = MAP.EVERSONG_WOODS,
        x         = 41.13, y         = 38.49,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 88977,  -- Reenact the Crime
        finalQuestID = 90544,  -- Thief at Bark
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "Port Detective",
        zone         = "Eversong Woods",
        mapID        = MAP.EVERSONG_WOODS,
        x         = 46.89, y         = 45.18,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 87392,  -- Cargo Conspiracy
        finalQuestID = 87398,  -- Smuggler Showdown
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "Far Striding",
        zone         = "Eversong Woods",
        mapID        = MAP.EVERSONG_WOODS,
        x         = 45.29, y         = 45.86,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 94371,  -- A Ranger's Dream
        finalQuestID = nil,    -- TODO: identify final quest from wowhead storyline list
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "Murder Row: Rumors Abound",
        zone         = "Silvermoon City",
        mapID        = MAP.SILVERMOON_CITY,
        x         = 55.93, y         = 63.77,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 90835,  -- Murder Row: Rumors Abound
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "Sunbath, Take Me Away",
        zone         = "Eversong Woods",
        mapID        = MAP.EVERSONG_WOODS,
        x         = 48.73, y         = 76.70,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 91271,  -- A Fish! (appears to be single-quest)
        finalQuestID = 91271,
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "Lesser Evil",
        zone         = "Silvermoon City",
        mapID        = MAP.SILVERMOON_CITY,
        x         = 54.54, y         = 61.65,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 90669,  -- Gold is Gold
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "Blinding Sun",
        zone         = "Eversong Woods",
        mapID        = MAP.EVERSONG_WOODS,
        x         = 50.54, y         = 78.19,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 87399,  -- Facing the Sun
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "Paladin Rescue",
        zone         = "Silvermoon City",
        mapID        = MAP.SILVERMOON_CITY,
        x         = 53.23, y         = 69.68,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 90547,  -- Missing Paladins
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "Scootin' Through Silvermoon",
        zone         = "Silvermoon City",
        mapID        = MAP.SILVERMOON_CITY,
        x         = 35.78, y         = 69.03,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 92729,  -- Hounded and Hassled
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "The Drinking Debt",
        zone         = "Silvermoon City",
        mapID        = MAP.SILVERMOON_CITY,
        x         = 57.72, y         = 68.89,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 87455,  -- Trials and Tabulations
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "Daggerspine Landing",
        zone         = "Eversong Woods",
        mapID        = MAP.EVERSONG_WOODS,
        x         = 38.99, y         = 61.58,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 91493,  -- Not What I Ordered
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "Flowers for Amalthea",
        zone         = "Eversong Woods",
        mapID        = MAP.EVERSONG_WOODS,
        x         = 37.51, y         = 72.52,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 92021,  -- Graveblossom Gardening
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "Tailor Troubles",
        zone         = "Silvermoon City",
        mapID        = MAP.SILVERMOON_CITY,
        x         = 48.31, y         = 54.60,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 91386,  -- Mad to Measure
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "Runestone Rumbles",
        zone         = "Eversong Woods",
        mapID        = MAP.EVERSONG_WOODS,
        x         = 50.17, y         = 34.26,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 92396,  -- Calling in the Cavalry
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "How to Train Your Protegee",
        zone         = "Eversong Woods",
        mapID        = MAP.EVERSONG_WOODS,
        x         = 42.57, y         = 14.56,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 91284,  -- A Path Not Yet Chosen
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_EVERSONG,
    },
    {
        name         = "Aspiring Academic",
        zone         = "Silvermoon City",
        mapID        = MAP.SILVERMOON_CITY,
        x         = 33.20, y         = 74.17,
        faction      = "Silvermoon Court",
        factionID    = FACTION.SILVERMOON_COURT,
        repAmount    = 250,
        startQuestID = 94396,  -- Down a Peg
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_EVERSONG,
    },

    -- =========================================================================
    -- HARANDAR
    -- Achievement: Sojourner of Harandar (61739)
    -- Faction: Hara'ti
    -- Source: wowhead.com/achievement=61739/sojourner-of-harandar
    -- =========================================================================

    {
        name         = "A Goblin in Harandar",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 47.10, y         = 45.77,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 90533,  -- Go Get Orweyna!
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },
    {
        name         = "Late Bloomers",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 36.93, y         = 25.98,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 90537,  -- Late Bloomers
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },
    {
        name         = "Peril Among Petals",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 65.39, y         = 22.68,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 91063,  -- The Blooming Lattice
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },
    {
        name         = "Harandar's Kitchen",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 40.86, y         = 23.18,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 91585,  -- Fresh from the Garden
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },
    {
        name         = "Cultivating Hope",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 34.90, y         = 24.99,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 91872,  -- The Former Rootwarden
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },
    {
        name         = "A Palette of Feelings",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 70.50, y         = 51.20,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 92694,  -- Dusk Among Pigments
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },
    {
        name         = "Bloomtown",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 31.44, y         = 64.93,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 92732,  -- Light Disturbance
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },
    {
        name         = "Trials of the Shul'ka",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 52.18, y         = 55.09,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 90824,  -- My Brother's Alive!
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },
    {
        name         = "The Legend of Aln'sharan",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 67.73, y         = 27.47,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 90467,  -- Tales of the Sky
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },
    {
        name         = "The Greenspeaker's Vigil",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 65.41, y         = 28.08,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 91346,  -- Supplicants to the Goddess
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },
    {
        name         = "Haranir Never Say Die",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 48.78, y         = 44.35,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 91550,  -- A Game of Silence and Shadow
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },
    {
        name         = "The Silence at Fungara Village",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 43.91, y         = 71.73,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 91376,  -- Little Monsters
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },
    {
        name         = "Hunter's Rights",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 69.45, y         = 52.79,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 92882,  -- A Hunter's Plight
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },
    {
        name         = "Predator Reintroduction",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 69.56, y         = 50.64,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 92865,  -- Feeding the Buds
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },
    {
        name         = "The Grudge Pit",
        zone         = "Harandar",
        mapID        = MAP.HARANDAR,
        x         = 71.81, y         = 64.01,
        faction      = "Hara'ti",
        factionID    = FACTION.HARATI,
        repAmount    = 250,
        startQuestID = 90616,  -- You Strong?
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_HARANDAR,
    },

    -- =========================================================================
    -- VOIDSTORM
    -- Achievement: Sojourner of Voidstorm (61864)
    -- Faction: The Singularity
    -- Source: wowhead.com/achievement=61864/sojourner-of-voidstorm
    -- =========================================================================

    {
        name         = "The Void Peers Back",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM,
        x         = 41.17, y         = 61.55,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 87388,  -- A Bigger Beast
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "The Nethersent",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM,
        x         = 56.18, y         = 71.85,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 90782,  -- The Nethersent
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "Pathogenic Problem",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM,
        x         = 35.92, y         = 48.25,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 91559,  -- Virulent Vermin
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "Shadowguard's Shadow",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM_INNER,
        x         = 39.77, y         = 84.10,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 92390,  -- Risk for Research
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "Breaking the Triad",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM_INNER,
        x         = 34.91, y         = 80.23,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 91566,  -- Voidscar Arena: The Hate Spire
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "Secrets in the Dark",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM,
        x         = 36.87, y         = 58.57,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 92939,  -- It's Not Just a Rock!
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "To Be Changed",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM,
        x         = 53.70, y         = 69.93,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 91533,  -- What We Leave Behind
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "A Domanaar's Best Friend",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM,
        x         = 52.06, y         = 67.47,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 91363,  -- Harvest of Darkness
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "Shadow Puppets",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM,
        x         = 51.83, y         = 71.96,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 91145,  -- The Conquered Heroes
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "The Nightbreaker",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM,
        x         = 42.38, y         = 75.37,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 90910,  -- Overwhelming Darkness
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "A Voice Inside",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM,
        x         = 41.46, y         = 74.02,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 91884,  -- The Illusion of Motion
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "A Gift, Given Freely",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM_INNER,
        x         = 39.93, y         = 84.14,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 92603,  -- O Lonely Star
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "Go Low, Go Loud",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM,
        x         = 36.05, y         = 59.81,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 92657,  -- The Brewing Storm
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "Oaths to Family",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM,
        x         = 44.69, y         = 68.58,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 90838,  -- Oaths and Heirlooms
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "A Dance with the Devil",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM,
        x         = 51.18, y         = 68.43,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 90914,  -- A Born Killer
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },
    {
        name         = "A More Potent Foe",
        zone         = "Voidstorm",
        mapID        = MAP.VOIDSTORM,
        x         = 53.25, y         = 70.39,
        faction      = "The Singularity",
        factionID    = FACTION.THE_SINGULARITY,
        repAmount    = 250,
        startQuestID = 92505,  -- Truth of the Past
        finalQuestID = nil,    -- TODO
        achievementID = ACH.SOJOURNER_VOIDSTORM,
    },

    -- =========================================================================
    -- ZUL'AMAN
    -- Achievement: Sojourner of Zul'Aman (61452)
    -- Faction: Amani Tribe
    -- Source: wowhead.com/achievement=61452/sojourner-of-zulaman
    -- Storylines: Healing the Spirit, Between Two Trolls, Unlikely Friends,
    --   Reclaiming de Honor, Loa of Murlocs, Bitter Honor, A Venomous History,
    --   Something Vile This Way Comes, Bloodstains, Sawdust to Sawdust,
    --   Sorrowing Kin, The Voice
    -- TODO: Add quest IDs and coordinates from wowhead.com/achievement=61452
    -- =========================================================================

    -- Example structure (fill in with real data from Wowhead):
    -- {
    --     name         = "Healing the Spirit",
    --     zone         = "Zul'Aman",
    --     mapID        = MAP.ZULAMAN,
    --     x         = 0, y         = 0,       -- TODO: get from /way data on Wowhead
    --     faction      = "Amani Tribe",
    --     factionID    = FACTION.AMANI_TRIBE,
    --     repAmount    = 250,
    --     startQuestID = 0,           -- TODO
    --     finalQuestID = nil,         -- TODO
    --     achievementID = ACH.SOJOURNER_ZULAMAN,
    -- },

}

-- Build a lookup table by startQuestID for fast access in Core.lua
RR_DB_ByQuestID = {}
for _, entry in ipairs(RR_DB) do
    if entry.startQuestID then
        RR_DB_ByQuestID[entry.startQuestID] = entry
    end
    if entry.finalQuestID and entry.finalQuestID ~= entry.startQuestID then
        RR_DB_ByQuestID[entry.finalQuestID] = entry
    end
end
