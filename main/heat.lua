-- The ball's temperature, heated by flying fast through a gas and cooled by
-- radiating, and the colour it glows at.
--
-- Heating at the ball's nose follows the Sutton-Graves law,
-- q = K * sqrt(rho / r) * v^3 W/m^2 (rho the gas density in kg/m^3, r the
-- ball's radius in m, v its speed in m/s; one line is one metre). The ball
-- settles where radiation balances it: eps * sigma * (T^4 - T_air^4) = q,
-- with q falling to zero as the ball nears the recovery temperature.
-- Its temperature moves toward that balance with a time constant of TAU
-- seconds heating and TAU_COOL cooling, far quicker than a real ball, so a
-- smash heats it while it is on screen. In water (a dense medium) the ball
-- is quenched toward the water's temperature in QUENCH seconds.
--
-- Oil burns: a ball at or above OIL_IGNITE (the autoignition point of
-- mineral oil, about 300 C) sets an oil zone on fire. Burning oil heats the
-- ball toward FLAME instead of quenching it, so a burning ball stays on fire
-- through it.
local M = {}

M.K = 1.7415e-4      -- Sutton-Graves constant for air, kg^0.5 / m
M.SIGMA = 5.670e-8   -- Stefan-Boltzmann constant, W / (m^2 K^4)
M.EPS = 0.8          -- emissivity of a ball with no entry in EMISSIVITY
-- Emissivity of the balls that have a measured value: vulcanised rubber radiates at 0.9.
M.EMISSIVITY = { rubber = 0.9 }
M.AMBIENT = 288      -- K, the air and water around the ball
M.DRAPER = 798       -- K, where solids start to glow visibly
-- Game values: the ball's temperature responds in seconds so a smash is seen
-- on screen; a real ball takes minutes.
M.TAU = 1.5          -- seconds to close most of the gap while heating
M.TAU_COOL = 2.5     -- seconds to close most of the gap while cooling
M.QUENCH = 0.25      -- seconds to cool in water (a game value)
M.LIQUID = 100       -- kg/m^3: a medium this dense is a liquid, which quenches
M.OIL_IGNITE = 573   -- K, where hot oil catches fire on its own
M.FLAME = 1300       -- K, an oil fire

function M.new()
	return { t = M.AMBIENT }
end

-- Emissivity of the ball made of material `name`.
function M.emissivity(name)
	return M.EMISSIVITY[name] or M.EPS
end

-- Specific heat of air at constant pressure, J/(kg K).
M.CP = 1005

-- Recovery temperature: the hottest a body moving at v m/s through air at
-- AMBIENT can get from the flow, T + v^2 / (2 cp).
function M.recovery(v)
	return M.AMBIENT + v * v / (2 * M.CP)
end

-- The temperature a ball of radius r settles at flying at speed v through a
-- gas of density rho. The cold-wall flux q falls as the ball heats, to zero
-- at the recovery temperature: q (T_aw - T) / (T_aw - AMBIENT). Radiation
-- balances it at one temperature between AMBIENT and T_aw, found by
-- bisection. eps is the ball's emissivity (EPS when not given).
function M.equilibrium(v, rho, r, eps)
	eps = eps or M.EPS
	v = math.abs(v or 0)
	if not (v == v) or v == math.huge then v = 1e9 end
	if not (rho and rho > 0) or not (r and r > 0) or v == 0 then return M.AMBIENT end
	local q = M.K * math.sqrt(rho / r) * v * v * v
	local taw = M.recovery(v)
	local ea = M.AMBIENT ^ 4
	local lo, hi = M.AMBIENT, taw
	for _ = 1, 60 do
		local t = (lo + hi) / 2
		local net = q * (taw - t) / (taw - M.AMBIENT) - eps * M.SIGMA * (t ^ 4 - ea)
		if net > 0 then lo = t else hi = t end
	end
	return (lo + hi) / 2
end

-- Advances the temperature by dt seconds for a ball moving at speed v
-- through a medium of density rho; zone is the medium zone the ball is in,
-- if any ({kind, burning}). Returns true when the ball has just entered a
-- liquid hot enough to make steam, and, second, true when it has just set
-- an oil zone on fire. eps is the ball's emissivity (see M.emissivity).
function M.update(h, dt, v, rho, r, zone, eps)
	if not (dt > 0) then return false end
	if zone and zone.kind == "oil" then
		local ignited = false
		if not zone.burning and h.t >= M.OIL_IGNITE then
			zone.burning, ignited = true, true
		end
		if zone.burning then
			h.wet = false
			if h.t < M.FLAME then h.t = M.FLAME + (h.t - M.FLAME) * math.exp(-dt / M.TAU) end
			return false, ignited
		end
	end
	if rho and rho >= M.LIQUID then
		local steam = h.t > 373 and not h.wet
		h.wet = true
		h.t = M.AMBIENT + (h.t - M.AMBIENT) * math.exp(-dt / M.QUENCH)
		return steam
	end
	h.wet = false
	local target = M.equilibrium(v, rho, r, eps)
	local tau = target > h.t and M.TAU or M.TAU_COOL
	h.t = target + (h.t - target) * math.exp(-dt / tau)
	return false
end

-- How brightly the ball glows, 0 below the Draper point up to 1 at 2500 K.
function M.glow(h)
	if h.t <= M.DRAPER then return 0 end
	return math.min(1, (h.t - M.DRAPER) / (2500 - M.DRAPER))
end

-- Colour of a glowing body at temperature t (K): dull red at the Draper
-- point, through orange and yellow to white, and blue-white past 6000 K.
local STOPS = {
	{ 798, 0.45, 0.04, 0.0 },
	{ 1000, 0.8, 0.12, 0.0 },
	{ 1300, 1.0, 0.42, 0.05 },
	{ 1800, 1.0, 0.68, 0.28 },
	{ 2500, 1.0, 0.88, 0.66 },
	{ 4000, 1.0, 0.97, 0.92 },
	{ 6500, 0.86, 0.9, 1.0 },
}

function M.color(t)
	if t <= STOPS[1][1] then return STOPS[1][2], STOPS[1][3], STOPS[1][4] end
	for k = 2, #STOPS do
		local a, b = STOPS[k - 1], STOPS[k]
		if t <= b[1] then
			local u = (t - a[1]) / (b[1] - a[1])
			return a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u, a[4] + (b[4] - a[4]) * u
		end
	end
	local last = STOPS[#STOPS]
	return last[2], last[3], last[4]
end

return M
