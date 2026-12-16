--!nocheck
-- Árvores: vida, golpes do machado, queda e reaparecimento.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local TreeService = {}
local S -- serviços (preenchido em Init)

local treesFolder
local lastChop = {} -- [Player] = os.clock()
local lastLockedNotice = {} -- [Player] = os.clock()
local homePivot = {} -- [tree Model] = CFrame original (sem tremida/queda)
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
	local base = CFrame.new(position) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 3) * 90), 0)
	local trunkH = 8 * scale
	local trunkW = 3.4 * scale
	local trunk = block(model, "Trunk", Vector3.new(trunkW, trunkH, trunkW), base * CFrame.new(0, trunkH / 2, 0), zone.trunk, Enum.Material.Wood)
	local dark = zone.trunk:Lerp(Color3.new(0, 0, 0), 0.18)
	-- raízes em cruz
	for i = 0, 3 do
		local a = math.rad(i * 90)
		block(model, "Root", Vector3.new(1.6, 1.4, 1.6) * scale, base * CFrame.new(math.cos(a) * (trunkW / 2 + 0.5 * scale), 0.7 * scale, math.sin(a) * (trunkW / 2 + 0.5 * scale)), dark, Enum.Material.Wood)
	end
	-- galhos saindo do tronco
	for _, side in ipairs({ -1, 1 }) do
		block(model, "Branch", Vector3.new(4 * scale, 1.2 * scale, 1.2 * scale), base * CFrame.new(side * 2.6 * scale, trunkH - 1.5 * scale, 0) * CFrame.Angles(0, 0, math.rad(side * 30)), zone.trunk, Enum.Material.Wood)
	end

	-- copa voxel arredondada: cada camada são duas placas cruzadas (cantos
	-- chanfrados) + blocos soltos em tons diferentes para dar volume
	local leaves = zone.leaves
	local mainColor = leaves[1]
	local lightColor = leaves[2] or mainColor
	local darkColor = leaves[3] or mainColor
	local layers = { { 11, 2.5 }, { 16, 3.5 }, { 17, 3.5 }, { 14, 3 }, { 9, 2.5 } }
	local y = trunkH - 1.5 * scale
	for li, layer in ipairs(layers) do
		local w, h = layer[1] * scale, layer[2] * scale
		local color = (li <= 2) and darkColor or ((li == #layers) and lightColor or mainColor)
		local cf = base * CFrame.new(0, y + h / 2, 0)
		local cut = math.min(4 * scale, w * 0.3)
		block(model, "Leaves", Vector3.new(w, h, w - cut), cf, color, Enum.Material.Plastic)
		block(model, "Leaves", Vector3.new(w - cut, h, w), cf, color, Enum.Material.Plastic)
		y += h
	end
	local canopyTop = y
	-- blocos de folhas nas laterais e no topo (tons variados)
	for k = 1, 10 do
		local a = math.rad(k * 36 + rng:NextNumber(-12, 12))
		local r = rng:NextNumber(6, 7.5) * scale
		local by = trunkH + rng:NextNumber(1, 9) * scale
		local bs = rng:NextNumber(3, 4.6) * scale
		local tone = (k % 3 == 0) and lightColor or ((k % 3 == 1) and mainColor or darkColor)
		block(model, "Leaves", Vector3.new(bs, bs, bs), base * CFrame.new(math.cos(a) * r, by, math.sin(a) * r), tone, Enum.Material.Plastic)
	end
	for k = 1, 3 do
		local a = math.rad(k * 120 + rng:NextNumber(0, 40))
		local bs = rng:NextNumber(3, 4) * scale
		block(model, "Leaves", Vector3.new(bs, bs * 0.7, bs), base * CFrame.new(math.cos(a) * 2.5 * scale, canopyTop + bs * 0.2, math.sin(a) * 2.5 * scale), lightColor, Enum.Material.Plastic)
	end
	-- frutinhas decorativas na copa
	for _ = 1, 6 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = 8.6 * scale
		local fruit = block(model, "DecoFruit", Vector3.new(1.4, 1.4, 1.4) * scale, base * CFrame.new(math.cos(a) * r, trunkH + rng:NextNumber(1.5, 6) * scale, math.sin(a) * r), zone.fruitColor, zone.fruitNeon and Enum.Material.Neon or Enum.Material.SmoothPlastic)
		fruit.Shape = Enum.PartType.Ball
		fruit.CanCollide = false
	end

	model.PrimaryPart = trunk
	model.WorldPivot = base
	homePivot[model] = base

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

	local sound = Instance.new("Sound")
	sound.Name = "ChopSound"
	sound.SoundId = "rbxasset://sounds/swordslash.wav"
	sound.Volume = 0.5
	sound.RollOffMaxDistance = 60
	sound.Parent = trunk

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

local function fell(tree, player)
	tree:SetAttribute("Alive", false)
	local zoneIndex = tree:GetAttribute("Zone")
	local zone = Config.Zones[zoneIndex]
	-- usa o pivô original: tree.WorldPivot pode estar torto por uma tremida em andamento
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
	S.Fruit.Spawn(player, zoneIndex, top)

	-- animação de queda: gira em volta da base
	local direction = math.random() < 0.5 and 1 or -1
	local angle = Instance.new("NumberValue")
	angle.Value = 0
	local conn = angle.Changed:Connect(function(v)
		tree:PivotTo(pivot * CFrame.Angles(0, 0, math.rad(v * direction)))
	end)
	local tween = TweenService:Create(angle, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 85 })
	tween:Play()
	tween.Completed:Wait()
	conn:Disconnect()
	angle:Destroy()

	-- some aos poucos
	for i = 1, 10 do
		setTreeTransparency(tree, i / 10)
		task.wait(0.05)
	end
	tree.Parent = nil

	task.wait(zone.respawn)

	tree:PivotTo(pivot)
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

local function shake(tree)
	local pivot = homePivot[tree] or tree.WorldPivot
	if tree:GetAttribute("Shaking") then
		return
	end
	tree:SetAttribute("Shaking", true)
	task.spawn(function()
		for i = 1, 3 do
			if not tree:GetAttribute("Alive") then
				break
			end
			local a = math.rad((i % 2 == 0 and 1 or -1) * 2.5)
			tree:PivotTo(pivot * CFrame.Angles(a, 0, a))
			task.wait(0.04)
		end
		if tree:GetAttribute("Alive") then
			tree:PivotTo(pivot)
		end
		tree:SetAttribute("Shaking", false)
	end)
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
	local need = S.Game.ZoneStrength(zoneIndex)
	if (data.Strength or 0) < need then
		-- evita spam de aviso enquanto o jogador segura o clique
		if not lastLockedNotice[player] or now - lastLockedNotice[player] > 3 then
			lastLockedNotice[player] = now
			S.Game.Notify(player, ("💪 Você precisa de %s de Força para cortar aqui! Treine na sua base."):format(Format.Short(need)), Color3.fromRGB(255, 90, 90))
		end
		return
	end
	lastChop[player] = now

	local damage = S.Game.Damage(data)
	local hp = tree:GetAttribute("HP") - damage
	tree:SetAttribute("HP", math.max(0, hp))
	updateBar(tree)

	local trunk = tree.PrimaryPart
	trunk.ChipsAttachment.Chips:Emit(6)
	trunk.ChopSound.PlaybackSpeed = 0.9 + math.random() * 0.3
	trunk.ChopSound:Play()
	Remotes.Effect:FireClient(player, "Damage", trunk.Position + Vector3.new(0, 2, 0), damage)

	if hp <= 0 then
		data.TotalChopped += 1
		task.spawn(fell, tree, player)
	else
		shake(tree)
	end
end

function TreeService.Init(services)
	S = services
	treesFolder = workspace:FindFirstChild("Trees") or Instance.new("Folder")
	treesFolder.Name = "Trees"
	treesFolder.Parent = workspace

	local rng = Random.new(42)
	for zoneIndex, zone in ipairs(Config.Zones) do
		for gx = -1, 1 do
			for gz = -1, 1 do
				local offset = Vector3.new(gx * 28 + rng:NextNumber(-4, 4), 0.4, gz * 28 + rng:NextNumber(-4, 4))
				local tree = buildTree(zoneIndex, zone.center + offset, rng)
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
