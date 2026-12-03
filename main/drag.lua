-- Exact motion in one dimension under constant gravity g and quadratic drag
-- (deceleration k * v^2 against the motion), for a ball moving at speed s.
--
-- "Along" means gravity points the way the ball moves: the speed closes in
-- on the terminal speed w = sqrt(g / k) from below or from above. "Against"
-- means gravity points the other way: the ball slows until it stops.
--
-- With tau = g * t / w and z = s / w, the closed forms are
--   along:   speed = (s + w tanh tau) / (1 + z tanh tau)
--            distance = ln(cosh tau + z sinh tau) / k
--   against: speed = (s - w tan tau) / (1 + z tan tau), until it stops at
--            tau = atan z
--            distance = ln(cos tau + z sin tau) / k
-- and over a distance x the square of the speed is
--   along:   w^2 + (s^2 - w^2) e^(-2kx)
--   against: (s^2 + w^2) e^(-2kx) - w^2
-- k must be above 0; with no drag the caller uses plain constant acceleration.
local M = {}

local function ln_cosh_plus(tau, z)
	-- ln(cosh tau + z sinh tau), without overflow for large tau.
	if tau > 20 then
		return tau + math.log((1 + z) / 2 + (1 - z) / 2 * math.exp(-2 * tau))
	end
	return math.log(math.cosh(tau) + z * math.sinh(tau))
end

-- The terminal speed.
function M.terminal(g, k)
	return math.sqrt(g / k)
end

-- Speed and distance after t seconds with gravity along the motion.
function M.along_after(s, g, k, t)
	local w = math.sqrt(g / k)
	local tau = g * t / w
	local th = math.tanh(tau)
	local z = s / w
	return (s + w * th) / (1 + z * th), ln_cosh_plus(tau, z) / k
end

-- Seconds and arrival speed to cover distance x with gravity along the motion.
function M.along_time_to(s, g, k, x)
	local w = math.sqrt(g / k)
	local s1 = math.sqrt(w * w + (s * s - w * w) * math.exp(-2 * k * x))
	return (w / g) * (math.log((w + s1) / (w + s)) + k * x), s1
end

-- Seconds and distance until the ball stops, with gravity against the motion.
function M.against_stop(s, g, k)
	local w = math.sqrt(g / k)
	return (w / g) * math.atan(s / w), math.log(1 + (s / w) ^ 2) / (2 * k)
end

-- Speed and distance after t seconds with gravity against the motion; t
-- must not pass the stop.
function M.against_after(s, g, k, t)
	local w = math.sqrt(g / k)
	local tau = g * t / w
	local z = s / w
	local tn = math.tan(tau)
	return math.max(0, (s - w * tn) / (1 + z * tn)), math.log(math.cos(tau) + z * math.sin(tau)) / k
end

-- Seconds and arrival speed to cover distance x with gravity against the
-- motion, or nil when the ball stops first.
function M.against_time_to(s, g, k, x)
	local w = math.sqrt(g / k)
	local s1sq = (s * s + w * w) * math.exp(-2 * k * x) - w * w
	if s1sq < 0 then return nil end
	local s1 = math.sqrt(s1sq)
	return (w / g) * (math.atan(s / w) - math.atan(s1 / w)), s1
end

return M
