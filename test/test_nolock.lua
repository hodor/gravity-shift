-- No level locks the player: every wall a level holds is one a ball pumped
-- against it breaks, and holding gravity up never clears a tunnel.
local growth = require("main.growth")
local levels = require("main.levels")
local design = require("tools.design")
local t = require("test.harness")

local SAMPLE = {}
for n = 1, 12 do SAMPLE[#SAMPLE + 1] = n end
for _, n in ipairs({ 16, 20, 30, 39, 40, 41, 50, 65, 80, 100 }) do SAMPLE[#SAMPLE + 1] = n end

-- Calls fn(n, tn, layout, ball, entry, walk) for each tunnel of the sampled
-- levels, the ball being the one the level is sized for, `entry` the speed
-- it enters with and `walk` the perfectly pumped play of the tunnel.
local function each_tunnel(fn)
	for _, n in ipairs(SAMPLE) do
		local ball = levels.expected_ball(n)
		local v = levels.entry_speed(n)
		for tn = 1, levels.tunnel_count(n) do
			local names, thick = levels.layout(n, tn)
			local layout = { names = names, thick = thick, medium = levels.medium(n, tn), zones = levels.zones(n, tn, names) }
			local res = design.walk(layout, ball, v, 0, levels.CROSS_BUDGET)
			fn(n, tn, layout, ball, v, res)
			v = res.exit and res.exit.speed or v
		end
	end
end

t.case("perfect pumping breaks every wall of the sampled levels and the ball leaves every tunnel", function()
	-- Adversarial where: a wall sized past what any pumped ball reaches, or a
	-- medium that holds the ball back from the wall for good, ends the run.
	local checked = 0
	each_tunnel(function(n, tn, _, _, _, res)
		t.ok(not res.stuck, string.format("level %d tunnel %d: pumping gave up", n, tn))
		t.ok(res.exit, string.format("level %d tunnel %d: the ball never left the tunnel", n, tn))
		checked = checked + 1
	end)
	t.ok(checked >= 60, "only " .. checked .. " tunnels checked")
end)

t.case("holding gravity up from the entry never clears a tunnel of the sampled levels", function()
	-- Adversarial where: a tunnel whose walls a ball held up breaks one after
	-- another, so no pumping is ever asked of the player.
	each_tunnel(function(n, tn, layout, ball, v)
		local ctx = { ball = ball, medium = layout.medium, zones = layout.zones }
		local f = design.flight(ctx, 0, v, layout.names, layout.thick, growth.DEFAULT_GAP)
		t.ok(f.stop ~= "exit", string.format("level %d tunnel %d: the held ball left through the last line", n, tn))
		t.ok(f.broken < #layout.names, string.format("level %d tunnel %d: the held ball broke every line", n, tn))
	end)
end)

-- The challenge reward makes the ball iron early in level 1: levels 1 and 2
-- are built for the rubber ball it replaces, the levels from 3 on for iron.
t.case("an iron ball held up never clears a tunnel of levels 3 and 4, and is stopped by a wall within 80 m", function()
	-- Adversarial where: walls a pumped rubber ball just breaks that a 44 kg
	-- iron ball flies through one after another, so the levels end on a
	-- single held shift once the ball is iron.
	local iron = { name = "iron", stacks = 1, radius = growth.BASE_RADIUS }
	for n = 3, 4 do
		local v = levels.entry_speed(n)
		for tn = 1, levels.tunnel_count(n) do
			local names, thick = levels.layout(n, tn)
			local layout = { names = names, thick = thick, medium = levels.medium(n, tn), zones = levels.zones(n, tn, names) }
			local ctx = { ball = iron, medium = layout.medium, zones = layout.zones }
			local f = design.flight(ctx, 0, v, names, thick, growth.DEFAULT_GAP)
			t.ok(f.stop ~= "exit", string.format("level %d tunnel %d: the held iron ball left through the last line", n, tn))
			local res = design.walk(layout, iron, v, 0, levels.CROSS_BUDGET)
			t.ok(not res.stuck, string.format("level %d tunnel %d: pumping iron gave up", n, tn))
			for i, s in ipairs(res.stops) do
				t.ok(s.since <= 80, string.format("level %d tunnel %d: iron flew %.0f m before stop %d", n, tn, s.since, i))
			end
			v = res.exit and res.exit.speed or v
		end
	end
end)

return t.finish()
