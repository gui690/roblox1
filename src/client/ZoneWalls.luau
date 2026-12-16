--!nocheck
-- Paredes (só no cliente) em volta das zonas que o jogador ainda não comprou.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)

local ZoneWalls = {}

local folder
local walls = {} -- [zoneIndex] = Model

local HEIGHT = 16

local function build(index)
	local zone = Config.Zones[index]
	local model = Instance.new("Model")
	model.Name = "Lock" .. index
	local c = zone.center
	local sx, sz = zone.size.X, zone.size.Z
	local sides = {
		{ Vector3.new(sx, HEIGHT, 1), Vector3.new(0, HEIGHT / 2, sz / 2) },
		{ Vector3.new(sx, HEIGHT, 1), Vector3.new(0, HEIGHT / 2, -sz / 2) },
		{ Vector3.new(1, HEIGHT, sz), Vector3.new(sx / 2, HEIGHT / 2, 0) },
		{ Vector3.new(1, HEIGHT, sz), Vector3.new(-sx / 2, HEIGHT / 2, 0) },
	}
	for _, side in ipairs(sides) do
		local wall = Instance.new("Part")
		wall.Anchored = true
		wall.Size = side[1]
		wall.CFrame = CFrame.new(c + side[2])
		wall.Color = Color3.fromRGB(255, 80, 80)
		wall.Material = Enum.Material.ForceField
		wall.Transparency = 0.2
		wall.CastShadow = false
		wall.Parent = model
	end
	local center = Instance.new("Part")
	center.Anchored = true
	center.CanCollide = false
	center.Transparency = 1
	center.Size = Vector3.new(1, 1, 1)
	center.CFrame = CFrame.new(c + Vector3.new(0, HEIGHT + 4, sz / 2))
	center.Parent = model
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(320, 90)
	gui.MaxDistance = 250
	gui.LightInfluence = 0
	gui.Parent = center
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 230, 230)
	label.Text = ("🔒 %s\n$%s • compre na Loja"):format(zone.name, Format.Short(zone.price))
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Parent = label
	model.Parent = folder
	return model
end

function ZoneWalls.Update(zones)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ZoneLocks"
		folder.Parent = workspace
	end
	for index in ipairs(Config.Zones) do
		local unlocked = zones[tostring(index)] == true
		if unlocked and walls[index] then
			walls[index]:Destroy()
			walls[index] = nil
		elseif not unlocked and not walls[index] then
			walls[index] = build(index)
		end
	end
end

return ZoneWalls
