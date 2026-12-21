--!strict
-- src/shared/GameConfig.luau
-- Cấu hình cân bằng kinh tế, đấu giá, AI Bot và bản đồ 3D cho Haunted Auction House

export type AuctionBot = {
	id: number,
	name: string,
	style: "bluffer" | "hunter" | "bargain",
	bidChance: number,
	maxRatio: number,
	bluffChance: number?,
	normalChance: number?,
	largeRaiseChance: number?,
	bidKey: string,
	counterKey: string?,
	returnKey: string?,
	foldKey: string,
}

local GameConfig = {
	MAP_FOLDER_NAME = "HauntedAuctionMap",
	DAY_PEEK_SEC = 10,
	DAY_BID_SEC = 18,
	NIGHT_HAUNT_SEC = 20,
	SETTLEMENT_SEC = 6,

	STARTING_COINS = 450,
	ONBOARDING_REWARD = 150,
	STARTING_SANITY = 100,
	MAX_RELICS_PER_PLAYER = 3,
	GALLERY_SLOTS = 4,

	BID_INCREMENTS = { 25, 100, 250 },
	CURSE_RATE_PER_SEC = 7.5,
	PURIFY_INCOME_MULT = 3.0,
	SEAL_BONUS = 140,
	BLOOD_MOON = {
		interval = 4,
		curseRateMult = 1.35,
		incomeMult = 4,
		sealBonus = 250,
	},
	DUMP_VALUE_RATIO = 0.55,
	HAUNT_SANITY_PENALTY = 18,

	AI_INTRO = { rounds = 2, maxBids = 2, maxRatio = 0.8, quietSeconds = 3 },
	AI_BOTS = {
		{
			id = -101, name = "BaronVex", style = "bluffer",
			bidChance = 0.25, bluffChance = 0.5, maxRatio = 1.15,
			bidKey = "bot_baron_bid", foldKey = "bot_baron_fold",
			counterKey = "bot_baron_counter", returnKey = "bot_baron_return",
		},
		{
			id = -102, name = "LadyMira", style = "hunter",
			bidChance = 0.88, normalChance = 0.1, largeRaiseChance = 0.6, maxRatio = 1.35,
			bidKey = "bot_mira_bid", foldKey = "bot_mira_fold",
			counterKey = "bot_mira_counter", returnKey = "bot_mira_return",
		},
		{
			id = -103, name = "CheapBob", style = "bargain",
			bidChance = 0.8, maxRatio = 0.75,
			bidKey = "bot_bob_bid", foldKey = "bot_bob_fold",
		},
	} :: { AuctionBot },

	CODEX_REWARDS = {
		{ required = 4, coins = 300 },
		{ required = 8, coins = 1000 },
	},
	-- Đặt badgeId của experience sau khi tạo badge trên Creator Dashboard.
	ACHIEVEMENTS = {
		{ key = "first_win", badgeId = 0 },
		{ key = "first_seal", badgeId = 0 },
		{ key = "exorcist_10", badgeId = 0 },
		{ key = "blood_moon_survivor", badgeId = 0 },
		{ key = "coin_tycoon", badgeId = 0 },
		{ key = "master_collector", badgeId = 0 },
	},

	RELIC_CATALOG = {
		{ nameKey = "relic_vase", rarity = "NORMAL", baseValue = 160, income = 6, color = { 147, 197, 253 } },
		{ nameKey = "relic_clock", rarity = "NORMAL", baseValue = 190, income = 7, color = { 217, 119, 6 } },
		{ nameKey = "relic_musicbox", rarity = "NORMAL", baseValue = 210, income = 8, color = { 244, 114, 182 } },
		{ nameKey = "relic_crown", rarity = "RARE", baseValue = 380, income = 16, color = { 250, 204, 21 } },
		{ nameKey = "relic_goblet", rarity = "RARE", baseValue = 420, income = 18, color = { 244, 63, 94 } },
		{ nameKey = "relic_mirror", rarity = "CURSED", baseValue = 340, income = 12, color = { 167, 139, 250 } },
		{ nameKey = "relic_doll", rarity = "CURSED", baseValue = 360, income = 14, color = { 226, 232, 240 } },
		{ nameKey = "relic_mask", rarity = "CURSED", baseValue = 460, income = 19, color = { 52, 211, 153 } },
	},

	F2P_UPGRADES = {
		{ id = "uv_lens", nameKey = "upg_uv_lens", baseCost = 180, stepCost = 140, maxLevel = 5 },
		{ id = "fast_seal", nameKey = "upg_fast_seal", baseCost = 220, stepCost = 160, maxLevel = 5 },
		{ id = "vip_pedestal", nameKey = "upg_vip_pedestal", baseCost = 300, stepCost = 220, maxLevel = 5 },
		{ id = "sanity_shield", nameKey = "upg_sanity_shield", baseCost = 200, stepCost = 150, maxLevel = 5 },
	},

	GIFTCODES = {
		AUCTION10 = 250,
		GHOSTBID = 300,
		CURSEFREE = 400,
	},

	DAILY_REWARDS = { 100, 150, 220, 300, 400, 550, 800 },
	DAILY_QUEST_GOAL = 3,
	DAILY_QUEST_REWARD = 320,

	VAULT_POSITIONS = {
		Vector3.new(-16, 4.5, -24),
		Vector3.new(0, 4.5, -24),
		Vector3.new(16, 4.5, -24),
	},

	GALLERY_ORIGINS = {
		Vector3.new(-24, 0.5, 16),
		Vector3.new(-8, 0.5, 16),
		Vector3.new(8, 0.5, 16),
		Vector3.new(24, 0.5, 16),
	},

	SEALING_ALTAR_POS = Vector3.new(0, 1.5, 2),
}

-- Local Server có thể dùng UserId âm. Chỉ gửi mã nguyên dương trên TradeAction.
function GameConfig.tradeTargetId(userId: number): number
	return if userId < 0 then 2^48 - userId else userId
end

function GameConfig.sealCost(level: number): number
	return math.max(20, 60 - level * 8)
end

function GameConfig.quickSaleValue(baseValue: number, doubleCoins: boolean): number
	local amount = math.floor(baseValue * GameConfig.DUMP_VALUE_RATIO)
	return if doubleCoins then amount * 2 else amount
end

return GameConfig
