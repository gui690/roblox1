--!nocheck
-- Ninhos: cada jogador ganha um terreno com um ninho e um ovo que cresce
-- conforme é alimentado com frutas.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)

local PlotService = {}
local S

local plots = {} -- array de { model, owner, egg, ... }
local playerPlot = {} -- [Player] = plot

local EGG_MIN = Vector3.new(4, 5, 4)
local EGG_MAX = Vector3.new(8, 10, 8)
local lastTouchFeed = {} -- [Player] = os.clock() (Touched dispara várias vezes por segundo)

local trainingStumps = {} -- [Model] = plot

-- Tronco de Treino: toco voxel com alvo + placa com "Melhorar treino".
-- Fica no canto do terreno, longe do ninho (lado +X local, perto da entrada).
local function buildTrainingStump(model, index, base)
	local Block = S.Map.Block
	local BARK = Color3.fromRGB(125, 82, 46)
	local BARK_DARK = Color3.fromRGB(95, 60, 34)
	local RINGS = Color3.fromRGB(225, 185, 120)
	local RED = Color3.fromRGB(225, 45, 45)
	local WHITE = Color3.fromRGB(250, 250, 250)

	local stumpModel = Instance.new("Model")
	stumpModel.Name = "TrainingStump"
	stumpModel:SetAttribute("TrainingStump", true)
	stumpModel:SetAttribute("PlotIndex", index)

	-- o tronco (wobble) fica num sub-modelo; a placa não mexe
	local log = Instance.new("Model")
	log.Name = "Log"
	log.Parent = stumpModel

	local logCF = base * CFrame.new(15, 0.6, -6) -- base do toco, no chão do terreno
	local H = 4.4
	-- corpo: duas placas cruzadas (cantos chanfrados) = cilindro voxel
	local stump = Block(log, "Stump", Vector3.new(5.6, H, 4.2), logCF * CFrame.new(0, H / 2, 0), BARK, Enum.Material.Wood)
	Block(log, "StumpBody", Vector3.new(4.2, H, 5.6), logCF * CFrame.new(0, H / 2, 0), BARK, Enum.Material.Wood)
	-- topo claro com anéis
	Block(log, "TopRings", Vector3.new(5, 0.3, 3.6), logCF * CFrame.new(0, H + 0.15, 0), RINGS, Enum.Material.Wood, { CanCollide = false })
	Block(log, "TopRings", Vector3.new(3.6, 0.3, 5), logCF * CFrame.new(0, H + 0.15, 0), RINGS, Enum.Material.Wood, { CanCollide = false })
	Block(log, "TopCore", Vector3.new(1.4, 0.36, 1.4), logCF * CFrame.new(0, H + 0.2, 0), BARK_DARK, Enum.Material.Wood, { CanCollide = false })
	-- raízes
	for i = 0, 3 do
		local a = math.rad(i * 90 + 45)
		Block(log, "Root", Vector3.new(1.6, 1.3, 1.6), logCF * CFrame.new(math.cos(a) * 3, 0.65, math.sin(a) * 3), BARK_DARK, Enum.Material.Wood)
	end
	-- alvo pintado na face virada para a entrada (-Z local)
	local face = logCF * CFrame.new(0, H * 0.55, -2.86)
	Block(log, "TargetOuter", Vector3.new(3.4, 3.4, 0.12), face, RED, Enum.Material.SmoothPlastic, { CanCollide = false })
	Block(log, "TargetMid", Vector3.new(2.4, 2.4, 0.12), face * CFrame.new(0, 0, -0.06), WHITE, Enum.Material.SmoothPlastic, { CanCollide = false })
	Block(log, "TargetInner", Vector3.new(1.3, 1.3, 0.12), face * CFrame.new(0, 0, -0.12), RED, Enum.Material.SmoothPlastic, { CanCollide = false })
	Block(log, "TargetDot", Vector3.new(0.5, 0.5, 0.12), face * CFrame.new(0, 0, -0.18), WHITE, Enum.Material.Neon, { CanCollide = false })
	log.PrimaryPart = stump

	-- lascas + som do golpe
	local attachment = Instance.new("Attachment")
	attachment.Name = "ChipsAttachment"
	attachment.Position = Vector3.new(0, 0.5, -2.2)
	attachment.Parent = stump
	local chips = Instance.new("ParticleEmitter")
	chips.Name = "Chips"
	chips.Rate = 0
	chips.Color = ColorSequence.new(RINGS)
	chips.Size = NumberSequence.new(0.35)
	chips.Lifetime = NumberRange.new(0.4, 0.8)
	chips.Speed = NumberRange.new(8, 14)
	chips.SpreadAngle = Vector2.new(60, 60)
	chips.Acceleration = Vector3.new(0, -40, 0)
	chips.Parent = attachment
	local sound = Instance.new("Sound")
	sound.Name = "HitSound"
	sound.SoundId = "rbxasset://sounds/swordslash.wav"
	sound.Volume = 0.5
	sound.RollOffMaxDistance = 50
	sound.Parent = stump

	-- placa: dois postes + quadro, atrás do toco, virada para a entrada
	local signCF = base * CFrame.new(15, 0.6, 1)
	for _, sx in ipairs({ -1, 1 }) do
		Block(stumpModel, "SignPost", Vector3.new(0.7, 6.4, 0.7), signCF * CFrame.new(sx * 3.2, 3.2, 0), BARK_DARK, Enum.Material.WoodPlanks)
	end
	local board = Block(stumpModel, "SignBoard", Vector3.new(7.6, 3.6, 0.5), signCF * CFrame.new(0, 5.2, 0), WHITE)
	S.Map.SurfaceText(board, "🪓 Tronco de Treino", Color3.fromRGB(90, 90, 100))
	Block(stumpModel, "SignRoof", Vector3.new(8.4, 0.5, 1.2), signCF * CFrame.new(0, 7.25, 0), Color3.fromRGB(255, 170, 40), Enum.Material.SmoothPlastic)

	local upgrade = Instance.new("ProximityPrompt")
	upgrade.Name = "UpgradePrompt"
	upgrade.ActionText = "Melhorar treino"
	upgrade.ObjectText = "Tronco de Treino"
	upgrade.KeyboardKeyCode = Enum.KeyCode.F
	upgrade.HoldDuration = 0.3
	upgrade.MaxActivationDistance = 10
	upgrade.RequiresLineOfSight = false
	upgrade.Parent = board

	stumpModel.PrimaryPart = stump
	stumpModel.Parent = model
	return stumpModel, board, upgrade
end

local function buildPlot(index, position)
	local Block = S.Map.Block
	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	-- a entrada do terreno (lado -Z local) fica virada para a praça (x = 0)
	local toward = Vector3.new(-position.X, 0, 0)
	if math.abs(position.X) < 1 then
		toward = Vector3.new(0, 0, -1)
	end
	local base = CFrame.lookAt(position, position + toward.Unit)
	local size = Config.PlotSize
	local half = size / 2

	local WOOD = Color3.fromRGB(150, 100, 60)
	local WHITE = Color3.fromRGB(250, 250, 250)
	local STONE_A = Color3.fromRGB(215, 215, 220)
	local STONE_B = Color3.fromRGB(180, 180, 188)

	-- grama do terreno (studs clássicos)
	local pad = Block(model, "Pad", Vector3.new(size, 0.6, size), base * CFrame.new(0, 0.3, 0), Color3.fromRGB(105, 225, 80), Enum.Material.Plastic)
	pad.TopSurface = Enum.SurfaceType.Studs

	-- piso de pedra quadriculado em volta do ninho + caminho até a entrada
	local T = 4
	for ix = -3, 3 do
		for iz = -2, 4 do
			local color = ((ix + iz) % 2 == 0) and STONE_A or STONE_B
			Block(model, "Floor", Vector3.new(T, 0.2, T), base * CFrame.new(ix * T, 0.7, iz * T), color, Enum.Material.Slate, { CanQuery = false })
		end
	end
	for iz = -4, -3 do
		for ix = -1, 0 do
			local color = ((ix + iz) % 2 == 0) and STONE_A or STONE_B
			Block(model, "Floor", Vector3.new(T, 0.2, T), base * CFrame.new(ix * T + T / 2, 0.7, iz * T), color, Enum.Material.Slate, { CanQuery = false })
		end
	end

	-- cerca branca e de madeira (com abertura na entrada)
	local GATE = 5 -- metade da largura da abertura
	local function fenceRun(fromX, fromZ, toX, toZ)
		local a = Vector3.new(fromX, 0, fromZ)
		local b = Vector3.new(toX, 0, toZ)
		local len = (b - a).Magnitude
		local mid = (a + b) / 2
		local along = CFrame.lookAt(mid, b)
		for _, h in ipairs({ 1.6, 3 }) do
			Block(model, "FenceRail", Vector3.new(0.4, 0.5, len), base * CFrame.new(mid.X, h, mid.Z) * (along - along.Position), WHITE, Enum.Material.SmoothPlastic)
		end
		local posts = math.max(1, math.floor(len / 5))
		for k = 0, posts do
			local p = a:Lerp(b, k / posts)
			Block(model, "FencePost", Vector3.new(0.8, 4, 0.8), base * CFrame.new(p.X, 2, p.Z), WOOD, Enum.Material.WoodPlanks)
			Block(model, "FenceCap", Vector3.new(1, 0.3, 1), base * CFrame.new(p.X, 4.15, p.Z), WHITE, Enum.Material.SmoothPlastic)
		end
	end
	local e = half - 0.5
	fenceRun(-e, e, e, e) -- fundo
	fenceRun(-e, -e, -e, e) -- lados
	fenceRun(e, -e, e, e)
	fenceRun(-e, -e, -GATE - 1, -e) -- frente (dois pedaços)
	fenceRun(GATE + 1, -e, e, -e)

	-- arco de pedra clara na entrada, com a placa do dono em cima
	for _, sx in ipairs({ -1, 1 }) do
		Block(model, "ArchPillar", Vector3.new(2, 11, 2), base * CFrame.new(sx * (GATE + 0.5), 5.5, -e), STONE_A, Enum.Material.Slate)
		Block(model, "ArchFoot", Vector3.new(2.6, 1.2, 2.6), base * CFrame.new(sx * (GATE + 0.5), 0.6, -e), STONE_B, Enum.Material.Slate)
		Block(model, "ArchCap", Vector3.new(1.4, 1, 1.4), base * CFrame.new(sx * (GATE + 2.5), 16.5, -e), Color3.fromRGB(255, 200, 60), Enum.Material.SmoothPlastic)
	end
	Block(model, "ArchBeam", Vector3.new(GATE * 2 + 3, 1.4, 2), base * CFrame.new(0, 11.7, -e), STONE_A, Enum.Material.Slate)

	-- ninho: palha + anel de galhos
	local nestCF = base * CFrame.new(0, 0.6, 4)
	local straw = Block(model, "Straw", Vector3.new(1.2, 11, 11), nestCF * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(235, 200, 110), Enum.Material.Fabric)
	straw.Shape = Enum.PartType.Cylinder
	for i = 0, 11 do
		local a = math.rad(i * 30)
		Block(model, "Twig", Vector3.new(3.2, 1.4, 1.2), nestCF * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.2, -5.2) * CFrame.Angles(0, 0, math.rad((i % 2 == 0) and 12 or -12)), Color3.fromRGB(140, 95, 55), Enum.Material.Wood)
	end

	-- ovo
	local egg = Block(model, "Egg", EGG_MIN, nestCF * CFrame.new(0, 1.2 + EGG_MIN.Y / 2, 0), Color3.fromRGB(245, 230, 200))
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = egg
	egg:SetAttribute("BaseY", nestCF.Position.Y + 1.2)

	local bill = Instance.new("BillboardGui")
	bill.Name = "EggGui"
	bill.Size = UDim2.fromOffset(170, 56)
	bill.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	bill.MaxDistance = 60
	bill.LightInfluence = 0
	bill.Parent = egg
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.fromScale(1, 0.45)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Text = "Ninho livre"
	title.Parent = bill
	local tStroke = Instance.new("UIStroke")
	tStroke.Thickness = 2.5
	tStroke.Parent = title
	local barBack = Instance.new("Frame")
	barBack.Name = "Bar"
	barBack.Size = UDim2.fromScale(1, 0.42)
	barBack.Position = UDim2.fromScale(0, 0.55)
	barBack.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
	barBack.Parent = bill
	Instance.new("UICorner").Parent = barBack
	local bStroke = Instance.new("UIStroke")
	bStroke.Thickness = 2.5
	bStroke.Parent = barBack
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 200, 50)
	fill.Parent = barBack
	Instance.new("UICorner").Parent = fill
	local barText = Instance.new("TextLabel")
	barText.Name = "Text"
	barText.Size = UDim2.fromScale(1, 1)
	barText.BackgroundTransparency = 1
	barText.Font = Enum.Font.FredokaOne
	barText.TextScaled = true
	barText.TextColor3 = Color3.new(1, 1, 1)
	barText.Text = ""
	barText.ZIndex = 2
	barText.Parent = barBack
	local btStroke = Instance.new("UIStroke")
	btStroke.Thickness = 1.5
	btStroke.Parent = barText

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "EggPrompt"
	prompt.ActionText = "Alimentar ovo"
	prompt.ObjectText = "Ninho"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = egg

	-- partículas para quando chocar
	local burst = Instance.new("ParticleEmitter")
	burst.Name = "Burst"
	burst.Rate = 0
	burst.LightEmission = 1
	burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
	burst.Lifetime = NumberRange.new(0.6, 1.2)
	burst.Speed = NumberRange.new(15, 25)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Parent = egg

	-- placa grande do dono, em cima do arco da entrada
	local board = Block(model, "Sign", Vector3.new(GATE * 2 + 6, 3.6, 0.6), base * CFrame.new(0, 14.2, -e), Color3.fromRGB(255, 255, 255))
	S.Map.SurfaceText(board, "Ninho livre", Color3.fromRGB(90, 90, 100))

	-- área do ninho (encostar com fruta = alimentar)
	local feedZone = Block(model, "FeedZone", Vector3.new(14, 6, 14), nestCF * CFrame.new(0, 3, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false })

	local stumpModel, stumpBoard, upgradePrompt = buildTrainingStump(model, index, base)

	model.PrimaryPart = pad
	model.Parent = workspace:FindFirstChild("Plots")

	local plot = {
		index = index,
		model = model,
		egg = egg,
		billboard = bill,
		prompt = prompt,
		board = board,
		spawnCF = base * CFrame.new(0, 4, -12) * CFrame.Angles(0, math.rad(180), 0),
		owner = nil,
		stump = stumpModel,
		stumpBoard = stumpBoard,
	}
	trainingStumps[stumpModel] = plot

	upgradePrompt.Triggered:Connect(function(player)
		if plot.owner ~= player then
			S.Game.Notify(player, "Esse tronco de treino não é seu!", Color3.fromRGB(255, 90, 90))
			return
		end
		S.Game.RunAction(player, "UpgradeTraining")
	end)

	prompt.Triggered:Connect(function(player)
		if plot.owner ~= player then
			S.Game.Notify(player, "Esse ninho não é seu!", Color3.fromRGB(255, 90, 90))
			return
		end
		local data = S.Data.Get(player)
		if data and S.Game.Growth(data) >= S.Game.EggRequired(data) then
			S.Game.Hatch(player)
		else
			S.Game.Feed(player)
		end
	end)

	feedZone.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if player and plot.owner == player and S.Fruit.IsCarrying(player) then
			local now = os.clock()
			if lastTouchFeed[player] and now - lastTouchFeed[player] < 1.5 then
				return
			end
			lastTouchFeed[player] = now
			S.Game.Feed(player)
		end
	end)

	return plot
end

local function setBoardText(board, text, color)
	for _, gui in ipairs(board:GetChildren()) do
		if gui:IsA("SurfaceGui") then
			local label = gui:FindFirstChildOfClass("TextLabel")
			label.Text = text
			label.BackgroundColor3 = color
		end
	end
end

local function refreshStump(plot, data)
	if not plot.stumpBoard then
		return
	end
	if not plot.owner or not data then
		setBoardText(plot.stumpBoard, "🪓 Tronco de Treino", Color3.fromRGB(90, 90, 100))
		return
	end
	local gain = S.Game.TrainGain(data)
	local cost = S.Game.TrainNextCost(data)
	local text = ("🪓 Treino Nível %d\n+%s 💪 por golpe\n%s"):format(
		data.TrainLevel,
		Format.Short(gain),
		cost and ("Melhorar: $" .. Format.Short(cost)) or "NÍVEL MÁXIMO!"
	)
	setBoardText(plot.stumpBoard, text, Color3.fromRGB(60, 140, 230))
end

-- O modelo é um Tronco de Treino real? Devolve o plot dele.
function PlotService.StumpPlot(model)
	return trainingStumps[model]
end

local function setSignText(plot, text, color)
	for _, gui in ipairs(plot.board:GetChildren()) do
		if gui:IsA("SurfaceGui") then
			local label = gui:FindFirstChildOfClass("TextLabel")
			label.Text = text
			label.BackgroundColor3 = color
		end
	end
end

function PlotService.Get(player)
	return playerPlot[player]
end

function PlotService.Assign(player)
	if playerPlot[player] then
		return playerPlot[player]
	end
	for _, plot in ipairs(plots) do
		if not plot.owner then
			plot.owner = player
			playerPlot[player] = plot
			plot.stump:SetAttribute("Owner", player.UserId)
			setSignText(plot, "Ninho de\n" .. player.DisplayName, Color3.fromRGB(255, 170, 40))
			PlotService.Refresh(player)
			return plot
		end
	end
	return nil
end

function PlotService.Release(player)
	local plot = playerPlot[player]
	if not plot then
		return
	end
	playerPlot[player] = nil
	lastTouchFeed[player] = nil
	plot.owner = nil
	plot.stump:SetAttribute("Owner", nil)
	refreshStump(plot, nil)
	setSignText(plot, "Ninho livre", Color3.fromRGB(90, 90, 100))
	plot.billboard.Title.Text = "Ninho livre"
	plot.billboard.Title.TextColor3 = Color3.new(1, 1, 1)
	plot.billboard.Bar.Fill.Size = UDim2.fromScale(0, 1)
	plot.billboard.Bar.Text.Text = ""
	plot.prompt.ActionText = "Alimentar ovo"
	-- volta o ovo ao tamanho mínimo apoiado no ninho (senão fica flutuando)
	TweenService:Create(plot.egg, TweenInfo.new(0.2), {
		Size = EGG_MIN,
		CFrame = CFrame.new(plot.egg.Position.X, plot.egg:GetAttribute("BaseY") + EGG_MIN.Y / 2, plot.egg.Position.Z),
	}):Play()
	plot.egg.Color = Color3.fromRGB(245, 230, 200)
	plot.egg.Material = Enum.Material.SmoothPlastic
end

function PlotService.TeleportHome(player)
	local plot = playerPlot[player]
	local character = player.Character
	if plot and character and character.PrimaryPart then
		character:PivotTo(plot.spawnCF)
	end
end

function PlotService.Refresh(player)
	local plot = playerPlot[player]
	local data = S.Data.Get(player)
	if not plot or not data then
		return
	end
	local egg = Config.Eggs[data.Egg]
	local growth = S.Game.Growth(data)
	local required = egg.growth
	local ratio = math.clamp(growth / required, 0, 1)
	local ready = growth >= required

	plot.egg.Color = egg.color
	plot.egg.Material = egg.material
	local newSize = EGG_MIN:Lerp(EGG_MAX, ratio)
	TweenService:Create(plot.egg, TweenInfo.new(0.35, Enum.EasingStyle.Back), {
		Size = newSize,
		CFrame = CFrame.new(plot.egg.Position.X, plot.egg:GetAttribute("BaseY") + newSize.Y / 2, plot.egg.Position.Z),
	}):Play()

	plot.billboard.Title.Text = ready and ("✨ " .. egg.name .. " PRONTO! ✨") or egg.name
	plot.billboard.Title.TextColor3 = ready and Color3.fromRGB(255, 230, 80) or Color3.new(1, 1, 1)
	plot.billboard.Bar.Fill.Size = UDim2.fromScale(ratio, 1)
	plot.billboard.Bar.Fill.BackgroundColor3 = ready and Color3.fromRGB(90, 230, 90) or Color3.fromRGB(255, 200, 50)
	plot.billboard.Bar.Text.Text = ready and "Aperte para CHOCAR!" or (Format.Short(growth) .. " / " .. Format.Short(required))
	plot.prompt.ActionText = ready and "CHOCAR!" or "Alimentar ovo"
	plot.burst.Color = ColorSequence.new(egg.spots)
	refreshStump(plot, data)
end

function PlotService.PlayHatch(player)
	local plot = playerPlot[player]
	if not plot then
		return
	end
	local egg = plot.egg
	local base = egg.CFrame
	task.spawn(function()
		for i = 1, 8 do
			egg.CFrame = base * CFrame.Angles(0, 0, math.rad((i % 2 == 0 and 1 or -1) * 10))
			task.wait(0.06)
		end
		if playerPlot[player] ~= plot then
			return -- o jogador saiu durante a animação; Release já reposicionou o ovo
		end
		egg.CFrame = base
		egg.Burst:Emit(40)
		PlotService.Refresh(player)
	end)
end

function PlotService.Init(services)
	S = services
	local folder = workspace:FindFirstChild("Plots") or Instance.new("Folder")
	folder.Name = "Plots"
	folder.Parent = workspace
	for i, position in ipairs(Config.PlotPositions) do
		local plot = buildPlot(i, position)
		plot.burst = plot.egg.Burst
		table.insert(plots, plot)
	end
end

return PlotService
