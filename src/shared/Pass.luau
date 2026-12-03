-- The season pass (Config.Pass, design 13): which pass runs and when it ends, its level from the pass XP, the reward
-- of every level on the free and the premium track (its emotes its own, the rest the same in every pass), and what its
-- Robux products buy. A player is level 1 from the start, so its first reward is waiting for him. A new pass starts his
-- progress over and gives him the rewards he reached and left unclaimed, the premium ones if he bought its track.

local Config = require(script.Parent.Config)

local SETTINGS = Config.Pass
local DAY = 86400

local Pass = {}

export type Reward = { Gems: number? } | { Boost: number? } | { Hero: string? } | { Emote: string }

-- The Netherlands' hours ahead of UTC at `t`: two in summer time (from 01:00 UTC on the last Sunday of March to the
-- last Sunday of October), else one.
local function dutchOffset(t: number): number
	local year = (os.date("!*t", t) :: any).year
	local function lastSunday(month: number): number
		local day31 = os.time({ year = year, month = month, day = 31, hour = 1, min = 0, sec = 0 } :: any)
		return day31 - ((os.date("!*t", day31) :: any).wday - 1) * DAY
	end
	return if t >= lastSunday(3) and t < lastSunday(10) then 2 else 1
end

-- When pass `number` (1 the first) begins (os.time): the launch's Friday plus `Weeks` weeks for each before it, at
-- `Hour` o'clock Dutch time.
local function startOf(number: number): number
	local launch = SETTINGS.Launch :: any
	local midnight = os.time({ year = launch.year, month = launch.month, day = launch.day, hour = 0, min = 0, sec = 0 })
	local utc = midnight + (number - 1) * SETTINGS.Weeks * 7 * DAY + SETTINGS.Hour * 3600
	return utc - dutchOffset(utc - 3 * 3600) * 3600
end

-- The pass running at `now` (os.time, now when not given): its number (0 the test pass before the launch), when it
-- began (nil for the test pass) and when it ends (nil while the launch is not known).
function Pass.current(now: number?): (number, number?, number?)
	local t = math.floor(now or os.time())
	if not SETTINGS.Launch then
		return 0, nil, nil
	end
	local first = startOf(1)
	if t < first then
		return 0, nil, first
	end
	local n = 1 + (t - first) // (SETTINGS.Weeks * 7 * DAY)
	-- Summer time moves the hour against UTC: step to the pass that holds `t`.
	while n > 1 and t < startOf(n) do
		n -= 1
	end
	while t >= startOf(n + 1) do
		n += 1
	end
	return n, startOf(n), startOf(n + 1)
end

-- When the pass running at `now` ends (os.time), or nil while the launch is not known.
function Pass.endsAt(now: number?): number?
	local _, _, ends = Pass.current(now)
	return ends
end

-- `seconds` left for the screen: in days, on the last day in hours, in the last hour in minutes.
function Pass.left(seconds: number): string
	local function count(n: number, unit: string): string
		return n .. " " .. unit .. (if n == 1 then "" else "S")
	end
	if seconds > DAY then
		return count(math.ceil(seconds / DAY), "DAY")
	elseif seconds > 3600 then
		return count(math.ceil(seconds / 3600), "HOUR")
	end
	return count(math.max(1, math.ceil(seconds / 60)), "MINUTE")
end

-- The pass's name for the screen: "BATTLE PASS 3", or "BATTLE PASS" before the launch.
function Pass.name(number: number): string
	return if number == 0 then "BATTLE PASS" else "BATTLE PASS " .. number
end

-- The level of `xp`, the XP into it and what the next asks (both 0 at the last level).
function Pass.level(xp: number): (number, number, number)
	local level = math.min(SETTINGS.Levels, 1 + xp // SETTINGS.XpPerLevel)
	if level >= SETTINGS.Levels then
		return SETTINGS.Levels, 0, 0
	end
	return level, xp - (level - 1) * SETTINGS.XpPerLevel, SETTINGS.XpPerLevel
end

-- What pass `number`'s `track` ("Free" or "Premium") has of `kind` ("Emotes" or "Heroes") at `level`, if anything.
local function at(kind: string, number: number, track: string, level: number): string?
	local named = (SETTINGS :: any)[kind][number]
	local index = table.find((SETTINGS :: any)[if kind == "Emotes" then "EmoteLevels" else "HeroLevels"][track], level)
	return if named and index then named[track][index] else nil
end

-- The free track of pass `number` (the one running now when not given): its heroes and emotes, boosts at BoostLevels
-- and a few gems at the rest.
function Pass.free(level: number, number: number?): Reward
	local n = number or Pass.current()
	local hero = at("Heroes", n, "Free", level)
	local emote = at("Emotes", n, "Free", level)
	if hero then
		return { Hero = hero }
	elseif emote then
		return { Emote = emote }
	elseif table.find(SETTINGS.BoostLevels, level) then
		return { Boost = SETTINGS.Boost }
	end
	return { Gems = SETTINGS.FreeGems }
end

-- The premium track: its heroes and emotes, and more gems at the rest.
function Pass.premium(level: number, number: number?): Reward
	local n = number or Pass.current()
	local hero = at("Heroes", n, "Premium", level)
	local emote = at("Emotes", n, "Premium", level)
	if hero then
		return { Hero = hero }
	elseif emote then
		return { Emote = emote }
	end
	return { Gems = if table.find(SETTINGS.BigLevels, level) then SETTINGS.PremiumBigGems else SETTINGS.PremiumGems }
end

-- Gives `data` (a Profile.Data) the pass reward `reward`; a hero it already owns pays HeroGems instead.
function Pass.grant(data: any, reward: Reward)
	local r = reward :: any
	if r.Gems then
		data.Gems += r.Gems
	elseif r.Boost then
		data.Pass.BoostUntil = math.max(os.time(), data.Pass.BoostUntil) + r.Boost
	elseif r.Hero and Config.Heroes[r.Hero] then
		if data.Heroes[r.Hero] or Config.Heroes[r.Hero].Starter then
			data.Gems += SETTINGS.HeroGems
		else
			data.Heroes[r.Hero] = true
		end
	elseif r.Emote and Config.Emotes.List[r.Emote] then
		data.Emotes[r.Emote] = true
	end
end

-- Starts `data`'s pass over when another has begun since its last (its Number), first giving it the rewards it
-- reached and left unclaimed, on the premium track too if it bought it; a running boost goes on. Whether it started
-- over.
function Pass.refresh(data: any, now: number?): boolean
	local number = Pass.current(now)
	local pass = data.Pass
	if pass.Number == number then
		return false
	end
	local reached = Pass.level(pass.Xp)
	for level = 1, reached do
		local key = tostring(level)
		if not pass.Claimed[key] then
			Pass.grant(data, Pass.free(level, pass.Number))
		end
		if pass.Premium and not pass.PremiumClaimed[key] then
			Pass.grant(data, Pass.premium(level, pass.Number))
		end
	end
	data.Pass = {
		Number = number,
		Xp = 0,
		Claimed = {},
		BoostUntil = data.Pass.BoostUntil,
		Premium = false,
		PremiumClaimed = {},
	}
	return true
end

-- The offer of `levels` levels for Robux (Config.Pass.Skips), if they are sold.
function Pass.skip(levels: number): any
	local product = SETTINGS.Skips[levels]
	if not product then
		return nil
	end
	return { Robux = levels * SETTINGS.SkipRobux, Product = product, Premium = false, Levels = levels }
end

-- The pass product (Config.Pass.Products, or levels of Skips) sold as Developer Product `product`, if one is.
function Pass.product(product: number): any
	for _, offer in SETTINGS.Products do
		if offer.Product == product then
			return offer
		end
	end
	local levels = table.find(SETTINGS.Skips, product)
	return if levels then Pass.skip(levels) else nil
end

-- How many levels `data` can still go up in its pass.
function Pass.levelsLeft(data: any): number
	return SETTINGS.Levels - (Pass.level(data.Pass.Xp))
end

-- Gives `data` what pass product `offer` buys in the pass running: its premium track and its levels, each level the
-- whole of one with what he had into it kept, so their rewards wait to be claimed. What it can no longer give, a premium
-- track he has already or levels past the last, pays its share of the price back in gems, a gem for a Robux. Returns
-- those gems.
function Pass.buy(data: any, offer: any): number
	Pass.refresh(data)
	local pass = data.Pass
	local premiumPart = if offer.Premium then math.min(offer.Robux, SETTINGS.Products.Premium.Robux) else 0
	local back = 0
	if offer.Premium then
		if pass.Premium then
			back += premiumPart
		end
		pass.Premium = true
	end
	if offer.Levels > 0 then
		local gained = math.min(offer.Levels, Pass.levelsLeft(data))
		pass.Xp = math.min(pass.Xp + gained * SETTINGS.XpPerLevel, (SETTINGS.Levels - 1) * SETTINGS.XpPerLevel)
		back += math.floor((offer.Robux - premiumPart) * (offer.Levels - gained) / offer.Levels)
	end
	data.Gems += back
	return back
end

return Pass
