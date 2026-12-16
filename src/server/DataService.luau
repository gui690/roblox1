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
	}
end

local function reconcile(data, template)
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
	for _, pet in ipairs(data.Pets) do
		if type(pet) == "table" and Config.Pets[pet.k] then
			table.insert(valid, pet)
		end
	end
	data.Pets = valid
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
