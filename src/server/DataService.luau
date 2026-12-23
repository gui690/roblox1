--!nocheck
-- Salva e carrega o progresso dos jogadores com DataStoreService.
-- Se o DataStore não estiver disponível (ex.: Studio sem "Enable Studio Access to API
-- Services"), o jogador joga com dados novos e nada é salvo, para não apagar nada.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local DataService = {}

local store
local storeOk = pcall(function()
	store = DataStoreService:GetDataStore(Config.DataStoreName)
end)

local profiles = {} -- [Player] = data
local canSave = {} -- [Player] = boolean

local function defaultData()
	return {
		Version = 1,
		Coins = 0,
		Axe = 1,
		Zones = { ["1"] = true },
		Eggs = { ["1"] = true },
		Egg = 1,
		Growth = {},
		Pets = {}, -- { { u = uid, k = petKey, golden?, m? = cor, s? = tamanho } }
		Equipped = {}, -- { uid }
		Index = {}, -- [petKey] = true
		Rebirths = 0,
		LastGift = 0,
		NextUid = 1,
		TotalChopped = 0,
		TotalHatched = 0,
		Strength = 0, -- 💪 Força (libera zonas e aumenta o dano)
		TrainLevel = 1, -- nível do Tronco de Treino
		TrainProgress = 0, -- Força ganha desde o nível atual do treino
		Speed = 0, -- ⚡ Velocidade (sobe na esteira)
		TreadLevel = 1, -- nível da Esteira
		TreadProgress = 0, -- (obsoleto: a esteira agora é comprada com moedas)
		NestEgg = nil, -- { egg = índice em Config.Eggs, level = 1..25, xp = número } (criado no reconcile)
		NestLevel = 1, -- nível do ninho 1 (legado; ver NestLevels)
		NestLevels = { 1 }, -- nível de cada ninho (XP/s do ovo), comprado com moedas
		NestsUnlocked = 1, -- quantos ninhos (de Config.NestSlots) estão liberados; ovos em Nests
		EggInv = {}, -- { { id = "e12", egg = 1, level = 3 }, ... }
		Incubators = {}, -- [tostring(slot)] = { id, egg, level, startedAt = os.time(), duration }
		PenLevel = 1, -- nível do cercado (chocadeiras e pets farmando)
		Following = nil, -- uid do pet que acompanha o jogador
		NextEggId = 1,
		BossScareSeen = false, -- já viu o "jumpscare" do boss?
		LastSeen = nil, -- os.time() do último salvamento (ganho offline)
		OfflinePending = nil, -- { coins, secs } esperando o jogador coletar
		TotalCoins = nil, -- moedas ganhas na vida toda (placar); criado no reconcile
		DailyDay = 1, -- dia da sequência diária a resgatar (1..7)
		DailyLast = 0, -- número do dia UTC (os.time() // 86400) do último resgate
		PaidPets = {}, -- [chave base] = true: criaturas Celestiais pagas (gamepass)
		PaidZone = 1, -- maior zona já liberada (as criaturas pagas acompanham, nunca descem)
	}
end

local function reconcile(data, template)
	-- saves antigos (zonas compradas com moedas): ganham a Força da maior zona que já tinham
	local legacy = data.Strength == nil and type(data.Zones) == "table"
	if legacy and Config.ZoneStrength then
		local best = 0
		for i, need in ipairs(Config.ZoneStrength) do
			if data.Zones[tostring(i)] then
				best = math.max(best, need)
			end
		end
		data.Strength = best
	end
	for key, value in pairs(template) do
		if data[key] == nil then
			if type(value) == "table" then
				local copy = {}
				for k, v in pairs(value) do
					copy[k] = v
				end
				data[key] = copy
			else
				data[key] = value
			end
		end
	end
	-- sanidade
	if not Config.Axes[data.Axe] then
		data.Axe = 1
	end
	if not Config.Eggs[data.Egg] then
		data.Egg = 1
	end
	local valid = {}
	local uids = {}
	local maxUid = 0
	-- pets de versões antigas: chave antiga -> criatura da mesma zona/raridade
	if type(data.Pets) ~= "table" then
		data.Pets = {}
	end
	for _, pet in ipairs(data.Pets) do
		if type(pet) == "table" and not Config.Pets[pet.k] then
			pet.k = Config.MigratePetKey(pet.k)
		end
	end
	if type(data.Index) == "table" then
		local index = {}
		for k, v in pairs(data.Index) do
			local nk = v and Config.MigratePetKey(k)
			if nk then
				index[nk] = true
			end
		end
		data.Index = index
	end
	for _, pet in ipairs(data.Pets) do
		if type(pet) == "table" and Config.Pets[pet.k] and type(pet.u) == "number" and not uids[pet.u] then
			uids[pet.u] = true
			pet.golden = pet.golden == true or nil
			pet.m = Config.ColorMutationByKey[pet.m] and pet.m or nil
			pet.s = Config.SizeMutationByKey[pet.s] and pet.s or nil
			maxUid = math.max(maxUid, pet.u)
			table.insert(valid, pet)
		end
	end
	data.Pets = valid
	if type(data.NextUid) ~= "number" or data.NextUid <= maxUid then
		data.NextUid = maxUid + 1
	end
	-- equipados: só pets que ainda existem, sem repetição e até o limite
	local equipped = {}
	local seen = {}
	for _, uid in ipairs(data.Equipped) do
		if uids[uid] and not seen[uid] and #equipped < Config.MaxEquipped then
			seen[uid] = true
			table.insert(equipped, uid)
		end
	end
	data.Equipped = equipped
	if type(data.Strength) ~= "number" or data.Strength ~= data.Strength or data.Strength < 0 then
		data.Strength = 0
	end
	local maxTrain = Config.Training and #Config.Training.levels or 1
	if type(data.TrainLevel) ~= "number" then
		data.TrainLevel = 1
	end
	data.TrainLevel = math.clamp(math.floor(data.TrainLevel), 1, maxTrain)
	local function nonNegative(field)
		local v = data[field]
		if type(v) ~= "number" or v ~= v or v < 0 or v == math.huge then
			data[field] = 0
		end
	end
	nonNegative("Coins")
	nonNegative("Rebirths")
	nonNegative("LastGift")
	nonNegative("TotalChopped")
	nonNegative("TotalHatched")
	nonNegative("TrainProgress")
	nonNegative("Speed")
	nonNegative("TreadProgress")
	local maxTread = Config.Treadmill and #Config.Treadmill.levels or 1
	if type(data.TreadLevel) ~= "number" or data.TreadLevel ~= data.TreadLevel then
		data.TreadLevel = 1
	end
	data.TreadLevel = math.clamp(math.floor(data.TreadLevel), 1, maxTread)
	-- Migração única: zonas que o jogador já tinha antes da Velocidade ser exigida
	-- continuam abertas (ganha a Velocidade mínima delas).
	if not data.ZoneSpeedGranted then
		data.ZoneSpeedGranted = true
		if Config.ZoneSpeed and type(data.Zones) == "table" then
			for i, speedNeed in ipairs(Config.ZoneSpeed) do
				if data.Zones[tostring(i)] and data.Speed < speedNeed then
					data.Speed = speedNeed
				end
			end
		end
	end
	-- zonas acompanham a Força E a Velocidade (o cliente ainda lê data.Zones)
	if Config.ZoneStrength then
		for i, need in ipairs(Config.ZoneStrength) do
			local speedNeed = (Config.ZoneSpeed and Config.ZoneSpeed[i]) or 0
			if data.Strength >= need and data.Speed >= speedNeed then
				data.Zones[tostring(i)] = true
			end
		end
	end
	data.Zones["1"] = true
	data.Eggs["1"] = true
	if not data.Eggs[tostring(data.Egg)] then
		data.Egg = 1
	end

	-- Ovo do ninho (nível 1..25 + XP). Saves antigos: os "pontos" viram XP
	-- (pontos eram frutas normais da zona do ovo) e o Growth mais antigo também.
	local nest = data.NestEgg
	if type(nest) ~= "table" or not Config.Eggs[nest.egg] then
		local points = 0
		if type(data.Growth) == "table" then
			local old = tonumber(data.Growth[tostring(data.Egg)]) or 0
			local egg = Config.Eggs[data.Egg]
			if old > 0 and egg then
				points = old / (egg.unit or 1)
			end
		end
		nest = { egg = data.Egg, points = points }
		data.Growth = {}
	end
	if nest.level == nil then
		local points = tonumber(nest.points) or 0
		nest.xp = points * ((Config.ZoneFruitXP and Config.ZoneFruitXP[nest.egg]) or 1)
		nest.level = 1
	end
	data.NestEgg = { egg = nest.egg, level = nest.level, xp = nest.xp }
	Config.EggApplyXP(data.NestEgg)
	-- vários ninhos: Nests[1] é o mesmo ovo de NestEgg; os outros só existem se comprados
	local maxSlots = Config.NestSlots or 1
	local unlocked = tonumber(data.NestsUnlocked) or 1
	unlocked = math.clamp(math.floor(unlocked == unlocked and unlocked or 1), 1, maxSlots)
	data.NestsUnlocked = unlocked
	local oldNests = type(data.Nests) == "table" and data.Nests or {}
	local nests = { data.NestEgg }
	for i = 2, unlocked do
		local n = oldNests[i]
		local e
		if type(n) == "table" and Config.Eggs[tonumber(n.egg) or 0] then
			e = { egg = tonumber(n.egg), level = math.max(1, math.floor(tonumber(n.level) or 1)), xp = math.max(0, tonumber(n.xp) or 0) }
			Config.EggApplyXP(e)
		else
			e = { egg = data.Egg, level = 1, xp = 0 }
		end
		nests[i] = e
	end
	data.Nests = nests
	local maxNest = #Config.Nest.levels
	if type(data.NestLevel) ~= "number" or data.NestLevel ~= data.NestLevel then
		data.NestLevel = 1
	end
	data.NestLevel = math.clamp(math.floor(data.NestLevel), 1, maxNest)
	-- nível próprio de cada ninho (o 1 herda o NestLevel antigo)
	local lv = type(data.NestLevels) == "table" and data.NestLevels or {}
	local levels = {}
	for i = 1, maxSlots do
		local v = tonumber(lv[i]) or (i == 1 and data.NestLevel) or 1
		levels[i] = math.clamp(math.floor(v), 1, maxNest)
	end
	data.NestLevels = levels
	data.NestLevel = levels[1]

	local maxPen = Config.Pen and #Config.Pen.levels or 1
	if type(data.PenLevel) ~= "number" or data.PenLevel ~= data.PenLevel then
		data.PenLevel = 1
	end
	data.PenLevel = math.clamp(math.floor(data.PenLevel), 1, maxPen)

	if type(data.NextEggId) ~= "number" or data.NextEggId < 1 then
		data.NextEggId = 1
	end
	local function eggEntry(e)
		return type(e) == "table" and Config.Eggs[e.egg] ~= nil and type(e.id) == "string"
	end
	-- ovos antigos (tier 1..8) viram níveis
	local TIER_LEVEL = { 1, 3, 5, 8, 11, 14, 18, 22 }
	local function cleanEgg(e)
		if e.level == nil and e.tier ~= nil then
			e.level = TIER_LEVEL[math.clamp(math.floor(tonumber(e.tier) or 1), 1, #TIER_LEVEL)]
		end
		e.level = math.clamp(math.floor(tonumber(e.level) or 1), 1, Config.EggMaxLevel)
		e.tier = nil
		e.luck = nil
		local n = tonumber(string.match(e.id, "%d+"))
		if n and n >= data.NextEggId then
			data.NextEggId = n + 1
		end
	end
	local inv = {}
	local ids = {}
	if type(data.EggInv) == "table" then
		for _, e in ipairs(data.EggInv) do
			if eggEntry(e) and not ids[e.id] and #inv < (Config.EggInvMax or 50) then
				ids[e.id] = true
				cleanEgg(e)
				table.insert(inv, e)
			end
		end
	end
	data.EggInv = inv
	local incubators = {}
	if type(data.Incubators) == "table" then
		for slot, e in pairs(data.Incubators) do
			local n = tonumber(slot)
			if n and n >= 1 and n < 1000 and eggEntry(e) and not ids[e.id] then
				if e.x ~= e.x or e.z ~= e.z then
					e.x, e.z = nil, nil
				end
				ids[e.id] = true
				cleanEgg(e)
				e.startedAt = tonumber(e.startedAt) or os.time()
				e.duration = tonumber(e.duration) or Config.EggHatchTime(e.level)
				-- chave em texto (DataStore não aceita tabela mista/esparsa)
				incubators[tostring(math.floor(n))] = e
			end
		end
	end
	data.Incubators = incubators

	-- pets no cercado agora são escolhidos pelo jogador (pet.p = true). Saves antigos:
	-- os melhores (até a capacidade do cercado) já começam no cercado.
	if data.PenPlacedV == nil then
		data.PenPlacedV = 1
		local list = {}
		for _, pet in ipairs(data.Pets) do
			table.insert(list, pet)
		end
		table.sort(list, function(a, b)
			local da, db = Config.Pets[a.k], Config.Pets[b.k]
			return ((da and da.cps) or 0) > ((db and db.cps) or 0)
		end)
		local levels = Config.Pen and Config.Pen.levels
		local penDef = levels and (levels[tonumber(data.PenLevel) or 1] or levels[1])
		local cap = (penDef and penDef.pets) or 3
		for i = 1, math.min(cap, #list) do
			list[i].p = true
		end
	end
	for _, pet in ipairs(data.Pets) do
		pet.p = pet.p == true or nil
	end
	data.Following = nil
	if data.Following ~= nil and not uids[data.Following] then
		data.Following = nil
	end
	if type(data.BossScareSeen) ~= "boolean" then
		data.BossScareSeen = false
	end

	-- EXTRAS: placar, ganho offline e recompensa diária
	local function finite(v)
		return type(v) == "number" and v == v and v >= 0 and v ~= math.huge
	end
	if not finite(data.TotalCoins) then
		data.TotalCoins = finite(data.Coins) and data.Coins or 0
	end
	if data.LastSeen ~= nil and not finite(data.LastSeen) then
		data.LastSeen = nil
	end
	if type(data.OfflinePending) ~= "table" or not finite(data.OfflinePending.coins) or data.OfflinePending.coins <= 0 then
		data.OfflinePending = nil
	else
		data.OfflinePending.secs = finite(data.OfflinePending.secs) and data.OfflinePending.secs or 0
	end
	local dailyMax = Config.Daily and #Config.Daily or 7
	if type(data.DailyDay) ~= "number" or data.DailyDay ~= data.DailyDay then
		data.DailyDay = 1
	end
	data.DailyDay = math.clamp(math.floor(data.DailyDay), 1, dailyMax)
	if not finite(data.DailyLast) then
		data.DailyLast = 0
	end
	data.DailyLast = math.floor(data.DailyLast)
	return data
end

local function key(player)
	return "p_" .. player.UserId
end

local releasing = {} -- [UserId] = nº de salvamentos de saída em andamento

function DataService.Load(player)
	local data
	local ok = false
	-- saiu e voltou para o mesmo servidor: espera o salvamento da saída terminar,
	-- senão carregaria o progresso antigo
	local t0 = os.clock()
	while releasing[player.UserId] and os.clock() - t0 < 15 do
		task.wait(0.1)
	end
	if storeOk and store then
		for attempt = 1, 3 do
			local success, result = pcall(function()
				return store:GetAsync(key(player))
			end)
			if success then
				ok = true
				data = result
				break
			end
			warn(("[Data] Falha ao carregar %s (tentativa %d): %s"):format(player.Name, attempt, tostring(result)))
			-- Studio sem acesso às APIs: não adianta tentar de novo (só atrasaria o jogador)
			if string.find(tostring(result), "StudioAccessToApisNotAllowed", 1, true) or not player.Parent then
				break
			end
			task.wait(1.5 * attempt)
		end
	end
	if type(data) ~= "table" then
		data = defaultData()
	end
	reconcile(data, defaultData())
	profiles[player] = data
	canSave[player] = ok
	return data, ok
end

function DataService.Get(player)
	return profiles[player]
end

-- false = os dados não vieram do DataStore (não salvar nem mandar para o placar)
function DataService.CanSave(player)
	return canSave[player] == true
end

function DataService.Save(player)
	local data = profiles[player]
	if not data then
		return false
	end
	data.LastSeen = os.time()
	if not canSave[player] or not store then
		return false
	end
	local success, err = pcall(function()
		store:UpdateAsync(key(player), function()
			return data
		end)
	end)
	if not success then
		warn(("[Data] Falha ao salvar %s: %s"):format(player.Name, tostring(err)))
	end
	return success
end

function DataService.Release(player)
	if not profiles[player] then
		return
	end
	local id = player.UserId
	releasing[id] = (releasing[id] or 0) + 1
	-- último salvamento da sessão: tenta de novo se o DataStore falhar
	for attempt = 1, 3 do
		if DataService.Save(player) or not canSave[player] then
			break
		end
		if attempt < 3 then
			task.wait(attempt)
		end
	end
	profiles[player] = nil
	canSave[player] = nil
	releasing[id] = releasing[id] > 1 and releasing[id] - 1 or nil
end

function DataService.All()
	return profiles
end

return DataService
