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
		Pets = {}, -- { { u = uid, k = petKey } }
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
		TreadProgress = 0, -- Velocidade ganha desde o nível atual da esteira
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
	for _, pet in ipairs(data.Pets) do
		if type(pet) == "table" and Config.Pets[pet.k] and type(pet.u) == "number" and not uids[pet.u] then
			uids[pet.u] = true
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
	nonNegative("TrainProgress")
	nonNegative("Speed")
	nonNegative("TreadProgress")
	local maxTread = Config.Treadmill and #Config.Treadmill.levels or 1
	if type(data.TreadLevel) ~= "number" or data.TreadLevel ~= data.TreadLevel then
		data.TreadLevel = 1
	end
	data.TreadLevel = math.clamp(math.floor(data.TreadLevel), 1, maxTread)
	-- zonas acompanham a Força (o cliente ainda lê data.Zones)
	if Config.ZoneStrength then
		for i, need in ipairs(Config.ZoneStrength) do
			if data.Strength >= need then
				data.Zones[tostring(i)] = true
			end
		end
	end
	data.Zones["1"] = true
	data.Eggs["1"] = true
	if not data.Eggs[tostring(data.Egg)] then
		data.Egg = 1
	end
	return data
end

local function key(player)
	return "p_" .. player.UserId
end

function DataService.Load(player)
	local data
	local ok = false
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

function DataService.Save(player)
	local data = profiles[player]
	if not data or not canSave[player] or not store then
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
	DataService.Save(player)
	profiles[player] = nil
	canSave[player] = nil
end

function DataService.All()
	return profiles
end

return DataService
