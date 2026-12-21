--!strict
-- src/shared/MonetizationConfig.luau
-- Cấu hình GamePass & DevProduct chuẩn F2P; chốt chặn không bao giờ cấp miễn phí khi assetId <= 0 ở LIVE

local RunService = game:GetService("RunService")

local MonetizationConfig = {
	-- Giữ false khi publish. ID 0 tắt mục tương ứng cho tới khi có ID thật của experience.
	DEV_FREE_TEST_IN_STUDIO = false,
	GAMEPASSES = {
		vip_collector = { key = "vip_collector", assetId = 0, nameEn = "VIP Collector", nameVi = "Sưu Tầm VIP", priceRobux = 149 },
		double_coins = { key = "double_coins", assetId = 0, nameEn = "2x Auction Coins", nameVi = "x2 Xu Đấu Giá", priceRobux = 199 },
		auto_uv = { key = "auto_uv", assetId = 0, nameEn = "Auto UV Scanner", nameVi = "Soi UV Tự Động", priceRobux = 99 },
	},
	DEV_PRODUCTS = {
		coin_pack_s = { key = "coin_pack_s", assetId = 0, nameEn = "+600 Coins", nameVi = "+600 Xu", coins = 600, priceRobux = 49 },
		coin_pack_l = { key = "coin_pack_l", assetId = 0, nameEn = "+2,500 Coins", nameVi = "+2,500 Xu", coins = 2500, priceRobux = 149 },
		instant_purify = { key = "instant_purify", assetId = 0, nameEn = "Purify All Relics", nameVi = "Thanh Tẩy Tất Cả", coins = 0, priceRobux = 39 },
	},
}

function MonetizationConfig.canUseStudioFreeTest(): boolean
	return MonetizationConfig.DEV_FREE_TEST_IN_STUDIO == true and RunService:IsStudio()
end

return MonetizationConfig
