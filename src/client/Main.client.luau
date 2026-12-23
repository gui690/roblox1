--!nocheck
-- Ponto de entrada do cliente.
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local Client = script.Parent

-- Carrega cada módulo isolado: um com erro não derruba os outros
local function load(name)
	local ok, result = pcall(function()
		return require(Client[name])
	end)
	if not ok then
		warn(("[Main] módulo %s não carregou: %s"):format(name, tostring(result)))
		return {}
	end
	return result
end

-- Init em thread própria: erro ou espera (WaitForChild) de um não segura os demais
local function start(module)
	if module.Init then
		task.spawn(module.Init)
	end
end

local UI = load("UI")
local AxeController = load("AxeController")
local Effects = load("Effects")
local ZoneWalls = load("ZoneWalls")
local BossClient = load("BossClient")
local Jumpscare = load("Jumpscare")
local SpiderClient = load("SpiderClient")
local BeastClient = load("BeastClient")
local AnimationController = load("AnimationController")
local EggPlacer = load("EggPlacer")
local PetAnimator = load("PetAnimator")
local AdminPanel = load("AdminPanel")
local Hotbar = load("Hotbar")
local Aura = load("Aura")
local Boosts = load("Boosts")

-- a interface vem primeiro e na mesma thread: o primeiro snapshot precisa dela montada
if UI.Init then
	local ok, err = pcall(UI.Init)
	if not ok then
		warn("[Main] UI.Init: " .. tostring(err))
	end
end
start(AnimationController)
-- PetFollow desativado: os pets ficam só no cercado
start(AxeController)
start(EggPlacer)
start(PetAnimator)
start(AdminPanel)
Hotbar.OnBag = function()
	UI.Open("Eggs")
end
start(Hotbar)
start(Aura)
start(Boosts)
start(BossClient)
start(Jumpscare)
start(SpiderClient)
start(BeastClient)

Remotes.Data.OnClientEvent:Connect(function(data)
	-- separados: erro na interface não impede as paredes das zonas de atualizar
	if UI.Update then
		task.spawn(UI.Update, data)
	end
	if ZoneWalls.Update then
		ZoneWalls.Update(data.Zones)
	end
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
