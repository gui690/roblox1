-- BeastClient: anima os ossos (Bones) do Dragão e da Serpente no cliente, como a aranha (SpiderClient).
-- O servidor só manda atributos no modelo do boss: Root (posição/direção no chão), State, Walk (0..1),
-- Fly (0..1, só dragão) e Fire (dragão soprando fogo). As peças ficam paradas no servidor.
--
-- Dragão (estudo de voo de animais grandes, morcegos e aves de rapina):
--   • bater de asas assimétrico: descida rápida e forte (~40% do ciclo), subida lenta com a asa meio dobrada;
--     a ponta da asa atrasa em relação ao ombro (onda que corre do ombro para a ponta);
--   • o corpo sobe na descida da asa e desce na subida; a cauda balança atrasada, como contrapeso;
--   • decolagem: batidas mais rápidas; pouso: asas abertas freando, pernas para a frente; no chão, asas dobradas;
--   • andar no chão: passo cruzado (pata da frente esquerda junto com a de trás direita);
--   • fogo: puxa o ar erguendo o pescoço, depois estica o pescoço, abre a boca e varre o fogo de um lado ao outro.
-- Serpente (estudo do rastejar das cobras):
--   • ondulação lateral: cada ponto do corpo passa pelos mesmos pontos que a cabeça passou (segue o rastro),
--     e o rastro faz um S; a onda nasce perto da cabeça e corre até a cauda;
--   • a naja ergue o terço da frente do corpo, com a cabeça na horizontal, e balança quando está alerta;
--   • parada, ela se enrola em espiral com a cabeça erguida no meio;
--   • bote: recolhe o pescoço em S (arma), dispara a cabeça para a frente e para baixo, e recolhe.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local BeastClient = {}

local UP = Vector3.new(0, 1, 0)
local rigs: { [Model]: any } = {}
-- As peças e os ossos do Visual podem chegar aos poucos na replicação (quem entra no meio do jogo):
-- só monta depois de 0,5 s sem novidade e remonta se chegar mais alguma coisa.
local arrivals: { [Model]: any } = {} -- [model] = { visual, at, dirty, conn }

local function watchArrivals(model: Model, visual: Instance): any
	local a: any = { visual = visual, at = os.clock(), dirty = true }
	a.conn = visual.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") or d:IsA("Bone") then
			a.at = os.clock()
			a.dirty = true
		end
	end)
	arrivals[model] = a
	return a
end

local function approach(cur: number, goal: number, rate: number, dt: number): number
	local d = goal - cur
	local m = rate * dt
	if d > m then
		return cur + m
	elseif d < -m then
		return cur - m
	end
	return goal
end

local function sound(parent: Instance, style: string, key: string, fallback: string?, vol: number, speed: number)
	local id, custom = Config.BossSound(style, key, fallback)
	if not id then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol
	s.PlaybackSpeed = custom and 1 or speed
	s.RollOffMinDistance = 15
	s.RollOffMaxDistance = 160
	s.Parent = parent
	return s
end

-- perfil do bater de asas: 1 = asa no alto, -1 = embaixo; desce em 40% do ciclo, sobe em 60%
local function flapProfile(u: number): number
	u = u % 1
	if u < 0.4 then
		return math.cos(math.pi * u / 0.4)
	end
	return -math.cos(math.pi * (u - 0.4) / 0.6)
end

----------------------------------------------------------------------
-- montagem
----------------------------------------------------------------------
local function build(model: Model)
	local visual = model:FindFirstChild("Visual")
	local rest = model:GetAttribute("RestRoot")
	local s = model:GetAttribute("Scale")
	local style = model:GetAttribute("Style")
	if not visual or typeof(rest) ~= "CFrame" or type(s) ~= "number" then
		return nil
	end
	local st: any = {
		model = model, visual = visual, rest = rest, s = s, style = style,
		parts = {}, rels = {}, cfs = {}, glow = {}, bones = {}, byName = {}, t = 0,
		fly = 0, lastFly = 0, phase = 0, gait = 0, stateAt = os.clock(), state = "",
	}
	for _, d in ipairs(visual:GetDescendants()) do
		if d:IsA("BasePart") then
			if string.find(d.Name, "Glow", 1, true) and not d:FindFirstChildWhichIsA("Bone", true) then
				table.insert(st.glow, { part = d, rest = rest:ToObjectSpace(d.CFrame) })
			else
				table.insert(st.parts, d)
				table.insert(st.rels, rest:ToObjectSpace(d.CFrame))
			end
		elseif d:IsA("Bone") then
			local b = { bone = d, name = d.Name, restRig = rest:ToObjectSpace(d.WorldCFrame) }
			table.insert(st.bones, b)
			st.byName[d.Name] = st.byName[d.Name] or {}
			table.insert(st.byName[d.Name], b)
		end
	end
	if #st.bones == 0 then
		return nil
	end
	-- olhos (rígidos) presos ao osso da cabeça
	local headName = style == "dragao" and "Head" or nil
	if style == "serpente" then
		local best, n = nil, -1
		for name in pairs(st.byName) do
			local k = tonumber(string.match(name, "^S(%d+)$"))
			if k and k > n then
				best, n = name, k
			end
		end
		headName = best
	end
	st.headName = headName
	local head = headName and st.byName[headName] and st.byName[headName][1]
	for _, g in ipairs(st.glow) do
		if head then
			g.bone = head.bone
			g.rel = head.restRig:ToObjectSpace(g.rest)
		end
	end
	local anchor = st.parts[1] or visual:FindFirstChildWhichIsA("BasePart", true)
	if style == "dragao" then
		st.flapSound = anchor and sound(anchor, "dragao", "asa", "rbxasset://sounds/swordlunge.wav", 2.2, 0.3)
		-- fogo: emissor na boca
		local fx = Instance.new("Part")
		fx.Name = "DragonFire"
		fx.Anchored = true
		fx.CanCollide, fx.CanQuery, fx.CanTouch = false, false, false
		fx.Transparency = 1
		fx.Size = Vector3.new(1, 1, 1)
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = "rbxasset://textures/particles/fire_main.dds"
		pe.EmissionDirection = Enum.NormalId.Front
		pe.Speed = NumberRange.new(55 * s, 75 * s)
		pe.Lifetime = NumberRange.new(0.45, 0.6)
		pe.SpreadAngle = Vector2.new(12, 12)
		pe.Rate = 0
		pe.LightEmission = 1
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5 * s), NumberSequenceKeypoint.new(1, 9 * s) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.8, 0.4), NumberSequenceKeypoint.new(1, 1) })
		pe.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 160)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 130, 30)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 20, 10)),
		})
		pe.Acceleration = Vector3.new(0, 10, 0)
		pe.RotSpeed = NumberRange.new(-90, 90)
		pe.Rotation = NumberRange.new(0, 360)
		pe.Parent = fx
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 140, 40)
		light.Range = 30
		light.Brightness = 0
		light.Parent = fx
		fx.Parent = model
		st.fire, st.fireEmitter, st.fireLight = fx, pe, light
	else
		-- serpente: cadeia S01 (cauda) ... Snn (cabeça), arco medido a partir da ponta da cabeça
		local chain = {}
		for name, list in pairs(st.byName) do
			local k = tonumber(string.match(name, "^S(%d+)$"))
			if k then
				for _, b in ipairs(list) do
					b.k = k
					table.insert(chain, b)
				end
			end
		end
		table.sort(chain, function(a, b)
			return a.k < b.k
		end)
		if #chain < 3 then
			return nil
		end
		local first, last = chain[1].restRig.Position, chain[#chain].restRig.Position
		local A = (last - first)
		A = Vector3.new(A.X, 0, A.Z).Unit
		local seg = (chain[#chain].restRig.Position - chain[#chain - 1].restRig.Position).Magnitude
		local tip = last + A * seg
		local R0 = A:Cross(UP).Unit
		for _, b in ipairs(chain) do
			b.arc = (tip - b.restRig.Position):Dot(A)
			local fr = CFrame.fromMatrix(b.restRig.Position, R0, (-A):Cross(R0).Unit, -A)
			b.local0 = fr:ToObjectSpace(b.restRig) -- osso em relação ao quadro da espinha
		end
		st.chain = chain
		st.L = chain[1].arc + seg * 0.5
		st.w = math.max(1, (tonumber((Config.BossModels.serpente or {}).height) or 2.2) * s)
		st.trail = {}
		st.dist = 0
		st.coil, st.raise, st.reach = 0, 0.35, 0.45
		st.slither = anchor and sound(anchor, "serpente", "rastejar", nil, 0, 1)
		if st.slither then
			st.slither.Looped = true
			st.slither:Play()
		end
	end
	return st
end

-- volta peças e ossos para o repouso do servidor e tira o que foi criado aqui (antes de remontar)
local function undo(st)
	for _, b in ipairs(st.bones) do
		b.bone.Transform = CFrame.identity
	end
	for i, part in ipairs(st.parts) do
		part.CFrame = st.rest * st.rels[i]
	end
	for _, g in ipairs(st.glow) do
		g.part.CFrame = st.rest * g.rest
	end
	for _, inst in pairs({ st.flapSound or false, st.slither or false, st.fire or false }) do
		if inst then
			inst:Destroy()
		end
	end
end

----------------------------------------------------------------------
-- dragão
----------------------------------------------------------------------
local function rot(st, name: string, ...)
	local list = st.byName[name]
	if not list then
		return
	end
	local args = { ... } -- pares (eixo no espaço do boss, ângulo)
	for _, b in ipairs(list) do
		local r = b.restRig.Rotation
		local cf = CFrame.identity
		for i = 1, #args, 2 do
			local ang = args[i + 1]
			if ang ~= 0 then
				cf = cf * CFrame.fromAxisAngle(r:VectorToObjectSpace(args[i]), ang)
			end
		end
		b.bone.Transform = cf
	end
end

local function side(st, name: string): number
	local list = st.byName[name]
	return (list and list[1].restRig.Position.X < 0) and -1 or 1
end

local X, Y, Z = Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1)
local rad = math.rad

local function updateDragon(st, dt: number, root: CFrame)
	local m = st.model
	local s = st.s
	local fly = tonumber(m:GetAttribute("Fly")) or 0
	local walk = tonumber(m:GetAttribute("Walk")) or 0
	local state = m:GetAttribute("State") or "idle"
	local firing = m:GetAttribute("Fire") == true
	if state ~= st.state then
		st.state = state
		st.stateAt = os.clock()
	end
	local since = os.clock() - st.stateAt
	local rising = fly > st.lastFly + 0.0005
	local landing = fly < st.lastFly - 0.0005 and fly < 0.7
	st.lastFly = fly
	st.t += dt

	-- asas: frequência maior decolando, batidas curtas pairando no fogo
	local airborne = fly > 0.03
	local freq = rising and 2.3 or (landing and 1.6 or 1.35)
	local before = st.phase
	if airborne then
		st.phase += dt * freq
	end
	local u = st.phase % 1
	if airborne and math.floor(st.phase) > math.floor(before) and st.flapSound then
		st.flapSound.Volume = 1.2 + 1.5 * fly
		st.flapSound.PlaybackSpeed = (Config.BossSound("dragao", "asa", nil) and 1 or 0.3) * (0.92 + math.random() * 0.16)
		st.flapSound:Play()
	end
	local a1 = flapProfile(u)
	local a2 = flapProfile(u - 0.12)
	local a3 = flapProfile(u - 0.24)
	local fold = (u > 0.4) and math.sin(math.pi * (u - 0.4) / 0.6) or 0
	local flare = landing and math.clamp((0.7 - fly) / 0.5, 0, 1) or 0
	local amp = fly * (1 - 0.55 * flare)
	local ground = 1 - math.clamp(fly * 3, 0, 1)
	for _, sd in ipairs({ "L", "R" }) do
		local sg = side(st, "WingRoot_" .. sd)
		-- ombro: bate (eixo da frente) e, no chão, abaixa e dobra para trás (eixo de cima)
		rot(st, "WingRoot_" .. sd, Z, sg * (rad(38) * a1 * amp + rad(18) * flare - rad(22) * ground), Y, -sg * rad(38) * ground)
		rot(st, "Wing1_" .. sd, Y, -sg * rad(22) * fold * amp, Z, sg * rad(10) * a2 * amp)
		rot(st, "Wing4_" .. sd, Y, -sg * rad(18) * fold * amp)
		rot(st, "Wing2_" .. sd, Z, sg * (rad(22) * a2 * amp - rad(35) * ground), Y, -sg * rad(30) * ground)
		rot(st, "Wing5_" .. sd, Z, sg * (rad(18) * a2 * amp - rad(30) * ground))
		rot(st, "Wing3_" .. sd, Z, sg * (rad(16) * a3 * amp - rad(25) * ground))
		rot(st, "Wing6_" .. sd, Z, sg * rad(14) * a3 * amp)
		rot(st, "Wing8_" .. sd, Z, sg * rad(12) * a3 * amp)
	end

	-- pernas: no ar recolhidas (e para a frente no pouso); no chão, passo cruzado
	if walk > 0.02 and not airborne then
		st.gait += dt * (0.8 + 1.1 * walk)
	end
	local g = st.gait * math.pi * 2
	local wk = math.clamp(walk * 1.6, 0, 1) * ground
	local tuck = fly * (1 - flare)
	for _, sd in ipairs({ "L", "R" }) do
		local off = (sd == "L") and 0 or math.pi
		local swingF = math.sin(g + off) * rad(24) * wk
		local swingB = math.sin(g + off + math.pi) * rad(24) * wk
		local liftF = math.max(0, math.cos(g + off)) * rad(28) * wk
		local liftB = math.max(0, math.cos(g + off + math.pi)) * rad(28) * wk
		rot(st, "Thigh_" .. sd, X, swingB - rad(38) * tuck + rad(30) * flare)
		rot(st, "Shin_" .. sd, X, -liftB + rad(30) * tuck)
		rot(st, "UpperArm_" .. sd, X, swingF + rad(30) * tuck + rad(15) * flare)
		rot(st, "Forearm_" .. sd, X, liftF - rad(40) * tuck)
	end

	-- cauda: onda lateral atrasada; no ar faz contrapeso vertical
	local wave = 0.6 + 0.6 * walk + 0.4 * fly
	for i, name in ipairs({ "Tail1", "Tail2", "Tail3", "Tail4" }) do
		local lat = math.sin(st.t * 1.6 - i * 0.75) * rad(5 + 4 * i) * wave
		local pitch = airborne and math.sin(st.phase * math.pi * 2 - i * 0.6) * rad(6) * fly or 0
		rot(st, name, Y, lat, X, pitch)
	end

	-- pescoço, cabeça e boca: respiração; fogo = puxa o ar e depois sopra varrendo
	local inhale = (state == "fire" and not firing and since < 1.2) and math.clamp(since / 0.6, 0, 1) or 0
	local blow = firing and 1 or 0
	st.blow = approach(st.blow or 0, blow, 6, dt)
	st.inhale = approach(st.inhale or 0, inhale, 4, dt)
	local sweep = math.sin(st.t * 2.2) * rad(12) * st.blow
	local breath = math.sin(st.t * 1.1) * rad(2)
	rot(st, "Neck3", X, rad(12) * st.inhale - rad(8) * st.blow + breath)
	rot(st, "Neck2", X, rad(10) * st.inhale - rad(10) * st.blow, Y, sweep * 0.5)
	rot(st, "Neck1", X, -rad(6) * st.inhale + rad(6) * st.blow, Y, sweep * 0.5)
	rot(st, "Jaw", X, -rad(30) * st.blow - rad(6) * st.inhale)
	rot(st, "Chest", X, rad(3) * st.inhale + breath * 0.5)

	-- corpo: altura de voo, sobe na descida da asa, nariz um pouco para cima no ar
	local cfg = Config.BossModels.dragao or {}
	local h = fly * (cfg.fly or 4) * s - (airborne and a1 * 0.45 * s * fly or 0)
	local pitch = rad(6) * fly - rad(10) * flare
	return root * CFrame.new(0, h, 0) * CFrame.Angles(pitch, 0, 0)
end

local function updateFire(st)
	if not st.fire then
		return
	end
	local list = st.byName.Jaw or st.byName.Head
	local on = st.model:GetAttribute("Fire") == true
	if list then
		local jaw = list[1].bone.WorldCFrame
		local root = st.body
		local fwd = root.LookVector
		local mouth = jaw.Position + fwd * 2.5 * st.s
		local aim = (fwd - Vector3.new(0, 0.28, 0)).Unit
		st.fire.CFrame = CFrame.lookAt(mouth, mouth + aim)
	end
	st.fireEmitter.Rate = on and 160 or 0
	st.fireLight.Brightness = on and 6 or 0
end

----------------------------------------------------------------------
-- serpente
----------------------------------------------------------------------
local function trailAt(st, d: number, base: Vector3, back: Vector3): Vector3
	local tr = st.trail
	local prev = base
	local acc = 0
	for i = 1, #tr do
		local p = tr[i]
		local seg = (p - prev).Magnitude
		if acc + seg >= d and seg > 0 then
			return prev:Lerp(p, (d - acc) / seg)
		end
		acc += seg
		prev = p
	end
	local dir = back
	if #tr >= 2 then
		local v = tr[#tr] - tr[#tr - 1]
		if v.Magnitude > 1e-3 then
			dir = v.Unit
		end
	end
	return prev + dir * (d - acc)
end

local function coilAt(st, d: number, base: Vector3, fwd: Vector3, right: Vector3): Vector3
	local w = st.w * 1.15
	local rin = st.w * 1.6
	local b = w / (2 * math.pi)
	local th = (-rin + math.sqrt(rin * rin + 2 * b * d)) / b
	local r = rin + b * th
	local c = base + right * rin
	local ang = math.pi + th
	return c + right * (r * math.cos(ang)) + fwd * (r * math.sin(ang)) + UP * (0.15 * st.w * math.min(th, 6))
end

local function updateSerpent(st, dt: number, root: CFrame)
	local m = st.model
	local s = st.s
	local walk = tonumber(m:GetAttribute("Walk")) or 0
	local state = m:GetAttribute("State") or "idle"
	if state ~= st.state then
		st.state = state
		st.stateAt = os.clock()
	end
	local since = os.clock() - st.stateAt
	st.t += dt
	local L = st.L
	local fwd = Vector3.new(root.LookVector.X, 0, root.LookVector.Z)
	fwd = fwd.Magnitude > 1e-3 and fwd.Unit or Vector3.new(0, 0, -1)
	local right = fwd:Cross(UP).Unit

	-- metas por estado
	local raiseGoal, reachGoal, coilGoal = 0.35, 0.45, 0
	local rRate, kRate = 2, 3
	if state == "wake" or state == "chase" then
		raiseGoal = 1
	elseif state == "windup" then
		raiseGoal, reachGoal, kRate = 1.15, 0.08, 7 -- arma o bote: recolhe o pescoço em S
	elseif state == "slam" then
		raiseGoal, reachGoal, rRate, kRate = 0.45, 1.35, 9, 16 -- bote: dispara para a frente e para baixo
	elseif state == "stun" then
		raiseGoal = since < 0.4 and 0.5 or 0.9
	elseif state == "idle" and walk < 0.05 then
		coilGoal = 1
		raiseGoal = 0.55
	end
	st.raise = approach(st.raise, raiseGoal, rRate, dt)
	st.reach = approach(st.reach, reachGoal, kRate, dt)
	st.coil = approach(st.coil, coilGoal, coilGoal > st.coil and 0.45 or 1.6, dt)

	-- som de rastejar
	if st.slither then
		st.slither.Volume = math.clamp(walk, 0, 1) * 1.2
		st.slither.PlaybackSpeed = 0.8 + 0.4 * walk
	end

	-- ondulação lateral: a base do pescoço desenha um S; o resto do corpo segue o rastro
	local moved = st.lastRoot and (root.Position - st.lastRoot).Magnitude or 0
	st.lastRoot = root.Position
	st.dist += moved
	local lambda = 0.33 * L
	local ampW = 0.07 * L * math.clamp(walk * 1.5, 0, 1)
	local Lr = 0.17 * L
	local base = root.Position + right * (ampW * math.sin(st.dist / lambda * math.pi * 2))
	local tr = st.trail
	if #tr == 0 or (base - tr[1]).Magnitude > L / 160 then
		table.insert(tr, 1, base)
		-- corta o que passou do comprimento
		local acc, prev = 0, base
		for i = 1, #tr do
			acc += (tr[i] - prev).Magnitude
			prev = tr[i]
			if acc > L * 1.3 then
				for j = #tr, i + 1, -1 do
					tr[j] = nil
				end
				break
			end
		end
	end

	-- pescoço erguido: curva de Bézier da base (no chão) até a ponta da cabeça (horizontal, para a frente)
	local H = Lr * 0.8 * st.raise
	local sway = right * math.sin(st.t * 1.3) * 0.035 * L * math.clamp(st.raise - 0.4, 0, 1) * (1 - math.clamp(st.reach - 0.45, 0, 1))
	local tipBase = root.Position + fwd * (Lr * st.reach)
	local tipH = (state == "slam") and H * 0.35 or H
	-- armando o bote (reach baixo) o pescoço vira um S: cabeça puxada para trás, curva para a frente embaixo
	local cock = math.clamp((0.45 - st.reach) / 0.37, 0, 1)
	local P0 = tipBase + UP * tipH + sway
	local P1 = P0 - fwd * Lr * (0.3 + 0.3 * cock)
	local P2 = base + fwd * Lr * (0.15 + 0.35 * cock) + UP * H * (0.6 - 0.15 * cock)
	local P3 = base
	local function bez(u: number): Vector3
		local v = 1 - u
		return P0 * (v * v * v) + P1 * (3 * v * v * u) + P2 * (3 * v * u * u) + P3 * (u * u * u)
	end
	-- comprimento da curva para mapear o arco do corpo
	local samples, cum = { P0 }, { 0 }
	for i = 1, 16 do
		local p = bez(i / 16)
		cum[i + 1] = cum[i] + (p - samples[i]).Magnitude
		samples[i + 1] = p
	end
	local Lb = cum[17]
	local back = -fwd
	local function layout(a: number): Vector3
		-- o pescoço usa exatamente o comprimento da curva (sem esticar a malha): no bote mais corpo vira pescoço
		if a <= Lb then
			local d = a
			for i = 2, 17 do
				if cum[i] >= d then
					local k = (d - cum[i - 1]) / math.max(1e-4, cum[i] - cum[i - 1])
					return samples[i - 1]:Lerp(samples[i], k)
				end
			end
			return P3
		end
		local d = a - Lb
		local p = trailAt(st, d, base, back)
		if st.coil > 0.001 then
			p = p:Lerp(coilAt(st, d, base, fwd, right), st.coil * st.coil * (3 - 2 * st.coil))
		end
		return p
	end

	-- ossos: cada um vai para o ponto do corpo no seu arco, virado ao longo da curva
	local eps = L / 120
	local desired = {}
	for _, b in ipairs(st.chain) do
		local P = layout(b.arc)
		local T = layout(math.max(0, b.arc - eps)) - layout(b.arc + eps)
		T = T.Magnitude > 1e-4 and T.Unit or fwd
		local Th = Vector3.new(T.X, 0, T.Z)
		local R = (Th.Magnitude > 0.05 and Th.Unit or fwd):Cross(UP).Unit
		local U = (-T):Cross(R).Unit
		local frame = CFrame.fromMatrix(P, R, U, -T)
		local world = frame * b.local0
		local parent = b.bone.Parent
		local pw
		if parent and parent:IsA("Bone") then
			pw = desired[parent] or parent.WorldCFrame
		elseif parent and parent:IsA("BasePart") then
			pw = parent.CFrame
		else
			pw = CFrame.identity
		end
		b.bone.Transform = (pw * b.bone.CFrame):ToObjectSpace(world)
		desired[b.bone] = world
	end
	return root
end

----------------------------------------------------------------------
-- laço
----------------------------------------------------------------------
local function step(dt: number)
	dt = math.min(dt, 0.1)
	local folder = workspace:FindFirstChild("Bosses")
	if not folder then
		return
	end
	for _, model in ipairs(folder:GetChildren()) do
		local style = model:IsA("Model") and model:GetAttribute("Style")
		if style ~= "dragao" and style ~= "serpente" then
			continue
		end
		local st = rigs[model]
		local visual = model:FindFirstChild("Visual")
		if st and st.visual ~= visual then
			undo(st)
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
			if st then
				undo(st)
			end
			a.dirty = false
			st = build(model) or false
			rigs[model] = st
		end
		if not st then
			continue
		end
		local root = model:GetAttribute("Root")
		if typeof(root) ~= "CFrame" then
			continue
		end
		-- dragão: os ossos giram no próprio espaço, então o corpo pode andar depois;
		-- serpente: os ossos vão para pontos do mundo, então as peças andam primeiro
		local body = (style == "dragao") and updateDragon(st, dt, root) or root
		st.body = body
		for i, rel in ipairs(st.rels) do
			st.cfs[i] = body * rel
		end
		workspace:BulkMoveTo(st.parts, st.cfs, Enum.BulkMoveMode.FireCFrameChanged)
		if style == "serpente" then
			updateSerpent(st, dt, root)
		end
		-- olhos seguem a cabeça (depois que os ossos e as peças andaram)
		for _, g in ipairs(st.glow) do
			if g.bone then
				g.part.CFrame = g.bone.WorldCFrame * g.rel
			else
				g.part.CFrame = body * g.rest
			end
		end
		if style == "dragao" then
			updateFire(st)
		end
	end
	for model in pairs(rigs) do
		if not model.Parent then
			local st = rigs[model]
			if st and st.fire then
				st.fire:Destroy()
			end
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

function BeastClient.Init()
	RunService.RenderStepped:Connect(step)
end

return BeastClient
