-- A player's record of leaving matches (Config.Leavers, as League of Legends' LeaverBuster), kept in his profile
-- (Profile.Data.Leaver): his strikes and when he last left, the delay before each search he still has to sit through
-- and for how many matches, a lockout from every queue till when, the ranked matches still at less LP, and when his LP
-- was last given back for a leaver on his team. Used by the match (MatchEnd) and by the queue (QueueService).

local Config = require(script.Parent.Config)

local Leavers = {}

local SETTINGS = Config.Leavers

export type Record = {
	Strikes: number,
	Last: number,
	Delay: number,
	Games: number,
	LockUntil: number,
	LpGames: number,
	Refund: number,
}

-- What a leave left behind for its match to take back (MatchEnd: he came back and his team won): the record, his rank
-- and his games before it, and the match it was (its server's PrivateServerId).
export type Open = { Match: string, Record: Record, Rank: any, Games: number }

function Leavers.new(): Record
	return { Strikes = 0, Last = 0, Delay = 0, Games = 0, LockUntil = 0, LpGames = 0, Refund = 0 }
end

function Leavers.copy(record: Record): Record
	return table.clone(record)
end

-- Takes off the strikes `record` has been forgiven by `now`: one for every Forgive seconds without leaving.
function Leavers.forgive(record: Record, now: number)
	if record.Strikes <= 0 then
		return
	end
	local steps = math.floor((now - record.Last) / SETTINGS.Forgive)
	if steps > 0 then
		record.Strikes = math.max(0, record.Strikes - steps)
		record.Last += steps * SETTINGS.Forgive
	end
end

-- Gives `record` a strike for a leave at `now`: "Warning" for the first, else "Delay" or "Lockout" by its tier. A
-- ranked leave also lowers his LP in his next ranked matches.
function Leavers.strike(record: Record, now: number, ranked: boolean): string
	Leavers.forgive(record, now)
	record.Strikes = math.min(record.Strikes + 1, #SETTINGS.Tiers + 1)
	record.Last = now
	if ranked then
		record.LpGames = SETTINGS.Ranked.Games
	end
	local tier = SETTINGS.Tiers[record.Strikes - 1]
	if not tier then
		return "Warning"
	end
	if tier.Lockout then
		local after = SETTINGS.Tiers[SETTINGS.AfterLockout]
		record.LockUntil = now + tier.Lockout
		record.Delay, record.Games = after.Delay, after.Games
		return "Lockout"
	end
	record.Delay, record.Games = tier.Delay, tier.Games
	return "Delay"
end

-- Whether `record` keeps him out of every queue at `now` (till when), and the delay before his next search.
function Leavers.penalty(record: Record, now: number): (number?, number)
	if record.LockUntil > now then
		return record.LockUntil, record.Delay
	end
	return nil, if record.Games > 0 then record.Delay else 0
end

-- A match he played to its end, long enough to count off one of his delayed searches.
function Leavers.counted(record: Record)
	if record.Games > 0 then
		record.Games -= 1
		if record.Games == 0 then
			record.Delay = 0
		end
	end
end

-- The LP a ranked match of his takes off its change (less gained, more lost), counting it off.
function Leavers.lp(record: Record): number
	if record.LpGames <= 0 then
		return 0
	end
	record.LpGames -= 1
	return SETTINGS.Ranked.Lp
end

-- Whether his LP can be given back for a leaver on his team at `now`.
function Leavers.canRefund(record: Record, now: number): boolean
	return now - record.Refund >= SETTINGS.RefundEvery
end

local function minutes(seconds: number): string
	local m = math.round(seconds / 60)
	return m .. (if m == 1 then " minute" else " minutes")
end

local function span(seconds: number): string
	local days = math.round(seconds / 86400)
	if days >= 7 and days % 7 == 0 then
		local weeks = days // 7
		return weeks .. (if weeks == 1 then " week" else " weeks")
	elseif days >= 1 then
		return days .. (if days == 1 then " day" else " days")
	end
	return minutes(seconds)
end

-- A penalty's notice, in a box he closes himself (Lobby.Menu's penalty), short and plain as League of Legends'
-- LeaverBuster tells it (owner, 2026-12-11).
export type Tell = { Title: string, Text: string }

-- What he is told of the strike `kind` (Leavers.strike) `record` now has.
function Leavers.told(record: Record, kind: string, now: number): Tell
	if kind == "Warning" then
		return { Title = "WARNING", Text = "You left a match. Leaving another gives you a penalty." }
	end
	local matches = if record.Games == 1 then "your next match" else "each of your next " .. record.Games .. " matches"
	if kind == "Lockout" then
		return {
			Title = "PENALTY",
			Text = string.format(
				"You left too many matches. No matchmaking for %s, then a queue delay of %s before %s.",
				span(record.LockUntil - now),
				minutes(record.Delay),
				matches
			),
		}
	end
	return {
		Title = "PENALTY",
		Text = string.format("You left a match. Queue delay: %s before %s.", minutes(record.Delay), matches),
	}
end

-- Why `record` keeps him out of the queue till `untilAt`, as `who` ("You" or a party member's name).
function Leavers.locked(who: string, untilAt: number, now: number): string
	local left = untilAt - now
	local hours = math.ceil(left / 3600)
	local wait = if left >= 86400
		then span(left)
		elseif left >= 3600 then hours .. (if hours == 1 then " hour" else " hours")
		else minutes(math.max(60, left))
	return (if who == "You" then "Matchmaking locked: " else "Matchmaking locked for " .. who .. ": ")
		.. wait
		.. " left."
end

return Leavers
