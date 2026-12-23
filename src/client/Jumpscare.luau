--!nocheck
-- "Susto" (jumpscare) de desenho animado na primeira vez que o jogador é pego por um boss.
-- A cara do boss (feita só com Frames, nas cores dele) cresce até encher a tela, com
-- tremida, flash, rugido e o texto "PEGO!". Nada de sangue: é tudo bem cartoon.
-- Nas próximas vezes: só um flash vermelho rápido + "O chefe te pegou!".
-- O servidor manda via Remotes.Effect:
--   "BossScare" (posição do boss, índice da zona)  -> primeira vez (salvo nos dados)
--   "BossKO"    (posição do boss, índice da zona)  -> demais vezes
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer

local Jumpscare = {}

-- cores de reserva caso o modelo do boss não esteja disponível
local FALLBACK = {
	{ body = Color3.fromRGB(115, 78, 45), limb = Color3.fromRGB(96, 64, 36), eye = Color3.fromRGB(200, 255, 90), accent = Color3.fromRGB(80, 170, 60), style = "golem" },
	{ body = Color3.fromRGB(240, 245, 250), limb = Color3.fromRGB(225, 232, 240), eye = Color3.fromRGB(60, 220, 255), accent = Color3.fromRGB(140, 210, 255), style = "yeti" },
	{ body = Color3.fromRGB(45, 35, 35), limb = Color3.fromRGB(35, 28, 28), eye = Color3.fromRGB(255, 230, 60), accent = Color3.fromRGB(255, 110, 10), style = "magma" },
	{ body = Color3.fromRGB(55, 30, 105), limb = Color3.fromRGB(40, 22, 80), eye = Color3.fromRGB(120, 255, 255), accent = Color3.fromRGB(255, 80, 230), style = "cosmic" },
}

local busy = false

local function tween(obj, time, props, style, dir)
	local t = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function palette(zoneIndex)
	local fb = FALLBACK[zoneIndex] or FALLBACK[1]
	local folder = workspace:FindFirstChild("Bosses")
	local model = folder and folder:FindFirstChild("Boss_" .. tostring(zoneIndex))
	local function attr(name, default)
		local v = model and model:GetAttribute(name)
		if v == nil then
			return default
		end
		return v
	end
	return {
		body = attr("BodyColor", fb.body),
		limb = attr("LimbColor", fb.limb),
		eye = attr("EyeColor", fb.eye),
		accent = attr("AccentColor", fb.accent),
		style = attr("Style", fb.style),
	}
end

local function sound(id, volume, speed)
	local snd = Instance.new("Sound")
	snd.SoundId = id
	snd.Volume = volume
	snd.PlaybackSpeed = speed
	snd.Parent = SoundService
	snd:Play()
	task.delay(4, function()
		snd:Destroy()
	end)
	return snd
end

local function frame(parent, props)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in pairs(props) do
		f[k] = v
	end
	f.Parent = parent
	return f
end

local function corner(parent, scale)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale or 0.2, 0)
	c.Parent = parent
	return c
end

local function stroke(parent, thickness, color)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color or Color3.fromRGB(20, 10, 10)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function newGui(name, order)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = order
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

local function vignette(parent, color)
	local holder = frame(parent, { Name = "Vignette", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
	local specs = {
		{ UDim2.fromScale(1, 0.3), UDim2.fromScale(0, 0), 90 },
		{ UDim2.fromScale(1, 0.3), UDim2.fromScale(0, 0.7), -90 },
		{ UDim2.fromScale(0.22, 1), UDim2.fromScale(0, 0), 0 },
		{ UDim2.fromScale(0.22, 1), UDim2.fromScale(0.78, 0), 180 },
	}
	local edges = {}
	for _, spec in ipairs(specs) do
		local f = frame(holder, { BackgroundColor3 = color, Size = spec[1], Position = spec[2], BackgroundTransparency = 1 })
		local g = Instance.new("UIGradient")
		g.Rotation = spec[3]
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = f
		table.insert(edges, f)
	end
	return edges
end

-- Constrói a cara do boss (quadrada, estilo voxel) dentro de um quadro 1x1.
local function buildFace(parent, pal)
	local face = frame(parent, {
		Name = "Face",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.62, 0.62),
		BackgroundColor3 = pal.body,
		ZIndex = 5,
	})
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1
	ratio.Parent = face
	corner(face, 0.12)
	stroke(face, 6)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170))
	shade.Parent = face

	-- enfeite do topo por estilo (folhas, chifres, auréola)
	if pal.style == "golem" then
		local leaves = frame(face, { BackgroundColor3 = pal.accent, Size = UDim2.fromScale(1.12, 0.24), Position = UDim2.fromScale(-0.06, -0.14), ZIndex = 6 })
		corner(leaves, 0.4)
		stroke(leaves, 5)
	else
		for _, side in ipairs({ -1, 1 }) do
			local horn = frame(face, {
				BackgroundColor3 = pal.accent,
				AnchorPoint = Vector2.new(0.5, 1),
				Size = UDim2.fromScale(0.13, 0.3),
				Position = UDim2.fromScale(0.5 + side * 0.33, 0.06),
				Rotation = side * 22,
				ZIndex = 4,
			})
			corner(horn, 0.5)
			stroke(horn, 5)
		end
	end

	-- olhos: branco + pupila brilhante na cor do boss
	local pupils = {}
	for _, side in ipairs({ -1, 1 }) do
		local white = frame(face, {
			BackgroundColor3 = Color3.fromRGB(255, 255, 245),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(0.27, 0.24),
			Position = UDim2.fromScale(0.5 + side * 0.21, 0.38),
			ZIndex = 6,
		})
		corner(white, 0.5)
		stroke(white, 5)
		local pupil = frame(white, {
			BackgroundColor3 = pal.eye,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(0.48, 0.55),
			Position = UDim2.fromScale(0.5 - side * 0.08, 0.55),
			ZIndex = 7,
		})
		corner(pupil, 0.5)
		local glow = Instance.new("UIStroke")
		glow.Thickness = 6
		glow.Color = pal.eye
		glow.Transparency = 0.3
		glow.Parent = pupil
		local shine = frame(pupil, {
			BackgroundColor3 = Color3.new(1, 1, 1),
			Size = UDim2.fromScale(0.3, 0.3),
			Position = UDim2.fromScale(0.18, 0.15),
			ZIndex = 8,
		})
		corner(shine, 0.5)
		table.insert(pupils, pupil)
		-- sobrancelha brava
		local brow = frame(face, {
			BackgroundColor3 = pal.limb:Lerp(Color3.new(0, 0, 0), 0.55),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(0.32, 0.075),
			Position = UDim2.fromScale(0.5 + side * 0.2, 0.23),
			Rotation = side * 18,
			ZIndex = 8,
		})
		corner(brow, 0.4)
	end

	-- bocão aberto com dentes serrilhados
	local mouth = frame(face, {
		Name = "Mouth",
		BackgroundColor3 = Color3.fromRGB(60, 10, 20),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(0.7, 0.12),
		Position = UDim2.fromScale(0.5, 0.74),
		ZIndex = 6,
	})
	corner(mouth, 0.3)
	stroke(mouth, 5)
	local tongue = frame(mouth, {
		BackgroundColor3 = Color3.fromRGB(230, 80, 110),
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromScale(0.42, 0.35),
		Position = UDim2.fromScale(0.5, 1),
		ZIndex = 7,
	})
	corner(tongue, 0.5)
	local function teeth(text, anchorY, posY)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.AnchorPoint = Vector2.new(0.5, anchorY)
		t.Position = UDim2.fromScale(0.5, posY)
		t.Size = UDim2.fromScale(0.98, 0.42)
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.Text = text
		t.TextColor3 = Color3.fromRGB(255, 255, 240)
		t.ZIndex = 8
		t.Parent = mouth
		return t
	end
	teeth("▼▼▼▼▼▼▼", 0, -0.02)
	teeth("▲▲▲▲▲▲▲", 1, 1.02)

	return face, mouth, pupils
end

-- tremida da câmera (depois da câmera padrão atualizar)
local function shakeCamera(duration, strength)
	local name = "JumpscareShake"
	local start = os.clock()
	local base, shaken
	pcall(function()
		RunService:UnbindFromRenderStep(name)
		RunService:UnbindFromRenderStep(name .. "Undo")
	end)
	-- desfaz a tremida antes da câmera padrão calcular o quadro (senão a mira termina desviada).
	-- Prioridades -2/+2: por fora da tremida do AnimationController (-1/+1)
	RunService:BindToRenderStep(name .. "Undo", Enum.RenderPriority.Camera.Value - 2, function()
		local camera = workspace.CurrentCamera
		if shaken and camera and camera.CFrame == shaken then
			camera.CFrame = base
		end
		base, shaken = nil, nil
	end)
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 2, function()
		local camera = workspace.CurrentCamera
		local k = 1 - (os.clock() - start) / duration
		if k <= 0 or not camera then
			RunService:UnbindFromRenderStep(name)
			RunService:UnbindFromRenderStep(name .. "Undo")
			return
		end
		local s = strength * k
		base = camera.CFrame
		camera.CFrame = base
			* CFrame.Angles((math.random() - 0.5) * 0.04 * s, (math.random() - 0.5) * 0.04 * s, (math.random() - 0.5) * 0.06 * s)
		shaken = camera.CFrame
	end)
end

local function playBig(zoneIndex)
	busy = true
	local pal = palette(zoneIndex or 1)
	local gui = newGui("BossJumpscare", 50)

	local dark = frame(gui, { Name = "Dark", BackgroundColor3 = Color3.fromRGB(10, 0, 5), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	local edges = vignette(gui, Color3.fromRGB(230, 0, 0))
	local holder = frame(gui, {
		Name = "Holder",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 4,
	})
	local face, mouth, pupils = buildFace(holder, pal)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.08
	scale.Parent = holder
	holder.Rotation = -12

	local flash = frame(gui, { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20 })

	local label = Instance.new("TextLabel")
	label.Name = "Caught"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.86)
	label.Size = UDim2.fromScale(0.7, 0.18)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = "PEGO!"
	label.TextColor3 = Color3.fromRGB(255, 230, 60)
	label.TextTransparency = 1
	label.Rotation = -6
	label.ZIndex = 25
	label.Parent = gui
	local labelStroke = Instance.new("UIStroke")
	labelStroke.Thickness = 6
	labelStroke.Color = Color3.fromRGB(120, 0, 0)
	labelStroke.Transparency = 1
	labelStroke.Parent = label
	local labelScale = Instance.new("UIScale")
	labelScale.Scale = 3
	labelScale.Parent = label

	-- 0.00: escurece + vinheta vermelha + rugido
	tween(dark, 0.18, { BackgroundTransparency = 0.3 })
	for _, e in ipairs(edges) do
		tween(e, 0.25, { BackgroundTransparency = 0.05 })
	end
	sound("rbxasset://sounds/uuhhh.mp3", 6, 0.32)
	task.delay(0.05, sound, "rbxasset://sounds/uuhhh.mp3", 4, 0.22)
	sound("rbxasset://sounds/swordslash.wav", 2.5, 0.4)

	-- a cara vem de longe e cresce até encher a tela
	local startTime = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - startTime
		-- tremida da cara (mais forte quando está grande)
		local amp = (t < 0.55) and t * 18 or math.max(0, 10 - (t - 0.55) * 6)
		holder.Position = UDim2.new(0.5, (math.random() - 0.5) * amp * 2, 0.5, (math.random() - 0.5) * amp * 2)
		-- bocão "mastigando" e pupilas pulsando
		local chomp = 0.12 + math.abs(math.sin(t * 16)) * 0.1
		mouth.Size = UDim2.fromScale(0.7, chomp)
		local pulse = 0.48 + math.sin(t * 22) * 0.07
		for _, p in ipairs(pupils) do
			p.Size = UDim2.fromScale(pulse, pulse + 0.07)
		end
	end)
	tween(scale, 0.55, { Scale = 1.15 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	tween(holder, 0.55, { Rotation = 4 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	shakeCamera(1.4, 1)

	-- 0.55: impacto! flash branco -> vermelho, cara "bate" na tela
	task.wait(0.55)
	flash.BackgroundTransparency = 0
	tween(flash, 0.3, { BackgroundTransparency = 1, BackgroundColor3 = Color3.fromRGB(255, 30, 30) })
	tween(scale, 0.25, { Scale = 1.7 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	tween(holder, 0.25, { Rotation = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	sound("rbxasset://sounds/action_jump_land.mp3", 4, 0.4)
	sound("rbxasset://sounds/swordlunge.wav", 2, 0.5)

	-- 0.75: "PEGO!"
	task.wait(0.2)
	tween(label, 0.15, { TextTransparency = 0 })
	tween(labelStroke, 0.15, { Transparency = 0 })
	tween(labelScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	tween(label, 0.3, { Rotation = 3 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

	-- 1.65: tudo some
	task.wait(0.9)
	local fade = 0.5
	tween(dark, fade, { BackgroundTransparency = 1 })
	for _, e in ipairs(edges) do
		tween(e, fade, { BackgroundTransparency = 1 })
	end
	tween(scale, fade, { Scale = 2.4 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(label, fade, { TextTransparency = 1 })
	tween(labelStroke, fade, { Transparency = 1 })
	local group = Instance.new("CanvasGroup")
	-- a cara some com transparência via CanvasGroup quando disponível
	local ok = pcall(function()
		group.BackgroundTransparency = 1
		group.Size = UDim2.fromScale(1, 1)
		group.ZIndex = 4
		group.Parent = gui
		holder.Parent = group
		tween(group, fade, { GroupTransparency = 1 })
	end)
	if not ok then
		group:Destroy()
		face.Visible = false
	end
	task.wait(fade)
	conn:Disconnect()
	gui:Destroy()
	busy = false
end

local function playSmall()
	busy = true
	local gui = newGui("BossKO", 40)
	local flash = frame(gui, { BackgroundColor3 = Color3.fromRGB(255, 20, 20), BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1) })
	local edges = vignette(gui, Color3.fromRGB(200, 0, 0))
	for _, e in ipairs(edges) do
		e.BackgroundTransparency = 0.1
	end
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.4)
	label.Size = UDim2.fromScale(0.7, 0.12)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = "O chefe te pegou!"
	label.TextColor3 = Color3.fromRGB(255, 235, 120)
	label.Parent = gui
	local s = Instance.new("UIStroke")
	s.Thickness = 4
	s.Color = Color3.fromRGB(110, 0, 0)
	s.Parent = label
	local sc = Instance.new("UIScale")
	sc.Scale = 1.6
	sc.Parent = label
	tween(sc, 0.3, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	tween(flash, 0.6, { BackgroundTransparency = 1 })
	sound("rbxasset://sounds/uuhhh.mp3", 2.5, 0.4)
	shakeCamera(0.4, 0.6)
	task.wait(1.1)
	for _, e in ipairs(edges) do
		tween(e, 0.5, { BackgroundTransparency = 1 })
	end
	tween(label, 0.5, { TextTransparency = 1 })
	tween(s, 0.5, { Transparency = 1 })
	task.wait(0.5)
	gui:Destroy()
	busy = false
end


----------------------------------------------------------------------
-- Susto 3D da aranha (fundo escuro): ela agarra o seu avatar com as patas da
-- frente, mastiga, vira para a tela e avança até as presas encherem a tela.
-- Usa uma cópia do modelo do boss num ViewportFrame; cada pata mexe sozinha.
----------------------------------------------------------------------
local function legGroup(name)
	local leg = string.match(name, "leg[LR]%d") -- fêmur (_A) e tíbia (_B) giram juntos no quadril
	if leg then
		return leg
	end
	if string.find(name, "armL", 1, true) then
		return "armL"
	end
	if string.find(name, "armR", 1, true) then
		return "armR"
	end
	return "body"
end

-- ponto da caixa (rel, size) mais perto de "c": serve de junta da pata
local function nearestOnBox(rel, size, c)
	local l = rel:PointToObjectSpace(c)
	local h = size / 2
	return rel * Vector3.new(math.clamp(l.X, -h.X, h.X), math.clamp(l.Y, -h.Y, h.Y), math.clamp(l.Z, -h.Z, h.Z))
end

local function ease(a)
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function duckSounds()
	local saved = {}
	for _, root in ipairs({ workspace, SoundService }) do
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("Sound") and d.IsPlaying and d.Volume > 0 then
				saved[d] = d.Volume
				d.Volume = 0
			end
		end
	end
	return function()
		for snd, vol in pairs(saved) do
			if snd.Parent then
				snd.Volume = vol
			end
		end
	end
end

local function playSpider(zoneIndex, short)
	local folder = workspace:FindFirstChild("Bosses")
	local bossModel = folder and folder:FindFirstChild("Boss_" .. tostring(zoneIndex))
	local visual = bossModel and bossModel:FindFirstChild("Visual")
	local rootPos = bossModel and bossModel:GetAttribute("GrabRoot")
	local look = bossModel and bossModel:GetAttribute("GrabLook")
	if not visual or typeof(rootPos) ~= "Vector3" or typeof(look) ~= "Vector3" then
		return false
	end
	busy = true
	-- silêncio antes: só uma batida abafada
	local restoreSounds = duckSounds()
	sound("rbxasset://sounds/action_jump_land.mp3", 1.2, 0.25)
	task.wait(0.3)
	local s = bossModel:GetAttribute("Scale") or 1
	local mouthRig = (Config and Config.SpiderRig and Config.SpiderRig.mouth) or Vector3.new(0, 5.6, -6.8)
	local M = mouthRig * s
	local base = CFrame.lookAt(rootPos, rootPos + look)

	local gui = newGui("BossJumpscare", 50)
	local bg = frame(gui, { Name = "Dark", BackgroundColor3 = Color3.fromRGB(4, 0, 9), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	local vp = Instance.new("ViewportFrame")
	-- 1,15x maior que a tela: a tremida não mostra a borda
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.Position = UDim2.fromScale(0.5, 0.5)
	vp.Size = UDim2.fromScale(1.15, 1.15)
	vp.BackgroundTransparency = 1
	vp.ImageTransparency = 0
	vp.Ambient = Color3.fromRGB(70, 45, 95)
	vp.LightColor = Color3.fromRGB(215, 180, 255)
	vp.LightDirection = Vector3.new(0.35, -1, 0.6)
	vp.ZIndex = 2
	vp.Parent = gui
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 48
	cam.Parent = vp
	vp.CurrentCamera = cam
	local edges = vignette(gui, Color3.fromRGB(120, 0, 160))
	local flash = frame(gui, { Name = "Flash", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20 })

	-- cópia da aranha no espaço do corpo (frente = -Z, chão em y = 0)
	local pieces = {}
	local holder = Instance.new("Model")
	holder.Parent = world
	for _, d in ipairs(visual:GetDescendants()) do
		if d:IsA("BasePart") then
			local c = d:Clone()
			for _, ch in ipairs(c:GetChildren()) do
				if ch:IsA("Constraint") or ch:IsA("WeldConstraint") or ch:IsA("JointInstance") or ch:IsA("Highlight") then
					ch:Destroy()
				end
			end
			c.Anchored = true
			c.Parent = holder
			table.insert(pieces, { part = c, rel = base:ToObjectSpace(d.CFrame), group = legGroup(d.Name), main = d.Name })
		end
	end
	-- junta de cada pata/presa: ponto da peça principal mais perto do centro do corpo
	local center = Vector3.new(0, 5.4 * s, -1.6 * s)
	local pivots = {}
	for _, pc in ipairs(pieces) do
		if pc.group ~= "body" and (pc.main == pc.group or pc.main == pc.group .. "_A") then
			pivots[pc.group] = nearestOnBox(pc.rel, pc.part.Size, center)
		end
	end
	for _, pc in ipairs(pieces) do
		pc.pivot = pivots[pc.group] or nearestOnBox(pc.rel, pc.part.Size, center)
	end

	-- cópia do avatar do jogador
	local avatar
	local character = player.Character
	if character and not short then
		local old = character.Archivable
		character.Archivable = true
		local ok, clone = pcall(function()
			return character:Clone()
		end)
		character.Archivable = old
		if ok and clone then
			avatar = clone
			for _, d in ipairs(avatar:GetDescendants()) do
				if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			avatar.Parent = world
		end
	end

	-- corte seco: tela preta, grito e flash no mesmo quadro
	bg.BackgroundTransparency = 0
	for _, e in ipairs(edges) do
		e.BackgroundTransparency = 0.25
	end
	do
		local id, custom = Config.SpiderSound("grito", "rbxasset://sounds/uuhhh.mp3")
		sound(id, custom and 4 or 6, custom and 1 or 0.3)
	end
	flash.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	flash.BackgroundTransparency = 0.2
	tween(flash, 0.15, { BackgroundTransparency = 1 })

	local label
	local start = os.clock() - (short and 0.85 or 0)
	local chomps = { 0.45, 0.6, 0.75 }
	local impact = false
	local camStart = Vector3.new(14 * s / 1.9, M.Y + 4, M.Z - 30 * s / 1.9)
	local camEnd = Vector3.new(0, M.Y + 0.5, M.Z - 8 * s / 1.9)
	local done = false
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		-- garra: patas da frente sobem e fecham; mastigar; avanço final
		local grab = ease(t / 0.45)
		local chomp = (t > 0.4 and t < 0.85) and math.abs(math.sin(t * 18)) or 0
		local open = ease((t - 0.85) / 0.3)
		local lunge = ease((t - 0.9) / 0.35) * 7 * s / 1.9
		local G = CFrame.new(0, math.sin(t * 9) * 0.15, -lunge) * CFrame.Angles(0.12 * open, 0, 0)
		for _, pc in ipairs(pieces) do
			local g = pc.group
			local rot = CFrame.identity
			if g ~= "body" then
				local p = pc.pivot
				local num = tonumber(string.sub(g, 5)) or 0
				local side = string.sub(g, 4, 4) == "L" and -1 or 1
				local out = Vector3.new(side, 0, 0)
				local axis = out:Cross(Vector3.new(0, 1, 0)) -- girar nele levanta a pata
				if num == 1 then
					rot = CFrame.fromAxisAngle(axis, grab * 1.0 * (1 - open) + open * 0.9 + math.sin(t * 11) * 0.05)
						* CFrame.fromAxisAngle(Vector3.new(0, 1, 0), side * (-grab * 0.5 * (1 - open) + open * 0.4))
				elseif num > 1 then
					rot = CFrame.fromAxisAngle(axis, math.sin(t * 13 + num) * 0.08 + open * 0.25 * (5 - num) / 3)
				else
					local bite = chomp * 0.45 + open * 0.7
					rot = CFrame.Angles(bite * 0.6, side * bite * 0.5, 0)
				end
				pc.part.CFrame = G * CFrame.new(p) * rot * CFrame.new(-p) * pc.rel
			else
				pc.part.CFrame = G * pc.rel
			end
		end
		-- avatar: puxado até a boca, se debatendo
		if avatar and avatar.Parent then
			local k = ease((t - 0.1) / 0.65)
			local pos = (M + Vector3.new(0, -1.5, -7)):Lerp(M + Vector3.new(0, 0, -1.5), k)
			local flail = CFrame.Angles(math.sin(t * 24) * 0.35, 0, math.cos(t * 19) * 0.35)
			avatar:PivotTo(G * CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1)) * flail)
			if t > 0.8 then
				avatar:Destroy()
				avatar = nil
				flash.BackgroundColor3 = Color3.fromRGB(160, 0, 40)
				flash.BackgroundTransparency = 0.3
				tween(flash, 0.3, { BackgroundTransparency = 1 })
				local id, custom = Config.SpiderSound("mordida", "rbxasset://sounds/action_jump_land.mp3")
				sound(id, custom and 4 or 4, custom and 0.8 or 0.35)
			end
		end
		for i, ct in ipairs(chomps) do
			if ct and t >= ct and not short then
				chomps[i] = false
				sound("rbxasset://sounds/swordslash.wav", 2.5, 0.35 + i * 0.05)
			end
		end
		-- câmera: de lado vendo a pegada, depois de frente bem perto
		local ck = ease((t - 0.8) / 0.45)
		local shake = (t > 0.9 and t < 1.8) and (0.15 + ck * 0.5) or 0.04
		local cp = camStart:Lerp(camEnd, ck)
		local target = M:Lerp(M + Vector3.new(0, -0.5, 0), ck)
		cam.CFrame = CFrame.lookAt(cp, target)
			* CFrame.Angles((math.random() - 0.5) * 0.04 * shake, (math.random() - 0.5) * 0.04 * shake, (math.random() - 0.5) * 0.06 * shake)
		cam.FieldOfView = 48 + ck * 22
		-- impacto: flash, rugido e "PEGO!"
		if t >= 1.25 and not impact then
			impact = true
			flash.BackgroundColor3 = Color3.new(1, 1, 1)
			flash.BackgroundTransparency = 0
			tween(flash, 0.35, { BackgroundTransparency = 1, BackgroundColor3 = Color3.fromRGB(255, 30, 30) })
			sound("rbxasset://sounds/uuhhh.mp3", 6, 0.25)
			sound("rbxasset://sounds/swordlunge.wav", 2.5, 0.45)
			shakeCamera(0.8, 1)
			label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Position = UDim2.fromScale(0.5, 0.86)
			label.Size = UDim2.fromScale(0.7, 0.16)
			label.Font = Enum.Font.FredokaOne
			label.TextScaled = true
			label.Text = "PEGO!"
			label.TextColor3 = Color3.fromRGB(235, 160, 255)
			label.ZIndex = 25
			label.Parent = gui
			local st = Instance.new("UIStroke")
			st.Thickness = 6
			st.Color = Color3.fromRGB(60, 0, 80)
			st.Parent = label
			local sc = Instance.new("UIScale")
			sc.Scale = 3
			sc.Parent = label
			tween(sc, 0.3, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		end
		if t >= 1.8 and not done then
			done = true
		end
	end)
	while not done do
		task.wait()
	end
	local fade = 0.45
	tween(bg, fade, { BackgroundTransparency = 1 })
	tween(vp, fade, { ImageTransparency = 1 })
	for _, e in ipairs(edges) do
		tween(e, fade, { BackgroundTransparency = 1 })
	end
	if label then
		tween(label, fade, { TextTransparency = 1 })
	end
	task.wait(fade)
	conn:Disconnect()
	gui:Destroy()
	restoreSounds()
	busy = false
	return true
end

-- roda uma sequência com segurança (se der erro, limpa a tela e libera)
local function run(fn, ...)
	if busy then
		return
	end
	local ok, err = pcall(fn, ...)
	if not ok then
		busy = false
		pcall(function()
			RunService:UnbindFromRenderStep("JumpscareShake")
			RunService:UnbindFromRenderStep("JumpscareShakeUndo")
		end)
		local pg = player:FindFirstChild("PlayerGui")
		for _, name in ipairs({ "BossJumpscare", "BossKO" }) do
			local g = pg and pg:FindFirstChild(name)
			if g then
				g:Destroy()
			end
		end
		warn("[Jumpscare] " .. tostring(err))
	end
end

function Jumpscare.Play(zoneIndex)
	run(playBig, zoneIndex)
end

function Jumpscare.Init()
	Remotes.Effect.OnClientEvent:Connect(function(kind, _position, amount)
		if (kind == "BossScare" or kind == "BossKO") and palette(amount).style == "aranha" then
			-- aranha: cena 3D (completa na 1ª vez, curta nas outras); sem modelo, usa a de desenho
			task.spawn(run, function()
				local ok = playSpider(amount, kind == "BossKO")
				if ok == false and not busy then
					if kind == "BossScare" then
						playBig(amount)
					else
						playSmall()
					end
				end
			end)
		elseif kind == "BossScare" then
			task.spawn(run, playBig, amount)
		elseif kind == "BossKO" then
			task.spawn(run, playSmall)
		end
	end)
end

return Jumpscare
