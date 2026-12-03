-- Tests for the levels below zero (SPEC-008): every level above stands on
-- the same thick concrete floor, which only a ball as fast and heavy as the
-- one of level 4 or so breaks; breaking it and falling through ends the level
-- into level -1, and each level below leads on to the next one down.
local growth = require("main.growth")
local levels = require("main.levels")
local run = require("main.run")
local t = require("test.harness")

-- Strongest wall energy among a tunnel's stopping walls.
local function strongest(n, tn)
	local e = 0
	for _, st in ipairs(levels.get(n).tunnels[tn].stops) do
		if type(st) == "table" and st.energy and st.energy > e then e = st.energy end
	end
	return e
end

t.case("negative level numbers are levels below the floor", function()
	t.eq(levels.level_number(-1), -1)
	t.eq(levels.level_number(-3), -3)
	t.eq(levels.level_number(-2.5), -2)
	t.eq(levels.level_number(0), 1)
	t.eq(levels.level_number(0.5), 1)
	t.eq(levels.level_number(2.7), 2)
end)

-- The ball the bot plays level n with: the ball the level is sized for.
local function sized(n)
	local b = levels.expected_ball(n)
	return b.name ~= "rubber" and { ball = b.name, stacks = b.stacks } or nil
end

t.case("every level above stands on the same thick concrete floor", function()
	t.ok(levels.FLOOR_THICKNESS >= 0.12, "the floor is " .. levels.FLOOR_THICKNESS .. " m")
	for _, n in ipairs({ 1, 2, 3, 4, 8, 30 }) do
		for tn = 1, 3 do
			local names, thick = levels.below(n, tn)
			t.eq(#names, 1)
			t.eq(names[1], "concrete")
			t.eq(thick[-1], levels.FLOOR_THICKNESS)
		end
	end
	t.eq(levels.below(-1, 1), nil)
end)

t.case("the floor is stronger than every wall of the house", function()
	local s = run.new(1).state
	for i = 1, #s.layout do
		t.ok(growth.strength(s, -1) > growth.strength(s, i), "line " .. i .. " is as strong as the floor")
	end
end)

t.case("pumping levels 1 to 3 with the ball they are sized for never breaks the floor", function()
	for n = 1, 3 do
		local time, _, r = run.simulate(n, 1 / 120, 3000, nil, nil, sized(n))
		t.ok(time, "level " .. n .. " not cleared")
		t.eq(r.next_level, n + 1, "level " .. n .. " broke its floor")
		if n <= levels.LAST_PLAIN then t.eq(r.state.wear[-1], nil, "the rubber ball cracked the floor") end
	end
end)

t.case("the ball of level 5 breaks the floor by pumping", function()
	local time, _, r = run.simulate(5, 1 / 120, 3000, nil, nil, sized(5))
	t.ok(time, "level 5 not finished")
	t.eq(r.next_level, -1, "the floor should give way")
end)

t.case("levels below are built like the levels above, with their own layouts", function()
	for k = 1, 3 do
		local n = -k
		t.eq(levels.tunnel_count(n), 3)
		for tn = 1, 3 do
			local names = levels.layout(n, tn)
			t.ok(#names > 10, "level " .. n .. " tunnel " .. tn .. " has " .. #names .. " lines")
			for _, name in ipairs(names) do t.ok(growth.TYPE_BY_NAME[name], "unknown " .. name) end
		end
	end
	local a, b = levels.layout(-1, 1), levels.layout(2, 1)
	local same = #a == #b
	if same then for i = 1, #a do if a[i] ~= b[i] then same = false end end end
	t.ok(not same, "level -1 copies level 2")
end)

t.case("breaking the floor and falling through ends the level into level -1", function()
	local r = run.new(4)
	local s = r.state
	s.height = growth.floor_contact(s) + 1e-6
	s.gravity_dir = -1
	s.velocity = -growth.strength(s, -1) * 1.2
	for _ = 1, 600 do
		run.step(r, 1 / 60)
		if r.done then break end
	end
	t.eq(s.broken_below, 1)
	t.ok(r.done, "the level should end below the floor")
	t.eq(r.next_level, -1)
	t.ok(r.exit.velocity > 0, "the ball enters level -1 moving into it")
	t.eq(r.exit.gravity_dir, 1, "gravity keeps pointing into the depths")
end)

t.case("clearing a level above leads up, clearing a level below leads down", function()
	local function clear(n)
		local r = run.new(n)
		r.tunnel = levels.tunnel_count(n)
		r.state = growth.new({ layout = { "paper" } })
		local s = r.state
		s.broken = 1
		s.height = growth.first_unbroken(s) + run.EXIT_LINES
		s.velocity = 10
		s.gravity_dir = 1
		run.step(r, 1 / 60)
		t.ok(r.done, "level " .. n .. " should be clear")
		return r
	end
	t.eq(clear(1).next_level, 2)
	t.eq(clear(5).next_level, 6)
	t.eq(clear(-1).next_level, -2)
	t.eq(clear(-4).next_level, -5)
end)

t.case("a level below starts the ball moving into it with what it carried", function()
	local carry = { velocity = 40, gravity_dir = 1, spring = 2, ball = "rubber" }
	local r = run.new(-1, nil, carry)
	local s = r.state
	t.eq(s.velocity, 40)
	t.eq(s.gravity_dir, 1)
	t.eq(s.spring, 2)
	t.eq(growth.strength(s, -1), math.huge, "the way back up stays shut")
end)

t.case("the pumping bot clears level -1", function()
	local b = levels.expected_ball(-1)
	local time = run.simulate(-1, 1 / 120, 3000, nil, nil, { ball = b.name, stacks = b.stacks })
	t.ok(time, "level -1 not cleared")
end)

return t.finish()
