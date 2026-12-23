--!nocheck
-- Balões multiplicadores do treino: o servidor sorteia, guarda e valida cada balão;
-- o cliente (Client/Boosts) só desenha e avisa o clique.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local BoostService = {}
local B = Config.Boosts
local KINDS = { Strength = true, Speed = true }
local state = {} -- [Player] = { active, nextSpawn, bubbles = {[id] = bubble}, boosts = {[kind] = {mult, untilT}}, pass }
local nextId = 0

local function st(player)
	local s = state[player]
	if not s then
		s = { bubbles = {}, boosts = {}, nextSpawn = 0, pass = false }
		state[player] = s
	end
	return s
end

local function pick(list)
	local total = 0
	for _, e in ipairs(list) do
		total += e[2]
	end
	local r = math.random() * total
	for _, e in ipairs(list) do
		r -= e[2]
		if r <= 0 then
			return e[1]
		end
	end
	return list[#list][1]
end

local function ownsPass(player)
	if (B.passId or 0) == 0 then
		return RunService:IsStudio()
	end
	return st(player).pass
end

-- o jogador está treinando (chamado a cada golpe no tronco / passo na esteira)
function BoostService.Touch(player, kind, position)
	if KINDS[kind] and player.Parent then -- (quem já saiu não pode recriar o estado)
		st(player).active = { kind = kind, pos = position, t = os.clock() }
	end
end

-- multiplicador ativo do tipo (1 se nenhum)
function BoostService.Get(player, kind)
	local s = state[player]
	local b = s and s.boosts[kind]
	if b and os.clock() < b.untilT then
		return b.mult
	end
	return 1
end

local function publish(player, kind)
	local b = st(player).boosts[kind]
	local left = b and math.max(0, b.untilT - os.clock()) or 0
	player:SetAttribute("Boost" .. kind, left > 0 and b.mult or nil)
	player:SetAttribute("Boost" .. kind .. "End", left > 0 and (workspace:GetServerTimeNow() + left) or nil)
end

local function spawnBubble(player, s)
	local a = s.active
	local vip = math.random() < (B.vipChance or 0.2)
	local mult = pick(vip and B.vip or B.normal)
	local ang = math.random() * math.pi * 2
	local r = 5 + math.random() * 4
	local pos = a.pos + Vector3.new(math.cos(ang) * r, 1.5 + math.random() * 3, math.sin(ang) * r)
	nextId += 1
	s.bubbles[nextId] = { kind = a.kind, mult = mult, vip = vip, pos = pos, expires = os.clock() + B.life }
	Remotes.Boost:FireClient(player, "spawn", nextId, pos, mult, a.kind, vip, B.life)
end

local function click(player, id)
	local s = state[player]
	local bubble = s and s.bubbles[id]
	if not bubble then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - bubble.pos).Magnitude > 40 then
		return
	end
	if bubble.vip and not ownsPass(player) then
		if (B.passId or 0) ~= 0 then
			MarketplaceService:PromptGamePassPurchase(player, B.passId)
		end
		return
	end
	s.bubbles[id] = nil
	local now = os.clock()
	local b = s.boosts[bubble.kind]
	if not b or now >= b.untilT or bubble.mult > b.mult then
		s.boosts[bubble.kind] = { mult = bubble.mult, untilT = now + B.duration }
	elseif bubble.mult == b.mult then
		b.untilT += B.duration
	else
		b.untilT += B.duration * 0.5
	end
	publish(player, bubble.kind)
	Remotes.Boost:FireClient(player, "pop", id, bubble.mult, bubble.kind)
end

function BoostService.Init(_services)
	Remotes.Boost.OnServerEvent:Connect(function(player, action, id)
		if action == "click" and typeof(id) == "number" then
			click(player, id)
		end
	end)
	local function checkPass(player)
		if (B.passId or 0) ~= 0 then
			-- falha de rede: tenta de novo (senão quem pagou fica sem o passe a sessão toda)
			for attempt = 1, 3 do
				local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, B.passId)
				if not player.Parent then
					return -- saiu durante a consulta
				end
				if ok then
					if owns then -- (nunca volta para false: pode ter comprado durante a consulta)
						st(player).pass = true
					end
					return
				end
				task.wait(2 * attempt)
			end
		end
	end
	Players.PlayerAdded:Connect(checkPass)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(checkPass, player)
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		if bought and passId == B.passId and player.Parent then
			st(player).pass = true
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		state[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			for player, s in pairs(state) do
				local alive = 0
				for id, bubble in pairs(s.bubbles) do
					if now > bubble.expires then
						s.bubbles[id] = nil
					else
						alive += 1
					end
				end
				for kind, b in pairs(s.boosts) do
					if now >= b.untilT then
						s.boosts[kind] = nil
						publish(player, kind)
					end
				end
				local a = s.active
				if a and now - a.t < 2.5 and now >= s.nextSpawn and alive < B.maxAlive then
					s.nextSpawn = now + B.interval[1] + math.random() * (B.interval[2] - B.interval[1])
					spawnBubble(player, s)
				end
			end
		end
	end)
end

return BoostService
