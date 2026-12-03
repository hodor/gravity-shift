-- A run through one level: the ball, the tunnel it is in, and the score.
--
-- Score: every line broken in one flight adds the length of the chain so far,
-- so a chain of n lines scores n * (n + 1) / 2. A chain ends when the ball
-- touches the floor or bounces off a line it cannot break.
--
-- Tunnels: once every line of a tunnel is broken and the ball flies EXIT_LINES
-- past where the last line was, the run moves to the next tunnel. The ball
-- enters it from the floor, moving up at the speed it left with, under the
-- same gravity: the way the player last set it, at the strength it has grown to.
--
-- Levels: clearing level n leads on to the next level the way the ball left
-- it, n + 1 above the floor. Every level above stands on a concrete floor
-- (levels.below); the ball that breaks it and falls EXIT_LINES past the last
-- line below ends the level into level -1. A level
-- below the floor is a level like the ones above turned upside down: its
-- lines run down from where the ball enters, so in its own heights the ball
-- climbs them as it does the lines above, and clearing level -k leads on to
-- level -(k + 1).
local growth = require("main.growth")
local levels = require("main.levels")
local keep = require("main.keep")

local M = {}

M.EXIT_LINES = 30

-- Shift timing: a shift worth at least PERFECT (growth.shift_value) is graded
-- perfect and scales gravity by PERFECT_GAIN; a mistake makes it MISTAKE_LOSS
-- times as strong, never below the base gravity. A mistake is a shift past the
-- middle of a crossing, or one made while gravity already points the way
-- the ball moves.
M.PERFECT = 0.75
-- A shift within GRACE seconds of a bounce counts as made exactly at the
-- bounce: one pressed just before a bounce is held and applied at it, one
-- pressed just after replays the moments since the bounce with gravity
-- turned. Both are perfect, and both keep the bounce's full hit speed: a
-- floor bounce left alone keeps only the ball's restitution of it
-- (growth.BALLS). A press just before a hit that breaks its line is not held:
-- gravity turns at once and the press is graded like any other.
M.GRACE = 0.12
M.PERFECT_GAIN = 1
M.MISTAKE_LOSS = 0.98

-- The ball's power carried from one tunnel or level into the next: its
-- speed, gravity's way and strength, and the elastic floor's charges.
function M.carry(state)
	return {
		velocity = state.velocity, gravity = state.gravity, base_gravity = state.base_gravity,
		gravity_dir = state.gravity_dir, spring = state.spring,
		ball = state.ball.name, density = state.ball.density, radius = state.radius,
		stacks = state.ball.stacks, base = state.ball.base, extra = state.ball.extra,
		melts = state.ball.melts, burns = state.ball.burns,
	}
end

-- The power carried into the next level: the ball's speed, gravity's way and
-- the elastic floor's charges. Gravity's strength starts over at each level.
function M.level_carry(state)
	return {
		velocity = state.velocity, gravity_dir = state.gravity_dir, spring = state.spring,
		ball = state.ball.name, density = state.ball.density, radius = state.radius,
		stacks = state.ball.stacks, base = state.ball.base, extra = state.ball.extra,
		melts = state.ball.melts, burns = state.ball.burns,
	}
end

local function enter_tunnel(run, t, from)
	run.tunnel = t
	local layout, thickness = levels.layout(run.level, t, run.random)
	local below, below_thickness = levels.below(run.level, t)
	if below_thickness then
		thickness = thickness or {}
		for i, th in pairs(below_thickness) do thickness[i] = th end
	end
	run.state = growth.new({
		layout = layout,
		below = below,
		thickness = thickness,
		zones = levels.zones(run.level, t, layout),
		gravity = from and from.gravity,
		base_gravity = from and (from.base_gravity or growth.DEFAULT_GRAVITY),
		medium = levels.medium(run.level, t),
		ball = from and from.ball,
		radius = from and from.radius,
	})
	if from then
		run.state.height = run.state.radius
		run.state.velocity = math.abs(from.velocity)
		run.state.gravity_dir = from.gravity_dir
		run.state.spring = from.spring or 0
		if from.density then
			local b = run.state.ball
			run.state.ball = {
				name = b.name, burns = from.burns or b.burns, melts = from.melts or b.melts,
				density = from.density,
				stacks = from.stacks or 1, base = from.base or from.density, extra = from.extra or 0,
			}
		end
	elseif run.kept then
		keep.apply(run.state, run.kept)
	end
end

-- random, when given, varies the paper runs (see levels.layout). carry,
-- when given (see M.carry), is the power the ball brings from the previous
-- level: it enters the first tunnel from the floor with it. kept, when given
-- (see main/keep.lua), is the ball's material and stacks for a run that
-- starts without a carry.
function M.new(level, random, carry, kept)
	local run = { level = level, random = random, score = 0, chain = 0, best_chain = 0, done = false, kept = kept }
	enter_tunnel(run, 1, carry)
	return run
end

-- True when the ball's next hit is within `within` seconds and bounces it: the
-- floor, or a line it cannot break.
local function will_bounce(s, within)
	local t, hit, kind = growth.next_hit(s)
	if not t or t > within then return false end
	if kind == "floor" then return true end
	return hit * growth.power(s) < growth.strength(s, growth.next_line(s))
end

-- The player shifts gravity. Returns the shift's value (growth.shift_value)
-- and "perfect", "mistake" or nil, after changing gravity's strength for it.
function M.shift(run)
	if run.done then return 0, nil end -- a cleared level takes no shifts
	local s = run.state
	local along = s.velocity ~= 0 and (s.velocity > 0) == (s.gravity_dir > 0)
	local age = not along and growth.rewind(s, M.GRACE)
	if age then
		-- Just after a bounce: replay from the bounce, at its full hit speed,
		-- with gravity turned.
		growth.shift(s)
		s.gravity = s.gravity * M.PERFECT_GAIN
		-- The fade over these moments is already in gravity's strength.
		run.replaying = true
		M.step(run, age)
		run.replaying = nil
		return 1, "perfect"
	end
	if along and not growth.cleared(s) and will_bounce(s, M.GRACE) then
		-- Just before a bounce: hold the shift until it.
		run.held = M.GRACE
		return 1, "perfect"
	end
	local value = growth.shift_value(s)
	local kind
	if value >= M.PERFECT then
		kind = "perfect"
		s.gravity = s.gravity * M.PERFECT_GAIN
	elseif value < 0 or (along and not growth.cleared(s)) then
		kind = "mistake"
		s.gravity = math.max(s.base_gravity, s.gravity * M.MISTAKE_LOSS)
	end
	growth.shift(s)
	return value, kind
end

-- Points a chain earns as it grows from `from` lines to `to` lines.
function M.chain_points(from, to)
	return (to * (to + 1) - from * (from + 1)) / 2
end

-- Advances the run by dt seconds. Returns a table of what happened:
-- broken (lines broken), points (score gained), chain_ended (length of a
-- chain that ended, or nil), tunnel_changed (true when a new tunnel began),
-- gravity_up (true when a gravity core broke), spring_charged (true when a
-- spring broke), spring_used (true when the elastic floor threw the ball).
function M.step(run, dt)
	local s = run.state
	local events = { broken = 0, points = 0 }
	if run.done then
		growth.step(s, dt)
		return events
	end
	if run.held then
		-- A held shift lands at the next bounce, or is dropped if a line breaks
		-- instead or none comes in time.
		local t_hit = growth.time_to_hit(s)
		if t_hit and t_hit <= dt and t_hit <= run.held then
			local first = M.step_plain(run, t_hit * (1 + 1e-12) + 1e-12)
			run.held = nil
			local bounced = s.last_event == "floor" or s.last_event == "spring" or s.last_event == "bounce"
			local age = bounced and growth.rewind(s, M.GRACE)
			if age and (s.velocity > 0) ~= (s.gravity_dir > 0) then
				growth.shift(s)
				s.gravity = s.gravity * M.PERFECT_GAIN
				growth.step(s, age)
			end
			local rest = M.step(run, math.max(0, dt - t_hit))
			for k, v in pairs(first) do
				if k == "broken" or k == "points" then rest[k] = (rest[k] or 0) + v
				elseif rest[k] == nil then rest[k] = v end
			end
			return rest
		end
		run.held = run.held - dt
		if run.held <= 0 then run.held = nil end
	end
	return M.step_plain(run, dt)
end

-- Advances the run by dt seconds, with no held shift.
function M.step_plain(run, dt)
	local s = run.state
	local events = { broken = 0, points = 0 }
	if run.done then
		growth.step(s, dt)
		return events
	end
	local hits, rests, v_before, g_before = s.hits, s.rests, s.velocity, s.gravity
	local spring_before, springs_before = s.spring, s.springs
	local n = growth.step(s, dt)
	if not run.replaying then growth.relax(s, dt) end
	if s.gravity > g_before then events.gravity_up = true end
	if s.springs > springs_before then events.spring_used = true end
	if s.spring + (s.springs - springs_before) > spring_before then events.spring_charged = true end
	if n > 0 then
		local points = M.chain_points(run.chain, run.chain + n)
		run.chain = run.chain + n
		run.score = run.score + points
		events.broken, events.points = n, points
		if run.chain > run.best_chain then run.best_chain = run.chain end
	end
	local floor_bounce = v_before < 0 and s.velocity > 0 and s.height < 1 + s.radius
	if (s.hits ~= hits or s.rests ~= rests or floor_bounce) and run.chain > 0 then
		events.chain_ended = run.chain
		run.chain = 0
	end
	if growth.cleared_below(s) and s.height < growth.line_height(s, -#s.below) - M.EXIT_LINES then
		-- Through the floor: the level ends into the level below. Below the
		-- floor, heights run the other way, so the ball's speed and gravity
		-- turn with them.
		if run.chain > 0 then
			events.chain_ended = run.chain
			run.chain = 0
		end
		run.done = true
		events.done = true
		s.gravity_dir = -1
		run.exit = M.level_carry(s)
		run.exit.velocity = -s.velocity
		run.exit.gravity_dir = 1
		run.next_level = -1
	elseif growth.cleared(s) and s.height > growth.first_unbroken(s) - 1 + M.EXIT_LINES then
		if run.chain > 0 then
			events.chain_ended = run.chain
			run.chain = 0
		end
		if run.tunnel < levels.tunnel_count(run.level) then
			enter_tunnel(run, run.tunnel + 1, M.carry(s))
			events.tunnel_changed = true
		else
			-- The level is clear: the ball's power is taken now for the next
			-- level, and gravity points to the exit, out of the player's hands.
			run.done = true
			events.done = true
			run.exit = M.level_carry(s)
			run.next_level = run.level > 0 and run.level + 1 or run.level - 1
			s.gravity_dir = 1
		end
	end
	return events
end

-- Turns gravity to `dir` the way a perfect shift does: from the bounce the ball
-- has just made, at its full hit speed, when there is one.
local function turn(run, dir)
	local s = run.state
	local age = growth.rewind(s, M.GRACE)
	growth.shift(s, dir)
	if age then
		run.replaying = true
		M.step(run, age)
		run.replaying = nil
	end
end

-- Plays the run with the pumping strategy (gravity always along the motion)
-- in steps of dt, for at most max_time seconds. Returns the seconds it took
-- (nil if not finished) and, per line that needed pumping,
-- {tunnel, line, type, crossings, bound}, and the run.
function M.simulate(level, dt, max_time, random, carry, kept)
	local run = M.new(level, random, carry, kept)
	local time, crossings = 0, 0
	local pumped = {}
	while not run.done and time < max_time do
		local s = run.state
		local v_before, hits, broken, tunnel = s.velocity, s.hits, s.broken, run.tunnel
		-- The bound under the gravity the line was pumped against, before a
		-- core broken in the same step makes gravity stronger.
		local bound = not growth.cleared(s) and growth.crossings_needed(s, broken + 1)
		M.step(run, dt)
		time = time + dt
		if run.tunnel ~= tunnel then
			crossings = 0
		else
			-- Lines break on the way up, before any bounce in the same step,
			-- so breaks are counted first and a bounce counts toward the next line.
			if s.broken ~= broken then
				if crossings > 0 then
					local i = broken + 1
					pumped[#pumped + 1] = {
						tunnel = tunnel, line = i, type = growth.line_type(s, i).name,
						crossings = crossings, bound = bound,
					}
				end
				crossings = 0
			end
			if s.hits ~= hits then crossings = crossings + 1 end
			if v_before < 0 and s.velocity > 0 then crossings = crossings + 1 end
		end
		s = run.state
		if s.floating then growth.shift(s, -s.gravity_dir) end
		if s.velocity > 0 and s.gravity_dir < 0 then turn(run, 1) end
		if s.velocity < 0 and s.gravity_dir > 0 then turn(run, -1) end
	end
	return run.done and time or nil, pumped, run
end

return M
