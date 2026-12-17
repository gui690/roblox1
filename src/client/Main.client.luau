--!nocheck
-- Ponto de entrada do cliente.
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local Client = script.Parent
local UI = require(Client.UI)
local PetFollow = require(Client.PetFollow)
local AxeController = require(Client.AxeController)
local Effects = require(Client.Effects)
local ZoneWalls = require(Client.ZoneWalls)
local BossClient = require(Client.BossClient)
local Jumpscare = require(Client.Jumpscare)
local AnimationController = require(Client.AnimationController)
local Sprint = require(Client.Sprint)

UI.Init()
AnimationController.Init()
PetFollow.Init()
AxeController.Init()
BossClient.Init()
Jumpscare.Init()
Sprint.Init()

Remotes.Data.OnClientEvent:Connect(function(data)
	UI.Update(data)
	ZoneWalls.Update(data.Zones)
end)

Remotes.Notify.OnClientEvent:Connect(function(text, color)
	UI.Toast(text, color)
end)

Remotes.Hatched.OnClientEvent:Connect(function(petKey, isNew, eggIndex)
	task.spawn(UI.PlayHatch, petKey, isNew, eggIndex)
end)

Remotes.Effect.OnClientEvent:Connect(function(kind, position, amount)
	Effects.Handle(kind, position, amount, UI)
end)

-- Barracas que abrem janelas no cliente
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "ShopPrompt" then
		UI.Open("Shop")
	elseif prompt.Name == "RebirthPrompt" then
		UI.Open("Rebirth")
	end
end)
