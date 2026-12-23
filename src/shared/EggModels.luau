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

-- ovo liso = duas elipsoides (embaixo mais larga, em cima mais fina)
local LOW_Y, LOW_R, LOW_H = -0.3, 1.1, 1.2
local TOP_Y, TOP_R, TOP_H = 0.35, 0.95, 1.1
local function radiusAt(y)
	local function ell(cy, r, h)
		local t = (y - cy) / h
		return (math.abs(t) < 1) and r * math.sqrt(1 - t * t) or 0
	end
	return math.max(ell(LOW_Y, LOW_R, LOW_H), ell(TOP_Y, TOP_R, TOP_H), 0.05)
end

-- ponto na superfície (ângulo em graus, altura y); -Z local aponta para fora
-- (inclinado conforme a curva do ovo)
local function surf(angle, y, out)
	local r = radiusAt(y) + (out or 0)
	local slope = (radiusAt(y + 0.05) - radiusAt(y - 0.05)) / 0.1
	local a = math.rad(angle)
	return CFrame.new(math.sin(a) * r * S, y * S, -math.cos(a) * r * S) * CFrame.Angles(0, -a, 0) * CFrame.Angles(math.atan(-slope), 0, 0)
end

local DISC = CFrame.Angles(0, math.rad(90), 0) -- cilindro com o eixo apontando para fora

local function ellipsoid(name, cy, r, h, color, mat)
	local p = P(name, r * 2, h * 2, r * 2, C(0, cy, 0), color, mat)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- mancha redonda lisa colada no ovo
local function spot(angle, y, d, color, mat)
	local p = P("Spot", 0.1, d, d, surf(angle, y, -0.02) * DISC, color, mat)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- cristal pontudo (cunha dupla) inclinado para fora
local function crystal(x, y, z, h, w, tiltX, tiltZ, color, mat)
	local cf = C(x, y, z, tiltX, 0, tiltZ)
	local a = P("Crystal", w, h * 0.7, w, cf * CFrame.new(0, h * 0.35 * S, 0), color, mat)
	local tip = Instance.new("WedgePart")
	tip.Name = "CrystalTip"
	tip.Size = Vector3.new(w * S, h * 0.3 * S, w * S)
	tip.CFrame = cf * CFrame.new(0, h * 0.85 * S, 0)
	tip.Color, tip.Material = color, mat or Enum.Material.SmoothPlastic
	tip.Anchored, tip.CanCollide, tip.CanQuery, tip.CanTouch, tip.CastShadow, tip.Massless = true, false, false, false, false, true
	tip.Parent = M
	return a
end

-- estrela neon de 8 pontas (dois quadrados girados)
local function star(angle, y, size, color)
	local cf = surf(angle, y, 0)
	P("Star", size, size, 0.08, cf, color, NEON)
	P("Star", size, size, 0.08, cf * CFrame.Angles(0, 0, math.rad(45)), color, NEON)
end

local DECOR = {
	leaf = function(col)
		for _, v in ipairs({ { 0, 0.1, 0.75 }, { 70, -0.7, 0.6 }, { 130, 0.6, 0.55 }, { 200, -0.2, 0.8 }, { 270, 0.5, 0.6 }, { 320, -0.8, 0.55 }, { 30, 1.05, 0.45 }, { 160, -1.05, 0.5 }, { 240, 1.1, 0.4 }, { 100, 0.05, 0.45 } }) do
			spot(v[1], v[2], v[3], col.spot)
		end
		-- tufo de folhas em volta da base
		for i = 0, 9 do
			local a = math.rad(i * 36 + 10)
			P("Grass", 0.35, 0.9 + (i % 3) * 0.2, 0.12, C(math.sin(a) * 0.95, -1.2, -math.cos(a) * 0.95, 0, -i * 36 - 10, 0) * CFrame.Angles(math.rad(-35), 0, 0), (i % 2 == 0) and col.glow or col.spot)
		end
	end,
	ice = function(col)
		-- cristais em volta da base e alguns subindo pela lateral
		for i, v in ipairs({ { 0, 1.0 }, { 55, 0.7 }, { 110, 1.1 }, { 170, 0.8 }, { 230, 1.2 }, { 290, 0.75 } }) do
			local a = math.rad(v[1])
			crystal(math.sin(a) * 1.0, -1.45, -math.cos(a) * 1.0, v[2], 0.35, -math.cos(a) * 30, -math.sin(a) * 30, (i % 2 == 0) and col.glow or col.spot, Enum.Material.Glass).Transparency = 0.1
		end
		for _, v in ipairs({ { 80, -0.4 }, { 200, 0.1 }, { 320, -0.6 } }) do
			local cf = surf(v[1], v[2], -0.05)
			P("Shard", 0.3, 0.75, 0.3, cf * CFrame.new(0, 0, -0.15 * S) * CFrame.Angles(math.rad(-50), 0, 0), col.glow, NEON).Transparency = 0.15
		end
		P("Frost", 0.9, 0.05, 0.9, C(0, 1.43, 0), Color3.fromRGB(255, 255, 255))
	end,
	lava = function(col)
		-- rachaduras em "favo" brilhante: anéis com falhas + ligações verticais
		local rows = { -0.95, -0.25, 0.45, 1.05 }
		for ri, y in ipairs(rows) do
			local n = (ri == #rows) and 4 or 6
			local off = (ri % 2 == 0) and 30 or 0
			local r = radiusAt(y)
			local seg = 2 * math.pi * r / n * 0.75
			for k = 0, n - 1 do
				P("Crack", seg, 0.09, 0.08, surf(k * 360 / n + off, y, 0), col.spot, NEON)
			end
			if ri < #rows then
				local y2 = (y + rows[ri + 1]) / 2
				for k = 0, n - 1 do
					P("Crack", 0.09, (rows[ri + 1] - y) * 0.95, 0.08, surf(k * 360 / n + off + 360 / n / 2, y2, 0), col.spot, NEON)
				end
			end
		end
		-- pedras escuras na base
		for i = 0, 6 do
			local a = math.rad(i * 51)
			P("Rock", 0.5, 0.35, 0.45, C(math.sin(a) * 1.05, -1.38, -math.cos(a) * 1.05, 0, i * 40, 0), col.base:Lerp(Color3.new(0, 0, 0), 0.35))
		end
	end,
	cosmic = function(col)
		for _, v in ipairs({ { 10, 0.5, 0.5 }, { 95, -0.3, 0.45 }, { 170, 0.8, 0.35 }, { 230, -0.7, 0.5 }, { 300, 0.15, 0.42 }, { 55, -1.0, 0.35 }, { 135, 0.05, 0.3 } }) do
			star(v[1], v[2], v[3], col.spot)
		end
		-- cristais roxos na base e gemas flutuando
		for i = 0, 5 do
			local a = math.rad(i * 60 + 20)
			crystal(math.sin(a) * 1.0, -1.45, -math.cos(a) * 1.0, 0.6 + (i % 2) * 0.35, 0.3, -math.cos(a) * 35, -math.sin(a) * 35, col.glow, NEON)
		end
		for _, a in ipairs({ 60, 250 }) do
			local r = math.rad(a)
			P("Gem", 0.25, 0.45, 0.25, C(math.sin(r) * 1.7, 0.6, -math.cos(r) * 1.7, 0, 45, 0), col.spot, NEON)
		end
	end,
}

-- Ovos voxel por criatura (ReplicatedStorage.EggMeshes, peças "egg_<pet>__Body/Glow")
-- Criaturas Lendárias (raridade 5) usam o ovo de escamas "egg_lendario__*" (assets/models/ovo_lendario.glb), se importado.
local eggPartsCache
local function eggParts(petKey)
	if not eggPartsCache then
		local folder = game:GetService("ReplicatedStorage"):FindFirstChild("EggMeshes")
		if not folder then
			return nil
		end
		eggPartsCache = {}
		for _, d in ipairs(folder:GetDescendants()) do
			if d:IsA("BasePart") then
				local k = string.match(d.Name, "^egg_(.-)__")
				if k then
					eggPartsCache[k] = eggPartsCache[k] or {}
					table.insert(eggPartsCache[k], d)
				end
			end
		end
	end
	return eggPartsCache[petKey]
end

local function creatureEgg(petKey, height)
	local c = Creatures.ByKey[petKey] or {}
	local src = (c.rarity == 5 and eggParts("lendario")) or eggParts(petKey)
	if not src then
		return nil
	end
	local model = Instance.new("Model")
	for _, d in ipairs(src) do
		local p = d:Clone()
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		if string.match(d.Name, "__Glow") then
			p.Material = Enum.Material.Neon
			p.Color = c.a or WHITE
			pcall(function()
				(p :: any).TextureID = ""
			end)
			-- a SurfaceAppearance do importador cobriria a cor e o neon
			for _, sa in ipairs(p:GetChildren()) do
				if sa:IsA("SurfaceAppearance") then
					sa:Destroy()
				end
			end
		end
		p.Parent = model
	end
	local cf, size = model:GetBoundingBox()
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide, root.CanQuery, root.CanTouch = false, false, false
	root.CFrame = CFrame.new(cf.Position)
	root.Parent = model
	model.PrimaryPart = root
	pcall(function()
		model:ScaleTo(height / math.max(0.1, size.Y))
	end)
	for _, p in ipairs(model:GetChildren()) do
		if p ~= root and p:IsA("BasePart") then
			p.Anchored = false
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = root, p, p
		end
	end
	return model, root
end

-- criatura cujo ovo aparece para a zona/nível (o visual "evolui" com o nível: 1 -> Comum ... 25 -> a mais rara)
function EggModels.PetForLevel(zoneIndex, level)
	local list = Creatures.Zones[zoneIndex] or Creatures.Zones[1]
	local r = math.clamp(math.ceil((tonumber(level) or 1) / 25 * #list), 1, #list)
	for _, c in ipairs(list) do
		if c.rarity == r then
			return c.key
		end
	end
	return list[r] and list[r].key
end

function EggModels.Build(zoneIndex, opts)
	opts = type(opts) == "table" and opts or {}
	local egg = Creatures.Eggs[zoneIndex] or Creatures.Eggs[1]
	local col = egg.colors
	-- ovo da criatura (opts.pet) ou o do nível atual; senão o modelo do ovo da zona
	local petKey = opts.pet or EggModels.PetForLevel(zoneIndex, opts.level or 1)
	local custom, customRoot = creatureEgg(petKey, 3 * (opts.scale or 1))
	if not custom then
		custom, customRoot = CustomMeshes.Get("EggMeshes", { egg.key }, 3 * (opts.scale or 1), true)
	end
	local model = custom or Instance.new("Model")
	model.Name = egg.name
	M, S = model, opts.scale or 1
	local root = customRoot or P("Root", 1.7, 2.6, 1.7, C(0, 0, 0), col.base)
	for _ = 1, custom and 0 or 1 do
	-- corpo liso (Root invisível fica no centro)
	root.Transparency = 1
	ellipsoid("Shell", LOW_Y, LOW_R, LOW_H, col.base)
	ellipsoid("ShellTop", TOP_Y, TOP_R, TOP_H, col.base)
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
