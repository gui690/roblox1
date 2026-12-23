--!nocheck
-- Controla o machado: clique (ou segure) para cortar a árvore / tronco de treino mirado ou o mais próximo.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local AnimationController = require(script.Parent.AnimationController)

local player = Players.LocalPlayer
local mouse = player:GetMouse()

local AxeController = {}

local holding = false
local loopRunning = false
local lastSwing = 0
local hooked = setmetatable({}, { __mode = "k" })

local STUMP_RANGE = 14
local STUMP_SCAN_INTERVAL = 1.5

local function isTree(model)
	return model:GetAttribute("TreeId") ~= nil
end

local function isMyStump(model)
	return model:GetAttribute("TrainingStump") == true and model:GetAttribute("Owner") == player.UserId
end

-- sobe na hierarquia até achar a árvore ou o tronco de treino
local function findTarget(part)
	while part and part ~= workspace do
		if part:IsA("Model") and (isTree(part) or part:GetAttribute("TrainingStump") == true) then
			return part
		end
		part = part.Parent
	end
	return nil
end

-- zona bloqueada por força: precisa de Strength >= Config.ZoneStrength[zona]
local function isLocked(tree)
	local zone = tree:GetAttribute("Zone")
	local req = Config.ZoneStrength and (Config.ZoneStrength[zone] or Config.ZoneStrength[tonumber(zone)])
	if not req then
		return false
	end
	return (player:GetAttribute("Strength") or 0) < req
end

local function flatDist(model, root)
	local p = model.WorldPivot.Position
	return (Vector3.new(p.X, 0, p.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude
end

-- valida um alvo e devolve a distância (ou nil se não serve)
local function validDist(model, root)
	if not model or not model.Parent then
		return nil
	end
	if isTree(model) then
		if not model:GetAttribute("Alive") or isLocked(model) then
			return nil
		end
		local d = flatDist(model, root)
		return d <= Config.ChopRange and d or nil
	elseif isMyStump(model) then
		if model:GetAttribute("Alive") == false then
			return nil
		end
		local d = flatDist(model, root)
		return d <= STUMP_RANGE and d or nil
	end
	return nil
end

-- cache dos troncos de treino do jogador (ficam dentro do terreno dele)
local stumps = {}
local lastScan = -math.huge
local function myStumps()
	local now = os.clock()
	-- cada jogador tem um tronco só: enquanto o achado valer, não varre os terrenos de novo
	if stumps[1] and stumps[1]:IsDescendantOf(workspace) and isMyStump(stumps[1]) then
		return stumps
	end
	if now - lastScan < STUMP_SCAN_INTERVAL then
		return stumps
	end
	lastScan = now
	stumps = {}
	for _, container in ipairs({ workspace:FindFirstChild("Plots"), workspace:FindFirstChild("TrainingStumps") }) do
		for _, d in ipairs(container and container:GetDescendants() or {}) do
			if d:IsA("Model") and isMyStump(d) then
				table.insert(stumps, d)
			end
		end
	end
	return stumps
end

local function targetModel()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	-- 1) o que está sob o mouse
	local aimed = findTarget(mouse.Target)
	if aimed and validDist(aimed, root) then
		return aimed
	end
	-- 2) o mais próximo no alcance (árvores e o próprio tronco de treino)
	local best, bestDist = nil, math.huge
	local trees = workspace:FindFirstChild("Trees")
	if trees then
		for _, tree in ipairs(trees:GetChildren()) do
			local d = validDist(tree, root)
			if d and d < bestDist then
				best, bestDist = tree, d
			end
		end
	end
	for _, stump in ipairs(myStumps()) do
		local d = validDist(stump, root)
		if d and d < bestDist then
			best, bestDist = stump, d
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
	local target = targetModel()
	-- golpe procedural (sem IDs de animação) — ver AnimationController:
	-- de lado na altura do tronco para árvores, por cima da cabeça no tronco de treino
	AnimationController.Swing((target and isTree(target)) and "side" or "overhead")
	-- para os OUTROS jogadores verem o golpe: o Animate padrão toca o "Slash" quando aparece
	-- um StringValue "toolanim" na ferramenta (ele mesmo remove o valor). A animação é do
	-- personagem local, então replica; aqui ela fica escondida pelo golpe procedural dos braços.
	if tool and tool.Parent == player.Character then
		local anim = Instance.new("StringValue")
		anim.Name = "toolanim"
		anim.Value = "Slash"
		anim.Parent = tool
		task.delay(0.5, function()
			if anim.Parent then
				anim:Destroy()
			end
		end)
	end
	if target then
		Remotes.Chop:FireServer(target)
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
			-- morreu/trocou de machado com o botão apertado: o Deactivated não chega, e "holding"
			-- preso em true deixava o BALANÇO AUTOMÁTICO parado
			if tool.Parent ~= player.Character then
				holding = false
			end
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

-- Botão "BALANÇO AUTOMÁTICO": com o machado na mão, bate sozinho na árvore mais próxima
local auto = false
local autoGui, autoBtn
local function axeInHand()
	local c = player.Character
	local t = c and c:FindFirstChild("Machado")
	return (t and t:IsA("Tool")) and t or nil
end
local function refreshAuto()
	if not autoBtn then
		return
	end
	-- some quando um menu está aberto (não fica na frente das janelas)
	autoBtn.Visible = axeInHand() ~= nil and not player:GetAttribute("MenuOpen")
	autoBtn.BackgroundColor3 = auto and Color3.fromRGB(60, 200, 90) or Color3.fromRGB(225, 50, 50)
	autoBtn.Title.Text = auto and "BALANÇO AUTOMÁTICO: LIGADO" or "BALANÇO AUTOMÁTICO"
	autoBtn.Sub.Text = auto and "Clique para parar" or "Clique para começar"
end
local function buildAuto()
	autoGui = Instance.new("ScreenGui")
	autoGui.Name = "AutoSwing"
	autoGui.ResetOnSpawn = false
	autoGui.DisplayOrder = -1 -- atrás das janelas do jogo
	autoGui.Parent = player:WaitForChild("PlayerGui")
	player:GetAttributeChangedSignal("MenuOpen"):Connect(refreshAuto)
	autoBtn = Instance.new("TextButton")
	autoBtn.Name = "Auto"
	autoBtn.AnchorPoint = Vector2.new(0.5, 1)
	autoBtn.Position = UDim2.new(0.5, 0, 1, -112)
	autoBtn.Size = UDim2.fromOffset(260, 54)
	autoBtn.Text = ""
	autoBtn.Visible = false
	autoBtn.Parent = autoGui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = autoBtn
	local st = Instance.new("UIStroke")
	st.Thickness = 4
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Color = Color3.fromRGB(30, 15, 15)
	st.Parent = autoBtn
	for _, info in ipairs({ { "Title", 0.05, 0.55 }, { "Sub", 0.6, 0.34 } }) do
		local l = Instance.new("TextLabel")
		l.Name = info[1]
		l.BackgroundTransparency = 1
		l.Size = UDim2.new(1, -16, info[3], 0)
		l.Position = UDim2.new(0, 8, info[2], 0)
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextColor3 = Color3.new(1, 1, 1)
		l.Parent = autoBtn
		local ls = Instance.new("UIStroke")
		ls.Thickness = 2.5
		ls.Parent = l
	end
	autoBtn.Activated:Connect(function()
		auto = not auto
		refreshAuto()
	end)
	task.spawn(function()
		while autoGui.Parent do
			task.wait(Config.ChopCooldown)
			local tool = axeInHand()
			if auto and tool and not holding and targetModel() then
				swing(tool)
			end
		end
	end)
	refreshAuto()
end

function AxeController.Init()
	buildAuto()
	local function watchChar(c)
		c.ChildAdded:Connect(refreshAuto)
		c.ChildRemoved:Connect(refreshAuto)
		refreshAuto()
	end
	if player.Character then
		watchChar(player.Character)
	end
	player.CharacterAdded:Connect(watchChar)
	if player.Character then
		onCharacter(player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
end

return AxeController
