-- Tests for main/heat.lua: the ball's temperature and glow.
local heat = require("main.heat")
local t = require("test.harness")

local AIR = 1.225

local function settle(v, rho, r, seconds)
	local h = heat.new()
	for _ = 1, math.floor(seconds * 60) do heat.update(h, 1 / 60, v, rho, r) end
	return h
end

t.case("a 1 m ball in sea-level air glows near 1060 m/s and rubber burns near 750 m/s, with the recovery ceiling", function()
	local function speed_for(T)
		local lo, hi = 1, 1e5
		for _ = 1, 80 do
			local m = (lo + hi) / 2
			if heat.equilibrium(m, AIR, 0.5) < T then lo = m else hi = m end
		end
		return lo
	end
	t.ok(math.abs(speed_for(heat.DRAPER) - 1058) < 40, "Draper at " .. speed_for(heat.DRAPER))
	t.ok(math.abs(speed_for(550) - 751) < 40, "rubber at " .. speed_for(550))
end)

t.case("the ball never passes the recovery temperature", function()
	for _, v in ipairs({ 50, 300, 1000, 3000, 1e4, 1e6 }) do
		for _, r in ipairs({ 0.01, 0.5, 5 }) do
			local eq = heat.equilibrium(v, AIR, r)
			t.ok(eq >= heat.AMBIENT and eq <= heat.recovery(v) + 1e-6, v .. " m/s r " .. r .. ": " .. eq)
		end
	end
	t.eq(heat.equilibrium(0, AIR, 0.5), heat.AMBIENT)
end)

t.case("faster, denser and smaller all mean hotter", function()
	t.ok(heat.equilibrium(800, AIR, 0.5) > heat.equilibrium(400, AIR, 0.5))
	t.ok(heat.equilibrium(800, AIR, 0.5) > heat.equilibrium(800, AIR / 10, 0.5))
	t.ok(heat.equilibrium(800, AIR, 0.2) > heat.equilibrium(800, AIR, 2))
	t.eq(heat.equilibrium(800, 0, 0.5), heat.AMBIENT)
end)

t.case("the temperature closes in on the equilibrium over a few seconds and stays there", function()
	local eq = heat.equilibrium(1000, AIR, 0.5)
	local h = settle(1000, AIR, 0.5, 20)
	t.ok(math.abs(h.t - eq) < 1, "settled at " .. h.t .. ", equilibrium " .. eq)
	local quick = settle(1000, AIR, 0.5, heat.TAU)
	t.ok(quick.t > heat.AMBIENT + 0.5 * (eq - heat.AMBIENT), "too slow: " .. quick.t)
end)

t.case("a slow ball cools back down", function()
	local h = settle(1500, AIR, 0.5, 5)
	local hot = h.t
	for _ = 1, 600 do heat.update(h, 1 / 60, 10, AIR, 0.5) end
	t.ok(h.t < hot * 0.5, "still at " .. h.t)
end)

t.case("water quenches a hot ball fast, with steam once", function()
	local h = settle(1500, AIR, 0.5, 5)
	local steam = heat.update(h, 1 / 60, 1500, 1000, 0.5)
	t.eq(steam, true)
	t.eq(heat.update(h, 1 / 60, 1500, 1000, 0.5), false)
	for _ = 1, 60 do heat.update(h, 1 / 60, 1500, 1000, 0.5) end
	t.ok(h.t < 400, "not quenched: " .. h.t)
end)

t.case("glow is 0 below the Draper point and rises to 1", function()
	t.eq(heat.glow({ t = 700 }), 0)
	t.ok(heat.glow({ t = 1200 }) > 0)
	t.eq(heat.glow({ t = 9000 }), 1)
end)

t.case("glow colour runs from red through yellow to white", function()
	local r1, g1, b1 = heat.color(900)
	local r2, g2, b2 = heat.color(1800)
	local r3, g3, b3 = heat.color(4000)
	t.ok(r1 > g1 and g1 < g2 and g2 < g3, "not red to yellow to white")
	t.ok(b3 > 0.85)
end)

t.case("bad input stays finite", function()
	local h = heat.new()
	heat.update(h, 1 / 60, 0 / 0, AIR, 0.5)
	heat.update(h, 1 / 60, math.huge, AIR, 0.5)
	heat.update(h, 0 / 0, 100, AIR, 0.5)
	t.ok(h.t == h.t and h.t < math.huge, "t " .. h.t)
end)

t.case("a ball hot enough sets oil on fire, and burning oil keeps it hot", function()
	local h = heat.new()
	h.t = 900
	local oil = { kind = "oil" }
	local steam, ignited = heat.update(h, 1 / 60, 100, 900, 0.5, oil)
	t.eq(ignited, true)
	t.eq(oil.burning, true)
	t.eq(steam, false)
	for _ = 1, 600 do heat.update(h, 1 / 60, 10, 900, 0.5, oil) end
	t.ok(h.t > 1200 and h.t <= heat.FLAME, "temperature " .. h.t)
	local _, again = heat.update(h, 1 / 60, 10, 900, 0.5, oil)
	t.eq(again, false)
end)

t.case("a cool ball in oil is quenched like in water and lights nothing", function()
	local h = heat.new()
	h.t = 500
	local oil = { kind = "oil" }
	local _, ignited = heat.update(h, 1, 10, 900, 0.5, oil)
	t.ok(not ignited and not oil.burning)
	t.ok(h.t < 300)
end)

t.case("a burning oil zone heats even a cold ball that enters later", function()
	local h = heat.new()
	local oil = { kind = "oil", burning = true }
	for _ = 1, 120 do heat.update(h, 1 / 60, 10, 900, 0.5, oil) end
	t.ok(h.t > 1000, "temperature " .. h.t)
end)

t.case("water and honey never catch fire", function()
	for _, kind in ipairs({ "water", "honey" }) do
		local h = heat.new()
		h.t = 3000
		local z = { kind = kind }
		local steam, ignited = heat.update(h, 1 / 60, 10, 1000, 0.5, z)
		t.eq(steam, true)
		t.ok(not ignited and not z.burning)
	end
end)

t.case("rubber emits at 0.9 and a material without an entry at the default emissivity", function()
	t.eq(heat.emissivity("rubber"), 0.9)
	t.eq(heat.emissivity("iron"), heat.EPS)
	t.eq(heat.emissivity(nil), heat.EPS)
end)

t.case("a higher emissivity settles the ball cooler", function()
	local cool = heat.equilibrium(900, AIR, 0.11, 0.9)
	local warm = heat.equilibrium(900, AIR, 0.11, 0.3)
	t.ok(cool < warm, cool .. " vs " .. warm)
	t.eq(heat.equilibrium(900, AIR, 0.11), heat.equilibrium(900, AIR, 0.11, heat.EPS))
end)

t.case("update settles toward the equilibrium of the emissivity it is given", function()
	local h = heat.new()
	for _ = 1, 600 do heat.update(h, 1 / 60, 900, AIR, 0.11, nil, 0.3) end
	local want = heat.equilibrium(900, AIR, 0.11, 0.3)
	t.ok(math.abs(h.t - want) < 1, h.t .. " vs " .. want)
end)

return t.finish()
