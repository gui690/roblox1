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

function GameService.Damage(data)
	return Config.Axes[data.Axe].damage * GameService.Mult(data) * (1 + GameService.PetPower(data))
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
	player:SetAttribute("Coins", data.Coins)
	player:SetAttribute("CPS", GameService.CPS(data))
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

	tool.Parent = player:FindFirstChild("Backpack") or player:WaitForChild("Backpack", 5)
	-- equipa automaticamente
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:EquipTool(tool)
	end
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

function Actions.BuyZone(player, data, index)
	local zone = Config.Zones[index]
	if not zone then
		return false
	end
	if data.Zones[tostring(index)] then
		return false, "Você já tem essa zona."
	end
	if not data.Zones[tostring(index - 1)] then
		return false, "Desbloqueie a zona anterior primeiro."
	end
	if not spend(player, data, zone.price) then
		return false
	end
	data.Zones[tostring(index)] = true
	return true, "🌲 " .. zone.name .. " desbloqueada!"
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
	S.Fruit.Drop(player)
	GameService.GiveAxe(player)
	S.Plot.TeleportHome(player)
	return true, ("♻️ Renasceu! Bônus agora x%s"):format(tostring(GameService.Mult(data)))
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
