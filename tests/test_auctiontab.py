"""Tests for the lists in the Auction House's Craftman's tab (UI/AuctionTab.lua), in Lua 5.1.

    pip install lupa
    python tests/test_auctiontab.py
"""
import sys
from pathlib import Path

from lupa.lua51 import LuaRuntime

ADDON = Path(__file__).resolve().parent.parent / "CraftmansHelper"

lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute(r"""
ns = { STATUS = { DONE = "done", ACTIVE = "active", INBAGS = "inbags" } }
ns.Writs = {
    [1] = { name = "Robe", item = 11, count = 1, tier = "JOURNEYMAN", profs = { "TAILORING" } },
    [2] = { name = "Bolt", item = 12, count = 4, tier = "EXPERT", profs = { "TAILORING" } },
    [3] = { name = "Bomb", item = 13, count = 2, tier = "JOURNEYMAN", profs = { "ENGINEERING" } },
    [4] = { name = "Shared", item = 14, count = 1, tier = "ARTISAN", profs = { "BLACKSMITHING", "ENGINEERING" } },
}
function LibStub() return {} end
local Module = {}
function Module:RegisterEvent() end
CH = { db = { profile = {} } }
function CH:NewModule(name) return setmetatable({}, { __index = Module }) end
ns.CH = CH
function tContains(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
states = {}
CH.Tracker = { GetState = function(_, id) return states[id] or { status = "available" } end }
CH.UI = { Kit = { MatchesKeys = function() return true end } }
keyOf = {}
for id in pairs(ns.Writs) do keyOf[id] = { zone = "Zone", cont = 1, npc = "npc" } end
function _load(src, name) local f = assert(loadstring(src, name)); f('CraftmansHelper', ns) end
function ids(out)
    local t = {}
    for _, e in ipairs(out) do table.insert(t, e.id) end
    table.sort(t)
    local s = {}
    for _, v in ipairs(t) do table.insert(s, tostring(v)) end
    return table.concat(s, ",")
end
""")
g = lua.globals()
g._load((ADDON / "UI" / "AuctionTab.lua").read_text(encoding="utf-8"), "AuctionTab.lua")
Entries = g.CH.AuctionTab._Entries

failures = 0


def check(name, cond, detail=""):
    global failures
    print(("ok   " if cond else "FAIL ") + name + ("" if cond else f"  {detail}"))
    failures += 0 if cond else 1


def entries(list_, **ah):
    settings = {"zone": "ALL", "npc": "ALL", "level": "ALL", "profession": "ALL", "hideDone": False,
                "hideOwned": False}
    settings.update(ah)
    return g.ids(Entries(list_, lua.table_from(settings), g.keyOf))


check("writs: all", entries("writs") == "1,2,3,4", entries("writs"))
check("writs: one profession", entries("writs", profession="TAILORING") == "1,2", entries("writs", profession="TAILORING"))
check("writs: a writ two professions make passes for each",
      entries("writs", profession="ENGINEERING") == "3,4" and entries("writs", profession="BLACKSMITHING") == "4")
check("writs: profession and level together", entries("writs", profession="TAILORING", level="EXPERT") == "2")
check("writs: older settings without a profession", entries("writs", profession=None) == "1,2,3,4")
check("writ items: one profession", entries("items", profession="ENGINEERING") == "13,14",
      entries("items", profession="ENGINEERING"))
lua.execute('states[1] = { status = "done" }')
check("writs: hide done today with a profession", entries("writs", profession="TAILORING", hideDone=True) == "2")

print()
print("All passed" if failures == 0 else f"{failures} test(s) failed")
sys.exit(1 if failures else 0)
