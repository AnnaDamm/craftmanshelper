"""Tests for Prices.lua (Auctionator price estimates) against a stubbed Auctionator API, in Lua 5.1.

    pip install lupa
    python tests/test_prices.py
"""
import sys
from pathlib import Path

from lupa.lua51 import LuaRuntime

ADDON = Path(__file__).resolve().parent.parent / "CraftmansHelper"

STUBS = r"""
ns = {}
ns.Writs = {
    [100] = { quest = 1000, tier = "JOURNEYMAN", item = 1, count = 1 },
    [200] = { quest = 2000, tier = "ARTISAN", item = 2, count = 4 },
    [300] = { quest = 3000, tier = "EXPERT", item = 3, count = 1 }, -- never seen on the AH
}
prices = { [1] = 14239, [2] = 2500 }
ages = { [1] = 0, [2] = 5 }
calls = {}
ns.CH = { db = { profile = { pouchInRepPerGold = false }, global = {} } }
AuctionatorStub = { API = { v1 = {
    GetAuctionPriceByItemID = function(caller, id) table.insert(calls, caller); return prices[id] end,
    GetAuctionAgeByItemID = function(caller, id) return ages[id] end,
} } }
"""

lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute(STUBS)
g = lua.globals()
lua.execute("function _load(src, name) local f = assert(loadstring(src, name)); f('CraftmansHelper', ns) end")
g._load((ADDON / "Prices.lua").read_text(encoding="utf-8"), "Prices.lua")
_new = lua.eval("{ ns.TIER_REP.JOURNEYMAN, ns.TIER_REP.EXPERT, ns.TIER_REP.ARTISAN, ns.POUCH_AVERAGE.JOURNEYMAN, ns.POUCH_AVERAGE.EXPERT, ns.POUCH_AVERAGE.ARTISAN }")
NEW_VALUES = [_new[i] for i in range(1, 7)]
# The checks below were worked out with the values from before writs became one-time quests.
lua.execute("ns.TIER_REP = { JOURNEYMAN = 75, EXPERT = 125, ARTISAN = 200 }; ns.POUCH_AVERAGE = { JOURNEYMAN = 3490, EXPERT = 7507, ARTISAN = 15179 }")
P = g.ns.Prices
fmt = g.ns.FormatMoney

failures = 0


def check(name, cond, detail=""):
    global failures
    print(("ok   " if cond else "FAIL ") + name + ("" if cond else f"  {detail}"))
    failures += 0 if cond else 1


check("one-time writs: 175 / 225 / 300 reputation", NEW_VALUES[:3] == [175, 225, 300], NEW_VALUES[:3])
check("coin pouch estimates: old averages x2, x2.5, x3", NEW_VALUES[3:] == [6980, 18768, 45537], NEW_VALUES[3:])

# Money formatting
for copper, want in [(14239, "1g 42s 39c"), (4239, "42s 39c"), (5, "5c"), (0, "0c"),
                     (10000, "1g 0s 0c"), (100, "1s 0c"), (1234567, "123g 45s 67c"), (99.6, "1s 0c")]:
    got = fmt(copper)
    check(f"FormatMoney({copper})", got == want, f"got {got!r}")

# Without Auctionator
check("no Auctionator: unavailable", not P.IsAvailable())
check("no Auctionator: no estimate", P.GetWritEstimate(100) is None)

g.Auctionator = g.AuctionatorStub
check("Auctionator: available", P.IsAvailable())

e = P.GetWritEstimate(100)
check("journeyman cost", e.cost == 14239, e.cost)
check("journeyman rep", e.rep == 75, e.rep)
check("journeyman rep per gold", abs(e.repPerGold - 75 / 1.4239) < 1e-9, e.repPerGold)
check("fresh price age", e.age == 0, e.age)
check("callerID is the addon name", g.calls[1] == "CraftmansHelper", g.calls[1])

e = P.GetWritEstimate(200)
check("count multiplies cost", e.cost == 10000, e.cost)
check("artisan rep per gold", e.repPerGold == 200, e.repPerGold)
check("stale age reported", e.age == 5 and e.age > P.STALE_DAYS, e.age)

check("writ price off by default", not e.writIncluded and not e.writMissing)

# Including the writ's own price (writ 100 is on the AH, writ 200 isn't).
lua.execute("prices[100] = 5761; ages[100] = 7")
e = P.GetWritEstimate(100, True)
check("incl. writ: cost adds writ price", e.cost == 14239 + 5761, e.cost)
check("incl. writ: rep per gold uses total", e.repPerGold == 37.5, e.repPerGold)
check("incl. writ: flagged", e.writIncluded and not e.writMissing)
check("incl. writ: oldest age wins", e.age == 7, e.age)
e = P.GetWritEstimate(100, False)
check("excl. writ: cost unchanged", e.cost == 14239 and not e.writIncluded, e.cost)
e = P.GetWritEstimate(200, True)
check("writ without price: item cost only", e.cost == 10000, e.cost)
check("writ without price: flagged missing", e.writMissing and not e.writIncluded)
check("writ without price: item age kept", e.age == 5, e.age)

check("unknown item: no estimate", P.GetWritEstimate(300) is None)
check("unknown item, incl. writ: no estimate", P.GetWritEstimate(300, True) is None)
check("unknown writ: no estimate", P.GetWritEstimate(999) is None)

# Buy list: writ 100 (writ 5761 + item 14239 = 20000, 75 rep -> 37.5/g),
# writ 200 (writ 2000 + item 10000 = 12000, 200 rep -> 166.7/g), writ 300 (writ 1000, item unknown).
lua.execute("prices[100] = 5761; ages[100] = 7; prices[200] = 2000; prices[300] = 1000; prices[3] = nil")
e = P.GetWritBuyEstimate(300)
check("buy: item unknown keeps writ price", e.writPrice == 1000 and e.cost is None and e.repPerGold is None)
lua.execute("prices[400] = nil")
check("buy: writ without price is not buyable", P.GetWritBuyEstimate(100 + 900) is None)

ids = lambda lst: [lst[i].writID for i in range(1, len(lst) + 1)]
lst = P.GetBuyList("price")
check("buy list by price, unknown item last", ids(lst) == [200, 100, 300], ids(lst))
check("buy list total cost", lst[1].cost == 12000 and lst[2].cost == 20000, (lst[1].cost, lst[2].cost))
lua.execute("prices[200] = 12000")  # writ 200 now 22000 total, still best rep/g (90.9 vs 37.5)
lst = P.GetBuyList("price")
check("buy list re-sorts on new prices", ids(lst) == [100, 200, 300], ids(lst))
lst = P.GetBuyList("rep", None, True)
check("buy list by rep per gold, best first", ids(lst) == [200, 100, 300], ids(lst))
lst = P.GetBuyList("rep")
check("buy list by rep per gold, lowest first, unknown still last", ids(lst) == [100, 200, 300], ids(lst))
lst = P.GetBuyList("price", None, True)
check("buy list by price, highest first, unknown still last", ids(lst) == [200, 100, 300], ids(lst))
names = lua.eval("{ [100] = 'Bravo', [200] = 'Alpha', [300] = 'Charlie' }")
by_name = lua.eval("function(names) return function(e) return names[e.writID] end end")(names)
lst = P.GetBuyList("name", None, False, by_name)
check("buy list by name A-Z", ids(lst) == [200, 100, 300], ids(lst))
lst = P.GetBuyList("name", None, True, by_name)
check("buy list by name Z-A", ids(lst) == [300, 100, 200], ids(lst))
same = lua.eval("function(e) return 1 end")
lst = P.GetBuyList("have", None, True, same)
check("equal values fall back to cheapest first", ids(lst) == [100, 200, 300], ids(lst))
lst = P.GetBuyList("price", lua.eval("function(id) return id ~= 100 end"))
check("buy list filter", ids(lst) == [200, 300], ids(lst))
lua.execute("prices[100] = nil; prices[200] = nil; prices[300] = nil")
check("buy list empty without writ prices", len(P.GetBuyList("price")) == 0)

# Auctionator erroring (e.g. database not ready) must not break the tooltip.
lua.execute("AuctionatorStub.API.v1.GetAuctionPriceByItemID = function() error('boom') end")
check("API error: no estimate", P.GetWritEstimate(100) is None)

# --- Price sources: TSM, choice in Settings, Auctionator's last full scan ------------
lua.execute("""
prices = { [1] = 14239 }
AuctionatorStub.API.v1.GetAuctionPriceByItemID = function(caller, id) return prices[id] end
tsmCalls = {}
TSM_API = {
    GetCustomPriceValue = function(str, item) table.insert(tsmCalls, { str, item }); return tsmPrices[item] end,
    IsCustomPriceValid = function(str) if str == "bogus" then return false, "Unknown source" end return true end,
}
tsmPrices = { ["i:1"] = 20000 }
ns.CH = { db = { profile = { priceSource = "AUTO", tsmPrice = "" } } }
""")
check("auto prefers Auctionator", P.ActiveSource() == "AUCTIONATOR" and P.GetItemPrice(1)[0] == 14239)
lua.execute("Auctionator = nil")
check("auto falls back to TSM", P.ActiveSource() == "TSM" and P.SourceName() == "TradeSkillMaster")
price, age = P.GetItemPrice(1)
check("TSM price with the default string", price == 20000 and age is None
      and g.tsmCalls[1][1] == P.DEFAULT_TSM_PRICE and g.tsmCalls[1][2] == "i:1", (price, age))
lua.execute('ns.CH.db.profile.tsmPrice = "DBMarket"; tsmCalls = {}')
P.GetItemPrice(1)
check("TSM custom price string used", g.tsmCalls[1][1] == "DBMarket")
bad = P.CheckTSMPrice("bogus")
check("TSM price check", P.CheckTSMPrice("DBMarket")[0] is True and bad[0] is False and bad[1] == "Unknown source", bad)
lua.execute("Auctionator = AuctionatorStub; ns.CH.db.profile.priceSource = 'TSM'")
check("chosen source wins over auto order", P.ActiveSource() == "TSM")
lua.execute("TSM_API = nil")
check("chosen source not installed: no prices", P.ActiveSource() is None and P.GetItemPrice(1) is None)
lua.execute("ns.CH.db.profile.priceSource = 'AUTO'")
lua.execute("TSM_API = { GetCustomPriceValue = function() error('not ready') end }; Auctionator = nil")
check("TSM erroring: no price", P.GetItemPrice(1) is None)

lua.execute("Auctionator = AuctionatorStub; AUCTIONATOR_SAVEDVARS = { TimeOfLastReplicateScan = 1700000000 }")
check("last full scan read from Auctionator", P.LastFullScan() == 1700000000)
lua.execute("AUCTIONATOR_SAVEDVARS = { TimeOfLastBrowseScan = 1700000500 }")
check("Auctionator's default (browse) scan counts", P.LastFullScan() == 1700000500)
lua.execute("AUCTIONATOR_SAVEDVARS = { TimeOfLastBrowseScan = 1700000500, TimeOfLastReplicateScan = 1700000900 }")
check("latest of several scan kinds", P.LastFullScan() == 1700000900)
lua.execute("Auctionator = nil")
check("no last scan when TSM is the source", P.LastFullScan() is None)

# SnapPrice: read from its saved data (no API), for your realm and faction.
lua.execute("""TSM_API = nil; Auctionator = nil
function GetRealmName() return "Doomhowl" end
function UnitFactionGroup() return "Alliance" end
now = 1700000000 + 2 * 86400
function time() return now end
SnapPriceDB = { realms = {
    ["Doomhowl - Alliance"] = { prices = { [1] = 9000 }, lastScan = 1700000000 },
    ["Doomhowl - Horde"] = { prices = { [1] = 1 }, lastScan = 1700000000 },
} }""")
check("auto falls back to SnapPrice", P.ActiveSource() == "SNAPPRICE" and P.SourceName() == "SnapPrice")
price, age = P.GetItemPrice(1)
check("SnapPrice: your realm and faction's price, aged by its last scan", price == 9000 and abs(age - 2) < 1e-9,
      (price, age))
check("SnapPrice: item not on the AH", P.GetItemPrice(2) is None)
check("SnapPrice: last full scan", P.LastFullScan() == 1700000000)
lua.execute("SnapPriceDB.realms['Doomhowl - Alliance'].lastScan = 0")
check("SnapPrice: never scanned", P.LastFullScan() is None and P.GetItemPrice(1)[1] is None)
lua.execute("Auctionator = AuctionatorStub")
check("Auctionator still first in auto", P.ActiveSource() == "AUCTIONATOR")
lua.execute("ns.CH.db.profile.priceSource = 'SNAPPRICE'")
check("SnapPrice chosen", P.ActiveSource() == "SNAPPRICE" and P.GetItemPrice(1)[0] == 9000)
lua.execute("SnapPriceDB = nil")
check("SnapPrice chosen but not installed: no prices", P.ActiveSource() is None)
lua.execute("C_AddOns = { IsAddOnLoaded = function(n) return n == 'SnapPrice' end }")
check("SnapPrice loaded before its data: installed, no prices yet",
      P.ActiveSource() == "SNAPPRICE" and P.GetItemPrice(1) is None)
lua.execute("C_AddOns = nil; ns.CH.db.profile.priceSource = 'AUTO'; Auctionator = nil")

# auxForever: its AuxForeverAPI, ahead of SnapPrice in auto.
lua.execute("""SnapPriceDB = { realms = { ["Doomhowl - Alliance"] = { prices = { [1] = 9000 }, lastScan = 1700000000 } } }
auxReady = false
AuxForeverAPI = { version = 1,
    IsReady = function() return auxReady end,
    GetLatestPrice = function(id) if id == 1 then return 7700, 3 elseif id == 2 then error("boom") end end }""")
check("auto picks auxForever before SnapPrice", P.ActiveSource() == "AUX" and P.SourceName() == "auxForever")
check("auxForever: no price before its history loads", P.GetItemPrice(1) is None)
lua.execute("auxReady = true")
price, age = P.GetItemPrice(1)
check("auxForever: its Value and age in days", price == 7700 and age == 3, (price, age))
check("auxForever: erroring or unknown item gives no price", P.GetItemPrice(2) is None and P.GetItemPrice(3) is None)
check("auxForever: no full-scan time", P.LastFullScan() is None)
lua.execute("Auctionator = AuctionatorStub")
check("Auctionator still before auxForever", P.ActiveSource() == "AUCTIONATOR")
lua.execute("ns.CH.db.profile.priceSource = 'AUX'")
check("auxForever chosen", P.ActiveSource() == "AUX" and P.GetItemPrice(1)[0] == 7700)
lua.execute("AuxForeverAPI = nil")
check("auxForever chosen but not installed: no prices", P.ActiveSource() is None)
lua.execute("ns.CH.db.profile.priceSource = 'AUTO'; Auctionator = nil; SnapPriceDB = nil")

# Naowh Forever: its NaowhForever.AuctionPrice, after SnapPrice in auto.
lua.execute("""GetServerTime = function() return 1700086400 end
NaowhForever = {
    AuctionPrice = function(id)
        if id == 1 then return 6600, 1700000000 elseif id == 2 then return 3000, "TSM" elseif id == 3 then error("boom") end
    end,
    AuctionScanTime = function() return 1700000000 end }""")
check("auto picks Naowh Forever", P.ActiveSource() == "NAOWH" and P.SourceName() == "Naowh Forever")
price, age = P.GetItemPrice(1)
check("Naowh Forever: lowest buyout, aged by when it was seen", price == 6600 and abs(age - 1) < 1e-9, (price, age))
price, age = P.GetItemPrice(2)
check("Naowh Forever: TSM/Auctionator fallback has no age", price == 3000 and age is None, (price, age))
check("Naowh Forever: erroring item gives no price", P.GetItemPrice(3) is None)
check("Naowh Forever: last scan", P.LastFullScan() == 1700000000)
lua.execute("NaowhForever.AuctionScanTime = nil")
check("Naowh Forever: no scan time without its function", P.LastFullScan() is None)
e = P.GetWritEstimate(100, True)
check("Naowh Forever: writ + item cost", e is not None and e.writMissing and e.cost == 6600, e and e.cost)
lua.execute("SnapPriceDB = { realms = { ['Doomhowl - Alliance'] = { prices = { [1] = 9000 }, lastScan = 1700000000 } } }")
check("SnapPrice still before Naowh Forever", P.ActiveSource() == "SNAPPRICE")
lua.execute("SnapPriceDB = nil; ns.CH.db.profile.priceSource = 'NAOWH'; NaowhForever = { }")
check("Naowh Forever chosen, Auction Prices module off: no prices", P.ActiveSource() is None)
lua.execute("ns.CH.db.profile.priceSource = 'AUTO'; NaowhForever = nil; GetServerTime = nil")

# Mastercraft: its saved data (no API), MastercraftDB.prices, after Naowh Forever in auto.
lua.execute("""GetServerTime = function() return 1700086400 end
MastercraftDB = { prices = {
    ["Doomhowl-Alliance"] = { lastScan = 1700000000, items = {
        [1] = { p = 5500, t = 1700000000, n = 7, tiers = { { 5500, 3 }, { 6000, 4 } } },
        [2] = { p = 1200, t = 1699913600 },
        [3] = { p = 4000, t = 1700000000, gone = true },
        [4] = { p = 0,    t = 1700000000 },
    } },
    ["Doomhowl-Horde"] = { lastScan = 1700086400, items = { [1] = { p = 1, t = 1700086400 } } },
} }""")
check("auto picks Mastercraft", P.ActiveSource() == "MASTERCRAFT" and P.SourceName() == "Mastercraft")
price, age = P.GetItemPrice(1)
check("Mastercraft: lowest buyout per item, aged by when it was seen", price == 5500 and abs(age - 1) < 1e-9,
      (price, age))
price, age = P.GetItemPrice(2)
check("Mastercraft: each price carries its own time", abs(age - 2) < 1e-9, age)
check("Mastercraft: item gone from the AH gives no price", P.GetItemPrice(3) is None)
check("Mastercraft: a price of 0 gives no price", P.GetItemPrice(4) is None)
check("Mastercraft: item it hasn't looked up gives no price", P.GetItemPrice(5) is None)
check("Mastercraft: last scan", P.LastFullScan() == 1700000000)
e = P.GetWritEstimate(100, True)
check("Mastercraft: writ + item cost", e is not None and e.writMissing and e.cost == 5500, e and e.cost)

# The realm key is Mastercraft's own shortening of the realm name, not GetRealmName().
lua.execute("""MastercraftDB.prices = {
    ["eu-pvp-Alliance"] = { lastScan = 1700000000, items = { [1] = { p = 777, t = 1700000000 } } } }
GetRealmName = function() return "EU Realm 1 PvP" end""")
check("Mastercraft: this faction's only book is used whatever its key", P.GetItemPrice(1)[0] == 777,
      P.GetItemPrice(1))
lua.execute("""MastercraftDB.prices["us-pve-Alliance"] =
    { lastScan = 1700086400, items = { [1] = { p = 31337, t = 1700086400 } } }""")
check("Mastercraft: another realm's newer book is not used for this realm", P.GetItemPrice(1)[0] == 777,
      P.GetItemPrice(1))
lua.execute('GetRealmName = function() return "US Realm 2 PvE" end')
check("Mastercraft: the book of the realm you are on is used", P.GetItemPrice(1)[0] == 31337, P.GetItemPrice(1))
lua.execute('GetRealmName = function() return "EU Realm 9 RP" end')
check("Mastercraft: no book for this realm gives no price", P.GetItemPrice(1) is None)
lua.execute('GetRealmName = function() return "Doomhowl" end')

# Installed but nothing scanned yet, and malformed saved data, must not error.
for broken in ("MastercraftDB = {}", "MastercraftDB = { prices = {} }",
               'MastercraftDB = { prices = { ["Doomhowl-Alliance"] = { items = {} } } }',
               'MastercraftDB = { prices = { ["Doomhowl-Alliance"] = { items = { [1] = "nope" } } } }',
               'MastercraftDB = "garbage"'):
    lua.execute(broken)
    check("Mastercraft: " + broken[:44], P.GetItemPrice(1) is None and P.LastFullScan() is None)

lua.execute("""MastercraftDB = { prices = { ["Doomhowl-Alliance"] =
    { lastScan = 1700000000, items = { [1] = { p = 5500, t = 1700000000 } } } } }
NaowhForever = { AuctionPrice = function() return 6600, 1700000000 end }""")
check("Naowh Forever still before Mastercraft", P.ActiveSource() == "NAOWH")
lua.execute("NaowhForever = nil; ns.CH.db.profile.priceSource = 'MASTERCRAFT'")
check("Mastercraft chosen", P.ActiveSource() == "MASTERCRAFT" and P.GetItemPrice(1)[0] == 5500)
lua.execute("MastercraftDB = nil")
check("Mastercraft chosen but not installed: no prices", P.ActiveSource() is None)
lua.execute("ns.CH.db.profile.priceSource = 'AUTO'; GetServerTime = nil")

# CraftProfit: its global API, after Mastercraft in auto. A writ item this character can craft is priced at
# its crafting cost when that's cheaper than buying it.
lua.execute("""cpAges = { [1] = 86400, [2] = 2 * 86400, [10] = 3 * 86400, [11] = 86400 }
CraftProfit = {
    buy = { [1] = 5000, [2] = 1200, [100] = 900 },
    recipes = { [1] = 501, [2] = 502, [3] = 503, [4] = 504 },
    ecos = {
        [501] = { cost = 6000, costComplete = true, quantity = 2, reagents = { { itemID = 10 }, { itemID = 11 } } },
        [502] = { cost = 5000, costComplete = true, quantity = 1, reagents = { { itemID = 10 } } },
        [503] = { cost = 700, costComplete = false, quantity = 1, reagents = {} },
        [504] = { cost = 300, costComplete = true, quantity = 1.5, reagents = { { itemID = 11 } } },
    },
    Sources = { Resolve = function() return { key = 'craftprofit' } end },
    Scanner = { GetLastScan = function() return 1700000000 end },
}
function CraftProfit:GetReagentCost(itemID) return self.buy[itemID], 'ah' end
function CraftProfit:GetPriceAge(itemID) return cpAges[itemID] end
CraftProfit.Calc = {
    GetCraftRecipe = function(_, itemID) return CraftProfit.recipes[itemID] end,
    Get = function(_, recipeID) return CraftProfit.ecos[recipeID] end,
}""")
check("auto picks CraftProfit", P.ActiveSource() == "CRAFTPROFIT" and P.SourceName() == "CraftProfit")
price, age = P.GetItemPrice(1)
check("CraftProfit: crafting cheaper than buying, per item made, aged by its oldest reagent",
      price == 3000 and abs(age - 3) < 1e-9, (price, age))
price, age = P.GetItemPrice(2)
check("CraftProfit: buying cheaper than crafting, aged like its AH price", price == 1200 and abs(age - 2) < 1e-9,
      (price, age))
check("CraftProfit: a recipe with an unpriced reagent doesn't count", P.GetItemPrice(3) is None)
price, age = P.GetItemPrice(4)
check("CraftProfit: craftable but not on the AH, extra items per craft counted", price == 200, price)
check("CraftProfit: neither on the AH nor craftable gives no price", P.GetItemPrice(5) is None)
check("CraftProfit: last scan of its own scanner", P.LastFullScan() == 1700000000)
e = P.GetWritEstimate(100, True)
check("CraftProfit: writ at its AH price + item at its crafting cost", e.writIncluded and e.cost == 900 + 3000,
      e and e.cost)

# Vendor prices never go stale: no age for a vendor item, and a vendor reagent doesn't age a craft.
lua.execute("""CraftProfit.buy[6] = 800
CraftProfit.kinds = { [6] = 'vendor', [12] = 'vendor' }
cpAges[6] = 30 * 86400
cpAges[12] = 30 * 86400
CraftProfit.recipes[7] = 507
CraftProfit.ecos[507] = { cost = 400, costComplete = true, quantity = 1,
    reagents = { { itemID = 11, kind = 'ah' }, { itemID = 12, kind = 'vendor' } } }
function CraftProfit:GetReagentCost(itemID) return self.buy[itemID], self.kinds[itemID] or 'ah' end""")
price, age = P.GetItemPrice(6)
check("CraftProfit: vendor price has no age", price == 800 and age is None, (price, age))
price, age = P.GetItemPrice(7)
check("CraftProfit: vendor reagent doesn't age a craft", price == 400 and abs(age - 1) < 1e-9, (price, age))

# CraftProfit's own ReagentCostCrafted decides when it has it; the age still comes from the recipe's reagents.
lua.execute("""CraftProfit.Calc.ReagentCostCrafted = function(_, itemID)
    if itemID == 1 then return 2500, 'craft', 501 end
    if itemID == 2 then return 1200, 'ah' end
    if itemID == 6 then return 800, 'vendor' end
end""")
price, age = P.GetItemPrice(1)
check("CraftProfit: ReagentCostCrafted's craft price, aged by the oldest reagent", price == 2500 and abs(age - 3) < 1e-9,
      (price, age))
price, age = P.GetItemPrice(2)
check("CraftProfit: ReagentCostCrafted's buy price, aged like its AH price", price == 1200 and abs(age - 2) < 1e-9,
      (price, age))
check("CraftProfit: ReagentCostCrafted's vendor price, no age", P.GetItemPrice(6)[1] is None)
check("CraftProfit: ReagentCostCrafted without a price gives none", P.GetItemPrice(5) is None)
lua.execute("CraftProfit.Calc.ReagentCostCrafted = function() error('x') end")
check("CraftProfit: ReagentCostCrafted failing falls back", P.GetItemPrice(1)[0] == 3000, P.GetItemPrice(1))
lua.execute("CraftProfit.Calc.ReagentCostCrafted = nil")

lua.execute("""CraftProfit.Sources.Resolve = function() return { key = 'auctionator' } end
Auctionator = { SavedState = { TimeOfLastBrowseScan = 1600000000 } }""")
check("CraftProfit on Auctionator: Auctionator's last scan", P.LastFullScan() == 1600000000)
lua.execute("CraftProfit.Sources.Resolve = function() return { key = 'tsm' } end")
check("CraftProfit on TSM: no last scan", P.LastFullScan() is None)
lua.execute("Auctionator = nil")

# Parts of CraftProfit missing or failing must not error.
for broken in ("CraftProfit.Calc = nil", "CraftProfit.Calc = { GetCraftRecipe = function() error('x') end, Get = function() end }",
               "CraftProfit.GetPriceAge = nil", "CraftProfit.Sources = nil",
               "CraftProfit.GetReagentCost = function() error('x') end"):
    lua.execute(broken)
    check("CraftProfit: " + broken[:44], P.GetItemPrice(5) is None and P.LastFullScan() is None)
lua.execute("CraftProfit = { GetReagentCost = function() return 4321 end }")
check("CraftProfit: AH price only, no age", P.GetItemPrice(1)[0] == 4321 and P.GetItemPrice(1)[1] is None,
      P.GetItemPrice(1))

lua.execute("""MastercraftDB = { prices = { ["Doomhowl-Alliance"] =
    { lastScan = 1700000000, items = { [1] = { p = 5500, t = 1700000000 } } } } }""")
check("Mastercraft still before CraftProfit", P.ActiveSource() == "MASTERCRAFT")
lua.execute("MastercraftDB = nil; ns.CH.db.profile.priceSource = 'CRAFTPROFIT'")
check("CraftProfit chosen", P.ActiveSource() == "CRAFTPROFIT" and P.GetItemPrice(1)[0] == 4321)
lua.execute("CraftProfit = nil")
check("CraftProfit chosen but not installed: no prices", P.ActiveSource() is None)
lua.execute("ns.CH.db.profile.priceSource = 'AUTO'")


# Coin pouch cashback
lua.execute("""Auctionator = AuctionatorStub; TSM_API = nil
prices = { [1] = 14239, [2] = 2500, [100] = 1000, [200] = 1000 }
ns.CH = { db = { profile = { priceSource = "AUTO" }, global = {} } }""")
check("pouch not in rep per gold by default", not P.CashbackOn() and P.Cashback(100) == 0)
lua.execute("ns.CH.db.profile.pouchInRepPerGold = true")
check("pouch in rep per gold when turned on", P.CashbackOn())
st = P.PouchStats("JOURNEYMAN")
check("pouch stats before any opened: Wowhead average", st.average == 3490 and st.opened == 0 and st.min is None
      and st.itemID == 284584, (st.average, st.opened))
e = P.GetWritEstimate(100)
check("estimate: cashback and net", e.cost == 14239 and e.cashback == 3490 and e.net == 14239 - 3490,
      (e.cost, e.cashback, e.net))
check("estimate: rep per gold from net", abs(e.repPerGold - 75 / 1.0749) < 1e-9, e.repPerGold)
e = P.GetWritEstimate(200)
check("pouch worth more than the items: profit", e.net == 10000 - 15179 and e.repPerGold == float("inf")
      and g.ns.FormatRepPerGold(e.repPerGold) == "profit", (e.net, e.repPerGold))
check("format rep per gold", g.ns.FormatRepPerGold(12.345) == "12.3")
b = P.GetWritBuyEstimate(100)
check("buy estimate: net after pouch", b.cost == 15239 and b.cashback == 3490 and b.net == 11749
      and abs(b.repPerGold - 75 / 1.1749) < 1e-9, (b.cost, b.net, b.repPerGold))
lst = P.GetBuyList("rep", None, True)
check("buy list by rep per gold puts profit first", lst[1].writID == 200 and lst[2].writID == 100,
      [x.writID for x in lst.values()])

for _ in range(10):
    check_ok = P.RecordPouch(284584, 5490)
check("record pouch", check_ok)
st = P.PouchStats("JOURNEYMAN")
check("opened pouches pull the average", st.average == 4490 and st.opened == 10 and st.min == 5490 and st.max == 5490,
      (st.average, st.opened))
check("cashback follows the average", P.Cashback(100) == 4490, P.Cashback(100))
P.RecordPouch(284584, 2000)
st = P.PouchStats("JOURNEYMAN")
check("min and max", st.min == 2000 and st.max == 5490 and st.opened == 11, (st.min, st.max))
check("not a pouch: not recorded", not P.RecordPouch(12345, 100))
check("no gold: not recorded", not P.RecordPouch(284585, 0))
check("outlier: not recorded", not P.RecordPouch(284585, 7507 * 21) and P.PouchStats("EXPERT").opened == 0)
check("pouch log is account-wide", g.ns.CH.db["global"].pouches[284584].n == 11)

lua.execute("ns.CH.db.profile.pouchInRepPerGold = false")
e = P.GetWritEstimate(100)
check("cashback off: net is the cost", not P.CashbackOn() and e.cashback == 0 and e.net == e.cost
      and abs(e.repPerGold - 75 / 1.4239) < 1e-9, (e.cashback, e.net))
check("cashback off: pouch stats still known", P.PouchStats("JOURNEYMAN").opened == 11)
check("cashback off: pouch gold still known", P.Cashback(100) == 0 and P.PouchGold(100) > 0)
t = P.PouchTotals()
check("pouch totals across levels", t.opened == 11 and t.total == 10 * 5490 + 2000, (t.opened, t.total))

print(f"\n{'FAILED' if failures else 'All passed'} ({failures} failure(s))")
sys.exit(1 if failures else 0)
