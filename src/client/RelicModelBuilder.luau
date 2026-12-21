--!strict
-- src/client/RelicModelBuilder.luau
-- Dựng mô hình 3D gọn nhẹ (2-5 Part) cho 24 cổ vật và đồng bộ xoay/trôi nổi theo RelicOrb

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local RelicModelBuilder = {}

type Piece = { part: BasePart, offset: CFrame }
type Built = { model: Model, signature: string, pieces: { Piece } }

local builtByOrb: { [BasePart]: Built } = {}

local catalogColors: { [string]: Color3 } = {}
for _, item in ipairs(GameConfig.RELIC_CATALOG) do
	catalogColors[item.nameKey] = Color3.fromRGB(item.color[1], item.color[2], item.color[3])
end

type ShapeDef = { size: Vector3, pos: Vector3, rot: Vector3?, ball: boolean?, accent: boolean? }

local function getShapeParts(key: string): { ShapeDef }
	if key == "relic_vase" then
		return {
			{ size = Vector3.new(0.85, 1.15, 0.85), pos = Vector3.new(0, -0.1, 0), ball = true },
			{ size = Vector3.new(0.42, 0.45, 0.42), pos = Vector3.new(0, 0.55, 0) },
			{ size = Vector3.new(0.62, 0.14, 0.62), pos = Vector3.new(0, 0.78, 0), accent = true },
			{ size = Vector3.new(0.6, 0.16, 0.6), pos = Vector3.new(0, -0.68, 0), accent = true },
		}
	elseif key == "relic_clock" then
		return {
			{ size = Vector3.new(1.05, 1.25, 0.5), pos = Vector3.new(0, 0, 0) },
			{ size = Vector3.new(0.82, 0.82, 0.56), pos = Vector3.new(0, 0.08, 0), accent = true },
			{ size = Vector3.new(1.22, 0.18, 0.66), pos = Vector3.new(0, 0.68, 0), accent = true },
			{ size = Vector3.new(1.22, 0.18, 0.66), pos = Vector3.new(0, -0.68, 0), accent = true },
		}
	elseif key == "relic_musicbox" then
		return {
			{ size = Vector3.new(1.25, 0.65, 0.9), pos = Vector3.new(0, -0.15, 0) },
			{ size = Vector3.new(1.25, 0.18, 0.9), pos = Vector3.new(0, 0.28, -0.18), rot = Vector3.new(-28, 0, 0), accent = true },
			{ size = Vector3.new(0.28, 0.28, 0.28), pos = Vector3.new(0, 0.24, 0.05), ball = true, accent = true },
		}
	elseif key == "relic_crown" then
		return {
			{ size = Vector3.new(1.18, 0.32, 1.18), pos = Vector3.new(0, -0.18, 0) },
			{ size = Vector3.new(0.24, 0.58, 0.24), pos = Vector3.new(-0.44, 0.22, 0.44), accent = true },
			{ size = Vector3.new(0.24, 0.72, 0.24), pos = Vector3.new(0, 0.3, 0.46), accent = true },
			{ size = Vector3.new(0.24, 0.58, 0.24), pos = Vector3.new(0.44, 0.22, 0.44), accent = true },
			{ size = Vector3.new(0.24, 0.58, 0.24), pos = Vector3.new(0, 0.22, -0.46), accent = true },
		}
	elseif key == "relic_goblet" then
		return {
			{ size = Vector3.new(0.95, 0.68, 0.95), pos = Vector3.new(0, 0.32, 0), ball = true },
			{ size = Vector3.new(0.24, 0.58, 0.24), pos = Vector3.new(0, -0.22, 0), accent = true },
			{ size = Vector3.new(0.75, 0.16, 0.75), pos = Vector3.new(0, -0.58, 0), accent = true },
		}
	elseif key == "relic_mirror" then
		return {
			{ size = Vector3.new(1.05, 1.42, 0.18), pos = Vector3.new(0, 0.05, 0), accent = true },
			{ size = Vector3.new(0.78, 1.12, 0.22), pos = Vector3.new(0, 0.05, 0.04) },
			{ size = Vector3.new(0.22, 0.45, 0.2), pos = Vector3.new(0, -0.78, 0), accent = true },
		}
	elseif key == "relic_doll" then
		return {
			{ size = Vector3.new(0.66, 0.66, 0.66), pos = Vector3.new(0, 0.48, 0), ball = true },
			{ size = Vector3.new(0.68, 0.88, 0.46), pos = Vector3.new(0, -0.2, 0) },
			{ size = Vector3.new(0.98, 0.22, 0.26), pos = Vector3.new(0, 0.08, 0), accent = true },
		}
	elseif key == "relic_mask" then
		return {
			{ size = Vector3.new(0.95, 1.15, 0.32), pos = Vector3.new(0, 0, 0) },
			{ size = Vector3.new(0.28, 0.45, 0.28), pos = Vector3.new(-0.32, 0.64, 0), accent = true },
			{ size = Vector3.new(0.28, 0.45, 0.28), pos = Vector3.new(0.32, 0.64, 0), accent = true },
			{ size = Vector3.new(0.22, 0.14, 0.38), pos = Vector3.new(-0.22, 0.1, 0.06), accent = true },
			{ size = Vector3.new(0.22, 0.14, 0.38), pos = Vector3.new(0.22, 0.1, 0.06), accent = true },
		}
	elseif key == "relic_katana" then
		return {
			{ size = Vector3.new(0.18, 1.85, 0.12), pos = Vector3.new(0, 0.15, 0), rot = Vector3.new(0, 0, -24) },
			{ size = Vector3.new(0.55, 0.14, 0.28), pos = Vector3.new(0.22, -0.32, 0), rot = Vector3.new(0, 0, -24), accent = true },
			{ size = Vector3.new(0.32, 0.32, 0.32), pos = Vector3.new(-0.35, 0.95, 0), ball = true, accent = true },
		}
	elseif key == "relic_ankh" then
		return {
			{ size = Vector3.new(0.28, 1.1, 0.24), pos = Vector3.new(0, -0.25, 0) },
			{ size = Vector3.new(0.95, 0.26, 0.24), pos = Vector3.new(0, 0.06, 0), accent = true },
			{ size = Vector3.new(0.62, 0.62, 0.24), pos = Vector3.new(0, 0.52, 0), ball = true, accent = true },
		}
	elseif key == "relic_fan" then
		return {
			{ size = Vector3.new(1.45, 0.85, 0.12), pos = Vector3.new(0, 0.22, 0) },
			{ size = Vector3.new(0.22, 0.52, 0.18), pos = Vector3.new(0, -0.38, 0), accent = true },
		}
	elseif key == "relic_lantern" then
		return {
			{ size = Vector3.new(0.75, 0.92, 0.75), pos = Vector3.new(0, -0.05, 0) },
			{ size = Vector3.new(0.92, 0.18, 0.92), pos = Vector3.new(0, 0.48, 0), accent = true },
			{ size = Vector3.new(0.88, 0.18, 0.88), pos = Vector3.new(0, -0.58, 0), accent = true },
			{ size = Vector3.new(0.45, 0.5, 0.45), pos = Vector3.new(0, -0.05, 0), ball = true, accent = true },
		}
	elseif key == "relic_canopic" then
		return {
			{ size = Vector3.new(0.84, 1, 0.84), pos = Vector3.new(0, -0.23, 0), ball = true },
			{ size = Vector3.new(0.88, 0.14, 0.88), pos = Vector3.new(0, 0.23, 0), accent = true },
			{ size = Vector3.new(0.61, 0.59, 0.61), pos = Vector3.new(0, 0.56, 0), ball = true },
			{ size = Vector3.new(0.31, 0.23, 0.35), pos = Vector3.new(0, 0.5, -0.27), accent = true },
			{ size = Vector3.new(0.58, 0.1, 0.58), pos = Vector3.new(0, -0.72, 0), accent = true },
		}
	elseif key == "relic_hourglass" then
		return {
			{ size = Vector3.new(0.88, 0.12, 0.88), pos = Vector3.new(0, 0.69, 0), accent = true },
			{ size = Vector3.new(0.88, 0.12, 0.88), pos = Vector3.new(0, -0.69, 0), accent = true },
			{ size = Vector3.new(0.59, 0.59, 0.55), pos = Vector3.new(0, 0.32, 0), rot = Vector3.new(0, 0, 45) },
			{ size = Vector3.new(0.59, 0.59, 0.55), pos = Vector3.new(0, -0.32, 0), rot = Vector3.new(0, 0, 45) },
			{ size = Vector3.new(0.23, 0.24, 0.23), pos = Vector3.new(0, 0, 0), ball = true, accent = true },
		}
	elseif key == "relic_grimoire" then
		return {
			{ size = Vector3.new(1.03, 1.38, 0.3), pos = Vector3.new(0, 0, 0) },
			{ size = Vector3.new(0.21, 1.44, 0.38), pos = Vector3.new(-0.46, 0, 0), accent = true },
			{ size = Vector3.new(0.78, 0.12, 0.36), pos = Vector3.new(0.14, 0, 0), accent = true },
			{ size = Vector3.new(0.35, 0.35, 0.16), pos = Vector3.new(0.12, 0, -0.16), rot = Vector3.new(0, 0, 45), accent = true },
			{ size = Vector3.new(0.14, 0.41, 0.07), pos = Vector3.new(0.29, -0.64, -0.12) },
		}
	elseif key == "relic_chalice" then
		return {
			{ size = Vector3.new(0.83, 0.56, 0.83), pos = Vector3.new(0, 0.37, 0) },
			{ size = Vector3.new(0.98, 0.1, 0.98), pos = Vector3.new(0, 0.68, 0), accent = true },
			{ size = Vector3.new(0.23, 0.71, 0.23), pos = Vector3.new(0, -0.2, 0), accent = true },
			{ size = Vector3.new(0.44, 0.44, 0.44), pos = Vector3.new(0, -0.2, 0), ball = true },
			{ size = Vector3.new(0.79, 0.14, 0.79), pos = Vector3.new(0, -0.61, 0), accent = true },
		}
	elseif key == "relic_portrait" then
		return {
			{ size = Vector3.new(1.18, 1.53, 0.2), pos = Vector3.new(0, 0, 0), accent = true },
			{ size = Vector3.new(1, 1.34, 0.24), pos = Vector3.new(0, 0, 0) },
			{ size = Vector3.new(0.49, 0.49, 0.12), pos = Vector3.new(0, 0.22, -0.11), ball = true, accent = true },
			{ size = Vector3.new(0.78, 0.46, 0.12), pos = Vector3.new(0, -0.36, -0.11), ball = true, accent = true },
		}
	elseif key == "relic_ushabti" then
		return {
			{ size = Vector3.new(0.56, 1, 0.48), pos = Vector3.new(0, -0.19, 0) },
			{ size = Vector3.new(0.65, 0.65, 0.65), pos = Vector3.new(0, 0.51, 0), ball = true },
			{ size = Vector3.new(0.62, 0.12, 0.54), pos = Vector3.new(0, 0.28, 0), accent = true },
			{ size = Vector3.new(0.13, 0.69, 0.12), pos = Vector3.new(0, -0.09, -0.24), rot = Vector3.new(0, 0, 46), accent = true },
			{ size = Vector3.new(0.13, 0.69, 0.12), pos = Vector3.new(0, -0.09, -0.25), rot = Vector3.new(0, 0, -46), accent = true },
		}
	elseif key == "relic_kitsune" then
		return {
			{ size = Vector3.new(0.85, 0.85, 0.35), pos = Vector3.new(0, -0.05, 0), rot = Vector3.new(0, 0, 45) },
			{ size = Vector3.new(0.3, 0.62, 0.28), pos = Vector3.new(-0.45, 0.46, 0), rot = Vector3.new(0, 0, 19) },
			{ size = Vector3.new(0.3, 0.62, 0.28), pos = Vector3.new(0.45, 0.46, 0), rot = Vector3.new(0, 0, -19) },
			{ size = Vector3.new(0.34, 0.09, 0.12), pos = Vector3.new(-0.26, 0.01, -0.18), rot = Vector3.new(0, 0, -21), accent = true },
			{ size = Vector3.new(0.34, 0.09, 0.12), pos = Vector3.new(0.26, 0.01, -0.18), rot = Vector3.new(0, 0, 21), accent = true },
		}
	elseif key == "relic_scepter" then
		return {
			{ size = Vector3.new(0.15, 1.3, 0.15), pos = Vector3.new(0, -0.22, 0), accent = true },
			{ size = Vector3.new(0.52, 0.52, 0.52), pos = Vector3.new(0, 0.61, 0), ball = true },
			{ size = Vector3.new(0.12, 0.6, 0.13), pos = Vector3.new(-0.24, 0.41, 0), rot = Vector3.new(0, 0, 34), accent = true },
			{ size = Vector3.new(0.12, 0.6, 0.13), pos = Vector3.new(0.24, 0.41, 0), rot = Vector3.new(0, 0, -34), accent = true },
			{ size = Vector3.new(0.27, 0.27, 0.27), pos = Vector3.new(0, -0.76, 0), ball = true },
		}
	elseif key == "relic_locket" then
		return {
			{ size = Vector3.new(0.15, 0.88, 0.12), pos = Vector3.new(-0.25, 0.51, 0), rot = Vector3.new(0, 0, 33), accent = true },
			{ size = Vector3.new(0.15, 0.88, 0.12), pos = Vector3.new(0.25, 0.51, 0), rot = Vector3.new(0, 0, -33), accent = true },
			{ size = Vector3.new(0.69, 0.69, 0.18), pos = Vector3.new(0, -0.29, 0), rot = Vector3.new(0, 0, 45), accent = true },
			{ size = Vector3.new(0.5, 0.5, 0.29), pos = Vector3.new(0, -0.29, 0), ball = true },
		}
	elseif key == "relic_brooch" then
		return {
			{ size = Vector3.new(1.47, 0.16, 0.13), pos = Vector3.new(0, 0, 0), rot = Vector3.new(0, 0, 18), accent = true },
			{ size = Vector3.new(0.72, 0.72, 0.21), pos = Vector3.new(0, 0, 0), rot = Vector3.new(0, 0, 45), accent = true },
			{ size = Vector3.new(0.56, 0.56, 0.41), pos = Vector3.new(0, 0, 0), ball = true },
			{ size = Vector3.new(0.23, 0.23, 0.19), pos = Vector3.new(0, -0.58, 0), rot = Vector3.new(0, 0, 45) },
		}
	elseif key == "relic_scarab" then
		return {
			{ size = Vector3.new(0.67, 0.94, 0.48), pos = Vector3.new(0, 0, 0), ball = true },
			{ size = Vector3.new(0.44, 0.44, 0.44), pos = Vector3.new(0, 0.48, 0), ball = true, accent = true },
			{ size = Vector3.new(0.83, 0.33, 0.18), pos = Vector3.new(-0.47, 0.1, 0), rot = Vector3.new(0, 0, -26), accent = true },
			{ size = Vector3.new(0.83, 0.33, 0.18), pos = Vector3.new(0.47, 0.1, 0), rot = Vector3.new(0, 0, 26), accent = true },
			{ size = Vector3.new(0.06, 0.75, 0.07), pos = Vector3.new(0, -0.08, -0.22), accent = true },
		}
	elseif key == "relic_netsuke" then
		return {
			{ size = Vector3.new(0.86, 0.86, 0.86), pos = Vector3.new(0, -0.26, 0), ball = true },
			{ size = Vector3.new(0.69, 0.69, 0.69), pos = Vector3.new(0, 0.27, -0.11), ball = true },
			{ size = Vector3.new(0.18, 0.58, 0.2), pos = Vector3.new(-0.17, 0.64, -0.07), rot = Vector3.new(0, 0, 13), accent = true },
			{ size = Vector3.new(0.18, 0.58, 0.2), pos = Vector3.new(0.17, 0.64, -0.07), rot = Vector3.new(0, 0, -13), accent = true },
			{ size = Vector3.new(0.24, 0.24, 0.24), pos = Vector3.new(0.39, -0.43, 0.17), ball = true, accent = true },
		}
	end
	return {
		{ size = Vector3.new(0.86, 0.86, 0.86), pos = Vector3.new(0, 0, 0), ball = true },
		{ size = Vector3.new(1.18, 0.18, 1.18), pos = Vector3.new(0, 0, 0), rot = Vector3.new(25, 0, 25), accent = true },
		{ size = Vector3.new(0.32, 0.32, 0.32), pos = Vector3.new(0, 0.65, 0), ball = true, accent = true },
	}
end

local function clearOrb(orb: BasePart)
	local existing = builtByOrb[orb]
	if existing then
		existing.model:Destroy()
		builtByOrb[orb] = nil
	end
end

function RelicModelBuilder.syncOrb(orb: BasePart, relicKey: string?, state: string?, mutation: string?)
	if not relicKey or not state then
		clearOrb(orb)
		return
	end
	local mut = mutation or "NONE"
	local sig = table.concat({ relicKey, state, mut }, "|")
	orb.Transparency = if state == "CURSED" or state == "PURIFIED" then 0.72 else 0.9
	local existing = builtByOrb[orb]
	if existing and existing.signature == sig and existing.model.Parent == orb then
		return
	end
	clearOrb(orb)

	local baseColor = catalogColors[relicKey] or orb.Color
	local accentColor = Color3.fromRGB(245, 200, 92)
	local mainMat = Enum.Material.SmoothPlastic
	local accentMat = Enum.Material.Metal

	if state == "CURSED" then
		baseColor = Color3.fromRGB(115, 45, 195)
		accentColor = Color3.fromRGB(220, 125, 255)
		accentMat = Enum.Material.Neon
	elseif state == "PURIFIED" then
		accentColor = Color3.fromRGB(85, 245, 210)
		accentMat = Enum.Material.Neon
	end
	if mut == "GILDED" then
		accentColor = Color3.fromRGB(255, 215, 70)
		mainMat = Enum.Material.Metal
	elseif mut == "SPECTRAL" then
		mainMat = Enum.Material.ForceField
		accentColor = Color3.fromRGB(125, 235, 255)
		accentMat = Enum.Material.Neon
	elseif mut == "BLOODFORGED" then
		accentColor = Color3.fromRGB(255, 56, 92)
		accentMat = Enum.Material.Neon
	end

	local model = Instance.new("Model")
	model.Name = "RelicSculpture"
	model.Parent = orb
	local pieces: { Piece } = {}
	for i, def in ipairs(getShapeParts(relicKey)) do
		local p = Instance.new("Part")
		p.Name = "P" .. tostring(i)
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Size = def.size
		p.Color = if def.accent then accentColor else baseColor
		p.Material = if def.accent then accentMat else mainMat
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if def.ball then
			p.Shape = Enum.PartType.Ball
		end
		local r = def.rot
		local offset = CFrame.new(def.pos) * (if r then CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z)) else CFrame.identity)
		p.CFrame = orb.CFrame * offset
		p.Parent = model
		table.insert(pieces, { part = p, offset = offset })
	end
	builtByOrb[orb] = { model = model, signature = sig, pieces = pieces }
end

function RelicModelBuilder.syncTransform(orb: BasePart)
	local existing = builtByOrb[orb]
	if not existing then
		return
	end
	local cf = orb.CFrame
	for _, piece in ipairs(existing.pieces) do
		if piece.part.Parent then
			piece.part.CFrame = cf * piece.offset
		end
	end
end

return RelicModelBuilder
