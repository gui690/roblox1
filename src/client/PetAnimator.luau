--!nocheck
-- Anima as criaturas do cercado no cliente: o servidor só diz de onde/para onde
-- cada uma anda (atributos WFrom/WTo/WT0/WDur); aqui ela caminha balançando o corpo,
-- mexendo as pernas, batendo as asas e abanando a cauda.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Widgets = require(script.Parent:WaitForChild("Widgets"))

local PetAnimator = {}

local LEGS = { Leg = true, Foot = true, Thigh = true, Paw = true, Hand = true, Arm = true, Flipper = true }
local WINGS = { Wing = true, WingTip = true, WingBone = true, Feather = true }
local TAILS = { Tail = true, TailTip = true, TailF = true, TailFin = true }
local MAX_DIST = 140

local states = {}

local function yawOf(v)
	return math.atan2(-v.X, -v.Z)
end

local function angleLerp(a, b, t)
	local d = (b - a + math.pi) % (math.pi * 2) - math.pi
	return a + d * t
end

local function init(model)
	local root = model.PrimaryPart
	if not root then
		return nil
	end
	local rootCF = root.CFrame
	local st = {
		model = model,
		root = root,
		yaw = yawOf(rootCF.LookVector),
		rest = rootCF.Position,
		h = model:GetExtentsSize().Y,
		phase = 0,
		seed = math.random() * 10,
		limbs = {},
		custom = model:GetAttribute("CustomMesh") == true,
	}
	local list = {}
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and part ~= root then
			local kind = (LEGS[part.Name] and "leg") or (WINGS[part.Name] and "wing") or (TAILS[part.Name] and "tail")
			if kind then
				table.insert(list, { part = part, kind = kind, off = rootCF:ToObjectSpace(part.CFrame) })
			end
		end
	end
	-- pivôs: asas giram perto do corpo, cauda gira na base
	local wingBase = {}
	local tailZ, tailY = nil, 0
	for _, l in ipairs(list) do
		local p = l.off.Position
		if l.kind == "wing" then
			local side = p.X >= 0 and 1 or -1
			local b = wingBase[side]
			if not b or math.abs(p.X) < math.abs(b.X) then
				wingBase[side] = p
			end
		elseif l.kind == "tail" and (not tailZ or p.Z < tailZ) then
			tailZ, tailY = p.Z, p.Y
		end
	end
	-- modelos do Blender (CustomMesh): cada membro é uma peça só, então gira
	-- pela ponta presa ao corpo (topo da perna, raiz da asa, base da cauda)
	local custom = model:GetAttribute("CustomMesh") == true
	local tailFront, tailFrontY = nil, 0
	for _, l in ipairs(list) do
		if l.kind == "tail" then
			local z = l.off.Position.Z - l.part.Size.Z / 2
			if not tailFront or z < tailFront then
				tailFront, tailFrontY = z, l.off.Position.Y
			end
		end
	end
	for _, l in ipairs(list) do
		local p = l.off.Position
		local half = l.part.Size / 2
		if custom and l.kind == "leg" then
			l.sign = (p.X >= 0) == (p.Z >= 0) and 1 or -1
			if l.part.Name == "Arm" then
				l.sign = p.X >= 0 and -1 or 1
			end
			l.pivot = Vector3.new(p.X, p.Y + half.Y * 0.8, p.Z)
		elseif custom and l.kind == "wing" then
			l.sign = p.X >= 0 and 1 or -1
			l.pivot = Vector3.new(p.X - l.sign * half.X * 0.9, p.Y, p.Z)
		elseif custom then
			l.pivot = Vector3.new(0, tailFrontY, tailFront or p.Z)
		elseif l.kind == "leg" then
			local diag = ((p.X >= 0) == (p.Z >= 0)) and 1 or -1
			if l.part.Name == "Arm" or l.part.Name == "Hand" then
				diag = p.X >= 0 and -1 or 1
			elseif math.abs(p.Z) < 0.15 then
				diag = p.X >= 0 and 1 or -1
			end
			l.sign = diag
			l.pivot = Vector3.new(p.X, 0, p.Z)
		elseif l.kind == "wing" then
			local side = p.X >= 0 and 1 or -1
			local b = wingBase[side]
			l.sign = side
			l.pivot = Vector3.new(b.X * 0.5, b.Y, b.Z)
		else
			l.pivot = Vector3.new(0, tailY, tailZ or p.Z)
		end
		-- solta da solda só aqui no cliente para poder mexer a peça
		for _, w in ipairs(l.part:GetChildren()) do
			if w:IsA("WeldConstraint") then
				w:Destroy()
			end
		end
		l.part.Anchored = true
		table.insert(st.limbs, l)
	end
	return st
end

local function step(dt)
	local now = workspace:GetServerTimeNow()
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	for model, st in pairs(states) do
		if not model.Parent then
			states[model] = nil
			continue
		end
		if st == true then
			local s = init(model)
			if not s then
				continue
			end
			states[model] = s
			st = s
			-- mutação arco-íris: quem ligava era o PetFollow, que está desativado no Main
			Widgets.trackRainbow(model)
		end
		local from, to = model:GetAttribute("WFrom"), model:GetAttribute("WTo")
		local t0, dur = model:GetAttribute("WT0"), model:GetAttribute("WDur")
		local pos, w = st.rest, 0
		if typeof(from) == "Vector3" and typeof(to) == "Vector3" and t0 and dur and dur > 0 then
			local a = (now - t0) / dur
			if a >= 0 and a < 1 then
				pos = from:Lerp(to, (1 - math.cos(math.pi * a)) / 2)
				w = math.min(1, math.sin(math.pi * a) * 1.8)
				local dir = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
				if dir.Magnitude > 0.1 then
					st.yaw = angleLerp(st.yaw, yawOf(dir), math.min(1, dt * 10))
				end
			else
				pos = a >= 1 and to or from
			end
			st.rest = pos
		end
		if (pos - camPos).Magnitude > MAX_DIST then
			-- longe não anima, mas o servidor já pôs o Root no destino: leva as pernas/asas junto
			-- (elas estão ancoradas aqui, sem solda), uma vez por passeio
			local goal = typeof(to) == "Vector3" and to or pos
			if st.placed == goal then
				continue
			end
			st.placed = goal
			pos, w = goal, 0
		else
			st.placed = nil
		end
		st.phase += dt * (3 + 11 * w)
		local h = st.h
		local sw = math.sin(st.phase)
		local bob = math.abs(sw) * 0.14 * h * w + math.sin(now * 2.2 + st.seed) * 0.025 * h
		local rootCF = CFrame.new(pos + Vector3.new(0, bob, 0)) * CFrame.Angles(0, st.yaw, 0) * CFrame.Angles(-0.06 * w, 0, sw * 0.1 * w)
		st.root.CFrame = rootCF
		local flap = math.sin(now * (4 + 10 * w) + st.seed) * (0.25 + 0.35 * w)
		local wag = math.sin(now * 5 + st.seed) * (0.25 + 0.15 * w)
		for _, l in ipairs(st.limbs) do
			local rot
			if l.kind == "leg" then
				rot = CFrame.Angles(sw * (st.custom and 0.45 or 0.6) * w * l.sign, 0, 0)
			elseif l.kind == "wing" then
				rot = CFrame.Angles(0, 0, flap * l.sign)
			else
				rot = CFrame.Angles(0, wag, 0)
			end
			l.part.CFrame = rootCF * CFrame.new(l.pivot) * rot * CFrame.new(-l.pivot) * l.off
		end
	end
end

function PetAnimator.Init()
	local function add(model)
		if model:IsA("Model") and not states[model] then
			states[model] = true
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
