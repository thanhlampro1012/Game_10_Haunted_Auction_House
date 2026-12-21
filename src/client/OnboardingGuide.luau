--!strict
-- Hướng dẫn theo pha. Chỉ server được tiến bước và cấp thưởng.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local Localization = require(Shared:WaitForChild("Localization"))

local OnboardingGuide = {}
local STEP_SECONDS = 10

local function hint(state: GameTypes.StatePayload, lang: Localization.Lang): (string?, string?)
	local data = state.playerData
	local step = data.onboardingStep
	if step == 1 and state.phase == "PEEK" then
		return "Vault_2", string.format(Localization.t(lang, "guide_uv"), Localization.t(lang, "vault_2"))
	elseif step == 2 and state.phase == "BIDDING" then
		local vault = state.vaults[state.activeVaultIndex]
		if vault then
			local raise = GameConfig.BID_INCREMENTS[1]
			local missing = vault.currentBid + raise - data.coins
			local label = Localization.t(lang, vault.labelKey)
			local text = if missing > 0 then string.format(Localization.t(lang, "guide_bid_short"), missing, label)
				else string.format(Localization.t(lang, "guide_bid"), label, raise)
			return "Vault_" .. tostring(vault.vaultIndex), text
		end
	elseif step == 3 and state.phase == "NIGHT_HAUNT" then
		local target: GameTypes.RelicItem? = nil
		for _, item in ipairs(data.relics) do
			if item.rarity == "CURSED" and not item.purified and not item.sold
				and (not target or item.curseLevel > target.curseLevel) then
				target = item
			end
		end
		if target then
			local cost = GameConfig.sealCost(data.upgrades.fast_seal or 0)
			local name = Localization.t(lang, target.nameKey)
			local text = if data.availableCoins < cost then string.format(Localization.t(lang, "guide_seal_short"), cost - data.availableCoins, name)
				else string.format(Localization.t(lang, "guide_seal"), name, cost)
			return "SealingAltarRing", text
		end
	end
	return nil, nil
end

function OnboardingGuide.mount(topBar: Frame)
	local banner = Instance.new("TextLabel")
	banner.Name = "Onboarding"
	banner.Size = UDim2.new(1, 0, 0, 28)
	banner.Position = UDim2.new(0, 0, 1, 4)
	banner.BackgroundColor3 = Color3.fromRGB(46, 32, 78)
	banner.TextColor3 = Color3.fromRGB(255, 232, 164)
	banner.Font = Enum.Font.GothamBold
	banner.TextScaled = true
	banner.TextWrapped = true
	banner.Visible = false
	banner.Parent = topBar
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize, limit.MaxTextSize = 10, 15
	limit.Parent = banner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = banner

	local origin: Attachment? = nil
	local destination: Attachment? = nil
	local function pointAt(name: string?)
		if not name and not origin and not destination then
			return
		end
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local map = name and Workspace:FindFirstChild(GameConfig.MAP_FOLDER_NAME)
		local target = if map and name then map:FindFirstChild(name) else nil
		if root and target and origin and destination and origin.Parent == root and destination.Parent == target then
			return
		end
		if origin then
			origin:Destroy()
			origin = nil
		end
		if destination then
			destination:Destroy()
			destination = nil
		end
		if not root or not root:IsA("BasePart") or not target or not target:IsA("BasePart") then
			return
		end
		local start = Instance.new("Attachment")
		start.Name = "GuideStart"
		start.Position = Vector3.new(0, -1.5, 0)
		start.Parent = root
		local finish = Instance.new("Attachment")
		finish.Name = "GuideTarget"
		finish.Position = Vector3.new(0, 0, if name == "SealingAltarRing" then 0 else target.Size.Z / 2)
		finish.Parent = target
		local beam = Instance.new("Beam")
		beam.Name = "GuideBeam"
		beam.Attachment0, beam.Attachment1 = start, finish
		beam.Width0, beam.Width1 = 0.12, 0.35
		beam.FaceCamera = true
		beam.LightEmission = 0.8
		beam.Color = ColorSequence.new(Color3.fromRGB(177, 158, 255), Color3.fromRGB(255, 212, 111))
		beam.Transparency = NumberSequence.new(0.18)
		beam.Parent = start
		origin, destination = start, finish
	end

	local lastStep, lastRound, untilTime = 0, 0, 0
	return function(state: GameTypes.StatePayload, lang: Localization.Lang, reduced: boolean)
		local step = state.playerData.onboardingStep
		local name, text = hint(state, lang)
		if step and name and (step ~= lastStep or state.roundNumber ~= lastRound) then
			lastStep, lastRound = step, state.roundNumber
			untilTime = os.clock() + STEP_SECONDS
		end
		banner.Visible = name ~= nil and os.clock() < untilTime
		if banner.Visible and text then
			banner.Text = text
		end
		pointAt(if banner.Visible and not reduced then name else nil)
	end
end

return OnboardingGuide
