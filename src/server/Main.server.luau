--!nocheck
-- Ponto de entrada do servidor: monta o mapa, liga os serviços e cuida dos jogadores.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
require(Shared.Remotes) -- cria os remotes antes dos clientes procurarem

local Server = script.Parent
local DataService = require(Server.DataService)
local MapBuilder = require(Server.MapBuilder)
local TreeService = require(Server.TreeService)
local FruitService = require(Server.FruitService)
local PlotService = require(Server.PlotService)
local GameService = require(Server.GameService)
local BossService = require(Server.BossService)
local TrainingService = require(Server.TrainingService)
local TreadmillService = require(Server.TreadmillService)
local LeaderboardService = require(Server.LeaderboardService)
local ToolService = require(Server.ToolService)
local BoostService = require(Server.BoostService)
local PaidPetService = require(Server.PaidPetService)

local services = {
	Data = DataService,
	Map = MapBuilder,
	Tree = TreeService,
	Fruit = FruitService,
	Plot = PlotService,
	Game = GameService,
	Boss = BossService,
	Training = TrainingService,
	Treadmill = TreadmillService,
	Leaderboard = LeaderboardService,
	Tools = ToolService,
	Boost = BoostService,
	PaidPet = PaidPetService,
}

services.MapRefs = MapBuilder.Build()
FruitService.Init(services)
PlotService.Init(services)
TreeService.Init(services)
BossService.Init(services)
GameService.Init(services)
ToolService.Init(services)
TrainingService.Init(services)
TreadmillService.Init(services)
LeaderboardService.Init(services)
BoostService.Init(services)
PaidPetService.Init(services)

local function setupLeaderstats(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local strength = Instance.new("StringValue")
	strength.Name = "💪 Força"
	strength.Value = "0"
	strength.Parent = stats
	local coins = Instance.new("StringValue")
	coins.Name = "💰 Moedas"
	coins.Value = "0"
	coins.Parent = stats
	local pets = Instance.new("IntValue")
	pets.Name = "🐾 Pets"
	pets.Parent = stats
	local rebirths = Instance.new("IntValue")
	rebirths.Name = "♻️ Renasc."
	rebirths.Parent = stats
	stats.Parent = player
end

local function onCharacter(player, character)
	FruitService.Drop(player)
	local humanoid = character:WaitForChild("Humanoid", 10)
	character:WaitForChild("HumanoidRootPart", 10)
	if not player.Parent then
		return
	end
	task.wait(0.1)
	PlotService.TeleportHome(player)
	GameService.GiveAxe(player)
	ToolService.Sync(player) -- ovos e pets da mochila (a mochila é recriada ao renascer)
	if humanoid then
		humanoid.Died:Connect(function()
			FruitService.Drop(player)
		end)
	end
end

local function onPlayerAdded(player)
	setupLeaderstats(player)
	local data, saved = DataService.Load(player)
	if not player.Parent then
		DataService.Release(player)
		return
	end
	-- 💤 ganho offline (vai no snapshot como OfflinePending; o cliente mostra o popup)
	local okOffline, errOffline = pcall(GameService.ComputeOffline, player, data)
	if not okOffline then
		warn("[Main] ganho offline: " .. tostring(errOffline))
	end
	if not PlotService.Assign(player) then
		warn("[Main] Sem ninhos livres para " .. player.Name)
	end
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
	GameService.Sync(player)
	task.spawn(PaidPetService.Check, player)
	if not saved then
		task.delay(3, function()
			GameService.Notify(player, "⚠️ Progresso não será salvo (DataStore indisponível).", Color3.fromRGB(255, 200, 80))
		end)
	end
	task.delay(2, function()
		GameService.Notify(player, "🪓 Treine no Tronco de Treino para ganhar 💪 Força, corte árvores e choque pets!", Color3.fromRGB(255, 255, 255))
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	PlotService.Release(player)
	DataService.Release(player)
end)

-- Renda passiva dos pets (a cada segundo)
task.spawn(function()
	while true do
		task.wait(1)
		for player, data in pairs(DataService.All()) do
			if player.Parent then
				local cps = GameService.CPS(data)
				if cps > 0 then
					GameService.AddCoins(player, cps)
				end
			end
		end
	end
end)

-- Salvamento automático
task.spawn(function()
	while true do
		task.wait(Config.AutosaveInterval)
		for player in pairs(DataService.All()) do
			task.spawn(DataService.Save, player)
		end
	end
end)

game:BindToClose(function()
	local pending = 0
	for player in pairs(DataService.All()) do
		pending += 1
		task.spawn(function()
			DataService.Save(player)
			pending -= 1
		end)
	end
	local start = os.clock()
	while pending > 0 and os.clock() - start < 25 do
		task.wait(0.1)
	end
end)
