--!nocheck
-- Anima as criaturas do cercado no cliente: o servidor só diz de onde/para onde
-- cada uma anda (atributos WFrom/WTo/WT0/WDur). O jeito de se mexer de cada tipo
-- (trote, pulo, voo, rastejo...) está em PetMotion; aqui as peças são movidas.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Widgets = require(script.Parent:WaitForChild("Widgets"))
local PetMotion = require(script.Parent:WaitForChild("PetMotion"))
local Creatures = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Creatures"))

local PetAnimator = {}

local MAX_DIST = 140 -- além disso fica na posição de repouso
local HALF_DIST = 75 -- além disso anima quadro sim, quadro não
local SETTLE = 0.4 -- espera as peças do modelo terminarem de chegar

local states = {} -- [model] = { at = hora em que chegou } ou { rig = ..., root = ... }

-- criatura com ossos: as peças continuam juntas (a pele só segue os ossos se as juntas do
-- importador ficarem); o Root leva tudo e os ossos dobram por Bone.Transform
local function initRig(model, root, key, plan)
	local rootCF = root.CFrame
	local list = {}
	local mn, mx
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Bone") then
			table.insert(list, { bone = d, name = d.Name, parent = d.Parent:IsA("Bone") and d.Parent.Name or nil, cf = rootCF:ToObjectSpace(d.WorldCFrame) })
		elseif d:IsA("MeshPart") and d.Transparency < 1 then
			local cf, s = rootCF:ToObjectSpace(d.CFrame), d.Size / 2
			for i = 0, 7 do
				local p = cf * Vector3.new(i % 2 == 0 and s.X or -s.X, i % 4 < 2 and s.Y or -s.Y, i < 4 and s.Z or -s.Z)
				mn, mx = mn and mn:Min(p) or p, mx and mx:Max(p) or p
			end
		end
	end
	if #list == 0 or not mn then
		return nil
	end
	return PetMotion.BoneRig(list, key, plan, mn, mx)
end

local function init(model)
	local root = model.PrimaryPart
	if not root then
		return nil
	end
	local rootCF = root.CFrame
	if model:GetAttribute("Rigged") then
		local key = model:GetAttribute("PetKey")
		local spec = key and Creatures.ByKey[key]
		local rig = initRig(model, root, key, spec and spec.plan)
		if not rig then
			return nil
		end
		local look = rootCF.LookVector
		rig.yaw = math.atan2(-look.X, -look.Z)
		return { rig = rig, root = root, rest = rootCF.Position, h = rig.h, dt = 0, odd = false, bones = true }
	end
	local list = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and (d ~= root or d.Transparency < 1) then
			table.insert(list, {
				part = d,
				name = d.Name,
				cf = rootCF:ToObjectSpace(d.CFrame),
				size = d.Size,
				glow = d.Name == "Glow",
				ghost = d.Transparency >= 1,
			})
		end
	end
	if #list == 0 then
		return nil
	end
	-- solta as peças só aqui no cliente, para poder mexer cada uma
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("WeldConstraint") or d:IsA("JointInstance") then
			d:Destroy()
		end
	end
	for _, e in ipairs(list) do
		e.part.Anchored = true
	end
	local key = model:GetAttribute("PetKey")
	local spec = key and Creatures.ByKey[key]
	local rig = PetMotion.Rig(list, key, spec and spec.plan)
	local look = rootCF.LookVector
	rig.yaw = math.atan2(-look.X, -look.Z)
	return { rig = rig, root = root, rest = rootCF.Position, h = rig.h, moveRoot = root.Transparency >= 1, dt = 0, odd = false }
end

local function step(dt)
	local now = workspace:GetServerTimeNow()
	local cam = workspace.CurrentCamera
	local camCF = cam and cam.CFrame or CFrame.new()
	local parts, cfs = {}, {}
	for model, st in pairs(states) do
		if not model.Parent then
			states[model] = nil
			continue
		end
		if not st.rig then
			if os.clock() - st.at < SETTLE then
				continue
			end
			local s = init(model)
			if not s then
				st.at = os.clock()
				continue
			end
			states[model] = s
			st = s
			-- mutação arco-íris: quem ligava era o PetFollow, que está desativado no Main
			Widgets.trackRainbow(model)
		end
		local from, to = model:GetAttribute("WFrom"), model:GetAttribute("WTo")
		local t0, dur = model:GetAttribute("WT0"), model:GetAttribute("WDur")
		local walk
		if typeof(from) == "Vector3" and typeof(to) == "Vector3" and t0 and dur and dur > 0 then
			walk = { from = from, to = to, t0 = t0, dur = dur }
			st.rest = to
		end
		local rig = st.rig
		local rel = (rig.pos or st.rest) - camCF.Position
		local dist = rel.Magnitude
		local rootCF
		if dist > MAX_DIST then
			-- longe: o servidor já pôs o Root no destino; leva as peças junto, uma vez por passeio
			if st.placed == st.rest then
				continue
			end
			st.placed = st.rest
			rootCF = PetMotion.Rest(rig, st.rest)
		else
			st.placed = nil
			st.dt += dt
			-- atrás da câmera não precisa animar; mais longe, quadro sim, quadro não
			if dist > 25 + 2 * st.h and rel:Dot(camCF.LookVector) < 0 then
				continue
			end
			st.odd = not st.odd
			if dist > HALF_DIST + 2 * st.h and st.odd then
				continue
			end
			rootCF = PetMotion.Update(rig, now, math.min(st.dt, 0.1), walk, st.rest)
			st.dt = 0
		end
		if st.bones then
			st.root.CFrame = rootCF
			if not st.placed then
				for _, b in ipairs(rig.bones) do
					b.bone.Transform = b.transform
				end
			end
			continue
		end
		if st.moveRoot then
			table.insert(parts, st.root)
			table.insert(cfs, rootCF)
		end
		for _, e in ipairs(rig.parts) do
			table.insert(parts, e.part)
			table.insert(cfs, e.out)
			local size = e.outSize
			if size and size ~= e.lastSize then
				e.lastSize = size
				e.part.Size = size
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function PetAnimator.Init()
	local function add(model)
		if model:IsA("Model") and not states[model] then
			states[model] = { at = os.clock() }
		end
	end
	for _, m in ipairs(CollectionService:GetTagged("PenPet")) do
		add(m)
	end
	CollectionService:GetInstanceAddedSignal("PenPet"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("PenPet"):Connect(function(m)
		states[m] = nil
	end)
	RunService.RenderStepped:Connect(step)
end

return PetAnimator
