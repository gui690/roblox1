--!nocheck
-- Regras do jogo: moedas, machados, ovos, pets, presentes e renascimento.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local GameService = {}
local S

----------------------------------------------------------------------
-- Cálculos
----------------------------------------------------------------------
function GameService.Mult(data)
	return 1 + data.Rebirths * Config.RebirthBonus
end

function GameService.CPS(data)
	local total = 0
	for _, pet in ipairs(data.Pets) do
		local def = Config.Pets[pet.k]
		if def then
			total += def.cps
		end
	end
	return total * GameService.Mult(data)
end

local function petByUid(data, uid)
	for i, pet in ipairs(data.Pets) do
		if pet.u == uid then
			return pet, i
		end
	end
	return nil
end

local function isEquipped(data, uid)
	for i, u in ipairs(data.Equipped) do
		if u == uid then
			return true, i
		end
	end
	return false
end

function GameService.PetPower(data)
	local total = 0
	for _, uid in ipairs(data.Equipped) do
		local pet = petByUid(data, uid)
		local def = pet and Config.Pets[pet.k]
		if def then
			total += Config.Rarities[def.rarity].power
		end
	end
	return total
end

function GameService.StrengthMult(data)
	return 1 + (data.Strength or 0) / (Config.StrengthDamageDiv or 50)
end

function GameService.Damage(data)
	return Config.Axes[data.Axe].damage * GameService.StrengthMult(data) * GameService.Mult(data) * (1 + GameService.PetPower(data))
end

----------------------------------------------------------------------
-- Força e treino
----------------------------------------------------------------------
function GameService.ZoneStrength(zoneIndex)
	return (Config.ZoneStrength and Config.ZoneStrength[zoneIndex]) or 0
end

-- Força ganha por golpe no Tronco de Treino (com todos os bônus)
function GameService.TrainGain(data)
	local level = Config.Training.levels[data.TrainLevel] or Config.Training.levels[1]
	local axeMult = (Config.AxeTrainMult and Config.AxeTrainMult[data.Axe]) or 1
	return level.gain * axeMult * GameService.Mult(data) * (1 + GameService.PetPower(data))
end

-- Progresso necessário para liberar o próximo nível do treino (nil no máximo)
function GameService.TrainNeed(data)
	local level = Config.Training.levels[data.TrainLevel]
	if not level or not Config.Training.levels[data.TrainLevel + 1] then
		return nil
	end
	return level.need
end

-- OBSOLETO (o treino não custa mais moedas): mantido só para não quebrar código antigo
function GameService.TrainNextCost(data)
	return GameService.TrainNeed(data) and 0 or nil
end

function GameService.TrainReady(data)
	local need = GameService.TrainNeed(data)
	return need ~= nil and (data.TrainProgress or 0) >= need
end

----------------------------------------------------------------------
-- Velocidade e esteira
----------------------------------------------------------------------
-- ⚡ Velocidade ganha por tick na esteira (com o bônus de renascimento)
function GameService.TreadGain(data)
	local level = Config.Treadmill.levels[data.TreadLevel] or Config.Treadmill.levels[1]
	return level.gain * GameService.Mult(data)
end

function GameService.TreadNeed(data)
	local level = Config.Treadmill.levels[data.TreadLevel]
	if not level or not Config.Treadmill.levels[data.TreadLevel + 1] then
		return nil
	end
	return level.need
end

function GameService.TreadReady(data)
	local need = GameService.TreadNeed(data)
	return need ~= nil and (data.TreadProgress or 0) >= need
end

function GameService.WalkBase(data)
	return Config.WalkSpeedFor(data.Speed or 0)
end

-- Aplica WalkBase no Humanoid (só quando muda, para não atrapalhar o Shift do cliente)
function GameService.ApplyWalkSpeed(player, data)
	data = data or S.Data.Get(player)
	if not data then
		return
	end
	local walk = GameService.WalkBase(data)
	player:SetAttribute("WalkBase", walk)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid:GetAttribute("AppliedWalkBase") ~= walk then
		humanoid:SetAttribute("AppliedWalkBase", walk)
		humanoid.WalkSpeed = walk
	end
end

-- Recalcula data.Zones a partir da Força. Devolve a lista de zonas recém-liberadas.
function GameService.SyncZones(data)
	local unlocked = {}
	local zones = { ["1"] = true }
	for i in ipairs(Config.Zones) do
		local key = tostring(i)
		if (data.Strength or 0) >= GameService.ZoneStrength(i) then
			zones[key] = true
			if not data.Zones[key] then
				table.insert(unlocked, i)
			end
		end
	end
	data.Zones = zones
	return unlocked
end

function GameService.Growth(data)
	return data.Growth[tostring(data.Egg)] or 0
end

function GameService.EggRequired(data)
	return Config.Eggs[data.Egg].growth
end

function GameService.RebirthCost(data)
	return Config.RebirthBaseCost * Config.RebirthCostGrowth ^ data.Rebirths
end

----------------------------------------------------------------------
-- Sincronização com o cliente
----------------------------------------------------------------------
function GameService.Notify(player, text, color)
	if not player or not player.Parent or not text then
		return
	end
	Remotes.Notify:FireClient(player, text, color)
end

local function updateLeaderstats(player, data)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		return
	end
	stats["💰 Moedas"].Value = Format.Short(data.Coins)
	stats["🐾 Pets"].Value = #data.Pets
	stats["♻️ Renasc."].Value = data.Rebirths
	local strength = stats:FindFirstChild("💪 Força")
	if strength then
		strength.Value = Format.Short(data.Strength or 0)
	end
end

-- Atualização leve da Força (a cada golpe no tronco): atributos + leaderstats
function GameService.UpdateStrength(player, data)
	player:SetAttribute("Strength", data.Strength)
	player:SetAttribute("TrainLevel", data.TrainLevel)
	player:SetAttribute("TrainProgress", data.TrainProgress)
	player:SetAttribute("TrainNeed", GameService.TrainNeed(data) or 0)
	local stats = player:FindFirstChild("leaderstats")
	local strength = stats and stats:FindFirstChild("💪 Força")
	if strength then
		strength.Value = Format.Short(data.Strength)
	end
end

-- Atualização leve da Velocidade (a cada tick na esteira)
function GameService.UpdateSpeed(player, data)
	player:SetAttribute("Speed", data.Speed)
	player:SetAttribute("TreadLevel", data.TreadLevel)
	player:SetAttribute("TreadProgress", data.TreadProgress)
	player:SetAttribute("TreadNeed", GameService.TreadNeed(data) or 0)
	GameService.ApplyWalkSpeed(player, data)
end

local function updateEquippedAttribute(player, data)
	local keys = {}
	for _, uid in ipairs(data.Equipped) do
		local pet = petByUid(data, uid)
		if pet then
			table.insert(keys, pet.k)
		end
	end
	player:SetAttribute("EquippedPets", table.concat(keys, ","))
end

function GameService.Sync(player)
	local data = S.Data.Get(player)
	if not data then
		return
	end
	GameService.SyncZones(data)
	player:SetAttribute("Coins", data.Coins)
	player:SetAttribute("CPS", GameService.CPS(data))
	GameService.UpdateStrength(player, data)
	GameService.UpdateSpeed(player, data)
	updateLeaderstats(player, data)
	updateEquippedAttribute(player, data)
	S.Plot.Refresh(player)
	Remotes.Data:FireClient(player, {
		Coins = data.Coins,
		Axe = data.Axe,
		Zones = data.Zones,
		Eggs = data.Eggs,
		Egg = data.Egg,
		Growth = GameService.Growth(data),
		EggRequired = GameService.EggRequired(data),
		Pets = data.Pets,
		Equipped = data.Equipped,
		Index = data.Index,
		Rebirths = data.Rebirths,
		RebirthCost = GameService.RebirthCost(data),
		GiftReadyIn = math.max(0, data.LastGift + Config.GiftCooldown - os.time()),
		CPS = GameService.CPS(data),
		Damage = GameService.Damage(data),
		Mult = GameService.Mult(data),
		PetPower = GameService.PetPower(data),
		TotalChopped = data.TotalChopped,
		TotalHatched = data.TotalHatched,
		Strength = data.Strength,
		TrainLevel = data.TrainLevel,
		TrainMaxLevel = #Config.Training.levels,
		TrainGain = GameService.TrainGain(data),
		TrainProgress = data.TrainProgress,
		TrainNeed = GameService.TrainNeed(data),
		Speed = data.Speed,
		TreadLevel = data.TreadLevel,
		TreadMaxLevel = #Config.Treadmill.levels,
		TreadGain = GameService.TreadGain(data),
		TreadProgress = data.TreadProgress,
		TreadNeed = GameService.TreadNeed(data),
		WalkBase = GameService.WalkBase(data),
		ZoneStrength = Config.ZoneStrength,
	})
end

function GameService.AddCoins(player, amount)
	local data = S.Data.Get(player)
	if not data then
		return
	end
	data.Coins += amount
	player:SetAttribute("Coins", data.Coins)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats["💰 Moedas"].Value = Format.Short(data.Coins)
	end
end

local function spend(player, data, amount)
	if data.Coins < amount then
		GameService.Notify(player, "Moedas insuficientes! Faltam $" .. Format.Short(amount - data.Coins), Color3.fromRGB(255, 90, 90))
		return false
	end
	data.Coins -= amount
	return true
end

----------------------------------------------------------------------
-- Machado (Tool)
----------------------------------------------------------------------
function GameService.GiveAxe(player)
	local data = S.Data.Get(player)
	if not data then
		return
	end
	local axeDef = Config.Axes[data.Axe]
	for _, container in ipairs({ player:FindFirstChild("Backpack"), player.Character }) do
		if container then
			local old = container:FindFirstChild("Machado")
			if old then
				old:Destroy()
			end
		end
	end

	local tool = Instance.new("Tool")
	tool.Name = "Machado"
	tool.ToolTip = axeDef.name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	-- segura o cabo pela ponta, com a lâmina para cima
	tool.GripPos = Vector3.new(0, 0, -1.4)
	tool.GripForward = Vector3.new(-1, 0, 0)
	tool.GripRight = Vector3.new(0, 1, 0)
	tool.GripUp = Vector3.new(0, 0, 1)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 0.4, 4.2)
	handle.Color = Color3.fromRGB(120, 80, 45)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local okModels, AxeModels = pcall(require, Shared:FindFirstChild("AxeModels"))
	local decorated = false
	if okModels and type(AxeModels) == "table" and AxeModels.Decorate then
		decorated = pcall(AxeModels.Decorate, tool, axeDef, data.Axe)
		if not decorated then
			-- limpa o que tiver sobrado de uma decoração que falhou
			for _, child in ipairs(tool:GetChildren()) do
				if child ~= handle then
					child:Destroy()
				end
			end
		end
	end
	if not decorated then
		GameService.SimpleAxeHead(tool, handle, axeDef)
	end

	tool.Parent = player:FindFirstChild("Backpack") or player:WaitForChild("Backpack", 5)
	-- equipa automaticamente
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:EquipTool(tool)
	end
end

-- cabeça simples (usada se AxeModels não existir ou falhar)
function GameService.SimpleAxeHead(tool, handle, axeDef)
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(0.3, 1.9, 1.4)
	head.CFrame = handle.CFrame * CFrame.new(0, 0.7, 1.5)
	head.Color = axeDef.color
	head.Material = axeDef.neon and Enum.Material.Neon or Enum.Material.Metal
	head.CanCollide = false
	head.Massless = true
	head.Parent = tool
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = head
	weld.Parent = head

	local back = Instance.new("Part")
	back.Name = "Back"
	back.Size = Vector3.new(0.5, 0.6, 0.8)
	back.CFrame = handle.CFrame * CFrame.new(0, -0.4, 1.5)
	back.Color = axeDef.color:Lerp(Color3.new(0, 0, 0), 0.3)
	back.Material = Enum.Material.Metal
	back.CanCollide = false
	back.Massless = true
	back.Parent = tool
	local weld2 = Instance.new("WeldConstraint")
	weld2.Part0 = handle
	weld2.Part1 = back
	weld2.Parent = back
end

----------------------------------------------------------------------
-- Frutas: alimentar e vender
----------------------------------------------------------------------
function GameService.Feed(player)
	local data = S.Data.Get(player)
	if not data then
		return
	end
	if not S.Fruit.IsCarrying(player) then
		GameService.Notify(player, "Corte uma árvore e traga a fruta até o ninho!", Color3.fromRGB(255, 220, 120))
		return
	end
	local required = GameService.EggRequired(data)
	if GameService.Growth(data) >= required then
		GameService.Notify(player, "O ovo já está pronto! Aperte E para chocar.", Color3.fromRGB(255, 230, 80))
		return
	end
	local info = S.Fruit.Consume(player)
	if not info then
		return
	end
	local amount = info.value * GameService.Mult(data)
	local key = tostring(data.Egg)
	data.Growth[key] = math.min(required, (data.Growth[key] or 0) + amount)
	local plot = S.Plot.Get(player)
	if plot then
		Remotes.Effect:FireClient(player, "Growth", plot.egg.Position + Vector3.new(0, 4, 0), amount)
	end
	if data.Growth[key] >= required then
		GameService.Notify(player, "🥚 Seu ovo está pronto para chocar!", Color3.fromRGB(120, 255, 120))
	end
	GameService.Sync(player)
end

function GameService.Sell(player)
	local data = S.Data.Get(player)
	if not data then
		return
	end
	if not S.Fruit.IsCarrying(player) then
		GameService.Notify(player, "Você não está carregando nenhuma fruta.", Color3.fromRGB(255, 220, 120))
		return
	end
	local info = S.Fruit.Consume(player)
	if not info then
		return
	end
	local coins = info.value * Config.SellMultiplier * GameService.Mult(data)
	GameService.AddCoins(player, coins)
	Remotes.Effect:FireClient(player, "Coins", nil, coins)
	GameService.Sync(player)
end

----------------------------------------------------------------------
-- Chocar
----------------------------------------------------------------------
local function rollPet(eggIndex)
	local egg = Config.Eggs[eggIndex]
	local total = 0
	for _, entry in ipairs(egg.pets) do
		total += entry[2]
	end
	local r = math.random() * total
	for _, entry in ipairs(egg.pets) do
		r -= entry[2]
		if r <= 0 then
			return entry[1]
		end
	end
	return egg.pets[1][1]
end

function GameService.Hatch(player)
	local data = S.Data.Get(player)
	if not data then
		return
	end
	if GameService.Growth(data) < GameService.EggRequired(data) then
		GameService.Notify(player, "O ovo ainda não está pronto.", Color3.fromRGB(255, 220, 120))
		return
	end
	if #data.Pets >= Config.MaxPets then
		GameService.Notify(player, "Inventário de pets cheio! Libere alguns pets.", Color3.fromRGB(255, 90, 90))
		return
	end
	local key = rollPet(data.Egg)
	local uid = data.NextUid
	data.NextUid += 1
	table.insert(data.Pets, { u = uid, k = key })
	local isNew = not data.Index[key]
	data.Index[key] = true
	data.Growth[tostring(data.Egg)] = 0
	data.TotalHatched += 1
	if #data.Equipped < Config.MaxEquipped then
		table.insert(data.Equipped, uid)
	end
	S.Plot.PlayHatch(player)
	Remotes.Hatched:FireClient(player, key, isNew, data.Egg)

	local def = Config.Pets[key]
	if Config.Rarities[def.rarity].rank >= 4 then
		for _, other in ipairs(Players:GetPlayers()) do
			GameService.Notify(other, ("🌟 %s chocou um %s %s!"):format(player.DisplayName, def.rarity, def.name), Config.Rarities[def.rarity].color)
		end
	end
	GameService.Sync(player)
end

----------------------------------------------------------------------
-- Ações vindas da interface
----------------------------------------------------------------------
local Actions = {}

function Actions.BuyAxe(player, data, index)
	local axe = Config.Axes[index]
	if not axe then
		return false
	end
	if index <= data.Axe then
		return false, "Você já tem um machado melhor."
	end
	if index > data.Axe + 1 then
		return false, "Compre o machado anterior primeiro."
	end
	if not spend(player, data, axe.price) then
		return false
	end
	data.Axe = index
	GameService.GiveAxe(player)
	return true, "🪓 Comprou " .. axe.name .. "!"
end

-- Zonas não são mais compradas: liberam sozinhas com a Força.
function Actions.BuyZone(player, data, index)
	local zone = Config.Zones[index]
	if not zone then
		return false
	end
	local need = GameService.ZoneStrength(index)
	if (data.Strength or 0) >= need then
		return true, "🌲 " .. zone.name .. " já está liberada!"
	end
	return false, ("💪 %s libera com %s de Força! Treine no Tronco de Treino da sua base."):format(zone.name, Format.Short(need))
end

-- Procura no workspace.Plots o modelo do jogador com o atributo pedido
local function findOwnedModel(player, attribute)
	local plots = workspace:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	for _, inst in ipairs(plots:GetDescendants()) do
		if inst:IsA("Model") and inst:GetAttribute(attribute) and inst:GetAttribute("Owner") == player.UserId then
			return inst
		end
	end
	return nil
end
GameService.FindOwnedModel = findOwnedModel

local function fireLevelUp(player, attribute, partName, level)
	local model = findOwnedModel(player, attribute)
	if not model then
		return
	end
	local part = (partName and model:FindFirstChild(partName, true)) or model.PrimaryPart
	local pos = part and part:IsA("BasePart") and part.Position or model:GetPivot().Position
	Remotes.Effect:FireClient(player, "LevelUp", pos + Vector3.new(0, 4, 0), level)
end

-- Treino GRÁTIS: libera quando o progresso enche a barra
function Actions.UpgradeTraining(player, data)
	local need = GameService.TrainNeed(data)
	if not need then
		return false, "🪓 Seu treino já está no nível máximo!"
	end
	if (data.TrainProgress or 0) < need then
		return false, ("🪓 Treine mais! %s / %s"):format(Format.Short(data.TrainProgress or 0), Format.Short(need))
	end
	data.TrainLevel += 1
	data.TrainProgress = 0
	fireLevelUp(player, "TrainingStump", nil, data.TrainLevel)
	return true, ("🪓 Treino nível %d! Agora +%s 💪 por golpe."):format(data.TrainLevel, Format.Short(GameService.TrainGain(data)))
end

-- Esteira GRÁTIS: mesma regra do treino
function Actions.UpgradeTreadmill(player, data)
	local need = GameService.TreadNeed(data)
	if not need then
		return false, "⚡ Sua esteira já está no nível máximo!"
	end
	if (data.TreadProgress or 0) < need then
		return false, ("⚡ Corra mais na esteira! %s / %s"):format(Format.Short(data.TreadProgress or 0), Format.Short(need))
	end
	data.TreadLevel += 1
	data.TreadProgress = 0
	fireLevelUp(player, "Treadmill", "Belt", data.TreadLevel)
	return true, ("⚡ Esteira nível %d! Agora +%s ⚡ por passo."):format(data.TreadLevel, Format.Short(GameService.TreadGain(data)))
end

function Actions.BuyEgg(player, data, index)
	local egg = Config.Eggs[index]
	if not egg then
		return false
	end
	if data.Eggs[tostring(index)] then
		data.Egg = index
		return true, "🥚 " .. egg.name .. " no ninho!"
	end
	if not data.Eggs[tostring(index - 1)] then
		return false, "Compre o ovo anterior primeiro."
	end
	if not spend(player, data, egg.price) then
		return false
	end
	data.Eggs[tostring(index)] = true
	data.Egg = index
	return true, "🥚 Comprou " .. egg.name .. "!"
end

function Actions.Equip(player, data, uid)
	local pet = petByUid(data, uid)
	if not pet then
		return false
	end
	if isEquipped(data, uid) then
		return false
	end
	if #data.Equipped >= Config.MaxEquipped then
		return false, "Máximo de " .. Config.MaxEquipped .. " pets equipados."
	end
	table.insert(data.Equipped, uid)
	return true
end

function Actions.Unequip(player, data, uid)
	local equipped, i = isEquipped(data, uid)
	if not equipped then
		return false
	end
	table.remove(data.Equipped, i)
	return true
end

function Actions.EquipBest(player, data)
	local list = table.clone(data.Pets)
	table.sort(list, function(a, b)
		local da, db = Config.Pets[a.k], Config.Pets[b.k]
		local ra, rb = Config.Rarities[da.rarity].rank, Config.Rarities[db.rarity].rank
		if ra ~= rb then
			return ra > rb
		end
		return da.cps > db.cps
	end)
	data.Equipped = {}
	for i = 1, math.min(Config.MaxEquipped, #list) do
		table.insert(data.Equipped, list[i].u)
	end
	return true, "Melhores pets equipados!"
end

function Actions.DeletePet(player, data, uid)
	local pet, index = petByUid(data, uid)
	if not pet then
		return false
	end
	local equipped, ei = isEquipped(data, uid)
	if equipped then
		table.remove(data.Equipped, ei)
	end
	table.remove(data.Pets, index)
	local refund = Config.Pets[pet.k].cps * Config.DeletePetRefund * GameService.Mult(data)
	data.Coins += refund
	return true, "Pet liberado! +$" .. Format.Short(refund)
end

function Actions.ClaimGift(player, data)
	local wait = data.LastGift + Config.GiftCooldown - os.time()
	if wait > 0 then
		return false, "🎁 Próximo presente em " .. Format.Time(wait)
	end
	data.LastGift = os.time()
	local reward = math.floor(100 * GameService.Mult(data) + GameService.CPS(data) * 120 * (1 + math.random()))
	data.Coins += reward
	Remotes.Effect:FireClient(player, "Coins", nil, reward)
	return true, "🎁 Presente: +$" .. Format.Short(reward) .. "!"
end

function Actions.Rebirth(player, data)
	local cost = GameService.RebirthCost(data)
	if data.Coins < cost then
		return false, "Precisa de $" .. Format.Short(cost) .. " para renascer."
	end
	data.Rebirths += 1
	data.Coins = 0
	data.Axe = 1
	data.Zones = { ["1"] = true }
	data.Strength = 0
	data.TrainLevel = 1
	data.TrainProgress = 0
	data.Speed = 0
	data.TreadLevel = 1
	data.TreadProgress = 0
	S.Fruit.Drop(player)
	GameService.GiveAxe(player)
	S.Plot.TeleportHome(player)
	return true, ("♻️ Renasceu! Bônus agora x%s (Força, Velocidade, treino e esteira zerados, pets mantidos)"):format(tostring(GameService.Mult(data)))
end

-- Executa uma ação (como se viesse da interface): avisa o resultado e sincroniza.
function GameService.RunAction(player, action, arg)
	local handler = Actions[action]
	local data = S.Data.Get(player)
	if not handler or not data then
		return false
	end
	local ok, message = handler(player, data, arg)
	if message then
		GameService.Notify(player, message, ok and Color3.fromRGB(120, 255, 120) or Color3.fromRGB(255, 120, 120))
	end
	GameService.Sync(player)
	return ok
end

function GameService.Init(services)
	S = services

	Remotes.Action.OnServerInvoke = function(player, action, arg)
		local handler = Actions[action]
		local data = S.Data.Get(player)
		if type(action) ~= "string" or not handler or not data then
			return false
		end
		if arg ~= nil and type(arg) ~= "number" then
			return false
		end
		local ok, message = handler(player, data, arg)
		if message then
			GameService.Notify(player, message, ok and Color3.fromRGB(120, 255, 120) or Color3.fromRGB(255, 120, 120))
		end
		GameService.Sync(player)
		return ok
	end

	-- WalkSpeed vem da ⚡ Velocidade (o personagem começa lento)
	local function hookPlayer(player)
		player.CharacterAdded:Connect(function(character)
			local humanoid = character:WaitForChild("Humanoid", 10)
			if humanoid then
				humanoid:SetAttribute("AppliedWalkBase", nil)
				GameService.ApplyWalkSpeed(player)
			end
		end)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			GameService.ApplyWalkSpeed(player)
		end
	end
	Players.PlayerAdded:Connect(hookPlayer)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(hookPlayer, player)
	end

	-- Barracas da praça
	local prompts = S.MapRefs.Prompts
	prompts.Sell.Triggered:Connect(function(player)
		GameService.Sell(player)
	end)
	S.MapRefs.SellPad.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if player and S.Fruit.IsCarrying(player) then
			GameService.Sell(player)
		end
	end)
	prompts.Gift.Triggered:Connect(function(player)
		local data = S.Data.Get(player)
		if data then
			local ok, message = Actions.ClaimGift(player, data)
			GameService.Notify(player, message, ok and Color3.fromRGB(120, 255, 120) or Color3.fromRGB(255, 220, 120))
			GameService.Sync(player)
		end
	end)
end

return GameService
