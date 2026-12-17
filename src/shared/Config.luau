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
Config.RebirthBaseCost = 1000000
Config.RebirthCostGrowth = 4
Config.RebirthBonus = 0.5 -- +50% de moedas / dano / crescimento por renascimento
Config.DeletePetRefund = 30 -- liberar um pet devolve cps * 30 moedas

----------------------------------------------------------------------
-- Raridades
----------------------------------------------------------------------
Config.RarityOrder = { "Comum", "Raro", "Épico", "Lendário", "Mítico" }
Config.Rarities = {
	["Comum"] = { color = Color3.fromRGB(205, 210, 215), power = 0.05, rank = 1 },
	["Raro"] = { color = Color3.fromRGB(70, 150, 255), power = 0.15, rank = 2 },
	["Épico"] = { color = Color3.fromRGB(175, 80, 255), power = 0.4, rank = 3 },
	["Lendário"] = { color = Color3.fromRGB(255, 190, 40), power = 1.0, rank = 4 },
	["Mítico"] = { color = Color3.fromRGB(255, 60, 130), power = 2.5, rank = 5 },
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
	{ name = "Machado de Pedra", damage = 3, price = 150, color = Color3.fromRGB(140, 140, 145) },
	{ name = "Machado de Ferro", damage = 8, price = 1000, color = Color3.fromRGB(200, 205, 215) },
	{ name = "Machado de Ouro", damage = 22, price = 6000, color = Color3.fromRGB(255, 200, 40) },
	{ name = "Machado de Diamante", damage = 60, price = 40000, color = Color3.fromRGB(90, 230, 255) },
	{ name = "Machado de Lava", damage = 160, price = 200000, color = Color3.fromRGB(255, 90, 20), neon = true },
	{ name = "Machado de Cristal", damage = 450, price = 1200000, color = Color3.fromRGB(200, 120, 255), neon = true },
	{ name = "Machado Cósmico", damage = 1200, price = 8000000, color = Color3.fromRGB(40, 20, 90), neon = true },
}

----------------------------------------------------------------------
-- Zonas de árvores: um corredor reto saindo da praça para o norte
-- (88 de largura x 100 de comprimento cada, com um portal de 10 entre elas)
----------------------------------------------------------------------
Config.Zones = {
	{
		name = "Floresta Verde",
		price = 0,
		center = Vector3.new(0, 0, -110),
		size = Vector3.new(88, 0, 100),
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
		size = Vector3.new(88, 0, 100),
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
		size = Vector3.new(88, 0, 100),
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
		size = Vector3.new(88, 0, 100),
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
}

----------------------------------------------------------------------
-- Pets
-- shape: "bird" | "quad" | "dragon" | "blob" | "star"
-- cps = moedas por segundo que o pet gera (todos os pets do inventário geram)
----------------------------------------------------------------------
Config.Pets = {
	-- Ovo Comum
	pintinho = { name = "Pintinho", rarity = "Comum", cps = 1, shape = "bird", color = Color3.fromRGB(255, 225, 60), accent = Color3.fromRGB(255, 140, 30), size = 0.8 },
	coelho = { name = "Coelho", rarity = "Comum", cps = 2, shape = "quad", color = Color3.fromRGB(245, 245, 245), accent = Color3.fromRGB(255, 170, 190), size = 0.8, ears = "long" },
	raposa = { name = "Raposa", rarity = "Raro", cps = 6, shape = "quad", color = Color3.fromRGB(240, 120, 40), accent = Color3.fromRGB(255, 255, 255), size = 0.9 },
	coruja = { name = "Coruja", rarity = "Épico", cps = 20, shape = "bird", color = Color3.fromRGB(130, 90, 55), accent = Color3.fromRGB(255, 210, 80), size = 1 },
	cervo_dourado = { name = "Cervo Dourado", rarity = "Lendário", cps = 120, shape = "quad", color = Color3.fromRGB(255, 205, 60), accent = Color3.fromRGB(255, 255, 255), size = 1.1, glow = true, horns = true },

	-- Ovo de Neve
	pinguim = { name = "Pinguim", rarity = "Comum", cps = 15, shape = "bird", color = Color3.fromRGB(35, 35, 45), accent = Color3.fromRGB(255, 160, 30), size = 0.9 },
	foca = { name = "Foca", rarity = "Comum", cps = 25, shape = "blob", color = Color3.fromRGB(170, 180, 190), accent = Color3.fromRGB(60, 60, 70), size = 0.9 },
	raposa_artica = { name = "Raposa Ártica", rarity = "Raro", cps = 70, shape = "quad", color = Color3.fromRGB(240, 248, 255), accent = Color3.fromRGB(140, 200, 255), size = 0.95 },
	urso_polar = { name = "Urso Polar", rarity = "Épico", cps = 220, shape = "quad", color = Color3.fromRGB(250, 250, 255), accent = Color3.fromRGB(40, 40, 50), size = 1.25 },
	dragao_gelo = { name = "Dragão de Gelo", rarity = "Lendário", cps = 1500, shape = "dragon", color = Color3.fromRGB(150, 215, 255), accent = Color3.fromRGB(235, 250, 255), size = 1.3, glow = true },

	-- Ovo de Lava
	salamandra = { name = "Salamandra", rarity = "Comum", cps = 300, shape = "quad", color = Color3.fromRGB(240, 80, 30), accent = Color3.fromRGB(255, 220, 60), size = 0.85 },
	golem_magma = { name = "Golem de Magma", rarity = "Comum", cps = 520, shape = "blob", color = Color3.fromRGB(70, 55, 55), accent = Color3.fromRGB(255, 120, 20), size = 1.1 },
	lobo_brasa = { name = "Lobo Brasa", rarity = "Raro", cps = 1400, shape = "quad", color = Color3.fromRGB(50, 40, 40), accent = Color3.fromRGB(255, 90, 20), size = 1.05 },
	fenix = { name = "Fênix", rarity = "Épico", cps = 4500, shape = "bird", color = Color3.fromRGB(255, 110, 20), accent = Color3.fromRGB(255, 230, 60), size = 1.15, glow = true },
	dragao_lava = { name = "Dragão de Lava", rarity = "Lendário", cps = 30000, shape = "dragon", color = Color3.fromRGB(200, 40, 20), accent = Color3.fromRGB(255, 170, 30), size = 1.4, glow = true },

	-- Ovo Cósmico
	alien = { name = "Alienzinho", rarity = "Comum", cps = 6000, shape = "blob", color = Color3.fromRGB(120, 240, 110), accent = Color3.fromRGB(20, 20, 30), size = 0.95 },
	estrela = { name = "Estrelinha", rarity = "Raro", cps = 11000, shape = "star", color = Color3.fromRGB(255, 230, 80), accent = Color3.fromRGB(255, 255, 255), size = 1, glow = true },
	polvo_espacial = { name = "Polvo Espacial", rarity = "Épico", cps = 30000, shape = "blob", color = Color3.fromRGB(170, 70, 230), accent = Color3.fromRGB(255, 150, 240), size = 1.15, glow = true },
	unicornio_galaxia = { name = "Unicórnio Galáctico", rarity = "Lendário", cps = 120000, shape = "quad", color = Color3.fromRGB(120, 70, 220), accent = Color3.fromRGB(120, 255, 255), size = 1.3, glow = true, horn = true },
	dragao_cosmico = { name = "Dragão Cósmico", rarity = "Mítico", cps = 1000000, shape = "dragon", color = Color3.fromRGB(30, 20, 70), accent = Color3.fromRGB(255, 80, 230), size = 1.6, glow = true },
}

----------------------------------------------------------------------
-- Ovos: alimente com frutas até encher (growth) e choque um pet.
----------------------------------------------------------------------
Config.Eggs = {
	{
		name = "Ovo Comum",
		price = 0,
		growth = 12,
		color = Color3.fromRGB(245, 230, 200),
		spots = Color3.fromRGB(200, 160, 110),
		material = Enum.Material.SmoothPlastic,
		pets = { { "pintinho", 50 }, { "coelho", 30 }, { "raposa", 15 }, { "coruja", 4.5 }, { "cervo_dourado", 0.5 } },
	},
	{
		name = "Ovo de Neve",
		price = 750,
		growth = 150,
		color = Color3.fromRGB(200, 235, 255),
		spots = Color3.fromRGB(255, 255, 255),
		material = Enum.Material.Ice,
		pets = { { "pinguim", 50 }, { "foca", 28 }, { "raposa_artica", 15 }, { "urso_polar", 6 }, { "dragao_gelo", 1 } },
	},
	{
		name = "Ovo de Lava",
		price = 15000,
		growth = 1800,
		color = Color3.fromRGB(60, 35, 30),
		spots = Color3.fromRGB(255, 110, 20),
		material = Enum.Material.CrackedLava,
		pets = { { "salamandra", 50 }, { "golem_magma", 30 }, { "lobo_brasa", 14 }, { "fenix", 5 }, { "dragao_lava", 1 } },
	},
	{
		name = "Ovo Cósmico",
		price = 300000,
		growth = 25000,
		color = Color3.fromRGB(60, 30, 120),
		spots = Color3.fromRGB(120, 255, 255),
		material = Enum.Material.Neon,
		pets = { { "alien", 50 }, { "estrela", 30 }, { "polvo_espacial", 15 }, { "unicornio_galaxia", 4.5 }, { "dragao_cosmico", 0.5 } },
	},
}

-- Para cada pet, descobre de qual ovo ele vem e qual a chance (%).
do
	for eggIndex, egg in ipairs(Config.Eggs) do
		local total = 0
		for _, entry in ipairs(egg.pets) do
			total += entry[2]
		end
		for _, entry in ipairs(egg.pets) do
			local def = Config.Pets[entry[1]]
			def.egg = eggIndex
			def.chance = entry[2] / total * 100
			def.key = entry[1]
		end
	end
end

----------------------------------------------------------------------
-- Mapa
----------------------------------------------------------------------
-- Layout: praça no centro (0, 0, 0) com 96x96, corredor de zonas ao norte
-- (Zona 1 -> 4, uma atrás da outra) e os ninhos em duas colunas, uma de cada
-- lado da praça, com a entrada virada para ela.
Config.PlotPositions = {
	Vector3.new(-76, 0, -24),
	Vector3.new(76, 0, -24),
	Vector3.new(-76, 0, 24),
	Vector3.new(76, 0, 24),
	Vector3.new(-76, 0, 72),
	Vector3.new(76, 0, 72),
}
Config.PlotSize = 40

----------------------------------------------------------------------
-- Força e Treino
-- As zonas são liberadas pela Força (não mais por moedas). A Força sobe
-- golpeando o Tronco de Treino dentro do seu terreno.
-- Dano na árvore = machado.damage * (1 + Força / StrengthDamageDiv) * renasc. * (1 + poder dos pets)
----------------------------------------------------------------------
Config.StrengthDamageDiv = 50
-- Força mínima para cortar em cada zona (mesma ordem de Config.Zones)
Config.ZoneStrength = { 0, 1000, 15000, 200000 }
-- Vida das árvores com a Força (substitui Zones[i].treeHP). Pensado para
-- 8 a 15 golpes ao chegar na Força pedida com o machado "da época":
--   zona 1: Madeira, Força 0      -> 1 dano      -> 10 golpes
--   zona 2: Pedra,   Força 1K     -> 63 dano     -> ~13 golpes
--   zona 3: Ouro,    Força 15K    -> ~6.6K dano  -> ~9 golpes
--   zona 4: Diamante, Força 200K  -> ~240K dano  -> ~10 golpes
Config.ZoneTreeHP = { 10, 800, 60000, 2500000 }

-- Multiplicador de treino de cada machado (mesma ordem de Config.Axes)
Config.AxeTrainMult = { 1, 1.5, 2, 3, 5, 8, 12, 20 }

-- Força por golpe no tronco = nível.gain * AxeTrainMult * renasc. * (1 + poder dos pets)
-- O treino é GRÁTIS: cada golpe soma a Força ganha em TrainProgress; quando
-- TrainProgress >= need, o jogador melhora o tronco de graça (need = nil no máximo).
-- Com ~2.5 golpes/s e machado de madeira, cada nível leva ~1 a 6 min
-- (bem menos com machados melhores e pets). Zona 2 ~3 min, zona 3 ~12 min, zona 4 ~33 min.
Config.Training = {
	cooldown = 0.35,
	range = 14,
	levels = {
		{ gain = 1, need = 150 },
		{ gain = 2, need = 500 },
		{ gain = 4, need = 1300 },
		{ gain = 7, need = 3000 },
		{ gain = 12, need = 6500 },
		{ gain = 20, need = 13000 },
		{ gain = 35, need = 26000 },
		{ gain = 60, need = 52000 },
		{ gain = 100, need = 100000 },
		{ gain = 170, need = nil },
	},
}

----------------------------------------------------------------------
-- Velocidade e Esteira
-- Correr na esteira da base dá ⚡ Velocidade a cada `tick` segundos
-- (gain * renasc.). Melhorias da esteira são GRÁTIS, como o treino.
-- O personagem começa LENTO (10) e chega a ~20 em ~3 min de esteira,
-- ~27 em ~6 min, ~34 em ~11 min e 36 (máximo) em ~17 min.
----------------------------------------------------------------------
Config.Treadmill = {
	tick = 0.5,
	levels = {
		{ gain = 1, need = 60 },
		{ gain = 2, need = 240 },
		{ gain = 3, need = 600 },
		{ gain = 5, need = 1400 },
		{ gain = 8, need = 3000 },
		{ gain = 12, need = 6000 },
		{ gain = 18, need = 11000 },
		{ gain = 26, need = nil },
	},
}

Config.BaseWalkSpeed = 10
Config.MaxWalkSpeed = 36
Config.WalkSpeedK = 1500 -- Velocidade em que se ganha metade dos +28

-- WalkSpeed a partir da Velocidade: 10 com 0, retornos decrescentes, máximo 36
function Config.WalkSpeedFor(speed)
	speed = math.max(0, tonumber(speed) or 0)
	local walk = Config.BaseWalkSpeed + 28 * speed / (speed + Config.WalkSpeedK)
	return math.floor(math.min(Config.MaxWalkSpeed, walk) * 10 + 0.5) / 10
end

-- Correr (Shift) = WalkBase + SprintBonus
Config.SprintBonus = 6

-- Velocidade base dos bosses por zona (sobe até +15% numa perseguição longa)
--   zona 1 (11 -> 12.7): foge correndo desde o começo (10 + 6 = 16)
--   zona 2 (18 -> 20.7): precisa andar ~15+ (Velocidade ~330)
--   zona 3 (26 -> 29.9): precisa andar ~24+ (Velocidade ~1500)
--   zona 4 (34 -> 39.1): precisa andar ~33+ (Velocidade ~7100)
Config.BossSpeed = { 11, 18, 26, 34 }
Config.BossRamp = 0.15 -- +15% no máximo
Config.BossRampTime = 8 -- segundos de perseguição contínua até o máximo

return Config
