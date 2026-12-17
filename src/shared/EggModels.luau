--!nocheck
-- Ovos voxel por zona (Creatures.Eggs). Build(zoneIndex, opts) -> Model, ~3 studs de altura em scale 1.
-- PrimaryPart "Root" no centro do ovo (base em -1.5*scale; ver GroundOffset). opts: { scale, level }.
local Creatures = require(script.Parent.Creatures)
local CustomMeshes = require(script.Parent.CustomMeshes)

local EggModels = {}

local WHITE = Color3.fromRGB(255, 255, 255)
local NEON = Enum.Material.Neon

local M, S = nil, 1
local function P(name, x, y, z, cf, color, mat)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(x * S, y * S, z * S)
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = M
	return p
end
local function C(x, y, z, rx, ry, rz)
	return CFrame.new(x * S, y * S, z * S) * CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
end

-- largura do ovo na altura y (-1.5..1.5): mais largo embaixo
local function widthAt(y)
	local t = (y + 1.5) / 3 -- 0..1
	local k = t < 0.42 and (1 - ((0.42 - t) / 0.42) ^ 2) or (1 - ((t - 0.42) / 0.58) ^ 2)
	return 2.2 * math.sqrt(math.max(k, 0.04))
end

-- ponto na superfície (ângulo em graus, altura y), com rotação voltada para fora
local function surf(angle, y, out)
	local r = widthAt(y) / 2 + (out or 0)
	local a = math.rad(angle)
	return C(math.sin(a) * r, y, -math.cos(a) * r, 0, -angle, 0)
end

local DECOR = {
	leaf = function(col)
		for i, v in ipairs({ { 20, 0.2 }, { 140, -0.5 }, { 250, 0.4 }, { 320, -0.7 }, { 80, 0.8 } }) do
			P("Spot", 0.55, 0.45, 0.1, surf(v[1], v[2], 0.02) * C(0, 0, 0, 0, 0, 45), col.spot)
		end
		P("Stem", 0.15, 0.45, 0.15, C(0, 1.65, 0), Color3.fromRGB(110, 80, 50))
		P("Leaf", 0.55, 0.12, 0.3, C(0.25, 1.8, 0, 0, 0, 25), col.glow)
		P("Leaf2", 0.45, 0.12, 0.28, C(-0.22, 1.72, 0.05, 0, 0, -30), col.spot)
	end,
	ice = function(col)
		P("Snow", 1.2, 0.25, 1.2, C(0, 1.3, 0), WHITE)
		P("Snow2", 0.7, 0.2, 0.7, C(0, 1.48, 0), WHITE)
		for i, v in ipairs({ { 0, -0.3 }, { 120, 0.3 }, { 240, -0.6 }, { 300, 0.5 } }) do
			P("Crystal", 0.25, 0.55, 0.25, surf(v[1], v[2], 0.05) * C(0, 0, -0.05, -30, 0, 0), col.spot, Enum.Material.Glass).Transparency = 0.2
		end
		P("Shard", 0.25, 0.7, 0.25, C(0.2, 1.75, 0, 0, 0, -15), col.glow, NEON)
	end,
	lava = function(col)
		for i, v in ipairs({ { 0, 0, 30 }, { 72, -0.4, -40 }, { 144, 0.5, 10 }, { 216, -0.2, 60 }, { 288, 0.3, -20 } }) do
			P("Crack", 0.12, 0.9, 0.08, surf(v[1], v[2], 0.01) * C(0, 0, 0, 0, 0, v[3]), col.spot, NEON)
		end
		for i, v in ipairs({ { 50, -0.9 }, { 200, 0.7 }, { 300, -1.0 } }) do
			P("Rock", 0.45, 0.35, 0.3, surf(v[1], v[2], 0.05), col.base:Lerp(Color3.new(0, 0, 0), 0.3))
		end
		P("Glow", 0.5, 0.3, 0.5, C(0, 1.42, 0, 0, 45, 0), col.spot, NEON)
	end,
	cosmic = function(col)
		for i, v in ipairs({ { 10, 0.4 }, { 95, -0.3 }, { 170, 0.7 }, { 230, -0.8 }, { 300, 0.1 }, { 60, -1.0 } }) do
			P("Star", 0.22, 0.22, 0.08, surf(v[1], v[2], 0.02) * C(0, 0, 0, 0, 0, 45), col.spot, NEON)
		end
		for i = 0, 9 do
			local a = math.rad(i * 36)
			P("Ring", 0.55, 0.1, 0.2, C(math.cos(a) * 1.55, -0.15 + math.sin(a) * 0.25, math.sin(a) * 1.55, 0, -i * 36 + 90, 0), col.glow, NEON)
		end
	end,
}

function EggModels.Build(zoneIndex, opts)
	opts = type(opts) == "table" and opts or {}
	local egg = Creatures.Eggs[zoneIndex] or Creatures.Eggs[1]
	local col = egg.colors
	-- modelo importado (ReplicatedStorage.EggMeshes) no lugar do feito por código
	local custom, customRoot = CustomMeshes.Get("EggMeshes", { egg.key }, 3 * (opts.scale or 1), true)
	local model = custom or Instance.new("Model")
	model.Name = egg.name
	M, S = model, opts.scale or 1
	local root = customRoot or P("Root", 1.7, 2.6, 1.7, C(0, 0, 0), col.base)
	for _ = 1, custom and 0 or 1 do
	-- fatias (silhueta oval em blocos, cantos chanfrados)
	local n = 7
	for i = 1, n do
		local y = -1.5 + (i - 0.5) * 3 / n
		local w = widthAt(y)
		local h = 3 / n + 0.02
		P("Slice", w, h, w * 0.8, C(0, y, 0), col.base)
		P("SliceX", w * 0.8, h, w, C(0, y, 0), col.base)
	end
	P("Band", widthAt(-0.15) + 0.04, 0.18, widthAt(-0.15) * 0.8 + 0.04, C(0, -0.15, 0), col.spot)
	local decor = DECOR[egg.style]
	if decor then
		decor(col)
	end
	end
	M = nil
	for _, p in ipairs(model:GetChildren()) do
		if p ~= root and p:IsA("BasePart") and not p:FindFirstChildOfClass("WeldConstraint") then
			p.Anchored = false
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = root, p, p
		end
	end
	model.PrimaryPart = root
	model:SetAttribute("Zone", zoneIndex)
	local light = Instance.new("PointLight")
	light.Name = "EggLight"
	light.Color = col.glow
	light.Shadows = false
	light.Parent = root
	local e = Instance.new("ParticleEmitter")
	e.Name = "EggSparkle"
	e.Color = ColorSequence.new(col.glow, WHITE)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.3, 0.3), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.5) })
	e.Lifetime = NumberRange.new(0.6, 1.4)
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = root
	EggModels.SetLevel(model, opts.level or 1)
	return model
end

-- Atualiza o brilho conforme o nível (1..25)
function EggModels.SetLevel(model, level)
	local root = model and model.PrimaryPart
	if not root then
		return
	end
	level = math.clamp(level or 1, 1, 25)
	model:SetAttribute("Level", level)
	local t = (level - 1) / 24
	local light = root:FindFirstChild("EggLight")
	if light then
		light.Brightness = 0.3 + t * 2.7
		light.Range = 6 + t * 10
	end
	local e = root:FindFirstChild("EggSparkle")
	if e then
		e.Rate = level >= 5 and (2 + t * 14) or 0
	end
end

function EggModels.GroundOffset(scale)
	return 1.5 * (scale or 1)
end

return EggModels
