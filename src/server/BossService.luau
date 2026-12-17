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
local BOSSES = {
	{
		name = "Golem da Floresta",
		speed = 13,
		damage = 25,
		scale = 0.9,
		nameColor = Color3.fromRGB(170, 230, 110),
		body = Color3.fromRGB(115, 78, 45),
		bodyMat = Enum.Material.Wood,
		limb = Color3.fromRGB(96, 64, 36),
		accent = Color3.fromRGB(80, 170, 60),
		accentMat = Enum.Material.Grass,
		eye = Color3.fromRGB(90, 255, 110),
		style = "golem",
	},
	{
		name = "Yeti Gigante",
		speed = 14.5,
		damage = 30,
		scale = 1,
		nameColor = Color3.fromRGB(170, 225, 255),
		body = Color3.fromRGB(240, 245, 250),
		bodyMat = Enum.Material.Fabric,
		limb = Color3.fromRGB(225, 232, 240),
		accent = Color3.fromRGB(140, 210, 255),
		accentMat = Enum.Material.Ice,
		eye = Color3.fromRGB(60, 220, 255),
		face = Color3.fromRGB(110, 175, 235),
		style = "yeti",
	},
	{
		name = "Demônio de Magma",
		speed = 15.5,
		damage = 40,
		scale = 1.05,
		nameColor = Color3.fromRGB(255, 140, 40),
		body = Color3.fromRGB(45, 35, 35),
		bodyMat = Enum.Material.Basalt,
		limb = Color3.fromRGB(35, 28, 28),
		accent = Color3.fromRGB(255, 110, 10),
		accentMat = Enum.Material.Neon,
		eye = Color3.fromRGB(255, 230, 60),
		light = Color3.fromRGB(255, 120, 30),
		style = "magma",
	},
	{
		name = "Guardião Celestial",
		speed = 16.5,
		damage = 50,
		scale = 1.1,
		nameColor = Color3.fromRGB(220, 130, 255),
		body = Color3.fromRGB(50, 28, 95),
		bodyMat = Enum.Material.SmoothPlastic,
		limb = Color3.fromRGB(40, 22, 80),
		accent = Color3.fromRGB(190, 90, 255),
		accentMat = Enum.Material.Neon,
		accent2 = Color3.fromRGB(80, 240, 255),
		eye = Color3.fromRGB(120, 255, 255),
		light = Color3.fromRGB(190, 90, 255),
		style = "cosmic",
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
local HIP_X, HIP_Y = 1.9, 5
local SHOULDER_X, SHOULDER_Y = 4.6, 10.4

local function buildRig(boss)
	local d = boss.def
	local neon = Enum.Material.Neon
	local style = d.style

	-- pernas (offsets relativos ao quadril)
	for _, g in ipairs({ "legL", "legR" }) do
		addPart(boss, g, Vector3.new(2.6, 5, 2.6), CFrame.new(0, -2.5, 0), d.limb, d.bodyMat)
		addPart(boss, g, Vector3.new(3.1, 1.2, 3.8), CFrame.new(0, -4.4, -0.5), d.limb:Lerp(Color3.new(0, 0, 0), 0.2), d.bodyMat)
	end

	-- tronco e cabeça (relativos à raiz, no chão)
	local torso = addPart(boss, "body", Vector3.new(7, 6, 4.6), CFrame.new(0, 8, 0), d.body, d.bodyMat)
	addPart(boss, "body", Vector3.new(5.6, 1.4, 4), CFrame.new(0, 5.3, 0), d.limb, d.bodyMat) -- cintura
	local head = addPart(boss, "body", Vector3.new(4.6, 4, 4.2), CFrame.new(0, 13, -0.3), d.body, d.bodyMat)
	-- olhos brilhantes e boca
	boss.eyes = {}
	for _, x in ipairs({ -1.05, 1.05 }) do
		table.insert(boss.eyes, addPart(boss, "body", Vector3.new(1, 0.75, 0.3), CFrame.new(x, 13.5, -2.45), d.eye, neon))
		addPart(boss, "body", Vector3.new(1.3, 0.35, 0.35), CFrame.new(x, 14.15, -2.45) * CFrame.Angles(0, 0, x > 0 and 0.25 or -0.25), d.limb:Lerp(Color3.new(0, 0, 0), 0.4), Enum.Material.SmoothPlastic) -- sobrancelha brava
	end
	addPart(boss, "body", Vector3.new(2.6, 0.6, 0.3), CFrame.new(0, 12.1, -2.45), Color3.fromRGB(25, 15, 15), Enum.Material.SmoothPlastic)

	-- braços (relativos ao ombro)
	for _, g in ipairs({ "armL", "armR" }) do
		addPart(boss, g, Vector3.new(2.5, 6, 2.5), CFrame.new(0, -3, 0), d.limb, d.bodyMat)
		addPart(boss, g, Vector3.new(3.2, 2.6, 3.2), CFrame.new(0, -6.9, 0), d.body, d.bodyMat) -- punho
	end

	-- helpers de detalhe (valores sem escala; addPart aplica a escala)
	-- hexágono de 6 barras no plano XY de `cf` (virado para -Z)
	local function hex(g, cf, r, color, thick)
		for i = 0, 5 do
			addPart(boss, g, Vector3.new(r * 1.02, thick or 0.2, 0.14), cf * CFrame.Angles(0, 0, math.rad(i * 60)) * CFrame.new(0, r * 0.866, 0), color, neon)
		end
	end
	-- segmento que sai de `base` com inclinação t (radianos a partir da vertical, + = para +X)
	local function seg(g, base, t, len, w, color, mat, props, z)
		local dir = Vector3.new(math.sin(t), math.cos(t), 0)
		local c = base + dir * (len / 2)
		addPart(boss, g, Vector3.new(w, len, w), CFrame.new(c.X, c.Y, z or base.Z) * CFrame.Angles(0, 0, -t), color, mat, props)
		return base + dir * len
	end
	local function glow(color, range, brightness)
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = range
		light.Brightness = brightness
		light.Parent = torso
	end

	if style == "golem" then
		local leaf = d.accent
		local leafDark = d.accent:Lerp(Color3.new(0, 0, 0), 0.25)
		local leafLight = d.accent:Lerp(Color3.new(1, 1, 0.4), 0.2)
		local bark = d.limb:Lerp(Color3.new(0, 0, 0), 0.25)
		-- copa de musgo/folhas na cabeça
		addPart(boss, "body", Vector3.new(5.4, 1.3, 4.8), CFrame.new(0, 15.4, -0.1), leaf, d.accentMat)
		addPart(boss, "body", Vector3.new(2.6, 1.3, 2.4), CFrame.new(-1.3, 16.4, 0.3), leafLight, d.accentMat)
		addPart(boss, "body", Vector3.new(2.2, 1.1, 2.2), CFrame.new(1.4, 16.2, -0.4), leafDark, d.accentMat)
		addPart(boss, "body", Vector3.new(4.8, 0.9, 0.5), CFrame.new(0, 15.1, -2.5), leafDark, d.accentMat) -- franja
		-- chifres de madeira curvos
		for _, x in ipairs({ -1, 1 }) do
			local p = seg("body", Vector3.new(x * 1.9, 15.4, -0.3), x * 0.55, 1.8, 0.9, d.limb, Enum.Material.Wood)
			p = seg("body", p, x * 0.2, 1.5, 0.7, d.limb, Enum.Material.Wood)
			seg("body", p, -x * 0.2, 1, 0.5, bark, Enum.Material.Wood)
		end
		-- placas de casca no peito e runa neon hexagonal
		addPart(boss, "body", Vector3.new(6, 4.6, 0.3), CFrame.new(0, 8.4, -2.35), d.body:Lerp(Color3.new(1, 1, 1), 0.06), Enum.Material.Wood)
		hex("body", CFrame.new(0, 8.6, -2.55), 1.25, d.eye, 0.22)
		addPart(boss, "body", Vector3.new(0.7, 0.7, 0.14), CFrame.new(0, 8.6, -2.55) * CFrame.Angles(0, 0, math.rad(45)), d.eye, neon)
		addPart(boss, "body", Vector3.new(0.18, 1.6, 0.14), CFrame.new(-2.3, 8.2, -2.55) * CFrame.Angles(0, 0, 0.4), d.eye, neon)
		addPart(boss, "body", Vector3.new(0.18, 1.6, 0.14), CFrame.new(2.3, 8.2, -2.55) * CFrame.Angles(0, 0, -0.4), d.eye, neon)
		-- cipós pendurados no tronco
		addPart(boss, "body", Vector3.new(0.35, 6.4, 0.35), CFrame.new(-1.5, 8.2, -2.6) * CFrame.Angles(0, 0, 0.55), leafDark, d.accentMat)
		addPart(boss, "body", Vector3.new(0.35, 5, 0.35), CFrame.new(2.4, 7.8, -2.6) * CFrame.Angles(0, 0, -0.25), leafDark, d.accentMat)
		addPart(boss, "body", Vector3.new(0.8, 0.6, 0.6), CFrame.new(-0.4, 6.4, -2.7), leafLight, d.accentMat)
		addPart(boss, "body", Vector3.new(7.4, 1, 5), CFrame.new(0, 5.4, 0), leaf, d.accentMat) -- cinto de musgo
		-- costas cobertas de musgo
		addPart(boss, "body", Vector3.new(6, 3.4, 0.5), CFrame.new(0, 9.4, 2.4), leaf, d.accentMat)
		for _, g in ipairs({ "armL", "armR" }) do
			-- ombreira de folhas
			addPart(boss, g, Vector3.new(3.8, 1.7, 3.8), CFrame.new(0, 0.5, 0), leaf, d.accentMat)
			addPart(boss, g, Vector3.new(2, 1.2, 2), CFrame.new(0.4, 1.6, 0.2), leafLight, d.accentMat)
			-- cipó no braço e punho grande com runa
			addPart(boss, g, Vector3.new(2.7, 0.4, 2.7), CFrame.new(0, -2.4, 0) * CFrame.Angles(0, 0, 0.25), leafDark, d.accentMat)
			addPart(boss, g, Vector3.new(3.8, 3, 3.8), CFrame.new(0, -7, 0), d.body, d.bodyMat)
			hex(g, CFrame.new(0, -7, -1.98), 0.75, d.eye, 0.16)
			addPart(boss, g, Vector3.new(0.6, 1.6, 0.6), CFrame.new(1.1, -8.9, -1.1), bark, Enum.Material.Wood) -- dedos de galho
			addPart(boss, g, Vector3.new(0.6, 1.6, 0.6), CFrame.new(-1.1, -8.9, -1.1), bark, Enum.Material.Wood)
			addPart(boss, g, Vector3.new(0.6, 1.4, 0.6), CFrame.new(0, -8.8, -1.4), bark, Enum.Material.Wood)
		end
		for _, g in ipairs({ "legL", "legR" }) do
			addPart(boss, g, Vector3.new(2.9, 1, 2.9), CFrame.new(0, -0.6, 0), leaf, d.accentMat)
			addPart(boss, g, Vector3.new(0.2, 1.4, 0.14), CFrame.new(0, -2.6, -1.38), d.eye, neon)
			addPart(boss, g, Vector3.new(0.6, 0.6, 1.2), CFrame.new(0.9, -4.6, -2.6), bark, Enum.Material.Wood) -- raízes
			addPart(boss, g, Vector3.new(0.6, 0.6, 1.2), CFrame.new(-0.9, -4.6, -2.6), bark, Enum.Material.Wood)
		end
		glow(d.eye, 14, 1.2)
	elseif style == "yeti" then
		local ice = d.accent
		local iceDeep = Color3.fromRGB(70, 150, 235)
		local crystal = { Transparency = 0.15, Reflectance = 0.1 }
		-- rosto de gelo azul, boca aberta com presas
		addPart(boss, "body", Vector3.new(3.8, 3, 0.2), CFrame.new(0, 12.9, -2.35), d.face, Enum.Material.Ice)
		addPart(boss, "body", Vector3.new(2.4, 1.2, 0.2), CFrame.new(0, 11.75, -2.5), Color3.fromRGB(25, 30, 60), Enum.Material.SmoothPlastic)
		for _, x in ipairs({ -0.75, 0.75 }) do
			addPart(boss, "body", Vector3.new(0.45, 0.75, 0.25), CFrame.new(x, 12.05, -2.6), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
			addPart(boss, "body", Vector3.new(0.35, 0.5, 0.25), CFrame.new(x * 0.6, 11.35, -2.6), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
		end
		-- franja de pelo em volta do rosto
		addPart(boss, "body", Vector3.new(5.2, 1.1, 4.6), CFrame.new(0, 14.9, -0.2), d.body, d.bodyMat)
		for _, x in ipairs({ -1, 1 }) do
			addPart(boss, "body", Vector3.new(0.8, 3.6, 4.2), CFrame.new(x * 2.45, 12.8, -0.2), d.body, d.bodyMat)
		end
		-- cristais de gelo na cabeça
		seg("body", Vector3.new(0, 15.3, -0.4), 0, 2.8, 1, ice, Enum.Material.Glass, crystal)
		for _, x in ipairs({ -1, 1 }) do
			seg("body", Vector3.new(x * 1.2, 15.3, -0.2), x * 0.45, 2.2, 0.85, ice, Enum.Material.Glass, crystal)
			seg("body", Vector3.new(x * 2.2, 15, 0.3), x * 0.9, 1.6, 0.7, iceDeep, Enum.Material.Glass, crystal)
		end
		-- pelo dos ombros e peito peludo
		addPart(boss, "body", Vector3.new(8, 2.4, 5.4), CFrame.new(0, 10.4, 0), d.body, d.bodyMat)
		addPart(boss, "body", Vector3.new(4.6, 3.8, 0.4), CFrame.new(0, 7.8, -2.45), d.limb, d.bodyMat)
		addPart(boss, "body", Vector3.new(7.4, 1.2, 5), CFrame.new(0, 5.4, 0), d.body, d.bodyMat)
		-- espinhos de cristal nas costas (2 fileiras)
		for i, y in ipairs({ 11.2, 9.4, 7.6 }) do
			local h = 3.2 - i * 0.5
			for _, x in ipairs({ -1.3, 1.3 }) do
				addPart(boss, "body", Vector3.new(1.1, h, 1.1), CFrame.new(x, y, 2.7) * CFrame.Angles(-0.7, 0, x > 0 and -0.3 or 0.3), i == 2 and iceDeep or ice, Enum.Material.Glass, crystal)
			end
		end
		for _, g in ipairs({ "armL", "armR" }) do
			addPart(boss, g, Vector3.new(3.2, 2.4, 3.2), CFrame.new(0, -0.3, 0), d.body, d.bodyMat) -- ombro peludo
			-- antebraço e punho enormes de gelo
			addPart(boss, g, Vector3.new(3.1, 3, 3.1), CFrame.new(0, -4.6, 0), ice, Enum.Material.Ice)
			addPart(boss, g, Vector3.new(4.4, 3.6, 4.4), CFrame.new(0, -7.4, 0), iceDeep, Enum.Material.Ice)
			for _, x in ipairs({ -1.2, 0, 1.2 }) do
				addPart(boss, g, Vector3.new(0.7, 1.4, 0.7), CFrame.new(x, -7, -2.3) * CFrame.Angles(-1.2, 0, 0), ice, Enum.Material.Glass, crystal)
			end
			seg(g, Vector3.new(0, -5.2, 1.4), 0, 1.6, 0.7, ice, Enum.Material.Glass, crystal, 1.9)
		end
		for _, g in ipairs({ "legL", "legR" }) do
			addPart(boss, g, Vector3.new(3.2, 2, 3.2), CFrame.new(0, -1.2, 0), d.body, d.bodyMat)
			addPart(boss, g, Vector3.new(3.5, 1.4, 4.2), CFrame.new(0, -4.3, -0.6), iceDeep, Enum.Material.Ice)
			for _, x in ipairs({ -1, 0, 1 }) do
				addPart(boss, g, Vector3.new(0.6, 1.2, 0.6), CFrame.new(x, -4.2, -2.6) * CFrame.Angles(-1.3, 0, 0), ice, Enum.Material.Glass, crystal)
			end
		end
		glow(d.eye, 14, 1.4)
	elseif style == "magma" then
		local lava = d.accent
		local hot = Color3.fromRGB(255, 190, 60)
		local rock = d.body:Lerp(Color3.new(0, 0, 0), 0.25)
		-- placas hexagonais com rachaduras de lava no peito
		for _, h in ipairs({ { -2.2, 6.6 }, { -2.2, 9.6 }, { 0, 8.1 }, { 0, 5.4 }, { 0, 10.6 }, { 2.2, 6.6 }, { 2.2, 9.6 } }) do
			hex("body", CFrame.new(h[1], h[2], -2.4), 1.25, lava, 0.24)
		end
		hex("body", CFrame.new(0, 8.4, 2.4), 1.4, lava, 0.24)
		-- chifres curvos laranjas, grossos na base
		for _, x in ipairs({ -1, 1 }) do
			local p = seg("body", Vector3.new(x * 2.1, 14.4, -0.3), x * 1.25, 1.8, 1.2, rock, Enum.Material.Basalt)
			p = seg("body", p, x * 0.75, 1.8, 1, Color3.fromRGB(230, 110, 30), Enum.Material.SmoothPlastic)
			p = seg("body", p, x * 0.15, 1.6, 0.8, lava, neon)
			seg("body", p, -x * 0.45, 1.1, 0.55, hot, neon)
		end
		addPart(boss, "body", Vector3.new(2.8, 0.45, 0.2), CFrame.new(0, 12, -2.45), lava, neon) -- boca de lava
		addPart(boss, "body", Vector3.new(0.35, 1.2, 0.15), CFrame.new(1.6, 14, -2.45) * CFrame.Angles(0, 0, 0.5), lava, neon) -- racha na testa
		-- cinto com joia brilhante
		addPart(boss, "body", Vector3.new(7.4, 1.3, 5), CFrame.new(0, 5.4, 0), Color3.fromRGB(30, 22, 20), Enum.Material.Slate)
		addPart(boss, "body", Vector3.new(1.9, 1.9, 0.3), CFrame.new(0, 5.4, -2.6) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(150, 90, 40), Enum.Material.Metal)
		addPart(boss, "body", Vector3.new(1.2, 1.2, 0.3), CFrame.new(0, 5.4, -2.75) * CFrame.Angles(0, 0, math.rad(45)), hot, neon)
		for _, g in ipairs({ "armL", "armR" }) do
			-- ombreira de rocha com espinhos
			addPart(boss, g, Vector3.new(3.8, 2, 3.8), CFrame.new(0, 0.3, 0), rock, Enum.Material.Basalt)
			seg(g, Vector3.new(0, 1.2, 0), 0, 1.4, 0.8, lava, neon)
			addPart(boss, g, Vector3.new(0.3, 3.4, 0.2), CFrame.new(0, -3, -1.32), lava, neon)
			-- punho de rocha gigante com rachas
			addPart(boss, g, Vector3.new(4.4, 3.6, 4.4), CFrame.new(0, -7.3, 0), rock, Enum.Material.Basalt)
			hex(g, CFrame.new(0, -7.3, -2.25), 0.95, lava, 0.2)
			addPart(boss, g, Vector3.new(4.5, 0.3, 4.5), CFrame.new(0, -5.9, 0), lava, neon)
		end
		for _, g in ipairs({ "legL", "legR" }) do
			hex(g, CFrame.new(0, -2.4, -1.35), 0.85, lava, 0.18)
			addPart(boss, g, Vector3.new(3.4, 1.4, 4.2), CFrame.new(0, -4.4, -0.6), rock, Enum.Material.Basalt)
			addPart(boss, g, Vector3.new(3.5, 0.25, 4.3), CFrame.new(0, -3.9, -0.6), lava, neon)
		end
		glow(d.light, 18, 2)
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
		local plate = d.body:Lerp(Color3.new(0, 0, 0), 0.3)
		local shard = { Transparency = 0.2, Reflectance = 0.15 }
		-- armadura: peitoral com linhas neon
		addPart(boss, "body", Vector3.new(6.4, 4.8, 0.3), CFrame.new(0, 8.6, -2.35), plate, Enum.Material.Metal)
		addPart(boss, "body", Vector3.new(0.22, 4.4, 0.15), CFrame.new(-2.6, 8.4, -2.55) * CFrame.Angles(0, 0, -0.25), line, neon)
		addPart(boss, "body", Vector3.new(0.22, 4.4, 0.15), CFrame.new(2.6, 8.4, -2.55) * CFrame.Angles(0, 0, 0.25), line, neon)
		addPart(boss, "body", Vector3.new(5.6, 0.22, 0.15), CFrame.new(0, 10.8, -2.55), cyan, neon)
		-- estrela amarela no peito (5 pontas)
		for i = 0, 4 do
			addPart(boss, "body", Vector3.new(0.75, 1.5, 0.15), CFrame.new(0, 8.4, -2.62) * CFrame.Angles(0, 0, math.rad(i * 72)) * CFrame.new(0, 0.7, 0), starY, neon)
		end
		addPart(boss, "body", Vector3.new(1, 1, 0.15), CFrame.new(0, 8.4, -2.64), starY, neon)
		-- elmo com viseira, chifre e auréola dourada
		addPart(boss, "body", Vector3.new(4.9, 1.2, 4.5), CFrame.new(0, 14.8, -0.3), plate, Enum.Material.Metal)
		addPart(boss, "body", Vector3.new(4.7, 0.2, 0.15), CFrame.new(0, 14.3, -2.5), cyan, neon)
		local p = seg("body", Vector3.new(0, 15.2, -2), 0, 1.6, 0.8, plate, Enum.Material.Metal, nil, -2.2)
		seg("body", p, 0, 1.2, 0.5, line, neon, nil, -2.2)
		for i = 0, 13 do
			local a = i / 14 * math.pi * 2
			addPart(boss, "body", Vector3.new(0.95, 0.3, 0.3), CFrame.new(math.cos(a) * 3.1, 17.6 + math.sin(a) * 3.1, 2.4) * CFrame.Angles(0, 0, a + math.pi / 2), gold, neon)
		end
		-- anel de energia dourado em volta do corpo
		for i = 0, 15 do
			local a = i / 16 * math.pi * 2
			addPart(boss, "body", Vector3.new(1.5, 0.22, 0.22), CFrame.new(math.cos(a) * 6.4, 7, math.sin(a) * 6.4) * CFrame.Angles(0, -a + math.pi / 2, 0), gold, neon)
		end
		-- asas cristalinas (rosa / azul / ciano)
		local wingColors = { Color3.fromRGB(255, 120, 220), Color3.fromRGB(120, 150, 255), cyan, Color3.fromRGB(200, 120, 255), Color3.fromRGB(255, 160, 230) }
		for _, x in ipairs({ -1, 1 }) do
			for i = 1, 5 do
				local t = x * (0.25 + (i - 1) * 0.33)
				local len = 7.2 - i * 0.8
				seg("body", Vector3.new(x * 2.2, 10.6, 2.8), t, len, 0.9, wingColors[i], Enum.Material.Glass, shard, 2.8 + i * 0.15)
			end
		end
		for _, g in ipairs({ "armL", "armR" }) do
			addPart(boss, g, Vector3.new(3.6, 1.8, 3.6), CFrame.new(0, 0.3, 0), plate, Enum.Material.Metal)
			addPart(boss, g, Vector3.new(3.7, 0.25, 3.7), CFrame.new(0, -0.5, 0), cyan, neon)
			addPart(boss, g, Vector3.new(2.8, 0.35, 2.8), CFrame.new(0, -4, 0), line, neon)
			addPart(boss, g, Vector3.new(3.6, 3, 3.6), CFrame.new(0, -7, 0), plate, Enum.Material.Metal)
			addPart(boss, g, Vector3.new(0.25, 2.4, 0.15), CFrame.new(0, -7, -1.85), cyan, neon)
		end
		for _, g in ipairs({ "legL", "legR" }) do
			addPart(boss, g, Vector3.new(2.8, 0.35, 2.8), CFrame.new(0, -2.6, 0), cyan, neon)
			addPart(boss, g, Vector3.new(2.9, 1.6, 2.9), CFrame.new(0, -1.2, 0), plate, Enum.Material.Metal)
		end
		glow(d.light, 20, 2)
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
	model.PrimaryPart = torso
	buildGui(boss, head)
	boss.roar = makeSound(torso, "rbxasset://sounds/uuhhh.mp3", 2, 0.45)
	boss.stompSound = makeSound(torso, "rbxasset://sounds/swordlunge.wav", 1.5, 0.6)
	boss.growl = makeSound(torso, "rbxasset://sounds/uuhhh.mp3", 2.2, 0.28)
	boss.whoosh = makeSound(torso, "rbxasset://sounds/swordslash.wav", 1.6, 0.55)
	boss.thud = makeSound(torso, "rbxasset://sounds/action_jump_land.mp3", 3, 0.45)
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
	local pivots = {
		body = body,
		legL = root * CFrame.new(-HIP_X * s, HIP_Y * s, 0) * CFrame.Angles(swing, 0, 0),
		legR = root * CFrame.new(HIP_X * s, HIP_Y * s, 0) * CFrame.Angles(-swing, 0, 0),
		armL = body * CFrame.new(-SHOULDER_X * s, SHOULDER_Y * s, 0) * CFrame.Angles(-swing * 0.9 + raise, 0, -0.12),
		armR = body * CFrame.new(SHOULDER_X * s, SHOULDER_Y * s, 0) * CFrame.Angles(swing * 0.9 + raise, 0, 0.12),
	}
	local cframes = boss.cframes
	for i, offset in ipairs(boss.offsets) do
		cframes[i] = pivots[boss.groups[i]] * offset
	end
	workspace:BulkMoveTo(boss.parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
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
end

local function setState(boss, state)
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

local function hitPlayer(boss, player)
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
	humanoid:TakeDamage(boss.def.damage)

	if humanoid.Health <= 0 then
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
local function stepToward(boss, goal, speed, dt)
	local zone = zoneOf(boss)
	local delta = flat(goal - boss.pos)
	local dist = delta.Magnitude
	if dist > 0.05 then
		local dir = delta.Unit
		local step = math.min(dist, speed * dt)
		local nextPos = (boss.state == "idle") and clampToZone(zone, boss.pos + dir * step) or clampToLane(boss, boss.pos + dir * step)
		local moved = flat(nextPos - boss.pos).Magnitude
		boss.pos = Vector3.new(nextPos.X, groundY(boss, nextPos.X, nextPos.Z), nextPos.Z)
		turnTo(boss, dir, dt)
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
			if reach <= (HIT_RANGE + ATTACK_TRIGGER) * boss.def.scale then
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
			stompEffect(boss, Vector3.new(impact.X, boss.pos.Y, impact.Z))
			local victim = boss.victim
			boss.victim = nil
			local root = victim and boss.aggro[victim] and characterRoot(victim)
			local hit = root and (flat(root.Position) - flat(boss.pos)).Magnitude <= HIT_RANGE * boss.def.scale + SLAM_REACH
			if hit then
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
			state = "stun"
		end
	elseif state == "stun" then
		raiseGoal = boss.stateTime < 0.35 and -0.3 or 0.2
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
			remaining, speedNow = stepToward(boss, boss.patrolGoal, PATROL_SPEED, dt)
			if remaining < 0.5 then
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
