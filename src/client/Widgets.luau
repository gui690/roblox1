--!nocheck
-- Pequenos utilitários para montar interface por código.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local PetModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PetModels"))
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local EggModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EggModels"))

local Widgets = {}

local DARK = Color3.fromRGB(25, 25, 35)
Widgets.DARK = DARK
Widgets.FONT = Enum.Font.FredokaOne

function Widgets.new(class, props, children)
	local inst = Instance.new(class)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then
			parent = v
		else
			inst[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end
local new = Widgets.new

function Widgets.corner(radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or 12) })
end

function Widgets.border(thickness, color)
	return new("UIStroke", {
		Thickness = thickness or 3.5,
		Color = color or DARK,
		LineJoinMode = Enum.LineJoinMode.Round,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Widgets.textStroke(thickness, color)
	return new("UIStroke", {
		Thickness = thickness or 2.5,
		Color = color or DARK,
		LineJoinMode = Enum.LineJoinMode.Round,
		Enabled = thickness ~= 0, -- 0 = sem contorno (emojis)
	})
end

function Widgets.gradient(top, bottom)
	return new("UIGradient", {
		Color = ColorSequence.new(top, bottom),
		Rotation = 90,
	})
end

-- Degradê "brilhante" do estilo simulador: claro em cima, escuro embaixo.
function Widgets.shade(color)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(Color3.new(1, 1, 1), 0.35)),
		ColorSequenceKeypoint.new(0.5, color),
		ColorSequenceKeypoint.new(1, color:Lerp(Color3.new(0, 0, 0), 0.25)),
	})
end

function Widgets.label(props)
	local defaults = {
		BackgroundTransparency = 1,
		Font = Widgets.FONT,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Text = "",
	}
	for k, v in pairs(props) do
		if k ~= "StrokeThickness" and k ~= "StrokeColor" then
			defaults[k] = v
		end
	end
	local label = new("TextLabel", defaults, { Widgets.textStroke(props.StrokeThickness or 2.5, props.StrokeColor) })
	return label
end

-- Efeito de "apertar": encolhe enquanto o botão está pressionado.
function Widgets.pressable(guiButton)
	local scale = guiButton:FindFirstChild("PressScale") or new("UIScale", { Name = "PressScale", Parent = guiButton })
	local function go(target)
		TweenService:Create(scale, TweenInfo.new(0.1, Enum.EasingStyle.Quad), { Scale = target }):Play()
	end
	guiButton.MouseButton1Down:Connect(function()
		go(0.9)
	end)
	guiButton.MouseButton1Up:Connect(function()
		go(1)
	end)
	guiButton.MouseLeave:Connect(function()
		go(1)
	end)
	return scale
end

-- Botão colorido no estilo "simulador": fundo com degradê, borda escura grossa,
-- brilho na metade de cima e texto branco contornado. props.Icon põe um emoji grande à esquerda.
function Widgets.button(props)
	local color = props.Color or Color3.fromRGB(80, 200, 90)
	local radius = props.Radius or 12
	local button = new("TextButton", {
		Name = props.Name or "Button",
		Size = props.Size or UDim2.fromOffset(140, 48),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = props.AutoButtonColor ~= false,
		Text = "",
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
		Rotation = props.Rotation or 0,
		Parent = props.Parent,
	}, {
		Widgets.corner(radius),
		Widgets.border(props.BorderThickness or 3.5),
		new("UIGradient", {
			Name = "Gradient",
			Color = Widgets.shade(color),
			Rotation = 90,
		}),
	})
	-- brilho
	new("Frame", {
		Name = "Shine",
		Size = UDim2.new(1, -8, 0.42, 0),
		Position = UDim2.fromOffset(4, 3),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.72,
		BorderSizePixel = 0,
		ZIndex = button.ZIndex,
		Parent = button,
	}, { Widgets.corner(math.max(4, radius - 3)) })
	local iconWidth = 0
	if props.Icon then
		-- ícone grande "saindo" da borda esquerda; o texto fica à direita dele
		local h = button.Size.Y.Offset
		iconWidth = math.floor(h * 0.95)
		Widgets.label({
			Name = "Icon",
			Size = UDim2.fromOffset(iconWidth + 6, math.floor(h * 1.1)),
			Position = UDim2.new(0, -8, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			Text = props.Icon,
			Rotation = -8,
			ZIndex = button.ZIndex + 1,
			StrokeThickness = 0,
			Parent = button,
		})
	end
	Widgets.label({
		Name = "Label",
		Size = UDim2.new(1, -(iconWidth + 14), 0.7, 0),
		Position = UDim2.new(0, iconWidth + 7, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Text = props.Text or "",
		ZIndex = button.ZIndex + 1,
		StrokeThickness = props.StrokeThickness or 3,
		Parent = button,
	})
	Widgets.pressable(button)
	return button
end

function Widgets.setButtonColor(button, color)
	local g = button:FindFirstChild("Gradient")
	if g then
		g.Color = Widgets.shade(color)
	end
end

-- "Etiqueta" colorida (não clicável) no mesmo estilo dos botões: degradê, borda grossa e brilho.
function Widgets.pill(props)
	local color = props.Color or Color3.fromRGB(150, 155, 170)
	local radius = props.Radius or 12
	local pill = new("Frame", {
		Name = props.Name or "Pill",
		Size = props.Size or UDim2.fromOffset(140, 44),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundColor3 = Color3.new(1, 1, 1),
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
		Parent = props.Parent,
	}, {
		Widgets.corner(radius),
		Widgets.border(props.BorderThickness or 3.5),
		new("UIGradient", { Name = "Gradient", Color = Widgets.shade(color), Rotation = 90 }),
	})
	new("Frame", {
		Name = "Shine",
		Size = UDim2.new(1, -8, 0.42, 0),
		Position = UDim2.fromOffset(4, 3),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.72,
		BorderSizePixel = 0,
		ZIndex = pill.ZIndex,
		Parent = pill,
	}, { Widgets.corner(math.max(4, radius - 3)) })
	Widgets.label({
		Name = "Label",
		Size = UDim2.new(1, -14, 0.66, 0),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Text = props.Text or "",
		ZIndex = pill.ZIndex + 1,
		StrokeThickness = props.StrokeThickness or 3,
		Parent = pill,
	})
	return pill
end

-- Barra de progresso "gordinha": fundo escuro, preenchimento com degradê e texto por cima.
-- Retorna o quadro e uma função set(ratio, texto, cor).
function Widgets.progressBar(props)
	local radius = props.Radius or 14
	local bar = new("Frame", {
		Name = props.Name or "ProgressBar",
		Size = props.Size or UDim2.fromOffset(300, 32),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundColor3 = Color3.fromRGB(45, 45, 70),
		Parent = props.Parent,
	}, { Widgets.corner(radius), Widgets.border(props.BorderThickness or 3.5) })
	local fill = new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = bar,
	}, { Widgets.corner(radius) })
	local gradient = new("UIGradient", { Color = Widgets.shade(props.Color or Color3.fromRGB(255, 150, 30)), Rotation = 90, Parent = fill })
	new("Frame", {
		Name = "Shine",
		Size = UDim2.new(1, -8, 0.38, 0),
		Position = UDim2.fromOffset(4, 3),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.75,
		BorderSizePixel = 0,
		Parent = fill,
	}, { Widgets.corner(math.max(4, radius - 4)) })
	local text = Widgets.label({
		Name = "Text",
		Size = UDim2.new(1, -16, 0.72, 0),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Text = "",
		ZIndex = 2,
		StrokeThickness = 2.5,
		Parent = bar,
	})
	local last = -1
	local function set(ratio, label, color)
		ratio = math.clamp(ratio or 0, 0, 1)
		-- abaixo de ~5% o canto arredondado deforma; esconde o preenchimento
		fill.Visible = ratio > 0.04
		if math.abs(ratio - last) > 0.001 then
			last = ratio
			TweenService:Create(fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(ratio, 1) }):Play()
		end
		if label then
			text.Text = label
		end
		if color then
			gradient.Color = Widgets.shade(color)
		end
	end
	return bar, set
end


----------------------------------------------------------------------
-- Mutações (cor: pet.m, tamanho: pet.s). Tudo com nil-guard na Config.
----------------------------------------------------------------------
local function findMut(list, key)
	if type(list) ~= "table" or key == nil or key == "" then
		return nil
	end
	for _, m in ipairs(list) do
		if type(m) == "table" and m.key == key then
			return m
		end
	end
	return nil
end

-- pet: {k, golden, m, s} (ou mutationInfo {m, s}). Dourado da fusão conta como "dourado".
function Widgets.mutationOf(pet)
	if type(pet) ~= "table" then
		return nil, nil
	end
	local cd
	if type(Config.PetColorMutation) == "function" then
		local ok, v = pcall(Config.PetColorMutation, pet)
		cd = ok and type(v) == "table" and v or nil
	else
		local m = pet.m
		if (m == nil or m == "") and (pet.golden == true or pet.g == true or pet.gold == true) then
			m = "dourado"
		end
		cd = findMut(Config.ColorMutations, m)
	end
	return cd, findMut(Config.SizeMutations, pet.s)
end

function Widgets.sizeScale(sizeKey)
	local sd = findMut(Config.SizeMutations, sizeKey)
	return sd and tonumber(sd.scale) or 1
end

local SIZE_ICON = { grande = "🐘", gigante = "🦣", enorme = "🦖", colossal = "🗿" }
local function mutColor(md, fallback)
	return (md and typeof(md.color) == "Color3") and md.color or fallback
end
-- Lista de etiquetas { {text, color}, ... } para cartões e chocar
function Widgets.mutationTags(pet)
	local cd, sd = Widgets.mutationOf(pet)
	local tags = {}
	if sd then
		table.insert(tags, { text = (sd.emoji or SIZE_ICON[sd.key] or "📏") .. " " .. string.upper(sd.name or sd.key), color = mutColor(sd, Color3.fromRGB(255, 170, 60)) })
	end
	if cd then
		local c = mutColor(cd, Color3.fromRGB(255, 220, 90))
		if cd.key == "arcoiris" then
			c = Color3.fromRGB(255, 120, 220)
		end
		table.insert(tags, { text = (cd.emoji or "✨") .. " " .. string.upper(cd.name or cd.key), color = c })
	end
	return tags
end

-- Multiplicador total das mutações (usa Config.PetMult se existir)
function Widgets.mutationMult(pet)
	if type(Config.PetMult) == "function" then
		local ok, v = pcall(Config.PetMult, pet)
		if ok and tonumber(v) then
			return tonumber(v)
		end
	end
	local cd, sd = Widgets.mutationOf(pet)
	return (cd and tonumber(cd.mult) or 1) * (sd and tonumber(sd.mult) or 1)
end

-- Nome exibido: "<Tamanho> <Cor> <Nome>"
function Widgets.petDisplayName(pet, def)
	if type(Config.PetDisplayName) == "function" then
		local ok, v = pcall(Config.PetDisplayName, pet, def)
		if ok and type(v) == "string" and v ~= "" then
			return v
		end
	end
	local cd, sd = Widgets.mutationOf(pet)
	local parts = {}
	if sd then
		table.insert(parts, sd.name or sd.key)
	end
	if cd then
		table.insert(parts, cd.name or cd.key)
	end
	table.insert(parts, def and def.name or "?")
	return table.concat(parts, " ")
end

-- opts para PetModels.Build a partir do pet
function Widgets.petOpts(pet)
	if type(pet) ~= "table" then
		return nil
	end
	local golden = pet.golden == true or pet.g == true or pet.gold == true
	if not golden and pet.m == nil and pet.s == nil then
		return nil
	end
	return { golden = golden, mutation = pet.m, size = pet.s }
end

-- Cor do arco-íris no tempo t
function Widgets.rainbowColor(t, offset)
	return Color3.fromHSV(((t or os.clock()) * 0.25 + (offset or 0)) % 1, 0.85, 1)
end

-- Anima (sem script por pet) as partes de modelos com atributo "Rainbow"
local rainbowModels = {} -- removidos no Destroying
local rainbowConn
function Widgets.trackRainbow(model)
	if not model or not model:GetAttribute("Rainbow") then
		return
	end
	local parts = {}
	local hasOffsets = false
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and tonumber(d:GetAttribute("RainbowOffset")) then
			hasOffsets = true
			break
		end
	end
	for _, d in ipairs(model:GetDescendants()) do
		if hasOffsets then
			local off = d:IsA("BasePart") and tonumber(d:GetAttribute("RainbowOffset"))
			if off then
				table.insert(parts, { d, off })
			end
		elseif d:IsA("BasePart") and d.Transparency < 1 and select(3, d.Color:ToHSV()) > 0.2 and not d:GetAttribute("NoTint") and not string.find(d.Name, "Eye") then
			table.insert(parts, { d, #parts * 0.07 })
		end
	end
	if rainbowModels[model] == nil then
		model.Destroying:Connect(function()
			rainbowModels[model] = nil
		end)
	end
	rainbowModels[model] = parts
	if not rainbowConn then
		rainbowConn = game:GetService("RunService").RenderStepped:Connect(function()
			local t = os.clock()
			for _, ps in pairs(rainbowModels) do
				for _, p in ipairs(ps) do
					p[1].Color = Widgets.rainbowColor(t, p[2])
				end
			end
		end)
	end
end

-- ViewportFrame mostrando um pet (ou um ovo).
function Widgets.petViewport(def, props)
	local vf = new("ViewportFrame", {
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 200),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -1, 1),
		Parent = props.Parent,
	})
	-- props.pet: {golden, m, s} (mutações); props.golden: legado (fusão)
	local opts = Widgets.petOpts(props.pet) or (props.golden and { golden = true } or nil)
	local model = PetModels.Build(def, opts)
	model.Parent = vf
	Widgets.trackRainbow(model)
	local camera = new("Camera", { FieldOfView = 40, Parent = vf })
	-- maiores aparecem um pouco maiores no cartão, mas sem sair do quadro
	local sc = opts and Widgets.sizeScale(opts.size) or 1
	local s = (def.size or 1) * (sc > 1 and sc ^ 0.8 or 1)
	local dist = 7.5 * s
	camera.CFrame = CFrame.lookAt(Vector3.new(dist * 0.45, dist * 0.3, -dist), Vector3.new(0, 0.2 * s, 0))
	vf.CurrentCamera = camera
	return vf, model
end

function Widgets.eggViewport(eggDef, props)
	local vf = new("ViewportFrame", {
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(210, 210, 210),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -1, 1),
		Parent = props.Parent,
	})
	-- ovo voxel da criatura (props.pet) ou do nível (props.level), se os modelos foram importados
	if props.pet or props.level then
		local ok, m = pcall(EggModels.Build, eggDef.zone or 1, { pet = props.pet, level = props.level, scale = 1.6 })
		if ok and m and m.PrimaryPart then
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("ParticleEmitter") or d:IsA("Light") then
					d:Destroy()
				end
			end
			m.Name = "Egg"
			m:PivotTo(CFrame.new())
			m.Parent = vf
			local camera = new("Camera", { FieldOfView = 40, Parent = vf })
			camera.CFrame = CFrame.lookAt(Vector3.new(0, 1, -11), Vector3.zero)
			vf.CurrentCamera = camera
			return vf, m
		end
	end
	local model = new("Model", { Name = "Egg", Parent = vf })
	local egg = new("Part", {
		Size = Vector3.new(4, 5, 4),
		CFrame = CFrame.new(),
		Color = eggDef.color,
		Material = eggDef.material,
		Anchored = true,
		Parent = model,
	}, { new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }) })
	for i = 1, 6 do
		local a = math.rad(i * 60)
		new("Part", {
			Size = Vector3.new(0.9, 0.9, 0.3),
			CFrame = CFrame.Angles(0, a, 0) * CFrame.new(0, (i % 2 == 0) and 0.8 or -0.6, -1.95),
			Color = eggDef.spots,
			Material = Enum.Material.Neon,
			Anchored = true,
			Parent = model,
		}, { new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }) })
	end
	model.PrimaryPart = egg
	local camera = new("Camera", { FieldOfView = 40, Parent = vf })
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 1, -11), Vector3.zero)
	vf.CurrentCamera = camera
	return vf, model
end

-- Faz um modelo girar devagar dentro do viewport enquanto ele existir.
function Widgets.spin(model, speed)
	local angle = 0
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		if not model.Parent then
			conn:Disconnect()
			return
		end
		angle += dt * (speed or 1.2)
		model:PivotTo(CFrame.Angles(0, angle, 0))
	end)
	return conn
end

return Widgets
