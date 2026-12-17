--!nocheck
-- Esteira: correr em cima da esteira do SEU terreno dá ⚡ Velocidade (GRÁTIS).
-- Cada tick também enche TreadProgress; com a barra cheia a esteira melhora de graça.
-- O modelo da esteira (attrs Treadmill=true, Owner=UserId, peça "Belt") é criado pelo
-- PlotService; aqui só procuramos por atributo e toleramos que ele ainda não exista.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local TreadmillService = {}
local S

local SYNC_INTERVAL = 1.5
local EFFECT_INTERVAL = 1
local SEARCH_INTERVAL = 2
local MAX_HEIGHT = 6

local belts = {} -- [Player] = BasePart
local nextSearch = {} -- [Player] = os.clock()
local lastSync = {} -- [Player] = os.clock()
local effectAt = {} -- [Player] = os.clock()
local effectAmount = {} -- [Player] = Velocidade acumulada desde o último efeito

local function findBelt(player)
	local plots = workspace:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	for _, inst in ipairs(plots:GetDescendants()) do
		if inst:IsA("Model") and inst:GetAttribute("Treadmill") and inst:GetAttribute("Owner") == player.UserId then
			local belt = inst:FindFirstChild("Belt", true)
			if belt and belt:IsA("BasePart") then
				return belt
			end
		end
	end
	return nil
end

-- esteira do jogador (com cache; revalida dono e se ainda existe)
local function beltOf(player, now)
	local belt = belts[player]
	if belt then
		local model = belt.Parent
		while model and not (model:IsA("Model") and model:GetAttribute("Treadmill")) do
			model = model.Parent
		end
		if belt:IsDescendantOf(workspace) and model and model:GetAttribute("Owner") == player.UserId then
			return belt
		end
		belts[player] = nil
	end
	if now < (nextSearch[player] or 0) then
		return nil
	end
	nextSearch[player] = now + SEARCH_INTERVAL
	belt = findBelt(player)
	belts[player] = belt
	return belt
end

local function isOnBelt(belt, root)
	local rel = belt.CFrame:PointToObjectSpace(root.Position)
	local size = belt.Size
	local y = rel.Y - size.Y / 2
	return math.abs(rel.X) <= size.X / 2 and math.abs(rel.Z) <= size.Z / 2 and y > 0 and y < MAX_HEIGHT
end

local function setOn(player, on)
	if player:GetAttribute("OnTreadmill") ~= on then
		player:SetAttribute("OnTreadmill", on)
	end
end

local function step(player, now)
	local data = S.Data.Get(player)
	if not data then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local belt = root and humanoid and humanoid.Health > 0 and beltOf(player, now)
	if not belt or not isOnBelt(belt, root) then
		setOn(player, false)
		effectAmount[player] = 0
		return
	end
	setOn(player, true)

	local gain = S.Game.TreadGain(data)
	local wasReady = S.Game.TreadReady(data)
	data.Speed = (data.Speed or 0) + gain
	data.TreadProgress = (data.TreadProgress or 0) + gain
	S.Game.UpdateSpeed(player, data)

	effectAmount[player] = (effectAmount[player] or 0) + gain
	if now - (effectAt[player] or 0) >= EFFECT_INTERVAL then
		effectAt[player] = now
		Remotes.Effect:FireClient(player, "Speed", belt.Position + Vector3.new(0, belt.Size.Y / 2 + 6, 0), effectAmount[player])
		effectAmount[player] = 0
	end

	local becameReady = not wasReady and S.Game.TreadReady(data)
	if becameReady then
		S.Game.Notify(player, "⚡ Esteira pronta para melhorar — GRÁTIS!", Color3.fromRGB(120, 255, 120))
	end
	if becameReady or now - (lastSync[player] or 0) >= SYNC_INTERVAL then
		lastSync[player] = now
		S.Game.Sync(player)
	end
end

function TreadmillService.IsOnTreadmill(player)
	return player:GetAttribute("OnTreadmill") == true
end

function TreadmillService.Init(services)
	S = services
	Players.PlayerRemoving:Connect(function(player)
		belts[player] = nil
		nextSearch[player] = nil
		lastSync[player] = nil
		effectAt[player] = nil
		effectAmount[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(Config.Treadmill.tick)
			local now = os.clock()
			for _, player in ipairs(Players:GetPlayers()) do
				local ok, err = pcall(step, player, now)
				if not ok then
					warn("[Treadmill] " .. tostring(err))
				end
			end
		end
	end)
end

return TreadmillService
