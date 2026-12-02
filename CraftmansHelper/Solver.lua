-- Route ordering. Pure Lua (no WoW API), so it can be unit-tested outside the game.
--
-- ns.SolvePath(points, start, cost) orders `points` into the cheapest open path,
-- beginning at `start` (or anywhere, if start is nil). Returns an array of indices
-- into `points` and the total cost. `cost(a, b)` defaults to the straight-line
-- distance between { wx, wy } points in world yards; the route planner passes
-- travel time in seconds instead, which need not be symmetric.
local _, ns = ...

local sqrt, floor, huge = math.sqrt, math.floor, math.huge

local EXACT_LIMIT = 12 -- Held-Karp up to this many stops (12: ~0.03 s); heuristic above

local function dist(a, b)
    if not (a and b) then return 0 end
    local dx, dy = a.wx - b.wx, a.wy - b.wy
    return sqrt(dx * dx + dy * dy)
end

local function pathLength(points, order, start, cost)
    cost = cost or dist
    local total, prev = 0, start
    for _, i in ipairs(order) do
        if prev then total = total + cost(prev, points[i]) end
        prev = points[i]
    end
    return total
end

-- Exact dynamic programming over subsets. Lua 5.1 has no bit operators, so
-- subset masks use arithmetic (bit j set <=> floor(mask / 2^j) % 2 == 1).
local function heldKarp(points, start, cost)
    cost = cost or dist
    local n = #points
    local pow = {}
    for j = 0, n do pow[j] = 2 ^ j end
    local full = pow[n] - 1

    local function has(mask, j) return floor(mask / pow[j]) % 2 == 1 end

    -- Pairwise costs once, up front.
    local c = {}
    for j = 1, n do
        c[j] = {}
        for k = 1, n do c[j][k] = (j ~= k) and cost(points[j], points[k]) or 0 end
    end

    local best, parent = {}, {}
    for j = 0, n - 1 do
        local m = pow[j]
        best[m] = best[m] or {}
        parent[m] = parent[m] or {}
        best[m][j] = start and cost(start, points[j + 1]) or 0
    end

    for mask = 1, full do
        local row = best[mask]
        if row then
            for j = 0, n - 1 do
                local cj = row[j]
                if cj then
                    for k = 0, n - 1 do
                        if not has(mask, k) then
                            local nm = mask + pow[k]
                            local nc = cj + c[j + 1][k + 1]
                            best[nm] = best[nm] or {}
                            parent[nm] = parent[nm] or {}
                            if not best[nm][k] or nc < best[nm][k] then
                                best[nm][k] = nc
                                parent[nm][k] = j
                            end
                        end
                    end
                end
            end
        end
    end

    local total, last = huge, nil
    for j = 0, n - 1 do
        local v = best[full][j]
        if v and v < total then total, last = v, j end
    end

    local order, mask = {}, full
    while last do
        table.insert(order, 1, last + 1)
        local prev = parent[mask] and parent[mask][last]
        mask = mask - pow[last]
        last = prev
    end
    return order, total
end

local function nearestNeighbour(points, start, first, cost)
    local n = #points
    local used, order = {}, {}
    local current = start
    if first then
        used[first] = true
        order[1] = first
        current = points[first]
    end
    while #order < n do
        local best, bi = huge, nil
        for i = 1, n do
            if not used[i] then
                local d = current and cost(current, points[i]) or 0
                if not bi or d < best then best, bi = d, i end
            end
        end
        used[bi] = true
        order[#order + 1] = bi
        current = points[bi]
    end
    return order
end

local function reverse(order, lo, hi)
    while lo < hi do
        order[lo], order[hi] = order[hi], order[lo]
        lo, hi = lo + 1, hi - 1
    end
end

-- The path as points: p[0] = start (nil without one), p[1..n] = the stops in order. F[j] / B[j] =
-- the cost of p[1..j] travelled forwards / backwards, so any section's cost either way round is a
-- subtraction. That prices each 2-opt and Or-opt move in constant time, even with asymmetric costs.
local function edge(a, b, cost)
    if a == nil or b == nil then return 0 end
    return cost(a, b)
end

local function prepare(points, order, start, cost)
    local n = #order
    local p, F, B = { [0] = start }, { [1] = 0 }, { [1] = 0 }
    for j = 1, n do p[j] = points[order[j]] end
    for j = 2, n do
        F[j] = F[j - 1] + cost(p[j - 1], p[j])
        B[j] = B[j - 1] + cost(p[j], p[j - 1])
    end
    return p, F, B
end

-- 2-opt for an open path with an optional fixed start: reverse order[i..k] whenever that makes
-- the path cheaper, until no reversal helps. A reversed section is travelled the other way, which
-- costs B instead of F (costs need not be symmetric).
local function twoOpt(points, order, start, cost)
    local n = #order
    local improved = true
    while improved do
        improved = false
        local p, F, B = prepare(points, order, start, cost)
        for i = 1, n - 1 do
            for k = i + 1, n do
                local old = edge(p[i - 1], p[i], cost) + (F[k] - F[i]) + edge(p[k], p[k + 1], cost)
                local new = edge(p[i - 1], p[k], cost) + (B[k] - B[i]) + edge(p[i], p[k + 1], cost)
                if new < old - 1e-6 then
                    reverse(order, i, k)
                    improved = true
                    break
                end
            end
            if improved then break end
        end
    end
    return order, pathLength(points, order, start, cost)
end

-- Or-opt: move a group of 1 to OR_OPT_MAX stops in a row elsewhere in the path, either way
-- round, whenever that makes it cheaper. 2-opt can only reverse sections, so it can't carry a
-- cluster of nearby stops (a few in one zone) from the end of the route to the front; this can.
local OR_OPT_MAX = 3

-- One improving move, or false when there's none.
local function orOptMove(points, order, start, cost)
    local n = #order
    local p, F, B = prepare(points, order, start, cost)
    for len = 1, math.min(OR_OPT_MAX, n - 1) do
        for s = 1, n - len + 1 do
            local e = s + len - 1
            -- Taking p[s..e] out joins p[s-1] to p[e+1].
            local gain = edge(p[s - 1], p[s], cost) + edge(p[e], p[e + 1], cost) - edge(p[s - 1], p[e + 1], cost)
            local inside, flipped = F[e] - F[s], B[e] - B[s]
            -- Put it between a = p[at] and b = the next stop left (at = 0: before the first).
            for at = 0, n do
                if at < s - 1 or at > e then
                    local a = p[at]
                    local b = p[at + 1]
                    local base = edge(a, b, cost)
                    for flip = 0, (len > 1 and 1 or 0) do
                        local first, last = p[s], p[e]
                        if flip == 1 then first, last = p[e], p[s] end
                        local delta = edge(a, first, cost) + edge(last, b, cost) - base - gain
                            + (flip == 1 and (flipped - inside) or 0)
                        if delta < -1e-6 then
                            local seg, rest = {}, {}
                            for j = s, e do seg[#seg + 1] = order[j] end
                            if flip == 1 then
                                for j = 1, math.floor(#seg / 2) do seg[j], seg[#seg + 1 - j] = seg[#seg + 1 - j], seg[j] end
                            end
                            local out = {}
                            for j = 1, n do
                                if j < s or j > e then out[#out + 1] = order[j] end
                                if j == at then for _, v in ipairs(seg) do out[#out + 1] = v end end
                            end
                            if at == 0 then
                                local front = {}
                                for _, v in ipairs(seg) do front[#front + 1] = v end
                                for _, v in ipairs(out) do front[#front + 1] = v end
                                out = front
                            end
                            for j = 1, n do order[j] = out[j] end
                            return true
                        end
                    end
                end
            end
        end
    end
    return false
end

local function orOpt(points, order, start, cost)
    local moved = false
    while orOptMove(points, order, start, cost) do moved = true end
    return order, pathLength(points, order, start, cost), moved
end

-- 2-opt and Or-opt in turn until neither finds anything better.
local function improve(points, order, start, cost)
    local len
    repeat
        order, len = twoOpt(points, order, start, cost)
        local moved
        order, len, moved = orOpt(points, order, start, cost)
    until not moved
    return order, len
end

-- Tries every point as the first stop (then nearest neighbour from there), improves each, and
-- keeps the best: one starting order alone often settles on a worse route.
local function heuristic(points, start, cost)
    cost = cost or dist
    local bestOrder, best = nil, huge
    for first = 1, #points do
        local order, len = improve(points, nearestNeighbour(points, start, first, cost), start, cost)
        if len < best then bestOrder, best = order, len end
    end
    return bestOrder, best
end

function ns.SolvePath(points, start, cost)
    cost = cost or dist
    local n = #points
    if n == 0 then return {}, 0 end
    if n == 1 then return { 1 }, start and cost(start, points[1]) or 0 end
    if n <= EXACT_LIMIT then return heldKarp(points, start, cost) end
    return heuristic(points, start, cost)
end

-- Exposed for tests.
ns._SolverInternals = { heldKarp = heldKarp, heuristic = heuristic, pathLength = pathLength, dist = dist }
