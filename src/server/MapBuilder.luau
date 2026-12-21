--!strict
-- src/server/MapBuilder.luau
-- Dựng hoặc xác minh Đại sảnh Đấu giá + 3 Kho hàng + 4 Phòng trưng bày + Bệ Phong Ấn

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local MapBuilder = {}

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	pos: Vector3,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean?,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = pos
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = if canCollide == nil then true else canCollide
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- BEGIN HALL DECOR
local function ensureHallDecor(folder: Folder)
	local function signFace(part: Part, face: Enum.NormalId, number: string)
		local surface = Instance.new("SurfaceGui")
		surface.Name = face.Name
		surface.Face = face
		surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		surface.CanvasSize = Vector2.new(640, 116)
		surface.LightInfluence = 0
		surface.Parent = part
		local label = Instance.new("TextLabel")
		label.Name = "GalleryName"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(255, 225, 159)
		label.Text = number
		label.Parent = surface
	end

	local function place(name: string, size: Vector3, position: Vector3, color: Color3, material: Enum.Material,
		tilt: number?, roll: number?, ball: boolean?, yaw: number?)
		if folder:FindFirstChild(name) then
			return
		end
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide = name == "HallCeiling"
		part.CanTouch = false
		part.CanQuery = part.CanCollide
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Size = size
		part.CFrame = CFrame.new(position) * CFrame.Angles(math.rad(tilt or 0), math.rad(yaw or 0), math.rad(roll or 0))
		part.Color = color
		part.Material = material
		if ball then
			part.Shape = Enum.PartType.Ball
		end
		if name == "Chandelier" then
			local light = Instance.new("PointLight")
			light.Name = "WarmLight"
			light.Color = color
			light.Brightness = 1.8
			light.Range = 32
			light.Shadows = false
			light.Parent = part
		end
		if string.match(name, "^Leaderboard_") then
			local surface = Instance.new("SurfaceGui")
			surface.Name = "Rankings"
			surface.Face = Enum.NormalId.Front
			surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			surface.CanvasSize = Vector2.new(960, 780)
			surface.LightInfluence = 0
			surface.Parent = part
		end
		local number = string.match(name, "^GallerySign_(%d+)$")
		if number then
			signFace(part, Enum.NormalId.Front, number)
			signFace(part, Enum.NormalId.Back, number)
		end
		part.Parent = folder
	end

	-- BEGIN GENERATED PARTS
	-- Tự sinh từ hall_decor() trong tools/build_roblox_artifacts.py
	local stone = Color3.fromRGB(57, 52, 68)
	local paleStone = Color3.fromRGB(122, 107, 106)
	local walnut = Color3.fromRGB(76, 38, 32)
	local ebony = Color3.fromRGB(38, 23, 29)
	local gold = Color3.fromRGB(224, 166, 66)
	local bronze = Color3.fromRGB(136, 78, 38)
	local velvet = Color3.fromRGB(108, 21, 48)
	local enamel = Color3.fromRGB(35, 24, 53)
	local amber = Color3.fromRGB(255, 188, 99)
	local violet = Color3.fromRGB(109, 40, 217)
	local silver = Color3.fromRGB(203, 213, 225)
	local slateCoat = Color3.fromRGB(71, 85, 105)
	local porcelain = Color3.fromRGB(241, 218, 196)
	place("Plinth_West_1", Vector3.new(2.8, 1.2, 2.8), Vector3.new(-34.5, 0.6, -30), paleStone, Enum.Material.Marble)
	place("Pillar_West_1", Vector3.new(1.85, 15.6, 1.85), Vector3.new(-34.5, 9, -30), stone, Enum.Material.Slate)
	place("Capital_West_1", Vector3.new(2.7, 0.48, 2.7), Vector3.new(-34.5, 11.5, -30), gold, Enum.Material.Metal)
	place("Arch_West_1_5", Vector3.new(1.2, 0.65, 11.7), Vector3.new(-34.5, 14.5, -25), walnut, Enum.Material.Wood, -31, 0, false, 0)
	place("Arch_West_1_15", Vector3.new(1.2, 0.65, 11.7), Vector3.new(-34.5, 14.5, -15), walnut, Enum.Material.Wood, 31, 0, false, 0)
	place("Plinth_West_2", Vector3.new(2.8, 1.2, 2.8), Vector3.new(-34.5, 0.6, -10), paleStone, Enum.Material.Marble)
	place("Pillar_West_2", Vector3.new(1.85, 15.6, 1.85), Vector3.new(-34.5, 9, -10), stone, Enum.Material.Slate)
	place("Capital_West_2", Vector3.new(2.7, 0.48, 2.7), Vector3.new(-34.5, 11.5, -10), gold, Enum.Material.Metal)
	place("Arch_West_2_5", Vector3.new(1.2, 0.65, 11.7), Vector3.new(-34.5, 14.5, -5), walnut, Enum.Material.Wood, -31, 0, false, 0)
	place("Arch_West_2_15", Vector3.new(1.2, 0.65, 11.7), Vector3.new(-34.5, 14.5, 5), walnut, Enum.Material.Wood, 31, 0, false, 0)
	place("Plinth_West_3", Vector3.new(2.8, 1.2, 2.8), Vector3.new(-34.5, 0.6, 10), paleStone, Enum.Material.Marble)
	place("Pillar_West_3", Vector3.new(1.85, 15.6, 1.85), Vector3.new(-34.5, 9, 10), stone, Enum.Material.Slate)
	place("Capital_West_3", Vector3.new(2.7, 0.48, 2.7), Vector3.new(-34.5, 11.5, 10), gold, Enum.Material.Metal)
	place("Arch_West_3_5", Vector3.new(1.2, 0.65, 11.7), Vector3.new(-34.5, 14.5, 15), walnut, Enum.Material.Wood, -31, 0, false, 0)
	place("Arch_West_3_15", Vector3.new(1.2, 0.65, 11.7), Vector3.new(-34.5, 14.5, 25), walnut, Enum.Material.Wood, 31, 0, false, 0)
	place("Plinth_West_4", Vector3.new(2.8, 1.2, 2.8), Vector3.new(-34.5, 0.6, 30), paleStone, Enum.Material.Marble)
	place("Pillar_West_4", Vector3.new(1.85, 15.6, 1.85), Vector3.new(-34.5, 9, 30), stone, Enum.Material.Slate)
	place("Capital_West_4", Vector3.new(2.7, 0.48, 2.7), Vector3.new(-34.5, 11.5, 30), gold, Enum.Material.Metal)
	place("Cornice_West", Vector3.new(2.6, 1.2, 72), Vector3.new(-34.5, 17.4, 0), walnut, Enum.Material.Wood)
	place("Plinth_East_1", Vector3.new(2.8, 1.2, 2.8), Vector3.new(34.5, 0.6, -30), paleStone, Enum.Material.Marble)
	place("Pillar_East_1", Vector3.new(1.85, 15.6, 1.85), Vector3.new(34.5, 9, -30), stone, Enum.Material.Slate)
	place("Capital_East_1", Vector3.new(2.7, 0.48, 2.7), Vector3.new(34.5, 11.5, -30), gold, Enum.Material.Metal)
	place("Arch_East_1_5", Vector3.new(1.2, 0.65, 11.7), Vector3.new(34.5, 14.5, -25), walnut, Enum.Material.Wood, -31, 0, false, 0)
	place("Arch_East_1_15", Vector3.new(1.2, 0.65, 11.7), Vector3.new(34.5, 14.5, -15), walnut, Enum.Material.Wood, 31, 0, false, 0)
	place("Plinth_East_2", Vector3.new(2.8, 1.2, 2.8), Vector3.new(34.5, 0.6, -10), paleStone, Enum.Material.Marble)
	place("Pillar_East_2", Vector3.new(1.85, 15.6, 1.85), Vector3.new(34.5, 9, -10), stone, Enum.Material.Slate)
	place("Capital_East_2", Vector3.new(2.7, 0.48, 2.7), Vector3.new(34.5, 11.5, -10), gold, Enum.Material.Metal)
	place("Arch_East_2_5", Vector3.new(1.2, 0.65, 11.7), Vector3.new(34.5, 14.5, -5), walnut, Enum.Material.Wood, -31, 0, false, 0)
	place("Arch_East_2_15", Vector3.new(1.2, 0.65, 11.7), Vector3.new(34.5, 14.5, 5), walnut, Enum.Material.Wood, 31, 0, false, 0)
	place("Plinth_East_3", Vector3.new(2.8, 1.2, 2.8), Vector3.new(34.5, 0.6, 10), paleStone, Enum.Material.Marble)
	place("Pillar_East_3", Vector3.new(1.85, 15.6, 1.85), Vector3.new(34.5, 9, 10), stone, Enum.Material.Slate)
	place("Capital_East_3", Vector3.new(2.7, 0.48, 2.7), Vector3.new(34.5, 11.5, 10), gold, Enum.Material.Metal)
	place("Arch_East_3_5", Vector3.new(1.2, 0.65, 11.7), Vector3.new(34.5, 14.5, 15), walnut, Enum.Material.Wood, -31, 0, false, 0)
	place("Arch_East_3_15", Vector3.new(1.2, 0.65, 11.7), Vector3.new(34.5, 14.5, 25), walnut, Enum.Material.Wood, 31, 0, false, 0)
	place("Plinth_East_4", Vector3.new(2.8, 1.2, 2.8), Vector3.new(34.5, 0.6, 30), paleStone, Enum.Material.Marble)
	place("Pillar_East_4", Vector3.new(1.85, 15.6, 1.85), Vector3.new(34.5, 9, 30), stone, Enum.Material.Slate)
	place("Capital_East_4", Vector3.new(2.7, 0.48, 2.7), Vector3.new(34.5, 11.5, 30), gold, Enum.Material.Metal)
	place("Cornice_East", Vector3.new(2.6, 1.2, 72), Vector3.new(34.5, 17.4, 0), walnut, Enum.Material.Wood)
	place("HallCeiling", Vector3.new(72, 0.6, 72), Vector3.new(0, 18.3, 0), stone, Enum.Material.Slate)
	place("RoofBeam_-22", Vector3.new(69, 0.6, 0.8), Vector3.new(0, 17.7, -22), walnut, Enum.Material.Wood)
	place("RoofBeam_19.6", Vector3.new(69, 0.6, 0.8), Vector3.new(0, 17.7, 19.6), walnut, Enum.Material.Wood)
	place("RoofBeam_31", Vector3.new(69, 0.6, 0.8), Vector3.new(0, 17.7, 31), walnut, Enum.Material.Wood)
	place("Drape_1", Vector3.new(12, 10.6, 0.24), Vector3.new(-16, 7.3, -35.7), velvet, Enum.Material.Fabric)
	place("VaultLintel_1", Vector3.new(10.35, 0.32, 8.3), Vector3.new(-16, 11.16, -24), bronze, Enum.Material.Metal)
	place("VaultSeal_1", Vector3.new(2.2, 2.2, 0.16), Vector3.new(-16, 6, -19.9), gold, Enum.Material.Metal, 0, 45, false, 0)
	place("VaultInset_1", Vector3.new(1.72, 1.72, 0.12), Vector3.new(-16, 6, -19.79), enamel, Enum.Material.SmoothPlastic, 0, 45, false, 0)
	place("VaultKey_1", Vector3.new(0.32, 1.1, 0.1), Vector3.new(-16, 6, -19.7), gold, Enum.Material.Metal)
	place("VaultRail_1_-1", Vector3.new(0.23, 9, 0.23), Vector3.new(-20.53, 6.5, -19.9), bronze, Enum.Material.Metal)
	place("StageArch_1_-1", Vector3.new(7.65, 0.4, 0.55), Vector3.new(-19.2, 12.5, -35.35), gold, Enum.Material.Metal, 0, 33, false, 0)
	place("VaultRail_1_1", Vector3.new(0.23, 9, 0.23), Vector3.new(-11.469999999999999, 6.5, -19.9), bronze, Enum.Material.Metal)
	place("StageArch_1_1", Vector3.new(7.65, 0.4, 0.55), Vector3.new(-12.8, 12.5, -35.35), gold, Enum.Material.Metal, 0, -33, false, 0)
	place("Drape_2", Vector3.new(12, 10.6, 0.24), Vector3.new(0, 7.3, -35.7), velvet, Enum.Material.Fabric)
	place("VaultLintel_2", Vector3.new(10.35, 0.32, 8.3), Vector3.new(0, 11.16, -24), bronze, Enum.Material.Metal)
	place("VaultSeal_2", Vector3.new(2.2, 2.2, 0.16), Vector3.new(0, 6, -19.9), gold, Enum.Material.Metal, 0, 45, false, 0)
	place("VaultInset_2", Vector3.new(1.72, 1.72, 0.12), Vector3.new(0, 6, -19.79), enamel, Enum.Material.SmoothPlastic, 0, 45, false, 0)
	place("VaultKey_2", Vector3.new(0.32, 1.1, 0.1), Vector3.new(0, 6, -19.7), gold, Enum.Material.Metal)
	place("VaultRail_2_-1", Vector3.new(0.23, 9, 0.23), Vector3.new(-4.53, 6.5, -19.9), bronze, Enum.Material.Metal)
	place("StageArch_2_-1", Vector3.new(7.65, 0.4, 0.55), Vector3.new(-3.2, 12.5, -35.35), gold, Enum.Material.Metal, 0, 33, false, 0)
	place("VaultRail_2_1", Vector3.new(0.23, 9, 0.23), Vector3.new(4.53, 6.5, -19.9), bronze, Enum.Material.Metal)
	place("StageArch_2_1", Vector3.new(7.65, 0.4, 0.55), Vector3.new(3.2, 12.5, -35.35), gold, Enum.Material.Metal, 0, -33, false, 0)
	place("Drape_3", Vector3.new(12, 10.6, 0.24), Vector3.new(16, 7.3, -35.7), velvet, Enum.Material.Fabric)
	place("VaultLintel_3", Vector3.new(10.35, 0.32, 8.3), Vector3.new(16, 11.16, -24), bronze, Enum.Material.Metal)
	place("VaultSeal_3", Vector3.new(2.2, 2.2, 0.16), Vector3.new(16, 6, -19.9), gold, Enum.Material.Metal, 0, 45, false, 0)
	place("VaultInset_3", Vector3.new(1.72, 1.72, 0.12), Vector3.new(16, 6, -19.79), enamel, Enum.Material.SmoothPlastic, 0, 45, false, 0)
	place("VaultKey_3", Vector3.new(0.32, 1.1, 0.1), Vector3.new(16, 6, -19.7), gold, Enum.Material.Metal)
	place("VaultRail_3_-1", Vector3.new(0.23, 9, 0.23), Vector3.new(11.469999999999999, 6.5, -19.9), bronze, Enum.Material.Metal)
	place("StageArch_3_-1", Vector3.new(7.65, 0.4, 0.55), Vector3.new(12.8, 12.5, -35.35), gold, Enum.Material.Metal, 0, 33, false, 0)
	place("VaultRail_3_1", Vector3.new(0.23, 9, 0.23), Vector3.new(20.53, 6.5, -19.9), bronze, Enum.Material.Metal)
	place("StageArch_3_1", Vector3.new(7.65, 0.4, 0.55), Vector3.new(19.2, 12.5, -35.35), gold, Enum.Material.Metal, 0, -33, false, 0)
	place("StageTrim_Left", Vector3.new(0.4, 0.14, 17.2), Vector3.new(-27.8, 2.07, -24), gold, Enum.Material.Metal)
	place("StageTrim_Right", Vector3.new(0.4, 0.14, 17.2), Vector3.new(27.8, 2.07, -24), gold, Enum.Material.Metal)
	place("StageTrim_Front", Vector3.new(56, 0.14, 0.4), Vector3.new(0, 2.07, -15.2), gold, Enum.Material.Metal)
	place("StageTrim_Back", Vector3.new(56, 0.14, 0.4), Vector3.new(0, 2.07, -32.8), gold, Enum.Material.Metal)
	place("AuctionPodium", Vector3.new(3.9, 3.1, 2.25), Vector3.new(8, 3.55, -17), walnut, Enum.Material.Wood)
	place("PodiumFoot", Vector3.new(4.45, 0.38, 2.6), Vector3.new(8, 2.19, -17), bronze, Enum.Material.Metal)
	place("PodiumTop", Vector3.new(4.7, 0.35, 2.7), Vector3.new(8, 5.275, -17), ebony, Enum.Material.Wood)
	place("PodiumLip", Vector3.new(4.75, 0.12, 2.75), Vector3.new(8, 5.05, -17), gold, Enum.Material.Metal)
	place("PodiumCrest", Vector3.new(1.35, 1.35, 0.11), Vector3.new(8, 3.7, -15.81), gold, Enum.Material.Metal, 0, 45, false, 0)
	place("PodiumGem", Vector3.new(0.9, 0.9, 0.12), Vector3.new(8, 3.7, -15.73), velvet, Enum.Material.Fabric, 0, 45, false, 0)
	place("SoundBlock", Vector3.new(1.55, 0.19, 1.4), Vector3.new(6.95, 5.545, -16.8), bronze, Enum.Material.Metal)
	place("AuctionGavel", Vector3.new(0.78, 1.24, 0.78), Vector3.new(6.95, 6.26, -16.8), ebony, Enum.Material.Wood)
	place("GavelBandTop", Vector3.new(0.88, 0.16, 0.88), Vector3.new(6.95, 6.72, -16.8), gold, Enum.Material.Metal)
	place("GavelBandBase", Vector3.new(0.88, 0.16, 0.88), Vector3.new(6.95, 5.8, -16.8), gold, Enum.Material.Metal)
	place("GavelHandle", Vector3.new(2.65, 0.22, 0.22), Vector3.new(8.37, 5.95, -16.8), walnut, Enum.Material.Wood, 0, -14, false, 0)
	place("GavelGrip", Vector3.new(0.86, 0.32, 0.32), Vector3.new(9.34, 5.71, -16.8), gold, Enum.Material.Metal, 0, -14, false, 0)
	place("CeilingBeam", Vector3.new(69, 0.8, 1.3), Vector3.new(0, 17.5, -4), ebony, Enum.Material.Wood)
	place("ChandelierChain", Vector3.new(0.24, 3.2, 0.24), Vector3.new(0, 15.6, -4), bronze, Enum.Material.Metal)
	place("ChandelierCross", Vector3.new(8, 0.22, 0.34), Vector3.new(0, 14.2, -4), gold, Enum.Material.Metal)
	place("ChandelierRail", Vector3.new(0.34, 0.22, 8), Vector3.new(0, 14.2, -4), gold, Enum.Material.Metal)
	place("ChandelierCrown", Vector3.new(1.9, 0.32, 1.9), Vector3.new(0, 14, -4), bronze, Enum.Material.Metal)
	place("Chandelier", Vector3.new(1.85, 1.85, 1.85), Vector3.new(0, 13.3, -4), amber, Enum.Material.Neon, 0, 0, true, 0)
	place("CandleCup_1", Vector3.new(0.72, 0.32, 0.72), Vector3.new(-3.8, 14.4, -4), bronze, Enum.Material.Metal)
	place("Candle_1", Vector3.new(0.36, 1, 0.36), Vector3.new(-3.8, 15, -4), amber, Enum.Material.Neon)
	place("CandleCup_2", Vector3.new(0.72, 0.32, 0.72), Vector3.new(3.8, 14.4, -4), bronze, Enum.Material.Metal)
	place("Candle_2", Vector3.new(0.36, 1, 0.36), Vector3.new(3.8, 15, -4), amber, Enum.Material.Neon)
	place("CandleCup_3", Vector3.new(0.72, 0.32, 0.72), Vector3.new(0, 14.4, -7.8), bronze, Enum.Material.Metal)
	place("Candle_3", Vector3.new(0.36, 1, 0.36), Vector3.new(0, 15, -7.8), amber, Enum.Material.Neon)
	place("CandleCup_4", Vector3.new(0.72, 0.32, 0.72), Vector3.new(0, 14.4, -0.2), bronze, Enum.Material.Metal)
	place("Candle_4", Vector3.new(0.36, 1, 0.36), Vector3.new(0, 15, -0.2), amber, Enum.Material.Neon)
	place("Leaderboard_Coins", Vector3.new(14.5, 9.6, 0.28), Vector3.new(-35.4, 6.2, -20), enamel, Enum.Material.SmoothPlastic, 0, 0, false, -90)
	place("BoardFrame_Coins", Vector3.new(14.95, 10.05, 0.14), Vector3.new(-35.56, 6.2, -20), gold, Enum.Material.Metal, 0, 0, false, -90)
	place("Leaderboard_Purified", Vector3.new(14.5, 9.6, 0.28), Vector3.new(35.4, 6.2, -20), enamel, Enum.Material.SmoothPlastic, 0, 0, false, 90)
	place("BoardFrame_Purified", Vector3.new(14.95, 10.05, 0.14), Vector3.new(35.56, 6.2, -20), gold, Enum.Material.Metal, 0, 0, false, 90)
	place("BotBody_BaronVex", Vector3.new(2.1, 3.3, 1.3), Vector3.new(-9, 1.65, -9), velvet, Enum.Material.Fabric)
	place("BotHead_BaronVex", Vector3.new(1.35, 1.35, 1.35), Vector3.new(-9, 3.95, -9), porcelain, Enum.Material.SmoothPlastic, 0, 0, true, 0)
	place("BotHat_BaronVex", Vector3.new(1.6, 0.65, 1.6), Vector3.new(-9, 4.7, -9), gold, Enum.Material.Metal)
	place("BotPaddle_BaronVex", Vector3.new(0.95, 1.25, 0.18), Vector3.new(-7.75, 3.6, -9.3), paleStone, Enum.Material.Marble)
	place("BotBody_LadyMira", Vector3.new(2.1, 3.3, 1.3), Vector3.new(0, 1.65, -10.5), violet, Enum.Material.Fabric)
	place("BotHead_LadyMira", Vector3.new(1.35, 1.35, 1.35), Vector3.new(0, 3.95, -10.5), porcelain, Enum.Material.SmoothPlastic, 0, 0, true, 0)
	place("BotHat_LadyMira", Vector3.new(1.6, 0.65, 1.6), Vector3.new(0, 4.7, -10.5), silver, Enum.Material.Metal)
	place("BotPaddle_LadyMira", Vector3.new(0.95, 1.25, 0.18), Vector3.new(1.25, 3.6, -10.8), paleStone, Enum.Material.Marble)
	place("BotBody_CheapBob", Vector3.new(2.1, 3.3, 1.3), Vector3.new(9, 1.65, -9), slateCoat, Enum.Material.Fabric)
	place("BotHead_CheapBob", Vector3.new(1.35, 1.35, 1.35), Vector3.new(9, 3.95, -9), porcelain, Enum.Material.SmoothPlastic, 0, 0, true, 0)
	place("BotHat_CheapBob", Vector3.new(1.6, 0.65, 1.6), Vector3.new(9, 4.7, -9), bronze, Enum.Material.Metal)
	place("BotPaddle_CheapBob", Vector3.new(0.95, 1.25, 0.18), Vector3.new(10.25, 3.6, -9.3), paleStone, Enum.Material.Marble)
	place("GallerySign_1", Vector3.new(11, 2, 0.3), Vector3.new(-24, 7.83, 19.6), enamel, Enum.Material.SmoothPlastic)
	place("SignCrown_1", Vector3.new(11.35, 0.12, 0.4), Vector3.new(-24, 8.89, 19.6), gold, Enum.Material.Metal)
	place("SignSill_1", Vector3.new(11.35, 0.12, 0.4), Vector3.new(-24, 6.77, 19.6), gold, Enum.Material.Metal)
	place("SignLeft_1", Vector3.new(0.09, 8.54, 0.09), Vector3.new(-28.6, 13.18, 19.6), bronze, Enum.Material.Metal)
	place("SignRight_1", Vector3.new(0.09, 8.54, 0.09), Vector3.new(-19.4, 13.18, 19.6), bronze, Enum.Material.Metal)
	place("GallerySign_2", Vector3.new(11, 2, 0.3), Vector3.new(-8, 7.83, 19.6), enamel, Enum.Material.SmoothPlastic)
	place("SignCrown_2", Vector3.new(11.35, 0.12, 0.4), Vector3.new(-8, 8.89, 19.6), gold, Enum.Material.Metal)
	place("SignSill_2", Vector3.new(11.35, 0.12, 0.4), Vector3.new(-8, 6.77, 19.6), gold, Enum.Material.Metal)
	place("SignLeft_2", Vector3.new(0.09, 8.54, 0.09), Vector3.new(-12.6, 13.18, 19.6), bronze, Enum.Material.Metal)
	place("SignRight_2", Vector3.new(0.09, 8.54, 0.09), Vector3.new(-3.4000000000000004, 13.18, 19.6), bronze, Enum.Material.Metal)
	place("GallerySign_3", Vector3.new(11, 2, 0.3), Vector3.new(8, 7.83, 19.6), enamel, Enum.Material.SmoothPlastic)
	place("SignCrown_3", Vector3.new(11.35, 0.12, 0.4), Vector3.new(8, 8.89, 19.6), gold, Enum.Material.Metal)
	place("SignSill_3", Vector3.new(11.35, 0.12, 0.4), Vector3.new(8, 6.77, 19.6), gold, Enum.Material.Metal)
	place("SignLeft_3", Vector3.new(0.09, 8.54, 0.09), Vector3.new(3.4000000000000004, 13.18, 19.6), bronze, Enum.Material.Metal)
	place("SignRight_3", Vector3.new(0.09, 8.54, 0.09), Vector3.new(12.6, 13.18, 19.6), bronze, Enum.Material.Metal)
	place("GallerySign_4", Vector3.new(11, 2, 0.3), Vector3.new(24, 7.83, 19.6), enamel, Enum.Material.SmoothPlastic)
	place("SignCrown_4", Vector3.new(11.35, 0.12, 0.4), Vector3.new(24, 8.89, 19.6), gold, Enum.Material.Metal)
	place("SignSill_4", Vector3.new(11.35, 0.12, 0.4), Vector3.new(24, 6.77, 19.6), gold, Enum.Material.Metal)
	place("SignLeft_4", Vector3.new(0.09, 8.54, 0.09), Vector3.new(19.4, 13.18, 19.6), bronze, Enum.Material.Metal)
	place("SignRight_4", Vector3.new(0.09, 8.54, 0.09), Vector3.new(28.6, 13.18, 19.6), bronze, Enum.Material.Metal)
	place("GallerySign_5", Vector3.new(11, 2, 0.3), Vector3.new(-24, 7.83, 5.6), enamel, Enum.Material.SmoothPlastic)
	place("SignCrown_5", Vector3.new(11.35, 0.12, 0.4), Vector3.new(-24, 8.89, 5.6), gold, Enum.Material.Metal)
	place("SignSill_5", Vector3.new(11.35, 0.12, 0.4), Vector3.new(-24, 6.77, 5.6), gold, Enum.Material.Metal)
	place("SignLeft_5", Vector3.new(0.09, 8.54, 0.09), Vector3.new(-28.6, 13.18, 5.6), bronze, Enum.Material.Metal)
	place("SignRight_5", Vector3.new(0.09, 8.54, 0.09), Vector3.new(-19.4, 13.18, 5.6), bronze, Enum.Material.Metal)
	place("GallerySign_6", Vector3.new(11, 2, 0.3), Vector3.new(24, 7.83, 5.6), enamel, Enum.Material.SmoothPlastic)
	place("SignCrown_6", Vector3.new(11.35, 0.12, 0.4), Vector3.new(24, 8.89, 5.6), gold, Enum.Material.Metal)
	place("SignSill_6", Vector3.new(11.35, 0.12, 0.4), Vector3.new(24, 6.77, 5.6), gold, Enum.Material.Metal)
	place("SignLeft_6", Vector3.new(0.09, 8.54, 0.09), Vector3.new(19.4, 13.18, 5.6), bronze, Enum.Material.Metal)
	place("SignRight_6", Vector3.new(0.09, 8.54, 0.09), Vector3.new(28.6, 13.18, 5.6), bronze, Enum.Material.Metal)
	place("GallerySign_7", Vector3.new(11, 2, 0.3), Vector3.new(-24, 7.83, 32.6), enamel, Enum.Material.SmoothPlastic)
	place("SignCrown_7", Vector3.new(11.35, 0.12, 0.4), Vector3.new(-24, 8.89, 32.6), gold, Enum.Material.Metal)
	place("SignSill_7", Vector3.new(11.35, 0.12, 0.4), Vector3.new(-24, 6.77, 32.6), gold, Enum.Material.Metal)
	place("SignLeft_7", Vector3.new(0.09, 8.54, 0.09), Vector3.new(-28.6, 13.18, 32.6), bronze, Enum.Material.Metal)
	place("SignRight_7", Vector3.new(0.09, 8.54, 0.09), Vector3.new(-19.4, 13.18, 32.6), bronze, Enum.Material.Metal)
	place("GallerySign_8", Vector3.new(11, 2, 0.3), Vector3.new(24, 7.83, 32.6), enamel, Enum.Material.SmoothPlastic)
	place("SignCrown_8", Vector3.new(11.35, 0.12, 0.4), Vector3.new(24, 8.89, 32.6), gold, Enum.Material.Metal)
	place("SignSill_8", Vector3.new(11.35, 0.12, 0.4), Vector3.new(24, 6.77, 32.6), gold, Enum.Material.Metal)
	place("SignLeft_8", Vector3.new(0.09, 8.54, 0.09), Vector3.new(19.4, 13.18, 32.6), bronze, Enum.Material.Metal)
	place("SignRight_8", Vector3.new(0.09, 8.54, 0.09), Vector3.new(28.6, 13.18, 32.6), bronze, Enum.Material.Metal)
	-- END GENERATED PARTS
end
-- END HALL DECOR

local lastLighting: string? = nil
local transitions: { Tween } = {}
-- Cho đồng hồ đi qua nửa đêm theo chiều thuận, kể cả khi chuyển pha bị ngắt.
local hours = Instance.new("NumberValue")
hours.Changed:Connect(function(value: number)
	Lighting.ClockTime = value % 24
end)

function MapBuilder.setPhaseLighting(isNight: boolean, bloodMoon: boolean?)
	local mode = if not isNight then "DAY" elseif bloodMoon then "BLOOD_MOON" else "NIGHT_HAUNT"
	if lastLighting == mode then
		return
	end
	local fog = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	if not fog.Parent then
		fog.Name = "AuctionMist"
		fog.Density = 0
		fog.Haze = 0
		fog.Parent = Lighting
	end
	local brightness = if isNight then 1.1 else 2.4
	local ambient = if isNight then Color3.fromRGB(48, 38, 72) else Color3.fromRGB(140, 128, 112)
	local outdoor = if isNight then Color3.fromRGB(30, 26, 56) else Color3.fromRGB(165, 160, 150)
	local density = if isNight then 0.36 else 0
	local haze = if isNight then 1.8 else 0
	local color = if isNight then Color3.fromRGB(152, 135, 211) else Color3.fromRGB(230, 220, 202)
	local decay = if isNight then Color3.fromRGB(72, 52, 118) else Color3.fromRGB(185, 172, 164)
	local targetHour = if isNight then 0.5 else 14
	if mode == "BLOOD_MOON" then
		ambient = Color3.fromRGB(100, 29, 48)
		outdoor = Color3.fromRGB(70, 20, 38)
		color = Color3.fromRGB(222, 104, 120)
		decay = Color3.fromRGB(112, 26, 54)
		haze = 2.1
	end
	local first = lastLighting == nil
	lastLighting = mode
	if first then
		hours.Value = targetHour
		Lighting.Brightness = brightness
		Lighting.Ambient = ambient
		Lighting.OutdoorAmbient = outdoor
		fog.Density = density
		fog.Haze = haze
		fog.Color = color
		fog.Decay = decay
		return
	end

	for _, tween in ipairs(transitions) do
		tween:Cancel()
		tween:Destroy()
	end
	hours.Value = Lighting.ClockTime
	local info = TweenInfo.new(if isNight then 3.2 else 2.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	transitions = {
		TweenService:Create(hours, info, { Value = if targetHour < hours.Value then targetHour + 24 else targetHour }),
		TweenService:Create(Lighting, info, { Brightness = brightness, Ambient = ambient, OutdoorAmbient = outdoor }),
		TweenService:Create(fog, info, { Density = density, Haze = haze, Color = color, Decay = decay }),
	}
	for _, tween in ipairs(transitions) do
		tween:Play()
	end
end

-- Có thể nâng cấp place cũ mà không di chuyển hoặc tạo trùng bệ đã có.
local function ensureGalleries(folder: Folder)
	local function ensurePart(parent: Folder, name: string, size: Vector3, pos: Vector3, color: Color3,
		material: Enum.Material, collision: boolean?, transparency: number?): Part
		local existing = parent:FindFirstChild(name)
		if existing and existing:IsA("Part") then
			return existing
		end
		return makePart(parent, name, size, pos, color, material, collision, transparency)
	end
	for gIdx, gPos in ipairs(GameConfig.GALLERY_ORIGINS) do
		ensurePart(
			folder,
			"GalleryBase_" .. tostring(gIdx),
			Vector3.new(12, 0.4, 10),
			Vector3.new(gPos.X, 0.2, gPos.Z),
			Color3.fromRGB(51, 65, 85),
			Enum.Material.SmoothPlastic
		)
		for pIdx = 1, 3 do
			local offsetX = (pIdx - 2) * 3.5
			ensurePart(
				folder,
				"Pedestal_" .. tostring(gIdx) .. "_" .. tostring(pIdx),
				Vector3.new(2.2, 2.4, 2.2),
				Vector3.new(gPos.X + offsetX, 1.4, gPos.Z),
				Color3.fromRGB(226, 232, 240),
				Enum.Material.Marble
			)
			local orb = ensurePart(
				folder,
				"RelicOrb_" .. tostring(gIdx) .. "_" .. tostring(pIdx),
				Vector3.new(1.5, 1.5, 1.5),
				Vector3.new(gPos.X + offsetX, 3.4, gPos.Z),
				Color3.fromRGB(148, 163, 184),
				Enum.Material.Neon,
				false,
				0.75
			)
			orb.Shape = Enum.PartType.Ball
		end
	end
end

function MapBuilder.ensureMapBuilt(): Folder
	local existing = Workspace:FindFirstChild(GameConfig.MAP_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		ensureHallDecor(existing)
		ensureGalleries(existing)
		MapBuilder.setPhaseLighting(false)
		return existing
	end

	local folder = Instance.new("Folder")
	folder.Name = GameConfig.MAP_FOLDER_NAME
	folder.Parent = Workspace

	-- Sàn đại sảnh & tường bao quanh ấm cổ điển
	makePart(folder, "GrandHallFloor", Vector3.new(76, 1, 76), Vector3.new(0, -0.5, 0), Color3.fromRGB(82, 58, 42), Enum.Material.WoodPlanks)
	makePart(folder, "StageCarpet", Vector3.new(54, 0.2, 22), Vector3.new(0, 0.1, -22), Color3.fromRGB(127, 29, 29), Enum.Material.Fabric, false)
	makePart(folder, "NorthWall", Vector3.new(76, 18, 2), Vector3.new(0, 9, -37), Color3.fromRGB(58, 48, 42), Enum.Material.Slate)
	makePart(folder, "SouthWall", Vector3.new(76, 18, 2), Vector3.new(0, 9, 37), Color3.fromRGB(58, 48, 42), Enum.Material.Slate)
	makePart(folder, "WestWall", Vector3.new(2, 18, 76), Vector3.new(-37, 9, 0), Color3.fromRGB(58, 48, 42), Enum.Material.Slate)
	makePart(folder, "EastWall", Vector3.new(2, 18, 76), Vector3.new(37, 9, 0), Color3.fromRGB(58, 48, 42), Enum.Material.Slate)
	makePart(folder, "StagePlatform", Vector3.new(56, 2, 18), Vector3.new(0, 1, -24), Color3.fromRGB(108, 76, 52), Enum.Material.Wood)

	-- 3 Kho hàng đấu giá (Vault_1..3)
	for vIdx, vPos in ipairs(GameConfig.VAULT_POSITIONS) do
		local vaultPart = makePart(
			folder,
			"Vault_" .. tostring(vIdx),
			Vector3.new(10, 9, 8),
			vPos + Vector3.new(0, 2, 0),
			Color3.fromRGB(71, 85, 105),
			Enum.Material.Metal
		)
		local doorStrip = makePart(
			folder,
			"VaultBeacon_" .. tostring(vIdx),
			Vector3.new(6, 0.7, 0.5),
			vPos + Vector3.new(0, 5.2, 4.1),
			Color3.fromRGB(250, 204, 21),
			Enum.Material.Neon,
			false
		)
		doorStrip:SetAttribute("VaultIndex", vIdx)
		vaultPart:SetAttribute("VaultIndex", vIdx)
	end

	-- Bệ Phong Ấn trung tâm
	local altarPos = GameConfig.SEALING_ALTAR_POS
	makePart(folder, "SealingAltarBase", Vector3.new(10, 1.5, 10), Vector3.new(altarPos.X, 0.75, altarPos.Z), Color3.fromRGB(30, 41, 59), Enum.Material.Slate)
	makePart(folder, "SealingAltarRing", Vector3.new(7.5, 0.35, 7.5), Vector3.new(altarPos.X, 1.65, altarPos.Z), Color3.fromRGB(56, 189, 248), Enum.Material.Neon, false)

	ensureGalleries(folder)

	-- Điểm xuất hiện sảnh
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "AuctionSpawn"
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.Position = Vector3.new(0, 0.5, 29)
	spawn.Anchored = true
	spawn.Color = Color3.fromRGB(245, 158, 11)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Neutral = true
	spawn.Parent = folder
	ensureHallDecor(folder)

	MapBuilder.setPhaseLighting(false)
	return folder
end

return MapBuilder
