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
local SpiderClient = require(Client.SpiderClient)
local BeastClient = require(Client.BeastClient)
local AnimationController = require(Client.AnimationController)
local EggPlacer = require(Client.EggPlacer)
local PetAnimator = require(Client.PetAnimator)
local AdminPanel = require(Client.AdminPanel)
local Hotbar = require(Client.Hotbar)
local Aura = require(Client.Aura)
local Boosts = require(Client.Boosts)

UI.Init()
AnimationController.Init()
-- PetFollow desativado: os pets ficam só no cercado
AxeController.Init()
EggPlacer.Init()
PetAnimator.Init()
AdminPanel.Init()
Hotbar.OnBag = function()
	UI.Open("Eggs")
end
Hotbar.Init()
Aura.Init()
Boosts.Init()
BossClient.Init()
Jumpscare.Init()
SpiderClient.Init()
BeastClient.Init()

Remotes.Data.OnClientEvent:Connect(function(data)
	UI.Update(data)
	ZoneWalls.Update(data.Zones)
end)

Remotes.Notify.OnClientEvent:Connect(function(text, color)
	UI.Toast(text, color)
end)

Remotes.Hatched.OnClientEvent:Connect(function(petKey, isNew, eggIndex, level, m, sz)
	-- m/s separados (ou tabela {m, s}); "" = sem mutação
	local info = type(m) == "table" and m or { m = m, s = sz }
	if info.m == "" then info.m = nil end
	if info.s == "" then info.s = nil end
	task.spawn(UI.PlayHatch, petKey, isNew, eggIndex, (info.m or info.s) and info or nil)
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
