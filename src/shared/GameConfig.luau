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
	BGM_ASSET_ID = 0, -- Sau khi upload release/audio/MidnightGavel.wav, điền ID âm thanh tại đây.
	MAP_FOLDER_NAME = "HauntedAuctionMap",
	DAY_PEEK_SEC = 10,
	DAY_BID_SEC = 18,
	NIGHT_HAUNT_SEC = 20,
	SETTLEMENT_SEC = 6,

	STARTING_COINS = 450,
	ONBOARDING_REWARD = 150,
	STARTING_SANITY = 100,
	MAX_RELICS_PER_PLAYER = 3,
	GALLERY_SLOTS = 8,

	MAX_REBIRTHS = 10,
	REBIRTH_MULT_PER_LEVEL = 0.25,
	MUSEUM_MAX_TROPHIES = 3,
	MUSEUM_BONUS_PER_TROPHY = 0.05,
	WEEKLY_QUEST_GOAL = 15,
	WEEKLY_QUEST_REWARD = 1500,
	GRAND_GALA_INTERVAL = 8,

	MUTATIONS = {
		NONE = { mult = 1.0, weight = 74 },
		GILDED = { mult = 1.35, weight = 14 },
		SPECTRAL = { mult = 1.60, weight = 8 },
		BLOODFORGED = { mult = 2.00, weight = 4 },
	},

	BEAM_SKINS = {
		{
			id = "classic", nameKey = "skin_classic", cost = 0,
			uvA = { 145, 48, 255 }, uvB = { 226, 147, 255 },
			sealA = { 35, 106, 255 }, sealB = { 128, 239, 255 },
		},
		{
			id = "emerald_crypt", nameKey = "skin_emerald", cost = 2500,
			uvA = { 16, 185, 129 }, uvB = { 167, 243, 208 },
			sealA = { 5, 150, 105 }, sealB = { 110, 231, 183 },
		},
		{
			id = "crimson_moon", nameKey = "skin_crimson", cost = 6000,
			uvA = { 225, 29, 72 }, uvB = { 253, 164, 175 },
			sealA = { 190, 18, 60 }, sealB = { 251, 191, 36 },
		},
		{
			id = "celestial_gold", nameKey = "skin_celestial", cost = 15000,
			uvA = { 245, 158, 11 }, uvB = { 254, 240, 138 },
			sealA = { 234, 179, 8 }, sealB = { 255, 255, 255 },
		},
	},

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
		{ required = 16, coins = 2500 },
		{ required = 24, coins = 6000 },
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
		-- Classic (1..8) — giữ nguyên [1] = relic_vase cho kiểm thử xác định
		{ nameKey = "relic_vase", rarity = "NORMAL", collection = "CLASSIC", baseValue = 160, income = 6, color = { 147, 197, 253 } },
		{ nameKey = "relic_clock", rarity = "NORMAL", collection = "CLASSIC", baseValue = 190, income = 7, color = { 217, 119, 6 } },
		{ nameKey = "relic_musicbox", rarity = "NORMAL", collection = "CLASSIC", baseValue = 210, income = 8, color = { 244, 114, 182 } },
		{ nameKey = "relic_crown", rarity = "RARE", collection = "CLASSIC", baseValue = 380, income = 16, color = { 250, 204, 21 } },
		{ nameKey = "relic_goblet", rarity = "RARE", collection = "CLASSIC", baseValue = 420, income = 18, color = { 244, 63, 94 } },
		{ nameKey = "relic_mirror", rarity = "CURSED", collection = "CLASSIC", baseValue = 340, income = 12, color = { 167, 139, 250 } },
		{ nameKey = "relic_doll", rarity = "CURSED", collection = "CLASSIC", baseValue = 360, income = 14, color = { 226, 232, 240 } },
		{ nameKey = "relic_mask", rarity = "CURSED", collection = "CLASSIC", baseValue = 460, income = 19, color = { 52, 211, 153 } },
		-- Victorian (9..12)
		{ nameKey = "relic_lantern", rarity = "NORMAL", collection = "VICTORIAN", baseValue = 230, income = 9, color = { 251, 191, 36 } },
		{ nameKey = "relic_locket", rarity = "RARE", collection = "VICTORIAN", baseValue = 460, income = 20, color = { 244, 114, 182 } },
		{ nameKey = "relic_portrait", rarity = "CURSED", collection = "VICTORIAN", baseValue = 490, income = 21, color = { 129, 140, 248 } },
		{ nameKey = "relic_brooch", rarity = "CURSED", collection = "VICTORIAN", baseValue = 520, income = 23, color = { 251, 113, 133 } },
		-- Egypt (13..16)
		{ nameKey = "relic_ushabti", rarity = "NORMAL", collection = "EGYPT", baseValue = 270, income = 11, color = { 56, 189, 248 } },
		{ nameKey = "relic_scarab", rarity = "RARE", collection = "EGYPT", baseValue = 560, income = 24, color = { 45, 212, 191 } },
		{ nameKey = "relic_ankh", rarity = "CURSED", collection = "EGYPT", baseValue = 600, income = 26, color = { 250, 204, 21 } },
		{ nameKey = "relic_canopic", rarity = "CURSED", collection = "EGYPT", baseValue = 680, income = 29, color = { 192, 132, 252 } },
		-- Edo (17..20)
		{ nameKey = "relic_fan", rarity = "NORMAL", collection = "EDO", baseValue = 310, income = 13, color = { 248, 113, 113 } },
		{ nameKey = "relic_netsuke", rarity = "RARE", collection = "EDO", baseValue = 640, income = 28, color = { 253, 186, 116 } },
		{ nameKey = "relic_kitsune", rarity = "CURSED", collection = "EDO", baseValue = 720, income = 31, color = { 244, 63, 94 } },
		{ nameKey = "relic_katana", rarity = "CURSED", collection = "EDO", baseValue = 780, income = 34, color = { 148, 163, 184 } },
		-- Mythic (21..24)
		{ nameKey = "relic_chalice", rarity = "RARE", collection = "MYTHIC", baseValue = 880, income = 38, color = { 225, 29, 72 } },
		{ nameKey = "relic_grimoire", rarity = "CURSED", collection = "MYTHIC", baseValue = 960, income = 41, color = { 139, 92, 246 } },
		{ nameKey = "relic_hourglass", rarity = "RARE", collection = "MYTHIC", baseValue = 1080, income = 45, color = { 250, 204, 21 } },
		{ nameKey = "relic_scepter", rarity = "CURSED", collection = "MYTHIC", baseValue = 1200, income = 48, color = { 52, 211, 153 } },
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
		Vector3.new(-24, 0.5, 2),
		Vector3.new(24, 0.5, 2),
		Vector3.new(-24, 0.5, 29),
		Vector3.new(24, 0.5, 29),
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

function GameConfig.uvRebateRatio(level: number): number
	return 0.05 + math.clamp(level, 0, 5) * 0.03
end

function GameConfig.rebirthCost(rebirths: number): number
	return math.floor(5000 * (2 ^ math.clamp(rebirths, 0, 10)))
end

function GameConfig.mutationMult(mutation: string?): number
	if mutation == "GILDED" then
		return GameConfig.MUTATIONS.GILDED.mult
	elseif mutation == "SPECTRAL" then
		return GameConfig.MUTATIONS.SPECTRAL.mult
	elseif mutation == "BLOODFORGED" then
		return GameConfig.MUTATIONS.BLOODFORGED.mult
	end
	return GameConfig.MUTATIONS.NONE.mult
end

function GameConfig.getSkinSpec(skinId: string?)
	for _, spec in ipairs(GameConfig.BEAM_SKINS) do
		if spec.id == skinId then
			return spec
		end
	end
	return GameConfig.BEAM_SKINS[1]
end

return GameConfig
