local ADDON_NAME, ns = ...

local CH = LibStub("AceAddon-3.0"):NewAddon(ADDON_NAME, "AceConsole-3.0", "AceEvent-3.0")
ns.CH = CH
_G.CraftmansHelper = CH -- handy for /dump while developing

-- Message fired (via AceEvent) whenever writ state may have changed.
ns.MSG_UPDATED = "CRAFTMANSHELPER_UPDATED"
-- Message fired when item names the window showed as missing have loaded.
ns.MSG_NAMES = "CRAFTMANSHELPER_NAMES"
-- Item IDs the window wanted a name for before the game had it: [itemID] = true.
ns.MissingNames = {}

ns.PROFESSIONS = { "ALCHEMY", "BLACKSMITHING", "ENGINEERING", "LEATHERWORKING", "TAILORING" }
ns.PROFESSION_NAMES = {
    ALCHEMY = "Alchemy",
    BLACKSMITHING = "Blacksmithing",
    ENGINEERING = "Engineering",
    LEATHERWORKING = "Leatherworking",
    TAILORING = "Tailoring",
}
ns.TIERS = { "JOURNEYMAN", "EXPERT", "ARTISAN" }
ns.TIER_NAMES = { JOURNEYMAN = "Journeyman", EXPERT = "Expert", ARTISAN = "Artisan" }

-- Reverse lookup: quest ID -> writ item ID.
ns.WritByQuest = {}
for writID, w in pairs(ns.Writs) do
    ns.WritByQuest[w.quest] = writID
end

local defaults = {
    profile = {
        showUnstarted = true,      -- include writs sitting in bags (not yet accepted) in "My Writs"
        hideCompleted = false,     -- "All Writs": hide writs already done
        professionFilter = "ALL",
        tierFilter = "ALL",
        mineSort = "zone",         -- "My Writs" table: sort column (mineSortDesc: reversed; nil = usual order)
        allSort = "name",          -- "All Writs" table: sort column (allSortDesc likewise)
        mineShowAlts = true,       -- "My Writs": sections for your other characters (same realm and faction)
        mineAltsOpen = {},         -- "My Writs": [character key] = true for unfolded character sections
        minimap = { hide = false }, -- LibDBIcon position/visibility
        tooltips = true,           -- add writ info to item tooltips
        markRecipes = true,        -- mark trainer and profession recipes that craft a writ item
        includeWritPrice = false,  -- add the writ's own AH price to the estimate and rep per gold
        priceSource = "AUTO",      -- "AUTO", "AUCTIONATOR", "TSM", "AUX", "SNAPPRICE", "NAOWH",
                                   -- "MASTERCRAFT" or "SCAN" (Prices.lua)
        tsmPrice = "",             -- TSM custom price string; empty = Prices.DEFAULT_TSM_PRICE
        -- Subtract the coin pouch's average gold (and a crate's silver) from costs in rep / Favor per gold.
        -- Off by default: with it, a writ whose pouch almost covers it shows a huge rep per gold. (Replaces
        -- the old "cashback" setting, which was on by default.)
        pouchInRepPerGold = false,
        buySort = "price",         -- "Buy Writs" tab: sort column: "name", "level", "price", "rep" or "have"
        buySortDesc = nil,         -- "Buy Writs" tab: reversed order; nil = the column's usual order
        extrasSort = "where",      -- Route tab "Worth buying" table: sort column (extrasSortDesc likewise)
        buyHideDone = true,        -- "Buy Writs" tab: hide writs already done
        buyHideOwned = true,       -- "Buy Writs" tab: hide writs in your quest log or bags (bank and alts are tagged)
        buyZone = "ALL",           -- "Buy Writs" tab: turn-in place filter: "ALL", a zone name or ns.ContinentFilter
        buyNpc = "ALL",            -- "Buy Writs" tab: turn-in NPC filter ("name;zone")
        buyPlanOnly = false,
        crateSort = "perFavor",    -- "Crates" tab: sort column (crateSortDesc: reversed; nil = usual order)
        crateLevel = "ALL",        -- "Crates" tab: "ALL" or a crate level (1 Apprentice .. 4 Artisan)
        crateKind = "ALL",         -- "Crates" tab: "ALL", "GATHERED" or "CRAFTED"
        crateOwned = false,        -- "Crates" tab: only crates in your bags or bank
        -- The Auction House's "Craftman's" tab: list shown and its filters (UI/AuctionTab.lua)
        ah = { list = "writs", zone = "ALL", npc = "ALL", level = "ALL", profession = "ALL", hideDone = true, hideOwned = false,
               crateLevel = "ALL", crateKind = "ALL", rowSort = "price",
               writItemCost = false, crateMatCost = false },
        tracker = { shown = true, locked = false }, -- small "next steps" window while a route is active
        pickups = true,            -- send the route past flight masters you don't know yet, when it's on the way
        useHearth = true,          -- let the route planner use your Hearthstone once when it saves time
        useTeleports = true,       -- ... mage city teleports (Teleports.lua), while you carry runes
        useMoonglade = true,       -- ... the druids' Teleport: Moonglade
        useEngineering = false,    -- ... the engineering transporters (they can misfire, so off by default)
        useShortestPath = true,    -- Shortest Path Forever guides routes when it's installed (ShortestPath.lua)
        routeExtras = true,        -- after planning, list writs for sale that are delivered along the route
    },
    char = {
        -- Writs turned in: [questID] = server time the addon first saw it done. Writs are one-time
        -- quests since 2026-12-08 (they were daily, saved in `completed` until the reset).
        writsDone = {},
        -- Flight masters whose flight path this character knows: [npcID] = true (FlightPaths.lua).
        flightPaths = {},
        -- The continent routes stick to (its map ID); nil = all of them.
        routeContinent = nil,
        -- "Shopping" tab filters, as buyZone and buyNpc; nil = all.
        shopZone = nil,
        shopNpc = nil,
        -- Where the Hearthstone takes you: { name = bind location, map, x, y } (Hearth.lua).
        hearth = nil,
        -- Rank of the Legacy perk Diplomat (0-5, +2% reputation each) on this character.
        diplomat = 0,
        reagentEconomy = false, -- Legacy perk: mage teleports need no Rune of Teleportation (Teleports.lua)
        repGoal = nil, -- Buy Writs: the reputation to plan for; nil = the next standing (Reputation.lua)
    },
    global = {
        -- Turn-in locations recorded in-game: [questID] = { npcID, name, map, x, y }
        learned = {},
        -- Writs and writ items each of your characters holds: ["Realm-Name"] = { ... } (Alts.lua)
        characters = {},
        -- Auction House searches from the "Craftman's" tab: ["Realm - Faction"][itemID] =
        -- { p = lowest unit price, q = listed, l = { { price, count } }, t = time } (AHScan.lua)
        scans = {},
        -- Tutorials already shown: [key] = true (Tutorial.lua; "main" and "ah")
        tutorials = {},
        -- Gold from opened Coin Pouches: [pouch itemID] = { n, total, min, max } (Pouches.lua)
        pouches = {},
    },
}

function CH:OnInitialize()
    self.db = LibStub("AceDB-3.0"):New("CraftmansHelperDB", defaults, true)
    self:MigrateOneTimeWrits()
    self:RegisterChatCommand("writs", "SlashCommand")
    self:RegisterChatCommand("craftmanshelper", "SlashCommand")
end

-- Writs became one-time quests, with more reputation and gold, in the hotfixes of 2026-12-08.
-- Daily completions (`completed`, until the reset) mean nothing now: the server's completed flag
-- says which writs are done. Coin pouches pay more, so the ones opened before are kept apart.
function CH:MigrateOneTimeWrits()
    self.db.char.completed = nil
    local g = self.db.global
    if (g.oneTimeWrits or 0) < 1 then
        if next(g.pouches) then g.pouchesDaily = g.pouches end
        g.pouches = {}
        g.oneTimeWrits = 1
    end
end

function CH:Print(...)
    -- AceConsole's Print with our own coloured prefix.
    DEFAULT_CHAT_FRAME:AddMessage("|cffd4a017Craftman's Helper|r: " .. strjoin(" ", tostringall(...)))
end

local HELP = {
    "/writs - toggle the window",
    "/writs all - open the All Writs tab",
    "/writs route - plan a delivery route and start the waypoints",
    "/writs clear - clear the route and any waypoints set by this addon",
    "/writs tracker - show / hide the small route tracker window",
    "/writs why - show the route planner's travel times to the current stop",
    "/writs status - print a summary in chat",
    "/writs shopping - open the shopping list",
    "/writs buy - writs that are cheapest to buy on the Auction House",
    "/writs crates - what Waylaid Crates cost to fill, per Merchant's Favor",
    "/writs settings - open the settings",
    "/writs tutorial - a guided tour of the window",
    "/writs ahcheck - what was found of TradeSkillMaster's or auxForever's Auction House window",
    "/writs minimap - show / hide the minimap button",
    "/writs resetpos - move the window and route tracker back to the middle of the screen",
    "/writs tooltips - turn writ info in item tooltips on / off",
    "/writs pouches - what the coin pouches from writs pay",
    "/writs pouches debug - show in chat what the addon sees when you open a pouch",
    "/writs export - share the turn-in locations and coin pouches you've recorded",
    "/writs learned - list turn-in locations recorded in-game",
}

function CH:SlashCommand(input)
    local cmd = strtrim(input or ""):lower()
    if cmd == "" then
        self.UI:Toggle()
    elseif cmd == "all" then
        self.UI:Show("all")
    elseif cmd == "route" then
        self.Route:Plan()
        self.UI:Show("route")
    elseif cmd == "clear" then
        self.Route:Clear()
        self.Nav:Clear("manual")
        self:Print("Waypoints cleared.")
    elseif cmd == "shopping" then
        self.UI:Show("shopping")
    elseif cmd == "why" then
        self.Route:Explain()
    elseif cmd == "tracker" then
        local shown = not self.db.profile.tracker.shown
        self.RouteTracker:SetShown(shown)
        self:Print("Route tracker " .. (shown and "on" or "off") ..
            ((shown and not self.Route:IsActive()) and " (it appears once you plan a route)." or "."))
    elseif cmd == "buy" then
        self.UI:Show("buy")
    elseif cmd == "crates" or cmd == "crate" then
        self.UI:Show("crates")
    elseif cmd == "tutorial" or cmd == "tour" then
        self.Tours:StartMain()
    elseif cmd == "ahcheck" then
        self.AuctionTab:Check()
    elseif cmd == "settings" or cmd == "options" or cmd == "config" then
        self.UI:Show("settings")
    elseif cmd == "resetpos" or cmd == "reset" then
        self.UI:ResetPosition()
        self.RouteTracker:ResetPosition()
        self:Print("Window and route tracker moved back to the middle of the screen.")
    elseif cmd == "minimap" then
        self.Minimap:Toggle()
    elseif cmd == "tooltips" then
        self.db.profile.tooltips = not self.db.profile.tooltips
        self:Print("Item tooltips " .. (self.db.profile.tooltips and "on." or "off."))
    elseif cmd == "export" then
        self.UI:ShowExport()
    elseif cmd == "pouches" or cmd == "pouch" then
        self.Pouches:PrintStats()
    elseif cmd == "pouches debug" or cmd == "pouch debug" then
        self.Pouches:ToggleDebug()
    elseif cmd == "status" then
        self:PrintStatus()
    elseif cmd == "learned" then
        self:PrintLearned()
    else
        for _, line in ipairs(HELP) do self:Print(line) end
    end
end

function CH:PrintStatus()
    local counts = self.Tracker:GetCounts()
    self:Print(string.format("%d ready, %d in progress, %d not started (in bags), %d of %d done.",
        counts.ready, counts.active, counts.inbags, counts.done, counts.total))
end

function CH:PrintLearned()
    local n = 0
    for questID, l in pairs(self.db.global.learned) do
        local writID = ns.WritByQuest[questID]
        local w = writID and ns.Writs[writID]
        self:Print(string.format("%s -> %s (map %s, %.1f, %.1f)", w and w.name or questID,
            l.name or "?", tostring(l.map), l.x or 0, l.y or 0))
        n = n + 1
    end
    if n == 0 then self:Print("No turn-in locations recorded yet.") end
end

-- Recorded turn-in locations the addon doesn't ship with yet, and coin pouch amounts, as
-- shareable text. Returns the text, the number of locations and the number of pouch lines.
-- Format v2 (one line per writ quest): quest;source;id;kind;name;map;x;y
-- Pouch lines: pouch;itemID;opened;total copper;min;max
-- No "|" anywhere: WoW treats it as an escape character in edit boxes
-- ("||" shows as "|", "|t" starts a texture), which mangled v1 exports.
function CH:BuildExport()
    local lines, n = {}, 0
    local version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")) or "?"
    table.insert(lines, "CraftmansHelper export v2 (addon " .. version .. ")")
    local quests = {}
    for questID in pairs(self.db.global.learned) do table.insert(quests, questID) end
    table.sort(quests)
    for _, questID in ipairs(quests) do
        local l = self.db.global.learned[questID]
        local writID = ns.WritByQuest[questID]
        local w = writID and ns.Writs[writID]
        local static = w and w.turnIn and ns.TurnIns[w.turnIn]
        if w and l.map and l.x and not (static and static.x) then
            local name = (l.name or ""):gsub("[|;]", "/")
            table.insert(lines, string.format("%d;%s;%s;%s;%s;%d;%.1f;%.1f", questID, l.source or "turnin",
                tostring(l.npcID or ""), l.kind or "", name, l.map, l.x, l.y))
            n = n + 1
        end
    end
    local pouches = 0
    for _, tier in ipairs(ns.TIERS) do
        local id = ns.POUCHES[tier]
        local r = (self.db.global.pouches or {})[id]
        if r and (r.n or 0) > 0 then
            table.insert(lines, string.format("pouch;%d;%d;%d;%d;%d", id, r.n, r.total, r.min or 0, r.max or 0))
            pouches = pouches + 1
        end
    end
    return table.concat(lines, "\n"), n, pouches
end

-- Seconds left of a cooldown that started at `start` and lasts `duration` (0 when ready).
-- In combat the game can hand addons cooldowns as secret values, which can't be compared or added
-- (issue #8): then the end time last seen for `key` out of combat is used.
local cooldownEnds = {}
function ns.CooldownLeft(key, start, duration)
    local secret = issecretvalue and ((start ~= nil and issecretvalue(start))
        or (duration ~= nil and issecretvalue(duration)))
    if secret then
        local ends = cooldownEnds[key]
        return ends and math.max(0, ends - GetTime()) or 0
    end
    if not (start and duration) or start == 0 or duration <= 1.5 then -- 1.5: global cooldown
        cooldownEnds[key] = nil
        return 0
    end
    cooldownEnds[key] = start + duration
    return math.max(0, start + duration - GetTime())
end

function ns.FormatDuration(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    if h > 0 then return string.format("%dh %dm", h, m) end
    return string.format("%dm", m)
end
