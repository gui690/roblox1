--!nocheck
-- Monta o mapa inteiro por código: chão, zonas, praça central com lojas e decoração.
-- Assim o jogo funciona direto a partir do código, sem precisar de modelos externos.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local MapBuilder = {}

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

local function surfaceText(part, text, bg, fg)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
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
	gui.Size = size or UDim2.fromOffset(260, 70)
	gui.StudsOffset = offset or Vector3.new(0, 6, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 150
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

-- Barraca com balcão, telhado listrado e placa.
local function stand(parent, name, position, color, title)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	local base = CFrame.new(position)
	local counter = block(model, "Counter", Vector3.new(12, 4, 5), base * CFrame.new(0, 2, 0), Color3.fromRGB(150, 100, 60), Enum.Material.WoodPlanks)
	for _, x in ipairs({ -5.5, 5.5 }) do
		block(model, "Pole", Vector3.new(0.8, 10, 0.8), base * CFrame.new(x, 5, 2), Color3.fromRGB(110, 75, 45), Enum.Material.Wood)
	end
	for i = -3, 2 do
		block(model, "Roof", Vector3.new(2.2, 0.8, 7), base * CFrame.new(i * 2.2 + 1.1, 10.4, 0.5) * CFrame.Angles(math.rad(-12), 0, 0), (i % 2 == 0) and color or Color3.new(1, 1, 1))
	end
	local sign = block(model, "Sign", Vector3.new(11, 3, 0.4), base * CFrame.new(0, 12.6, -1), color)
	surfaceText(sign, title, color)
	model.PrimaryPart = counter
	return model, counter
end

local function holidayTree(parent, position)
	local model = Instance.new("Model")
	model.Name = "ArvoreDaPraca"
	model.Parent = parent
	local base = CFrame.new(position)
	block(model, "Trunk", Vector3.new(3, 4, 3), base * CFrame.new(0, 2, 0), Color3.fromRGB(110, 70, 40), Enum.Material.Wood)
	local layers = { { 14, 4 }, { 11, 4 }, { 8, 4 }, { 5, 3 } }
	local y = 4
	local lightColors = { Color3.fromRGB(255, 60, 60), Color3.fromRGB(255, 220, 60), Color3.fromRGB(80, 160, 255), Color3.fromRGB(120, 255, 120) }
	for i, layer in ipairs(layers) do
		local w, h = layer[1], layer[2]
		block(model, "Leaves", Vector3.new(w, h, w), base * CFrame.new(0, y + h / 2, 0), Color3.fromRGB(40, 140 + i * 10, 60), Enum.Material.Grass)
		for j = 1, 4 do
			local a = math.rad(j * 90 + i * 30)
			local r = w / 2 + 0.2
			local bulb = block(model, "Light", Vector3.new(0.8, 0.8, 0.8), base * CFrame.new(math.cos(a) * r, y + 1, math.sin(a) * r), lightColors[(i + j) % 4 + 1], Enum.Material.Neon, { CanCollide = false })
			bulb.Shape = Enum.PartType.Ball
		end
		y += h
	end
	local star = block(model, "Star", Vector3.new(2.4, 2.4, 0.8), base * CFrame.new(0, y + 1.4, 0) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 220, 50), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 220, 120)
	light.Range = 20
	light.Parent = star
	return model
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

	-- Iluminação
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.5
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 140, 150)
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.25
		atmosphere.Haze = 0.5
		atmosphere.Color = Color3.fromRGB(200, 225, 255)
		atmosphere.Parent = Lighting
	end

	-- Chão
	block(map, "Ground", Vector3.new(700, 2, 700), CFrame.new(0, -1, -40), Color3.fromRGB(110, 200, 90), Enum.Material.Grass)
	-- caminho da praça até as zonas e os ninhos
	block(map, "Path", Vector3.new(14, 0.2, 190), CFrame.new(0, 0.1, -40), Color3.fromRGB(220, 200, 150), Enum.Material.Sand)
	block(map, "PlotPath", Vector3.new(300, 0.2, 10), CFrame.new(0, 0.1, 48), Color3.fromRGB(220, 200, 150), Enum.Material.Sand)

	-- Spawn
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(0, 0.5, 5)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(255, 255, 255)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Parent = map

	-- Praça
	local hub = Instance.new("Folder")
	hub.Name = "Hub"
	hub.Parent = map
	block(hub, "Plaza", Vector3.new(80, 0.4, 56), CFrame.new(0, 0.2, 2), Color3.fromRGB(200, 200, 205), Enum.Material.Cobblestone)
	holidayTree(hub, Vector3.new(0, 0.4, -14))

	local _, shopCounter = stand(hub, "Loja", Vector3.new(26, 0.4, 14), Color3.fromRGB(60, 190, 80), "🛒 LOJA")
	local _, sellCounter = stand(hub, "Venda", Vector3.new(-26, 0.4, 14), Color3.fromRGB(255, 180, 30), "💰 VENDER")
	local _, rebirthCounter = stand(hub, "Renascer", Vector3.new(26, 0.4, -12), Color3.fromRGB(170, 80, 255), "♻️ RENASCER")
	local _, giftCounter = stand(hub, "Presente", Vector3.new(-26, 0.4, -12), Color3.fromRGB(255, 80, 150), "🎁 GRÁTIS!")

	-- caixa de presente decorativa
	local gift = block(hub, "GiftBox", Vector3.new(4, 4, 4), CFrame.new(-26, 6.4, -12), Color3.fromRGB(230, 40, 60))
	block(hub, "RibbonA", Vector3.new(4.1, 4.1, 0.8), gift.CFrame, Color3.fromRGB(255, 220, 60), Enum.Material.SmoothPlastic, { CanCollide = false })
	block(hub, "RibbonB", Vector3.new(0.8, 4.1, 4.1), gift.CFrame, Color3.fromRGB(255, 220, 60), Enum.Material.SmoothPlastic, { CanCollide = false })

	local prompts = {
		Shop = prompt(shopCounter, "ShopPrompt", "Abrir Loja", "Loja"),
		Sell = prompt(sellCounter, "SellPrompt", "Vender fruta", "Venda"),
		Rebirth = prompt(rebirthCounter, "RebirthPrompt", "Renascer", "Renascimento"),
		Gift = prompt(giftCounter, "GiftPrompt", "Pegar presente", "Presente grátis"),
	}
	local sellPad = block(hub, "SellPad", Vector3.new(14, 0.3, 8), CFrame.new(-26, 0.55, 21), Color3.fromRGB(255, 210, 80), Enum.Material.Neon, { CanCollide = false, Transparency = 0.3 })

	-- Zonas de árvores
	local zonesFolder = Instance.new("Folder")
	zonesFolder.Name = "Zones"
	zonesFolder.Parent = map
	for i, zone in ipairs(Config.Zones) do
		local z = Instance.new("Folder")
		z.Name = "Zone" .. i
		z.Parent = zonesFolder
		block(z, "Ground", Vector3.new(zone.size.X, 0.4, zone.size.Z), CFrame.new(zone.center + Vector3.new(0, 0.2, 0)), zone.ground, zone.groundMaterial)
		local signPost = block(z, "SignPost", Vector3.new(0.8, 8, 0.8), CFrame.new(zone.center + Vector3.new(0, 4, zone.size.Z / 2 - 2)), Color3.fromRGB(110, 75, 45), Enum.Material.Wood)
		local board = block(z, "Sign", Vector3.new(14, 4, 0.5), signPost.CFrame * CFrame.new(0, 4, 0), zone.ground:Lerp(Color3.new(0, 0, 0), 0.25))
		local priceText = zone.price > 0 and ("$" .. tostring(zone.price)) or "GRÁTIS"
		surfaceText(board, zone.name .. "\n" .. priceText, board.Color)
		-- decoração por tema
		if i == 2 then
			for _ = 1, 10 do
				local p = zone.center + Vector3.new(math.random(-40, 40), 0, math.random(-40, 40))
				block(z, "Snowman", Vector3.new(3, 3, 3), CFrame.new(p + Vector3.new(0, 1.9, 0)), Color3.new(1, 1, 1), Enum.Material.Snow, { Shape = Enum.PartType.Ball, CanCollide = false })
			end
		elseif i == 3 then
			for _ = 1, 8 do
				local p = zone.center + Vector3.new(math.random(-40, 40), 0, math.random(-40, 40))
				block(z, "LavaPool", Vector3.new(6, 0.5, 6), CFrame.new(p + Vector3.new(0, 0.3, 0)), Color3.fromRGB(255, 100, 0), Enum.Material.Neon, { CanCollide = false })
			end
		elseif i == 4 then
			for _ = 1, 12 do
				local p = zone.center + Vector3.new(math.random(-42, 42), 0, math.random(-42, 42))
				local h = math.random(3, 7)
				block(z, "Crystal", Vector3.new(1.5, h, 1.5), CFrame.new(p + Vector3.new(0, h / 2, 0)) * CFrame.Angles(math.rad(math.random(-15, 15)), 0, math.rad(math.random(-15, 15))), Color3.fromRGB(120, 230, 255), Enum.Material.Neon, { CanCollide = false })
			end
		end
	end

	-- Cercas decorativas nas bordas
	for _, x in ipairs({ -160, 160 }) do
		block(map, "Fence", Vector3.new(1, 4, 360), CFrame.new(x, 2, -40), Color3.fromRGB(150, 105, 60), Enum.Material.WoodPlanks)
	end
	block(map, "Fence", Vector3.new(320, 4, 1), CFrame.new(0, 2, 105), Color3.fromRGB(150, 105, 60), Enum.Material.WoodPlanks)
	block(map, "Fence", Vector3.new(320, 4, 1), CFrame.new(0, 2, -240), Color3.fromRGB(150, 105, 60), Enum.Material.WoodPlanks)

	return {
		Map = map,
		Prompts = prompts,
		SellPad = sellPad,
	}
end

return MapBuilder
