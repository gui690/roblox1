--!nocheck
-- Pequenos utilitários para montar interface por código.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PetModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PetModels"))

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
		Thickness = thickness or 3,
		Color = color or DARK,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Widgets.textStroke(thickness)
	return new("UIStroke", { Thickness = thickness or 2, Color = DARK })
end

function Widgets.gradient(top, bottom)
	return new("UIGradient", {
		Color = ColorSequence.new(top, bottom),
		Rotation = 90,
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
		if k ~= "StrokeThickness" then
			defaults[k] = v
		end
	end
	local label = new("TextLabel", defaults, { Widgets.textStroke(props.StrokeThickness or 2) })
	return label
end

-- Botão colorido no estilo "simulador": fundo com degradê, borda escura e texto contornado.
function Widgets.button(props)
	local color = props.Color or Color3.fromRGB(80, 200, 90)
	local button = new("TextButton", {
		Name = props.Name or "Button",
		Size = props.Size or UDim2.fromOffset(140, 48),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		BackgroundColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = true,
		Text = "",
		LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	}, {
		Widgets.corner(props.Radius or 12),
		Widgets.border(3),
		new("UIGradient", {
			Name = "Gradient",
			Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.25), color:Lerp(Color3.new(0, 0, 0), 0.15)),
			Rotation = 90,
		}),
	})
	Widgets.label({
		Name = "Label",
		Size = UDim2.new(1, -12, 1, -8),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Text = props.Text or "",
		Parent = button,
	})
	return button
end

function Widgets.setButtonColor(button, color)
	local g = button:FindFirstChild("Gradient")
	if g then
		g.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.25), color:Lerp(Color3.new(0, 0, 0), 0.15))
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
	local model = PetModels.Build(def)
	model.Parent = vf
	local camera = new("Camera", { FieldOfView = 40, Parent = vf })
	local s = def.size or 1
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
