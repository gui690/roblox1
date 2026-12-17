--!nocheck
-- Visual de cada fruta por fase (zona). Attach(core, zoneIndex, d, anchored) enfeita a
-- peça "core" (que continua sendo a peça física da fruta) com as partes decorativas.
--   1 Maçã: bola vermelha + cabinho + folha
--   2 Fruta de Gelo: gema facetada azul (vidro) + cabinho + folha azul
--   3 Fruta de Magma: bola laranja brilhante coberta de placas escuras (favo)
--   4 Fruta Estelar: estrela amarela de 5 pontas brilhante
local FruitModels = {}

local STEM = Color3.fromRGB(110, 70, 35)

local function part(core, name, size, cf, color, material, anchored, class)
	local p = Instance.new(class or "Part")
	p.Name = name
	p.Size = size
	p.CFrame = core.CFrame * cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.Anchored = anchored and true or false
	p.Parent = core
	if not anchored then
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = core, p, p
	end
	return p
end

local function stemAndLeaf(core, d, leafColor, anchored)
	local stem = part(core, "Stem", Vector3.new(0.12, 0.35, 0.12) * d, CFrame.new(0, d * 0.5 + d * 0.12, 0) * CFrame.Angles(0, 0, math.rad(-8)), STEM, Enum.Material.Wood, anchored)
	part(core, "Leaf", Vector3.new(0.4, 0.07, 0.22) * d, CFrame.new(d * 0.2, d * 0.62, 0) * CFrame.Angles(0, 0, math.rad(22)), leafColor, Enum.Material.SmoothPlastic, anchored)
	return stem
end

-- 12 direções (vértices de um icosaedro) para as placas do favo
local ICO = {}
do
	local g = (1 + math.sqrt(5)) / 2
	for _, v in ipairs({
		{ 0, 1, g }, { 0, -1, g }, { 0, 1, -g }, { 0, -1, -g },
		{ 1, g, 0 }, { -1, g, 0 }, { 1, -g, 0 }, { -1, -g, 0 },
		{ g, 0, 1 }, { -g, 0, 1 }, { g, 0, -1 }, { -g, 0, -1 },
	}) do
		table.insert(ICO, Vector3.new(v[1], v[2], v[3]).Unit)
	end
end

local BUILD = {
	[1] = function(core, d, anchored)
		core.Shape = Enum.PartType.Ball
		core.Color = Color3.fromRGB(220, 30, 35)
		core.Material = Enum.Material.SmoothPlastic
		stemAndLeaf(core, d, Color3.fromRGB(70, 190, 50), anchored)
	end,
	[2] = function(core, d, anchored)
		core.Shape = Enum.PartType.Ball
		core.Transparency = 1
		local gem = part(core, "Gem", Vector3.new(0.62, 0.62, 0.62) * d, CFrame.Angles(math.rad(45), 0, math.rad(35)), Color3.fromRGB(120, 210, 255), Enum.Material.Glass, anchored)
		gem.Transparency = 0.1
		part(core, "Gem2", Vector3.new(0.58, 0.58, 0.58) * d, CFrame.Angles(0, math.rad(45), 0) * CFrame.Angles(math.rad(45), 0, 0), Color3.fromRGB(150, 225, 255), Enum.Material.Glass, anchored).Transparency = 0.2
		part(core, "GemCore", Vector3.new(0.35, 0.35, 0.35) * d, CFrame.Angles(math.rad(20), math.rad(30), 0), Color3.fromRGB(90, 190, 255), Enum.Material.Neon, anchored)
		stemAndLeaf(core, d, Color3.fromRGB(80, 170, 255), anchored)
	end,
	[3] = function(core, d, anchored)
		core.Shape = Enum.PartType.Ball
		core.Color = Color3.fromRGB(255, 130, 20)
		core.Material = Enum.Material.Neon
		for _, n in ipairs(ICO) do
			local cf = CFrame.lookAt(Vector3.zero, n) * CFrame.new(0, 0, -d * 0.43) * CFrame.Angles(0, math.rad(90), 0)
			local plate = part(core, "Plate", Vector3.new(0.12 * d, 0.48 * d, 0.48 * d), cf, Color3.fromRGB(70, 28, 22), Enum.Material.Slate, anchored)
			plate.Shape = Enum.PartType.Cylinder
		end
		local stem = part(core, "Stem", Vector3.new(0.12, 0.3, 0.12) * d, CFrame.new(0, d * 0.58, 0), STEM, Enum.Material.Wood, anchored)
		stem.Color = Color3.fromRGB(80, 50, 30)
	end,
	[4] = function(core, d, anchored)
		core.Shape = Enum.PartType.Ball
		core.Transparency = 1
		local YELLOW = Color3.fromRGB(255, 215, 40)
		local t = 0.22 * d -- espessura
		-- estrela no plano Y-Z (de frente para X), 5 pontas de duas cunhas cada
		local h, w = 0.42 * d, 0.34 * d
		for k = 0, 4 do
			local arm = CFrame.Angles(math.rad(k * 72), 0, 0) * CFrame.new(0, 0.16 * d + h / 2, 0)
			part(core, "Point", Vector3.new(t, h, w / 2), arm * CFrame.new(0, 0, -w / 4), YELLOW, Enum.Material.Neon, anchored, "WedgePart")
			part(core, "Point", Vector3.new(t, h, w / 2), arm * CFrame.new(0, 0, w / 4) * CFrame.Angles(0, math.rad(180), 0), YELLOW, Enum.Material.Neon, anchored, "WedgePart")
		end
		local center = part(core, "Center", Vector3.new(t, 0.42 * d, 0.42 * d), CFrame.new(), YELLOW, Enum.Material.Neon, anchored)
		center.Shape = Enum.PartType.Cylinder
	end,
}

function FruitModels.Attach(core, zoneIndex, d, anchored)
	local build = BUILD[zoneIndex] or BUILD[1]
	build(core, d, anchored)
	local light = Instance.new("PointLight")
	light.Name = "FruitGlow"
	light.Range = d * 3
	light.Brightness = (zoneIndex >= 2) and 1 or 0
	light.Color = (zoneIndex == 2 and Color3.fromRGB(120, 210, 255)) or (zoneIndex == 3 and Color3.fromRGB(255, 130, 30)) or Color3.fromRGB(255, 220, 80)
	light.Parent = core
end

return FruitModels
