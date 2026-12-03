-- Tests for main/growth.lua that the break law's own branches call for: thicknesses the law has no
-- formula for, balls and walls of very different mass, a break at the exact speed a wall needs, and
-- the config's gravity.
local growth = require("main.growth")
local fracture = require("main.fracture")
local t = require("test.harness")

local function finite(x) return x == x and x ~= math.huge and x ~= -math.huge end

local NAN = 0 / 0

-- A state with no gravity at all, so a speed stays what it was set to until a line is hit.
local function drifting(config)
	config.gravity, config.base_gravity = 0, 0
	-- A ball wider than the tunnel would touch the floor and the line at once, so the room holds it.
	config.gap = config.gap or (40 + 4 * (config.radius or 0))
	return growth.new(config)
end

-- Puts the ball just under the first unbroken line, moving at `v` toward it, and steps it exactly
-- through the hit. Returns the speed it hit with (`v`: nothing changes it on the way).
local function strike(s, v)
	local d = math.max(v * 1e-12, 1e-6)
	s.height = growth.line_contact(s) - d
	s.velocity, s.gravity_dir = v, 1
	growth.step(s, d / v * (1 + 1e-6))
	return v
end

local function super_ball(s, name)
	for _ = 1, growth.MAX_STACKS do growth.become(s, name) end
	return s
end

t.case("a wall with no usable thickness breaks for free, a huge one stays finite", function()
	-- Adversarial where: a zero, negative or NaN thickness in config.thickness reaches the break law as
	-- a number it has no formula for; a NaN energy would make the line neither break nor bounce.
	local rows = {
		{ "zero", 0 }, { "negative", -0.5 }, { "minus infinity", -math.huge }, { "nan", NAN },
	}
	for _, mat in ipairs({ "steel", "mythril" }) do
		for _, row in ipairs(rows) do
			local label = mat .. " " .. row[1]
			local s = drifting({ layout = { mat, "paper" }, thickness = { row[2] } })
			t.eq(growth.break_energy(s, 1), 0, label)
			t.eq(growth.strength(s, 1), 0, label)
			t.eq(growth.plug_mass(s, 1), 0, label)
			local hit = strike(s, 1e-3)
			t.eq(s.broken, 1, label)
			t.ok(finite(s.velocity) and s.velocity >= 0 and s.velocity <= hit * (1 + 1e-9), label .. ": left at " .. s.velocity)
		end
		local huge = growth.new({ layout = { mat }, thickness = { 1e6 } })
		local thick = growth.new({ layout = { mat }, thickness = { 3 } })
		t.ok(finite(growth.strength(huge, 1)), mat .. " 1e6 m strength " .. growth.strength(huge, 1))
		t.ok(growth.strength(huge, 1) > growth.strength(thick, 1), mat .. " 1e6 m not stronger than 3 m")
	end
end)

t.case("a thicker wall never needs less speed, across the half-diameter switch of the plug law", function()
	-- Adversarial where: a wall's energy and plug mass use different formulas below and above half the
	-- ball's diameter; a mismatch there makes a slightly thicker wall easier to break.
	local thicknesses = { 1e-3, 0.1, 0.2, 0.4999999, 0.5, 0.5000001, 1, 3 }
	local names = {}
	for name in pairs(fracture.MATERIALS) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do
		local last
		for _, th in ipairs(thicknesses) do
			local s = growth.new({ layout = { name }, thickness = { th } })
			local need = growth.strength(s, 1)
			t.ok(finite(need) and need > 0, name .. " at " .. th .. " m needs " .. need)
			t.ok(not last or need >= last, name .. " at " .. th .. " m needs " .. need .. " after " .. tostring(last))
			last = need
		end
	end
end)

t.case("a break never makes speed or energy, whatever the ball, its size and the plug it pushes", function()
	-- Adversarial where: the share of speed a break keeps is a ratio of masses; for a tiny ball behind a
	-- heavy plug, a huge ball, or a super ball hit under the plain strength, the ratio or its square root
	-- can leave a ball faster than it hit, or at a NaN or negative speed.
	local balls = {
		{ "rubber" }, { "iron" }, { "tungsten" }, { "diamond" },
		{ "super iron", "iron", true }, { "super tungsten", "tungsten", true }, { "super diamond", "diamond", true },
	}
	local walls = { { "paper" }, { "card" }, { "steel" }, { "steel", 3 } }
	local checked = 0
	for _, b in ipairs(balls) do
		for _, radius in ipairs({ 1e-3, 0.5, 1e6 }) do
			for _, w in ipairs(walls) do
				local name, thick = w[1], w[2] or fracture.MATERIALS[w[1]].thickness
				local probe = drifting({ ball = b[2] or b[1], radius = radius, layout = { name }, thickness = { thick } })
				if b[3] then super_ball(probe, b[2]) end
				local need, power = growth.strength(probe, 1), growth.power(probe)
				local factors = { 1, 1 + 1e-9, 1.5, 10 }
				if b[3] then factors[#factors + 1] = 1 / power * (1 + 1e-9) end
				for _, f in ipairs(factors) do
					local label = b[1] .. " r=" .. radius .. " " .. name .. "@" .. thick .. " x" .. f
					local s = drifting({ ball = b[2] or b[1], radius = radius, layout = { name, "paper" }, thickness = { thick } })
					if b[3] then super_ball(s, b[2]) end
					local hit = strike(s, need * f)
					checked = checked + 1
					t.eq(s.broken, 1, label)
					t.ok(finite(s.velocity), label .. ": velocity " .. tostring(s.velocity))
					t.ok(s.velocity >= 0 and s.velocity <= hit * (1 + 1e-9), label .. ": hit " .. hit .. ", left at " .. s.velocity)
					if b[1] ~= "diamond" and not b[3] then
						local m = growth.mass(s)
						local before = 0.5 * m * hit * hit
						local after = 0.5 * m * s.velocity * s.velocity
						t.ok(after <= before - fracture.energy(name, thick, 2 * s.radius) + 1e-9 * before, label .. ": kinetic energy " .. before .. " -> " .. after)
					end
				end
			end
		end
	end
	t.ok(checked >= 300, "only " .. checked .. " strikes")
end)

t.case("a ball left at zero speed by a break at exactly the speed a wall needs goes on to the next line", function()
	-- Adversarial where: a break at exactly the needed speed keeps sqrt(v^2 - need^2) = 0, so the ball
	-- leaves the line at rest; any special case for a zero speed could freeze it there.
	for _, mat in ipairs({ "card", "steel" }) do
		local s = growth.new({ layout = { mat, "paper", "paper", "paper" }, gravity = 0, base_gravity = 0 })
		strike(s, growth.strength(s, 1))
		t.eq(s.broken, 1, mat)
		t.eq(s.velocity, 0, mat)
		s.gravity, s.base_gravity = growth.DEFAULT_GRAVITY, growth.DEFAULT_GRAVITY
		for _ = 1, 600 do growth.step(s, 1 / 60) end
		t.eq(s.broken, 4, mat .. " froze after " .. s.broken .. " lines")
	end
end)

t.case("a ball at the speed of light still breaks each line it reaches, one metre apart", function()
	-- Adversarial where: a hit closer than the event search's resolution is dropped, so a ball at
	-- MAX_SPEED flies through unbroken lines. Faster speeds are clamped to the cap.
	for _, v in ipairs({ 1e7, growth.MAX_SPEED, 1e100 }) do
		local layout = { "paper", "paper", "paper", "paper", "paper" }
		local s = growth.new({ layout = layout })
		s.height, s.velocity, s.gravity_dir = growth.first_unbroken(s) - 1, v, 1
		growth.step(s, 1e-6)
		t.eq(s.broken, 5, "speed " .. v)
	end
end)

t.case("gravity set in the config is the starting gravity breaks never raise the ball above", function()
	-- Adversarial where: breaking a wall keeps gravity at no less than the starting gravity; if that
	-- floor is the default and not the config's gravity, a ball in weaker gravity jumps up to Earth's
	-- on its first break.
	local s = growth.new({ gravity = 3.7, layout = { "card", "card", "card" } })
	t.eq(s.base_gravity, 3.7)
	strike(s, growth.strength(s, 1) * 3)
	t.ok(s.broken >= 1, "nothing broke")
	t.ok(s.gravity <= 3.7, "gravity rose to " .. s.gravity)
end)

t.case("a line type name that is misspelled is refused and named", function()
	-- Adversarial where: a typo in a layout silently becoming some other line (or paper) would hide the
	-- mistake in a level; the error has to say which name is wrong.
	for _, name in ipairs({ "stell", "Steel", "paper " }) do
		local ok, err = pcall(growth.new, { layout = { "paper", name } })
		t.eq(ok, false, "'" .. name .. "'")
		t.ok(string.find(tostring(err), name, 1, true), "error does not name '" .. name .. "': " .. tostring(err))
	end
end)

return t.finish()
