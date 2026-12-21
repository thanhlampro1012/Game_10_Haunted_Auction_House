--!strict
-- src/client/HudController.luau
-- Giao diện PC & Mobile (<= 392px), chống mất click khi StateSync cập nhật, Shop song ngữ đầy đủ

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local Localization = require(Shared:WaitForChild("Localization"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))

local EffectsAndAudioController = require(script.Parent:WaitForChild("EffectsAndAudioController"))
local TradePanel = require(script.Parent:WaitForChild("TradePanel"))
local OnboardingGuide = require(script.Parent:WaitForChild("OnboardingGuide"))
local CodexPanel = require(script.Parent:WaitForChild("CodexPanel"))
local RelicModelBuilder = require(script.Parent:WaitForChild("RelicModelBuilder"))
local WorldAnimator = require(script.Parent:WaitForChild("WorldAnimator"))

type StatePayload = GameTypes.StatePayload
type Lang = Localization.Lang
type ShopItem = { key: string, assetId: number, nameEn: string, nameVi: string, priceRobux: number }
type VaultBoard = { gui: BillboardGui, panel: Frame, price: TextLabel, leader: TextLabel }
local strikeKeys: { [number]: string } = { "bid_final", "bid_twice", "bid_once" }

export type ClientRemotes = {
	peekVault: RemoteEvent,
	placeBid: RemoteEvent,
	nightAction: RemoteEvent,
	tradeAction: RemoteEvent,
	shopAction: RemoteEvent,
	monetizeRequest: RemoteEvent,
	setLanguage: RemoteEvent,
	stateSync: RemoteEvent,
	toastNotify: RemoteEvent,
}

local HudController = {}

local function makeCorner(parent: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function makeStroke(parent: GuiObject, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Parent = parent
end

local function addTextLimit(obj: GuiObject, minSz: number, maxSz: number)
	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize = minSz
	tc.MaxTextSize = maxSz
	tc.Parent = obj
end

local function makeBtn(parent: Instance, name: string, text: string, size: UDim2, pos: UDim2, bg: Color3): TextButton
	local b = Instance.new("TextButton")
	b.TextWrapped = true
	b.Name = name
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = bg
	b.TextColor3 = Color3.fromRGB(248, 250, 252)
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.Text = text
	b.AutoButtonColor = true
	b.Parent = parent
	makeCorner(b, 8)
	addTextLimit(b, if size.Y.Offset >= 44 then 10 else 9, 14)
	return b
end

local function createBoard(vault: BasePart): VaultBoard
	local board = Instance.new("BillboardGui")
	board.Name = "VaultBids"
	board.Adornee = vault
	board.StudsOffsetWorldSpace = Vector3.new(0, vault.Size.Y / 2 + 2.8, 0)
	board.Size = UDim2.new(10, 22, 3.7, 14)
	board.MaxDistance = 110
	board.AlwaysOnTop = true
	board.Active = false
	board.Parent = vault

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.96, 0.94)
	panel.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	panel.Parent = board
	makeCorner(panel, 7)
	makeStroke(panel, Color3.fromRGB(196, 181, 253), 1)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(225, 78)
	limit.Parent = panel

	local function line(name: string, top: number, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.Size = UDim2.fromScale(0.93, 0.41)
		label.Position = UDim2.fromScale(0.035, top)
		label.BackgroundTransparency = 1
		label.TextColor3 = color
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.Parent = panel
		addTextLimit(label, 8, 18)
		return label
	end
	return {
		gui = board,
		panel = panel,
		price = line("Price", 0.06, Color3.fromRGB(254, 240, 138)),
		leader = line("Leader", 0.53, Color3.fromRGB(248, 250, 252)),
	}
end

type RelicMarker = { gui: BillboardGui, signature: string, pulse: Tween? }

local function createRelicMarker(orb: BasePart, title: string, state: string, signature: string, reduced: boolean): RelicMarker
	local gui = Instance.new("BillboardGui")
	gui.Name = "RelicMarker"
	gui.Adornee = orb
	gui.Size = UDim2.fromScale(3.35, 4.7)
	gui.MaxDistance = 36
	gui.LightInfluence = 0
	gui.Active = false
	gui.Parent = orb

	local cursed = state == "CURSED"
	local purified = state == "PURIFIED"
	local accent = if cursed then Color3.fromRGB(213, 159, 255) elseif purified then Color3.fromRGB(255, 215, 99)
		else Color3.fromRGB(228, 231, 247)
	local label = Instance.new("TextLabel")
	label.Name = "RelicName"
	label.Size = UDim2.fromScale(1, 0.28)
	label.BackgroundColor3 = Color3.fromRGB(25, 17, 40)
	label.BackgroundTransparency = 0.08
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = accent
	label.TextScaled = true
	label.TextWrapped = true
	label.Text = title
	label.Parent = gui
	makeCorner(label, 5)
	addTextLimit(label, 6, 15)

	local pulse: Tween? = nil
	if cursed or purified then
		-- Viền tròn đồng tâm với quả cầu, không thêm đèn động ở từng bệ.
		local halo = Instance.new("Frame")
		halo.Name = "Halo"
		halo.AnchorPoint = Vector2.new(0.5, 0.5)
		halo.Position = UDim2.fromScale(0.5, 0.5)
		halo.Size = UDim2.fromScale(1.88 / 3.35, 1.88 / 4.7)
		halo.BackgroundTransparency = 1
		halo.Parent = gui
		local circle = Instance.new("UICorner")
		circle.CornerRadius = UDim.new(0.5, 0)
		circle.Parent = halo
		local rim = Instance.new("UIStroke")
		rim.Color = accent
		rim.Thickness = 2.5
		rim.Parent = halo
		if cursed and not reduced then
			local cycle = TweenInfo.new(0.85, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
			local tween = TweenService:Create(rim, cycle, { Transparency = 0.86 })
			tween:Play()
			pulse = tween
		end
	end
	return { gui = gui, signature = signature, pulse = pulse }
end

function HudController.init(remotes: ClientRemotes)
	local localPlayer = Players.LocalPlayer
	local lang: Lang = Localization.detectLang(localPlayer.LocaleId)
	remotes.setLanguage:FireServer(lang)

	local gui = Instance.new("ScreenGui")
	gui.Name = "HauntedAuctionHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.AnchorPoint = Vector2.new(0.5, 0)
	topBar.Position = UDim2.new(0.5, 0, 0, 8)
	topBar.Size = UDim2.new(0.96, 0, 0, 44)
	topBar.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	topBar.BackgroundTransparency = 0.08
	topBar.Parent = gui
	makeCorner(topBar, 12)
	makeStroke(topBar, Color3.fromRGB(245, 158, 11), 1.5)
	local maxTop = Instance.new("UISizeConstraint")
	maxTop.MaxSize = Vector2.new(780, 80)
	maxTop.Parent = topBar

	local phaseLabel = Instance.new("TextLabel")
	phaseLabel.Size = UDim2.new(0.36, -6, 1, -8)
	phaseLabel.Position = UDim2.new(0, 8, 0, 4)
	phaseLabel.BackgroundTransparency = 1
	phaseLabel.TextColor3 = Color3.fromRGB(250, 204, 21)
	phaseLabel.Font = Enum.Font.GothamBold
	phaseLabel.TextScaled = true
	phaseLabel.TextXAlignment = Enum.TextXAlignment.Left
	phaseLabel.Text = Localization.t(lang, "phase_peek")
	phaseLabel.Parent = topBar
	addTextLimit(phaseLabel, 9, 15)

	local statsLabel = Instance.new("TextLabel")
	statsLabel.Size = UDim2.new(0.28, 0, 1, -8)
	statsLabel.Position = UDim2.new(0.36, 0, 0, 4)
	statsLabel.BackgroundTransparency = 1
	statsLabel.TextColor3 = Color3.fromRGB(226, 232, 240)
	statsLabel.Font = Enum.Font.GothamBold
	statsLabel.TextScaled = true
	statsLabel.Text = ""
	statsLabel.Parent = topBar
	addTextLimit(statsLabel, 9, 14)

	local toolbar = Instance.new("Frame")
	toolbar.Name = "Actions"
	toolbar.BackgroundTransparency = 1
	toolbar.Parent = topBar
	local btnLang = makeBtn(toolbar, "LangBtn", string.upper(lang), UDim2.new(0.15, -4, 1, -4), UDim2.fromOffset(2, 2), Color3.fromRGB(51, 65, 85))
	local btnSfx = makeBtn(toolbar, "SfxBtn", Localization.t(lang, "btn_sfx_on"), UDim2.new(0.16, -4, 1, -4), UDim2.new(0.15, 2, 0, 2), Color3.fromRGB(51, 65, 85))
	local btnHelp = makeBtn(toolbar, "HelpBtn", Localization.t(lang, "btn_help"), UDim2.new(0.14, -4, 1, -4), UDim2.new(0.31, 2, 0, 2), Color3.fromRGB(71, 85, 105))
	local btnShop = makeBtn(toolbar, "ShopBtn", Localization.t(lang, "btn_shop"), UDim2.new(0.24, -4, 1, -4), UDim2.new(0.45, 2, 0, 2), Color3.fromRGB(166, 86, 6))
	local renderGuide = OnboardingGuide.mount(topBar)

	local toastLabel = Instance.new("TextLabel")
	toastLabel.Name = "Toast"
	toastLabel.ZIndex = 20
	toastLabel.AnchorPoint = Vector2.new(0.5, 0)
	toastLabel.Position = UDim2.new(0.5, 0, 0, 58)
	toastLabel.Size = UDim2.new(0.96, 0, 0, 30)
	toastLabel.TextWrapped = true
	toastLabel.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	toastLabel.BackgroundTransparency = 0.15
	toastLabel.TextColor3 = Color3.fromRGB(254, 240, 138)
	toastLabel.Font = Enum.Font.GothamMedium
	toastLabel.TextScaled = true
	toastLabel.Visible = false
	toastLabel.Parent = gui
	makeCorner(toastLabel, 8)
	addTextLimit(toastLabel, 9, 13)
	local toastMax = Instance.new("UISizeConstraint")
	toastMax.MaxSize = Vector2.new(540, 34)
	toastMax.Parent = toastLabel

	-- Hai kết quả cùng nhịp (thắng lô, mở lô mới) cần đủ thời gian để đọc.
	-- Chỉ giữ một thông báo kế tiếp để tránh đọc lại tin cũ khi thao tác nhanh.
	local nextToast: string? = nil
	local function showToast(msg: string)
		if toastLabel.Visible then
			if msg ~= toastLabel.Text then
				nextToast = msg
			end
			return
		end
		toastLabel.Text = msg
		toastLabel.Visible = true
		task.defer(function()
			while toastLabel.Parent do
				local started = os.clock()
				repeat
					RunService.Heartbeat:Wait()
				until os.clock() - started >= (if nextToast then 1.8 else 3) or not toastLabel.Parent
				local queued = nextToast
				nextToast = nil
				if not queued then
					break
				end
				toastLabel.Text = queued
			end
			toastLabel.Visible = false
		end)
	end

	local deck = Instance.new("Frame")
	deck.Name = "ActionDeck"
	deck.AnchorPoint = Vector2.new(0.5, 1)
	deck.Position = UDim2.new(0.5, 0, 1, -10)
	deck.Size = UDim2.new(0.96, 0, 0, 148)
	deck.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	deck.BackgroundTransparency = 0.1
	deck.Parent = gui
	makeCorner(deck, 14)
	makeStroke(deck, Color3.fromRGB(71, 85, 105), 1.5)
	local deckMax = Instance.new("UISizeConstraint")
	deckMax.MaxSize = Vector2.new(760, 186)
	deckMax.Parent = deck

	local deckTitle = Instance.new("TextLabel")
	deckTitle.Size = UDim2.new(1, -20, 0, 22)
	deckTitle.Position = UDim2.new(0, 10, 0, 6)
	deckTitle.BackgroundTransparency = 1
	deckTitle.TextColor3 = Color3.fromRGB(203, 213, 225)
	deckTitle.Font = Enum.Font.GothamBold
	deckTitle.TextScaled = true
	deckTitle.TextWrapped = true
	deckTitle.TextXAlignment = Enum.TextXAlignment.Left
	deckTitle.Text = ""
	deckTitle.Parent = deck
	addTextLimit(deckTitle, 9, 13)

	local autoBadge = Instance.new("TextLabel")
	autoBadge.Name = "AutoUV"
	autoBadge.Size = UDim2.fromOffset(72, 20)
	autoBadge.Position = UDim2.new(1, -82, 0, 7)
	autoBadge.BackgroundColor3 = Color3.fromRGB(91, 33, 182)
	autoBadge.TextColor3 = Color3.fromRGB(250, 245, 255)
	autoBadge.Font = Enum.Font.GothamBold
	autoBadge.TextSize = 12
	autoBadge.Text = Localization.t(lang, "uv_auto")
	autoBadge.Visible = false
	autoBadge.Parent = deck
	makeCorner(autoBadge, 6)

	local cardRow = Instance.new("Frame")
	cardRow.Name = "CardRow"
	cardRow.Size = UDim2.new(1, -16, 0, 110)
	cardRow.Position = UDim2.new(0, 8, 0, 32)
	cardRow.BackgroundTransparency = 1
	cardRow.Parent = deck

	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.Padding = UDim.new(0, 6)
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.Parent = cardRow

	-- Các mức giá dùng cả chiều ngang, độc lập với thẻ kho đang đấu.
	local bidRow = Instance.new("Frame")
	bidRow.Name = "BidRow"
	bidRow.Size = UDim2.new(1, -16, 0, 44)
	bidRow.Position = UDim2.new(0, 8, 1, -54)
	bidRow.BackgroundTransparency = 1
	bidRow.Visible = false
	bidRow.Parent = deck

	-- Shop Modal (song ngữ + hiện cấp nâng cấp + cả GamePasses & DevProducts + tiến độ nhiệm vụ)
	local shopModal = Instance.new("Frame")
	shopModal.Name = "ShopModal"
	shopModal.AnchorPoint = Vector2.new(0.5, 0.5)
	shopModal.Position = UDim2.new(0.5, 0, 0.5, 0)
	shopModal.Size = UDim2.new(0.94, 0, 0.96, 0)
	shopModal.ZIndex = 4
	shopModal.Active = true
	shopModal.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	shopModal.Visible = false
	shopModal.Parent = gui
	makeCorner(shopModal, 14)
	makeStroke(shopModal, Color3.fromRGB(245, 158, 11), 2)
	local smax = Instance.new("UISizeConstraint")
	smax.MaxSize = Vector2.new(470, 560)
	smax.Parent = shopModal

	local selectedTab = "shop"
	local selectedColor = Color3.fromRGB(103, 69, 177)
	local idleColor = Color3.fromRGB(51, 65, 85)
	local tabs: { [string]: TextButton } = {
		shop = makeBtn(shopModal, "ShopTab", Localization.t(lang, "btn_shop"), UDim2.new(0.25, -7, 0, 44), UDim2.fromOffset(6, 4), selectedColor),
		codex = makeBtn(shopModal, "CodexTab", Localization.t(lang, "tab_codex"), UDim2.new(0.22, -4, 0, 44), UDim2.new(0.25, 3, 0, 4), idleColor),
		achievements = makeBtn(shopModal, "AchievementsTab", Localization.t(lang, "tab_achievements"), UDim2.new(0.33, -4, 0, 44), UDim2.new(0.47, 3, 0, 4), idleColor),
	}
	local btnCloseShop = makeBtn(shopModal, "CloseShop", Localization.t(lang, "btn_close"), UDim2.new(0.2, -9, 0, 44), UDim2.new(0.8, 3, 0, 4), Color3.fromRGB(185, 28, 28))
	btnCloseShop.MouseButton1Click:Connect(function()
		shopModal.Visible = false
	end)

	local shopMotion = makeBtn(shopModal, "ShopReduceMotion", "", UDim2.new(0.58, -14, 0, 44), UDim2.fromOffset(12, 52), Color3.fromRGB(67, 56, 202))
	local shopBgm = makeBtn(shopModal, "ShopBgm", "", UDim2.new(0.42, -14, 0, 44), UDim2.new(0.58, 2, 0, 52), Color3.fromRGB(15, 118, 110))
	shopBgm.MouseButton1Click:Connect(function()
		local nextBgm = not EffectsAndAudioController.isBgmEnabled()
		EffectsAndAudioController.setBgmEnabled(nextBgm)
		shopBgm.Text = Localization.t(lang, if nextBgm then "bgm_on" else "bgm_off")
	end)
	shopBgm.Text = Localization.t(lang, if EffectsAndAudioController.isBgmEnabled() then "bgm_on" else "bgm_off")
	local upgScroll = Instance.new("ScrollingFrame")
	upgScroll.Size = UDim2.new(1, -24, 1, -214)
	upgScroll.Position = UDim2.new(0, 12, 0, 102)
	upgScroll.BackgroundTransparency = 1
	upgScroll.CanvasSize = UDim2.fromOffset(0, 0)
	upgScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	upgScroll.ScrollBarThickness = 4
	upgScroll.Parent = shopModal
	local ul = Instance.new("UIListLayout")
	ul.Padding = UDim.new(0, 6)
	ul.Parent = upgScroll

	local upgButtons: { [string]: { btn: TextButton, nameKey: string, baseCost: number, stepCost: number, maxLevel: number } } = {}
	for _, upg in ipairs(GameConfig.F2P_UPGRADES) do
		local ub = makeBtn(upgScroll, "Upg_" .. upg.id, Localization.t(lang, upg.nameKey), UDim2.new(1, -8, 0, 44), UDim2.new(0, 0, 0, 0), Color3.fromRGB(30, 41, 59))
		local upgIdCopy = upg.id
		ub.MouseButton1Click:Connect(function()
			remotes.shopAction:FireServer("upgrade", upgIdCopy)
			EffectsAndAudioController.playClick()
		end)
		upgButtons[upg.id] = { btn = ub, nameKey = upg.nameKey, baseCost = upg.baseCost, stepCost = upg.stepCost, maxLevel = upg.maxLevel }
	end
	-- Giá có thể khác theo người chơi. Chỉ tải một lần cho mỗi nút, ngoài StateSync.
	local prices: { [number]: number } = {}
	local function loadPrice(spec: ShopItem, infoType: Enum.InfoType)
		if spec.assetId <= 0 then
			return
		end
		task.defer(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfoAsync(spec.assetId, infoType)
			end)
			if ok and type(info) == "table" and type(info.PriceInRobux) == "number" and info.PriceInRobux > 0 then
				prices[spec.assetId] = info.PriceInRobux
			end
		end)
	end
	local function updateOffer(button: TextButton, spec: ShopItem, key: string, disabledKey: string?)
		local name = if lang == "vi" then spec.nameVi else spec.nameEn
		if spec.assetId <= 0 and not MonetizationConfig.canUseStudioFreeTest() then
			disabledKey = "shop_disabled"
		end
		button.Active = disabledKey == nil
		button.AutoButtonColor = button.Active
		button.BackgroundColor3 = if disabledKey then Color3.fromRGB(71, 85, 105)
			elseif key == "shop_pass" then Color3.fromRGB(180, 83, 9) else Color3.fromRGB(14, 116, 144)
		local price = prices[spec.assetId]
		button.Text = if disabledKey then string.format(Localization.t(lang, disabledKey), name)
			elseif price then string.format(Localization.t(lang, key), name, price)
			else string.format(Localization.t(lang, "shop_view_price"), name)
	end
	local products: { [TextButton]: ShopItem } = {}
	local passButtons: { [string]: { btn: TextButton, spec: ShopItem } } = {}
	for passKey, passSpec in pairs(MonetizationConfig.GAMEPASSES :: { [string]: ShopItem }) do
		local pb = makeBtn(upgScroll, "Pass_" .. passKey, "", UDim2.new(1, -8, 0, 44), UDim2.new(0, 0, 0, 0), Color3.fromRGB(180, 83, 9))
		loadPrice(passSpec, Enum.InfoType.GamePass)
		updateOffer(pb, passSpec, "shop_pass", nil)
		pb.MouseButton1Click:Connect(function()
			if pb.Active then
				remotes.monetizeRequest:FireServer("gamepass", passKey)
			end
		end)
		passButtons[passKey] = { btn = pb, spec = passSpec }
	end
	for prodKey, prodSpec in pairs(MonetizationConfig.DEV_PRODUCTS :: { [string]: ShopItem }) do
		local db = makeBtn(upgScroll, "Prod_" .. prodKey, "", UDim2.new(1, -8, 0, 44), UDim2.new(0, 0, 0, 0), Color3.fromRGB(14, 116, 144))
		products[db] = prodSpec
		loadPrice(prodSpec, Enum.InfoType.Product)
		updateOffer(db, prodSpec, "shop_product", if prodKey == "instant_purify" then "shop_no_curse" else nil)
		db.MouseButton1Click:Connect(function()
			if db.Active then
				remotes.monetizeRequest:FireServer("product", prodKey)
			end
		end)
	end

	-- Mốc giữ chân dài hạn & Coin Sinks F2P (Weekly Quest, Rebirth, Beam Skins)
	local btnWeekly = makeBtn(upgScroll, "WeeklyBtn", "", UDim2.new(1, -8, 0, 44), UDim2.new(0, 0, 0, 0), Color3.fromRGB(79, 70, 229))
	btnWeekly.MouseButton1Click:Connect(function()
		if btnWeekly.Active then
			remotes.shopAction:FireServer("weekly")
		end
	end)
	local rebirthInfo = Instance.new("TextLabel")
	rebirthInfo.Name = "RebirthInfo"
	rebirthInfo.Size = UDim2.new(1, -8, 0, 22)
	rebirthInfo.BackgroundTransparency = 1
	rebirthInfo.TextColor3 = Color3.fromRGB(253, 224, 71)
	rebirthInfo.Font = Enum.Font.GothamBold
	rebirthInfo.TextScaled = true
	addTextLimit(rebirthInfo, 9, 13)
	rebirthInfo.Parent = upgScroll
	local btnRebirth = makeBtn(upgScroll, "RebirthBtn", "", UDim2.new(1, -8, 0, 44), UDim2.new(), Color3.fromRGB(153, 27, 27))
	local review = Instance.new("Frame")
	review.Name = "RebirthReview"
	review.Size = UDim2.fromScale(1, 1)
	review.BackgroundColor3 = Color3.fromRGB(24, 19, 38)
	review.ZIndex = 15
	review.Active = true
	review.Visible = false
	review.Parent = shopModal
	makeCorner(review, 14)
	local warning = Instance.new("TextLabel")
	warning.Size = UDim2.new(1, -36, 1, -92)
	warning.Position = UDim2.fromOffset(18, 16)
	warning.ZIndex = 16
	warning.BackgroundTransparency = 1
	warning.TextColor3 = Color3.fromRGB(255, 226, 170)
	warning.Font = Enum.Font.GothamBold
	warning.TextScaled, warning.TextWrapped = true, true
	addTextLimit(warning, 11, 17)
	warning.Parent = review
	local cancel = makeBtn(review, "KeepGallery", "", UDim2.new(0.5, -18, 0, 48), UDim2.new(0, 12, 1, -64), Color3.fromRGB(30, 99, 94))
	local confirm = makeBtn(review, "ConfirmRebirth", "", UDim2.new(0.5, -18, 0, 48), UDim2.new(0.5, 6, 1, -64), Color3.fromRGB(166, 33, 47))
	cancel.ZIndex, confirm.ZIndex = 16, 16
	local reviewedId: number? = nil
	local function dismissReview()
		review.Visible = false
	end
	shopModal:GetPropertyChangedSignal("Visible"):Connect(dismissReview)
	cancel.Activated:Connect(dismissReview)
	confirm.Activated:Connect(function()
		if review.Visible and reviewedId then
			dismissReview()
			remotes.shopAction:FireServer("rebirth_confirm", reviewedId)
		end
	end)
	btnRebirth.Activated:Connect(function()
		if btnRebirth.Active and not review.Visible then
			remotes.shopAction:FireServer("rebirth")
		end
	end)
	local skinButtons: { [string]: { btn: TextButton, spec: { id: string, nameKey: string, cost: number } } } = {}
	for _, sSpec in ipairs(GameConfig.BEAM_SKINS) do
		local sb = makeBtn(upgScroll, "Skin_" .. sSpec.id, "", UDim2.new(1, -8, 0, 44), UDim2.new(0, 0, 0, 0), Color3.fromRGB(51, 65, 85))
		local skinIdCopy = sSpec.id
		sb.MouseButton1Click:Connect(function()
			remotes.shopAction:FireServer("skin", skinIdCopy)
			EffectsAndAudioController.playClick()
		end)
		skinButtons[sSpec.id] = { btn = sb, spec = sSpec }
	end

	local codeBox = Instance.new("TextBox")
	codeBox.Size = UDim2.new(0.62, -12, 0, 44)
	codeBox.Position = UDim2.new(0, 12, 1, -104)
	codeBox.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	codeBox.TextColor3 = Color3.fromRGB(248, 250, 252)
	codeBox.PlaceholderText = Localization.t(lang, "code_hint")
	codeBox.Text = ""
	codeBox.Font = Enum.Font.Gotham
	codeBox.TextScaled = true
	addTextLimit(codeBox, 9, 13)
	codeBox.Parent = shopModal
	makeCorner(codeBox, 8)

	local btnRedeem = makeBtn(shopModal, "RedeemBtn", Localization.t(lang, "btn_redeem"), UDim2.new(0.38, -20, 0, 44), UDim2.new(0.62, 8, 1, -104), Color3.fromRGB(22, 163, 74))
	btnRedeem.MouseButton1Click:Connect(function()
		if #codeBox.Text > 0 then
			remotes.shopAction:FireServer("code", codeBox.Text)
			codeBox.Text = ""
		end
	end)

	local btnDaily = makeBtn(shopModal, "DailyBtn", Localization.t(lang, "btn_daily"), UDim2.new(0.5, -16, 0, 44), UDim2.new(0, 12, 1, -54), Color3.fromRGB(37, 99, 235))
	btnDaily.MouseButton1Click:Connect(function()
		if btnDaily.Active then
			remotes.shopAction:FireServer("daily")
		end
	end)

	local btnQuest = makeBtn(shopModal, "QuestBtn", "", UDim2.new(0.5, -16, 0, 44), UDim2.new(0.5, 4, 1, -54), Color3.fromRGB(147, 51, 234))
	btnQuest.MouseButton1Click:Connect(function()
		if btnQuest.Active then
			remotes.shopAction:FireServer("quest")
		end
	end)

	local helpModal = Instance.new("Frame")
	helpModal.Name = "helpModal"
	helpModal.AnchorPoint = Vector2.new(0.5, 0.5)
	helpModal.Position = UDim2.new(0.5, 0, 0.5, 0)
	helpModal.Size = UDim2.new(0.9, 0, 0, 210)
	helpModal.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	helpModal.Visible = false
	helpModal.Parent = gui
	helpModal.ZIndex = 4
	helpModal.Active = true
	makeCorner(helpModal, 14)
	makeStroke(helpModal, Color3.fromRGB(56, 189, 248), 2)
	local hmax = Instance.new("UISizeConstraint")
	hmax.MaxSize = Vector2.new(430, 230)
	hmax.Parent = helpModal

	local helpText = Instance.new("TextLabel")
	helpText.Size = UDim2.new(1, -24, 1, -54)
	helpText.Position = UDim2.new(0, 12, 0, 12)
	helpText.BackgroundTransparency = 1
	helpText.TextColor3 = Color3.fromRGB(226, 232, 240)
	helpText.Font = Enum.Font.Gotham
	helpText.TextWrapped = true
	helpText.TextScaled = true
	helpText.TextXAlignment = Enum.TextXAlignment.Left
	addTextLimit(helpText, 10, 14)
	helpText.TextYAlignment = Enum.TextYAlignment.Top
	helpText.Text = Localization.t(lang, "help_body")
	helpText.Parent = helpModal

	local btnMotion = makeBtn(helpModal, "ReduceMotion", "", UDim2.new(0.62, -14, 0, 32), UDim2.new(0, 10, 1, -42), Color3.fromRGB(67, 56, 202))
	local lastState: StatePayload? = nil
	local renderCodex: ((GameTypes.PlayerSnapshot, Lang, string) -> ())? = nil
	local shopControls: { GuiObject } = { shopMotion, shopBgm, upgScroll, codeBox, btnRedeem, btnDaily, btnQuest }
	local function selectTab(key: string)
		selectedTab = key
		for tab, button in pairs(tabs) do
			button.BackgroundColor3 = if tab == key then selectedColor else idleColor
		end
		for _, control in ipairs(shopControls) do
			control.Visible = key == "shop"
		end
		if key ~= "shop" and not renderCodex then
			renderCodex = CodexPanel.mount(shopModal, function(relicKey: string)
				remotes.shopAction:FireServer("museum_pin", relicKey)
			end)
		end
		if renderCodex and lastState then
			renderCodex(lastState.playerData, lang, key)
		end
	end
	for key, button in pairs(tabs) do
		button.Activated:Connect(function()
			selectTab(key)
		end)
	end
	local function refreshMotion()
		local reduced = EffectsAndAudioController.isReduceMotion()
		local caption = Localization.t(lang, if reduced then "motion_on" else "motion_off")
		for _, button in ipairs({ btnMotion, shopMotion }) do
			button.Text = caption
			button.Interactable = not GuiService.ReducedMotionEnabled
		end
		if lastState then
			renderGuide(lastState, lang, reduced)
		end
	end
	local function toggleMotion()
		EffectsAndAudioController.setReduceMotion(not EffectsAndAudioController.isReduceMotion())
		refreshMotion()
	end
	btnMotion.Activated:Connect(toggleMotion)
	shopMotion.Activated:Connect(toggleMotion)
	GuiService:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(refreshMotion)
	refreshMotion()
	local btnCloseHelp = makeBtn(helpModal, "CloseHelp", Localization.t(lang, "btn_close"), UDim2.new(0.38, -14, 0, 32), UDim2.new(0.62, 4, 1, -42), Color3.fromRGB(51, 65, 85))
	btnCloseHelp.MouseButton1Click:Connect(function()
		helpModal.Visible = false
	end)

	local lastSignature = ""
	local vaultRefs: { [number]: { card: Frame, title: TextLabel, clue: TextLabel, peek: TextButton? } } = {}
	local function updatePeek(button: TextButton, scanned: boolean)
		button.Text = Localization.t(lang, if scanned then "btn_rescan" else "btn_peek")
		button.BackgroundColor3 = if scanned then Color3.fromRGB(44, 78, 85) else Color3.fromRGB(78, 70, 194)
	end
	local relicRefs: { [string]: { status: TextLabel, sell: TextButton } } = {}
	local renderTrade = TradePanel.mount(gui, toolbar, remotes.tradeAction, lang, showToast, function()
		shopModal.Visible = false
		helpModal.Visible = false
	end)
	local boards: { [number]: VaultBoard } = {}
	local markers: { [string]: RelicMarker } = {}

	local function localizeBoard(map: Instance, partName: string, titleKey: string)
		local part = map:FindFirstChild(partName)
		local surface = part and part:FindFirstChild("Rankings")
		if not surface then
			return
		end
		local heading = surface:FindFirstChild("Heading")
		local scope = surface:FindFirstChild("Scope")
		local title = Localization.t(lang, titleKey)
		local subtitle = Localization.t(lang, if surface:GetAttribute("Global") then "lb_global" else "lb_room")
		if heading and heading:IsA("TextLabel") and heading.Text ~= title then
			heading.Text = title
		end
		if scope and scope:IsA("TextLabel") and scope.Text ~= subtitle then
			scope.Text = subtitle
		end
	end

	local function renderGalleries(state: StatePayload)
		local map = Workspace:FindFirstChild(GameConfig.MAP_FOLDER_NAME)
		if map then
			localizeBoard(map, "Leaderboard_Coins", "lb_coins")
			localizeBoard(map, "Leaderboard_Purified", "lb_purified")
		end
		local owners: { [number]: GameTypes.GallerySummary } = {}
		for _, gallery in ipairs(state.galleries) do
			owners[gallery.slotIndex] = gallery
		end
		local reduced = EffectsAndAudioController.isReduceMotion()
		for g = 1, GameConfig.GALLERY_SLOTS do
			local sign = map and map:FindFirstChild("GallerySign_" .. tostring(g))
			if sign then
				local owner = owners[g]
				local title = if owner then string.format(Localization.t(lang, "gallery_owner"), g, owner.ownerName, owner.passiveIncome, owner.rebirths)
					else string.format(Localization.t(lang, "gallery_name"), g)
				for _, face in ipairs(sign:GetChildren()) do
					local label = face:FindFirstChild("GalleryName")
					if label and label:IsA("TextLabel") and label.Text ~= title then
						label.Font = Enum.Font.GothamBold
						label.Text = title
					end
				end
			end
			for p = 1, GameConfig.MAX_RELICS_PER_PLAYER do
				local name = "RelicOrb_" .. tostring(g) .. "_" .. tostring(p)
				local orb = map and map:FindFirstChild(name)
				local key = orb and orb:GetAttribute("RelicKey")
				local status = orb and orb:GetAttribute("RelicState")
				local mutation = orb and orb:GetAttribute("RelicMutation")
				if orb and orb:IsA("BasePart") then
					RelicModelBuilder.syncOrb(
						orb,
						if type(key) == "string" then key else nil,
						if type(status) == "string" then status else nil,
						if type(mutation) == "string" then mutation else nil
					)
					EffectsAndAudioController.trackOrb(orb, status == "CURSED", (g - 1) * GameConfig.MAX_RELICS_PER_PLAYER + p)
				end
				local mutText = if type(mutation) == "string" then mutation else "NONE"
				local signature = if type(key) == "string" and type(status) == "string"
					then table.concat({ key, status, mutText, lang, tostring(reduced) }, "|") else ""
				local marker = markers[name]
				if marker and (marker.gui.Parent ~= orb or marker.signature ~= signature) then
					if marker.pulse then
						marker.pulse:Cancel()
					end
					marker.gui:Destroy()
					markers[name] = nil
				end
				if not markers[name] and orb and orb:IsA("BasePart") and type(key) == "string" and type(status) == "string" then
					local statusKey = if status == "PURIFIED" then "relic_purified" elseif status == "CURSED" then "uv_cursed"
						elseif status == "RARE" then "uv_rare" else "uv_normal"
					local mutPrefix = if mutText ~= "NONE" then "[" .. Localization.t(lang, "mut_" .. mutText) .. "] " else ""
					local title = mutPrefix .. Localization.t(lang, key) .. "\n" .. Localization.t(lang, statusKey)
					markers[name] = createRelicMarker(orb, title, status, signature, reduced)
				end
			end
		end
	end

	local function renderAuction(state: StatePayload)
		local previous = lastState
		local bidding = state.phase == "BIDDING"
		local newLot = bidding and (not previous or previous.phase ~= "BIDDING"
			or previous.activeVaultIndex ~= state.activeVaultIndex or previous.roundNumber ~= state.roundNumber)
		local map = Workspace:FindFirstChild(GameConfig.MAP_FOLDER_NAME)
		local strikeKey = if bidding then strikeKeys[state.phaseTimer] else nil
		deckTitle.TextColor3 = if strikeKey then Color3.fromRGB(253, 224, 71) else Color3.fromRGB(203, 213, 225)
		autoBadge.Visible = state.phase == "PEEK" and state.playerData.autoUvPass
		autoBadge.Text = Localization.t(lang, "uv_auto")
		deckTitle.Size = UDim2.new(1, if autoBadge.Visible then -100 else -20, 0, 22)
		if not bidding then
			if state.phase == "PEEK" then
				local scanned = 0
				for _, vault in ipairs(state.vaults) do
					if vault.scanned then
						scanned += 1
					end
				end
				deckTitle.Text = string.format(Localization.t(lang, "uv_progress"),
					state.playerData.upgrades.uv_lens or 0, scanned, #state.vaults)
			else
				deckTitle.Text = if lang == "vi" then state.topHauntMessageVi else state.topHauntMessageEn
			end
			if previous and previous.phase == "BIDDING" then
				EffectsAndAudioController.focusVault(nil)
			end
		end
		for _, v in ipairs(state.vaults) do
			local index = v.vaultIndex
			local active = bidding and index == state.activeVaultIndex
			local price = string.format(Localization.t(lang, "vault_price"), Localization.t(lang, v.labelKey), v.currentBid)
			local leader = if v.highestBidderId == 0 then Localization.t(lang, "bid_empty")
				else string.format(Localization.t(lang, "bid_leader"), v.highestBidderName)
			if active then
				local event = price .. "   ·   " .. leader
				local reactions = state.bidReactions
				if reactions and #reactions > 0 and not strikeKey then
					local messages: { string } = {}
					for _, reaction in ipairs(reactions) do
						table.insert(messages, string.format(Localization.t(lang, reaction.key), reaction.name))
					end
					event = if #messages == 1 then price .. "   ·   " .. messages[1] else table.concat(messages, " · ")
				end
				local call = if strikeKey == "bid_final" and v.highestBidderId == 0 then "bid_last_call" else strikeKey
				deckTitle.Text = if call then Localization.t(lang, call) .. "   ·   " .. event else event
			end
			local part = map and map:FindFirstChild("Vault_" .. tostring(index))
			if part and part:IsA("BasePart") then
				local board = boards[index]
				if not board or board.gui.Parent ~= part then
					board = createBoard(part)
					boards[index] = board
				end
				board.price.Text = price
				board.leader.Text = leader
				board.panel.BackgroundColor3 = if active then Color3.fromRGB(120, 53, 15) else Color3.fromRGB(15, 23, 42)
				if active and newLot then
					EffectsAndAudioController.focusVault(part)
				end
			end
		end
		if strikeKey and (newLot or not previous or previous.phaseTimer ~= state.phaseTimer) then
			EffectsAndAudioController.playGavel(state.phaseTimer == 1)
			WorldAnimator.playGavelStrike(state.phaseTimer == 1)
		end
	end

	local function refreshShopLabels(state: StatePayload)
		local data = state.playerData
		if data.rebirthQuote ~= reviewedId then
			reviewedId = data.rebirthQuote
			review.Visible = reviewedId ~= nil and shopModal.Visible and selectedTab == "shop"
		end
		if review.Visible then
			warning.Text = string.format(Localization.t(lang, "rebirth_review"), data.rebirths + 1,
				CodexPanel.amount(lang, data.rebirthCost), #data.relics)
			cancel.Text = Localization.t(lang, "trade_cancel")
			confirm.Text = Localization.t(lang, "trade_confirm")
		end
		tabs.shop.Text = Localization.t(lang, "btn_shop")
		tabs.codex.Text = Localization.t(lang, "tab_codex")
		tabs.achievements.Text = Localization.t(lang, "tab_achievements")
		btnCloseShop.Text = Localization.t(lang, "btn_close")
		btnRedeem.Text = Localization.t(lang, "btn_redeem")
		local claimed = state.playerData.dailyClaimedToday
		btnDaily.Active = not claimed
		btnDaily.AutoButtonColor = not claimed
		btnDaily.BackgroundColor3 = if claimed then Color3.fromRGB(51, 65, 85) else Color3.fromRGB(37, 99, 235)
		btnDaily.Text = Localization.t(lang, if claimed then "daily_claimed" else "btn_daily")
		local qProg = state.playerData.dailyQuestProgress
		local qGoal = state.playerData.dailyQuestGoal
		local ready = qProg >= qGoal and not state.playerData.dailyQuestClaimed
		btnQuest.Active = ready
		btnQuest.AutoButtonColor = ready
		btnQuest.BackgroundColor3 = if ready then Color3.fromRGB(13, 115, 107) else Color3.fromRGB(51, 65, 85)
		if state.playerData.dailyQuestClaimed then
			btnQuest.Text = Localization.t(lang, "quest_claimed")
		elseif ready then
			btnQuest.Text = string.format(Localization.t(lang, "quest_ready"), GameConfig.DAILY_QUEST_REWARD)
		else
			btnQuest.Text = string.format(Localization.t(lang, "btn_quest"), qProg, qGoal)
		end
		for uId, info in pairs(upgButtons) do
			local lvl = state.playerData.upgrades[uId] or 0
			local label = Localization.t(lang, info.nameKey)
			if lvl >= info.maxLevel then
				info.btn.Text = string.format(Localization.t(lang, "shop_max"), label)
			else
				local cost = info.baseCost + lvl * info.stepCost
				info.btn.Text = string.format(Localization.t(lang, "shop_upgrade"), label, lvl, info.maxLevel, cost)
			end
		end
		for pKey, pInfo in pairs(passButtons) do
			local owned = (pKey == "vip_collector" and state.playerData.vipPass)
				or (pKey == "double_coins" and state.playerData.doubleCoins)
				or (pKey == "auto_uv" and state.playerData.autoUvPass)
			updateOffer(pInfo.btn, pInfo.spec, "shop_pass", if owned then "shop_owned" else nil)
		end
		local hasCurse = false
		for _, item in ipairs(state.playerData.relics) do
			if item.rarity == "CURSED" and not item.purified and not item.sold then
				hasCurse = true
				break
			end
		end
		for button, spec in pairs(products) do
			local reason: string? = nil
			if spec.key == "instant_purify" then
				if not hasCurse then
					reason = "shop_no_curse"
				elseif state.playerData.availableCoins < state.playerData.coins then
					reason = "shop_bid_hold"
				end
			end
			updateOffer(button, spec, "shop_product", reason)
		end
		shopBgm.Text = Localization.t(lang, if EffectsAndAudioController.isBgmEnabled() then "bgm_on" else "bgm_off")
		local wProg = state.playerData.weeklyQuestProgress
		local wGoal = state.playerData.weeklyQuestGoal
		local wReady = wProg >= wGoal and not state.playerData.weeklyQuestClaimed
		btnWeekly.Active = wReady
		btnWeekly.AutoButtonColor = wReady
		btnWeekly.BackgroundColor3 = if wReady then Color3.fromRGB(13, 115, 107) else Color3.fromRGB(51, 65, 85)
		if state.playerData.weeklyQuestClaimed then
			btnWeekly.Text = Localization.t(lang, "weekly_claimed")
		elseif wReady then
			local wReward = if state.playerData.doubleCoins then GameConfig.WEEKLY_QUEST_REWARD * 2 else GameConfig.WEEKLY_QUEST_REWARD
			btnWeekly.Text = string.format(Localization.t(lang, "weekly_ready"), wReward)
		else
			btnWeekly.Text = string.format(Localization.t(lang, "btn_weekly"), wProg, wGoal)
		end
		rebirthInfo.Text = string.format(Localization.t(lang, "rebirth_status"), state.playerData.rebirths, GameConfig.MAX_REBIRTHS, state.playerData.prestigeMult)
		local maxed = state.playerData.rebirths >= GameConfig.MAX_REBIRTHS
		btnRebirth.Active = not maxed and state.playerData.availableCoins >= state.playerData.rebirthCost
		btnRebirth.AutoButtonColor = btnRebirth.Active
		btnRebirth.BackgroundColor3 = if maxed then Color3.fromRGB(51, 65, 85) elseif btnRebirth.Active then Color3.fromRGB(185, 28, 28) else Color3.fromRGB(71, 85, 105)
		btnRebirth.Text = if maxed then Localization.t(lang, "rebirth_max")
			else string.format(Localization.t(lang, "btn_rebirth"), CodexPanel.amount(lang, state.playerData.rebirthCost))
		for sId, sInfo in pairs(skinButtons) do
			local name = Localization.t(lang, sInfo.spec.nameKey)
			local unlocked = state.playerData.unlockedSkins[sId] == true
			local equipped = state.playerData.equippedSkin == sId
			if equipped then
				sInfo.btn.Text = string.format(Localization.t(lang, "skin_equipped"), name)
				sInfo.btn.BackgroundColor3 = Color3.fromRGB(13, 115, 107)
			elseif unlocked then
				sInfo.btn.Text = string.format(Localization.t(lang, "skin_equip"), name)
				sInfo.btn.BackgroundColor3 = Color3.fromRGB(67, 56, 202)
			else
				sInfo.btn.Text = string.format(Localization.t(lang, "skin_buy"), name, CodexPanel.amount(lang, sInfo.spec.cost))
				sInfo.btn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
			end
		end
	end

	local function clearCards()
		for _, button in ipairs(bidRow:GetChildren()) do
			button:Destroy()
		end
		for _, child in ipairs(cardRow:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		vaultRefs = {}
		relicRefs = {}
	end

	-- AbsoluteSize đã trừ safe insets. Chừa đáy khi cầm dọc và hai góc khi cầm ngang.
	local stacked = false
	local function layout(phase: GameTypes.DayNightPhase)
		local size = gui.AbsoluteSize
		local w, h = size.X, size.Y
		local portrait = h > w
		local compact = w < 500 and portrait
		local mobile = UserInputService.TouchEnabled or w < 500 or h < 460
		local short = h < 360
		local barHeight = if compact then 76 elseif short then 42 else 46
		local top = if short then 2 else 6
		topBar.Position = UDim2.new(0.5, 0, 0, top)
		topBar.Size = UDim2.new(0.96, 0, 0, barHeight)
		phaseLabel.Position = UDim2.fromOffset(6, 2)
		phaseLabel.Size = if compact then UDim2.new(0.48, -6, 0, 28) else UDim2.new(0.24, -6, 1, -4)
		statsLabel.Position = UDim2.new(if compact then 0.48 else 0.24, 0, 0, 2)
		statsLabel.Size = if compact then UDim2.new(0.52, -6, 0, 28) else UDim2.new(0.22, -4, 1, -4)
		toolbar.Position = if compact then UDim2.fromOffset(2, 30) else UDim2.new(0.46, 0, 0, 1)
		toolbar.Size = if compact then UDim2.new(1, -4, 0, 44) else UDim2.new(0.54, -2, 1, -2)

		local width = math.min(760, math.floor(w * 0.96))
		if mobile and not portrait then
			width = math.min(width, math.max(244, w - 2 * (if h < 500 then 160 else 210)))
		end
		stacked = phase == "NIGHT_HAUNT" and width < 620
		local height = if stacked then 180 else 160
		local head = top + barHeight
		local bottom = if short then 4 else 10
		if mobile and portrait then
			bottom = math.clamp(h - head - height - 40, 10, 210)
		end
		local room = h - bottom - height - head
		toastLabel.BackgroundTransparency = if room >= 68 then 0.15 else 0
		toastLabel.Position = UDim2.new(0.5, 0, 0, head + (if room >= 68 then 36 else 4))
		deck.Size = UDim2.fromOffset(width, height)
		deck.Position = UDim2.new(0.5, 0, 1, -bottom)
		cardRow.Position = UDim2.fromOffset(8, if stacked then 28 else 32)
		cardRow.Size = UDim2.new(1, -16, 0, if stacked then 148 else 122)
	end

	local saleId: string? = nil
	local saleDeadline = 0
	local function saleText(rel: GameTypes.RelicItem, data: GameTypes.PlayerSnapshot): string
		if saleId == rel.id and os.clock() < saleDeadline then
			return Localization.t(lang, "confirm_sale")
		end
		return string.format(Localization.t(lang, "btn_dump"), GameConfig.quickSaleValue(rel.baseValue, data.doubleCoins))
	end

	local function relicStatus(rel: GameTypes.RelicItem, data: GameTypes.PlayerSnapshot): string
		if rel.rarity == "CURSED" and not rel.purified then
			return string.format(Localization.t(lang, "relic_curse"), math.floor(rel.curseLevel), GameConfig.sealCost(data.upgrades.fast_seal or 0))
		end
		return string.format(Localization.t(lang, "relic_income"), rel.incomePerSec)
	end

	local function computeSignature(state: StatePayload): string
		local parts = { state.phase, tostring(state.activeVaultIndex), lang }
		if state.phase == "NIGHT_HAUNT" then
			table.insert(parts, tostring(state.isBloodMoon))
			table.insert(parts, tostring(stacked))
			for _, rel in ipairs(state.playerData.relics) do
				table.insert(parts, rel.id .. ":" .. (if rel.purified then "P" else rel.rarity) .. ":" .. (rel.mutation or "NONE"))
			end
		end
		return table.concat(parts, "|")
	end

	local function renderState(state: StatePayload)
		if not lastState or lastState.phase ~= state.phase then
			layout(state.phase)
		end
		renderGuide(state, lang, EffectsAndAudioController.isReduceMotion())
		EffectsAndAudioController.syncState(state, lastState)
		WorldAnimator.syncState(state, lang)
		renderAuction(state)
		renderGalleries(state)
		renderTrade(state, lang)
		if renderCodex and shopModal.Visible and selectedTab ~= "shop" then
			renderCodex(state.playerData, lang, selectedTab)
		end
		if lastState then
			local reward = 0
			for _, tier in ipairs(GameConfig.CODEX_REWARDS) do
				local key = tostring(tier.required)
				if state.playerData.codexRewards[key] and not lastState.playerData.codexRewards[key] then
					reward += tier.coins
				end
			end
			if reward > 0 then
				showToast(string.format(Localization.t(lang, "codex_reward"), CodexPanel.amount(lang, reward)))
			end
		end
		lastState = state
		local pKey = if state.phase == "PEEK" then "phase_peek" elseif state.phase == "BIDDING" then "phase_bid" elseif state.phase == "NIGHT_HAUNT" then "phase_night" else "phase_settle"
		if state.isBloodMoon then
			pKey = "phase_blood_moon"
		elseif state.isGrandGala and (state.phase == "PEEK" or state.phase == "BIDDING") then
			pKey = if state.phase == "PEEK" then "phase_gala_peek" else "phase_gala_bid"
		end
		phaseLabel.TextColor3 = if state.isBloodMoon then Color3.fromRGB(255, 135, 151)
			elseif state.isGrandGala then Color3.fromRGB(253, 224, 71)
			else Color3.fromRGB(250, 204, 21)
		phaseLabel.Text = Localization.t(lang, pKey) .. " (" .. tostring(state.phaseTimer) .. "s)"
		local free = state.playerData.availableCoins
		statsLabel.Text = if free < state.playerData.coins
			then string.format(Localization.t(lang, "bid_reserved"), free, state.playerData.coins - free, state.playerData.passiveIncome, state.playerData.sanity)
			else string.format(Localization.t(lang, "player_stats"), state.playerData.coins, state.playerData.passiveIncome, state.playerData.sanity)
		refreshShopLabels(state)

		local sig = computeSignature(state)
		if sig == lastSignature then
			-- Cập nhật nội dung tại chỗ để không phá hủy nút đang bấm trên Mobile/PC
			if state.phase == "NIGHT_HAUNT" then
				for _, rel in ipairs(state.playerData.relics) do
					local ref = relicRefs[rel.id]
					if ref then
						ref.status.Text = relicStatus(rel, state.playerData)
						ref.sell.Text = saleText(rel, state.playerData)
					end
				end
			else
				for _, v in ipairs(state.vaults) do
					local ref = vaultRefs[v.vaultIndex]
					if ref then
						ref.title.Text = Localization.t(lang, v.labelKey) .. " · " .. tostring(v.currentBid)
						ref.clue.Text = if lang == "vi" then v.clueTextVi else v.clueTextEn
						if ref.peek then
							updatePeek(ref.peek, v.scanned)
						end
					end
				end
			end
			return
		end

		lastSignature = sig
		saleId = nil
		clearCards()
		bidRow.Visible = state.phase == "BIDDING"

		if state.phase == "PEEK" or state.phase == "BIDDING" or state.phase == "SETTLEMENT" then
			for _, v in ipairs(state.vaults) do
				local card = Instance.new("Frame")
				card.Size = UDim2.new(1 / 3, -4, 1, 0)
				local isActive = (state.phase == "BIDDING" and v.vaultIndex == state.activeVaultIndex)
				card.BackgroundColor3 = if isActive then Color3.fromRGB(30, 41, 69) else Color3.fromRGB(23, 30, 46)
				card.Parent = cardRow
				makeCorner(card, 10)
				makeStroke(card, if isActive then Color3.fromRGB(250, 204, 21) else Color3.fromRGB(71, 85, 105), if isActive then 2 else 1)

				local titleLbl = Instance.new("TextLabel")
				titleLbl.Size = UDim2.new(1, -10, 0, 20)
				titleLbl.Position = UDim2.new(0, 5, 0, 4)
				titleLbl.BackgroundTransparency = 1
				titleLbl.TextColor3 = Color3.fromRGB(248, 250, 252)
				titleLbl.Font = Enum.Font.GothamBold
				titleLbl.TextScaled = true
				titleLbl.Text = Localization.t(lang, v.labelKey) .. " · " .. tostring(v.currentBid)
				titleLbl.Parent = card
				addTextLimit(titleLbl, 9, 13)

				local clueLbl = Instance.new("TextLabel")
				clueLbl.Size = UDim2.new(1, -10, 0, 40)
				clueLbl.Position = UDim2.new(0, 5, 0, 26)
				clueLbl.BackgroundTransparency = 1
				clueLbl.TextColor3 = Color3.fromRGB(196, 181, 253)
				clueLbl.Font = Enum.Font.Gotham
				clueLbl.TextWrapped = true
				clueLbl.TextScaled = true
				addTextLimit(clueLbl, 9, 12)
				clueLbl.Text = if lang == "vi" then v.clueTextVi else v.clueTextEn
				clueLbl.Parent = card

				vaultRefs[v.vaultIndex] = { card = card, title = titleLbl, clue = clueLbl }

				if state.phase == "PEEK" then
					local peekBtn = makeBtn(card, "Peek_" .. tostring(v.vaultIndex), "", UDim2.new(1, -8, 0, 44), UDim2.new(0, 4, 1, -48), Color3.fromRGB(78, 70, 194))
					vaultRefs[v.vaultIndex].peek = peekBtn
					updatePeek(peekBtn, v.scanned)
					local vIdxCopy = v.vaultIndex
					peekBtn.MouseButton1Click:Connect(function()
						local current = lastState and lastState.vaults[vIdxCopy]
						if not current or not current.scanned then
							remotes.peekVault:FireServer(vIdxCopy)
						end
						local map = Workspace:FindFirstChild(GameConfig.MAP_FOLDER_NAME)
						local beacon = map and map:FindFirstChild("VaultBeacon_" .. tostring(vIdxCopy))
						local skinId = if lastState then lastState.playerData.equippedSkin else "classic"
						EffectsAndAudioController.playUvScan(if beacon and beacon:IsA("BasePart") then beacon else nil, skinId)
					end)
				elseif isActive then
					for bIdx, stepVal in ipairs(GameConfig.BID_INCREMENTS) do
						local bidBtn = makeBtn(bidRow, "Bid_" .. tostring(stepVal), string.format(Localization.t(lang, "btn_bid"), stepVal),
							UDim2.new(1 / 3, -4, 0, 44), UDim2.new((bIdx - 1) / 3, 2, 0, 0), Color3.fromRGB(164, 76, 6))
						local vIdxCopy = v.vaultIndex
						bidBtn.MouseButton1Click:Connect(function()
							remotes.placeBid:FireServer(vIdxCopy, stepVal)
						end)
					end
				end
			end
		else
			local relics = state.playerData.relics
			if #relics == 0 then
				local emptyLbl = Instance.new("TextLabel")
				emptyLbl.Size = UDim2.new(1, 0, 1, 0)
				emptyLbl.BackgroundTransparency = 1
				emptyLbl.TextColor3 = Color3.fromRGB(148, 163, 184)
				emptyLbl.Font = Enum.Font.GothamBold
				emptyLbl.TextSize = 14
				emptyLbl.Text = Localization.t(lang, "no_haunts")
				emptyLbl.Parent = cardRow
			else
				for _, rel in ipairs(relics) do
					local card = Instance.new("Frame")
					card.Size = UDim2.new(1 / 3, -4, 1, 0)
					local isCursed = (rel.rarity == "CURSED" and not rel.purified)
					card.BackgroundColor3 = if isCursed then Color3.fromRGB(69, 10, 10) else Color3.fromRGB(15, 42, 58)
					card.Parent = cardRow
					makeCorner(card, 10)
					makeStroke(card, if isCursed then Color3.fromRGB(239, 68, 68) else Color3.fromRGB(56, 189, 248), 2)

					local rName = Instance.new("TextLabel")
					rName.Size = UDim2.new(1, -10, 0, 22)
					rName.Position = UDim2.new(0, 5, 0, 2)
					rName.BackgroundTransparency = 1
					rName.TextColor3 = Color3.fromRGB(248, 250, 252)
					rName.Font = Enum.Font.GothamBold
					rName.TextScaled = true
					local mutPrefix = if rel.mutation ~= nil and rel.mutation ~= "NONE"
						then "[" .. Localization.t(lang, "mut_" .. rel.mutation) .. "] " else ""
					rName.TextWrapped = true
					rName.Text = mutPrefix .. Localization.t(lang, rel.nameKey)
					rName.Parent = card
					addTextLimit(rName, 9, 13)

					local statusLbl = Instance.new("TextLabel")
					statusLbl.Size = UDim2.new(1, -10, 0, 20)
					statusLbl.Position = UDim2.new(0, 5, 0, 24)
					statusLbl.BackgroundTransparency = 1
					statusLbl.TextColor3 = if isCursed then Color3.fromRGB(252, 165, 165) else Color3.fromRGB(125, 211, 252)
					statusLbl.Font = Enum.Font.GothamBold
					statusLbl.TextScaled = true
					statusLbl.Text = relicStatus(rel, state.playerData)
					statusLbl.TextWrapped = true
					statusLbl.Parent = card
					addTextLimit(statusLbl, 9, 13)

					local idCopy = rel.id
					if isCursed then
						local multiplier = if state.isBloodMoon then GameConfig.BLOOD_MOON.incomeMult else GameConfig.PURIFY_INCOME_MULT
						local sealText = string.format(Localization.t(lang, "btn_seal"), multiplier)
						local sealBtn = makeBtn(card, "Seal_" .. idCopy, sealText,
							UDim2.new(if stacked then 1 else 0.5, if stacked then -8 else -6, 0, 44),
							UDim2.new(0, 4, 1, if stacked then -98 else -48), Color3.fromRGB(3, 105, 161))
						sealBtn.MouseButton1Click:Connect(function()
							remotes.nightAction:FireServer("seal", idCopy)
						end)
					end
					local split = isCursed and not stacked
					local dumpBtn = makeBtn(card, "Dump_" .. idCopy, saleText(rel, state.playerData),
						UDim2.new(if split then 0.5 else 1, if split then -6 else -8, 0, 44),
						UDim2.new(if split then 0.5 else 0, if split then 2 else 4, 1, -48),
						if isCursed then Color3.fromRGB(168, 35, 47) else Color3.fromRGB(51, 65, 85))
					dumpBtn.Activated:Connect(function()
						if rel.purified or (rel.mutation and rel.mutation ~= "NONE") then
							local now = os.clock()
							if saleId ~= idCopy or now >= saleDeadline then
								saleId, saleDeadline = idCopy, now + 4
								dumpBtn.Text = Localization.t(lang, "confirm_sale")
								return
							end
							if saleDeadline - now > 3.65 then
								return
							end
						end
						saleId = nil
						remotes.nightAction:FireServer("dump", idCopy)
					end)
					relicRefs[rel.id] = { status = statusLbl, sell = dumpBtn }
				end
			end
		end
	end

	btnShop.MouseButton1Click:Connect(function()
		helpModal.Visible = false
		shopModal.Visible = not shopModal.Visible
		if shopModal.Visible then
			selectTab("shop")
		end
	end)
	btnHelp.MouseButton1Click:Connect(function()
		shopModal.Visible = false
		helpModal.Visible = not helpModal.Visible
	end)
	btnSfx.MouseButton1Click:Connect(function()
		local nextVal = not EffectsAndAudioController.isSfxEnabled()
		EffectsAndAudioController.setSfxEnabled(nextVal)
		btnSfx.Text = if nextVal then Localization.t(lang, "btn_sfx_on") else Localization.t(lang, "btn_sfx_off")
	end)
	btnLang.MouseButton1Click:Connect(function()
		lang = if lang == "en" then "vi" else "en"
		btnLang.Text = string.upper(lang)
		codeBox.PlaceholderText = Localization.t(lang, "code_hint")
		btnShop.Text = Localization.t(lang, "btn_shop")
		btnSfx.Text = if EffectsAndAudioController.isSfxEnabled() then Localization.t(lang, "btn_sfx_on") else Localization.t(lang, "btn_sfx_off")
		helpText.Text = Localization.t(lang, "help_body")
		btnCloseHelp.Text = Localization.t(lang, "btn_close")
		refreshMotion()
		lastSignature = ""
		if lastState then
			renderState(lastState)
		end
		remotes.setLanguage:FireServer(lang)
	end)

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local state = lastState
		layout(if state then state.phase else "PEEK")
		if state then
			renderState(state)
		end
	end)
	layout("PEEK")
	WorldAnimator.init({
		peekVault = remotes.peekVault,
		placeBid = remotes.placeBid,
		nightAction = remotes.nightAction,
		tradeAction = remotes.tradeAction,
	})

	remotes.stateSync.OnClientEvent:Connect(function(payload: unknown)
		renderState(payload :: StatePayload)
	end)
	remotes.toastNotify.OnClientEvent:Connect(function(msg: unknown)
		if type(msg) == "string" then
			showToast(msg :: string)
		end
	end)
end

return HudController
