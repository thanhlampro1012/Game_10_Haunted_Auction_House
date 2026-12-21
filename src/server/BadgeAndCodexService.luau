--!strict
local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))

local BadgeAndCodexService = {}

-- Dùng được cho cả profile đang chơi và bản chụp receipt trước UpdateAsync.
type Progress = {
	codexUnlocked: GameTypes.Codex,
	codexRewards: { [string]: boolean },
	achievements: { [string]: boolean },
	coins: number,
	wins: number,
	purifiedTotal: number,
	onboardingCompleted: boolean,
}

local catalog: { [string]: boolean } = {}
for _, item in ipairs(GameConfig.RELIC_CATALOG) do
	catalog[item.nameKey] = true
end

local function award(player: Player, badgeId: number)
	if badgeId <= 0 or badgeId % 1 ~= 0 or badgeId > 9007199254740991 or player.UserId <= 0 then
		return
	end
	local count = 0
	for _, spec in ipairs(GameConfig.ACHIEVEMENTS) do
		if spec.badgeId == badgeId then
			count += 1
		end
	end
	if count ~= 1 then
		return
	end
	task.defer(function()
		if player.Parent ~= Players then
			return
		end
		local ok, result = pcall(function(): boolean
			if BadgeService:UserHasBadgeAsync(player.UserId, badgeId) then
				return true
			end
			return player.Parent == Players and BadgeService:AwardBadgeAsync(player.UserId, badgeId)
		end)
		if not ok or not result then
			warn("[BadgeAndCodexService] Badge unavailable", badgeId, result)
		end
	end)
end

local function unlock(profile: Progress, player: Player?, key: string): boolean
	if profile.achievements[key] then
		return false
	end
	profile.achievements[key] = true
	if player then
		for _, spec in ipairs(GameConfig.ACHIEVEMENTS) do
			if spec.key == key then
				award(player, spec.badgeId)
				break
			end
		end
	end
	return true
end

function BadgeAndCodexService.checkCoins(profile: Progress, player: Player?): boolean
	return profile.coins >= 5000 and unlock(profile, player, "coin_tycoon")
end

function BadgeAndCodexService.checkPurified(profile: Progress, player: Player?): boolean
	return profile.purifiedTotal >= 10 and unlock(profile, player, "exorcist_10")
end

local function milestones(profile: Progress, player: Player?): boolean
	local count = 0
	for _, item in ipairs(GameConfig.RELIC_CATALOG) do
		local entry = profile.codexUnlocked[item.nameKey]
		if entry and entry.seen then
			count += 1
		end
	end
	local changed = false
	for _, tier in ipairs(GameConfig.CODEX_REWARDS) do
		local key = tostring(tier.required)
		if count >= tier.required and not profile.codexRewards[key] then
			-- Cờ và tiền cùng một snapshot, không nhân đôi qua GamePass.
			profile.codexRewards[key] = true
			profile.coins += tier.coins
			changed = true
		end
	end
	if count == #GameConfig.RELIC_CATALOG then
		changed = unlock(profile, player, "master_collector") or changed
	end
	return BadgeAndCodexService.checkCoins(profile, player) or changed
end

function BadgeAndCodexService.record(profile: Progress, player: Player?, key: string, purified: boolean): boolean
	if not catalog[key] then
		return false
	end
	local entry = profile.codexUnlocked[key]
	if entry and entry.seen and (entry.purified or not purified) then
		return false
	end
	profile.codexUnlocked[key] = { seen = true, purified = purified or (entry ~= nil and entry.purified) }
	milestones(profile, player)
	return true
end

function BadgeAndCodexService.firstWin(profile: Progress, player: Player)
	unlock(profile, player, "first_win")
end

function BadgeAndCodexService.firstSeal(profile: Progress, player: Player)
	unlock(profile, player, "first_seal")
end

function BadgeAndCodexService.survived(profile: Progress, player: Player): boolean
	return unlock(profile, player, "blood_moon_survivor")
end

function BadgeAndCodexService.restore(profile: Progress, player: Player): boolean
	local changed = milestones(profile, nil)
	if profile.wins > 0 then
		changed = unlock(profile, nil, "first_win") or changed
	end
	-- Hướng dẫn chỉ hoàn tất sau một lần tự phong ấn.
	if profile.onboardingCompleted then
		changed = unlock(profile, nil, "first_seal") or changed
	end
	changed = BadgeAndCodexService.checkPurified(profile, nil) or changed
	-- Bù badge khi vừa cấu hình ID hoặc lần trước Roblox tạm lỗi.
	for _, spec in ipairs(GameConfig.ACHIEVEMENTS) do
		if profile.achievements[spec.key] then
			award(player, spec.badgeId)
		end
	end
	return changed
end

return BadgeAndCodexService
