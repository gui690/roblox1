--!nocheck
-- Constrói os pets em blocos (estilo voxel) a partir da definição em Config.Pets.
-- Todos os modelos olham para -Z (LookVector) e o PrimaryPart é "Root".
local PetModels = {}

local BLACK = Color3.fromRGB(20, 20, 25)
local WHITE = Color3.fromRGB(255, 255, 255)

local function part(model, name, size, cf, color, material)
	local p = Instance.new("Part")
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

local function eyes(model, headCF, headSize, s)
	local y = headSize.Y * 0.12
	local x = headSize.X * 0.24
	local z = -headSize.Z / 2 - 0.02 * s
	local es = Vector3.new(0.32, 0.42, 0.1) * s
	part(model, "EyeL", es, headCF * CFrame.new(-x, y, z), BLACK)
	part(model, "EyeR", es, headCF * CFrame.new(x, y, z), BLACK)
	local hs = Vector3.new(0.12, 0.14, 0.06) * s
	part(model, "ShineL", hs, headCF * CFrame.new(-x + 0.06 * s, y + 0.1 * s, z - 0.05 * s), WHITE)
	part(model, "ShineR", hs, headCF * CFrame.new(x + 0.06 * s, y + 0.1 * s, z - 0.05 * s), WHITE)
end

local function wings(model, cf, s, color, span, material)
	span = span or 1
	local ws = Vector3.new(1.6 * span, 0.2, 1.1 * span) * s
	part(model, "WingL", ws, cf * CFrame.new(-(1 + 0.75 * span) * s, 0.3 * s, 0.2 * s) * CFrame.Angles(0, 0, math.rad(18)), color, material)
	part(model, "WingR", ws, cf * CFrame.new((1 + 0.75 * span) * s, 0.3 * s, 0.2 * s) * CFrame.Angles(0, 0, math.rad(-18)), color, material)
end

local function legs(model, cf, s, bodySize, color)
	local lx = bodySize.X / 2 - 0.35 * s
	local lz = bodySize.Z / 2 - 0.4 * s
	local ly = -bodySize.Y / 2 - 0.3 * s
	local ls = Vector3.new(0.5, 0.6, 0.5) * s
	for _, ox in ipairs({ -lx, lx }) do
		for _, oz in ipairs({ -lz, lz }) do
			part(model, "Leg", ls, cf * CFrame.new(ox, ly, oz), color)
		end
	end
end

function PetModels.Build(def)
	local model = Instance.new("Model")
	model.Name = def.name or "Pet"
	local s = def.size or 1
	local color = def.color or WHITE
	local accent = def.accent or BLACK
	local glowMat = def.glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
	local shape = def.shape or "blob"

	local root
	if shape == "bird" then
		local bodySize = Vector3.new(1.8, 1.8, 1.8) * s
		root = part(model, "Root", bodySize, CFrame.new(), color)
		eyes(model, CFrame.new(), bodySize, s)
		part(model, "Beak", Vector3.new(0.5, 0.35, 0.5) * s, CFrame.new(0, -0.15 * s, -bodySize.Z / 2 - 0.22 * s), accent, glowMat)
		part(model, "Belly", Vector3.new(1.2, 1.0, 0.1) * s, CFrame.new(0, -0.35 * s, -bodySize.Z / 2 - 0.01), color:Lerp(WHITE, 0.45))
		wings(model, CFrame.new(), s * 0.75, color:Lerp(accent, 0.35), 0.9, glowMat)
		part(model, "FootL", Vector3.new(0.4, 0.2, 0.5) * s, CFrame.new(-0.45 * s, -bodySize.Y / 2 - 0.1 * s, -0.2 * s), accent)
		part(model, "FootR", Vector3.new(0.4, 0.2, 0.5) * s, CFrame.new(0.45 * s, -bodySize.Y / 2 - 0.1 * s, -0.2 * s), accent)
		part(model, "Tuft", Vector3.new(0.3, 0.4, 0.3) * s, CFrame.new(0, bodySize.Y / 2 + 0.2 * s, 0), accent, glowMat)
	elseif shape == "quad" or shape == "dragon" then
		local isDragon = shape == "dragon"
		local bodySize = Vector3.new(1.6, 1.4, 2.2) * s
		root = part(model, "Root", bodySize, CFrame.new(), color)
		legs(model, CFrame.new(), s, bodySize, color:Lerp(BLACK, 0.15))
		local headSize = Vector3.new(1.4, 1.3, 1.3) * s
		local headCF = CFrame.new(0, 0.75 * s, -bodySize.Z / 2 - 0.35 * s)
		part(model, "Head", headSize, headCF, color)
		eyes(model, headCF, headSize, s)
		part(model, "Snout", Vector3.new(0.7, 0.45, 0.3) * s, headCF * CFrame.new(0, -0.3 * s, -headSize.Z / 2 - 0.12 * s), accent)
		if def.ears == "long" then
			part(model, "EarL", Vector3.new(0.3, 1.1, 0.25) * s, headCF * CFrame.new(-0.35 * s, 1.1 * s, 0.1 * s), color)
			part(model, "EarR", Vector3.new(0.3, 1.1, 0.25) * s, headCF * CFrame.new(0.35 * s, 1.1 * s, 0.1 * s), color)
			part(model, "EarInL", Vector3.new(0.15, 0.8, 0.05) * s, headCF * CFrame.new(-0.35 * s, 1.1 * s, -0.03 * s), accent)
			part(model, "EarInR", Vector3.new(0.15, 0.8, 0.05) * s, headCF * CFrame.new(0.35 * s, 1.1 * s, -0.03 * s), accent)
		elseif not isDragon then
			part(model, "EarL", Vector3.new(0.4, 0.45, 0.25) * s, headCF * CFrame.new(-0.45 * s, 0.8 * s, 0.15 * s), color:Lerp(accent, 0.3))
			part(model, "EarR", Vector3.new(0.4, 0.45, 0.25) * s, headCF * CFrame.new(0.45 * s, 0.8 * s, 0.15 * s), color:Lerp(accent, 0.3))
		end
		if isDragon or def.horns then
			part(model, "HornL", Vector3.new(0.22, 0.7, 0.22) * s, headCF * CFrame.new(-0.4 * s, 0.9 * s, 0.25 * s) * CFrame.Angles(math.rad(-20), 0, math.rad(12)), accent, glowMat)
			part(model, "HornR", Vector3.new(0.22, 0.7, 0.22) * s, headCF * CFrame.new(0.4 * s, 0.9 * s, 0.25 * s) * CFrame.Angles(math.rad(-20), 0, math.rad(-12)), accent, glowMat)
		end
		if def.horn then
			part(model, "Horn", Vector3.new(0.22, 0.9, 0.22) * s, headCF * CFrame.new(0, 1.0 * s, -0.2 * s) * CFrame.Angles(math.rad(-25), 0, 0), accent, Enum.Material.Neon)
		end
		local tailLen = isDragon and 1.8 or 0.8
		part(model, "Tail", Vector3.new(0.35, 0.35, tailLen) * s, CFrame.new(0, 0.2 * s, bodySize.Z / 2 + tailLen / 2 * s) * CFrame.Angles(math.rad(isDragon and 12 or -30), 0, 0), isDragon and color or accent)
		if isDragon then
			part(model, "TailTip", Vector3.new(0.6, 0.2, 0.5) * s, CFrame.new(0, 0.0 * s, bodySize.Z / 2 + tailLen * s + 0.1 * s), accent, glowMat)
			part(model, "Spikes", Vector3.new(0.2, 0.35, 1.6) * s, CFrame.new(0, bodySize.Y / 2 + 0.15 * s, 0), accent, glowMat)
			wings(model, CFrame.new(0, 0.5 * s, 0.2 * s), s, accent, 1.5, glowMat)
			part(model, "Belly", Vector3.new(1.1, 0.1, 1.8) * s, CFrame.new(0, -bodySize.Y / 2 - 0.01, 0), accent:Lerp(color, 0.3))
		end
	elseif shape == "star" then
		local bodySize = Vector3.new(1.7, 1.7, 0.8) * s
		root = part(model, "Root", bodySize, CFrame.new(), color, glowMat)
		part(model, "Diamond", bodySize, CFrame.Angles(0, 0, math.rad(45)), color, glowMat)
		for i = 0, 4 do
			local a = math.rad(i * 72)
			part(model, "Point", Vector3.new(0.6, 1.0, 0.6) * s, CFrame.Angles(0, 0, a) * CFrame.new(0, 1.2 * s, 0), color:Lerp(WHITE, 0.2), glowMat)
		end
		eyes(model, CFrame.new(0, -0.1 * s, 0), bodySize, s)
	else -- blob
		local bodySize = Vector3.new(2.0, 1.7, 1.8) * s
		root = part(model, "Root", bodySize, CFrame.new(), color, def.glow and Enum.Material.Glass or Enum.Material.SmoothPlastic)
		part(model, "Top", Vector3.new(1.5, 0.5, 1.4) * s, CFrame.new(0, bodySize.Y / 2 + 0.2 * s, 0), color)
		eyes(model, CFrame.new(0, 0.1 * s, 0), bodySize, s)
		part(model, "Mouth", Vector3.new(0.6, 0.15, 0.08) * s, CFrame.new(0, -0.35 * s, -bodySize.Z / 2 - 0.03 * s), accent)
		part(model, "CheekL", Vector3.new(0.3, 0.2, 0.06) * s, CFrame.new(-0.7 * s, -0.2 * s, -bodySize.Z / 2 - 0.02 * s), accent:Lerp(WHITE, 0.3))
		part(model, "CheekR", Vector3.new(0.3, 0.2, 0.06) * s, CFrame.new(0.7 * s, -0.2 * s, -bodySize.Z / 2 - 0.02 * s), accent:Lerp(WHITE, 0.3))
		part(model, "Antenna", Vector3.new(0.15, 0.7, 0.15) * s, CFrame.new(0, bodySize.Y / 2 + 0.7 * s, 0), accent)
		part(model, "AntennaBall", Vector3.new(0.35, 0.35, 0.35) * s, CFrame.new(0, bodySize.Y / 2 + 1.1 * s, 0), accent, Enum.Material.Neon)
		for i = -1, 1 do
			part(model, "Foot", Vector3.new(0.45, 0.3, 0.5) * s, CFrame.new(i * 0.65 * s, -bodySize.Y / 2 - 0.1 * s, -0.3 * s), color:Lerp(BLACK, 0.2))
		end
	end

	model.PrimaryPart = root

	if def.glow then
		local light = Instance.new("PointLight")
		light.Color = def.accent or color
		light.Range = 10
		light.Brightness = 1.5
		light.Parent = root
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Name = "Sparkle"
		sparkle.Color = ColorSequence.new(def.accent or color)
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) })
		sparkle.Lifetime = NumberRange.new(0.6, 1.2)
		sparkle.Rate = 6
		sparkle.Speed = NumberRange.new(1, 2)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Parent = root
	end

	return model
end

-- Altura (em studs) da base do pet até o centro do Root, para apoiá-lo no chão.
function PetModels.GroundOffset(def)
	local s = def.size or 1
	local shape = def.shape or "blob"
	if shape == "bird" then
		return 1.1 * s
	elseif shape == "quad" or shape == "dragon" then
		return 1.3 * s
	elseif shape == "star" then
		return 1.6 * s
	end
	return 1.15 * s
end

return PetModels
