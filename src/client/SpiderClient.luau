--!nocheck
-- Marcha da aranha boss, calculada no CLIENTE (fica lisa a 60 fps).
-- O servidor só manda atributos no modelo do boss: Root (CFrame), Raise, Lean, Grab, Chomp,
-- State e Victim. Aqui cada pata (fêmur _A + tíbia _B) tem o pé plantado no chão e dá
-- passos em arco em tetrápode alternado (A = L1, R2, L3, R4; B = R1, L2, R3, L4).
-- Andar para frente, trás, lados e virar saem do mesmo sistema: os pontos de "casa" de cada
-- pé andam e giram com o corpo, e o pé que ficou longe demais dá um passo.
-- Também: trava os controles quando você é agarrado e mostra o "aperte para escapar" da teia.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer
local RIG = Config.SpiderRig
local UP = Vector3.new(0, 1, 0)

local SpiderClient = {}

local rigs = {} -- [model] = estado
-- As peças do Visual podem chegar aos poucos na replicação (quem entra no meio do jogo): só monta
-- depois de 0,5 s sem peça nova e remonta se chegar mais alguma.
local arrivals = {} -- [model] = { visual, at, dirty, conn }

local function watchArrivals(model, visual)
	local a = { visual = visual, at = os.clock(), dirty = true }
	a.conn = visual.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			a.at = os.clock()
			a.dirty = true
		end
	end)
	arrivals[model] = a
	return a
end
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
local groundReady = false

local function refreshGround()
	local list = {}
	local map = workspace:FindFirstChild("Map")
	if map then
		for _, d in ipairs(map:GetDescendants()) do
			if d:IsA("BasePart") and d.Name == "Ground" then
				table.insert(list, d)
			end
		end
	end
	rayParams.FilterDescendantsInstances = list
	groundReady = #list > 0
end

local function groundAt(p, fallbackY)
	if groundReady then
		local hit = workspace:Raycast(p + UP * 40, -UP * 120, rayParams)
		if hit then
			return hit.Position
		end
	end
	return Vector3.new(p.X, fallbackY, p.Z)
end

local function smooth(a)
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function alpha(rate, dt)
	return 1 - math.exp(-rate * dt)
end

-- IK de 2 ossos (lei dos cossenos), joelho para cima
local function solve(hip, foot, l1, l2, up)
	local d = foot - hip
	local dist = d.Magnitude
	local dh = dist > 1e-3 and d / dist or -up
	dist = math.clamp(dist, math.abs(l1 - l2) + 0.05, l1 + l2 - 0.05)
	local p = up - dh * up:Dot(dh)
	p = p.Magnitude > 1e-3 and p.Unit or Vector3.new(1, 0, 0)
	local cosA = math.clamp((l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist), -1, 1)
	local sinA = math.sqrt(1 - cosA * cosA)
	return hip + (dh * cosA + p * sinA) * l1, hip + dh * dist
end

local function build(model)
	local visual = model:FindFirstChild("Visual")
	local rest = model:GetAttribute("RestRoot")
	local s = model:GetAttribute("Scale")
	local root = model:GetAttribute("Root")
	if not visual or typeof(rest) ~= "CFrame" or not s or typeof(root) ~= "CFrame" then
		return nil
	end
	local st = { model = model, visual = visual, s = s, rest = rest, rests = {}, parts = {}, kinds = {}, cfs = {}, legs = {}, root = root, bob = 0, t = 0 }
	for name, L in pairs(RIG.legs) do
		local hip, knee, foot = L[1] * s, L[2] * s, L[3] * s
		st.legs[name] = {
			name = name,
			num = tonumber(string.sub(name, 5)),
			side = string.sub(name, 4, 4) == "L" and -1 or 1,
			hip = hip,
			foot = foot,
			l1 = (knee - hip).Magnitude,
			l2 = (foot - knee).Magnitude,
			fA = CFrame.lookAt(hip, knee, UP),
			fB = CFrame.lookAt(knee, foot, UP),
			group = RIG.group[name],
			reach = Vector3.new(foot.X - hip.X, 0, foot.Z - hip.Z).Magnitude,
		}
	end
	for _, d in ipairs(visual:GetDescendants()) do
		if d:IsA("BasePart") then
			local rel = rest:ToObjectSpace(d.CFrame)
			local leg, seg = string.match(d.Name, "(leg[LR]%d)_([AB])")
			local kind
			if leg and st.legs[leg] then
				local L = st.legs[leg]
				kind = { leg = L, seg = seg, rel = (seg == "A" and L.fA or L.fB):ToObjectSpace(rel) }
			elseif string.find(d.Name, "armL", 1, true) then
				kind = { fang = "armL", rel = rel }
			elseif string.find(d.Name, "armR", 1, true) then
				kind = { fang = "armR", rel = rel }
			else
				kind = { rel = rel }
			end
			table.insert(st.parts, d)
			table.insert(st.kinds, kind)
			table.insert(st.rests, rel)
			if not st.stepSounds and kind.fang == nil and kind.leg == nil then
				local id, custom = Config.SpiderSound("passo", nil)
				if custom then
					st.stepSounds = {}
					for _ = 1, 4 do
						local snd = Instance.new("Sound")
						snd.SoundId = id
						snd.Volume = 0.9
						snd.RollOffMinDistance = 12
						snd.RollOffMaxDistance = 110
						snd.Parent = d
						table.insert(st.stepSounds, snd)
					end
				end
			end
		end
	end
	-- pés começam plantados no lugar de repouso
	for _, L in pairs(st.legs) do
		L.planted = groundAt(root * L.foot, root.Y)
		L.stepping = false
		L.t = 0
	end
	st.prev = root.Position
	st.vel = Vector3.zero
	return st
end

-- volta as peças para o repouso do servidor e tira os sons criados aqui (antes de remontar)
local function undo(st)
	for i, part in ipairs(st.parts) do
		part.CFrame = st.rest * st.rests[i]
	end
	for _, snd in ipairs(st.stepSounds or {}) do
		snd:Destroy()
	end
end

local function update(st, dt)
	local model = st.model
	local s = st.s
	local target = model:GetAttribute("Root")
	if typeof(target) ~= "CFrame" then
		return
	end
	st.t += dt
	-- raiz suavizada (o servidor manda ~20 vezes por segundo)
	st.root = st.root:Lerp(target, alpha(14, dt))
	local root = st.root
	local vel = (root.Position - st.prev) / math.max(dt, 1e-3)
	st.prev = root.Position
	st.vel = st.vel:Lerp(Vector3.new(vel.X, 0, vel.Z), alpha(8, dt))
	local speed = st.vel.Magnitude
	local lv = root:VectorToObjectSpace(st.vel)

	local function attr(name)
		local v = model:GetAttribute(name)
		return type(v) == "number" and v or 0
	end
	st.raise = (st.raise or 0) + (attr("Raise") - (st.raise or 0)) * alpha(12, dt)
	st.lean = (st.lean or 0) + (attr("Lean") - (st.lean or 0)) * alpha(12, dt)
	st.grab = (st.grab or 0) + (attr("Grab") - (st.grab or 0)) * alpha(14, dt)
	local chomp = attr("Chomp")

	-- corpo: desce um pouco a cada pisada, balança, inclina para onde anda
	st.bob += (0 - st.bob) * alpha(9, dt)
	local sway = math.sin(st.t * 2.1) * 0.05 * s
	local tilt = CFrame.Angles(math.clamp(lv.Z * 0.004, -0.09, 0.09), 0, math.clamp(-lv.X * 0.004, -0.09, 0.09))
	local hinge = CFrame.new(RIG.hinge * s)
	local body = root * CFrame.new(0, st.bob + sway, 0) * hinge * CFrame.Angles(st.lean, 0, 0) * tilt * hinge:Inverse()
	local up = body.UpVector

	-- vítima agarrada (as patas da frente fecham nela)
	local victimPos
	local vid = model:GetAttribute("Victim")
	if vid then
		local vp = Players:GetPlayerByUserId(vid)
		local hrp = vp and vp.Character and vp.Character:FindFirstChild("HumanoidRootPart")
		victimPos = hrp and hrp.Position
	end

	-- passo: mais rápido quando corre
	local stepTime = math.clamp(0.26 - speed * 0.004, 0.13, 0.26)
	local stepping = { [0] = 0, [1] = 0 }
	for _, L in pairs(st.legs) do
		if L.stepping then
			stepping[L.group] += 1
		end
	end
	local airAmount = math.clamp(st.raise / 2.2, 0, 1)
	local footW = {}
	for _, L in pairs(st.legs) do
		local home = groundAt(body * L.foot, root.Y)
		local stepDist = 0.3 * L.reach
		if not L.stepping then
			local off = (L.planted - home).Magnitude
			local otherBusy = stepping[1 - L.group] > 0
			if off > stepDist and (not otherBusy or off > stepDist * 2.2) then
				-- pé previsto (para não ficar para trás) e limitado a 0,6x o alcance
				local lead = st.vel * (stepTime + 0.09)
				if lead.Magnitude > L.reach * 0.6 then
					lead = lead.Unit * L.reach * 0.6
				end
				L.from = L.planted
				L.to = groundAt(home + lead, root.Y)
				L.t = 0
				L.stepping = true
				stepping[L.group] += 1
			end
		end
		local foot
		if L.stepping then
			L.t += dt / stepTime
			local k = math.min(L.t, 1)
			foot = L.from:Lerp(L.to, smooth(k)) + up * (0.25 * L.reach * 0.55) * math.sin(math.pi * k)
			if L.t >= 1 then
				L.stepping = false
				L.planted = L.to
				st.bob -= 0.05 * s
				local snds = st.stepSounds
				local now = os.clock()
				if snds and now - (st.lastStep or 0) > 0.05 then
					st.lastStep = now
					st.stepIdx = (st.stepIdx or 0) % #snds + 1
					local snd = snds[st.stepIdx]
					snd.PlaybackSpeed = 0.85 + math.random() * 0.35
					snd:Play()
				end
				foot = L.planted
			end
		else
			foot = L.planted
		end
		-- patas da frente: sobem e abrem no aviso, fecham na vítima ao agarrar
		local lift = L.num == 1 and airAmount or (L.num == 2 and airAmount * 0.35 or 0)
		if lift > 0.01 then
			local air = body * Vector3.new(L.foot.X * 0.55, (RIG.hinge.Y + 4.5) * s, L.foot.Z - 3 * s)
			foot = foot:Lerp(air, lift)
		end
		if L.num == 1 and st.grab > 0.01 then
			local hold = victimPos and (victimPos + body.RightVector * L.side * 1.6)
				or (body * Vector3.new(L.side * 2.5 * s, RIG.mouth.Y * s, RIG.mouth.Z * s))
			foot = foot:Lerp(hold, st.grab)
		end
		footW[L] = foot
	end

	-- monta as CFrames: corpo, presas e cada segmento de pata
	local bite = math.clamp(st.raise / 3, 0, 1) * 0.5 + chomp * (0.35 + math.abs(math.sin(st.t * 18)) * 0.45)
	local solved = {}
	for i, part in ipairs(st.parts) do
		local kind = st.kinds[i]
		local cf
		if kind.leg then
			local L = kind.leg
			local sol = solved[L]
			if not sol then
				local hip = body * L.hip
				local knee, foot = solve(hip, footW[L], L.l1, L.l2, up)
				sol = { hip, knee, foot }
				solved[L] = sol
			end
			if kind.seg == "A" then
				cf = CFrame.lookAt(sol[1], sol[2], up) * kind.rel
			else
				cf = CFrame.lookAt(sol[2], sol[3], up) * kind.rel
			end
		elseif kind.fang then
			local j = RIG.fangs[kind.fang] * s
			local side = kind.fang == "armL" and -1 or 1
			cf = body * CFrame.new(j) * CFrame.Angles(bite * 0.6, side * bite * 0.5, 0) * CFrame.new(-j) * kind.rel
		else
			cf = body * kind.rel
		end
		st.cfs[i] = cf
	end
	workspace:BulkMoveTo(st.parts, st.cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

local function step(dt)
	dt = math.min(dt, 0.1)
	local folder = workspace:FindFirstChild("Bosses")
	if not folder then
		return
	end
	local cam = workspace.CurrentCamera
	for _, model in ipairs(folder:GetChildren()) do
		if model:IsA("Model") and model:GetAttribute("Style") == "aranha" then
			local st = rigs[model]
			local visual = model:FindFirstChild("Visual")
			if st and st.visual ~= visual then
				st = nil
				rigs[model] = nil
			end
			local a = arrivals[model]
			if visual and (not a or a.visual ~= visual) then
				if a then
					a.conn:Disconnect()
				end
				a = watchArrivals(model, visual)
			end
			if visual and a.dirty and os.clock() - a.at >= 0.5 then
				if not groundReady then
					refreshGround()
				end
				if st then
					undo(st)
				end
				st = build(model)
				rigs[model] = st
				a.dirty = st == nil
			end
			if st then
				local root = model:GetAttribute("Root")
				local near = not cam or typeof(root) ~= "CFrame" or (root.Position - cam.CFrame.Position).Magnitude < 800
				if near then
					local ok, err = pcall(update, st, dt)
					if not ok then
						warn("[SpiderClient] " .. tostring(err))
						rigs[model] = false
					end
				end
			end
		end
	end
	for model in pairs(rigs) do
		if not model.Parent then
			rigs[model] = nil
		end
	end
	for model, a in pairs(arrivals) do
		if not model.Parent then
			a.conn:Disconnect()
			arrivals[model] = nil
		end
	end
end

----------------------------------------------------------------------
-- Agarrado: controles travados. Na teia: "aperte para escapar".
----------------------------------------------------------------------
local controls
local function getControls()
	if controls == nil then
		local ok, result = pcall(function()
			local pm = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
			return pm:GetControls()
		end)
		controls = ok and result or false
	end
	return controls or nil
end

local function watchHeld()
	local held = player:GetAttribute("HeldBy") ~= nil
	local c = getControls()
	if not c then
		return
	end
	if held then
		c:Disable()
		-- reaplica: o PlayerModule religa ao trocar de foco ou de controle
		task.spawn(function()
			while player:GetAttribute("HeldBy") ~= nil do
				c:Disable()
				task.wait(0.25)
			end
			c:Enable()
		end)
	else
		c:Enable()
	end
end

local webGui, webLabel, webScale
local function buildWebGui()
	webGui = Instance.new("ScreenGui")
	webGui.Name = "SpiderWeb"
	webGui.ResetOnSpawn = false
	webGui.IgnoreGuiInset = true
	webGui.DisplayOrder = 30
	webGui.Enabled = false
	webGui.Parent = player:WaitForChild("PlayerGui")
	webLabel = Instance.new("TextLabel")
	webLabel.BackgroundTransparency = 1
	webLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	webLabel.Position = UDim2.fromScale(0.5, 0.7)
	webLabel.Size = UDim2.fromScale(0.8, 0.1)
	webLabel.Font = Enum.Font.FredokaOne
	webLabel.TextScaled = true
	webLabel.TextColor3 = Color3.fromRGB(245, 245, 255)
	webLabel.Parent = webGui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = Color3.fromRGB(60, 0, 90)
	stroke.Parent = webLabel
	webScale = Instance.new("UIScale")
	webScale.Parent = webLabel
end

local function refreshWeb()
	local left = player:GetAttribute("Webbed")
	webGui.Enabled = left ~= nil
	if left ~= nil then
		local how = UserInputService.TouchEnabled and "TOQUE na tela" or "Aperte ESPAÇO"
		webLabel.Text = ("🕸️ %s para escapar da teia! (%d)"):format(how, left)
	end
end

local function struggle()
	if player:GetAttribute("Webbed") == nil then
		return
	end
	Remotes.Boss:FireServer("struggle")
	webScale.Scale = 1.15
	task.delay(0.06, function()
		webScale.Scale = 1
	end)
end

function SpiderClient.Init()
	RunService.RenderStepped:Connect(step)
	player:GetAttributeChangedSignal("HeldBy"):Connect(watchHeld)
	buildWebGui()
	player:GetAttributeChangedSignal("Webbed"):Connect(refreshWeb)
	UserInputService.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA
			or t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
			struggle()
		end
	end)
end

return SpiderClient
