--!nocheck
-- Efeitos visuais locais: números de dano, crescimento do ovo, força, velocidade, nível,
-- árvores (golpe/queda) e moedas.
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Format = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Format"))
local AnimationController = require(script.Parent.AnimationController)
local TreeFx = require(script.Parent.TreeFx)

local Effects = {}

local function makeAnchor(position)
	local anchor = Instance.new("Part")
	anchor.Name = "FxAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(position)
	anchor.Parent = workspace
	return anchor
end

-- texto flutuante com "pop" de escala e arco aleatório
-- opts: size (px), rise, life, pop (escala inicial), hold (hit-stop em s), bounce (bool), spread
local function floatingText(position, text, color, opts)
	opts = opts or {}
	local spread = opts.spread or 1.5
	local start = position + Vector3.new(math.random(-10, 10) / 10 * spread * 0.5, 0, math.random(-10, 10) / 10 * spread * 0.5)
	local anchor = makeAnchor(start)

	local w = opts.size or 160
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(w, w * 0.32)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 150
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.Rotation = math.random(-8, 8)
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = opts.stroke or 2.5
	stroke.Color = color:Lerp(Color3.new(0, 0, 0), 0.75)
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Scale = opts.pop or 1.8
	scale.Parent = label

	local life = opts.life or 0.9
	local hold = opts.hold or 0.06
	local rise = opts.rise or 4
	-- arco: sobe e desliza para o lado
	local side = (math.random() < 0.5 and -1 or 1) * (0.6 + math.random() * 0.9) * spread
	local cam = workspace.CurrentCamera
	local rightVec = cam and cam.CFrame.RightVector or Vector3.new(1, 0, 0)

	-- pop-in (o "hit-stop": fica grande por um instante e encolhe com overshoot)
	task.delay(hold, function()
		if scale.Parent then
			TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end)

	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t >= life or not anchor.Parent then
			conn:Disconnect()
			anchor:Destroy()
			return
		end
		local a = t / life
		local y
		if opts.bounce then
			-- sobe rápido, quica uma vez e fica
			local b = math.abs(math.sin(math.min(a * 1.6, 1) * math.pi * 1.5)) * (1 - math.min(a * 1.6, 1) * 0.6)
			y = rise * (1 - (1 - math.min(a * 2, 1)) ^ 2) * 0.7 + b * rise * 0.3
		else
			y = rise * (1 - (1 - a) ^ 2)
		end
		local x = side * math.sin(a * math.pi * 0.5)
		anchor.CFrame = CFrame.new(start + Vector3.new(0, y, 0) + rightVec * x)
		local fadeA = math.clamp((a - 0.6) / 0.4, 0, 1)
		label.TextTransparency = fadeA
		stroke.Transparency = fadeA
	end)
end

-- explosãozinha de partículas temporária
local function burst(position, color, count)
	local anchor = makeAnchor(position)
	local att = Instance.new("Attachment")
	att.Parent = anchor
	local pe = Instance.new("ParticleEmitter")
	pe.Enabled = false
	pe.Color = ColorSequence.new(color, color:Lerp(Color3.new(1, 1, 1), 0.5))
	pe.LightEmission = 0.8
	pe.LightInfluence = 0
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.6) })
	pe.Lifetime = NumberRange.new(0.4, 0.8)
	pe.Speed = NumberRange.new(10, 18)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Acceleration = Vector3.new(0, -25, 0)
	pe.Drag = 3
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-200, 200)
	pe.Parent = att
	pe:Emit(count or 18)
	task.delay(1.2, function()
		anchor:Destroy()
	end)
end

local sounds = {}
local function play(name, id, volume, pitch)
	local s = sounds[name]
	if not s then
		s = Instance.new("Sound")
		s.Name = "Fx" .. name
		s.SoundId = id
		s.Volume = volume
		s.Parent = workspace
		sounds[name] = s
	end
	s.PlaybackSpeed = pitch or 1
	s:Play()
end

local function playCoin()
	play("Coin", "rbxasset://sounds/electronicpingshort.wav", 0.4)
end

function Effects.Handle(kind, position, amount, ui)
	if kind == "Damage" and position then
		floatingText(position, "-" .. Format.Short(amount), Color3.fromRGB(255, 240, 120), { pop = 2, hold = 0.07, size = 150 })
		AnimationController.HitFeedback(1)
	elseif kind == "Growth" and position then
		floatingText(position, "+" .. Format.Short(amount) .. " 🥚", Color3.fromRGB(140, 255, 140), { pop = 1.6, hold = 0.03, size = 170 })
		playCoin()
	elseif kind == "Strength" and position then
		floatingText(position, "+" .. Format.Short(amount) .. " 💪", Color3.fromRGB(255, 150, 30), {
			pop = 2.4,
			hold = 0.08,
			size = 230,
			rise = 5,
			life = 1.2,
			bounce = true,
			stroke = 3.5,
			spread = 1,
		})
		burst(position, Color3.fromRGB(255, 150, 30), 20)
		AnimationController.HitFeedback(0.7)
		play("Strength", "rbxasset://sounds/electronicpingshort.wav", 0.35, 0.7 + math.random() * 0.1)
	elseif kind == "TreeHit" and position then
		TreeFx.Hit(position, amount)
	elseif kind == "TreeFall" and position then
		TreeFx.Fall(position)
		-- tremida de câmera proporcional à distância do jogador local
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local d = (root.Position - position).Magnitude
			if d < 70 then
				AnimationController.HitFeedback(1.6 * (1 - d / 70) + 0.2)
			end
		end
	elseif kind == "Speed" and position then
		floatingText(position, "+" .. Format.Short(amount or 0) .. " ⚡", Color3.fromRGB(90, 235, 255), {
			pop = 2.1,
			hold = 0.06,
			size = 200,
			rise = 5,
			life = 1.1,
			stroke = 3,
			spread = 1.2,
		})
		local cam = workspace.CurrentCamera
		local wind = cam and -cam.CFrame.RightVector or nil
		TreeFx.WindLines(position, wind, 5, 2.5)
		play("Speed", "rbxasset://sounds/electronicpingshort.wav", 0.25, 1.25 + math.random() * 0.1)
	elseif kind == "LevelUp" and position then
		floatingText(position + Vector3.new(0, 2, 0), "NÍVEL " .. tostring(amount or "") .. "!", Color3.fromRGB(255, 215, 50), {
			pop = 3.2,
			hold = 0.15,
			size = 340,
			rise = 7,
			life = 2.2,
			bounce = true,
			stroke = 4.5,
			spread = 0.3,
		})
		burst(position, Color3.fromRGB(255, 215, 50), 40)
		TreeFx.Confetti(position, 45)
		AnimationController.HitFeedback(0.9)
		play("LevelUp", "rbxasset://sounds/electronicpingshort.wav", 0.6, 0.55)
		task.delay(0.12, play, "LevelUp2", "rbxasset://sounds/electronicpingshort.wav", 0.5, 0.82)
		task.delay(0.24, play, "LevelUp3", "rbxasset://sounds/electronicpingshort.wav", 0.5, 1.1)
	elseif kind == "Coins" then
		ui.CoinPopup(amount)
		playCoin()
	end
end

return Effects
