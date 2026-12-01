-- Shortest Path Forever (GPL-3.0, by cjber): when it's installed, it guides the route instead of
-- the addon's own waypoints, arrow and route tracker. Craftman's Helper still decides which turn-ins
-- to visit and in what order; Shortest Path plans the way to each one (its own flights, boats,
-- portals and teleports, with live departure times) and shows it in its journey window, on the
-- map and minimap, and with its arrow.
--
-- Its public API (ShortestPathForever.API): NavigateRoute(owner, stops, options) starts a journey
-- through the stops in order, CurrentStop(owner) says whether ours is still running, Cancel(owner)
-- ends it, Ended(owner) says why it ended. Each stop holds (hold = true): Shortest Path keeps it
-- current until the route is sent again, which happens when its writs are delivered, so the
-- journey moves on when you hand them in, not just when you arrive.
local _, ns = ...
local CH = ns.CH

local SPF = CH:NewModule("ShortestPath", "AceEvent-3.0")
CH.ShortestPath = SPF

local OWNER = "Craftman's Helper"

local function API()
    local spf = _G.ShortestPathForever
    local api = type(spf) == "table" and spf.API
    if type(api) == "table" and type(api.NavigateRoute) == "function" then return api end
end

-- Whether Shortest Path Forever is installed (with the calls this needs).
function SPF:Available()
    return API() ~= nil
end

-- Whether routes are guided by Shortest Path (installed, and not turned off in Settings).
function SPF:InUse()
    return self:Available() and CH.db.profile.useShortestPath ~= false
end

-- Whether Shortest Path is guiding the current route right now.
function SPF:Guiding()
    return self.guiding == true
end

-- Whether the player stopped Shortest Path's journey (or another one replaced it): the route stays,
-- and the Route tab offers to guide it again.
function SPF:Stopped()
    return self.stopped == true
end

-- One stop as Shortest Path takes it: map fractions, the NPC (Shortest Path marks its nameplate),
-- the writs handed in there, and what to deliver in the tooltip.
local function Stop(stop, title)
    local npc, handins, lines = nil, {}, {}
    for _, writID in ipairs(stop.writs) do
        local w = ns.Writs[writID]
        if w then
            if not npc and type(w.turnIn) == "number" then npc = w.turnIn end
            table.insert(handins, w.quest)
            local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(w.item)) or w.name
            if w.count > 1 then name = name .. " x" .. w.count end
            table.insert(lines, name)
        end
    end
    table.sort(lines)
    return { map = stop.map, x = stop.x / 100, y = stop.y / 100, title = title, kind = "turnin", npc = npc,
             handins = #handins > 0 and handins or nil, tooltip = table.concat(lines, "\n"), hold = true }
end
SPF._Stop = Stop -- for tests

-- Sends the route's stops still to deliver, from the current one on, to Shortest Path. In combat
-- (Shortest Path refuses then) it's sent when the fight ends.
function SPF:Guide(route, current, titleOf)
    self.stopped = nil
    local api = API()
    if not (api and route) then return false end
    local stops, first = {}, nil
    local n = #route.stops
    for k = 0, n - 1 do
        local i = ((current or 1) - 1 + k) % n + 1
        local stop = route.stops[i]
        if not stop.done then
            table.insert(stops, Stop(stop, titleOf(stop)))
            first = first or i
        end
    end
    if #stops == 0 then
        self:Release()
        return false
    end
    if InCombatLockdown and InCombatLockdown() then
        self.pending = { route = route, current = current, titleOf = titleOf }
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        return true
    end
    self.pending = nil
    local ok, accepted = pcall(api.NavigateRoute, OWNER, stops, { policy = "normal" })
    self.guiding = ok and accepted == true or nil
    if not self.guiding then
        CH:Print("Shortest Path Forever didn't take the route: using the addon's own waypoints.")
    end
    return self.guiding == true
end

function SPF:PLAYER_REGEN_ENABLED()
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    local p = self.pending
    if p and p.route == (CH.Route and CH.Route.route) then
        self:Guide(p.route, p.current, p.titleOf)
        self:SendMessage(ns.MSG_ROUTE) -- the route tracker hides while Shortest Path guides
    end
end

-- Ends our journey in Shortest Path (the route was cleared or finished).
function SPF:Release()
    self.pending = nil
    local api = API()
    if self.guiding and api and api.Cancel then
        local still = api.CurrentStop and api.CurrentStop(OWNER)
        if still then pcall(api.Cancel, OWNER) end
    end
    self.guiding, self.stopped = nil, nil
end

-- Called every second while a route is active: notices when the player stopped our journey in
-- Shortest Path, or another one replaced it. Returns true when that just happened.
function SPF:Check()
    if not self.guiding then return false end
    local api = API()
    if not api then
        self.guiding = nil
        return true
    end
    local current, why = nil, nil
    if api.CurrentStop then current, why = api.CurrentStop(OWNER) end
    if current or why == "loading" then return false end
    self.guiding, self.stopped = nil, true
    return true
end
