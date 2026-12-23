--!nocheck
-- Ninhos: cada jogador ganha um terreno grande cercado. Layout (como a referência):
--   FRENTE: arco de pedra com a placa do dono (portão) virado para a praça
--   MEIO:   Esteira (esquerda) | pedestal com o ovo do ninho + placa "Melhorar" | Tronco de Treino (direita)
--   FUNDO:  cercado grande dos pets (gramado onde eles passeiam) com as chocadeiras na frente dele;
--           placa do cercado com prompt para expandir (moedas).
--
-- Layout local (Config.PlotSize de largura x Config.PlotDepth de fundo; frente fixa em z = -46; o cercado cresce para trás; -Z local = entrada virada para a praça):
--   entrada em z = -45.5; caminho principal x -3.5..3.5
--   ninho do ovo em (0, -27)  (pedestal; placa Melhorar em (14, -27); botão Recolher em (-14, -27))
--   Esteira em (-31, -30), Tronco de Treino em (31, -30)
--   4 ninhos em grade 2x2 (x ±16, z -17 e 9); Esteira (-46,-20), Treino (46,-20)
--   Cercado x -62..62, z 28..80 (portão no meio da frente)
--     chocadeiras em z = -6 (x = ±9, ±17.5, ±26, ±34.5; corredor livre no meio)
--     PenFloor (onde os pets passeiam) de z ≈ 0.5 até 43
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local PetModels = require(Shared.PetModels)

local PlotService = {}
local S

local plots = {} -- array de { model, owner, egg, ... }
local refreshGroundEggs -- (definida mais abaixo)
local playerPlot = {} -- [Player] = plot

local EGG_MIN = Vector3.new(4, 5, 4)
local EGG_MAX = Vector3.new(8, 10, 8)
local lastTouchFeed = {} -- [Player] = os.clock() (Touched dispara várias vezes por segundo)

local trainingStumps = {} -- [Model] = plot

-- posições locais (relativas ao CFrame base do terreno)
local STUMP_POS = Vector3.new(22, 0, -30)
local TREAD_POS = Vector3.new(-22, 0, -30)
local NEST_POS = Vector3.new(0, 0, -17) -- centro da grade 2x2 de ninhos (frente)
-- 4 ninhos em grade 2x2 (1 e 2 na frente, 3 e 4 atrás); só o 1º começa liberado
local NEST_CENTERS = { Vector3.new(-20, 0, 0), Vector3.new(20, 0, 0), Vector3.new(-20, 0, 30), Vector3.new(20, 0, 30) }
local ROAD = 7 -- meia-largura da estrada principal (entrada -> cercado); tudo fica dos dois lados dela
local NEST_SQUARE = 22
local PEN_MIN_X, PEN_MAX_X = -38, 38
local PEN_MIN_Z = 48 -- frente do cercado (o fundo cresce com o nível: Config.PenLength)
local PEN_MAX_Z = PEN_MIN_Z + (Config.PenLength and Config.PenLength(1) or 52)
local PEN_GATE = 6 -- metade da largura do portão do cercado
local INC_ROW_Z = PEN_MIN_Z + 6 -- primeira fileira de chocadeiras
local INC_ROW_STEP = 9
local INC_X = { -9, 9, -17.5, 17.5, -26, 26, -34.5, 34.5 } -- ordem dos slots (do meio para as pontas)
local INC_PAD = 7
local GROUND = 0.6 -- topo da grama do terreno
local GATE = 9 -- metade da largura do portão (entrada larga com arco)
local BELT_SPEED = 10 -- studs/s que a esteira empurra para trás
local BELT_SIZE = Vector3.new(6, 1, 14)
local STRIPE_PX = 20 -- pixels por stud da faixa da cinta
local STRIPE_PERIOD = 40 -- px entre uma listra e outra (2 studs)
local MAX_PEN_MODELS = 12 -- no máximo esse tanto de pets visíveis por cercado
local PET_WALK = 4 -- studs/s dos pets passeando no cercado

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
local PEN_GRASS = Color3.fromRGB(120, 200, 70)
local PEN_RAIL = Color3.fromRGB(255, 255, 255)
local LOCK_BLUE = Color3.fromRGB(40, 70, 170)
local DIM = Color3.fromRGB(120, 124, 135)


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

local function newPrompt(parent, name, action, object, key, distance)
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object or ""
	p.KeyboardKeyCode = key or Enum.KeyCode.E
	p.HoldDuration = 0.2
	p.MaxActivationDistance = distance or 12
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function label(parent, name, size, position, color, stroke)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Size = size
	l.Position = position
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Text = ""
	l.Parent = parent
	local s = Instance.new("UIStroke")
	s.Thickness = stroke or 2.5
	s.Parent = l
	return l
end

-- placas do terreno: só aparecem de perto e com letra menor (menos poluição visual)
local function compactBoard(board, distance, maxText)
	for _, gui in ipairs(board:GetChildren()) do
		if gui:IsA("SurfaceGui") then
			gui.MaxDistance = distance or 40
			local lbl = gui:FindFirstChildOfClass("TextLabel")
			if lbl and not lbl:FindFirstChildOfClass("UITextSizeConstraint") then
				local c = Instance.new("UITextSizeConstraint")
				c.MaxTextSize = maxText or 30
				c.Parent = lbl
			end
		end
	end
end

-- EggModels (outro módulo): carregado sob demanda e protegido por pcall
local eggModelsMod
local function eggModels()
	if eggModelsMod == nil then
		eggModelsMod = false
		local m = Shared:FindFirstChild("EggModels")
		if m then
			local ok, mod = pcall(require, m)
			if ok and type(mod) == "table" and type(mod.Build) == "function" then
				eggModelsMod = mod
			end
		end
	end
	return eggModelsMod or nil
end

----------------------------------------------------------------------
-- Funções auxiliares de dados (tudo com proteção contra campos que faltam)
----------------------------------------------------------------------
-- chama S.Game[name](...) se existir, sem deixar um erro derrubar o refresh
local function gameCall(name, ...)
	local fn = S and S.Game and S.Game[name]
	if type(fn) ~= "function" then
		return false, nil
	end
	local result = table.pack(pcall(fn, ...))
	if not result[1] then
		return false, nil
	end
	return true, table.unpack(result, 2, result.n)
end

local function eggDef(key)
	local eggs = Config.Eggs or {}
	return eggs[key] or eggs[tonumber(key) or 0] or eggs[1]
end

local function penLevels()
	local pen = Config.Pen
	if type(pen) == "table" and type(pen.levels) == "table" and #pen.levels > 0 then
		return pen.levels
	end
	return nil
end

-- número de chocadeiras construídas (o máximo do último nível)
local function maxSlots()
	local levels = penLevels()
	if levels then
		local n = 0
		for _, l in ipairs(levels) do
			n = math.max(n, l.slots or 0)
		end
		return math.max(1, n)
	end
	return 6
end

local function penLevel(data)
	return (data and tonumber(data.PenLevel)) or 1
end

local function unlockedSlots(data)
	local levels = penLevels()
	local level = penLevel(data)
	if levels then
		local l = levels[math.clamp(level, 1, #levels)]
		return (l and l.slots) or 1
	end
	return 1
end

local function penPetCap(data)
	local levels = penLevels()
	if levels then
		local l = levels[math.clamp(penLevel(data), 1, #levels)]
		return (l and l.pets) or 4
	end
	return 4
end

-- custo do próximo nível do cercado (nil = máximo)
local function penNextCost(data)
	local levels = penLevels()
	if not levels then
		return nil
	end
	local nxt = levels[penLevel(data) + 1]
	return nxt and (nxt.cost or 0) or nil
end

-- nível do cercado que libera o slot
local function levelForSlot(slot)
	local levels = penLevels()
	if not levels then
		return nil
	end
	for i, l in ipairs(levels) do
		if (l.slots or 0) >= slot then
			return i
		end
	end
	return nil
end

local function incubatorEntry(data, slot)
	local incs = data and data.Incubators
	if type(incs) ~= "table" then
		return nil
	end
	return incs[slot] or incs[tostring(slot)]
end

local function remainingOf(entry)
	if type(entry) ~= "table" then
		return 0
	end
	local started = tonumber(entry.startedAt) or 0
	local duration = tonumber(entry.duration) or 0
	return math.max(0, started + duration - os.time())
end

local function eggInvCount(data)
	local inv = data and data.EggInv
	if type(inv) ~= "table" then
		return 0
	end
	local n = 0
	for _ in pairs(inv) do
		n += 1
	end
	return n
end

local function coinMult(data)
	local ok, mult = gameCall("Mult", data)
	return (ok and tonumber(mult)) or 1
end

local function petUid(entry)
	if type(entry) == "table" then
		return entry.u
	end
	return entry
end

-- lista de { uid, key } dos pets farmando no cercado (melhores primeiro, sem o seguidor)
local function penPetList(data)
	local pets = (data and type(data.Pets) == "table") and data.Pets or {}
	local byUid = {}
	for _, pet in ipairs(pets) do
		if pet.u ~= nil then
			byUid[tostring(pet.u)] = pet
		end
	end
	local result = {}
	local ok, list = gameCall("PetsInPen", data)
	if ok and type(list) == "table" then
		for _, entry in ipairs(list) do
			local pet = byUid[tostring(petUid(entry))]
			if pet then
				table.insert(result, pet)
			end
		end
		return result
	end
	local following = data and data.Following
	for _, pet in ipairs(pets) do
		if following == nil or following == "" or tostring(pet.u) ~= tostring(following) then
			table.insert(result, pet)
		end
	end
	table.sort(result, function(a, b)
		local da, db = Config.Pets[a.k], Config.Pets[b.k]
		return ((da and da.cps) or 0) > ((db and db.cps) or 0)
	end)
	local cap = penPetCap(data)
	while #result > cap do
		table.remove(result)
	end
	return result
end

-- placa com texto (RichText ligado; o texto vem só do jogo, nunca do jogador)
local function richBoard(board)
	compactBoard(board, 40, 30)
	for _, gui in ipairs(board:GetChildren()) do
		if gui:IsA("SurfaceGui") then
			local lbl = gui:FindFirstChildOfClass("TextLabel")
			if lbl then
				lbl.RichText = true
			end
		end
	end
end

local function setBoardText(board, text, color)
	if not board then
		return
	end
	for _, gui in ipairs(board:GetChildren()) do
		if gui:IsA("SurfaceGui") then
			local lbl = gui:FindFirstChildOfClass("TextLabel")
			if lbl then
				lbl.Text = text
				lbl.BackgroundColor3 = color
			end
		end
	end
end

-- placa azul-marinho de melhoria num poste (frente virada para -Z local de cf)
local SIGN_NAVY = Color3.fromRGB(28, 40, 92)
local function navySign(parent, name, cf, w, h, postH)
	local Block = S.Map.Block
	Block(parent, name .. "Post", Vector3.new(0.7, postH + h / 2, 0.7), cf * CFrame.new(0, (postH + h / 2) / 2, 0.45), POST_DARK, Enum.Material.WoodPlanks)
	deco(parent, name .. "Frame", Vector3.new(w + 0.5, h + 0.5, 0.3), cf * CFrame.new(0, postH + h / 2, 0.2), Color3.fromRGB(14, 20, 52), Enum.Material.SmoothPlastic)
	local board = Block(parent, name, Vector3.new(w, h, 0.4), cf * CFrame.new(0, postH + h / 2, 0), SIGN_NAVY, Enum.Material.SmoothPlastic)
	S.Map.SurfaceText(board, name, SIGN_NAVY)
	richBoard(board)
	return board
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

	-- placa azul-marinho ao lado do toco, virada para a entrada
	local board = navySign(stumpModel, "SignBoard", base * CFrame.new(STUMP_POS.X - 10.5, GROUND, STUMP_POS.Z) * CFrame.Angles(0, math.rad(90), 0), 7.5, 4.6, 2.6)
	setBoardText(board, "<b>Treinamento</b>", SIGN_NAVY)

	local upgrade = Instance.new("ProximityPrompt")
	upgrade.Name = "UpgradePrompt"
	upgrade.ActionText = "Melhorar treino"
	upgrade.ObjectText = ""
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
	compactBoard(screen, 30)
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

	-- placa azul-marinho ao lado da esteira, virada para a entrada
	local board = navySign(tm, "SignBoard", base * CFrame.new(TREAD_POS.X + 10.5, GROUND, TREAD_POS.Z) * CFrame.Angles(0, math.rad(-90), 0), 7.5, 4.6, 2.6)
	setBoardText(board, "<b>Velocidade</b>", SIGN_NAVY)

	local upgrade = Instance.new("ProximityPrompt")
	upgrade.Name = "TreadUpgradePrompt"
	upgrade.ActionText = "Melhorar esteira"
	upgrade.ObjectText = ""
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
	compactBoard(plate, 30)
	m.Parent = model
	return plate
end

----------------------------------------------------------------------
-- Chocadeira: piso de azulejos com auréola amarela, palha e o ovo.
-- Trancada: tudo apagado + placa azul "🔒 Desbloquear $X".
----------------------------------------------------------------------
local INC_HALO = 6

local function buildIncubator(parent, index, slot, cf)
	local Block = S.Map.Block
	local m = Instance.new("Model")
	m.Name = "Incubator"
	m:SetAttribute("Incubator", true)
	m:SetAttribute("Slot", slot)
	m:SetAttribute("PlotIndex", index)
	m:SetAttribute("Locked", true)

	floor(m, "PadBorder", Vector3.new(INC_PAD + 0.8, 0.2, INC_PAD + 0.8), cf * CFrame.new(0, 0.1, 0), TILE_BORDER, Enum.Material.SmoothPlastic)
	local pad = floor(m, "Pad", Vector3.new(INC_PAD, 0.3, INC_PAD), cf * CFrame.new(0, 0.2, 0), TILE_A, Enum.Material.SmoothPlastic)

	-- auréola (segmentos neon em volta do ovo)
	local halo = {}
	local R = 2.6
	for i = 0, INC_HALO - 1 do
		local a = (i / INC_HALO) * math.pi * 2
		local seg = deco(m, "Halo", Vector3.new(2 * math.pi * R / INC_HALO + 0.15, 0.3, 0.4), cf * CFrame.new(math.cos(a) * R, 1.8, math.sin(a) * R) * CFrame.Angles(0, -a + math.pi / 2, 0), HALO, Enum.Material.Neon)
		table.insert(halo, seg)
	end
	local straw = Block(m, "Straw", Vector3.new(0.8, 4.4, 4.4), cf * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(235, 200, 110), Enum.Material.Fabric)
	straw.Shape = Enum.PartType.Cylinder

	local egg = deco(m, "IncEgg", Vector3.new(2.2, 2.8, 2.2), cf * CFrame.new(0, 1 + 1.4, 0), Color3.fromRGB(245, 230, 200), Enum.Material.SmoothPlastic)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = egg
	egg.Transparency = 1
	egg:SetAttribute("BaseY", cf.Position.Y + 1)
	local burst = Instance.new("ParticleEmitter")
	burst.Name = "Burst"
	burst.Rate = 0
	burst.LightEmission = 1
	burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
	burst.Lifetime = NumberRange.new(0.5, 1)
	burst.Speed = NumberRange.new(12, 20)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Parent = egg

	-- placa azul de "Desbloquear" (só aparece trancada)
	local lockPost = deco(m, "LockPost", Vector3.new(0.4, 2.2, 0.4), cf * CFrame.new(0, 1.1, -2.6), POST_DARK, Enum.Material.WoodPlanks)
	local lockBoard = deco(m, "LockBoard", Vector3.new(5, 2, 0.3), cf * CFrame.new(0, 2.5, -2.6) * CFrame.Angles(math.rad(-15), 0, 0), LOCK_BLUE, Enum.Material.SmoothPlastic)
	S.Map.SurfaceText(lockBoard, "🔒", LOCK_BLUE)
	richBoard(lockBoard)
	compactBoard(lockBoard, 25)

	local gui = Instance.new("BillboardGui")
	gui.Name = "IncGui"
	gui.Size = UDim2.fromOffset(110, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 5.4, 0)
	gui.MaxDistance = 25
	gui.LightInfluence = 0
	gui.Parent = pad
	label(gui, "Title", UDim2.fromScale(1, 0.45), UDim2.fromScale(0, 0), Color3.new(1, 1, 1), 2)
	label(gui, "Status", UDim2.fromScale(1, 0.55), UDim2.fromScale(0, 0.45), Color3.fromRGB(255, 230, 90), 2.5)

	local prompt = newPrompt(pad, "IncPrompt", "Desbloquear", "Chocadeira " .. slot, Enum.KeyCode.E, 10)

	m.PrimaryPart = pad
	m.Parent = parent
	return {
		slot = slot,
		model = m,
		pad = pad,
		halo = halo,
		straw = straw,
		egg = egg,
		burst = burst,
		lockPost = lockPost,
		lockBoard = lockBoard,
		gui = gui,
		prompt = prompt,
	}
end

local function setLockVisible(inc, visible)
	inc.lockPost.Transparency = visible and 0 or 1
	inc.lockBoard.Transparency = visible and 0 or 1
	for _, g in ipairs(inc.lockBoard:GetChildren()) do
		if g:IsA("SurfaceGui") then
			g.Enabled = visible
		end
	end
end

----------------------------------------------------------------------
-- Cercado dos pets: cerca branca, fileira(s) de chocadeiras na frente,
-- gramado (PenFloor) no fundo onde os pets passeiam.
----------------------------------------------------------------------
local function buildPen(model, index, L, fenceRun)
	local Block = S.Map.Block
	local pen = Instance.new("Model")
	pen.Name = "Pen"
	pen:SetAttribute("Pen", true)
	pen:SetAttribute("PlotIndex", index)

	-- sem chocadeiras: os ovos são colocados direto no chão do cercado
	local floorMinZ = PEN_MIN_Z + 1

	-- gramado dos pets (os ovos chocam aqui também); fundo, laterais, casinha e
	-- bebedouro ficam em "PenBack" e são refeitos quando o cercado cresce
	local penFloor = floor(pen, "PenFloor", Vector3.new(PEN_MAX_X - PEN_MIN_X - 2, 0.2, 10), L(0, GROUND + 0.1, floorMinZ + 5), PEN_GRASS, Enum.Material.Grass)
	fenceRun(pen, PEN_MIN_X, PEN_MIN_Z, -PEN_GATE, PEN_MIN_Z, PEN_RAIL, 9, 0.8) -- frente (portão no meio)
	fenceRun(pen, PEN_GATE, PEN_MIN_Z, PEN_MAX_X, PEN_MIN_Z, PEN_RAIL, 9, 0.8)
	local back
	local function resize(length)
		local maxZ = PEN_MIN_Z + length
		if back then
			back:Destroy()
		end
		back = Instance.new("Model")
		back.Name = "PenBack"
		local depth = maxZ - 1 - floorMinZ
		penFloor.Size = Vector3.new(PEN_MAX_X - PEN_MIN_X - 2, 0.2, depth)
		penFloor.CFrame = L(0, GROUND + 0.1, floorMinZ + depth / 2)
		fenceRun(back, PEN_MIN_X, maxZ, PEN_MAX_X, maxZ, PEN_RAIL, 9, 0.8) -- fundo
		fenceRun(back, PEN_MIN_X, PEN_MIN_Z, PEN_MIN_X, maxZ, PEN_RAIL, 9, 0.8)
		fenceRun(back, PEN_MAX_X, PEN_MIN_Z, PEN_MAX_X, maxZ, PEN_RAIL, 9, 0.8)
		local houseCF = L(PEN_MIN_X + 5, GROUND, maxZ - 4.5)
		Block(back, "PetHouse", Vector3.new(6, 4, 5), houseCF * CFrame.new(0, 2, 0), Color3.fromRGB(230, 90, 70), Enum.Material.WoodPlanks)
		deco(back, "PetHouseRoof", Vector3.new(7, 1, 6), houseCF * CFrame.new(0, 4.5, 0), Color3.fromRGB(120, 70, 45), Enum.Material.WoodPlanks)
		deco(back, "PetHouseDoor", Vector3.new(2.4, 2.6, 0.2), houseCF * CFrame.new(0, 1.3, -2.55), Color3.fromRGB(40, 30, 30), Enum.Material.SmoothPlastic)
		local troughCF = L(PEN_MAX_X - 5, GROUND, maxZ - 3)
		Block(back, "Trough", Vector3.new(6, 1.2, 2.2), troughCF * CFrame.new(0, 0.6, 0), POST, Enum.Material.WoodPlanks)
		deco(back, "Water", Vector3.new(5.4, 0.2, 1.6), troughCF * CFrame.new(0, 1.15, 0), Color3.fromRGB(80, 170, 255), Enum.Material.Glass)
		back.Parent = pen
	end
	resize(PEN_MAX_Z - PEN_MIN_Z)

	-- área reservada para o cercado crescer: placa no fundo do terreno
	local maxLen = Config.PenLength and Config.PenLength(Config.Pen and #Config.Pen.levels or 10) or 120
	local zoneSign = Block(pen, "ExpansionSign", Vector3.new(16, 3, 0.4), L(0, GROUND + 3.4, PEN_MIN_Z + maxLen + 2), Color3.fromRGB(250, 245, 230), Enum.Material.SmoothPlastic, { CanCollide = false })
	for _, sx in ipairs({ -1, 1 }) do
		Block(pen, "ExpansionPost", Vector3.new(0.5, 3.6, 0.5), L(sx * 7, GROUND + 1.8, PEN_MIN_Z + maxLen + 2.3), POST_DARK, Enum.Material.WoodPlanks)
	end
	S.Map.SurfaceText(zoneSign, "🚧 Área de expansão do cercado", Color3.fromRGB(110, 75, 45))
	compactBoard(zoneSign, 60, 30)

	-- arco do portão com a placa do cercado
	for _, sx in ipairs({ -1, 1 }) do
		Block(pen, "PenGatePost", Vector3.new(1.2, 8, 1.2), L(sx * PEN_GATE, GROUND + 4, PEN_MIN_Z), POST_DARK, Enum.Material.WoodPlanks)
	end
	-- placa "Melhorar Cercado" num poste ao lado do portão, na altura dos olhos
	local PEN_SIGN_BG = Color3.fromRGB(28, 40, 92)
	local signX = -(PEN_GATE + 5)
	Block(pen, "PenSignPost", Vector3.new(0.6, 5.5, 0.6), L(signX, GROUND + 2.75, PEN_MIN_Z - 1.2), POST_DARK, Enum.Material.WoodPlanks)
	local penSign = Block(pen, "PenSign", Vector3.new(7.5, 4.6, 0.4), L(signX, GROUND + 6.2, PEN_MIN_Z - 1.5), PEN_SIGN_BG, Enum.Material.SmoothPlastic)
	S.Map.SurfaceText(penSign, "Melhorar Cercado", PEN_SIGN_BG)
	richBoard(penSign)
	compactBoard(penSign, 40, 30)
	local penUpgrade = newPrompt(penSign, "PenUpgradePrompt", "Expandir cercado", "", Enum.KeyCode.F, 14)
	penUpgrade.HoldDuration = 0.3

	-- chocadeiras (todas as do nível máximo; as trancadas ficam apagadas)
	local incubators = {} -- (antigo) as chocadeiras não existem mais

	local petsFolder = Instance.new("Folder")
	petsFolder.Name = "PenPets"
	petsFolder.Parent = pen

	pen.PrimaryPart = penFloor
	pen.Parent = model
	return pen, penFloor, incubators, penSign, petsFolder, penUpgrade, resize
end

----------------------------------------------------------------------
-- Ninho do ovo (piso de azulejos, auréola, pedestal, ovo + botão Recolher)
----------------------------------------------------------------------
local function buildNest(model, L, index)
	local Block = S.Map.Block
	local c = NEST_CENTERS[index]
	local nestCF = L(c.X, GROUND, c.Z)
	local folder = Instance.new("Model")
	folder.Name = "Nest" .. index
	folder.Parent = model
	local parts = {}
	local function keep(p)
		table.insert(parts, p)
		p:SetAttribute("BaseT", p.Transparency)
		return p
	end
	local SQ = NEST_SQUARE
	keep(floor(folder, "NestApron", Vector3.new(SQ, 0.2, SQ), nestCF * CFrame.new(0, 0.1, 0), BRICK, Enum.Material.Plastic, true))
	keep(floor(folder, "TileBorder", Vector3.new(SQ - 2, 0.2, SQ - 2), nestCF * CFrame.new(0, 0.25, 0), TILE_BORDER, Enum.Material.SmoothPlastic))
	local T = (SQ - 2.6) / 3
	for ix = -1, 1 do
		for iz = -1, 1 do
			local color = ((ix + iz) % 2 == 0) and TILE_A or TILE_B
			keep(floor(folder, "Floor", Vector3.new(T - 0.3, 0.2, T - 0.3), nestCF * CFrame.new(ix * T, 0.35, iz * T), color, Enum.Material.SmoothPlastic))
		end
	end

	-- incubadora: base escura, corpo branco com faixa laranja, tampo amarelo com parafusos,
	-- painel com tela e luzes virado para a estrada e um tanque de gás atrás
	local ROT = CFrame.Angles(0, 0, math.rad(90))
	local side = (c.X < 0) and 1 or -1 -- lado da estrada principal
	local WHITE = Color3.fromRGB(240, 242, 248)
	local ORANGE = Color3.fromRGB(255, 140, 30)
	local YELLOW = Color3.fromRGB(255, 205, 50)
	local DARK = Color3.fromRGB(60, 62, 74)
	local function cyl(name, h, d, y, color, mat, x, z)
		local p = keep(Block(folder, name, Vector3.new(h, d, d), nestCF * CFrame.new(x or 0, y, z or 0) * ROT, color, mat or Enum.Material.SmoothPlastic))
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	local function box(name, size, cf, color, mat)
		return keep(Block(folder, name, size, nestCF * cf, color, mat or Enum.Material.SmoothPlastic))
	end
	cyl("IncBase", 0.6, 10.6, 0.75, DARK)
	cyl("IncFoot", 0.3, 11.2, 0.55, Color3.fromRGB(45, 46, 56))
	cyl("IncBody", 2.0, 9.6, 2.05, WHITE)
	cyl("IncStripe", 0.5, 9.8, 1.7, ORANGE)
	cyl("IncStripe2", 0.18, 9.75, 2.35, ORANGE)
	cyl("IncRim", 0.45, 10.0, 3.25, YELLOW)
	cyl("IncPad", 0.3, 7.8, 3.5, Color3.fromRGB(255, 220, 80))
	local rim = cyl("PedestalRim", 0.08, 6.4, 3.67, HALO, Enum.Material.Neon)
	cyl("IncPadCenter", 0.1, 4.6, 3.69, Color3.fromRGB(255, 232, 120))
	for k = 0, 7 do
		local a = k * math.pi / 4 + math.pi / 8
		cyl("IncBolt", 0.25, 0.55, 3.55, Color3.fromRGB(255, 180, 20), Enum.Material.SmoothPlastic, math.cos(a) * 4.45, math.sin(a) * 4.45)
	end
	-- frisos verticais no corpo
	for k = 0, 11 do
		local a = k * math.pi / 6
		box("IncRib", Vector3.new(0.25, 1.4, 0.5), CFrame.new(math.cos(a) * 4.82, 2.3, math.sin(a) * 4.82) * CFrame.Angles(0, -a, 0), Color3.fromRGB(215, 218, 228))
	end
	-- painel de controle (virado para a estrada)
	local panel = CFrame.new(side * 5.1, 2.1, -1.2) * CFrame.Angles(0, math.rad(90 * side), 0)
	box("IncPanel", Vector3.new(3.4, 2.6, 1.2), panel, WHITE)
	box("IncPanelTrim", Vector3.new(3.6, 0.3, 1.3), panel * CFrame.new(0, 1.35, 0), ORANGE)
	box("IncPanelTrim", Vector3.new(3.6, 0.3, 1.3), panel * CFrame.new(0, -1.35, 0), ORANGE)
	box("IncScreenFrame", Vector3.new(1.9, 1.4, 0.2), panel * CFrame.new(0.55, 0.1, -0.62), DARK)
	box("IncScreen", Vector3.new(1.6, 1.1, 0.1), panel * CFrame.new(0.55, 0.1, -0.7), Color3.fromRGB(80, 220, 230), Enum.Material.Neon)
	for i, col in ipairs({ Color3.fromRGB(255, 60, 60), Color3.fromRGB(255, 200, 40), Color3.fromRGB(70, 230, 90) }) do
		local l = box("IncLight", Vector3.new(0.42, 0.42, 0.42), panel * CFrame.new(-1.15, 0.75 - (i - 1) * 0.55, -0.62), col, Enum.Material.Neon)
		l.Shape = Enum.PartType.Ball
	end
	box("IncButton", Vector3.new(0.5, 0.25, 0.2), panel * CFrame.new(0.2, -0.85, -0.65), Color3.fromRGB(255, 90, 60))
	box("IncButton", Vector3.new(0.5, 0.25, 0.2), panel * CFrame.new(0.9, -0.85, -0.65), Color3.fromRGB(60, 150, 255))
	-- tanque de gás atrás, ligado por um cano
	local tx, tz = -side * 4.0, 4.0
	cyl("IncTankBase", 0.4, 2.2, 0.7, DARK, nil, tx, tz)
	local tank = keep(Block(folder, "IncTank", Vector3.new(4.6, 1.8, 1.8), nestCF * CFrame.new(tx, 3.1, tz) * ROT, WHITE, Enum.Material.SmoothPlastic))
	tank.Shape = Enum.PartType.Cylinder
	cyl("IncTankBand", 0.35, 1.9, 2.0, ORANGE, nil, tx, tz)
	cyl("IncTankBand", 0.35, 1.9, 4.2, ORANGE, nil, tx, tz)
	local cap = keep(Block(folder, "IncTankCap", Vector3.new(1.4, 1.4, 1.4), nestCF * CFrame.new(tx, 5.4, tz), WHITE, Enum.Material.SmoothPlastic))
	cap.Shape = Enum.PartType.Ball
	cyl("IncValve", 0.5, 0.6, 6.1, DARK, nil, tx, tz)
	local dir = Vector3.new(-tx, 0, -tz).Unit
	local pipeFrom = Vector3.new(tx, 2.6, tz) + dir * 0.7
	local pipeTo = Vector3.new(-dir.X * 4.7, 2.6, -dir.Z * 4.7) -- borda do corpo, do lado do tanque
	local mid = (pipeFrom + pipeTo) / 2
	local pipe = keep(Block(folder, "IncPipe", Vector3.new(0.5, 0.5, (pipeTo - pipeFrom).Magnitude), nestCF * CFrame.lookAt(mid, pipeTo), Color3.fromRGB(150, 155, 165), Enum.Material.Metal))
	pipe.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color = HALO
	light.Range = 12
	light.Brightness = 0.8
	light.Parent = rim
	local topY = 3.72

	-- ovo: a peça "Egg" é a âncora (prompts, EggGui, partículas); o modelo do
	-- EggModels fica soldado nela. Sem EggModels, a própria peça vira o ovo.
	local egg = Block(folder, "Egg", EGG_MIN, nestCF * CFrame.new(0, topY + EGG_MIN.Y / 2, 0), Color3.fromRGB(245, 230, 200))
	egg:SetAttribute("NestIndex", index)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = egg
	egg:SetAttribute("BaseY", nestCF.Position.Y + topY)
	local tierLight = Instance.new("PointLight")
	tierLight.Name = "TierLight"
	tierLight.Range = 10
	tierLight.Brightness = 0
	tierLight.Parent = egg

	local bill = Instance.new("BillboardGui")
	bill.Name = "EggGui"
	bill.Size = UDim2.fromOffset(140, 50)
	bill.StudsOffsetWorldSpace = Vector3.new(0, EGG_MIN.Y / 2 + 2.6, 0)
	bill.MaxDistance = 40
	bill.LightInfluence = 0
	bill.Parent = egg
	label(bill, "Title", UDim2.fromScale(1, 0.34), UDim2.fromScale(0, 0), Color3.new(1, 1, 1), 2).Text = "Ninho livre"
	label(bill, "Tier", UDim2.fromScale(1, 0.28), UDim2.fromScale(0, 0.34), Color3.fromRGB(255, 225, 90), 2)
	local barBack = Instance.new("Frame")
	barBack.Name = "Bar"
	barBack.Size = UDim2.fromScale(1, 0.34)
	barBack.Position = UDim2.fromScale(0, 0.66)
	barBack.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
	barBack.Parent = bill
	Instance.new("UICorner").Parent = barBack
	local bStroke = Instance.new("UIStroke")
	bStroke.Thickness = 2
	bStroke.Parent = barBack
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 200, 50)
	fill.Parent = barBack
	Instance.new("UICorner").Parent = fill
	local barText = label(barBack, "Text", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Color3.new(1, 1, 1), 1.5)
	barText.ZIndex = 2

	local prompt = newPrompt(egg, "EggPrompt", "Alimentar ovo", "Ninho " .. index, Enum.KeyCode.E, 14)
	prompt.HoldDuration = 0
	local collect = newPrompt(egg, "CollectPrompt", "Recolher ovo", "Ninho " .. index, Enum.KeyCode.R, 12)
	collect.HoldDuration = 0.5
	-- placa na frente do ninho: Melhorar (liberado) ou Desbloquear (trancado)
	local sign = navySign(folder, "NestSign", nestCF * CFrame.new(side * 9.6, 0, -5) * CFrame.Angles(0, math.rad(-90 * side), 0), 6.4, 4.4, 1.6)
	setBoardText(sign, "<b>Ninho " .. index .. "</b>", SIGN_NAVY)
	local upgrade = newPrompt(sign, "NestUpgradePrompt", "Melhorar ninho", "Ninho " .. index, Enum.KeyCode.F, 12)
	upgrade.HoldDuration = 0.3
	upgrade.Enabled = false
	local unlock = newPrompt(sign, "UnlockPrompt", "Desbloquear ninho", "", Enum.KeyCode.E, 12)
	unlock.HoldDuration = 0.4
	unlock.Enabled = false

	-- partículas (subir de nível / recolher)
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
	local feedZone = Block(folder, "FeedZone", Vector3.new(14, 6, 14), nestCF * CFrame.new(0, 3, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false })

	return {
		index = index,
		model = model,
		folder = folder,
		parts = parts,
		egg = egg,
		billboard = bill,
		prompt = prompt,
		collectPrompt = collect,
		unlockPrompt = unlock,
		sign = sign,
		upgradePrompt = upgrade,
		burst = burst,
		feedZone = feedZone,
	}
end

----------------------------------------------------------------------
-- Terreno completo
----------------------------------------------------------------------
local function buildPlot(index, position)
	local Block = S.Map.Block
	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	-- a entrada do terreno (lado -Z local) fica virada para a praça (x = 0)
	local toward = (Config.PlotFacings and Config.PlotFacings[index]) or Vector3.new(-position.X, 0, 0)
	if toward.Magnitude < 0.5 then
		toward = Vector3.new(0, 0, -position.Z)
		if toward.Magnitude < 1 then
			toward = Vector3.new(0, 0, -1)
		end
	end
	local size = Config.PlotSize or 92
	local depth = Config.PlotDepth or size
	-- o conteúdo usa a frente em z = -46; o espaço extra vai para os lados e o fundo
	local depthShift = depth / 2 - 46
	local base = CFrame.lookAt(position, position + toward.Unit) * CFrame.new(0, 0, -depthShift)
	local half = size / 2
	local FRONT = 46
	local function L(x, y, z)
		return base * CFrame.new(x, y, z)
	end

	-- grama verde viva com studs clássicos
	local pad = Block(model, "Pad", Vector3.new(size, 0.6, depth), L(0, 0.3, depthShift), GRASS, Enum.Material.Plastic)
	pad.TopSurface = Enum.SurfaceType.Studs

	-- meio-fio claro por baixo da cerca (com abertura no portão)
	local e = half - 0.5 -- lados
	local ef = FRONT - 0.5 -- frente
	local eb = depth - FRONT - 0.5 -- fundo
	local function curb(x0, z0, x1, z1)
		local w, d = math.abs(x1 - x0) + 1.4, math.abs(z1 - z0) + 1.4
		floor(model, "Curb", Vector3.new(w, 0.3, d), L((x0 + x1) / 2, GROUND + 0.1, (z0 + z1) / 2), CURB, Enum.Material.SmoothPlastic)
	end
	curb(-e, eb, e, eb)
	curb(-e, -ef, -e, eb)
	curb(e, -ef, e, eb)
	curb(-e, -ef, -GATE, -ef)
	curb(GATE, -ef, e, -ef)

	-- cerca: postes de madeira + dois trilhos (verde-claros no terreno, brancos no cercado)
	local function fenceRun(parent, fromX, fromZ, toX, toZ, railColor, spacing, scale)
		scale = scale or 1
		local a = Vector3.new(fromX, 0, fromZ)
		local b = Vector3.new(toX, 0, toZ)
		local len = (b - a).Magnitude
		local mid = (a + b) / 2
		local along = CFrame.lookAt(mid, b)
		local rot = along - along.Position
		for _, h in ipairs({ 1.9, 3.3 }) do
			Block(parent, "FenceRail", Vector3.new(0.35, 0.55, len), L(mid.X, GROUND + h * scale, mid.Z) * rot, railColor or RAIL, Enum.Material.SmoothPlastic)
		end
		local posts = math.max(1, math.floor(len / (spacing or 9)))
		for k = 0, posts do
			local p = a:Lerp(b, k / posts)
			Block(parent, "FencePost", Vector3.new(1, 4.4 * scale, 1), L(p.X, GROUND + 2.2 * scale, p.Z), POST, Enum.Material.WoodPlanks)
		end
	end
	fenceRun(model, -e, eb, e, eb) -- fundo
	fenceRun(model, -e, -ef, -e, eb) -- lados
	fenceRun(model, e, -ef, e, eb)
	fenceRun(model, -e, -ef, -GATE, -ef) -- frente (dois pedaços)
	fenceRun(model, GATE, -ef, e, -ef)
	e = ef -- daqui para baixo "-e" é a linha da frente

	-- arco de pedra no portão (como a referência), com a placa do dono em cima
	local ARCH = Color3.fromRGB(205, 205, 196)
	local ARCH_DARK = Color3.fromRGB(165, 165, 158)
	for _, sx in ipairs({ -1, 1 }) do
		Block(model, "ArchBase", Vector3.new(3.6, 1.4, 3.6), L(sx * (GATE + 0.6), GROUND + 0.7, -e), ARCH_DARK, Enum.Material.Slate)
		Block(model, "ArchPillar", Vector3.new(2.8, 10, 2.8), L(sx * (GATE + 0.6), GROUND + 6.4, -e), ARCH, Enum.Material.Slate)
		deco(model, "ArchMoss", Vector3.new(2.9, 1.2, 2.9), L(sx * (GATE + 0.6), GROUND + 4, -e), Color3.fromRGB(90, 185, 70), Enum.Material.Grass)
	end
	Block(model, "ArchBeam", Vector3.new(GATE * 2 + 5, 2.4, 3.2), L(0, GROUND + 12.6, -e), ARCH, Enum.Material.Slate)
	deco(model, "ArchTop", Vector3.new(GATE * 2 + 3, 1, 2.4), L(0, GROUND + 14.3, -e), ARCH_DARK, Enum.Material.Slate)
	deco(model, "ArchLeaf", Vector3.new(3, 0.8, 2.2), L(-3, GROUND + 15.1, -e) * CFrame.Angles(0, math.rad(25), math.rad(10)), Color3.fromRGB(90, 200, 80), Enum.Material.Grass)
	local board = Block(model, "Sign", Vector3.new(GATE * 2 + 2, 2.2, 0.4), L(0, GROUND + 12.6, -e - 1.8), WHITE, Enum.Material.SmoothPlastic, { CanCollide = false })
	S.Map.SurfaceText(board, "Ninho livre", GREY_TEXT)
	compactBoard(board, 80, 34)

	-- caminhos de tijolo
	local function path(x0, x1, z0, z1)
		floor(model, "Path", Vector3.new(math.abs(x1 - x0), 0.2, math.abs(z1 - z0)), L((x0 + x1) / 2, GROUND + 0.1, (z0 + z1) / 2), BRICK, Enum.Material.Plastic, true)
	end
	-- estrada principal larga (entrada -> cercado) e travessas largas separando
	-- treino/esteira, as duas fileiras de ninhos e o cercado
	local inner = half - 2
	path(-ROAD, ROAD, -e - 0.2, PEN_MIN_Z)
	path(-inner, inner, -19, -11)
	path(-inner, inner, 11, 19)
	path(-inner, inner, 41, PEN_MIN_Z - 0.5)
	for k, z in ipairs({ -42, -36, -6, 24 }) do
		local shift = (k % 2 == 0) and 0.6 or -0.6
		for _, x in ipairs({ -2.2, 2.2 }) do
			deco(model, "PathStone", Vector3.new(2.2, 0.12, 2.2), L(x + shift, GROUND + 0.25, z), STONE_TILE, Enum.Material.SmoothPlastic)
		end
	end

	-- ninho do ovo
	local nests = {}
	for i = 1, math.min(#NEST_CENTERS, Config.NestSlots or 1) do
		nests[i] = buildNest(model, L, i)
	end
	local first = nests[1]
	local egg, bill, prompt, burst, collect = first.egg, first.billboard, first.prompt, first.burst, first.collectPrompt

	-- treino + esteira
	local stumpModel, stumpBoard, upgradePrompt = buildTrainingStump(model, index, base)
	local treadmill, treadBoard, treadPrompt, stripes = buildTreadmill(model, index, base)

	-- cercado dos pets + chocadeiras
	local pen, penFloor, incubators, penSign, petsFolder, penUpgrade, penResize = buildPen(model, index, L, fenceRun)
	local penOrigin = L(0, GROUND + 0.2, PEN_MIN_Z) -- frente do cercado (os ovos no chão usam esta referência)

	-- decoração: postes de luz, arbustos, canteiros e caixa de correio
	for _, z in ipairs({ -40, -22, 4, 34 }) do
		lampPost(model, L(-ROAD - 1.5, GROUND, z))
		lampPost(model, L(ROAD + 1.5, GROUND, z))
	end
	-- do lado de fora do portão (no caminho da praça): poste + caixa de correio
	lampPost(model, L(GATE + 4, 0.15, -FRONT - 2.5))
	local mailPlate = mailbox(model, L(-GATE - 4, 0.15, -FRONT - 2.5))
	for _, sx in ipairs({ -1, 1 }) do
		bush(model, L(sx * (half - 5), GROUND, -42), 1.1)
		bush(model, L(sx * (half - 5), GROUND, -24), 1)
		bush(model, L(sx * (half - 5), GROUND, 36), 1)
		flowers(model, L(sx * (half - 4), GROUND, -2), 3, 2.4)
	end

	model.PrimaryPart = pad
	-- borda escura nos caminhos de terra do terreno (como na praça)
	if S.Map.Outline then
		local dirt = {}
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and d.Name == "Path" then
				table.insert(dirt, d)
			end
		end
		S.Map.Outline(model, dirt)
	end
	if S.Map.PixelTextures then
		S.Map.PixelTextures(model)
	end
	model.Parent = workspace:FindFirstChild("Plots")

	local plot = {
		index = index,
		model = model,
		egg = egg,
		billboard = bill,
		prompt = prompt,
		collectPrompt = collect,
		burst = burst,
		board = board,
		spawnCF = base * CFrame.new(0, 4, -41) * CFrame.Angles(0, math.rad(180), 0),
		owner = nil,
		stump = stumpModel,
		stumpBoard = stumpBoard,
		stumpPrompt = upgradePrompt,
		treadmill = treadmill,
		treadBoard = treadBoard,
		treadPrompt = treadPrompt,
		stripes = stripes,
		mailPlate = mailPlate,
		pen = pen,
		penFloor = penFloor,
		penResize = penResize,
		penLength = PEN_MAX_Z - PEN_MIN_Z,
		penOrigin = penOrigin,
		penSign = penSign,
		petsFolder = petsFolder,
		incubators = incubators,
		penUpgrade = penUpgrade,
		nests = nests,
		penPets = {}, -- [uidString] = { model, root, key, nextMove }
	}
	trainingStumps[stumpModel] = plot

	local function isOwner(player, text)
		if plot.owner ~= player then
			S.Game.Notify(player, text, Color3.fromRGB(255, 90, 90))
			return false
		end
		return true
	end

	upgradePrompt.Triggered:Connect(function(player)
		if isOwner(player, "Esse tronco de treino não é seu!") then
			S.Game.RunAction(player, "UpgradeTraining")
		end
	end)

	treadPrompt.Triggered:Connect(function(player)
		if isOwner(player, "Essa esteira não é sua!") then
			S.Game.RunAction(player, "UpgradeTreadmill")
		end
	end)

	penUpgrade.Triggered:Connect(function(player)
		if isOwner(player, "Esse cercado não é seu!") then
			S.Game.RunAction(player, "UpgradePen")
		end
	end)

	for i, N in ipairs(nests) do
		N.prompt.Triggered:Connect(function(player)
			if not isOwner(player, "Esse ninho não é seu!") then
				return
			end
			if S.Fruit.IsCarrying(player) then
				S.Game.Feed(player, i)
			else
				S.Game.Notify(player, "Traga frutas para dar XP ao ovo!", Color3.fromRGB(255, 220, 120))
			end
		end)
		N.collectPrompt.Triggered:Connect(function(player)
			if isOwner(player, "Esse ninho não é seu!") then
				S.Game.RunAction(player, "CollectEgg", i)
			end
		end)
		N.upgradePrompt.Triggered:Connect(function(player)
			if isOwner(player, "Esse ninho não é seu!") then
				S.Game.RunAction(player, "UpgradeNest", i)
			end
		end)
		N.unlockPrompt.Triggered:Connect(function(player)
			if isOwner(player, "Esse ninho não é seu!") then
				S.Game.RunAction(player, "UnlockNest")
			end
		end)
		N.feedZone.Touched:Connect(function(hit)
			local player = hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
			if player and plot.owner == player and S.Fruit.IsCarrying(player) then
				local data = S.Data.Get(player)
				if not data or i > (data.NestsUnlocked or 1) then
					return
				end
				local now = os.clock()
				if lastTouchFeed[player] and now - lastTouchFeed[player] < 1.5 then
					return
				end
				lastTouchFeed[player] = now
				S.Game.Feed(player, i)
			end
		end)
	end

	for slot, inc in pairs(incubators) do
		inc.prompt.Triggered:Connect(function(player)
			if not isOwner(player, "Esse cercado não é seu!") then
				return
			end
			local data = S.Data.Get(player)
			if not data then
				return
			end
			if slot > unlockedSlots(data) then
				S.Game.RunAction(player, "UpgradePen")
				return
			end
			local entry = incubatorEntry(data, slot)
			if entry then
				local left = remainingOf(entry)
				if left <= 0 then
					S.Game.RunAction(player, "HatchSlot", slot)
				else
					S.Game.Notify(player, "🥚 Ainda chocando... " .. Format.Time(left), Color3.fromRGB(255, 220, 120))
				end
				return
			end
			if eggInvCount(data) == 0 then
				S.Game.Notify(player, "Você não tem ovos! Alimente o ovo do ninho e aperte Recolher.", Color3.fromRGB(255, 220, 120))
				return
			end
			S.Game.RunAction(player, "PlaceEgg", slot, nil)
		end)
	end

	return plot
end

----------------------------------------------------------------------
-- Placas de melhoria (treino / esteira): agora custam moedas
----------------------------------------------------------------------
-- custo do próximo nível: GameService.<fn>(data) se existir, senão Config.<cfg>.levels[n+1].cost
local function nextCost(fnName, cfg, levelField, data)
	local ok, value = gameCall(fnName, data)
	if ok then
		return tonumber(value)
	end
	local levels = cfg and cfg.levels
	local level = data[levelField] or 1
	local nxt = levels and levels[level + 1]
	if not nxt then
		return nil
	end
	return nxt.cost or 0
end

-- placa no estilo "Melhorar": título, Nível a > b, ganho atual > próximo, preço
local function navyUpgrade(board, promptObj, title, level, gainNow, gainNext, unit, cost, coins)
	if cost == nil then
		setBoardText(board, ('<b>%s</b>\n<font color="#FFE14A">Nível %d · MÁXIMO</font>\n+%s %s'):format(title, level, Format.Short(gainNow), unit), SIGN_NAVY)
		promptObj.ObjectText = "Nível máximo"
		return
	end
	local afford = (coins or 0) >= cost
	local price = (cost <= 0) and "GRÁTIS" or ("$" .. Format.Short(cost))
	setBoardText(board, ('<b>%s</b>\n<font color="#7CFF5A">Nível %d &gt; Nível %d</font>\n<font color="#FFB347">+%s &gt; +%s %s</font>\n<font color="%s">💵 %s</font>'):format(title, level, level + 1, Format.Short(gainNow), Format.Short(gainNext), unit, afford and "#B6FF7A" or "#FF6B6B", price), SIGN_NAVY)
	promptObj.ObjectText = price
end

local function gainSign(board, promptObj, title, cfg, levelField, gainFn, costFn, unit, data)
	if not board then
		return
	end
	if not data then
		setBoardText(board, "<b>" .. title .. "</b>", SIGN_NAVY)
		promptObj.ObjectText = ""
		return
	end
	local level = data[levelField] or 1
	local levels = cfg and cfg.levels or {}
	local cur, nxt = levels[level], levels[level + 1]
	local ok, gain = gameCall(gainFn, data)
	gain = ok and tonumber(gain) or (cur and cur.gain or 1)
	local gainNext = (cur and nxt and cur.gain > 0) and gain * nxt.gain / cur.gain or gain
	navyUpgrade(board, promptObj, title, level, gain, gainNext, unit, nextCost(costFn, cfg, levelField, data), data.Coins)
end

local function refreshStump(plot, data)
	gainSign(plot.stumpBoard, plot.stumpPrompt, "Treinamento", Config.Training, "TrainLevel", "TrainGain", "TrainNextCost", "Força/golpe", plot.owner and data)
end

local function refreshTreadmill(plot, data)
	gainSign(plot.treadBoard, plot.treadPrompt, "Velocidade", Config.Treadmill, "TreadLevel", "TreadGain", "TreadNextCost", "Veloc./passo", plot.owner and data)
end

----------------------------------------------------------------------
-- Ovo do ninho
----------------------------------------------------------------------
local function eggColor(def)
	if def then
		if typeof(def.color) == "Color3" then
			return def.color
		end
		if type(def.colors) == "table" and typeof(def.colors[1]) == "Color3" then
			return def.colors[1]
		end
	end
	return Color3.fromRGB(245, 230, 200)
end

-- fallback sem EggModels: a própria peça "Egg" cresce com o nível
local function setEggLook(plot, def, ratio, color)
	local light = plot.egg:FindFirstChild("TierLight")
	if light then
		light.Color = color or HALO
		light.Brightness = (ratio > 0) and (0.5 + ratio * 2) or 0
	end
	if plot.eggVisual then
		return
	end
	local newSize = EGG_MIN:Lerp(EGG_MAX, math.clamp(ratio, 0, 1))
	plot.egg.Color = eggColor(def)
	plot.egg.Material = (def and typeof(def.material) == "EnumItem") and def.material or Enum.Material.SmoothPlastic
	if (plot.egg.Size - newSize).Magnitude > 0.01 then
		TweenService:Create(plot.egg, TweenInfo.new(0.35, Enum.EasingStyle.Back), {
			Size = newSize,
			CFrame = CFrame.new(plot.egg.Position.X, plot.egg:GetAttribute("BaseY") + newSize.Y / 2, plot.egg.Position.Z),
		}):Play()
	end
	plot.billboard.StudsOffsetWorldSpace = Vector3.new(0, newSize.Y / 2 + 2.4, 0)
end

-- modelo do ovo (EggModels.Build) soldado na âncora "Egg"; refeito ao trocar de zona/nível
local function setNestVisual(plot, zone, level, maxLevel)
	local key = tostring(zone) .. ":" .. tostring(level)
	if plot.eggVisualKey == key then
		return
	end
	plot.eggVisualKey = key
	if plot.eggVisual then
		plot.eggVisual:Destroy()
		plot.eggVisual = nil
	end
	local egg = plot.egg
	local EM = eggModels()
	local ok, m = false, nil
	if EM then
		local t = (maxLevel > 1) and ((level - 1) / (maxLevel - 1)) or 0
		ok, m = pcall(EM.Build, zone, { scale = 1.7 + 0.9 * t, level = level })
	end
	if not ok or typeof(m) ~= "Instance" or not m:IsA("Model") then
		if m and typeof(m) == "Instance" then
			m:Destroy()
		end
		egg.Transparency = 0
		return
	end
	local bbCF, bbSize = m:GetBoundingBox()
	local baseY = egg:GetAttribute("BaseY")
	local anchorSize = Vector3.new(math.max(1, bbSize.X), math.max(1, bbSize.Y), math.max(1, bbSize.Z))
	local x, z = egg.Position.X, egg.Position.Z
	egg.Size = anchorSize
	egg.CFrame = CFrame.new(x, baseY + anchorSize.Y / 2, z)
	egg.Transparency = 1
	m:PivotTo(m:GetPivot() + (egg.Position - bbCF.Position))
	for _, part in ipairs(m:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = egg
			weld.Part1 = part
			weld.Parent = part
		end
	end
	m.Name = "EggVisual"
	m.Parent = plot.model
	plot.eggVisual = m
	plot.billboard.StudsOffsetWorldSpace = Vector3.new(0, anchorSize.Y / 2 + 2.4, 0)
end

-- resumo do ovo do ninho (snapshot NestEgg do GameService, com proteção para campos antigos)
local function nestInfo(data, i)
	local ok, info = gameCall("NestInfo", data, i or 1)
	if ok and type(info) == "table" then
		return info
	end
	return type(data.NestEgg) == "table" and data.NestEgg or {}
end

local function refreshOneNest(plot, data, info)
	local bill = plot.billboard
	if not info then
		bill.Title.Text = "Ninho livre"
		bill.Tier.Text = ""
		bill.Bar.Fill.Size = UDim2.fromScale(0, 1)
		bill.Bar.Text.Text = ""
		plot.collectPrompt.Enabled = false
		setNestVisual(plot, 1, 1, 25)
		setEggLook(plot, eggDef(1), 0, nil)
		return
	end
	local zone = tonumber(info.egg) or tonumber(data.Egg) or 1
	local def = eggDef(info.egg or zone)
	local maxLevel = math.max(1, tonumber(info.maxLevel) or tonumber(info.maxTier) or 25)
	local level = math.clamp(math.floor(tonumber(info.level) or tonumber(info.tier) or 1), 1, maxLevel)
	local xp = tonumber(info.xp) or tonumber(info.points) or 0
	local need = tonumber(info.need) or tonumber(info.nextTierPoints)
	local rate = tonumber(info.xpPerSec) or 0
	local ratioLv = (maxLevel > 1) and ((level - 1) / (maxLevel - 1)) or 0
	local color = HALO:Lerp(Color3.fromRGB(255, 90, 220), ratioLv)

	bill.Title.Text = (def and def.name) or "Ovo"
	bill.Tier.Text = (rate > 0) and ("Lv %d/%d · +%s/s"):format(level, maxLevel, Format.Short(rate)) or ("Lv %d/%d"):format(level, maxLevel)
	bill.Bar.Fill.BackgroundColor3 = color
	if need and need > 0 and level < maxLevel then
		bill.Bar.Fill.Size = UDim2.fromScale(math.clamp(xp / need, 0, 1), 1)
		bill.Bar.Text.Text = ("%s / %s XP"):format(Format.Short(math.floor(xp)), Format.Short(need))
	else
		bill.Bar.Fill.Size = UDim2.fromScale(1, 1)
		bill.Bar.Text.Text = "MÁX"
	end
	plot.collectPrompt.Enabled = xp > 0 or level > 1
	plot.collectPrompt.ObjectText = "Lv " .. level
	plot.prompt.ActionText = "Alimentar ovo"
	plot.burst.Color = ColorSequence.new(color)
	setNestVisual(plot, zone, level, maxLevel)
	setEggLook(plot, def, math.max(ratioLv, (xp > 0) and 0.08 or 0), color)
end

-- ninho trancado: meio transparente, sem ovo, com o preço para comprar
local function setNestLocked(N, locked)
	if N.locked == locked then
		return
	end
	N.locked = locked
	for _, part in ipairs(N.parts) do
		local baseT = part:GetAttribute("BaseT") or 0
		part.Transparency = locked and math.max(0.7, baseT) or baseT
	end
	local rimLight = N.folder:FindFirstChild("PedestalRim")
	rimLight = rimLight and rimLight:FindFirstChildOfClass("PointLight")
	if rimLight then
		rimLight.Enabled = not locked
	end
	if locked then
		if N.eggVisual then
			N.eggVisual:Destroy()
			N.eggVisual = nil
		end
		N.eggVisualKey = nil
		N.egg.Transparency = 1
		local light = N.egg:FindFirstChild("TierLight")
		if light then
			light.Brightness = 0
		end
	end
end

local function refreshNestBoard(N, data, info, isNext, cost)
	local coins = data and data.Coins or 0
	if not data then
		setBoardText(N.sign, "<b>Ninho " .. N.index .. "</b>", SIGN_NAVY)
		return
	end
	if N.locked then
		if isNext and cost then
			setBoardText(N.sign, ('<b>Desbloquear</b>\n🔒\n<font color="%s">💵 $%s</font>'):format(coins >= cost and "#B6FF7A" or "#FF6B6B", Format.Short(cost)), SIGN_NAVY)
		else
			setBoardText(N.sign, ("<b>Desbloquear</b>\n🔒\n<font color=\"#C8D2FF\">Libere o ninho %d antes</font>"):format(N.index - 1), SIGN_NAVY)
		end
		return
	end
	local lvl = tonumber(info and info.nestLevel) or 1
	local rate = tonumber(info and info.xpPerSec) or 0
	local nextCostN = tonumber(info and info.nestNextCost)
	if not nextCostN then
		setBoardText(N.sign, ('<b>Ninho %d</b>\n<font color="#FFE14A">Nível %d · MÁXIMO</font>\n%s XP/s'):format(N.index, lvl, Format.Short(rate)), SIGN_NAVY)
		N.upgradePrompt.ObjectText = "Nível máximo"
		return
	end
	local nextRate = tonumber(info.nextXpPerSec) or rate
	setBoardText(N.sign, ('<b>Melhorar</b>\n<font color="#7CFF5A">Nível %d &gt; Nível %d</font>\n<font color="#FFB347">%s &gt; %s XP/s</font>\n<font color="%s">💵 $%s</font>'):format(lvl, lvl + 1, Format.Short(rate), Format.Short(nextRate), coins >= nextCostN and "#B6FF7A" or "#FF6B6B", Format.Short(nextCostN)), SIGN_NAVY)
	N.upgradePrompt.ObjectText = "$" .. Format.Short(nextCostN)
end

local function refreshNest(plot, data)
	local unlocked = (data and tonumber(data.NestsUnlocked)) or 1
	local costs = Config.NestSlotCosts or {}
	local owned = plot.owner and data
	for i, N in ipairs(plot.nests or {}) do
		if i <= unlocked then
			setNestLocked(N, false)
			N.unlockPrompt.Enabled = false
			N.upgradePrompt.Enabled = owned and true or false
			N.prompt.Enabled = true
			local info = owned and nestInfo(data, i) or nil
			refreshOneNest(N, data, info)
			refreshNestBoard(N, owned, info)
		else
			setNestLocked(N, true)
			N.prompt.Enabled = false
			N.collectPrompt.Enabled = false
			N.upgradePrompt.Enabled = false
			local cost = costs[i]
			local isNext = i == unlocked + 1 and plot.owner ~= nil
			N.unlockPrompt.Enabled = isNext
			N.unlockPrompt.ObjectText = cost and ("$" .. Format.Short(cost)) or ""
			local bill = N.billboard
			bill.Title.Text = "🔒 Ninho " .. i
			bill.Tier.Text = isNext and (cost and ("Comprar: $" .. Format.Short(cost)) or "") or ("Libere o ninho " .. (i - 1) .. " antes")
			bill.Bar.Fill.Size = UDim2.fromScale(0, 1)
			bill.Bar.Text.Text = ""
			refreshNestBoard(N, owned, nil, isNext, cost)
		end
	end
end

----------------------------------------------------------------------
-- Chocadeiras (texto atualizado a cada segundo, calculado de startedAt/duration)
----------------------------------------------------------------------
local INC_STATE_COLOR = {
	locked = Color3.fromRGB(160, 170, 200),
	empty = Color3.fromRGB(255, 255, 255),
	busy = Color3.fromRGB(255, 230, 90),
	ready = Color3.fromRGB(120, 255, 120),
}

local function setIncubator(inc, state, title, status, eggEntry)
	inc.gui.Title.Text = title
	inc.gui.Status.Text = status
	inc.gui.Status.TextColor3 = INC_STATE_COLOR[state] or INC_STATE_COLOR.empty
	local locked = state == "locked"
	inc.model:SetAttribute("Locked", locked)
	setLockVisible(inc, locked)
	inc.pad.Color = locked and DIM or TILE_A
	inc.straw.Transparency = locked and 0.6 or 0
	for _, seg in ipairs(inc.halo) do
		seg.Color = locked and DIM or ((state == "ready") and Color3.fromRGB(120, 255, 120) or HALO)
		seg.Transparency = locked and 0.8 or 0.1
	end
	if eggEntry then
		local def = eggDef(eggEntry.egg)
		local size = Vector3.new(2.2, 2.8, 2.2)
		inc.egg.Transparency = 0
		inc.egg.Color = eggColor(def)
		inc.egg.Material = (def and typeof(def.material) == "EnumItem") and def.material or Enum.Material.SmoothPlastic
		if inc.egg.Size ~= size then
			inc.egg.Size = size
			inc.egg.CFrame = CFrame.new(inc.egg.Position.X, inc.egg:GetAttribute("BaseY") + size.Y / 2, inc.egg.Position.Z)
		end
	else
		inc.egg.Transparency = 1
	end
end

-- "locked" | "empty" | "running" | "ready", entrada, segundos restantes
local function incubatorState(data, slot)
	local ok, state, entry, remaining = gameCall("IncubatorState", data, slot)
	if ok and type(state) == "string" then
		return state, entry, tonumber(remaining) or remainingOf(entry)
	end
	if slot > unlockedSlots(data) then
		return "locked"
	end
	entry = incubatorEntry(data, slot)
	if type(entry) ~= "table" then
		return "empty"
	end
	local left = remainingOf(entry)
	return left > 0 and "running" or "ready", entry, left
end

----------------------------------------------------------------------
-- Ovos chocando no chão do cercado (balançam; o tempo aparece em cima)
----------------------------------------------------------------------
local function floorTopCF(plot, x, z)
	return plot.penOrigin * CFrame.new(x, 0, z)
end

-- posição padrão (saves antigos sem x/z): fileira na frente do cercado
local function defaultSpot(plot, slot)
	return -18 + ((slot - 1) % 6) * 7, 6 + math.floor((slot - 1) / 6) * 7
end

local function clearGroundEgg(plot, slot)
	local g = plot.groundEggs and plot.groundEggs[slot]
	if g and not g.hatching then
		g.model:Destroy()
		plot.groundEggs[slot] = nil
	end
end

local function buildGroundEgg(plot, slot, entry)
	local x, z = tonumber(entry.x), tonumber(entry.z)
	if not x or not z or x ~= x or z ~= z then -- (NaN: math.clamp não corrige)
		x, z = defaultSpot(plot, slot)
	end
	-- ovos salvos no cercado antigo (mais largo) voltam para dentro do novo
	x = math.clamp(x, PEN_MIN_X + 3, PEN_MAX_X - 3)
	z = math.clamp(z, 4, math.max(4, (plot.penLength or 30) - 3))
	local base = floorTopCF(plot, x, z)
	local model = Instance.new("Model")
	model.Name = "GroundEgg"
	model:SetAttribute("Slot", slot)
	local EM = eggModels()
	local scale = 1.1
	local visual
	if EM then
		local ok, m = pcall(EM.Build, entry.egg, { scale = scale, level = entry.level })
		if ok and typeof(m) == "Instance" then
			visual = m
		end
	end
	local anchor = Instance.new("Part")
	anchor.Name = "Anchor"
	anchor.Size = Vector3.new(2.4 * scale, 3 * scale, 2.4 * scale)
	anchor.Transparency = visual and 1 or 0
	anchor.Color = eggColor(eggDef(entry.egg))
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = true
	anchor.CanTouch = false
	-- gira em volta da base (balanço de ovo)
	local pivot = base * CFrame.new(0, 0.05, 0)
	anchor.CFrame = pivot * CFrame.new(0, anchor.Size.Y / 2, 0)
	anchor.Parent = model
	if visual then
		visual:PivotTo(anchor.CFrame)
		for _, d in ipairs(visual:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.CanCollide = false
				d.CanQuery = false
				d.Massless = true
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = anchor, d, d
			end
		end
		visual.Parent = model
	else
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = anchor
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "EggTimer"
	gui.Size = UDim2.fromOffset(110, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, anchor.Size.Y / 2 + 1.6, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	gui.Parent = anchor
	label(gui, "Title", UDim2.fromScale(1, 0.45), UDim2.fromScale(0, 0), Color3.new(1, 1, 1), 2)
	label(gui, "Status", UDim2.fromScale(1, 0.55), UDim2.fromScale(0, 0.45), Color3.fromRGB(255, 230, 90), 2.5)
	local burst = Instance.new("ParticleEmitter")
	burst.Name = "Burst"
	burst.Rate = 0
	burst.LightEmission = 1
	burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
	burst.Lifetime = NumberRange.new(0.5, 1)
	burst.Speed = NumberRange.new(12, 20)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Parent = anchor
	local prompt = newPrompt(anchor, "HatchPrompt", "Chocando...", "", Enum.KeyCode.E, 10)
	prompt.HoldDuration = 0.3
	prompt.Triggered:Connect(function(player)
		if plot.owner ~= player then
			return
		end
		local data = S.Data.Get(player)
		local e = data and incubatorEntry(data, slot)
		if not e then
			return
		end
		local left = remainingOf(e)
		if left <= 0 then
			S.Game.RunAction(player, "HatchSlot", slot)
		else
			S.Game.Notify(player, "🥚 Ainda chocando... " .. Format.Time(left), Color3.fromRGB(255, 220, 120))
		end
	end)
	model.PrimaryPart = anchor
	model.Parent = plot.pen
	return { model = model, anchor = anchor, pivot = pivot, gui = gui, prompt = prompt, burst = burst, id = entry.id, phase = slot }
end

-- balanço: devagar enquanto choca, forte quando está pronto
local function wobble(g, ready)
	-- cada Sync passa por aqui: só começa um balanço novo quando o anterior acabou
	local now = os.clock()
	if g.hatching or now < (g.nextWobble or 0) then
		return
	end
	g.nextWobble = now + 0.9
	g.phase += 1
	local amp = ready and 14 or 6
	local dir = (g.phase % 2 == 0) and 1 or -1
	local half = g.anchor.Size.Y / 2
	local target = g.pivot * CFrame.Angles(0, 0, math.rad(amp * dir)) * CFrame.new(0, half, 0)
	TweenService:Create(g.anchor, TweenInfo.new(ready and 0.25 or 0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, true), { CFrame = target }):Play()
end

refreshGroundEggs = function(plot, data)
	plot.groundEggs = plot.groundEggs or {}
	local seen = {}
	if plot.owner and data and type(data.Incubators) == "table" and plot.penFloor then
		for key, entry in pairs(data.Incubators) do
			local slot = tonumber(key)
			if slot and slot == slot and type(entry) == "table" then -- (NaN não pode ser índice)
				seen[slot] = true
				local g = plot.groundEggs[slot]
				if g and g.id ~= entry.id and not g.hatching then
					clearGroundEgg(plot, slot)
					g = nil
				end
				if not g then
					g = buildGroundEgg(plot, slot, entry)
					plot.groundEggs[slot] = g
				end
				if not g.hatching then
					local left = remainingOf(entry)
					local def = eggDef(entry.egg)
					g.gui.Title.Text = ("%s Lv %d"):format((def and def.name) or "Ovo", tonumber(entry.level) or 1)
					if left <= 0 then
						g.gui.Status.Text = "PRONTO!"
						g.gui.Status.TextColor3 = Color3.fromRGB(120, 255, 120)
						g.prompt.ActionText = "Chocar!"
						g.prompt.ObjectText = ""
					else
						g.gui.Status.Text = Format.Time(left)
						g.gui.Status.TextColor3 = Color3.fromRGB(255, 230, 90)
						g.prompt.ActionText = "Chocando..."
						g.prompt.ObjectText = Format.Time(left)
					end
					wobble(g, left <= 0)
				end
			end
		end
	end
	for slot in pairs(plot.groundEggs) do
		if not seen[slot] then
			clearGroundEgg(plot, slot)
		end
	end
end

local function refreshIncubators(plot, data)
	if not plot.incubators then
		return
	end
	-- o cercado cresce para trás conforme o nível
	if plot.penResize and Config.PenLength then
		local want = Config.PenLength((plot.owner and data) and penLevel(data) or 1)
		if plot.penLength ~= want then
			plot.penLength = want
			plot.penResize(want)
		end
	end
	if not plot.owner or not data then
		for slot, inc in pairs(plot.incubators) do
			setIncubator(inc, "locked", "", "", nil)
			inc.gui.Enabled = false
			setBoardText(inc.lockBoard, "🔒", LOCK_BLUE)
			inc.prompt.Enabled = false
		end
		if plot.penUpgrade then
			plot.penUpgrade.Enabled = false
		end
		pcall(refreshGroundEggs, plot, nil)
		return
	end
	local unlocked = unlockedSlots(data)
	local okSlots, slotsValue = gameCall("PenSlots", data)
	if okSlots and tonumber(slotsValue) then
		unlocked = tonumber(slotsValue)
	end
	local okCost, costValue = gameCall("PenNextCost", data)
	local nextCostPen = okCost and tonumber(costValue) or penNextCost(data)
	local nextSlots = unlocked
	local levels = penLevels()
	if levels and levels[penLevel(data) + 1] then
		nextSlots = levels[penLevel(data) + 1].slots or unlocked
	end
	refreshGroundEggs(plot, data)
	if plot.penSign then
		local okCap, capValue = gameCall("PenPetCap", data)
		local cap = (okCap and tonumber(capValue)) or penPetCap(data)
		local inPen = math.min(#penPetList(data), cap)
		if nextCostPen then
			local afford = (tonumber(data.Coins) or 0) >= nextCostPen
			local lv = penLevel(data)
			local levels2 = penLevels()
			local nextCap = levels2 and levels2[lv + 1] and levels2[lv + 1].pets or cap
			setBoardText(plot.penSign, ('<b>Melhorar Cercado</b>\n<font color="#B6FF7A">Nível %d &gt; Nível %d</font>\n%d &gt; %d animais (%d/%d)\n<font color="%s">💵 $%s</font>'):format(lv, lv + 1, cap, nextCap, inPen, cap, afford and "#B6FF7A" or "#FF6B6B", Format.Short(nextCostPen)), Color3.fromRGB(28, 40, 92))
			plot.penUpgrade.Enabled = true
			plot.penUpgrade.ObjectText = "$" .. Format.Short(nextCostPen)
		else
			setBoardText(plot.penSign, ('<b>Cercado Nível %d</b>\n<font color="#FFE14A">MÁXIMO</font>\n%d/%d animais'):format(penLevel(data), inPen, cap), Color3.fromRGB(28, 40, 92))
			plot.penUpgrade.Enabled = false
		end
	end
end

----------------------------------------------------------------------
-- Pets farmando no cercado (modelos do servidor passeando devagar)
----------------------------------------------------------------------
local function randomPenPos(plot, def, size)
	local f = plot.penFloor
	local hx, hz = f.Size.X / 2 - 3, f.Size.Z / 2 - 2.5
	local p = f.CFrame * CFrame.new((math.random() * 2 - 1) * hx, f.Size.Y / 2 + PetModels.GroundOffset(def, size), (math.random() * 2 - 1) * hz)
	return p.Position
end

local function removePenPet(plot, key)
	local entry = plot.penPets[key]
	if entry then
		if entry.tween then
			entry.tween:Cancel()
		end
		entry.model:Destroy()
		plot.penPets[key] = nil
	end
end

local function clearPenPets(plot)
	for key in pairs(plot.penPets) do
		removePenPet(plot, key)
	end
end

local function addPenPet(plot, pet, cpsText)
	local def = Config.Pets[pet.k]
	if not def then
		return
	end
	local ok, model = pcall(PetModels.Build, def, { golden = pet.golden, mutation = pet.m, size = pet.s })
	if not ok or not model or not model.PrimaryPart then
		return
	end
	local root = model.PrimaryPart
	-- o Root fica ancorado; o resto é soldado nele (só o Root replica ao andar)
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			if part ~= root then
				part.Anchored = false
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = root
				weld.Part1 = part
				weld.Parent = part
			end
		end
	end
	root.Anchored = true
	local scale = PetModels.ScaleOf(pet.s)
	local start = randomPenPos(plot, def, pet.s)
	model:PivotTo(CFrame.lookAt(start, start + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5 + 0.01)))

	local gui = Instance.new("BillboardGui")
	gui.Name = "FarmGui"
	gui.Size = UDim2.fromOffset(170, 58)
	gui.StudsOffsetWorldSpace = Vector3.new(0, model:GetExtentsSize().Y * 0.6 + 2, 0)
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	gui.Parent = root
	-- "+$X/s" (amarelo) / nome (cor da raridade) / mutação
	local text = label(gui, "Cps", UDim2.fromScale(1, 0.42), UDim2.fromScale(0, 0), Color3.fromRGB(255, 225, 60), 3)
	text.Text = cpsText
	local rar = Config.Rarities[def.rarity]
	local nameL = label(gui, "PetName", UDim2.fromScale(1, 0.32), UDim2.fromScale(0, 0.42), rar and rar.color or Color3.new(1, 1, 1), 2.5)
	nameL.Text = def.name or ""
	local mutText = {}
	local cm = pet.m and Config.ColorMutationByKey[pet.m]
	local sm = type(pet.s) == "string" and Config.SizeMutationByKey[pet.s]
	if pet.golden and not cm then
		cm = Config.ColorMutationByKey.dourado
	end
	if sm then
		table.insert(mutText, ("%s +%d%%"):format(sm.name, math.floor((sm.mult - 1) * 100)))
	end
	if cm then
		table.insert(mutText, cm.name)
	end
	if #mutText > 0 then
		local mutL = label(gui, "Mutation", UDim2.fromScale(1, 0.26), UDim2.fromScale(0, 0.74), cm and cm.color or Color3.fromRGB(255, 150, 60), 2)
		mutL.Text = table.concat(mutText, " • ")
	end

	game:GetService("CollectionService"):AddTag(model, "PenPet")
	model.Parent = plot.petsFolder
	plot.penPets[tostring(pet.u)] = {
		model = model,
		root = root,
		def = def,
		size = pet.s,
		sig = tostring(pet.golden) .. "|" .. tostring(pet.m) .. "|" .. tostring(pet.s),
		label = text,
		nextMove = os.clock() + math.random() * 3,
	}
end

local function refreshPenPets(plot, data)
	if not plot.petsFolder then
		return
	end
	if not plot.owner or not data then
		clearPenPets(plot)
		return
	end
	local list = penPetList(data)
	local mult = coinMult(data)
	local wanted = {}
	for i, pet in ipairs(list) do
		if i > MAX_PEN_MODELS then
			break
		end
		local def = Config.Pets[pet.k]
		local okCps, cpsValue = gameCall("PetCPS", data, pet)
		local cps = (okCps and tonumber(cpsValue)) or (((def and def.cps) or 0) * mult)
		local key = tostring(pet.u)
		wanted[key] = true
		local text = "+$" .. Format.Short(cps) .. "/s"
		local entry = plot.penPets[key]
		if entry and (entry.def ~= def or entry.sig ~= tostring(pet.golden) .. "|" .. tostring(pet.m) .. "|" .. tostring(pet.s)) then
			removePenPet(plot, key)
			entry = nil
		end
		if entry then
			entry.label.Text = text
		else
			addPenPet(plot, pet, text)
		end
	end
	for key in pairs(plot.penPets) do
		if not wanted[key] then
			removePenPet(plot, key)
		end
	end
end

-- os grandes andam mais rápido (passada maior), senão parecem em câmera lenta
local function petSpeed(entry)
	local size = (tonumber(entry.def.size) or 1) * PetModels.ScaleOf(entry.size)
	return PET_WALK * math.clamp(math.sqrt(size), 1, 3)
end

-- passo do passeio: escolhe um ponto novo no gramado e vai até lá devagar
local function wanderStep(plot, now)
	for _, entry in pairs(plot.penPets) do
		if now >= entry.nextMove and entry.root.Parent then
			local from = entry.root.Position
			local target = randomPenPos(plot, entry.def, entry.size)
			local duration = math.max(0.6, (target - from).Magnitude / petSpeed(entry))
			local flat = Vector3.new(target.X, from.Y, target.Z)
			local facing = ((flat - from).Magnitude > 0.1) and CFrame.lookAt(from, flat) or entry.root.CFrame
			-- o cliente anima o passeio (PetAnimator.luau); aqui só fica a posição final
			local m = entry.model
			m:SetAttribute("WFrom", from)
			m:SetAttribute("WTo", target)
			m:SetAttribute("WT0", workspace:GetServerTimeNow())
			m:SetAttribute("WDur", duration)
			entry.root.CFrame = facing.Rotation + target
			entry.nextMove = now + duration + 1 + math.random() * 3
		end
	end
end

----------------------------------------------------------------------
-- API pública
----------------------------------------------------------------------
-- O modelo é um Tronco de Treino real? Devolve o plot dele.
function PlotService.StumpPlot(model)
	return trainingStumps[model]
end

local function setSignText(plot, text, color)
	setBoardText(plot.board, text, color)
end

local function setOwnerAttrs(plot, userId)
	plot.stump:SetAttribute("Owner", userId)
	plot.treadmill:SetAttribute("Owner", userId)
	if plot.pen then
		plot.pen:SetAttribute("Owner", userId)
	end
	for _, inc in pairs(plot.incubators or {}) do
		inc.model:SetAttribute("Owner", userId)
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
			setOwnerAttrs(plot, player.UserId)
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
	setOwnerAttrs(plot, nil)
	for _, step in ipairs({ refreshStump, refreshTreadmill, refreshNest, refreshIncubators, refreshPenPets }) do
		local ok, err = pcall(step, plot, nil)
		if not ok then
			warn("[PlotService] release:", err)
		end
	end
	if plot.penSign then
		setBoardText(plot.penSign, "Melhorar Cercado", Color3.fromRGB(28, 40, 92))
	end
	setSignText(plot, "Ninho livre", GREY_TEXT)
	setBoardText(plot.mailPlate, "—", Color3.fromRGB(110, 75, 45))
	plot.prompt.ActionText = "Alimentar ovo"
end

function PlotService.TeleportHome(player)
	local plot = playerPlot[player]
	local character = player.Character
	if plot and character and character.PrimaryPart then
		character:PivotTo(plot.spawnCF)
	end
end

-- posições úteis para efeitos (ninho / chocadeira)
function PlotService.NestPosition(player, i)
	local plot = playerPlot[player]
	local N = plot and plot.nests and plot.nests[tonumber(i) or 1]
	return N and N.egg.Position or nil
end

-- atualização leve (a cada segundo): só os letreiros/ovos dos ninhos
function PlotService.RefreshNests(player)
	local plot = playerPlot[player]
	local data = S.Data.Get(player)
	if plot and data then
		local ok, err = pcall(refreshNest, plot, data)
		if not ok then
			warn("[PlotService] ninhos:", err)
		end
	end
end

-- jogador dentro do próprio cercado (piso dos pets + faixa das chocadeiras)
function PlotService.InPen(player)
	local plot = playerPlot[player]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local f = plot and plot.penFloor
	if not root or not f then
		return false
	end
	local o = f.CFrame:PointToObjectSpace(root.Position)
	local hx, hz = f.Size.X / 2 + 2, f.Size.Z / 2
	return math.abs(o.X) <= hx and o.Z >= -hz - 14 and o.Z <= hz + 2 and math.abs(o.Y) < 20
end

-- ponto do chão do cercado onde o jogador está (x, z relativos ao PenFloor), ou nil fora dele
function PlotService.PenSpot(player)
	local plot = playerPlot[player]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local f = plot and plot.penFloor
	if not root or not f or not PlotService.InPen(player) then
		return nil
	end
	-- um pouco à frente do jogador
	local p = root.Position + root.CFrame.LookVector * 3
	local o = plot.penOrigin:PointToObjectSpace(p)
	local hx = f.Size.X / 2 - 3
	return math.clamp(o.X, -hx, hx), math.clamp(o.Z, 4, (plot.penLength or 30) - 3)
end

-- ponto clicado (mundo) -> posição no chão do cercado do jogador; nil se fora dele
function PlotService.PenSpotAt(player, worldX, worldZ)
	local plot = playerPlot[player]
	local f = plot and plot.penFloor
	worldX, worldZ = tonumber(worldX), tonumber(worldZ)
	if not f or not worldX or not worldZ then
		return nil
	end
	local o = plot.penOrigin:PointToObjectSpace(Vector3.new(worldX, plot.penOrigin.Position.Y, worldZ))
	if o.X ~= o.X or o.Z ~= o.Z then
		return nil -- "nan"/"inf" vindos do cliente passariam pelas comparações abaixo
	end
	local hx = f.Size.X / 2
	local len = plot.penLength or 30
	if math.abs(o.X) > hx + 1 or o.Z < 0 or o.Z > len + 1 then
		return nil
	end
	return math.clamp(o.X, -hx + 2, hx - 2), math.clamp(o.Z, 2.5, len - 2)
end

-- chocadeira liberada e vazia mais perto do jogador (até maxDist)
function PlotService.NearestIncubator(player, maxDist)
	local plot = playerPlot[player]
	local data = S.Data.Get(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not plot or not data or not root or not plot.incubators then
		return nil
	end
	local best, bestD = nil, maxDist or 14
	for slot, inc in pairs(plot.incubators) do
		if slot <= unlockedSlots(data) and not incubatorEntry(data, slot) then
			local d = (inc.egg.Position - root.Position).Magnitude
			if d < bestD then
				best, bestD = slot, d
			end
		end
	end
	return best
end

function PlotService.IncubatorPosition(player, slot)
	local plot = playerPlot[player]
	local inc = plot and plot.incubators and plot.incubators[tonumber(slot) or 0]
	return inc and inc.egg.Position or nil
end

function PlotService.Refresh(player)
	local plot = playerPlot[player]
	local data = S.Data.Get(player)
	if not plot or not data then
		return
	end
	for _, step in ipairs({ refreshNest, refreshIncubators, refreshPenPets, refreshStump, refreshTreadmill }) do
		local ok, err = pcall(step, plot, data)
		if not ok then
			warn("[PlotService] refresh falhou:", err)
		end
	end
end

-- põe o ovo do ninho de volta no lugar (em pé, apoiado no pedestal)
local function restNestEgg(egg)
	egg.CFrame = CFrame.new(egg.Position.X, egg:GetAttribute("BaseY") + egg.Size.Y / 2, egg.Position.Z)
end

-- treme o ovo e solta partículas
local function shakeAndBurst(player, plot, egg, burst, amount)
	local base = egg.CFrame
	for i = 1, 8 do
		egg.CFrame = base * CFrame.Angles(0, 0, math.rad((i % 2 == 0 and 1 or -1) * 10))
		task.wait(0.06)
	end
	restNestEgg(egg) -- (o tamanho pode ter mudado num Sync durante a animação)
	if playerPlot[player] ~= plot then
		return -- o jogador saiu durante a animação; Release já arrumou o resto
	end
	burst:Emit(amount)
	PlotService.Refresh(player)
end

-- Animação de chocar: com slot = na chocadeira; sem slot = no ovo do ninho
function PlotService.PlayHatch(player, slot)
	local plot = playerPlot[player]
	if not plot then
		return
	end
	local g = slot and plot.groundEggs and plot.groundEggs[tonumber(slot) or 0]
	if g then
		-- balança forte, explode e some (o pet vai para a mochila)
		g.hatching = true
		task.spawn(function()
			local half = g.anchor.Size.Y / 2
			for i = 1, 10 do
				local a = math.rad(((i % 2 == 0) and 1 or -1) * (10 + i * 2))
				g.anchor.CFrame = g.pivot * CFrame.Angles(0, 0, a) * CFrame.new(0, half, 0)
				task.wait(0.07)
			end
			g.burst:Emit(60)
			for _, d in ipairs(g.model:GetDescendants()) do
				if d:IsA("BasePart") and d ~= g.anchor then
					d.Transparency = 1
				elseif d:IsA("BillboardGui") or d:IsA("ProximityPrompt") then
					d.Enabled = false
				end
			end
			task.wait(1)
			g.model:Destroy()
			if plot.groundEggs[tonumber(slot)] == g then
				plot.groundEggs[tonumber(slot)] = nil
			end
			if playerPlot[player] == plot then
				PlotService.Refresh(player)
			end
		end)
		return
	end
	task.spawn(shakeAndBurst, player, plot, plot.egg, plot.burst, 40)
end

-- Ovo recolhido do ninho: ele "pula", solta partículas e volta pequeno (ovo novo)
function PlotService.PlayCollect(player, i)
	local plot0 = playerPlot[player]
	local plot = plot0 and plot0.nests and plot0.nests[tonumber(i) or 1]
	if not plot then
		return
	end
	local egg = plot.egg
	plot.burst:Emit(50)
	local up = TweenService:Create(egg, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = egg.CFrame + Vector3.new(0, 5, 0), Transparency = 1 })
	up:Play()
	up.Completed:Wait()
	local visible = plot.eggVisual and 1 or 0
	if playerPlot[player] ~= plot0 then
		-- saiu no meio do pulo: o ovo desce, e continua escondido se o ninho foi trancado
		restNestEgg(egg)
		egg.Transparency = plot.locked and 1 or visible
		return
	end
	if not plot.eggVisual then
		egg.Size = EGG_MIN
	end
	restNestEgg(egg)
	TweenService:Create(egg, TweenInfo.new(0.3), { Transparency = visible }):Play()
	PlotService.Refresh(player)
end

function PlotService.Init(services)
	S = services
	local folder = workspace:FindFirstChild("Plots") or Instance.new("Folder")
	folder.Name = "Plots"
	folder.Parent = workspace
	for i, position in ipairs(Config.PlotPositions) do
		local plot = buildPlot(i, position)
		table.insert(plots, plot)
		pcall(refreshIncubators, plot, nil)
		pcall(refreshNest, plot, nil)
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

	-- contagem regressiva das chocadeiras (1x por segundo)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, plot in ipairs(plots) do
				local owner = plot.owner
				local data = owner and S.Data.Get(owner)
				if data then
					local ok, err = pcall(refreshIncubators, plot, data)
					if not ok then
						warn("[PlotService] chocadeiras:", err)
					end
				end
			end
		end
	end)

	-- pets passeando nos cercados
	task.spawn(function()
		while true do
			task.wait(0.25)
			local now = os.clock()
			for _, plot in ipairs(plots) do
				if plot.owner and next(plot.penPets) then
					wanderStep(plot, now)
				end
			end
		end
	end)
end

return PlotService
