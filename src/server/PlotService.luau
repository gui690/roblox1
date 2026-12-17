--!nocheck
-- Ninhos: cada jogador ganha um terreno cercado (grama, cerca de madeira com
-- trilhos verdes, caminhos de tijolo) com a chocadeira (piso de azulejos +
-- auréola amarela), o Tronco de Treino num círculo de terra e a Esteira.
--
-- Layout local de cada terreno (40x40, -Z local = entrada virada para a praça):
--   entrada (portão + arco com a placa do dono) em z = -19.5
--   caminho principal x -3..3 da entrada até a chocadeira
--   chocadeira centrada em (0, 5)            (piso 16x16)
--   Tronco de Treino em (12, -12)            (círculo de terra, placa atrás em (12, -5.6))
--   Esteira centrada em (-14, -8.5)           (cinta 6x1x14 ao longo de Z, painel em +Z)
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

-- posições locais (relativas ao CFrame base do terreno)
local STUMP_POS = Vector3.new(12, 0, -12)
local TREAD_POS = Vector3.new(-14, 0, -8.5)
local NEST_POS = Vector3.new(0, 0, 5)
local GROUND = 0.6 -- topo da grama do terreno
local GATE = 4.5 -- metade da largura do portão
local BELT_SPEED = 10 -- studs/s que a esteira empurra para trás
local BELT_SIZE = Vector3.new(6, 1, 14)
local STRIPE_PX = 20 -- pixels por stud da faixa da cinta
local STRIPE_PERIOD = 40 -- px entre uma listra e outra (2 studs)

-- Paleta
local GRASS = Color3.fromRGB(70, 225, 60)
local BRICK = Color3.fromRGB(205, 145, 100)
local STONE_TILE = Color3.fromRGB(220, 222, 228)
local POST = Color3.fromRGB(125, 80, 45)
local POST_DARK = Color3.fromRGB(95, 60, 34)
local RAIL = Color3.fromRGB(150, 235, 70)
local CURB = Color3.fromRGB(240, 242, 246)
local TILE_A = Color3.fromRGB(210, 215, 226)
local TILE_B = Color3.fromRGB(182, 188, 202)
local TILE_BORDER = Color3.fromRGB(70, 72, 84)
local HALO = Color3.fromRGB(255, 220, 60)
local DIRT = Color3.fromRGB(190, 128, 85)
local DIRT_DARK = Color3.fromRGB(150, 98, 62)
local METAL = Color3.fromRGB(62, 64, 72)
local RUBBER = Color3.fromRGB(34, 34, 40)
local ACCENT = Color3.fromRGB(255, 170, 40)
local WHITE = Color3.fromRGB(250, 250, 250)
local GREY_TEXT = Color3.fromRGB(90, 90, 100)

local SIGN_IDLE = Color3.fromRGB(90, 90, 100)
local SIGN_PROGRESS = Color3.fromRGB(45, 110, 205)
local SIGN_READY = Color3.fromRGB(50, 170, 70)
local SIGN_MAX = Color3.fromRGB(150, 90, 215)

local function deco(parent, name, size, cf, color, material, props)
	local p = S.Map.Block(parent, name, size, cf, color, material, props)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

-- piso (colide, mas não atrapalha os raycasts de clique)
local function floor(parent, name, size, cf, color, material, studs)
	local p = S.Map.Block(parent, name, size, cf, color, material or Enum.Material.Plastic, { CanQuery = false })
	if studs then
		p.TopSurface = Enum.SurfaceType.Studs
	end
	return p
end

-- placa com texto (RichText ligado; o texto vem só do jogo, nunca do jogador)
local function richBoard(board)
	for _, gui in ipairs(board:GetChildren()) do
		if gui:IsA("SurfaceGui") then
			local label = gui:FindFirstChildOfClass("TextLabel")
			if label then
				label.RichText = true
			end
		end
	end
end

----------------------------------------------------------------------
-- Tronco de Treino: toco voxel com alvo num círculo de terra + placa atrás.
----------------------------------------------------------------------
local function buildTrainingStump(model, index, base)
	local Block = S.Map.Block
	local BARK = Color3.fromRGB(125, 82, 46)
	local BARK_DARK = Color3.fromRGB(95, 60, 34)
	local RINGS = Color3.fromRGB(225, 185, 120)
	local RED = Color3.fromRGB(225, 45, 45)

	-- círculo de terra com borda mais escura e pedrinhas em volta
	local center = base * CFrame.new(STUMP_POS.X, GROUND, STUMP_POS.Z)
	local ROT = CFrame.Angles(0, 0, math.rad(90)) -- cilindro deitado (eixo X -> Y)
	floor(model, "TrainingDirtRim", Vector3.new(0.2, 14, 14), center * CFrame.new(0, 0.05, 0) * ROT, DIRT_DARK)
	floor(model, "TrainingDirt", Vector3.new(0.2, 12.6, 12.6), center * CFrame.new(0, 0.1, 0) * ROT, DIRT)
	for i = 0, 7 do
		local a = math.rad(i * 45 + 22.5)
		deco(model, "DirtStone", Vector3.new(1.2, 0.6, 1.2), center * CFrame.new(math.cos(a) * 7.2, 0.25, math.sin(a) * 7.2) * CFrame.Angles(0, a, 0), Color3.fromRGB(165, 165, 172), Enum.Material.Slate)
	end

	local stumpModel = Instance.new("Model")
	stumpModel.Name = "TrainingStump"
	stumpModel:SetAttribute("TrainingStump", true)
	stumpModel:SetAttribute("PlotIndex", index)

	-- o tronco (wobble) fica num sub-modelo; a placa não mexe
	local log = Instance.new("Model")
	log.Name = "Log"
	log.Parent = stumpModel

	local logCF = center -- base do toco, no chão do terreno
	local H = 4.4
	-- corpo: duas placas cruzadas (cantos chanfrados) = cilindro voxel
	local stump = Block(log, "Stump", Vector3.new(5.6, H, 4.2), logCF * CFrame.new(0, H / 2, 0), BARK, Enum.Material.Wood)
	Block(log, "StumpBody", Vector3.new(4.2, H, 5.6), logCF * CFrame.new(0, H / 2, 0), BARK, Enum.Material.Wood)
	-- cintas de ferro (como no tronco de treino da referência)
	for _, y in ipairs({ 1.1, 3.3 }) do
		Block(log, "Band", Vector3.new(5.8, 0.35, 4.4), logCF * CFrame.new(0, y, 0), METAL, Enum.Material.Metal, { CanCollide = false })
		Block(log, "Band", Vector3.new(4.4, 0.35, 5.8), logCF * CFrame.new(0, y, 0), METAL, Enum.Material.Metal, { CanCollide = false })
	end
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

	-- placa azul atrás do toco, virada para a entrada
	local signCF = base * CFrame.new(STUMP_POS.X, GROUND, STUMP_POS.Z + 6.4)
	for _, sx in ipairs({ -1, 1 }) do
		Block(stumpModel, "SignPost", Vector3.new(0.6, 7, 0.6), signCF * CFrame.new(sx * 3.1, 3.5, 0.1), POST_DARK, Enum.Material.WoodPlanks)
	end
	local board = Block(stumpModel, "SignBoard", Vector3.new(7.2, 3.8, 0.4), signCF * CFrame.new(0, 5, -0.2), SIGN_IDLE)
	S.Map.SurfaceText(board, "🪓 Treinamento", SIGN_IDLE)
	richBoard(board)
	Block(stumpModel, "SignRoof", Vector3.new(7.8, 0.5, 1), signCF * CFrame.new(0, 7.15, -0.1), RAIL, Enum.Material.SmoothPlastic)

	local upgrade = Instance.new("ProximityPrompt")
	upgrade.Name = "UpgradePrompt"
	upgrade.ActionText = "Melhorar treino"
	upgrade.ObjectText = "GRÁTIS"
	upgrade.KeyboardKeyCode = Enum.KeyCode.F
	upgrade.HoldDuration = 0.3
	upgrade.MaxActivationDistance = 12
	upgrade.RequiresLineOfSight = false
	upgrade.Parent = board

	stumpModel.PrimaryPart = stump
	stumpModel.Parent = model
	return stumpModel, board, upgrade
end

----------------------------------------------------------------------
-- Esteira: cinta de borracha com listras que andam, trilhos laterais,
-- roletes, painel com tela, barras de apoio e placa de melhoria.
-- A cinta empurra para o lado -Z local (fim de trás, perto da entrada):
-- quem para de correr escorrega para fora.
----------------------------------------------------------------------
local function buildTreadmill(model, index, base)
	local Block = S.Map.Block
	local tm = Instance.new("Model")
	tm.Name = "Treadmill"
	tm:SetAttribute("Treadmill", true)
	tm:SetAttribute("PlotIndex", index)

	local t = base * CFrame.new(TREAD_POS.X, GROUND, TREAD_POS.Z)
	local hx, hz = BELT_SIZE.X / 2, BELT_SIZE.Z / 2

	Block(tm, "Frame", Vector3.new(BELT_SIZE.X + 1.4, 0.5, BELT_SIZE.Z + 1.4), t * CFrame.new(0, 0.25, 0), METAL, Enum.Material.Metal)
	-- cinta (topo em +0.6 acima da grama)
	local belt = Block(tm, "Belt", BELT_SIZE, t * CFrame.new(0, 0.1, 0), RUBBER, Enum.Material.Rubber)
	belt.AssemblyLinearVelocity = t.LookVector * BELT_SPEED -- LookVector = -Z local = fim de trás
	-- trilhos laterais
	for _, sx in ipairs({ -1, 1 }) do
		Block(tm, "SideRail", Vector3.new(0.6, 0.6, BELT_SIZE.Z + 0.6), t * CFrame.new(sx * (hx + 0.3), 0.5, 0), ACCENT, Enum.Material.SmoothPlastic)
	end
	-- roletes nas pontas (cilindro: eixo X)
	for _, sz in ipairs({ -1, 1 }) do
		local roller = Block(tm, "Roller", Vector3.new(BELT_SIZE.X + 0.4, 1.2, 1.2), t * CFrame.new(0, 0, sz * (hz + 0.2)), METAL, Enum.Material.Metal)
		roller.Shape = Enum.PartType.Cylinder
	end
	-- degrau de subida no fim de trás
	floor(tm, "Step", Vector3.new(BELT_SIZE.X, 0.3, 1.6), t * CFrame.new(0, 0.15, -hz - 1.3), Color3.fromRGB(150, 152, 160), Enum.Material.DiamondPlate)

	-- painel na frente (+Z)
	for _, sx in ipairs({ -1, 1 }) do
		Block(tm, "Upright", Vector3.new(0.6, 4.4, 0.6), t * CFrame.new(sx * (hx + 0.3), 2.6, hz - 0.2), METAL, Enum.Material.Metal)
		-- barras de apoio (não colidem para não prender o jogador)
		deco(tm, "HandleBar", Vector3.new(0.35, 0.35, 4.4), t * CFrame.new(sx * (hx + 0.3), 3.6, hz - 2.4), Color3.fromRGB(200, 202, 210), Enum.Material.Metal)
		deco(tm, "Grip", Vector3.new(0.55, 0.55, 1.6), t * CFrame.new(sx * (hx + 0.3), 3.6, hz - 3.6), Color3.fromRGB(25, 25, 30), Enum.Material.Fabric)
	end
	deco(tm, "CrossBar", Vector3.new(BELT_SIZE.X + 0.6, 0.35, 0.35), t * CFrame.new(0, 3.6, hz - 0.6), Color3.fromRGB(200, 202, 210), Enum.Material.Metal)
	local consoleCF = t * CFrame.new(0, 4.9, hz - 0.1) * CFrame.Angles(math.rad(-30), 0, 0)
	Block(tm, "Console", Vector3.new(BELT_SIZE.X + 0.8, 1.6, 1.2), consoleCF, METAL, Enum.Material.SmoothPlastic)
	local screen = deco(tm, "Screen", Vector3.new(4.6, 1.1, 0.1), consoleCF * CFrame.new(0, 0, -0.62), Color3.fromRGB(20, 40, 90), Enum.Material.SmoothPlastic)
	S.Map.SurfaceText(screen, "⚡ CORRA! ⚡", Color3.fromRGB(20, 45, 110), Color3.fromRGB(120, 240, 255))
	for k = -1, 1 do
		deco(tm, "Light", Vector3.new(0.3, 0.3, 0.1), consoleCF * CFrame.new(2.75, 0.35 - (k + 1) * 0.35, -0.62), (k == 1) and Color3.fromRGB(255, 80, 80) or Color3.fromRGB(90, 255, 120), Enum.Material.Neon)
	end

	-- listras da cinta (SurfaceGui no topo; o loop em Init faz elas andarem)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "BeltStripes"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = STRIPE_PX
	gui.MaxDistance = 150
	gui.Parent = belt
	local clip = Instance.new("Frame")
	clip.Name = "Clip"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.Parent = gui
	local stripes = Instance.new("Frame")
	stripes.Name = "Stripes"
	stripes.Size = UDim2.new(1, 0, 1, STRIPE_PERIOD)
	stripes.BackgroundTransparency = 1
	stripes.Parent = clip
	local count = math.ceil(BELT_SIZE.Z * STRIPE_PX / STRIPE_PERIOD) + 1
	for k = 0, count do
		local s = Instance.new("Frame")
		s.Name = "Stripe"
		s.BorderSizePixel = 0
		s.BackgroundColor3 = Color3.fromRGB(70, 70, 80)
		s.Size = UDim2.new(1, 0, 0, 10)
		s.Position = UDim2.fromOffset(0, k * STRIPE_PERIOD)
		s.Parent = stripes
	end

	-- placa de melhoria atrás do painel
	local signCF = t * CFrame.new(0, 0, hz + 1.4)
	for _, sx in ipairs({ -1, 1 }) do
		Block(tm, "SignPost", Vector3.new(0.5, 9, 0.5), signCF * CFrame.new(sx * 3.2, 4.5, 0), POST_DARK, Enum.Material.WoodPlanks)
	end
	local board = Block(tm, "SignBoard", Vector3.new(7, 3.4, 0.4), signCF * CFrame.new(0, 7.4, -0.2), SIGN_IDLE)
	S.Map.SurfaceText(board, "⚡ Esteira", SIGN_IDLE)
	richBoard(board)
	Block(tm, "SignRoof", Vector3.new(7.6, 0.5, 1), signCF * CFrame.new(0, 9.35, -0.1), ACCENT, Enum.Material.SmoothPlastic)

	local upgrade = Instance.new("ProximityPrompt")
	upgrade.Name = "TreadUpgradePrompt"
	upgrade.ActionText = "Melhorar esteira"
	upgrade.ObjectText = "GRÁTIS"
	upgrade.KeyboardKeyCode = Enum.KeyCode.F
	upgrade.HoldDuration = 0.3
	upgrade.MaxActivationDistance = 13
	upgrade.RequiresLineOfSight = false
	upgrade.Parent = board

	tm.PrimaryPart = belt
	tm.Parent = model
	return tm, board, upgrade, stripes
end

----------------------------------------------------------------------
-- Decoração
----------------------------------------------------------------------
local function lampPost(model, cf)
	deco(model, "LampBase", Vector3.new(1.4, 0.8, 1.4), cf * CFrame.new(0, 0.4, 0), METAL, Enum.Material.Metal)
	S.Map.Block(model, "LampPole", Vector3.new(0.5, 7, 0.5), cf * CFrame.new(0, 3.9, 0), METAL, Enum.Material.Metal)
	local bulb = deco(model, "LampBulb", Vector3.new(1.4, 1.4, 1.4), cf * CFrame.new(0, 8, 0), Color3.fromRGB(255, 235, 170), Enum.Material.Neon)
	deco(model, "LampCap", Vector3.new(2, 0.4, 2), cf * CFrame.new(0, 8.9, 0), METAL, Enum.Material.Metal)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 220, 160)
	light.Range = 14
	light.Brightness = 0.7
	light.Parent = bulb
end

local function bush(model, cf, scale)
	local g1 = Color3.fromRGB(45, 165, 55)
	local g2 = Color3.fromRGB(80, 200, 70)
	S.Map.Block(model, "Bush", Vector3.new(3.2, 2.6, 3.2) * scale, cf * CFrame.new(0, 1.3 * scale, 0), g1, Enum.Material.Grass)
	deco(model, "Bush", Vector3.new(2.2, 1.6, 2.2) * scale, cf * CFrame.new(0.6 * scale, 2.8 * scale, -0.4 * scale), g2, Enum.Material.Grass)
end

local FLOWER_COLORS = { Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 220, 70), Color3.fromRGB(255, 255, 255), Color3.fromRGB(160, 110, 255), Color3.fromRGB(255, 140, 50) }

local function flowers(model, cf, n, spacing)
	for k = 1, n do
		local x = (k - (n + 1) / 2) * spacing
		deco(model, "Flower", Vector3.new(0.9, 0.9, 0.9), cf * CFrame.new(x, 0.9, (k % 2 == 0) and 0.5 or -0.5) * CFrame.Angles(0, math.rad(45), 0), FLOWER_COLORS[(k - 1) % #FLOWER_COLORS + 1], Enum.Material.SmoothPlastic)
		deco(model, "Stem", Vector3.new(0.2, 0.6, 0.2), cf * CFrame.new(x, 0.3, (k % 2 == 0) and 0.5 or -0.5), Color3.fromRGB(40, 150, 50), Enum.Material.SmoothPlastic)
	end
end

local function mailbox(model, cf)
	local m = Instance.new("Model")
	m.Name = "Mailbox"
	S.Map.Block(m, "Post", Vector3.new(0.5, 3.4, 0.5), cf * CFrame.new(0, 1.7, 0), POST, Enum.Material.WoodPlanks)
	S.Map.Block(m, "Box", Vector3.new(1.6, 1.4, 2.4), cf * CFrame.new(0, 4, 0), Color3.fromRGB(220, 60, 50), Enum.Material.SmoothPlastic)
	deco(m, "Lid", Vector3.new(1.7, 0.3, 2.5), cf * CFrame.new(0, 4.8, 0), Color3.fromRGB(190, 45, 40), Enum.Material.SmoothPlastic)
	deco(m, "Flag", Vector3.new(0.15, 1, 0.6), cf * CFrame.new(0.9, 4.6, 0.4), Color3.fromRGB(255, 210, 50), Enum.Material.SmoothPlastic)
	local plate = deco(m, "NamePlate", Vector3.new(3.2, 0.9, 0.15), cf * CFrame.new(0, 2.4, -0.35), WHITE, Enum.Material.SmoothPlastic)
	S.Map.SurfaceText(plate, "—", Color3.fromRGB(110, 75, 45))
	m.Parent = model
	return plate
end

----------------------------------------------------------------------
-- Terreno completo
----------------------------------------------------------------------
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
	local function L(x, y, z)
		return base * CFrame.new(x, y, z)
	end

	-- grama verde viva com studs clássicos
	local pad = Block(model, "Pad", Vector3.new(size, 0.6, size), L(0, 0.3, 0), GRASS, Enum.Material.Plastic)
	pad.TopSurface = Enum.SurfaceType.Studs

	-- meio-fio claro por baixo da cerca (com abertura no portão)
	local e = half - 0.5
	local function curb(x0, z0, x1, z1)
		local w, d = math.abs(x1 - x0) + 1.4, math.abs(z1 - z0) + 1.4
		floor(model, "Curb", Vector3.new(w, 0.3, d), L((x0 + x1) / 2, GROUND + 0.1, (z0 + z1) / 2), CURB, Enum.Material.SmoothPlastic)
	end
	curb(-e, e, e, e)
	curb(-e, -e, -e, e)
	curb(e, -e, e, e)
	curb(-e, -e, -GATE, -e)
	curb(GATE, -e, e, -e)

	-- cerca: postes de madeira + dois trilhos verde-claros
	local function fenceRun(fromX, fromZ, toX, toZ)
		local a = Vector3.new(fromX, 0, fromZ)
		local b = Vector3.new(toX, 0, toZ)
		local len = (b - a).Magnitude
		local mid = (a + b) / 2
		local along = CFrame.lookAt(mid, b)
		local rot = along - along.Position
		for _, h in ipairs({ 1.9, 3.3 }) do
			Block(model, "FenceRail", Vector3.new(0.35, 0.55, len), L(mid.X, GROUND + h, mid.Z) * rot, RAIL, Enum.Material.SmoothPlastic)
		end
		local posts = math.max(1, math.floor(len / 5))
		for k = 0, posts do
			local p = a:Lerp(b, k / posts)
			Block(model, "FencePost", Vector3.new(1, 4.4, 1), L(p.X, GROUND + 2.2, p.Z), POST, Enum.Material.WoodPlanks)
		end
	end
	fenceRun(-e, e, e, e) -- fundo
	fenceRun(-e, -e, -e, e) -- lados
	fenceRun(e, -e, e, e)
	fenceRun(-e, -e, -GATE, -e) -- frente (dois pedaços)
	fenceRun(GATE, -e, e, -e)

	-- arco de madeira no portão, com a placa do dono em cima
	for _, sx in ipairs({ -1, 1 }) do
		Block(model, "ArchPillar", Vector3.new(1.6, 11, 1.6), L(sx * GATE, GROUND + 5.5, -e), POST_DARK, Enum.Material.WoodPlanks)
		deco(model, "ArchCap", Vector3.new(2, 1, 2), L(sx * GATE, GROUND + 16.4, -e), HALO, Enum.Material.Neon)
	end
	Block(model, "ArchBeam", Vector3.new(GATE * 2 + 3, 1.2, 1.8), L(0, GROUND + 11.1, -e), POST, Enum.Material.WoodPlanks)
	local board = Block(model, "Sign", Vector3.new(GATE * 2 + 5, 3.6, 0.6), L(0, GROUND + 13.6, -e), WHITE)
	S.Map.SurfaceText(board, "Ninho livre", GREY_TEXT)
	deco(model, "SignTrim", Vector3.new(GATE * 2 + 5.8, 0.5, 1.1), L(0, GROUND + 15.6, -e), RAIL, Enum.Material.SmoothPlastic)

	-- caminhos de tijolo com pedras claras
	floor(model, "Path", Vector3.new(6, 0.2, half - 3), L(0, GROUND + 0.1, -(half + 3) / 2), BRICK, Enum.Material.Plastic, true)
	floor(model, "Path", Vector3.new(3, 0.2, 4), L(4.5, GROUND + 0.1, -12), BRICK, Enum.Material.Plastic, true) -- até o treino
	floor(model, "Path", Vector3.new(8, 0.2, 3.6), L(-7, GROUND + 0.1, -16.6), BRICK, Enum.Material.Plastic, true) -- até a esteira
	local row = 0
	for z = -18.5, -5, 3 do
		row += 1
		local shift = (row % 2 == 0) and 0.4 or -0.4
		for _, x in ipairs({ -1.4, 1.4 }) do
			deco(model, "PathStone", Vector3.new(1.9, 0.12, 1.9), L(x + shift, GROUND + 0.25, z), STONE_TILE, Enum.Material.SmoothPlastic)
		end
	end

	-- chocadeira: base de tijolo, borda escura e azulejos cinza
	local nestCF = L(NEST_POS.X, GROUND, NEST_POS.Z)
	floor(model, "NestApron", Vector3.new(20, 0.2, 20), nestCF * CFrame.new(0, 0.1, 0), BRICK, Enum.Material.Plastic, true)
	floor(model, "TileBorder", Vector3.new(18, 0.2, 18), nestCF * CFrame.new(0, 0.25, 0), TILE_BORDER, Enum.Material.SmoothPlastic)
	local T = 4
	for ix = -2, 1 do
		for iz = -2, 1 do
			local color = ((ix + iz) % 2 == 0) and TILE_A or TILE_B
			floor(model, "Floor", Vector3.new(T - 0.3, 0.2, T - 0.3), nestCF * CFrame.new((ix + 0.5) * T, 0.35, (iz + 0.5) * T), color, Enum.Material.SmoothPlastic)
		end
	end

	-- auréola amarela brilhante em volta do ovo
	local HALO_R = 6.2
	local SEG = 24
	for i = 0, SEG - 1 do
		local a = (i / SEG) * math.pi * 2
		local seg = deco(model, "Halo", Vector3.new(2 * math.pi * HALO_R / SEG + 0.1, 0.35, 0.5), nestCF * CFrame.new(math.cos(a) * HALO_R, 2.4, math.sin(a) * HALO_R) * CFrame.Angles(0, -a + math.pi / 2, 0), HALO, Enum.Material.Neon)
		seg.Transparency = 0.1
		if i == 0 then
			local light = Instance.new("PointLight")
			light.Color = HALO
			light.Range = 14
			light.Brightness = 1
			light.Parent = seg
		end
	end
	local glow = deco(model, "HaloGlow", Vector3.new(0.1, HALO_R * 2, HALO_R * 2), nestCF * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), HALO, Enum.Material.Neon)
	glow.Shape = Enum.PartType.Cylinder
	glow.Transparency = 0.8

	-- pedestal + almofada de palha + galhos
	local pedestal = Block(model, "Pedestal", Vector3.new(0.6, 9, 9), nestCF * CFrame.new(0, 0.65, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(120, 124, 138), Enum.Material.Slate)
	pedestal.Shape = Enum.PartType.Cylinder
	local straw = Block(model, "Straw", Vector3.new(1.2, 7, 7), nestCF * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(235, 200, 110), Enum.Material.Fabric)
	straw.Shape = Enum.PartType.Cylinder
	for i = 0, 7 do
		local a = math.rad(i * 45)
		deco(model, "Twig", Vector3.new(2.6, 1, 0.9), nestCF * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.4, -3.5) * CFrame.Angles(0, 0, math.rad((i % 2 == 0) and 12 or -12)), Color3.fromRGB(140, 95, 55), Enum.Material.Wood)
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

	-- área do ninho (encostar com fruta = alimentar)
	local feedZone = Block(model, "FeedZone", Vector3.new(14, 6, 14), nestCF * CFrame.new(0, 3, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false })

	-- treino + esteira
	local stumpModel, stumpBoard, upgradePrompt = buildTrainingStump(model, index, base)
	local treadmill, treadBoard, treadPrompt, stripes = buildTreadmill(model, index, base)

	-- decoração: postes de luz, arbustos, flores e caixa de correio
	lampPost(model, L(-e + 1.6, GROUND, e - 1.6))
	lampPost(model, L(e - 1.6, GROUND, e - 1.6))
	-- do lado de fora do portão (no caminho da praça): poste + caixa de correio
	lampPost(model, L(GATE + 2.4, 0.15, -half - 1.8))
	bush(model, L(-12, GROUND, 16.5), 1)
	bush(model, L(12, GROUND, 16.5), 1)
	bush(model, L(-16.5, GROUND, 8), 0.9)
	bush(model, L(16.5, GROUND, 8), 0.9)
	local bedCF = L(0, GROUND, 17.2)
	Block(model, "Planter", Vector3.new(11, 0.8, 2.6), bedCF * CFrame.new(0, 0.4, 0), POST, Enum.Material.WoodPlanks)
	floor(model, "PlanterSoil", Vector3.new(10.4, 0.2, 2), bedCF * CFrame.new(0, 0.85, 0), Color3.fromRGB(110, 75, 45), Enum.Material.Ground)
	flowers(model, bedCF * CFrame.new(0, 0.9, 0), 5, 2)
	flowers(model, L(16.5, GROUND, 0), 3, 1.2)
	flowers(model, L(-16.5, GROUND, 3), 3, 1.2)
	local mailPlate = mailbox(model, L(-GATE - 2.4, 0.15, -half - 1.8))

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
		stumpPrompt = upgradePrompt,
		treadmill = treadmill,
		treadBoard = treadBoard,
		treadPrompt = treadPrompt,
		stripes = stripes,
		mailPlate = mailPlate,
	}
	trainingStumps[stumpModel] = plot

	upgradePrompt.Triggered:Connect(function(player)
		if plot.owner ~= player then
			S.Game.Notify(player, "Esse tronco de treino não é seu!", Color3.fromRGB(255, 90, 90))
			return
		end
		S.Game.RunAction(player, "UpgradeTraining")
	end)

	treadPrompt.Triggered:Connect(function(player)
		if plot.owner ~= player then
			S.Game.Notify(player, "Essa esteira não é sua!", Color3.fromRGB(255, 90, 90))
			return
		end
		S.Game.RunAction(player, "UpgradeTreadmill")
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
	if not board then
		return
	end
	for _, gui in ipairs(board:GetChildren()) do
		if gui:IsA("SurfaceGui") then
			local label = gui:FindFirstChildOfClass("TextLabel")
			if label then
				label.Text = text
				label.BackgroundColor3 = color
			end
		end
	end
end

-- Texto de uma placa de melhoria grátis (treino ou esteira).
-- need == nil -> nível máximo; progress >= need -> GRÁTIS; senão barra "X / Y".
local function upgradeSign(board, promptObj, header, level, maxLevel, progress, need)
	level = level or 1
	progress = progress or 0
	if not need or (maxLevel and level >= maxLevel) then
		setBoardText(board, ('%s\nNível %d\n<font color="#FFE14A">NÍVEL MÁXIMO</font>'):format(header, level), SIGN_MAX)
		if promptObj then
			promptObj.ObjectText = "Nível máximo"
		end
	elseif progress >= need then
		setBoardText(board, ('%s\nNível %d > %d\n<font color="#B6FF7A">GRÁTIS</font>'):format(header, level, level + 1), SIGN_READY)
		if promptObj then
			promptObj.ObjectText = "GRÁTIS"
		end
	else
		local bar = ("%s / %s"):format(Format.Short(math.floor(progress)), Format.Short(need))
		setBoardText(board, ("%s\nNível %d > %d\n%s"):format(header, level, level + 1, bar), SIGN_PROGRESS)
		if promptObj then
			promptObj.ObjectText = bar
		end
	end
end

local function need(fnName, cfg, levelField, data)
	if S.Game[fnName] then
		local ok, value = pcall(S.Game[fnName], data)
		if ok then
			return value
		end
	end
	local levels = cfg and cfg.levels
	local level = data[levelField] or 1
	if not levels or not levels[level] or not levels[level + 1] then
		return nil
	end
	return levels[level].need
end

local function refreshStump(plot, data)
	if not plot.stumpBoard then
		return
	end
	if not plot.owner or not data then
		setBoardText(plot.stumpBoard, "🪓 Treinamento", SIGN_IDLE)
		plot.stumpPrompt.ObjectText = "GRÁTIS"
		return
	end
	local cfg = Config.Training
	upgradeSign(plot.stumpBoard, plot.stumpPrompt, "🪓 Treinamento", data.TrainLevel, cfg and cfg.levels and #cfg.levels, data.TrainProgress, need("TrainNeed", cfg, "TrainLevel", data))
end

local function refreshTreadmill(plot, data)
	if not plot.treadBoard then
		return
	end
	if not plot.owner or not data then
		setBoardText(plot.treadBoard, "⚡ Esteira", SIGN_IDLE)
		plot.treadPrompt.ObjectText = "GRÁTIS"
		return
	end
	local cfg = Config.Treadmill
	upgradeSign(plot.treadBoard, plot.treadPrompt, "⚡ Esteira", data.TreadLevel, cfg and cfg.levels and #cfg.levels, data.TreadProgress, need("TreadNeed", cfg, "TreadLevel", data))
end

-- O modelo é um Tronco de Treino real? Devolve o plot dele.
function PlotService.StumpPlot(model)
	return trainingStumps[model]
end

local function setSignText(plot, text, color)
	setBoardText(plot.board, text, color)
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
			plot.treadmill:SetAttribute("Owner", player.UserId)
			setSignText(plot, "Ninho de\n" .. player.DisplayName, Color3.fromRGB(255, 170, 40))
			setBoardText(plot.mailPlate, player.DisplayName, Color3.fromRGB(110, 75, 45))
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
	plot.treadmill:SetAttribute("Owner", nil)
	refreshStump(plot, nil)
	refreshTreadmill(plot, nil)
	setSignText(plot, "Ninho livre", GREY_TEXT)
	setBoardText(plot.mailPlate, "—", Color3.fromRGB(110, 75, 45))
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
	refreshTreadmill(plot, data)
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

	-- listras das esteiras andando (topo da face Top = lado -Z local da cinta,
	-- então a fase diminuindo faz as listras irem para o fim de trás)
	task.spawn(function()
		local phase = 0
		while true do
			local dt = task.wait(0.05)
			phase = (phase + dt * BELT_SPEED * STRIPE_PX) % STRIPE_PERIOD
			for _, plot in ipairs(plots) do
				if plot.stripes then
					plot.stripes.Position = UDim2.fromOffset(0, -math.floor(phase))
				end
			end
		end
	end)
end

return PlotService
