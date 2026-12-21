--!strict
-- src/shared/GameTypes.luau
-- Khai báo kiểu dữ liệu nghiêm ngặt (--!strict) cho Game 10: Haunted Auction House

export type LangCode = "en" | "vi"
export type DayNightPhase = "PEEK" | "BIDDING" | "NIGHT_HAUNT" | "SETTLEMENT"
export type RelicRarity = "NORMAL" | "RARE" | "CURSED" | "PURIFIED"

export type RelicItem = {
	id: string,
	nameKey: string,
	rarity: RelicRarity,
	baseValue: number,
	incomePerSec: number,
	curseLevel: number,
	pedestalIndex: number,
	purified: boolean,
	sold: boolean,
	colorRgb: { number },
}

type VaultBid = {
	vaultIndex: number,
	labelKey: string,
	currentBid: number,
	highestBidderId: number,
	highestBidderName: string,
}

export type AuctionVault = VaultBid & {
	leaderIsBot: boolean,
	trueRarity: RelicRarity,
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
}

export type GallerySummary = {
	ownerId: number,
	ownerName: string,
	slotIndex: number,
	passiveIncome: number,
	relicCount: number,
	hauntedCount: number,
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
	vipPass: boolean,
	doubleCoins: boolean,
	autoUvPass: boolean,
}

export type BotReaction = { key: string, name: string }

export type SealEffect = { serial: number, galleryIndex: number, pedestalIndex: number }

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
	sealEffect: SealEffect?,
	activeVaultIndex: number,
	bidReactions: { BotReaction }?,
	vaults: { VaultSnapshot },
	galleries: { GallerySummary },
	playerData: PlayerSnapshot,
	topHauntMessageEn: string,
	topHauntMessageVi: string,
}

return {}
