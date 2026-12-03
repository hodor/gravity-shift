-- Forward prediction of the ball's state along a tunnel, for designing levels
-- and for checking them.
--
-- Every number here comes from main/growth.lua's own step, strength and
-- break law, run on a probe state: nothing of the physics is restated, so the
-- predictions follow growth.lua wherever it changes.
--
-- A layout is { names = {...}, thick = {...}, medium = density, zones = {...} }:
-- line i is the type names[i], a slab of thick[i] metres, at height
-- growth.DEFAULT_GAP + i. A ball is { name = material, stacks = n, radius = m }.
-- A flight starts at a height with a speed upward and gravity up: the ball a
-- player holds up, or the one that has just broken a wall. Its lines are the
-- ones above `gap` (line j at gap + j), the gap being the flight's height
-- when not given.
--
-- Two players are predicted:
--   held   gravity stays up from the start of the flight; the ball breaks what
--          it can and stops at the first wall it cannot, or in the medium
--   pumped the player shifts gravity along the ball's motion at every bounce
--          (a perfect shift keeps the full hit speed), until the wall breaks
local growth = require("main.growth")

local M = {}

-- The window after a bounce in which a shift replays from the bounce (the
-- same value as main/run.lua's GRACE).
M.GRACE = 0.12

-- Lines flown past a tunnel's last wall before the run moves on (the same
-- value as main/run.lua's EXIT_LINES).
M.EXIT_LINES = 30

-- Thickness (m) of the wall no ball breaks, placed where the ball's arrival
-- is read.
local SENTINEL_THICKNESS = 1000

-- Seconds a pumped ball is moved on by while it floats or hangs, and the
-- most seconds of pumping against one stop.
local FLOAT_STEP = 0.05
M.MAX_SECONDS = 1800

local function copy_zones(zones)
	if not zones then return nil end
	local out = {}
	for i, z in ipairs(zones) do
		out[i] = { from = z.from, to = z.to, medium = z.medium, real = z.real, kind = z.kind, pushes = 0 }
	end
	return out
end

-- A probe state for ctx.ball with the lines `names` / `thick` above `gap`,
-- the ball at height h0 moving up at v0 with gravity up.
local function new_state(ctx, h0, v0, names, thick, gap)
	local ball = ctx.ball
	local s = growth.new({
		layout = names, thickness = thick, gap = gap, medium = ctx.medium or growth.AIR,
		zones = copy_zones(ctx.zones), ball = ball.name, radius = ball.radius,
	})
	for _ = 2, ball.stacks or 1 do growth.become(s, ball.name) end
	s.height, s.velocity, s.gravity_dir = h0, v0, 1
	return s
end

-- Joules the probe's ball carries at `speed`.
local function joules(s, speed)
	return 0.5 * growth.mass(s) * speed * speed
end

-- ----------------------------------------------------------------------
-- Walls.

-- A probe state whose line 1 is a wall of `name` at `th` metres, for `ball`.
local function wall_state(name, th, ball)
	local s = growth.new({ layout = { name }, thickness = { th }, ball = ball.name, radius = ball.radius })
	for _ = 2, ball.stacks or 1 do growth.become(s, ball.name) end
	return s
end

-- Joules a wall of `name` at `th` metres takes from `ball`.
function M.wall_energy(name, th, ball)
	return growth.break_energy(wall_state(name, th, ball), 1)
end

-- Speed (m/s) `ball` must hit a fresh wall of `name` at `th` metres with.
function M.wall_strength(name, th, ball)
	return growth.strength(wall_state(name, th, ball), 1)
end

-- How hard `ball` hits for its speed: 1, or a super ball's power.
function M.power(ball)
	return growth.power(wall_state("paper", 1, ball))
end

-- Thickness (m, four significant digits) of the slab of `name` that takes
-- `energy` joules from `ball`, at most `max` metres.
function M.thickness_for(name, energy, ball, max)
	local s = wall_state(name, 1, ball)
	local lo, hi = 1e-6, max or 100
	for _ = 1, 32 do
		local mid = math.sqrt(lo * hi)
		s.thickness[1] = mid
		if growth.break_energy(s, 1) < energy then lo = mid else hi = mid end
	end
	return tonumber(string.format("%.4g", math.sqrt(lo * hi)))
end

-- ----------------------------------------------------------------------
-- Held flights.

-- Flies the held ball from height h0 at speed v0 up through `names` / `thick`.
-- Returns
--   arrivals  per wall the ball reached: { line, height, speed, energy, need,
--             breaks }, line counted from the first line given
--   broken    lines it broke
--   stop      "wall" (it bounced off arrivals[#arrivals]), "medium" (the medium
--             turned it back first) or "exit" (it left through the last line)
--   seconds   flight time to the stop or the exit
--   state     the probe, left where the flight ended
function M.flight(ctx, h0, v0, names, thick, gap)
	gap = gap or h0
	local s = new_state(ctx, h0, v0, names, thick, gap)
	local res = { arrivals = {}, broken = 0, stop = "exit", seconds = 0, state = s }
	for _ = 1, 4 * #names + 16 do
		local t, hit, kind = growth.next_hit(s)
		if not t or kind ~= "line" then
			-- Nothing more to break, or the medium holds the ball back from it.
			if not growth.cleared(s) then res.stop = "medium" end
			break
		end
		local i = growth.next_line(s)
		local need = growth.strength(s, i)
		res.arrivals[#res.arrivals + 1] = {
			line = i, height = gap + i, speed = hit, energy = joules(s, hit), need = need,
			breaks = hit * growth.power(s) >= need,
		}
		growth.step(s, t * (1 + 1e-12) + 1e-12)
		res.seconds = res.seconds + t
		if s.broken < i then
			res.stop = "wall"
			break
		end
		res.broken = s.broken
	end
	return res
end

-- Copies of `names` / `thick` ending with the wall no ball breaks at line
-- `last`: the lines of a layout up to just below it, so a flight reads the
-- speed the ball arrives there with. Lines the layout has not got yet count
-- as paper.
local function with_sentinel(names, thick, last)
	local n, t = {}, {}
	for i = 1, last - 1 do
		n[i] = names[i] or "paper"
		t[i] = thick[i] or 0.0001
	end
	n[last], t[last] = "diamond", SENTINEL_THICKNESS
	return n, t
end

-- Speed and energy the held ball arrives with at `height`, flying from h0
-- at speed v0 through the lines `names` / `thick`. Third, why it does not
-- arrive when something stops it first: { line, height, stop } for a wall,
-- { stop = "medium" } for the medium; nil when the ball reaches the height.
function M.arrival(ctx, h0, v0, names, thick, height, gap)
	gap = gap or h0
	local last = math.floor(height - gap + 0.5)
	local n, t = with_sentinel(names, thick, last)
	local f = M.flight(ctx, h0, v0, n, t, gap)
	local a = f.arrivals[#f.arrivals]
	if f.stop == "wall" and a and a.line == last then
		return a.speed, a.energy, nil
	end
	if f.stop == "wall" then
		return 0, 0, { line = a.line, height = a.height, stop = "wall" }
	end
	return 0, 0, { stop = f.stop }
end

-- The lines the held ball breaks in one flight from h0 at speed v0, and where
-- it comes to a stop: broken (count), stop line (nil unless a wall stops it)
-- and the kind of stop ("wall", "medium", "exit").
function M.chain(ctx, h0, v0, names, thick, gap)
	local f = M.flight(ctx, h0, v0, names, thick, gap)
	local a = f.arrivals[#f.arrivals]
	return f.broken, f.stop == "wall" and a.line or nil, f.stop
end

-- ----------------------------------------------------------------------
-- Pumped play.

-- A perfect shift for the ball's motion now, as a player makes it at every
-- bounce: gravity turns along the ball's motion from the bounce, at its full
-- hit speed.
local function shift_along(s)
	if s.floating then growth.shift(s, -s.gravity_dir) end
	local dir = (s.velocity > 0 and s.gravity_dir < 0 and 1) or (s.velocity < 0 and s.gravity_dir > 0 and -1)
	if not dir then return end
	local age = growth.rewind(s, M.GRACE)
	growth.shift(s, dir)
	if age then growth.step(s, age) end
end

-- Plays a held flight from h0 at v0 (see M.flight), then, where it ends at a
-- wall or in the medium, pumps perfectly until the line it stopped at breaks,
-- for at most `budget` crossings (bounces off a wall and the floor). Returns
--   stop       "wall" or "medium"; "exit" when the flight leaves with no stop
--   line       the line broken at the end of the pumping (the first line
--              given is 1)
--   crossings  the bounces it took (nil when `budget` was not enough)
--   hit, need  the speed of the held ball's first arrival at the wall, and the
--              speed the fresh wall needs
--   hits       the speeds of every arrival at the wall, held ball first
--   height, velocity  the ball just after the break, flying up with gravity up
--   seconds    play time, flight and pumping
--   held       the held flight's result
function M.pump(ctx, h0, v0, names, thick, budget, gap)
	local f = M.flight(ctx, h0, v0, names, thick, gap)
	local a = f.arrivals[#f.arrivals]
	local res = { stop = f.stop, held = f, seconds = f.seconds, crossings = 1, hits = {} }
	if f.stop == "exit" then return res end
	local s = f.state
	local line = f.broken + 1
	res.line = line
	if f.stop == "wall" then
		res.hit, res.need, res.energy = a.speed, a.need, a.energy
		res.hits[1] = a.speed
	end
	budget = budget or 400
	for _ = 1, 400 * budget do
		shift_along(s)
		local t, hit, kind = growth.next_hit(s)
		if not t then
			-- The ball floats or hangs in a liquid: time passes until gravity or
			-- the lift moves it.
			t, kind = FLOAT_STEP, nil
			growth.step(s, t)
			res.seconds = res.seconds + t
		else
			res.seconds = res.seconds + t
			growth.step(s, t * (1 + 1e-12) + 1e-12)
		end
		if kind == "line" then res.hits[#res.hits + 1] = hit end
		if s.broken >= line then
			res.height, res.velocity = s.height, s.velocity
			return res
		end
		if kind then res.crossings = res.crossings + 1 end
		if res.crossings > budget or res.seconds > M.MAX_SECONDS then break end
	end
	res.crossings = nil
	return res
end

-- ----------------------------------------------------------------------
-- Whole stretches.

-- Plays the lines `names` / `thick` (line j at `gap` + j) the way a player
-- holding gravity up and then pumping does: held from height h0 at speed
-- v0, pumped against every wall or medium that stops it, held again from
-- each break, until every line is broken. Returns
--   stops   per stop: { line, height, kind, since, hit, need, crossings,
--           seconds, broken }: `since` the metres flown since the stop before
--           it (or the start), `broken` the lines it broke on the way
--   h, v    where the ball is after the last line, flying up
--   since   the metres flown since the last stop, up to h
--   longest the largest `since` of a stop
--   seconds the play time
--   stuck   true when a stop took more than `budget` crossings to break (the
--           play ends there)
-- `carried` is the metres already flown without a stop when the stretch
-- starts.
function M.play(ctx, h0, v0, names, thick, gap, carried, budget)
	local res = { stops = {}, longest = 0, seconds = 0 }
	local base = 0 -- lines already broken
	local h, v = h0, v0 or 0
	local since = carried or 0
	local total = #names
	while base < total do
		local ln, lt = {}, {}
		for i = base + 1, total do
			ln[#ln + 1], lt[#lt + 1] = names[i], thick[i]
		end
		local p = M.pump(ctx, h, v, ln, lt, budget, gap + base)
		if p.stop == "exit" then
			-- Every remaining line broke in this flight: it leaves from the last one.
			local s = p.held.state
			since = since + (gap + total - h)
			h, v, base = s.height, s.velocity, total
			res.seconds = res.seconds + p.seconds
			break
		end
		local f = p.held
		local a = f.arrivals[#f.arrivals]
		local stop_height = p.stop == "wall" and a.height or f.state.height
		local stop = {
			kind = p.stop, broken = f.broken, since = since + (stop_height - h), line = base + p.line,
			height = gap + base + p.line, hit = p.hit, need = p.need, crossings = p.crossings, seconds = p.seconds,
		}
		res.stops[#res.stops + 1] = stop
		res.longest = math.max(res.longest, stop.since)
		res.seconds = res.seconds + p.seconds
		since = 0
		base = base + p.line
		if p.crossings then
			h, v = p.height, p.velocity
			stop.after = { height = h, velocity = v }
		else
			-- The pumping gave up: play on as though the line had broken, the ball
			-- at rest on it.
			res.stuck = true
			h, v = gap + base, 0
		end
	end
	res.h, res.v, res.since = h, v, since
	return res
end

-- Plays a whole tunnel `layout` from the floor at speed v0, then flies the
-- EXIT_LINES past its last line. Returns M.play's result with
--   exit    { speed, since } the speed at the end of the exit flight and the
--           metres flown since the last stop, `longest` counting them too
function M.walk(layout, ball, v0, carried, budget)
	local ctx = { ball = ball, medium = layout.medium, zones = layout.zones }
	local gap = growth.DEFAULT_GAP
	local res = M.play(ctx, 0, v0, layout.names, layout.thick, gap, carried, budget)
	if res.stuck then return res end
	local total = #layout.names
	local target = gap + total + M.EXIT_LINES
	local speed = M.arrival(ctx, res.h, res.v, {}, {}, target, gap + total)
	res.exit = { speed = speed, since = res.since + (target - res.h) }
	res.longest = math.max(res.longest, res.exit.since)
	return res
end

-- Mass (kg) of `ball`.
function M.mass(ball)
	return growth.mass(wall_state("paper", 1, ball))
end

return M
