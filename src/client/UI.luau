--!nocheck
-- Interface do jogador no estilo "simulador": dinheiro no canto inferior esquerdo,
-- menu à esquerda, presente/renascer à direita, instrução no topo, barra do ovo embaixo,
-- janelas de loja, pets, índice e renascer, e a animação de chocar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local Widgets = require(script.Parent.Widgets)

local new = Widgets.new
local corner = Widgets.corner
local border = Widgets.border
local label = Widgets.label
local button = Widgets.button

local player = Players.LocalPlayer

local UI = {}

local GREEN = Color3.fromRGB(70, 210, 80)
local RED = Color3.fromRGB(235, 70, 70)
local GRAY = Color3.fromRGB(150, 155, 170)
local ORANGE = Color3.fromRGB(255, 150, 30)
local BLUE = Color3.fromRGB(60, 150, 255)
local PINK = Color3.fromRGB(255, 90, 170)
local PURPLE = Color3.fromRGB(160, 80, 255)
local PANEL_BG = Color3.fromRGB(236, 242, 255)
local WELL_BG = Color3.fromRGB(205, 220, 248)
local MONEY_GREEN = Color3.fromRGB(110, 255, 90)
local GOLD = Color3.fromRGB(255, 220, 70)
local DARK = Widgets.DARK

local data = nil
local gui
local uiScale
local refs = {}
local eggPetKeys -- definida mais abaixo (Pets de um ovo)
local currentPanel = nil
local panels = {}
local shopTab = "Axes"
local deleteMode = false
local giftReadyAt = 0
local isTouch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
local inBase = false -- dentro do próprio terreno

----------------------------------------------------------------------
-- Força e treino (tudo protegido contra nil: funciona antes/depois do servidor novo)
----------------------------------------------------------------------
local function getStrength()
	return player:GetAttribute("Strength") or (data and data.Strength) or 0
end

local function trainLevels()
	return Config.Training and Config.Training.levels
end

local function getTrainLevel()
	return player:GetAttribute("TrainLevel") or (data and data.TrainLevel) or 1
end

local function levelGain(lvl)
	if type(lvl) == "number" then
		return lvl
	end
	return type(lvl) == "table" and (lvl.gain or lvl.strength or lvl[1]) or nil
end

-- Força por golpe: o servidor já manda com machado/renascimento/pets aplicados.
local function trainGain()
	if data and data.TrainGain then
		return data.TrainGain
	end
	local levels = trainLevels()
	return levels and levelGain(levels[getTrainLevel()]) or nil
end

----------------------------------------------------------------------
-- Trilhas de melhoria GRÁTIS (treino do machado e esteira): mesmo formato,
-- progresso / meta; quando enche, o próximo nível é de graça.
----------------------------------------------------------------------
local TRACKS = {
	train = {
		level = "TrainLevel",
		progress = "TrainProgress",
		need = "TrainNeed",
		max = "TrainMaxLevel",
		gain = "TrainGain",
		cost = "TrainNextCost",
		action = "UpgradeTraining",
		config = function()
			return Config.Training
		end,
	},
	tread = {
		level = "TreadLevel",
		progress = "TreadProgress",
		need = "TreadNeed",
		max = "TreadMaxLevel",
		gain = "TreadGain",
		cost = "TreadNextCost",
		action = "UpgradeTreadmill",
		config = function()
			return Config.Treadmill
		end,
	},
}

local function stat(key)
	local v = player:GetAttribute(key)
	if v == nil and data then
		v = data[key]
	end
	return v
end

local function trackLevels(t)
	local cfg = t.config()
	return type(cfg) == "table" and type(cfg.levels) == "table" and cfg.levels or nil
end

local function trackLevel(t)
	local v = stat(t.level)
	return type(v) == "number" and v or 1
end

local function trackMaxLevel(t)
	if data and type(data[t.max]) == "number" then
		return data[t.max]
	end
	local levels = trackLevels(t)
	return levels and #levels or nil
end

-- Meta do nível atual (nil = máximo ou desconhecido). Atributo 0/nil no máximo.
local function trackNeed(t)
	local a = player:GetAttribute(t.need)
	if type(a) == "number" then
		return a > 0 and a or nil
	end
	if data and type(data[t.need]) == "number" then
		return data[t.need] > 0 and data[t.need] or nil
	end
	local levels = trackLevels(t)
	local lvl = levels and levels[trackLevel(t)]
	return type(lvl) == "table" and lvl.need or nil
end

local function trackGain(t)
	if data and type(data[t.gain]) == "number" then
		return data[t.gain]
	end
	local levels = trackLevels(t)
	return levels and levelGain(levels[trackLevel(t)]) or nil
end

-- Preço (moedas) de um nível (tabela de Config); nil se não tiver preço.
local function levelCost(lvl)
	return type(lvl) == "table" and type(lvl.cost) == "number" and lvl.cost or nil
end

-- Preço do PRÓXIMO nível: snapshot (TrainNextCost/TreadNextCost) ou Config.levels[nível+1].cost.
local function trackCost(t)
	-- atributo TrainNextCost/TreadNextCost: 0 = nível máximo
	local a = player:GetAttribute(t.cost)
	if type(a) == "number" then
		return a > 0 and a or nil
	end
	if data and type(data[t.cost]) == "number" then
		return data[t.cost]
	end
	local levels = trackLevels(t)
	return levels and levelCost(levels[trackLevel(t) + 1]) or nil
end

local function getCoins()
	return player:GetAttribute("Coins") or (data and data.Coins) or 0
end

-- Estado completo: nível, progresso, meta, no máximo?, pronto para melhorar?, conhecido?
-- Melhorias agora custam MOEDAS (cost); sem preço conhecido cai no modo antigo (barra grátis).
local function trackState(t)
	local level = trackLevel(t)
	local progress = stat(t.progress)
	progress = type(progress) == "number" and progress or 0
	local cost = trackCost(t)
	local need = cost == nil and trackNeed(t) or nil
	local maxLevel = trackMaxLevel(t)
	local known = cost ~= nil or need ~= nil or maxLevel ~= nil or stat(t.level) ~= nil
	local maxed = cost == nil and need == nil and maxLevel ~= nil and level >= maxLevel
	local ready
	if cost then
		ready = getCoins() >= cost
	else
		ready = need ~= nil and progress >= need
	end
	return { level = level, progress = progress, need = need, cost = cost, maxed = maxed, ready = ready, known = known }
end

local function getSpeed()
	local v = stat("Speed")
	return type(v) == "number" and v or 0
end

local function getWalkBase()
	local v = stat("WalkBase")
	if type(v) == "number" then
		return v
	end
	if type(Config.WalkSpeedFor) == "function" then
		local ok, r = pcall(Config.WalkSpeedFor, getSpeed())
		if ok and type(r) == "number" then
			return r
		end
	end
	return 10
end

local function sprintBonus()
	return type(Config.SprintBonus) == "number" and Config.SprintBonus or 0
end

local function roundSpeed(x)
	return tostring(math.floor(x + 0.5))
end

local function zoneStrength(i)
	local list = (data and data.ZoneStrength) or Config.ZoneStrength
	if list and list[i] then
		return list[i]
	end
	local zone = Config.Zones[i]
	return zone and zone.strength or nil
end

-- Velocidade pedida para a zona i (Config.ZoneSpeed / snapshot ZoneSpeed); nil = sem exigência
local function zoneSpeed(i)
	local list = (data and type(data.ZoneSpeed) == "table" and data.ZoneSpeed) or Config.ZoneSpeed
	if type(list) == "table" and type(list[i]) == "number" then
		return list[i]
	end
	return nil
end

local function hasZoneStrength()
	return zoneStrength(1) ~= nil
end

-- Zona liberada = Força >= ZoneStrength[i] E Velocidade >= ZoneSpeed[i] (nunca moedas)
local function zoneUnlocked(i, strength, speed)
	local req = zoneStrength(i)
	if req then
		local sreq = zoneSpeed(i) or 0
		return (strength or getStrength()) >= req and (speed or getSpeed()) >= sreq
	end
	return data ~= nil and data.Zones ~= nil and data.Zones[tostring(i)] == true
end

-- Primeira zona ainda trancada (índice, força pedida, velocidade pedida) ou nil.
local function nextLockedZone(strength, speed)
	strength = strength or getStrength()
	speed = speed or getSpeed()
	for i in ipairs(Config.Zones) do
		local req = zoneStrength(i)
		local sreq = zoneSpeed(i) or 0
		if req and (strength < req or speed < sreq) then
			return i, req, sreq
		end
	end
	return nil
end

local function unlockedCount(strength, speed)
	local n = 0
	for i in ipairs(Config.Zones) do
		if zoneUnlocked(i, strength, speed) then
			n += 1
		end
	end
	return n
end

----------------------------------------------------------------------
-- Ovo no ninho (níveis de raridade), mochila de ovos e chocadeiras.
-- Tudo protegido contra nil: o servidor pode ainda não mandar estes campos.
----------------------------------------------------------------------
local function eggDefOf(key)
	if key == nil then
		return Config.Eggs[1]
	end
	return Config.Eggs[tonumber(key) or key] or Config.Eggs[1]
end

local function eggTiers()
	return type(Config.EggTiers) == "table" and Config.EggTiers or nil
end

local function tierDef(tier)
	local tiers = eggTiers()
	local def = tiers and tiers[tonumber(tier) or 0]
	return type(def) == "table" and def or nil
end

local function tierName(tier)
	local def = tierDef(tier)
	return (def and def.name) or ("Nível " .. tostring(tier or 1))
end

local TIER_FALLBACK = {
	Color3.fromRGB(215, 220, 225),
	Color3.fromRGB(110, 220, 90),
	Color3.fromRGB(70, 150, 255),
	Color3.fromRGB(175, 80, 255),
	Color3.fromRGB(255, 190, 40),
	Color3.fromRGB(255, 60, 130),
	Color3.fromRGB(255, 245, 150),
	Color3.fromRGB(80, 240, 255),
}
local function tierColor(tier)
	local def = tierDef(tier)
	if def and typeof(def.color) == "Color3" then
		return def.color
	end
	return TIER_FALLBACK[math.clamp(tonumber(tier) or 1, 1, #TIER_FALLBACK)]
end

-- Raridades (9): aceita nome ("Raro") ou índice (3); Config.Rarities pode ser mapa por nome ou lista.
local RARITY_FALLBACK = {
	{ name = "Comum", color = Color3.fromRGB(215, 220, 225) },
	{ name = "Incomum", color = Color3.fromRGB(110, 230, 90) },
	{ name = "Raro", color = Color3.fromRGB(70, 200, 255) },
	{ name = "Épico", color = Color3.fromRGB(215, 90, 255) },
	{ name = "Lendário", color = Color3.fromRGB(255, 200, 40) },
	{ name = "Mítico", color = Color3.fromRGB(255, 80, 110) },
	{ name = "Secreto", color = Color3.fromRGB(255, 120, 200) },
	{ name = "Supremo", color = Color3.fromRGB(170, 255, 60) },
	{ name = "Celestial", color = Color3.fromRGB(140, 170, 255) },
}
local function rarityDef(r)
	local R = type(Config.Rarities) == "table" and Config.Rarities or {}
	local def = r ~= nil and R[r] or nil
	if type(def) == "table" then
		return def
	end
	local n = tonumber(r)
	if n then
		local name = type(Config.RarityOrder) == "table" and Config.RarityOrder[n] or nil
		if name and type(R[name]) == "table" then
			return R[name]
		end
	elseif type(r) == "string" then
		for _, d in pairs(R) do
			if type(d) == "table" and d.name == r then
				return d
			end
		end
	end
	return nil
end
local function rarityRank(r)
	local def = rarityDef(r)
	if def and tonumber(def.rank) then
		return tonumber(def.rank)
	end
	if tonumber(r) then
		return tonumber(r)
	end
	for i, f in ipairs(RARITY_FALLBACK) do
		if f.name == r then
			return i
		end
	end
	if type(Config.RarityOrder) == "table" then
		for i, name in ipairs(Config.RarityOrder) do
			if name == r then
				return i
			end
		end
	end
	return 99
end
local function rarityName(r)
	if type(r) == "string" then
		return r
	end
	local def = rarityDef(r)
	if def and type(def.name) == "string" then
		return def.name
	end
	local f = RARITY_FALLBACK[tonumber(r) or 0]
	return f and f.name or tostring(r or "?")
end
local function rarityColor(r)
	local def = rarityDef(r)
	if def and typeof(def.color) == "Color3" then
		return def.color
	end
	local f = RARITY_FALLBACK[rarityRank(r)]
	return f and f.color or Color3.new(1, 1, 1)
end

-- Estado do ovo no ninho (níveis 1..25 com XP; o ovo também farma XP sozinho).
-- { egg, eggDef, level, maxLevel, xp, need, xpPerSec, odds, nestLevel, nestMaxLevel, nestNextCost, nextXpPerSec, at }
-- Aceita o formato antigo (points/tier) como reserva.
local nestSnapAt = os.clock()
local focusNest = 1 -- ninho que o painel do ovo está mostrando
-- porcentagem que mostra chances bem pequenas (0.00020%)
local function pctFine(p)
	p = tonumber(p) or 0
	if p >= 1 or p <= 0 then
		return Format.Percent(p)
	end
	local d = math.clamp(math.ceil(-math.log10(p)) + 1, 2, 6)
	local str = string.format("%." .. d .. "f", p):gsub("0+$", ""):gsub("%.$", "")
	return str .. "%"
end
local function levelColor(level, maxLevel)
	return rarityColor(math.clamp(math.ceil((tonumber(level) or 1) / math.max(1, tonumber(maxLevel) or 25) * 9), 1, 9))
end
local function nestState()
	local n = data and data.NestEgg
	if type(n) ~= "table" then
		return nil
	end
	local level = tonumber(n.level)
	local xp, need = tonumber(n.xp), tonumber(n.need)
	if level == nil then
		-- servidor antigo: pontos/tier
		local points = tonumber(n.points) or 0
		level = tonumber(n.tier) or 1
		local tiers = eggTiers()
		local cur = tiers and tiers[level]
		local curPoints = type(cur) == "table" and tonumber(cur.points) or 0
		local nextPoints = tonumber(n.nextTierPoints) or (tiers and type(tiers[level + 1]) == "table" and tonumber(tiers[level + 1].points)) or nil
		xp = points - curPoints
		need = nextPoints and (nextPoints - curPoints) or nil
	end
	return {
		egg = n.egg,
		eggDef = eggDefOf(n.egg),
		level = level,
		maxLevel = tonumber(n.maxLevel) or 25,
		xp = math.max(0, xp or 0),
		need = need,
		xpPerSec = tonumber(n.xpPerSec) or 0,
		odds = n.odds,
		nestLevel = tonumber(n.nestLevel),
		nestMaxLevel = tonumber(n.nestMaxLevel),
		nestNextCost = tonumber(n.nestNextCost),
		nextXpPerSec = tonumber(n.nextXpPerSec),
		at = nestSnapAt,
		-- compatibilidade com o código antigo
		tier = level,
		luck = tonumber(n.luck) or 0,
	}
end

-- XP mostrado agora: soma o XP/s desde o último snapshot (o servidor manda o valor real a cada atualização)
local function nestXpNow(st)
	local xp = st.xp + st.xpPerSec * math.max(0, os.clock() - st.at)
	if st.need and st.need > 0 then
		xp = math.min(xp, st.need)
	end
	return xp
end

local function nestIsMax(st)
	return st.need == nil or st.need <= 0 or st.level >= st.maxLevel
end

-- Chances do ovo por raridade, em % (soma 100), da mais comum para a mais rara.
local function eggOdds(eggKey, tier, luck, fallback)
	local raw = nil
	if type(fallback) == "table" and next(fallback) ~= nil then
		raw = fallback
	end
	if not raw and type(Config.EggOdds) == "function" then
		local ok, r = pcall(Config.EggOdds, eggKey, tier, luck)
		if ok and type(r) == "table" then
			raw = r
		end
	end
	if not raw and type(fallback) == "table" then
		raw = fallback
	end
	if not raw and data and type(data.EggOdds) == "table" then
		raw = data.EggOdds
	end
	local list = {}
	if raw then
		for k, entry in pairs(raw) do
			if type(entry) == "table" then
				local rarity = entry.rarity or entry.name or entry[1]
				local chance = tonumber(entry.chance or entry[2])
				if rarity and chance then
					table.insert(list, { rarity = rarity, chance = chance, pet = entry.pet or entry.key })
				end
			elseif type(k) == "string" and tonumber(entry) then
				table.insert(list, { rarity = k, chance = tonumber(entry) })
			end
		end
	end
	if #list == 0 then
		-- reserva: chances base dos pets do ovo, somadas por raridade
		local egg = eggDefOf(eggKey)
		local by = {}
		for _, e in ipairs(egg.pets or {}) do
			local def = Config.Pets[e[1]]
			if def then
				by[def.rarity] = (by[def.rarity] or 0) + e[2]
			end
		end
		for rarity, chance in pairs(by) do
			table.insert(list, { rarity = rarity, chance = chance })
		end
	end
	local total = 0
	for _, e in ipairs(list) do
		total += e.chance
	end
	for _, e in ipairs(list) do
		e.chance = total > 0 and e.chance / total * 100 or 0
	end
	table.sort(list, function(a, b)
		local ra, rb = rarityRank(a.rarity), rarityRank(b.rarity)
		if ra ~= rb then
			return ra < rb
		end
		return a.chance > b.chance
	end)
	return list
end

local function eggInv()
	return (data and type(data.EggInv) == "table") and data.EggInv or {}
end

-- Chocadeiras: [slot] = { ..., readyAt = os.clock() em que termina }
local incubators = {}
local function readIncubators()
	incubators = {}
	if not data or type(data.Incubators) ~= "table" then
		return
	end
	for k, inc in pairs(data.Incubators) do
		-- lista { slot = n, remaining = s, ... } ou mapa [slot] = {...}
		local slot = type(inc) == "table" and tonumber(inc.slot) or tonumber(k)
		if slot and type(inc) == "table" then
			local remaining = tonumber(inc.remaining or inc.left or inc.timeLeft or inc.Remaining)
			if remaining == nil and tonumber(inc.startedAt) and tonumber(inc.duration) then
				remaining = inc.startedAt + inc.duration - os.time()
			end
			incubators[slot] = {
				egg = inc.egg,
				level = inc.level,
				duration = tonumber(inc.duration),
				tier = inc.tier,
				readyAt = os.clock() + math.max(0, remaining or 0),
			}
		end
	end
end

local function penSlots()
	if data and type(data.PenSlots) == "number" then
		return data.PenSlots
	end
	local pen = Config.Pen
	local lvl = pen and pen.levels and pen.levels[(data and data.PenLevel) or 1]
	return type(lvl) == "table" and lvl.slots or 0
end

local function anyIncubatorReady()
	for _, inc in pairs(incubators) do
		if os.clock() >= inc.readyAt then
			return true
		end
	end
	return false
end

local function freeIncubators()
	local free = 0
	for slot = 1, penSlots() do
		if not incubators[slot] then
			free += 1
		end
	end
	return free
end

----------------------------------------------------------------------
-- Ações
----------------------------------------------------------------------
local busy = false
local function action(name, ...)
	local args = table.pack(...)
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		pcall(function()
			Remotes.Action:InvokeServer(name, table.unpack(args, 1, args.n))
		end)
		busy = false
	end)
end

----------------------------------------------------------------------
-- Notificações
----------------------------------------------------------------------
function UI.Toast(text, color)
	if not refs.toasts then
		return
	end
	local toast = label({
		Size = UDim2.new(1, 0, 0, 32),
		Text = text,
		TextColor3 = color or Color3.new(1, 1, 1),
		TextTransparency = 1,
		StrokeThickness = 3,
		Parent = refs.toasts,
	})
	local stroke = toast:FindFirstChildOfClass("UIStroke")
	stroke.Transparency = 1
	TweenService:Create(toast, TweenInfo.new(0.2), { TextTransparency = 0 }):Play()
	TweenService:Create(stroke, TweenInfo.new(0.2), { Transparency = 0 }):Play()
	local pop = new("UIScale", { Scale = 0.6, Parent = toast })
	TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(3.2, function()
		-- o toast pode já ter sido removido (limite de 5 na tela)
		if not toast.Parent then
			return
		end
		local t = TweenService:Create(toast, TweenInfo.new(0.4), { TextTransparency = 1 })
		t:Play()
		TweenService:Create(stroke, TweenInfo.new(0.4), { Transparency = 1 }):Play()
		t.Completed:Wait()
		toast:Destroy()
	end)
	local children = {}
	for _, c in ipairs(refs.toasts:GetChildren()) do
		if c:IsA("TextLabel") then
			table.insert(children, c)
		end
	end
	if #children > 4 then
		children[1]:Destroy()
	end
end

function UI.CoinPopup(amount)
	if not refs.money then
		return
	end
	local popup = label({
		Size = UDim2.fromOffset(200, 38),
		Position = UDim2.fromOffset(150 + math.random(0, 90), 4),
		AnchorPoint = Vector2.new(0.5, 1),
		Text = "+$" .. Format.Short(amount),
		TextColor3 = MONEY_GREEN,
		StrokeThickness = 3,
		ZIndex = 3,
		Parent = refs.money,
	})
	local stroke = popup:FindFirstChildOfClass("UIStroke")
	local info = TweenInfo.new(1.1, Enum.EasingStyle.Quad)
	local t = TweenService:Create(popup, info, { Position = popup.Position - UDim2.fromOffset(0, 60), TextTransparency = 1 })
	t:Play()
	TweenService:Create(stroke, info, { Transparency = 1 }):Play()
	t.Completed:Connect(function()
		popup:Destroy()
	end)
	-- "pulo" do contador
	local scale = refs.coinRow and refs.coinRow:FindFirstChild("Bounce")
	if scale then
		scale.Scale = 1.15
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
end

----------------------------------------------------------------------
-- Painéis
----------------------------------------------------------------------
local function well(parent, props)
	return new("Frame", {
		Name = props.Name or "Well",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position or UDim2.new(),
		BackgroundColor3 = WELL_BG,
		Parent = parent,
	}, { corner(16), border(3, Color3.fromRGB(150, 170, 215)) })
end

local function makePanel(name, title, color)
	local frame = new("Frame", {
		Name = name,
		Size = UDim2.fromOffset(680, 450),
		Position = UDim2.fromScale(0.5, 0.53),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = PANEL_BG,
		Visible = false,
		ZIndex = 5,
		Parent = gui,
	}, { corner(22), border(5) })
	-- cabeçalho colorido: um quadro maior recortado, para só os cantos de cima ficarem arredondados
	local header = new("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 66),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = frame,
	})
	new("Frame", {
		Name = "Fill",
		Size = UDim2.new(1, 0, 1, 30),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = header,
	}, { corner(22), new("UIGradient", { Color = Widgets.shade(color), Rotation = 90 }) })
	new("Frame", {
		Name = "Line",
		Size = UDim2.new(1, 0, 0, 4),
		Position = UDim2.new(0, 0, 1, -4),
		BackgroundColor3 = DARK,
		BorderSizePixel = 0,
		Parent = header,
	})
	label({
		Name = "Title",
		Size = UDim2.new(1, -110, 0, 48),
		Position = UDim2.fromOffset(20, 7),
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 3.5,
		Parent = header,
	})
	local close = button({
		Name = "Close",
		Text = "X",
		Color = RED,
		Radius = 10,
		Size = UDim2.fromOffset(52, 52),
		Position = UDim2.new(1, -9, 0, 6),
		AnchorPoint = Vector2.new(1, 0),
		ZIndex = 3,
		Parent = frame,
	})
	close.MouseButton1Click:Connect(function()
		UI.Close()
	end)
	local body = new("Frame", {
		Name = "Body",
		Size = UDim2.new(1, -28, 1, -84),
		Position = UDim2.fromOffset(14, 74),
		BackgroundTransparency = 1,
		Parent = frame,
	})
	panels[name] = { frame = frame, body = body, header = header }
	return panels[name]
end

local function scroller(parent, props)
	local s = new("ScrollingFrame", {
		Name = "List",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position or UDim2.new(),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 10,
		ScrollBarImageColor3 = Color3.fromRGB(90, 110, 160),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = parent,
	})
	return s
end

local function clear(container)
	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

----------------------------------------------------------------------
-- Loja
----------------------------------------------------------------------
-- isInfo = true: no lugar do botão aparece só uma etiqueta (sem clique).
-- extra = { text, color }: terceira linha pequena (a linha fica mais alta).
local function shopRow(list, order, swatch, title, subtitle, buttonText, buttonColor, onClick, isInfo, extra)
	local row = new("Frame", {
		Size = UDim2.new(1, -14, 0, extra and 106 or 84),
		BackgroundColor3 = Color3.new(1, 1, 1),
		LayoutOrder = order,
		Parent = list,
	}, { corner(16), border(3.5), Widgets.gradient(Color3.new(1, 1, 1), Color3.fromRGB(222, 232, 250)) })
	local icon = new("Frame", {
		Size = UDim2.fromOffset(64, 64),
		Position = UDim2.fromOffset(10, 10),
		BackgroundColor3 = swatch.color or Color3.new(1, 1, 1),
		Parent = row,
	}, { corner(14), border(3) })
	if swatch.egg then
		icon.BackgroundColor3 = Color3.fromRGB(190, 220, 255)
		Widgets.eggViewport(swatch.egg, { Parent = icon })
	elseif swatch.pet then
		Widgets.petViewport(swatch.pet, { Parent = icon })
	elseif swatch.emoji then
		label({ Size = UDim2.fromScale(0.85, 0.85), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Text = swatch.emoji, StrokeThickness = 0, Parent = icon })
	end
	label({
		Size = UDim2.new(1, -280, 0, 34),
		Position = UDim2.fromOffset(86, 9),
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 3,
		Parent = row,
	})
	label({
		Size = UDim2.new(1, -280, 0, 24),
		Position = UDim2.fromOffset(86, 47),
		Text = subtitle,
		TextColor3 = GOLD,
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 2.5,
		Parent = row,
	})
	if extra then
		label({
			Size = UDim2.new(1, -280, 0, 22),
			Position = UDim2.fromOffset(86, 75),
			Text = extra[1],
			TextColor3 = extra[2] or Color3.new(1, 1, 1),
			TextXAlignment = Enum.TextXAlignment.Left,
			StrokeThickness = 2.5,
			Parent = row,
		})
	end
	if isInfo then
		local pill = Widgets.pill({ Text = buttonText, Color = buttonColor, Size = UDim2.fromOffset(172, 52), Position = UDim2.new(1, -12, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = row })
		return row, pill
	end
	local b = button({ Text = buttonText, Color = buttonColor, Size = UDim2.fromOffset(172, 58), Position = UDim2.new(1, -12, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = row })
	if onClick then
		b.MouseButton1Click:Connect(onClick)
	else
		b.AutoButtonColor = false
	end
	return row, b
end

local function buildShop()
	local panel = panels.Shop
	local list = panel.list
	clear(list)
	panel.prices = {}
	for name, tab in pairs(panel.tabs) do
		Widgets.setButtonColor(tab, name == shopTab and ORANGE or GRAY)
	end
	if not data then
		return
	end
	local coins = player:GetAttribute("Coins") or data.Coins
	if shopTab == "Axes" then
		for i, axe in ipairs(Config.Axes) do
			local text, color, click
			if i <= data.Axe then
				text, color = (i == data.Axe) and "Equipado" or "✔ Tem", GRAY
			elseif i == data.Axe + 1 then
				text = "$" .. Format.Short(axe.price)
				color = coins >= axe.price and GREEN or RED
				click = function()
					action("BuyAxe", i)
				end
			else
				text, color = "🔒", GRAY
			end
			local subtitle = "Dano: " .. Format.Short(axe.damage) .. " por golpe"
			local trainMult = Config.AxeTrainMult and Config.AxeTrainMult[i]
			if trainMult then
				subtitle ..= " • Treino x" .. tostring(trainMult)
			end
			local _, b = shopRow(list, i, { color = axe.color, emoji = "🪓" }, axe.name, subtitle, text, color, click)
			if i == data.Axe + 1 then
				table.insert(panel.prices, { button = b, price = axe.price })
			end
		end
	elseif shopTab == "Eggs" then
		local owned = type(data.Eggs) == "table" and data.Eggs or {}
		local nestEggIndex = data.Egg
		if type(data.NestEgg) == "table" and data.NestEgg.egg ~= nil then
			nestEggIndex = tonumber(data.NestEgg.egg) or data.NestEgg.egg
		end
		for i, egg in ipairs(Config.Eggs) do
			local key = tostring(i)
			local text, color, click
			local buyable = false
			if owned[key] or i == 1 then
				-- o ovo muda de fase com a fruta dada no ninho (não se escolhe aqui)
				if nestEggIndex == i then
					text, color = "No ninho", GRAY
				else
					text, color = "🍎 Fruta da fase " .. i, GRAY
				end
			elseif type(data.NestEgg) == "table" then
				-- ovos não são mais comprados: liberam junto com a zona
				text, color = "🔒 " .. ((Config.Zones[i] and Config.Zones[i].name) or "Zona"), GRAY
			elseif owned[tostring(i - 1)] or i == 2 then
				buyable = true
				text = "$" .. Format.Short(egg.price)
				color = coins >= egg.price and GREEN or RED
				click = function()
					action("BuyEgg", i)
				end
			else
				text, color = "🔒", GRAY
			end
			local names = {}
			for _, key in ipairs(eggPetKeys(i)) do
				table.insert(names, Config.Pets[key].name)
			end
			local _, b = shopRow(list, i, { egg = egg }, egg.name, (type(data.NestEgg) == "table" and "" or ("Comida: " .. Format.Short(egg.growth or 0) .. " • ")) .. table.concat(names, ", "), text, color, click)
			if buyable then
				table.insert(panel.prices, { button = b, price = egg.price })
			end
		end
	elseif shopTab == "Paid" then
		-- Criaturas Celestiais pagas (gamepass): acompanham a maior zona liberada
		local owned = type(data.PaidPets) == "table" and data.PaidPets or {}
		local best = 1
		for i in ipairs(Config.Zones) do
			if type(data.Zones) == "table" and data.Zones[tostring(i)] then
				best = math.max(best, i)
			end
		end
		label({ Size = UDim2.new(1, -20, 0, 52), Text = ("✨ CRIATURAS CELESTIAIS: força de Celestial +%d%%, crescem com a sua melhor zona!"):format(math.floor((Config.PaidPetBonus - 1) * 100 + 0.5)), TextColor3 = Color3.fromRGB(120, 230, 255), TextWrapped = true, StrokeThickness = 3, LayoutOrder = 0, Parent = list })
		for i, pp in ipairs(Config.PaidPets) do
			local def = Config.Pets[Config.PaidPetKey(pp.key, best)]
			local text, color, click
			if owned[pp.key] then
				text, color = "✔ Tem", GRAY
			else
				text, color = "R$ " .. tostring(pp.price), GREEN
				click = function()
					action("BuyPaidPet", pp.key)
				end
			end
			local sub = ("Renda $%s/s • Poder x%s"):format(Format.Short(def.cps * (data.Mult or 1)), Format.Short(Config.Rarities.Celestial.power * (def.powerMult or 1)))
			local row = shopRow(list, i, { color = Color3.fromRGB(30, 20, 60), pet = def }, "✨ " .. pp.name, sub, text, color, click, nil, { "Exclusivo • não sai de ovo • não pode ser liberado", Color3.fromRGB(255, 170, 240) })
			local stroke = row:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = pp.color
			end
		end
	elseif shopTab == "Train" then
		-- Treino e esteira: os níveis (quanto ganha por golpe/tick) são comprados com moedas.
		local axeMult = (Config.AxeTrainMult and Config.AxeTrainMult[data.Axe]) or 1
		local order = 0
		local function header(text, color)
			order += 1
			label({ Size = UDim2.new(1, -20, 0, 34), Text = text, TextColor3 = color, StrokeThickness = 3, LayoutOrder = order, Parent = list })
		end
		local function section(t, titleFmt, swatch, describe)
			local levels = trackLevels(t)
			if not levels then
				order += 1
				label({ Size = UDim2.new(1, -20, 0, 30), Text = "Em breve!", TextColor3 = GOLD, StrokeThickness = 3, LayoutOrder = order, Parent = list })
				return
			end
			local st = trackState(t)
			local coins = getCoins()
			for i, lvl in ipairs(levels) do
				local text, color, click
				local price = (i == st.level + 1 and st.cost) or levelCost(lvl)
				local buyable = false
				if i < st.level then
					text, color = "✔ Tem", GRAY
				elseif i == st.level then
					text, color = "Atual", BLUE
				elseif i == st.level + 1 and price then
					buyable = true
					text = "$" .. Format.Short(price)
					color = coins >= price and GREEN or RED
					click = function()
						action(t.action)
					end
				elseif i == st.level + 1 and st.ready then
					text, color = "GRÁTIS!", GREEN -- servidor antigo (barra grátis)
				else
					text, color = "🔒", GRAY
				end
				local extra
				if i == st.level and st.maxed then
					extra = { "⭐ Nível máximo!", GOLD }
				elseif i > st.level + 1 and price then
					extra = { ("Preço: $%s (compre o nível anterior)"):format(Format.Short(price)), Color3.fromRGB(200, 225, 255) }
				elseif i == st.level and st.need then
					extra = { ("Progresso: %s / %s"):format(Format.Short(st.progress), Format.Short(st.need)), st.ready and GREEN or Color3.fromRGB(200, 225, 255) }
				end
				order += 1
				local _, b = shopRow(list, order, swatch, titleFmt:format(i), describe(levelGain(lvl) or 0), text, color, click, not click, extra)
				if buyable then
					table.insert(panel.prices, { button = b, price = price })
				end
			end
		end
		header("💪 TREINO DO MACHADO: golpeie o tronco!", Color3.fromRGB(255, 175, 60))
		section(TRACKS.train, "Treino Nível %d", { color = Color3.fromRGB(255, 190, 110), emoji = "💪" }, function(gain)
			local sub = ("+%s Força por golpe"):format(Format.Short(gain))
			if axeMult ~= 1 then
				sub ..= (" • com seu machado: +%s"):format(Format.Short(gain * axeMult))
			end
			return sub
		end)
		local tickSec = (Config.Treadmill and Config.Treadmill.tick) or 0.5
		header("⚡ ESTEIRA: corra para ganhar Velocidade!", Color3.fromRGB(120, 220, 255))
		section(TRACKS.tread, "Esteira Nível %d", { color = Color3.fromRGB(130, 200, 255), emoji = "🏃" }, function(gain)
			return ("+%s Velocidade a cada %ss correndo"):format(Format.Short(gain), tostring(tickSec))
		end)
	else
		-- Zonas: liberadas pela Força E pela Velocidade (só informação, sem compra)
		local strength = getStrength()
		local speed = getSpeed()
		local myMax = getWalkBase() + sprintBonus()
		panel.zoneCount = unlockedCount(strength, speed)
		for i, zone in ipairs(Config.Zones) do
			local req = zoneStrength(i)
			local sreq = zoneSpeed(i)
			local unlocked = zoneUnlocked(i, strength, speed)
			local text, color
			if unlocked then
				text, color = "✔ Liberada", GREEN
			else
				text, color = "🔒 Trancada", GRAY
			end
			local hp = (Config.ZoneTreeHP and Config.ZoneTreeHP[i]) or zone.treeHP
			local info = ("%s +%s • Vida: %s"):format(zone.fruit, Format.Short(zone.fruitValue), Format.Short(hp))
			local subtitle = info
			if req then
				local reqText = ("💪 %s %s"):format(Format.Short(req), strength >= req and "✔" or "🔒")
				if sreq then
					reqText ..= ("   ⚡ %s %s"):format(Format.Short(sreq), speed >= sreq and "✔" or "🔒")
				end
				subtitle = reqText .. " • " .. info
			end
			local extra
			local bossSpeed = Config.BossWalkSpeed and Config.BossWalkSpeed(i) or nil
			if type(bossSpeed) == "number" then
				if myMax < bossSpeed then
					extra = { ("👹 Chefe: vel. %s • Treine na esteira para fugir!"):format(roundSpeed(bossSpeed)), Color3.fromRGB(255, 140, 120) }
				else
					extra = { ("👹 Chefe: vel. %s • Você: vel. %s ✔"):format(roundSpeed(bossSpeed), roundSpeed(myMax)), Color3.fromRGB(170, 255, 160) }
				end
			end
			shopRow(list, i, { color = zone.ground, emoji = "🌲" }, zone.name, subtitle, text, color, nil, true, extra)
		end
	end
end

-- Só recolore os preços (verde/vermelho) quando as moedas mudam, sem recriar a lista
-- (recriar a cada segundo refazia todos os ViewportFrames dos ovos).
local function refreshShopPrices()
	local panel = panels.Shop
	if not panel or not panel.prices then
		return
	end
	local coins = player:GetAttribute("Coins") or (data and data.Coins) or 0
	for _, entry in ipairs(panel.prices) do
		Widgets.setButtonColor(entry.button, coins >= entry.price and GREEN or RED)
	end
end

local function createShop()
	local panel = makePanel("Shop", "🛒 Loja", GREEN)
	local tabs = {}
	local tabDefs = { { "Axes", "Machados", "🪓" }, { "Eggs", "Ovos", "🥚" }, { "Train", "Treino", "💪" }, { "Zones", "Zonas", "🌲" }, { "Paid", "Celestiais", "✨" } }
	for i, def in ipairs(tabDefs) do
		local tab = button({ Text = def[2], Icon = def[3], Color = GRAY, Size = UDim2.fromOffset(124, 46), Position = UDim2.fromOffset(4 + (i - 1) * 131, 0), Parent = panel.body })
		tab.MouseButton1Click:Connect(function()
			shopTab = def[1]
			buildShop()
		end)
		tabs[def[1]] = tab
	end
	panel.tabs = tabs
	local back = well(panel.body, { Size = UDim2.new(1, 0, 1, -56), Position = UDim2.fromOffset(0, 56) })
	local list = scroller(back, {})
	new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = list })
	new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = list })
	panel.list = list
	panel.build = buildShop
end

----------------------------------------------------------------------
-- Pets
----------------------------------------------------------------------
local function isEquipped(uid)
	for _, u in ipairs((data and data.Equipped) or {}) do
		if u == uid then
			return true
		end
	end
	return false
end

-- Servidor novo (cercado + 1 pet seguindo)? Senão usa o modo antigo de equipar vários.
local function penMode()
	return data ~= nil and (data.PetsInPen ~= nil or data.PenLevel ~= nil or data.Following ~= nil)
end

local function followingUid()
	local f = player:GetAttribute("Following")
	if f == nil and data then
		f = data.Following
	end
	if f == nil or f == "" or f == false then
		return nil
	end
	return f
end

local function isFollowing(uid)
	local f = followingUid()
	return f ~= nil and tostring(f) == tostring(uid)
end

local function inPenSet()
	local set = {}
	if data and type(data.PetsInPen) == "table" then
		for _, u in ipairs(data.PetsInPen) do
			set[tostring(u)] = true
		end
	end
	return set
end

local function penCap()
	if data and type(data.PenPetCap) == "number" then
		return data.PenPetCap
	end
	local pen = Config.Pen
	local lvl = pen and pen.levels and pen.levels[(data and data.PenLevel) or 1]
	return type(lvl) == "table" and lvl.pets or nil
end

-- Pet dourado (fusão de 3 iguais): o snapshot marca golden (ou g/gold)
-- Pets de um ovo (zona), da raridade mais comum à mais rara. Aceita egg.pets = {{key, peso}} ou pets com .egg/.zone.
local eggPetCache = {}
function eggPetKeys(eggIndex)
	if eggPetCache[eggIndex] then
		return eggPetCache[eggIndex]
	end
	local egg = Config.Eggs[eggIndex]
	local keys = {}
	if type(egg) == "table" and type(egg.pets) == "table" then
		for _, entry in ipairs(egg.pets) do
			local key = type(entry) == "table" and (entry[1] or entry.key) or entry
			if type(key) == "string" and Config.Pets[key] then
				table.insert(keys, key)
			end
		end
	end
	if #keys == 0 then
		for key, def in pairs(Config.Pets) do
			if type(def) == "table" and (tonumber(def.egg) or tonumber(def.zone)) == eggIndex then
				table.insert(keys, key)
			end
		end
	end
	table.sort(keys, function(a, b)
		local ra, rb = rarityRank(Config.Pets[a].rarity), rarityRank(Config.Pets[b].rarity)
		if ra ~= rb then
			return ra < rb
		end
		return a < b
	end)
	eggPetCache[eggIndex] = keys
	return keys
end

local function isGoldenPet(pet)
	return type(pet) == "table" and (pet.golden == true or pet.g == true or pet.gold == true)
end

local function goldenMult()
	return type(Config.GoldenMult) == "number" and Config.GoldenMult or 3
end

local GOLDEN_BORDER = Color3.fromRGB(255, 190, 30)

-- renda de um pet: usa o cps do snapshot ({u, k, golden, cps}); senão calcula pela Config
local function petIncome(pet, mult)
	if type(pet) ~= "table" then
		return 0
	end
	if tonumber(pet.cps) then
		return tonumber(pet.cps)
	end
	local def = Config.Pets[pet.k]
	local mut = Widgets.mutationMult(pet)
	if pet.m ~= nil or pet.s ~= nil or type(Config.PetMult) == "function" then
		return (def and tonumber(def.cps) or 0) * (mult or 1) * mut
	end
	return (def and tonumber(def.cps) or 0) * (mult or 1) * (isGoldenPet(pet) and goldenMult() or 1)
end

local function petCard(parent, def, order, opts)
	local rarity = { color = rarityColor(def.rarity) }
	local golden = opts.golden == true
	local strokeColor = golden and GOLDEN_BORDER or rarity.color:Lerp(DARK, 0.25)
	local bottom = golden and Color3.fromRGB(255, 215, 90) or rarity.color:Lerp(Color3.new(1, 1, 1), 0.45)
	local card = new("TextButton", {
		Text = "",
		AutoButtonColor = true,
		BackgroundColor3 = Color3.new(1, 1, 1),
		LayoutOrder = order,
		Parent = parent,
	}, {
		corner(16),
		new("UIStroke", { Thickness = golden and 5.5 or 4.5, Color = strokeColor, LineJoinMode = Enum.LineJoinMode.Round, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		Widgets.gradient(golden and Color3.fromRGB(255, 250, 215) or Color3.fromRGB(255, 255, 255), bottom),
	})
	local vf = Widgets.petViewport(def, { Size = UDim2.new(1, -10, 0, 82), Position = UDim2.fromOffset(5, 4), Parent = card, golden = golden, pet = opts.pet })
	if opts.hidden then
		vf.ImageColor3 = Color3.new(0, 0, 0)
	end
	local tags = (not opts.hidden and opts.pet) and Widgets.mutationTags(opts.pet) or {}
	local nameText = opts.hidden and "???" or ((golden and "⭐ " or "") .. (opts.pet and Widgets.petDisplayName(opts.pet, def) or def.name))
	local nameColor = (#tags > 0 and tags[#tags].color) or (golden and Color3.fromRGB(255, 225, 90)) or Color3.new(1, 1, 1)
	label({ Size = UDim2.new(1, -8, 0, 22), Position = UDim2.fromOffset(4, 86), Text = nameText, TextColor3 = nameColor, StrokeThickness = 2.5, Parent = card })
	-- etiquetas de mutação (tamanho / cor) no topo do cartão
	for i, tag in ipairs(tags) do
		local pill = label({ Size = UDim2.new(1, -40, 0, 16), Position = UDim2.new(1, -4, 0, 4 + (i - 1) * 17), AnchorPoint = Vector2.new(1, 0), Text = tag.text, TextColor3 = tag.color, TextXAlignment = Enum.TextXAlignment.Right, StrokeThickness = 2, ZIndex = 3, Parent = card })
		pill.TextScaled = true
	end
	if golden and #tags == 0 then
		-- estrela dourada no canto direito
		label({ Size = UDim2.fromOffset(30, 30), Position = UDim2.new(1, -4, 0, 2), AnchorPoint = Vector2.new(1, 0), Text = "⭐", StrokeThickness = 0, Parent = card })
	end
	label({ Size = UDim2.new(1, -8, 0, 18), Position = UDim2.fromOffset(4, 108), Text = opts.subtitle or "", TextColor3 = rarity.color:Lerp(Color3.new(1, 1, 1), 0.2), StrokeThickness = 2, Parent = card })
	if opts.badge then
		label({ Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(4, 2), Text = opts.badge, StrokeThickness = 0, Parent = card })
	end
	if not opts.hidden then
		Widgets.pressable(card)
	end
	return card
end

----------------------------------------------------------------------
-- Índice
----------------------------------------------------------------------
local INDEX_PER_ROW = 5

local function buildIndex()
	local panel = panels.Index
	clear(panel.list)
	if not data then
		return
	end
	local found, total = 0, 0
	for key, def in pairs(Config.Pets) do
		if def.paid then
			continue -- criaturas pagas não contam no índice
		end
		total += 1
		if type(data.Index) == "table" and data.Index[key] then
			found += 1
		end
	end
	panel.header.Title.Text = ("📖 Índice (%d/%d)"):format(found, total)
	for eggIndex, egg in ipairs(Config.Eggs) do
		-- altura calculada (5 por linha) em vez de AutomaticSize aninhado com UIGridLayout,
		-- que pode medir 0 no primeiro frame dentro do ScrollingFrame
		local keys = eggPetKeys(eggIndex)
		local rows = math.max(1, math.ceil(#keys / INDEX_PER_ROW))
		local gridHeight = rows * 130 + (rows - 1) * 10
		local section = new("Frame", {
			Size = UDim2.new(1, -16, 0, 40 + gridHeight + 16),
			BackgroundTransparency = 1,
			LayoutOrder = eggIndex,
			Parent = panel.list,
		})
		label({ Size = UDim2.new(1, 0, 0, 34), Text = "🥚 " .. egg.name, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = (typeof(egg.spots) == "Color3" and egg.spots or typeof(egg.color) == "Color3" and egg.color or GOLD):Lerp(Color3.new(1, 1, 1), 0.3), StrokeThickness = 2.5, Parent = section })
		local grid = new("Frame", {
			Size = UDim2.new(1, 0, 0, gridHeight),
			Position = UDim2.fromOffset(0, 40),
			BackgroundTransparency = 1,
			Parent = section,
		})
		new("UIGridLayout", { CellSize = UDim2.fromOffset(112, 130), CellPadding = UDim2.fromOffset(10, 10), FillDirectionMaxCells = INDEX_PER_ROW, SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
		for i, key in ipairs(keys) do
			local def = Config.Pets[key]
			local known = type(data.Index) == "table" and data.Index[key]
			petCard(grid, def, i, {
				hidden = not known,
				subtitle = rarityName(def.rarity) .. " • $" .. Format.Short(tonumber(def.cps) or 0) .. "/s",
			})
		end
	end
end

local function createIndex()
	local panel = makePanel("Index", "📖 Índice", BLUE)
	local back = well(panel.body, {})
	local list = scroller(back, {})
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 12), Parent = list })
	panel.list = list
	panel.build = buildIndex
end

----------------------------------------------------------------------
-- Ovos recolhidos (mochila de ovos)
----------------------------------------------------------------------
----------------------------------------------------------------------
-- Painéis laterais compactos (Pets / Ovos): fundo azul-escuro, à esquerda
-- da coluna de botões da direita, com uma lista de linhas.
----------------------------------------------------------------------
local SIDE_BG = Color3.fromRGB(16, 24, 48)
local ROW_BG = Color3.fromRGB(30, 44, 82)
local function makeSidePanel(name, title)
	local frame = new("Frame", {
		Name = name,
		Size = UDim2.fromOffset(450, 430),
		Position = UDim2.new(1, -124, 0.5, 10),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = SIDE_BG,
		BackgroundTransparency = 0.05,
		Visible = false,
		ZIndex = 5,
		Parent = gui,
	}, { corner(16), border(3, Color3.fromRGB(8, 12, 24)) })
	local titleLabel = label({ Name = "Title", Size = UDim2.new(1, -70, 0, 34), Position = UDim2.fromOffset(14, 8), Text = title, TextXAlignment = Enum.TextXAlignment.Left, StrokeThickness = 2, Parent = frame })
	local close = button({ Name = "Close", Text = "X", Color = RED, Radius = 10, Size = UDim2.fromOffset(38, 38), Position = UDim2.new(1, -8, 0, 6), AnchorPoint = Vector2.new(1, 0), ZIndex = 3, Parent = frame })
	close.MouseButton1Click:Connect(function()
		UI.Close()
	end)
	local list = scroller(frame, { Size = UDim2.new(1, -16, 1, -56), Position = UDim2.fromOffset(8, 48) })
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	new("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 8), Parent = list })
	panels[name] = { frame = frame, title = titleLabel, list = list }
	return panels[name]
end

-- linha: ícone (viewport) + nome/legenda + botão à direita
local function sideRow(parent, order, borderColor)
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, 96), BackgroundColor3 = ROW_BG, LayoutOrder = order, Parent = parent }, { corner(12) })
	local icon = new("Frame", { Name = "Icon", Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = Color3.fromRGB(44, 60, 104), Parent = row }, { corner(12), border(3, borderColor or Color3.fromRGB(90, 110, 160)) })
	return row, icon
end

local function sideButton(row, text, color, onClick)
	local b = button({ Text = text, Color = color, Radius = 12, Size = UDim2.fromOffset(112, 50), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = row })
	b.MouseButton1Click:Connect(onClick)
	return b
end

-- 🐾 Pets: primeiro os do cercado ("Pegar"), depois os da mochila ("Segurar")
local function buildPets()
	local panel = panels.Pets
	clear(panel.list)
	if not data then
		return
	end
	local pets = data.Pets or {}
	local inPen = inPenSet()
	local placed = 0
	for _, p in ipairs(pets) do
		if p.p == true or inPen[tostring(p.u)] then
			placed += 1
		end
	end
	panel.title.Text = ("Animais de estimação %d/%d"):format(placed, penCap() or 0)
	local list = table.clone(pets)
	table.sort(list, function(a, b)
		local pa = (a.p == true or inPen[tostring(a.u)]) and 1 or 0
		local pb = (b.p == true or inPen[tostring(b.u)]) and 1 or 0
		if pa ~= pb then
			return pa > pb
		end
		local ca, cb = petIncome(a, 1), petIncome(b, 1)
		if ca ~= cb then
			return ca > cb
		end
		return tostring(a.u) < tostring(b.u)
	end)
	if #list == 0 then
		label({ Size = UDim2.new(1, 0, 0, 60), Text = "Nenhum pet ainda! Choque ovos no cercado 🥚", TextWrapped = true, TextColor3 = GOLD, StrokeThickness = 2, Parent = panel.list })
	end
	-- fusão: 3 iguais (mesma espécie e mutações, não dourados) viram 1 dourado
	local plainCount = {}
	local function fuseId(p)
		return tostring(p.k) .. "|" .. tostring(p.m) .. "|" .. tostring(p.s)
	end
	for _, p in ipairs(pets) do
		if not isGoldenPet(p) then
			plainCount[fuseId(p)] = (plainCount[fuseId(p)] or 0) + 1
		end
	end
	local fuseShown = {}
	for i, pet in ipairs(list) do
		local def = Config.Pets[pet.k]
		if def then
			local farming = pet.p == true or inPen[tostring(pet.u)] == true
			local rc = rarityColor(def.rarityIndex or def.rarity)
			local row, icon = sideRow(panel.list, i, isGoldenPet(pet) and GOLDEN_BORDER or rc)
			pcall(Widgets.petViewport, def, { Parent = icon, pet = pet })
			local name = (Widgets.petDisplayName and Widgets.petDisplayName(pet, def)) or def.name
			label({ Size = UDim2.new(1, -230, 0, 30), Position = UDim2.fromOffset(100, 12), Text = name, TextColor3 = rc, TextXAlignment = Enum.TextXAlignment.Left, StrokeThickness = 2, Parent = row })
			label({ Size = UDim2.new(1, -230, 0, 26), Position = UDim2.fromOffset(100, 46), Text = (farming and "+$" or "🎒 $") .. Format.Short(petIncome(pet, 1)) .. "/s", TextColor3 = farming and Color3.fromRGB(120, 255, 120) or Color3.fromRGB(190, 200, 225), TextXAlignment = Enum.TextXAlignment.Left, StrokeThickness = 2, Parent = row })
			if farming then
				sideButton(row, "Pegar", RED, function()
					action("TakePet", pet.u)
					UI.Close()
				end)
			else
				sideButton(row, "Segurar", BLUE, function()
					action("HoldPet", pet.u)
					UI.Close()
				end)
			end
			local id = fuseId(pet)
			if not isGoldenPet(pet) and not fuseShown[id] and (plainCount[id] or 0) >= (Config.FuseCount or 3) then
				fuseShown[id] = true
				local f = button({ Text = "Fundir 3→⭐", Color = GOLD, Radius = 8, Size = UDim2.fromOffset(104, 26), Position = UDim2.new(1, -14, 1, -4), AnchorPoint = Vector2.new(1, 1), ZIndex = 3, Parent = row })
				f.MouseButton1Click:Connect(function()
					action("FusePets", pet.k, pet.m, pet.s)
				end)
			end
		end
	end
	local best = button({ Text = "Equipar o Melhor", Color = GREEN, Radius = 12, Size = UDim2.new(1, 0, 0, 52), LayoutOrder = 100000, Parent = panel.list })
	best.MouseButton1Click:Connect(function()
		action("PlaceBest")
	end)
end

local function createPets()
	local panel = makeSidePanel("Pets", "Animais de estimação")
	panel.build = buildPets
end

-- 🥚 Ovos: chocando no cercado (barra de tempo) + ovos na mochila
local function buildEggs()
	local panel = panels.Eggs
	clear(panel.list)
	if not data then
		return
	end
	readIncubators()
	local busy = 0
	for _ in pairs(incubators) do
		busy += 1
	end
	panel.title.Text = ("Ovos em Crescimento %d/%d"):format(busy, penSlots())
	panel.bars = {}
	local order = 0
	local slots = {}
	for slot in pairs(incubators) do
		table.insert(slots, slot)
	end
	table.sort(slots)
	for _, slot in ipairs(slots) do
		local inc = incubators[slot]
		local egg = Config.Eggs[inc.egg]
		order += 1
		local row, icon = sideRow(panel.list, order)
		if egg then
			pcall(Widgets.eggViewport, egg, { Parent = icon })
		end
		label({ Size = UDim2.new(1, -230, 0, 28), Position = UDim2.fromOffset(100, 8), Text = ("%s  Lv %d"):format(egg and egg.name or "Ovo", tonumber(inc.level) or 1), TextColor3 = Color3.fromRGB(170, 220, 255), TextXAlignment = Enum.TextXAlignment.Left, StrokeThickness = 2, Parent = row })
		local barBack = new("Frame", { Size = UDim2.new(1, -230, 0, 34), Position = UDim2.fromOffset(100, 48), BackgroundColor3 = Color3.fromRGB(12, 18, 36), Parent = row }, { corner(8) })
		local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, Parent = barBack }, { corner(8) })
		local txt = label({ Size = UDim2.fromScale(1, 1), Text = "", StrokeThickness = 2, ZIndex = 2, Parent = barBack })
		local b = sideButton(row, "⏳", GRAY, function()
			if os.clock() >= inc.readyAt then
				action("HatchSlot", slot)
			end
		end)
		table.insert(panel.bars, { inc = inc, fill = fill, text = txt, button = b })
	end
	if #slots == 0 then
		order += 1
		label({ Size = UDim2.new(1, 0, 0, 50), Text = "Nenhum ovo chocando. Segure um ovo e clique no chão do cercado!", TextWrapped = true, TextColor3 = GOLD, StrokeThickness = 2, LayoutOrder = order, Parent = panel.list })
	end
	local inv = eggInv()
	if #inv > 0 then
		order += 1
		label({ Size = UDim2.new(1, 0, 0, 30), Text = ("🎒 Na mochila (%d)"):format(#inv), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GOLD, StrokeThickness = 2, LayoutOrder = order, Parent = panel.list })
		for _, e in ipairs(inv) do
			local egg = Config.Eggs[e.egg]
			order += 1
			local row, icon = sideRow(panel.list, order)
			if egg then
				pcall(Widgets.eggViewport, egg, { Parent = icon })
			end
			label({ Size = UDim2.new(1, -230, 0, 30), Position = UDim2.fromOffset(100, 32), Text = ("%s  Lv %d"):format(egg and egg.name or "Ovo", tonumber(e.level) or 1), TextColor3 = Color3.fromRGB(170, 220, 255), TextXAlignment = Enum.TextXAlignment.Left, StrokeThickness = 2, Parent = row })
			sideButton(row, "Segurar", BLUE, function()
				action("HoldEgg", e.id)
				UI.Close()
			end)
		end
	end
	panel.tick()
end

local function tickEggs()
	local panel = panels.Eggs
	for _, bar in ipairs(panel.bars or {}) do
		local left = bar.inc.readyAt - os.clock()
		local total = math.max(1, tonumber(bar.inc.duration) or 1)
		if left <= 0 then
			bar.fill.Size = UDim2.fromScale(1, 1)
			bar.text.Text = "PRONTO!"
			bar.button.Label.Text = "Chocar!"
			Widgets.setButtonColor(bar.button, GREEN)
		else
			bar.fill.Size = UDim2.fromScale(math.clamp(1 - left / total, 0, 1), 1)
			bar.text.Text = Format.Time(left)
		end
	end
end

local function createEggs()
	local panel = makeSidePanel("Eggs", "Ovos em Crescimento")
	panel.build = buildEggs
	panel.tick = tickEggs
end

----------------------------------------------------------------------
-- Renascer
----------------------------------------------------------------------
local function buildRebirth()
	local panel = panels.Rebirth
	if not data then
		return
	end
	local coins = player:GetAttribute("Coins") or data.Coins
	local nextMult = 1 + (data.Rebirths + 1) * Config.RebirthBonus
	panel.count.Text = ("Renascimentos: %d"):format(data.Rebirths)
	panel.mult.Text = ("x%s  ➜  x%s"):format(tostring(data.Mult), tostring(nextMult))
	panel.confirm.Label.Text = "RENASCER  $" .. Format.Short(data.RebirthCost)
	Widgets.setButtonColor(panel.confirm, coins >= data.RebirthCost and PURPLE or RED)
end

local function createRebirth()
	local panel = makePanel("Rebirth", "♻️ Renascer", PURPLE)
	panel.frame.Size = UDim2.fromOffset(540, 430)
	local card = new("Frame", {
		Size = UDim2.new(1, 0, 0, 120),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = panel.body,
	}, { corner(16), border(3.5), Widgets.gradient(Color3.new(1, 1, 1), Color3.fromRGB(230, 215, 255)) })
	panel.count = label({ Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 8), Text = "", StrokeThickness = 3, Parent = card })
	panel.mult = label({ Size = UDim2.new(1, -20, 0, 56), Position = UDim2.fromOffset(10, 44), Text = "", TextColor3 = GOLD, StrokeThickness = 3.5, Parent = card })
	label({ Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, 100), Text = "bônus de moedas, dano e crescimento", TextColor3 = Color3.fromRGB(200, 170, 255), StrokeThickness = 2, Parent = card })
	label({ Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 134), Text = "❌ Você PERDE: moedas, machado, 💪 Força e 🪓 Treino", TextColor3 = Color3.fromRGB(255, 120, 120), StrokeThickness = 3, Parent = panel.body })
	label({ Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 170), Text = "✅ Você MANTÉM: pets, ovos e índice", TextColor3 = MONEY_GREEN, StrokeThickness = 3, Parent = panel.body })
	label({ Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 208), Text = "As zonas trancam de novo até você treinar a Força.", TextColor3 = Color3.fromRGB(255, 200, 140), StrokeThickness = 2.5, Parent = panel.body })
	panel.confirm = button({ Text = "RENASCER", Icon = "♻️", Color = PURPLE, Size = UDim2.fromOffset(300, 66), Position = UDim2.new(0.5, 0, 1, -6), AnchorPoint = Vector2.new(0.5, 1), Parent = panel.body })
	panel.confirm.MouseButton1Click:Connect(function()
		action("Rebirth")
	end)
	panel.build = buildRebirth
end

----------------------------------------------------------------------
-- Teleporte (base + zonas liberadas)
----------------------------------------------------------------------
local TELEPORT_COLOR = Color3.fromRGB(70, 200, 230)
local lastTeleport = 0

local function teleportTo(zoneIndex)
	if player:GetAttribute("Carrying") then
		UI.Toast("Entregue a fruta primeiro!", Color3.fromRGB(255, 140, 120))
		return
	end
	local wait = 3 - (os.clock() - lastTeleport)
	if wait > 0 then
		UI.Toast(("Aguarde %ds para teleportar de novo."):format(math.ceil(wait)), Color3.fromRGB(255, 200, 120))
		return
	end
	lastTeleport = os.clock()
	action("Teleport", zoneIndex)
	UI.Close()
end

local function teleportRow(list, order, emoji, swatchColor, title, subtitle, subtitleColor, unlocked, onGo)
	local row = new("Frame", {
		Size = UDim2.new(1, -14, 0, 72),
		BackgroundColor3 = Color3.new(1, 1, 1),
		LayoutOrder = order,
		Parent = list,
	}, { corner(16), border(3.5), Widgets.gradient(Color3.new(1, 1, 1), unlocked and Color3.fromRGB(215, 240, 255) or Color3.fromRGB(210, 212, 222)) })
	local icon = new("Frame", {
		Size = UDim2.fromOffset(54, 54),
		Position = UDim2.fromOffset(9, 9),
		BackgroundColor3 = swatchColor or Color3.new(1, 1, 1),
		Parent = row,
	}, { corner(12), border(3) })
	label({ Size = UDim2.fromScale(0.85, 0.85), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Text = emoji, StrokeThickness = 0, Parent = icon })
	label({ Size = UDim2.new(1, -210, 0, 30), Position = UDim2.fromOffset(74, 8), Text = title, TextXAlignment = Enum.TextXAlignment.Left, StrokeThickness = 3, Parent = row })
	label({ Size = UDim2.new(1, -210, 0, 22), Position = UDim2.fromOffset(74, 41), Text = subtitle or "", TextColor3 = subtitleColor or GOLD, TextXAlignment = Enum.TextXAlignment.Left, StrokeThickness = 2.5, Parent = row })
	if unlocked then
		local b = button({ Text = "Ir!", Icon = "✔", Color = GREEN, Size = UDim2.fromOffset(122, 50), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = row })
		b.MouseButton1Click:Connect(onGo)
	else
		Widgets.pill({ Text = "🔒", Color = GRAY, Size = UDim2.fromOffset(122, 46), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), StrokeThickness = 0, Parent = row })
	end
	return row
end

local function buildTeleport()
	local panel = panels.Teleport
	local list = panel.list
	clear(list)
	teleportRow(list, 0, "🏡", Color3.fromRGB(255, 200, 120), "Base", "Seu ninho e cercado", Color3.fromRGB(200, 240, 255), true, function()
		teleportTo(0)
	end)
	local strength, speed = getStrength(), getSpeed()
	panel.zoneCount = unlockedCount(strength, speed)
	for i, zone in ipairs(Config.Zones) do
		local unlocked = zoneUnlocked(i, strength, speed)
		local subtitle, color
		if unlocked then
			subtitle, color = ("%s Liberada"):format(zone.fruit or "✔"), Color3.fromRGB(150, 255, 140)
		else
			local req = zoneStrength(i) or 0
			local sreq = zoneSpeed(i)
			subtitle = ("💪 %s %s"):format(Format.Short(req), strength >= req and "✔" or "🔒")
			if sreq then
				subtitle ..= ("   ⚡ %s %s"):format(Format.Short(sreq), speed >= sreq and "✔" or "🔒")
			end
			color = Color3.fromRGB(255, 190, 160)
		end
		teleportRow(list, i, unlocked and "🌲" or "🔒", zone.ground, zone.name or ("Zona " .. i), subtitle, color, unlocked, function()
			teleportTo(i)
		end)
	end
end

local function createTeleport()
	local panel = makePanel("Teleport", "🌀 Teleporte", TELEPORT_COLOR)
	panel.frame.Size = UDim2.fromOffset(480, 470)
	local back = well(panel.body, {})
	local list = scroller(back, {})
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = list })
	new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), Parent = list })
	panel.list = list
	panel.build = buildTeleport
end

----------------------------------------------------------------------
-- Recompensa diária (7 dias seguidos)
----------------------------------------------------------------------
local dailyNextAt = nil -- os.clock() em que o próximo resgate libera
local dailyAutoShown = false

local function dailyInfo()
	return (data and type(data.Daily) == "table") and data.Daily or nil
end

local function dailyRewards()
	local d = dailyInfo()
	if d and type(d.rewards) == "table" then
		return d.rewards
	end
	return type(Config.Daily) == "table" and Config.Daily or {}
end

local function dailyCanClaim()
	local d = dailyInfo()
	if not d then
		return false
	end
	if d.canClaim == true then
		return true
	end
	return dailyNextAt ~= nil and os.clock() >= dailyNextAt
end

-- Dia do PRÓXIMO resgate (1..7)
local function dailyDay()
	local d = dailyInfo()
	local n = math.max(1, #dailyRewards())
	local day = d and tonumber(d.day) or 1
	return math.clamp(math.floor(day), 1, n)
end

local function hms(secs)
	secs = math.max(0, math.floor(secs or 0))
	return ("%02d:%02d:%02d"):format(math.floor(secs / 3600), math.floor(secs % 3600 / 60), secs % 60)
end

-- texto e emoji de uma recompensa (moedas e/ou ovo)
local function dailyRewardText(r)
	if type(r) == "number" then
		return "$" .. Format.Short(r), "💵"
	end
	if type(r) ~= "table" then
		return "?", "🎁"
	end
	local parts = {}
	local icon = "💵"
	if type(r.coins) == "number" and r.coins > 0 then
		table.insert(parts, "$" .. Format.Short(r.coins))
	end
	local eggTier = r.eggTier or r.tier
	if type(r.eggLevel) == "number" then
		-- formato atual do servidor (Config.Daily): ovo pelo nível
		icon = "🥚"
		table.insert(parts, "Ovo Lv " .. r.eggLevel)
	elseif eggTier ~= nil or r.egg ~= nil then
		icon = "🥚"
		local name = (type(eggTier) == "number" and tierName(eggTier)) or (type(eggTier) == "string" and eggTier) or "Raro"
		table.insert(parts, "Ovo " .. name)
	end
	if #parts == 0 then
		return (type(r.text) == "string" and r.text) or "🎁", "🎁"
	end
	return table.concat(parts, "\n+ "), icon
end

local function buildDaily()
	local panel = panels.Daily
	local row = panel.row
	clear(row)
	local rewards = dailyRewards()
	local day = dailyDay()
	local can = dailyCanClaim()
	-- ciclo de 7 dias completo hoje: mostra todos marcados
	local di = dailyInfo()
	if not can and di and tonumber(di.claimedDay) == #rewards then
		day = #rewards + 1
	end
	for i, r in ipairs(rewards) do
		local past = i < day
		local today = i == day
		local top, bottom = Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 210, 235)
		if past then
			top, bottom = Color3.fromRGB(215, 245, 210), Color3.fromRGB(120, 200, 110)
		elseif today then
			top, bottom = Color3.fromRGB(255, 250, 205), Color3.fromRGB(255, 200, 60)
		end
		local card = new("Frame", {
			Name = "Day" .. i,
			Size = UDim2.fromOffset(84, 172),
			BackgroundColor3 = Color3.new(1, 1, 1),
			LayoutOrder = i,
			Parent = row,
		}, {
			corner(14),
			new("UIStroke", { Thickness = today and 5 or 3, Color = today and GOLDEN_BORDER or DARK, LineJoinMode = Enum.LineJoinMode.Round, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			Widgets.gradient(top, bottom),
		})
		local dim = not past and not today
		local text, icon = dailyRewardText(r)
		label({ Size = UDim2.new(1, -8, 0, 26), Position = UDim2.fromOffset(4, 6), Text = "Dia " .. i, StrokeThickness = 2.5, TextTransparency = dim and 0.35 or 0, Parent = card })
		label({ Size = UDim2.fromOffset(56, 56), Position = UDim2.new(0.5, 0, 0, 36), AnchorPoint = Vector2.new(0.5, 0), Text = icon, StrokeThickness = 0, TextTransparency = dim and 0.4 or 0, Parent = card })
		label({ Size = UDim2.new(1, -8, 0, 40), Position = UDim2.fromOffset(4, 96), Text = text, TextColor3 = i == 7 and Color3.fromRGB(255, 225, 90) or MONEY_GREEN, StrokeThickness = 2.5, TextTransparency = dim and 0.35 or 0, Parent = card })
		if past then
			label({ Size = UDim2.new(1, -8, 0, 28), Position = UDim2.new(0, 4, 1, -32), Text = "✔", TextColor3 = Color3.fromRGB(150, 255, 140), StrokeThickness = 2.5, Parent = card })
			new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.75, ZIndex = 0, Parent = card }, { corner(14) })
		elseif today then
			label({ Size = UDim2.new(1, -8, 0, 26), Position = UDim2.new(0, 4, 1, -30), Text = can and "HOJE!" or "Próximo", TextColor3 = GOLD, StrokeThickness = 2.5, Parent = card })
			if can then
				local pulse = new("UIScale", { Parent = card })
				TweenService:Create(pulse, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.06 }):Play()
			end
		end
	end
	panel.claim.Visible = can
	panel.wait.Visible = not can
	if not can then
		local d = dailyInfo()
		if d then
			panel.wait.Label.Text = "Volte em " .. hms(dailyNextAt and (dailyNextAt - os.clock()) or 0)
		else
			panel.wait.Label.Text = "Carregando..."
		end
	end
end

local function createDaily()
	local panel = makePanel("Daily", "📅 Recompensa diária", PINK)
	panel.frame.Size = UDim2.fromOffset(680, 380)
	label({ Size = UDim2.new(1, 0, 0, 24), Text = "Entre todo dia! Se pular um dia, volta para o Dia 1.", TextColor3 = Color3.fromRGB(200, 225, 255), StrokeThickness = 2.5, Parent = panel.body })
	local row = new("Frame", {
		Name = "Days",
		Size = UDim2.new(1, 0, 0, 180),
		Position = UDim2.fromOffset(0, 30),
		BackgroundTransparency = 1,
		Parent = panel.body,
	}, { new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	panel.row = row
	local claim = button({ Name = "Claim", Text = "Resgatar", Icon = "🎁", Color = GREEN, Size = UDim2.fromOffset(260, 58), Position = UDim2.new(0.5, 0, 1, -4), AnchorPoint = Vector2.new(0.5, 1), Parent = panel.body })
	claim.MouseButton1Click:Connect(function()
		if dailyCanClaim() then
			action("ClaimDaily")
		end
	end)
	panel.claim = claim
	panel.wait = Widgets.pill({ Text = "Volte amanhã!", Color = GRAY, Size = UDim2.fromOffset(300, 52), Position = UDim2.new(0.5, 0, 1, -6), AnchorPoint = Vector2.new(0.5, 1), Parent = panel.body })
	panel.wait.Visible = false
	panel.build = buildDaily
end

----------------------------------------------------------------------
-- Ganhos offline ("Enquanto você estava fora...")
----------------------------------------------------------------------
local offlineShown = false

local function durationText(secs)
	secs = math.max(0, math.floor(tonumber(secs) or 0))
	local h = math.floor(secs / 3600)
	local m = math.floor(secs % 3600 / 60)
	if h > 0 then
		return ("%dh %dmin"):format(h, m)
	end
	return ("%dmin"):format(math.max(1, m))
end

local function showOfflinePopup(pending)
	local coins = tonumber(pending.coins) or 0
	local overlay = new("Frame", {
		Name = "OfflinePopup",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 40,
		Parent = gui,
	})
	TweenService:Create(overlay, TweenInfo.new(0.3), { BackgroundTransparency = 0.45 }):Play()
	local card = new("Frame", {
		Size = UDim2.fromOffset(480, 300),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 41,
		Parent = overlay,
	}, {
		corner(22),
		border(5),
		new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(70, 60, 130), Color3.fromRGB(35, 30, 75)), Rotation = 90 }),
	})
	local pop = new("UIScale", { Scale = 0.6, Parent = card })
	TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	label({ Size = UDim2.fromOffset(84, 84), Position = UDim2.new(0.5, 0, 0, -46), AnchorPoint = Vector2.new(0.5, 0), Text = "💤", Rotation = -10, StrokeThickness = 0, ZIndex = 43, Parent = card })
	label({ Size = UDim2.new(1, -30, 0, 40), Position = UDim2.fromOffset(15, 38), Text = "Bem-vindo de volta!", TextColor3 = GOLD, StrokeThickness = 3.5, ZIndex = 42, Parent = card })
	label({ Size = UDim2.new(1, -40, 0, 26), Position = UDim2.fromOffset(20, 86), Text = "Enquanto você estava fora...", StrokeThickness = 2.5, ZIndex = 42, Parent = card })
	label({ Size = UDim2.new(1, -40, 0, 26), Position = UDim2.fromOffset(20, 112), Text = "seus pets ganharam", StrokeThickness = 2.5, ZIndex = 42, Parent = card })
	local amount = label({ Size = UDim2.new(1, -40, 0, 54), Position = UDim2.fromOffset(20, 140), Text = "$" .. Format.Short(coins), TextColor3 = MONEY_GREEN, StrokeThickness = 4, ZIndex = 42, Parent = card })
	local amountScale = new("UIScale", { Parent = amount })
	TweenService:Create(amountScale, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.08 }):Play()
	label({ Size = UDim2.new(1, -40, 0, 22), Position = UDim2.fromOffset(20, 194), Text = ("(%s fora)"):format(durationText(pending.secs)), TextColor3 = Color3.fromRGB(200, 210, 255), StrokeThickness = 2, ZIndex = 42, Parent = card })
	local collect = button({ Name = "Collect", Text = "Coletar!", Icon = "💰", Color = GREEN, Size = UDim2.fromOffset(240, 58), Position = UDim2.new(0.5, 0, 1, -14), AnchorPoint = Vector2.new(0.5, 1), ZIndex = 44, Parent = card })
	local done = false
	collect.MouseButton1Click:Connect(function()
		if done then
			return
		end
		done = true
		-- chamada direta (não depende do "busy" das outras ações)
		task.spawn(function()
			pcall(function()
				Remotes.Action:InvokeServer("ClaimOffline")
			end)
		end)
		UI.CoinPopup(coins)
		TweenService:Create(pop, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
		local t = TweenService:Create(overlay, TweenInfo.new(0.25), { BackgroundTransparency = 1 })
		t:Play()
		t.Completed:Connect(function()
			overlay:Destroy()
		end)
	end)
end

-- Clarão rápido na tela (fusão, teletransporte...)
function UI.ScreenFlash(color)
	if not gui then
		return
	end
	local flash = new("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color or Color3.new(1, 1, 1),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		ZIndex = 80,
		Parent = gui,
	})
	local t = TweenService:Create(flash, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
	t:Play()
	t.Completed:Connect(function()
		flash:Destroy()
	end)
end

----------------------------------------------------------------------
-- Abrir / fechar
----------------------------------------------------------------------
-- Resumo do que a janela mostra. O servidor manda um snapshot a cada 1,5 s durante o treino;
-- com o resumo igual a janela não é refeita (recriava todos os ViewportFrames e perdia
-- cliques em andamento). nil = sempre refaz.
local function panelSignature(name)
	if not data then
		return nil
	end
	local out = {}
	local function add(...)
		for i = 1, select("#", ...) do
			table.insert(out, tostring((select(i, ...))))
		end
	end
	local function addSet(set)
		local keys = {}
		for k, v in pairs(type(set) == "table" and set or {}) do
			table.insert(keys, tostring(k) .. "=" .. tostring(v))
		end
		table.sort(keys)
		add(table.concat(keys, ","))
	end
	if name == "Index" then
		addSet(data.Index)
	elseif name == "Pets" then
		add(penCap())
		addSet(inPenSet())
		for _, p in ipairs(data.Pets or {}) do
			add(p.u, p.k, p.p, p.golden, p.m, p.s, p.cps)
		end
	elseif name == "Eggs" then
		add(penSlots())
		for slot, inc in pairs(data.Incubators or {}) do
			add(inc.slot or slot, inc.id, inc.egg, inc.level, inc.duration)
		end
		add("|")
		for _, e in ipairs(eggInv()) do
			add(e.id, e.egg, e.level)
		end
	elseif name == "Daily" then
		local d = data.Daily
		if type(d) ~= "table" then
			return nil
		end
		add(d.day, d.canClaim, d.claimedDay)
	elseif name == "Shop" and shopTab ~= "Zones" then
		add(shopTab, data.Axe, data.Mult, data.Egg, type(data.NestEgg) == "table" and data.NestEgg.egg)
		addSet(data.Eggs)
		addSet(data.Zones)
		addSet(data.PaidPets)
		for _, t in pairs(TRACKS) do
			local st = trackState(t)
			add(st.level, st.cost, st.need, st.need and st.progress, st.maxed)
		end
	else
		return nil
	end
	return table.concat(out, ";")
end

function UI.Open(name)
	if currentPanel == name then
		UI.Close()
		return
	end
	UI.Close()
	local panel = panels[name]
	if not panel then
		return
	end
	currentPanel = name
	deleteMode = false
	panel.frame.Visible = true
	game:GetService("Players").LocalPlayer:SetAttribute("MenuOpen", true)
	local scale = panel.frame:FindFirstChild("PopScale") or new("UIScale", { Name = "PopScale", Parent = panel.frame })
	scale.Scale = 0.7
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	panel.build()
	panel.lastSig = panelSignature(name)
end

function UI.Close()
	if currentPanel and panels[currentPanel] then
		panels[currentPanel].frame.Visible = false
	end
	currentPanel = nil
	game:GetService("Players").LocalPlayer:SetAttribute("MenuOpen", false)
end

----------------------------------------------------------------------
-- Voltar para a base (só no cliente: o personagem é do próprio jogador)
----------------------------------------------------------------------
local spawnPlot = nil -- ninho onde o servidor colocou o personagem ao nascer

local function plotPad(plot)
	return plot.PrimaryPart or plot:FindFirstChild("Pad")
end

local function signText(plot)
	local sign = plot:FindFirstChild("Sign")
	if not sign then
		return nil
	end
	for _, g in ipairs(sign:GetChildren()) do
		if g:IsA("SurfaceGui") then
			local l = g:FindFirstChildOfClass("TextLabel")
			if l then
				return l.Text
			end
		end
	end
	return nil
end

-- A placa do ninho diz "Ninho de\n<nome>"; se houver dúvida (nomes iguais),
-- usa o ninho onde o personagem apareceu (o servidor sempre nasce o jogador no ninho dele).
local function findHomePlot()
	local folder = Workspace:FindFirstChild("Plots")
	if not folder then
		return nil
	end
	local matches = {}
	for _, plot in ipairs(folder:GetChildren()) do
		local text = signText(plot)
		if text and string.find(text, player.DisplayName, 1, true) and string.find(text, "Ninho de", 1, true) then
			table.insert(matches, plot)
		end
	end
	if #matches == 1 then
		return matches[1]
	end
	if spawnPlot and spawnPlot.Parent and (#matches == 0 or table.find(matches, spawnPlot)) then
		return spawnPlot
	end
	return matches[1]
end

local function rememberSpawnPlot(character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	for _ = 1, 16 do
		task.wait(0.25)
		local folder = Workspace:FindFirstChild("Plots")
		if folder and root.Parent then
			for _, plot in ipairs(folder:GetChildren()) do
				local pad = plotPad(plot)
				if pad then
					local offset = pad.CFrame:PointToObjectSpace(root.Position)
					if math.abs(offset.X) <= pad.Size.X / 2 + 2 and math.abs(offset.Z) <= pad.Size.Z / 2 + 2 and math.abs(offset.Y) < 20 then
						spawnPlot = plot
						return
					end
				end
			end
		end
	end
end

local lastHome = 0
local function goHome()
	if player:GetAttribute("ChasedBy") or player:GetAttribute("HeldBy") then
		UI.Toast("Você está sendo perseguido! Fuja correndo!", Color3.fromRGB(255, 120, 120))
		return
	end
	if player:GetAttribute("Carrying") then
		UI.Toast("Leve a fruta andando! Não dá para teleportar carregando.", Color3.fromRGB(255, 140, 120))
		return
	end
	if os.clock() - lastHome < 3 then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	local plot = findHomePlot()
	local pad = plot and plotPad(plot)
	if not pad then
		UI.Toast("Não encontrei o seu ninho 😕", Color3.fromRGB(255, 140, 120))
		return
	end
	lastHome = os.clock()
	-- mesmo ponto onde o servidor coloca o jogador ao nascer (12 studs à frente do ninho)
	character:PivotTo(pad.CFrame * CFrame.new(0, 3.7, -12) * CFrame.Angles(0, math.pi, 0))
	root.AssemblyLinearVelocity = Vector3.zero
	UI.Toast("🏠 De volta ao ninho!", Color3.fromRGB(255, 200, 120))
end

----------------------------------------------------------------------
-- HUD
----------------------------------------------------------------------
local function createHud()
	-- Dinheiro (canto inferior esquerdo)
	local money = new("Frame", {
		Name = "Money",
		Size = UDim2.fromOffset(360, 206),
		Position = UDim2.new(0, 16, 1, -12),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	refs.money = money
	local coinRow = new("Frame", {
		Name = "CoinRow",
		Size = UDim2.fromOffset(360, 62),
		BackgroundTransparency = 1,
		Parent = money,
	}, { new("UIScale", { Name = "Bounce" }) })
	refs.coinRow = coinRow
	label({ Size = UDim2.fromOffset(62, 62), Text = "💵", Rotation = -12, StrokeThickness = 0, Parent = coinRow })
	refs.coins = label({
		Size = UDim2.fromOffset(290, 58),
		Position = UDim2.fromOffset(68, 2),
		Text = "$0",
		TextColor3 = MONEY_GREEN,
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 3.5,
		Parent = coinRow,
	})
	refs.cps = label({
		Size = UDim2.fromOffset(220, 28),
		Position = UDim2.fromOffset(70, 60),
		Text = "+$0/s",
		TextColor3 = Color3.fromRGB(200, 255, 185),
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 3,
		Parent = money,
	})
	-- Força: número laranja grande + "+X/golpe" logo ao lado
	local strengthRow = new("Frame", {
		Name = "StrengthRow",
		Size = UDim2.fromOffset(360, 46),
		Position = UDim2.fromOffset(0, 88),
		BackgroundTransparency = 1,
		Parent = money,
	}, {
		new("UIScale", { Name = "Bounce" }),
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	refs.strengthRow = strengthRow
	label({ Size = UDim2.fromOffset(48, 46), Text = "💪", Rotation = -8, StrokeThickness = 0, LayoutOrder = 1, Parent = strengthRow })
	refs.strength = label({
		Size = UDim2.fromOffset(0, 44),
		AutomaticSize = Enum.AutomaticSize.X,
		TextScaled = false,
		TextSize = 40,
		Text = "0",
		TextColor3 = Color3.fromRGB(255, 165, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 3.5,
		LayoutOrder = 2,
		Parent = strengthRow,
	})
	refs.strengthGain = label({
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		TextScaled = false,
		TextSize = 22,
		Text = "",
		TextColor3 = Color3.fromRGB(255, 215, 150),
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 2.5,
		LayoutOrder = 3,
		Parent = strengthRow,
	})
	-- Velocidade: número azul + "vel. X" (velocidade de andar) logo ao lado
	local speedRow = new("Frame", {
		Name = "SpeedRow",
		Size = UDim2.fromOffset(360, 38),
		Position = UDim2.fromOffset(0, 134),
		BackgroundTransparency = 1,
		Parent = money,
	}, {
		new("UIScale", { Name = "Bounce" }),
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	refs.speedRow = speedRow
	label({ Size = UDim2.fromOffset(48, 38), Text = "⚡", Rotation = -8, StrokeThickness = 0, LayoutOrder = 1, Parent = speedRow })
	refs.speed = label({
		Size = UDim2.fromOffset(0, 36),
		AutomaticSize = Enum.AutomaticSize.X,
		TextScaled = false,
		TextSize = 32,
		Text = "0",
		TextColor3 = Color3.fromRGB(110, 215, 255),
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 3.5,
		LayoutOrder = 2,
		Parent = speedRow,
	})
	refs.walkSpeed = label({
		Size = UDim2.fromOffset(0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		TextScaled = false,
		TextSize = 20,
		Text = "",
		TextColor3 = Color3.fromRGB(200, 240, 255),
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 2.5,
		LayoutOrder = 3,
		Parent = speedRow,
	})
	label({ Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(16, 172), Text = "🪓", StrokeThickness = 0, Parent = money })
	refs.stats = label({
		Size = UDim2.fromOffset(310, 26),
		Position = UDim2.fromOffset(54, 176),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 3,
		Parent = money,
	})

	-- Botão da base + instrução (topo, ao centro)
	local home = button({ Name = "Home", Text = "Base", Icon = "🏠", Color = ORANGE, Size = UDim2.fromOffset(150, 50), Position = UDim2.new(0.5, -80, 0, 6), AnchorPoint = Vector2.new(0.5, 0), Parent = gui })
	home.MouseButton1Click:Connect(goHome)
	refs.home = home
	-- "Fazenda": abre o teleporte para as zonas (ao lado da Base)
	local farm = button({ Name = "Farm", Text = "Fazenda", Icon = "🌳", Color = GREEN, Size = UDim2.fromOffset(150, 50), Position = UDim2.new(0.5, 80, 0, 6), AnchorPoint = Vector2.new(0.5, 0), Parent = gui })
	farm.MouseButton1Click:Connect(function()
		UI.Open("Teleport")
	end)
	refs.farm = farm

	refs.banner = label({
		Name = "Banner",
		Size = UDim2.fromOffset(460, 26),
		Position = UDim2.new(0.5, 0, 0, 62),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = "",
		StrokeThickness = 2.5,
		Parent = gui,
	})
	local bannerScale = new("UIScale", { Parent = refs.banner })
	TweenService:Create(bannerScale, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.03 }):Play()
	refs.subBanner = label({
		Name = "SubBanner",
		Size = UDim2.fromOffset(400, 17),
		Position = UDim2.new(0.5, 0, 0, 90),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = "",
		TextColor3 = GOLD,
		StrokeThickness = 2.5,
		Parent = gui,
	})

	-- Notificações (abaixo da instrução, deixando espaço para o aviso do chefe em y≈150)
	refs.toasts = new("Frame", {
		Name = "Toasts",
		Size = UDim2.fromOffset(620, 180),
		Position = UDim2.new(0.5, 0, 0, 196),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = gui,
	}, { new("UIListLayout", { Padding = UDim.new(0, 2), HorizontalAlignment = Enum.HorizontalAlignment.Center }) })

	-- Menu principal (esquerda)
	local side = new("Frame", {
		Name = "Side",
		Size = UDim2.fromOffset(224, 240),
		Position = UDim2.new(0, 16, 0, 64),
		AnchorPoint = Vector2.new(0, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	}, { new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	-- telas baixas: encolhe o menu e o bloco de dinheiro para não se sobreporem
	do
		local sideScale = new("UIScale", { Parent = side })
		local function fit()
			local cam = workspace.CurrentCamera
			local h = cam and cam.ViewportSize.Y or 720
			local sc = math.clamp((h - 40) / 640, 0.7, 1)
			sideScale.Scale = sc
			local money = gui:FindFirstChild("Money")
			if money then
				local ms = money:FindFirstChild("FitScale") or new("UIScale", { Name = "FitScale", Parent = money })
				ms.Scale = sc
			end
		end
		fit()
		task.defer(fit)
		if workspace.CurrentCamera then
			workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
		end
	end
	local defs = {
		{ "Shop", "Loja", "🛒", GREEN, -2 },
		{ "Index", "Índice", "📖", BLUE, 1.5 },
		{ "Gift", "Presente", "🎁", PINK, -1 },
	}
	for i, def in ipairs(defs) do
		local b = button({ Name = def[1], Text = def[2], Icon = def[3], Color = def[4], Size = UDim2.fromOffset(212, 68), Rotation = def[5], Radius = 16, BorderThickness = 4, LayoutOrder = i, Parent = side })
		b.MouseButton1Click:Connect(function()
			if def[1] == "Gift" then
				action("ClaimGift")
			else
				UI.Open(def[1])
			end
		end)
		refs["side" .. def[1]] = b
	end
	-- contagem do presente, pequena, no canto do botão
	refs.giftCaption = label({ Name = "Caption", Size = UDim2.fromOffset(110, 24), Position = UDim2.new(1, -4, 1, 6), AnchorPoint = Vector2.new(1, 1), Text = "...", StrokeThickness = 3, ZIndex = 5, Parent = refs.sideGift })

	-- Presente e renascer (direita): botões quadrados com legenda embaixo
	local right = new("Frame", {
		Name = "RightMenu",
		Size = UDim2.fromOffset(96, 560),
		-- mais para cima: começa logo abaixo dos ícones do Roblox no canto
		Position = UDim2.new(1, -16, 0, 62),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	}, { new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	local function squareButton(name, emoji, caption, color, order, onClick)
		local holder = new("Frame", { Name = name, Size = UDim2.fromOffset(96, 106), BackgroundTransparency = 1, LayoutOrder = order, Parent = right })
		local b = button({ Name = "Button", Text = emoji, Color = color, Radius = 18, StrokeThickness = 0, Size = UDim2.fromOffset(80, 80), Position = UDim2.new(0.5, 0, 0, 0), AnchorPoint = Vector2.new(0.5, 0), Parent = holder })
		b.Label.Size = UDim2.new(1, -14, 0.8, 0)
		b.MouseButton1Click:Connect(onClick)
		local cap = label({ Name = "Caption", Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 80), Text = caption, StrokeThickness = 3, Parent = holder })
		return b, cap
	end
	refs.sideRebirth = squareButton("Rebirth", "♻️", "Renascer", PURPLE, 2, function()
		UI.Open("Rebirth")
	end)
	-- ovos recolhidos (mochila de ovos)
	refs.sideEggs, refs.eggsCaption = squareButton("Eggs", "🥚", "Ovos", Color3.fromRGB(235, 80, 80), -2, function()
		UI.Open("Eggs")
	end)
	refs.sidePets = squareButton("Pets", "🐾", "Pets", ORANGE, -1, function()
		UI.Open("Pets")
	end)
	-- telas baixas: encolhe a coluna para caber
	do
		local rs = new("UIScale", { Parent = right })
		local function fitRight()
			local cam = workspace.CurrentCamera
			local h = cam and cam.ViewportSize.Y or 720
			rs.Scale = math.clamp((h - 80) / 560, 0.55, 1)
		end
		fitRight()
		if workspace.CurrentCamera then
			workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitRight)
		end
	end
	-- recompensa diária (bolinha vermelha quando dá para resgatar)
	refs.sideDaily, refs.dailyCaption = squareButton("Daily", "📅", "Diário", Color3.fromRGB(90, 200, 255), 0, function()
		UI.Open("Daily")
	end)
	local dot = new("Frame", {
		Name = "RedDot",
		Size = UDim2.fromOffset(24, 24),
		Position = UDim2.new(1, 2, 0, -2),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = Color3.fromRGB(255, 50, 50),
		Visible = false,
		ZIndex = 5,
		Parent = refs.sideDaily,
	}, { corner(12), border(3), new("UIScale", { Name = "Pulse" }) })
	label({ Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Text = "!", StrokeThickness = 2, ZIndex = 6, Parent = dot })
	TweenService:Create(dot.Pulse, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.2 }):Play()
	refs.dailyDot = dot

	-- Progresso do ovo (embaixo, acima da barra de itens do Roblox)
	local egg = new("Frame", {
		Name = "EggProgress",
		Size = UDim2.fromOffset(460, 50),
		Position = UDim2.new(0.5, 0, 1, -86),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Visible = false, -- barra de XP do ovo removida (pedido)
		Parent = gui,
	})
	refs.egg = egg
	local bar = new("Frame", {
		Name = "Bar",
		Size = UDim2.new(1, 0, 0, 44),
		Position = UDim2.fromOffset(0, 3),
		BackgroundColor3 = Color3.fromRGB(45, 45, 70),
		Parent = egg,
	}, { corner(22), border(4) })
	local clip = new("Frame", {
		Name = "Clip",
		Size = UDim2.fromScale(0, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = bar,
	})
	refs.eggClip = clip
	refs.eggFill = new("Frame", {
		Name = "Fill",
		Size = UDim2.new(0, 460, 1, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = clip,
	}, { corner(22) })
	refs.eggGradient = new("UIGradient", { Color = Widgets.shade(Color3.fromRGB(255, 195, 40)), Rotation = 90, Parent = refs.eggFill })
	refs.eggText = label({ Size = UDim2.new(1, -90, 0, 30), Position = UDim2.new(0.5, 20, 0.5, 0), AnchorPoint = Vector2.new(0.5, 0.5), Text = "", StrokeThickness = 3, ZIndex = 2, Parent = bar })
	refs.eggIcon = label({ Size = UDim2.fromOffset(70, 70), Position = UDim2.new(0, -22, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Text = "🥚", Rotation = -10, StrokeThickness = 0, ZIndex = 3, Parent = egg })

	-- Cartão do treino / esteira (aparece perto do seu tronco de treino ou da sua esteira)
	local card = new("Frame", {
		Name = "TrainCard",
		Size = UDim2.fromOffset(340, 214),
		Position = UDim2.new(1, -16, 1, -16),
		AnchorPoint = Vector2.new(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Visible = false,
		Parent = gui,
	}, {
		corner(20),
		border(4.5),
		new("UIGradient", { Name = "Back", Color = ColorSequence.new(Color3.fromRGB(255, 246, 228), Color3.fromRGB(255, 205, 150)), Rotation = 90 }),
		new("UIScale", { Name = "Pop" }),
	})
	refs.trainCard = card
	-- faixa do título ("Treine sua força!" / "Corra na esteira!")
	local head = new("Frame", {
		Name = "Head",
		Size = UDim2.new(1, -16, 0, 40),
		Position = UDim2.fromOffset(8, 8),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = card,
	}, { corner(14), border(3), new("UIGradient", { Name = "Gradient", Color = Widgets.shade(ORANGE), Rotation = 90 }) })
	refs.cardHead = head
	refs.trainTitle = label({ Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Text = "💪 Treine sua força!", StrokeThickness = 3, Parent = head })
	refs.cardLevel = label({ Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 52), Text = "", StrokeThickness = 2.5, Parent = card })
	local trainBar, setBar = Widgets.progressBar({ Size = UDim2.new(1, -24, 0, 36), Position = UDim2.fromOffset(12, 78), Color = GREEN, Radius = 16, Parent = card })
	refs.trainBar = trainBar
	refs.setTrainBar = setBar
	refs.trainGain = label({ Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(12, 118), Text = "", TextColor3 = Color3.fromRGB(255, 240, 210), StrokeThickness = 2.5, Parent = card })
	refs.trainNext = label({ Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(12, 139), Text = "", TextColor3 = GOLD, StrokeThickness = 2.5, Parent = card })
	-- botão "Melhorar GRÁTIS" dentro de um suporte que pulsa (o botão já tem seu próprio UIScale de apertar)
	local holder = new("Frame", {
		Name = "UpgradeHolder",
		Size = UDim2.new(1, -24, 0, 46),
		Position = UDim2.new(0.5, 0, 1, -8),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = card,
	})
	local pulse = new("UIScale", { Name = "Pulse", Parent = holder })
	TweenService:Create(pulse, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.07 }):Play()
	local upgrade = button({ Name = "Upgrade", Text = "Melhorar GRÁTIS!", Icon = "⬆️", Color = GREEN, Size = UDim2.fromOffset(316, 46), Parent = holder })
	upgrade.Size = UDim2.fromScale(1, 1)
	upgrade.MouseButton1Click:Connect(function()
		local t = TRACKS[refs.cardMode or "train"] or TRACKS.train
		action(t.action)
	end)
	refs.trainUpgrade = holder
	refs.trainUpgradeButton = upgrade
	refs.trainWait = Widgets.pill({ Text = "Continue treinando!", Color = GRAY, Size = UDim2.new(1, -24, 0, 42), Position = UDim2.new(0.5, 0, 1, -10), AnchorPoint = Vector2.new(0.5, 1), Parent = card })
	refs.trainWait.Visible = false
	refs.trainMax = Widgets.pill({ Text = "⭐ TREINO NO MÁXIMO", Color = GOLD, Size = UDim2.new(1, -24, 0, 46), Position = UDim2.new(0.5, 0, 1, -8), AnchorPoint = Vector2.new(0.5, 1), Parent = card })
	refs.trainMax.Visible = false

	-- Painel "Conteúdo do ovo" (aparece perto do seu ninho)
	local eggPanel = new("Frame", {
		Name = "EggContents",
		Size = UDim2.fromOffset(230, 394),
		Position = UDim2.new(1, -122, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Visible = false,
		Parent = gui,
	}, {
		corner(20),
		border(4.5),
		new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(70, 60, 120), Color3.fromRGB(35, 30, 70)), Rotation = 90 }),
		new("UIScale", { Name = "Pop" }),
	})
	refs.eggPanel = eggPanel
	local eggHead = new("Frame", {
		Name = "Head",
		Size = UDim2.new(1, -12, 0, 28),
		Position = UDim2.fromOffset(6, 6),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = eggPanel,
	}, { corner(14), border(3), new("UIGradient", { Name = "Gradient", Color = Widgets.shade(PINK), Rotation = 90 }) })
	label({ Size = UDim2.new(1, -16, 0, 20), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Text = "Conteúdo do ovo", StrokeThickness = 2.5, Parent = eggHead })
	local eggIconBox = new("Frame", {
		Size = UDim2.fromOffset(46, 46),
		Position = UDim2.fromOffset(10, 40),
		BackgroundColor3 = Color3.fromRGB(190, 220, 255),
		Parent = eggPanel,
	}, { corner(12), border(2.5) })
	refs.eggPanelIcon = eggIconBox
	refs.eggPanelTier = label({ Size = UDim2.new(1, -70, 0, 22), Position = UDim2.fromOffset(62, 40), Text = "", TextXAlignment = Enum.TextXAlignment.Left, StrokeThickness = 2.5, Parent = eggPanel })
	refs.eggPanelName = label({ Size = UDim2.new(1, -70, 0, 16), Position = UDim2.fromOffset(62, 64), Text = "", TextColor3 = Color3.fromRGB(220, 220, 255), TextXAlignment = Enum.TextXAlignment.Left, StrokeThickness = 2, Parent = eggPanel })
	local _, setEggBar = Widgets.progressBar({ Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 92), Color = GREEN, Radius = 10, BorderThickness = 2.5, Parent = eggPanel })
	refs.setEggPanelBar = setEggBar
	refs.eggPanelLuck = label({ Size = UDim2.new(1, -20, 0, 15), Position = UDim2.fromOffset(10, 117), Text = "", TextColor3 = Color3.fromRGB(150, 255, 140), StrokeThickness = 2, Parent = eggPanel })
	local odds = new("Frame", {
		Name = "Odds",
		Size = UDim2.new(1, -20, 0, 154),
		Position = UDim2.fromOffset(10, 136),
		BackgroundColor3 = Color3.fromRGB(20, 18, 40),
		BackgroundTransparency = 0.35,
		Parent = eggPanel,
	}, {
		corner(10),
		new("UIListLayout", { Padding = UDim.new(0, 0), SortOrder = Enum.SortOrder.LayoutOrder }),
		new("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
	})
	refs.eggOdds = odds
	-- linha compacta "Melhorar ninho": Nível N > N+1 • A > B XP/s • [$custo]
	local nestRow = new("Frame", {
		Name = "NestUpgrade",
		Size = UDim2.new(1, -20, 0, 44),
		Position = UDim2.fromOffset(10, 296),
		BackgroundColor3 = Color3.fromRGB(25, 30, 70),
		BackgroundTransparency = 0.2,
		Parent = eggPanel,
	}, { corner(10), border(2) })
	refs.nestUpLevel = label({ Size = UDim2.new(0.6, -6, 0, 18), Position = UDim2.fromOffset(6, 4), Text = "", TextColor3 = Color3.fromRGB(130, 255, 120), TextXAlignment = Enum.TextXAlignment.Left, StrokeThickness = 2, Parent = nestRow })
	refs.nestUpRate = label({ Size = UDim2.new(0.6, -6, 0, 15), Position = UDim2.fromOffset(6, 24), Text = "", TextColor3 = Color3.fromRGB(200, 220, 255), TextXAlignment = Enum.TextXAlignment.Left, StrokeThickness = 2, Parent = nestRow })
	local nestUp = button({ Name = "UpgradeNest", Text = "", Color = GREEN, Size = UDim2.new(0.4, -4, 1, -8), Position = UDim2.new(1, -4, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Radius = 8, BorderThickness = 2.5, StrokeThickness = 2, Parent = nestRow })
	nestUp.MouseButton1Click:Connect(function()
		local st = nestState()
		if st and st.nestNextCost == nil then
			return
		end
		action("UpgradeNest", focusNest) -- o ninho que o painel está mostrando
	end)
	refs.nestRow = nestRow
	refs.nestUpButton = nestUp
	local collect = button({ Name = "Collect", Text = "Pegar ovo", Icon = "🧺", Color = GREEN, Size = UDim2.new(1, -20, 0, 38), Position = UDim2.new(0.5, 0, 1, -8), AnchorPoint = Vector2.new(0.5, 1), Radius = 10, Parent = eggPanel })
	collect.MouseButton1Click:Connect(function()
		action("CollectEgg", focusNest)
	end)
	refs.eggCollect = collect

	-- Cartão do cercado (aparece perto do seu cercado)
	local pen = new("Frame", {
		Name = "PenCard",
		Size = UDim2.fromOffset(340, 236),
		-- à esquerda da coluna de botões da direita (96 de largura + margens), no meio da altura
		Position = UDim2.new(1, -124, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Visible = false,
		Parent = gui,
	}, {
		corner(20),
		border(4.5),
		new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(230, 255, 225), Color3.fromRGB(150, 225, 140)), Rotation = 90 }),
		new("UIScale", { Name = "Pop" }),
	})
	refs.penCard = pen
	local penHead = new("Frame", {
		Size = UDim2.new(1, -16, 0, 40),
		Position = UDim2.fromOffset(8, 8),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = pen,
	}, { corner(14), border(3), new("UIGradient", { Color = Widgets.shade(GREEN), Rotation = 90 }) })
	refs.penTitle = label({ Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Text = "🏡 Cercado", StrokeThickness = 3, Parent = penHead })
	refs.penInfo = label({ Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 54), Text = "", StrokeThickness = 2.5, Parent = pen })
	refs.penNext = label({ Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(12, 80), Text = "", TextColor3 = GOLD, StrokeThickness = 2.5, Parent = pen })
	refs.penTimers = label({ Size = UDim2.new(1, -24, 0, 40), Position = UDim2.fromOffset(12, 104), Text = "", TextWrapped = true, TextColor3 = Color3.fromRGB(255, 245, 225), StrokeThickness = 2.5, Parent = pen })
	refs.penEggs = label({ Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(12, 146), Text = "", TextColor3 = Color3.fromRGB(200, 240, 255), StrokeThickness = 2.5, Parent = pen })
	local penUp = button({ Name = "Upgrade", Text = "Melhorar", Icon = "⬆️", Color = GREEN, Size = UDim2.new(1, -24, 0, 48), Position = UDim2.new(0.5, 0, 1, -10), AnchorPoint = Vector2.new(0.5, 1), Parent = pen })
	penUp.MouseButton1Click:Connect(function()
		action("UpgradePen")
	end)
	refs.penUpgrade = penUp
	refs.penMax = Widgets.pill({ Text = "⭐ CERCADO NO MÁXIMO", Color = GOLD, Size = UDim2.new(1, -24, 0, 46), Position = UDim2.new(0.5, 0, 1, -10), AnchorPoint = Vector2.new(0.5, 1), Parent = pen })
	refs.penMax.Visible = false
end

----------------------------------------------------------------------
-- Chocar (animação)
----------------------------------------------------------------------
local hatching = false
function UI.PlayHatch(petKey, isNew, eggIndex, mutationInfo)
	local mutPet = type(mutationInfo) == "table" and { k = petKey, m = mutationInfo.m, s = mutationInfo.s } or nil
	local def = Config.Pets[petKey]
	local eggDef = Config.Eggs[eggIndex] or Config.Eggs[1]
	if not def or hatching then
		return
	end
	hatching = true
	UI.Close()
	local overlay = new("Frame", {
		Name = "Hatch",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 50,
		Parent = gui,
	})
	TweenService:Create(overlay, TweenInfo.new(0.3), { BackgroundTransparency = 0.35 }):Play()
	-- segurança: se um modelo falhar no meio, a tela escura não fica para sempre
	task.delay(8, function()
		if overlay.Parent then
			overlay:Destroy()
			hatching = false
		end
	end)
	local holder = new("Frame", {
		Size = UDim2.fromOffset(320, 320),
		Position = UDim2.fromScale(0.5, 0.45),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 51,
		Parent = overlay,
	})
	local eggVf = Widgets.eggViewport(eggDef, { Parent = holder, pet = petKey })
	eggVf.ZIndex = 52
	-- tremedeira crescente
	for i = 1, 14 do
		eggVf.Rotation = (i % 2 == 0 and 1 or -1) * (4 + i * 1.2)
		task.wait(0.09 - i * 0.003)
	end
	eggVf:Destroy()
	local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 60, Parent = overlay })
	TweenService:Create(flash, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()

	local rarity = { color = rarityColor(def.rarity) }
	local rays = new("Frame", {
		Size = UDim2.fromOffset(420, 420),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = rarity.color,
		BackgroundTransparency = 0.6,
		ZIndex = 51,
		Parent = holder,
	}, { corner(210) })
	local petVf, model = Widgets.petViewport(def, { Parent = holder, pet = mutPet })
	petVf.ZIndex = 53
	Widgets.spin(model, 1.5)
	local scale = new("UIScale", { Scale = 0.2, Parent = holder })
	TweenService:Create(scale, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	local spinConn = RunService.RenderStepped:Connect(function(dt)
		rays.Rotation += dt * 40
	end)

	label({ Size = UDim2.fromOffset(600, 56), Position = UDim2.new(0.5, 0, 0.45, 180), AnchorPoint = Vector2.new(0.5, 0), Text = mutPet and Widgets.petDisplayName(mutPet, def) or def.name, StrokeThickness = 3, ZIndex = 55, Parent = overlay })
	local hatchCps = (tonumber(def.cps) or 0) * (mutPet and Widgets.mutationMult(mutPet) or 1)
	label({ Size = UDim2.fromOffset(600, 36), Position = UDim2.new(0.5, 0, 0.45, 236), AnchorPoint = Vector2.new(0.5, 0), Text = rarityName(def.rarity) .. (tonumber(def.chance) and (" • " .. pctFine(def.chance)) or "") .. " • $" .. Format.Short(hatchCps) .. "/s", TextColor3 = rarity.color, ZIndex = 55, Parent = overlay })
	-- etiquetas de mutação: "🦣 GIGANTE" "✨ NEON"
	local hatchTags = mutPet and Widgets.mutationTags(mutPet) or {}
	for i, tag in ipairs(hatchTags) do
		local tl = label({ Size = UDim2.fromOffset(300, 40), Position = UDim2.new(0.5, (i - (#hatchTags + 1) / 2) * 260, 0.45, -150), AnchorPoint = Vector2.new(0.5, 0), Text = tag.text, TextColor3 = tag.color, StrokeThickness = 3, ZIndex = 56, Parent = overlay })
		local sc = new("UIScale", { Scale = 0.3, Parent = tl })
		TweenService:Create(sc, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	if isNew then
		label({ Size = UDim2.fromOffset(220, 46), Position = UDim2.new(0.5, 0, 0.45, -200), AnchorPoint = Vector2.new(0.5, 0), Text = "✨ NOVO! ✨", TextColor3 = Color3.fromRGB(255, 230, 80), ZIndex = 55, Parent = overlay })
	end

	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		spinConn:Disconnect()
		overlay:Destroy()
		hatching = false
	end
	local catcher = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 70, Parent = overlay })
	task.delay(0.8, function()
		catcher.MouseButton1Click:Connect(close)
	end)
	task.delay(3.5, close)
end

----------------------------------------------------------------------
-- Atualização
----------------------------------------------------------------------
local function refreshCoins()
	local coins = player:GetAttribute("Coins") or 0
	local cps = player:GetAttribute("CPS") or 0
	refs.coins.Text = "$" .. Format.Short(coins)
	refs.cps.Text = "+$" .. Format.Short(cps) .. "/s"
end

local lastStrength = nil
local function refreshStrength()
	if not refs.strength then
		return
	end
	local strength = getStrength()
	refs.strength.Text = Format.Short(strength)
	local gain = trainGain()
	refs.strengthGain.Text = gain and ("+%s/golpe"):format(Format.Short(gain)) or ""
	-- "pulo" quando a Força aumenta
	if lastStrength and strength > lastStrength then
		local scale = refs.strengthRow:FindFirstChild("Bounce")
		if scale then
			scale.Scale = 1.12
			TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
	end
	lastStrength = strength
end

local lastSpeed = nil
local function refreshSpeed()
	if not refs.speed then
		return
	end
	local speed = getSpeed()
	refs.speed.Text = Format.Short(speed)
	refs.walkSpeed.Text = "vel. " .. roundSpeed(getWalkBase())
	if lastSpeed and speed > lastSpeed then
		local scale = refs.speedRow:FindFirstChild("Bounce")
		if scale then
			scale.Scale = 1.12
			TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
	end
	lastSpeed = speed
end

local CARD_STYLE = {
	train = {
		title = "💪 Treine sua força!",
		name = "Treino",
		icon = "💪",
		head = ORANGE,
		top = Color3.fromRGB(255, 246, 228),
		bottom = Color3.fromRGB(255, 205, 150),
		max = "⭐ TREINO NO MÁXIMO",
		wait = "Golpeie o tronco para encher!",
	},
	tread = {
		title = "⚡ Corra na esteira!",
		name = "Esteira",
		icon = "⚡",
		head = BLUE,
		top = Color3.fromRGB(230, 246, 255),
		bottom = Color3.fromRGB(150, 200, 255),
		max = "⭐ ESTEIRA NO MÁXIMO",
		wait = "Corra na esteira para encher!",
	},
}

local function refreshTrainCard()
	local card = refs.trainCard
	if not card or not card.Visible then
		return
	end
	local mode = refs.cardMode or "train"
	local t = TRACKS[mode]
	local style = CARD_STYLE[mode]
	local st = trackState(t)
	refs.trainTitle.Text = style.title
	local headGradient = refs.cardHead:FindFirstChild("Gradient")
	if headGradient then
		headGradient.Color = Widgets.shade(style.head)
	end
	local back = card:FindFirstChild("Back")
	if back then
		back.Color = ColorSequence.new(style.top, style.bottom)
	end

	if st.maxed then
		refs.cardLevel.Text = ("%s Nível %d (máximo)"):format(style.name, st.level)
	elseif st.known then
		refs.cardLevel.Text = ("%s Nível %d ➜ %d"):format(style.name, st.level, st.level + 1)
	else
		refs.cardLevel.Text = ("%s Nível %d"):format(style.name, st.level)
	end

	-- barra: progresso para a PRÓXIMA ZONA (Força no tronco, Velocidade na esteira)
	local strength, speed = getStrength(), getSpeed()
	local zoneIndex, req, sreq = nextLockedZone(strength, speed)
	if zoneIndex then
		local zoneName = Config.Zones[zoneIndex].name
		local have, goal, what
		if mode == "train" then
			have, goal, what = strength, req or 0, "Força"
		else
			have, goal, what = speed, sreq or 0, "Velocidade"
		end
		local done = have >= goal
		local text = ("%s %s para %s: %s / %s%s"):format(style.icon, what, zoneName, Format.Short(have), Format.Short(goal), done and " ✔" or "")
		refs.setTrainBar(goal > 0 and have / goal or 1, text, done and Color3.fromRGB(110, 255, 90) or GREEN)
	else
		local text = hasZoneStrength() and (style.icon .. " Todas as zonas liberadas! 🌲") or (style.icon .. " " .. Format.Short(mode == "train" and strength or speed))
		refs.setTrainBar(1, text, GOLD)
	end

	local gain = trackGain(t)
	local levels = trackLevels(t)
	local nextGain = levels and levelGain(levels[st.level + 1]) or nil
	if mode == "train" then
		refs.trainGain.Text = gain and ("+%s Força por golpe no tronco"):format(Format.Short(gain)) or "Golpeie o tronco para ganhar Força!"
		if nextGain and not st.maxed then
			refs.trainNext.Text = ("Próximo nível: +%s Força por golpe"):format(Format.Short(nextGain))
		else
			refs.trainNext.Text = ("💪 Força %s"):format(Format.Short(strength))
		end
	else
		local tickSec = (Config.Treadmill and Config.Treadmill.tick) or 0.5
		refs.trainGain.Text = gain and ("+%s Velocidade a cada %ss correndo"):format(Format.Short(gain), tostring(tickSec)) or "Corra na esteira para ganhar Velocidade!"
		if nextGain and not st.maxed then
			refs.trainNext.Text = ("Próximo: +%s ⚡ • vel. %s"):format(Format.Short(nextGain), roundSpeed(getWalkBase()))
		else
			refs.trainNext.Text = ("⚡ Velocidade %s • vel. %s"):format(Format.Short(speed), roundSpeed(getWalkBase()))
		end
	end

	-- botão: "Melhorar $X" (verde se dá para pagar, vermelho se não); servidor antigo: GRÁTIS
	local canUpgrade = not st.maxed and (st.cost ~= nil or st.ready)
	refs.trainUpgrade.Visible = canUpgrade
	if st.cost then
		refs.trainUpgradeButton.Label.Text = "Melhorar $" .. Format.Short(st.cost)
		Widgets.setButtonColor(refs.trainUpgradeButton, st.ready and GREEN or RED)
	else
		refs.trainUpgradeButton.Label.Text = "Melhorar GRÁTIS!"
		Widgets.setButtonColor(refs.trainUpgradeButton, GREEN)
	end
	refs.trainMax.Visible = st.maxed
	refs.trainMax.Label.Text = style.max
	refs.trainWait.Visible = not canUpgrade and not st.maxed
	if st.need then
		refs.trainWait.Label.Text = ("Faltam %s %s"):format(Format.Short(math.max(0, st.need - st.progress)), style.icon)
	else
		refs.trainWait.Label.Text = style.wait
	end
end

-- Mostra/esconde um cartão flutuante com o "pop" de escala.
local function popVisible(frame, visible, refresh)
	if not frame or frame.Visible == visible then
		return
	end
	frame.Visible = visible
	if visible then
		local pop = frame:FindFirstChild("Pop")
		if pop then
			pop.Scale = 0.6
			TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		if refresh then
			refresh()
		end
	end
end

-- Painel "Conteúdo do ovo": nível (nome + cor), pontos / próximo nível, sorte e chances.
local lastOddsKey = nil
local lastEggIconKey = nil
local function refreshEggPanel()
	local panel = refs.eggPanel
	if not panel or not panel.Visible then
		return
	end
	local st = nestState()
	if not st then
		refs.eggPanelTier.Text = "Ovo"
		refs.eggPanelName.Text = ""
		refs.setEggPanelBar(0, "Traga frutas!", GREEN)
		refs.eggPanelLuck.Text = ""
		refs.nestRow.Visible = false
		return
	end
	local color = levelColor(st.level, st.maxLevel)
	refs.eggPanelTier.Text = ("Lv %d/%d"):format(st.level, st.maxLevel)
	refs.eggPanelTier.TextColor3 = color
	refs.eggPanelName.Text = (st.eggDef and st.eggDef.name) or "Ovo"
	if nestIsMax(st) then
		refs.setEggPanelBar(1, "MÁX", color)
	else
		local xp = nestXpNow(st)
		refs.setEggPanelBar(xp / st.need, ("%s / %s XP"):format(Format.Short(xp), Format.Short(st.need)), levelColor(st.level + 1, st.maxLevel))
	end
	refs.eggPanelLuck.Text = st.xpPerSec > 0 and ("+%s XP/s"):format(Format.Short(st.xpPerSec)) or "Frutas dão XP ao ovo"

	-- melhoria do ninho
	local nl = st.nestLevel
	refs.nestRow.Visible = nl ~= nil
	if nl then
		local maxed = st.nestNextCost == nil or (st.nestMaxLevel ~= nil and nl >= st.nestMaxLevel)
		if maxed then
			refs.nestUpLevel.Text = ("Ninho Nível %d"):format(nl)
			refs.nestUpRate.Text = ("%s XP/s"):format(Format.Short(st.xpPerSec))
			refs.nestUpButton.Label.Text = "MÁX"
			Widgets.setButtonColor(refs.nestUpButton, GRAY)
		else
			refs.nestUpLevel.Text = ("Nível %d > %d"):format(nl, nl + 1)
			refs.nestUpRate.Text = ("%s > %s XP/s"):format(Format.Short(st.xpPerSec), Format.Short(st.nextXpPerSec or st.xpPerSec))
			refs.nestUpButton.Label.Text = "$" .. Format.Short(st.nestNextCost)
			Widgets.setButtonColor(refs.nestUpButton, getCoins() >= st.nestNextCost and GREEN or GRAY)
		end
	end

	local iconKey = tostring(st.egg)
	if iconKey ~= lastEggIconKey then
		lastEggIconKey = iconKey
		clear(refs.eggPanelIcon)
		Widgets.eggViewport(st.eggDef, { Parent = refs.eggPanelIcon })
	end
	refs.eggPanelIcon.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.4)

	-- a lista de chances só é refeita quando muda o ovo ou o nível
	local oddsKey = ("%s|%d|%d"):format(tostring(st.egg), st.level, type(st.odds) == "table" and #st.odds or 0)
	if oddsKey == lastOddsKey then
		return
	end
	lastOddsKey = oddsKey
	clear(refs.eggOdds)
	local odds = eggOdds(st.egg, st.level, st.luck, st.odds)
	local rowH = math.clamp(math.floor(150 / math.max(1, #odds)), 14, 22)
	for i, e in ipairs(odds) do
		local row = new("Frame", { Size = UDim2.new(1, 0, 0, rowH), BackgroundTransparency = 1, LayoutOrder = i, Parent = refs.eggOdds })
		local name = rarityName(e.rarity)
		if e.pet and Config.Pets[e.pet] then
			name = Config.Pets[e.pet].name
		end
		local c = rarityColor(e.rarity)
		label({ Size = UDim2.new(0.6, 0, 1, -2), Text = name, TextColor3 = c, TextXAlignment = Enum.TextXAlignment.Left, StrokeThickness = 1.5, Parent = row })
		label({ Size = UDim2.new(0.4, 0, 1, -2), Position = UDim2.fromScale(0.6, 0), Text = pctFine(e.chance), TextColor3 = c, TextXAlignment = Enum.TextXAlignment.Right, StrokeThickness = 1.5, Parent = row })
	end
end

-- Cartão do cercado: nível, chocadeiras, pets e "Melhorar $Z" (ou MAX).
local function refreshPenCard()
	local card = refs.penCard
	if not card or not card.Visible or not data then
		return
	end
	local level = tonumber(data.PenLevel) or 1
	local maxLevel = tonumber(data.PenMaxLevel) or (Config.Pen and Config.Pen.levels and #Config.Pen.levels) or level
	local slots = penSlots()
	local cap = penCap()
	refs.penTitle.Text = ("🏡 Cercado Nível %d"):format(level)
	refs.penInfo.Text = ("Ovos chocando: %d • Pets: %s"):format(slots, cap and tostring(cap) or "?")
	local nextLvl = Config.Pen and Config.Pen.levels and Config.Pen.levels[level + 1]
	local cost = tonumber(data.PenNextCost) or (type(nextLvl) == "table" and nextLvl.cost) or nil
	local maxed = level >= maxLevel or cost == nil
	if not maxed and type(nextLvl) == "table" then
		refs.penNext.Text = ("Próximo: %s ovos • %s pets"):format(tostring(nextLvl.slots or "?"), tostring(nextLvl.pets or "?"))
	else
		refs.penNext.Text = maxed and "⭐ Nível máximo!" or ""
	end
	-- cronômetros das chocadeiras
	local parts = {}
	for slot = 1, slots do
		local inc = incubators[slot]
		if inc then
			local left = inc.readyAt - os.clock()
			table.insert(parts, ("%d: %s"):format(slot, left <= 0 and "PRONTO!" or Format.Time(left)))
		else
			table.insert(parts, ("%d: livre"):format(slot))
		end
	end
	refs.penTimers.Text = #parts > 0 and ("🥚 " .. table.concat(parts, "   ")) or ""
	refs.penEggs.Text = ("Ovos na mochila: %d"):format(#eggInv())
	refs.penUpgrade.Visible = not maxed
	refs.penMax.Visible = maxed
	if not maxed then
		refs.penUpgrade.Label.Text = "Melhorar $" .. Format.Short(cost)
		Widgets.setButtonColor(refs.penUpgrade, getCoins() >= cost and GREEN or RED)
	end
end

-- mode: "train", "tread" ou nil (esconde)
local function showTrainCard(mode)
	local card = refs.trainCard
	if not card then
		return
	end
	local visible = mode ~= nil
	if visible and refs.cardMode ~= mode then
		refs.cardMode = mode
		if card.Visible then
			refreshTrainCard()
		end
	end
	if card.Visible == visible then
		return
	end
	card.Visible = visible
	if visible then
		local pop = card:FindFirstChild("Pop")
		if pop then
			pop.Scale = 0.6
			TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		refreshTrainCard()
	end
end

-- Tronco de treino do jogador: Model em workspace.Plots com TrainingStump == true e Owner == UserId.
local function isMine(inst)
	local owner = inst:GetAttribute("Owner")
	return owner == player.UserId or owner == tostring(player.UserId)
end

-- Procura (com cache) um Model meu em workspace.Plots marcado com o atributo `attr` = true.
local function mineFinder(attr)
	local cached, lastSearch = nil, 0
	return function()
		if cached and cached:IsDescendantOf(Workspace) and cached:GetAttribute(attr) == true and isMine(cached) then
			return cached
		end
		cached = nil
		if os.clock() - lastSearch < 1.5 then
			return nil
		end
		lastSearch = os.clock()
		local folder = Workspace:FindFirstChild("Plots")
		if not folder then
			return nil
		end
		for _, d in ipairs(folder:GetDescendants()) do
			if d:IsA("Model") and d:GetAttribute(attr) == true and isMine(d) then
				cached = d
				return d
			end
		end
		return nil
	end
end
local findTrainStump = mineFinder("TrainingStump")
local findTreadmill = mineFinder("Treadmill")
local findPen = mineFinder("Pen")

-- Perto do cercado: dentro do piso (PenFloor) com folga, ou perto do centro do modelo.
local function nearPen(pen, pos, margin)
	local floor = pen:FindFirstChild("PenFloor", true)
	if floor and floor:IsA("BasePart") then
		local o = floor.CFrame:PointToObjectSpace(pos)
		return math.abs(o.X) <= floor.Size.X / 2 + margin and math.abs(o.Z) <= floor.Size.Z / 2 + margin and math.abs(o.Y) < 20
	end
	return (pen:GetPivot().Position - pos).Magnitude <= 18 + margin
end

-- Ovo do ninho no terreno (parte "Egg" com o EggGui)
local eggCache = { plot = nil, egg = nil }
local function plotEgg(plot)
	if not plot then
		return nil
	end
	if eggCache.plot == plot and eggCache.egg and eggCache.egg:IsDescendantOf(plot) then
		return eggCache.egg
	end
	local found = nil
	local egg = plot:FindFirstChild("Egg")
	if egg and egg:IsA("BasePart") then
		found = egg
	else
		for _, d in ipairs(plot:GetDescendants()) do
			if d.Name == "Egg" and d:IsA("BasePart") and d:FindFirstChild("EggGui") then
				found = d
				break
			end
		end
	end
	eggCache.plot, eggCache.egg = plot, found
	return found
end

-- Peças "Egg" dos ninhos do terreno (com NestIndex). São fixas: a busca pelo terreno inteiro
-- só é refeita ao trocar de terreno, se alguma sumir, ou a cada 5 s.
local nestParts = { plot = nil, list = {}, at = 0 }
local function plotNestEggs(plot)
	local valid = nestParts.plot == plot and os.clock() - nestParts.at < 5
	if valid then
		for _, d in ipairs(nestParts.list) do
			if not d:IsDescendantOf(plot) then
				valid = false
				break
			end
		end
	end
	if not valid then
		local list = {}
		for _, d in ipairs(plot:GetDescendants()) do
			if d.Name == "Egg" and d:IsA("BasePart") and d:GetAttribute("NestIndex") then
				table.insert(list, d)
			end
		end
		nestParts.plot, nestParts.list, nestParts.at = plot, list, os.clock()
	end
	return nestParts.list
end

-- Perto da esteira: dentro do retângulo da esteira (Belt) com uma folga.
local function nearTreadmill(treadmill, pos, margin)
	local belt = treadmill:FindFirstChild("Belt", true)
	if belt and belt:IsA("BasePart") then
		local o = belt.CFrame:PointToObjectSpace(pos)
		return math.abs(o.X) <= belt.Size.X / 2 + margin and math.abs(o.Z) <= belt.Size.Z / 2 + margin and math.abs(o.Y) < 12
	end
	return (treadmill:GetPivot().Position - pos).Magnitude <= 10 + margin
end

-- Terreno (filho direto de workspace.Plots) que contém o tronco
local function stumpPlot(stump)
	local folder = Workspace:FindFirstChild("Plots")
	local node = stump
	while node and node.Parent and node.Parent ~= folder do
		node = node.Parent
	end
	return (node and node.Parent == folder) and node or nil
end

-- Barra de baixo: "Lv X • xp/need" do ovo no ninho (o XP sobe sozinho com o XP/s).
local lastEggBarText = nil
local function refreshEggBar(nest)
	nest = nest or nestState()
	if not nest or not refs.eggClip then
		return
	end
	local ratio, text
	if nestIsMax(nest) then
		ratio = 1
		text = ("Lv %d • MÁX"):format(nest.level)
	else
		local xp = nestXpNow(nest)
		ratio = math.clamp(xp / nest.need, 0, 1)
		text = ("Lv %d • %s/%s"):format(nest.level, Format.Short(xp), Format.Short(nest.need))
	end
	if text == lastEggBarText then
		return
	end
	lastEggBarText = text
	TweenService:Create(refs.eggClip, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(ratio, 1) }):Play()
	refs.eggGradient.Color = Widgets.shade(levelColor(nest.level + (ratio < 1 and 1 or 0), nest.maxLevel))
	refs.eggIcon.Text = "🥚"
	refs.eggText.Text = text
end

-- Instrução do topo: muda conforme o que o jogador deve fazer agora.
local function refreshBanner()
	if not refs.banner then
		return
	end
	local carrying = player:GetAttribute("Carrying")
	local newEggs = data ~= nil and type(data.NestEgg) == "table"
	local eggReady = data and not newEggs and type(data.Growth) == "number" and type(data.EggRequired) == "number" and data.Growth >= data.EggRequired
	local text, color, sub
	local holdingEgg = player:GetAttribute("HoldingEgg")
	local holdingPet = player:GetAttribute("HoldingPet")
	if holdingEgg then
		text, color = "CLIQUE NO CHÃO DO CERCADO ONDE QUER O OVO", Color3.fromRGB(255, 220, 120)
		sub = tostring(holdingEgg)
	elseif holdingPet then
		text, color = "ENTRE NO CERCADO E CLIQUE PARA SOLTAR", Color3.fromRGB(150, 255, 120)
		sub = tostring(holdingPet)
	elseif newEggs and not carrying and anyIncubatorReady() then
		text, color = "OVO PRONTO NO CERCADO!", Color3.fromRGB(150, 255, 120)
	elseif newEggs and not carrying and inBase and #eggInv() > 0 and freeIncubators() > 0 then
		text, color = "COLOQUE O OVO NO CHÃO DO CERCADO", Color3.fromRGB(255, 220, 120)
	elseif eggReady then
		text, color = "OVO PRONTO! VOLTE AO NINHO", Color3.fromRGB(150, 255, 120)
	elseif carrying then
		local name, value = string.match(carrying, "^(.-)|(.*)$")
		text, color = "LEVE A FRUTA AO NINHO", Color3.new(1, 1, 1)
		sub = ("🍎 %s  +%s XP"):format(name or carrying, value or "?")
	else
		local zoneIndex, req, sreq = nextLockedZone()
		local trainSt, treadSt = trackState(TRACKS.train), trackState(TRACKS.tread)
		-- aviso de melhoria grátis só no servidor antigo (agora as melhorias custam moedas)
		if inBase and trainSt.cost == nil and trainSt.ready and not trainSt.maxed then
			text, color = "MELHORE O TREINO GRÁTIS", Color3.fromRGB(120, 255, 100)
		elseif inBase and treadSt.cost == nil and treadSt.ready and not treadSt.maxed then
			text, color = "MELHORE A ESTEIRA GRÁTIS", Color3.fromRGB(120, 255, 100)
		elseif zoneIndex and inBase then
			local zoneName = Config.Zones[zoneIndex].name
			if getStrength() < (req or 0) then
				text, color = "TREINE NO TRONCO", Color3.fromRGB(255, 175, 60)
			else
				text, color = "CORRA NA ESTEIRA", Color3.fromRGB(120, 220, 255)
			end
			sub = ("💪 %s / %s"):format(Format.Short(getStrength()), Format.Short(req or 0))
			if sreq and sreq > 0 then
				sub ..= ("   ⚡ %s / %s"):format(Format.Short(getSpeed()), Format.Short(sreq))
			end
			sub ..= "  ➜ " .. zoneName
		else
			-- dica básica só para quem ainda não tem pets (menos texto na tela)
			if not (data and type(data.Pets) == "table" and next(data.Pets) ~= nil) then
				text = isTouch and "SEGURE PARA CORTAR" or "SEGURE O CLIQUE PARA CORTAR"
				color = Color3.new(1, 1, 1)
			end
		end
	end
	-- durante a perseguição do chefe o aviso dele (BossClient) ocupa o topo
	local chased = player:GetAttribute("ChasedBy") ~= nil
	refs.banner.Text = text or ""
	refs.banner.TextColor3 = color or Color3.new(1, 1, 1)
	refs.banner.Visible = text ~= nil and not chased
	refs.subBanner.Text = sub or ""
	refs.subBanner.Visible = sub ~= nil and not chased
	refs.home.Visible = not chased
	if refs.farm then
		refs.farm.Visible = not chased
	end
end

function UI.Update(newData)
	data = newData
	nestSnapAt = os.clock()
	if type(newData) == "table" and type(newData.Nests) == "table" and type(newData.Nests[focusNest]) == "table" then
		newData.NestEgg = newData.Nests[focusNest]
	end
	giftReadyAt = os.clock() + (data.GiftReadyIn or 0)
	-- recompensa diária: cronômetro local até o próximo resgate
	local daily = dailyInfo()
	if daily and daily.canClaim ~= true and type(daily.nextIn) == "number" then
		dailyNextAt = os.clock() + daily.nextIn
	else
		dailyNextAt = nil
	end
	-- ganhos offline: popup só na primeira vez que o snapshot traz OfflinePending
	if not offlineShown and type(data.OfflinePending) == "table" and (tonumber(data.OfflinePending.coins) or 0) > 0 then
		offlineShown = true
		task.spawn(showOfflinePopup, data.OfflinePending)
	end
	-- ao entrar, abre o diário se der para resgatar
	if not dailyAutoShown and daily then
		dailyAutoShown = true
		if daily.canClaim == true then
			task.delay(1.2, function()
				if currentPanel == nil and dailyCanClaim() then
					UI.Open("Daily")
				end
			end)
		end
	end
	readIncubators()
	local nest = nestState()
	if nest then
		refreshEggBar(nest)
	elseif type(data.Growth) == "number" and type(data.EggRequired) == "number" then
		local egg = Config.Eggs[data.Egg] or Config.Eggs[1]
		local ratio = math.clamp(data.Growth / math.max(1, data.EggRequired), 0, 1)
		TweenService:Create(refs.eggClip, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(ratio, 1) }):Play()
		refs.eggGradient.Color = Widgets.shade(ratio >= 1 and Color3.fromRGB(80, 225, 80) or Color3.fromRGB(255, 195, 40))
		refs.eggIcon.Text = ratio >= 1 and "🐣" or "🥚"
		refs.eggText.Text = ratio >= 1 and "PRONTO! Volte ao ninho!" or (("%s  %s / %s"):format(egg.name, Format.Short(data.Growth), Format.Short(data.EggRequired)))
	end
	if refs.eggsCaption then
		local n = #eggInv()
		refs.eggsCaption.Text = n > 0 and ("Ovos (%d)"):format(n) or "Ovos"
	end
	refs.stats.Text = ("%s  •  ⚔ %s  •  x%s"):format(Config.Axes[data.Axe].name, Format.Short(data.Damage), tostring(data.Mult))
	refreshCoins()
	refreshStrength()
	refreshSpeed()
	refreshTrainCard()
	refreshEggPanel()
	refreshPenCard()
	refreshBanner()
	if currentPanel and panels[currentPanel] then
		local panel = panels[currentPanel]
		local sig = panelSignature(currentPanel)
		if sig == nil or sig ~= panel.lastSig then
			panel.build()
			panel.lastSig = sig
		elseif currentPanel == "Shop" then
			refreshShopPrices()
		end
	end
end

function UI.GetData()
	return data
end

function UI.Init()
	gui = new("ScreenGui", {
		Name = "MachadoEOvoUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	-- escala para telas pequenas (celular)
	uiScale = new("UIScale", { Parent = gui })
	local function rescale()
		local camera = Workspace.CurrentCamera
		if camera then
			local size = camera.ViewportSize
			uiScale.Scale = math.clamp(math.min(size.X / 1100, size.Y / 720) * 0.8, 0.48, 0.95)
		end
		-- a barra do ovo fica sempre ~76px reais acima da barra de itens do Roblox (que não escala)
		local eggOffset = math.max(86, 78 / uiScale.Scale)
		if refs.egg then
			refs.egg.Position = UDim2.new(0.5, 0, 1, -eggOffset)
		end
		-- no celular o canto direito tem o botão de pular: o cartão fica acima da barra do ovo
		for _, card in ipairs({ refs.trainCard, refs.penCard }) do
			if isTouch then
				card.AnchorPoint = Vector2.new(0.5, 1)
				-- acima do botão "BALANÇO AUTOMÁTICO" (vai até 166px reais da borda; não escala)
				card.Position = UDim2.new(0.5, 0, 1, -math.max(eggOffset + 62, 174 / uiScale.Scale))
			else
				card.AnchorPoint = Vector2.new(1, 1)
				card.Position = UDim2.new(1, -16, 1, -16)
			end
		end
	end

	createHud()
	createShop()
	createPets()
	createIndex()
	createRebirth()
	createEggs()
	createTeleport()
	createDaily()

	rescale()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end

	player:GetAttributeChangedSignal("Coins"):Connect(function()
		refreshCoins()
		refreshTrainCard()
		refreshPenCard()
		-- atualiza só as cores dos preços (as moedas mudam todo segundo)
		if currentPanel == "Shop" then
			refreshShopPrices()
		elseif currentPanel == "Rebirth" then
			buildRebirth()
		end
	end)
	player:GetAttributeChangedSignal("Strength"):Connect(function()
		refreshStrength()
		refreshTrainCard()
		refreshBanner()
		-- a lista de zonas só é refeita quando alguma zona libera/tranca
		local shop = panels.Shop
		if currentPanel == "Shop" and shopTab == "Zones" and shop and shop.zoneCount ~= unlockedCount() then
			buildShop()
		end
		local tp = panels.Teleport
		if currentPanel == "Teleport" and tp and tp.zoneCount ~= unlockedCount() then
			buildTeleport()
		end
	end)
	player:GetAttributeChangedSignal("Following"):Connect(function()
		if currentPanel == "Pets" then
			buildPets()
		end
	end)
	player:GetAttributeChangedSignal("Speed"):Connect(function()
		refreshBanner()
		local shop = panels.Shop
		if currentPanel == "Shop" and shopTab == "Zones" and shop and shop.zoneCount ~= unlockedCount() then
			buildShop()
		end
	end)
	-- níveis e progresso do treino/esteira (atributos novos; podem não existir em servidores antigos)
	local function onTrackChanged(levelChanged)
		refreshStrength()
		refreshSpeed()
		refreshTrainCard()
		refreshBanner()
		if levelChanged and currentPanel == "Shop" and shopTab == "Train" then
			buildShop()
		end
	end
	for _, key in ipairs({ "TrainLevel", "TreadLevel", "TrainNeed", "TreadNeed", "TrainNextCost", "TreadNextCost" }) do
		player:GetAttributeChangedSignal(key):Connect(function()
			onTrackChanged(true)
		end)
	end
	for _, key in ipairs({ "TrainProgress", "TreadProgress" }) do
		player:GetAttributeChangedSignal(key):Connect(function()
			onTrackChanged(false)
		end)
	end
	for _, key in ipairs({ "Speed", "WalkBase" }) do
		player:GetAttributeChangedSignal(key):Connect(function()
			refreshSpeed()
			refreshTrainCard()
			if key == "WalkBase" and currentPanel == "Shop" and shopTab == "Zones" then
				buildShop()
			end
		end)
	end
	player:GetAttributeChangedSignal("CPS"):Connect(refreshCoins)
	player:GetAttributeChangedSignal("Carrying"):Connect(refreshBanner)
	player:GetAttributeChangedSignal("HoldingEgg"):Connect(refreshBanner)
	player:GetAttributeChangedSignal("HoldingPet"):Connect(refreshBanner)
	player:GetAttributeChangedSignal("ChasedBy"):Connect(refreshBanner)
	refreshCoins()
	refreshStrength()
	refreshSpeed()
	refreshBanner()

	-- perto do tronco de treino? dentro do terreno? (a cada 0,25 s)
	task.spawn(function()
		local range = (Config.Training and Config.Training.range) or 14
		local lastIncReady = false
		while gui.Parent do
			local near, nearTread, base = false, false, false
			local nearNest, nearPenNow = false, false
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				local stump = findTrainStump()
				if stump then
					local pivot = stump:GetPivot().Position
					near = (root.Position - pivot).Magnitude <= range + 2
				end
				local treadmill = findTreadmill()
				nearTread = player:GetAttribute("OnTreadmill") == true or (treadmill ~= nil and nearTreadmill(treadmill, root.Position, 6))
				local plot = (stump and stumpPlot(stump)) or findHomePlot()
				-- ninho liberado mais perto (o painel do ovo mostra esse ninho)
				local bestD, bestI = math.huge, nil
				if plot then
					for _, d in ipairs(plotNestEggs(plot)) do
						local idx = d:GetAttribute("NestIndex")
						if idx and idx <= ((data and data.NestsUnlocked) or 1) then
							local off = d.Position - root.Position
							local dist = Vector3.new(off.X, 0, off.Z).Magnitude
							if dist < bestD and math.abs(off.Y) < 20 then
								bestD, bestI = dist, idx
							end
						end
					end
				end
				if bestI == nil then
					local eggPart = plotEgg(plot)
					if eggPart then
						local d = eggPart.Position - root.Position
						bestD, bestI = Vector3.new(d.X, 0, d.Z).Magnitude, 1
					end
				end
				nearNest = bestI ~= nil and bestD <= 14
				if nearNest and bestI ~= focusNest then
					focusNest = bestI
					if data and type(data.Nests) == "table" and type(data.Nests[focusNest]) == "table" then
						data.NestEgg = data.Nests[focusNest]
					end
				end
				local pen = findPen()
				if pen then
					nearPenNow = nearPen(pen, root.Position, 6)
				end
				local pad = plot and plotPad(plot)
				if pad then
					local offset = pad.CFrame:PointToObjectSpace(root.Position)
					base = math.abs(offset.X) <= pad.Size.X / 2 + 4 and math.abs(offset.Z) <= pad.Size.Z / 2 + 4 and math.abs(offset.Y) < 30
				end
			end
			local mode = nil
			local penVisible = data ~= nil and nearPenNow and (data.PenLevel ~= nil or Config.Pen ~= nil)
			if data ~= nil and not penVisible then
				if player:GetAttribute("OnTreadmill") == true then
					mode = "tread"
				elseif near then
					mode = "train"
				elseif nearTread then
					mode = "tread"
				end
			end
			showTrainCard(mode)
			-- a melhoria do cercado agora fica na placa do portão (no mundo)
			popVisible(refs.penCard, false, refreshPenCard)
			refreshPenCard() -- cronômetros das chocadeiras
			if currentPanel == "Eggs" and panels.Eggs and panels.Eggs.tick then
				panels.Eggs.tick()
			end
			popVisible(refs.eggPanel, data ~= nil and nearNest and type(data.NestEgg) == "table" and currentPanel == nil, refreshEggPanel)
			if data ~= nil and type(data.NestEgg) == "table" then
				refreshEggBar() -- XP/s sobe sozinho entre snapshots
				refreshEggPanel()
			end
			if anyIncubatorReady() ~= lastIncReady then
				lastIncReady = anyIncubatorReady()
				refreshBanner()
			end
			if base ~= inBase then
				inBase = base
				refreshBanner()
			end
			task.wait(0.25)
		end
	end)

	-- lembra em qual ninho o personagem nasce (para o botão 🏠 Base)
	if player.Character then
		task.spawn(rememberSpawnPlot, player.Character)
	end
	player.CharacterAdded:Connect(rememberSpawnPlot)

	-- timer do presente
	task.spawn(function()
		local wiggle = 0
		while gui.Parent do
			local remaining = giftReadyAt - os.clock()
			local b, cap = refs.sideGift, refs.giftCaption
			if b and cap and data then
				if remaining <= 0 then
					cap.Text = "PRONTO!"
					cap.TextColor3 = GOLD
					wiggle += 1
					TweenService:Create(b, TweenInfo.new(0.25, Enum.EasingStyle.Sine), { Rotation = (wiggle % 2 == 0) and -8 or 8 }):Play()
				else
					cap.Text = Format.Time(remaining)
					cap.TextColor3 = Color3.new(1, 1, 1)
					b.Rotation = 0
				end
			end
			-- diário: bolinha vermelha + legenda (PRONTO! / contagem)
			if refs.dailyDot and refs.dailyCaption then
				local daily = dailyInfo()
				local can = dailyCanClaim()
				refs.dailyDot.Visible = can
				if not daily then
					refs.dailyCaption.Text = "Diário"
					refs.dailyCaption.TextColor3 = Color3.new(1, 1, 1)
				elseif can then
					refs.dailyCaption.Text = "PRONTO!"
					refs.dailyCaption.TextColor3 = GOLD
				else
					refs.dailyCaption.Text = dailyNextAt and hms(dailyNextAt - os.clock()) or "Diário"
					refs.dailyCaption.TextColor3 = Color3.new(1, 1, 1)
				end
				local panel = panels.Daily
				if currentPanel == "Daily" and panel then
					if can ~= panel.claim.Visible then
						buildDaily()
					elseif not can and daily then
						panel.wait.Label.Text = "Volte em " .. hms(dailyNextAt and (dailyNextAt - os.clock()) or 0)
					end
				end
			end
			task.wait(0.5)
		end
	end)
end

return UI
