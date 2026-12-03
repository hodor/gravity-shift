-- Tests for main/drag.lua: closed forms checked against a fine numerical
-- integration of dv/dt = +-g - k v^2.
local drag = require("main.drag")
local t = require("test.harness")

-- Integrates speed and distance for `seconds` with tiny RK4 steps. sign is 1
-- for gravity along the motion, -1 against it.
local function integrate(s, g, k, sign, seconds)
	local n = 20000
	local h = seconds / n
	local v, x = s, 0
	local function f(u) return sign * g - k * u * u end
	for _ = 1, n do
		local k1 = f(v)
		local k2 = f(v + h * k1 / 2)
		local k3 = f(v + h * k2 / 2)
		local k4 = f(v + h * k3)
		local dv = h * (k1 + 2 * k2 + 2 * k3 + k4) / 6
		x = x + h * (v + dv / 2)
		v = v + dv
	end
	return v, x
end

local function near(a, b, tol, msg)
	t.ok(math.abs(a - b) <= tol * math.max(1, math.abs(b)), (msg or "") .. " " .. a .. " vs " .. b)
end

t.case("along: speed and distance match integration, from below and above the terminal speed", function()
	local g, k = 48, 4e-4
	for _, s in ipairs({ 0, 50, 300, 346, 900, 3000 }) do
		local v1, x1 = drag.along_after(s, g, k, 1.3)
		local v2, x2 = integrate(s, g, k, 1, 1.3)
		near(v1, v2, 1e-6, "speed from " .. s)
		near(x1, x2, 1e-5, "distance from " .. s)
	end
end)

t.case("against: speed and distance match integration until the stop", function()
	local g, k = 48, 4e-4
	for _, s in ipairs({ 30, 300, 2000 }) do
		local t_stop = drag.against_stop(s, g, k)
		local v1, x1 = drag.against_after(s, g, k, t_stop * 0.8)
		local v2, x2 = integrate(s, g, k, -1, t_stop * 0.8)
		near(v1, v2, 1e-5, "speed from " .. s)
		near(x1, x2, 1e-5, "distance from " .. s)
	end
end)

t.case("the stop height is ln(1 + s^2 / w^2) / 2k, and matches running to the stop", function()
	local g, k = 48, 4e-4
	local s = 500
	local t_stop, x_stop = drag.against_stop(s, g, k)
	local w = drag.terminal(g, k)
	near(x_stop, math.log(1 + s * s / (w * w)) / (2 * k), 1e-12)
	local v, x = drag.against_after(s, g, k, t_stop)
	t.ok(v < 1e-6, "still moving " .. v)
	near(x, x_stop, 1e-9)
	-- Without drag it would climb s^2 / 2g; drag makes it less.
	t.ok(x_stop < s * s / (2 * g))
end)

t.case("time to a distance inverts the motion, both ways", function()
	local g, k = 48, 4e-4
	for _, s in ipairs({ 0, 120, 800 }) do
		local tt, s1 = drag.along_time_to(s, g, k, 75)
		local v, x = drag.along_after(s, g, k, tt)
		near(x, 75, 1e-9, "along distance")
		near(v, s1, 1e-9, "along speed")
	end
	local tt, s1 = drag.against_time_to(800, g, k, 75)
	local v, x = drag.against_after(800, g, k, tt)
	near(x, 75, 1e-9, "against distance")
	near(v, s1, 1e-9, "against speed")
	t.eq(drag.against_time_to(20, g, k, 75), nil)
end)

t.case("speed along gravity closes in on the terminal speed and never passes it", function()
	local g, k = 48, 4e-4
	local w = drag.terminal(g, k)
	for _, s in ipairs({ 0, w * 0.5, w * 2, w * 50 }) do
		local v = drag.along_after(s, g, k, 100)
		near(v, w, 1e-9, "from " .. s)
	end
	local below = drag.along_after(0, g, k, 3)
	t.ok(below < w)
	local above = drag.along_after(w * 3, g, k, 3)
	t.ok(above > w)
end)

t.case("results stay finite for long times and huge speeds", function()
	local g, k = 48, 4e-4
	local v, x = drag.along_after(1e12, g, k, 1e4)
	t.ok(v == v and x == x and x < math.huge, "along " .. v .. " " .. x)
	local tt, xs = drag.against_stop(1e12, g, k)
	t.ok(tt == tt and xs == xs and xs < math.huge)
end)

return t.finish()
