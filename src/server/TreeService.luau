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

	local scale = 1 + (zoneIndex - 1) * 0.12
	local base = CFrame.new(position) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 3) * 90), 0)
	local trunkH = 9 * scale
	local trunk = block(model, "Trunk", Vector3.new(3, trunkH, 3) * Vector3.new(scale, 1, scale), base * CFrame.new(0, trunkH / 2, 0), zone.trunk, Enum.Material.Wood)
	-- raízes
	for i = 0, 3 do
		local a = math.rad(i * 90 + 45)
		block(model, "Root", Vector3.new(1.4, 1, 1.4) * scale, base * CFrame.new(math.cos(a) * 1.9 * scale, 0.5, math.sin(a) * 1.9 * scale), zone.trunk:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.Wood)
	end
	-- copa em camadas de blocos (visual voxel)
	local y = trunkH
	local layers = { { 11, 3 }, { 9, 3 }, { 6, 2.5 } }
	for li, layer in ipairs(layers) do
		local w, h = layer[1] * scale, layer[2] * scale
		local color = zone.leaves[(li - 1) % #zone.leaves + 1]
		block(model, "Leaves", Vector3.new(w, h, w), base * CFrame.new(0, y + h / 2, 0), color, Enum.Material.Grass)
		-- blocos soltos para dar textura
		for _ = 1, 5 do
			local bx = (rng:NextNumber() - 0.5) * w
			local bz = (rng:NextNumber() - 0.5) * w
			local bs = rng:NextNumber(1.2, 2.2) * scale
			block(model, "Leaves", Vector3.new(bs, bs, bs), base * CFrame.new(bx, y + h / 2 + (rng:NextNumber() - 0.3) * h, bz), zone.leaves[rng:NextInteger(1, #zone.leaves)], Enum.Material.Grass)
		end
		y += h
	end
	-- frutinhas decorativas na copa
	for _ = 1, 4 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = 5.6 * scale
		local fruit = block(model, "DecoFruit", Vector3.new(1.1, 1.1, 1.1), base * CFrame.new(math.cos(a) * r, trunkH + rng:NextNumber(0.5, 3) * scale, math.sin(a) * r), zone.fruitColor, zone.fruitNeon and Enum.Material.Neon or Enum.Material.SmoothPlastic)
		fruit.CanCollide = false
	end

	model.PrimaryPart = trunk
	model.WorldPivot = base
	homePivot[model] = base

	-- barra de vida
	local gui = Instance.new("BillboardGui")
	gui.Name = "HPGui"
	gui.Size = UDim2.fromOffset(150, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, trunkH / 2 + 10 * scale, 0)
	gui.MaxDistance = 70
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
	if not data.Zones[tostring(zoneIndex)] then
		-- evita spam de aviso enquanto o jogador segura o clique
		if not lastLockedNotice[player] or now - lastLockedNotice[player] > 3 then
			lastLockedNotice[player] = now
			S.Game.Notify(player, "🔒 Desbloqueie " .. Config.Zones[zoneIndex].name .. " na Loja!", Color3.fromRGB(255, 90, 90))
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
				buildTree(zoneIndex, zone.center + offset, rng)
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
