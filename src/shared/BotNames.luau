-- The names bots play under, as players' names (owner, 2026-12-18), with an account level each. A match draws them
-- from NAMES shuffled by its seed (the one Shared.Lineup.botOrder shuffles the bots' heroes by), so the lobby's cards
-- (VersusView) and the match (BotService, MatchSetup.slots) give its bots the same ones: a team's n-th bot takes the
-- shuffle's n-th name of its side, Blue the odd ones and Red the even ones, so no name is in a match twice.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local BotNames = {}

local NAMES = {
	"xShadowKing_09",
	"Lunaa_Bloxx",
	"kaden2013yt",
	"NoobSlayer_77",
	"itzMiaaa",
	"BlazeRunner_X",
	"coolkid4729",
	"Zyroxx_",
	"pixel_panda21",
	"DarkKnight_RBX",
	"sophieplayz_11",
	"TTV_Fr0sty",
	"Jaylen_Ballin",
	"mxrcus_7",
	"ItsJustAlex09",
	"LiamTheGamer_2",
	"CrypticWolf_",
	"bubblegum_bea",
	"SkyHopper99",
	"vxlt_r",
	"emmaxo_luv",
	"Ryzenn",
	"GhostlyTwix",
	"Tobi_Lionheart",
	"Zaynn_x3",
	"FrostByte_07",
	"noahpro_1234",
	"KawaiiCatz_",
	"DragonSlayer_Kai",
	"miloo_fn",
	"starrynxght_",
	"OliverOP_20",
	"Nxva_Bloxian",
	"CaptainCrunch_44",
	"lil_saucy_K",
	"Ezzy_Blox",
	"TurboTom_9",
	"MysticMaya_",
	"Krxzy_v2",
	"Luca_Ttv",
	"xXSniperXx_01",
	"peachy_lilly",
	"Bxrry_Bxnny",
	"Sh4d0wSt3p",
	"Ayden_2012",
	"Jxsh_Clutch",
	"n1ghtf4ll_",
	"Rubyy_Rose",
	"DaKidKev",
	"Vortexx_Ace",
}
local LEVELS = { 4, 38 }

-- The name and account level of `team`'s `n`-th bot in the match of `seed`.
function BotNames.of(seed: number, team: string, n: number): (string, number)
	local order = table.clone(NAMES)
	local random = Random.new(seed)
	for index = #order, 2, -1 do
		local other = random:NextInteger(1, index)
		order[index], order[other] = order[other], order[index]
	end
	local side = table.find(Config.TeamOrder, team) or 1
	local index = (2 * (n - 1) + side - 1) % #order + 1
	return order[index], Random.new(seed + index):NextInteger(LEVELS[1], LEVELS[2])
end

return BotNames
