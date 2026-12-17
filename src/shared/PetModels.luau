--!nocheck
-- Constrói os pets em blocos (estilo voxel "fofo") a partir da definição em Config.Pets.
-- Todos os modelos olham para -Z (LookVector) e o PrimaryPart é "Root" (no centro do corpo).
-- Silhuetas arredondadas com blocos em camadas, olhos grandes com brilho, bochechas,
-- patinhas e detalhes por formato. Máx. ~40 peças por pet.
local PetModels = {}

local BLACK = Color3.fromRGB(25, 22, 30)
local WHITE = Color3.fromRGB(255, 255, 255)
local BLUSH = Color3.fromRGB(255, 120, 150)

local RARITY_SPARKLE = {
	["Épico"] = Color3.fromRGB(200, 120, 255),
	["Lendário"] = Color3.fromRGB(255, 215, 80),
	["Mítico"] = Color3.fromRGB(255, 90, 220),
}

local function part(model, name, size, cf, color, material, class)
	local p = Instance.new(class or "Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- bloco "arredondado": um núcleo + duas lâminas cruzadas que chanfram as quinas (3 peças)
local function rounded(model, name, size, cf, color, material, r)
	r = r or 0.16
	local core = part(model, name, Vector3.new(size.X * (1 - r), size.Y, size.Z * (1 - r)), cf, color, material)
	part(model, name .. "X", Vector3.new(size.X, size.Y * (1 - r * 1.5), size.Z * (1 - r)), cf, color, material)
	part(model, name .. "Z", Vector3.new(size.X * (1 - r), size.Y * (1 - r * 1.5), size.Z), cf, color, material)
	return core
end

-- olhos grandes com dois brilhos + bochechas (8 peças)
-- faceCF: centro da face; faceZ: distância do centro até a frente (positivo)
local function face(model, faceCF, faceZ, spacing, height, s, eyeScale, blush)
	eyeScale = (eyeScale or 1) * s
	local z = -faceZ - 0.03 * s
	local es = Vector3.new(0.36, 0.5, 0.08) * eyeScale
	for _, side in ipairs({ -1, 1 }) do
		local ecf = faceCF * CFrame.new(side * spacing, height, z)
		part(model, "Eye", es, ecf, BLACK)
		part(model, "Shine", Vector3.new(0.15, 0.17, 0.04) * eyeScale, ecf * CFrame.new(0.07 * eyeScale, 0.11 * eyeScale, -0.04 * s), WHITE, Enum.Material.Neon)
		part(model, "Shine2", Vector3.new(0.07, 0.07, 0.04) * eyeScale, ecf * CFrame.new(-0.08 * eyeScale, -0.12 * eyeScale, -0.04 * s), WHITE, Enum.Material.Neon)
		if blush ~= false then
			part(model, "Blush", Vector3.new(0.3, 0.14, 0.05) * s, faceCF * CFrame.new(side * (spacing + 0.2 * s), height - 0.36 * eyeScale, z + 0.01 * s), BLUSH)
		end
	end
end

local function applyRarity(def, root, color)
	local glowColor = def.accent or color
	if def.glow then
		local light = Instance.new("PointLight")
		light.Color = glowColor
		light.Range = 10
		light.Brightness = 1.5
		light.Shadows = false
		light.Parent = root
	end
	local sparkleColor = RARITY_SPARKLE[def.rarity]
	if def.glow or sparkleColor then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Name = "Sparkle"
		sparkle.Color = ColorSequence.new(sparkleColor or glowColor, def.glow and glowColor or WHITE)
		sparkle.LightEmission = 1
		sparkle.LightInfluence = 0
		sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.3, 0.32), NumberSequenceKeypoint.new(1, 0) })
		sparkle.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.5) })
		sparkle.Lifetime = NumberRange.new(0.6, 1.2)
		sparkle.Rate = def.glow and 6 or 3
		sparkle.Speed = NumberRange.new(0.8, 2)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Rotation = NumberRange.new(0, 360)
		sparkle.Parent = root
	end
end

----------------------------------------------------------------------
-- Formatos
----------------------------------------------------------------------
local function buildBird(model, def, s, color, accent, glowMat)
	local B = 1.8 * s
	local root = rounded(model, "Root", Vector3.new(B, B, B), CFrame.new(), color, nil, 0.22)
	-- barriga clara
	part(model, "Belly", Vector3.new(1.1, 0.75, 0.1) * s, CFrame.new(0, -0.2 * s, -B / 2 - 0.02 * s), color:Lerp(WHITE, 0.5))
	face(model, CFrame.new(0, 0.1 * s, 0), B / 2, 0.42 * s, 0.12 * s, s, 1)
	-- bico em duas partes
	part(model, "Beak", Vector3.new(0.46, 0.2, 0.38) * s, CFrame.new(0, -0.08 * s, -B / 2 - 0.2 * s), accent, glowMat)
	part(model, "BeakLow", Vector3.new(0.34, 0.14, 0.26) * s, CFrame.new(0, -0.24 * s, -B / 2 - 0.13 * s), accent:Lerp(BLACK, 0.15))
	-- asas (pena principal + ponta)
	local wingColor = color:Lerp(accent, 0.3)
	for _, side in ipairs({ -1, 1 }) do
		local wcf = CFrame.new(side * (B / 2 + 0.1 * s), -0.05 * s, 0.1 * s) * CFrame.Angles(0, 0, math.rad(side * -12))
		part(model, "Wing", Vector3.new(0.24, 0.95, 1.1) * s, wcf, wingColor, glowMat)
		part(model, "WingTip", Vector3.new(0.2, 0.5, 0.55) * s, wcf * CFrame.new(side * 0.05 * s, -0.45 * s, 0.35 * s), wingColor:Lerp(accent, 0.4), glowMat)
	end
	-- pés com dedinhos
	for _, side in ipairs({ -1, 1 }) do
		part(model, "Foot", Vector3.new(0.38, 0.2, 0.42) * s, CFrame.new(side * 0.42 * s, -B / 2 - 0.1 * s, -0.2 * s), accent)
		part(model, "Toe", Vector3.new(0.16, 0.12, 0.2) * s, CFrame.new(side * 0.42 * s, -B / 2 - 0.14 * s, -0.5 * s), accent)
	end
	-- topete e cauda
	part(model, "Tuft", Vector3.new(0.22, 0.45, 0.22) * s, CFrame.new(0, B / 2 + 0.18 * s, -0.1 * s) * CFrame.Angles(math.rad(-15), 0, 0), accent, glowMat)
	part(model, "Tuft2", Vector3.new(0.18, 0.32, 0.18) * s, CFrame.new(0.14 * s, B / 2 + 0.12 * s, 0.12 * s) * CFrame.Angles(math.rad(10), 0, math.rad(-25)), accent, glowMat)
	part(model, "Tail", Vector3.new(0.7, 0.2, 0.5) * s, CFrame.new(0, -0.1 * s, B / 2 + 0.2 * s) * CFrame.Angles(math.rad(25), 0, 0), wingColor, glowMat)
	return root
end

local function buildQuad(model, def, s, color, accent, glowMat, isDragon)
	local bodySize = Vector3.new(1.6, 1.3, 2.1) * s
	local root = rounded(model, "Root", bodySize, CFrame.new(0, 0.05 * s, 0), color, nil, 0.18)
	-- pernas + patinhas
	local legColor = color:Lerp(BLACK, 0.12)
	local pawColor = isDragon and accent or color:Lerp(WHITE, 0.35)
	local lx, lz = bodySize.X / 2 - 0.33 * s, bodySize.Z / 2 - 0.42 * s
	for _, ox in ipairs({ -lx, lx }) do
		for _, oz in ipairs({ -lz, lz }) do
			part(model, "Leg", Vector3.new(0.44, 0.5, 0.44) * s, CFrame.new(ox, -0.85 * s, oz), legColor)
			part(model, "Paw", Vector3.new(0.5, 0.2, 0.56) * s, CFrame.new(ox, -1.2 * s, oz - 0.04 * s), pawColor)
		end
	end
	-- cabeça
	local headSize = Vector3.new(1.45, 1.3, 1.25) * s
	local headCF = CFrame.new(0, 0.8 * s, -bodySize.Z / 2 - 0.3 * s)
	rounded(model, "Head", headSize, headCF, color, nil, 0.2)
	face(model, headCF, headSize.Z / 2, 0.33 * s, 0.14 * s, s, 0.95)
	-- focinho + nariz
	local snoutColor = isDragon and color:Lerp(accent, 0.35) or color:Lerp(WHITE, 0.4)
	part(model, "Snout", Vector3.new(0.7, 0.42, 0.3) * s, headCF * CFrame.new(0, -0.3 * s, -headSize.Z / 2 - 0.1 * s), snoutColor)
	part(model, "Nose", Vector3.new(0.26, 0.16, 0.08) * s, headCF * CFrame.new(0, -0.18 * s, -headSize.Z / 2 - 0.27 * s), isDragon and accent:Lerp(BLACK, 0.4) or BLACK)

	-- orelhas
	if def.ears == "long" then
		for _, side in ipairs({ -1, 1 }) do
			local ecf = headCF * CFrame.new(side * 0.33 * s, 1.15 * s, 0.1 * s) * CFrame.Angles(math.rad(-8), 0, math.rad(side * -8))
			part(model, "Ear", Vector3.new(0.32, 1.15, 0.24) * s, ecf, color)
			part(model, "EarIn", Vector3.new(0.17, 0.85, 0.05) * s, ecf * CFrame.new(0, -0.02 * s, -0.12 * s), accent)
		end
	elseif not isDragon then
		for _, side in ipairs({ -1, 1 }) do
			local ecf = headCF * CFrame.new(side * 0.45 * s, 0.78 * s, 0.12 * s) * CFrame.Angles(0, 0, math.rad(side * -10))
			part(model, "Ear", Vector3.new(0.42, 0.36, 0.24) * s, ecf, color:Lerp(accent, 0.25))
			part(model, "EarTip", Vector3.new(0.24, 0.24, 0.2) * s, ecf * CFrame.new(side * 0.03 * s, 0.26 * s, 0), color:Lerp(accent, 0.25))
		end
	end

	-- chifres / galhada / chifre de unicórnio
	if isDragon then
		for _, side in ipairs({ -1, 1 }) do
			part(model, "Horn", Vector3.new(0.22, 0.75, 0.22) * s, headCF * CFrame.new(side * 0.42 * s, 0.85 * s, 0.3 * s) * CFrame.Angles(math.rad(-30), 0, math.rad(side * -15)), accent, glowMat)
		end
	elseif def.horns then
		for _, side in ipairs({ -1, 1 }) do
			local acf = headCF * CFrame.new(side * 0.38 * s, 1.05 * s, 0.2 * s) * CFrame.Angles(0, 0, math.rad(side * -20))
			part(model, "Antler", Vector3.new(0.18, 0.9, 0.18) * s, acf, accent, glowMat)
			part(model, "AntlerBranch", Vector3.new(0.5, 0.16, 0.16) * s, acf * CFrame.new(side * 0.2 * s, 0.15 * s, 0) * CFrame.Angles(0, 0, math.rad(side * 30)), accent, glowMat)
		end
	end
	if def.horn then
		local hcf = headCF * CFrame.new(0, 0.85 * s, -0.25 * s) * CFrame.Angles(math.rad(-25), 0, 0)
		part(model, "Horn", Vector3.new(0.26, 0.5, 0.26) * s, hcf, accent, Enum.Material.Neon)
		part(model, "HornTip", Vector3.new(0.14, 0.45, 0.14) * s, hcf * CFrame.new(0, 0.45 * s, 0), WHITE, Enum.Material.Neon)
		-- crina
		part(model, "Mane", Vector3.new(0.3, 0.5, 1.0) * s, headCF * CFrame.new(0, 0.55 * s, 0.55 * s), accent, glowMat)
		part(model, "Mane2", Vector3.new(0.3, 0.4, 0.9) * s, CFrame.new(0, bodySize.Y / 2 + 0.1 * s, -0.5 * s), accent, glowMat)
	end

	-- cauda
	if isDragon then
		local t1 = CFrame.new(0, 0.05 * s, bodySize.Z / 2 + 0.45 * s) * CFrame.Angles(math.rad(12), 0, 0)
		part(model, "Tail", Vector3.new(0.5, 0.45, 1.0) * s, t1, color)
		local t2 = t1 * CFrame.new(0, -0.05 * s, 0.85 * s) * CFrame.Angles(math.rad(-20), 0, 0)
		part(model, "Tail2", Vector3.new(0.32, 0.3, 0.9) * s, t2, color)
		part(model, "TailTip", Vector3.new(0.6, 0.18, 0.45) * s, t2 * CFrame.new(0, 0, 0.55 * s) * CFrame.Angles(0, math.rad(45), 0), accent, glowMat)
		-- espinhos nas costas
		for i = -1, 1 do
			part(model, "Spike", Vector3.new(0.18, 0.32, 0.3) * s, CFrame.new(0, bodySize.Y / 2 + 0.15 * s, i * 0.55 * s) * CFrame.Angles(math.rad(35), 0, 0), accent, glowMat)
		end
		-- asas de membrana
		for _, side in ipairs({ -1, 1 }) do
			local wcf = CFrame.new(side * (bodySize.X / 2 + 0.75 * s), 0.6 * s, 0.1 * s) * CFrame.Angles(0, math.rad(side * -10), math.rad(side * 28))
			part(model, "Wing", Vector3.new(1.5, 0.12, 1.15) * s, wcf, accent:Lerp(color, 0.25), glowMat)
			part(model, "WingTip", Vector3.new(0.9, 0.1, 0.7) * s, wcf * CFrame.new(side * 1.0 * s, 0, 0.15 * s) * CFrame.Angles(0, 0, math.rad(side * 20)), accent, glowMat)
		end
		part(model, "Belly", Vector3.new(1.0, 0.1, 1.6) * s, CFrame.new(0, 0.05 * s - bodySize.Y / 2 - 0.02 * s, 0), accent:Lerp(color, 0.35))
	else
		local tcf = CFrame.new(0, 0.35 * s, bodySize.Z / 2 + 0.25 * s) * CFrame.Angles(math.rad(-40), 0, 0)
		part(model, "Tail", Vector3.new(0.38, 0.38, 0.6) * s, tcf, color)
		part(model, "TailTip", Vector3.new(0.44, 0.44, 0.4) * s, tcf * CFrame.new(0, 0, 0.45 * s), def.ears == "long" and color or accent)
	end
	return root
end

local function buildStar(model, def, s, color, accent, glowMat)
	local bodySize = Vector3.new(1.6, 1.6, 0.8) * s
	local root = part(model, "Root", bodySize, CFrame.new(), color, glowMat)
	part(model, "Diamond", Vector3.new(1.6, 1.6, 0.7) * s, CFrame.Angles(0, 0, math.rad(45)), color, glowMat)
	part(model, "Puff", Vector3.new(1.3, 1.3, 1.0) * s, CFrame.new(), color:Lerp(WHITE, 0.1), glowMat)
	for i = 0, 4 do
		local a = math.rad(i * 72)
		local pcf = CFrame.Angles(0, 0, a) * CFrame.new(0, 1.15 * s, 0)
		part(model, "Point", Vector3.new(0.62, 0.8, 0.62) * s, pcf, color:Lerp(WHITE, 0.15), glowMat)
		part(model, "PointTip", Vector3.new(0.34, 0.45, 0.4) * s, pcf * CFrame.new(0, 0.55 * s, 0), accent:Lerp(color, 0.3), glowMat)
	end
	face(model, CFrame.new(0, -0.05 * s, 0), 0.5 * s, 0.32 * s, 0.1 * s, s, 0.9)
	part(model, "Mouth", Vector3.new(0.3, 0.1, 0.05) * s, CFrame.new(0, -0.38 * s, -0.55 * s), BLACK)
	return root
end

local function buildBlob(model, def, s, color, accent, glowMat)
	local bodySize = Vector3.new(2.0, 1.7, 1.8) * s
	local bodyMat = def.glow and Enum.Material.Glass or Enum.Material.SmoothPlastic
	local root = rounded(model, "Root", bodySize, CFrame.new(), color, bodyMat, 0.24)
	if def.glow then
		-- núcleo brilhante dentro do corpo de vidro
		part(model, "Core", bodySize * 0.55, CFrame.new(0, -0.05 * s, 0), accent, Enum.Material.Neon)
	end
	part(model, "Top", Vector3.new(1.4, 0.35, 1.3) * s, CFrame.new(0, bodySize.Y / 2 + 0.12 * s, 0), color, bodyMat)
	part(model, "Belly", Vector3.new(1.1, 0.5, 0.08) * s, CFrame.new(0, -0.22 * s, -bodySize.Z / 2 - 0.02 * s), color:Lerp(WHITE, 0.3))
	face(model, CFrame.new(0, 0.15 * s, 0), bodySize.Z / 2, 0.45 * s, 0.1 * s, s, 1.1)
	part(model, "Mouth", Vector3.new(0.4, 0.12, 0.06) * s, CFrame.new(0, -0.32 * s, -bodySize.Z / 2 - 0.07 * s), accent:Lerp(BLACK, 0.3))
	-- bracinhos / nadadeiras
	for _, side in ipairs({ -1, 1 }) do
		part(model, "Arm", Vector3.new(0.4, 0.55, 0.5) * s, CFrame.new(side * (bodySize.X / 2 + 0.1 * s), -0.3 * s, -0.1 * s) * CFrame.Angles(0, 0, math.rad(side * 25)), color:Lerp(BLACK, 0.1), bodyMat)
	end
	-- pezinhos
	for i = -1, 1, 2 do
		part(model, "Foot", Vector3.new(0.55, 0.3, 0.6) * s, CFrame.new(i * 0.5 * s, -bodySize.Y / 2 - 0.1 * s, -0.25 * s), color:Lerp(BLACK, 0.2))
	end
	-- antena com bolinha brilhante
	part(model, "Antenna", Vector3.new(0.13, 0.6, 0.13) * s, CFrame.new(0.05 * s, bodySize.Y / 2 + 0.55 * s, 0) * CFrame.Angles(0, 0, math.rad(-10)), accent)
	part(model, "AntennaBall", Vector3.new(0.36, 0.36, 0.36) * s, CFrame.new(0.15 * s, bodySize.Y / 2 + 0.95 * s, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), accent, Enum.Material.Neon)
	return root
end

-- Visual dourado (pet fundido): cores puxadas para o ouro, material metálico, brilho e faíscas
local GOLD = Color3.fromRGB(255, 200, 45)
local KEEP_COLOR = { Eye = true, Shine = true, Shine2 = true, Blush = true, Mouth = true, Nose = true }
local function applyGolden(model, root)
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and not KEEP_COLOR[p.Name] then
			p.Color = p.Color:Lerp(GOLD, 0.6)
			if p.Material ~= Enum.Material.Neon then
				p.Material = Enum.Material.Foil
				p.Reflectance = 0.15
			end
		end
	end
	local light = Instance.new("PointLight")
	light.Name = "GoldenLight"
	light.Color = GOLD
	light.Range = 9
	light.Brightness = 1.2
	light.Shadows = false
	light.Parent = root
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "GoldenSparkle"
	sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 240, 150), GOLD)
	sparkle.LightEmission = 1
	sparkle.LightInfluence = 0
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.4) })
	sparkle.Lifetime = NumberRange.new(0.6, 1.2)
	sparkle.Rate = 8
	sparkle.Speed = NumberRange.new(0.8, 2.2)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Rotation = NumberRange.new(0, 360)
	sparkle.Parent = root
	model:SetAttribute("Golden", true)
end
PetModels.ApplyGolden = applyGolden

-- opts (opcional): { golden = true } -> versão dourada
function PetModels.Build(def, opts)
	local model = Instance.new("Model")
	model.Name = def.name or "Pet"
	local s = def.size or 1
	local color = def.color or WHITE
	local accent = def.accent or BLACK
	local glowMat = def.glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
	local shape = def.shape or "blob"

	local root
	if shape == "bird" then
		root = buildBird(model, def, s, color, accent, glowMat)
	elseif shape == "quad" or shape == "dragon" then
		root = buildQuad(model, def, s, color, accent, glowMat, shape == "dragon")
	elseif shape == "star" then
		root = buildStar(model, def, s, color, accent, glowMat)
	else
		root = buildBlob(model, def, s, color, accent, glowMat)
	end

	model.PrimaryPart = root
	applyRarity(def, root, color)
	if type(opts) == "table" and opts.golden then
		applyGolden(model, root)
	end
	return model
end

-- Altura (em studs) da base do pet até o centro do Root, para apoiá-lo no chão.
-- (Root é o centro do corpo; quad: o Root fica 0.05*s acima da origem do modelo)
function PetModels.GroundOffset(def)
	local s = def.size or 1
	local shape = def.shape or "blob"
	if shape == "bird" then
		return 1.1 * s
	elseif shape == "quad" or shape == "dragon" then
		return 1.35 * s
	elseif shape == "star" then
		return 1.6 * s
	end
	return 1.15 * s
end

return PetModels
