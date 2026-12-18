--!nocheck
-- Mostra o pet escolhido ("Seguir") de cada jogador seguindo o dono (só visual, no cliente).
-- Só UM pet segue; os outros ficam farmando no cercado da base.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local PetModels = require(Shared.PetModels)
local Widgets = require(script.Parent:WaitForChild("Widgets"))

local PetFollow = {}

local folder
local followers = {} -- [Player] = { key = string, pets = { {model, def} } }

local OFFSET = Vector3.new(-4, 0, 5) -- atrás e à esquerda do dono

local localData = nil -- último snapshot do jogador local (para achar o pet pelo uid)

local function clearPlayer(player)
	local entry = followers[player]
	if entry then
		for _, pet in ipairs(entry.pets) do
			pet.model:Destroy()
		end
	end
	followers[player] = nil
end

-- Chave (Config.Pets) do ÚNICO pet que segue o jogador, ou nil.
-- Atributos: "Following" = uid do pet (ou ""), "FollowingPet"/"FollowingKey" = chave do pet.
-- Servidor antigo (sem "Following"): usa o primeiro de "EquippedPets".
local function followKey(player)
	for _, attr in ipairs({ "FollowingPet", "FollowingKey" }) do
		local k = player:GetAttribute(attr)
		if type(k) == "string" then
			return (k ~= "" and Config.Pets[k]) and k or nil
		end
	end
	local following = player:GetAttribute("Following")
	if following == nil and player == Players.LocalPlayer and localData then
		following = localData.Following
	end
	if following == "" or following == false then
		return nil
	end
	if following ~= nil then
		if type(following) == "string" and Config.Pets[following] then
			return following
		end
		-- uid: procura nos pets do jogador local
		if player == Players.LocalPlayer and localData and type(localData.Pets) == "table" then
			for _, pet in ipairs(localData.Pets) do
				if tostring(pet.u) == tostring(following) then
					return pet.k
				end
			end
		end
	end
	-- sem a chave: o servidor ainda marca o seguidor em EquippedPets
	local equipped = player:GetAttribute("EquippedPets")
	if type(equipped) == "string" then
		local first = string.match(equipped, "[^,]+")
		if first and Config.Pets[first] then
			return first
		end
	end
	return nil
end

local function isGoldenPet(pet)
	return type(pet) == "table" and (pet.golden == true or pet.g == true or pet.gold == true)
end

-- Info do pet seguido: { golden, m, s }. Jogador local: pelo uid no snapshot.
-- Outros: atributos "FollowingGolden"/"FollowingMutation"/"FollowingSize" (se o servidor marcar).
local function followInfo(player)
	local info = {}
	if player == Players.LocalPlayer and localData and type(localData.Pets) == "table" then
		local following = player:GetAttribute("Following")
		if following == nil then
			following = localData.Following
		end
		if following ~= nil and following ~= "" then
			for _, pet in ipairs(localData.Pets) do
				if tostring(pet.u) == tostring(following) then
					return { golden = isGoldenPet(pet), m = pet.m, s = pet.s }
				end
			end
		end
	end
	info.golden = player:GetAttribute("FollowingGolden") == true
	local m, sz = player:GetAttribute("FollowingMutation"), player:GetAttribute("FollowingSize")
	info.m = (type(m) == "string" and m ~= "") and m or nil
	info.s = (type(sz) == "string" and sz ~= "") and sz or nil
	return info
end

local function rebuild(player)
	local key = followKey(player) or ""
	local info = key ~= "" and followInfo(player) or {}
	local sig = key .. "|" .. tostring(info.golden) .. "|" .. tostring(info.m) .. "|" .. tostring(info.s)
	local entry = followers[player]
	if entry and entry.sig == sig then
		return
	end
	clearPlayer(player)
	entry = { key = key, sig = sig, pets = {} }
	followers[player] = entry
	local def = key ~= "" and Config.Pets[key] or nil
	if def then
		-- só entra no workspace depois de posicionado (senão aparece na origem do mapa
		-- enquanto o personagem do dono ainda não carregou)
		local model = PetModels.Build(def, Widgets.petOpts(info) or { golden = info.golden })
		local scale = Widgets.sizeScale(info.s)
		table.insert(entry.pets, { model = model, def = def, scale = scale, size = info.s, cf = nil, phase = math.random() * 6 })
		Widgets.trackRainbow(model)
	end
end

local function watch(player)
	for _, attr in ipairs({ "Following", "FollowingPet", "FollowingKey", "FollowingGolden", "FollowingMutation", "FollowingSize", "EquippedPets" }) do
		player:GetAttributeChangedSignal(attr):Connect(function()
			rebuild(player)
		end)
	end
	rebuild(player)
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

function PetFollow.Init()
	folder = Instance.new("Folder")
	folder.Name = "ClientPets"
	folder.Parent = workspace

	for _, p in ipairs(Players:GetPlayers()) do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(clearPlayer)

	-- pets do cercado (servidor) com mutação arco-íris: anima a cor aqui no cliente
	local function checkRainbow(inst)
		if inst:IsA("Model") then
			task.defer(function()
				if inst.Parent and inst:GetAttribute("Rainbow") then
					Widgets.trackRainbow(inst)
				end
			end)
		end
	end
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and d:GetAttribute("Rainbow") then
			Widgets.trackRainbow(d)
		end
	end
	workspace.DescendantAdded:Connect(checkRainbow)

	-- snapshot do jogador local: resolve o uid de "Following" para a chave do pet
	local ok, Remotes = pcall(require, Shared.Remotes)
	if ok and Remotes and Remotes.Data then
		Remotes.Data.OnClientEvent:Connect(function(data)
			if type(data) == "table" then
				localData = data
				rebuild(Players.LocalPlayer)
			end
		end)
	end

	local t = 0
	RunService.RenderStepped:Connect(function(dt)
		t += dt
		for player, entry in pairs(followers) do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				local moving = humanoid and humanoid.MoveDirection.Magnitude > 0.1
				local base = root.CFrame
				local flat = CFrame.lookAt(base.Position, base.Position + Vector3.new(base.LookVector.X, 0, base.LookVector.Z))
				local groundY = base.Position.Y - (humanoid and (humanoid.HipHeight + root.Size.Y / 2) or 3)
				local alpha = 1 - math.exp(-dt * 8)
				for _, pet in ipairs(entry.pets) do
					local target = flat * CFrame.new(OFFSET * math.max(1, (pet.scale or 1) * (pet.def.size or 1)))
					local hop = moving and math.abs(math.sin(t * 10 + pet.phase)) * 1.2 or math.sin(t * 2 + pet.phase) * 0.25 + 0.25
					local y = groundY + PetModels.GroundOffset(pet.def, pet.size) + hop
					if pet.def.shape == "dragon" or pet.def.shape == "star" or (pet.def.shape == "bird" and pet.def.glow) then
						y += 3 + math.sin(t * 2 + pet.phase) * 0.5 -- voadores
					end
					local goal = CFrame.new(target.Position.X, y, target.Position.Z) * flat.Rotation
					pet.cf = pet.cf and pet.cf:Lerp(goal, alpha) or goal
					pet.model:PivotTo(pet.cf)
					if pet.model.Parent ~= folder then
						pet.model.Parent = folder
					end
				end
			end
		end
	end)
end

return PetFollow
