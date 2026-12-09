-- Writs worth buying for a planned route: writs for sale on the Auction House whose turn-in
-- is an NPC the route already visits, or close enough to the way that the detour is small.
--
-- The detour of a turn-in spot is the extra travel time of its cheapest place in the route:
-- between two stops (or you and the first stop), or after the last one, on the same travel
-- graph the route was planned on (flights, boats, the Hearthstone).
local _, ns = ...
local CH = ns.CH
local STATUS = ns.STATUS

local Extras = {}
ns.RouteExtras = Extras

Extras.DETOUR_LIMIT = 300 -- seconds: more than this isn't "on the way"

-- Cost of a writ bought now: the Buy Writs estimate, without the items when you already have
-- them in your bags. Same fields as Prices.GetWritBuyEstimate, plus haveItems.
local function Estimate(writID, s)
    local e = ns.Prices.GetWritBuyEstimate(writID)
    if not e then return nil end
    local w = ns.Writs[writID]
    if (s.have or 0) >= (w.count or 1) then
        e.haveItems = true
        e.itemCost = 0
        e.cost = e.writPrice
        e.cashback = ns.Prices.Cashback(writID)
        e.net = e.cost - e.cashback
        e.repPerGold = ns.Prices.RepPerGold(e.rep, e.net)
    end
    return e
end

-- Whether a writ can go on the shopping list: not done yet, not one you have already
-- (quest log, bags or bank), one you're the level for, its turn-in known and open to your faction.
local function Candidate(s, faction)
    if s.status ~= STATUS.AVAILABLE or (s.writsTotal or 0) > 0 or s.levelNeeded then return false end
    local t = s.turnIn
    if not (t and t.map and t.x and t.y) then return false end
    return not (t.faction and faction and not t.faction:find(faction, 1, true))
end

-- The cheapest detour (seconds) to visit `node` somewhere along the route, or nil when there's
-- no realistic one. from[p] is a search from route point p, into[stop] one run backwards to that
-- stop. Where the way relies on "travel to ..." fallbacks (no known link, a 15-minute guess
-- each), a detour only counts when it needs no more of them than the leg it replaces: then the
-- guesses cancel out, otherwise the detour would rest on a link nobody knows.
local function Detour(route, node, from, into)
    local T = node.gi
    local best = math.huge
    -- legs: { search, forward } pairs; base = seconds and guesses of the leg replaced.
    local function Try(extra, legs, baseSeconds, baseGuesses)
        local sum, guesses = extra - baseSeconds, 0
        for _, leg in ipairs(legs) do
            local search, i = leg[1], leg[2]
            sum = sum + search.seconds[i]
            guesses = guesses + (search.guessed[i] or 0)
        end
        if guesses <= baseGuesses then best = math.min(best, sum) end
    end
    local prev = route.start
    for i, stop in ipairs(route.stops) do
        local back = { into[stop], T }
        if i == route.hearthAt and route.inn and prev then
            -- Before hearthing (the Hearthstone then goes on from there), or after it.
            local hearth = stop.steps[1] and stop.steps[1].seconds or 0
            Try(0, { { from[prev], T } }, 0, 0)
            Try(hearth, { { from[route.inn], T }, back }, stop.seconds,
                from[route.inn].guessed[stop.gi] or 0)
        elseif prev then
            Try(0, { { from[prev], T }, back }, stop.seconds, from[prev].guessed[stop.gi] or 0)
        else
            Try(0, { back }, 0, 0) -- no start: go there first
        end
        prev = stop
    end
    if prev then Try(0, { { from[prev], T } }, 0, 0) end -- after the last stop
    if best == math.huge then return nil end
    return math.max(0, best)
end

-- Writs for sale along `route` (from Route:Build), best first:
-- { { writID, e = estimate, name, zoneName, map, x, y, detour = seconds, stop = route stop or nil } }
-- stop is set when the turn-in is one of the route's stops (detour 0).
function Extras.Find(route, faction)
    local out = {}
    if not (route and route.graph and #route.stops > 0) then return out end
    if not (ns.Prices.IsAvailable and ns.Prices.IsAvailable()) then return out end

    local stopByKey = {}
    for _, stop in ipairs(route.stops) do stopByKey[stop.key] = stop end

    -- Candidates, grouped by turn-in spot like the route's stops.
    local spots, order = {}, {}
    for writID in pairs(ns.Writs) do
        local s = CH.Tracker:GetState(writID)
        if s and Candidate(s, faction) then
            local e = Estimate(writID, s)
            if e then
                local t = s.turnIn
                local key = ns.StopKey(t.map, t.x, t.y)
                local spot = spots[key]
                if not spot then
                    spot = { key = key, name = t.name, zoneName = s.zoneName, map = t.map, x = t.x, y = t.y,
                             writs = {}, stop = stopByKey[key] }
                    spots[key] = spot
                    table.insert(order, spot)
                end
                table.insert(spot.writs, { writID = writID, e = e })
            end
        end
    end
    table.sort(order, function(a, b) return a.key < b.key end)

    -- Travel times to the spots that aren't stops: add them to the graph for now.
    local graph = route.graph
    local base = #graph.nodes
    local away = {}
    for _, spot in ipairs(order) do
        if spot.stop then
            spot.detour = 0
        else
            spot.node = ns.Travel.AddNode(graph, { kind = "extra", map = spot.map, x = spot.x, y = spot.y })
            if spot.node then table.insert(away, spot) end
        end
    end
    if #away > 0 then
        -- From each point of the route to every spot, and from every spot to each stop (run
        -- backwards): a search per stop, however many writs there are.
        local from, into = {}, {}
        if route.start then from[route.start] = ns.Travel.Search(graph, route.start) end
        if route.inn then from[route.inn] = ns.Travel.Search(graph, route.inn) end
        for _, stop in ipairs(route.stops) do
            from[stop] = ns.Travel.Search(graph, stop)
            into[stop] = ns.Travel.Search(graph, stop, true)
        end
        for _, spot in ipairs(away) do spot.detour = Detour(route, spot.node, from, into) end
    end
    for i = #graph.nodes, base + 1, -1 do graph.nodes[i] = nil end

    for _, spot in ipairs(order) do
        if spot.detour and spot.detour <= Extras.DETOUR_LIMIT then
            for _, c in ipairs(spot.writs) do
                table.insert(out, { writID = c.writID, e = c.e, name = spot.name, zoneName = spot.zoneName,
                                    map = spot.map, x = spot.x, y = spot.y, detour = spot.detour, stop = spot.stop })
            end
        end
    end
    -- Least detour first (to the half minute), then the most reputation per gold.
    table.sort(out, function(a, b)
        local da, db = math.floor(a.detour / 30), math.floor(b.detour / 30)
        if da ~= db then return da < db end
        local ra, rb = a.e.repPerGold or -1, b.e.repPerGold or -1
        if ra ~= rb then return ra > rb end
        return a.writID < b.writID
    end)
    return out
end
