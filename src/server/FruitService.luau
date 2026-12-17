--!nocheck
-- Frutas: caem da árvore, o jogador pega e carrega acima da cabeça.
-- Depois leva até o ninho (dá XP ao ovo: Value = XP) ou até a barraca de venda (vira moedas).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)

local FruitService = {}
local S

local fruitsFolder
local carrying = {} -- [Player] = fruit Part

local function rollSize()
	local total = 0
	for _, size in ipairs(Config.FruitSizes) do
		total += size.chance
	end
	local r = math.random() * total
	for _, size in ipairs(Config.FruitSizes) do
		r -= size.chance
		if r <= 0 then
			return size
		end
	end
	return Config.FruitSizes[1]
end

local function weldTo(part0, part1)
	local w = Instance.new("WeldConstraint")
	w.Part0 = part0
	w.Part1 = part1
	w.Parent = part1
	return w
end

local function setCarryAttribute(player, fruit)
	if fruit then
		player:SetAttribute("Carrying", ("%s %s|%s"):format(fruit:GetAttribute("FruitName"), fruit:GetAttribute("SizeName"), Format.Short(fruit:GetAttribute("Value"))))
	else
		player:SetAttribute("Carrying", nil)
	end
end

function FruitService.IsCarrying(player)
	local fruit = carrying[player]
	return fruit ~= nil and fruit.Parent ~= nil
end

function FruitService.TryPickup(player, fruit)
	if not fruit or fruit.Parent ~= fruitsFolder or fruit:GetAttribute("Carried") then
		return false
	end
	if FruitService.IsCarrying(player) then
		return false
	end
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not head or not root or not humanoid or humanoid.Health <= 0 then
		return false
	end
	if (root.Position - fruit.Position).Magnitude > 16 + fruit.Size.X then
		return false
	end
	-- quem acabou de derrubar a fruta (boss) não pega de volta na mesma hora
	if fruit:GetAttribute("BlockedUser") == player.UserId and os.clock() < (fruit:GetAttribute("BlockedUntil") or 0) then
		return false
	end
	local owner = fruit:GetAttribute("Owner")
	if owner ~= player.UserId and os.clock() - fruit:GetAttribute("Spawned") < Config.PickupLockSeconds then
		return false
	end

	fruit:SetAttribute("Carried", player.UserId)
	local prompt = fruit:FindFirstChild("PickupPrompt")
	if prompt then
		prompt.Enabled = false
	end
	fruit.Anchored = false
	for _, d in ipairs(fruit:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.Massless = true
		end
	end
	fruit.CanCollide = false
	fruit.Massless = true
	fruit.AssemblyLinearVelocity = Vector3.zero
	fruit.AssemblyAngularVelocity = Vector3.zero
	-- a fruta foi criada com dono de rede = servidor; devolve ao jogador antes de soldar
	-- no personagem para não "puxar" o personagem para a simulação do servidor
	pcall(fruit.SetNetworkOwner, fruit, player)
	fruit.CFrame = head.CFrame * CFrame.new(0, head.Size.Y / 2 + fruit.Size.Y / 2 + 0.6, 0)
	weldTo(head, fruit)
	fruit.Parent = character
	carrying[player] = fruit
	setCarryAttribute(player, fruit)
	-- nova carga: ainda não foi perseguido (o BossService marca true ao perseguir)
	player:SetAttribute("ChasedThisCarry", nil)
	if S and S.Boss and S.Boss.OnPickup then
		task.spawn(S.Boss.OnPickup, player, fruit)
	end
	return true
end

-- índice em Config.FruitSizes (a árvore sorteia ao nascer e mostra a fruta do tamanho certo)
function FruitService.RollSize()
	local size = rollSize()
	return table.find(Config.FruitSizes, size) or 1
end

function FruitService.Spawn(player, zoneIndex, position, sizeIndex)
	local zone = Config.Zones[zoneIndex]
	local size = (sizeIndex and Config.FruitSizes[sizeIndex]) or rollSize()
	local value = zone.fruitValue * size.mult
	local s = 1.8 * size.scale

	local fruit = Instance.new("Part")
	fruit.Name = "Fruit"
	fruit.Size = Vector3.new(s, s, s)
	fruit.CFrame = CFrame.new(position) * CFrame.Angles(0, math.rad(math.random(0, 360)), 0)
	fruit.Color = zone.fruitColor
	fruit.Material = zone.fruitNeon and Enum.Material.Neon or Enum.Material.SmoothPlastic
	fruit.TopSurface = Enum.SurfaceType.Smooth
	fruit.BottomSurface = Enum.SurfaceType.Smooth
	fruit:SetAttribute("Value", value)
	fruit:SetAttribute("Owner", player.UserId)
	fruit:SetAttribute("SizeName", size.name)
	fruit:SetAttribute("FruitName", zone.fruit)
	fruit:SetAttribute("Zone", zoneIndex)
	fruit:SetAttribute("Spawned", os.clock())

	-- cabinho e folha
	local stem = Instance.new("Part")
	stem.Name = "Stem"
	stem.Size = Vector3.new(0.25, 0.6, 0.25) * size.scale
	stem.CFrame = fruit.CFrame * CFrame.new(0, s / 2 + stem.Size.Y / 2, 0)
	stem.Color = Color3.fromRGB(110, 70, 35)
	stem.CanCollide = false
	stem.Massless = true
	stem.Parent = fruit
	weldTo(fruit, stem)
	local leaf = Instance.new("Part")
	leaf.Name = "Leaf"
	leaf.Size = Vector3.new(0.7, 0.15, 0.45) * size.scale
	leaf.CFrame = stem.CFrame * CFrame.new(0.4 * size.scale, 0.1, 0) * CFrame.Angles(0, 0, math.rad(20))
	leaf.Color = Color3.fromRGB(90, 200, 60)
	leaf.CanCollide = false
	leaf.Massless = true
	leaf.Parent = fruit
	weldTo(fruit, leaf)

	-- brilho para as raras
	if size.mult >= 10 then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Color = ColorSequence.new(size.color)
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
		sparkle.Rate = 12
		sparkle.Lifetime = NumberRange.new(0.6, 1)
		sparkle.Speed = NumberRange.new(2, 4)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Parent = fruit
		local light = Instance.new("PointLight")
		light.Color = size.color
		light.Range = 12
		light.Parent = fruit
	end

	-- etiqueta
	local gui = Instance.new("BillboardGui")
	gui.Name = "Tag"
	gui.Size = UDim2.fromOffset(130, 30)
	gui.StudsOffset = Vector3.new(0, s / 2 + 1.6, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	gui.Parent = fruit
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = size.color
	label.Text = (size.name ~= "Normal" and (size.name .. "! ") or "") .. "+" .. Format.Short(value) .. " XP"
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Parent = label

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PickupPrompt"
	prompt.ActionText = "Pegar"
	prompt.ObjectText = zone.fruit
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10 + s
	prompt.RequiresLineOfSight = false
	prompt.Parent = fruit
	prompt.Triggered:Connect(function(who)
		FruitService.TryPickup(who, fruit)
	end)

	fruit.Parent = fruitsFolder
	fruit:SetNetworkOwner(nil)
	fruit.AssemblyLinearVelocity = Vector3.new(math.random(-12, 12), 18, math.random(-12, 12))

	-- encostar já pega (se a pessoa estiver de mãos livres)
	fruit.Touched:Connect(function(hit)
		local character = hit.Parent
		local who = character and Players:GetPlayerFromCharacter(character)
		if who then
			FruitService.TryPickup(who, fruit)
		end
	end)

	task.delay(Config.FruitDespawn, function()
		if fruit.Parent == fruitsFolder then
			fruit:Destroy()
		end
	end)

	if size.mult >= 10 then
		S.Game.Notify(player, ("🍎 Fruta %s! +%s XP"):format(size.name, Format.Short(value)), size.color)
	end
	return fruit
end

-- Remove a fruta que o jogador carrega e devolve as informações dela.
-- (info.chased = um chefe perseguiu o jogador durante esta carga)
function FruitService.Consume(player)
	local fruit = carrying[player]
	local chased = player:GetAttribute("ChasedThisCarry") == true
	carrying[player] = nil
	setCarryAttribute(player, nil)
	player:SetAttribute("ChasedThisCarry", nil)
	if not fruit or not fruit.Parent then
		return nil
	end
	local info = {
		value = fruit:GetAttribute("Value"),
		zone = fruit:GetAttribute("Zone"),
		size = fruit:GetAttribute("SizeName"),
		name = fruit:GetAttribute("FruitName"),
		chased = chased,
	}
	fruit:Destroy()
	return info
end

function FruitService.Drop(player)
	local fruit = carrying[player]
	carrying[player] = nil
	setCarryAttribute(player, nil)
	player:SetAttribute("ChasedThisCarry", nil)
	if fruit then
		fruit:Destroy()
	end
end

-- Derruba a fruta que o jogador carrega (ex.: pisão do boss). Ela cai no chão perto
-- dele e qualquer um pode pegar de novo. direction (opcional) = para onde ela é jogada.
function FruitService.KnockOff(player, direction)
	local fruit = carrying[player]
	carrying[player] = nil
	setCarryAttribute(player, nil)
	if not fruit or not fruit.Parent then
		return nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local origin = root and root.Position or fruit.Position

	-- solta da cabeça (a solda fica dentro da fruta; as do cabinho/folha ficam neles)
	for _, child in ipairs(fruit:GetChildren()) do
		if child:IsA("WeldConstraint") then
			child:Destroy()
		end
	end
	for _, d in ipairs(fruit:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.Massless = true
		end
	end
	fruit.Massless = false
	fruit.CanCollide = true
	fruit.Anchored = false

	local dir = direction and Vector3.new(direction.X, 0, direction.Z) or Vector3.zero
	if dir.Magnitude < 0.1 then
		local a = math.random() * math.pi * 2
		dir = Vector3.new(math.cos(a), 0, math.sin(a))
	end
	dir = dir.Unit
	fruit.CFrame = CFrame.new(origin + Vector3.new(0, 2, 0) + dir * 2)
	fruit.Parent = fruitsFolder
	pcall(fruit.SetNetworkOwner, fruit, nil)
	fruit.AssemblyLinearVelocity = dir * 14 + Vector3.new(0, 22, 0)
	fruit.AssemblyAngularVelocity = Vector3.zero

	-- liberada para qualquer um (sem a trava do dono)
	fruit:SetAttribute("Carried", nil)
	fruit:SetAttribute("Spawned", os.clock() - Config.PickupLockSeconds - 1)
	fruit:SetAttribute("BlockedUser", player.UserId)
	fruit:SetAttribute("BlockedUntil", os.clock() + 1.2)
	local prompt = fruit:FindFirstChild("PickupPrompt")
	if prompt then
		prompt.Enabled = true
	end

	-- some sozinha depois de um tempo, se ninguém pegar
	local dropId = (fruit:GetAttribute("DropId") or 0) + 1
	fruit:SetAttribute("DropId", dropId)
	task.delay(Config.FruitDespawn, function()
		if fruit.Parent == fruitsFolder and fruit:GetAttribute("DropId") == dropId then
			fruit:Destroy()
		end
	end)
	return fruit
end

function FruitService.Init(services)
	S = services
	fruitsFolder = workspace:FindFirstChild("Fruits") or Instance.new("Folder")
	fruitsFolder.Name = "Fruits"
	fruitsFolder.Parent = workspace

	Players.PlayerRemoving:Connect(function(player)
		FruitService.Drop(player)
	end)
end

return FruitService
