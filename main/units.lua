-- Speeds, accelerations and energies as text, in the unit that reads best at
-- their size.
--
-- One line is one metre, so game speeds are m/s and accelerations m/s^2.
-- A speed reads in cm/s below 1 m/s, km/h up to 1000 km/h, km/s up to 1% of
-- light speed, and then as a share or multiple of light speed (c). An
-- acceleration reads in m/s^2 with the same value in g (9.81 m/s^2). An energy
-- reads in joules below 1000 J, then in one SI prefix per thousand (kJ, MJ, GJ,
-- TJ, PJ, EJ, ZJ, YJ, RJ, QJ), and past 1000 QJ in scientific joules.
local M = {}

M.C = 299792458 -- m/s, the speed of light
M.G = 9.80665   -- m/s^2, standard gravity

-- Three significant digits; the decimals are picked from the rounded value, so
-- 9.9999 reads "10.0" and 99.99 reads "100".
local function num(x)
	if x >= 1e6 then return string.format("%.2e", x) end
	local text = string.format("%.2f", x)
	if tonumber(text) >= 10 then text = string.format("%.1f", x) end
	if tonumber(text) >= 100 then text = string.format("%.0f", x) end
	return text
end

-- Digits of a value that belongs below 1000 of its unit: rounded like num, but
-- a value that rounds up to 1000 reads "999" so the next unit's edge is never
-- shown as 1000 of the smaller one.
local function below1000(x)
	local text = num(x)
	if tonumber(text) >= 1000 then return "999" end
	return text
end

-- Text for a speed of `v` m/s (its sign is ignored).
function M.speed(v)
	v = math.abs(v or 0)
	if not (v == v) then return "?" end
	if v == math.huge then return "infinite" end
	if v < 1 then return num(v * 100) .. " cm/s" end
	if v < 1000 / 3.6 then return below1000(v * 3.6) .. " km/h" end
	if v < 0.01 * M.C then return num(v / 1000) .. " km/s" end
	return num(v / M.C) .. " c"
end

-- Text for an acceleration of `a` m/s^2 (its sign is ignored).
function M.accel(a)
	a = math.abs(a or 0)
	if not (a == a) then return "?" end
	if a == math.huge then return "infinite" end
	local si
	if a < 1000 then si = below1000(a) .. " m/s2" else si = num(a / 1000) .. " km/s2" end
	return si .. " (" .. num(a / M.G) .. " g)"
end

-- Prefix and size (in joules) of each unit above the joule, smallest first.
local ENERGY_UNITS = {}
for i, prefix in ipairs({ "k", "M", "G", "T", "P", "E", "Z", "Y", "R", "Q" }) do
	ENERGY_UNITS[i] = { size = tonumber("1e" .. 3 * i), label = prefix .. "J" }
end
local ENERGY_LIMIT = tonumber("1e" .. 3 * (#ENERGY_UNITS + 1))

-- Text for an energy of `j` joules (its sign is ignored).
function M.energy(j)
	j = math.abs(j or 0)
	if not (j == j) then return "?" end
	if j == math.huge then return "infinite" end
	if j >= ENERGY_LIMIT then return num(j) .. " J" end
	for i = #ENERGY_UNITS, 1, -1 do
		local unit = ENERGY_UNITS[i]
		if j >= unit.size then return below1000(j / unit.size) .. " " .. unit.label end
	end
	return below1000(j) .. " J"
end

return M
