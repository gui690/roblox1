--!nocheck
-- Barra de itens própria (substitui a mochila padrão do Roblox):
-- cada item (machado, ovo, criatura) aparece com o próprio modelo 3D como ícone.
-- Clique ou teclas 1..9 / 0 para segurar e guardar.
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Hotbar = {}

local SLOT = 84
local MAX_SLOTS = 5 -- só 5 espaços; o resto fica na mochila (botão 🎒)
Hotbar.OnBag = nil -- função chamada pelo botão 🎒 (Main liga no painel de ovos/pets)
local KEYS = {
	[Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4, [Enum.KeyCode.Five] = 5, [Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7, [Enum.KeyCode.Eight] = 8, [Enum.KeyCode.Nine] = 9,
	[Enum.KeyCode.Zero] = 10,
}

local bar, list
local slots = {} -- tool -> { frame, order }
local ordered = {}
local nextOrder = 0
local pending = false
local bagButton

local function humanoid()
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

-- ordem: machado primeiro, depois ovos, depois criaturas (na ordem em que chegaram)
local function groupOf(tool)
	if tool.Name == "Machado" then
		return 0
	elseif tool:GetAttribute("EggId") then
		return 1
	elseif tool:GetAttribute("PetUid") then
		return 2
	end
	return 3
end

-- cópia visual da Tool para o ícone; a câmera é posicionada a partir da Handle
local function buildIcon(tool, vp)
	local model = Instance.new("Model")
	for _, c in ipairs(tool:GetChildren()) do
		if c:IsA("BasePart") or c:IsA("Model") then
			local ok, copy = pcall(function()
				return c:Clone()
			end)
			if ok and copy then
				copy.Parent = model
			end
		end
	end
	model.Parent = vp
	local handle = tool:FindFirstChild("Handle")
	local _, size = model:GetBoundingBox()
	local center = model:GetBoundingBox().Position
	local ref = handle and handle.CFrame.Rotation or CFrame.new()
	local dirLocal = tool.Name == "Machado" and Vector3.new(1, 0.25, 0.15) or Vector3.new(0.55, 0.35, -1)
	local dir = ref:VectorToWorldSpace(dirLocal.Unit)
	local radius = math.max(0.5, size.Magnitude / 2)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.CFrame = CFrame.lookAt(center + dir * (radius / math.tan(math.rad(20)) * 1.05), center, ref.UpVector)
	cam.Parent = vp
	vp.CurrentCamera = cam
end

local function shortName(tool)
	-- tira só o emoji seguido de espaço (sem comer a letra acentuada: "🐾 Água-viva")
	return (tool.Name:gsub("^[^%w%s]+%s+", ""))
end

local function makeSlot(tool)
	local frame = Instance.new("TextButton")
	frame.Name = "Slot"
	frame.Size = UDim2.fromOffset(SLOT, SLOT)
	frame.BackgroundColor3 = Color3.fromRGB(45, 50, 78)
	frame.BackgroundTransparency = 0.15
	frame.AutoButtonColor = true
	frame.Text = ""
	Instance.new("UICorner").Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Stroke"
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(90, 95, 130)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame

	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.new(1, -8, 1, -18)
	vp.Position = UDim2.fromOffset(4, 2)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(190, 190, 200)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-1, -1.5, -0.6)
	vp.Parent = frame
	pcall(buildIcon, tool, vp)

	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, -4, 0, 16)
	name.Position = UDim2.new(0, 2, 1, -17)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextColor3 = Color3.new(1, 1, 1)
	name.Text = shortName(tool)
	name.Parent = frame
	local ns = Instance.new("UIStroke")
	ns.Thickness = 1.5
	ns.Parent = name

	local key = Instance.new("TextLabel")
	key.Name = "Key"
	key.Size = UDim2.fromOffset(18, 18)
	key.Position = UDim2.fromOffset(4, 3)
	key.BackgroundTransparency = 1
	key.Font = Enum.Font.FredokaOne
	key.TextScaled = true
	key.TextColor3 = Color3.fromRGB(255, 230, 140)
	key.Text = ""
	key.ZIndex = 2
	key.Parent = frame
	local ks = Instance.new("UIStroke")
	ks.Thickness = 1.5
	ks.Parent = key

	frame.Activated:Connect(function()
		local h = humanoid()
		if not h then
			return
		end
		if tool.Parent == player.Character then
			h:UnequipTools()
		else
			h:EquipTool(tool)
		end
	end)
	frame.Parent = list
	return frame
end

local function refresh()
	pending = false
	local present = {}
	for _, container in ipairs({ player:FindFirstChildOfClass("Backpack"), player.Character }) do
		if container then
			for _, t in ipairs(container:GetChildren()) do
				-- pets ficam no painel Pets (só aparecem aqui quando estão na mão)
				if t:IsA("Tool") and (not t:GetAttribute("PetUid") or container == player.Character) then
					present[t] = true
				end
			end
		end
	end
	for tool, s in pairs(slots) do
		if not present[tool] then
			s.frame:Destroy()
			slots[tool] = nil
		end
	end
	for tool in pairs(present) do
		local s = slots[tool]
		if not s then
			nextOrder += 1
			s = { frame = makeSlot(tool), order = groupOf(tool) * 100000 + nextOrder }
			slots[tool] = s
		end
	end
	ordered = {}
	for tool, s in pairs(slots) do
		table.insert(ordered, tool)
	end
	table.sort(ordered, function(a, b)
		return slots[a].order < slots[b].order
	end)
	local hidden = math.max(0, #ordered - MAX_SLOTS)
	for i, tool in ipairs(ordered) do
		local s = slots[tool]
		s.frame.Visible = i <= MAX_SLOTS
		s.frame.LayoutOrder = i
		s.frame.Key.Text = i <= 10 and tostring(i % 10) or ""
		local held = tool.Parent == player.Character
		local stroke = s.frame.Stroke
		stroke.Color = held and Color3.fromRGB(255, 220, 80) or Color3.fromRGB(20, 20, 30)
		stroke.Thickness = held and 4 or 3
	end
	if bagButton then
		bagButton.LayoutOrder = 999
		bagButton.Count.Text = hidden > 0 and ("+" .. hidden) or ""
	end
	bar.Visible = true
	local w = (math.min(#ordered, MAX_SLOTS) + 1) * (SLOT + 6) + 10
	bar.Size = UDim2.fromOffset(math.max(w, SLOT + 16), SLOT + 14)
end

local function schedule()
	if not pending then
		pending = true
		task.defer(refresh)
	end
end

local function watch(container)
	if not container then
		return
	end
	container.ChildAdded:Connect(schedule)
	container.ChildRemoved:Connect(schedule)
	schedule()
end

function Hotbar.Init()
	task.spawn(function()
		for _ = 1, 20 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then
				break
			end
			task.wait(0.5)
		end
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name = "Hotbar"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	bar = Instance.new("ScrollingFrame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -8)
	bar.Size = UDim2.fromOffset(SLOT + 16, SLOT + 14)
	bar.BackgroundColor3 = Color3.fromRGB(20, 22, 34)
	bar.BackgroundTransparency = 0.35
	bar.ScrollingDirection = Enum.ScrollingDirection.X
	bar.ScrollBarThickness = 4
	bar.AutomaticCanvasSize = Enum.AutomaticSize.X
	bar.CanvasSize = UDim2.new()
	bar.Visible = false
	bar.Parent = gui
	Instance.new("UICorner").Parent = bar
	-- telas estreitas (celular): encolhe a barra cheia para não cobrir o botão de pular nem o dinheiro
	local barScale = Instance.new("UIScale")
	barScale.Parent = bar
	local function fit()
		local cam = workspace.CurrentCamera
		if cam then
			local full = (MAX_SLOTS + 1) * (SLOT + 6) + 10
			barScale.Scale = math.clamp((cam.ViewportSize.X - 260) / full, 0.55, 1)
		end
	end
	fit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	list = bar
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = bar
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 5), UDim.new(0, 5)
	pad.Parent = bar

	-- botão da mochila (abre ovos/pets)
	bagButton = Instance.new("TextButton")
	bagButton.Name = "Bag"
	bagButton.Size = UDim2.fromOffset(SLOT, SLOT)
	bagButton.BackgroundColor3 = Color3.fromRGB(200, 130, 60)
	bagButton.Font = Enum.Font.FredokaOne
	bagButton.TextScaled = true
	bagButton.Text = "🎒"
	bagButton.Parent = bar
	Instance.new("UICorner").Parent = bagButton
	local bs = Instance.new("UIStroke")
	bs.Thickness = 3
	bs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bs.Color = Color3.fromRGB(40, 25, 15)
	bs.Parent = bagButton
	local cnt = Instance.new("TextLabel")
	cnt.Name = "Count"
	cnt.Size = UDim2.new(1, -6, 0, 22)
	cnt.Position = UDim2.new(0, 3, 1, -24)
	cnt.BackgroundTransparency = 1
	cnt.Font = Enum.Font.FredokaOne
	cnt.TextScaled = true
	cnt.TextColor3 = Color3.new(1, 1, 1)
	cnt.TextXAlignment = Enum.TextXAlignment.Right
	cnt.Text = ""
	cnt.Parent = bagButton
	local cs = Instance.new("UIStroke")
	cs.Thickness = 2
	cs.Parent = cnt
	bagButton.Activated:Connect(function()
		if Hotbar.OnBag then
			Hotbar.OnBag()
		end
	end)

	watch(player:FindFirstChildOfClass("Backpack") or player:WaitForChild("Backpack", 10))
	player.ChildAdded:Connect(function(c)
		if c:IsA("Backpack") then
			watch(c)
		end
	end)
	local function onCharacter(c)
		watch(c)
	end
	if player.Character then
		onCharacter(player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local n = KEYS[input.KeyCode]
		local tool = n and n <= MAX_SLOTS and ordered[n]
		if tool and slots[tool] then
			local h = humanoid()
			if h then
				if tool.Parent == player.Character then
					h:UnequipTools()
				else
					h:EquipTool(tool)
				end
			end
		end
	end)
end

return Hotbar
