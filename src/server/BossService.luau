--!nocheck
-- Bosses das zonas de árvores.
-- Cada zona tem um boss que fica cochilando perto do centro. Quando alguém pega
-- uma fruta dentro da zona, ele acorda e persegue quem está carregando a fruta.
-- Se alcançar, dá um pisão: o jogador toma dano, é arremessado e DERRUBA a fruta.
-- Para escapar basta sair da zona (com uma pequena margem).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local BossService = {}
local S

----------------------------------------------------------------------
-- Ajustes gerais
----------------------------------------------------------------------
local CHASE_MARGIN = 12 -- studs além da borda da zona em que a perseguição continua
local BOSS_EDGE_PAD = 3 -- o boss nunca sai do retângulo da zona (menos este recuo)
local HIT_RANGE = 5.5 -- distância (horizontal) para o pisão acertar
local STUN_TIME = 2 -- pausa depois de acertar alguém
local WAKE_TIME = 0.9 -- tempo do rugido antes de começar a correr
local PATROL_RADIUS = 16
local PATROL_SPEED = 4.5
local RETURN_SPEED = 9
local TURN_RATE = 8 -- rapidez com que vira para o alvo
local KNOCK_SPEED = 70
local KNOCK_UP = 38
-- ataque: para, se prepara (legível) e dá uma investida com pancada no chão
local ATTACK_TRIGGER = 1.2 -- começa o golpe um pouco antes de encostar
local SLAM_TIME = 0.16 -- duração da investida
local SLAM_REACH = 1.2 -- folga extra de alcance no fim da investida
local MISS_RECOVER = 0.9 -- pausa se o golpe errar
local EYE_RAGE = Color3.fromRGB(255, 35, 35)

-- Definições dos bosses (uma por zona, na mesma ordem de Config.Zones)
local V3 = Vector3.new
local function V(x, y, z)
	return V3(x, y, z)
end

-- Definições dos bosses (uma por zona, na mesma ordem de Config.Zones)
-- gait: biped / quad (arms = patas da frente) / serpent (legL = cauda) / spider / float
-- joints: onde cada grupo gira (coordenadas do modelo, antes da escala)
local BOSSES = {
	{
		name = "Gorila da Selva",
		speed = 13,
		damage = 25,
		scale = 0.9,
		nameColor = Color3.fromRGB(150, 240, 90),
		body = Color3.fromRGB(40, 36, 34),
		bodyMat = Enum.Material.SmoothPlastic,
		limb = Color3.fromRGB(70, 60, 55),
		accent = Color3.fromRGB(90, 220, 50),
		accentMat = Enum.Material.Neon,
		accent2 = Color3.fromRGB(255, 190, 40),
		face = Color3.fromRGB(70, 60, 55),
		eye = Color3.fromRGB(255, 190, 40),
		style = "gorila",
		rig = "golem",
		gait = "biped",
		joints = { legL = V(-2.6, 5, 1.8), legR = V(2.6, 5, 1.8), armL = V(-5.3, 11.4, -1.3), armR = V(5.3, 11.4, -1.3) },
	},
	{
		name = "Mamute Glacial",
		speed = 14.5,
		damage = 30,
		scale = 1,
		nameColor = Color3.fromRGB(170, 225, 255),
		body = Color3.fromRGB(115, 78, 50),
		bodyMat = Enum.Material.SmoothPlastic,
		limb = Color3.fromRGB(92, 60, 38),
		accent = Color3.fromRGB(140, 220, 255),
		accentMat = Enum.Material.Neon,
		accent2 = Color3.fromRGB(90, 230, 255),
		face = Color3.fromRGB(92, 60, 38),
		eye = Color3.fromRGB(90, 230, 255),
		style = "mamute",
		rig = "yeti",
		gait = "quad",
		joints = { legL = V(-3.4, 8.5, 6), legR = V(3.4, 8.5, 6), armL = V(-3.4, 8.5, -5), armR = V(3.4, 8.5, -5) },
	},
	{
		name = "Dragão de Magma",
		speed = 15.5,
		damage = 40,
		scale = 1.05,
		nameColor = Color3.fromRGB(255, 140, 40),
		body = Color3.fromRGB(140, 26, 16),
		bodyMat = Enum.Material.SmoothPlastic,
		limb = Color3.fromRGB(97, 16, 10),
		accent = Color3.fromRGB(255, 100, 15),
		accentMat = Enum.Material.Neon,
		accent2 = Color3.fromRGB(255, 215, 50),
		face = Color3.fromRGB(97, 16, 10),
		eye = Color3.fromRGB(255, 215, 50),
		light = Color3.fromRGB(255, 120, 30),
		style = "dragao",
		rig = "magma",
		gait = "quad",
		joints = { legL = V(-3, 7, 4.8), legR = V(3, 7, 4.8), armL = V(-3, 7.4, -4.2), armR = V(3, 7.4, -4.2) },
	},
	{
		name = "Polvo Cósmico",
		speed = 16.5,
		damage = 50,
		scale = 1.1,
		nameColor = Color3.fromRGB(220, 130, 255),
		body = Color3.fromRGB(82, 38, 158),
		bodyMat = Enum.Material.SmoothPlastic,
		limb = Color3.fromRGB(56, 26, 115),
		accent = Color3.fromRGB(240, 100, 255),
		accentMat = Enum.Material.Neon,
		accent2 = Color3.fromRGB(100, 255, 255),
		face = Color3.fromRGB(56, 26, 115),
		eye = Color3.fromRGB(100, 255, 255),
		light = Color3.fromRGB(190, 90, 255),
		style = "polvo",
		rig = "cosmic",
		gait = "float",
		joints = { legL = V(-1.8, 9, 1.8), legR = V(1.8, 9, 1.8), armL = V(-1.8, 9, -1.8), armR = V(1.8, 9, -1.8) },
	},
	{
		name = "Tartaruga Colossal",
		speed = 17,
		damage = 60,
		scale = 1.6,
		nameColor = Color3.fromRGB(140, 255, 110),
		body = Color3.fromRGB(90, 140, 76),
		bodyMat = Enum.Material.SmoothPlastic,
		limb = Color3.fromRGB(64, 107, 56),
		accent = Color3.fromRGB(110, 255, 100),
		accentMat = Enum.Material.Neon,
		accent2 = Color3.fromRGB(130, 255, 90),
		face = Color3.fromRGB(64, 107, 56),
		eye = Color3.fromRGB(130, 255, 90),
		light = Color3.fromRGB(110, 255, 90),
		style = "tartaruga",
		gait = "quad",
		joints = { legL = V(-5.4, 6, 5.2), legR = V(5.4, 6, 5.2), armL = V(-5.4, 6, -5), armR = V(5.4, 6, -5) },
	},
	{
		name = "Serpente do Gelo",
		speed = 17.5,
		damage = 70,
		scale = 1.8,
		nameColor = Color3.fromRGB(160, 230, 255),
		body = Color3.fromRGB(140, 204, 250),
		bodyMat = Enum.Material.SmoothPlastic,
		limb = Color3.fromRGB(90, 153, 230),
		accent = Color3.fromRGB(180, 240, 255),
		accentMat = Enum.Material.Neon,
		accent2 = Color3.fromRGB(100, 240, 255),
		face = Color3.fromRGB(90, 153, 230),
		eye = Color3.fromRGB(100, 240, 255),
		light = Color3.fromRGB(140, 220, 255),
		style = "serpente",
		gait = "serpent",
		joints = { legL = V(0, 2.4, 6) },
	},
	{
		name = "Aranha do Abismo",
		speed = 18,
		damage = 85,
		scale = 1.9,
		nameColor = Color3.fromRGB(210, 120, 255),
		body = Color3.fromRGB(26, 15, 46),
		bodyMat = Enum.Material.SmoothPlastic,
		limb = Color3.fromRGB(36, 20, 61),
		accent = Color3.fromRGB(150, 50, 255),
		accentMat = Enum.Material.Neon,
		accent2 = Color3.fromRGB(220, 100, 255),
		face = Color3.fromRGB(36, 20, 61),
		eye = Color3.fromRGB(220, 100, 255),
		light = Color3.fromRGB(180, 80, 255),
		style = "aranha",
		gait = "spider",
		joints = { legL = V(-1.3, 5.1, -0.3), legR = V(1.3, 5.1, -0.3), armL = V(-0.4, 6.1, -4.2), armR = V(0.4, 6.1, -4.2) },
		attack = "spider", -- agarra com as patas da frente e come; também atira teia
	},
	{
		name = "Cérbero Infernal",
		speed = 18.5,
		damage = 100,
		scale = 2.1,
		nameColor = Color3.fromRGB(255, 110, 40),
		body = Color3.fromRGB(31, 20, 20),
		bodyMat = Enum.Material.SmoothPlastic,
		limb = Color3.fromRGB(51, 31, 26),
		accent = Color3.fromRGB(255, 90, 15),
		accentMat = Enum.Material.Neon,
		accent2 = Color3.fromRGB(255, 215, 50),
		face = Color3.fromRGB(51, 31, 26),
		eye = Color3.fromRGB(255, 215, 50),
		light = Color3.fromRGB(255, 80, 20),
		style = "cerbero",
		gait = "quad",
		joints = { legL = V(-3.2, 7.4, 5.2), legR = V(3.2, 7.4, 5.2), armL = V(-3.2, 8.4, -4.4), armR = V(3.2, 8.4, -4.4) },
	},
}

local bossesFolder
local bosses = {} -- lista de estados dos bosses
local groundParts = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

----------------------------------------------------------------------
-- Geometria das zonas (sempre lida do Config em tempo de execução)
----------------------------------------------------------------------
local function zoneOf(boss)
	return Config.Zones[boss.zoneIndex]
end

local function insideZone(zone, pos, margin)
	local half = zone.size / 2
	local d = pos - zone.center
	return math.abs(d.X) <= half.X + margin and math.abs(d.Z) <= half.Z + margin
end

local function clampToZone(zone, pos)
	local half = zone.size / 2
	local hx = math.max(0, half.X - BOSS_EDGE_PAD)
	local hz = math.max(0, half.Z - BOSS_EDGE_PAD)
	return Vector3.new(
		math.clamp(pos.X, zone.center.X - hx, zone.center.X + hx),
		pos.Y,
		math.clamp(pos.Z, zone.center.Z - hz, zone.center.Z + hz)
	)
end

-- Pista de perseguição: do fundo da zona do boss até a "primeira linha" da
-- fase 1 (borda sul da zona 1, a entrada vinda da praça). Passou dela, escapou.
local function safeLineZ()
	local z1 = Config.Zones[1]
	return z1.center.Z + z1.size.Z / 2
end

-- zona (ou faixa de portal) em que fica esta coordenada z
local function laneZone(z)
	local best, bestD
	for _, zone in ipairs(Config.Zones) do
		local d = math.abs(z - zone.center.Z) - zone.size.Z / 2
		if d <= 0 then
			return zone
		end
		if not bestD or d < bestD then
			best, bestD = zone, d
		end
	end
	return best
end

local function clampToLane(boss, pos)
	local home = zoneOf(boss)
	local northZ = home.center.Z - home.size.Z / 2 + BOSS_EDGE_PAD
	local z = math.clamp(pos.Z, northZ, safeLineZ() - 1)
	local lane = laneZone(z)
	local hx = math.max(0, lane.size.X / 2 - BOSS_EDGE_PAD)
	return Vector3.new(math.clamp(pos.X, lane.center.X - hx, lane.center.X + hx), pos.Y, z)
end

-- o jogador ainda está na pista (não passou da linha de fuga)?
local function inChaseLane(boss, pos)
	local home = zoneOf(boss)
	if pos.Z >= safeLineZ() then
		return false, true
	end
	if pos.Z < home.center.Z - home.size.Z / 2 - CHASE_MARGIN then
		return false
	end
	local lane = laneZone(pos.Z)
	return math.abs(pos.X - lane.center.X) <= lane.size.X / 2 + CHASE_MARGIN
end

local function groundY(boss, x, z)
	if #groundParts > 0 then
		local result = workspace:Raycast(Vector3.new(x, zoneOf(boss).center.Y + 60, z), Vector3.new(0, -140, 0), rayParams)
		if result then
			return result.Position.Y
		end
	end
	return zoneOf(boss).center.Y + 0.4
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

----------------------------------------------------------------------
-- Construção do modelo (blocos, estilo voxel)
----------------------------------------------------------------------
-- Cada peça pertence a um grupo que é animado: body, legL, legR, armL, armR.
local function addPart(boss, group, size, offset, color, material, props)
	local s = boss.def.scale
	local p = Instance.new("Part")
	p.Name = group
	p.Size = size * s
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in pairs(props) do
			p[k] = v
		end
	end
	p.Parent = boss.model
	local pos = offset.Position * s
	table.insert(boss.parts, p)
	table.insert(boss.offsets, CFrame.new(pos) * offset.Rotation)
	table.insert(boss.groups, group)
	return p
end

-- pivôs dos grupos (antes da escala)
local HIP_X, HIP_Y = 2.2, 4.8
local SHOULDER_X, SHOULDER_Y = 5.4, 10.6

-- Corpo "gorila" arredondado: cada massa é feita de várias peças menores
-- (caixas chanfradas, elipsoides ou placas), para não parecer um bloco quadrado.
local function buildRig(boss)
	local d = boss.def
	local neon = Enum.Material.Neon
	local style = d.rig or d.style
	local C, A, V = CFrame.new, CFrame.Angles, Vector3.new

	-- números pseudoaleatórios fixos (o boss sai sempre igual)
	local seed = 7
	local function jr(a)
		seed = (seed * 9301 + 49297) % 233280
		return (seed / 233280 * 2 - 1) * a
	end

	-- caixa chanfrada: 3 caixas cruzadas = arestas cortadas, visual arredondado
	local function round(g, cf, size, color, mat, props)
		local p = addPart(boss, g, V(size.X * 0.84, size.Y, size.Z * 0.84), cf, color, mat, props)
		addPart(boss, g, V(size.X, size.Y * 0.8, size.Z * 0.84), cf, color, mat, props)
		addPart(boss, g, V(size.X * 0.84, size.Y * 0.8, size.Z), cf, color, mat, props)
		return p
	end
	-- elipsoide (pelo macio)
	local function ellip(g, cf, size, color, mat, props)
		local p = addPart(boss, g, size * 1.12, cf, color, mat, props)
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
		return p
	end
	-- rocha em placas com lava brilhando nas frestas
	local function plated(g, cf, size, color, mat)
		local p = addPart(boss, g, size * 0.93, cf, d.accent, neon)
		local function plate(off, sz)
			addPart(boss, g, sz, cf * C(off) * A(jr(0.07), jr(0.07), jr(0.07)), color, mat)
		end
		local x, y, z = size.X / 2 - 0.22, size.Y / 2 - 0.22, size.Z / 2 - 0.22
		plate(V(x, 0, 0), V(0.5, size.Y * 0.82, size.Z * 0.82))
		plate(V(-x, 0, 0), V(0.5, size.Y * 0.82, size.Z * 0.82))
		plate(V(0, y, 0), V(size.X * 0.82, 0.5, size.Z * 0.82))
		plate(V(0, -y, 0), V(size.X * 0.82, 0.5, size.Z * 0.82))
		plate(V(0, 0, z), V(size.X * 0.82, size.Y * 0.82, 0.5))
		plate(V(0, 0, -z), V(size.X * 0.82, size.Y * 0.82, 0.5))
		return p
	end
	-- segmento inclinado t (rad a partir da vertical, + = para +X) no plano XY
	local function seg(g, base, t, len, w, color, mat, props, depth)
		local dir = V(math.sin(t), math.cos(t), 0)
		local c = base + dir * (len / 2)
		addPart(boss, g, V(w, len, depth or w), C(c) * A(0, 0, -t), color, mat, props)
		return base + dir * len
	end
	-- hexágono de 6 barras no plano XY de `cf` (virado para -Z)
	local function hex(g, cf, r, color, thick)
		for i = 0, 5 do
			addPart(boss, g, V(r * 1.02, thick or 0.2, 0.14), cf * A(0, 0, math.rad(i * 60)) * C(0, r * 0.866, 0), color, neon)
		end
	end
	-- anel de barras em volta de `cf` (plano XZ local)
	local function ring(g, cf, r, n, bar, color)
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2
			addPart(boss, g, V(bar, 0.25, 0.25), cf * A(0, a, 0) * C(0, 0, -r), color, neon)
		end
	end
	local function glow(part, color, range, brightness)
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = range
		light.Brightness = brightness
		light.Parent = part
	end

	-- forma de cada massa por estilo (pode ser trocada por peça)
	local massFn = (style == "yeti" and ellip) or (style == "magma" and plated) or round
	local over = {}
	if style == "yeti" then
		local ice = { round, d.accent, Enum.Material.Ice }
		over.forearm = ice
		over.fist = { round, Color3.fromRGB(80, 160, 240), Enum.Material.Ice }
		over.foot = ice
	end
	local function M(name, g, cf, size, color)
		local o = over[name]
		if o then
			return o[1](g, cf, size, o[2], o[3])
		end
		return massFn(g, cf, size, color, d.bodyMat)
	end

	-- pernas (relativas ao quadril)
	for _, g in ipairs({ "legL", "legR" }) do
		M("thigh", g, C(0, -1.4, 0), V(3.4, 3.2, 3.4), d.limb)
		M("shin", g, C(0, -3.1, 0), V(3, 2.4, 3), d.limb)
		M("foot", g, C(0, -4.2, -0.5), V(3.8, 1.4, 4.4), d.body)
	end
	-- tronco curvado para frente e cabeça baixa entre os ombros
	local chestCF = C(0, 9.8, -0.2) * A(-0.15, 0, 0)
	M("pelvis", "body", C(0, 5.4, 0.2), V(5.6, 2.6, 4.2), d.limb)
	M("belly", "body", C(0, 7.2, -0.3), V(6.4, 3.4, 4.8), d.body)
	local torso = M("chest", "body", chestCF, V(8.6, 4.4, 5.6), d.body)
	M("hump", "body", C(0, 11.5, 1.2), V(7.6, 2.8, 4.4), d.body)
	local head = M("head", "body", C(0, 12.4, -2.6), V(4.2, 3.8, 3.8), d.body)
	-- braços enormes, punhos quase no chão (relativos ao ombro)
	for _, g in ipairs({ "armL", "armR" }) do
		M("shoulder", g, C(0, 0.2, 0), V(3.8, 3.6, 3.8), d.body)
		M("upper", g, C(0, -2.6, 0), V(3, 3.4, 3), d.limb)
		M("forearm", g, C(0, -5.2, -0.2), V(3.8, 3.4, 3.8), d.body)
		M("fist", g, C(0, -7.8, -0.4), V(4.6, 3.4, 4.6), d.body)
	end
	local chestFront = chestCF * C(0, 0.2, -2.95) -- superfície da frente do peito
	local fistFront = C(0, -7.8, -2.85)

	-- rosto: olhos bravos brilhando
	local F = style == "yeti" and -4.7 or -4.55
	if style == "yeti" then
		round("body", C(0, 12.2, -4.0), V(3.4, 3, 1.4), d.face, Enum.Material.Ice)
	end
	boss.eyes = {}
	local browColor = style == "yeti" and Color3.fromRGB(40, 80, 150) or d.limb:Lerp(Color3.new(0, 0, 0), 0.5)
	for _, x in ipairs({ -0.95, 0.95 }) do
		local tilt = x > 0 and 0.22 or -0.22
		table.insert(boss.eyes, addPart(boss, "body", V(1.1, 0.6, 0.3), C(x, 12.75, F - 0.1) * A(0, 0, tilt), d.eye, neon))
		addPart(boss, "body", V(1.5, 0.45, 0.5), C(x, 13.4, F - 0.1) * A(0, 0, tilt * 1.4), browColor, Enum.Material.SmoothPlastic)
	end
	local mouthColor = style == "magma" and d.accent or Color3.fromRGB(25, 20, 30)
	if style == "yeti" or style == "magma" then
		-- boca aberta com presas
		addPart(boss, "body", V(2.4, 1.1, 0.2), C(0, 11.3, F - 0.05), mouthColor, style == "magma" and neon or Enum.Material.SmoothPlastic)
		for _, x in ipairs({ -0.75, 0.75 }) do
			addPart(boss, "body", V(0.4, 0.7, 0.25), C(x, 11.6, F - 0.15) * A(0, 0, math.rad(45)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
			addPart(boss, "body", V(0.3, 0.45, 0.25), C(x * 0.5, 11, F - 0.15) * A(0, 0, math.rad(45)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
		end
	else
		addPart(boss, "body", V(2.2, 0.35, 0.2), C(0, 11.5, F - 0.05), mouthColor, Enum.Material.SmoothPlastic)
	end

	if style == "golem" then
		local leaf = d.accent
		local greens = { leaf, leaf:Lerp(Color3.new(1, 1, 0.4), 0.25), leaf:Lerp(Color3.new(0, 0, 0), 0.25) }
		local bark = d.limb:Lerp(Color3.new(0, 0, 0), 0.25)
		-- tufos de folhas (cubinhos girados)
		local function leafy(g, pos, r, n)
			for i = 1, n or 3 do
				local sz = r * (1 - i * 0.15)
				addPart(boss, g, V(sz, sz * 0.8, sz), C(pos + V(jr(r * 0.5), jr(r * 0.25), jr(r * 0.5))) * A(jr(0.7), jr(1.5), jr(0.7)), greens[(i - 1) % 3 + 1], d.accentMat)
			end
		end
		leafy("body", V(0, 14.4, -2.4), 2.2, 4)
		leafy("body", V(-1.6, 14, -1.4), 1.6)
		leafy("body", V(1.6, 14.1, -1.6), 1.6)
		leafy("body", V(0, 12.9, 1.8), 2.2, 4) -- costas
		leafy("body", V(-2.6, 10.6, 0.8), 1.6)
		leafy("body", V(2.6, 10.6, 0.8), 1.6)
		leafy("body", V(0, 5.6, -2.2), 1.4) -- cintura
		-- chifres de madeira curvos
		for _, x in ipairs({ -1, 1 }) do
			local p = seg("body", V(x * 1.6, 13.9, -2.4), x * 0.65, 1.9, 0.95, d.limb, Enum.Material.Wood)
			p = seg("body", p, x * 0.2, 1.6, 0.75, d.limb, Enum.Material.Wood)
			seg("body", p, -x * 0.3, 1.1, 0.5, bark, Enum.Material.Wood)
		end
		-- runa hexagonal no peito
		hex("body", chestFront, 1.35, d.eye, 0.26)
		addPart(boss, "body", V(0.8, 0.8, 0.15), chestFront * A(0, 0, math.rad(45)), d.eye, neon)
		-- cipós no tronco
		addPart(boss, "body", V(0.35, 6.4, 0.35), chestFront * C(-1.8, -1.2, 0.1) * A(0, 0, 0.6), greens[3], d.accentMat)
		addPart(boss, "body", V(0.35, 5.6, 0.35), chestFront * C(2.2, -1.6, 0.1) * A(0, 0, -0.35), greens[3], d.accentMat)
		for _, g in ipairs({ "armL", "armR" }) do
			leafy(g, V(0, 1.9, 0.2), 1.8, 4) -- ombreira de folhas
			addPart(boss, g, V(3.3, 0.4, 3.3), C(0, -3.4, 0) * A(0, 0, 0.3), greens[3], d.accentMat) -- cipó
			leafy(g, V(0, -6, 0.6), 1.1, 2)
			hex(g, fistFront, 0.95, d.eye, 0.2)
			for _, x in ipairs({ -1.3, 0, 1.3 }) do -- dedos de galho
				addPart(boss, g, V(0.8, 1.4, 0.8), C(x, -9.6, -1.2) * A(jr(0.3), 0, jr(0.3)), bark, Enum.Material.Wood)
			end
		end
		for _, g in ipairs({ "legL", "legR" }) do
			leafy(g, V(0, -0.3, -1.4), 1.2, 2)
			addPart(boss, g, V(0.2, 1.4, 0.14), C(0, -3.1, -1.6), d.eye, neon)
			leafy(g, V(0, -3.4, 1.2), 1, 2)
		end
		glow(torso, d.eye, 14, 1.2)
	elseif style == "yeti" then
		local ice = d.accent
		local iceDeep = Color3.fromRGB(70, 150, 235)
		local crystal = { Transparency = 0.15, Reflectance = 0.1 }
		local glass = Enum.Material.Glass
		-- coroa de cristais na cabeça
		seg("body", V(0, 13.8, -2.4), 0, 3, 1.1, ice, glass, crystal)
		for _, x in ipairs({ -1, 1 }) do
			seg("body", V(x * 1.1, 13.7, -2.2), x * 0.4, 2.5, 0.95, iceDeep, glass, crystal)
			seg("body", V(x * 1.9, 13.3, -1.8), x * 0.85, 1.9, 0.8, ice, glass, crystal)
		end
		-- pelo branco desgrenhado em volta do rosto e no peito
		for _, x in ipairs({ -1, 1 }) do
			ellip("body", C(x * 2.1, 12.1, -3.3), V(1.4, 3.2, 1.6), d.body, d.bodyMat)
		end
		ellip("body", C(0, 13.9, -3.4), V(3.6, 1.1, 1.4), d.body, d.bodyMat)
		ellip("body", chestFront * C(0, -0.6, -0.1), V(4.6, 3.2, 0.9), d.limb, d.bodyMat)
		-- espinhos de cristal nas costas
		for i, y in ipairs({ 12.6, 10.8, 8.8 }) do
			for _, x in ipairs({ -1.7, 1.7 }) do
				addPart(boss, "body", V(1.2, 3.4 - i * 0.5, 1.2), C(x, y, 2.9 + i * 0.1) * A(-0.75, 0, x > 0 and -0.35 or 0.35), i == 2 and iceDeep or ice, glass, crystal)
			end
		end
		for _, g in ipairs({ "armL", "armR" }) do
			seg(g, V(0, 1.6, 0.6), 0, 2, 0.9, ice, glass, crystal) -- espinho do ombro
			seg(g, V(0, -5, 1.6), 0, 1.8, 0.8, iceDeep, glass, crystal)
			for _, x in ipairs({ -1.3, 0, 1.3 }) do
				addPart(boss, g, V(0.75, 1.4, 0.75), C(x, -7.2, -2.7) * A(-1.2, 0, 0), ice, glass, crystal) -- cristais nos nós dos dedos
			end
		end
		for _, g in ipairs({ "legL", "legR" }) do
			for _, x in ipairs({ -1.1, 0, 1.1 }) do
				addPart(boss, g, V(0.65, 1.2, 0.65), C(x, -4.3, -2.8) * A(-1.3, 0, 0), ice, glass, crystal)
			end
		end
		glow(torso, d.eye, 14, 1.4)
	elseif style == "magma" then
		local lava = d.accent
		local hot = Color3.fromRGB(255, 190, 60)
		local rock = d.body:Lerp(Color3.new(0, 0, 0), 0.25)
		-- chifres grandes e curvos (rocha -> laranja -> brasa)
		for _, x in ipairs({ -1, 1 }) do
			local p = seg("body", V(x * 1.8, 13.6, -2.6), x * 1.3, 1.6, 1.3, rock, Enum.Material.Basalt)
			p = seg("body", p, x * 0.7, 1.9, 1.1, Color3.fromRGB(230, 110, 30), Enum.Material.SmoothPlastic)
			p = seg("body", p, x * 0.1, 1.7, 0.85, lava, neon)
			seg("body", p, -x * 0.5, 1.2, 0.55, hot, neon)
		end
		-- espinhos de rocha nas costas
		for _, x in ipairs({ -2, 0, 2 }) do
			seg("body", V(x, 12.8, 1.6), x * 0.15, 1.8, 0.9, rock, Enum.Material.Basalt)
		end
		-- cinto com joia brilhante
		addPart(boss, "body", V(6.8, 1.2, 5.2), C(0, 6.1, -0.25), Color3.fromRGB(40, 28, 22), Enum.Material.Slate)
		addPart(boss, "body", V(2, 2, 0.3), C(0, 6.1, -2.95) * A(0, 0, math.rad(45)), Color3.fromRGB(150, 95, 40), Enum.Material.Metal)
		addPart(boss, "body", V(1.3, 1.3, 0.3), C(0, 6.1, -3.1) * A(0, 0, math.rad(45)), hot, neon)
		for _, g in ipairs({ "armL", "armR" }) do
			seg(g, V(0, 1.9, 0), 0, 1.5, 0.9, lava, neon) -- espinho de lava no ombro
		end
		glow(torso, d.light, 18, 2)
		local fire = Instance.new("ParticleEmitter")
		fire.Color = ColorSequence.new(Color3.fromRGB(255, 200, 60), Color3.fromRGB(255, 60, 0))
		fire.LightEmission = 1
		fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
		fire.Transparency = NumberSequence.new(0.2, 1)
		fire.Rate = 18
		fire.Lifetime = NumberRange.new(0.5, 0.9)
		fire.Speed = NumberRange.new(4, 7)
		fire.SpreadAngle = Vector2.new(25, 25)
		fire.EmissionDirection = Enum.NormalId.Top
		fire.Parent = head
	elseif style == "cosmic" then
		local line = d.accent
		local cyan = d.accent2
		local gold = Color3.fromRGB(255, 205, 70)
		local starY = Color3.fromRGB(255, 235, 90)
		local dark = d.body:Lerp(Color3.new(0, 0, 0), 0.35)
		local shard = { Transparency = 0.2, Reflectance = 0.15 }
		-- linhas neon na armadura
		addPart(boss, "body", V(0.22, 3.8, 0.15), chestFront * C(-2.5, -0.2, 0) * A(0, 0, -0.3), line, neon)
		addPart(boss, "body", V(0.22, 3.8, 0.15), chestFront * C(2.5, -0.2, 0) * A(0, 0, 0.3), line, neon)
		addPart(boss, "body", V(5.4, 0.22, 0.15), chestFront * C(0, 1.8, 0), cyan, neon)
		addPart(boss, "body", V(4.6, 0.22, 0.15), C(0, 6.3, -3.0), line, neon)
		-- estrela amarela no peito
		for i = 0, 4 do
			addPart(boss, "body", V(0.8, 1.6, 0.15), chestFront * C(0, 0, -0.05) * A(0, 0, math.rad(i * 72)) * C(0, 0.75, 0), starY, neon)
		end
		addPart(boss, "body", V(1.1, 1.1, 0.15), chestFront * C(0, 0, -0.08), starY, neon)
		glow(torso, starY, 10, 1)
		-- chifre na testa, aletas do elmo e auréola dourada
		addPart(boss, "body", V(0.85, 2.6, 0.85), C(0, 15.3, -3.9) * A(-0.35, 0, 0), dark, Enum.Material.Metal)
		addPart(boss, "body", V(0.5, 1.4, 0.5), C(0, 17.2, -4.6) * A(-0.35, 0, 0), cyan, neon)
		for _, x in ipairs({ -1, 1 }) do
			seg("body", V(x * 2, 13.4, -2.6), x * 0.9, 1.8, 0.6, dark, Enum.Material.Metal)
		end
		ring("body", C(0, 18.8, -2.8) * A(-0.2, 0, 0), 2.2, 14, 1.05, gold)
		-- anéis de energia em volta do corpo
		ring("body", C(0, 6.5, 0) * A(0.15, 0, 0.1), 7, 18, 2.5, gold)
		ring("body", C(0, 4.2, 0) * A(-0.1, 0, -0.14), 6, 16, 2.4, cyan)
		-- asas de cristal (rosa / roxo / azul / ciano), em leque
		local wingColors = { Color3.fromRGB(255, 120, 220), Color3.fromRGB(190, 110, 255), Color3.fromRGB(120, 150, 255), cyan }
		for _, x in ipairs({ -1, 1 }) do
			for i = 1, 6 do
				local t = x * (0.15 + (i - 1) * 0.27)
				seg("body", V(x * 2.4, 11.6, 2.9 + i * 0.12), t, 8.4 - i * 0.75, 1.2, wingColors[(i - 1) % 4 + 1], Enum.Material.Glass, shard, 0.35)
			end
		end
		for _, g in ipairs({ "armL", "armR" }) do
			addPart(boss, g, V(3.9, 0.25, 3.9), C(0, -1.2, 0), cyan, neon)
			addPart(boss, g, V(3.9, 0.3, 3.9), C(0, -6.3, -0.4), line, neon)
			addPart(boss, g, V(0.25, 2.4, 0.15), fistFront, cyan, neon)
		end
		for _, g in ipairs({ "legL", "legR" }) do
			addPart(boss, g, V(3.5, 0.3, 3.5), C(0, -1.2, 0), line, neon)
			addPart(boss, g, V(0.22, 1.6, 0.15), C(0, -3.1, -1.6), cyan, neon)
		end
		glow(head, d.light, 20, 2)
		local stars = Instance.new("ParticleEmitter")
		stars.Color = ColorSequence.new(gold, cyan)
		stars.LightEmission = 1
		stars.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
		stars.Rate = 12
		stars.Lifetime = NumberRange.new(0.8, 1.4)
		stars.Speed = NumberRange.new(1, 3)
		stars.SpreadAngle = Vector2.new(180, 180)
		stars.Parent = torso
	end

	return torso, head
end

local function buildGui(boss, head)
	local d = boss.def
	local gui = Instance.new("BillboardGui")
	gui.Name = "BossTag"
	gui.Size = UDim2.fromOffset(240, 110)
	gui.StudsOffset = Vector3.new(0, 6 * d.scale, 0)
	gui.MaxDistance = 80
	gui.LightInfluence = 0
	gui.Parent = head

	local alert = Instance.new("TextLabel")
	alert.Name = "Alert"
	alert.Size = UDim2.new(1, 0, 0.36, 0)
	alert.BackgroundTransparency = 1
	alert.Font = Enum.Font.FredokaOne
	alert.TextScaled = true
	alert.Text = "❗"
	alert.TextColor3 = Color3.fromRGB(255, 60, 60)
	alert.Visible = false
	alert.Parent = gui

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "BossName"
	nameLabel.Size = UDim2.new(1, 0, 0.34, 0)
	nameLabel.Position = UDim2.fromScale(0, 0.36)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.FredokaOne
	nameLabel.TextScaled = true
	nameLabel.Text = "👑 " .. d.name .. "  ⚡" .. Format.Short(Config.BossSpeedStat(boss.zoneIndex))
	nameLabel.TextColor3 = d.nameColor
	nameLabel.Parent = gui
	local s1 = Instance.new("UIStroke")
	s1.Thickness = 2.5
	s1.Parent = nameLabel

	local state = Instance.new("TextLabel")
	state.Name = "State"
	state.Size = UDim2.new(1, 0, 0.28, 0)
	state.Position = UDim2.fromScale(0, 0.72)
	state.BackgroundTransparency = 1
	state.Font = Enum.Font.FredokaOne
	state.TextScaled = true
	state.Text = "Dormindo… 💤"
	state.TextColor3 = Color3.fromRGB(200, 210, 230)
	state.Parent = gui
	local s2 = Instance.new("UIStroke")
	s2.Thickness = 2
	s2.Parent = state

	boss.stateLabel = state
	boss.alertLabel = alert
end

local function makeSound(parent, id, volume, speed)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.PlaybackSpeed = speed
	sound.RollOffMaxDistance = 140
	sound.RollOffMinDistance = 15
	sound.Parent = parent
	return sound
end

-- Modelo 3D pronto no lugar dos blocos (opcional):
--   Config.BossModels[estilo] = { id = <asset id do Roblox>, yaw = <graus> }  ou
--   ReplicatedStorage.BossMeshes.<estilo> (golem / yeti / magma / cosmic).
-- Os blocos continuam existindo (invisíveis) para a animação; o modelo é soldado no tronco.
local function findCustomBoss(style)
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("BossMeshes")
	local src = folder and folder:FindFirstChild(style)
	if src then
		return src:Clone()
	end
	local cfg = Config.BossModels and Config.BossModels[style]
	local id = cfg and tonumber(cfg.id)
	if id and id > 0 then
		local ok, container = pcall(function()
			return game:GetService("InsertService"):LoadAsset(id)
		end)
		if ok and container then
			local m = container:FindFirstChildWhichIsA("Model") or container:FindFirstChildWhichIsA("BasePart")
			if m then
				m.Parent = nil
				container:Destroy()
				return m
			end
			container:Destroy()
		else
			warn("[BossService] não consegui carregar o modelo do boss " .. style .. ": " .. tostring(container))
		end
	end
	return nil
end

local function attachCustom(boss, torso)
	local src = boss.custom
	boss.custom = nil
	local model = src
	if src:IsA("BasePart") then
		model = Instance.new("Model")
		src.Parent = model
	end
	model.Name = "Visual"
	boss.glowParts = {}
	local s = boss.def.scale
	local cfg = (Config.BossModels and Config.BossModels[boss.def.style]) or {}
	-- height/center: tamanho e centro da caixa do modelo nas coordenadas do rig (escala 1)
	local rigged = model:FindFirstChildWhichIsA("Bone", true) ~= nil
	local height = tonumber((not rigged and cfg.heightNoRig) or cfg.height) or 15
	local c0 = (not rigged and cfg.centerNoRig) or cfg.center
	local center = typeof(c0) == "Vector3" and c0 or nil
	local _, size = model:GetBoundingBox()
	if size.Y > 0 then
		pcall(function()
			model:ScaleTo(model:GetScale() * (height * s) / size.Y)
		end)
	end
	local bboxCF, bsize = model:GetBoundingBox()
	local offset = model:GetPivot():ToObjectSpace(bboxCF)
	local yaw = math.rad(tonumber(cfg.yaw) or 0)
	local rootCF = CFrame.lookAt(boss.pos, boss.pos + boss.look)
	local at = center and CFrame.new(center * s) or CFrame.new(0, bsize.Y / 2, 0)
	model:PivotTo(rootCF * at * CFrame.Angles(0, yaw, 0) * offset:Inverse())
	boss.model:SetAttribute("RestRoot", rootCF)
	-- peças nomeadas como os grupos do rig (body/armL/armR/legL/legR) seguem a animação
	-- daquele grupo; peças com "Glow" no nome viram neon
	local groupPart = {}
	for i, g in ipairs(boss.groups) do
		groupPart[g] = groupPart[g] or boss.parts[i]
	end
	local groupNames = {}
	for name in pairs(boss.def.legs or {}) do
		table.insert(groupNames, name)
	end
	for _, g in ipairs({ "armL", "armR", "legL", "legR", "body" }) do
		table.insert(groupNames, g)
	end
	local function groupOf(name)
		for _, g in ipairs(groupNames) do
			if string.find(name, g, 1, true) then
				return g
			end
		end
		return nil
	end
	-- Dragão/Serpente com esqueleto (Bones): o BeastClient anima no cliente, como a aranha
	local style = boss.def.style
	boss.clientAnim = (style == "dragao" or style == "serpente") and model:FindFirstChildWhichIsA("Bone", true) ~= nil
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			local isGlow = string.find(d.Name, "Glow", 1, true) ~= nil
			if isGlow or string.find(d.Name, "Lava", 1, true) then
				d.Material = Enum.Material.Neon
				d.Color = isGlow and boss.def.eye or boss.def.accent
				if d:IsA("MeshPart") then
					pcall(function()
						d.TextureID = ""
					end)
				end
				for _, sa in ipairs(d:GetChildren()) do
					if sa:IsA("SurfaceAppearance") then
						sa:Destroy()
					end
				end
				if isGlow then
					table.insert(boss.glowParts, d)
				end
			end
			if boss.def.attack == "spider" or boss.clientAnim then
				-- a marcha da aranha (e os ossos do dragão/serpente) rodam no cliente: peças paradas no servidor
				d.Anchored = true
			else
				local w = Instance.new("WeldConstraint")
				w.Part0 = groupPart[groupOf(d.Name) or "body"] or torso
				w.Part1 = d
				w.Parent = d
			end
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		elseif boss.clientAnim and (d:IsA("AnimationController") or d:IsA("Animator")) then
			-- quem anima é o cliente (ossos)
			d:Destroy()
		elseif boss.clientAnim and d:IsA("JointInstance") then
			-- as juntas do importador ligam as malhas à peça que guarda os ossos: sem elas a pele não segue os ossos.
			-- Só sai a junta dos olhos (Glow), que o cliente prende ao osso da cabeça.
			local p0, p1 = d.Part0, d.Part1
			if (p0 and string.find(p0.Name, "Glow", 1, true)) or (p1 and string.find(p1.Name, "Glow", 1, true)) then
				d:Destroy()
			end
		end
	end
	if model:IsA("BasePart") then
		model.Anchored = false
	end
	model.Parent = boss.model
	for _, p in ipairs(boss.parts) do
		p.Transparency = 1
	end
	local hl = Instance.new("Highlight")
	hl.FillColor = EYE_RAGE
	hl.FillTransparency = 0.6
	hl.OutlineColor = EYE_RAGE
	hl.Enabled = false
	hl.Parent = model
	boss.rageHighlight = hl
end

local function spawnBoss(zoneIndex)
	local def = BOSSES[zoneIndex]
	local zone = Config.Zones[zoneIndex]
	if not def or not zone then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Boss_" .. zoneIndex
	local boss = {
		zoneIndex = zoneIndex,
		def = def,
		model = model,
		parts = {},
		offsets = {},
		groups = {},
		cframes = {},
		pos = zone.center,
		look = Vector3.new(0, 0, 1),
		state = "idle",
		stateTime = 0,
		aggro = {}, -- [Player] = true
		target = nil,
		phase = 0,
		walk = 0,
		raise = 0,
		lean = 0,
		shake = 0,
		patrolGoal = nil,
		patrolWait = math.random() * 2,
	}
	local torso, head = buildRig(boss)
	-- escala do boss: o cliente (SpiderClient/BeastClient) precisa dela para animar
	model:SetAttribute("Scale", def.scale)
	boss.custom = findCustomBoss(def.style)
	boss.hasCustom = boss.custom ~= nil
	boss.torso = torso
	model.PrimaryPart = torso
	buildGui(boss, head)
	boss.roar = makeSound(torso, "rbxasset://sounds/uuhhh.mp3", 2, 0.45)
	boss.stompSound = makeSound(torso, "rbxasset://sounds/swordlunge.wav", 1.5, 0.6)
	boss.growl = makeSound(torso, "rbxasset://sounds/uuhhh.mp3", 2.2, 0.28)
	boss.whoosh = makeSound(torso, "rbxasset://sounds/swordslash.wav", 1.6, 0.55)
	boss.thud = makeSound(torso, "rbxasset://sounds/action_jump_land.mp3", 3, 0.45)
	boss.webSound = boss.whoosh
	boss.biteSound = boss.whoosh
	boss.eatSound = boss.growl
	if def.style == "dragao" or def.style == "serpente" then
		local function bs(key, fallback, vol, speed)
			local id, custom = Config.BossSound(def.style, key, fallback)
			return makeSound(torso, id, custom and vol or 2, custom and 1 or speed)
		end
		if def.style == "dragao" then
			boss.roar = bs("rugido", "rbxasset://sounds/uuhhh.mp3", 3, 0.3)
			boss.fireSound = bs("fogo", "rbxasset://sounds/swordslash.wav", 3, 0.25)
		else
			boss.roar = bs("sibilo", "rbxasset://sounds/uuhhh.mp3", 2.5, 0.45)
			boss.growl = bs("sibilo", "rbxasset://sounds/uuhhh.mp3", 2.5, 0.6)
			boss.whoosh = bs("bote", "rbxasset://sounds/swordslash.wav", 2.5, 0.55)
		end
	end
	if def.attack == "spider" then
		local function sp(key, fallback, vol, speed)
			local id, custom = Config.SpiderSound(key, fallback)
			return makeSound(torso, id, custom and vol or 2, custom and 1 or speed)
		end
		boss.roar = sp("chiado", "rbxasset://sounds/uuhhh.mp3", 2.5, 0.45)
		boss.growl = sp("chiado", "rbxasset://sounds/uuhhh.mp3", 2, 0.28)
		boss.eatSound = sp("estalos", "rbxasset://sounds/uuhhh.mp3", 2.2, 0.28)
		boss.webSound = sp("teia", "rbxasset://sounds/swordslash.wav", 2, 0.55)
		boss.biteSound = sp("mordida", "rbxasset://sounds/swordslash.wav", 2.5, 0.55)
	end
	local rage = Instance.new("PointLight")
	rage.Name = "RageLight"
	rage.Color = EYE_RAGE
	rage.Range = 14
	rage.Brightness = 4
	rage.Enabled = false
	rage.Parent = head
	boss.rageLight = rage
	-- cores para o "susto" no cliente (Jumpscare.luau)
	model:SetAttribute("BodyColor", def.body)
	model:SetAttribute("LimbColor", def.limb)
	model:SetAttribute("EyeColor", def.eye)
	model:SetAttribute("AccentColor", def.accent)
	model:SetAttribute("Style", def.style)
	boss.pos = Vector3.new(zone.center.X, groundY(boss, zone.center.X, zone.center.Z), zone.center.Z)
	model:SetAttribute("BossName", def.name)
	model:SetAttribute("Zone", zoneIndex)
	model.Parent = bossesFolder
	table.insert(bosses, boss)
end

local spiderPose

----------------------------------------------------------------------
-- Aranha: cada pata anda sozinha (marcha alternada de 4 + 4), na direção
-- do movimento (frente, trás, esquerda, direita) e girando no lugar ao virar.
-- Ataques: patas da frente agarram, presas mastigam; empina para atirar teia.
----------------------------------------------------------------------
spiderPose = function(boss, t, root, s)
	local h = Config.SpiderRig.hinge * s
	local hinge = CFrame.new(h)
	return { body = root * hinge * CFrame.Angles(boss.lean, 0, 0) * hinge:Inverse() }
end

----------------------------------------------------------------------
-- Animação: move todas as peças de uma vez (BulkMoveTo)
----------------------------------------------------------------------
local function pose(boss, t)
	local s = boss.def.scale
	local root = CFrame.lookAt(boss.pos, boss.pos + boss.look)
	local w = boss.walk
	local sw = math.sin(boss.phase)
	local swing = sw * 0.65 * w
	local bob = math.abs(sw) * 0.6 * w + math.sin(t * 2) * 0.08 * s
	local shake = boss.shake
	if shake > 0 then
		root = root * CFrame.new((math.random() - 0.5) * shake, 0, (math.random() - 0.5) * shake)
	end
	local waist = CFrame.new(0, HIP_Y * s, 0)
	local body = root * CFrame.new(0, bob, 0) * waist * CFrame.Angles(-0.1 * w + boss.lean, 0, sw * 0.05 * w) * waist:Inverse()
	local raise = boss.raise
	local pivots
	-- sem o modelo importado, o boss usa o rig de blocos (bípede)
	local gait = boss.hasCustom and boss.def.gait or "biped"
	local J = boss.hasCustom and boss.def.joints or {}
	-- gira o grupo em volta da sua junta (J) mantendo o pivô original do rig (rest)
	local function around(base, g, rot, rest)
		local j = (J[g] or rest.Position / s) * s
		return base * CFrame.new(j) * rot * CFrame.new(-j) * rest
	end
	local restLegL, restLegR = CFrame.new(-HIP_X * s, HIP_Y * s, 0), CFrame.new(HIP_X * s, HIP_Y * s, 0)
	local restArmL, restArmR = CFrame.new(-SHOULDER_X * s, SHOULDER_Y * s, 0), CFrame.new(SHOULDER_X * s, SHOULDER_Y * s, 0)
	if gait == "quad" then
		-- 4 patas: pares diagonais, levanta as patas da frente no ataque
		local qb = root * CFrame.new(0, math.abs(sw) * 0.25 * w * s, 0)
		local qbody = qb * CFrame.new(0, 7 * s, 0) * CFrame.Angles(-raise * 0.25 + boss.lean * 0.5, 0, sw * 0.03 * w) * CFrame.new(0, -7 * s, 0)
		pivots = {
			body = qbody,
			legL = around(root, "legL", CFrame.Angles(swing * 0.8, 0, 0), restLegL),
			legR = around(root, "legR", CFrame.Angles(-swing * 0.8, 0, 0), restLegR),
			armL = around(qbody, "armL", CFrame.Angles(-swing * 0.8 + raise * 0.6, 0, 0), restArmL),
			armR = around(qbody, "armR", CFrame.Angles(swing * 0.8 + raise * 0.6, 0, 0), restArmR),
		}
	elseif gait == "serpent" then
		-- serpente: corpo ondula de lado, cauda chicoteia ao contrário, bote no ataque
		local wig = math.sin(boss.phase * 0.7) * (0.12 * w + 0.03)
		local sbody = root * CFrame.Angles(0, wig, 0) * CFrame.new(0, 2.4 * s, 0)
			* CFrame.Angles(-raise * 0.3 + boss.lean, 0, wig * 0.6) * CFrame.new(0, -2.4 * s, 0)
		pivots = {
			body = sbody,
			legL = around(root, "legL", CFrame.Angles(0, -wig * 2.2, 0), restLegL),
			legR = sbody * restLegR,
			armL = sbody * restArmL,
			armR = sbody * restArmR,
		}
	elseif gait == "spider" then
		pivots = spiderPose(boss, t, root, s)
	elseif gait == "float" then
		-- flutua: sobe e desce devagar, tentáculos balançam
		local fb = root * CFrame.new(0, (1.2 + math.sin(t * 1.6) * 0.6) * s, 0) * CFrame.new(0, 10 * s, 0)
			* CFrame.Angles(-0.15 * w + boss.lean, 0, math.sin(t * 1.1) * 0.05) * CFrame.new(0, -10 * s, 0)
		local function wave(k, sx, sz)
			local a = math.sin(t * 2.2 + k) * 0.18 + swing * 0.3
			return CFrame.Angles(a * sz - raise * 0.25 * -sz, 0, -a * sx)
		end
		pivots = {
			body = fb,
			legL = around(fb, "legL", wave(0, -1, 1), restLegL),
			legR = around(fb, "legR", wave(1.6, 1, 1), restLegR),
			armL = around(fb, "armL", wave(3.1, -1, -1), restArmL),
			armR = around(fb, "armR", wave(4.7, 1, -1), restArmR),
		}
	else
		pivots = {
			body = body,
			legL = around(root, "legL", CFrame.Angles(swing, 0, 0), restLegL),
			legR = around(root, "legR", CFrame.Angles(-swing, 0, 0), restLegR),
			armL = around(body, "armL", CFrame.Angles(-swing * 0.9 + raise, 0, -0.12), restArmL),
			armR = around(body, "armR", CFrame.Angles(swing * 0.9 + raise, 0, 0.12), restArmR),
		}
	end
	local cframes = boss.cframes
	for i, offset in ipairs(boss.offsets) do
		local g = boss.groups[i]
		cframes[i] = (pivots[g] or pivots[string.sub(g, 1, 4)] or pivots.body) * offset
	end
	workspace:BulkMoveTo(boss.parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	if boss.custom then
		attachCustom(boss, boss.torso)
	end
end

----------------------------------------------------------------------
-- Estados
----------------------------------------------------------------------
local function setLabel(boss, text, color)
	if boss.stateLabel.Text ~= text then
		boss.stateLabel.Text = text
		boss.stateLabel.TextColor3 = color
	end
end

local function clearChased(boss, player)
	if player:GetAttribute("ChasedBy") == boss.def.name then
		player:SetAttribute("ChasedBy", nil)
	end
end

local function setRage(boss, on)
	if boss.raging == on then
		return
	end
	boss.raging = on
	for _, eye in ipairs(boss.eyes) do
		eye.Color = on and EYE_RAGE or boss.def.eye
	end
	boss.rageLight.Enabled = on
	if boss.rageHighlight then
		boss.rageHighlight.Enabled = on
	end
	for _, g in ipairs(boss.glowParts or {}) do
		g.Color = on and EYE_RAGE or boss.def.eye
	end
end

local function setState(boss, state)
	if (state == "idle" or state == "return" or state == "chase") and boss.held then
		-- nunca deixa ninguém preso
		local held = boss.held
		boss.held = nil
		if held.root and held.root.Parent then
			held.root.Anchored = false
			local hum = held.root.Parent:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.PlatformStand = false
			end
		end
		if held.player then
			held.player:SetAttribute("HeldBy", nil)
			held.player:SetAttribute("Webbed", nil)
		end
		for _, part in ipairs(held.fx or {}) do
			part:Destroy()
		end
	end
	if state ~= "eat" and state ~= "pull" then
		boss.grab = 0
		boss.chomp = 0
	end
	boss.state = state
	boss.stateTime = 0
	boss.alertLabel.Visible = state == "wake" or state == "windup"
	setRage(boss, state == "windup" or state == "slam")
	if state == "idle" then
		setLabel(boss, "Dormindo… 💤", Color3.fromRGB(200, 210, 230))
		boss.patrolGoal = nil
		boss.patrolWait = 1 + math.random() * 2
	elseif state == "wake" then
		setLabel(boss, "CORRA!", Color3.fromRGB(255, 60, 60))
		boss.roar:Play()
	elseif state == "chase" then
		setLabel(boss, "CORRA!", Color3.fromRGB(255, 60, 60))
	elseif state == "windup" then
		setLabel(boss, "⚠️ CUIDADO!", Color3.fromRGB(255, 40, 40))
		boss.growl:Play()
		if boss.victim then
			Remotes.Effect:FireClient(boss.victim, "BossAttack", boss.pos, 0)
		end
	elseif state == "slam" then
		boss.whoosh:Play()
	elseif state == "web" then
		setLabel(boss, "🕸️ TEIA!", Color3.fromRGB(235, 235, 255))
		boss.growl:Play()
	elseif state == "webbed" then
		setLabel(boss, "🕸️ PRESO!", Color3.fromRGB(235, 235, 255))
	elseif state == "fire" then
		setLabel(boss, "🔥 FOGO!", Color3.fromRGB(255, 140, 40))
		boss.roar:Play()
	elseif state == "eat" then
		setLabel(boss, "😱 PEGOU!", Color3.fromRGB(255, 60, 60))
		boss.eatSound:Play()
	elseif state == "stun" then
		setLabel(boss, "CORRA!", Color3.fromRGB(255, 160, 60))
	elseif state == "return" then
		setLabel(boss, "Voltando… 😤", Color3.fromRGB(255, 220, 120))
	end
end

local function characterRoot(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return root, humanoid
end

-- Remove da lista de perseguição quem fugiu, morreu, saiu ou largou a fruta.
local function refreshAggro(boss)
	local zone = zoneOf(boss)
	for player in pairs(boss.aggro) do
		local keep = player.Parent ~= nil and S.Fruit.IsCarrying(player)
		local crossed = false
		if keep then
			local root = characterRoot(player)
			if root then
				keep, crossed = inChaseLane(boss, root.Position)
			else
				keep = false
			end
		end
		if not keep then
			if crossed and S.Game and S.Game.Notify then
				S.Game.Notify(player, ("🏃 Você escapou do %s! A fruta é sua!"):format(boss.def.name), Color3.fromRGB(120, 255, 140))
			end
			boss.aggro[player] = nil
			clearChased(boss, player)
			if boss.target == player then
				boss.target = nil
			end
		end
	end
end

local function pickTarget(boss)
	local best, bestDist
	for player in pairs(boss.aggro) do
		local root = characterRoot(player)
		if root then
			local dist = (flat(root.Position) - flat(boss.pos)).Magnitude
			if not bestDist or dist < bestDist then
				best, bestDist = player, dist
			end
		end
	end
	return best
end

local function stompEffect(boss, position)
	local d = boss.def
	local ring = Instance.new("Part")
	ring.Name = "Shockwave"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.Neon
	ring.Color = d.accentMat == Enum.Material.Neon and d.accent or d.eye
	ring.Transparency = 0.25
	ring.Size = Vector3.new(0.3, 2, 2)
	ring.CFrame = CFrame.new(position + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = bossesFolder
	TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.3, 26 * d.scale, 26 * d.scale),
		Transparency = 1,
	}):Play()
	-- segundo anel, mais lento, para a onda "rolar" pelo chão
	local ring2 = ring:Clone()
	ring2.Transparency = 0.45
	ring2.Color = Color3.fromRGB(255, 255, 255)
	ring2.Parent = bossesFolder
	TweenService:Create(ring2, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.3, 16 * d.scale, 16 * d.scale),
		Transparency = 1,
	}):Play()

	local dust = Instance.new("Part")
	dust.Anchored = true
	dust.CanCollide = false
	dust.CanQuery = false
	dust.CanTouch = false
	dust.Transparency = 1
	dust.Size = Vector3.new(1, 1, 1)
	dust.CFrame = CFrame.new(position + Vector3.new(0, 0.5, 0))
	dust.Parent = bossesFolder
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.fromRGB(200, 185, 160))
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 3.5) })
	emitter.Transparency = NumberSequence.new(0.3, 1)
	emitter.Lifetime = NumberRange.new(0.5, 0.9)
	emitter.Speed = NumberRange.new(10, 18)
	emitter.SpreadAngle = Vector2.new(80, 80)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Rate = 0
	emitter.Parent = dust
	emitter:Emit(35)
	-- pedrinhas que pulam do chão
	local rocks = Instance.new("ParticleEmitter")
	rocks.Color = ColorSequence.new(d.limb)
	rocks.Size = NumberSequence.new(0.5)
	rocks.Lifetime = NumberRange.new(0.5, 0.8)
	rocks.Speed = NumberRange.new(16, 26)
	rocks.SpreadAngle = Vector2.new(50, 50)
	rocks.Acceleration = Vector3.new(0, -60, 0)
	rocks.EmissionDirection = Enum.NormalId.Top
	rocks.Rate = 0
	rocks.Parent = dust
	rocks:Emit(14)

	boss.stompSound:Play()
	boss.thud:Play()
	task.delay(1.2, function()
		ring:Destroy()
		ring2:Destroy()
		dust:Destroy()
	end)
end

local function hitPlayer(boss, player, noFx, damage)
	local root, humanoid = characterRoot(player)
	if not root then
		return
	end
	local away = flat(root.Position - boss.pos)
	if away.Magnitude < 0.1 then
		away = boss.look
	end
	away = away.Unit

	-- a fruta cai para trás, entre o jogador e o boss
	S.Fruit.KnockOff(player, -away)
	humanoid:TakeDamage(damage or boss.def.damage)

	if humanoid.Health <= 0 and not noFx then
		-- morreu para o boss: na primeira vez, o "susto" (jumpscare) na tela
		local data = S.Data and S.Data.Get and S.Data.Get(player)
		if data and not data.BossScareSeen then
			data.BossScareSeen = true
			Remotes.Effect:FireClient(player, "BossScare", boss.pos, boss.zoneIndex)
		else
			Remotes.Effect:FireClient(player, "BossKO", boss.pos, boss.zoneIndex)
		end
	end

	local knock = away * KNOCK_SPEED + Vector3.new(0, KNOCK_UP, 0)
	pcall(function()
		root.AssemblyLinearVelocity = knock
	end)
	-- o personagem é simulado no cliente: ele aplica o empurrão (BossClient)
	player:SetAttribute("BossKnockDir", knock)
	player:SetAttribute("BossKnockAt", os.clock())

	if S.Game and S.Game.Notify then
		S.Game.Notify(player, ("💥 O %s derrubou sua fruta!"):format(boss.def.name), Color3.fromRGB(255, 90, 90))
	end
end

local function turnTo(boss, dir, dt)
	local look = flat(boss.look:Lerp(dir, math.clamp(dt * TURN_RATE, 0, 1)))
	boss.look = look.Magnitude > 0.01 and look.Unit or dir
end

-- move o boss em direção a um ponto; devolve a distância restante
local function stepToward(boss, goal, speed, dt, keepFacing)
	local zone = zoneOf(boss)
	local delta = flat(goal - boss.pos)
	local dist = delta.Magnitude
	if dist > 0.05 then
		local dir = delta.Unit
		local step = math.min(dist, speed * dt)
		local nextPos = (boss.state == "idle") and clampToZone(zone, boss.pos + dir * step) or clampToLane(boss, boss.pos + dir * step)
		local moved = flat(nextPos - boss.pos).Magnitude
		boss.pos = Vector3.new(nextPos.X, groundY(boss, nextPos.X, nextPos.Z), nextPos.Z)
		if not keepFacing then
			turnTo(boss, dir, dt)
		end
		boss.phase += moved * 0.42 / boss.def.scale
		return dist - step, moved / math.max(dt, 1e-3)
	end
	return 0, 0
end

local function faceToward(boss, point, dt)
	local delta = flat(point - boss.pos)
	if delta.Magnitude > 0.1 then
		turnTo(boss, delta.Unit, dt)
	end
end

-- velocidade base = Config.BossWalkSpeed(zona) (1,25x a ⚡ exigida da zona); sobe até +BossRamp em BossRampTime segundos
local function chaseSpeed(boss)
	local base = Config.BossWalkSpeed(boss.zoneIndex)
	local ramp = Config.BossRamp or 0
	local rampTime = Config.BossRampTime or 8
	return base * (1 + ramp * math.clamp((boss.chaseTime or 0) / rampTime, 0, 1))
end


----------------------------------------------------------------------
-- Ataques da aranha: teia (puxa a vítima) e agarrar + comer
----------------------------------------------------------------------
local WEB_COOLDOWN = 7
local FIRE_RANGE = 40 -- o dragão sopra fogo de até esta distância (x escala)
local FIRE_COOLDOWN = 8
local FIRE_INHALE = 0.7
local FIRE_TIME = 1.8
local WEB_SPEED = 110 -- studs/s do fio de teia
local WEB_HIT_RADIUS = 5
local PULL_TIME = 0.5
local EAT_TIME = 1.6
local WEB_HOLD = 2.6 -- segundos no casulo antes de ser puxado
local WEB_PRESSES = 8 -- apertos para escapar da teia

local function mouthCF(boss)
	local s = boss.def.scale
	local root = CFrame.lookAt(boss.pos, boss.pos + boss.look)
	return root * CFrame.new(Config.SpiderRig.mouth * s)
end

local function webPart(name, size, color)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color or Color3.fromRGB(235, 235, 255)
	p.Size = size
	p.Parent = bossesFolder
	return p
end

-- fio entre dois pontos
local function placeStrand(part, a, b, thick)
	local len = (b - a).Magnitude
	part.Size = Vector3.new(thick, thick, math.max(len, 0.1))
	part.CFrame = CFrame.lookAt((a + b) / 2, b)
end

local function releaseVictim(boss, keepWeb)
	local held = boss.held
	boss.held = nil
	if held then
		if held.root and held.root.Parent then
			held.root.Anchored = false
		end
		local hum = held.root and held.root.Parent and held.root.Parent:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.PlatformStand = false
		end
		if held.player then
			held.player:SetAttribute("HeldBy", nil)
			held.player:SetAttribute("Webbed", nil)
		end
		for _, part in ipairs(held.fx or {}) do
			part:Destroy()
		end
	end
	if boss.webFx and not keepWeb then
		for _, part in ipairs(boss.webFx) do
			part:Destroy()
		end
		boss.webFx = nil
	end
	boss.model:SetAttribute("Victim", nil)
end

-- prende a vítima: PlatformStand + ancorada pelo servidor; o cliente trava os controles (HeldBy)
local function grabVictim(boss, player, fromWeb)
	local root, hum = characterRoot(player)
	if not root then
		return false
	end
	releaseVictim(boss, true)
	hum.PlatformStand = true
	root.Anchored = true
	boss.held = { player = player, root = root, humanoid = hum, from = root.Position, fx = {}, bites = 0 }
	player:SetAttribute("HeldBy", boss.def.name)
	boss.model:SetAttribute("Victim", player.UserId)
	if fromWeb then
		-- casulo de teia em volta da vítima
		for i = 1, 3 do
			local ring = webPart("WebCocoon", Vector3.new(0.35, 6.5 - i, 6.5 - i))
			ring.Shape = Enum.PartType.Cylinder
			ring.Transparency = 0.35
			table.insert(boss.held.fx, ring)
		end
	end
	return true
end

-- susto 3D: quando a aranha começa a comer (as mordidas matam); 1ª vez completo, depois curto
local function fireScare(boss, player)
	local data = S.Data and S.Data.Get and S.Data.Get(player)
	local first = data and not data.BossScareSeen
	if data then
		data.BossScareSeen = true
	end
	boss.model:SetAttribute("GrabRoot", boss.pos)
	boss.model:SetAttribute("GrabLook", boss.look)
	Remotes.Effect:FireClient(player, first and "BossScare" or "BossKO", boss.pos, boss.zoneIndex)
end

local function heldGone(boss, held)
	if held.root.Parent and held.player.Parent then
		return false
	end
	-- a vítima já saiu do aggro ao ser agarrada: sem isto o aviso de perseguição ficaria aceso
	clearChased(boss, held.player)
	return true
end

local function placeCocoon(held, spin)
	for i, ring in ipairs(held.fx) do
		ring.CFrame = CFrame.new(held.root.Position + Vector3.new(0, (i - 2) * 1.3, 0))
			* CFrame.Angles(0, spin * (i % 2 == 0 and 1 or -1), math.rad(90))
	end
end

-- come: puxa até as presas e dá 4 mordidas rápidas (dano por mordida); depois solta
local BITES = { 0.45, 0.75, 1.05, 1.35 }
local function updateEat(boss, dt)
	local held = boss.held
	if not held or heldGone(boss, held) then
		releaseVictim(boss)
		return true
	end
	boss.grab = math.min(1, (boss.grab or 0) + dt * 6)
	local k = math.clamp(boss.stateTime / 0.4, 0, 1)
	local mouth = mouthCF(boss)
	local pos = held.from:Lerp(mouth.Position, k * k)
	local shake = boss.stateTime > 0.4 and CFrame.Angles(math.sin(os.clock() * 25) * 0.25, 0, math.cos(os.clock() * 21) * 0.25)
		or CFrame.identity
	held.root.CFrame = CFrame.lookAt(pos, pos - boss.look) * shake
	placeCocoon(held, os.clock() * 3)
	local bite = BITES[held.bites + 1]
	boss.chomp = boss.stateTime > 0.4 and 1 or 0
	if bite and boss.stateTime >= bite then
		held.bites += 1
		boss.biteSound:Play()
		if held.humanoid and held.humanoid.Health > 0 then
			held.humanoid:TakeDamage(boss.def.biteDamage or 30)
		end
	end
	if boss.stateTime >= EAT_TIME then
		releaseVictim(boss)
		if held.player.Parent then
			-- derruba a fruta e empurra (sem dano extra: as mordidas já deram)
			hitPlayer(boss, held.player, true, 0)
			boss.aggro[held.player] = nil
			clearChased(boss, held.player)
		end
		boss.target = nil
		return true
	end
	return false
end

-- atira o fio de teia no ponto onde o alvo vai estar
local function shootWeb(boss, player)
	local root = characterRoot(player)
	if not root then
		return
	end
	local from = mouthCF(boss).Position
	local vel = root.AssemblyLinearVelocity
	local dist = (root.Position - from).Magnitude
	local aim = root.Position + Vector3.new(vel.X, 0, vel.Z) * math.min(dist / WEB_SPEED, 0.6) * 0.5
	local ball = webPart("WebShot", Vector3.new(2.2, 2.2, 2.2))
	ball.Shape = Enum.PartType.Ball
	local strand = webPart("WebStrand", Vector3.new(0.3, 0.3, 1))
	strand.Transparency = 0.2
	boss.webFx = { ball, strand }
	boss.webShot = { from = from, to = aim, t = 0, dur = math.max(0.12, (aim - from).Magnitude / WEB_SPEED), player = player }
	boss.webSound:Play()
end

-- devolve "hit", "miss" ou nil (ainda voando)
local function updateWeb(boss, dt)
	local shot = boss.webShot
	if not shot then
		return "miss"
	end
	shot.t += dt
	local a = math.clamp(shot.t / shot.dur, 0, 1)
	local mouth = mouthCF(boss).Position
	local p = shot.from:Lerp(shot.to, a) + Vector3.new(0, math.sin(a * math.pi) * 3, 0)
	if boss.webFx then
		boss.webFx[1].CFrame = CFrame.new(p)
		placeStrand(boss.webFx[2], mouth, p, 0.3)
	end
	if a < 1 then
		return nil
	end
	boss.webShot = nil
	local root = characterRoot(shot.player)
	if root and boss.aggro[shot.player] and (flat(root.Position) - flat(shot.to)).Magnitude <= WEB_HIT_RADIUS then
		return "hit", shot.player
	end
	return "miss"
end

local function updateBoss(boss, dt, t)
	local zone = zoneOf(boss)
	if not zone then
		return
	end
	boss.stateTime += dt
	refreshAggro(boss)

	local hasAggro = next(boss.aggro) ~= nil
	-- perseguição contínua deixa o boss mais rápido (zera quando ele desiste)
	if hasAggro then
		boss.chaseTime = (boss.chaseTime or 0) + dt
	else
		boss.chaseTime = 0
	end
	local state = boss.state
	if (state == "chase" or state == "wake" or state == "stun") and not hasAggro then
		setState(boss, "return")
		state = "return"
	elseif (state == "idle" or state == "return") and hasAggro then
		setState(boss, "wake")
		state = "wake"
	end

	-- avisa todos que estão sendo caçados
	for player in pairs(boss.aggro) do
		if player:GetAttribute("ChasedBy") ~= boss.def.name then
			player:SetAttribute("ChasedBy", boss.def.name)
		end
		-- foi perseguido carregando a fruta (bônus "escapou do chefe" ao entregar)
		if player:GetAttribute("ChasedThisCarry") ~= true then
			player:SetAttribute("ChasedThisCarry", true)
		end
	end

	local speedNow = 0
	local raiseGoal = 0
	local leanGoal = 0
	if state == "wake" then
		raiseGoal = 2.7
		boss.target = pickTarget(boss)
		local root = boss.target and characterRoot(boss.target)
		if root then
			faceToward(boss, root.Position, dt)
		end
		if boss.stateTime >= WAKE_TIME then
			setState(boss, "chase")
		end
	elseif state == "chase" then
		raiseGoal = 1.25
		if not boss.target or not boss.aggro[boss.target] or boss.stateTime % 1 < dt then
			boss.target = pickTarget(boss)
		end
		local root = boss.target and characterRoot(boss.target)
		if root then
			local remaining
			remaining, speedNow = stepToward(boss, root.Position, chaseSpeed(boss), dt)
			local reach = (flat(root.Position) - flat(boss.pos)).Magnitude
			local isSpider = boss.def.attack == "spider"
			if boss.clientAnim and boss.def.style == "dragao" and reach > (HIT_RANGE + 6) * boss.def.scale
				and reach < FIRE_RANGE * boss.def.scale and boss.stateTime > 1.5 and os.clock() >= (boss.fireReady or 0) then
				boss.victim = boss.target
				boss.fireReady = os.clock() + FIRE_COOLDOWN
				setState(boss, "fire")
				state = "fire"
			elseif isSpider and reach > (HIT_RANGE + 4) * boss.def.scale and reach < 75
				and boss.stateTime > 1.2 and os.clock() >= (boss.webReady or 0) then
				boss.victim = boss.target
				boss.webReady = os.clock() + WEB_COOLDOWN
				setState(boss, "web")
				state = "web"
			elseif reach <= (HIT_RANGE + ATTACK_TRIGGER) * boss.def.scale then
				boss.victim = boss.target
				setState(boss, "windup")
				state = "windup"
			end
		end
	elseif state == "windup" then
		-- para, empina para trás com os braços para cima e os olhos vermelhos
		raiseGoal = 3.05
		leanGoal = 0.32
		boss.shake = 0.25 * boss.def.scale
		local root = boss.victim and characterRoot(boss.victim)
		if root then
			faceToward(boss, root.Position, dt * 1.5)
		end
		if boss.stateTime >= (Config.BossWindup or 0.42) then
			-- trava a direção da investida
			local goal = boss.pos + boss.look * (Config.BossLunge or 6) * boss.def.scale
			if root then
				local delta = flat(root.Position - boss.pos)
				local lunge = math.min(delta.Magnitude, (Config.BossLunge or 6) * boss.def.scale)
				if delta.Magnitude > 0.1 then
					goal = boss.pos + delta.Unit * lunge
				end
			end
			boss.lungeFrom = boss.pos
			boss.lungeTo = clampToLane(boss, goal)
			setState(boss, "slam")
			state = "slam"
		end
	elseif state == "slam" then
		-- investida rápida + pancada no chão
		raiseGoal = 0.55
		leanGoal = -0.5
		boss.shake = 0
		local a = math.clamp(boss.stateTime / SLAM_TIME, 0, 1)
		local e = 1 - (1 - a) * (1 - a)
		local p = boss.lungeFrom:Lerp(boss.lungeTo, e)
		boss.pos = Vector3.new(p.X, groundY(boss, p.X, p.Z), p.Z)
		if a >= 1 then
			local impact = boss.pos + boss.look * 3 * boss.def.scale
			if boss.def.attack ~= "spider" then
				stompEffect(boss, Vector3.new(impact.X, boss.pos.Y, impact.Z))
			else
				boss.thud:Play()
			end
			local victim = boss.victim
			boss.victim = nil
			local root = victim and boss.aggro[victim] and characterRoot(victim)
			local hit = root and (flat(root.Position) - flat(boss.pos)).Magnitude <= HIT_RANGE * boss.def.scale + SLAM_REACH
			if hit and boss.def.attack == "spider" and grabVictim(boss, victim, false) then
				boss.aggro[victim] = nil
				fireScare(boss, victim)
				setState(boss, "eat")
				state = "eat"
			elseif hit then
				hitPlayer(boss, victim)
				boss.aggro[victim] = nil
				clearChased(boss, victim)
				boss.target = nil
				setState(boss, "stun")
			else
				-- errou: pausa curta e volta a perseguir
				setState(boss, "stun")
				boss.stateTime = STUN_TIME - MISS_RECOVER
			end
			if state ~= "eat" then
				state = "stun"
			end
		end
	elseif state == "web" then
		-- empina, mira e atira a teia
		raiseGoal = 2.2
		leanGoal = 0.4
		local root = boss.victim and characterRoot(boss.victim)
		if root and not boss.webFired then
			faceToward(boss, root.Position, dt * 1.5)
		end
		if boss.stateTime >= 0.55 and not boss.webFired then
			boss.webFired = true
			if boss.victim then
				shootWeb(boss, boss.victim)
			end
		end
		if boss.webFired then
			local result, player = updateWeb(boss, dt)
			if result == "hit" and grabVictim(boss, player, true) then
				boss.aggro[player] = nil
				boss.struggle = 0
				player:SetAttribute("Webbed", WEB_PRESSES)
				setState(boss, "webbed")
				state = "webbed"
			elseif result == "miss" then
				releaseVictim(boss)
				boss.webFired = nil
				boss.victim = nil
				setState(boss, "chase")
				state = "chase"
			end
		end
	elseif state == "webbed" then
		-- preso no casulo: dá para escapar apertando várias vezes (o cliente manda "struggle")
		raiseGoal = 1.6
		leanGoal = 0.25
		local held = boss.held
		if not held or heldGone(boss, held) then
			releaseVictim(boss)
			boss.webFired = nil
			setState(boss, "chase")
			state = "chase"
		else
			local mouth = mouthCF(boss).Position
			placeCocoon(held, os.clock() * 0.8)
			if boss.webFx and boss.webFx[2] then
				boss.webFx[1].Transparency = 1
				placeStrand(boss.webFx[2], mouth, held.root.Position, 0.3)
			end
			held.player:SetAttribute("Webbed", math.max(0, WEB_PRESSES - (boss.struggle or 0)))
			if (boss.struggle or 0) >= WEB_PRESSES then
				local player = held.player
				releaseVictim(boss)
				boss.webFired = nil
				if S.Game and S.Game.Notify then
					S.Game.Notify(player, "🕸️ Você se soltou da teia! CORRA!", Color3.fromRGB(120, 255, 140))
				end
				boss.aggro[player] = true
				setState(boss, "stun")
				boss.stateTime = STUN_TIME - MISS_RECOVER
				state = "stun"
			elseif boss.stateTime >= WEB_HOLD then
				held.player:SetAttribute("Webbed", nil)
				setState(boss, "pull")
				state = "pull"
			end
		end
	elseif state == "pull" then
		-- a vítima é arrastada pelo fio até a aranha
		raiseGoal = 1.5
		leanGoal = 0.2
		boss.grab = math.min(1, (boss.grab or 0) + dt * 2)
		local held = boss.held
		if held and heldGone(boss, held) then
			releaseVictim(boss)
			held = nil
		end
		if held then
			local k = math.clamp(boss.stateTime / PULL_TIME, 0, 1)
			local mouth = mouthCF(boss).Position
			held.root.CFrame = CFrame.lookAt(held.from:Lerp(mouth, k * k), boss.pos)
			placeCocoon(held, 0)
			if boss.webFx and boss.webFx[2] then
				placeStrand(boss.webFx[2], mouth, held.root.Position, 0.3)
			end
			if k >= 1 then
				held.from = held.root.Position
				boss.webFired = nil
				if boss.webFx then
					for _, part in ipairs(boss.webFx) do
						part:Destroy()
					end
					boss.webFx = nil
				end
				fireScare(boss, held.player)
				setState(boss, "eat")
				state = "eat"
			end
		else
			boss.webFired = nil
			setState(boss, "chase")
			state = "chase"
		end
	elseif state == "fire" then
		-- dragão: puxa o ar (empina o pescoço) e sopra fogo num cone à frente, pairando
		local root = boss.victim and characterRoot(boss.victim)
		if root then
			faceToward(boss, root.Position, dt * (boss.stateTime < FIRE_INHALE and 1.5 or 0.6))
		end
		local breathing = boss.stateTime >= FIRE_INHALE and boss.stateTime < FIRE_INHALE + FIRE_TIME
		if breathing and not boss.fireOn then
			boss.fireOn = true
			if boss.fireSound then
				boss.fireSound:Play()
			end
		end
		if breathing and os.clock() >= (boss.fireTick or 0) then
			boss.fireTick = os.clock() + 0.25
			local s = boss.def.scale
			local cfg = Config.BossModels and Config.BossModels.dragao or {}
			local range = (cfg.fireRange or 34) * s
			for _, plr in ipairs(Players:GetPlayers()) do
				local r = characterRoot(plr)
				local hum = r and r.Parent:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 then
					local d = flat(r.Position - boss.pos)
					if d.Magnitude < range and d.Magnitude > 0.1 and d.Unit:Dot(flat(boss.look).Unit) > math.cos(math.rad(24)) then
						hum:TakeDamage(boss.def.damage * 0.12)
					end
				end
			end
		end
		if boss.stateTime >= FIRE_INHALE + FIRE_TIME + 0.4 then
			boss.fireOn = false
			boss.victim = nil
			setState(boss, "chase")
			state = "chase"
		end
	elseif state == "eat" then
		raiseGoal = 1.2
		leanGoal = 0.28
		if updateEat(boss, dt) then
			setState(boss, "stun")
			state = "stun"
		end
	elseif state == "stun" then
		raiseGoal = boss.stateTime < 0.35 and -0.3 or 0.2
		if boss.def.attack == "spider" and boss.stateTime < 0.9 then
			-- a aranha recua de ré depois do ataque
			local back = clampToLane(boss, boss.pos - boss.look * 7 * dt)
			boss.pos = Vector3.new(back.X, groundY(boss, back.X, back.Z), back.Z)
			boss.phase += 7 * dt * 0.42 / boss.def.scale
		end
		if boss.stateTime >= STUN_TIME then
			setState(boss, "chase")
		end
	elseif state == "return" then
		local home = Vector3.new(zone.center.X, boss.pos.Y, zone.center.Z)
		local remaining
		-- volta para casa (pode estar lá perto da praça): mais rápido se estiver longe
		local far = flat(home - boss.pos).Magnitude > 40
		remaining, speedNow = stepToward(boss, home, far and math.max(RETURN_SPEED, chaseSpeed(boss) * 0.7) or RETURN_SPEED, dt)
		if remaining < 1 then
			setState(boss, "idle")
		end
	else -- idle: anda devagar perto do centro
		if boss.patrolWait > 0 then
			boss.patrolWait -= dt
		else
			if not boss.patrolGoal then
				local a = math.random() * math.pi * 2
				local r = math.random() * PATROL_RADIUS
				boss.patrolGoal = clampToZone(zone, zone.center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
			end
			local remaining
			if boss.def.attack == "spider" and boss.patrolStrafe == nil then
				boss.patrolStrafe = math.random() < 0.5
			end
			local toGoal = flat(boss.patrolGoal - boss.pos)
			if boss.def.attack == "spider" and not boss.patrolStrafe and toGoal.Magnitude > 1
				and boss.look:Dot(toGoal.Unit) < 0.97 then
				-- vira no lugar (as patas giram em volta do corpo)
				local look = boss.look
				local target = toGoal.Unit
				local ang = math.atan2(look:Cross(target).Y, look:Dot(target))
				local stepAng = math.clamp(ang, -2.2 * dt, 2.2 * dt)
				boss.look = (CFrame.Angles(0, stepAng, 0) * CFrame.new(look)).Position.Unit
				remaining = toGoal.Magnitude
			else
				remaining, speedNow = stepToward(boss, boss.patrolGoal, PATROL_SPEED, dt, boss.patrolStrafe)
			end
			if remaining < 0.5 then
				boss.patrolStrafe = nil
				boss.patrolGoal = nil
				boss.patrolWait = 2 + math.random() * 3
			end
		end
	end

	local walkGoal = math.clamp(speedNow / 8, 0, 1)
	boss.walk += (walkGoal - boss.walk) * math.clamp(dt * 8, 0, 1)
	local limbRate = (state == "slam" and 30) or (state == "windup" and 14) or 7
	boss.raise += (raiseGoal - boss.raise) * math.clamp(dt * limbRate, 0, 1)
	boss.lean += (leanGoal - boss.lean) * math.clamp(dt * limbRate, 0, 1)
	if state ~= "windup" then
		boss.shake = 0
	end
	if state == "wake" then
		-- tremidinha do rugido
		boss.phase += dt * 20
		boss.walk = 0.15
	end
	if state == "chase" then
		boss.alertLabel.Visible = false
	end
	if boss.clientAnim then
		-- o cliente (BeastClient) anima os ossos a partir disto
		local flyGoal = 0
		if boss.def.style == "dragao" then
			if state == "chase" or state == "fire" or (state == "wake" and boss.stateTime > 0.9)
				or (state == "stun" and boss.stateTime > STUN_TIME * 0.6) then
				flyGoal = 1
			end
		end
		local rate = flyGoal > (boss.fly or 0) and 0.9 or ((state == "windup" or state == "slam") and 3.5 or 1.2)
		boss.fly = (boss.fly or 0) + math.clamp(flyGoal - (boss.fly or 0), -rate * dt, rate * dt)
		local m = boss.model
		m:SetAttribute("Root", CFrame.lookAt(boss.pos, boss.pos + boss.look))
		m:SetAttribute("State", state)
		m:SetAttribute("Walk", math.floor(boss.walk * 100 + 0.5) / 100)
		m:SetAttribute("Fly", math.floor(boss.fly * 100 + 0.5) / 100)
		m:SetAttribute("Fire", boss.fireOn and true or false)
	end
	if boss.def.attack == "spider" then
		-- o cliente (SpiderClient) anima patas, presas e corpo a partir disto
		local m = boss.model
		m:SetAttribute("Root", CFrame.lookAt(boss.pos, boss.pos + boss.look))
		m:SetAttribute("Raise", math.floor(boss.raise * 100 + 0.5) / 100)
		m:SetAttribute("Lean", math.floor(boss.lean * 100 + 0.5) / 100)
		m:SetAttribute("Grab", math.floor((boss.grab or 0) * 100 + 0.5) / 100)
		m:SetAttribute("Chomp", boss.chomp or 0)
		m:SetAttribute("State", state)
	end
	pose(boss, t)
end

----------------------------------------------------------------------
-- API
----------------------------------------------------------------------
-- Chamado pelo FruitService quando alguém pega uma fruta.
function BossService.OnPickup(player, fruit)
	local root = characterRoot(player)
	if not root then
		return
	end
	local chosen
	for _, boss in ipairs(bosses) do
		local zone = zoneOf(boss)
		if zone and insideZone(zone, root.Position, 0) then
			chosen = boss
			break
		end
	end
	if not chosen and fruit then
		local zoneIndex = fruit:GetAttribute("Zone")
		for _, boss in ipairs(bosses) do
			if boss.zoneIndex == zoneIndex and insideZone(zoneOf(boss), root.Position, CHASE_MARGIN) then
				chosen = boss
				break
			end
		end
	end
	if chosen then
		chosen.aggro[player] = true
		player:SetAttribute("ChasedBy", chosen.def.name)
		player:SetAttribute("ChasedThisCarry", true)
	end
end

function BossService.Init(services)
	S = services
	bossesFolder = workspace:FindFirstChild("Bosses") or Instance.new("Folder")
	bossesFolder.Name = "Bosses"
	bossesFolder.Parent = workspace

	-- chão das zonas para os pés do boss acompanharem o terreno
	local map = S.MapRefs and S.MapRefs.Map or workspace:FindFirstChild("Map")
	if map then
		for _, d in ipairs(map:GetDescendants()) do
			if d:IsA("BasePart") and d.Name == "Ground" then
				table.insert(groundParts, d)
			end
		end
	end
	rayParams.FilterDescendantsInstances = groundParts

	for i = 1, #Config.Zones do
		spawnBoss(i)
	end

	Players.PlayerRemoving:Connect(function(player)
		for _, boss in ipairs(bosses) do
			boss.aggro[player] = nil
			if boss.target == player then
				boss.target = nil
			end
		end
	end)

	-- preso na teia: cada aperto do jogador conta para escapar (no máximo ~12 por segundo)
	local lastPress = {}
	Remotes.Boss.OnServerEvent:Connect(function(player, kind)
		if kind ~= "struggle" then
			return
		end
		local now = os.clock()
		if lastPress[player] and now - lastPress[player] < 0.08 then
			return
		end
		lastPress[player] = now
		for _, boss in ipairs(bosses) do
			if boss.state == "webbed" and boss.held and boss.held.player == player then
				boss.struggle = (boss.struggle or 0) + 1
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastPress[player] = nil
	end)

	local t = 0
	RunService.Heartbeat:Connect(function(dt)
		dt = math.min(dt, 0.1)
		t += dt
		for _, boss in ipairs(bosses) do
			local ok, err = pcall(updateBoss, boss, dt, t)
			if not ok then
				warn("[BossService] " .. tostring(err))
			end
		end
	end)
end

return BossService
