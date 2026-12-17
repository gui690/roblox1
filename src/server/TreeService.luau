--!nocheck
-- Árvores: vida, golpes do machado, queda e reaparecimento.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local CustomMeshes = require(Shared.CustomMeshes)
local TREE_MESH_NAMES = { "arvore_fase1_floresta", "arvore_fase2_neve", "arvore_fase3_vulcao", "arvore_fase4_cosmica" }
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local TreeService = {}
local S -- serviços (preenchido em Init)

local treesFolder
local lastChop = {} -- [Player] = os.clock()
local lastLockedNotice = {} -- [Player] = os.clock()
local homePivot = {} -- [tree Model] = CFrame original (sem queda)
local nextId = 0

local function block(parent, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- sorteia o tamanho da próxima fruta e ajusta a fruta pendurada na árvore
local function rollTreeFruit(tree)
	local index = (S and S.Fruit and S.Fruit.RollSize) and S.Fruit.RollSize() or 1
	tree:SetAttribute("FruitSize", index)
	local size = Config.FruitSizes[index] or Config.FruitSizes[1]
	local zoneIndex = tree:GetAttribute("Zone") or 1
	local s = 1 + (zoneIndex - 1) * 0.08
	local pivot = tree.WorldPivot
	local hangY = tree:GetAttribute("FruitHang") or 10
	local d = 2 * s * size.scale
	local stemPart
	for _, p in ipairs(tree:GetDescendants()) do
		if p:IsA("BasePart") and p:GetAttribute("FruitStem") then
			stemPart = p
		end
	end
	if not stemPart then
		return
	end
	local top = CFrame.new(stemPart.Position.X, (pivot * CFrame.new(0, hangY, 0)).Position.Y, stemPart.Position.Z) * (pivot - pivot.Position)
	for _, p in ipairs(tree:GetDescendants()) do
		if p:IsA("BasePart") then
			if p:GetAttribute("FruitStem") then
				local len = (0.8 + 0.3 * size.scale) * s
				p.Size = Vector3.new(0.3 * s * math.min(size.scale, 1.6), len, 0.3 * s * math.min(size.scale, 1.6))
				p.CFrame = top * CFrame.new(0, -len / 2, 0)
			elseif p:GetAttribute("FruitBall") then
				local len = (0.8 + 0.3 * size.scale) * s
				p.Size = Vector3.new(d, d, d)
				p.CFrame = top * CFrame.new(0, -len - d / 2 + 0.2 * s, 0)
			elseif p:GetAttribute("FruitLeaf") then
				local len = (0.8 + 0.3 * size.scale) * s
				p.Size = Vector3.new(0.9, 0.15, 0.5) * s * math.min(size.scale, 2)
				p.CFrame = top * CFrame.new(0.35 * s * size.scale, -len * 0.4, 0) * CFrame.Angles(0, 0, math.rad(25))
			end
		end
	end
end

local function buildTree(zoneIndex, position, rng)
	local zone = Config.Zones[zoneIndex]
	nextId += 1
	local model = Instance.new("Model")
	model.Name = "Tree"
	model:SetAttribute("TreeId", nextId)
	model:SetAttribute("Zone", zoneIndex)
	model:SetAttribute("MaxHP", zone.treeHP)
	model:SetAttribute("HP", zone.treeHP)
	model:SetAttribute("Alive", true)

	local scale = 1 + (zoneIndex - 1) * 0.08
	local s = scale
	local base = CFrame.new(position) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 3) * 90), 0)
	local trunkH = 9 * s
	local trunkW = 3.6 * s
	local trunk = block(model, "Trunk", Vector3.new(trunkW, trunkH, trunkW), base * CFrame.new(0, trunkH / 2, 0), zone.trunk, Enum.Material.Wood)
	local barkDark = zone.trunk:Lerp(Color3.new(0, 0, 0), 0.28)
	local barkLight = zone.trunk:Lerp(Color3.new(1, 1, 1), 0.18)
	-- casca: faixas verticais mais escuras nas 4 faces + um nó claro
	for f = 0, 3 do
		local h = trunkH * rng:NextNumber(0.4, 0.75)
		local y0 = rng:NextNumber(0.3, math.max(0.4, trunkH - h - 0.3))
		local cf = base * CFrame.Angles(0, f * math.pi / 2, 0) * CFrame.new(rng:NextNumber(-0.8, 0.8) * s, y0 + h / 2, trunkW / 2)
		block(model, "Bark", Vector3.new(0.7 * s, h, 0.3 * s), cf, barkDark, Enum.Material.Wood)
	end
	block(model, "Bark", Vector3.new(1.3 * s, 1.1 * s, 0.4 * s), base * CFrame.Angles(0, math.rad(rng:NextInteger(0, 3) * 90), 0) * CFrame.new(0.6 * s, trunkH * 0.45, trunkW / 2), barkLight, Enum.Material.Wood)
	-- raízes abertas em cruz (inclinadas para fora)
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.rad(45)
		local r = trunkW / 2 + 0.4 * s
		block(model, "Root", Vector3.new(2.4 * s, 1.5 * s, 1.5 * s), base * CFrame.Angles(0, -a, 0) * CFrame.new(r, 0.6 * s, 0) * CFrame.Angles(0, 0, math.rad(-20)), barkDark, Enum.Material.Wood)
	end
	-- galhos subindo para dentro da copa
	for _, side in ipairs({ -1, 1 }) do
		block(model, "Branch", Vector3.new(1.2 * s, 5 * s, 1.2 * s), base * CFrame.new(side * 1.9 * s, trunkH - 0.6 * s, 0) * CFrame.Angles(0, 0, math.rad(-side * 35)), zone.trunk, Enum.Material.Wood)
	end

	-- tons da copa: ordena as cores da zona do mais escuro ao mais claro
	local shades = {}
	for _, c in ipairs(zone.leaves) do
		table.insert(shades, c)
	end
	table.sort(shades, function(a, b)
		return (a.R * 0.3 + a.G * 0.59 + a.B * 0.11) < (b.R * 0.3 + b.G * 0.59 + b.B * 0.11)
	end)
	local dark = shades[1]
	local main = shades[math.min(2, #shades)]
	local light = shades[#shades]
	local shadow = dark:Lerp(Color3.new(0, 0, 0), 0.18)
	local shine = main:Lerp(Color3.new(1, 1, 1), 0.3)

	-- copa voxel arredondada: camadas de duas placas cruzadas (cantos chanfrados),
	-- sombra embaixo e brilho em cima
	local layers = {
		{ 10, 2, shadow },
		{ 15, 2.6, dark },
		{ 17.5, 3.2, main },
		{ 17.5, 3.2, main },
		{ 15, 2.8, main },
		{ 11, 2.4, light },
		{ 6, 1.8, light },
	}
	local canopyBottom = trunkH - 1.2 * s
	local y = canopyBottom
	local layerY = {}
	for li, layer in ipairs(layers) do
		local w, h = layer[1] * s, layer[2] * s
		local cf = base * CFrame.new(0, y + h / 2, 0)
		local cut = w * 0.3
		block(model, "Leaves", Vector3.new(w, h, w - cut), cf, layer[3], Enum.Material.Plastic)
		block(model, "Leaves", Vector3.new(w - cut, h, w), cf, layer[3], Enum.Material.Plastic)
		layerY[li] = y
		y += h
	end
	local canopyTop = y
	-- tufos nas laterais (mais escuros embaixo, mais claros em cima)
	for k = 1, 8 do
		local a = math.rad(k * 45 + rng:NextNumber(-10, 10))
		local r = rng:NextNumber(7, 7.8) * s
		local up = rng:NextNumber(0, 1)
		local by = layerY[2] + (1.5 + up * 7) * s
		local bs = rng:NextNumber(3.6, 4.6) * s
		local tone = (up < 0.35) and dark or ((up < 0.75) and main or light)
		block(model, "Leaves", Vector3.new(bs, bs * 0.85, bs), base * CFrame.new(math.cos(a) * r, by, math.sin(a) * r) * CFrame.Angles(0, a, 0), tone, Enum.Material.Plastic)
	end
	-- tufos no topo
	for k = 1, 3 do
		local a = math.rad(k * 120 + rng:NextNumber(0, 40))
		local bs = rng:NextNumber(3, 4) * s
		block(model, "Leaves", Vector3.new(bs, bs * 0.7, bs), base * CFrame.new(math.cos(a) * 3.6 * s, canopyTop - 0.6 * s, math.sin(a) * 3.6 * s), light, Enum.Material.Plastic)
	end
	-- pontos de brilho (luz batendo na copa)
	for k = 1, 3 do
		local a = math.rad(k * 120 + 60 + rng:NextNumber(-15, 15))
		local r = 6.6 * s
		block(model, "Leaves", Vector3.new(1.8, 1.4, 1.8) * s, base * CFrame.new(math.cos(a) * r, layerY[5] + 1.6 * s, math.sin(a) * r), shine, Enum.Material.Plastic)
	end

	-- UMA fruta pendurada (é a que cai); o tamanho mostra o que vai cair
	local fruitMat = zone.fruitNeon and Enum.Material.Neon or Enum.Material.SmoothPlastic
	local fa = math.rad(rng:NextInteger(0, 3) * 90 + 45)
	local hang = base * CFrame.new(math.cos(fa) * 5.6 * s, layerY[2], math.sin(fa) * 5.6 * s)
	local stem = block(model, "DecoFruit", Vector3.new(0.3, 1, 0.3) * s, hang, Color3.fromRGB(90, 60, 35), Enum.Material.Wood)
	stem:SetAttribute("FruitStem", true)
	stem.CanCollide = false
	local fruit = block(model, "DecoFruit", Vector3.new(2, 2, 2) * s, hang, zone.fruitColor, fruitMat)
	fruit.Shape = Enum.PartType.Ball
	fruit.CanCollide = false
	fruit:SetAttribute("FruitBall", true)
	local leaf = block(model, "DecoFruit", Vector3.new(0.9, 0.15, 0.5) * s, hang, Color3.fromRGB(70, 170, 60), Enum.Material.SmoothPlastic)
	leaf:SetAttribute("FruitLeaf", true)
	leaf.CanCollide = false
	model:SetAttribute("FruitHang", hang.Position.Y - base.Position.Y)

	model.PrimaryPart = trunk
	model.WorldPivot = base
	homePivot[model] = base

	-- modelo importado (ReplicatedStorage.TreeMeshes) no lugar do feito por código:
	-- as peças daqui ficam invisíveis (o tronco continua colidindo e segurando a barra de vida)
	local custom = CustomMeshes.Get("TreeMeshes", { TREE_MESH_NAMES[zoneIndex] or "", "arvore_z" .. zoneIndex }, canopyTop, false)
	if custom then
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and not (d:GetAttribute("FruitBall") or d:GetAttribute("FruitStem") or d:GetAttribute("FruitLeaf")) then
				d.Transparency = 1
				if d ~= trunk then
					d.CanCollide = false
				end
			end
		end
		for _, d in ipairs(custom:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = d.Name ~= "Root"
			end
		end
		local _, size = custom:GetBoundingBox()
		custom:PivotTo(base * CFrame.new(0, size.Y / 2, 0))
		custom.Name = "CustomMesh"
		custom.Parent = model
	end

	-- barra de vida
	local gui = Instance.new("BillboardGui")
	gui.Name = "HPGui"
	gui.Size = UDim2.fromOffset(120, 28)
	gui.StudsOffsetWorldSpace = Vector3.new(0, canopyTop - trunkH / 2 + 3 * scale, 0)
	gui.MaxDistance = 50
	gui.LightInfluence = 0
	gui.Parent = trunk
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 0.6)
	back.Position = UDim2.fromScale(0, 0.4)
	back.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	back.Parent = gui
	Instance.new("UICorner").Parent = back
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Parent = back
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(90, 220, 80)
	fill.Parent = back
	Instance.new("UICorner").Parent = fill
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = Format.Short(zone.treeHP)
	label.Parent = back
	local labelStroke = Instance.new("UIStroke")
	labelStroke.Thickness = 1.5
	labelStroke.Parent = label

	-- partículas de lascas de madeira
	local attachment = Instance.new("Attachment")
	attachment.Name = "ChipsAttachment"
	attachment.Position = Vector3.new(0, -trunkH / 2 + 3, 0)
	attachment.Parent = trunk
	local chips = Instance.new("ParticleEmitter")
	chips.Name = "Chips"
	chips.Rate = 0
	chips.Color = ColorSequence.new(zone.trunk:Lerp(Color3.new(1, 1, 1), 0.3))
	chips.Size = NumberSequence.new(0.35)
	chips.Lifetime = NumberRange.new(0.4, 0.8)
	chips.Speed = NumberRange.new(8, 14)
	chips.SpreadAngle = Vector2.new(60, 60)
	chips.Acceleration = Vector3.new(0, -40, 0)
	chips.Parent = attachment

	model:SetAttribute("BaseY", trunkH)
	model.Parent = treesFolder
	return model
end

local function updateBar(tree)
	local trunk = tree.PrimaryPart
	local gui = trunk and trunk:FindFirstChild("HPGui")
	if not gui then
		return
	end
	local hp = tree:GetAttribute("HP")
	local maxHp = tree:GetAttribute("MaxHP")
	local ratio = math.clamp(hp / maxHp, 0, 1)
	gui.Back.Fill.Size = UDim2.fromScale(ratio, 1)
	gui.Back.Fill.BackgroundColor3 = Color3.fromRGB(230, 60, 50):Lerp(Color3.fromRGB(90, 220, 80), ratio)
	gui.Back.Label.Text = Format.Short(math.ceil(hp))
end

local originalTransparency = {}

local function setTreeTransparency(tree, alpha)
	for _, d in ipairs(tree:GetDescendants()) do
		if d:IsA("BasePart") then
			if originalTransparency[d] == nil then
				originalTransparency[d] = d.Transparency
			end
			d.Transparency = originalTransparency[d] + (1 - originalTransparency[d]) * alpha
			-- só volta a colidir quando a árvore renasce por completo
			d.CanCollide = alpha <= 0 and d.Name ~= "DecoFruit"
		end
	end
end

-- sobras no chão (toco + toras) — ficam até a árvore renascer
local debrisFolder
local debrisOf = {} -- [tree] = Model

local function clearDebris(tree)
	local d = debrisOf[tree]
	if d then
		d:Destroy()
		debrisOf[tree] = nil
	end
end

local function debrisModel(tree)
	clearDebris(tree)
	local m = Instance.new("Model")
	m.Name = "TreeDebris"
	m.Parent = debrisFolder
	debrisOf[tree] = m
	return m
end

local function cyl(parent, name, len, dia, cf, color, collide)
	-- cilindro do Roblox tem o eixo em X
	local p = block(parent, name, Vector3.new(len, dia, dia), cf, color, Enum.Material.Wood)
	p.Shape = Enum.PartType.Cylinder
	p.CanCollide = collide == true
	p.CanQuery = false
	p.CanTouch = false
	return p
end

-- toco: fatia curta do tronco com a face cortada mais clara e anéis
local function buildStump(tree, pivot, zone, s)
	local m = debrisModel(tree)
	local h = 1.9 * s
	local d = 3.6 * s * 1.08
	local up = CFrame.Angles(0, 0, math.pi / 2) -- eixo X do cilindro para cima
	local base = CFrame.new(pivot.Position)
	local cut = zone.trunk:Lerp(Color3.fromRGB(255, 230, 180), 0.45)
	local dark = zone.trunk:Lerp(Color3.new(0, 0, 0), 0.3)
	cyl(m, "Stump", h, d, base * CFrame.new(0, h / 2, 0) * up, zone.trunk, true)
	cyl(m, "StumpBand", 0.35 * s, d * 1.06, base * CFrame.new(0, h * 0.45, 0) * up, dark)
	cyl(m, "StumpTop", 0.16, d * 0.86, base * CFrame.new(0, h + 0.05, 0) * up, cut)
	cyl(m, "StumpRing", 0.18, d * 0.5, base * CFrame.new(0, h + 0.07, 0) * up, cut:Lerp(zone.trunk, 0.45))
	cyl(m, "StumpCore", 0.2, d * 0.16, base * CFrame.new(0, h + 0.09, 0) * up, cut:Lerp(zone.trunk, 0.7))
	-- lasquinhas em volta
	for k = 1, 3 do
		local a = math.rad(k * 120 + math.random(-25, 25))
		local chip = block(m, "StumpChip", Vector3.new(0.6, 0.18, 0.35) * s, base * CFrame.new(math.cos(a) * d * 0.85, 0.12, math.sin(a) * d * 0.85) * CFrame.Angles(0, a, 0), cut, Enum.Material.Wood)
		chip.CanCollide = false
		chip.CanQuery = false
	end
	return m
end

-- toras deitadas onde a árvore caiu (entram com um quiquezinho)
local function buildLogs(tree, pivot, away, zone, s)
	local m = debrisOf[tree] or debrisModel(tree)
	local cut = zone.trunk:Lerp(Color3.fromRGB(255, 230, 180), 0.45)
	local dark = zone.trunk:Lerp(Color3.new(0, 0, 0), 0.3)
	local side = Vector3.yAxis:Cross(away)
	local count = math.random(2, 3)
	for i = 1, count do
		local len = (3.6 + math.random() * 1.4) * s
		local dia = (1.35 + math.random() * 0.4) * s
		local dist = (3.2 + i * 3.4) * s
		local lateral = (math.random() - 0.5) * 3 * s
		local pos = pivot.Position + away * dist + side * lateral + Vector3.new(0, dia / 2, 0)
		-- deitada mais ou menos de través em relação à queda, com variação
		local dir = (side + away * (math.random() - 0.5) * 0.9).Unit
		local cf = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, math.pi / 2, 0) -- eixo X ao longo de dir
		local log = Instance.new("Model")
		log.Name = "Log"
		log.Parent = m
		cyl(log, "LogBody", len, dia, cf, zone.trunk)
		cyl(log, "LogBand", 0.3 * s, dia * 1.06, cf * CFrame.new(len * 0.22, 0, 0), dark)
		cyl(log, "LogEnd", 0.12, dia * 0.84, cf * CFrame.new(len / 2 + 0.03, 0, 0), cut)
		cyl(log, "LogEnd", 0.12, dia * 0.84, cf * CFrame.new(-len / 2 - 0.03, 0, 0), cut)
		local final = log:GetPivot()
		log:PivotTo(final * CFrame.new(0, 3, 0))
		local v = Instance.new("NumberValue")
		v.Value = 3
		local c = v.Changed:Connect(function(y)
			if log.Parent then
				log:PivotTo(final + Vector3.new(0, y, 0))
			end
		end)
		local tw = TweenService:Create(v, TweenInfo.new(0.45 + i * 0.08, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { Value = 0 })
		tw.Completed:Connect(function()
			c:Disconnect()
			v:Destroy()
		end)
		tw:Play()
	end
end

local function fell(tree, player)
	tree:SetAttribute("Alive", false)
	local zoneIndex = tree:GetAttribute("Zone")
	local zone = Config.Zones[zoneIndex]
	local s = 1 + (zoneIndex - 1) * 0.08
	local pivot = homePivot[tree] or tree.WorldPivot
	local trunk = tree.PrimaryPart
	trunk.HPGui.Enabled = false
	-- a árvore caindo não colide (não empurra jogadores nem prende a fruta na copa)
	for _, d in ipairs(tree:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
		end
	end

	-- a fruta cai do topo da árvore
	local top = pivot.Position + Vector3.new(0, tree:GetAttribute("BaseY") + 3, 0)
	local fruit = S.Fruit.Spawn(player, zoneIndex, top, tree:GetAttribute("FruitSize"))

	-- cai para longe de quem cortou
	local away
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		local d = pivot.Position - root.Position
		d = Vector3.new(d.X, 0, d.Z)
		if d.Magnitude > 0.1 then
			away = d.Unit
		end
	end
	if not away then
		local a = math.random() * math.pi * 2
		away = Vector3.new(math.cos(a), 0, math.sin(a))
	end
	local axis = Vector3.yAxis:Cross(away) -- girar em volta disso leva o "para cima" para "away"
	local basePos = pivot.Position
	local function tilt(deg, drop)
		tree:PivotTo(CFrame.new(basePos - Vector3.new(0, drop or 0, 0)) * CFrame.fromAxisAngle(axis, math.rad(deg)) * pivot.Rotation)
	end
	local function animate(duration, fn)
		local t0 = os.clock()
		while true do
			local a = math.min(1, (os.clock() - t0) / duration)
			fn(a)
			if a >= 1 then
				break
			end
			task.wait()
		end
	end

	-- o toco aparece na base (o tronco foi cortado)
	buildStump(tree, pivot, zone, s)

	-- 1) range um pouco para trás (antecipação)
	animate(0.14, function(a)
		tilt(-3 * math.sin(a * math.pi * 0.5))
	end)
	-- 2) cai acelerando (ease-in)
	local FALL = 72 -- a copa larga apoia no chão antes dos 90°
	animate(0.85, function(a)
		tilt(-3 + (FALL + 3) * (a ^ 2.6))
	end)
	-- 3) impacto: poeira + baque nos clientes, e quica de leve
	local impact = basePos + away * (tree:GetAttribute("BaseY") + 6 * s)
	Remotes.Effect:FireAllClients("TreeFall", Vector3.new(impact.X, basePos.Y, impact.Z), 0)
	animate(0.4, function(a)
		tilt(FALL - 6 * math.abs(math.sin(a * math.pi * 2)) * (1 - a))
	end)
	task.wait(0.35)

	-- 4) encolhe e some, afundando um pouco; as toras ficam no lugar
	buildLogs(tree, pivot, away, zone, s)
	local scaled = pcall(function()
		tree:ScaleTo(1)
	end)
	for i = 1, 12 do
		local a = i / 12
		setTreeTransparency(tree, a)
		if scaled then
			pcall(function()
				tree:ScaleTo(1 - 0.45 * a)
			end)
		end
		tilt(FALL, a * 1.5)
		task.wait(0.045)
	end
	tree.Parent = nil

	task.wait(zone.respawn)
	-- não renasce enquanto a fruta dela estiver no chão sem ninguém pegar
	-- (ela some sozinha depois de Config.FruitDespawn)
	local fruitsFolder = workspace:FindFirstChild("Fruits")
	while fruit and fruit.Parent ~= nil and fruit.Parent == fruitsFolder and not fruit:GetAttribute("Carried") do
		task.wait(0.5)
	end

	clearDebris(tree)
	if scaled then
		pcall(function()
			tree:ScaleTo(1)
		end)
	end
	tree:PivotTo(pivot)
	rollTreeFruit(tree) -- nova fruta (pode vir de outro tamanho)
	tree:SetAttribute("HP", tree:GetAttribute("MaxHP"))
	setTreeTransparency(tree, 0)
	trunk.HPGui.Enabled = true
	updateBar(tree)
	tree.Parent = treesFolder
	-- pequeno "pop" ao renascer
	local grow = Instance.new("NumberValue")
	grow.Value = 0.2
	local c2 = grow.Changed:Connect(function(v)
		tree:PivotTo(pivot * CFrame.new(0, -(1 - v) * 4, 0))
	end)
	local t2 = TweenService:Create(grow, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Value = 1 })
	t2:Play()
	t2.Completed:Wait()
	c2:Disconnect()
	grow:Destroy()
	tree:PivotTo(pivot)
	-- só pode ser cortada de novo depois da animação de renascer
	tree:SetAttribute("Alive", true)
end

function TreeService.Chop(player, tree)
	if typeof(tree) ~= "Instance" or not tree:IsA("Model") or tree.Parent ~= treesFolder then
		return
	end
	if not tree:GetAttribute("Alive") then
		return
	end
	local data = S.Data.Get(player)
	if not data then
		return
	end
	local now = os.clock()
	if lastChop[player] and now - lastChop[player] < Config.ChopCooldown * 0.8 then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	-- precisa estar com o machado na mão
	if not character:FindFirstChild("Machado") then
		return
	end
	local pivotPos = tree.WorldPivot.Position
	local flatDist = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(pivotPos.X, 0, pivotPos.Z)).Magnitude
	if flatDist > Config.ChopRange then
		return
	end
	local zoneIndex = tree:GetAttribute("Zone")
	local missing = S.Game.ZoneMissing(data, zoneIndex)
	if missing then
		-- evita spam de aviso enquanto o jogador segura o clique
		if not lastLockedNotice[player] or now - lastLockedNotice[player] > 3 then
			lastLockedNotice[player] = now
			S.Game.Notify(player, ("🔒 Você precisa de %s para cortar aqui! Treine no tronco e corra na esteira da sua base."):format(missing), Color3.fromRGB(255, 90, 90))
		end
		return
	end
	lastChop[player] = now

	local damage = S.Game.Damage(data)
	local hp = tree:GetAttribute("HP") - damage
	tree:SetAttribute("HP", math.max(0, hp))
	updateBar(tree)

	local trunk = tree.PrimaryPart
	Remotes.Effect:FireClient(player, "Damage", trunk.Position + Vector3.new(0, 2, 0), damage)
	-- tremida, lascas, folhas e som são feitos nos clientes (a árvore do servidor fica parada)
	local maxHp = tree:GetAttribute("MaxHP")
	local ratio = maxHp and maxHp > 0 and math.clamp(hp / maxHp, 0, 1) or 0
	Remotes.Effect:FireAllClients("TreeHit", (homePivot[tree] or tree.WorldPivot).Position, ratio)

	if hp <= 0 then
		data.TotalChopped += 1
		task.spawn(fell, tree, player)
	end
end

function TreeService.Init(services)
	S = services
	treesFolder = workspace:FindFirstChild("Trees") or Instance.new("Folder")
	treesFolder.Name = "Trees"
	treesFolder.Parent = workspace
	debrisFolder = workspace:FindFirstChild("TreeDebris") or Instance.new("Folder")
	debrisFolder.Name = "TreeDebris"
	debrisFolder.Parent = workspace

	local rng = Random.new(42)
	for zoneIndex, zone in ipairs(Config.Zones) do
		for gx = -1, 1 do
			for gz = -1, 1 do
				-- grade 3x3 proporcional ao tamanho da zona (88x100 -> ±25.5 x ±31)
				local offset = Vector3.new(gx * zone.size.X * 0.29 + rng:NextNumber(-3, 3), 0.4, gz * zone.size.Z * 0.31 + rng:NextNumber(-3, 3))
				local tree = buildTree(zoneIndex, zone.center + offset, rng)
				rollTreeFruit(tree)
				-- vida balanceada pela Força (Config.ZoneTreeHP), se existir
				local hpOverride = Config.ZoneTreeHP and Config.ZoneTreeHP[zoneIndex]
				if tree and hpOverride then
					tree:SetAttribute("MaxHP", hpOverride)
					tree:SetAttribute("HP", hpOverride)
					updateBar(tree)
				end
			end
		end
	end

	Remotes.Chop.OnServerEvent:Connect(function(player, tree)
		TreeService.Chop(player, tree)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastChop[player] = nil
		lastLockedNotice[player] = nil
	end)
end

return TreeService
