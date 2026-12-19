--!nocheck
-- Aura animada em volta do personagem, uma "base" só para todos os níveis:
-- redemoinho de partículas + 2 faixas (Beams) em espiral girando. Só a cor e o tamanho
-- mudam com o machado (Config.Auras[nível], atributo AxeLevel do jogador). Aparece sempre,
-- não só na hora do golpe.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Aura = {}
local active = {} -- [player] = { folder, spin = {attachments}, size }

local function clear(player)
	local a = active[player]
	if a then
		for _, inst in ipairs(a.items) do
			inst:Destroy()
		end
		active[player] = nil
	end
end

local function apply(player)
	clear(player)
	local def = Config.Auras and Config.Auras[player:GetAttribute("AxeLevel") or 1]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not def or not root then
		return
	end
	local c1, c2, size = def[1], def[2], def[3]
	local items = {}
	local center = Instance.new("Attachment")
	center.Name = "AuraCenter"
	center.Position = Vector3.new(0, -2.6, 0)
	center.Parent = root
	table.insert(items, center)
	-- redemoinho subindo
	local swirl = Instance.new("ParticleEmitter")
	swirl.Name = "AuraSwirl"
	swirl.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	swirl.Color = ColorSequence.new(c1, c2)
	-- cor escura não pode brilhar (brilho aditivo sobre cor escura vira "algodão-doce")
	local lum = math.min(c1.R * 0.3 + c1.G * 0.59 + c1.B * 0.11, c2.R * 0.3 + c2.G * 0.59 + c2.B * 0.11)
	local dark = lum < 0.35
	swirl.LightEmission = dark and 0.15 or 0.9
	swirl.LightInfluence = 0
	swirl.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 0) })
	swirl.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	swirl.Lifetime = NumberRange.new(1, 1.4)
	swirl.Rate = 14 + size * 2
	swirl.Speed = NumberRange.new(4, 6)
	swirl.SpreadAngle = Vector2.new(12, 12)
	swirl.EmissionDirection = Enum.NormalId.Top
	swirl.Shape = Enum.ParticleEmitterShape.Cylinder
	swirl.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	swirl.RotSpeed = NumberRange.new(-180, 180)
	swirl.LockedToPart = true
	swirl.Parent = center
	-- o emissor em cilindro usa o tamanho de uma peça: usa um Attachment com uma peça invisível
	local ring = Instance.new("Part")
	ring.Name = "AuraRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.2, size * 0.55, size * 0.55)
	ring.Transparency = 1
	ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.Massless = false, false, false, true
	ring.CFrame = root.CFrame * CFrame.new(0, -2.6, 0) * CFrame.Angles(0, 0, math.rad(90))
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = root, ring, ring
	ring.Parent = character
	swirl.Parent = ring
	swirl.EmissionDirection = Enum.NormalId.Right -- eixo do cilindro aponta para cima
	table.insert(items, ring)
	-- 2 faixas em espiral (giram no RenderStepped)
	local spins = {}
	for k = 0, 1 do
		local a0 = Instance.new("Attachment")
		local a1 = Instance.new("Attachment")
		a0.Parent, a1.Parent = root, root
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Color = ColorSequence.new(c1, c2)
		beam.LightEmission = dark and 0.2 or 1
		beam.LightInfluence = 0
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 0.9) })
		beam.Width0, beam.Width1 = 0.5, 0.15
		beam.FaceCamera = true
		beam.Segments = 16
		beam.CurveSize0, beam.CurveSize1 = size * 0.45, -size * 0.45
		beam.Parent = root
		table.insert(items, a0)
		table.insert(items, a1)
		table.insert(items, beam)
		table.insert(spins, { a0 = a0, a1 = a1, phase = k * math.pi })
	end
	active[player] = { items = items, spins = spins, size = size }
end

local function watch(player)
	player:GetAttributeChangedSignal("AxeLevel"):Connect(function()
		apply(player)
	end)
	player.CharacterAdded:Connect(function(c)
		c:WaitForChild("HumanoidRootPart", 10)
		apply(player)
	end)
	if player.Character then
		task.defer(apply, player)
	end
end

function Aura.Init()
	for _, p in ipairs(Players:GetPlayers()) do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(clear)
	local t = 0
	RunService.RenderStepped:Connect(function(dt)
		t += dt
		for _, a in pairs(active) do
			local r = a.size * 0.32
			for _, s in ipairs(a.spins) do
				local ang = t * 3 + s.phase
				s.a0.Position = Vector3.new(math.cos(ang) * r, -2.6, math.sin(ang) * r)
				s.a1.Position = Vector3.new(math.cos(ang + math.pi) * r * 0.6, 2.4, math.sin(ang + math.pi) * r * 0.6)
			end
		end
	end)
end

return Aura
