--!nocheck
-- Regras do jogo: moedas, machados, ovo do ninho, chocadeiras, cercado, pets,
-- presentes e renascimento.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local GameService = {}
local S

local GREEN = Color3.fromRGB(120, 255, 120)
local RED = Color3.fromRGB(255, 90, 90)
local YELLOW = Color3.fromRGB(255, 220, 120)

----------------------------------------------------------------------
-- Pets
----------------------------------------------------------------------
function GameService.Mult(data)
	return 1 + data.Rebirths * Config.RebirthBonus
end

local function petByUid(data, uid)
	if uid == nil then
		return nil
	end
	for i, pet in ipairs(data.Pets) do
		if pet.u == uid then
			return pet, i
		end
	end
	return nil
end
GameService.PetByUid = petByUid

local function isEquipped(data, uid)
	for i, u in ipairs(data.Equipped) do
		if u == uid then
			return true, i
		end
	end
	return false
end

-- Multiplicador do pet: dourado (fusão) * mutação de cor * mutação de tamanho
local function goldenMult(pet)
	return Config.PetMult(pet)
end
GameService.GoldenMult = goldenMult

-- Renda base de UM pet (sem renascimento), com o bônus dourado
local function petBaseCPS(pet)
	local def = pet and Config.Pets[pet.k]
	return def and def.cps * goldenMult(pet) or 0
end
GameService.PetBaseCPS = petBaseCPS

-- Moedas por segundo de UM pet (com o bônus de renascimento e dourado)
function GameService.PetCPS(data, pet)
	return petBaseCPS(pet) * GameService.Mult(data)
end

----------------------------------------------------------------------
-- Cercado (pen): chocadeiras e pets farmando
----------------------------------------------------------------------
function GameService.PenDef(data)
	return Config.Pen.levels[data.PenLevel or 1] or Config.Pen.levels[1]
end

function GameService.PenSlots(data)
	return GameService.PenDef(data).slots
end

function GameService.PenPetCap(data)
	return GameService.PenDef(data).pets
end

-- Preço do próximo nível do cercado (nil no máximo)
function GameService.PenNextCost(data)
	local nextLevel = Config.Pen.levels[(data.PenLevel or 1) + 1]
	return nextLevel and nextLevel.cost or nil
end

-- Pets que farmam no cercado: os melhores (cps), sem o que segue o jogador,
-- até a capacidade do cercado. Devolve a lista de uids.
function GameService.PetsInPen(data)
	local list = {}
	for _, pet in ipairs(data.Pets) do
		if pet.p == true and Config.Pets[pet.k] then
			table.insert(list, pet)
		end
	end
	table.sort(list, function(a, b)
		local ca, cb = petBaseCPS(a), petBaseCPS(b)
		if ca ~= cb then
			return ca > cb
		end
		return a.u < b.u
	end)
	local uids = {}
	for i = 1, math.min(#list, GameService.PenPetCap(data)) do
		table.insert(uids, list[i].u)
	end
	return uids
end

-- Renda por segundo: pets no cercado (até a capacidade) + o pet que segue o jogador
function GameService.CPS(data)
	local total = 0
	for _, uid in ipairs(GameService.PetsInPen(data)) do
		total += petBaseCPS(petByUid(data, uid))
	end
	return total * GameService.Mult(data)
end

function GameService.PetPower(data)
	local total = 0
	for _, uid in ipairs(data.Equipped) do
		local pet = petByUid(data, uid)
		local def = pet and Config.Pets[pet.k]
		if def then
			total += Config.Rarities[def.rarity].power * (def.powerMult or 1) * goldenMult(pet)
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
-- Zonas: precisam de 💪 Força E ⚡ Velocidade (nunca moedas)
----------------------------------------------------------------------
function GameService.ZoneStrength(zoneIndex)
	return (Config.ZoneStrength and Config.ZoneStrength[zoneIndex]) or 0
end

function GameService.ZoneSpeed(zoneIndex)
	return (Config.ZoneSpeed and Config.ZoneSpeed[zoneIndex]) or 0
end

function GameService.ZoneUnlocked(data, zoneIndex)
	return (data.Strength or 0) >= GameService.ZoneStrength(zoneIndex) and (data.Speed or 0) >= GameService.ZoneSpeed(zoneIndex)
end

-- Texto do que falta para a zona ("💪 1K de Força e ⚡ 350 de Velocidade"); nil se liberada
function GameService.ZoneMissing(data, zoneIndex)
	local parts = {}
	local needStrength = GameService.ZoneStrength(zoneIndex)
	local needSpeed = GameService.ZoneSpeed(zoneIndex)
	if (data.Strength or 0) < needStrength then
		table.insert(parts, ("💪 %s de Força"):format(Format.Short(needStrength)))
	end
	if (data.Speed or 0) < needSpeed then
		table.insert(parts, ("⚡ %s de Velocidade"):format(Format.Short(needSpeed)))
	end
	if #parts == 0 then
		return nil
	end
	return table.concat(parts, " e ")
end

-- Primeira zona ainda trancada (nil se todas liberadas)
function GameService.NextZone(data)
	for i in ipairs(Config.Zones) do
		if not GameService.ZoneUnlocked(data, i) then
			return i
		end
	end
	return nil
end

-- Recalcula data.Zones (e os tipos de ovo liberados). Devolve as zonas recém-liberadas.
function GameService.SyncZones(data)
	local unlocked = {}
	local zones = { ["1"] = true }
	local best = 1
	for i in ipairs(Config.Zones) do
		local key = tostring(i)
		if i == 1 or GameService.ZoneUnlocked(data, i) then
			zones[key] = true
			best = i
			if not data.Zones[key] then
				table.insert(unlocked, i)
			end
		end
	end
	data.Zones = zones
	-- criaturas pagas: sempre na versão da maior zona já liberada (renascer não diminui)
	data.PaidZone = math.max(tonumber(data.PaidZone) or 1, best)
	for _, pet in ipairs(data.Pets) do
		local def = Config.Pets[pet.k]
		if def and def.paid then
			pet.k = Config.PaidPetKey(def.paid, data.PaidZone)
			data.Index[pet.k] = true
		end
	end
	-- cada zona libera o ovo dela (ovos comprados em saves antigos continuam)
	for i in ipairs(Config.Eggs) do
		if zones[tostring(i)] then
			data.Eggs[tostring(i)] = true
		end
	end
	-- (a fase do ovo do ninho muda com a fruta dada, não com a zona liberada)
	if #unlocked > 0 and Config.Eggs[best] and best > (data.Egg or 1) then
		data.Egg = best
	end
	return unlocked
end

-- Avisa as zonas recém-liberadas (usado pelo treino e pela esteira)
function GameService.NotifyUnlocked(player, unlocked)
	for _, zoneIndex in ipairs(unlocked) do
		local zone = Config.Zones[zoneIndex]
		GameService.Notify(player, ("🌲 %s liberada! Você já tem Força e Velocidade para ir lá."):format(zone.name), GREEN)
	end
end

----------------------------------------------------------------------
-- Treino (Força) e esteira (Velocidade): níveis comprados com moedas
----------------------------------------------------------------------
-- Força ganha por golpe no Tronco de Treino (com todos os bônus)
function GameService.TrainGain(data)
	local level = Config.Training.levels[data.TrainLevel] or Config.Training.levels[1]
	local axeMult = (Config.AxeTrainMult and Config.AxeTrainMult[data.Axe]) or 1
	return level.gain * axeMult * GameService.Mult(data) * (1 + GameService.PetPower(data))
end

-- Preço do próximo nível do treino (nil no máximo)
function GameService.TrainNextCost(data)
	local nextLevel = Config.Training.levels[(data.TrainLevel or 1) + 1]
	return nextLevel and nextLevel.cost or nil
end

-- OBSOLETO (não existe mais barra de progresso): sempre nil
function GameService.TrainNeed(_data)
	return nil
end

-- Tem moedas para o próximo nível do treino?
function GameService.TrainReady(data)
	local cost = GameService.TrainNextCost(data)
	return cost ~= nil and data.Coins >= cost
end

-- ⚡ Velocidade ganha por tick na esteira (com o bônus de renascimento)
function GameService.TreadGain(data)
	local level = Config.Treadmill.levels[data.TreadLevel] or Config.Treadmill.levels[1]
	return level.gain * GameService.Mult(data)
end

function GameService.TreadNextCost(data)
	local nextLevel = Config.Treadmill.levels[(data.TreadLevel or 1) + 1]
	return nextLevel and nextLevel.cost or nil
end

function GameService.TreadNeed(_data)
	return nil
end

function GameService.TreadReady(data)
	local cost = GameService.TreadNextCost(data)
	return cost ~= nil and data.Coins >= cost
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

function GameService.RebirthCost(data)
	return Config.RebirthBaseCost * Config.RebirthCostGrowth ^ data.Rebirths
end

----------------------------------------------------------------------
-- Ovo do ninho: nível 1..25 com XP (frutas + XP/s do ninho)
----------------------------------------------------------------------
-- cada ninho tem o próprio nível (NestLevels[i])
function GameService.NestLvl(data, i)
	i = math.floor(tonumber(i) or 1)
	return (data.NestLevels and data.NestLevels[i]) or (i == 1 and data.NestLevel) or 1
end

function GameService.NestDef(data, i)
	return Config.Nest.levels[GameService.NestLvl(data, i)] or Config.Nest.levels[1]
end

-- XP/s que o ninho i dá ao ovo (com o bônus de renascimento)
function GameService.NestXPS(data, i)
	return GameService.NestDef(data, i).xps * GameService.Mult(data)
end

-- Preço do próximo nível do ninho i (nil no máximo)
function GameService.NestNextCost(data, i)
	local nextLevel = Config.Nest.levels[GameService.NestLvl(data, i) + 1]
	return nextLevel and nextLevel.cost or nil
end

-- Resumo do ovo do ninho (vai no snapshot)
-- ovo do ninho i (1..NestsUnlocked); nil se o ninho estiver trancado
function GameService.NestEggAt(data, i)
	i = math.floor(tonumber(i) or 1)
	if i == 1 then
		return data.NestEgg
	end
	return data.Nests and data.Nests[i] or nil
end

function GameService.NestUnlockCost(data)
	return Config.NestSlotCosts and Config.NestSlotCosts[(data.NestsUnlocked or 1) + 1] or nil
end

function GameService.NestInfo(data, i)
	local nest = GameService.NestEggAt(data, i or 1) or { egg = data.Egg or 1, level = 1, xp = 0 }
	local lvl = GameService.NestLvl(data, i)
	local nextLevel = Config.Nest.levels[lvl + 1]
	local odds = {}
	for r, chance in ipairs(Config.EggLevelOdds(nest.level)) do
		odds[r] = { r, chance, rarity = r, name = Config.RarityOrder[r], chance = chance }
	end
	return {
		egg = nest.egg,
		level = nest.level,
		maxLevel = Config.EggMaxLevel,
		xp = nest.xp,
		need = Config.EggLevelNeed(nest.egg, nest.level),
		xpPerSec = GameService.NestXPS(data, i),
		odds = odds,
		nestLevel = lvl,
		nestMaxLevel = #Config.Nest.levels,
		nestNextCost = nextLevel and nextLevel.cost or nil,
		nextXpPerSec = nextLevel and nextLevel.xps * GameService.Mult(data) or nil,
		index = i or 1,
	}
end

-- Ovo do inventário com maior nível (depois o ovo mais avançado)
function GameService.BestEgg(data)
	local best, bestIndex
	for i, e in ipairs(data.EggInv) do
		if not best or e.level > best.level or (e.level == best.level and e.egg > best.egg) then
			best, bestIndex = e, i
		end
	end
	return best, bestIndex
end

local function eggInvIndex(data, id)
	for i, e in ipairs(data.EggInv) do
		if e.id == id then
			return e, i
		end
	end
	return nil
end

-- Estado de uma chocadeira: "locked" | "empty" | "running" | "ready", entrada, segundos restantes
function GameService.IncubatorState(data, slot)
	slot = tonumber(slot)
	if not slot or slot < 1 then
		return "locked"
	end
	if slot > GameService.PenSlots(data) then
		return "locked"
	end
	local entry = data.Incubators[tostring(slot)]
	if not entry then
		return "empty"
	end
	local remaining = math.max(0, entry.startedAt + entry.duration - os.time())
	return remaining > 0 and "running" or "ready", entry, remaining
end

-- Lista das chocadeiras ocupadas para o cliente
function GameService.IncubatorList(data)
	local list = {}
	for key, entry in pairs(data.Incubators) do
		local slot = tonumber(key)
		local remaining = math.max(0, entry.startedAt + entry.duration - os.time())
		table.insert(list, {
			slot = slot,
			id = entry.id,
			egg = entry.egg,
			level = entry.level,
			duration = entry.duration,
			remaining = remaining,
			ready = remaining <= 0,
		})
	end
	table.sort(list, function(a, b)
		return a.slot < b.slot
	end)
	return list
end

-- Primeira vez que morre para um boss? Marca e devolve true só na primeira.
function GameService.ConsumeBossScare(player)
	local data = S.Data.Get(player)
	if not data or data.BossScareSeen then
		return false
	end
	data.BossScareSeen = true
	return true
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
	player:SetAttribute("AxeLevel", data.Axe or 1) -- aura (Aura.luau no cliente)
	local strength = stats:FindFirstChild("💪 Força")
	if strength then
		strength.Value = Format.Short(data.Strength or 0)
	end
end

-- Atualização leve da Força (a cada golpe no tronco): atributos + leaderstats
function GameService.UpdateStrength(player, data)
	player:SetAttribute("Strength", data.Strength)
	player:SetAttribute("TrainLevel", data.TrainLevel)
	player:SetAttribute("TrainNextCost", GameService.TrainNextCost(data) or 0)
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
	player:SetAttribute("TreadNextCost", GameService.TreadNextCost(data) or 0)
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
	local follower = nil -- pets não seguem mais o jogador
	player:SetAttribute("Following", "")
	player:SetAttribute("FollowingKey", follower and follower.k or "")
	player:SetAttribute("FollowingGolden", follower ~= nil and follower.golden == true)
	player:SetAttribute("FollowingMutation", follower and follower.m or "")
	player:SetAttribute("FollowingSize", follower and follower.s or "")
end

-- [i] = true/false para cada zona (lista de teleporte do cliente)
local function zoneUnlockedList(data)
	local list = {}
	for i in ipairs(Config.Zones) do
		list[i] = GameService.ZoneUnlocked(data, i)
	end
	return list
end

-- Pets para o cliente: { u, k, golden, m, s, cps } (cps com renascimento e mutações)
local function petsSnapshot(data)
	local list = {}
	for i, pet in ipairs(data.Pets) do
		list[i] = { u = pet.u, k = pet.k, golden = pet.golden, m = pet.m, s = pet.s, p = pet.p, cps = GameService.PetCPS(data, pet) }
	end
	return list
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
	if S.Tools then
		S.Tools.Sync(player, data)
	end
	local nest = GameService.NestInfo(data, 1)
	local nestList = {}
	for i = 1, data.NestsUnlocked or 1 do
		nestList[i] = GameService.NestInfo(data, i)
	end
	Remotes.Data:FireClient(player, {
		Nests = nestList,
		NestsUnlocked = data.NestsUnlocked or 1,
		NestSlots = Config.NestSlots,
		NestUnlockCost = GameService.NestUnlockCost(data),
		Coins = data.Coins,
		Axe = data.Axe,
		Zones = data.Zones,
		Eggs = data.Eggs,
		Egg = data.Egg,
		NestEgg = nest,
		EggInv = data.EggInv,
		EggInvMax = Config.EggInvMax,
		Incubators = GameService.IncubatorList(data),
		PenLevel = data.PenLevel,
		PenMaxLevel = #Config.Pen.levels,
		PenSlots = GameService.PenSlots(data),
		PenPetCap = GameService.PenPetCap(data),
		PenNextCost = GameService.PenNextCost(data),
		PetsInPen = GameService.PetsInPen(data),
		Following = nil, -- os pets não seguem mais o jogador
		Pets = petsSnapshot(data),
		Equipped = data.Equipped,
		Index = data.Index,
		PaidPets = data.PaidPets,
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
		TrainNextCost = GameService.TrainNextCost(data),
		Speed = data.Speed,
		TreadLevel = data.TreadLevel,
		TreadMaxLevel = #Config.Treadmill.levels,
		TreadGain = GameService.TreadGain(data),
		TreadNextCost = GameService.TreadNextCost(data),
		WalkBase = GameService.WalkBase(data),
		ZoneStrength = Config.ZoneStrength,
		ZoneSpeed = Config.ZoneSpeed,
		NextZone = GameService.NextZone(data),
		BossScareSeen = data.BossScareSeen,
		OfflinePending = data.OfflinePending,
		Daily = GameService.DailyInfo(data),
		TotalCoins = data.TotalCoins,
		ZoneUnlocked = zoneUnlockedList(data),
		TeleportCooldown = Config.TeleportCooldown,
		GoldenMult = Config.GoldenMult,
		ServerTime = os.time(),
	})
end

function GameService.AddCoins(player, amount)
	local data = S.Data.Get(player)
	if not data then
		return
	end
	data.Coins += amount
	if amount > 0 then
		data.TotalCoins = (data.TotalCoins or 0) + amount
	end
	player:SetAttribute("Coins", data.Coins)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats["💰 Moedas"].Value = Format.Short(data.Coins)
	end
end

local function spend(player, data, amount)
	if data.Coins < amount then
		GameService.Notify(player, "Moedas insuficientes! Faltam $" .. Format.Short(amount - data.Coins), RED)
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
	-- segura o cabo pela ponta, inclinado 45° para a frente e para cima, cabeça do machado
	-- à frente do corpo e lâmina para a frente/baixo (não cobre a cabeça do personagem).
	-- Handle: cabo ao longo de Z, lâmina em +Y. Mão (RightGrip): X direita, Y frente, Z cima.
	do
		local a = math.rad(45)
		local shaft = Vector3.new(0, math.cos(a), math.sin(a))
		local blade = Vector3.new(0, math.sin(a), -math.cos(a))
		local rot = CFrame.fromMatrix(Vector3.zero, Vector3.new(1, 0, 0), blade, shaft)
		tool.Grip = CFrame.new(0, 0, -1.4) * rot:Inverse()
	end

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
-- Frutas: alimentar o ovo (sem limite) e vender
----------------------------------------------------------------------
local function nestPosition(player, i)
	local pos = S.Plot.NestPosition and S.Plot.NestPosition(player, i)
	return pos and (pos + Vector3.new(0, 4, 0)) or nil
end

-- ninho liberado mais perto do jogador (para ações sem índice)
local function nearestNest(player, data)
	local best, bestD = 1, math.huge
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return 1
	end
	for i = 1, data.NestsUnlocked or 1 do
		local pos = S.Plot.NestPosition and S.Plot.NestPosition(player, i)
		if pos then
			local d = (pos - root.Position).Magnitude
			if d < bestD then
				best, bestD = i, d
			end
		end
	end
	return best
end

local function rootPosition(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root and root.Position or nil
end
GameService.RootPosition = rootPosition

function GameService.Feed(player, nestIndex)
	local data = S.Data.Get(player)
	if not data then
		return
	end
	nestIndex = math.floor(tonumber(nestIndex) or nearestNest(player, data))
	local nest = GameService.NestEggAt(data, nestIndex)
	if not nest then
		GameService.Notify(player, "🔒 Esse ninho está trancado! Compre para usar.", YELLOW)
		return
	end
	if not S.Fruit.IsCarrying(player) then
		GameService.Notify(player, "Corte uma árvore e traga a fruta até o ninho!", YELLOW)
		return
	end
	local escaped = player:GetAttribute("ChasedThisCarry") == true
	local info = S.Fruit.Consume(player)
	if not info then
		return
	end
	player:SetAttribute("ChasedThisCarry", nil)
	local gained = (tonumber(info.value) or 0) * GameService.Mult(data)
	if escaped then
		gained *= Config.EscapeEggMult or 2
	end
	-- a fruta decide a fase do ovo: fruta de uma fase maior faz o ovo subir
	-- para ela (nunca volta para uma fase menor)
	local fruitZone = math.floor(tonumber(info.zone) or 0)
	if Config.Eggs[fruitZone] and fruitZone > (nest.egg or 1) then
		nest.egg = fruitZone
		GameService.Notify(player, ("🥚 O ovo do ninho %d virou %s!"):format(nestIndex, Config.Eggs[fruitZone].name), Color3.fromRGB(255, 220, 120))
	end
	nest.xp += gained
	local levels = Config.EggApplyXP(nest)
	local pos = nestPosition(player, nestIndex)
	if pos then
		Remotes.Effect:FireClient(player, "Growth", pos, gained)
		Remotes.Effect:FireClient(player, "EggFeed", pos, nest.level)
	end
	-- 😎 trouxe a fruta fugindo do chefe: bônus de moedas e XP x2
	if escaped then
		local coins = (info.value or 0) * (Config.EscapeCoinMult or 2) * GameService.Mult(data)
		GameService.AddCoins(player, coins)
		Remotes.Effect:FireClient(player, "Escape", pos or rootPosition(player), coins)
		Remotes.Effect:FireClient(player, "Coins", nil, coins)
		GameService.Notify(player, ("😎 Escapou do chefe! Bônus x2! +$%s"):format(Format.Short(coins)), Color3.fromRGB(255, 200, 60))
	end
	if levels > 0 then
		GameService.EggLeveled(player, data, nestIndex)
	end
	GameService.Sync(player)
end

-- Efeito + aviso quando o ovo do ninho sobe de nível
function GameService.EggLeveled(player, data, i)
	local nest = GameService.NestEggAt(data, i or 1)
	if not nest then
		return
	end
	local pos = nestPosition(player, i or 1)
	if pos then
		Remotes.Effect:FireClient(player, "EggLevelUp", pos, nest.level)
	end
	if nest.level >= Config.EggMaxLevel then
		GameService.Notify(player, ("🥚 Ovo no nível máximo (%d)! Recolha e coloque no chão do cercado."):format(nest.level), YELLOW)
	end
end

-- Compatibilidade: o antigo "chocar no ninho" agora recolhe o ovo
function GameService.Hatch(player)
	return GameService.RunAction(player, "CollectEgg")
end

function GameService.Sell(player)
	local data = S.Data.Get(player)
	if not data then
		return
	end
	if not S.Fruit.IsCarrying(player) then
		GameService.Notify(player, "Você não está carregando nenhuma fruta.", YELLOW)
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
-- Chocar (sorteio com as chances do nível do ovo)
----------------------------------------------------------------------
local function rollPet(eggIndex, level)
	local odds = Config.EggOdds(eggIndex, level)
	local r = math.random() * 100
	for _, entry in ipairs(odds) do
		r -= entry.chance
		if r <= 0 then
			return entry.key
		end
	end
	return odds[#odds].key
end
GameService.RollPet = rollPet

-- Cria o pet no inventário e avisa o cliente (Remotes.Hatched). Devolve key, uid.
local function givePet(player, data, key, eggIndex, level)
	local uid = data.NextUid
	data.NextUid += 1
	local m = Config.RollMutation(Config.ColorMutations, level)
	local sz = Config.RollMutation(Config.SizeMutations, level)
	table.insert(data.Pets, { u = uid, k = key, m = m, s = sz })
	local isNew = not data.Index[key]
	data.Index[key] = true
	data.TotalHatched += 1
	-- o pet novo vai para a mochila; o jogador leva e solta no cercado
	Remotes.Hatched:FireClient(player, key, isNew, eggIndex, level, m, sz)
	local def = Config.Pets[key]
	local pet = { k = key, m = m, s = sz }
	local colorMut = Config.ColorMutationByKey[m]
	local sizeMut = Config.SizeMutationByKey[sz]
	-- aviso global: raridade alta, mutação de cor rara (sombra+) ou tamanho enorme+
	local rareMutation = (colorMut and colorMut.mult >= 10) or (sizeMut and sizeMut.mult >= 15) or (colorMut and sizeMut)
	if Config.Rarities[def.rarity].rank >= 5 or rareMutation then
		local color = colorMut and colorMut.color or Config.Rarities[def.rarity].color
		local tag = ""
		if colorMut or sizeMut then
			tag = (" (%s x%s)"):format((sizeMut and sizeMut.emoji or "") .. (colorMut and colorMut.emoji or ""), Format.Short(Config.PetMult(pet)))
		end
		for _, other in ipairs(Players:GetPlayers()) do
			GameService.Notify(other, ("🌟 %s chocou um %s %s!%s"):format(player.DisplayName, def.rarity, Config.PetDisplayName(pet, def), tag), color)
		end
	end
	return key, uid
end

----------------------------------------------------------------------
-- Ações vindas da interface
----------------------------------------------------------------------
local Actions = {}
GameService.Actions = Actions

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

-- Zonas não são compradas: liberam com Força E Velocidade.
function Actions.BuyZone(player, data, index)
	local zone = Config.Zones[index]
	if not zone then
		return false
	end
	local missing = GameService.ZoneMissing(data, index)
	if not missing then
		return true, "🌲 " .. zone.name .. " já está liberada!"
	end
	return false, ("🔒 %s precisa de %s! Treine no tronco e corra na esteira da sua base."):format(zone.name, missing)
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

-- Nível do treino: comprado com moedas
function Actions.UpgradeTraining(player, data)
	local cost = GameService.TrainNextCost(data)
	if not cost then
		return false, "🪓 Seu treino já está no nível máximo!"
	end
	if not spend(player, data, cost) then
		return false
	end
	data.TrainLevel += 1
	fireLevelUp(player, "TrainingStump", nil, data.TrainLevel)
	return true, ("🪓 Treino nível %d! Agora +%s 💪 por golpe."):format(data.TrainLevel, Format.Short(GameService.TrainGain(data)))
end

-- Nível da esteira: comprado com moedas
function Actions.UpgradeTreadmill(player, data)
	local cost = GameService.TreadNextCost(data)
	if not cost then
		return false, "⚡ Sua esteira já está no nível máximo!"
	end
	if not spend(player, data, cost) then
		return false
	end
	data.TreadLevel += 1
	fireLevelUp(player, "Treadmill", "Belt", data.TreadLevel)
	return true, ("⚡ Esteira nível %d! Agora +%s ⚡ por passo."):format(data.TreadLevel, Format.Short(GameService.TreadGain(data)))
end

-- (antigo) escolher o ovo do ninho: agora a fase vem da fruta dada no ninho.
-- Se o ovo atual já tem pontos, a troca vale para o próximo ovo.
function Actions.SelectEgg(_player, _data, _index)
	return false, "🍎 A fase do ovo muda com a fruta que você dá no ninho!"
end

-- Compatibilidade: ovos não são mais comprados
Actions.BuyEgg = Actions.SelectEgg

-- Ovo na mão = Tool de ovo equipada (ToolService)
function GameService.HeldEggId(player)
	local tool = S.Tools and S.Tools.Equipped(player)
	return tool and tool:GetAttribute("EggId") or nil
end

function GameService.DropHeldEgg(player)
	-- compatibilidade: o ovo agora é uma Tool da mochila (some sozinha ao ser usada)
end

-- Recolhe o ovo do ninho: ele vai para a mão do jogador, que leva até uma chocadeira
function Actions.CollectEgg(player, data, nestIndex)
	nestIndex = math.floor(tonumber(nestIndex) or nearestNest(player, data))
	local nest = GameService.NestEggAt(data, nestIndex)
	if not nest then
		return false, "🔒 Esse ninho está trancado!"
	end
	if (nest.level or 1) <= 1 and (nest.xp or 0) <= 0 then
		return false, "🍎 Alimente o ovo com frutas antes de recolher!"
	end
	if #data.EggInv >= Config.EggInvMax then
		return false, ("🥚 Inventário de ovos cheio (%d)! Coloque ovos no cercado."):format(Config.EggInvMax)
	end
	local id = "e" .. data.NextEggId
	data.NextEggId += 1
	table.insert(data.EggInv, { id = id, egg = nest.egg, level = nest.level })
	local fresh = { egg = 1, level = 1, xp = 0 } -- recomeça na fase 1 (sobe com a fruta)
	data.Nests[nestIndex] = fresh
	if nestIndex == 1 then
		data.NestEgg = fresh
	end
	local pos = nestPosition(player, nestIndex)
	if pos then
		Remotes.Effect:FireClient(player, "EggCollect", pos, nest.level)
	end
	if S.Plot.PlayCollect then
		task.spawn(S.Plot.PlayCollect, player, nestIndex)
	end
	-- vai para a mochila e já fica na mão
	if S.Tools then
		S.Tools.Sync(player, data)
		S.Tools.Equip(player, "E:" .. id)
	end
	return true, ("🥚 %s Lv %d na mochila! Entre no cercado e clique para colocar no chão."):format(Config.Eggs[nest.egg].name, nest.level)
end

-- Coloca um ovo do inventário numa chocadeira. slot nil/0 = primeira livre;
-- eggId nil/"" = melhor ovo (maior nível).
-- Coloca um ovo no chão do cercado (x, z = posição no piso do cercado, relativa ao centro).
-- slot = vaga de choco (o cercado deixa chocar PenSlots ovos ao mesmo tempo).
function Actions.PlaceEgg(player, data, slot, eggId, x, z)
	slot = tonumber(slot)
	if not slot or slot < 1 then
		slot = nil
		for i = 1, GameService.PenSlots(data) do
			if not data.Incubators[tostring(i)] then
				slot = i
				break
			end
		end
		if not slot then
			return false, ("🥚 Já tem %d ovo(s) chocando no cercado! Melhore o cercado para chocar mais."):format(GameService.PenSlots(data))
		end
	end
	slot = math.floor(slot)
	local state = GameService.IncubatorState(data, slot)
	if state == "locked" then
		local cost = GameService.PenNextCost(data)
		return false, cost and ("🔒 Melhore o cercado por $%s para chocar mais ovos."):format(Format.Short(cost)) or "🔒 Vaga trancada!"
	end
	if state ~= "empty" then
		return false, "🥚 Essa vaga já tem um ovo."
	end
	local entry, index
	local held = GameService.HeldEggId(player)
	if (eggId == nil or eggId == "" or eggId == 0) and held then
		eggId = held
	end
	if eggId ~= nil and eggId ~= "" and eggId ~= 0 then
		entry, index = eggInvIndex(data, tostring(eggId))
	else
		entry, index = GameService.BestEgg(data)
	end
	if not entry then
		return false, "🥚 Você não tem ovos! Alimente o ovo do ninho e recolha."
	end
	table.remove(data.EggInv, index)
	local duration = Config.EggHatchTime(entry.level)
	data.Incubators[tostring(slot)] = {
		id = entry.id,
		egg = entry.egg,
		level = entry.level,
		startedAt = os.time(),
		duration = duration,
		x = tonumber(x) and math.clamp(tonumber(x), -200, 200) or nil,
		z = tonumber(z) and math.clamp(tonumber(z), -200, 200) or nil,
	}
	return true, ("🥚 %s Lv %d chocando! Pronto em %s."):format(Config.Eggs[entry.egg].name, entry.level, Format.Time(duration))
end

-- Coloca o ovo exatamente no ponto clicado do chão do cercado (coordenadas do mundo)
function Actions.PlaceEggAt(player, data, eggId, worldX, worldZ)
	local x, z = nil, nil
	if S.Plot.PenSpotAt then
		x, z = S.Plot.PenSpotAt(player, tonumber(worldX), tonumber(worldZ))
	end
	if not x then
		return false, "🥚 Clique no chão do SEU cercado para colocar o ovo!"
	end
	return Actions.PlaceEgg(player, data, 0, eggId, x, z)
end

-- Choca o ovo de uma chocadeira (só com o tempo terminado)
function Actions.HatchSlot(player, data, slot)
	slot = tonumber(slot)
	local state, entry, remaining = GameService.IncubatorState(data, slot)
	if state == "locked" or state == "empty" then
		return false
	end
	if state == "running" then
		return false, "⏳ Ainda falta " .. Format.Time(remaining) .. " para chocar."
	end
	if #data.Pets >= Config.MaxPets then
		return false, "Inventário de pets cheio! Libere alguns pets."
	end
	data.Incubators[tostring(math.floor(slot))] = nil
	local key = rollPet(entry.egg, entry.level)
	givePet(player, data, key, entry.egg, entry.level)
	if S.Plot.PlayHatch then
		task.spawn(S.Plot.PlayHatch, player, math.floor(slot))
	end
	return true
end

-- Melhora o cercado (mais chocadeiras e mais pets farmando)
function Actions.UpgradePen(player, data)
	local cost = GameService.PenNextCost(data)
	if not cost then
		return false, "🏡 Seu cercado já está no nível máximo!"
	end
	if not spend(player, data, cost) then
		return false
	end
	data.PenLevel += 1
	fireLevelUp(player, "Pen", "PenFloor", data.PenLevel)
	local def = GameService.PenDef(data)
	return true, ("🏡 Cercado nível %d! %d ovos chocando juntos e %d pets."):format(data.PenLevel, def.slots, def.pets)
end

-- Compra o próximo ninho do terreno (em ordem: 2, 3, 4)
function Actions.UnlockNest(player, data)
	local cost = GameService.NestUnlockCost(data)
	if not cost then
		return false, "🥚 Todos os ninhos já estão liberados!"
	end
	if not spend(player, data, cost) then
		return false
	end
	data.NestsUnlocked = (data.NestsUnlocked or 1) + 1
	data.Nests[data.NestsUnlocked] = { egg = 1, level = 1, xp = 0 }
	local pos = nestPosition(player, data.NestsUnlocked)
	if pos then
		Remotes.Effect:FireClient(player, "LevelUp", pos, data.NestsUnlocked)
	end
	return true, ("🥚 Ninho %d liberado! Mais um ovo ganhando XP."):format(data.NestsUnlocked)
end

-- Melhora um ninho (mais XP/s para o ovo dele); sem índice = o ninho mais perto
function Actions.UpgradeNest(player, data, index)
	local i = math.floor(tonumber(index) or 0)
	if i < 1 or i > (data.NestsUnlocked or 1) then
		i = nearestNest(player, data) or 1
	end
	local cost = GameService.NestNextCost(data, i)
	if not cost then
		return false, ("🥚 O ninho %d já está no nível máximo!"):format(i)
	end
	if not spend(player, data, cost) then
		return false
	end
	data.NestLevels = data.NestLevels or {}
	data.NestLevels[i] = GameService.NestLvl(data, i) + 1
	if i == 1 then
		data.NestLevel = data.NestLevels[1]
	end
	local pos = nestPosition(player, i)
	if pos then
		Remotes.Effect:FireClient(player, "LevelUp", pos, data.NestLevels[i])
	end
	return true, ("🥚 Ninho %d nível %d! Ovo ganha %s XP/s."):format(i, data.NestLevels[i], Format.Short(GameService.NestXPS(data, i)))
end

-- Escolhe o pet que acompanha o jogador (nil/0/"" = nenhum)
-- Solta um pet da mochila no cercado (precisa estar dentro do próprio cercado)
function Actions.PlacePet(player, data, uid)
	uid = tonumber(uid)
	local pet = uid and petByUid(data, uid)
	if not pet then
		return false
	end
	if pet.p == true then
		return false, "🏡 Esse pet já está no cercado."
	end
	if not (S.Plot.InPen and S.Plot.InPen(player)) then
		return false, "🐾 Entre no seu cercado para soltar o pet!"
	end
	local placed = #GameService.PetsInPen(data)
	local cap = GameService.PenPetCap(data)
	if placed >= cap then
		return false, ("🏡 Cercado cheio (%d/%d)! Melhore o cercado ou tire um pet."):format(placed, cap)
	end
	pet.p = true
	local def = Config.Pets[pet.k]
	return true, ("🏡 %s solto no cercado! (%d/%d)"):format(def and def.name or "Pet", placed + 1, cap)
end

-- Tira um pet do cercado (volta para a mochila)
function Actions.RemovePet(player, data, uid)
	uid = tonumber(uid)
	local pet = uid and petByUid(data, uid)
	if not pet or pet.p ~= true then
		return false
	end
	pet.p = nil
	return true, "🎒 Pet voltou para a mochila."
end

-- Coloca na mão o pet (ou ovo) da mochila
function Actions.HoldPet(player, data, uid)
	if S.Tools and S.Tools.Equip(player, "P:" .. tostring(uid)) then
		return true
	end
	return false, "🎒 Esse pet não está na mochila."
end

-- Tira o pet do cercado e já coloca na mão (botão "Pegar")
function Actions.TakePet(player, data, uid)
	uid = tonumber(uid)
	local pet = uid and petByUid(data, uid)
	if not pet then
		return false
	end
	pet.p = nil
	if S.Tools then
		S.Tools.Sync(player, data)
		S.Tools.Equip(player, "P:" .. tostring(uid))
	end
	return true, "✋ Pet na mão!"
end

-- Coloca os melhores pets no cercado (até a capacidade); os outros vão para a mochila
function Actions.PlaceBest(player, data)
	local list = {}
	for _, pet in ipairs(data.Pets) do
		if Config.Pets[pet.k] then
			table.insert(list, pet)
		end
		pet.p = nil
	end
	table.sort(list, function(a, b)
		local ca, cb = GameService.PetCPS(data, a), GameService.PetCPS(data, b)
		if ca ~= cb then
			return ca > cb
		end
		return a.u < b.u
	end)
	local cap = GameService.PenPetCap(data)
	for i = 1, math.min(cap, #list) do
		list[i].p = true
	end
	return true, ("🏡 Os %d melhores pets estão no cercado!"):format(math.min(cap, #list))
end

-- Coloca um ovo da mochila na mão
function Actions.HoldEgg(player, data, id)
	if S.Tools and S.Tools.Equip(player, "E:" .. tostring(id)) then
		return true
	end
	return false, "🥚 Esse ovo não está na mochila."
end

-- Os pets não seguem mais o jogador: ficam só no cercado
function Actions.FollowPet(player, data)
	data.Following = nil
	return false, "🏡 Os pets agora ficam só no cercado!"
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
		return petBaseCPS(a) > petBaseCPS(b)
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
	local pdef = Config.Pets[pet.k]
	if pdef and pdef.paid then
		return false, "✨ Criaturas Celestiais pagas não podem ser liberadas."
	end
	local equipped, ei = isEquipped(data, uid)
	if equipped then
		table.remove(data.Equipped, ei)
	end
	if data.Following == uid then
		data.Following = nil
	end
	table.remove(data.Pets, index)
	local refund = petBaseCPS(pet) * Config.DeletePetRefund * GameService.Mult(data)
	data.Coins += refund
	data.TotalCoins = (data.TotalCoins or 0) + refund
	return true, "Pet liberado! +$" .. Format.Short(refund)
end

function Actions.BuyPaidPet(player, data, base)
	return S.PaidPet.Buy(player, data, base)
end

function Actions.ClaimGift(player, data)
	local wait = data.LastGift + Config.GiftCooldown - os.time()
	if wait > 0 then
		return false, "🎁 Próximo presente em " .. Format.Time(wait)
	end
	data.LastGift = os.time()
	local reward = math.floor(100 * GameService.Mult(data) + GameService.CPS(data) * 120 * (1 + math.random()))
	data.Coins += reward
	data.TotalCoins = (data.TotalCoins or 0) + reward
	Remotes.Effect:FireClient(player, "Coins", nil, reward)
	return true, "🎁 Presente: +$" .. Format.Short(reward) .. "!"
end

function Actions.Rebirth(player, data)
	if player:GetAttribute("HeldBy") then
		return false, "🕷️ Você está preso! Escape primeiro."
	end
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
	return true, ("♻️ Renasceu! Bônus agora x%s (Força, Velocidade, treino e esteira zerados; pets, ovos e cercado mantidos)"):format(tostring(GameService.Mult(data)))
end


----------------------------------------------------------------------
-- EXTRAS: teleporte, ganho offline, fusão dourada, recompensa diária
----------------------------------------------------------------------
local lastTeleport = {} -- [Player] = os.clock()
Players.PlayerRemoving:Connect(function(player)
	lastTeleport[player] = nil
end)

-- Ponto de chegada dentro do portão da zona (lado da praça), olhando para dentro (-Z)
function GameService.ZoneArrival(zoneIndex)
	local zone = Config.Zones[zoneIndex]
	if not zone then
		return nil
	end
	local south = zone.center.Z + zone.size.Z / 2
	local pos = Vector3.new(zone.center.X, zone.center.Y + 4, south - 8)
	return CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1))
end

-- zoneIndex 0 = base do jogador; 1..N = zonas liberadas
function Actions.Teleport(player, data, zoneIndex)
	zoneIndex = tonumber(zoneIndex)
	if not zoneIndex then
		return false
	end
	zoneIndex = math.floor(zoneIndex)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not character.PrimaryPart or not humanoid or humanoid.Health <= 0 then
		return false
	end
	if player:GetAttribute("HeldBy") then
		return false, "🕷️ Você está preso! Escape primeiro."
	end
	if player:GetAttribute("Carrying") or S.Fruit.IsCarrying(player) then
		return false, "🍎 Entregue a fruta primeiro!"
	end
	local now = os.clock()
	local wait = (lastTeleport[player] or -math.huge) + (Config.TeleportCooldown or 3) - now
	if wait > 0 then
		return false, ("🌀 Aguarde %.1fs para teleportar de novo."):format(wait)
	end
	if zoneIndex == 0 then
		lastTeleport[player] = now
		S.Plot.TeleportHome(player)
		Remotes.Effect:FireClient(player, "Teleport", rootPosition(player), 0)
		return true, "🏡 De volta à sua base!"
	end
	local zone = Config.Zones[zoneIndex]
	if not zone then
		return false
	end
	if not GameService.ZoneUnlocked(data, zoneIndex) then
		local missing = GameService.ZoneMissing(data, zoneIndex)
		return false, ("🔒 %s precisa de %s!"):format(zone.name, missing or "mais Força e Velocidade")
	end
	lastTeleport[player] = now
	local cf = GameService.ZoneArrival(zoneIndex)
	character:PivotTo(cf)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
	end
	Remotes.Effect:FireClient(player, "Teleport", cf.Position, zoneIndex)
	return true, "🌀 Teleportado para " .. zone.name .. "!"
end

----------------------------------------------------------------------
-- ADM: dono do jogo, qualquer um no Studio, ou IDs em Config.Admins
----------------------------------------------------------------------
function GameService.IsAdmin(player)
	if game:GetService("RunService"):IsStudio() then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return true
	end
	if game.CreatorType == Enum.CreatorType.Group then
		local ok, rank = pcall(player.GetRankInGroup, player, game.CreatorId)
		if ok and rank >= 255 then
			return true
		end
	end
	for _, id in ipairs(Config.Admins or {}) do
		if id == player.UserId then
			return true
		end
	end
	return false
end

function Actions.Admin(player, data, cmd, arg)
	if not GameService.IsAdmin(player) then
		return false
	end
	local character = player.Character
	if cmd == "money" then
		GameService.AddCoins(player, 1e12)
		return true, "🛠 +$1T"
	elseif cmd == "stats" then
		local zs, zv = Config.ZoneStrength or { 0 }, Config.ZoneSpeed or { 0 }
		data.Strength = math.max(data.Strength or 0, zs[#zs] * 2)
		data.Speed = math.max(data.Speed or 0, zv[#zv] * 2)
		GameService.SyncZones(data)
		GameService.ApplyWalkSpeed(player, data)
		return true, "🛠 Força e Velocidade no máximo, zonas liberadas"
	elseif cmd == "pets" then
		-- só as espécies que faltam (clicar de novo não repete)
		local own, total, n = {}, 0, 0
		for _, pet in ipairs(data.Pets) do
			own[pet.k] = true
		end
		for key in pairs(Config.Pets) do
			total += 1
			if not own[key] then
				table.insert(data.Pets, { u = data.NextUid, k = key })
				data.NextUid += 1
				n += 1
			end
			data.Index[key] = true
		end
		return true, ("🛠 +%d criaturas novas! Você tem as %d."):format(n, total)
	elseif cmd == "bones" then
		-- solta no cercado as criaturas cujo modelo com ossos já foi importado (as outras voltam para a mochila)
		local PetModels = require(game:GetService("ReplicatedStorage").Shared.PetModels)
		local keys = {}
		for key, def in pairs(Config.Pets) do
			if PetModels.HasBones(def) then
				table.insert(keys, key)
			end
		end
		if #keys == 0 then
			return false, "🦴 Nenhum modelo com ossos em ReplicatedStorage > PetMeshes. Importe os arquivos _ossos.glb e arraste para lá."
		end
		table.sort(keys)
		local levels = Config.Pen.levels
		while GameService.PenPetCap(data) < #keys and (data.PenLevel or 1) < #levels do
			data.PenLevel = (data.PenLevel or 1) + 1
		end
		local first = {}
		for _, pet in ipairs(data.Pets) do
			pet.p = nil
			first[pet.k] = first[pet.k] or pet
		end
		local names = {}
		for i = 1, math.min(#keys, GameService.PenPetCap(data)) do
			local pet = first[keys[i]]
			if not pet then
				pet = { u = data.NextUid, k = keys[i] }
				data.NextUid += 1
				table.insert(data.Pets, pet)
			end
			pet.p = true
			table.insert(names, Config.Pets[keys[i]].name)
		end
		S.Plot.TeleportHome(player)
		return true, "🦴 No cercado: " .. table.concat(names, ", ")
	elseif cmd == "tp" or cmd == "boss" then
		local i = tonumber(arg)
		if not i or not Config.Zones[i] or not character then
			return false
		end
		local cf = GameService.ZoneArrival(i)
		if cmd == "boss" then
			local folder = workspace:FindFirstChild("Bosses")
			for _, m in ipairs(folder and folder:GetChildren() or {}) do
				if m:IsA("Model") and m:GetAttribute("Zone") == i then
					local b = m:GetPivot().Position
					local at = b + Vector3.new(0, 4, 28)
					cf = CFrame.lookAt(at, Vector3.new(b.X, at.Y, b.Z))
					break
				end
			end
		end
		character:PivotTo(cf)
		return true
	elseif cmd == "home" then
		S.Plot.TeleportHome(player)
		return true
	end
	return false
end

-- Calcula o ganho offline ao entrar (chamado pelo Main logo depois do Load)
function GameService.ComputeOffline(player, data)
	data = data or S.Data.Get(player)
	if not data or type(data.LastSeen) ~= "number" then
		return nil
	end
	local secs = math.clamp(os.time() - data.LastSeen, 0, Config.OfflineMaxSeconds or 28800)
	local reward = math.floor(secs * GameService.CPS(data) * (Config.OfflineRate or 0.3))
	if reward > 0 then
		local pending = data.OfflinePending
		if type(pending) == "table" then
			pending.coins += reward
			pending.secs = math.min((pending.secs or 0) + secs, Config.OfflineMaxSeconds or 28800)
		else
			data.OfflinePending = { coins = reward, secs = secs }
		end
	end
	data.LastSeen = os.time()
	return data.OfflinePending
end

function Actions.ClaimOffline(player, data)
	local pending = data.OfflinePending
	if type(pending) ~= "table" or (pending.coins or 0) <= 0 then
		data.OfflinePending = nil
		return false
	end
	data.OfflinePending = nil
	GameService.AddCoins(player, pending.coins)
	Remotes.Effect:FireClient(player, "Coins", nil, pending.coins)
	return true, ("💤 Seus pets ganharam $%s enquanto você estava fora!"):format(Format.Short(pending.coins))
end

-- Funde 3 pets iguais (não dourados) em 1 pet dourado da mesma espécie
function Actions.FusePets(player, data, petKey, mKey, sKey)
	if type(petKey) ~= "string" or not Config.Pets[petKey] then
		return false
	end
	-- mesma espécie E mesmas mutações (cor/tamanho); nil = sem mutação
	mKey = Config.ColorMutationByKey[mKey] and mKey or nil
	sKey = Config.SizeMutationByKey[sKey] and sKey or nil
	local need = Config.FuseCount or 3
	local candidates = {}
	for _, pet in ipairs(data.Pets) do
		if pet.k == petKey and not pet.golden and pet.m == mKey and pet.s == sKey then
			table.insert(candidates, pet)
		end
	end
	if #candidates < need then
		return false, ("⭐ Precisa de %d %s iguais (não dourados) para fundir."):format(need, Config.PetDisplayName({ k = petKey, m = mKey, s = sKey }))
	end
	-- prefere gastar os que não estão seguindo nem equipados
	local function weight(pet)
		local w = 0
		if pet.u == data.Following then
			w += 2
		end
		if isEquipped(data, pet.u) then
			w += 1
		end
		return w
	end
	table.sort(candidates, function(a, b)
		local wa, wb = weight(a), weight(b)
		if wa ~= wb then
			return wa < wb
		end
		return a.u < b.u
	end)
	local consumed = {}
	for i = 1, need do
		consumed[candidates[i].u] = true
	end
	local wasFollowed = data.Following ~= nil and consumed[data.Following] == true
	local wasEquipped = false
	for i = #data.Equipped, 1, -1 do
		if consumed[data.Equipped[i]] then
			table.remove(data.Equipped, i)
			wasEquipped = true
		end
	end
	for i = #data.Pets, 1, -1 do
		if consumed[data.Pets[i].u] then
			table.remove(data.Pets, i)
		end
	end
	local uid = data.NextUid
	data.NextUid += 1
	table.insert(data.Pets, { u = uid, k = petKey, golden = true, m = mKey, s = sKey })
	if wasFollowed then
		data.Following = uid
	end
	if wasEquipped and #data.Equipped < Config.MaxEquipped then
		table.insert(data.Equipped, uid)
	end
	Remotes.Effect:FireClient(player, "Fuse", rootPosition(player), 0)
	return true, ("⭐ Fusão! Você ganhou um %s DOURADO (x%d renda e poder)!"):format(Config.Pets[petKey].name, Config.GoldenMult or 3)
end

-- Número do dia UTC
local function dayNumber(t)
	return math.floor((t or os.time()) / 86400)
end

-- Estado da recompensa diária: dia (1..7) de hoje, se pode resgatar, segundos até o próximo
function GameService.DailyInfo(data)
	local today = dayNumber()
	local last = data.DailyLast or 0
	local canClaim = today > last
	-- "day" = dia do PRÓXIMO resgate (dias < day já resgatados na sequência)
	local day = data.DailyDay or 1
	local claimedDay = nil
	if canClaim then
		-- perdeu mais de 1 dia: volta ao dia 1
		if last > 0 and today - last > 1 then
			day = 1
		end
	else
		claimedDay = (day - 2) % #Config.Daily + 1 -- dia resgatado hoje
	end
	local nextIn = canClaim and 0 or math.max(0, (today + 1) * 86400 - os.time())
	return {
		day = day,
		canClaim = canClaim,
		nextIn = nextIn,
		claimedDay = claimedDay,
		rewards = Config.Daily,
	}
end

function Actions.ClaimDaily(player, data)
	local info = GameService.DailyInfo(data)
	if not info.canClaim then
		return false, "🎁 Próxima recompensa diária em " .. Format.Time(info.nextIn)
	end
	local day = info.day
	local reward = Config.Daily[day] or Config.Daily[1]
	data.DailyLast = dayNumber()
	data.DailyDay = day % #Config.Daily + 1
	local parts = {}
	local coins = reward.coins or 0
	if reward.eggLevel then
		local level = math.clamp(reward.eggLevel, 1, Config.EggMaxLevel)
		local eggIndex = Config.Eggs[data.Egg] and data.Egg or 1
		if #data.EggInv < (Config.EggInvMax or 50) then
			local id = "e" .. data.NextEggId
			data.NextEggId += 1
			table.insert(data.EggInv, { id = id, egg = eggIndex, level = level })
			table.insert(parts, ("🥚 %s Lv %d"):format(Config.Eggs[eggIndex].name, level))
		else
			-- inventário de ovos cheio: vira moedas
			coins += math.floor(coins * 0.5)
		end
	end
	if coins > 0 then
		GameService.AddCoins(player, coins)
		table.insert(parts, 1, "$" .. Format.Short(coins))
		Remotes.Effect:FireClient(player, "Coins", nil, coins)
	end
	Remotes.Effect:FireClient(player, "Daily", rootPosition(player), day)
	return true, ("🎁 Dia %d resgatado! %s"):format(day, table.concat(parts, " + "))
end

local function validArg(v)
	if v == nil then
		return true
	end
	local t = type(v)
	if t ~= "number" and (t ~= "string" or #v > 40) then
		return false
	end
	-- NaN e infinito não valem nem escritos como texto ("nan" passa por tonumber)
	local n = tonumber(v)
	return n == nil or (n == n and math.abs(n) ~= math.huge)
end

-- Executa uma ação (como se viesse da interface): avisa o resultado e sincroniza.
function GameService.RunAction(player, action, arg, arg2)
	local handler = Actions[action]
	local data = S.Data.Get(player)
	if not handler or not data then
		return false
	end
	local ok, message = handler(player, data, arg, arg2)
	if message then
		GameService.Notify(player, message, ok and GREEN or Color3.fromRGB(255, 120, 120))
	end
	GameService.Sync(player)
	return ok
end

-- Avisa quando um ovo termina de chocar (uma vez por ovo, enquanto o jogador está no servidor)
local readyNotified = setmetatable({}, { __mode = "k" }) -- [entry] = true
local function checkIncubators()
	for player, data in pairs(S.Data.All()) do
		if player.Parent and type(data.Incubators) == "table" then
			local changed = false
			for _, entry in pairs(data.Incubators) do
				if not readyNotified[entry] and os.time() >= entry.startedAt + entry.duration then
					readyNotified[entry] = true
					changed = true
					GameService.Notify(player, ("🐣 %s Lv %d pronto para chocar! Vá ao cercado."):format(Config.Eggs[entry.egg].name, entry.level), GREEN)
				end
			end
			if changed then
				GameService.Sync(player)
			end
		end
	end
end

-- O ovo do ninho ganha XP sozinho (XP/s do ninho). O cliente lê os atributos
-- NestXP/NestNeed/NestLevel a cada segundo; o snapshot completo só quando sobe de nível.
local function nestTick()
	for player, data in pairs(S.Data.All()) do
		local nest = player.Parent and data.NestEgg
		if nest then
			local leveled = false
			for i, n in ipairs(data.Nests or { nest }) do
				if n.level < Config.EggMaxLevel then
					n.xp += GameService.NestXPS(data, i)
					if Config.EggApplyXP(n) > 0 then
						GameService.EggLeveled(player, data, i)
						leveled = true
					end
				end
			end
			if leveled then
				GameService.Sync(player)
			elseif S.Plot.RefreshNests then
				S.Plot.RefreshNests(player)
			end
			player:SetAttribute("NestXP", nest.xp)
			player:SetAttribute("NestNeed", Config.EggLevelNeed(nest.egg, nest.level))
			player:SetAttribute("NestLevel", nest.level)
		end
	end
end

function GameService.Init(services)
	S = services

	-- cada ação refaz o snapshot inteiro: limita a 15 por segundo (rajada de 30) por jogador
	local budget = setmetatable({}, { __mode = "k" }) -- [Player] = { fichas, os.clock() }
	Remotes.Action.OnServerInvoke = function(player, action, arg, arg2, arg3)
		local b = budget[player]
		local now = os.clock()
		if not b then
			b = { 30, now }
			budget[player] = b
		end
		b[1] = math.min(30, b[1] + (now - b[2]) * 15)
		b[2] = now
		if b[1] < 1 then
			return false
		end
		b[1] -= 1
		local handler = Actions[action]
		local data = S.Data.Get(player)
		if type(action) ~= "string" or not handler or not data then
			return false
		end
		if not validArg(arg) or not validArg(arg2) or not validArg(arg3) then
			return false
		end
		local ok, message = handler(player, data, arg, arg2, arg3)
		if message then
			GameService.Notify(player, message, ok and GREEN or Color3.fromRGB(255, 120, 120))
		end
		GameService.Sync(player)
		return ok
	end

	-- WalkSpeed vem da ⚡ Velocidade (o personagem começa lento)
	local function hookPlayer(player)
		player:SetAttribute("Admin", GameService.IsAdmin(player) or nil)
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

	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(checkIncubators)
			if ok then
				ok, err = pcall(nestTick)
			end
			if not ok then
				warn("[Game] " .. tostring(err))
			end
		end
	end)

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
			GameService.Notify(player, message, ok and GREEN or YELLOW)
			GameService.Sync(player)
		end
	end)
end

return GameService
