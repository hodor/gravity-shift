-- Pure helpers behind the play HUD: short number text, the chain label and its
-- size, the exit percent, the bar toward the best chain, the score pop, and a
-- lines-per-second tracker. No engine calls, so every function runs headless.
local M = {}

local NAN_MSG = "?"

local function is_nan(x) return x ~= x end

-- Units a number is shortened to: none below one thousand, then K, M, B, T.
local UNITS = {
	{ 1, "" },
	{ 1e3, "K" },
	{ 1e6, "M" },
	{ 1e9, "B" },
	{ 1e12, "T" },
}

-- Scientific text of a positive finite number: "1.2e+35".
local function scientific(a)
	local exp = math.floor(math.log10(a))
	local mant = a / 10 ^ exp
	if mant >= 10 then mant, exp = mant / 10, exp + 1 end
	if mant < 1 then mant, exp = mant * 10, exp - 1 end
	mant = math.floor(mant * 10 + 0.5) / 10
	if mant >= 10 then mant, exp = 1, exp + 1 end
	return string.format("%.1fe%s%d", mant, exp < 0 and "-" or "+", math.abs(exp))
end

-- Whether the screen point (x, y) is on the slow-mo button: the slow-mo bar,
-- its label and the gravity arrow between them, around the arrow's centre
-- (gx, gy). A touch held there slows time as SHIFT does.
function M.slow_button_has(gx, gy, x, y)
	return x >= gx - 40 and x <= gx + 220 and y >= gy - 60 and y <= gy + 60
end

-- Short text for a number of any size: "282", "1.2K", "42K", "6.1M", "1.5B",
-- "2.5T", then scientific. Below 1000 a whole number; in K, M, B and T a
-- mantissa under 10 shows one decimal and a larger one shows none. A value
-- that rounds up to 1000 of its unit moves to the next unit.
function M.compact(x)
	if is_nan(x) then return NAN_MSG end
	if x == math.huge then return "infinite" end
	if x == -math.huge then return "-infinite" end
	local a = math.abs(x)
	local text
	for i, unit in ipairs(UNITS) do
		local m = a / unit[1]
		if math.floor(m + 0.5) < 1000 then
			if i == 1 then
				text = string.format("%.0f", m)
			else
				local one = math.floor(m * 10 + 0.5) / 10
				text = (one < 10 and string.format("%.1f", one) or string.format("%.0f", m)) .. unit[2]
			end
			break
		end
	end
	text = text or scientific(a)
	if x < 0 and text ~= "0" then return "-" .. text end
	return text
end

-- Text popped beside the score when a chain ends: "+6.1M". Empty when the
-- chain scored nothing.
function M.score_pop(points)
	if is_nan(points) or points <= 0 then return "" end
	return "+" .. M.compact(points)
end

-- Whole number with a comma between each group of three digits.
local function grouped(n)
	local s = string.format("%d", n)
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then out = out:sub(2) end
	return out
end

-- The running chain as text: "x3,481 LINES". Empty with no chain.
function M.chain_label(chain)
	if is_nan(chain) or chain < 1 then return "" end
	local count
	if chain >= 999999.5 then
		count = M.compact(chain)
	else
		count = grouped(math.floor(chain + 0.5))
	end
	return "x" .. count .. " LINES"
end

-- Scale of the chain label: 1 with no chain, then 2 + 0.5 * log10(chain), at
-- most 4.
function M.chain_scale(chain)
	if is_nan(chain) or chain < 1 then return 1 end
	return math.min(4, 2 + 0.5 * math.log10(chain))
end

-- Whole percent of a tunnel's lines broken, floored so 100 appears only when
-- every line is broken.
function M.exit_percent(broken, total)
	if is_nan(broken) or is_nan(total) or total <= 0 or total == math.huge or broken <= 0 then return 0 end
	if broken >= total then return 100 end
	return math.floor(broken * 100 / total)
end

-- The map's label for how close the exit is: "EXIT 23%".
function M.exit_label(broken, total)
	return string.format("EXIT %d%%", M.exit_percent(broken, total))
end

-- How far along the bar to the best chain a chain is, 0 to 1, and whether the
-- chain has passed the best.
function M.best_bar(chain, best)
	if is_nan(chain) or chain <= 0 then return 0, false end
	if is_nan(best) then best = 0 end
	if chain >= best then return 1, chain > best end
	return math.max(0, chain / best), false
end

-- A tracker of lines broken over a window of window_s seconds.
function M.rate_new(window_s)
	return { window = window_s, at = {}, lines = {} }
end

-- Records `lines` broken at time `now` and forgets breaks older than the
-- window. Counts of 0 or less, or NaN, are ignored.
function M.rate_add(r, now, lines)
	if is_nan(now) or is_nan(lines) or lines <= 0 then return end
	while #r.at > 0 and now - r.at[1] >= r.window do
		table.remove(r.at, 1)
		table.remove(r.lines, 1)
	end
	r.at[#r.at + 1] = now
	r.lines[#r.lines + 1] = lines
end

-- Lines per second: the lines recorded within the window ending at `now`,
-- divided by the window.
function M.rate(r, now)
	local window = r.window
	if is_nan(now) or is_nan(window) or window <= 0 then return 0 end
	local sum = 0
	for i = 1, #r.at do
		if now - r.at[i] < window then sum = sum + r.lines[i] end
	end
	return sum / window
end

-- `str` split into lines of at most `width` characters, breaking at spaces;
-- a word longer than `width` is cut. Returns a list of lines, empty for an
-- empty or missing string.
function M.wrap(str, width)
	local lines = {}
	if type(str) ~= "string" or str == "" then return lines end
	width = math.max(1, math.floor(tonumber(width) or 1))
	local cur = ""
	for word in str:gmatch("%S+") do
		while #word > width do
			if cur ~= "" then lines[#lines + 1] = cur; cur = "" end
			lines[#lines + 1] = word:sub(1, width)
			word = word:sub(width + 1)
		end
		if cur == "" then
			cur = word
		elseif #cur + 1 + #word <= width then
			cur = cur .. " " .. word
		else
			lines[#lines + 1] = cur
			cur = word
		end
	end
	if cur ~= "" then lines[#lines + 1] = cur end
	return lines
end

return M
