-- Tests for main/breakfx.lua: material breaks and the screen's response.
--
-- Adversarial themes: a fracture material (fantasy tiers included) that spawns no break at all,
-- an impact threshold that sits one rank off the steel boundary, a block of walls that overruns
-- the focus and firework caps, and paper that is counted as a wall.
local breakfx = require("main.breakfx")
local fracture = require("main.fracture")
local fx = require("main.fx")
local t = require("test.harness")

local function seeded()
	local x = 99
	return function()
		x = (x * 1103515245 + 12345) % 2147483648
		return x / 2147483648
	end
end

local MAT = fracture.MATERIALS

-- Material names sorted by rank, so a failure names the same material every run.
local function names_by_rank()
	local names = {}
	for name in pairs(MAT) do names[#names + 1] = name end
	table.sort(names, function(a, b) return MAT[a].rank < MAT[b].rank end)
	return names
end

local function rank(name) return MAT[name].rank end

local function repeated(r, n)
	local list = {}
	for i = 1, n do list[i] = r end
	return list
end

t.case("every fracture material has a break of its own", function()
	-- Adversarial where: a fantasy tier (or a renamed material) that no branch of `play` handles
	-- spawns nothing, and a thin wall (1 row) or an off-screen floor (nil) takes a different path
	-- than a tall wall above a floor.
	local shapes = {
		{ rows = 8, floor = 40, label = "8 rows, floor on screen" },
		{ rows = 1, floor = nil, label = "1 row, floor off screen" },
	}
	local seen = {}
	for _, name in ipairs(names_by_rank()) do
		for _, s in ipairs(shapes) do
			local f = fx.new(seeded())
			breakfx.play(f, name, 420, 540, 300, s.rows, 0, s.floor)
			t.ok(#f.list > 0, name .. " spawns nothing with " .. s.label)
		end
		local f = fx.new(seeded())
		breakfx.play(f, name, 420, 540, 300, 8, 0, 40)
		local counts = { spark = 0, chunk = 0, ring = 0 }
		for _, p in ipairs(f.list) do counts[p.kind] = (counts[p.kind] or 0) + 1 end
		seen[counts.spark .. "/" .. counts.chunk .. "/" .. counts.ring] = true
	end
	local distinct = 0
	for _ in pairs(seen) do distinct = distinct + 1 end
	t.ok(distinct >= 8, "only " .. distinct .. " distinct breaks")
end)

t.case("paper breaks light: a few scraps, no chunks", function()
	-- Adversarial where: paper routed into the shatter path would throw chunks like a wall.
	local f = fx.new(seeded())
	breakfx.play(f, "paper", 420, 540, 300, 1, 0, nil)
	t.ok(#f.list > 0 and #f.list <= 5)
	for _, p in ipairs(f.list) do t.ok(p.kind ~= "chunk") end
end)

t.case("heavy materials fall harder than light ones", function()
	-- Adversarial where: every material sharing one gravity makes brick drift like card.
	local function g_of(name)
		local f = fx.new(seeded())
		breakfx.play(f, name, 420, 540, 300, 8, 0, 40)
		for _, p in ipairs(f.list) do if p.kind == "chunk" then return p.g end end
	end
	t.ok(g_of("brick") > g_of("card"))
	t.ok(g_of("stone") > g_of("glass"))
end)

t.case("chunks bounce off the floor when it is on screen", function()
	-- Adversarial where: the floor line dropped from the chunks, so they fall through it.
	local f = fx.new(seeded())
	breakfx.play(f, "steel", 420, 540, 60, 9, 0, 40)
	local grounded = 0
	for _, p in ipairs(f.list) do if p.kind == "chunk" and p.floor == 40 then grounded = grounded + 1 end end
	t.ok(grounded > 0)
end)

t.case("paper alone only shakes a little: no stop, no focus", function()
	-- Adversarial where: a huge paper count (or the paper rank passed as a wall) escalates into
	-- a wall's response.
	for _, count in ipairs({ 1, 10, 1000, 1e6 }) do
		local i = breakfx.impact({}, count)
		t.ok(i.shake > 0 and i.shake <= 0.06, "shake " .. i.shake .. " for " .. count)
		t.eq(i.hitstop, 0)
		t.eq(i.focus, 0)
		t.eq(i.fireworks, 0)
	end
	t.eq(breakfx.impact({}, 0).shake, 0)
	local as_wall = breakfx.impact({ rank("paper") }, 0)
	t.eq(as_wall.focus, 0)
	t.eq(as_wall.fireworks, 0)
end)

t.case("a light wall stops the world briefly but gets no focus", function()
	-- Adversarial where: the focus threshold set too low gives a card or a brick a slow-motion
	-- focus, or a light wall that shakes no more than paper.
	local paper_shake = breakfx.impact({}, 1e6).shake
	for _, name in ipairs({ "card", "glass", "crate", "wood", "brick", "concrete", "obsidian" }) do
		local i = breakfx.impact({ rank(name) }, 3)
		t.ok(i.hitstop > 0, name .. " has no hitstop")
		t.eq(i.focus, 0, name .. " focus")
		t.eq(i.fireworks, 0, name .. " fireworks")
		t.ok(i.shake > paper_shake, name .. " shakes no more than paper")
	end
end)

t.case("steel's rank and stronger get a focus of 1.75 to 3.5 s; one rank below does not", function()
	-- Adversarial where: the focus threshold off by one rank (the boundary is steel's rank), or a
	-- focus outside the allowed seconds for the strongest and the weakest focused wall.
	local below = breakfx.impact({ rank("steel") - 1 }, 0)
	t.eq(below.focus, 0, "one rank below steel")
	t.ok(below.hitstop > 0, "one rank below steel stops the world")

	local steel = breakfx.impact({ rank("steel") }, 0)
	t.ok(steel.focus >= 1.75 and steel.focus <= 3.5, "steel focus " .. steel.focus)
	t.eq(steel.hitstop, 0)
	for _, name in ipairs(names_by_rank()) do
		if rank(name) >= rank("steel") then
			local i = breakfx.impact({ rank(name) }, 0)
			t.ok(i.focus >= breakfx.FOCUS_MIN and i.focus <= breakfx.FOCUS_MAX, name .. " focus " .. i.focus)
			t.ok(i.shake > 0 and i.shake <= 1, name .. " shake " .. i.shake)
		end
	end
end)

t.case("a block of walls gets a focus; bigger blocks hold longer and shake harder, within the caps", function()
	-- Adversarial where: block size ignored (two light walls get no focus), no growth with the
	-- block, or focus, shake and fireworks overrunning their caps when many top walls break.
	-- Slow motion is for strong walls only: any number of light walls breaks at full speed.
	for _, name in ipairs({ "card", "wood", "glass", "brick", "concrete" }) do
		for _, n in ipairs({ 2, 3, 10 }) do
			t.eq(breakfx.impact(repeated(rank(name), n), 0).focus, 0, n .. " " .. name .. " walls slowed time")
		end
	end
	local top = rank("alchemical")
	local one, five = breakfx.impact({ rank("steel") }, 0), breakfx.impact(repeated(rank("steel"), 5), 0)
	t.ok(five.focus > one.focus, "five steel walls hold no longer than one")
	t.ok(five.shake > one.shake, "five steel walls shake no harder than one")
	for _, n in ipairs({ 10, 100 }) do
		local i = breakfx.impact(repeated(top, n), 0)
		t.ok(i.focus <= breakfx.FOCUS_MAX, n .. " top walls focus " .. i.focus)
		t.ok(i.shake <= 1, n .. " top walls shake " .. i.shake)
		t.ok(i.fireworks > 0 and i.fireworks <= 6, n .. " top walls fireworks " .. i.fireworks)
	end
end)

t.case("every fantasy tier gets fireworks, and a block of three light walls too", function()
	-- Adversarial where: the firework threshold left on the old force scale, so a high rank
	-- (a fantasy tier) falls below it; or the block rule (3 walls) lost.
	local fantasy = 0
	for _, name in ipairs(names_by_rank()) do
		if MAT[name].fantasy then
			fantasy = fantasy + 1
			local i = breakfx.impact({ rank(name) }, 0)
			t.ok(i.fireworks > 0, name .. " launches no fireworks")
			t.ok(i.fireworks <= 6, name .. " fireworks " .. i.fireworks)
		end
	end
	t.ok(fantasy >= 12, "only " .. fantasy .. " fantasy tiers found")
	local light = rank("card")
	t.eq(breakfx.impact({ light, light }, 0).fireworks, 0)
	t.ok(breakfx.impact({ light, light, light }, 0).fireworks > 0)
end)

return t.finish()
