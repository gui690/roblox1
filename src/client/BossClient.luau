--!nocheck
-- Avisos do boss no cliente: faixa vermelha piscando + vinheta vermelha nas bordas
-- enquanto o jogador está sendo perseguido, e o empurrão do pisão.
-- Tudo é guiado por atributos do jogador definidos pelo servidor:
--   ChasedBy (string ou nil), BossKnockDir (Vector3) e BossKnockAt (número).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local player = Players.LocalPlayer

local BossClient = {}

local gui, banner, bannerText, edges
local pulseConn
local shown = false

local function makeEdge(parent, size, position, rotation)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.fromRGB(255, 20, 20)
	f.Size = size
	f.Position = position
	f.Parent = parent
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = f
	return f
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "BossWarning"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- vinheta: 4 faixas com degradê (borda forte -> centro transparente)
	local vignette = Instance.new("Frame")
	vignette.Name = "Vignette"
	vignette.BackgroundTransparency = 1
	vignette.Size = UDim2.fromScale(1, 1)
	vignette.Parent = gui
	edges = {
		makeEdge(vignette, UDim2.fromScale(1, 0.22), UDim2.fromScale(0, 0), 90), -- topo
		makeEdge(vignette, UDim2.fromScale(1, 0.22), UDim2.fromScale(0, 0.78), -90), -- base
		makeEdge(vignette, UDim2.fromScale(0.16, 1), UDim2.fromScale(0, 0), 0), -- esquerda
		makeEdge(vignette, UDim2.fromScale(0.16, 1), UDim2.fromScale(0.84, 0), 180), -- direita
	}

	banner = Instance.new("Frame")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 70)
	banner.Size = UDim2.new(0.62, 0, 0, 64)
	banner.BackgroundColor3 = Color3.fromRGB(150, 0, 0)
	banner.BackgroundTransparency = 0.15
	banner.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = banner
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 220, 80)
	stroke.Thickness = 3
	stroke.Parent = banner
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(760, 64)
	sizeLimit.Parent = banner

	bannerText = Instance.new("TextLabel")
	bannerText.BackgroundTransparency = 1
	bannerText.Size = UDim2.new(1, -20, 1, -10)
	bannerText.Position = UDim2.fromOffset(10, 5)
	bannerText.Font = Enum.Font.FredokaOne
	bannerText.TextScaled = true
	bannerText.TextColor3 = Color3.new(1, 1, 1)
	bannerText.Parent = banner
	local textStroke = Instance.new("UIStroke")
	textStroke.Thickness = 2
	textStroke.Parent = bannerText
end

local function show(bossName)
	bannerText.Text = ("⚠️ O %s acordou! CORRA para fora da zona!"):format(bossName)
	if shown then
		return
	end
	shown = true
	gui.Enabled = true
	banner.Size = UDim2.new(0.75, 0, 0, 80)
	TweenService:Create(banner, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.new(0.62, 0, 0, 64),
	}):Play()
	local t = 0
	pulseConn = RunService.RenderStepped:Connect(function(dt)
		t += dt
		local pulse = (math.sin(t * 9) + 1) / 2 -- 0..1
		banner.BackgroundColor3 = Color3.fromRGB(120, 0, 0):Lerp(Color3.fromRGB(235, 25, 25), pulse)
		bannerText.TextColor3 = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 235, 120), pulse)
		local edgeAlpha = 0.25 + (1 - pulse) * 0.35
		for _, edge in ipairs(edges) do
			edge.BackgroundTransparency = edgeAlpha
		end
	end)
end

local function hide()
	if not shown then
		return
	end
	shown = false
	if pulseConn then
		pulseConn:Disconnect()
		pulseConn = nil
	end
	gui.Enabled = false
end

local function refresh()
	local bossName = player:GetAttribute("ChasedBy")
	if bossName then
		show(bossName)
	else
		hide()
	end
end

local function applyKnock()
	local knock = player:GetAttribute("BossKnockDir")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if typeof(knock) ~= "Vector3" or not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	root.AssemblyLinearVelocity = knock
	-- treme a câmera um pouquinho
	local camera = workspace.CurrentCamera
	if camera then
		task.spawn(function()
			for i = 1, 8 do
				local k = (8 - i) / 8
				humanoid.CameraOffset = Vector3.new((math.random() - 0.5) * k, (math.random() - 0.5) * k, 0)
				task.wait(0.03)
			end
			humanoid.CameraOffset = Vector3.zero
		end)
	end
end

-- o boss começou a preparar o golpe em mim: aviso rápido e bem visível
local warnToken = 0
local function attackWarning()
	if not gui then
		return
	end
	warnToken += 1
	local token = warnToken
	local bossName = player:GetAttribute("ChasedBy")
	gui.Enabled = true
	bannerText.Text = "⚠️ ELE VAI ATACAR! DESVIE!"
	banner.Size = UDim2.new(0.8, 0, 0, 86)
	TweenService:Create(banner, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.new(0.62, 0, 0, 64),
	}):Play()
	for _, edge in ipairs(edges) do
		edge.BackgroundTransparency = 0
	end
	task.delay(0.7, function()
		if token ~= warnToken then
			return
		end
		if shown and bossName and player:GetAttribute("ChasedBy") then
			bannerText.Text = ("⚠️ O %s acordou! CORRA para fora da zona!"):format(player:GetAttribute("ChasedBy"))
		elseif not shown then
			gui.Enabled = false
		end
	end)
end

function BossClient.Init()
	build()
	player:GetAttributeChangedSignal("ChasedBy"):Connect(refresh)
	player:GetAttributeChangedSignal("BossKnockAt"):Connect(applyKnock)
	Remotes.Effect.OnClientEvent:Connect(function(kind)
		if kind == "BossAttack" then
			attackWarning()
		end
	end)
	refresh()
end

return BossClient
