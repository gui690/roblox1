--!nocheck
-- Correr segurando Shift (no celular: botão "Correr"). Usa fôlego que gasta enquanto corre
-- e recarrega parado/andando, para os bosses continuarem sendo um desafio.
-- A velocidade de andar vem do atributo WalkBase do jogador (sobe com a esteira); correr =
-- WalkBase + Config.SprintBonus. O servidor reescreve humanoid.WalkSpeed = WalkBase quando
-- ela muda; aqui reaplicamos o nosso valor na hora (sem entrar em laço com o próprio evento).
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer

local Sprint = {}

local DEFAULT_WALK = 10 -- o personagem começa lento; a esteira aumenta
local DEFAULT_BONUS = 6
local MAX_STAMINA = 4 -- segundos de corrida contínua
local REGEN_PER_SEC = 1 -- recarga por segundo
local REGEN_DELAY = 0.8 -- espera após parar de correr
local FOV_RUN_BOOST = 6 -- graus a mais ao correr (+ um pouco conforme a velocidade)

local wantRun = false
local stamina = MAX_STAMINA
local lastRun = 0
local baseFov = nil

-- controle da WalkSpeed
local controlled = false -- false quando outro sistema pôs um valor fora da faixa (ex.: congelar)
local current = nil -- velocidade suavizada que queremos
local lastSet = nil -- último valor escrito por nós (para ignorar o próprio evento)
local speedConn = nil

local gui, fill, frame

local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name = "SprintUI"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(200, 16)
	frame.Position = UDim2.new(0.5, 0, 1, -150)
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
	frame.Visible = false
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(25, 25, 35)
	stroke.Parent = frame

	fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(90, 220, 255)
	fill.Parent = frame
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(1, 0)
	fc.Parent = fill

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0, 22)
	label.Position = UDim2.fromOffset(0, -24)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = "⚡ Fôlego"
	label.Parent = frame
	local ls = Instance.new("UIStroke")
	ls.Thickness = 2
	ls.Parent = label
end

local function humanoid()
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function walkBase()
	local v = player:GetAttribute("WalkBase")
	if typeof(v) == "number" and v > 0 then
		return v
	end
	return DEFAULT_WALK
end

local function sprintBonus()
	local v = tonumber(Config.SprintBonus)
	if v and v >= 0 then
		return v
	end
	return DEFAULT_BONUS
end

-- o valor está na faixa que este script controla (andar..correr, ou o que o servidor aplicou)?
local function inRange(hum, v)
	local b = walkBase()
	if v >= b - 0.5 and v <= b + sprintBonus() + 0.5 then
		return true
	end
	local applied = hum:GetAttribute("AppliedWalkBase")
	return typeof(applied) == "number" and math.abs(v - applied) < 0.01
end

local function apply(hum, v)
	lastSet = v
	if math.abs(hum.WalkSpeed - v) > 0.001 then
		hum.WalkSpeed = v
	end
end

-- alguém (servidor ou outro script) mudou a WalkSpeed
local function onSpeedChanged(hum)
	local v = hum.WalkSpeed
	if lastSet and math.abs(v - lastSet) < 0.001 then
		return -- fomos nós
	end
	if inRange(hum, v) then
		-- servidor reaplicou a base: mantém o nosso valor (ex.: correndo)
		if not controlled or not current then
			current = v
		end
		controlled = true
		apply(hum, current)
	else
		controlled = false
		lastSet = nil
	end
end

local function hookHumanoid(character)
	if speedConn then
		speedConn:Disconnect()
		speedConn = nil
	end
	controlled, current, lastSet = false, nil, nil
	local hum = character:WaitForChild("Humanoid", 10)
	if not hum or character ~= player.Character then
		return
	end
	speedConn = hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		onSpeedChanged(hum)
	end)
	onSpeedChanged(hum)
end

local function onAction(_, state)
	if state == Enum.UserInputState.Begin then
		wantRun = true
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		wantRun = false
	end
	return Enum.ContextActionResult.Pass
end

function Sprint.Init()
	buildGui()
	ContextActionService:BindAction("Correr", onAction, true, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonL3)
	ContextActionService:SetTitle("Correr", "Correr")
	ContextActionService:SetPosition("Correr", UDim2.new(1, -170, 1, -170))

	if player.Character then
		task.spawn(hookHumanoid, player.Character)
	end
	player.CharacterAdded:Connect(hookHumanoid)
	-- base nova (esteira/renascimento): se o valor atual ficou fora da faixa nova, reassume
	player:GetAttributeChangedSignal("WalkBase"):Connect(function()
		local hum = humanoid()
		if hum and not controlled and inRange(hum, hum.WalkSpeed) then
			controlled = true
			current = hum.WalkSpeed
		end
	end)

	RunService.RenderStepped:Connect(function(dt)
		local hum = humanoid()
		if not hum or hum.Health <= 0 then
			return
		end
		local camera = Workspace.CurrentCamera
		if camera and not baseFov then
			baseFov = camera.FieldOfView
		end
		local moving = hum.MoveDirection.Magnitude > 0.1
		local running = wantRun and moving and stamina > 0
		if running then
			stamina = math.max(0, stamina - dt)
			lastRun = os.clock()
			if stamina <= 0 then
				wantRun = false -- precisa soltar e apertar de novo
			end
		elseif os.clock() - lastRun > REGEN_DELAY then
			stamina = math.min(MAX_STAMINA, stamina + REGEN_PER_SEC * dt)
		end

		local base = walkBase()
		local runSpeed = base + sprintBonus()
		local target = running and runSpeed or base
		if not controlled and inRange(hum, hum.WalkSpeed) then
			controlled = true
			current = hum.WalkSpeed
		end
		-- só mexe na velocidade se nenhum outro sistema pôs um valor fora da faixa
		if controlled then
			current = current or hum.WalkSpeed
			current += (target - current) * math.min(1, dt * 10)
			if math.abs(current - target) < 0.2 then
				current = target
			end
			apply(hum, current)
		end

		if camera and baseFov then
			-- quanto mais rápido (vs. a corrida inicial), um pouco mais de FOV
			local startRun = (tonumber(Config.BaseWalkSpeed) or DEFAULT_WALK) + sprintBonus()
			local extra = math.clamp((runSpeed - startRun) * 0.35, 0, 9)
			local fovTarget = running and (baseFov + FOV_RUN_BOOST + extra) or baseFov
			camera.FieldOfView = camera.FieldOfView + (fovTarget - camera.FieldOfView) * math.min(1, dt * 6)
		end

		local ratio = stamina / MAX_STAMINA
		fill.Size = UDim2.fromScale(ratio, 1)
		fill.BackgroundColor3 = ratio < 0.25 and Color3.fromRGB(255, 90, 90) or Color3.fromRGB(90, 220, 255)
		frame.Visible = ratio < 0.999
	end)
end

return Sprint
