-- Itens da mochila (Backpack): cada ovo recolhido e cada pet fora do cercado vira uma
-- Tool que o jogador segura na mão.
--   Ovo na mão: clicar dentro do próprio cercado coloca o ovo no chão (ele choca ali).
--   Pet na mão: clicar dentro do próprio cercado solta o pet lá.
-- A lista de Tools é refeita a partir dos dados (EggInv e Pets sem p = true) a cada Sync.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local ToolService = {}
local S

local PET_TOOL_MAX = Config.MaxPets -- todos os pets cabem na mochila (os melhores primeiro)

local function modules()
	local okE, EggModels = pcall(require, Shared:FindFirstChild("EggModels"))
	local okP, PetModels = pcall(require, Shared:FindFirstChild("PetModels"))
	return okE and EggModels or nil, okP and PetModels or nil
end

-- Tool com uma Handle invisível no centro do modelo (tudo soldado nela)
local function makeTool(name, model, height)
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1, 1, 1)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	if model then
		pcall(function()
			local _, size = model:GetBoundingBox()
			if size.Y > 0 then
				model:ScaleTo(model:GetScale() * height / size.Y)
			end
		end)
		local cf = model:GetBoundingBox()
		handle.CFrame = cf
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
				local w = Instance.new("WeldConstraint")
				w.Part0 = handle
				w.Part1 = d
				w.Parent = d
			elseif d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then
				d:Destroy()
			end
		end
		model.Parent = tool
	end
	handle.Parent = tool
	-- segura na frente do corpo, um pouco acima da mão
	tool.Grip = CFrame.new(0, -height * 0.35, 0.4)
	return tool
end

local function eggTool(player, entry)
	local EggModels = modules()
	local egg = Config.Eggs[entry.egg]
	local name = ("🥚 %s Lv %d"):format(egg and egg.name or "Ovo", entry.level or 1)
	local model
	if EggModels then
		local ok, m = pcall(EggModels.Build, entry.egg, { scale = 0.7, level = entry.level })
		model = ok and m or nil
	end
	local tool = makeTool(name, model, 2.1)
	tool.ToolTip = "Clique no chão do seu cercado para colocar o ovo ali"
	tool:SetAttribute("InvTag", "E:" .. entry.id)
	tool:SetAttribute("EggId", entry.id)
	tool.Equipped:Connect(function()
		player:SetAttribute("HoldingEgg", name)
	end)
	tool.Unequipped:Connect(function()
		if player:GetAttribute("HoldingEgg") == name then
			player:SetAttribute("HoldingEgg", nil)
		end
	end)
	-- o clique é tratado no cliente (EggPlacer): manda o ponto clicado no chão do cercado
	return tool
end

local function petTool(player, pet)
	local _, PetModels = modules()
	local def = Config.Pets[pet.k]
	local name = "🐾 " .. ((Config.PetDisplayName and def and Config.PetDisplayName(pet, def)) or (def and def.name) or "Pet")
	local model
	if PetModels and def then
		local ok, m = pcall(PetModels.Build, def, { golden = pet.golden, mutation = pet.m, size = pet.s })
		model = ok and m or nil
	end
	local tool = makeTool(name, model, 2.4)
	tool.ToolTip = "Clique dentro do seu cercado para soltar o pet"
	tool:SetAttribute("InvTag", "P:" .. tostring(pet.u))
	tool:SetAttribute("PetUid", pet.u)
	tool.Equipped:Connect(function()
		player:SetAttribute("HoldingPet", name)
	end)
	tool.Unequipped:Connect(function()
		if player:GetAttribute("HoldingPet") == name then
			player:SetAttribute("HoldingPet", nil)
		end
	end)
	tool.Activated:Connect(function()
		S.Game.RunAction(player, "PlacePet", pet.u)
	end)
	return tool
end

local function containers(player)
	local list = {}
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		table.insert(list, backpack)
	end
	if player.Character then
		table.insert(list, player.Character)
	end
	return list, backpack
end

-- Ferramenta com a etiqueta (na mochila ou na mão)
function ToolService.Find(player, tag)
	for _, c in ipairs((containers(player))) do
		for _, t in ipairs(c:GetChildren()) do
			if t:IsA("Tool") and t:GetAttribute("InvTag") == tag then
				return t
			end
		end
	end
	return nil
end

-- Tool que está na mão agora (nil se nenhuma)
function ToolService.Equipped(player)
	return player.Character and player.Character:FindFirstChildOfClass("Tool") or nil
end

function ToolService.Equip(player, tag)
	local tool = ToolService.Find(player, tag)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if tool and humanoid and humanoid.Health > 0 then
		humanoid:EquipTool(tool)
		return true
	end
	return false
end

function ToolService.Sync(player, data)
	data = data or (S and S.Data.Get(player))
	if not data then
		return
	end
	local list, backpack = containers(player)
	if not backpack then
		return
	end
	local want = {}
	for _, e in ipairs(data.EggInv or {}) do
		if Config.Eggs[e.egg] then
			want["E:" .. e.id] = { kind = "egg", entry = e }
		end
	end
	local loose = {}
	for _, pet in ipairs(data.Pets or {}) do
		if pet.p ~= true and Config.Pets[pet.k] then
			table.insert(loose, pet)
		end
	end
	table.sort(loose, function(a, b)
		local ca = S.Game.PetCPS and S.Game.PetCPS(data, a) or 0
		local cb = S.Game.PetCPS and S.Game.PetCPS(data, b) or 0
		if ca ~= cb then
			return ca > cb
		end
		return a.u > b.u
	end)
	-- o melhor de cada espécie sempre aparece; repetidos só até o limite
	local seen, count = {}, 0
	for pass = 1, 2 do
		for _, pet in ipairs(loose) do
			local tag = "P:" .. tostring(pet.u)
			if (pass == 1 and not seen[pet.k]) or (pass == 2 and not want[tag] and count < PET_TOOL_MAX) then
				seen[pet.k] = true
				count += 1
				want[tag] = { kind = "pet", pet = pet }
			end
		end
	end
	local have = {}
	for _, c in ipairs(list) do
		for _, t in ipairs(c:GetChildren()) do
			local tag = t:IsA("Tool") and t:GetAttribute("InvTag")
			if tag then
				if want[tag] and not have[tag] then
					have[tag] = true
				else
					t:Destroy()
				end
			end
		end
	end
	for tag, spec in pairs(want) do
		if not have[tag] then
			local ok, tool = pcall(spec.kind == "egg" and eggTool or petTool, player, spec.entry or spec.pet)
			if ok and tool then
				tool.Parent = backpack
			else
				warn("[ToolService]", tool)
			end
		end
	end
	-- ao renascer a Tool antiga some sem disparar Unequipped e o machado já está na mão:
	-- confere o que está na mão de verdade
	local held = ToolService.Equipped(player)
	if not held or not held:GetAttribute("EggId") then
		player:SetAttribute("HoldingEgg", nil)
	end
	if not held or not held:GetAttribute("PetUid") then
		player:SetAttribute("HoldingPet", nil)
	end
end

function ToolService.Init(services)
	S = services
end

return ToolService
