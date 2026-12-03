-- Plays levels with perfect pumping (gravity always along the ball's motion)
-- and prints, per level, the seconds it takes, the walls the ball pumped
-- against, the longest chain, and whether holding gravity up from the start
-- leaves the last wall of every tunnel standing.
-- Run from the project root:
--   lua tools/sim_levels.lua <first> <last> [key=value ...]
-- Options:
--   ball=plain|expected  the ball of each level: the plain rubber ball, or the
--                        ball the level is sized for (levels.expected_ball);
--                        by default plain up to the last plain level and
--                        expected past it
--   dt=240               steps per second of the simulation
--   maxt=6000            seconds after which a level counts as not finished
--   hold=30              seconds gravity is held up in the hold-up check
--   verbose=1            also list every wall pumped
package.path = "./?.lua;" .. package.path
local growth = require("main.growth")
local levels = require("main.levels")
local run = require("main.run")

local opts = {}
for _, a in ipairs(arg or {}) do
	local k, v = a:match("^(%w+)=(.+)$")
	if k then opts[k] = tonumber(v) or v end
end
local first, last = tonumber(arg and arg[1]) or 1, tonumber(arg and arg[2]) or #levels.LEVELS

local function mass(density, radius)
	return density * 4 / 3 * math.pi * radius ^ 3
end

-- The power a ball of `ball` (see levels.expected_ball) brings into a level
-- moving at the speed `velocity`.
local function carry_of(ball, velocity)
	local base = growth.BALLS[ball.name].density
	return {
		velocity = velocity or 0, gravity_dir = 1, spring = 0, ball = ball.name, density = ball.density,
		radius = ball.radius, stacks = ball.stacks, base = base, extra = 0,
	}
end

-- Zone kind of line `line` of tunnel tn of level n, or nil.
local function zone_of(n, tn, line)
	local layout = levels.layout(n, tn)
	for _, z in ipairs(levels.zones(n, tn, layout) or {}) do
		local h = growth.DEFAULT_GAP + line
		if h >= z.from and h <= z.to then return z.kind end
	end
	return nil
end

-- Whether the last wall of tunnel tn of level n still stands after `seconds`
-- of gravity held up from a fresh plain ball. Returns standing, last wall.
local function hold_up(n, tn, seconds)
	local names, thick = levels.layout(n, tn)
	local s = growth.new({
		layout = names, thickness = thick, medium = levels.medium(n, tn), zones = levels.zones(n, tn, names),
	})
	growth.shift(s, 1)
	for _ = 1, math.floor(seconds * 60) do growth.step(s, 1 / 60) end
	local wall = 0
	for i, name in ipairs(names) do
		local lt = growth.TYPE_BY_NAME[name]
		if growth.is_wall(lt) and not lt.crate then wall = i end
	end
	return s.broken < wall, wall
end

local carry
local held_all = true
for n = first, last do
	local expected = opts.ball == "expected" or (opts.ball == nil and n > levels.LAST_PLAIN)
	local ball = expected and levels.expected_ball(n) or levels.PLAIN_BALL
	local c = carry
	if expected or opts.ball == "plain" then c = carry_of(ball, carry and carry.velocity or 0) end
	local tag = expected and string.format("%s x%d", ball.name, ball.stacks) or "plain"
	local t0 = os.clock()
	local time, pumped, r = run.simulate(n, 1 / (opts.dt or 240), opts.maxt or 6000, nil, c)
	local walls, in_zone = 0, 0
	local rows = {}
	for _, p in ipairs(pumped) do
		if p.type ~= "paper" and p.type ~= "crate" then
			local z = zone_of(n, p.tunnel, p.line)
			walls = walls + 1
			if z then in_zone = in_zone + 1 end
			rows[#rows + 1] = string.format("T%d %s@%d%s", p.tunnel, p.type, p.line, z and ("[" .. z .. "]") or "")
		end
	end
	local held, held_text = true, {}
	for tn = 1, levels.tunnel_count(n) do
		local standing, wall = hold_up(n, tn, opts.hold or 30)
		held = held and standing
		held_text[#held_text + 1] = string.format("T%d %s@%d", tn, standing and "holds" or "CLEARED", wall)
	end
	held_all = held_all and held
	local exit = r.exit
	local e = exit and 0.5 * mass(exit.density, exit.radius) * exit.velocity ^ 2 or 0
	print(string.format(
		"L%-4d %-12s time %6s s  walls pumped %3d (in zones %2d)  best chain %6d  exit %.2e J  hold-up: %s  [%.1f s cpu]",
		n, tag, time and string.format("%.0f", time) or "NOT DONE", walls, in_zone, r.best_chain, e,
		table.concat(held_text, ", "), os.clock() - t0))
	if opts.verbose then print("      " .. table.concat(rows, "  ")) end
	carry = r.exit
end
if not held_all then
	print("HOLD-UP FAILED: holding gravity up cleared a tunnel")
	os.exit(1)
end
