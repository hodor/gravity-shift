-- Picks, mixes and plays the game's sound effects.
--
-- Each event names a sound family (a break of a material, a hit on one, the
-- floor, paper ripping...). A family has VARIANTS files; each play picks one
-- at random, never the same twice in a row. Pitch follows size: a bigger ball
-- sounds lower on the floor.
--
-- The gain of a play is the product of four parts:
-- * intensity: the caller's `gain`, or the impact's energy (grows with the
--   log of the hit speed), or 1 for an event with neither;
-- * tier: the family's place in the mix (TIER_OF). Key cues sit at 0 dB,
--   actions 3 dB lower, contacts 6 dB lower, and frequent background sounds
--   9 dB lower, so what matters most to the player is heard first. TRIM
--   moves one family within its tier, for a file that sounds louder than
--   its peak level suggests;
-- * repeats: every recent play of the same family takes REPEAT_DB off the
--   next one. The count fades with REPEAT_WINDOW seconds, so a family heard
--   many times a second sinks toward REPEAT_FLOOR and comes back at full
--   level after a pause;
-- * ducking: a top-tier sound lowers the mid and low tiers by DUCK_GAIN for
--   the next DUCK_TIME seconds, so a boom is never buried under floor taps.
--   The duck applies to sounds that start inside that time.
--
-- A family sounds at most once per GAP seconds, and at most MAX_PER_FRAME
-- sounds start in one frame, so a smash through thousands of lines never
-- floods the mixer. Top-tier sounds play even when the frame is full.
local M = {}

M.VARIANTS = 3
M.GAP = 0.05
M.MAX_PER_FRAME = 6
M.SPEED_REF = 60 -- lines/s of a medium hit, at intensity 0.6

M.REPEAT_DB = 2
M.REPEAT_WINDOW = 1
M.REPEAT_FLOOR = 0.35
M.DUCK_GAIN = 0.5
M.DUCK_TIME = 0.3

local function db(x) return 10 ^ (x / 20) end

-- Tier levels, loudest first.
M.TIERS = { top = 1, high = db(-3), mid = db(-6), low = db(-9) }

-- Tier of each family. A family missing here uses its prefix before the
-- first "_" ("break_steel" -> "break"); a family matching neither is mid.
M.TIER_OF = {
	boom = "top", incoming = "top", pickup = "top",
	["break"] = "high", launch = "high", thud = "high",
	hit = "mid", splash = "mid", steam = "mid", crack = "mid",
	floor = "low", shift = "low", rip = "low", fire = "low",
}

-- Level of a family relative to its tier (1 when missing). The shift glide
-- and the item chimes are near-pure tones, which read louder than the noisy
-- sounds at the same peak; the chimes are high bells, the most piercing.
M.TRIM = {
	shift_up = db(-8), shift_down = db(-8),
	pickup_common = db(-17), pickup_rare = db(-16), pickup_epic = db(-15),
}

-- Families with one file and no variants.
local SINGLE = {
	steam = true, fire = true, incoming = true, boom = true, launch = true, thud = true,
	shift_up = true, shift_down = true, pickup_common = true, pickup_rare = true, pickup_epic = true,
}

-- Returns the tier name of `family`.
function M.tier(family)
	return M.TIER_OF[family] or M.TIER_OF[family:match("^([^_]+)_") or ""] or "mid"
end

-- play(id, props) plays the sound component `id` (a string like
-- "#break_steel_2") with props {gain, speed}; random() gives numbers in [0, 1).
function M.new(play, random)
	return {
		play = play, random = random or math.random,
		last = {}, prev = {}, recent = {}, duck_until = -math.huge,
		now = 0, this_frame = 0,
	}
end

-- Starts a new frame at time `now` (seconds).
function M.frame(s, now)
	s.now, s.this_frame = now, 0
end

-- Intensity for a hit at `speed` lines/s: 0.25 for a tap up to 1 for a huge hit.
function M.gain(speed)
	speed = math.abs(speed or 0)
	if not (speed == speed) or speed == math.huge then return 1 end
	return math.max(0.25, math.min(1, 0.6 + 0.18 * math.log(speed / M.SPEED_REF + 1e-9)))
end

-- Plays one of `family`'s variants. opts: speed (lines/s of the hit, sets
-- intensity), pitch (playback speed), gain (intensity, overrides speed).
-- Returns the component id and the final gain, or nil when it was held back.
function M.play(s, family, opts)
	opts = opts or {}
	local tier = M.tier(family)
	if s.this_frame >= M.MAX_PER_FRAME and tier ~= "top" then return nil end
	local last = s.last[family]
	if last and s.now - last < M.GAP then return nil end
	local id
	if SINGLE[family] then
		id = "#" .. family
	else
		local v = math.floor(s.random() * M.VARIANTS) + 1
		if v == s.prev[family] then v = v % M.VARIANTS + 1 end
		s.prev[family] = v
		id = string.format("#%s_%d", family, v)
	end

	-- Recent plays of this family, fading with REPEAT_WINDOW.
	local count = 0
	if last then count = (s.recent[family] or 0) * math.exp(-(s.now - last) / M.REPEAT_WINDOW) end
	s.recent[family] = count + 1
	s.last[family] = s.now
	s.this_frame = s.this_frame + 1

	local intensity = opts.gain or (opts.speed and M.gain(opts.speed)) or 1
	local gain = intensity * M.TIERS[tier] * (M.TRIM[family] or 1) * math.max(M.REPEAT_FLOOR, db(-M.REPEAT_DB * count))
	if (tier == "mid" or tier == "low") and s.now < s.duck_until then gain = gain * M.DUCK_GAIN end
	if tier == "top" then s.duck_until = s.now + M.DUCK_TIME end

	s.play(id, { gain = gain, speed = math.max(0.5, math.min(2, opts.pitch or 1)) })
	return id, gain
end

return M
