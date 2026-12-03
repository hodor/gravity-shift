-- Tests for main/sfx.lua: picking, rate-limiting and loudness of sounds.
local sfx = require("main.sfx")
local t = require("test.harness")

local function recorder()
	local played = {}
	local seed = 3
	local function rnd()
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	return sfx.new(function(id, props) played[#played + 1] = { id = id, props = props } end, rnd), played
end

t.case("a family plays one of its variants, never the same twice in a row", function()
	local s, played = recorder()
	local now = 0
	for _ = 1, 30 do
		now = now + 1
		sfx.frame(s, now)
		sfx.play(s, "break_steel")
	end
	t.eq(#played, 30)
	for i, p in ipairs(played) do
		t.ok(p.id:match("^#break_steel_[1-3]$"), p.id)
		if i > 1 then t.ok(p.id ~= played[i - 1].id, "repeated " .. p.id) end
	end
end)

t.case("single sounds play without a variant number", function()
	local s, played = recorder()
	sfx.frame(s, 0)
	sfx.play(s, "boom")
	t.eq(played[1].id, "#boom")
end)

t.case("a family is held back within its gap, and a frame starts only so many sounds", function()
	local s, played = recorder()
	sfx.frame(s, 0)
	sfx.play(s, "rip")
	t.eq(sfx.play(s, "rip"), nil)
	sfx.frame(s, 1)
	for k = 1, 20 do sfx.play(s, "fam" .. k) end
	t.eq(#played, 1 + sfx.MAX_PER_FRAME)
end)

t.case("harder hits are louder, within bounds", function()
	t.ok(sfx.gain(10) < sfx.gain(100))
	t.ok(sfx.gain(100) < sfx.gain(10000))
	t.ok(sfx.gain(0) >= 0.25 and sfx.gain(1e12) <= 1)
	t.eq(sfx.gain(0 / 0), 1)
end)

t.case("pitch is kept within the engine's range", function()
	local s, played = recorder()
	sfx.frame(s, 0)
	sfx.play(s, "floor", { pitch = 10 })
	sfx.frame(s, 1)
	sfx.play(s, "floor", { pitch = 0.01 })
	t.eq(played[1].props.speed, 2)
	t.eq(played[2].props.speed, 0.5)
end)

local function near(a, b, msg) t.ok(math.abs(a - b) < 1e-9, (msg or "") .. ": expected " .. b .. ", got " .. a) end
local function dbs(g) return 20 * math.log10(g) end

t.case("families take their tier: by name, by prefix, else mid", function()
	t.eq(sfx.tier("boom"), "top")
	t.eq(sfx.tier("pickup_epic"), "top")
	t.eq(sfx.tier("break_steel"), "high")
	t.eq(sfx.tier("hit_glass"), "mid")
	t.eq(sfx.tier("floor"), "low")
	t.eq(sfx.tier("shift_down"), "low")
	t.eq(sfx.tier("unknown_thing"), "mid")
	t.eq(sfx.tier("_"), "mid")
	t.eq(sfx.tier(""), "mid")
end)

t.case("every sound file's family has a tier that exists", function()
	for _, fam in ipairs({ "boom", "break_brick", "break_paper", "crack", "fire", "floor", "hit_diamond",
		"incoming", "launch", "pickup_common", "pickup_rare", "rip", "shift_up", "splash", "steam", "thud" }) do
		t.ok(sfx.TIERS[sfx.tier(fam)], fam)
	end
end)

t.case("tiers step down 3 dB each, top at full level", function()
	near(sfx.TIERS.top, 1, "top")
	near(dbs(sfx.TIERS.high), -3, "high")
	near(dbs(sfx.TIERS.mid), -6, "mid")
	near(dbs(sfx.TIERS.low), -9, "low")
end)

t.case("an event with no speed and no gain plays at its tier level", function()
	local s, played = recorder()
	sfx.frame(s, 0)
	sfx.play(s, "floor")
	sfx.play(s, "incoming")
	near(played[1].props.gain, sfx.TIERS.low, "floor")
	near(played[2].props.gain, 1, "incoming")
end)

t.case("an explicit gain is an intensity scaled by the tier", function()
	local s, played = recorder()
	sfx.frame(s, 0)
	sfx.play(s, "rip", { gain = 0.5 })
	near(played[1].props.gain, 0.5 * sfx.TIERS.low)
end)

t.case("the same hit speed is louder on a break than on a floor tap", function()
	local s, played = recorder()
	sfx.frame(s, 0)
	sfx.play(s, "break_wood", { speed = 200 })
	sfx.play(s, "floor", { speed = 200 })
	t.ok(played[1].props.gain > played[2].props.gain)
end)

t.case("a quick repeat is REPEAT_DB quieter, and a long pause restores full level", function()
	local s, played = recorder()
	sfx.frame(s, 0); sfx.play(s, "floor")
	sfx.frame(s, sfx.GAP); sfx.play(s, "floor")
	local drop = dbs(played[2].props.gain / played[1].props.gain)
	-- the count fades a little over one GAP
	t.ok(drop < -sfx.REPEAT_DB * 0.9 and drop > -sfx.REPEAT_DB, "drop " .. drop)
	sfx.frame(s, 60); sfx.play(s, "floor")
	t.ok(math.abs(played[3].props.gain - played[1].props.gain) < 1e-6, "not restored")
end)

t.case("a family hammered for seconds sinks to the floor, never below, never silent", function()
	local s, played = recorder()
	local now = 0
	for _ = 1, 400 do
		sfx.frame(s, now); sfx.play(s, "hit_steel")
		now = now + sfx.GAP
	end
	local base = sfx.TIERS.mid
	for _, p in ipairs(played) do t.ok(p.props.gain >= base * sfx.REPEAT_FLOOR - 1e-12, "below floor") end
	near(played[#played].props.gain, base * sfx.REPEAT_FLOOR, "last")
	t.ok(played[#played].props.gain > 0)
end)

t.case("repeats of one family leave other families at full level", function()
	local s, played = recorder()
	local now = 0
	for _ = 1, 20 do sfx.frame(s, now); sfx.play(s, "floor"); now = now + sfx.GAP end
	sfx.play(s, "hit_wood")
	near(played[#played].props.gain, sfx.TIERS.mid)
end)

t.case("a top sound ducks mid and low sounds for DUCK_TIME, not high or top", function()
	local s, played = recorder()
	sfx.frame(s, 0); sfx.play(s, "boom")
	sfx.frame(s, sfx.DUCK_TIME / 2)
	sfx.play(s, "floor"); sfx.play(s, "hit_wood"); sfx.play(s, "break_wood"); sfx.play(s, "incoming")
	near(played[2].props.gain, sfx.TIERS.low * sfx.DUCK_GAIN, "floor ducked")
	near(played[3].props.gain, sfx.TIERS.mid * sfx.DUCK_GAIN, "hit ducked")
	near(played[4].props.gain, sfx.TIERS.high, "break not ducked")
	near(played[5].props.gain, 1, "top not ducked")
	-- the second top sound restarts the duck from its own time
	sfx.frame(s, sfx.DUCK_TIME / 2 + sfx.DUCK_TIME + 0.01)
	sfx.play(s, "splash")
	near(played[6].props.gain, sfx.TIERS.mid, "duck over")
end)

t.case("a duck in the same frame applies to sounds after the top one", function()
	local s, played = recorder()
	sfx.frame(s, 0)
	sfx.play(s, "floor"); sfx.play(s, "boom"); sfx.play(s, "rip")
	near(played[1].props.gain, sfx.TIERS.low, "before boom")
	near(played[3].props.gain, sfx.TIERS.low * sfx.DUCK_GAIN, "after boom")
end)

t.case("a full frame still plays top sounds, and drops the rest", function()
	local s, played = recorder()
	sfx.frame(s, 0)
	for k = 1, sfx.MAX_PER_FRAME do sfx.play(s, "hit_x" .. k) end
	t.eq(sfx.play(s, "hit_more"), nil)
	t.eq(sfx.play(s, "boom"), "#boom")
	t.eq(sfx.play(s, "pickup_epic"), "#pickup_epic")
	t.eq(#played, sfx.MAX_PER_FRAME + 2)
end)

t.case("every gain is finite and within (0, 1] for any input", function()
	local s, played = recorder()
	local inputs = { { speed = 0 }, { speed = -5 }, { speed = 1e300 }, { speed = 0 / 0 }, { speed = math.huge },
		{ gain = 1 }, {}, nil }
	local now = 0
	for i = 1, 8 do
		for _, fam in ipairs({ "boom", "break_glass", "hit_glass", "floor" }) do
			sfx.frame(s, now); sfx.play(s, fam, inputs[i]); now = now + 0.01
		end
	end
	for _, p in ipairs(played) do
		local g = p.props.gain
		t.ok(g == g and g > 0 and g <= 1, "gain " .. tostring(g))
	end
end)

t.case("play returns the final gain it sent", function()
	local s, played = recorder()
	sfx.frame(s, 0)
	local id, gain = sfx.play(s, "hit_glass", { speed = 120 })
	t.eq(id, played[1].id)
	t.eq(gain, played[1].props.gain)
end)

t.case("a trimmed family plays below its tier, others at it", function()
	local s, played = recorder()
	sfx.frame(s, 0)
	sfx.play(s, "shift_up"); sfx.play(s, "floor")
	near(played[1].props.gain, sfx.TIERS.low * sfx.TRIM.shift_up, "shift")
	near(played[2].props.gain, sfx.TIERS.low, "floor")
	t.ok(sfx.TRIM.shift_up < 1 and sfx.TRIM.shift_down == sfx.TRIM.shift_up)
end)

t.case("an item's chime plays well under a wall breaking", function()
	local s, played = recorder()
	sfx.frame(s, 0)
	sfx.play(s, "break_steel")
	for _, r in ipairs({ "common", "rare", "epic" }) do sfx.play(s, "pickup_" .. r) end
	for k = 2, 4 do
		t.ok(played[k].props.gain <= played[1].props.gain * 0.3, played[k].id .. " at " .. played[k].props.gain)
	end
end)

return t.finish()
