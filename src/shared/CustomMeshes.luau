--!strict
-- Modelos 3D importados no Studio que substituem os modelos feitos por código.
-- Pastas em ReplicatedStorage:
--   PetMeshes  (chave do pet, ex.: dragao_esmeralda)
--   EggMeshes  (ovo_floresta, ovo_neve, ovo_vulcao, ovo_cosmico)
--   TreeMeshes (arvore_fase1_floresta .. arvore_fase4_cosmica, ou arvore_z1..arvore_z4)
-- Get devolve um Model com uma peça invisível "Root" no centro da caixa envolvente,
-- já na altura pedida. weld = true solda as peças no Root (para mover tudo junto).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CustomMeshes = {}

function CustomMeshes.Find(folderName: string, names: { string }): Instance?
	local folder = ReplicatedStorage:FindFirstChild(folderName)
	if not folder then
		return nil
	end
	for _, name in ipairs(names) do
		local src = folder:FindFirstChild(name)
		if src and (src:IsA("Model") or src:IsA("BasePart")) then
			return src
		end
	end
	return nil
end

function CustomMeshes.Get(folderName: string, names: { string }, height: number, weld: boolean?): (Model?, BasePart?)
	local src = CustomMeshes.Find(folderName, names)
	if not src then
		return nil, nil
	end
	local clone = src:Clone()
	local parts = {}
	if clone:IsA("BasePart") then
		table.insert(parts, clone)
	else
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
	end
	if #parts == 0 then
		clone:Destroy()
		return nil, nil
	end
	local mn = Vector3.new(math.huge, math.huge, math.huge)
	local mx = -mn
	for _, p in ipairs(parts) do
		local cf, sz = p.CFrame, p.Size
		local ext = Vector3.new(
			0.5 * (math.abs(cf.XVector.X) * sz.X + math.abs(cf.YVector.X) * sz.Y + math.abs(cf.ZVector.X) * sz.Z),
			0.5 * (math.abs(cf.XVector.Y) * sz.X + math.abs(cf.YVector.Y) * sz.Y + math.abs(cf.ZVector.Y) * sz.Z),
			0.5 * (math.abs(cf.XVector.Z) * sz.X + math.abs(cf.YVector.Z) * sz.Y + math.abs(cf.ZVector.Z) * sz.Z)
		)
		mn = mn:Min(cf.Position - ext)
		mx = mx:Max(cf.Position + ext)
	end
	local model = Instance.new("Model")
	model.Name = src.Name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.CanCollide, root.CanQuery, root.CanTouch = false, false, false
	root.Anchored = true
	root.CFrame = CFrame.new((mn + mx) / 2)
	root.Parent = model
	for _, p in ipairs(parts) do
		p.Anchored = false
		p.CanCollide = false
		p.Massless = true
		p.Parent = model
		if weld then
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = root, p, p
		end
	end
	clone:Destroy()
	model.PrimaryPart = root
	local h = math.max(0.1, mx.Y - mn.Y)
	pcall(function()
		model:ScaleTo(height / h)
	end)
	model:SetAttribute("CustomMesh", true)
	return model, root
end

return CustomMeshes
