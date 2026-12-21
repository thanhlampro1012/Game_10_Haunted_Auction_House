--!strict
-- src/shared/GameTypes.luau
-- Khai báo kiểu dữ liệu nghiêm ngặt (--!strict) cho Game 10: Haunted Auction House

export type LangCode = "en" | "vi"
export type DayNightPhase = "PEEK" | "BIDDING" | "NIGHT_HAUNT" | "SETTLEMENT"
export type RelicRarity = "NORMAL" | "RARE" | "CURSED" | "PURIFIED"
export type RelicMutation = "NONE" | "GILDED" | "SPECTRAL" | "BLOODFORGED"
export type RelicCollection = "CLASSIC" | "VICTORIAN" | "EGYPT" | "EDO" | "MYTHIC"

export type RelicItem = {
	id: string,
	nameKey: string,
	rarity: RelicRarity,
	mutation: RelicMutation,
	baseValue: number,
	incomePerSec: number,
	curseLevel: number,
	pedestalIndex: number,
	purified: boolean,
	sold: boolean,
	colorRgb: { number },
}

export type SavedRelic = {
	nameKey: string,
	rarity: RelicRarity,
	mutation: RelicMutation,
	baseValue: number,
	incomePerSec: number,
	pedestalIndex: number,
	curseLevel: number,
	purified: boolean,
}

type VaultBid = {
	vaultIndex: number,
	labelKey: string,
	currentBid: number,
	highestBidderId: number,
	highestBidderName: string,
	leaderIsBot: boolean,
}

export type AuctionVault = VaultBid & {
	trueRarity: RelicRarity,
	mutation: RelicMutation,
	relicNameKey: string,
	baseValue: number,
	startingBid: number,
	peekedBy: { [number]: boolean },
	uvNoise: number,
}

export type VaultSnapshot = VaultBid & {
	clueTextEn: string,
	clueTextVi: string,
	scanned: boolean,
	mutation: RelicMutation?,
}

export type GallerySummary = {
	ownerId: number,
	ownerName: string,
	slotIndex: number,
	passiveIncome: number,
	relicCount: number,
	hauntedCount: number,
	rebirths: number,
}

export type Codex = { [string]: { seen: boolean, purified: boolean } }

export type PlayerSnapshot = {
	codexUnlocked: Codex,
	codexRewards: { [string]: boolean },
	achievements: { [string]: boolean },
	onboardingStep: number?,
	availableCoins: number,
	coins: number,
	wins: number,
	purifiedTotal: number,
	streak: number,
	sanity: number,
	passiveIncome: number,
	relics: { RelicItem },
	upgrades: { [string]: number },
	dailyClaimed: number,
	dailyClaimedToday: boolean,
	dailyQuestProgress: number,
	dailyQuestGoal: number,
	dailyQuestClaimed: boolean,
	weeklyQuestProgress: number,
	weeklyQuestGoal: number,
	weeklyQuestClaimed: boolean,
	seasonWeek: number,
	seasonHoursLeft: number,
	seasonPurified: number,
	rebirths: number,
	rebirthCost: number,
	rebirthQuote: number?,
	prestigeMult: number,
	museumTrophies: { string },
	museumBonusPct: number,
	unlockedSkins: { [string]: boolean },
	equippedSkin: string,
	vipPass: boolean,
	doubleCoins: boolean,
	autoUvPass: boolean,
}

export type BotReaction = { key: string, name: string }

export type SealEffect = { serial: number, galleryIndex: number, pedestalIndex: number, skinId: string? }

export type VaultWinEffect = { serial: number, vaultIndex: number, galleryIndex: number }

export type TradeOffer = {
	items: { RelicItem },
	coins: number,
	locked: boolean,
	confirmed: boolean,
}

export type TradeSnapshot = {
	sessionId: number,
	revision: number,
	status: "incoming" | "outgoing" | "active",
	partner: string,
	mine: TradeOffer,
	theirs: TradeOffer,
	countdown: number?,
}

export type StatePayload = {
	phase: DayNightPhase,
	phaseTimer: number,
	roundNumber: number,
	isBloodMoon: boolean,
	isGrandGala: boolean,
	sealEffect: SealEffect?,
	lastAuctionWinner: VaultWinEffect?,
	activeVaultIndex: number,
	bidReactions: { BotReaction }?,
	vaults: { VaultSnapshot },
	galleries: { GallerySummary },
	playerData: PlayerSnapshot,
	topHauntMessageEn: string,
	topHauntMessageVi: string,
}

return {}
