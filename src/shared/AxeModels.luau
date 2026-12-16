--!nocheck
-- Modelos detalhados dos machados (voxel), montados em volta do "Handle" de uma Tool.
-- Espaço local do Handle (0.4 x 0.4 x 4.2): o cabo vai ao longo de Z, a mão segura perto de -Z,
-- a cabeça do machado fica perto de +Z; a lâmina aponta para +Y e o dorso/espinho para -Y.
local AxeModels = {}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

-- aparência por nível (índice em Config.Axes)
local TIERS = {
	[1] = { head = Enum.Material.Wood, handle = Color3.fromRGB(120, 80, 45), wrap = Color3.fromRGB(80, 55, 35) },
	[2] = { head = Enum.Material.Slate, handle = Color3.fromRGB(110, 75, 42), wrap = Color3.fromRGB(70, 50, 35) },
	[3] = { head = Enum.Material.Metal, handle = Color3.fromRGB(95, 62, 38), wrap = Color3.fromRGB(60, 40, 30), edge = true },
	[4] = { head = Enum.Material.Metal, handle = Color3.fromRGB(85, 50, 30), wrap = Color3.fromRGB(150, 30, 30), edge = true, spike = true, reflect = 0.2, gem = Color3.fromRGB(220, 40, 60) },
	[5] = { head = Enum.Material.Glass, handle = Color3.fromRGB(60, 60, 75), wrap = Color3.fromRGB(40, 90, 160), edge = true, spike = true, reflect = 0.15, gem = Color3.fromRGB(255, 255, 255), sparkle = true },
	[6] = { head = Enum.Material.CrackedLava, handle = Color3.fromRGB(40, 30, 30), wrap = Color3.fromRGB(255, 90, 20), edge = true, spike = true, glow = true, gem = Color3.fromRGB(255, 200, 40) },
	[7] = { head = Enum.Material.Glass, handle = Color3.fromRGB(50, 35, 70), wrap = Color3.fromRGB(200, 120, 255), edge = true, spike = true, glow = true, gem = Color3.fromRGB(255, 180, 255), sparkle = true },
	[8] = { head = Enum.Material.Metal, handle = Color3.fromRGB(25, 20, 45), wrap = Color3.fromRGB(255, 80, 230), edge = true, spike = true, glow = true, gem = Color3.fromRGB(120, 255, 255), sparkle = true, stars = true },
}

local function tierFor(axeDef, axeIndex)
	local t = TIERS[axeIndex]
	if t then
		return t
	end
	-- machados novos além da tabela: escolhe pelo que a definição diz
	if axeDef and axeDef.neon then
		return TIERS[8]
	end
	return TIERS[3]
end

local function clearOld(tool, handle)
	for _, child in ipairs(tool:GetChildren()) do
		if child ~= handle and child:IsA("BasePart") and (child.Name == "Head" or child.Name == "Back" or child:GetAttribute("AxeDecor")) then
			child:Destroy()
		end
	end
	for _, child in ipairs(handle:GetChildren()) do
		if child:GetAttribute("AxeDecor") then
			child:Destroy()
		end
	end
end

function AxeModels.Decorate(tool, axeDef, axeIndex)
	local handle = tool and tool:FindFirstChild("Handle")
	if not handle then
		return
	end
	axeDef = axeDef or {}
	axeIndex = axeIndex or 1
	local tier = tierFor(axeDef, axeIndex)
	clearOld(tool, handle)

	local color = axeDef.color or Color3.fromRGB(200, 205, 215)
	local neon = axeDef.neon == true
	local headMat = tier.head
	local edgeColor = color:Lerp(WHITE, neon and 0.35 or 0.55)
	local edgeMat = neon and Enum.Material.Neon or Enum.Material.Metal
	local darkMetal = color:Lerp(BLACK, 0.45)
	local base = handle.CFrame

	local function part(name, size, offset, partColor, material, class)
		local p = Instance.new(class or "Part")
		p.Name = name
		p.Size = size
		p.CFrame = base * offset
		p.Color = partColor
		p.Material = material or Enum.Material.SmoothPlastic
		p.Reflectance = 0
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p:SetAttribute("AxeDecor", true)
		p.Parent = tool
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = p
		weld.Parent = p
		return p
	end

	-- cabo ------------------------------------------------------------
	handle.Color = tier.handle
	handle.Material = Enum.Material.Wood
	-- empunhadura enrolada (faixas alternadas)
	for i = 0, 4 do
		local z = -1.95 + i * 0.27
		local thick = (i % 2 == 0) and 0.5 or 0.46
		part("Grip", Vector3.new(thick, thick, 0.22), CFrame.new(0, 0, z) * CFrame.Angles(0, 0, math.rad(i % 2 == 0 and 0 or 45)), i % 2 == 0 and tier.wrap or tier.wrap:Lerp(BLACK, 0.3), Enum.Material.Fabric)
	end
	-- pomo
	part("Pommel", Vector3.new(0.58, 0.58, 0.28), CFrame.new(0, 0, -2.2), darkMetal, Enum.Material.Metal)
	part("PommelCap", Vector3.new(0.38, 0.38, 0.14), CFrame.new(0, 0, -2.38), tier.gem or edgeColor, tier.gem and Enum.Material.Neon or Enum.Material.Metal)
	-- anéis de reforço no meio do cabo
	part("Ring", Vector3.new(0.47, 0.47, 0.1), CFrame.new(0, 0, -0.6), darkMetal, Enum.Material.Metal)
	if axeIndex >= 4 then
		part("Ring", Vector3.new(0.47, 0.47, 0.1), CFrame.new(0, 0, 0.35), darkMetal, Enum.Material.Metal)
	end

	-- olho da cabeça (onde o cabo encaixa) e ponteira de cima
	part("Socket", Vector3.new(0.56, 0.62, 0.95), CFrame.new(0, 0.05, 1.5), darkMetal, Enum.Material.Metal)
	part("TopCap", Vector3.new(0.44, 0.44, 0.24), CFrame.new(0, 0, 2.12), darkMetal, Enum.Material.Metal)

	-- lâmina: faixas que vão alargando (perfil chanfrado) até o fio -------
	local strips = {
		{ y = 0.48, h = 0.3, w = 0.78, t = 0.3 },
		{ y = 0.76, h = 0.28, w = 0.98, t = 0.27 },
		{ y = 1.03, h = 0.28, w = 1.22, t = 0.24 },
		{ y = 1.3, h = 0.28, w = 1.46, t = 0.21 },
	}
	for i, s in ipairs(strips) do
		local p = part("Blade", Vector3.new(s.t, s.h, s.w), CFrame.new(0, s.y, 1.5), color:Lerp(BLACK, (4 - i) * 0.04), headMat)
		p.Reflectance = tier.reflect or 0
		if headMat == Enum.Material.Glass then
			p.Transparency = 0.12
		end
	end
	-- cantos do fio levemente curvados para fora (chanfro com cunhas)
	part("BevelA", Vector3.new(0.19, 0.3, 0.2), CFrame.new(0, 1.3, 1.5 + 0.83) * CFrame.Angles(math.pi, 0, 0), color, headMat, "WedgePart")
	part("BevelB", Vector3.new(0.19, 0.3, 0.2), CFrame.new(0, 1.3, 1.5 - 0.83) * CFrame.Angles(0, 0, math.pi), color, headMat, "WedgePart")
	-- fio (mais claro / neon nos machados melhores)
	local edgeW = 1.78
	local edge = part("Edge", Vector3.new(tier.edge and 0.13 or 0.17, 0.18, edgeW), CFrame.new(0, 1.53, 1.5), tier.edge and edgeColor or color:Lerp(WHITE, 0.2), tier.edge and edgeMat or headMat)
	if tier.edge and not neon then
		edge.Reflectance = 0.25
	end
	part("EdgeTipA", Vector3.new(0.12, 0.26, 0.14), CFrame.new(0, 1.42, 1.5 + edgeW / 2 - 0.02), edge.Color, edge.Material)
	part("EdgeTipB", Vector3.new(0.12, 0.26, 0.14), CFrame.new(0, 1.42, 1.5 - edgeW / 2 + 0.02), edge.Color, edge.Material)

	-- rebites / gema dos dois lados da lâmina
	if tier.gem then
		part("GemL", Vector3.new(0.34, 0.26, 0.26), CFrame.new(0, 0.82, 1.5) * CFrame.Angles(math.rad(45), 0, 0), tier.gem, Enum.Material.Neon)
	else
		part("Rivet", Vector3.new(0.34, 0.14, 0.14), CFrame.new(0, 0.62, 1.32), darkMetal, Enum.Material.Metal)
		part("Rivet", Vector3.new(0.34, 0.14, 0.14), CFrame.new(0, 0.62, 1.68), darkMetal, Enum.Material.Metal)
	end

	-- dorso: martelo simples nos primeiros, espinho nos melhores --------
	if tier.spike then
		part("Spike", Vector3.new(0.34, 0.34, 0.5), CFrame.new(0, -0.38, 1.5), color:Lerp(BLACK, 0.15), headMat)
		part("Spike", Vector3.new(0.26, 0.3, 0.32), CFrame.new(0, -0.68, 1.5), color:Lerp(BLACK, 0.05), headMat)
		part("SpikeTip", Vector3.new(0.16, 0.3, 0.16), CFrame.new(0, -0.95, 1.5) * CFrame.Angles(0, math.rad(45), 0), edgeColor, edgeMat)
	else
		part("Poll", Vector3.new(0.42, 0.42, 0.56), CFrame.new(0, -0.4, 1.5), color:Lerp(BLACK, 0.2), headMat)
		part("PollFace", Vector3.new(0.46, 0.1, 0.6), CFrame.new(0, -0.62, 1.5), darkMetal, Enum.Material.Metal)
	end

	-- brilho ------------------------------------------------------------
	if tier.glow or neon then
		local light = Instance.new("PointLight")
		light.Color = edgeColor
		light.Range = 8
		light.Brightness = 1.4
		light.Shadows = false
		light:SetAttribute("AxeDecor", true)
		light.Parent = edge
	end
	if tier.sparkle or tier.glow then
		local att = Instance.new("Attachment")
		att.Name = "AxeFx"
		att:SetAttribute("AxeDecor", true)
		att.Position = Vector3.new(0, 1.0, 1.5)
		att.Parent = handle
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "AxeSparkle"
		pe.Color = ColorSequence.new(edgeColor, tier.gem or WHITE)
		pe.LightEmission = 1
		pe.LightInfluence = 0
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		pe.Lifetime = NumberRange.new(0.4, 0.9)
		pe.Rate = tier.glow and 10 or 5
		pe.Speed = NumberRange.new(0.3, 1.2)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Rotation = NumberRange.new(0, 360)
		pe.LockedToPart = false
		pe.Parent = att
		if tier.stars then
			local stars = pe:Clone()
			stars.Name = "AxeStars"
			stars.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), tier.gem)
			stars.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 0) })
			stars.Rate = 4
			stars.Lifetime = NumberRange.new(0.8, 1.4)
			stars.Parent = att
		end
	end

	-- rastro do golpe nos machados de brilho
	if tier.glow then
		local a0 = Instance.new("Attachment")
		a0.Name = "TrailTop"
		a0:SetAttribute("AxeDecor", true)
		a0.Position = Vector3.new(0, 1.6, 1.5 + edgeW / 2)
		a0.Parent = handle
		local a1 = Instance.new("Attachment")
		a1.Name = "TrailBottom"
		a1:SetAttribute("AxeDecor", true)
		a1.Position = Vector3.new(0, 1.6, 1.5 - edgeW / 2)
		a1.Parent = handle
		local trail = Instance.new("Trail")
		trail.Name = "AxeTrail"
		trail:SetAttribute("AxeDecor", true)
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Color = ColorSequence.new(edgeColor)
		trail.LightEmission = 1
		trail.Lifetime = 0.15
		trail.MinLength = 0.05
		trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		trail.FaceCamera = true
		trail.Parent = handle
	end

	return tool
end

return AxeModels
