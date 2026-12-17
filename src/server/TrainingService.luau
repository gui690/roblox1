--!nocheck
-- Treino de Força: golpear o Tronco de Treino do seu terreno dá 💪 Força (GRÁTIS).
-- Cada golpe também enche TrainProgress; com a barra cheia o treino melhora de graça.
-- Reaproveita o remote Chop (o cliente manda o modelo do tronco no lugar de uma árvore).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local TrainingService = {}
local S

local lastHit = {} -- [Player] = os.clock()
local syncPending = {} -- [Player] = true (Sync completo agendado)
local wobbling = {} -- [Model] = true

-- aceita o modelo do tronco ou qualquer peça/sub-modelo dentro dele
local function resolveStump(instance)
	while instance and instance ~= workspace do
		if instance:IsA("Model") and instance:GetAttribute("TrainingStump") then
			return instance
		end
		instance = instance.Parent
	end
	return nil
end

local function wobble(stump)
	local log = stump:FindFirstChild("Log")
	if not log or wobbling[log] then
		return
	end
	wobbling[log] = true
	local home = log:GetPivot()
	task.spawn(function()
		for i = 1, 3 do
			local a = math.rad((i % 2 == 0 and 1 or -1) * 3)
			log:PivotTo(home * CFrame.Angles(a, 0, a * 0.5) + Vector3.new(0, 0.08, 0))
			task.wait(0.04)
		end
		log:PivotTo(home)
		wobbling[log] = nil
	end)
end

-- Sync completo no máximo a cada 1.5 s enquanto treina (o resto é por atributo)
local function scheduleSync(player)
	if syncPending[player] then
		return
	end
	syncPending[player] = true
	task.delay(1.5, function()
		syncPending[player] = nil
		if player.Parent then
			S.Game.Sync(player)
		end
	end)
end

function TrainingService.Hit(player, target)
	if typeof(target) ~= "Instance" then
		return false
	end
	local stump = resolveStump(target)
	if not stump or not S.Plot.StumpPlot(stump) then
		return false
	end
	if stump:GetAttribute("Owner") ~= player.UserId then
		return true
	end
	local data = S.Data.Get(player)
	if not data then
		return true
	end
	local now = os.clock()
	if lastHit[player] and now - lastHit[player] < Config.Training.cooldown * 0.8 then
		return true
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return true
	end
	if not character:FindFirstChild("Machado") then
		return true
	end
	local stumpPart = stump.PrimaryPart
	if not stumpPart then
		return true
	end
	local p = stumpPart.Position
	local flatDist = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(p.X, 0, p.Z)).Magnitude
	if flatDist > (Config.Training.range or 14) then
		return true
	end
	lastHit[player] = now

	local gain = S.Game.TrainGain(data)
	local wasReady = S.Game.TrainReady(data)
	data.Strength += gain
	data.TrainProgress = (data.TrainProgress or 0) + gain
	S.Game.UpdateStrength(player, data)
	local becameReady = not wasReady and S.Game.TrainReady(data)
	if becameReady then
		S.Game.Notify(player, "🪓 Treino pronto para melhorar — GRÁTIS!", Color3.fromRGB(120, 255, 120))
	end

	-- novas zonas liberadas?
	local unlocked = S.Game.SyncZones(data)
	for _, zoneIndex in ipairs(unlocked) do
		S.Game.Notify(player, ("🌲 %s liberada! Você já tem Força para cortar lá."):format(Config.Zones[zoneIndex].name), Color3.fromRGB(120, 255, 120))
	end
	if #unlocked > 0 or becameReady then
		S.Game.Sync(player)
	else
		scheduleSync(player)
	end

	local attachment = stumpPart:FindFirstChild("ChipsAttachment")
	local chips = attachment and attachment:FindFirstChild("Chips")
	if chips then
		chips:Emit(6)
	end
	local sound = stumpPart:FindFirstChild("HitSound")
	if sound then
		sound.PlaybackSpeed = 0.9 + math.random() * 0.3
		sound:Play()
	end
	wobble(stump)
	Remotes.Effect:FireClient(player, "Strength", p + Vector3.new(0, 3.5, 0), gain)
	return true
end

function TrainingService.Init(services)
	S = services
	Remotes.Chop.OnServerEvent:Connect(function(player, target)
		TrainingService.Hit(player, target)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastHit[player] = nil
		syncPending[player] = nil
	end)
end

return TrainingService
