--!nocheck
-- Monta o mapa inteiro por código: chão quadriculado, caminhos de terra, praça
-- central com barracas, corredor de zonas de árvores, montanhas em volta e decoração.
-- Assim o jogo funciona direto a partir do código, sem precisar de modelos externos.
--
-- Layout (vista de cima, -Z = norte):
--        [ fim do corredor ]
--   Zona 4 - Jardim Cósmico   (z ≈ -490 .. -390)   (cada zona: 128 de largura)
--   ==== portal 4 ====
--   Zona 3 - Vulcão           (z ≈ -380 .. -280)
--   ==== portal 3 ====
--   Zona 2 - Bosque Nevado    (z ≈ -270 .. -170)
--   ==== portal 2 ====
--   Zona 1 - Floresta Verde   (z ≈ -160 .. -60)
--   ==== portal 1 ====
--   terrenos | PRAÇA + barracas | terrenos   (2 colunas x 2 fileiras, 84x220, x = ±168, z = -6 e 88)
--             2 terrenos no sul (x = ±47, z = 256), virados para a avenida; montanhas dos lados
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
local PLAY_MIN_X, PLAY_MAX_X = -290, 290
local PLAY_MIN_Z, PLAY_MAX_Z = -61, 378
local MAIN_MAX_Z = 146 -- fim das duas colunas de terrenos (estrada sul em 130..146)
local SOUTH_X = 99 -- os 2 terrenos do sul ficam em x -89..89 (entre 146 e 366)
-- colunas de ninhos: x de ±58 a ±150 (corredor da praça em ±48..±58), fileiras
-- separadas por passagens em z 46..56 e 148..158; borda sul em z = 250
local PLOT_IN, PLOT_OUT = 58, 278
local ROW_GAPS = { 36 }
local SOUTH_EDGE = 366
local GATE_ROWS = { -6, 88 } -- z dos portões das colunas de terrenos (Config.PlotPositions)

-- Corredor das zonas
local GATE_DEPTH = 10 -- faixa do portal entre uma zona e outra
local TIER_W = 5 -- largura de cada degrau do penhasco
local TIER_H = { 18, 32, 48 } -- altura base de cada degrau (o 1º não dá para pular)
local BARRIER_H = 400 -- barreiras invisíveis em volta do mapa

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
		gui.MaxDistance = 110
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
	gui.MaxDistance = 40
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
	local cloud = block(parent, "SnowCloud", Vector3.new(520, 1, 900), CFrame.new(0, 130, -150), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, {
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
local TILE = 32

-- Borda escura por dentro de um conjunto de caminhos (como pixel art): junta todos os
-- retângulos numa grade, marca as células da beira e funde em faixas (poucas peças).
-- Onde dois caminhos se encontram não aparece borda, porque a união é contínua.
local function outline(parent, parts, color, cell)
	cell = cell or 1.25
	color = color or Color3.fromRGB(110, 64, 40)
	local rects = {}
	local minX, maxX, minZ, maxZ, top = math.huge, -math.huge, math.huge, -math.huge, -math.huge
	for _, p in ipairs(parts) do
		local cf, sz = p.CFrame, p.Size
		local hx = (math.abs(cf.XVector.X) * sz.X + math.abs(cf.YVector.X) * sz.Y + math.abs(cf.ZVector.X) * sz.Z) / 2
		local hz = (math.abs(cf.XVector.Z) * sz.X + math.abs(cf.YVector.Z) * sz.Y + math.abs(cf.ZVector.Z) * sz.Z) / 2
		local hy = (math.abs(cf.XVector.Y) * sz.X + math.abs(cf.YVector.Y) * sz.Y + math.abs(cf.ZVector.Y) * sz.Z) / 2
		table.insert(rects, { cf.X - hx, cf.X + hx, cf.Z - hz, cf.Z + hz })
		minX, maxX = math.min(minX, cf.X - hx), math.max(maxX, cf.X + hx)
		minZ, maxZ = math.min(minZ, cf.Z - hz), math.max(maxZ, cf.Z + hz)
		top = math.max(top, cf.Y + hy)
	end
	if #rects == 0 then
		return
	end
	local nx = math.ceil((maxX - minX) / cell)
	local nz = math.ceil((maxZ - minZ) / cell)
	local grid = {}
	for _, r in ipairs(rects) do
		local i0 = math.max(0, math.floor((r[1] - minX) / cell + 0.5))
		local i1 = math.min(nx - 1, math.floor((r[2] - minX) / cell - 0.5))
		local j0 = math.max(0, math.floor((r[3] - minZ) / cell + 0.5))
		local j1 = math.min(nz - 1, math.floor((r[4] - minZ) / cell - 0.5))
		for j = j0, j1 do
			local row = grid[j]
			if not row then
				row = {}
				grid[j] = row
			end
			for i = i0, i1 do
				row[i] = true
			end
		end
	end
	local function on(i, j)
		local row = grid[j]
		return row ~= nil and row[i] == true
	end
	-- célula da beira: está no caminho e tem algum vizinho (8 em volta) fora dele
	local function edge(i, j)
		if not on(i, j) then
			return false
		end
		for dj = -1, 1 do
			for di = -1, 1 do
				if not on(i + di, j + dj) then
					return true
				end
			end
		end
		return false
	end
	local open = {} -- [i0 .. ":" .. i1] = faixa aberta { i0, i1, j0, j1 }
	local done = {}
	for j = 0, nz do
		local runs = {}
		local i = 0
		while i < nx do
			if edge(i, j) then
				local i0 = i
				while i + 1 < nx and edge(i + 1, j) do
					i += 1
				end
				runs[i0 .. ":" .. i] = { i0, i }
			end
			i += 1
		end
		for key, run in pairs(open) do
			if runs[key] then
				run[4] = j
				runs[key] = nil
			else
				table.insert(done, run)
				open[key] = nil
			end
		end
		for key, r in pairs(runs) do
			open[key] = { r[1], r[2], j, j }
		end
	end
	for _, run in pairs(open) do
		table.insert(done, run)
	end
	local folder = Instance.new("Folder")
	folder.Name = "PathBorders"
	folder.Parent = parent
	for _, r in ipairs(done) do
		local w = (r[2] - r[1] + 1) * cell
		local d = (r[4] - r[3] + 1) * cell
		local x = minX + r[1] * cell + w / 2
		local z = minZ + r[3] * cell + d / 2
		local b = block(folder, "PathBorder", Vector3.new(w, 0.2, d), CFrame.new(x, top - 0.04, z), color, Enum.Material.SmoothPlastic)
		b.CanQuery = false
		b.CanTouch = false
	end
end
MapBuilder.Outline = outline

local function buildGround(map)
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	ground.Parent = map

	-- base enorme por baixo (vai até as montanhas e além, inclusive o corredor)
	studBlock(ground, "BaseGround", Vector3.new(1000, 2, 1300), CFrame.new(0, -1.05, -130), GRASS_A)

	-- quadrados alternando dois tons de verde na área da praça/ninhos
	local x0, z0 = -304, -80
	for ix = 0, 18 do
		for iz = 0, 14 do
			local color = ((ix + iz) % 2 == 0) and GRASS_A or GRASS_B
			studBlock(ground, "Tile", Vector3.new(TILE, 1, TILE), CFrame.new(x0 + ix * TILE + TILE / 2, -0.5, z0 + iz * TILE + TILE / 2), color)
		end
	end

	-- caminhos de terra (topo em y = 0.15)
	local paths = Instance.new("Folder")
	paths.Name = "Paths"
	paths.Parent = map
	local pathParts = {}
	local function path(x0_, x1_, z0_, z1_)
		local p = rect(paths, "Path", x0_, x1_, z0_, z1_, 0.15, 0.4, DIRT, Enum.Material.Plastic)
		p.TopSurface = Enum.SurfaceType.Studs
		table.insert(pathParts, p)
		return p
	end
	path(-9, 9, 10, 130) -- avenida central larga (praça -> terrenos do sul)
	for _, gz in ipairs(GATE_ROWS) do
		path(-PLOT_IN, PLOT_IN, gz - 8, gz + 8) -- estrada larga de um portão de terreno ao outro
	end
	path(PLAY_MIN_X, PLAY_MAX_X, PLAY_MIN_Z, -48) -- entre praça/terrenos e a entrada do corredor
	path(PLAY_MIN_X, PLAY_MAX_X, 130, MAIN_MAX_Z) -- estrada sul (portões dos terrenos do sul)
	path(PLAY_MIN_X, -PLOT_OUT, -48, 130) -- borda oeste
	path(PLOT_OUT, PLAY_MAX_X, -48, 130) -- borda leste
	path(-SOUTH_X, -89, MAIN_MAX_Z, PLAY_MAX_Z) -- lados e meio dos terrenos do sul
	path(89, SOUTH_X, MAIN_MAX_Z, PLAY_MAX_Z)
	path(-5, 5, MAIN_MAX_Z, SOUTH_EDGE)
	path(-SOUTH_X, SOUTH_X, SOUTH_EDGE, PLAY_MAX_Z) -- borda sul
	for _, s in ipairs({ -1, 1 }) do
		-- corredor entre a praça e a coluna de terrenos (passa na frente de todos os portões)
		path(s * 44, s * PLOT_IN, -48, 130)
		-- passagem entre um terreno e outro
		for _, z in ipairs(ROW_GAPS) do
			path(s * PLOT_IN, s * PLOT_OUT, z, z + 10)
		end
	end

	outline(paths, pathParts)

	-- pedras claras encaixadas nos caminhos em volta dos ninhos (estilo tijolinho)
	local STEP = Color3.fromRGB(222, 224, 230)
	local function stepStone(x, z)
		deco(paths, "PathStone", Vector3.new(2.2, 0.12, 2.2), CFrame.new(x, 0.2, z), STEP, Enum.Material.SmoothPlastic)
	end
	for _, s in ipairs({ -1, 1 }) do
		-- corredor praça <-> ninhos: duas fileiras desencontradas
		local k = 0
		for z = -45, 127, 5 do
			k += 1
			stepStone(s * ((k % 2 == 0) and 51.2 or 54.8), z)
		end
		-- passagens entre os ninhos
		for _, zg in ipairs(ROW_GAPS) do
			for x = PLOT_IN + 3, PLOT_OUT - 3, 6 do
				stepStone(s * x, zg + 5 + (((x // 6) % 2 == 0) and 1.8 or -1.8))
			end
		end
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
		{ minX = -342, maxX = 342, minZ = -120, maxZ = 434, step = 44, size = { 55, 75 }, levels = { 4, 6 }, gap = 170 },
		{ minX = -420, maxX = 420, minZ = -185, maxZ = 510, step = 60, size = { 80, 110 }, levels = { 6, 8 }, gap = 230 },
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

	-- onde ficava a 3ª fileira de terrenos: montanhas dos dois lados dos terrenos do sul
	for _, s in ipairs({ -1, 1 }) do
		for x = 142, 312, 50 do
			for z = 190, 400, 50 do
				local w = rng:NextInteger(58, 74)
				mountain(folder, s * (x + rng:NextNumber(-4, 4)), z + rng:NextNumber(-4, 4), w, rng:NextInteger(58, 74), rng:NextInteger(3, 5), rng)
			end
		end
	end

	-- montanhas dos dois lados do corredor (encostadas nos penhascos)
	for z = PLAY_MIN_Z - 34, north - 40, -44 do
		for _, s in ipairs({ -1, 1 }) do
			local w = rng:NextInteger(50, 66)
			mountain(folder, s * (wallOuter + w / 2 - 8 + rng:NextNumber(0, 6)), z + rng:NextNumber(-6, 6), w, rng:NextInteger(50, 66), rng:NextInteger(5, 7), rng)
		end
	end
	for z = PLAY_MIN_Z - 95, north - 60, -62 do
		for _, s in ipairs({ -1, 1 }) do
			mountain(folder, s * (wallOuter + rng:NextNumber(55, 65)), z + rng:NextNumber(-8, 8), rng:NextInteger(80, 110), rng:NextInteger(80, 110), rng:NextInteger(6, 8), rng)
		end
	end
	-- fundo do corredor (norte)
	for x = -(half + 24), half + 24, 44 do
		mountain(folder, x + rng:NextNumber(-5, 5), north - 50 + rng:NextNumber(-6, 6), rng:NextInteger(55, 75), rng:NextInteger(55, 75), rng:NextInteger(4, 6), rng)
	end
	for x = -(half + 90), half + 90, 66 do
		mountain(folder, x + rng:NextNumber(-6, 6), north - 125 + rng:NextNumber(-8, 8), rng:NextInteger(90, 115), rng:NextInteger(90, 115), rng:NextInteger(6, 7), rng)
	end

	-- pinheiros e pedras entre o caminho de borda e as montanhas
	local function plant(x, z, big)
		if rng:NextNumber() < 0.75 then
			pine(folder, Vector3.new(x, 0, z), rng:NextNumber(1, big and 1.5 or 1.4))
		else
			rock(folder, Vector3.new(x, 0, z), rng:NextNumber(3, 5), rng)
		end
	end
	for _, s in ipairs({ -1, 1 }) do
		for z = PLAY_MIN_Z + 6, MAIN_MAX_Z + 2, 26 do
			plant(s * rng:NextNumber(PLAY_MAX_X + 3, PLAY_MAX_X + 7), z + rng:NextNumber(-5, 5), true)
		end
		for z = MAIN_MAX_Z + 14, PLAY_MAX_Z, 26 do
			plant(s * rng:NextNumber(SOUTH_X + 3, SOUTH_X + 6), z + rng:NextNumber(-5, 5), true)
		end
		for x = SOUTH_X + 12, PLAY_MAX_X, 25 do
			plant(s * (x + rng:NextNumber(-4, 4)), MAIN_MAX_Z + 4)
		end
	end
	for x = -(PLAY_MAX_X - 5), PLAY_MAX_X - 5, 25 do
		-- não planta nada na entrada do corredor
		if math.abs(x) >= wallOuter + 4 then
			plant(x + rng:NextNumber(-5, 5), PLAY_MIN_Z - 5)
		end
	end
	for x = -(SOUTH_X - 5), SOUTH_X - 5, 25 do
		plant(x + rng:NextNumber(-4, 4), PLAY_MAX_Z + 9)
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

-- Enfeites importados no Studio (ReplicatedStorage.DecorMeshes, de assets/models/natal.glb):
-- peças <nome>__Body e <nome>__Glow_<Cor> (as Glow viram neon). Pé em cf, altura pedida.
local GLOW_COLORS = {
	Red = Color3.fromRGB(255, 60, 60),
	Yellow = Color3.fromRGB(255, 210, 60),
	Blue = Color3.fromRGB(80, 160, 255),
	Star = Color3.fromRGB(255, 220, 50),
}
local function decorMesh(parent, prefix, height, cf)
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("DecorMeshes")
	if not folder then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = prefix
	local mn = Vector3.new(math.huge, math.huge, math.huge)
	local mx = -mn
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("BasePart") and string.sub(d.Name, 1, #prefix + 2) == prefix .. "__" then
			local c = d:Clone()
			c.Anchored = true
			local g = string.match(d.Name, "__Glow_(%a+)$")
			if g then
				c.Material = Enum.Material.Neon
				c.Color = GLOW_COLORS[g] or Color3.new(1, 1, 1)
				c.CanCollide = false
				pcall(function()
					c.TextureID = ""
				end)
				-- a SurfaceAppearance do importador cobriria a cor e o neon
				for _, sa in ipairs(c:GetChildren()) do
					if sa:IsA("SurfaceAppearance") then
						sa:Destroy()
					end
				end
			end
			c.Parent = model
			local p, sz = c.CFrame, c.Size
			local ext = Vector3.new(
				0.5 * (math.abs(p.XVector.X) * sz.X + math.abs(p.YVector.X) * sz.Y + math.abs(p.ZVector.X) * sz.Z),
				0.5 * (math.abs(p.XVector.Y) * sz.X + math.abs(p.YVector.Y) * sz.Y + math.abs(p.ZVector.Y) * sz.Z),
				0.5 * (math.abs(p.XVector.Z) * sz.X + math.abs(p.YVector.Z) * sz.Y + math.abs(p.ZVector.Z) * sz.Z)
			)
			mn = mn:Min(p.Position - ext)
			mx = mx:Max(p.Position + ext)
		end
	end
	if #model:GetChildren() == 0 then
		model:Destroy()
		return nil
	end
	model.WorldPivot = CFrame.new((mn.X + mx.X) / 2, mn.Y, (mn.Z + mx.Z) / 2)
	pcall(function()
		model:ScaleTo(height / math.max(0.1, mx.Y - mn.Y))
	end)
	model:PivotTo(cf)
	model.Parent = parent
	return model
end

local function holidayTree(parent, position)
	-- árvore importada (natal_arvore), se existir; senão a de blocos
	local mesh = decorMesh(parent, "natal_arvore", 30, CFrame.new(position))
	if mesh then
		mesh.Name = "ArvoreDaPraca"
		local star = mesh:FindFirstChild("natal_arvore__Glow_Star")
		if star then
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 220, 120)
			light.Range = 24
			light.Brightness = 1.5
			light.Parent = star
		end
		return mesh
	end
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

-- Placar (3 painéis) na borda oeste da praça, entre as passagens para os ninhos,
-- virado para dentro da praça (+X). O LeaderboardService escreve nos painéis.
local function buildLeaderboard(hub)
	local model = Instance.new("Model")
	model.Name = "Leaderboard"
	model.Parent = hub
	local x = -44.6
	local facing = Vector3.new(1, 0, 0)
	local function at(z, y)
		local pos = Vector3.new(x, y, z)
		return CFrame.lookAt(pos, pos + facing)
	end
	local panels = {}
	local defs = {
		{ key = "Strength", z = -40.6, color = Color3.fromRGB(230, 70, 60) },
		{ key = "Speed", z = -33, color = Color3.fromRGB(60, 150, 240) },
		{ key = "Coins", z = -25.4, color = Color3.fromRGB(240, 180, 30) },
	}
	block(model, "LBBase", Vector3.new(3, 1, 23.4), CFrame.new(x - 0.4, 0.9, -33), STONE_DARK, Enum.Material.Slate)
	for _, d in ipairs(defs) do
		block(model, "LBFrame", Vector3.new(7.2, 11.6, 0.8), at(d.z, 7.4) * CFrame.new(0, 0, 0.45), WOOD_DARK, Enum.Material.Wood)
		local panel = block(model, "LBPanel_" .. d.key, Vector3.new(6.6, 11, 0.4), at(d.z, 7.4), d.color:Lerp(Color3.new(0, 0, 0), 0.55), Enum.Material.SmoothPlastic)
		panel:SetAttribute("Accent", d.color)
		panels[d.key] = panel
	end
	for _, z in ipairs({ -44.6, -36.8, -29.2, -21.4 }) do
		block(model, "LBPost", Vector3.new(0.9, 14.6, 0.9), CFrame.new(x + 0.2, 7.7, z), WOOD_DARK, Enum.Material.Wood)
	end
	local header = block(model, "LBHeader", Vector3.new(23.4, 2.6, 0.6), at(-33, 14.6), Color3.fromRGB(255, 205, 60), Enum.Material.SmoothPlastic)
	surfaceText(header, "🏆 MELHORES JOGADORES", Color3.fromRGB(120, 60, 160), Color3.fromRGB(255, 235, 120))
	block(model, "LBRoof", Vector3.new(4.2, 0.8, 25), CFrame.new(x, 16.3, -33), ROOF_RED, Enum.Material.Plastic)
	deco(model, "LBRoofSnow", Vector3.new(4.4, 0.4, 25.2), CFrame.new(x, 16.8, -33), SNOW, Enum.Material.Snow)
	return panels
end

local function buildPlaza(map)
	local hub = Instance.new("Folder")
	hub.Name = "Hub"
	hub.Parent = map

	-- piso de pedra quadriculado 96x60 (topo em y = 0.4): só a árvore e o placar
	local T = 12
	for ix = 0, 7 do
		for iz = 0, 4 do
			local color = ((ix + iz) % 2 == 0) and STONE or STONE_DARK
			block(hub, "PlazaTile", Vector3.new(T, 0.6, T), CFrame.new(-48 + ix * T + T / 2, 0.1, -48 + iz * T + T / 2), color, Enum.Material.Slate)
		end
	end
	-- borda (meio-fio) com aberturas para o corredor, a avenida e as passagens
	local CURB = Color3.fromRGB(235, 235, 240)
	for _, z in ipairs({ -48.5, 12.5 }) do
		rect(hub, "Curb", -49, -10, z - 0.5, z + 0.5, 0.7, 0.8, CURB, Enum.Material.Slate)
		rect(hub, "Curb", 10, 49, z - 0.5, z + 0.5, 0.7, 0.8, CURB, Enum.Material.Slate)
	end
	for _, x in ipairs({ -48.5, 48.5 }) do
		rect(hub, "Curb", x - 0.5, x + 0.5, -49, -15, 0.7, 0.8, CURB, Enum.Material.Slate)
		rect(hub, "Curb", x - 0.5, x + 0.5, 3, 13, 0.7, 0.8, CURB, Enum.Material.Slate)
	end

	holidayTree(hub, Vector3.new(0, 0.4, -20))
	-- bonecos de neve (natal_boneco, importado), olhando para o spawn
	for _, p in ipairs({ { -22, -14 }, { 22, -14 }, { -36, -36 }, { 36, -36 } }) do
		decorMesh(hub, "natal_boneco", 7, CFrame.new(p[1], 0.4, p[2]) * CFrame.Angles(0, math.pi, 0))
	end

	for _, p in ipairs({ { 44, -44 }, { -44, 9 }, { 44, 9 }, { -12, -44 }, { 12, -44 } }) do
		lamp(hub, Vector3.new(p[1], 0.4, p[2]))
	end

	-- barracas espaçadas nos lotes de grama dos dois lados da avenida central,
	-- cada uma com um círculo verde na frente e o nome em cima
	local ROT = CFrame.Angles(0, 0, math.rad(90))
	local PAD_GREEN = Color3.fromRGB(80, 230, 90)
	local function shop(name, x, z, color, title, caption)
		local pos = Vector3.new(x, 0, z)
		local model, counter, sb = stand(hub, name, pos, Vector3.new(0, 0, z), color, title)
		-- lote de grama mais claro com meio-fio, embaixo da barraca
		block(hub, "LotCurb", Vector3.new(28, 0.3, 34), CFrame.new(x, 0.15, z), Color3.fromRGB(150, 110, 75), Enum.Material.Plastic)
		local lot = block(hub, "Lot", Vector3.new(26, 0.32, 32), CFrame.new(x, 0.17, z), GRASS_B, Enum.Material.Plastic)
		lot.TopSurface = Enum.SurfaceType.Studs
		local ring = block(hub, name .. "PadRing", Vector3.new(0.2, 10.6, 10.6), sb * CFrame.new(0, 0.38, -11) * ROT, Color3.fromRGB(40, 150, 50), Enum.Material.SmoothPlastic)
		ring.Shape = Enum.PartType.Cylinder
		local pad = block(hub, name .. "Pad", Vector3.new(0.25, 9.4, 9.4), sb * CFrame.new(0, 0.42, -11) * ROT, PAD_GREEN, Enum.Material.Neon, { CanCollide = false, Transparency = 0.2 })
		pad.Shape = Enum.PartType.Cylinder
		billboard(pad, caption, PAD_GREEN, UDim2.fromOffset(220, 46), Vector3.new(0, 4, 0))
		model.Parent = hub
		return counter, sb, pad
	end
	local sellCounter, _, sellPad = shop("Venda", -32, 40, Color3.fromRGB(255, 180, 30), "💰 VENDER", "VENDER FRUTAS")
	local shopCounter = shop("Loja", 32, 40, Color3.fromRGB(60, 190, 80), "🛒 LOJA", "LOJA DE MACHADOS")
	local giftCounter, giftBase = shop("Presente", -32, 113, Color3.fromRGB(255, 80, 150), "🎁 GRÁTIS!", "PRESENTE GRÁTIS")
	local rebirthCounter = shop("Renascer", 32, 113, Color3.fromRGB(170, 80, 255), "♻️ RENASCER", "RENASCER")

	-- caixa de presente grande em cima do balcão de presentes
	present(hub, giftBase * CFrame.new(0, 5, -2.5), 3, Color3.fromRGB(230, 40, 60), Color3.fromRGB(255, 220, 60))

	local prompts = {
		Shop = prompt(shopCounter, "ShopPrompt", "Abrir Loja", "Loja"),
		Sell = prompt(sellCounter, "SellPrompt", "Vender fruta", "Venda"),
		Rebirth = prompt(rebirthCounter, "RebirthPrompt", "Renascer", "Renascimento"),
		Gift = prompt(giftCounter, "GiftPrompt", "Pegar presente", "Presente grátis"),
	}
	for _, pr in pairs(prompts) do
		pr.MaxActivationDistance = 16
	end

	local flowerColors = { Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 220, 70), Color3.fromRGB(255, 255, 255), Color3.fromRGB(160, 110, 255) }
	local function flowerBed(x, z, long)
		local bed = block(hub, "FlowerBed", long and Vector3.new(4, 1, 14) or Vector3.new(14, 1, 4), CFrame.new(x, 0.5, z), WOOD, Enum.Material.WoodPlanks)
		for k = -2, 2 do
			local off = long and CFrame.new(0, 0.9, k * 2.6) or CFrame.new(k * 2.6, 0.9, 0)
			deco(hub, "Flower", Vector3.new(1.2, 1.2, 1.2), bed.CFrame * off, flowerColors[(k + 3) % #flowerColors + 1], Enum.Material.SmoothPlastic)
		end
	end
	-- canteiros na beira da avenida, entre as barracas
	for _, x in ipairs({ -12, 12 }) do
		flowerBed(x, 66, true)
	end
	for _, z in ipairs({ -42 }) do
		flowerBed(-26, z)
		flowerBed(26, z)
	end

	-- postes dos dois lados da avenida até os terrenos do sul
	for _, z in ipairs({ 24, 50, 102, 124 }) do
		for _, x in ipairs({ -11.5, 11.5 }) do
			lamp(hub, Vector3.new(x, 0.15, z))
		end
	end

	local leaderboard = buildLeaderboard(hub)

	return prompts, sellPad, leaderboard
end

----------------------------------------------------------------------
-- Corredor de zonas de árvores
----------------------------------------------------------------------
-- Tema visual de cada setor (penhascos, portal, faixa e decoração)
local THEMES = {
	{ -- Floresta Verde
		wall = { Color3.fromRGB(165, 115, 75), Color3.fromRGB(140, 95, 60) },
		wallMat = Enum.Material.Plastic,
		cap = Color3.fromRGB(95, 210, 70),
		capMat = Enum.Material.Grass,
		gate = Color3.fromRGB(225, 215, 195),
		gateMat = Enum.Material.Slate,
		accent = Color3.fromRGB(255, 200, 50),
		banner = Color3.fromRGB(50, 150, 60),
		checker = Color3.fromRGB(110, 220, 85),
		edge = Color3.fromRGB(60, 160, 55),
	},
	{ -- Bosque Nevado
		wall = { Color3.fromRGB(170, 195, 220), Color3.fromRGB(140, 168, 200) },
		wallMat = Enum.Material.Slate,
		cap = SNOW,
		capMat = Enum.Material.Snow,
		gate = Color3.fromRGB(200, 225, 245),
		gateMat = Enum.Material.Slate,
		accent = Color3.fromRGB(110, 200, 255),
		banner = Color3.fromRGB(45, 120, 200),
		checker = Color3.fromRGB(215, 232, 250),
		edge = Color3.fromRGB(170, 215, 250),
	},
	{ -- Vulcão
		wall = { Color3.fromRGB(78, 64, 62), Color3.fromRGB(55, 46, 46) },
		wallMat = Enum.Material.Basalt,
		cap = Color3.fromRGB(45, 36, 36),
		capMat = Enum.Material.CrackedLava,
		gate = Color3.fromRGB(65, 52, 52),
		gateMat = Enum.Material.Basalt,
		accent = Color3.fromRGB(255, 120, 20),
		banner = Color3.fromRGB(175, 45, 20),
		checker = Color3.fromRGB(90, 72, 68),
		edge = Color3.fromRGB(255, 100, 0),
	},
	{ -- Jardim Cósmico
		wall = { Color3.fromRGB(90, 58, 150), Color3.fromRGB(68, 42, 120) },
		wallMat = Enum.Material.Slate,
		cap = Color3.fromRGB(170, 100, 240),
		capMat = Enum.Material.SmoothPlastic,
		gate = Color3.fromRGB(115, 82, 180),
		gateMat = Enum.Material.Slate,
		accent = Color3.fromRGB(80, 240, 255),
		banner = Color3.fromRGB(120, 45, 190),
		checker = Color3.fromRGB(105, 70, 165),
		edge = Color3.fromRGB(80, 240, 255),
	},
	{ -- Floresta Ancestral
		wall = { Color3.fromRGB(120, 85, 55), Color3.fromRGB(95, 66, 42) },
		wallMat = Enum.Material.Wood,
		cap = Color3.fromRGB(70, 160, 60),
		capMat = Enum.Material.Grass,
		gate = Color3.fromRGB(150, 145, 130),
		gateMat = Enum.Material.Cobblestone,
		accent = Color3.fromRGB(120, 255, 100),
		banner = Color3.fromRGB(40, 110, 45),
		checker = Color3.fromRGB(85, 170, 70),
		edge = Color3.fromRGB(120, 255, 100),
	},
	{ -- Recife Glacial
		wall = { Color3.fromRGB(150, 205, 235), Color3.fromRGB(110, 175, 215) },
		wallMat = Enum.Material.Ice,
		cap = Color3.fromRGB(240, 250, 255),
		capMat = Enum.Material.Snow,
		gate = Color3.fromRGB(235, 225, 190),
		gateMat = Enum.Material.Sandstone,
		accent = Color3.fromRGB(150, 240, 255),
		banner = Color3.fromRGB(40, 110, 190),
		checker = Color3.fromRGB(235, 225, 185),
		edge = Color3.fromRGB(150, 240, 255),
	},
	{ -- Abismo Estelar
		wall = { Color3.fromRGB(45, 28, 80), Color3.fromRGB(30, 18, 58) },
		wallMat = Enum.Material.Slate,
		cap = Color3.fromRGB(120, 50, 200),
		capMat = Enum.Material.SmoothPlastic,
		gate = Color3.fromRGB(70, 45, 120),
		gateMat = Enum.Material.Slate,
		accent = Color3.fromRGB(190, 90, 255),
		banner = Color3.fromRGB(80, 30, 150),
		checker = Color3.fromRGB(55, 35, 95),
		edge = Color3.fromRGB(190, 90, 255),
	},
	{ -- Terras Infernais
		wall = { Color3.fromRGB(70, 35, 30), Color3.fromRGB(50, 25, 22) },
		wallMat = Enum.Material.Basalt,
		cap = Color3.fromRGB(40, 20, 18),
		capMat = Enum.Material.CrackedLava,
		gate = Color3.fromRGB(60, 35, 30),
		gateMat = Enum.Material.Basalt,
		accent = Color3.fromRGB(255, 60, 10),
		banner = Color3.fromRGB(150, 25, 15),
		checker = Color3.fromRGB(80, 45, 38),
		edge = Color3.fromRGB(255, 70, 10),
	},
}
local function themeOf(index)
	return THEMES[(index - 1) % #THEMES + 1]
end
MapBuilder.Themes = THEMES

-- Força recomendada da zona (Config.ZoneStrength, se existir)
local function zoneStrength(index)
	local t = Config.ZoneStrength
	if type(t) ~= "table" then
		return nil
	end
	local v = t[index]
	if type(v) == "table" then
		v = v.strength or v.required or v[1]
	end
	return tonumber(v)
end

-- Geometria de uma zona: retângulo do chão + faixa do portal ao sul
local function zoneGeo(zone)
	local hx, hz = zone.size.X / 2, zone.size.Z / 2
	return {
		cx = zone.center.X,
		cz = zone.center.Z,
		y = zone.center.Y,
		hx = hx,
		hz = hz,
		south = zone.center.Z + hz, -- borda virada para a praça
		north = zone.center.Z - hz,
		gateZ = zone.center.Z + hz + GATE_DEPTH / 2, -- meio da faixa do portal
	}
end
MapBuilder.ZoneGeometry = zoneGeo

-- Faixa grande do portal com duas linhas de texto (nos dois lados)
local function bannerGui(part, title, subtitle, bg, accent)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "BannerGui"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 20
		gui.LightInfluence = 0
		gui.MaxDistance = 320
		gui.Parent = part
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = bg
		frame.BorderSizePixel = 0
		frame.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 18)
		corner.Parent = frame
		local border = Instance.new("UIStroke")
		border.Thickness = 10
		border.Color = accent
		border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		border.Parent = frame
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(175, 175, 175))
		gradient.Parent = frame

		local titleLabel = Instance.new("TextLabel")
		titleLabel.Name = "Title"
		titleLabel.BackgroundTransparency = 1
		titleLabel.Position = subtitle and UDim2.fromScale(0.04, 0.07) or UDim2.fromScale(0.04, 0.15)
		titleLabel.Size = subtitle and UDim2.fromScale(0.92, 0.52) or UDim2.fromScale(0.92, 0.7)
		titleLabel.Font = Enum.Font.FredokaOne
		titleLabel.TextScaled = true
		titleLabel.TextColor3 = Color3.new(1, 1, 1)
		titleLabel.Text = title
		titleLabel.Parent = frame
		local ts = Instance.new("UIStroke")
		ts.Thickness = 5
		ts.Color = Color3.fromRGB(25, 25, 30)
		ts.Parent = titleLabel

		if subtitle then
			local sub = Instance.new("TextLabel")
			sub.Name = "Subtitle"
			sub.BackgroundTransparency = 1
			sub.Position = UDim2.fromScale(0.1, 0.6)
			sub.Size = UDim2.fromScale(0.8, 0.32)
			sub.Font = Enum.Font.FredokaOne
			sub.TextScaled = true
			sub.TextColor3 = Color3.fromRGB(255, 225, 80)
			sub.Text = subtitle
			sub.Parent = frame
			local ss = Instance.new("UIStroke")
			ss.Thickness = 4
			ss.Color = Color3.fromRGB(25, 25, 30)
			ss.Parent = sub
		end
	end
end

local function torch(parent, cf, flameColor)
	deco(parent, "TorchHolder", Vector3.new(1.2, 2.6, 1.2), cf, WOOD_DARK, Enum.Material.Wood)
	deco(parent, "TorchCup", Vector3.new(1.8, 0.6, 1.8), cf * CFrame.new(0, 1.4, 0), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
	local flame = deco(parent, "Flame", Vector3.new(1.3, 1.6, 1.3), cf * CFrame.new(0, 2.4, 0) * CFrame.Angles(0, math.rad(45), 0), flameColor, Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = flameColor
	light.Range = 16
	light.Brightness = 1.2
	light.Parent = flame
end

-- Portal grande atravessando o corredor na entrada da zona
local function zoneGate(folder, zone, index, th)
	local g = zoneGeo(zone)
	local gate = Instance.new("Model")
	gate.Name = "Gate"
	gate.Parent = folder
	local gz = g.gateZ
	local width = g.hx * 2
	local stoneDark = th.gate:Lerp(Color3.new(0, 0, 0), 0.22)

	-- piso de pedra do portal + faixas de destaque
	block(gate, "GateFloor", Vector3.new(width, 0.6, GATE_DEPTH), CFrame.new(g.cx, g.y + 0.15, gz), th.gate, th.gateMat)
	for _, dz in ipairs({ -3.4, 3.4 }) do
		deco(gate, "GateStripe", Vector3.new(width - 24, 0.12, 1.4), CFrame.new(g.cx, g.y + 0.48, gz + dz), th.accent, Enum.Material.SmoothPlastic)
	end

	-- torres (o vão entre elas fica com ~72 studs)
	for _, s in ipairs({ -1, 1 }) do
		local tx = g.cx + s * (g.hx - 3)
		block(gate, "GateBase", Vector3.new(12.5, 4, 14), CFrame.new(tx, g.y + 2, gz), stoneDark, th.gateMat)
		block(gate, "GateTower", Vector3.new(10, 34, 12), CFrame.new(tx, g.y + 21, gz), th.gate, th.gateMat)
		deco(gate, "GateBand", Vector3.new(10.4, 1.6, 12.4), CFrame.new(tx, g.y + 14, gz), th.accent, Enum.Material.SmoothPlastic)
		block(gate, "GateTop", Vector3.new(12.5, 2, 14), CFrame.new(tx, g.y + 39, gz), stoneDark, th.gateMat)
		-- ameias
		for _, mx in ipairs({ -1, 1 }) do
			for _, mz in ipairs({ -1, 1 }) do
				deco(gate, "Merlon", Vector3.new(3, 3, 3), CFrame.new(tx + mx * 4.6, g.y + 41.5, gz + mz * 5.4), th.gate, th.gateMat)
			end
		end
		-- bandeira
		deco(gate, "FlagPole", Vector3.new(0.5, 10, 0.5), CFrame.new(tx, g.y + 45, gz), WOOD_DARK, Enum.Material.Wood)
		deco(gate, "Flag", Vector3.new(0.3, 4, 6), CFrame.new(tx, g.y + 48, gz + 3.2), th.accent, Enum.Material.SmoothPlastic)
		-- tochas nas duas faces da torre
		for _, fz in ipairs({ -1, 1 }) do
			torch(gate, CFrame.new(tx - s * 2.5, g.y + 9, gz + fz * 6.7), (index == 4) and th.accent or Color3.fromRGB(255, 170, 60))
		end
	end

	-- viga de cima
	block(gate, "GateBeam", Vector3.new(width + 4, 5, 10), CFrame.new(g.cx, g.y + 33.5, gz), th.gate, th.gateMat)
	deco(gate, "GateBeamTrim", Vector3.new(width + 4.4, 1.2, 10.4), CFrame.new(g.cx, g.y + 31.4, gz), th.accent, Enum.Material.SmoothPlastic)
	for k = -3, 3 do
		deco(gate, "Merlon", Vector3.new(3.5, 2.6, 3.5), CFrame.new(g.cx + k * 10, g.y + 37.3, gz), stoneDark, th.gateMat)
	end

	-- faixa com o nome da zona e a força recomendada
	block(gate, "BannerFrame", Vector3.new(60, 15, 1), CFrame.new(g.cx, g.y + 22.5, gz), WOOD_DARK, Enum.Material.Wood, { CanCollide = false })
	local banner = block(gate, "Banner", Vector3.new(57.5, 12.8, 1.4), CFrame.new(g.cx, g.y + 22.5, gz), th.banner, Enum.Material.SmoothPlastic, { CanCollide = false })
	for _, s in ipairs({ -1, 1 }) do
		deco(gate, "Chain", Vector3.new(0.6, 1.2, 0.6), CFrame.new(g.cx + s * 24, g.y + 30.6, gz), Color3.fromRGB(70, 70, 75), Enum.Material.Metal)
	end
	local strength = zoneStrength(index)
	local subtitle = strength and ("💪 " .. Format.Short(strength)) or nil
	bannerGui(banner, ("Zona %d - %s"):format(index, zone.name), subtitle, th.banner, th.accent)
	return gate
end

-- Penhascos em degraus de um lado do corredor (z de zSouth até zNorth)
local function cliffWalls(folder, g, side, zSouth, zNorth, th, index, rng)
	local seg = 22
	local n = math.max(1, math.floor((zSouth - zNorth) / seg + 0.5))
	local len = (zSouth - zNorth) / n
	for k = 0, n - 1 do
		local zc = zSouth - (k + 0.5) * len
		local tops = {}
		for tier = 1, 3 do
			local h = TIER_H[tier] + rng:NextInteger(-1, 3)
			tops[tier] = h
			local xin = g.hx + (tier - 1) * TIER_W
			local cx = g.cx + side * (xin + TIER_W / 2)
			local color = th.wall[(tier + k) % 2 + 1]
			block(folder, "Cliff", Vector3.new(TIER_W, h, len), CFrame.new(cx, g.y + h / 2, zc), color, th.wallMat)
			-- "grama"/neve/cinza por cima, um pouco para fora do degrau
			block(folder, "CliffTop", Vector3.new(TIER_W + 0.6, 1.2, len), CFrame.new(cx - side * 0.3, g.y + h + 0.6, zc), th.cap, th.capMat)
		end

		-- detalhes na face de dentro do primeiro degrau
		local faceX = g.cx + side * (g.hx - 0.15)
		local dz = rng:NextNumber(-len * 0.3, len * 0.3)
		if index == 1 then
			if k % 2 == 0 then
				local vh = rng:NextNumber(4, 8)
				deco(folder, "Vine", Vector3.new(0.4, vh, 2.2), CFrame.new(faceX, g.y + tops[1] - vh / 2 + 0.6, zc + dz), Color3.fromRGB(70, 180, 60), Enum.Material.Grass)
			end
		elseif index == 2 then
			for c = -1, 1 do
				local ih = rng:NextNumber(1.5, 3)
				deco(folder, "Icicle", Vector3.new(0.8, ih, 0.8), CFrame.new(faceX - side * 0.3, g.y + tops[1] - ih / 2, zc + c * len * 0.3), Color3.fromRGB(180, 225, 255), Enum.Material.Ice)
			end
		elseif index == 3 then
			if k % 2 == 1 then
				local fall = deco(folder, "LavaFall", Vector3.new(0.5, tops[1], 3), CFrame.new(faceX, g.y + tops[1] / 2, zc + dz), Color3.fromRGB(255, 110, 10), Enum.Material.Neon)
				deco(folder, "LavaPool", Vector3.new(3, 0.3, 5), CFrame.new(faceX - side * 1.6, g.y + 0.5, zc + dz), Color3.fromRGB(255, 140, 20), Enum.Material.Neon)
				if k % 4 == 1 then
					local light = Instance.new("PointLight")
					light.Color = Color3.fromRGB(255, 120, 40)
					light.Range = 14
					light.Brightness = 1
					light.Parent = fall
				end
			end
		else
			deco(folder, "NeonTrim", Vector3.new(0.3, 0.5, len), CFrame.new(faceX, g.y + tops[1] - 0.8, zc), th.accent, Enum.Material.Neon)
		end

		-- decoração em cima do último degrau
		local topX = g.cx + side * (g.hx + 2.5 * TIER_W)
		local topY = g.y + tops[3] + 1.2
		local p = Vector3.new(topX, topY, zc + rng:NextNumber(-4, 4))
		if index == 1 then
			deco(folder, "TreeTrunk", Vector3.new(1.4, 4, 1.4), CFrame.new(p + Vector3.new(0, 2, 0)), WOOD_DARK, Enum.Material.Wood)
			deco(folder, "TreeLeaves", Vector3.new(6, 4.5, 6), CFrame.new(p + Vector3.new(0, 6, 0)), Color3.fromRGB(55, 170, 55), Enum.Material.Plastic)
			deco(folder, "TreeLeaves", Vector3.new(4, 2.5, 4), CFrame.new(p + Vector3.new(0, 9.3, 0)), Color3.fromRGB(110, 215, 75), Enum.Material.Plastic)
		elseif index == 2 then
			deco(folder, "TreeTrunk", Vector3.new(1.4, 3, 1.4), CFrame.new(p + Vector3.new(0, 1.5, 0)), WOOD_DARK, Enum.Material.Wood)
			deco(folder, "Needles", Vector3.new(7, 3, 7), CFrame.new(p + Vector3.new(0, 4, 0)), Color3.fromRGB(40, 120, 80), Enum.Material.Plastic)
			deco(folder, "Needles", Vector3.new(4.5, 3, 4.5), CFrame.new(p + Vector3.new(0, 7, 0)), Color3.fromRGB(45, 135, 85), Enum.Material.Plastic)
			deco(folder, "Snow", Vector3.new(3, 1, 3), CFrame.new(p + Vector3.new(0, 9, 0)), SNOW, Enum.Material.Snow)
		elseif index == 3 then
			deco(folder, "VentRim", Vector3.new(5, 1.6, 5), CFrame.new(p + Vector3.new(0, 0.8, 0)), Color3.fromRGB(40, 32, 32), Enum.Material.Basalt)
			deco(folder, "VentLava", Vector3.new(3.4, 0.4, 3.4), CFrame.new(p + Vector3.new(0, 1.5, 0)), Color3.fromRGB(255, 120, 20), Enum.Material.Neon)
		else
			local h = rng:NextNumber(5, 9)
			deco(folder, "Crystal", Vector3.new(2, h, 2), CFrame.new(p + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(side * 12)), th.accent, Enum.Material.Neon)
			deco(folder, "Crystal", Vector3.new(1.4, h * 0.6, 1.4), CFrame.new(p + Vector3.new(0, h * 0.3, 2)) * CFrame.Angles(math.rad(20), 0, 0), Color3.fromRGB(255, 120, 230), Enum.Material.Neon)
		end
		-- arbustos/pedras no degrau do meio
		if k % 2 == 0 then
			local mx = g.cx + side * (g.hx + 1.5 * TIER_W)
			local my = g.y + tops[2] + 1.2
			local c = (index == 3) and Color3.fromRGB(70, 60, 58) or ((index == 2) and SNOW or th.cap:Lerp(Color3.new(0, 0, 0), 0.15))
			deco(folder, "Bump", Vector3.new(3.4, 2.2, 3.4), CFrame.new(mx, my + 1.1, zc - len * 0.25) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 90)), 0), c, (index == 2) and Enum.Material.Snow or Enum.Material.Plastic)
		end
	end
end

-- Itens de decoração na beira do chão de cada zona
local function edgeProp(folder, p, index, k, rng)
	local up = function(y)
		return p + Vector3.new(0, y, 0)
	end
	local spin = CFrame.Angles(0, math.rad(rng:NextInteger(0, 90)), 0)
	local kind = k % 4
	if index == 1 then
		if kind == 0 then
			deco(folder, "Bush", Vector3.new(4.6, 2.8, 4.6), CFrame.new(up(1.4)) * spin, Color3.fromRGB(55, 165, 55), Enum.Material.Grass)
			deco(folder, "Bush", Vector3.new(3, 2, 3), CFrame.new(up(3.2) + Vector3.new(0.6, 0, 0.4)) * spin, Color3.fromRGB(100, 210, 70), Enum.Material.Grass)
			deco(folder, "Berry", Vector3.new(0.8, 0.8, 0.8), CFrame.new(up(2.4) + Vector3.new(-1.6, 0, 1.8)), Color3.fromRGB(230, 40, 50), Enum.Material.SmoothPlastic)
		elseif kind == 1 then
			deco(folder, "MushStem", Vector3.new(1, 2, 1), CFrame.new(up(1)), Color3.fromRGB(245, 235, 215), Enum.Material.SmoothPlastic)
			deco(folder, "MushCap", Vector3.new(3.4, 1.3, 3.4), CFrame.new(up(2.6)), Color3.fromRGB(225, 45, 45), Enum.Material.SmoothPlastic)
			deco(folder, "MushDot", Vector3.new(0.9, 0.3, 0.9), CFrame.new(up(3.3) + Vector3.new(0.6, 0, -0.5)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
		elseif kind == 2 then
			deco(folder, "Crate", Vector3.new(3.2, 3.2, 3.2), CFrame.new(up(1.6)) * spin, WOOD, Enum.Material.WoodPlanks)
			deco(folder, "CrateBand", Vector3.new(3.4, 0.5, 3.4), CFrame.new(up(1.6)) * spin, WOOD_DARK, Enum.Material.Wood)
		else
			local colors = { Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 230, 70), Color3.fromRGB(255, 255, 255) }
			for f = 1, 3 do
				deco(folder, "Flower", Vector3.new(0.9, 0.9, 0.9), CFrame.new(up(0.6) + Vector3.new(f * 1.3 - 2.6, 0, (f % 2) * 1.2)), colors[f], Enum.Material.SmoothPlastic)
			end
		end
	elseif index == 2 then
		if kind == 0 then
			deco(folder, "Snowman", Vector3.new(3.4, 3.4, 3.4), CFrame.new(up(1.7)), SNOW, Enum.Material.Snow)
			deco(folder, "Snowman", Vector3.new(2.4, 2.4, 2.4), CFrame.new(up(4.6)), SNOW, Enum.Material.Snow)
			deco(folder, "Nose", Vector3.new(0.4, 0.4, 1.2), CFrame.new(up(4.6) + Vector3.new(0, 0, 1.6)), Color3.fromRGB(255, 140, 30), Enum.Material.SmoothPlastic)
			deco(folder, "Hat", Vector3.new(2, 1.4, 2), CFrame.new(up(6.5)), Color3.fromRGB(30, 30, 35), Enum.Material.SmoothPlastic)
		elseif kind == 1 then
			deco(folder, "Ice", Vector3.new(3, 2.6, 3), CFrame.new(up(1.3)) * spin, Color3.fromRGB(170, 220, 255), Enum.Material.Ice)
			deco(folder, "Ice", Vector3.new(1.8, 1.6, 1.8), CFrame.new(up(3.2)) * spin, Color3.fromRGB(200, 235, 255), Enum.Material.Ice)
		elseif kind == 2 then
			present(folder, CFrame.new(p) * spin, 2.4, Color3.fromRGB(60, 140, 255), Color3.new(1, 1, 1))
		else
			deco(folder, "SnowPile", Vector3.new(5, 1.4, 4), CFrame.new(up(0.7)) * spin, SNOW, Enum.Material.Snow)
			deco(folder, "SnowPile", Vector3.new(3, 1, 2.6), CFrame.new(up(1.8)) * spin, SNOW, Enum.Material.Snow)
		end
	elseif index == 3 then
		if kind == 0 then
			deco(folder, "LavaRim", Vector3.new(7, 0.4, 7), CFrame.new(up(0.2)), Color3.fromRGB(40, 32, 32), Enum.Material.Basalt)
			local lava = deco(folder, "LavaPool", Vector3.new(5, 0.5, 5), CFrame.new(up(0.3)), Color3.fromRGB(255, 100, 0), Enum.Material.Neon)
			if k % 8 == 0 then
				local glow = Instance.new("PointLight")
				glow.Color = Color3.fromRGB(255, 120, 40)
				glow.Range = 12
				glow.Brightness = 1
				glow.Parent = lava
			end
		elseif kind == 1 then
			local h = rng:NextInteger(4, 8)
			deco(folder, "Spire", Vector3.new(2.5, h, 2.5), CFrame.new(up(h / 2)) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(50, 40, 40), Enum.Material.Basalt)
			deco(folder, "SpireTop", Vector3.new(1.4, 1.4, 1.4), CFrame.new(up(h + 0.5)) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(255, 110, 20), Enum.Material.Neon)
		elseif kind == 2 then
			deco(folder, "Rock", Vector3.new(4, 2.6, 3.6), CFrame.new(up(1.3)) * spin, Color3.fromRGB(60, 50, 50), Enum.Material.Basalt)
			deco(folder, "Ember", Vector3.new(1, 1, 1), CFrame.new(up(2.8)) * spin, Color3.fromRGB(255, 170, 40), Enum.Material.Neon)
		else
			deco(folder, "Crate", Vector3.new(3.2, 3.2, 3.2), CFrame.new(up(1.6)) * spin, Color3.fromRGB(35, 30, 35), Enum.Material.Slate)
			deco(folder, "CrateBand", Vector3.new(3.4, 0.5, 3.4), CFrame.new(up(1.6)) * spin, Color3.fromRGB(255, 110, 20), Enum.Material.Neon)
		end
	else
		local crystalColors = { Color3.fromRGB(120, 230, 255), Color3.fromRGB(220, 120, 255), Color3.fromRGB(255, 140, 230) }
		if kind == 0 or kind == 2 then
			local h = rng:NextInteger(3, 7)
			local col = crystalColors[k % #crystalColors + 1]
			deco(folder, "Crystal", Vector3.new(1.6, h, 1.6), CFrame.new(up(h / 2)) * CFrame.Angles(math.rad(rng:NextInteger(-15, 15)), 0, math.rad(rng:NextInteger(-15, 15))), col, Enum.Material.Neon)
			deco(folder, "Crystal", Vector3.new(1, h * 0.6, 1), CFrame.new(up(h * 0.3) + Vector3.new(1.2, 0, 0.6)) * CFrame.Angles(0, 0, math.rad(-25)), col, Enum.Material.Glass)
		elseif kind == 1 then
			deco(folder, "MushStem", Vector3.new(1, 2.4, 1), CFrame.new(up(1.2)), Color3.fromRGB(220, 210, 255), Enum.Material.SmoothPlastic)
			deco(folder, "MushCap", Vector3.new(3.6, 1.2, 3.6), CFrame.new(up(2.9)), Color3.fromRGB(80, 240, 255), Enum.Material.Neon)
		else
			deco(folder, "Pedestal", Vector3.new(2.4, 2.4, 2.4), CFrame.new(up(1.2)), Color3.fromRGB(60, 40, 100), Enum.Material.Slate)
			local orb = deco(folder, "Orb", Vector3.new(1.8, 1.8, 1.8), CFrame.new(up(3.6)), Color3.fromRGB(255, 120, 230), Enum.Material.Neon)
			orb.Shape = Enum.PartType.Ball
		end
	end
end

local function buildZoneSection(zonesFolder, zone, index, rng)
	local th = themeOf(index)
	local g = zoneGeo(zone)
	local z = Instance.new("Folder")
	z.Name = "Zone" .. index
	z.Parent = zonesFolder

	-- chão da zona (o BossService procura peças chamadas "Ground")
	local ground = block(z, "Ground", Vector3.new(g.hx * 2, 0.6, g.hz * 2), CFrame.new(zone.center + Vector3.new(0, 0.1, 0)), zone.ground, zone.groundMaterial)
	ground.TopSurface = Enum.SurfaceType.Studs
	-- xadrez de um tom mais claro por cima (só decorativo)
	local nx = math.max(1, math.floor(g.hx * 2 / 11))
	local nz = math.max(1, math.floor(g.hz * 2 / 11))
	local tx, tz = g.hx * 2 / nx, g.hz * 2 / nz
	for ix = 0, nx - 1 do
		for iz = 0, nz - 1 do
			if (ix + iz) % 2 == 0 then
				local px = g.cx - g.hx + (ix + 0.5) * tx
				local pz = g.north + (iz + 0.5) * tz
				deco(z, "Checker", Vector3.new(tx, 0.1, tz), CFrame.new(px, g.y + 0.45, pz), th.checker, zone.groundMaterial)
			end
		end
	end
	-- faixa colorida na beira, junto dos penhascos
	for _, s in ipairs({ -1, 1 }) do
		deco(z, "Edge", Vector3.new(2.4, 0.16, g.hz * 2), CFrame.new(g.cx + s * (g.hx - 1.2), g.y + 0.5, g.cz), th.edge, (index >= 3) and Enum.Material.Neon or Enum.Material.SmoothPlastic)
	end

	-- portal na entrada (lado da praça)
	zoneGate(z, zone, index, th)

	-- penhascos dos dois lados (cobrem a zona + a faixa do portal)
	local walls = Instance.new("Folder")
	walls.Name = "Walls"
	walls.Parent = z
	for _, s in ipairs({ -1, 1 }) do
		cliffWalls(walls, g, s, g.south + GATE_DEPTH, g.north, th, index, rng)
	end

	-- decoração na beira do chão
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = z
	local k = 0
	for pz = g.south - 7, g.north + 6, -11 do
		for _, s in ipairs({ -1, 1 }) do
			k += 1
			local p = Vector3.new(g.cx + s * (g.hx - 5 + rng:NextNumber(-1, 1)), g.y + 0.4, pz + rng:NextNumber(-2, 2))
			edgeProp(decor, p, index, k + (s > 0 and 1 or 0), rng)
		end
	end
	return z
end

-- Parede do fim do corredor (depois da última zona)
local function corridorEnd(zonesFolder, zone, rng)
	local th = themeOf(#Config.Zones)
	local g = zoneGeo(zone)
	local m = Instance.new("Folder")
	m.Name = "CorridorEnd"
	m.Parent = zonesFolder
	local width = g.hx * 2 + TIER_W * 6
	for tier = 1, 3 do
		local h = TIER_H[tier] + 2
		local zc = g.north - (tier - 0.5) * TIER_W
		block(m, "Cliff", Vector3.new(width, h, TIER_W), CFrame.new(g.cx, g.y + h / 2, zc), th.wall[tier % 2 + 1], th.wallMat)
		block(m, "CliffTop", Vector3.new(width, 1.2, TIER_W + 0.6), CFrame.new(g.cx, g.y + h + 0.6, zc + 0.3), th.cap, th.capMat)
	end
	local sign = block(m, "Sign", Vector3.new(34, 6, 0.6), CFrame.new(g.cx, g.y + 6.5, g.north - 0.35), th.banner, Enum.Material.SmoothPlastic, { CanCollide = false })
	surfaceText(sign, "🚧 Novas zonas em breve!", th.banner)
	for _, s in ipairs({ -1, 1 }) do
		local h = rng:NextNumber(8, 12)
		deco(m, "Crystal", Vector3.new(2.6, h, 2.6), CFrame.new(g.cx + s * 24, g.y + h / 2, g.north + 3) * CFrame.Angles(0, 0, math.rad(s * 10)), th.accent, Enum.Material.Neon)
	end
end

local function buildZones(map)
	local zonesFolder = Instance.new("Folder")
	zonesFolder.Name = "Zones"
	zonesFolder.Parent = map
	local rng = Random.new(11)
	local northMost
	for i, zone in ipairs(Config.Zones) do
		buildZoneSection(zonesFolder, zone, i, rng)
		if not northMost or zone.center.Z - zone.size.Z / 2 < northMost.center.Z - northMost.size.Z / 2 then
			northMost = zone
		end
	end
	if northMost then
		corridorEnd(zonesFolder, northMost, rng)
	end
	-- neve caindo nas zonas geladas (material Snow/Ice ou tema de gelo)
	for i, zone in ipairs(Config.Zones) do
		if zone.groundMaterial == Enum.Material.Snow or zone.name == "Recife Glacial" then
			local sky = Instance.new("Part")
			sky.Name = "SnowSky"
			sky.Anchored, sky.CanCollide, sky.CanQuery, sky.CanTouch = true, false, false, false
			sky.Transparency = 1
			sky.Size = Vector3.new(zone.size.X, 1, zone.size.Z)
			sky.CFrame = CFrame.new(zone.center + Vector3.new(0, 60, 0))
			sky.Parent = zonesFolder
			local e = Instance.new("ParticleEmitter")
			e.Name = "Snow"
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Color = ColorSequence.new(Color3.new(1, 1, 1))
			e.LightEmission = 0.4
			e.Size = NumberSequence.new(0.35)
			e.Lifetime = NumberRange.new(10, 14)
			e.Rate = 60
			e.Speed = NumberRange.new(4, 6)
			e.EmissionDirection = Enum.NormalId.Bottom
			e.SpreadAngle = Vector2.new(15, 15)
			e.Acceleration = Vector3.new(1.5, 0, 0)
			e.RotSpeed = NumberRange.new(-60, 60)
			e.Parent = sky
		end
	end
end

----------------------------------------------------------------------
-- Textura de quadradinhos (estilo pixel) por cima das peças grandes do mapa.
-- A imagem é semitransparente, então funciona sobre qualquer cor.
local PIXEL_SKIP = {
	[Enum.Material.Neon] = true,
	[Enum.Material.Glass] = true,
	[Enum.Material.ForceField] = true,
	[Enum.Material.Metal] = true,
}
local TEX_BY_NAME = {
	Path = "tiles", Curb = "tiles", TrainingDirt = "tiles", TrainingDirtRim = "tiles", Step = "tiles",
	Floor = "ornate", Pad = "ornate", NestApron = "ornate", TileBorder = "ornate", PadBorder = "ornate",
	Cliff = "bricks", Rock = "bricks",
	Tile = "grass", BaseGround = "grass", Ground = "grass", CliffTop = "grass", PenFloor = "grass",
}
-- escolhe a textura de cada peça: pelo nome, depois pelo material
local function textureFor(p, Config)
	local kind = TEX_BY_NAME[p.Name]
	if not kind and (p.Material == Enum.Material.Grass) then
		kind = "grass"
	end
	if not kind and (string.find(p.Name, "Mountain", 1, true) or p.Material == Enum.Material.Slate or p.Material == Enum.Material.Basalt) then
		kind = "bricks"
	end
	local t = kind and Config.Textures and Config.Textures[kind]
	if t and t.id ~= "" then
		return t.id, t.studs
	end
	return Config.PixelTextureId, Config.PixelTextureStuds or 12
end

local function pixelTextures(root)
	local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
	local faces = { Enum.NormalId.Top, Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }
	local count = 0
	for _, p in ipairs(root:GetDescendants()) do
		if count > 8000 then
			break
		end
		if p:IsA("Part") and p.Shape == Enum.PartType.Block and p.Transparency < 0.5 and not PIXEL_SKIP[p.Material] then
			local sz = p.Size
			local big = math.max(sz.X, sz.Z) >= 3
			local id, studs = textureFor(p, Config)
			if big and sz.Y >= 0.1 and id and id ~= "" and not p:FindFirstChild("Pixel") then
				for i, face in ipairs(faces) do
					-- laterais só em peças altas
					if i == 1 or sz.Y >= 2 then
						local t = Instance.new("Texture")
						t.Name = "Pixel"
						t.Texture = id
						t.Face = face
						t.StudsPerTileU = studs
						t.StudsPerTileV = studs
						t.Parent = p
						count += 1
					end
				end
			end
		end
	end
end
MapBuilder.PixelTextures = pixelTextures

-- Barreiras invisíveis em volta de toda a área jogável (ninguém pula para fora)
local function barrier(folder, x1, z1, x2, z2)
	local a, b = Vector3.new(x1, 0, z1), Vector3.new(x2, 0, z2)
	local len = (b - a).Magnitude
	if len < 0.5 then
		return
	end
	local mid = (a + b) / 2 + Vector3.new(0, BARRIER_H / 2 - 10, 0)
	local p = block(folder, "InvisibleBarrier", Vector3.new(2, BARRIER_H, len + 2), CFrame.lookAt(mid, mid + (b - a)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	p.Transparency = 1
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

local function buildBarriers(map)
	local folder = Instance.new("Folder")
	folder.Name = "InvisibleBarriers"
	folder.Parent = map
	local E = PLAY_MAX_X + 10 -- lado de fora dos pinheiros da borda
	local SX = SOUTH_X + 9
	local SZ = PLAY_MAX_Z + 13
	local NZ = PLAY_MIN_Z - 9
	local zones = Config.Zones
	local first = zones[1]
	local fx = first.size.X / 2
	local entry = first.center.Z + first.size.Z / 2 + GATE_DEPTH -- onde começam os penhascos do corredor
	for _, s in ipairs({ -1, 1 }) do
		-- praça e terrenos
		barrier(folder, s * fx, NZ, s * E, NZ)
		barrier(folder, s * E, NZ, s * E, MAIN_MAX_Z + 10)
		barrier(folder, s * E, MAIN_MAX_Z + 10, s * SX, MAIN_MAX_Z + 10)
		barrier(folder, s * SX, MAIN_MAX_Z + 10, s * SX, SZ)
		barrier(folder, s * fx, NZ, s * fx, entry)
		-- corredor: paredes no pé dos penhascos de cada zona, e degraus onde a largura muda
		for i, zone in ipairs(zones) do
			local hx = zone.size.X / 2
			local zSouth = zone.center.Z + zone.size.Z / 2 + GATE_DEPTH
			local zNorth = zone.center.Z - zone.size.Z / 2
			barrier(folder, s * hx, zSouth, s * hx, zNorth)
			local nextZone = zones[i + 1]
			if nextZone and nextZone.size.X ~= zone.size.X then
				barrier(folder, s * hx, zNorth, s * nextZone.size.X / 2, zNorth)
			end
		end
	end
	barrier(folder, -SX, SZ, SX, SZ)
	local last = zones[#zones]
	local lz = last.center.Z - last.size.Z / 2
	barrier(folder, -last.size.X / 2, lz, last.size.X / 2, lz)
	-- teto invisível bem alto
	local ceil = block(folder, "InvisibleCeiling", Vector3.new(E * 2 + 40, 2, SZ - lz + 40), CFrame.new(0, BARRIER_H - 10, (SZ + lz) / 2), Color3.new(1, 1, 1))
	ceil.Transparency = 1
	ceil.CanQuery = false
	ceil.CanTouch = false
	ceil.CastShadow = false
end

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
	spawn.CFrame = CFrame.new(0, 0.5, 2)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(255, 255, 255)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = map

	local prompts, sellPad, leaderboard = buildPlaza(map)
	buildZones(map)
	pixelTextures(map)
	buildBarriers(map)

	return {
		Map = map,
		Prompts = prompts,
		SellPad = sellPad,
		Leaderboard = leaderboard, -- { Strength = Part, Speed = Part, Coins = Part } (frente = +X)
	}
end

return MapBuilder
