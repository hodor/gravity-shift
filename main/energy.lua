-- The energy of the ball's hit and a familiar thing, real or imagined, that
-- carries about as much energy.
--
-- One line is one metre, so a speed in lines/s is in m/s, and the ball's
-- mass is its density times the volume of a sphere of its radius. The
-- energy is 1/2 m v^2 in joules. REFERENCES (main/energy_refs.lua) lists
-- energies smallest first, densely enough that a ball's energy is shown as
-- the single entry nearest to it on a log scale.
local M = {}

M.REFERENCES = require("main.energy_refs")

-- Mass of the ball in kg.
function M.mass(density, radius)
	return density * 4 / 3 * math.pi * radius ^ 3
end

-- Kinetic energy in joules of a ball of `density` (kg/m^3) and `radius`
-- (m) at `speed` (m/s).
function M.joules(density, radius, speed)
	speed = math.abs(speed or 0)
	if not (speed == speed) then return 0 end
	return 0.5 * M.mass(density, radius) * speed * speed
end

-- The entry nearest to `j` joules on a log scale (index, entry), or nil for
-- an energy that is zero, negative or not a number. Past either end of the
-- table the end entry is returned.
function M.nearest(j)
	if not (j == j) or j <= 0 then return nil end
	local refs = M.REFERENCES
	if j <= refs[1][1] then return 1, refs[1] end
	if j >= refs[#refs][1] then return #refs, refs[#refs] end
	local lo, hi = 1, #refs
	while hi - lo > 1 do
		local mid = math.floor((lo + hi) / 2)
		if refs[mid][1] <= j then lo = mid else hi = mid end
	end
	-- j lies between lo and hi: the closer in log terms wins.
	if math.log(j) - math.log(refs[lo][1]) > math.log(refs[hi][1]) - math.log(j) then return hi, refs[hi] end
	return lo, refs[lo]
end

-- Short text for the energy of a hit of `j` joules: "HIT ENERGY: same as a
-- home-run baseball", or "" for no energy.
function M.describe(j)
	local _, r = M.nearest(j)
	if not r then return "" end
	return "HIT ENERGY: same as " .. r[2]
end

-- True once the ball has bounced off a wall or broken a line, the point from
-- which a comparison of its hit energy tells the player something.
function M.has_hit(hits, broken)
	return (hits or 0) > 0 or (broken or 0) > 0
end

return M
