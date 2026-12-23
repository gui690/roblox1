--!nocheck
-- Animações procedurais (sem IDs de animação): golpe de machado (por cima ou de lado),
-- pose de carregar a fruta, corrida na esteira e o "impacto" da câmera ao acertar.
--
-- Os ombros são girados mexendo no C0 dos Motor6D (no espaço do torso, em volta da junta)
-- e o Transform que o script Animate escreve é misturado com a identidade, tudo em
-- RunService.Stepped (que roda depois do passo de animação), então o Animate não sobrescreve.
-- Quando a pose termina, o C0 original é restaurado exatamente.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TreeFx = require(script.Parent.TreeFx)

local player = Players.LocalPlayer

local AnimationController = {}

local SWING_TIME = 0.32
local IDENTITY = CFrame.new()

-- quadros-chave do golpe: t (segundos), pitch / roll do braço direito, inclinação / giro do tronco
-- pitch: 0 = braço caído, pi/2 = para frente, ~pi = acima da cabeça (>pi = atrás da cabeça)
local OVERHEAD = {
	{ t = 0.00, pitch = 1.55, roll = 0.00, lean = 0.00, yaw = 0.00 },
	{ t = 0.13, pitch = 3.35, roll = 0.30, lean = 0.20, yaw = 0.18, ease = "out" }, -- preparo
	{ t = 0.19, pitch = 0.45, roll = -0.05, lean = -0.32, yaw = -0.12, ease = "in" }, -- golpe
	{ t = 0.24, pitch = 0.55, roll = 0.00, lean = -0.28, yaw = -0.10, ease = "linear" }, -- "segura" o impacto
	{ t = SWING_TIME, pitch = 1.55, roll = 0.00, lean = 0.00, yaw = 0.00, ease = "out" }, -- volta
}

-- golpe de lado (horizontal, na altura do tronco) para árvores. Usa o mesmo "pitch", mas o plano
-- do golpe é girado 90° em volta do eixo para frente: "acima da cabeça" vira "do lado direito"
-- e "para baixo" vira "para a esquerda". O tronco torce (yaw) em vez de dobrar.
local SIDE = {
	{ t = 0.00, pitch = 1.55, roll = 0.00, lean = 0.00, yaw = 0.00 },
	{ t = 0.13, pitch = 3.30, roll = 0.10, lean = 0.04, yaw = -0.50, ease = "out" }, -- arma do lado direito
	{ t = 0.19, pitch = 0.95, roll = -0.06, lean = -0.12, yaw = 0.42, ease = "in" }, -- corta atravessando
	{ t = 0.24, pitch = 1.02, roll = 0.00, lean = -0.10, yaw = 0.38, ease = "linear" }, -- "segura" o impacto
	{ t = SWING_TIME, pitch = 1.55, roll = 0.00, lean = 0.00, yaw = 0.00, ease = "out" }, -- volta
}
local SIDE_PLANE = CFrame.Angles(0, 0, -math.pi / 2)
local swingKeys = OVERHEAD
local swingSide = false

-- esteira: anima a corrida mais rápido e inclina o corpo para frente
local TREAD_ANIM_SPEED = 1.9
local TREAD_LEAN = -0.2
local treadWasOn = false
local lastWind = 0

local CARRY_PITCH = 2.95
local CARRY_ROLL = 0.38

local swingStart = -math.huge
local freezeUntil, frozenT = 0, 0 -- hit-stop
local rigs = setmetatable({}, { __mode = "k" }) -- [Model] = rig

-- shake / FOV
local trauma = 0
local fovPunch = 0
local appliedFov = 0

local function ease(kind, a)
	if kind == "in" then
		return a * a * a
	elseif kind == "out" then
		return 1 - (1 - a) * (1 - a)
	end
	return a
end

local function sampleSwing(t)
	local KEYS = swingKeys
	for i = 2, #KEYS do
		local k1, k0 = KEYS[i], KEYS[i - 1]
		if t <= k1.t then
			local a = ease(k1.ease, math.clamp((t - k0.t) / (k1.t - k0.t), 0, 1))
			return k0.pitch + (k1.pitch - k0.pitch) * a,
				k0.roll + (k1.roll - k0.roll) * a,
				k0.lean + (k1.lean - k0.lean) * a,
				k0.yaw + (k1.yaw - k0.yaw) * a
		end
	end
	local k = KEYS[#KEYS]
	return k.pitch, k.roll, k.lean, k.yaw
end

-- gira a junta no espaço do Part0 (torso), em volta da posição da junta
local function rotated(orig, rot)
	return CFrame.new(orig.Position) * rot * orig.Rotation
end

local function findMotor(character, names)
	for _, entry in ipairs(names) do
		local part = character:FindFirstChild(entry[1])
		local motor = part and part:FindFirstChild(entry[2])
		if motor and motor:IsA("Motor6D") then
			return motor
		end
	end
	return nil
end

local function getRig(character)
	local rig = rigs[character]
	if rig and rig.right and rig.right.Parent and rig.left and rig.left.Parent then
		return rig
	end
	local right = findMotor(character, { { "RightUpperArm", "RightShoulder" }, { "Torso", "Right Shoulder" } })
	local left = findMotor(character, { { "LeftUpperArm", "LeftShoulder" }, { "Torso", "Left Shoulder" } })
	if not right or not left then
		return nil
	end
	-- se trocou de motores (respawn/reconstrução) começa do zero
	rig = {
		right = right,
		left = left,
		-- R15: Waist; R6: RootJoint (meia intensidade)
		waist = findMotor(character, { { "UpperTorso", "Waist" } }) or findMotor(character, { { "HumanoidRootPart", "RootJoint" } }),
		r6 = right.Name == "Right Shoulder",
		orig = {},
		active = {},
		carryW = 0,
	}
	for _, m in ipairs({ rig.right, rig.left, rig.waist }) do
		if m then
			rig.orig[m] = m.C0
		end
	end
	rigs[character] = rig
	return rig
end

local function armTarget(orig, pitch, roll, side)
	if side then
		return rotated(orig, CFrame.Angles(0, 0, roll) * SIDE_PLANE * CFrame.Angles(pitch, 0, 0))
	end
	return rotated(orig, CFrame.Angles(0, 0, roll) * CFrame.Angles(pitch, 0, 0))
end

-- aplica (ou restaura) um motor de braço com as camadas carregar + golpe
local function applyArm(rig, m, carryW, carryRoll, swingW, swingPitch, swingRoll)
	local orig = rig.orig[m]
	if not orig then
		return
	end
	if carryW <= 0.001 and swingW <= 0.001 then
		if rig.active[m] then
			m.C0 = orig
			rig.active[m] = nil
		end
		return
	end
	local c0 = orig
	local tr = m.Transform
	if carryW > 0.001 then
		c0 = c0:Lerp(armTarget(orig, CARRY_PITCH, carryRoll), carryW)
		tr = tr:Lerp(IDENTITY, carryW)
	end
	if swingW > 0.001 then
		c0 = c0:Lerp(armTarget(orig, swingPitch, swingRoll, swingSide), swingW)
		tr = tr:Lerp(IDENTITY, swingW)
	end
	m.C0 = c0
	m.Transform = tr
	rig.active[m] = true
end

local function restoreRig(rig)
	for m, orig in pairs(rig.orig) do
		if rig.active[m] and m.Parent then
			m.C0 = orig
		end
	end
	rig.active = {}
end

local function stepCharacter(character, dt, isLocal, now)
	local rig = getRig(character)
	if not rig then
		return
	end
	local owner = Players:GetPlayerFromCharacter(character)
	local carrying = owner and owner:GetAttribute("Carrying") ~= nil
	local target = carrying and 1 or 0
	rig.carryW += (target - rig.carryW) * math.min(1, dt * 9)
	if math.abs(target - rig.carryW) < 0.002 then
		rig.carryW = target
	end
	rig.treadW = rig.treadW or 0
	local onTread = (owner and owner:GetAttribute("OnTreadmill") == true) or character:GetAttribute("OnTreadmill") == true
	local tTarget = onTread and 1 or 0
	rig.treadW += (tTarget - rig.treadW) * math.min(1, dt * 6)
	if math.abs(tTarget - rig.treadW) < 0.002 then
		rig.treadW = tTarget
	end
	-- leve balanço da fruta no alto
	local carryRoll = CARRY_ROLL + math.sin(now * 3) * 0.04 * rig.carryW

	local swingW, sp, sr, lean, yaw = 0, 0, 0, 0, 0
	if isLocal then
		local t = now < freezeUntil and frozenT or now - swingStart
		if t >= 0 and t <= SWING_TIME then
			sp, sr, lean, yaw = sampleSwing(t)
			swingW = math.clamp(t / 0.03, 0, 1) * math.clamp((SWING_TIME - t) / 0.08, 0, 1)
		end
	end

	applyArm(rig, rig.right, rig.carryW, carryRoll, swingW, sp, sr)
	-- braço esquerdo acompanha o golpe (pegada com as duas mãos), um pouco menos
	applyArm(rig, rig.left, rig.carryW, -carryRoll, swingW * 0.85, sp * 0.9, -sr)

	local waist = rig.waist
	if waist and rig.orig[waist] then
		local treadW = rig.treadW or 0
		if swingW > 0.001 or treadW > 0.001 then
			local k = rig.r6 and 0.5 or 1
			local bob = treadW > 0.001 and math.sin(now * 18) * 0.03 * treadW or 0
			local l = lean * swingW + (TREAD_LEAN + bob) * treadW * (1 - swingW)
			waist.C0 = rotated(rig.orig[waist], CFrame.Angles(l * k, yaw * swingW * k, 0))
			rig.active[waist] = true
		elseif rig.active[waist] then
			waist.C0 = rig.orig[waist]
			rig.active[waist] = nil
		end
	end
end

-- jogador local na esteira: acelera a animação de correr e solta riscos de vento
local function stepTreadmill(now)
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local on = player:GetAttribute("OnTreadmill") == true or character:GetAttribute("OnTreadmill") == true
	local moving = hum.MoveDirection.Magnitude > 0.1
	local animator = hum:FindFirstChildOfClass("Animator")
	local active = on and moving
	if (active or treadWasOn) and animator then
		for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
			local anim = track.Animation
			local name = string.lower((anim and anim.Name or "") .. " " .. track.Name)
			if string.find(name, "run") or string.find(name, "walk") then
				-- o Animate reajusta a velocidade quando a corrida muda; reaplicamos todo quadro
				if active then
					if math.abs(track.Speed - TREAD_ANIM_SPEED) > 0.01 then
						track:AdjustSpeed(TREAD_ANIM_SPEED)
					end
				else
					track:AdjustSpeed(1)
				end
			end
		end
	end
	treadWasOn = active
	if active and now - lastWind > 0.12 then
		lastWind = now
		local root = character:FindFirstChild("HumanoidRootPart")
		if root then
			local back = -root.CFrame.LookVector
			TreeFx.WindLines(root.Position + back * 1.5 + Vector3.new(0, 0.5, 0), back, 2, 1.6)
		end
	end
end

local function onStepped(_, dt)
	local now = os.clock()
	local okT, errT = pcall(stepTreadmill, now)
	if not okT then
		warn("[AnimationController]", errT)
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local character = plr.Character
		if character and character.Parent then
			local ok, err = pcall(stepCharacter, character, dt, plr == player, now)
			if not ok then
				warn("[AnimationController]", err)
			end
		end
	end
end

----------------------------------------------------------------------
-- Câmera: tremida + "soco" de FOV
----------------------------------------------------------------------
-- O script de câmera padrão calcula o próximo quadro a partir do CFrame atual: a tremida precisa ser
-- desfeita antes dele, senão a mira vai desviando um pouco a cada golpe.
local shakeBase, shakeResult
local function undoShake()
	local camera = Workspace.CurrentCamera
	if shakeResult and camera and camera.CFrame == shakeResult then
		camera.CFrame = shakeBase
	end
	shakeBase, shakeResult = nil, nil
end

local function onRender(dt)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	if camera.CameraType == Enum.CameraType.Scriptable then
		-- outra coisa controla a câmera (ex.: chocar ovo): tira nosso offset e espera
		if appliedFov ~= 0 then
			camera.FieldOfView -= appliedFov
			appliedFov = 0
		end
		trauma, fovPunch = 0, 0
		return
	end
	if trauma > 0 then
		local now = os.clock()
		local s = trauma * trauma
		local rx = math.noise(now * 25, 1.3) * 0.022 * s
		local ry = math.noise(now * 25, 7.1) * 0.022 * s
		local rz = math.noise(now * 25, 13.7) * 0.03 * s
		shakeBase = camera.CFrame
		camera.CFrame = shakeBase * CFrame.Angles(rx, ry, rz)
		shakeResult = camera.CFrame
		trauma = math.max(0, trauma - dt * 3.2)
	end
	fovPunch *= math.exp(-dt * 14)
	if math.abs(fovPunch) < 0.01 then
		fovPunch = 0
	end
	if fovPunch ~= appliedFov then
		camera.FieldOfView += fovPunch - appliedFov
		appliedFov = fovPunch
	end
end

----------------------------------------------------------------------
-- API
----------------------------------------------------------------------
-- style: "side" (golpe horizontal, para árvores) ou "overhead" (padrão, tronco de treino)
function AnimationController.Swing(style)
	local now = os.clock()
	-- não reinicia no meio do golpe forte (evita "teleporte" do braço)
	if now - swingStart < 0.2 then
		return
	end
	swingStart = now
	swingSide = style == "side"
	swingKeys = swingSide and SIDE or OVERHEAD
end

function AnimationController.IsSwinging()
	return os.clock() - swingStart <= SWING_TIME
end

-- chamado quando o golpe do jogador local acerta algo
function AnimationController.HitFeedback(intensity)
	intensity = intensity or 1
	trauma = math.min(1, trauma + 0.45 * intensity)
	fovPunch = math.min(fovPunch + 1.6 * intensity, 4)
end

-- congela o golpe por alguns centésimos no impacto (sensação de "peso")
function AnimationController.HitStop(duration)
	local now = os.clock()
	local t = now - swingStart
	if t < 0 or t > SWING_TIME or now < freezeUntil then
		return
	end
	duration = duration or 0.05
	frozenT = t
	freezeUntil = now + duration
	swingStart += duration
end

function AnimationController.Init()
	RunService.Stepped:Connect(onStepped)
	RunService:BindToRenderStep("MachadoCameraPunch", Enum.RenderPriority.Camera.Value + 1, onRender)
	RunService:BindToRenderStep("MachadoCameraUndo", Enum.RenderPriority.Camera.Value - 1, undoShake)
	local function onChar(character)
		local old = rigs[character]
		if old then
			restoreRig(old)
		end
	end
	player.CharacterRemoving:Connect(onChar)
end

return AnimationController
