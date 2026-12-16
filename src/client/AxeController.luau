--!nocheck
-- Controla o machado: clique (ou segure) para cortar a árvore mirada ou a mais próxima.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer
local mouse = player:GetMouse()

local AxeController = {}

local holding = false
local loopRunning = false
local lastSwing = 0
local hooked = setmetatable({}, { __mode = "k" })

local function findTree(part)
	while part and part ~= workspace do
		if part:IsA("Model") and part:GetAttribute("TreeId") then
			return part
		end
		part = part.Parent
	end
	return nil
end

-- zonas ainda bloqueadas têm paredes locais em workspace.ZoneLocks (ver ZoneWalls)
local function isLocked(tree)
	local locks = workspace:FindFirstChild("ZoneLocks")
	return locks ~= nil and locks:FindFirstChild("Lock" .. tostring(tree:GetAttribute("Zone"))) ~= nil
end

local function targetTree()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local function inRange(tree)
		local p = tree.WorldPivot.Position
		local d = (Vector3.new(p.X, 0, p.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude
		return d <= Config.ChopRange
	end
	local aimed = findTree(mouse.Target)
	if aimed and aimed:GetAttribute("Alive") and not isLocked(aimed) and inRange(aimed) then
		return aimed
	end
	local trees = workspace:FindFirstChild("Trees")
	if not trees then
		return nil
	end
	local best, bestDist = nil, math.huge
	for _, tree in ipairs(trees:GetChildren()) do
		if tree:GetAttribute("Alive") and not isLocked(tree) then
			local p = tree.WorldPivot.Position
			local d = (Vector3.new(p.X, 0, p.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude
			if d <= Config.ChopRange and d < bestDist then
				best, bestDist = tree, d
			end
		end
	end
	return best
end

local function swing(tool)
	local now = os.clock()
	if now - lastSwing < Config.ChopCooldown then
		return
	end
	lastSwing = now
	-- usa a animação padrão de "golpe" de ferramenta do Roblox
	local anim = Instance.new("StringValue")
	anim.Name = "toolanim"
	anim.Value = "Slash"
	anim.Parent = tool
	game:GetService("Debris"):AddItem(anim, 1)
	local tree = targetTree()
	if tree then
		Remotes.Chop:FireServer(tree)
	end
end

local function hookTool(tool)
	if not tool:IsA("Tool") or tool.Name ~= "Machado" or hooked[tool] then
		return
	end
	hooked[tool] = true
	tool.Activated:Connect(function()
		holding = true
		swing(tool)
		if loopRunning then
			return
		end
		loopRunning = true
		task.spawn(function()
			while holding and tool.Parent == player.Character do
				task.wait(Config.ChopCooldown)
				if holding and tool.Parent == player.Character then
					swing(tool)
				end
			end
			loopRunning = false
		end)
	end)
	tool.Deactivated:Connect(function()
		holding = false
	end)
	tool.Unequipped:Connect(function()
		holding = false
	end)
end

local function onCharacter(character)
	for _, child in ipairs(character:GetChildren()) do
		hookTool(child)
	end
	character.ChildAdded:Connect(hookTool)
end

function AxeController.Init()
	if player.Character then
		onCharacter(player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
end

return AxeController
