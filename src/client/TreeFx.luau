--!nocheck
-- Efeitos locais das árvores (tremida ao levar golpe, folhas, lascas, poeira da queda)
-- e um pequeno simulador de "pedacinhos" voxel usado também por outros efeitos
-- (vento da esteira, confete de nível, etc.).
--
-- A tremida mexe nas partes da árvore SÓ no cliente: as partes são ancoradas e do servidor,
-- então a mudança é local e o servidor só sobrescreve quando ele mesmo move a árvore (queda/renascer).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer

local TreeFx = {}

----------------------------------------------------------------------
-- Simulador de pedacinhos (partes ancoradas animadas no RenderStepped)
----------------------------------------------------------------------
local MAX_BITS = 260
local bits = {}
local folder
local simConn

local function fxFolder()
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = "ClientFx"
		folder.Parent = workspace
	end
	return folder
end

local function removeBit(i)
	local b = bits[i]
	if b.part then
		b.part:Destroy()
	end
	bits[i] = bits[#bits]
	bits[#bits] = nil
end

local function step(dt)
	dt = math.min(dt, 0.05)
	local i = 1
	while i <= #bits do
		local b = bits[i]
		b.t += dt
		if b.t >= b.life or not b.part.Parent then
			removeBit(i)
		else
			local a = b.t / b.life
			b.vel += Vector3.new(0, -b.gravity * dt, 0)
			if b.drag > 0 then
				b.vel *= math.exp(-b.drag * dt)
			end
			b.pos += b.vel * dt
			if b.floor and b.pos.Y < b.floor then
				b.pos = Vector3.new(b.pos.X, b.floor, b.pos.Z)
				b.vel = Vector3.new(b.vel.X * 0.5, math.abs(b.vel.Y) * 0.25, b.vel.Z * 0.5)
				b.spinRate *= 0.5
			end
			b.spin += b.spinRate * dt
			local cf
			if b.align and b.vel.Magnitude > 0.05 then
				cf = CFrame.lookAt(b.pos, b.pos + b.vel)
			else
				cf = CFrame.new(b.pos) * b.rot * CFrame.Angles(b.spin, b.spin * 0.7, b.spin * 0.4)
			end
			b.part.CFrame = cf
			if b.grow ~= 1 then
				b.part.Size = b.size * (1 + (b.grow - 1) * a)
			elseif b.shrink then
				b.part.Size = b.size * math.max(0.05, 1 - math.max(0, (a - 0.55) / 0.45))
			end
			local tr = b.alpha0
			if a > b.fadeStart then
				tr = b.alpha0 + (1 - b.alpha0) * ((a - b.fadeStart) / (1 - b.fadeStart))
			end
			if b.fadeIn and b.t < b.fadeIn then
				tr = 1 - (1 - tr) * (b.t / b.fadeIn)
			end
			b.part.Transparency = tr
			i += 1
		end
	end
	if #bits == 0 and simConn then
		simConn:Disconnect()
		simConn = nil
	end
end

-- opts: pos, vel, size (Vector3), color, material, life, gravity, drag, spin (rad/s), align (bool),
--       alpha (transparência inicial), fadeStart (0..1), fadeIn (s), grow (escala final), shrink (bool), floor (Y)
function TreeFx.Bit(opts)
	if #bits >= MAX_BITS then
		removeBit(1)
	end
	local p = Instance.new("Part")
	p.Name = "Bit"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = opts.size or Vector3.new(0.5, 0.5, 0.5)
	p.Color = opts.color or Color3.new(1, 1, 1)
	p.Material = opts.material or Enum.Material.SmoothPlastic
	p.Transparency = opts.fadeIn and 1 or (opts.alpha or 0)
	p.CFrame = CFrame.new(opts.pos)
	p.Parent = fxFolder()
	local spinRate = opts.spin or 0
	table.insert(bits, {
		part = p,
		pos = opts.pos,
		vel = opts.vel or Vector3.zero,
		size = p.Size,
		life = opts.life or 0.8,
		gravity = opts.gravity or 0,
		drag = opts.drag or 0,
		spin = 0,
		spinRate = spinRate * (math.random() < 0.5 and -1 or 1),
		rot = CFrame.Angles(math.random() * 6.28, math.random() * 6.28, math.random() * 6.28),
		align = opts.align,
		alpha0 = opts.alpha or 0,
		fadeStart = opts.fadeStart or 0.6,
		fadeIn = opts.fadeIn,
		grow = opts.grow or 1,
		shrink = opts.shrink,
		floor = opts.floor,
		t = 0,
	})
	if not simConn then
		simConn = RunService.RenderStepped:Connect(step)
	end
	return p
end

local function rand(a, b)
	return a + math.random() * (b - a)
end

local function randomHorizontal()
	local a = math.random() * math.pi * 2
	return Vector3.new(math.cos(a), 0, math.sin(a))
end

----------------------------------------------------------------------
-- Sons
----------------------------------------------------------------------
local function sound3d(position, id, volume, pitch)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(position)
	anchor.Parent = fxFolder()
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = pitch
	s.RollOffMaxDistance = 90
	s.RollOffMinDistance = 8
	s.Parent = anchor
	s:Play()
	task.delay(2.5, function()
		anchor:Destroy()
	end)
end
TreeFx.Sound3d = sound3d

----------------------------------------------------------------------
-- Árvores
----------------------------------------------------------------------
local shakes = {} -- [tree] = { home = {[part]=CFrame}, pivot, t0, axis, amp }
local barBase = setmetatable({}, { __mode = "k" }) -- [BillboardGui] = UDim2

local function homePosition(tree)
	local s = shakes[tree]
	if s then
		return s.pivot
	end
	return tree.WorldPivot.Position
end

local function findTree(position)
	local trees = workspace:FindFirstChild("Trees")
	if not trees or not position then
		return nil
	end
	local best, bestD = nil, 6
	for _, tree in ipairs(trees:GetChildren()) do
		if tree:IsA("Model") and tree:GetAttribute("TreeId") then
			local p = homePosition(tree)
			local d = (Vector3.new(p.X, 0, p.Z) - Vector3.new(position.X, 0, position.Z)).Magnitude
			if d < bestD then
				best, bestD = tree, d
			end
		end
	end
	return best
end

local function restoreShake(tree, s)
	-- se a árvore já está caindo, o servidor é quem posiciona: não devolve CFrame velho
	if tree:GetAttribute("Alive") then
		for part, cf in pairs(s.home) do
			if part.Parent then
				part.CFrame = cf
			end
		end
	end
	shakes[tree] = nil
end

local shakeConn
local SHAKE_TIME = 0.42
local function shakeStep()
	local now = os.clock()
	for tree, s in pairs(shakes) do
		local t = now - s.t0
		if t >= SHAKE_TIME or not tree.Parent or not tree:GetAttribute("Alive") then
			restoreShake(tree, s)
		else
			-- tranco forte para longe de quem bateu, depois balança amortecido
			local ang = s.amp * math.sin(t * 34) * math.exp(-t * 9)
			local rot = CFrame.new(s.pivot) * CFrame.fromAxisAngle(s.axis, ang) * CFrame.new(-s.pivot)
			for part, cf in pairs(s.home) do
				if part.Parent then
					part.CFrame = rot * cf
				end
			end
		end
	end
	if next(shakes) == nil and shakeConn then
		shakeConn:Disconnect()
		shakeConn = nil
	end
end

local function shakeTree(tree, ratio)
	local s = shakes[tree]
	if not s then
		local home = {}
		for _, d in ipairs(tree:GetDescendants()) do
			if d:IsA("BasePart") then
				home[d] = d.CFrame
			end
		end
		s = { home = home, pivot = tree.WorldPivot.Position }
		shakes[tree] = s
	end
	-- inclina para longe do jogador local (se ele estiver perto), senão para um lado qualquer
	local away = randomHorizontal()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		local d = s.pivot - root.Position
		d = Vector3.new(d.X, 0, d.Z)
		if d.Magnitude > 0.5 and d.Magnitude < 40 then
			away = d.Unit
		end
	end
	s.axis = Vector3.yAxis:Cross(away)
	-- árvore mais machucada balança mais
	s.amp = math.rad(2.2 + (1 - ratio) * 2.4)
	s.t0 = os.clock()
	if not shakeConn then
		shakeConn = RunService.RenderStepped:Connect(shakeStep)
	end
end

local function pulseBar(tree)
	local trunk = tree.PrimaryPart
	local gui = trunk and trunk:FindFirstChild("HPGui")
	if not gui or not gui:IsA("BillboardGui") then
		return
	end
	local base = barBase[gui]
	if not base then
		base = gui.Size
		barBase[gui] = base
	end
	gui.Size = UDim2.new(base.X.Scale * 1.15, base.X.Offset * 1.15, base.Y.Scale * 1.25, base.Y.Offset * 1.25)
	TweenService:Create(gui, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = base }):Play()
end

local function zoneOf(tree)
	return Config.Zones[tree and tree:GetAttribute("Zone") or 1] or Config.Zones[1]
end

-- golpe numa árvore: position = pivô da árvore, ratio = vida restante (0..1)
function TreeFx.Hit(position, ratio)
	if typeof(position) ~= "Vector3" then
		return
	end
	ratio = tonumber(ratio) or 1
	local tree = findTree(position)
	local zone = zoneOf(tree)
	local s = 1 + ((tree and tree:GetAttribute("Zone") or 1) - 1) * 0.08
	local trunkH = tree and tree:GetAttribute("BaseY") or 9
	local base = tree and homePosition(tree) or position

	if tree and ratio > 0 then
		shakeTree(tree, ratio)
		pulseBar(tree)
	end
	if tree and tree.PrimaryPart then
		local att = tree.PrimaryPart:FindFirstChild("ChipsAttachment")
		local chips = att and att:FindFirstChild("Chips")
		if chips and chips:IsA("ParticleEmitter") then
			chips:Emit(5)
		end
	end

	-- lascas de madeira saindo do tronco (na altura do golpe), para o lado do jogador
	local toward = randomHorizontal()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		local d = root.Position - base
		d = Vector3.new(d.X, 0, d.Z)
		if d.Magnitude > 0.5 and d.Magnitude < 40 then
			toward = d.Unit
		end
	end
	local trunk = zone.trunk or Color3.fromRGB(120, 80, 45)
	local hitPos = base + Vector3.new(0, 3, 0) + toward * 1.9 * s
	for _ = 1, 6 do
		local light = math.random() < 0.5
		local dir = (toward + randomHorizontal() * 0.8 + Vector3.new(0, rand(0.4, 1.2), 0)).Unit
		TreeFx.Bit({
			pos = hitPos,
			vel = dir * rand(12, 20),
			size = Vector3.new(rand(0.25, 0.45), rand(0.15, 0.25), rand(0.4, 0.7)),
			color = light and trunk:Lerp(Color3.fromRGB(255, 235, 190), 0.45) or trunk,
			material = Enum.Material.Wood,
			life = rand(0.6, 0.9),
			gravity = 60,
			drag = 1,
			spin = 14,
			floor = base.Y + 0.15,
			shrink = true,
		})
	end

	-- folhas soltando da copa (placas nas cores da zona, caem devagar girando)
	local leaves = zone.leaves or { Color3.fromRGB(80, 190, 70) }
	local canopyY = base.Y + trunkH + 4 * s
	local count = ratio <= 0 and 14 or 7
	for _ = 1, count do
		local off = randomHorizontal() * rand(2, 7.5) * s
		local start = Vector3.new(base.X, canopyY + rand(-1.5, 3) * s, base.Z) + off
		TreeFx.Bit({
			pos = start,
			vel = off.Unit * rand(4, 9) + Vector3.new(0, rand(3, 8), 0),
			size = Vector3.new(0.55, 0.12, 0.55) * rand(0.8, 1.3),
			color = leaves[math.random(1, #leaves)],
			material = zone.fruitNeon and Enum.Material.Neon or Enum.Material.SmoothPlastic,
			life = rand(1.1, 1.7),
			gravity = 14,
			drag = 2.2,
			spin = 5,
			fadeStart = 0.65,
			floor = base.Y + 0.1,
		})
	end

	-- impacto: pisca branco no tronco, faíscas neon e um anel que se expande
	if tree then
		local hl = Instance.new("Highlight")
		hl.FillColor = Color3.new(1, 1, 1)
		hl.FillTransparency = 0.35
		hl.OutlineTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = tree
		task.delay(0.08, hl.Destroy, hl)
	end
	local sparkColor = Color3.fromRGB(255, 225, 120)
	for _ = 1, 5 do
		local dir = (toward + randomHorizontal() * 1.1 + Vector3.new(0, rand(0.2, 1), 0)).Unit
		TreeFx.Bit({
			pos = hitPos,
			vel = dir * rand(22, 32),
			size = Vector3.new(0.18, 0.18, 0.18),
			color = sparkColor,
			material = Enum.Material.Neon,
			life = rand(0.18, 0.3),
			drag = 4,
			shrink = true,
		})
	end
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = sparkColor
	ring.Transparency = 0.25
	ring.Size = Vector3.new(0.1, 1, 1)
	ring.CFrame = CFrame.lookAt(hitPos, hitPos + toward) * CFrame.Angles(0, math.rad(90), 0)
	ring.Parent = fxFolder()
	TweenService:Create(ring, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.1, 4.5 * s, 4.5 * s),
		Transparency = 1,
	}):Play()
	task.delay(0.25, ring.Destroy, ring)

	-- "toc" seco de madeira, com altura variada
	sound3d(hitPos, "rbxasset://sounds/action_jump_land.mp3", 1.1, rand(1.45, 1.8))
	sound3d(hitPos, "rbxasset://sounds/swordslash.wav", 0.25, rand(0.75, 0.95))
end

----------------------------------------------------------------------
-- Combo "xN" (golpes seguidos do jogador local; zera após 1,5 s sem acertar)
----------------------------------------------------------------------
local combo, lastHit, comboGui, comboLabel, comboScale = 0, 0, nil, nil, nil

function TreeFx.Combo()
	local now = os.clock()
	combo = (now - lastHit <= 1.5) and combo + 1 or 1
	lastHit = now
	if not comboGui then
		comboGui = Instance.new("ScreenGui")
		comboGui.Name = "ComboGui"
		comboGui.ResetOnSpawn = false
		comboGui.IgnoreGuiInset = true
		comboLabel = Instance.new("TextLabel")
		comboLabel.AnchorPoint = Vector2.new(0.5, 0.5)
		comboLabel.Position = UDim2.fromScale(0.62, 0.42)
		comboLabel.Size = UDim2.fromOffset(220, 70)
		comboLabel.BackgroundTransparency = 1
		comboLabel.Font = Enum.Font.FredokaOne
		comboLabel.TextScaled = true
		comboLabel.TextColor3 = Color3.fromRGB(255, 220, 90)
		comboLabel.TextStrokeTransparency = 0
		comboLabel.Rotation = -8
		comboScale = Instance.new("UIScale")
		comboScale.Parent = comboLabel
		comboLabel.Parent = comboGui
		comboGui.Parent = player:WaitForChild("PlayerGui")
	end
	if combo < 2 then
		comboLabel.Visible = false
		return combo
	end
	comboLabel.Visible = true
	comboLabel.Text = "x" .. combo
	comboLabel.TextTransparency = 0
	comboLabel.TextStrokeTransparency = 0
	-- cor esquenta com o combo (amarelo -> laranja -> vermelho)
	comboLabel.TextColor3 = Color3.fromRGB(255, 220, 90):Lerp(Color3.fromRGB(255, 70, 40), math.min(combo / 25, 1))
	comboScale.Scale = 1.6 + math.min(combo, 20) * 0.02
	TweenService:Create(comboScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local mine = combo
	task.delay(1.5, function()
		if combo == mine and comboLabel then
			TweenService:Create(comboLabel, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
	return combo
end

-- a árvore bateu no chão: nuvem de poeira e um baque
function TreeFx.Fall(position)
	if typeof(position) ~= "Vector3" then
		return
	end
	local ground = position.Y
	local dustA = Color3.fromRGB(205, 185, 150)
	local dustB = Color3.fromRGB(170, 150, 120)
	for i = 1, 16 do
		local dir = randomHorizontal()
		local p = position + dir * rand(0.5, 3) + Vector3.new(0, rand(0.3, 1.2), 0)
		TreeFx.Bit({
			pos = p,
			vel = dir * rand(10, 18) + Vector3.new(0, rand(2, 6), 0),
			size = Vector3.new(1.4, 1.4, 1.4) * rand(0.8, 1.3),
			color = (i % 2 == 0) and dustA or dustB,
			life = rand(0.8, 1.2),
			gravity = -2,
			drag = 3.5,
			spin = 2,
			alpha = 0.25,
			fadeStart = 0.25,
			grow = 2.4,
		})
	end
	-- terra pulando
	for _ = 1, 8 do
		local dir = randomHorizontal()
		TreeFx.Bit({
			pos = position + Vector3.new(0, 0.4, 0),
			vel = dir * rand(6, 12) + Vector3.new(0, rand(10, 16), 0),
			size = Vector3.new(0.35, 0.35, 0.35),
			color = Color3.fromRGB(120, 90, 60),
			life = 0.8,
			gravity = 60,
			spin = 10,
			floor = ground + 0.1,
			shrink = true,
		})
	end
	sound3d(position, "rbxasset://sounds/action_jump_land.mp3", 2, 0.45)
	sound3d(position, "rbxasset://sounds/action_jump_land.mp3", 1.2, 0.62)
end

-- linhas de vento (riscos brancos que passam rápido); dir = direção do vento
function TreeFx.WindLines(position, dir, count, spread)
	dir = (dir and dir.Magnitude > 0.01) and dir.Unit or randomHorizontal()
	spread = spread or 3
	for _ = 1, count or 4 do
		local off = Vector3.new(rand(-spread, spread), rand(-spread * 0.6, spread * 0.6), rand(-spread, spread))
		TreeFx.Bit({
			pos = position + off,
			vel = dir * rand(28, 40),
			size = Vector3.new(0.09, 0.09, rand(2.2, 3.6)),
			color = Color3.fromRGB(235, 250, 255),
			material = Enum.Material.Neon,
			life = rand(0.25, 0.4),
			align = true,
			alpha = 0.35,
			fadeIn = 0.06,
			fadeStart = 0.4,
		})
	end
end

-- confete colorido subindo e caindo
function TreeFx.Confetti(position, count)
	local colors = {
		Color3.fromRGB(255, 215, 60),
		Color3.fromRGB(255, 90, 90),
		Color3.fromRGB(90, 200, 255),
		Color3.fromRGB(120, 240, 110),
		Color3.fromRGB(230, 120, 255),
		Color3.fromRGB(255, 255, 255),
	}
	for _ = 1, count or 40 do
		local dir = randomHorizontal()
		TreeFx.Bit({
			pos = position,
			vel = dir * rand(6, 16) + Vector3.new(0, rand(22, 34), 0),
			size = Vector3.new(0.5, 0.08, 0.3),
			color = colors[math.random(1, #colors)],
			material = Enum.Material.Neon,
			life = rand(1.6, 2.3),
			gravity = 32,
			drag = 1.6,
			spin = 9,
			fadeStart = 0.7,
		})
	end
end

return TreeFx
