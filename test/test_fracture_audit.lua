-- Tests for the break-energy fixes of main/fracture.lua: the ball's diameter and the span factor.
local fracture = require("main.fracture")
local t = require("test.harness")

local function close(actual, expected, tol, msg)
	t.ok(math.abs(actual - expected) <= tol * math.abs(expected),
		(msg and (msg .. ": ") or "") .. "expected " .. expected .. ", got " .. actual)
end

t.case("flexure walls scale linearly with the span: glass, wood and crate carry 4 / 6.7", function()
	close(fracture.energy("glass", 0.006), 42 * 4 / 6.7, 1e-9)
	close(fracture.energy("wood", 0.038), 4.2e3 * 4 / 6.7, 1e-9)
	close(fracture.energy("crate", 0.015), 60 * 4 / 6.7, 1e-9)
end)

t.case("a plug wall's energy takes the ball's diameter in the chord", function()
	local m = fracture.MATERIALS.steel
	local d, th = 0.22, 0.05
	close(fracture.energy("steel", th, d), math.pi * m.tau * th ^ 2.5 * math.sqrt(d - th), 1e-12)
end)

t.case("a plug wall thicker than half the ball takes the full diameter", function()
	local m = fracture.MATERIALS.brick
	local d, th = 0.22, 0.2
	close(fracture.energy("brick", th, d), math.pi / 2 * d * th * th * m.tau, 1e-12)
end)

t.case("without a diameter the reference ball of 1 m is used", function()
	for _, name in ipairs({ "steel", "concrete", "glass", "paper" }) do
		t.eq(fracture.energy(name, 0.05), fracture.energy(name, 0.05, 1))
	end
end)

t.case("a perforation wall's energy scales with the ball's diameter to the power 3 minus its exponent", function()
	local m = fracture.MATERIALS.concrete
	local e1 = fracture.energy("concrete", 0.3, 1)
	close(fracture.energy("concrete", 0.3, 0.22), e1 * 0.22 ^ (3 - m.a), 1e-12)
	close(fracture.energy("stone", 0.3, 0.5), fracture.energy("stone", 0.3, 1) * 0.5 ^ (3 - fracture.MATERIALS.stone.a), 1e-12)
end)

t.case("a flexure or puncture wall does not depend on the ball's diameter", function()
	for _, name in ipairs({ "glass", "wood", "crate", "card", "paper" }) do
		local th = fracture.MATERIALS[name].thickness
		t.eq(fracture.energy(name, th, 0.22), fracture.energy(name, th, 1))
	end
end)

t.case("thickness_for inverts the energy at the ball's diameter", function()
	for _, name in ipairs({ "steel", "concrete", "glass" }) do
		local th = fracture.thickness_for(name, fracture.energy(name, 0.05, 0.22), 0.22)
		close(th, 0.05, 0.06, name)
	end
end)

return t.finish()
