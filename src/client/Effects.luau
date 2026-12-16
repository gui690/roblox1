--!nocheck
-- Efeitos visuais locais: números de dano, crescimento do ovo e moedas.
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Format"))

local Effects = {}

local function floatingText(position, text, color)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(position + Vector3.new(math.random(-15, 15) / 10, 0, math.random(-15, 15) / 10))
	anchor.Parent = workspace
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(160, 50)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Parent = label
	TweenService:Create(anchor, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { CFrame = anchor.CFrame + Vector3.new(0, 4, 0) }):Play()
	local fade = TweenService:Create(label, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1 })
	fade:Play()
	TweenService:Create(stroke, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
	fade.Completed:Connect(function()
		anchor:Destroy()
	end)
end

local coinSound
local function playCoin()
	if not coinSound then
		coinSound = Instance.new("Sound")
		coinSound.SoundId = "rbxasset://sounds/electronicpingshort.wav"
		coinSound.Volume = 0.4
		coinSound.Parent = workspace
	end
	coinSound:Play()
end

function Effects.Handle(kind, position, amount, ui)
	if kind == "Damage" and position then
		floatingText(position, "-" .. Format.Short(amount), Color3.fromRGB(255, 240, 120))
	elseif kind == "Growth" and position then
		floatingText(position, "+" .. Format.Short(amount) .. " 🥚", Color3.fromRGB(140, 255, 140))
		playCoin()
	elseif kind == "Coins" then
		ui.CoinPopup(amount)
		playCoin()
	end
end

return Effects
