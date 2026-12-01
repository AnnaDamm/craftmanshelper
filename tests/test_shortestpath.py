"""Tests for ShortestPath.lua (routes guided by Shortest Path Forever), in Lua 5.1.

    pip install lupa
    python tests/test_shortestpath.py
"""
import sys
from pathlib import Path

from lupa.lua51 import LuaRuntime

ADDON = Path(__file__).resolve().parent.parent / "CraftmansHelper"

lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute(r"""
ns = { MSG_ROUTE = "ROUTE" }
ns.Writs = {
    [10] = { quest = 100, item = 1, count = 1, name = "Mine", turnIn = 5000 },
    [11] = { quest = 110, item = 2, count = 4, name = "Bolt", turnIn = 5000 },
    [12] = { quest = 120, item = 3, count = 1, name = "Flask", turnIn = "OLD_TOMBSTONE" },
}
messages, events = {}, {}
local Module = {}
function Module:RegisterEvent(e) events[e] = true end
function Module:UnregisterEvent(e) events[e] = nil end
function Module:SendMessage(m) table.insert(messages, m) end
CH = { db = { profile = {} } }
function CH:NewModule(name) return setmetatable({}, { __index = Module }) end
ns.CH = CH
C_Item = { GetItemNameByID = function(id) return nil end }
combat = false
function InCombatLockdown() return combat end
printed = {}
function CH:Print(s) table.insert(printed, s) end

-- A stand-in for Shortest Path Forever's API.
sent, running, loading, accept = {}, false, false, true
ShortestPathForever = { API = {
    NavigateRoute = function(owner, stops, options)
        table.insert(sent, { owner = owner, stops = stops, options = options })
        running = accept
        return accept
    end,
    CurrentStop = function(owner)
        if loading then return nil, "loading" end
        if running then return 1 end
        return nil, "none"
    end,
    Cancel = function(owner) cancelled = owner; running = false; return true end,
} }
function _load(src, name) local f = assert(loadstring(src, name)); f('CraftmansHelper', ns) end
route = { stops = {
    { map = 1440, x = 50, y = 25, writs = { 10, 11 }, name = "A" },
    { map = 1441, x = 10, y = 90, writs = { 12 }, name = "B" },
    { map = 1437, x = 30, y = 30, writs = { 10 }, name = "C" },
} }
function titleOf(stop) return "Stop " .. stop.name end
function last() return sent[#sent] end
""")
g = lua.globals()
g._load((ADDON / "ShortestPath.lua").read_text(encoding="utf-8"), "ShortestPath.lua")
S = g.CH.ShortestPath

failures = 0


def check(name, cond, detail=""):
    global failures
    print(("ok   " if cond else "FAIL ") + name + ("" if cond else f"  {detail}"))
    failures += 0 if cond else 1


def titles(call):
    return [call.stops[i].title for i in range(1, len(call.stops) + 1)]


check("available and in use by default", S.Available(S) and S.InUse(S))
lua.execute("CH.db.profile.useShortestPath = false")
check("turned off in Settings", not S.InUse(S))
lua.execute("CH.db.profile.useShortestPath = nil")

# One stop as Shortest Path takes it.
st = S._Stop(g.route.stops[1], "Title A")
check("stop: map fractions", st.map == 1440 and abs(st.x - 0.5) < 1e-9 and abs(st.y - 0.25) < 1e-9)
check("stop: a turn-in that holds until sent again", st.kind == "turnin" and st.hold is True and st.title == "Title A")
check("stop: the turn-in NPC", st.npc == 5000)
check("stop: the writ quests handed in", list(st.handins.values()) == [100, 110], list(st.handins.values()))
check("stop: what to deliver", st.tooltip == "Bolt x4\nMine", st.tooltip)
st = S._Stop(g.route.stops[2], "Title B")
check("stop: no NPC for an object turn-in", st.npc is None)

# Guiding: from the current stop on, skipping delivered stops, wrapping round.
ok = S.Guide(S, g.route, 1, g.titleOf)
check("guide: accepted", ok and S.Guiding(S))
check("guide: owner and stops in order", g.last().owner == "Craftman's Helper"
      and titles(g.last()) == ["Stop A", "Stop B", "Stop C"], titles(g.last()))
lua.execute("route.stops[1].done = true")
S.Guide(S, g.route, 2, g.titleOf)
check("guide: delivered stops left out", titles(g.last()) == ["Stop B", "Stop C"], titles(g.last()))
lua.execute("route.stops[1].done = nil")
S.Guide(S, g.route, 3, g.titleOf)
check("guide: from a stop picked by hand, the rest after it", titles(g.last()) == ["Stop C", "Stop A", "Stop B"],
      titles(g.last()))

# In combat Shortest Path refuses: sent when the fight ends.
lua.execute("combat = true; CH.Route = { route = route }")
n = len(g.sent)
check("combat: waits", S.Guide(S, g.route, 1, g.titleOf) and len(g.sent) == n and g.events["PLAYER_REGEN_ENABLED"])
lua.execute("combat = false")
S.PLAYER_REGEN_ENABLED(S)
check("combat: sent after the fight", len(g.sent) == n + 1 and g.messages[len(g.messages)] == "ROUTE")

# The player stops the journey in Shortest Path.
check("still running: nothing to do", S.Check(S) is False and S.Guiding(S))
lua.execute("loading = true; running = false")
check("still loading: not taken as stopped", S.Check(S) is False and S.Guiding(S))
lua.execute("loading = false")
check("stopped: noticed once", S.Check(S) is True and S.Stopped(S) and not S.Guiding(S))
check("stopped: not noticed again", S.Check(S) is False)
S.Guide(S, g.route, 1, g.titleOf)
check("guide again: no longer stopped", S.Guiding(S) and not S.Stopped(S))

# Clearing the route ends our journey.
S.Release(S)
check("release: cancels our journey", g.cancelled == "Craftman's Helper" and not S.Guiding(S))

# Refused: the addon's own waypoints take over.
lua.execute("accept = false")
check("refused: not guiding", S.Guide(S, g.route, 1, g.titleOf) is False and not S.Guiding(S))
lua.execute("ShortestPathForever = nil")
check("not installed", not S.Available(S) and not S.InUse(S))

print()
print("All passed" if failures == 0 else f"{failures} test(s) failed")
sys.exit(1 if failures else 0)
