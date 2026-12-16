--!nocheck
-- Monta o mapa inteiro por código: chão quadriculado, caminhos de terra, praça
-- central com barracas, corredor de zonas de árvores, montanhas em volta e decoração.
-- Assim o jogo funciona direto a partir do código, sem precisar de modelos externos.
--
-- Layout (vista de cima, -Z = norte):
--        [ fim do corredor ]
--   Zona 4 - Jardim Cósmico   (z ≈ -490 .. -390)
--   ==== portal 4 ====
--   Zona 3 - Vulcão           (z ≈ -380 .. -280)
--   ==== portal 3 ====
--   Zona 2 - Bosque Nevado    (z ≈ -270 .. -170)
--   ==== portal 2 ====
--   Zona 1 - Floresta Verde   (z ≈ -160 .. -60)
--   ==== portal 1 ====
--   ninhos | PRAÇA | ninhos   (praça 96x96 no centro, ninhos em x = ±76)
-- O corredor tem paredes de penhasco em degraus dos dois lados; tudo é lido de
-- Config.Zones (center/size), então mudar o Config move o corredor junto.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))

local MapBuilder = {}

-- Paleta
local GRASS_A = Color3.fromRGB(95, 220, 70)
local GRASS_B = Color3.fromRGB(120, 235, 90)
local DIRT = Color3.fromRGB(205, 140, 105)
local STONE = Color3.fromRGB(200, 200, 205)
local STONE_DARK = Color3.fromRGB(165, 165, 172)
local WOOD = Color3.fromRGB(150, 100, 60)
local WOOD_DARK = Color3.fromRGB(110, 72, 42)
local ROOF_RED = Color3.fromRGB(215, 55, 50)
local SNOW = Color3.fromRGB(250, 252, 255)

-- Área da praça/ninhos (os caminhos de borda terminam aqui). O corredor das
-- zonas sai da borda norte (z = PLAY_MIN_Z) e segue para o norte.
local PLAY_MIN_X, PLAY_MAX_X = -111, 111
local PLAY_MIN_Z, PLAY_MAX_Z = -61, 106

-- Corredor das zonas
local GATE_DEPTH = 10 -- faixa do portal entre uma zona e outra
local TIER_W = 5 -- largura de cada degrau do penhasco
local TIER_H = { 11, 19, 28 } -- altura base de cada degrau (o 1º não dá para pular)

local function block(parent, name, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in pairs(props) do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end
MapBuilder.Block = block

-- bloco "clássico" de plástico com studs em cima
local function studBlock(parent, name, size, cf, color, props)
	local p = block(parent, name, size, cf, color, Enum.Material.Plastic, props)
	p.TopSurface = Enum.SurfaceType.Studs
	return p
end

-- bloco só decorativo (não colide, não atrapalha raycasts de clique)
local function deco(parent, name, size, cf, color, material)
	return block(parent, name, size, cf, color, material, { CanCollide = false, CanQuery = false, CanTouch = false })
end

local function surfaceText(part, text, bg, fg)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		gui.MaxDistance = 220
		gui.Parent = part
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundColor3 = bg
		label.TextColor3 = fg or Color3.new(1, 1, 1)
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.Text = text
		label.Parent = gui
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = Color3.fromRGB(30, 30, 30)
		stroke.Parent = label
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.08, 0)
		pad.PaddingBottom = UDim.new(0.08, 0)
		pad.PaddingLeft = UDim.new(0.04, 0)
		pad.PaddingRight = UDim.new(0.04, 0)
		pad.Parent = label
	end
end
MapBuilder.SurfaceText = surfaceText

local function billboard(adornee, text, color, size, offset)
	local gui = Instance.new("BillboardGui")
	gui.Size = size or UDim2.fromOffset(180, 50)
	gui.StudsOffset = offset or Vector3.new(0, 6, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	gui.Parent = adornee
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Parent = label
	return gui, label
end
MapBuilder.Billboard = billboard

local function prompt(parent, name, action, object, hold)
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object or ""
	p.HoldDuration = hold or 0
	p.MaxActivationDistance = 12
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end
MapBuilder.Prompt = prompt

-- faixa retangular (de x0..x1, z0..z1) com o topo na altura `top`
local function rect(parent, name, x0, x1, z0, z1, top, thickness, color, material, props)
	local w, d = math.abs(x1 - x0), math.abs(z1 - z0)
	return block(parent, name, Vector3.new(w, thickness, d), CFrame.new((x0 + x1) / 2, top - thickness / 2, (z0 + z1) / 2), color, material, props)
end

----------------------------------------------------------------------
-- Iluminação, céu e neve
----------------------------------------------------------------------
local function effect(className, name)
	local old = Lighting:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local e = Instance.new(className)
	e.Name = name
	e.Parent = Lighting
	return e
end

local function setupLighting()
	Lighting.ClockTime = 13
	Lighting.Brightness = 3
	Lighting.Ambient = Color3.fromRGB(120, 120, 130)
	Lighting.OutdoorAmbient = Color3.fromRGB(175, 175, 185)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.4
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.4
	Lighting.FogEnd = 100000

	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Atmosphere") then
			child:Destroy()
		end
	end
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "MapAtmosphere"
	atmosphere.Density = 0.3
	atmosphere.Offset = 0.1
	atmosphere.Haze = 0.8
	atmosphere.Glare = 0
	atmosphere.Color = Color3.fromRGB(190, 220, 255)
	atmosphere.Decay = Color3.fromRGB(120, 165, 220)
	atmosphere.Parent = Lighting

	local bloom = effect("BloomEffect", "MapBloom")
	bloom.Intensity = 0.35
	bloom.Size = 24
	bloom.Threshold = 1.6

	local cc = effect("ColorCorrectionEffect", "MapColor")
	cc.Brightness = 0.03
	cc.Contrast = 0.08
	cc.Saturation = 0.18
	cc.TintColor = Color3.fromRGB(255, 252, 245)

	local rays = effect("SunRaysEffect", "MapSunRays")
	rays.Intensity = 0.06
	rays.Spread = 0.6
end

local function snowfall(parent)
	local cloud = block(parent, "SnowCloud", Vector3.new(460, 1, 760), CFrame.new(0, 130, -200), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	local snow = Instance.new("ParticleEmitter")
	snow.Name = "Snow"
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Rate = 220
	snow.Lifetime = NumberRange.new(14, 18)
	snow.Speed = NumberRange.new(7, 10)
	snow.SpreadAngle = Vector2.new(12, 12)
	snow.Acceleration = Vector3.new(1.5, 0, 0.8)
	snow.Drag = 0.2
	snow.RotSpeed = NumberRange.new(-40, 40)
	snow.Rotation = NumberRange.new(0, 360)
	snow.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.25) })
	snow.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.08, 0.1), NumberSequenceKeypoint.new(0.9, 0.1), NumberSequenceKeypoint.new(1, 1) })
	snow.Color = ColorSequence.new(Color3.new(1, 1, 1))
	snow.LightEmission = 0.4
	snow.LightInfluence = 0.5
	snow.Parent = cloud
end

----------------------------------------------------------------------
-- Chão quadriculado + caminhos
----------------------------------------------------------------------
local TILE = 24

local function buildGround(map)
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	ground.Parent = map

	-- base enorme por baixo (vai até as montanhas e além, inclusive o corredor)
	studBlock(ground, "BaseGround", Vector3.new(1000, 2, 1100), CFrame.new(0, -1.05, -230), GRASS_A)

	-- quadrados alternando dois tons de verde na área da praça/ninhos
	local x0, z0 = -120, -84
	for ix = 0, 9 do
		for iz = 0, 7 do
			local color = ((ix + iz) % 2 == 0) and GRASS_A or GRASS_B
			studBlock(ground, "Tile", Vector3.new(TILE, 1, TILE), CFrame.new(x0 + ix * TILE + TILE / 2, -0.5, z0 + iz * TILE + TILE / 2), color)
		end
	end

	-- caminhos de terra (topo em y = 0.15)
	local paths = Instance.new("Folder")
	paths.Name = "Paths"
	paths.Parent = map
	local function path(x0_, x1_, z0_, z1_)
		local p = rect(paths, "Path", x0_, x1_, z0_, z1_, 0.15, 0.4, DIRT, Enum.Material.Plastic)
		p.TopSurface = Enum.SurfaceType.Studs
		return p
	end
	path(-7, 7, 48, PLAY_MAX_Z) -- avenida sul
	path(PLAY_MIN_X, PLAY_MAX_X, PLAY_MIN_Z, -48) -- entre praça/ninhos e a entrada do corredor
	path(PLAY_MIN_X, PLAY_MAX_X, 92, PLAY_MAX_Z) -- borda sul
	path(PLAY_MIN_X, -97, PLAY_MIN_Z, PLAY_MAX_Z) -- borda oeste
	path(97, PLAY_MAX_X, PLAY_MIN_Z, PLAY_MAX_Z) -- borda leste
	for _, s in ipairs({ -1, 1 }) do
		-- corredor entre a praça e a coluna de ninhos
		path(s * 48, s * 56, -48, 92)
		-- passagens entre um ninho e outro
		path(s * 56, s * 97, -4, 4)
		path(s * 56, s * 97, 44, 52)
		path(s * 56, s * 97, -48, -44)
	end
end

----------------------------------------------------------------------
-- Montanhas em degraus (em volta da praça e dos dois lados do corredor)
----------------------------------------------------------------------
local ROCK_COLORS = {
	Color3.fromRGB(215, 180, 130), -- areia
	Color3.fromRGB(185, 110, 80), -- tijolo
	Color3.fromRGB(150, 150, 158), -- pedra
	Color3.fromRGB(200, 160, 115),
}

local function mountain(parent, cx, cz, width, depth, levels, rng)
	local m = Instance.new("Model")
	m.Name = "Mountain"
	local y = 0
	local w, d = width, depth
	local colorOffset = rng:NextInteger(0, 3)
	for i = 1, levels do
		local h = rng:NextInteger(9, 15)
		local ox = (rng:NextNumber() - 0.5) * w * 0.12
		local oz = (rng:NextNumber() - 0.5) * d * 0.12
		local color = ROCK_COLORS[(i + colorOffset) % #ROCK_COLORS + 1]
		local mat = (i % 2 == 0) and Enum.Material.Slate or Enum.Material.Plastic
		block(m, "Rock", Vector3.new(w, h, d), CFrame.new(cx + ox, y + h / 2, cz + oz), color, mat)
		y += h
		if i < levels then
			w *= rng:NextNumber(0.68, 0.8)
			d *= rng:NextNumber(0.68, 0.8)
		end
	end
	-- neve no topo + uma "gota" de neve descendo
	block(m, "SnowCap", Vector3.new(w * 1.04, 3, d * 1.04), CFrame.new(cx, y + 1.2, cz), SNOW, Enum.Material.Snow)
	block(m, "SnowCap", Vector3.new(w * 0.6, 3, d * 0.6), CFrame.new(cx, y + 3.6, cz), SNOW, Enum.Material.Snow)
	block(m, "SnowDrip", Vector3.new(w * 1.06, 4, d * 0.45), CFrame.new(cx, y - 1.5, cz), SNOW, Enum.Material.Snow)
	m.Parent = parent
end

local function pine(parent, position, scale)
	local m = Instance.new("Model")
	m.Name = "Pine"
	local base = CFrame.new(position)
	block(m, "Trunk", Vector3.new(1.6, 4, 1.6) * scale, base * CFrame.new(0, 2 * scale, 0), WOOD_DARK, Enum.Material.Wood)
	local y = 3 * scale
	local layers = { { 9, 3 }, { 7, 3 }, { 5, 2.5 }, { 2.6, 2 } }
	for i, l in ipairs(layers) do
		local w, h = l[1] * scale, l[2] * scale
		block(m, "Needles", Vector3.new(w, h, w), base * CFrame.new(0, y + h / 2, 0), Color3.fromRGB(35, 120 + i * 8, 70), Enum.Material.Plastic)
		deco(m, "Snow", Vector3.new(w * 0.7, 0.5 * scale, w * 0.7), base * CFrame.new(0, y + h + 0.2 * scale, 0), SNOW, Enum.Material.Snow)
		y += h
	end
	m.Parent = parent
end

local function rock(parent, position, size, rng)
	local m = Instance.new("Model")
	m.Name = "Rocks"
	block(m, "Rock", Vector3.new(size, size * 0.7, size * 0.9), CFrame.new(position + Vector3.new(0, size * 0.3, 0)) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 90)), 0), STONE_DARK, Enum.Material.Slate)
	block(m, "Rock", Vector3.new(size * 0.6, size * 0.5, size * 0.6), CFrame.new(position + Vector3.new(size * 0.6, size * 0.2, size * 0.3)) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 90)), 0), STONE, Enum.Material.Slate)
	m.Parent = parent
end

-- limites do corredor (lidos do Config): meia-largura máxima e ponta norte
local function corridorBounds()
	local half, north = 0, PLAY_MIN_Z
	for _, zone in ipairs(Config.Zones) do
		half = math.max(half, math.abs(zone.center.X) + zone.size.X / 2)
		north = math.min(north, zone.center.Z - zone.size.Z / 2)
	end
	return half, north
end

-- pontos igualmente espaçados em volta de um retângulo (cantos incluídos)
local function ringSpots(minX, maxX, minZ, maxZ, step)
	local spots = {}
	local nx = math.ceil((maxX - minX) / step)
	local nz = math.ceil((maxZ - minZ) / step)
	for k = 0, nx do
		local x = minX + k * (maxX - minX) / nx
		table.insert(spots, Vector2.new(x, minZ))
		table.insert(spots, Vector2.new(x, maxZ))
	end
	for k = 1, nz - 1 do
		local z = minZ + k * (maxZ - minZ) / nz
		table.insert(spots, Vector2.new(minX, z))
		table.insert(spots, Vector2.new(maxX, z))
	end
	return spots
end

local function buildScenery(map)
	local folder = Instance.new("Folder")
	folder.Name = "Scenery"
	folder.Parent = map
	local rng = Random.new(7)
	local half, north = corridorBounds()
	local wallOuter = half + TIER_W * 3 -- onde terminam os penhascos do corredor

	-- anéis em volta da praça/ninhos: o lado norte fica aberto para o corredor
	local rings = {
		{ minX = -165, maxX = 165, minZ = -110, maxZ = 160, step = 44, size = { 55, 75 }, levels = { 3, 5 }, gap = wallOuter + 18 },
		{ minX = -235, maxX = 235, minZ = -170, maxZ = 235, step = 60, size = { 80, 110 }, levels = { 5, 7 }, gap = 145 },
	}
	for _, ring in ipairs(rings) do
		for _, spot in ipairs(ringSpots(ring.minX, ring.maxX, ring.minZ, ring.maxZ, ring.step)) do
			if spot.Y == ring.minZ and math.abs(spot.X) < ring.gap then
				continue
			end
			local w = rng:NextInteger(ring.size[1], ring.size[2])
			local d = rng:NextInteger(ring.size[1], ring.size[2])
			mountain(folder, spot.X + rng:NextNumber(-6, 6), spot.Y + rng:NextNumber(-6, 6), w, d, rng:NextInteger(ring.levels[1], ring.levels[2]), rng)
		end
	end

	-- montanhas dos dois lados do corredor (encostadas nos penhascos)
	for z = PLAY_MIN_Z - 34, north - 40, -44 do
		for _, s in ipairs({ -1, 1 }) do
			local w = rng:NextInteger(50, 66)
			mountain(folder, s * (wallOuter + w / 2 - 8 + rng:NextNumber(0, 6)), z + rng:NextNumber(-6, 6), w, rng:NextInteger(50, 66), rng:NextInteger(4, 6), rng)
		end
	end
	for z = PLAY_MIN_Z - 95, north - 60, -62 do
		for _, s in ipairs({ -1, 1 }) do
			mountain(folder, s * rng:NextNumber(150, 160), z + rng:NextNumber(-8, 8), rng:NextInteger(80, 110), rng:NextInteger(80, 110), rng:NextInteger(5, 7), rng)
		end
	end
	-- fundo do corredor (norte)
	for x = -132, 132, 44 do
		mountain(folder, x + rng:NextNumber(-5, 5), north - 50 + rng:NextNumber(-6, 6), rng:NextInteger(55, 75), rng:NextInteger(55, 75), rng:NextInteger(4, 6), rng)
	end
	for x = -198, 198, 66 do
		mountain(folder, x + rng:NextNumber(-6, 6), north - 125 + rng:NextNumber(-8, 8), rng:NextInteger(90, 115), rng:NextInteger(90, 115), rng:NextInteger(6, 7), rng)
	end

	-- pinheiros e pedras entre o caminho de borda e as montanhas
	for z = PLAY_MIN_Z + 6, PLAY_MAX_Z, 26 do
		for _, s in ipairs({ -1, 1 }) do
			local x = s * rng:NextNumber(115, 120)
			if rng:NextNumber() < 0.75 then
				pine(folder, Vector3.new(x, 0, z + rng:NextNumber(-5, 5)), rng:NextNumber(1, 1.5))
			else
				rock(folder, Vector3.new(x, 0, z), rng:NextNumber(3, 5), rng)
			end
		end
	end
	for x = -100, 100, 25 do
		for _, z in ipairs({ PLAY_MIN_Z - 5, PLAY_MAX_Z + 6 }) do
			-- não planta nada na entrada do corredor
			if z < 0 and math.abs(x) < wallOuter + 4 then
				continue
			end
			if rng:NextNumber() < 0.7 then
				pine(folder, Vector3.new(x + rng:NextNumber(-5, 5), 0, z), rng:NextNumber(1, 1.4))
			else
				rock(folder, Vector3.new(x, 0, z), rng:NextNumber(3, 5), rng)
			end
		end
	end
end

----------------------------------------------------------------------
-- Praça: barracas, árvore de Natal, presentes
----------------------------------------------------------------------
-- Barraca de madeira com telhado vermelho. A frente (lado do cliente) aponta
-- para `facing`.
local function stand(parent, name, position, facing, color, title)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	local base = CFrame.lookAt(position, Vector3.new(facing.X, position.Y, facing.Z))
	-- base de pedra
	block(model, "Floor", Vector3.new(16, 0.4, 11), base * CFrame.new(0, 0.2, 0.5), STONE_DARK, Enum.Material.Slate)
	-- balcão (frente em -Z local)
	local counter = block(model, "Counter", Vector3.new(13, 4, 3), base * CFrame.new(0, 2.4, -2.5), WOOD, Enum.Material.WoodPlanks)
	block(model, "CounterTop", Vector3.new(14, 0.6, 3.8), base * CFrame.new(0, 4.7, -2.5), WOOD_DARK, Enum.Material.Wood)
	block(model, "Trim", Vector3.new(13.2, 1, 0.3), base * CFrame.new(0, 3.2, -4.1), color, Enum.Material.SmoothPlastic)
	-- parede do fundo
	block(model, "Back", Vector3.new(14, 9, 1), base * CFrame.new(0, 4.9, 4), WOOD_DARK, Enum.Material.WoodPlanks)
	-- postes
	for _, x in ipairs({ -6.5, 6.5 }) do
		for _, z in ipairs({ -3.8, 4 }) do
			block(model, "Pole", Vector3.new(1, 10, 1), base * CFrame.new(x, 5.4, z), WOOD_DARK, Enum.Material.Wood)
		end
	end
	-- telhado em duas águas, vermelho e branco nas bordas
	for _, side in ipairs({ -1, 1 }) do
		block(model, "Roof", Vector3.new(17, 1, 7.2), base * CFrame.new(0, 12, side * 2.9) * CFrame.Angles(math.rad(side * 28), 0, 0), ROOF_RED, Enum.Material.Plastic)
		block(model, "RoofEdge", Vector3.new(17.4, 0.5, 0.8), base * CFrame.new(0, 10.3, side * 6.3) * CFrame.Angles(math.rad(side * 28), 0, 0), SNOW, Enum.Material.SmoothPlastic)
	end
	block(model, "RoofRidge", Vector3.new(17.4, 1, 1), base * CFrame.new(0, 13.8, 0), Color3.fromRGB(180, 40, 40), Enum.Material.Plastic)
	-- placa na frente do telhado
	local sign = block(model, "Sign", Vector3.new(11, 3, 0.4), base * CFrame.new(0, 8.6, -4.4), color)
	surfaceText(sign, title, color)
	model.PrimaryPart = counter
	return model, counter, base
end

local function present(parent, cf, size, color, ribbon)
	local box = block(parent, "Present", Vector3.new(size, size, size), cf * CFrame.new(0, size / 2, 0), color, Enum.Material.SmoothPlastic)
	deco(parent, "Ribbon", Vector3.new(size + 0.1, size + 0.1, size * 0.22), box.CFrame, ribbon, Enum.Material.SmoothPlastic)
	deco(parent, "Ribbon", Vector3.new(size * 0.22, size + 0.1, size + 0.1), box.CFrame, ribbon, Enum.Material.SmoothPlastic)
	deco(parent, "Bow", Vector3.new(size * 0.5, size * 0.25, size * 0.25), box.CFrame * CFrame.new(0, size / 2 + size * 0.12, 0), ribbon, Enum.Material.SmoothPlastic)
	return box
end

local function holidayTree(parent, position)
	local model = Instance.new("Model")
	model.Name = "ArvoreDaPraca"
	model.Parent = parent
	local base = CFrame.new(position)
	-- canteiro
	block(model, "Planter", Vector3.new(20, 1.2, 20), base * CFrame.new(0, 0.6, 0), STONE, Enum.Material.Slate)
	block(model, "Soil", Vector3.new(18, 0.3, 18), base * CFrame.new(0, 1.3, 0), Color3.fromRGB(120, 210, 90), Enum.Material.Plastic)
	block(model, "Trunk", Vector3.new(3, 5, 3), base * CFrame.new(0, 3.5, 0), Color3.fromRGB(110, 70, 40), Enum.Material.Wood)
	local layers = { { 17, 5 }, { 14, 5 }, { 11, 4.5 }, { 8, 4 }, { 4.5, 3.5 } }
	local y = 5
	local lightColors = { Color3.fromRGB(255, 60, 60), Color3.fromRGB(255, 220, 60), Color3.fromRGB(80, 160, 255), Color3.fromRGB(120, 255, 120) }
	for i, layer in ipairs(layers) do
		local w, h = layer[1], layer[2]
		block(model, "Leaves", Vector3.new(w, h, w), base * CFrame.new(0, y + h / 2, 0), Color3.fromRGB(30, 130 + i * 10, 60), Enum.Material.Plastic)
		deco(model, "Snow", Vector3.new(w * 0.75, 0.6, w * 0.75), base * CFrame.new(0, y + h + 0.25, 0), SNOW, Enum.Material.Snow)
		for j = 1, 4 do
			local a = math.rad(j * 90 + i * 30)
			local r = w / 2 + 0.2
			local bulb = deco(model, "Light", Vector3.new(1, 1, 1), base * CFrame.new(math.cos(a) * r, y + 1.2, math.sin(a) * r), lightColors[(i + j) % 4 + 1], Enum.Material.Neon)
			bulb.Shape = Enum.PartType.Ball
		end
		y += h
	end
	local star = block(model, "Star", Vector3.new(3, 3, 0.8), base * CFrame.new(0, y + 1.8, 0) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 220, 50), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 220, 120)
	light.Range = 24
	light.Brightness = 1.5
	light.Parent = star
	-- presentes em volta
	local colors = {
		{ Color3.fromRGB(230, 40, 60), Color3.fromRGB(255, 220, 60) },
		{ Color3.fromRGB(60, 140, 255), Color3.fromRGB(255, 255, 255) },
		{ Color3.fromRGB(80, 200, 90), Color3.fromRGB(230, 40, 60) },
		{ Color3.fromRGB(170, 80, 255), Color3.fromRGB(255, 220, 60) },
		{ Color3.fromRGB(255, 160, 40), Color3.fromRGB(60, 140, 255) },
	}
	for k = 1, 8 do
		local a = math.rad(k * 45 + 20)
		local c = colors[k % #colors + 1]
		present(model, base * CFrame.new(math.cos(a) * 7.5, 1.45, math.sin(a) * 7.5) * CFrame.Angles(0, a, 0), (k % 3 == 0) and 2.4 or 1.7, c[1], c[2])
	end
	return model
end

local function lamp(parent, position)
	local m = Instance.new("Model")
	m.Name = "Lamp"
	local base = CFrame.new(position)
	block(m, "Base", Vector3.new(1.6, 1, 1.6), base * CFrame.new(0, 0.5, 0), Color3.fromRGB(50, 50, 55), Enum.Material.Metal)
	block(m, "Pole", Vector3.new(0.6, 9, 0.6), base * CFrame.new(0, 5, 0), Color3.fromRGB(50, 50, 55), Enum.Material.Metal)
	local bulb = block(m, "Bulb", Vector3.new(1.6, 1.6, 1.6), base * CFrame.new(0, 10, 0), Color3.fromRGB(255, 235, 170), Enum.Material.Neon)
	block(m, "Cap", Vector3.new(2.2, 0.5, 2.2), base * CFrame.new(0, 11, 0), Color3.fromRGB(50, 50, 55), Enum.Material.Metal)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 220, 160)
	light.Range = 16
	light.Brightness = 0.8
	light.Parent = bulb
	m.Parent = parent
end

local function buildPlaza(map)
	local hub = Instance.new("Folder")
	hub.Name = "Hub"
	hub.Parent = map

	-- piso de pedra quadriculado 96x96 (topo em y = 0.4)
	local T = 12
	for ix = 0, 7 do
		for iz = 0, 7 do
			local color = ((ix + iz) % 2 == 0) and STONE or STONE_DARK
			block(hub, "PlazaTile", Vector3.new(T, 0.6, T), CFrame.new(-48 + ix * T + T / 2, 0.1, -48 + iz * T + T / 2), color, Enum.Material.Slate)
		end
	end
	-- borda (meio-fio) com aberturas para as avenidas e corredores
	local CURB = Color3.fromRGB(235, 235, 240)
	for _, z in ipairs({ -48.5, 48.5 }) do
		rect(hub, "Curb", -49, -7, z - 0.5, z + 0.5, 0.7, 0.8, CURB, Enum.Material.Slate)
		rect(hub, "Curb", 7, 49, z - 0.5, z + 0.5, 0.7, 0.8, CURB, Enum.Material.Slate)
	end
	for _, x in ipairs({ -48.5, 48.5 }) do
		rect(hub, "Curb", x - 0.5, x + 0.5, -49, -30, 0.7, 0.8, CURB, Enum.Material.Slate)
		rect(hub, "Curb", x - 0.5, x + 0.5, -18, 6, 0.7, 0.8, CURB, Enum.Material.Slate)
		rect(hub, "Curb", x - 0.5, x + 0.5, 18, 49, 0.7, 0.8, CURB, Enum.Material.Slate)
	end

	holidayTree(hub, Vector3.new(0, 0.4, -6))

	for _, p in ipairs({ { -44, -44 }, { 44, -44 }, { -44, 44 }, { 44, 44 }, { -10, -44 }, { 10, -44 } }) do
		lamp(hub, Vector3.new(p[1], 0.4, p[2]))
	end

	-- barracas (frente virada para a avenida central)
	local _, sellCounter, sellBase = stand(hub, "Venda", Vector3.new(-30, 0.4, -28), Vector3.new(0, 0, -28), Color3.fromRGB(255, 180, 30), "💰 VENDER")
	local _, shopCounter = stand(hub, "Loja", Vector3.new(30, 0.4, -28), Vector3.new(0, 0, -28), Color3.fromRGB(60, 190, 80), "🛒 LOJA")
	local _, giftCounter, giftBase = stand(hub, "Presente", Vector3.new(-30, 0.4, 22), Vector3.new(0, 0, 22), Color3.fromRGB(255, 80, 150), "🎁 GRÁTIS!")
	local _, rebirthCounter = stand(hub, "Renascer", Vector3.new(30, 0.4, 22), Vector3.new(0, 0, 22), Color3.fromRGB(170, 80, 255), "♻️ RENASCER")

	-- caixa de presente grande em cima do balcão de presentes
	present(hub, giftBase * CFrame.new(0, 5, -2.5), 3, Color3.fromRGB(230, 40, 60), Color3.fromRGB(255, 220, 60))

	local prompts = {
		Shop = prompt(shopCounter, "ShopPrompt", "Abrir Loja", "Loja"),
		Sell = prompt(sellCounter, "SellPrompt", "Vender fruta", "Venda"),
		Rebirth = prompt(rebirthCounter, "RebirthPrompt", "Renascer", "Renascimento"),
		Gift = prompt(giftCounter, "GiftPrompt", "Pegar presente", "Presente grátis"),
	}
	-- tapete de venda na frente da barraca de venda
	local sellPad = block(hub, "SellPad", Vector3.new(12, 0.3, 9), sellBase * CFrame.new(0, 0.55, -9.5), Color3.fromRGB(255, 210, 80), Enum.Material.Neon, { CanCollide = false, Transparency = 0.25 })
	local padBorder = block(hub, "SellPadBorder", Vector3.new(13, 0.2, 10), sellBase * CFrame.new(0, 0.45, -9.5), Color3.fromRGB(200, 140, 40), Enum.Material.SmoothPlastic)
	padBorder.CanQuery = false

	-- bancos e canteiros de flores
	local flowerColors = { Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 220, 70), Color3.fromRGB(255, 255, 255), Color3.fromRGB(160, 110, 255) }
	for _, p in ipairs({ { -20, 40 }, { 20, 40 }, { -20, -42 }, { 20, -42 } }) do
		local bed = block(hub, "FlowerBed", Vector3.new(14, 1, 4), CFrame.new(p[1], 0.9, p[2]), WOOD, Enum.Material.WoodPlanks)
		studBlock(hub, "Soil", Vector3.new(13, 0.3, 3), bed.CFrame * CFrame.new(0, 0.6, 0), GRASS_A)
		for k = -2, 2 do
			deco(hub, "Flower", Vector3.new(1, 1, 1), bed.CFrame * CFrame.new(k * 2.6, 1.2, 0), flowerColors[(k + 3) % #flowerColors + 1], Enum.Material.SmoothPlastic)
		end
	end

	-- jardim ao sul da praça (entre as colunas de ninhos)
	local rng = Random.new(3)
	for _, x in ipairs({ -28, 28 }) do
		for _, z in ipairs({ 62, 82 }) do
			pine(hub, Vector3.new(x + rng:NextNumber(-4, 4), 0, z), rng:NextNumber(1.1, 1.4))
		end
	end
	for _, p in ipairs({ { -14, 70 }, { 14, 70 } }) do
		local bed = block(hub, "FlowerBed", Vector3.new(6, 1, 14), CFrame.new(p[1], 0.5, p[2]), WOOD, Enum.Material.WoodPlanks)
		for k = -2, 2 do
			deco(hub, "Flower", Vector3.new(1.2, 1.2, 1.2), bed.CFrame * CFrame.new(0, 0.9, k * 2.6), flowerColors[(k + 3) % #flowerColors + 1], Enum.Material.SmoothPlastic)
		end
	end

	return prompts, sellPad
end

----------------------------------------------------------------------
-- Zonas de árvores
----------------------------------------------------------------------
-- pontos livres de árvores (as árvores ficam em ±28 do centro, ±4)
local DECO_SPOTS = {
	{ -14, -14 }, { 14, -14 }, { -14, 14 }, { 14, 14 },
	{ 0, -40 }, { -40, 0 }, { 40, 0 }, { -40, -40 }, { 40, -40 }, { -40, 40 }, { 40, 40 },
	{ 0, 14 }, { 0, -14 }, { -14, 0 }, { 14, 0 },
}

local function zoneGate(z, zone, index)
	local front = zone.center + Vector3.new(0, 0.4, zone.size.Z / 2)
	local stoneColor = (index == 3) and Color3.fromRGB(70, 60, 60) or ((index == 4) and Color3.fromRGB(110, 80, 170) or Color3.fromRGB(215, 210, 200))
	local accent = zone.leaves[1]
	for _, s in ipairs({ -1, 1 }) do
		local base = CFrame.new(front + Vector3.new(s * 9, 0, 0))
		block(z, "GatePillar", Vector3.new(3, 15, 3), base * CFrame.new(0, 7.5, 0), stoneColor, Enum.Material.Slate)
		block(z, "GateCap", Vector3.new(4, 1.2, 4), base * CFrame.new(0, 15.6, 0), accent, Enum.Material.SmoothPlastic)
		block(z, "GateFoot", Vector3.new(4, 1.5, 4), base * CFrame.new(0, 0.75, 0), stoneColor:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Slate)
	end
	block(z, "GateBeam", Vector3.new(22, 2, 3), CFrame.new(front + Vector3.new(0, 16.8, 0)), stoneColor, Enum.Material.Slate)
	for _, s in ipairs({ -1, 1 }) do
		block(z, "SignPost", Vector3.new(0.8, 4.4, 0.8), CFrame.new(front + Vector3.new(s * 8, 19.9, 0)), WOOD_DARK, Enum.Material.Wood)
	end
	local board = block(z, "Sign", Vector3.new(20, 5, 0.6), CFrame.new(front + Vector3.new(0, 24.5, 0)), zone.ground:Lerp(Color3.new(0, 0, 0), 0.3))
	local priceText = zone.price > 0 and ("$" .. tostring(zone.price)) or "GRÁTIS"
	surfaceText(board, zone.name .. "\n" .. priceText, board.Color)
	-- borda baixa (decorativa) em volta da zona
	local c, sx, sz = zone.center, zone.size.X, zone.size.Z
	local borderColor = stoneColor:Lerp(Color3.new(1, 1, 1), 0.15)
	local edges = {
		{ Vector3.new(sx / 2 - 11, 0.8, 1.2), Vector3.new(-(sx / 4 + 5.5), 0, sz / 2) },
		{ Vector3.new(sx / 2 - 11, 0.8, 1.2), Vector3.new(sx / 4 + 5.5, 0, sz / 2) },
		{ Vector3.new(sx, 0.8, 1.2), Vector3.new(0, 0, -sz / 2) },
		{ Vector3.new(1.2, 0.8, sz), Vector3.new(-sx / 2, 0, 0) },
		{ Vector3.new(1.2, 0.8, sz), Vector3.new(sx / 2, 0, 0) },
	}
	for _, e in ipairs(edges) do
		deco(z, "Border", e[1], CFrame.new(c + e[2] + Vector3.new(0, 0.8, 0)), borderColor, Enum.Material.Slate)
	end
end

local function zoneDecor(z, zone, index, rng)
	local c = zone.center
	local function spot(k)
		local s = DECO_SPOTS[(k - 1) % #DECO_SPOTS + 1]
		return c + Vector3.new(s[1] + rng:NextNumber(-2, 2), 0.4, s[2] + rng:NextNumber(-2, 2))
	end
	if index == 1 then
		-- arbustos e flores
		for k = 1, 11 do
			local p = spot(k)
			if k % 2 == 0 then
				deco(z, "Bush", Vector3.new(4, 2.4, 4), CFrame.new(p + Vector3.new(0, 1.2, 0)), Color3.fromRGB(55, 165, 55), Enum.Material.Grass)
				deco(z, "Bush", Vector3.new(2.6, 1.6, 2.6), CFrame.new(p + Vector3.new(1.4, 2.6, 0.6)), Color3.fromRGB(90, 200, 70), Enum.Material.Grass)
			else
				for f = 1, 3 do
					deco(z, "Flower", Vector3.new(0.9, 0.9, 0.9), CFrame.new(p + Vector3.new(f * 1.3 - 2.6, 0.5, (f % 2) * 1.2)), ({ Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 230, 70), Color3.new(1, 1, 1) })[f], Enum.Material.SmoothPlastic)
				end
			end
		end
	elseif index == 2 then
		-- bonecos de neve quadrados e blocos de gelo
		for k = 1, 11 do
			local p = spot(k)
			if k % 2 == 1 then
				deco(z, "Snowman", Vector3.new(3.4, 3.4, 3.4), CFrame.new(p + Vector3.new(0, 1.7, 0)), SNOW, Enum.Material.Snow)
				deco(z, "Snowman", Vector3.new(2.4, 2.4, 2.4), CFrame.new(p + Vector3.new(0, 4.6, 0)), SNOW, Enum.Material.Snow)
				deco(z, "Nose", Vector3.new(0.4, 0.4, 1.2), CFrame.new(p + Vector3.new(0, 4.6, 1.6)), Color3.fromRGB(255, 140, 30), Enum.Material.SmoothPlastic)
				deco(z, "Hat", Vector3.new(2, 1.4, 2), CFrame.new(p + Vector3.new(0, 6.5, 0)), Color3.fromRGB(30, 30, 35), Enum.Material.SmoothPlastic)
			else
				deco(z, "Ice", Vector3.new(3, 2.5, 3), CFrame.new(p + Vector3.new(0, 1.25, 0)) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 90)), 0), Color3.fromRGB(170, 220, 255), Enum.Material.Ice)
			end
		end
	elseif index == 3 then
		-- poças de lava e pedras pontudas
		for k = 1, 11 do
			local p = spot(k)
			if k % 2 == 1 then
				deco(z, "LavaRim", Vector3.new(8, 0.4, 8), CFrame.new(p + Vector3.new(0, 0.2, 0)), Color3.fromRGB(40, 32, 32), Enum.Material.Basalt)
				local lava = deco(z, "LavaPool", Vector3.new(6, 0.5, 6), CFrame.new(p + Vector3.new(0, 0.3, 0)), Color3.fromRGB(255, 100, 0), Enum.Material.Neon)
				local glow = Instance.new("PointLight")
				glow.Color = Color3.fromRGB(255, 120, 40)
				glow.Range = 12
				glow.Brightness = 1
				glow.Parent = lava
			else
				local h = rng:NextInteger(4, 8)
				deco(z, "Spire", Vector3.new(2.5, h, 2.5), CFrame.new(p + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(50, 40, 40), Enum.Material.Basalt)
				deco(z, "SpireTop", Vector3.new(1.4, 1.4, 1.4), CFrame.new(p + Vector3.new(0, h + 0.5, 0)) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(255, 110, 20), Enum.Material.Neon)
			end
		end
	elseif index == 4 then
		-- cristais brilhantes
		local crystalColors = { Color3.fromRGB(120, 230, 255), Color3.fromRGB(220, 120, 255), Color3.fromRGB(255, 140, 230) }
		for k = 1, 13 do
			local p = spot(k)
			local h = rng:NextInteger(3, 7)
			local col = crystalColors[k % #crystalColors + 1]
			deco(z, "Crystal", Vector3.new(1.6, h, 1.6), CFrame.new(p + Vector3.new(0, h / 2, 0)) * CFrame.Angles(math.rad(rng:NextInteger(-15, 15)), 0, math.rad(rng:NextInteger(-15, 15))), col, Enum.Material.Neon)
			deco(z, "Crystal", Vector3.new(1, h * 0.6, 1), CFrame.new(p + Vector3.new(1.2, h * 0.3, 0.6)) * CFrame.Angles(0, 0, math.rad(-25)), col, Enum.Material.Glass)
		end
	end
end

local function buildZones(map)
	local zonesFolder = Instance.new("Folder")
	zonesFolder.Name = "Zones"
	zonesFolder.Parent = map
	local rng = Random.new(11)
	for i, zone in ipairs(Config.Zones) do
		local z = Instance.new("Folder")
		z.Name = "Zone" .. i
		z.Parent = zonesFolder
		local ground = block(z, "Ground", Vector3.new(zone.size.X, 0.6, zone.size.Z), CFrame.new(zone.center + Vector3.new(0, 0.1, 0)), zone.ground, zone.groundMaterial)
		ground.TopSurface = Enum.SurfaceType.Studs
		-- trilha de terra do portão até o meio da zona
		local trailColor = (i == 1) and DIRT or zone.ground:Lerp(Color3.new(0, 0, 0), 0.18)
		deco(z, "Trail", Vector3.new(8, 0.2, zone.size.Z / 2), CFrame.new(zone.center + Vector3.new(0, 0.45, zone.size.Z / 4)), trailColor, Enum.Material.Plastic)
		zoneGate(z, zone, i)
		zoneDecor(z, zone, i, rng)
	end
end

----------------------------------------------------------------------
function MapBuilder.Build()
	local map = workspace:FindFirstChild("Map")
	if map then
		map:Destroy()
	end
	map = Instance.new("Folder")
	map.Name = "Map"
	map.Parent = workspace

	-- remove o baseplate padrão, se houver
	local oldBase = workspace:FindFirstChild("Baseplate")
	if oldBase then
		oldBase:Destroy()
	end

	setupLighting()
	buildGround(map)
	buildScenery(map)
	snowfall(map)

	-- Spawn (na praça, de frente para a árvore de Natal)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(0, 0.5, 30)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(255, 255, 255)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = map

	local prompts, sellPad = buildPlaza(map)
	buildZones(map)

	return {
		Map = map,
		Prompts = prompts,
		SellPad = sellPad,
	}
end

return MapBuilder
