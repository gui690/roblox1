--!nocheck
-- Aviso (só no cliente) embaixo da faixa de cada portal do corredor:
--   🔒 Bloqueado          -> Força abaixo de Config.ZoneStrength[i] ou Velocidade abaixo de Config.ZoneSpeed[i]
--   ✔ Liberado            -> Força e Velocidade suficientes (igual ao servidor)
-- Não existem mais paredes bloqueando: as zonas liberam pela Força e pela Velocidade.
-- Os modelos ficam em workspace.ZoneLocks com o nome "Lock<i>" (bloqueada) ou
-- "Open<i>" (liberada).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)

local ZoneWalls = {}

local player = Players.LocalPlayer
local GATE_DEPTH = 10 -- igual ao MapBuilder
local STRIP_Y = 12.5 -- altura do aviso (a faixa do portal fica entre 15 e 30)

local LOCKED_BG = Color3.fromRGB(210, 45, 45)
local OPEN_BG = Color3.fromRGB(50, 185, 70)

local folder
local signs = {} -- [zoneIndex] = { model, strip, line, labels = {...}, subs = {...} }
local connected = false

local function required(index)
	local t = Config.ZoneStrength
	local v = type(t) == "table" and t[index] or 0
	if type(v) == "table" then
		v = v.strength or v.required or v[1]
	end
	return tonumber(v) or 0
end

local function strength()
	return tonumber(player:GetAttribute("Strength")) or 0
end

local function speed()
	return tonumber(player:GetAttribute("Speed")) or 0
end

local function deco(parent, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function build(index)
	local zone = Config.Zones[index]
	local gz = zone.center.Z + zone.size.Z / 2 + GATE_DEPTH / 2
	local cx, y = zone.center.X, zone.center.Y
	local model = Instance.new("Model")
	model.Name = "Lock" .. index

	local strip = deco(model, "StatusStrip", Vector3.new(22, 3, 0.5), CFrame.new(cx, y + STRIP_Y, gz), LOCKED_BG)
	for _, s in ipairs({ -1, 1 }) do
		deco(model, "Chain", Vector3.new(0.4, 0.6, 0.4), CFrame.new(cx + s * 9, y + STRIP_Y + 1.8, gz), Color3.fromRGB(70, 70, 75), Enum.Material.Metal)
	end
	-- linha brilhante no chão do portal
	local line = deco(model, "StatusLine", Vector3.new(zone.size.X - 22, 0.12, 1), CFrame.new(cx, y + 0.52, gz), LOCKED_BG, Enum.Material.Neon)

	local labels, subs, frames = {}, {}, {}
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 25
		gui.LightInfluence = 0
		gui.MaxDistance = 50
		gui.Parent = strip
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = LOCKED_BG
		frame.BorderSizePixel = 0
		frame.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 14)
		corner.Parent = frame
		local border = Instance.new("UIStroke")
		border.Thickness = 6
		border.Color = Color3.new(1, 1, 1)
		border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		border.Parent = frame
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0.04, 0.06)
		label.Size = UDim2.fromScale(0.92, 0.58)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Parent = frame
		local ls = Instance.new("UIStroke")
		ls.Thickness = 3
		ls.Color = Color3.fromRGB(30, 30, 30)
		ls.Parent = label
		local sub = Instance.new("TextLabel")
		sub.BackgroundTransparency = 1
		sub.Position = UDim2.fromScale(0.1, 0.64)
		sub.Size = UDim2.fromScale(0.8, 0.3)
		sub.Font = Enum.Font.FredokaOne
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromRGB(255, 230, 90)
		sub.Parent = frame
		local ss = Instance.new("UIStroke")
		ss.Thickness = 2
		ss.Color = Color3.fromRGB(30, 30, 30)
		ss.Parent = sub
		table.insert(labels, label)
		table.insert(subs, sub)
		table.insert(frames, frame)
	end

	model.Parent = folder
	return { model = model, strip = strip, line = line, labels = labels, subs = subs, frames = frames }
end

local function refresh()
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ZoneLocks"
		folder.Parent = workspace
	end
	local have, haveSpeed = strength(), speed()
	for index in ipairs(Config.Zones) do
		local sign = signs[index]
		if not sign then
			sign = build(index)
			signs[index] = sign
		end
		local need = required(index)
		local needSpeed = tonumber(Config.ZoneSpeed and Config.ZoneSpeed[index]) or 0
		local locked = have < need or haveSpeed < needSpeed
		local color = locked and LOCKED_BG or OPEN_BG
		sign.model.Name = (locked and "Lock" or "Open") .. index
		sign.strip.Color = color
		sign.line.Color = color
		sign.line.Transparency = locked and 0 or 0.4
		for i, label in ipairs(sign.labels) do
			sign.frames[i].BackgroundColor3 = color
			if locked then
				label.Text = "🔒 Bloqueado"
				if have < need then
					sign.subs[i].Text = ("💪 %s / %s"):format(Format.Short(math.floor(have)), Format.Short(need))
				else
					sign.subs[i].Text = ("⚡ %s / %s"):format(Format.Short(math.floor(haveSpeed)), Format.Short(needSpeed))
				end
				sign.subs[i].Visible = true
				label.Size = UDim2.fromScale(0.92, 0.58)
			else
				label.Text = "✔ Liberado"
				sign.subs[i].Visible = false
				label.Size = UDim2.fromScale(0.92, 0.88)
			end
		end
	end
end

-- Mantido para o Main.client (chamado com data.Zones a cada atualização).
function ZoneWalls.Update(_zones)
	if not connected then
		connected = true
		player:GetAttributeChangedSignal("Strength"):Connect(refresh)
		player:GetAttributeChangedSignal("Speed"):Connect(refresh)
	end
	refresh()
end

return ZoneWalls
