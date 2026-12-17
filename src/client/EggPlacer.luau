--!nocheck
-- Ovo na mão: o clique (ou toque) coloca o ovo exatamente no ponto do chão
-- do cercado em que o jogador clicou. Mostra um círculo no chão onde ele vai cair.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local EggPlacer = {}

local player = Players.LocalPlayer
local mouse = player:GetMouse()

local function inOwnPen(part)
	-- o chão do cercado chama "PenFloor"; o modelo do cercado guarda o dono em "Owner"
	return part ~= nil and part.Name == "PenFloor" and part.Parent ~= nil and part.Parent:GetAttribute("Owner") == player.UserId
end

local ghost
local function getGhost()
	if not ghost then
		ghost = Instance.new("Part")
		ghost.Name = "EggGhost"
		ghost.Shape = Enum.PartType.Cylinder
		ghost.Size = Vector3.new(0.15, 4, 4)
		ghost.Anchored = true
		ghost.CanCollide = false
		ghost.CanQuery = false
		ghost.CanTouch = false
		ghost.Material = Enum.Material.Neon
		ghost.Color = Color3.fromRGB(120, 255, 140)
		ghost.Transparency = 0.45
		mouse.TargetFilter = ghost
	end
	return ghost
end

local function held()
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	if tool and tool:GetAttribute("EggId") then
		return tool
	end
	return nil
end

local busy = false
local function place(tool)
	if busy then
		return
	end
	local id = tool:GetAttribute("EggId")
	local hit = mouse.Hit
	if not id or not hit then
		return
	end
	busy = true
	task.spawn(function()
		pcall(function()
			Remotes.Action:InvokeServer("PlaceEggAt", id, hit.Position.X, hit.Position.Z)
		end)
		busy = false
	end)
end

local hooked = setmetatable({}, { __mode = "k" })
local function hook(tool)
	if hooked[tool] or not tool:IsA("Tool") then
		return
	end
	hooked[tool] = true
	tool.Activated:Connect(function()
		if tool:GetAttribute("EggId") then
			place(tool)
		end
	end)
end

local function watch(container)
	for _, c in ipairs(container:GetChildren()) do
		hook(c)
	end
	container.ChildAdded:Connect(hook)
end

function EggPlacer.Init()
	local function onCharacter(character)
		watch(character)
	end
	if player.Character then
		onCharacter(player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
	local backpack = player:WaitForChild("Backpack", 10)
	if backpack then
		watch(backpack)
	end
	player.ChildAdded:Connect(function(c)
		if c:IsA("Backpack") then
			watch(c)
		end
	end)

	-- círculo verde mostrando onde o ovo vai ficar
	RunService.RenderStepped:Connect(function()
		local tool = held()
		local g = ghost
		if tool and inOwnPen(mouse.Target) then
			g = getGhost()
			local p = mouse.Hit.Position
			g.CFrame = CFrame.new(p.X, mouse.Target.Position.Y + mouse.Target.Size.Y / 2 + 0.08, p.Z) * CFrame.Angles(0, 0, math.rad(90))
			g.Parent = workspace
		elseif g then
			g.Parent = nil
		end
	end)
end

return EggPlacer
