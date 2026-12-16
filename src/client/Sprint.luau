--!nocheck
-- Correr segurando Shift (no celular: botão "Correr"). Usa fôlego que gasta enquanto corre
-- e recarrega parado/andando, para os bosses continuarem sendo um desafio.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer

local Sprint = {}

local WALK_SPEED = 16
local RUN_SPEED = 26
local MAX_STAMINA = 4 -- segundos de corrida contínua
local REGEN_PER_SEC = 1 -- recarga por segundo
local REGEN_DELAY = 0.8 -- espera após parar de correr
local FOV_RUN = 80

local wantRun = false
local stamina = MAX_STAMINA
local lastRun = 0
local baseFov = nil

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

		-- só mexe na velocidade se nenhum outro sistema mudou o valor base
		local target = running and RUN_SPEED or WALK_SPEED
		if hum.WalkSpeed == WALK_SPEED or hum.WalkSpeed == RUN_SPEED or (hum.WalkSpeed > WALK_SPEED and hum.WalkSpeed < RUN_SPEED) then
			hum.WalkSpeed = hum.WalkSpeed + (target - hum.WalkSpeed) * math.min(1, dt * 10)
			if math.abs(hum.WalkSpeed - target) < 0.2 then
				hum.WalkSpeed = target
			end
		end

		if camera and baseFov then
			local fovTarget = running and FOV_RUN or baseFov
			camera.FieldOfView = camera.FieldOfView + (fovTarget - camera.FieldOfView) * math.min(1, dt * 6)
		end

		local ratio = stamina / MAX_STAMINA
		fill.Size = UDim2.fromScale(ratio, 1)
		fill.BackgroundColor3 = ratio < 0.25 and Color3.fromRGB(255, 90, 90) or Color3.fromRGB(90, 220, 255)
		frame.Visible = ratio < 0.999
	end)
end

return Sprint
