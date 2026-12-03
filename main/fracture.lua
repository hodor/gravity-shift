-- Wall materials and the energy a ball must bring to break a wall of each.
--
-- Energy is joules for a ball of diameter d metres (D = 1 m, the reference ball, when not given), one
-- line is one metre. Three laws:
--   plug  below d/2: E = pi tau t^2.5 sqrt(d - t), the shear work of the sphere's chord pushing out a plug
--         above d/2: E = (pi/2) d t^2 tau, the plug is the full diameter
--   power E = e t^a, a fit per material: the NDRC perforation formula for concrete and rock, flexure or
--         puncture scaling for thin brittle sheets, board and paper
-- The NDRC fits are made with the 1 m reference ball. Perforation is geometrically similar: the
-- energy is d^3 f(t / d), so a power law E = e t^a at d = D becomes E = e t^a (d / D)^(3 - a) for any
-- other ball; the exponent (3 - 2.274 = 0.726) is shared by every NDRC material. Flexure and puncture
-- walls (glass, wood, crate, card, paper) take their energy from the span or the sheet, not from the
-- ball, so they do not depend on d.
-- Sourced values come from the break-law research table (span 6.7 m); glass, wood and crate
-- are flexure walls that span the room, so their coefficient carries the factor 4 / 6.7 for the 4 m
-- span of the game's tunnel, a room's width. A plate or beam loaded at its middle and broken at the
-- bending strength sigma stores U = sigma^2 b t L / (18 E) (b width, t thickness, L span): the energy
-- grows linearly with the span L, so the factor is the ratio of the spans, never its square.
--
-- MATERIALS[name] = {
--   law = "plug" | "power", tau = Pa (plug), e = J / m^a and a (power),
--   density = kg/m^3, wear = strength lost per failed hit (0..1), thickness = default wall thickness (m),
--   fantasy = boolean, rank = presentation order, ascending with energy at 0.2 m.
-- }
local M = {}

local D = 1
local SPAN = 4 / 6.7
local PI = math.pi

-- Wear of every fantasy tier.
local FANTASY_WEAR = 0.06
-- Default thickness of every fantasy tier.
local FANTASY_THICKNESS = 0.2
-- Bounds of the inverse search, metres.
local T_MIN = 1e-100
local T_MAX = 1e30

local function plug(tau, density, wear, thickness)
	return { law = "plug", tau = tau, density = density, wear = wear, thickness = thickness, fantasy = false }
end

local function power(e, a, density, wear, thickness)
	return { law = "power", e = e, a = a, density = density, wear = wear, thickness = thickness, fantasy = false }
end

-- A power-law material whose energy also scales with the ball's diameter (see the header).
local function perforation(e, a, density, wear, thickness)
	local m = power(e, a, density, wear, thickness)
	m.ball_scaled = true
	return m
end

local function fantasy(density, tau_gpa)
	local m = plug(tau_gpa * 1e9, density, FANTASY_WEAR, FANTASY_THICKNESS)
	m.fantasy = true
	return m
end

-- NDRC fit for 30 MPa concrete; rock scales as f'c^0.555, so granite (150 MPa) is x2.45 and
-- obsidian (taken as 120 MPa) is x2.158.
local CONCRETE_E = 1.164e8
local NDRC_A = 2.274

M.MATERIALS = {
	-- 80 gsm paper: puncture energy linear in grammage (ISO 3036): 1.5 J at 0.1 mm.
	paper = power(1.5 / 1e-4, 1, 700, 0.3, 0.0001),
	-- single-wall card: puncture 3.7 to 12 J at 4 mm, linear in thickness.
	card = power(8 / 0.004, 1, 700, 0.15, 0.004),
	-- 15 mm slat crate: board-break anchors, a = 1.5, 60 J at 15 mm on the 6.7 m span.
	crate = power(60 * SPAN / 0.015 ^ 1.5, 1.5, 600, 0.3, 0.015),
	-- annealed glass, flexure (sigma 40 MPa, E 70 GPa): 42 J at 6 mm on the 6.7 m span.
	glass = power(42 * SPAN / 0.006, 1, 2500, 0.4, 0.006),
	-- pine plank, flexure (sigma 60 MPa, E 10 GPa): 4.2 kJ at 38 mm on the 6.7 m span.
	wood = power(4.2e3 * SPAN / 0.038, 1, 600, 0.15, 0.038),
	-- brick wall: plug, tau 1.7 MPa, anchored to 20 kJ at 110 mm by impact tests.
	brick = plug(1.7e6, 1800, 0.3, 0.11),
	-- structural steel: plug, tau 285 MPa (0.6 x ultimate strength 475 MPa).
	steel = plug(285e6, 7850, 0.12, 0.05),
	-- 30 MPa concrete: NDRC perforation fit.
	concrete = perforation(CONCRETE_E, NDRC_A, 2400, 0.3, 0.3),
	-- granite, 150 MPa: NDRC with the f'c scaling.
	stone = perforation(CONCRETE_E * 2.45, NDRC_A, 2700, 0.12, 0.3),
	-- Ti-6Al-4V: plug, tau 570 MPa.
	titanium = plug(570e6, 4430, 0.1, 0.05),
	-- obsidian: NDRC with f'c 120 MPa.
	obsidian = perforation(CONCRETE_E * 2.158, NDRC_A, 2400, 0.1, 0.3),
	-- diamond: plug, tau 1 GPa (flaw-limited).
	diamond = plug(1e9, 3510, 0.08, 0.2),

	-- Fantasy tiers: plug law with an in-world density and shear strength (GPa).
	mythril = fantasy(3900, 1.2), -- Tolkien's light, tempered silver steel
	orichalcum = fantasy(8400, 2.4), -- red-gold metal of Plato's Atlantis
	kryptonite = fantasy(4000, 8), -- DC's green crystal
	adamantine = fantasy(6000, 5), -- the unbreakable stone of Greek myth
	beskar = fantasy(7800, 15), -- Star Wars Mandalorian armour steel
	dragonscale = fantasy(2500, 10), -- overlapping plates, fireproof
	skyiron = fantasy(8000, 20), -- meteoric nickel-iron, "star metal"
	aether = fantasy(2650, 40), -- the fifth element, quartz-like crystal
	vibranium = fantasy(10000, 60), -- Marvel's vibration-absorbing metal
	worldtree = fantasy(900, 100), -- Yggdrasil heartwood
	alchemical = fantasy(19300, 400), -- the philosopher's gold
	adamantium = fantasy(12000, 250), -- Marvel's indestructible alloy
}

local function law_energy(m, t, d)
	if not (t > 0) then return 0 end
	if m.law == "plug" then
		if t <= d / 2 then
			return PI * m.tau * t ^ 2.5 * math.sqrt(d - t)
		end
		return PI / 2 * d * t * t * m.tau
	end
	if m.ball_scaled then return m.e * t ^ m.a * (d / D) ^ (3 - m.a) end
	return m.e * t ^ m.a
end

local function diameter(d)
	return (d and d > 0) and d or D
end

-- Joules a ball of diameter `d` metres (1 m when not given) must bring to break a wall of
-- thickness `t` metres of material `name`; a thickness of zero or below breaks for free.
function M.energy(name, t, d)
	return law_energy(M.MATERIALS[name], t, diameter(d))
end

-- Kg of the plug a ball of diameter `d` (D, 1 m, when not given) pushes out
-- of a wall of thickness `t`: a cylinder of the sphere's chord (the full
-- diameter from d/2 up) over the wall thickness; zero for a thickness of zero
-- or below.
function M.plug_mass(name, t, d)
	local density = M.MATERIALS[name].density
	if not (t > 0) then return 0 end
	d = (d and d > 0) and d or D
	local chord = d
	if t <= d / 2 then
		chord = 2 * math.sqrt(t * (d - t))
	end
	return density * (PI / 4) * chord * chord * t
end

local function round2(x)
	return tonumber(string.format("%.1e", x))
end

-- Thickness in metres, rounded to two significant digits, of the wall of material `name` whose
-- break energy for a ball of diameter `d` metres (1 m when not given) is `E` joules. An energy of
-- zero or below answers the smallest thickness.
function M.thickness_for(name, E, d)
	local m = M.MATERIALS[name]
	d = diameter(d)
	if not (E > 0) then return round2(T_MIN) end
	local t
	if m.law == "power" then
		local e = m.ball_scaled and m.e * (d / D) ^ (3 - m.a) or m.e
		t = (E / e) ^ (1 / m.a)
	elseif E >= law_energy(m, d / 2, d) then
		t = math.sqrt(2 * E / (PI * d * m.tau))
	else
		-- Thin branch: energy rises strictly with t, so bisect on the geometric mean.
		local lo, hi = T_MIN, d / 2
		for _ = 1, 200 do
			local mid = math.sqrt(lo * hi)
			if law_energy(m, mid, d) < E then lo = mid else hi = mid end
		end
		t = math.sqrt(lo * hi)
	end
	return round2(math.min(math.max(t, T_MIN), T_MAX))
end

-- Presentation rank: paper first, every other material by its break energy at 0.2 m.
do
	local names = {}
	for name in pairs(M.MATERIALS) do
		if name ~= "paper" then names[#names + 1] = name end
	end
	table.sort(names, function(a, b) return M.energy(a, 0.2) < M.energy(b, 0.2) end)
	M.MATERIALS.paper.rank = 1
	for i, name in ipairs(names) do
		M.MATERIALS[name].rank = i + 1
	end
end

return M
