--!nocheck
-- Configuração central do jogo "Machado & Ovo".
-- Tudo o que é balanceamento (preços, vida das árvores, pets, ovos) fica aqui.

local Config = {}

Config.GameName = "Machado & Ovo"
Config.DataStoreName = "MachadoEOvo_v1"

Config.MaxPets = 60
Config.MaxEquipped = 3
Config.SellMultiplier = 2 -- vender a fruta rende valor * 2 moedas
Config.GiftCooldown = 600 -- segundos entre presentes grátis
Config.AutosaveInterval = 120
Config.ChopRange = 18
Config.ChopCooldown = 0.35
Config.PickupLockSeconds = 6 -- só quem cortou pode pegar a fruta nesse tempo
Config.FruitDespawn = 90
Config.RebirthBaseCost = 1e9
Config.RebirthCostGrowth = 4
Config.RebirthBonus = 0.5 -- +50% de moedas / dano / crescimento por renascimento
Config.DeletePetRefund = 30 -- liberar um pet devolve cps * 30 moedas

----------------------------------------------------------------------
-- Raridades
----------------------------------------------------------------------
Config.RarityOrder = { "Comum", "Incomum", "Raro", "Épico", "Lendário", "Mítico", "Secreto", "Supremo", "Celestial" }
-- mult = renda do pet (x renda do Comum da zona); power = poder (dano) do pet equipado
-- UserIds com painel de ADM (o dono do jogo e o Studio já são ADM)
Config.Admins = {}
-- altura (studs) de um pet Comum; o jogador R15 tem ~5. Raridade multiplica (size).
Config.PetBaseHeight = 4.5

Config.Rarities = {
	["Comum"] = { color = Color3.fromRGB(205, 210, 215), power = 0.05, mult = 1, rank = 1, size = 1 },
	["Incomum"] = { color = Color3.fromRGB(90, 230, 90), power = 0.1, mult = 3, rank = 2, size = 1.2 },
	["Raro"] = { color = Color3.fromRGB(70, 170, 255), power = 0.2, mult = 10, rank = 3, size = 1.5 },
	["Épico"] = { color = Color3.fromRGB(190, 80, 255), power = 0.4, mult = 40, rank = 4, size = 2 },
	["Lendário"] = { color = Color3.fromRGB(255, 190, 40), power = 0.8, mult = 150, rank = 5, size = 3 },
	["Mítico"] = { color = Color3.fromRGB(255, 70, 70), power = 1.6, mult = 600, rank = 6, size = 3.8 },
	["Secreto"] = { color = Color3.fromRGB(255, 80, 200), power = 3, mult = 2500, rank = 7, size = 4.6 },
	["Supremo"] = { color = Color3.fromRGB(190, 255, 40), power = 6, mult = 12000, rank = 8, size = 5.4 },
	["Celestial"] = { color = Color3.fromRGB(120, 230, 255), power = 12, mult = 60000, rank = 9, size = 6.2 },
}

----------------------------------------------------------------------
-- Tamanhos de fruta (sorteados quando a árvore cai)
----------------------------------------------------------------------
Config.FruitSizes = {
	{ name = "Normal", chance = 70, mult = 1, scale = 1, color = Color3.fromRGB(255, 255, 255) },
	{ name = "Grande", chance = 20, mult = 3, scale = 1.5, color = Color3.fromRGB(120, 230, 120) },
	{ name = "Gigante", chance = 8, mult = 10, scale = 2.2, color = Color3.fromRGB(255, 200, 60) },
	{ name = "MEGA", chance = 2, mult = 50, scale = 3.1, color = Color3.fromRGB(255, 80, 200) },
}

----------------------------------------------------------------------
-- Machados (dano por golpe)
----------------------------------------------------------------------
Config.Axes = {
	{ name = "Machado de Madeira", damage = 1, price = 0, color = Color3.fromRGB(150, 105, 60) },
	{ name = "Machado de Pedra", damage = 4, price = 3000, color = Color3.fromRGB(140, 140, 145) },
	{ name = "Machado de Ferro", damage = 15, price = 25000, color = Color3.fromRGB(200, 205, 215) },
	{ name = "Machado de Ouro", damage = 60, price = 250000, color = Color3.fromRGB(255, 200, 40) },
	{ name = "Machado de Diamante", damage = 250, price = 3000000, color = Color3.fromRGB(90, 230, 255) },
	{ name = "Machado de Lava", damage = 1000, price = 40000000, color = Color3.fromRGB(255, 90, 20), neon = true },
	{ name = "Machado de Cristal", damage = 4000, price = 600000000, color = Color3.fromRGB(200, 120, 255), neon = true },
	{ name = "Machado Cósmico", damage = 16000, price = 10e9, color = Color3.fromRGB(40, 20, 90), neon = true },
	{ name = "Machado Rúnico", damage = 64000, price = 1.5e11, color = Color3.fromRGB(90, 255, 80), neon = true },
	{ name = "Machado Glacial", damage = 256000, price = 2.5e12, color = Color3.fromRGB(150, 235, 255), neon = true },
	{ name = "Machado do Vazio", damage = 1e6, price = 4e13, color = Color3.fromRGB(170, 60, 255), neon = true },
	{ name = "Machado Infernal", damage = 4e6, price = 6e14, color = Color3.fromRGB(255, 50, 10), neon = true },
}
-- Aura do personagem por machado (a partir do 3º): cor1, cor2, tamanho
Config.Auras = {
	[3] = { Color3.fromRGB(220, 225, 235), Color3.fromRGB(150, 160, 180), 5 },
	[4] = { Color3.fromRGB(255, 215, 60), Color3.fromRGB(255, 150, 30), 5.5 },
	[5] = { Color3.fromRGB(110, 235, 255), Color3.fromRGB(255, 255, 255), 6 },
	[6] = { Color3.fromRGB(255, 110, 20), Color3.fromRGB(255, 40, 10), 6.5 },
	[7] = { Color3.fromRGB(210, 130, 255), Color3.fromRGB(255, 160, 240), 7 },
	[8] = { Color3.fromRGB(120, 255, 255), Color3.fromRGB(255, 80, 230), 7.5 },
	[9] = { Color3.fromRGB(110, 255, 90), Color3.fromRGB(40, 160, 50), 8 },
	[10] = { Color3.fromRGB(170, 240, 255), Color3.fromRGB(80, 160, 255), 8.5 },
	[11] = { Color3.fromRGB(190, 80, 255), Color3.fromRGB(60, 10, 120), 9 },
	[12] = { Color3.fromRGB(255, 90, 20), Color3.fromRGB(255, 220, 60), 10 },
}

----------------------------------------------------------------------
-- Zonas de árvores: um corredor reto saindo da praça para o norte
-- (zonas 1-4: 176x150, zonas 5-8: 216x180, com um portal de 10 entre elas;
-- os centros são calculados logo depois da tabela)
----------------------------------------------------------------------
Config.Zones = {
	{
		name = "Floresta Verde",
		price = 0,
		center = Vector3.new(0, 0, -110),
		size = Vector3.new(176, 0, 150),
		ground = Color3.fromRGB(80, 200, 70),
		groundMaterial = Enum.Material.Grass,
		trunk = Color3.fromRGB(120, 80, 45),
		leaves = { Color3.fromRGB(60, 175, 55), Color3.fromRGB(105, 215, 70), Color3.fromRGB(40, 140, 50) },
		fruit = "Maçã",
		fruitColor = Color3.fromRGB(220, 35, 35),
		fruitNeon = false,
		treeHP = 8,
		fruitValue = 1,
		respawn = 6,
	},
	{
		name = "Bosque Nevado",
		price = 500,
		center = Vector3.new(0, 0, -220),
		size = Vector3.new(176, 0, 150),
		ground = Color3.fromRGB(235, 245, 255),
		groundMaterial = Enum.Material.Snow,
		trunk = Color3.fromRGB(95, 70, 50),
		leaves = { Color3.fromRGB(60, 130, 95), Color3.fromRGB(235, 245, 255), Color3.fromRGB(45, 110, 85) },
		fruit = "Fruta de Gelo",
		fruitColor = Color3.fromRGB(120, 205, 255),
		fruitNeon = false,
		treeHP = 60,
		fruitValue = 6,
		respawn = 7,
	},
	{
		name = "Vulcão",
		price = 10000,
		center = Vector3.new(0, 0, -330),
		size = Vector3.new(176, 0, 150),
		ground = Color3.fromRGB(70, 58, 56),
		groundMaterial = Enum.Material.Basalt,
		trunk = Color3.fromRGB(40, 30, 30),
		leaves = { Color3.fromRGB(255, 110, 30), Color3.fromRGB(230, 60, 20), Color3.fromRGB(255, 170, 40) },
		fruit = "Fruta de Magma",
		fruitColor = Color3.fromRGB(255, 120, 0),
		fruitNeon = true,
		treeHP = 450,
		fruitValue = 40,
		respawn = 8,
	},
	{
		name = "Jardim Cósmico",
		price = 150000,
		center = Vector3.new(0, 0, -440),
		size = Vector3.new(176, 0, 150),
		ground = Color3.fromRGB(85, 55, 140),
		groundMaterial = Enum.Material.Slate,
		trunk = Color3.fromRGB(30, 25, 60),
		leaves = { Color3.fromRGB(80, 240, 255), Color3.fromRGB(190, 90, 255), Color3.fromRGB(255, 120, 230) },
		fruit = "Fruta Estelar",
		fruitColor = Color3.fromRGB(255, 90, 220),
		fruitNeon = true,
		treeHP = 4000,
		fruitValue = 300,
		respawn = 9,
	},
	-- zonas 5..8: maiores (216x180), com os chefes gigantes
	{
		name = "Floresta Ancestral",
		price = 2e6,
		center = Vector3.new(0, 0, -565),
		size = Vector3.new(216, 0, 180),
		ground = Color3.fromRGB(70, 150, 60),
		groundMaterial = Enum.Material.Grass,
		trunk = Color3.fromRGB(85, 55, 35),
		leaves = { Color3.fromRGB(40, 120, 45), Color3.fromRGB(120, 200, 60), Color3.fromRGB(230, 90, 170) },
		fruit = "Fruta Rúnica",
		fruitColor = Color3.fromRGB(120, 255, 110),
		fruitNeon = true,
		treeHP = 30000,
		fruitValue = 2000,
		respawn = 9,
	},
	{
		name = "Recife Glacial",
		price = 3e7,
		center = Vector3.new(0, 0, -705),
		size = Vector3.new(216, 0, 180),
		ground = Color3.fromRGB(225, 215, 170),
		groundMaterial = Enum.Material.Sand,
		trunk = Color3.fromRGB(120, 170, 210),
		leaves = { Color3.fromRGB(150, 230, 255), Color3.fromRGB(90, 200, 230), Color3.fromRGB(255, 160, 200) },
		fruit = "Pérola Gelada",
		fruitColor = Color3.fromRGB(200, 245, 255),
		fruitNeon = true,
		treeHP = 200000,
		fruitValue = 15000,
		respawn = 10,
	},
	{
		name = "Abismo Estelar",
		price = 4e8,
		center = Vector3.new(0, 0, -845),
		size = Vector3.new(216, 0, 180),
		ground = Color3.fromRGB(40, 25, 70),
		groundMaterial = Enum.Material.Slate,
		trunk = Color3.fromRGB(20, 15, 40),
		leaves = { Color3.fromRGB(150, 60, 255), Color3.fromRGB(60, 200, 255), Color3.fromRGB(255, 90, 220) },
		fruit = "Fruta do Vazio",
		fruitColor = Color3.fromRGB(170, 80, 255),
		fruitNeon = true,
		treeHP = 1.5e6,
		fruitValue = 120000,
		respawn = 10,
	},
	{
		name = "Terras Infernais",
		price = 5e9,
		center = Vector3.new(0, 0, -985),
		size = Vector3.new(216, 0, 180),
		ground = Color3.fromRGB(60, 30, 25),
		groundMaterial = Enum.Material.Basalt,
		trunk = Color3.fromRGB(25, 15, 15),
		leaves = { Color3.fromRGB(255, 60, 20), Color3.fromRGB(255, 160, 30), Color3.fromRGB(180, 20, 20) },
		fruit = "Fruta Infernal",
		fruitColor = Color3.fromRGB(255, 70, 20),
		fruitNeon = true,
		treeHP = 1.2e7,
		fruitValue = 1e6,
		respawn = 11,
	},
}

-- centros em fila para o norte: cada zona começa 10 studs (o portal) depois da anterior
do
	local south = -60
	for _, zone in ipairs(Config.Zones) do
		zone.center = Vector3.new(0, 0, south - zone.size.Z / 2)
		south -= zone.size.Z + 10
	end
end

----------------------------------------------------------------------
-- Criaturas, ovos e pets
-- Cada zona tem 1 ovo e 9 criaturas (uma por raridade). Os nomes/modelos vêm
-- de Shared/Creatures (se existir); aqui ficam só os números.
----------------------------------------------------------------------
Config.ZoneFruitXP = { 10, 300, 9000, 270000, 8.1e6, 2.43e8, 7.3e9, 2.2e11 } -- XP de uma fruta Normal de cada zona
Config.ZonePetCPS = { 25, 1500, 90000, 5000000, 3e8, 1.8e10, 1e12, 6e13 } -- renda ($/s) do pet Comum de cada zona
for i, zone in ipairs(Config.Zones) do
	zone.fruitValue = Config.ZoneFruitXP[i] or zone.fruitValue
end

local Creatures
do
	local mod = script.Parent:FindFirstChild("Creatures")
	if mod then
		local ok, result = pcall(require, mod)
		if ok and type(result) == "table" then
			Creatures = result
		else
			warn("[Config] Creatures indisponível: " .. tostring(result))
		end
	end
end

-- Reserva (se Creatures faltar ou estiver incompleto)
local FALLBACK_EGGS = {
	{ name = "Ovo da Floresta", color = Color3.fromRGB(245, 230, 200), spots = Color3.fromRGB(110, 190, 80), material = Enum.Material.SmoothPlastic },
	{ name = "Ovo de Neve", color = Color3.fromRGB(200, 235, 255), spots = Color3.fromRGB(255, 255, 255), material = Enum.Material.Ice },
	{ name = "Ovo de Lava", color = Color3.fromRGB(60, 35, 30), spots = Color3.fromRGB(255, 110, 20), material = Enum.Material.CrackedLava },
	{ name = "Ovo Cósmico", color = Color3.fromRGB(60, 30, 120), spots = Color3.fromRGB(120, 255, 255), material = Enum.Material.Neon },
}
local FALLBACK_ZONE_NAME = { "da Floresta", "da Neve", "de Lava", "Cósmico" }

local function validZone(list)
	if type(list) ~= "table" or #list < #Config.RarityOrder then
		return false
	end
	for _, c in ipairs(list) do
		if type(c) ~= "table" or type(c.key) ~= "string" or c.key == "" then
			return false
		end
	end
	return true
end

local function pickColor(colors, i, default)
	if typeof(colors) == "Color3" then
		return colors
	end
	if type(colors) ~= "table" then
		return default
	end
	local c = colors[i] or (i == 1 and (colors.base or colors.primary or colors.shell or colors.main)) or (i == 2 and (colors.spot or colors.spots or colors.accent or colors.secondary))
	return typeof(c) == "Color3" and c or default
end

Config.Pets = {}
Config.Eggs = {}
for z = 1, #Config.Zones do
	local list = Creatures and Creatures.Zones and Creatures.Zones[z]
	if not validZone(list) then
		list = {}
		for r, rname in ipairs(Config.RarityOrder) do
			list[r] = { key = ("z%d_r%d"):format(z, r), name = ("%s %s"):format(rname, FALLBACK_ZONE_NAME[z] or tostring(z)), rarity = r }
		end
	end
	local fb = FALLBACK_EGGS[z] or FALLBACK_EGGS[1]
	local src = Creatures and Creatures.Eggs and Creatures.Eggs[z]
	local egg = {}
	if type(src) == "table" then
		for k, v in pairs(src) do
			egg[k] = v
		end
	end
	egg.name = type(egg.name) == "string" and egg.name or fb.name
	egg.key = type(egg.key) == "string" and egg.key or ("egg" .. z)
	egg.color = pickColor(egg.colors, 1, fb.color)
	egg.spots = pickColor(egg.colors, 2, fb.spots)
	egg.material = typeof(egg.material) == "EnumItem" and egg.material or fb.material
	egg.zone = z
	egg.unit = Config.ZoneFruitXP[z] or 1
	egg.pets = {}
	Config.Eggs[z] = egg
	for r = 1, #Config.RarityOrder do
		-- entrada de raridade r (ou a r-ésima da lista)
		local c = list[r]
		for _, e in ipairs(list) do
			if tonumber(e.rarity) == r then
				c = e
				break
			end
		end
		local def = {}
		for k, v in pairs(c) do
			def[k] = v
		end
		def.key = c.key
		def.color = def.color or c.c
		def.accent = def.accent or c.a
		def.name = type(c.name) == "string" and c.name or c.key
		def.rarityIndex = r
		def.rarity = Config.RarityOrder[r]
		def.zone = z
		def.egg = z
		def.cps = (Config.ZonePetCPS[z] or 1) * Config.Rarities[def.rarity].mult
		-- quanto mais rara, MAIOR a criatura
		-- (o tamanho do catálogo só dá ±10% de variação; quem manda é a raridade)
		def.size = (Config.Rarities[def.rarity].size or 1) * math.clamp((def.size or 1) / (0.6 + r * 0.18), 0.9, 1.1)
		Config.Pets[def.key] = def
		table.insert(egg.pets, { def.key, 0 })
	end
end

-- Criaturas Celestiais PAGAS (gamepass por criatura). Não saem de ovo.
-- Cada uma tem uma versão por zona (chave .. "_z" .. zona): o jogador sempre tem a da
-- maior zona que já liberou (nunca desce, nem ao renascer), com renda e poder de um
-- Celestial daquela zona x bonus. passId = 0: ainda sem gamepass (no Studio a compra é simulada).
Config.PaidPetBonus = 1.25
Config.PaidPets = {
	{ key = "cel_dragao", passId = 0, price = 799 },
	{ key = "cel_leao", passId = 0, price = 599 },
	{ key = "cel_fenix", passId = 0, price = 499 },
	{ key = "cel_kraken", passId = 0, price = 399 },
}
Config.PaidPetByKey = {}
do
	local cel = Config.Rarities["Celestial"]
	local paidList = (Creatures and Creatures.Paid) or {}
	for _, pp in ipairs(Config.PaidPets) do
		local c
		for _, e in ipairs(paidList) do
			if e.key == pp.key then
				c = e
			end
		end
		pp.name = (c and c.name) or pp.key
		pp.color = (c and c.a) or cel.color
		Config.PaidPetByKey[pp.key] = pp
		for z = 1, #Config.Zones do
			local def = {}
			for k, v in pairs(c or {}) do
				def[k] = v
			end
			def.key = pp.key .. "_z" .. z
			def.mesh = pp.key -- modelo 3D / catálogo da criatura base
			def.paid = pp.key
			def.name = pp.name
			def.color = def.color or (c and c.c)
			def.accent = def.accent or (c and c.a)
			def.rarityIndex = #Config.RarityOrder
			def.rarity = "Celestial"
			def.zone = z
			def.egg = nil
			def.cps = (Config.ZonePetCPS[z] or 1) * cel.mult * Config.PaidPetBonus
			def.powerMult = Config.PaidPetBonus
			def.size = cel.size * 1.05
			def.chance = 0
			Config.Pets[def.key] = def
		end
	end
end
-- chave do pet pago na zona z
function Config.PaidPetKey(base, z)
	return base .. "_z" .. math.clamp(math.floor(tonumber(z) or 1), 1, #Config.Zones)
end

-- Pets de saves antigos -> criatura da mesma zona e raridade mais próxima
-- [chave antiga] = { zona, raridade nova }
Config.LegacyPets = {
	pintinho = { 1, 1 }, coelho = { 1, 2 }, raposa = { 1, 3 }, coruja = { 1, 4 }, cervo_dourado = { 1, 5 },
	pinguim = { 2, 1 }, foca = { 2, 2 }, raposa_artica = { 2, 3 }, urso_polar = { 2, 4 }, dragao_gelo = { 2, 5 },
	salamandra = { 3, 1 }, golem_magma = { 3, 2 }, lobo_brasa = { 3, 3 }, fenix = { 3, 4 }, dragao_lava = { 3, 5 },
	alien = { 4, 1 }, estrela = { 4, 3 }, polvo_espacial = { 4, 4 }, unicornio_galaxia = { 4, 5 }, dragao_cosmico = { 4, 6 },
	lamina_voadora = { 5, 5 }, -- virou o T-Rex Ancestral
}
function Config.MigratePetKey(key)
	if type(key) ~= "string" then
		return nil
	end
	if Config.Pets[key] then
		return key
	end
	local zr = Config.LegacyPets[key]
	local z, r
	if zr then
		z, r = zr[1], zr[2]
	else
		z, r = string.match(key, "^z(%d+)_r(%d+)$")
		z, r = tonumber(z), tonumber(r)
	end
	local egg = z and Config.Eggs[z]
	local entry = egg and r and egg.pets[math.clamp(r, 1, #egg.pets)]
	return entry and entry[1] or nil
end

----------------------------------------------------------------------
-- Ovo do ninho: as frutas dão XP; o ovo sobe de nível (1..25) e com nível
-- maior as raridades altas ficam mais prováveis. O ninho também gera XP/s
-- sozinho (Config.Nest, melhorado com moedas).
----------------------------------------------------------------------
Config.EggMaxLevel = 25
Config.EggXPBase = { 50, 1500, 45000, 1350000, 4e7, 1.2e9, 3.6e10, 1.1e12 } -- XP do nível 1 -> 2 de cada ovo
Config.EggXPGrowth = 1.6 -- cada nível pede x1.6
Config.EggInvMax = 50

-- XP para ir de `level` a `level + 1` no ovo eggIndex
function Config.EggLevelNeed(eggIndex, level)
	local base = Config.EggXPBase[tonumber(eggIndex) or 1] or Config.EggXPBase[1]
	level = math.clamp(math.floor(tonumber(level) or 1), 1, Config.EggMaxLevel - 1)
	return math.floor(base * Config.EggXPGrowth ^ (level - 1))
end

-- Passa o XP que sobra para os próximos níveis do ovo `nest` ({ egg, level, xp }).
-- Devolve quantos níveis subiu. No nível máximo o XP fica cheio (= need).
function Config.EggApplyXP(nest)
	local gained = 0
	nest.level = math.clamp(math.floor(tonumber(nest.level) or 1), 1, Config.EggMaxLevel)
	local xp = tonumber(nest.xp) or 0
	if xp ~= xp or xp == math.huge or xp < 0 then
		xp = 0
	end
	while nest.level < Config.EggMaxLevel do
		local need = Config.EggLevelNeed(nest.egg, nest.level)
		if xp < need then
			break
		end
		xp -= need
		nest.level += 1
		gained += 1
	end
	if nest.level >= Config.EggMaxLevel then
		xp = math.min(xp, Config.EggLevelNeed(nest.egg, Config.EggMaxLevel))
	end
	nest.xp = xp
	return gained
end

-- Tempo na chocadeira (s) de um ovo de nível `level`: 15 s no Lv1 ... ~11 min no Lv25
function Config.EggHatchTime(level)
	level = math.clamp(math.floor(tonumber(level) or 1), 1, Config.EggMaxLevel)
	return math.floor(15 * 1.17 ^ (level - 1))
end

-- Chances (%) por raridade em alguns níveis; entre eles é interpolado (em log)
Config.EggOddsAnchors = {
	{ 1, { 70, 25, 4.2, 0.65, 0.12, 0.02, 0.004, 0.001, 0.0001 } },
	{ 2, { 40, 50, 8.5, 1.2, 0.25, 0.04, 0.008, 0.002, 0.0002 } },
	{ 4, { 15, 40, 38, 5.8, 1.0, 0.17, 0.03, 0.005, 0.0005 } },
	{ 8, { 4, 18, 45, 25, 6, 1.5, 0.3, 0.05, 0.005 } },
	{ 13, { 1, 6, 25, 38, 22, 6, 1.5, 0.3, 0.03 } },
	{ 19, { 0.2, 1.5, 8, 22, 35, 22, 8, 2, 0.2 } },
	{ 25, { 0.05, 0.3, 2, 8, 22, 35, 22, 8, 2.5 } },
}
local oddsCache = {}
-- { chance% x9 } (ordem das raridades) para o nível `level`
function Config.EggLevelOdds(level)
	level = math.clamp(math.floor(tonumber(level) or 1), 1, Config.EggMaxLevel)
	if oddsCache[level] then
		return oddsCache[level]
	end
	local anchors = Config.EggOddsAnchors
	local a, b = anchors[1], anchors[#anchors]
	for i = 1, #anchors - 1 do
		if level >= anchors[i][1] and level <= anchors[i + 1][1] then
			a, b = anchors[i], anchors[i + 1]
			break
		end
	end
	local t = b[1] > a[1] and (level - a[1]) / (b[1] - a[1]) or 0
	local w, total = {}, 0
	for r = 1, #Config.RarityOrder do
		local la, lb = math.log(a[2][r]), math.log(b[2][r])
		w[r] = math.exp(la + (lb - la) * t)
		total += w[r]
	end
	for r = 1, #w do
		w[r] = w[r] / total * 100
	end
	oddsCache[level] = w
	return w
end

-- "Conteúdo do ovo": { { key, name, rarity, rarityIndex, chance }, ... } em ordem de raridade
function Config.EggOdds(eggIndex, level)
	local egg = Config.Eggs[tonumber(eggIndex) or 1] or Config.Eggs[1]
	local chances = Config.EggLevelOdds(level)
	local list = {}
	for r, entry in ipairs(egg.pets) do
		local def = Config.Pets[entry[1]]
		table.insert(list, { key = entry[1], name = def.name, rarity = def.rarity, rarityIndex = r, chance = chances[r] })
	end
	return list
end

-- chance do Lv1 em cada pet (índice/loja)
for _, egg in ipairs(Config.Eggs) do
	local chances = Config.EggLevelOdds(1)
	for r, entry in ipairs(egg.pets) do
		entry[2] = chances[r]
		Config.Pets[entry[1]].chance = chances[r]
	end
end

-- Ninho: XP/s que o ovo ganha sozinho. Nível comprado com moedas (`cost` = preço para chegar nele).
Config.Nest = {
	levels = {
		{ xps = 2, cost = 0 },
		{ xps = 10, cost = 500 },
		{ xps = 40, cost = 5000 },
		{ xps = 150, cost = 40000 },
		{ xps = 600, cost = 300000 },
		{ xps = 2500, cost = 2500000 },
		{ xps = 10000, cost = 20000000 },
		{ xps = 40000, cost = 150000000 },
		{ xps = 160000, cost = 1e9 },
		{ xps = 650000, cost = 7.5e9 },
		{ xps = 2600000, cost = 50e9 },
		{ xps = 10000000, cost = 350e9 },
		{ xps = 40000000, cost = 2.5e12 },
		{ xps = 160000000, cost = 18e12 },
		{ xps = 650000000, cost = 125e12 },
	},
}

----------------------------------------------------------------------
-- Cercado (pen): área grande onde os pets andam + chocadeiras. Upgrade com moedas.
-- slots = chocadeiras, pets = quantos pets farmam no cercado
-- (o pet que segue o jogador também farma, fora dessa conta).
----------------------------------------------------------------------
Config.Pen = {
	levels = {
		{ slots = 3, pets = 3, cost = 0 },
		{ slots = 3, pets = 5, cost = 2000 },
		{ slots = 4, pets = 7, cost = 25000 },
		{ slots = 4, pets = 9, cost = 250000 },
		{ slots = 5, pets = 12, cost = 2500000 },
		{ slots = 5, pets = 15, cost = 25000000 },
		{ slots = 6, pets = 18, cost = 250000000 },
		{ slots = 6, pets = 22, cost = 2.5e9 },
		{ slots = 7, pets = 26, cost = 25e9 },
		{ slots = 8, pets = 30, cost = 250e9 },
	},
}

----------------------------------------------------------------------
-- Mapa
----------------------------------------------------------------------
-- Layout: praça no centro (0, 0, 0) com 96x96, corredor de zonas ao norte
-- (Zona 1 -> 4, uma atrás da outra) e os ninhos em duas colunas, uma de cada
-- lado da praça (x = ±122, três fileiras indo para o sul), com a entrada virada para ela.
-- Cada ninho tem 128x128 studs (ninho do ovo, treino, esteira e cercado dos pets).
Config.PlotPositions = {
	Vector3.new(-168, 0, -6),
	Vector3.new(168, 0, -6),
	Vector3.new(-168, 0, 88),
	Vector3.new(168, 0, 88),
	Vector3.new(-47, 0, 256),
	Vector3.new(47, 0, 256),
}
-- para onde a entrada de cada terreno aponta (nil = para a praça, no eixo X)
Config.PlotFacings = { nil, nil, nil, nil, Vector3.new(0, 0, -1), Vector3.new(0, 0, -1) }
Config.PlotSize = 84 -- largura do terreno
Config.PlotDepth = 220 -- profundidade (sobra terreno atrás do cercado para ele crescer)

-- Comprimento do cercado (para o fundo do terreno) em cada nível do cercado
Config.PenLengthBase = 40
Config.PenLengthPerLevel = 9
function Config.PenLength(level)
	return Config.PenLengthBase + (math.max(1, level or 1) - 1) * Config.PenLengthPerLevel
end

-- Ninhos do terreno: 4 ovos alimentados ao mesmo tempo. O 1º é grátis; os outros
-- são comprados em ordem (cada um bem mais caro que o anterior).
Config.NestSlotCosts = { 0, 50000, 5000000, 500000000 }
Config.NestSlots = #Config.NestSlotCosts

----------------------------------------------------------------------
-- Força e Treino
-- As zonas são liberadas pela Força (não mais por moedas). A Força sobe
-- golpeando o Tronco de Treino dentro do seu terreno.
-- Dano na árvore = machado.damage * (1 + Força / StrengthDamageDiv) * renasc. * (1 + poder dos pets)
----------------------------------------------------------------------
Config.StrengthDamageDiv = 50
-- Força mínima para cortar em cada zona (mesma ordem de Config.Zones)
Config.ZoneStrength = { 0, 1000, 15000, 200000, 2.5e6, 3e7, 4e8, 5e9 }
-- ⚡ Velocidade mínima para cada zona (precisa de Força E Velocidade).
-- WalkSpeedFor: 1000 -> ~25, 3000 -> ~42, 8000 -> 60 (perto da velocidade do boss da zona).
Config.ZoneSpeed = { 0, 1000, 3000, 8000, 20000, 50000, 120000, 300000 }
-- Vida das árvores com a Força (substitui Zones[i].treeHP). Pensado para
-- 8 a 15 golpes ao chegar na Força pedida com o machado "da época":
--   zona 1: Madeira, Força 0      -> 1 dano      -> 10 golpes
--   zona 2: Pedra,   Força 1K     -> 63 dano     -> ~13 golpes
--   zona 3: Ouro,    Força 15K    -> ~6.6K dano  -> ~9 golpes
--   zona 4: Diamante, Força 200K  -> ~240K dano  -> ~10 golpes
-- Cada machado acima do "da época" corta ~4x mais: 2 machados acima = 1 golpe.
--   zona 1: Madeira 10 golpes, Pedra 3, Ferro 1 | zona 2 (Pedra, 1K Força): 12 / Ferro 4 / Ouro 1
--   zona 3 (Ouro, 15K): 11 / Diamante 3 / Lava 1  | zona 4 (Diamante, 200K): 12 / Lava 3 / Cristal 1
Config.ZoneTreeHP = { 10, 1000, 200000, 12000000, 7e8, 4e10, 2.5e12, 1.5e14 }
for i, zone in ipairs(Config.Zones) do
	zone.treeHP = Config.ZoneTreeHP[i] or zone.treeHP
end

-- Multiplicador de treino de cada machado (mesma ordem de Config.Axes)
Config.AxeTrainMult = { 1, 1.5, 2, 3, 5, 8, 12, 20, 30, 45, 70, 100 }

-- Força por golpe no tronco = nível.gain * AxeTrainMult * renasc. * (1 + poder dos pets)
-- Golpear o tronco é GRÁTIS; os NÍVEIS do tronco (quanto de Força por golpe)
-- são comprados com moedas: `cost` = preço para chegar a esse nível (nível 1 = 0).
-- As zonas continuam liberando só com Força + Velocidade (nunca com moedas).
Config.Training = {
	cooldown = 0.35,
	range = 14,
	levels = {
		{ gain = 1, cost = 0 },
		{ gain = 2, cost = 2000 },
		{ gain = 4, cost = 12000 },
		{ gain = 7, cost = 60000 },
		{ gain = 12, cost = 250000 },
		{ gain = 20, cost = 1000000 },
		{ gain = 35, cost = 5000000 },
		{ gain = 60, cost = 25000000 },
		{ gain = 100, cost = 120000000 },
		{ gain = 170, cost = 600000000 },
	},
}

----------------------------------------------------------------------
-- Velocidade e Esteira
-- Correr na esteira da base dá ⚡ Velocidade a cada `tick` segundos
-- (gain * renasc.). Os níveis da esteira são comprados com moedas (`cost`).
-- O personagem começa LENTO (10). Velocidade mínima de cada zona em Config.ZoneSpeed.
----------------------------------------------------------------------
Config.Treadmill = {
	tick = 0.5,
	levels = {
		{ gain = 2, cost = 0 },
		{ gain = 5, cost = 1500 },
		{ gain = 10, cost = 10000 },
		{ gain = 20, cost = 50000 },
		{ gain = 40, cost = 220000 },
		{ gain = 75, cost = 1000000 },
		{ gain = 130, cost = 6000000 },
		{ gain = 220, cost = 35000000 },
	},
}

Config.BaseWalkSpeed = 10
Config.WalkSpeedRoot = 0.5 -- WalkSpeed = 10 + 0.5 * raiz(⚡ Velocidade)
Config.MaxWalkSpeed = 5000 -- teto bem alto (para bosses futuros muito mais rápidos)

-- WalkSpeed a partir da Velocidade: sem teto baixo, cresce sempre (raiz quadrada)
--   1000 -> 26 | 3000 -> 37 | 8000 -> 55 | 100k -> 168 | 1M -> 510 | 4M -> 1010 | 100M -> 5000
function Config.WalkSpeedFor(speed)
	speed = math.max(0, tonumber(speed) or 0)
	local walk = Config.BaseWalkSpeed + Config.WalkSpeedRoot * math.sqrt(speed)
	return math.floor(math.min(Config.MaxWalkSpeed, walk) * 10 + 0.5) / 10
end

-- Sem corrida no Shift: a velocidade vem só da esteira (WalkBase)
Config.SprintBonus = 0

-- ⚡ Velocidade dos bosses = 1,25x a Velocidade exigida para liberar a zona
--   (ex.: zona que pede 10k -> boss com 12,5k). Zona 1 não pede nada: boss com 250.
--   O WalkSpeed do boss usa a MESMA fórmula do jogador (Config.WalkSpeedFor),
--   então só quem treinar acima de 1,25x a exigência da zona foge dele.
-- Modelos 3D prontos dos bosses (id do asset no Roblox; 0 = usa o boss de blocos).
-- yaw: gira o modelo (graus) se ele vier virado para o lado errado.
-- height/center (opcional): altura e centro do modelo nas medidas do boss (escala 1).
Config.BossModels = {
	-- chefes esculpidos no Blender (assets/models/bosses3_blender.py), no layout do rig
	gorila = { id = 0, yaw = 180, height = 15.19, center = Vector3.new(0.00, 7.33, -1.87) },
	mamute = { id = 0, yaw = 180, height = 18.83, center = Vector3.new(0.00, 8.57, -4.15) },
	dragao = { id = 0, yaw = 180, height = 19.00, center = Vector3.new(1.40, 9.50, 2.72), fly = 4, fireRange = 34 }, -- base: "BGE Dragon 2.0" by DennisH2010 (CC-BY 3.0)
	polvo = { id = 0, yaw = 180, height = 21.85, center = Vector3.new(0.00, 11.74, 0.00) },
	tartaruga = { id = 0, yaw = 180, height = 25.41, center = Vector3.new(0.00, 11.42, -2.33) },
	serpente = { id = 0, yaw = 180, height = 2.18, center = Vector3.new(0.00, 1.09, 0.00), length = 80,
		-- modelo antigo sem esqueleto (enrolado): medidas usadas se o .rbxm importado não tiver ossos
		heightNoRig = 20.58, centerNoRig = Vector3.new(-0.26, 9.29, 5.11) }, -- base: "Monster Cobra" by Calore (CC-BY 3.0)
	aranha = { id = 0, yaw = 180, height = 9.00, center = Vector3.new(0.00, 4.50, -0.85) }, -- base: "Spider Model" by PIXX0 (CC-BY 4.0)
	cerbero = { id = 0, yaw = 180, height = 17.06, center = Vector3.new(0.00, 8.39, -0.14) },
}
-- Esqueleto da aranha (coordenadas do rig, escala 1), usado pelo servidor e pela marcha no cliente
-- (SpiderClient). Cada pata: quadril, joelho e pé em repouso; a malha tem _A (fêmur) e _B (tíbia).
-- Sons da aranha (assets/sounds/aranha_*.ogg). Suba cada arquivo no Creator Hub (Audio) e cole o id aqui.
-- 0 = ainda sem id: usa o som padrão antigo no lugar.
Config.SpiderSounds = {
	chiado = 97939547390594, -- aranha_chiado.ogg: acorda / prepara bote / vai soltar teia
	estalos = 139682773242645, -- aranha_estalos.ogg: comendo
	passo = 133605265323989, -- aranha_passo.ogg: cada pata que pisa (cliente)
	teia = 93080285605820, -- aranha_teia.ogg: disparo da teia
	mordida = 140722892512130, -- aranha_mordida.ogg: cada mordida
	grito = 136193029372745, -- aranha_grito.ogg: susto 3D
}
function Config.SpiderSound(key, fallback)
	local id = Config.SpiderSounds[key]
	if id and id ~= 0 then
		return "rbxassetid://" .. tostring(id), true
	end
	return fallback, false
end

-- Sons do Dragão e da Serpente (assets/sounds/dragao_*.ogg e cobra_*.ogg). Suba no Creator Hub e cole os ids.
-- 0 = sem id ainda: usa o som padrão antigo.
Config.BossSounds = {
	dragao = { asa = 78341065293784, fogo = 83907035476995, rugido = 130189054711599 }, -- bater de asas (cliente), sopro de fogo, rugido
	serpente = { sibilo = 108398209706161, bote = 75257686575434, rastejar = 81889203657312 }, -- sibilo (acordar/armar o bote), bote, rastejar (loop no cliente)
}
function Config.BossSound(style, key, fallback)
	local t = Config.BossSounds[style]
	local id = t and t[key]
	if id and id ~= 0 then
		return "rbxassetid://" .. tostring(id), true
	end
	return fallback, false
end

Config.SpiderRig = {
	legs = {
		legL1 = { Vector3.new(-1.28, 5.01, -3.08), Vector3.new(-6.48, 7.64, -6.57), Vector3.new(-12.73, 0.01, -11.16) },
		legL2 = { Vector3.new(-1.32, 5.07, -2.03), Vector3.new(-7.30, 7.59, -3.07), Vector3.new(-15.01, 0.05, -4.64) },
		legL3 = { Vector3.new(-1.27, 5.22, -1.04), Vector3.new(-7.47, 7.44, 0.25), Vector3.new(-14.88, 0.05, 1.69) },
		legL4 = { Vector3.new(-1.26, 5.26, 0.05), Vector3.new(-6.60, 7.47, 3.41), Vector3.new(-12.91, 0.05, 7.44) },
		legR1 = { Vector3.new(1.31, 5.06, -2.95), Vector3.new(6.49, 7.63, -6.55), Vector3.new(12.75, 0.91, -10.96) },
		legR2 = { Vector3.new(1.31, 5.09, -2.02), Vector3.new(7.30, 7.61, -3.05), Vector3.new(15.01, 0.15, -4.72) },
		legR3 = { Vector3.new(1.23, 5.09, -1.06), Vector3.new(7.40, 7.43, 0.30), Vector3.new(14.91, 0.14, 1.61) },
		legR4 = { Vector3.new(1.20, 5.26, -0.04), Vector3.new(6.60, 7.46, 3.40), Vector3.new(12.93, 0.09, 7.45) },
	},
	-- tetrápode alternado: grupo A = L1, R2, L3, R4; grupo B = R1, L2, R3, L4
	group = { legL1 = 0, legR2 = 0, legL3 = 0, legR4 = 0, legR1 = 1, legL2 = 1, legR3 = 1, legL4 = 1 },
	fangs = { armL = Vector3.new(-0.4, 6.1, -4.2), armR = Vector3.new(0.4, 6.1, -4.2) },
	mouth = Vector3.new(0, 5.6, -6.8),
	hinge = Vector3.new(0, 5.5, 2.5), -- o corpo empina em volta deste ponto
}
Config.BossSpeedMult = 1.25
Config.BossSpeedZone1 = 250
function Config.BossSpeedStat(zoneIndex)
	local need = (Config.ZoneSpeed and Config.ZoneSpeed[zoneIndex]) or 0
	if need <= 0 then
		return Config.BossSpeedZone1
	end
	return need * Config.BossSpeedMult
end
function Config.BossWalkSpeed(zoneIndex)
	return Config.WalkSpeedFor(Config.BossSpeedStat(zoneIndex))
end
Config.BossWindup = 0.42 -- segundos de preparo do golpe (dá para desviar)
Config.BossLunge = 6 -- studs que o boss avança na investida (correr no preparo = desvia)
Config.BossRamp = 0 -- sem aceleração extra: a velocidade do boss é fixa
Config.BossRampTime = 8 -- segundos de perseguição contínua até o máximo

-- EXTRAS
Config.TeleportCooldown = 3 -- segundos entre teleportes
Config.OfflineMaxSeconds = 8 * 3600 -- ganho offline conta no máximo 8h
Config.OfflineRate = 0.3 -- 30% da renda por segundo enquanto offline
Config.GoldenMult = 3 -- pet dourado: x3 renda e x3 poder
Config.FuseCount = 3 -- 3 pets iguais (não dourados) -> 1 dourado
Config.EscapeCoinMult = 2 -- fugir do chefe: moedas = valor da fruta * 2
Config.EscapeEggMult = 2 -- e XP do ovo x2
Config.LeaderboardRefresh = 60 -- segundos entre atualizações do painel
Config.LeaderboardSave = 120 -- segundos entre envios de cada jogador ao OrderedDataStore
Config.LeaderboardSize = 10
-- Recompensa diária (sequência de 7 dias; perder mais de 1 dia volta ao dia 1)
-- eggLevel = ovo grátis desse nível no inventário de ovos (do melhor ovo liberado)
Config.Daily = {
	{ coins = 5000 },
	{ coins = 12000 },
	{ coins = 25000 },
	{ coins = 50000 },
	{ coins = 100000 },
	{ coins = 200000 },
	{ coins = 400000, eggLevel = 10 },
}

-- MUTAÇÕES (sorteadas ao chocar; cor e tamanho são independentes e multiplicam renda e poder)
-- chance em %; o nível do ovo aumenta a chance: chance * (1 + nível * MutationLevelBonus)
Config.MutationLevelBonus = 0.08
Config.ColorMutations = {
	{ key = "dourado", name = "Dourado", chance = 4, mult = 3, color = Color3.fromRGB(255, 200, 40), material = Enum.Material.Foil, emoji = "✨" },
	{ key = "cristal", name = "Cristal", chance = 1.5, mult = 6, color = Color3.fromRGB(120, 235, 255), material = Enum.Material.Glass, transparency = 0.25, emoji = "💎" },
	{ key = "sombra", name = "Sombra", chance = 0.8, mult = 10, color = Color3.fromRGB(25, 15, 35), material = Enum.Material.SmoothPlastic, glow = Color3.fromRGB(170, 60, 255), emoji = "🌑" },
	{ key = "neon", name = "Neon", chance = 0.4, mult = 20, color = Color3.fromRGB(255, 60, 200), color2 = Color3.fromRGB(40, 240, 255), material = Enum.Material.Neon, emoji = "⚡" },
	{ key = "arcoiris", name = "Arco-íris", chance = 0.1, mult = 60, color = Color3.fromRGB(255, 80, 80), material = Enum.Material.Neon, rainbow = true, emoji = "🌈" },
}
Config.SizeMutations = {
	{ key = "grande", name = "Grande", chance = 10, mult = 2, scale = 1.4, emoji = "🐘" },
	{ key = "gigante", name = "Gigante", chance = 3, mult = 5, scale = 1.75, emoji = "🦣" },
	{ key = "enorme", name = "Enorme", chance = 0.8, mult = 15, scale = 2.6, emoji = "🏔️" },
	{ key = "colossal", name = "Colossal", chance = 0.15, mult = 50, scale = 3.4, emoji = "🌋" },
}
Config.ColorMutationByKey = {}
for _, m in ipairs(Config.ColorMutations) do
	Config.ColorMutationByKey[m.key] = m
end
Config.SizeMutationByKey = {}
for _, m in ipairs(Config.SizeMutations) do
	Config.SizeMutationByKey[m.key] = m
end

-- Sorteia uma mutação da lista (da mais rara para a mais comum); devolve a key ou nil
function Config.RollMutation(list, eggLevel)
	local bonus = 1 + (tonumber(eggLevel) or 1) * Config.MutationLevelBonus
	local r = math.random() * 100
	for i = #list, 1, -1 do
		r -= list[i].chance * bonus
		if r <= 0 then
			return list[i].key
		end
	end
	return nil
end

-- Mutação de cor efetiva (o "golden" antigo da fusão conta como dourado)
function Config.PetColorMutation(pet)
	if not pet then
		return nil
	end
	return Config.ColorMutationByKey[pet.m] or (pet.golden and Config.ColorMutationByKey.dourado) or nil
end

-- Multiplicador total do pet: cor * tamanho * (dourado da fusão, se também tiver outra cor)
function Config.PetMult(pet)
	if not pet then
		return 1
	end
	local mult = 1
	local color = Config.ColorMutationByKey[pet.m]
	if color then
		mult *= color.mult
	end
	if pet.golden then
		mult *= Config.GoldenMult
	end
	local size = Config.SizeMutationByKey[pet.s]
	if size then
		mult *= size.mult
	end
	return mult
end

-- "<Tamanho> <Cor> <Nome>", ex.: "Gigante Neon Lobo"
function Config.PetDisplayName(pet, def)
	def = def or (pet and Config.Pets[pet.k])
	local parts = {}
	local size = pet and Config.SizeMutationByKey[pet.s]
	if size then
		table.insert(parts, size.name)
	end
	local color = Config.PetColorMutation(pet)
	if color then
		table.insert(parts, color.name)
	end
	table.insert(parts, def and def.name or "?")
	return table.concat(parts, " ")
end

-- Textura de quadradinhos (pixel) aplicada no chão, terra, montanhas e árvores do mapa.
-- Vazio = sem textura. Studs = tamanho de cada repetição (16 quadradinhos por repetição).
----------------------------------------------------------------------
-- Balões multiplicadores: aparecem flutuando enquanto o jogador treina (tronco = Força,
-- esteira = Velocidade). Clicar dá o multiplicador por alguns segundos.
-- Os coloridos (vip) dão multiplicadores enormes e pedem o gamepass abaixo.
----------------------------------------------------------------------
Config.Boosts = {
	passId = 0, -- id do gamepass "Balões Arco-íris" (0 = ainda não criado; no Studio fica liberado para testar)
	duration = 20, -- segundos de multiplicador por balão
	life = 12, -- segundos que o balão fica flutuando antes de sumir
	interval = { 3, 6 }, -- segundos entre um balão e outro
	maxAlive = 3,
	vipChance = 0.2,
	normal = { { 2, 50 }, { 3, 30 }, { 5, 20 } }, -- { multiplicador, peso }
	vip = { { 10, 50 }, { 25, 35 }, { 50, 15 } },
}

Config.PixelTextureId = "rbxassetid://74641914941829"
Config.PixelTextureStuds = 12
-- texturas pixel por tipo de piso (imagens em assets/textures; vazio = usa a PixelTextureId)
Config.Textures = {
	grass = { id = "rbxassetid://116090799694525", studs = 8 }, -- assets/textures/grass.png: gramados
	tiles = { id = "rbxassetid://137922003570394", studs = 8 }, -- assets/textures/tiles.png: caminhos de terra
	ornate = { id = "rbxassetid://119967668521029", studs = 8 }, -- assets/textures/ornate.png: pisos de pedra dos terrenos
	bricks = { id = "rbxassetid://81148124271788", studs = 10 }, -- assets/textures/bricks.png: penhascos e montanhas
}

return Config
