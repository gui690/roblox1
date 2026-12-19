--!nocheck
-- Balões multiplicadores (desenho e clique). Quem sorteia e valida é o servidor (BoostService).
--   normais: círculo colorido com "x2/x3/x5"
--   vip (gamepass): arco-íris girando, brilho e estrelinhas, "x10/x25/x50"
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local player = Players.LocalPlayer
local Boosts = {}

local COLORS = {
	[2] = Color3.fromRGB(70, 200, 90),
	[3] = Color3.fromRGB(60, 150, 255),
	[5] = Color3.fromRGB(230, 60, 60),
}
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 60)),
	ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 190, 40)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(90, 240, 80)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(60, 200, 255)),
	ColorSequenceKeypoint.new(0.8, Color3.fromRGB(170, 80, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 60, 160)),
})
local NAMES = { Strength = "Força", Speed = "Velocidade" }
local ICONS = { Strength = "💪", Speed = "⚡" }

local bubbles = {} -- [id] = { part, gui, base, t0, vip, grad }
local folder

local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = r or UDim.new(1, 0)
	c.Parent = parent
end

local function popSound(pitch)
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	s.Volume = 0.6
	s.PlaybackSpeed = pitch
	s.Parent = workspace.CurrentCamera
	s:Play()
	game:GetService("Debris"):AddItem(s, 2)
end

local function remove(id, popped)
	local b = bubbles[id]
	if not b then
		return
	end
	bubbles[id] = nil
	local scale = b.gui:FindFirstChildWhichIsA("UIScale", true)
	if scale then
		TweenService:Create(scale, TweenInfo.new(popped and 0.18 or 0.4), { Scale = popped and 1.6 or 0 }):Play()
	end
	for _, d in ipairs(b.gui:GetDescendants()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			TweenService:Create(d, TweenInfo.new(0.25), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
		elseif d:IsA("Frame") then
			TweenService:Create(d, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
		end
	end
	task.delay(0.45, function()
		b.gui:Destroy()
		b.part:Destroy()
	end)
end

local function spawnBubble(id, pos, mult, kind, vip, life)
	local part = Instance.new("Part")
	part.Name = "BoostBubble"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.Position = pos
	part.Parent = folder
	local gui = Instance.new("BillboardGui")
	gui.Name = "BoostBubble"
	gui.Adornee = part
	gui.Size = UDim2.fromScale(vip and 4.4 or 3.4, vip and 4.4 or 3.4)
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	gui.Active = true
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundColor3 = vip and Color3.new(1, 1, 1) or (COLORS[mult] or COLORS[5])
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.Parent = gui
	corner(btn)
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = btn
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = vip and 5 or 4
	stroke.Color = vip and Color3.new(1, 1, 1) or Color3.fromRGB(30, 20, 20)
	stroke.Parent = btn
	-- brilho de cima (bolha)
	local shine = Instance.new("Frame")
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.55
	shine.Size = UDim2.fromScale(0.34, 0.2)
	shine.Position = UDim2.fromScale(0.18, 0.12)
	shine.Rotation = -25
	shine.Parent = btn
	corner(shine)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.9, 0.5)
	label.Position = UDim2.fromScale(0.05, 0.22)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = "x" .. mult
	label.Parent = btn
	local ls = Instance.new("UIStroke")
	ls.Thickness = 2.5
	ls.Color = Color3.fromRGB(25, 15, 15)
	ls.Parent = label
	local sub = Instance.new("TextLabel")
	sub.BackgroundTransparency = 1
	sub.Size = UDim2.fromScale(0.8, 0.2)
	sub.Position = UDim2.fromScale(0.1, 0.7)
	sub.Font = Enum.Font.FredokaOne
	sub.TextScaled = true
	sub.TextColor3 = Color3.new(1, 1, 1)
	sub.Text = ICONS[kind] or ""
	sub.Parent = btn
	local grad
	if vip then
		grad = Instance.new("UIGradient")
		grad.Color = RAINBOW
		grad.Parent = btn
		local sg = Instance.new("UIGradient")
		sg.Color = RAINBOW
		sg.Parent = stroke
		local tag = Instance.new("TextLabel")
		tag.BackgroundTransparency = 1
		tag.Size = UDim2.fromScale(1.2, 0.26)
		tag.Position = UDim2.fromScale(-0.1, -0.3)
		tag.Font = Enum.Font.FredokaOne
		tag.TextScaled = true
		tag.TextColor3 = Color3.fromRGB(255, 230, 90)
		tag.Text = "✨ VIP ✨"
		tag.Parent = btn
		local ts = Instance.new("UIStroke")
		ts.Thickness = 2
		ts.Parent = tag
		-- partículas brilhantes em volta
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Color = RAINBOW
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new(0.6, 0)
		sparkle.Lifetime = NumberRange.new(0.6, 1)
		sparkle.Rate = 18
		sparkle.Speed = NumberRange.new(2, 4)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Parent = part
		local light = Instance.new("PointLight")
		light.Range = 12
		light.Brightness = 2
		light.Parent = part
	end
	btn.Activated:Connect(function()
		Remotes.Boost:FireServer("click", id)
	end)
	bubbles[id] = { part = part, gui = gui, base = pos, t0 = os.clock(), vip = vip, grad = grad, stroke = stroke, life = life, light = part:FindFirstChildOfClass("PointLight") }
	popSound(vip and 1.4 or 1.1)
end

-- barra com os multiplicadores ativos (em cima da hotbar)
local hud
local function buildHud()
	local sg = Instance.new("ScreenGui")
	sg.Name = "BoostHud"
	sg.ResetOnSpawn = false
	sg.Parent = player:WaitForChild("PlayerGui")
	hud = Instance.new("Frame")
	hud.BackgroundTransparency = 1
	hud.AnchorPoint = Vector2.new(0.5, 1)
	hud.Position = UDim2.new(0.5, 0, 1, -180)
	hud.Size = UDim2.fromOffset(420, 36)
	hud.Parent = sg
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 10)
	list.Parent = hud
	for _, kind in ipairs({ "Strength", "Speed" }) do
		local f = Instance.new("TextLabel")
		f.Name = kind
		f.Size = UDim2.fromOffset(200, 36)
		f.BackgroundColor3 = Color3.fromRGB(30, 25, 40)
		f.BackgroundTransparency = 0.15
		f.Font = Enum.Font.FredokaOne
		f.TextScaled = true
		f.TextColor3 = Color3.new(1, 1, 1)
		f.Visible = false
		f.Parent = hud
		corner(f, UDim.new(0, 10))
		local st = Instance.new("UIStroke")
		st.Thickness = 2.5
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Color = Color3.fromRGB(255, 210, 60)
		st.Parent = f
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4)
		pad.Parent = f
	end
end

function Boosts.Init()
	folder = Instance.new("Folder")
	folder.Name = "BoostBubbles"
	folder.Parent = workspace
	buildHud()
	Remotes.Boost.OnClientEvent:Connect(function(action, id, a, b, c, d, e)
		if action == "spawn" then
			spawnBubble(id, a, b, c, d, e)
		elseif action == "pop" then
			popSound(1.8)
			remove(id, true)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for id, b in pairs(bubbles) do
			local t = now - b.t0
			if t > b.life then
				remove(id, false)
			else
				b.part.Position = b.base + Vector3.new(0, math.sin(t * 2.2 + id) * 0.5, 0)
				if b.grad then
					b.grad.Rotation = (t * 120) % 360
					b.stroke:FindFirstChildOfClass("UIGradient").Rotation = (-t * 160) % 360
					if b.light then
						b.light.Color = Color3.fromHSV((t * 0.5) % 1, 0.8, 1)
					end
				end
			end
		end
		local server = workspace:GetServerTimeNow()
		for _, kind in ipairs({ "Strength", "Speed" }) do
			local f = hud and hud:FindFirstChild(kind)
			local mult = player:GetAttribute("Boost" .. kind)
			local ends = player:GetAttribute("Boost" .. kind .. "End")
			if f then
				local left = mult and ends and math.max(0, ends - server) or 0
				f.Visible = left > 0
				if left > 0 then
					f.Text = ("%s x%d %s  %ds"):format(ICONS[kind], mult, NAMES[kind], math.ceil(left))
				end
			end
		end
	end)
end

return Boosts
