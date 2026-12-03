-- Line drawings of familiar things at their true size, so the player can
-- read the scale of the tunnel. Each drawing is a list of segments
-- {x1, y1, x2, y2, colour} in screen pixels, standing on the point given, at
-- `px` pixels per metre. The colour is an {r, g, b} table, or nil for the
-- drawing's plain colour.
local M = {}

M.PERSON_HEIGHT = 1.75 -- metres, a standing adult

-- The ways the person can be dressed, in the order levels hand them out:
-- "plain" is a stick figure; "dev" is a game developer in a tall silly top
-- hat, a hoodie, headphones, a lanyard badge, jeans, sneakers and a steaming
-- mug; "party" wears a cone party hat, a big bow tie and clown shoes;
-- "wizard" a starry pointed hat, a robe and a long beard; "viking" a horned
-- helmet, a braided beard and a round shield; "chef" a tall puffy toque, an
-- apron and a frying pan.
M.LOOKS = { "plain", "dev", "party", "wizard", "viking", "chef" }

-- The look of the person at the start of level n: plain in level 1, then a
-- new funny outfit for every level passed, going round the list.
function M.look_for_level(n)
	n = math.floor(tonumber(n) or 1)
	if not (n > 1) or n ~= n then return M.LOOKS[1] end
	if n == math.huge then return M.LOOKS[2] end
	return M.LOOKS[(n - 2) % (#M.LOOKS - 1) + 2]
end

local HAT = { 0.72, 0.38, 1 }
local HAT_BAND = { 1, 0.85, 0.2 }
local HOODIE = { 0.2, 0.85, 0.55 }
local JEANS = { 0.4, 0.55, 1 }
local SNEAKER = { 1, 0.35, 0.3 }
local PHONES = { 0.8, 0.8, 0.85 }
local LANYARD = { 1, 0.3, 0.3 }
local BADGE = { 1, 1, 1 }
local MUG = { 0.85, 0.6, 0.4 }
local STEAM = { 0.75, 0.75, 0.75 }
local PARTY_HAT = { 1, 0.4, 0.8 }
local PARTY_DOT = { 1, 1, 0.3 }
local BOW = { 0.3, 0.9, 1 }
local CLOWN = { 1, 0.25, 0.25 }
local WIZ = { 0.35, 0.35, 1 }
local STAR = { 1, 0.95, 0.3 }
local BEARD = { 0.92, 0.92, 0.92 }
local HELMET = { 0.75, 0.75, 0.8 }
local HORN = { 1, 0.95, 0.8 }
local RED_BEARD = { 1, 0.5, 0.15 }
local SHIELD = { 0.65, 0.4, 0.2 }
local TOQUE = { 1, 1, 1 }
local APRON = { 0.95, 0.95, 0.95 }
local PAN = { 0.5, 0.5, 0.55 }

-- A standing person, feet at (x, y): head, body, arms and legs. With a hand
-- point (hx, hy), the right arm reaches out to it. `look` is one of LOOKS;
-- any other value draws "plain". The body's lines come first, in the same
-- places for every look; the outfit's lines follow.
function M.person(x, y, px, hx, hy, look)
	if type(px) ~= "number" or not (px > 0) or px == math.huge then return {} end
	local cloth_of = { dev = HOODIE, wizard = WIZ, party = BOW, viking = SHIELD, chef = APRON }
	local legs_of = { dev = JEANS, wizard = WIZ, viking = SHIELD }
	local h = M.PERSON_HEIGHT * px
	local head = 0.12 * h -- radius
	local neck, hip = y + h - 2 * head, y + 0.48 * h
	local shoulder = neck - 0.06 * h
	local segs = {}
	local function seg(a, b, c, d, col) segs[#segs + 1] = { a, b, c, d, col } end
	local function poly(pts, col, closed)
		for k = 1, #pts - 1 do seg(pts[k][1], pts[k][2], pts[k + 1][1], pts[k + 1][2], col) end
		if closed then seg(pts[#pts][1], pts[#pts][2], pts[1][1], pts[1][2], col) end
	end
	local function arc(cx, cy, r, a0, a1, n, col)
		local pts = {}
		for k = 0, n do
			local a = a0 + (a1 - a0) * k / n
			pts[#pts + 1] = { cx + r * math.cos(a), cy + r * math.sin(a) }
		end
		poly(pts, col)
	end
	-- Head: an octagon touching the top.
	local cy = y + h - head
	arc(x, cy, head, 0, 2 * math.pi, 8)
	local cloth = cloth_of[look]
	local lhx, lhy = x - 0.16 * h, hip + 0.02 * h -- left hand
	seg(x, neck, x, hip, cloth)                     -- body
	seg(x, shoulder, lhx, lhy, cloth)               -- arms
	if hx and hy then seg(x, shoulder, hx, hy, cloth) else seg(x, shoulder, x + 0.16 * h, hip + 0.02 * h, cloth) end
	local legs = legs_of[look]
	seg(x, hip, x - 0.12 * h, y, legs)              -- legs
	seg(x, hip, x + 0.12 * h, y, legs)
	local top = y + h -- top of the head
	local r = head
	-- A shape in a frame tilted by `tilt` radians about (ox, oy).
	local function tilted(ox, oy, tilt)
		local c, sn = math.cos(tilt), math.sin(tilt)
		return function(dx, dy) return { ox + dx * c - dy * sn, oy + dx * sn + dy * c } end
	end
	if look == "party" then
		local p = tilted(x, top - 0.3 * r, 0.2)
		poly({ p(-0.9 * r, 0), p(0, 2.6 * r), p(0.9 * r, 0) }, PARTY_HAT, true)
		poly({ p(-0.2 * r, 0.8 * r), p(0.2 * r, 0.8 * r) }, PARTY_DOT)
		poly({ p(-0.15 * r, 1.6 * r), p(0.15 * r, 1.6 * r) }, PARTY_DOT)
		arc(p(0, 2.75 * r)[1], p(0, 2.75 * r)[2], 0.2 * r, 0, 2 * math.pi, 6, PARTY_DOT)
		local by = neck - 0.1 * r
		poly({ { x, by }, { x - 0.7 * r, by + 0.35 * r }, { x - 0.7 * r, by - 0.35 * r } }, BOW, true)
		poly({ { x, by }, { x + 0.7 * r, by + 0.35 * r }, { x + 0.7 * r, by - 0.35 * r } }, BOW, true)
		for _, side in ipairs({ -1, 1 }) do
			local fx = x + side * 0.12 * h
			poly({ { fx - 0.06 * h, y }, { fx + side * 0.16 * h, y }, { fx + side * 0.14 * h, y + 0.04 * h },
				{ fx - 0.04 * h, y + 0.04 * h } }, CLOWN, true)
		end
		arc(x, top - r, 0.18 * r, 0, 2 * math.pi, 6, CLOWN) -- red nose
		return segs
	elseif look == "wizard" then
		local p = tilted(x, top - 0.3 * r, -0.15)
		poly({ p(-1.6 * r, 0), p(1.6 * r, 0) }, WIZ)
		poly({ p(-0.9 * r, 0), p(-0.2 * r, 2.4 * r), p(0.6 * r, 3.2 * r), p(0.3 * r, 2.2 * r), p(0.9 * r, 0) }, WIZ)
		local sx, sy = p(0.05 * r, 1.1 * r)[1], p(0.05 * r, 1.1 * r)[2]
		for k = 0, 4 do
			local a = math.pi / 2 + k * 4 * math.pi / 5
			local b = math.pi / 2 + (k + 1) * 4 * math.pi / 5
			seg(sx + 0.35 * r * math.cos(a), sy + 0.35 * r * math.sin(a),
				sx + 0.35 * r * math.cos(b), sy + 0.35 * r * math.sin(b), STAR)
		end
		poly({ { x - 0.7 * r, top - 1.5 * r }, { x, neck - 0.18 * h }, { x + 0.7 * r, top - 1.5 * r } }, BEARD)
		poly({ { x - 0.09 * h, shoulder }, { x - 0.14 * h, y + 0.05 * h }, { x + 0.14 * h, y + 0.05 * h },
			{ x + 0.09 * h, shoulder } }, WIZ)
		return segs
	elseif look == "viking" then
		local cy0 = top - r
		arc(x, cy0, 1.05 * r, 0, math.pi, 8, HELMET)
		seg(x - 1.1 * r, cy0, x + 1.1 * r, cy0, HELMET)
		for _, side in ipairs({ -1, 1 }) do
			poly({ { x + side * 0.9 * r, cy0 + 0.5 * r }, { x + side * 1.7 * r, cy0 + 1.0 * r },
				{ x + side * 1.9 * r, cy0 + 1.9 * r }, { x + side * 1.35 * r, cy0 + 1.1 * r },
				{ x + side * 0.85 * r, cy0 + 0.8 * r } }, HORN, true)
		end
		poly({ { x - 0.8 * r, cy0 - 0.4 * r }, { x - 0.3 * r, neck - 0.12 * h }, { x, neck - 0.05 * h },
			{ x + 0.3 * r, neck - 0.12 * h }, { x + 0.8 * r, cy0 - 0.4 * r } }, RED_BEARD)
		arc(lhx, lhy + 0.03 * h, 0.09 * h, 0, 2 * math.pi, 10, SHIELD)
		arc(lhx, lhy + 0.03 * h, 0.02 * h, 0, 2 * math.pi, 6, HELMET)
		return segs
	elseif look == "chef" then
		local by = top - 0.25 * r
		poly({ { x - 0.8 * r, by }, { x - 0.8 * r, by + 1.0 * r }, { x + 0.8 * r, by + 1.0 * r },
			{ x + 0.8 * r, by } }, TOQUE, true)
		for k = -1, 1 do arc(x + k * 0.6 * r, by + 1.5 * r, 0.6 * r, -0.6, math.pi + 0.6, 6, TOQUE) end
		poly({ { x - 0.07 * h, neck - 0.12 * h }, { x - 0.08 * h, y + 0.3 * h }, { x + 0.08 * h, y + 0.3 * h },
			{ x + 0.07 * h, neck - 0.12 * h } }, APRON, true)
		seg(x - 0.3 * r, neck - 0.12 * h, x - 0.3 * r, neck, APRON)
		seg(x + 0.3 * r, neck - 0.12 * h, x + 0.3 * r, neck, APRON)
		arc(lhx - 0.06 * h, lhy - 0.01 * h, 0.06 * h, 0, 2 * math.pi, 10, PAN)
		seg(lhx, lhy, lhx + 0.03 * h, lhy + 0.02 * h, PAN)
		return segs
	elseif look ~= "dev" then
		return segs
	end

	-- Sneakers.
	seg(x - 0.12 * h, y, x - 0.19 * h, y, SNEAKER)
	seg(x + 0.12 * h, y, x + 0.19 * h, y, SNEAKER)
	-- Hoodie: the torso, a slouched hood behind the neck, drawstrings and
	-- the front pocket.
	poly({ { x - 0.09 * h, shoulder }, { x + 0.09 * h, shoulder },
		{ x + 0.075 * h, hip }, { x - 0.075 * h, hip } }, HOODIE, true)
	arc(x, neck, 0.9 * head, math.pi, 2 * math.pi, 6, HOODIE)
	seg(x - 0.25 * head, neck - 0.2 * head, x - 0.3 * head, neck - 1.1 * head, BADGE)
	seg(x + 0.25 * head, neck - 0.2 * head, x + 0.3 * head, neck - 1.1 * head, BADGE)
	poly({ { x - 0.05 * h, hip + 0.03 * h }, { x - 0.035 * h, hip + 0.1 * h },
		{ x + 0.035 * h, hip + 0.1 * h }, { x + 0.05 * h, hip + 0.03 * h } }, HOODIE)
	-- Headphones round the neck.
	arc(x, neck - 0.1 * head, 1.15 * head, math.pi * 1.1, math.pi * 1.9, 6, PHONES)
	for _, side in ipairs({ -1, 1 }) do
		local ex = x + side * 1.15 * head * math.cos(math.pi * 0.1)
		local ey = neck - 0.1 * head - 1.15 * head * math.sin(math.pi * 0.1)
		poly({ { ex - 0.2 * head, ey - 0.3 * head }, { ex + 0.2 * head, ey - 0.3 * head },
			{ ex + 0.2 * head, ey + 0.3 * head }, { ex - 0.2 * head, ey + 0.3 * head } }, PHONES, true)
	end
	-- Lanyard and badge.
	local bx, by = x + 0.035 * h, neck - 0.2 * h
	seg(x - 0.4 * head, neck, bx, by + 0.4 * head, LANYARD)
	seg(x + 0.4 * head, neck, bx, by + 0.4 * head, LANYARD)
	poly({ { bx - 0.35 * head, by - 0.45 * head }, { bx + 0.35 * head, by - 0.45 * head },
		{ bx + 0.35 * head, by + 0.4 * head }, { bx - 0.35 * head, by + 0.4 * head } }, BADGE, true)
	-- Coffee mug in the left hand, steaming.
	local m = 0.4 * head
	poly({ { lhx - m, lhy + m }, { lhx - m, lhy - 1.2 * m },
		{ lhx + m, lhy - 1.2 * m }, { lhx + m, lhy + m } }, MUG)
	arc(lhx - m, lhy - 0.1 * m, 0.5 * m, math.pi * 0.5, math.pi * 1.5, 4, MUG)
	poly({ { lhx - 0.3 * m, lhy + 1.3 * m }, { lhx, lhy + 1.8 * m },
		{ lhx - 0.3 * m, lhy + 2.3 * m }, { lhx, lhy + 2.8 * m } }, STEAM)
	-- A tall silly top hat, tipped to one side, sitting on the head.
	local tilt = -0.25
	local c, s = math.cos(tilt), math.sin(tilt)
	local bx0, by0 = x, y + h - 0.35 * head
	local function hat(dx, dy) return { bx0 + dx * c - dy * s, by0 + dx * s + dy * c } end
	poly({ hat(-1.5 * r, 0), hat(1.5 * r, 0), hat(1.4 * r, 0.15 * r), hat(-1.4 * r, 0.15 * r) }, HAT, true)
	poly({ hat(-0.85 * r, 0.15 * r), hat(-0.95 * r, 2.8 * r), hat(0.95 * r, 2.8 * r), hat(0.85 * r, 0.15 * r) }, HAT)
	poly({ hat(-0.87 * r, 0.6 * r), hat(0.87 * r, 0.6 * r) }, HAT_BAND)
	poly({ hat(-0.88 * r, 0.9 * r), hat(0.88 * r, 0.9 * r) }, HAT_BAND)
	return segs
end

return M
