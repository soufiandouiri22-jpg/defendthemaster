-- What the menu asks of the server (Net.Menu, a RemoteFunction answering { ok, error?, ... }): buying a hero for gems
-- (Shared.HeroShop), choosing the favourite for the podium, claiming a reward of the season pass (Shared.Pass), filling
-- the emote wheel's slots (Profile.wheel) and marking new emotes seen, marking the one-time tips and a promotion seen,
-- saving the settings, and reading the ladder (Ladder). The server checks everything; the client only shows the answer and
-- the new data (ProfileService). Settings are saved in a match too.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local HeroShop = require(ReplicatedStorage.Shared.HeroShop)
local Pass = require(ReplicatedStorage.Shared.Pass)
local Profile = require(ReplicatedStorage.Shared.Profile)
local Ranks = require(ReplicatedStorage.Shared.Ranks)
local Ladder = require(script.Parent.Ladder)
local ProfileService = require(script.Parent.ProfileService)
local Remote = require(script.Parent.Remote)

local MenuService = {}

type Answer = { ok: boolean, error: string?, [string]: any }

local function fail(message: string): Answer
	return { ok = false, error = message }
end

local function buyHero(player: Player, hero: any): Answer
	if typeof(hero) ~= "string" or not HeroShop.forSale(hero) then
		return fail("This hero is not for sale.")
	end
	local price = Config.Heroes[hero].Price
	return ProfileService.update(player, function(data): Answer
		if Profile.owns(data, hero) then
			return fail("You already own " .. hero .. ".")
		elseif data.Gems < price then
			return fail("Not enough gems.")
		end
		data.Gems -= price
		data.Heroes[hero] = true
		return { ok = true }
	end) or fail("Your data is still loading.")
end

local function favourite(player: Player, hero: any): Answer
	if typeof(hero) ~= "string" then
		return fail("Unknown hero.")
	end
	return ProfileService.update(player, function(data): Answer
		if not Profile.owns(data, hero) then
			return fail("You do not own this hero.")
		end
		data.Favourite = hero
		return { ok = true }
	end) or fail("Your data is still loading.")
end

local function claim(player: Player, level: any, track: any): Answer
	if typeof(level) ~= "number" or level % 1 ~= 0 or level < 1 or level > Config.Pass.Levels then
		return fail("Unknown reward.")
	end
	if track ~= "Free" and track ~= "Premium" then
		return fail("Unknown reward.")
	end
	return ProfileService.update(player, function(data): Answer
		if Pass.refresh(data) then
			return fail("A new pass has begun.")
		end
		local premium = track == "Premium"
		local claimed = if premium then data.Pass.PremiumClaimed else data.Pass.Claimed
		local key = tostring(level)
		if premium and not data.Pass.Premium then
			return fail("Buy the battle pass first.")
		elseif claimed[key] then
			return fail("Already claimed.")
		elseif (Pass.level(data.Pass.Xp)) < level then
			return fail("Reach level " .. level .. " first.")
		end
		claimed[key] = true
		local number = data.Pass.Number
		Pass.grant(data, if premium then Pass.premium(level, number) else Pass.free(level, number))
		return { ok = true }
	end) or fail("Your data is still loading.")
end

-- Puts emote `id` in the wheel's slot `slot` (one of Profile.wheel's: until they are all full every emote is in);
-- one already in another slot trades places with what was there.
local function emoteSlot(player: Player, slot: any, id: any): Answer
	if typeof(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > Config.Emotes.Slots then
		return fail("Unknown slot.")
	elseif typeof(id) ~= "string" then
		return fail("Unknown emote.")
	end
	return ProfileService.update(player, function(data): Answer
		if not Profile.hasEmote(data, id) then
			return fail("You do not have this emote.")
		end
		local wheel = Profile.wheel(data)
		if slot > #wheel then
			return fail("Unknown slot.")
		end
		local was = table.find(wheel, id)
		if was then
			wheel[was] = wheel[slot]
		end
		wheel[slot] = id
		data.Wheel = wheel
		return { ok = true, wheel = table.clone(wheel) }
	end) or fail("Your data is still loading.")
end

-- Marks every emote the player has as seen (Profile.newEmote), once he has looked at them in the lobby's wheel.
local function emotesSeen(player: Player): Answer
	return ProfileService.update(player, function(data): Answer
		for _, id in Profile.emotes(data) do
			if Profile.newEmote(data, id) then
				data.SeenEmotes[id] = true
			end
		end
		return { ok = true }
	end) or fail("Your data is still loading.")
end

-- Marks the one-time tip `id` seen (the first matches' Tips, the lobby's Lobby.Hints).
local function hintSeen(player: Player, id: any): Answer
	if typeof(id) ~= "string" or #id > 24 then
		return fail("Unknown hint.")
	end
	return ProfileService.update(player, function(data): Answer
		data.SeenHints[id] = true
		return { ok = true }
	end) or fail("Your data is still loading.")
end

-- Marks the promotion he was crowned with in the lobby (Lobby.Promotion) seen.
local function promotionSeen(player: Player): Answer
	return ProfileService.update(player, function(data): Answer
		data.Promotion = nil
		return { ok = true }
	end) or fail("Your data is still loading.")
end

local function settings(player: Player, values: any): Answer
	if typeof(values) ~= "table" then
		return fail("Bad settings.")
	end
	return ProfileService.update(player, function(data): Answer
		local defaults = Profile.defaultSettings() :: any
		local saved = data.Settings :: any
		for key, default in defaults do
			local value = values[key]
			if typeof(default) == "number" and typeof(value) == "number" and value == value then
				saved[key] = math.clamp(math.round(value * 100) / 100, 0, 1)
			elseif
				typeof(default) == "boolean" and typeof(value) == "boolean"
				or typeof(default) == "string" and table.find(Profile.CHOICES[key] or {}, value)
			then
				saved[key] = value
			end
		end
		-- Only the editor's buttons, each with its place in reach and its size in range.
		local layout = values.TouchLayout
		if typeof(layout) == "table" then
			local kept = {}
			local sizes = Profile.TOUCH_SIZES
			for _, id in Profile.TOUCH_BUTTONS do
				local spot = layout[id]
				if typeof(spot) == "table" then
					local x, y, s = tonumber(spot.X), tonumber(spot.Y), tonumber(spot.S)
					if x and y and s and x == x and y == y and s == s then
						kept[id] = {
							X = math.clamp(math.round(x), 0, Profile.TOUCH_REACH),
							Y = math.clamp(math.round(y), 0, Profile.TOUCH_REACH),
							S = math.clamp(math.round(s * 100) / 100, sizes.Min, sizes.Max),
						}
					end
				end
			end
			saved.TouchLayout = kept
		end
		return { ok = true }
	end) or fail("Your data is still loading.")
end

local function ladder(player: Player, tab: any): Answer
	local data = ProfileService.get(player)
	local entries = if tab == "Friends" then Ladder.friends(player) else Ladder.top()
	local you = nil
	if data and data.Rank.Games > 0 then
		you = { position = Ladder.position(player.UserId), score = Ranks.score(data.Rank) }
	end
	return { ok = true, entries = entries, you = you }
end

local ACTIONS: { [string]: (player: Player, ...any) -> Answer } = {
	BuyHero = buyHero,
	Favourite = favourite,
	Claim = claim,
	EmoteSlot = emoteSlot,
	EmotesSeen = emotesSeen,
	HintSeen = hintSeen,
	PromotionSeen = promotionSeen,
	Settings = settings,
	Ladder = ladder,
}

function MenuService.start()
	Remote.func("Menu", 4, function(player, action, ...)
		local handler = typeof(action) == "string" and ACTIONS[action]
		if not handler then
			return fail("Unknown request.")
		end
		local ok, answer = pcall(handler, player, ...)
		if not ok then
			warn("[MenuService]", action, answer)
			return fail("Something went wrong. Try again.")
		end
		return answer
	end)
end

return MenuService
