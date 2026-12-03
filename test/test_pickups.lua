-- Tests for main/pickups.lua: items a big break leaves to be tapped.
local pickups = require("main.pickups")
local growth = require("main.growth")
local fracture = require("main.fracture")
local t = require("test.harness")

local function seeded(seed)
	local x = seed or 5
	return function()
		x = (x * 1103515245 + 12345) % 2147483648
		return x / 2147483648
	end
end

t.case("a break throws one item at most, two from a big block, and often none", function()
	t.eq(pickups.count(0), 0)
	t.eq(pickups.count(1), 1)
	t.eq(pickups.count(4), 2)
	local p = pickups.new(seeded(9))
	local none = 0
	for _ = 1, 400 do
		if pickups.drop(p, 480, 300, 1, "steel") == 0 then none = none + 1 end
		pickups.clear(p)
	end
	t.ok(none > 260 and none < 340, "dropped nothing " .. none .. " of 400 times")
end)

t.case("items fade away after their life", function()
	local p = pickups.new(seeded(9))
	while #p.list == 0 do pickups.drop(p, 480, 300, 2, "steel") end
	for _ = 1, math.ceil(pickups.LIFE * 60) + 5 do pickups.update(p, 1 / 60) end
	t.eq(#p.list, 0)
end)

t.case("a material drops only from walls that hold it: diamond only from diamond", function()
	local function seen(wall)
		local p = pickups.new(seeded(1))
		local labels = {}
		for _ = 1, 2000 do
			pickups.drop(p, 480, 300, 1, wall)
			for _, it in ipairs(p.list) do labels[(it.def.ball or it.def.kind):upper()] = true end
			pickups.clear(p)
		end
		return labels
	end
	for _, wall in ipairs({ "card", "wood", "brick", "stone", "steel", "obsidian", "titanium" }) do
		t.ok(not seen(wall).DIAMOND, wall .. " dropped diamond")
	end
	t.ok(seen("diamond").DIAMOND, "diamond walls never drop diamond")
	t.ok(not seen("card").IRON and not seen("card").TUNGSTEN, "card dropped a metal")
	t.ok(seen("steel").IRON and not seen("steel").TUNGSTEN)
	t.ok(seen("obsidian").TUNGSTEN)
end)

-- Adversarial where: the drop table keys tungsten and diamond only to real walls, so a fantasy tier or a card wall gets the wrong materials.
t.case("fantasy walls drop tungsten and diamond, a card wall drops neither", function()
	local function seen(wall)
		local p = pickups.new(seeded(1))
		local labels = {}
		for _ = 1, 4000 do
			pickups.drop(p, 480, 300, 1, wall)
			for _, it in ipairs(p.list) do labels[(it.def.ball or it.def.kind):upper()] = true end
			pickups.clear(p)
		end
		return labels
	end
	local fantasy = {}
	for name, mat in pairs(fracture.MATERIALS) do
		if mat.fantasy then fantasy[#fantasy + 1] = name end
	end
	table.sort(fantasy)
	t.ok(#fantasy >= 12, "fantasy tiers found: " .. #fantasy)
	for _, wall in ipairs(fantasy) do
		local labels = seen(wall)
		t.ok(labels.DIAMOND, wall .. " never dropped diamond")
		t.ok(labels.TUNGSTEN, wall .. " never dropped tungsten")
	end
	t.ok(seen("mythril").DIAMOND, "mythril never dropped diamond")
	local card = seen("card")
	t.ok(not card.DIAMOND and not card.TUNGSTEN, "a card wall dropped a rare material")
	t.ok(not seen("titanium").DIAMOND, "titanium dropped diamond")
end)

-- Adversarial where: the item multiplies the base instead of the current gravity, moves the base, or leaves a strength that never fades.
t.case("a STRONGER GRAVITY item doubles gravity's strength and it fades back to the base", function()
	local core
	for _, k in ipairs(pickups.KINDS) do
		t.ok(k.label ~= "GRAVITY +", "the old GRAVITY + item is still listed")
		if k.kind == "gravity" then core = k end
	end
	t.ok(core, "no gravity item")
	t.eq(pickups.preview(growth.new(), core), "STRONGER GRAVITY")
	-- Each row: the strength the ball has when it takes the item, and the one it ends up with.
	for _, start in ipairs({ growth.DEFAULT_GRAVITY, 15, 40 }) do
		local s = growth.new({ medium = growth.AIR })
		s.gravity = start
		pickups.apply(s, { def = core })
		t.eq(s.gravity, 2 * start, "from " .. start)
		t.eq(s.base_gravity, growth.DEFAULT_GRAVITY, "the base moved")
		growth.relax(s, growth.RELAX)
		local expected = growth.DEFAULT_GRAVITY + (2 * start - growth.DEFAULT_GRAVITY) / math.exp(1)
		t.ok(math.abs(s.gravity - expected) < 1e-9, "after one fade time: " .. s.gravity .. " vs " .. expected)
		growth.relax(s, 40 * growth.RELAX)
		t.ok(math.abs(s.gravity - growth.DEFAULT_GRAVITY) < 1e-9, "never faded back: " .. s.gravity)
	end
end)

t.case("an item's label shows what it would make of the ball", function()
	local s = growth.new()
	local by = {}
	for _, k in ipairs(pickups.KINDS) do by[(k.ball or k.kind):upper()] = k end
	t.eq(pickups.preview(s, by.DIAMOND), "DIAMOND BALL")
	t.eq(select(2, pickups.preview(s, by.DIAMOND)), false, "rubber turning into a material is no loss")
	growth.become(s, "diamond")
	t.eq(pickups.preview(s, by.DIAMOND), "DIAMOND BALL LV 2")
	-- Another material reads as itself alone, flagged as a warning: it replaces the ball.
	local label, warn = pickups.preview(s, by.IRON)
	t.eq(label, "IRON BALL: replaces yours")
	t.eq(warn, true)
	growth.become(s, "diamond")
	label, warn = pickups.preview(s, by.IRON)
	t.eq(label, "IRON BALL: replaces yours")
	t.eq(warn, true)
	growth.become(s, "diamond")
	growth.become(s, "diamond")
	for _ = 2, growth.MAX_STACKS do growth.become(s, "diamond") end
	t.eq(pickups.preview(s, by.DIAMOND), "DIAMOND BALL MAX")
	t.eq(pickups.preview(s, by.ELASTIC), "ELASTIC FLOOR")
end)

t.case("items burst out to both sides, slow down and stay on screen a while", function()
	local p = pickups.new(seeded(3))
	while #p.list < 2 do pickups.drop(p, 480, 300, 4, "obsidian") end
	local left, right = 0, 0
	for _, it in ipairs(p.list) do
		if it.vx < 0 then left = left + 1 else right = right + 1 end
	end
	t.ok(left > 0 and right > 0)
	for _ = 1, 60 do pickups.update(p, 1 / 60 * 0.4) end
	for _, it in ipairs(p.list) do
		t.ok(math.abs(it.x - 480) > 40, "did not move out")
		t.ok(it.x > 0 and it.x < 960 and it.y > 0 and it.y < 640, "off screen: " .. it.x .. "," .. it.y)
	end
end)

t.case("a tap on an item takes it; a tap elsewhere takes nothing", function()
	local p = pickups.new(seeded(4))
	while #p.list == 0 do pickups.drop(p, 480, 300, 1, "steel") end
	local it = p.list[1]
	p.list = { it }
	t.eq(pickups.take(p, it.x + 100, it.y), nil)
	t.eq(#p.list, 1)
	t.eq(pickups.take(p, it.x + 5, it.y - 5), it)
	t.eq(#p.list, 0)
end)

t.case("each item gives the ball what it holds", function()
	local s = growth.new({ medium = growth.AIR })
	local function give(def) pickups.apply(s, { def = def }) end
	local by = {}
	for _, k in ipairs(pickups.KINDS) do by[(k.ball or k.kind):upper()] = k end
	give(by.ELASTIC)
	t.eq(s.spring, 2)
	for _ = 1, 10 do give(by.ELASTIC) end
	t.eq(s.spring, growth.MAX_SPRING)
	local top = growth.top_speed(s)
	give(by.TUNGSTEN)
	t.eq(s.ball.name, "tungsten")
	give(by.DIAMOND)
	t.eq(s.ball.name, "diamond")
	t.ok(growth.top_speed(s) >= top, "an item lowered the top speed")
end)

t.case("items move with the world, and bad steps change nothing", function()
	local p = pickups.new(seeded(6))
	while #p.list == 0 do pickups.drop(p, 480, 300, 1, "steel") end
	local y = p.list[1].y
	pickups.shift(p, -50)
	t.eq(p.list[1].y, y - 50)
	pickups.shift(p, 0 / 0)
	pickups.update(p, 0 / 0)
	t.eq(p.list[1].y, y - 50)
end)

t.case("a SLOW-MO item stores seconds of slow motion for the player", function()
	local s = growth.new({ medium = growth.AIR })
	local player = { slow_store = 0 }
	local slow
	for _, k in ipairs(pickups.KINDS) do if k.kind == "slow" then slow = k end end
	t.ok(slow, "no SLOW-MO item")
	pickups.apply(s, { def = slow }, player)
	t.eq(player.slow_store, pickups.SLOW_SECONDS)
	pickups.apply(s, { def = slow })
	t.eq(player.slow_store, pickups.SLOW_SECONDS)
end)

t.case("a crate always drops, and drops rare items far more often than a wall", function()
	local function rare_share(wall)
		local seed = 5
		local p = pickups.new(function()
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end)
		local drops, rare = 0, 0
		for _ = 1, 2000 do
			local before = #p.list
			local n = pickups.drop(p, 0, 0, 1, wall)
			if wall == "crate" then t.eq(n, 1) end
			for k = before + 1, #p.list do
				drops = drops + 1
				if p.list[k].def.rarity ~= "common" then rare = rare + 1 end
			end
			p.list = {}
		end
		return rare / drops, drops
	end
	local crate = rare_share("crate")
	local wood = rare_share("wood")
	t.ok(crate > 1.5 * wood, "crate " .. crate .. " vs wood " .. wood)
end)

t.case("a crate can drop every ball material", function()
	for _, k in ipairs(pickups.KINDS) do
		if k.kind == "ball" then t.ok(k.from.crate, k.ball) end
	end
end)

t.case("no more than MAX_LIVE items fly at once, even from crates", function()
	local p = pickups.new(function() return 0 end)
	for _ = 1, 20 do pickups.drop(p, 0, 0, 8, "crate") end
	t.eq(#p.list, pickups.MAX_LIVE)
	t.eq(pickups.drop(p, 0, 0, 1, "crate"), 0)
	table.remove(p.list)
	t.eq(pickups.drop(p, 0, 0, 8, "crate"), 1)
end)

t.case("only an item that replaces a non-rubber ball is a warning", function()
	local by = {}
	for _, k in ipairs(pickups.KINDS) do by[(k.ball or k.kind):upper()] = k end
	local s = growth.new()
	for _, k in ipairs(pickups.KINDS) do t.eq(select(2, pickups.preview(s, k)), false, k.label .. " on rubber") end
	growth.become(s, "tungsten")
	t.eq(select(2, pickups.preview(s, by.TUNGSTEN)), false, "own material stacks")
	t.eq(select(2, pickups.preview(s, by.ELASTIC)), false, "non-material")
	t.eq(select(2, pickups.preview(s, by.DIAMOND)), true, "diamond replaces tungsten")
	t.eq((pickups.preview(s, by.DIAMOND)), "DIAMOND BALL: replaces yours")
end)

t.case("no item makes the ball bigger: it stays the size it is thrown at", function()
	for _, k in ipairs(pickups.KINDS) do t.ok(k.kind ~= "mass", "a bigger-ball item drops") end
end)

t.case("an elastic floor is a rare drop: under one break in ten that drops anything", function()
	for _, wall in ipairs({ "wood", "brick", "concrete", "glass", "card" }) do
		local p = pickups.new(seeded(11))
		local drops, elastic = 0, 0
		for _ = 1, 4000 do
			p.list = {}
			if pickups.drop(p, 0, 0, 1, wall) > 0 then
				drops = drops + 1
				if p.list[1].def.kind == "elastic" then elastic = elastic + 1 end
			end
		end
		t.ok(drops > 0, "no drops from " .. wall)
		t.ok(elastic / drops < 0.1, wall .. " drops elastic " .. elastic .. " of " .. drops)
		t.ok(elastic > 0, wall .. " never drops elastic")
	end
end)

t.case("two elastic floors are never in the air at once", function()
	local p = pickups.new(seeded(3))
	for _ = 1, 3000 do
		if #p.list >= pickups.MAX_LIVE then p.list = {} end
		pickups.drop(p, 0, 0, 6, "crate")
		local n = 0
		for _, it in ipairs(p.list) do if it.def.kind == "elastic" then n = n + 1 end end
		t.ok(n <= 1, "elastic items in the air: " .. n)
	end
end)

t.case("most challenges reward a new ball material, not an elastic floor", function()
	local challenge = require("main.challenge")
	local elastic = 0
	for _, r in ipairs(challenge.REWARDS) do if r.kind == "elastic" then elastic = elastic + 1 end end
	t.ok(elastic * 2 < #challenge.REWARDS, elastic .. " of " .. #challenge.REWARDS .. " rewards are elastic")
end)

t.case("at most a quarter of wall breaks drop an item, and two fly at once at most", function()
	local p = pickups.new(seeded(21))
	local drops = 0
	for _ = 1, 4000 do
		p.list = {}
		if pickups.drop(p, 0, 0, 1, "wood") > 0 then drops = drops + 1 end
	end
	t.ok(drops / 4000 <= 0.27, "share of breaks dropping: " .. drops / 4000)
	t.ok(drops > 0)
	p.list = {}
	for _ = 1, 50 do pickups.drop(p, 0, 0, 6, "crate") end
	t.ok(#p.list <= 2, "items in the air: " .. #p.list)
end)

return t.finish()
