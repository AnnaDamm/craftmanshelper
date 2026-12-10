-- Auction House price estimates for writ items, from Auctionator, TradeSkillMaster, auxForever, SnapPrice,
-- Naowh Forever, Mastercraft or CraftProfit (all optional; "AUTO" uses whichever is installed, in that order).
local ADDON_NAME, ns = ...

local Prices = {}
ns.Prices = Prices

-- Base reputation per writ tier, before rep bonuses. Raised in the hotfixes of 2026-12-08, when writs
-- became one-time quests (they were 75, 125 and 200).
ns.TIER_REP = { JOURNEYMAN = 175, EXPERT = 225, ARTISAN = 300 }

-- The Legacy perk Diplomat: +2% reputation per rank, up to 5 ranks. Legacy points are spent
-- per character, so the rank is a character setting (Settings tab).
ns.DIPLOMAT_RANKS, ns.DIPLOMAT_STEP = 5, 0.02

function ns.DiplomatRank()
    local c = ns.CH and ns.CH.db and ns.CH.db.char
    local rank = tonumber(c and c.diplomat) or 0
    return math.max(0, math.min(math.floor(rank), ns.DIPLOMAT_RANKS))
end

-- Reputation for turning in a writ, with Diplomat (rounded down, as the game does), or nil.
-- rank: a Diplomat rank (another character's); this character's when nil.
function ns.WritRep(writID, rank)
    local w = ns.Writs[writID]
    local base = w and ns.TIER_REP[w.tier]
    if not base then return nil end
    rank = math.max(0, math.min(tonumber(rank) or ns.DiplomatRank(), ns.DIPLOMAT_RANKS))
    return math.floor(base * (1 + ns.DIPLOMAT_STEP * rank) + 1e-6)
end

-- Coin pouches: turning in a writ gives one, by level, with a varying amount of gold.
ns.POUCHES = { JOURNEYMAN = 284584, EXPERT = 284585, ARTISAN = 284586 }
ns.POUCH_TIER = {}
for tier, id in pairs(ns.POUCHES) do ns.POUCH_TIER[id] = tier end
-- Average gold per pouch in copper. Wowhead's "average money contained" (2026-11-19) was 3490, 7507 and
-- 15179, when pouches paid up to 50s, 1g and 2g. The hotfixes of 2026-12-08 raised that to up to 1g,
-- 2g 50s and 6g, so these are the old averages times 2, 2.5 and 3 until the pouches you open say more.
ns.POUCH_AVERAGE = { JOURNEYMAN = 6980, EXPERT = 18768, ARTISAN = 45537 }
-- The shipped average counts as this many pouches next to the ones you've opened.
Prices.POUCH_PRIOR = 10
-- An amount this many times the average isn't from a pouch (something else paid out at once).
Prices.POUCH_OUTLIER = 20

local function PouchLog()
    local db = ns.CH and ns.CH.db
    if not (db and db.global) then return {} end
    db.global.pouches = db.global.pouches or {}
    return db.global.pouches
end

-- What a writ level's pouch pays: { itemID, average (copper), opened, min, max } where opened,
-- min and max are from the pouches opened on your account (min/max nil before the first).
function Prices.PouchStats(tier)
    local itemID, base = ns.POUCHES[tier], ns.POUCH_AVERAGE[tier]
    if not itemID then return nil end
    local r = PouchLog()[itemID] or {}
    local n, total = r.n or 0, r.total or 0
    local prior = Prices.POUCH_PRIOR
    return { itemID = itemID, average = (prior * base + total) / (prior + n), opened = n, min = r.min, max = r.max }
end

-- Records the gold from one opened pouch. Returns true when it was counted.
function Prices.RecordPouch(itemID, copper)
    local tier = ns.POUCH_TIER[itemID]
    if not (tier and copper and copper > 0) then return false end
    if copper > Prices.POUCH_OUTLIER * ns.POUCH_AVERAGE[tier] then return false end
    local log = PouchLog()
    local r = log[itemID] or { n = 0, total = 0 }
    r.n, r.total = r.n + 1, r.total + copper
    r.min = math.min(r.min or copper, copper)
    r.max = math.max(r.max or copper, copper)
    log[itemID] = r
    return true
end

-- Whether rep per gold (and Favor per gold) counts the coin pouch as money back (Settings; off
-- unless turned on).
function Prices.CashbackOn()
    local db = ns.CH and ns.CH.db
    return db ~= nil and db.profile ~= nil and db.profile.pouchInRepPerGold == true
end

-- Average copper in the coin pouch a writ's turn-in gives (whatever the Settings say).
function Prices.PouchGold(writID)
    local w = ns.Writs[writID]
    local stats = w and Prices.PouchStats(w.tier)
    return stats and math.floor(stats.average + 0.5) or 0
end

-- Copper you get back from the coin pouch for turning in a writ (0 with cashback off).
function Prices.Cashback(writID)
    if not Prices.CashbackOn() then return 0 end
    return Prices.PouchGold(writID)
end

-- Every pouch opened on your account: { opened, total (copper) }.
function Prices.PouchTotals()
    local out = { opened = 0, total = 0 }
    for itemID, r in pairs(PouchLog()) do
        if ns.POUCH_TIER[itemID] then
            out.opened, out.total = out.opened + (r.n or 0), out.total + (r.total or 0)
        end
    end
    return out
end

-- Reputation per gold for a net cost; math.huge when the pouch pays it all back.
function Prices.RepPerGold(rep, net)
    if not (rep and net) then return nil end
    if net <= 0 then return math.huge end
    return rep / (net / 10000)
end

-- "12.3", or "profit" when the pouch pays more than it costs.
function ns.FormatRepPerGold(v)
    if v == math.huge then return "profit" end
    return string.format("%.1f", v)
end

-- Prices older than this many days are flagged as stale.
Prices.STALE_DAYS = 3

-- TSM custom price used when no other is set: latest scan's lowest buyout, else market value.
Prices.DEFAULT_TSM_PRICE = "first(DBMinBuyout, DBMarket)"

Prices.SOURCES = { "AUCTIONATOR", "TSM", "AUX", "SNAPPRICE", "NAOWH", "MASTERCRAFT", "CRAFTPROFIT", "SCAN" } -- order tried by "AUTO"
Prices.SOURCE_NAMES = { AUCTIONATOR = "Auctionator", TSM = "TradeSkillMaster", AUX = "auxForever",
                        SNAPPRICE = "SnapPrice", NAOWH = "Naowh Forever", MASTERCRAFT = "Mastercraft",
                        CRAFTPROFIT = "CraftProfit", SCAN = "Craftman's Helper searches" }

local function Profile()
    local db = ns.CH and ns.CH.db
    return db and db.profile or {}
end

local function AuctionatorAPI()
    local api = _G.Auctionator and _G.Auctionator.API and _G.Auctionator.API.v1
    if api and api.GetAuctionPriceByItemID then return api end
end

local function TSMAPI()
    local api = _G.TSM_API
    if type(api) == "table" and api.GetCustomPriceValue then return api end
end

-- auxForever's API for other addons (its core/api.lua): GetLatestPrice(itemID) -> copper per item,
-- days since that look at the item; the price aux shows as "Value" in its tooltips.
local function AuxAPI()
    local api = _G.AuxForeverAPI
    if type(api) == "table" and api.GetLatestPrice then return api end
end

local function AddOnLoaded(name)
    local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return f ~= nil and f(name) and true or false
end

-- SnapPrice has no API for other addons; its saved data is global: SnapPriceDB.realms
-- ["<realm> - <faction>"] = { prices = { [itemID] = lowest buyout per unit }, lastScan = unix time }.
local function SnapPriceData()
    local db = _G.SnapPriceDB
    local realms = type(db) == "table" and db.realms
    if type(realms) ~= "table" then return nil end
    local key = (GetRealmName and GetRealmName() or "?") .. " - " ..
        (UnitFactionGroup and UnitFactionGroup("player") or "?")
    local d = realms[key]
    if type(d) == "table" and type(d.prices) == "table" then return d end
end

-- Mastercraft (by Shadowblade) has no API for other addons; its saved data is global and
-- account-wide: MastercraftDB.prices["<realm>-<faction>"] = { lastScan = unix time, items =
-- { [itemID] = { p = lowest buyout per item in copper, t = unix time it was seen, n = number
-- listed, tiers = { { price, qty }, ... } cheapest first, gone = true once it is off the AH } }.
-- Mastercraft scans only the items it needs, one at a time, so a price is per item and its own
-- time matters more than the last scan. Read defensively: nothing here is a published API.
local function MastercraftBook()
    local db = _G.MastercraftDB
    local books = type(db) == "table" and db.prices
    if type(books) ~= "table" then return nil end
    local faction = (UnitFactionGroup and UnitFactionGroup("player")) or "?"
    local realm = (GetRealmName and GetRealmName()) or "?"
    local book = books[realm .. "-" .. faction]
    if type(book) == "table" and type(book.items) == "table" then return book end
    -- Mastercraft shortens Forever's realm names ("EU Realm 1 PvP" -> "eu-pvp"), so the key is
    -- rarely GetRealmName(). Take this faction's books, never the other faction's: the only one
    -- there is, or else the most recently scanned one whose key names this realm's region and
    -- type, both ("eu" alone would match every EU realm). Guessing between realms would price
    -- writs from another realm's Auction House, so when nothing matches there is no price.
    local suffix = "-" .. faction
    local only, count, best = nil, 0, nil
    for key, b in pairs(books) do
        if type(key) == "string" and key:sub(-#suffix) == suffix
            and type(b) == "table" and type(b.items) == "table" then
            count, only = count + 1, b
            local prefix, words, all = key:sub(1, -#suffix - 1):lower(), 0, true
            for word in realm:lower():gmatch("%a+") do
                if word ~= "realm" then -- the one word every Forever realm name has
                    words = words + 1
                    if not prefix:find(word, 1, true) then all = false end
                end
            end
            if all and words > 0 and (not best or (b.lastScan or 0) > (best.lastScan or 0)) then
                best = b
            end
        end
    end
    if count == 1 then return only end
    return best
end

-- Naowh Forever's Auction Prices (NaowhForever_QoL/Loot/AuctionPrices.lua), on its global namespace:
-- AuctionPrice(itemID) -> copper, server time it was seen (its own scan, or the prices shipped with
-- its release); AuctionScanTime() -> server time of the last scan. When its own scan is over an
-- hour old it may answer from TSM or Auctionator instead, with a label in place of the time.
local function NaowhAPI()
    local api = _G.NaowhForever
    if type(api) == "table" and type(api.AuctionPrice) == "function" then return api end
end

local function Now()
    return (GetServerTime and GetServerTime()) or (time and time()) or 0
end

local function TSMPriceString()
    local s = Profile().tsmPrice
    if type(s) ~= "string" or s:match("^%s*$") then return Prices.DEFAULT_TSM_PRICE end
    return s
end

-- Each source: available() and get(itemID) -> copper, age in days (or nil).
local SOURCES = {
    AUCTIONATOR = {
        available = function() return AuctionatorAPI() ~= nil end,
        get = function(itemID)
            local api = AuctionatorAPI()
            local ok, price = pcall(api.GetAuctionPriceByItemID, ADDON_NAME, itemID)
            if not ok or type(price) ~= "number" or price <= 0 then return nil end
            local age
            if api.GetAuctionAgeByItemID then
                local okAge, a = pcall(api.GetAuctionAgeByItemID, ADDON_NAME, itemID)
                if okAge and type(a) == "number" then age = a end
            end
            return price, age
        end,
    },
    TSM = {
        available = function() return TSMAPI() ~= nil end,
        get = function(itemID)
            local ok, price = pcall(TSMAPI().GetCustomPriceValue, TSMPriceString(), "i:" .. itemID)
            if not ok or type(price) ~= "number" or price <= 0 then return nil end
            return price, nil -- TSM doesn't say how old a price is
        end,
    },
    AUX = {
        available = function() return AuxAPI() ~= nil end,
        get = function(itemID)
            local api = AuxAPI()
            if api.IsReady and not api.IsReady() then return nil end
            local ok, price, age = pcall(api.GetLatestPrice, itemID)
            if not ok or type(price) ~= "number" or price <= 0 then return nil end
            return price, type(age) == "number" and age or nil
        end,
    },
    -- Searches made in the Auction House's "Craftman's" tab (AHScan.lua).
    SCAN = {
        available = function() local s = ns.CH and ns.CH.AHScan; return s ~= nil and s.HasData() end,
        get = function(itemID)
            local s = ns.CH and ns.CH.AHScan
            if s then return s.Price(itemID) end
        end,
    },
    SNAPPRICE = {
        available = function() return AddOnLoaded("SnapPrice") or SnapPriceData() ~= nil end,
        get = function(itemID)
            local d = SnapPriceData()
            local price = d and d.prices[itemID]
            if type(price) ~= "number" or price <= 0 then return nil end
            local age
            if type(d.lastScan) == "number" and d.lastScan > 0 and time then
                age = math.max(0, time() - d.lastScan) / 86400
            end
            return price, age -- every price is from its last full scan
        end,
    },
}

SOURCES.NAOWH = {
    available = function() return NaowhAPI() ~= nil end,
    get = function(itemID)
        local ok, price, at = pcall(NaowhAPI().AuctionPrice, itemID)
        if not ok or type(price) ~= "number" or price <= 0 then return nil end
        if type(at) ~= "number" or at <= 0 then return price, nil end
        return price, math.max(0, Now() - at) / 86400
    end,
}

SOURCES.MASTERCRAFT = {
    available = function()
        local book = MastercraftBook()
        return book ~= nil and next(book.items) ~= nil
    end,
    get = function(itemID)
        local book = MastercraftBook()
        local e = book and book.items[itemID]
        if type(e) ~= "table" or e.gone then return nil end
        local price = tonumber(e.p)
        if not price or price <= 0 then return nil end
        local seen = tonumber(e.t) or tonumber(book.lastScan)
        local age
        if seen and seen > 0 then age = math.max(0, Now() - seen) / 86400 end
        return price, age
    end,
}

-- CraftProfit (by Vystery) prices reagents and recipes for its profession window, from its own AH scan,
-- Auctionator or TSM. Its global _G.CraftProfit has CraftProfit:GetReagentCost(itemID) -> copper to buy
-- one (AH, or a vendor for unlimited vendor items), CraftProfit:GetPriceAge(itemID) -> seconds, and
-- CraftProfit.Calc: GetCraftRecipe(itemID) -> a recipe this character knows that makes the item, and
-- Get(recipeID) -> { cost, costComplete, quantity (expected items per craft), reagents = { { itemID } } }.
-- An item this character can craft is priced at what crafting it costs when that is cheaper than buying
-- it, so writs you can fill yourself show what they really cost you. Read defensively: apart from
-- Calc:ReagentCostCrafted ("for companion addons") none of this is documented as an API for other addons.
local function CraftProfitAPI()
    local cp = _G.CraftProfit
    if type(cp) == "table" and type(cp.GetReagentCost) == "function" then return cp end
end

-- Age in days of an Auction House price; vendor prices never go stale, so they have none.
local function CraftProfitAge(cp, itemID, kind)
    if kind == "vendor" or type(cp.GetPriceAge) ~= "function" then return nil end
    local ok, seconds = pcall(cp.GetPriceAge, cp, itemID)
    if ok and type(seconds) == "number" and seconds >= 0 then return seconds / 86400 end
end

local function CraftProfitCalc(cp)
    local calc = cp.Calc
    if type(calc) == "table" and type(calc.Get) == "function" then return calc end
end

-- The recipe this character would craft the item with, or nil.
local function CraftProfitRecipe(calc, itemID)
    if type(calc.GetCraftRecipe) ~= "function" then return nil end
    local ok, recipeID = pcall(calc.GetCraftRecipe, calc, itemID)
    return ok and recipeID or nil
end

-- Copper for one crafted item, or nil when a reagent has no price. CraftProfit's own
-- ReagentCostCrafted is the reference; this is the fallback for versions without it.
local function CraftProfitCraftCost(calc, recipeID)
    local ok, eco = pcall(calc.Get, calc, recipeID)
    if not ok or type(eco) ~= "table" or not eco.costComplete then return nil end
    local cost, made = tonumber(eco.cost), tonumber(eco.quantity)
    if not (cost and made and cost > 0 and made > 0) then return nil end
    return cost / made
end

-- Age in days of the oldest Auction House price among a recipe's reagents.
local function CraftProfitCraftAge(cp, calc, recipeID)
    local ok, eco = pcall(calc.Get, calc, recipeID)
    if not ok or type(eco) ~= "table" or type(eco.reagents) ~= "table" then return nil end
    local age
    for _, reagent in ipairs(eco.reagents) do
        local a = type(reagent) == "table" and reagent.itemID and CraftProfitAge(cp, reagent.itemID, reagent.kind)
        if a and (not age or a > age) then age = a end
    end
    return age
end

-- Copper for one item, its kind ("craft", "ah" or "vendor") and, when crafted, the recipe.
local function CraftProfitCost(cp, itemID)
    local calc = CraftProfitCalc(cp)
    if calc and type(calc.ReagentCostCrafted) == "function" then
        local ok, unit, kind, recipeID = pcall(calc.ReagentCostCrafted, calc, itemID)
        if ok and type(unit) == "number" and unit > 0 then return unit, kind, recipeID end
        if ok then return nil end
    end
    local ok, buy, kind = pcall(cp.GetReagentCost, cp, itemID)
    if not ok or type(buy) ~= "number" or buy <= 0 then buy, kind = nil, nil end
    local recipeID = calc and CraftProfitRecipe(calc, itemID)
    local craft = recipeID and CraftProfitCraftCost(calc, recipeID)
    if craft and (not buy or craft < buy) then return craft, "craft", recipeID end
    return buy, kind
end

SOURCES.CRAFTPROFIT = {
    available = function() return CraftProfitAPI() ~= nil end,
    get = function(itemID)
        local cp = CraftProfitAPI()
        local unit, kind, recipeID = CraftProfitCost(cp, itemID)
        if not unit then return nil end
        if kind == "craft" then
            local calc = CraftProfitCalc(cp)
            return unit, calc and recipeID and CraftProfitCraftAge(cp, calc, recipeID)
        end
        return unit, CraftProfitAge(cp, itemID, kind)
    end,
}

-- The source in use: the one chosen in Settings if it's installed, or with "AUTO"
-- the first installed one. nil when there's none.
function Prices.ActiveSource()
    local pref = Profile().priceSource or "AUTO"
    if pref ~= "AUTO" then
        return (SOURCES[pref] and SOURCES[pref].available()) and pref or nil
    end
    for _, key in ipairs(Prices.SOURCES) do
        if SOURCES[key].available() then return key end
    end
end

function Prices.IsAvailable()
    return Prices.ActiveSource() ~= nil
end

function Prices.IsInstalled(key)
    return SOURCES[key] ~= nil and SOURCES[key].available()
end

function Prices.SourceName()
    local key = Prices.ActiveSource()
    return key and Prices.SOURCE_NAMES[key]
end

-- Whether a TSM custom price string is valid: true, or false and TSM's reason.
function Prices.CheckTSMPrice(s)
    local api = TSMAPI()
    if not (api and api.IsCustomPriceValid) then return true end
    local ok, valid, err = pcall(api.IsCustomPriceValid, s)
    if not ok then return false, tostring(valid) end
    return valid and true or false, err
end

-- Unix time of the price source's last full scan of the Auction House, or nil.
-- Auctionator: not part of its public API, so read defensively; it's account-wide, not per
-- realm. Its default scan is the incremental "browse" scan (TimeOfLastBrowseScan); the
-- replicate / GetAll scans are options, so the latest of the three counts.
-- SnapPrice: its last scan for this realm and faction.
-- Naowh Forever: its last scan for this realm and faction, or when its release's prices were taken.
-- Mastercraft: its last scan for this realm and faction (it scans per item, so each price also
-- carries its own time, which is what GetItemPrice reports as the age).
-- CraftProfit: its own scan's time when it prices from its own scan, Auctionator's when it uses
-- Auctionator; nothing for TSM.
local SCAN_FIELDS = { "TimeOfLastBrowseScan", "TimeOfLastReplicateScan", "TimeOfLastGetAllScan" }
function Prices.LastFullScan()
    local source = Prices.ActiveSource()
    if source == "SNAPPRICE" then
        local d = SnapPriceData()
        return d and type(d.lastScan) == "number" and d.lastScan > 0 and d.lastScan or nil
    end
    if source == "NAOWH" then
        local api = NaowhAPI()
        if not (api and type(api.AuctionScanTime) == "function") then return nil end
        local ok, t = pcall(api.AuctionScanTime)
        return ok and type(t) == "number" and t > 0 and t or nil
    end
    if source == "MASTERCRAFT" then
        local book = MastercraftBook()
        return book and type(book.lastScan) == "number" and book.lastScan > 0 and book.lastScan or nil
    end
    if source == "CRAFTPROFIT" then
        local cp = CraftProfitAPI()
        local sources = cp and cp.Sources
        local ok, def = false, nil
        if type(sources) == "table" and type(sources.Resolve) == "function" then ok, def = pcall(sources.Resolve, sources) end
        local key = ok and type(def) == "table" and def.key
        if key == "craftprofit" then
            local scanner = cp.Scanner
            if type(scanner) ~= "table" or type(scanner.GetLastScan) ~= "function" then return nil end
            local okScan, t = pcall(scanner.GetLastScan, scanner)
            return okScan and type(t) == "number" and t > 0 and t or nil
        end
        if key ~= "auctionator" then return nil end
        source = "AUCTIONATOR"
    end
    if source ~= "AUCTIONATOR" then return nil end
    local state = (_G.Auctionator and _G.Auctionator.SavedState) or _G.AUCTIONATOR_SAVEDVARS
    if type(state) ~= "table" then return nil end
    local latest
    for _, field in ipairs(SCAN_FIELDS) do
        local t = state[field]
        if type(t) == "number" and (not latest or t > latest) then latest = t end
    end
    return latest
end

-- A search in the "Craftman's" tab beats the price source when the source has no price, or
-- when the search is newer (a source that doesn't say how old its price is counts as a day old).
local function Searched(itemID, price, age)
    local p, a
    if SOURCES.SCAN.available() then p, a = SOURCES.SCAN.get(itemID) end
    if p and (not price or a < (age or 1)) then return p, a end
    if not price then return nil end
    return price, age
end

-- Unit price in copper and age in days (nil when unknown) for an item, or nil.
function Prices.GetItemPrice(itemID)
    local key = Prices.ActiveSource()
    if not key then return nil end
    if key == "SCAN" then return SOURCES.SCAN.get(itemID) end
    return Searched(itemID, SOURCES[key].get(itemID))
end

-- Estimate for a writ, or nil when the required item has no price:
--   { cost = copper, cashback = copper back from the coin pouch (0 when off), net = cost - cashback,
--     rep, repPerGold (from net; math.huge when the pouch pays it all), age = days (oldest price used),
--     writIncluded = true when the writ's own price is part of cost,
--     writMissing = true when it was asked for but the writ has no price }
-- includeWrit adds the price of the writ item itself (for players who buy writs).
function Prices.GetWritEstimate(writID, includeWrit)
    local w = ns.Writs[writID]
    if not w then return nil end
    local unit, age = Prices.GetItemPrice(w.item)
    if not unit then return nil end
    local cost = unit * (w.count or 1)
    local est = { age = age }
    if includeWrit then
        local writPrice, writAge = Prices.GetItemPrice(writID)
        if writPrice then
            cost = cost + writPrice
            est.writIncluded = true
            if writAge and (not age or writAge > age) then est.age = writAge end
        else
            est.writMissing = true
        end
    end
    est.cost = cost
    est.cashback = Prices.Cashback(writID)
    est.net = cost - est.cashback
    est.rep = ns.WritRep(writID)
    est.repPerGold = Prices.RepPerGold(est.rep, est.net)
    return est
end

-- Cost of buying a writ and its item off the AH, or nil when the writ itself has no price:
--   { writID, writPrice, itemCost (nil when unknown), cost = writ + items (nil when the item
--     price is unknown), cashback and net = cost - cashback (with cost), rep, repPerGold (from net,
--     nil without cost), age = oldest price in days }
function Prices.GetWritBuyEstimate(writID)
    local w = ns.Writs[writID]
    if not w then return nil end
    local writPrice, writAge = Prices.GetItemPrice(writID)
    if not writPrice then return nil end
    local e = { writID = writID, writPrice = writPrice, rep = ns.WritRep(writID), age = writAge }
    local unit, itemAge = Prices.GetItemPrice(w.item)
    if unit then
        e.itemCost = unit * (w.count or 1)
        e.cost = writPrice + e.itemCost
        e.cashback = Prices.Cashback(writID)
        e.net = e.cost - e.cashback
        e.repPerGold = Prices.RepPerGold(e.rep, e.net)
        if itemAge and (not e.age or itemAge > e.age) then e.age = itemAge end
    end
    return e
end

-- Every writ that can be bought, sorted. sortBy: "price" (cheapest first) or "rep" (most rep per
-- gold first). Writs whose item has no price go last, by writ price. filter(writID) -> bool is optional.
-- Writs for sale, sorted. sortBy:
--   "price"  total cost, low to high      "rep"  rep per gold, low to high
--   anything else: by valueOf(entry) (a string or number), low to high
-- desc reverses the order. For price and rep, writs whose item has no price are
-- always listed last. Ties go to the cheaper writ.
function Prices.GetBuyList(sortBy, filter, desc, valueOf)
    local list = {}
    for writID in pairs(ns.Writs) do
        if not filter or filter(writID) then
            local e = Prices.GetWritBuyEstimate(writID)
            if e then table.insert(list, e) end
        end
    end
    local function Cheaper(a, b)
        if (a.cost ~= nil) ~= (b.cost ~= nil) then return a.cost ~= nil end
        local ca, cb = a.cost or a.writPrice, b.cost or b.writPrice
        if ca ~= cb then return ca < cb end
        return a.writID < b.writID
    end
    local values = {}
    if valueOf and sortBy ~= "price" and sortBy ~= "rep" then
        for _, e in ipairs(list) do values[e] = valueOf(e) end
    end
    table.sort(list, function(a, b)
        if sortBy == "price" or sortBy == "rep" then
            if (a.cost ~= nil) ~= (b.cost ~= nil) then return a.cost ~= nil end
            if a.cost and b.cost then
                local va, vb = a.cost, b.cost
                if sortBy == "rep" then va, vb = a.repPerGold, b.repPerGold end
                if va ~= vb then
                    if desc then return va > vb end
                    return va < vb
                end
            elseif a.writPrice ~= b.writPrice then
                if desc then return a.writPrice > b.writPrice end
                return a.writPrice < b.writPrice
            end
            return Cheaper(a, b)
        end
        local va, vb = values[a], values[b]
        if va ~= vb and va ~= nil and vb ~= nil then
            if desc then return va > vb end
            return va < vb
        end
        return Cheaper(a, b)
    end)
    return list
end

-- Money with the game's gold/silver/copper coin icons, like the "Auction" tooltip line.
-- Falls back to plain text (FormatMoney) outside the client.
function ns.FormatMoneyIcons(copper)
    copper = math.floor((copper or 0) + 0.5)
    if GetMoneyString then return GetMoneyString(copper, true) end
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        return C_CurrencyInfo.GetCoinTextureString(copper)
    end
    return ns.FormatMoney(copper)
end

-- 14239 -> "1g 42s 39c"; leading zero units are dropped ("42s 39c", "5c").
function ns.FormatMoney(copper)
    copper = math.floor((copper or 0) + 0.5)
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    if g > 0 then return string.format("%dg %ds %dc", g, s, c) end
    if s > 0 then return string.format("%ds %dc", s, c) end
    return string.format("%dc", c)
end
