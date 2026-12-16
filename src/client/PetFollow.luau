--!nocheck
-- Mostra os pets equipados de todos os jogadores seguindo o dono (só visual, no cliente).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local PetModels = require(Shared.PetModels)

local PetFollow = {}

local folder
local followers = {} -- [Player] = { key = string, pets = { {model, def} } }

local OFFSETS = {
	Vector3.new(-4.5, 0, 4.5),
	Vector3.new(4.5, 0, 4.5),
	Vector3.new(0, 0, 7),
	Vector3.new(-7, 0, 1),
	Vector3.new(7, 0, 1),
}

local function clearPlayer(player)
	local entry = followers[player]
	if entry then
		for _, pet in ipairs(entry.pets) do
			pet.model:Destroy()
		end
	end
	followers[player] = nil
end

local function rebuild(player)
	clearPlayer(player)
	local key = player:GetAttribute("EquippedPets") or ""
	local entry = { key = key, pets = {} }
	followers[player] = entry
	for petKey in string.gmatch(key, "[^,]+") do
		local def = Config.Pets[petKey]
		if def then
			-- só entra no workspace depois de posicionado (senão aparece na origem do mapa
			-- enquanto o personagem do dono ainda não carregou)
			local model = PetModels.Build(def)
			table.insert(entry.pets, { model = model, def = def, cf = nil, phase = math.random() * 6 })
		end
	end
end

local function watch(player)
	player:GetAttributeChangedSignal("EquippedPets"):Connect(function()
		rebuild(player)
	end)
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
				for i, pet in ipairs(entry.pets) do
					local offset = OFFSETS[i] or Vector3.new(0, 0, 4 + i * 2)
					local target = flat * CFrame.new(offset)
					local hop = moving and math.abs(math.sin(t * 10 + pet.phase)) * 1.2 or math.sin(t * 2 + pet.phase) * 0.25 + 0.25
					local y = groundY + PetModels.GroundOffset(pet.def) + hop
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
