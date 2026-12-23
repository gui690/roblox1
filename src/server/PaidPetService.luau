--!nocheck
-- Criaturas Celestiais pagas: um gamepass por criatura (Config.PaidPets).
-- Quem tem o gamepass ganha a criatura uma vez (fica em data.PaidPets); ela não pode ser
-- liberada e sempre vale como um Celestial da maior zona já liberada (GameService.SyncZones).
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local PaidPetService = {}
local S

local CELESTIAL = Color3.fromRGB(120, 230, 255)

-- garante a criatura `base` no inventário (uma só). Devolve true se acabou de ganhar.
local function ensurePet(data, base)
	data.PaidPets = type(data.PaidPets) == "table" and data.PaidPets or {}
	data.PaidPets[base] = true
	for _, pet in ipairs(data.Pets) do
		local def = Config.Pets[pet.k]
		if def and def.paid == base then
			return false
		end
	end
	local key = Config.PaidPetKey(base, data.PaidZone or 1)
	local uid = data.NextUid
	data.NextUid += 1
	table.insert(data.Pets, { u = uid, k = key })
	data.Index[key] = true
	return true
end

local function grant(player, base)
	local data = S.Data.Get(player)
	local pp = Config.PaidPetByKey[base]
	if not data or not pp then
		return
	end
	if ensurePet(data, base) then
		S.Game.Notify(player, ("✨ Você ganhou a criatura Celestial %s! Ela está na sua mochila."):format(pp.name), CELESTIAL)
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player then
				S.Game.Notify(other, ("✨ %s agora tem o %s Celestial!"):format(player.DisplayName, pp.name), CELESTIAL)
			end
		end
	end
	S.Game.Sync(player)
end

-- confere os gamepasses do jogador (chamado ao entrar)
function PaidPetService.Check(player)
	local data = S.Data.Get(player)
	if not data then
		return
	end
	local changed = false
	for _, pp in ipairs(Config.PaidPets) do
		local owns = type(data.PaidPets) == "table" and data.PaidPets[pp.key] == true
		if not owns and (pp.passId or 0) ~= 0 then
			-- falha de rede: tenta de novo (senão quem pagou só recebe na próxima entrada)
			for attempt = 1, 3 do
				local ok, res = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pp.passId)
				if not player.Parent then
					return -- saiu durante a consulta (os dados já foram salvos)
				end
				if ok then
					owns = res == true
					break
				end
				task.wait(2 * attempt)
			end
		end
		if owns and ensurePet(data, pp.key) then
			changed = true
			S.Game.Notify(player, ("✨ %s Celestial entregue na sua mochila!"):format(pp.name), CELESTIAL)
		end
	end
	if changed and player.Parent then
		S.Game.Sync(player)
	end
end

-- botão da loja: abre a compra do gamepass (no Studio sem passId, entrega direto para testar)
function PaidPetService.Buy(player, data, base)
	local pp = Config.PaidPetByKey[base]
	if not pp then
		return false
	end
	if type(data.PaidPets) == "table" and data.PaidPets[base] then
		return false, "Você já tem o " .. pp.name .. "!"
	end
	if (pp.passId or 0) == 0 then
		if RunService:IsStudio() then
			task.defer(grant, player, base)
			return true, "(Studio) Compra simulada: " .. pp.name
		end
		return false, "🔒 " .. pp.name .. " chega em breve!"
	end
	MarketplaceService:PromptGamePassPurchase(player, pp.passId)
	return true
end

function PaidPetService.Init(services)
	S = services
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		if not bought then
			return
		end
		for _, pp in ipairs(Config.PaidPets) do
			if pp.passId ~= 0 and pp.passId == passId then
				grant(player, pp.key)
			end
		end
	end)
end

return PaidPetService
