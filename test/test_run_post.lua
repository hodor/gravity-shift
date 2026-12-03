-- Tests for main/run.lua branches the implementation introduced: the replay flag around a
-- just-after-bounce shift, the thickness a layout hands over, and the ball properties a carry
-- table may lack.
local growth = require("main.growth")
local levels = require("main.levels")
local pickups = require("main.pickups")
local run = require("main.run")
local t = require("test.harness")

-- A run of level 1 whose first twelve lines are plain paper, so a case can
-- set the ball up in open air; level 1 itself opens with the ceiling of a house.
local function plain_run()
	local r = require("main.run").new(1)
	for i = 1, 12 do
		r.state.layout[i] = growth.TYPE_BY_NAME.paper
		r.state.thickness[i] = nil
	end
	return r
end

local function near(a, b, eps) return math.abs(a - b) <= (eps or 1e-9) end

local function core()
	for _, k in ipairs(pickups.KINDS) do
		if k.kind == "gravity" then return k end
	end
end

-- A run whose ball just bounced off the floor, going up with gravity pointing down, `age` seconds ago.
local function just_bounced(gravity, age)
	local r = plain_run()
	local s = r.state
	s.gravity = gravity
	s.height, s.velocity, s.gravity_dir = 0.3, 4, -1
	s.contact = { height = 0, velocity = 5, age = age }
	return r
end

-- Adversarial where: the replay flag stays set after a shift, so gravity's extra strength never fades again; or a replay of N seconds fades gravity a second time.
t.case("a shift just after a bounce replays without fading gravity twice, and fading resumes after it", function()
	for _, age in ipairs({ 0, 0.05, run.GRACE }) do -- GRACE is the last age that replays
		local r = just_bounced(30, age)
		local s = r.state
		local value, kind = run.shift(r)
		t.eq(kind, "perfect", "age " .. age)
		t.eq(value, 1)
		t.ok(not r.replaying, "replaying left set at age " .. age)
		t.ok(s.gravity > 29.9 and s.gravity <= 30, "gravity after replay at age " .. age .. ": " .. s.gravity)
		-- gravity is what it was set to, less nothing: PERFECT_GAIN 1 and no relax during the replay
		t.eq(s.gravity, 30, "double fade at age " .. age)
		local before = s.gravity
		run.step(r, 1)
		t.ok(s.gravity < before, "gravity stopped fading after a replay at age " .. age)
	end
end)

-- Adversarial where: the grace boundary is off by one so a shift at GRACE + epsilon replays (skipping the fade) or at GRACE does not.
t.case("a shift just past the grace window is a normal shift, fading as usual afterwards", function()
	local r = just_bounced(30, run.GRACE + 1e-6)
	local s = r.state
	run.shift(r)
	t.ok(not r.replaying)
	t.eq(s.contact.age, run.GRACE + 1e-6, "replayed past the window")
	run.step(r, 1)
	t.ok(s.gravity < 30)
end)

-- Adversarial where: a shift made with a held shift pending, or after the level is done, takes the replay branch or leaves the replay flag set.
t.case("a shift with a held shift pending or after the run is done leaves the replay flag clear", function()
	local r = just_bounced(30, 0.05)
	r.held = 0.05 -- a held shift pending while the player shifts again
	run.shift(r)
	t.ok(not r.replaying, "flag left set with a held shift")
	local d = just_bounced(30, 0.05)
	d.done = true
	t.eq(select(1, run.shift(d)), 0)
	t.ok(not d.replaying)
end)

-- Adversarial where: STRONGER GRAVITY items stack additively or multiply from the base, or the stack never fades.
t.case("several STRONGER GRAVITY items multiply and then fade to the base together", function()
	local s = growth.new({ medium = growth.AIR })
	local base = s.base_gravity
	for _ = 1, 4 do pickups.apply(s, { def = core() }) end
	t.eq(s.gravity, base * 16)
	t.eq(s.base_gravity, base)
	growth.relax(s, growth.RELAX)
	t.ok(near(s.gravity, base + 15 * base / math.exp(1)), "one fade time: " .. s.gravity)
	growth.relax(s, 60 * growth.RELAX)
	t.ok(near(s.gravity, base, 1e-6), "never faded: " .. s.gravity)
	t.ok(s.gravity >= base, "faded below the base")
end)

-- Adversarial where: levels.layout returns one value, so the thickness table is nil and indexing it, or a short list, raises or yields a nil thickness for a line.
t.case("thickness handed over by the layout fills the lines it lists and the rest keep their material's own", function()
	local real = levels.layout
	local ok, err = pcall(function()
		local names = { "paper", "paper", "card", "steel" }
		-- Row 1: a thickness list shorter than the layout.
		levels.layout = function() return names, { [3] = 0.5 } end
		local r = run.new(1)
		local s = r.state
		t.eq(growth.line_thickness(s, 3), 0.5)
		local paper = growth.line_thickness(s, 1)
		t.ok(paper and paper > 0 and paper ~= 0.5, "listed thickness leaked to line 1: " .. tostring(paper))
		t.ok(growth.line_thickness(s, 4) > 0)
		t.ok(growth.break_energy(s, 4) == growth.break_energy(s, 4) and growth.break_energy(s, 4) > 0)
		-- Row 2: a layout that returns a single value.
		levels.layout = function() return names end
		local r2 = run.new(1)
		t.eq(type(r2.state.thickness), "table")
		t.ok(growth.line_thickness(r2.state, 3) > 0)
		t.ok(growth.line_thickness(r2.state, 3) ~= 0.5)
		-- Row 3: a thickness entry for a line past the layout's end changes nothing.
		levels.layout = function() return names, { [99] = 3 } end
		local r3 = run.new(1)
		t.eq(#r3.state.layout, 4)
		t.ok(growth.line_thickness(r3.state, 4) > 0)
	end)
	levels.layout = real
	if not ok then error(err, 0) end
end)

-- Adversarial where: a carry table without melts or burns (older shape) wipes the ball's points to nil, or an explicit carried value is overridden by the new tunnel's default.
t.case("a carry missing melting and burning points falls back to the ball's own, a present one wins", function()
	local r = plain_run()
	growth.become(r.state, "diamond")
	local c = run.carry(r.state)
	local bare = {}
	for k, v in pairs(c) do bare[k] = v end
	bare.melts, bare.burns = nil, nil
	local n = run.new(2, nil, bare)
	t.eq(n.state.ball.melts, 3915)
	t.eq(n.state.ball.burns, 1100)
	-- One field missing, the other present and different from the ball's own.
	local half = {}
	for k, v in pairs(c) do half[k] = v end
	half.melts, half.burns = nil, 777
	local h = run.new(2, nil, half)
	t.eq(h.state.ball.melts, 3915)
	t.eq(h.state.ball.burns, 777)
	-- A carried value differing from the ball's own wins over the default.
	local odd = {}
	for k, v in pairs(c) do odd[k] = v end
	odd.melts = 1234
	t.eq(run.new(2, nil, odd).state.ball.melts, 1234)
end)

t.case("a gravity core taken while gravity is below its base doubles from the base", function()
	local pickups = require("main.pickups")
	local s = growth.new()
	s.gravity = 0.4 * s.base_gravity
	local core
	for _, k in ipairs(pickups.KINDS) do if k.kind == "gravity" then core = k end end
	pickups.apply(s, { def = core })
	t.ok(math.abs(s.gravity - 2 * s.base_gravity) < 1e-9, "gravity " .. s.gravity)
end)

return t.finish()
