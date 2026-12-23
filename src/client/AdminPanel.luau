--!nocheck
-- Painel de ADM (só aparece para quem o servidor marcou com o atributo "Admin").
-- Vitrine com todas as criaturas e ovos, teleportes para zonas/bosses e atalhos de teste.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local PetModels = require(Shared.PetModels)
local EggModels = require(Shared.EggModels)

local player = Players.LocalPlayer
local AdminPanel = {}

local GALLERY_ORIGIN = Vector3.new(0, 900, 0)
local SPACING_X, SPACING_Z = 10, 16
local gallery, spinConn, returnCF

local function label3D(parent, text, color, height)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(160, 44)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	gui.Parent = parent
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.Parent = gui
	local s = Instance.new("UIStroke")
	s.Thickness = 2
	s.Parent = t
end

local function anchor(pos)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.Position = pos
	p.Parent = gallery
	return p
end

local function buildGallery()
	gallery = Instance.new("Folder")
	gallery.Name = "AdminGallery"
	local spinning = {}
	local maxCols = 0
	for z, egg in ipairs(Config.Eggs) do
		maxCols = math.max(maxCols, #(egg.pets or {}) + 1)
	end
	local floor = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(maxCols * SPACING_X + 20, 1, #Config.Eggs * SPACING_Z + 24)
	floor.Position = GALLERY_ORIGIN + Vector3.new((maxCols - 1) * SPACING_X / 2, -0.5, (#Config.Eggs - 1) * SPACING_Z / 2 + 6)
	floor.Color = Color3.fromRGB(60, 65, 90)
	floor.Material = Enum.Material.SmoothPlastic
	floor.Parent = gallery
	for z, egg in ipairs(Config.Eggs) do
		local rowZ = GALLERY_ORIGIN.Z + (z - 1) * SPACING_Z
		-- ovo da fase no começo da linha
		local okE, eggModel = pcall(EggModels.Build, z, { scale = 1 })
		if okE and eggModel then
			local pos = Vector3.new(GALLERY_ORIGIN.X, GALLERY_ORIGIN.Y + EggModels.GroundOffset(1), rowZ)
			eggModel:PivotTo(CFrame.new(pos))
			eggModel.Parent = gallery
			table.insert(spinning, { model = eggModel, pos = pos })
			label3D(anchor(pos), "🥚 " .. tostring(egg.name), Color3.fromRGB(255, 240, 180), 3.6)
		end
		for i, entry in ipairs(egg.pets or {}) do
			local def = Config.Pets[entry[1]]
			if def then
				local ok, model = pcall(PetModels.Build, def, {})
				if ok and model then
					local y = PetModels.GroundOffset and PetModels.GroundOffset(def) or 1.5
					local pos = Vector3.new(GALLERY_ORIGIN.X + i * SPACING_X, GALLERY_ORIGIN.Y + y, rowZ)
					model:PivotTo(CFrame.new(pos))
					model.Parent = gallery
					table.insert(spinning, { model = model, pos = pos })
					local rarity = Config.Rarities[def.rarity]
					label3D(anchor(pos), ("%s\n%s"):format(def.name, def.rarity), rarity and rarity.color or Color3.new(1, 1, 1), 2.6 * (def.size or 1) + 1)
				end
			end
		end
	end
	gallery.Parent = workspace
	spinConn = RunService.RenderStepped:Connect(function()
		local a = os.clock() * 0.8
		for _, s in ipairs(spinning) do
			s.model:PivotTo(CFrame.new(s.pos) * CFrame.Angles(0, a, 0))
		end
	end)
end

local function teleportLocal(cf)
	local character = player.Character
	if character then
		character:PivotTo(cf)
		local root = character:FindFirstChild("HumanoidRootPart")
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

local function toggleGallery(button)
	if gallery then
		if spinConn then
			spinConn:Disconnect()
			spinConn = nil
		end
		gallery:Destroy()
		gallery = nil
		if returnCF then
			teleportLocal(returnCF)
		end
		button.Text = "👁 Ver todas as criaturas"
		return
	end
	local character = player.Character
	returnCF = character and character:GetPivot() or nil
	buildGallery()
	teleportLocal(CFrame.lookAt(GALLERY_ORIGIN + Vector3.new(-8, 4, -10), GALLERY_ORIGIN + Vector3.new(20, 2, 20)))
	button.Text = "↩ Sair da vitrine"
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "AdminPanel"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	gui.Parent = player:WaitForChild("PlayerGui")

	local toggle = Instance.new("TextButton")
	toggle.Size = UDim2.fromOffset(70, 34)
	toggle.Position = UDim2.new(0, 8, 0.5, 120)
	toggle.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
	toggle.Font = Enum.Font.FredokaOne
	toggle.TextScaled = true
	toggle.TextColor3 = Color3.new(1, 1, 1)
	toggle.Text = "🛠 ADM"
	toggle.Parent = gui
	Instance.new("UICorner").Parent = toggle

	local panel = Instance.new("ScrollingFrame")
	panel.Size = UDim2.fromOffset(230, 330)
	panel.Position = UDim2.new(0, 84, 0.5, -60)
	panel.BackgroundColor3 = Color3.fromRGB(30, 32, 48)
	panel.BackgroundTransparency = 0.1
	panel.ScrollBarThickness = 6
	panel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	panel.CanvasSize = UDim2.new()
	panel.Visible = false
	panel.Parent = gui
	-- telas baixas (celular): a janela não passa da borda de baixo (os últimos botões sumiam)
	local function fit()
		panel.Size = UDim2.fromOffset(230, math.clamp(gui.AbsoluteSize.Y / 2 + 60 - 8, 120, 330))
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	Instance.new("UICorner").Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 5)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingLeft, pad.PaddingRight, pad.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 12), UDim.new(0, 6)
	pad.Parent = panel

	local order = 0
	local function button(text, color, onClick)
		order += 1
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, 0, 0, 32)
		b.LayoutOrder = order
		b.BackgroundColor3 = color
		b.Font = Enum.Font.FredokaOne
		b.TextScaled = true
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Text = text
		b.Parent = panel
		Instance.new("UICorner").Parent = b
		local s = Instance.new("UIStroke")
		s.Thickness = 1.5
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		s.Parent = b
		b.Activated:Connect(function()
			onClick(b)
		end)
		return b
	end
	local function action(cmd, arg)
		return function()
			task.spawn(function()
				Remotes.Action:InvokeServer("Admin", cmd, arg)
			end)
		end
	end

	local blue, green, red, purple = Color3.fromRGB(60, 120, 220), Color3.fromRGB(60, 170, 80), Color3.fromRGB(200, 70, 60), Color3.fromRGB(140, 80, 200)
	button("👁 Ver todas as criaturas", purple, toggleGallery)
	button("🐾 Ganhar todas as criaturas", green, action("pets"))
	button("🦴 Testar criaturas com ossos", green, action("bones"))
	button("💰 +$1T", green, action("money"))
	button("⚡ Força/Velocidade máx", green, action("stats"))
	for i, zone in ipairs(Config.Zones) do
		button(("👹 Boss %d (%s)"):format(i, tostring(zone.name)), red, action("boss", i))
	end
	for i, zone in ipairs(Config.Zones) do
		button(("🌍 Zona %d (%s)"):format(i, tostring(zone.name)), blue, action("tp", i))
	end
	button("🏠 Voltar à base", blue, action("home"))

	toggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
	end)
end

function AdminPanel.Init()
	local built = false
	local function check()
		if player:GetAttribute("Admin") and not built then
			built = true
			build()
		end
	end
	player:GetAttributeChangedSignal("Admin"):Connect(check)
	check()
end

return AdminPanel
