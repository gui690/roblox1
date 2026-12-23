--!nocheck
-- Movimento das criaturas, um jeito para cada tipo de bicho (só contas, sem tocar no jogo;
-- quem aplica nas peças é o PetAnimator). Os pés ficam plantados no chão enquanto pisam e a
-- passada acompanha a velocidade; a cauda ondula em cadeia; parada, a criatura olha em volta,
-- fareja, se sacode, empina ou ruge de vez em quando.
-- Frente = -Z, chão = parte de baixo do modelo.
local PetMotion = {}

local TAU = math.pi * 2
local V0 = Vector3.new(0, 0, 0)
local I = CFrame.new()

-- trot: patas em diagonal | heavy: anda uma pata por vez | hop: pula agachando e esticando
-- crawl: rasteja (lagarto) | spider: patas rápidas | biped/stomp: duas pernas | waddle: pinguim
-- fly: decola para andar e pousa | hover: sempre no ar | serpent, slug, seal, jelly, roll, swim
local GAIT = {
	sapo = "hop", coelho = "hop", coelho_lunar = "hop", slime_estelar = "hop", slime_arcoiris = "hop",
	mimico = "hop", planta_carnivora = "hop",
	javali = "trot", raposa = "trot", lobo = "trot", cervo_encantado = "trot", grifo = "trot",
	raposa_artica = "trot", lobo_glacial = "trot", cao_infernal = "trot", gato_cosmico = "trot",
	unicornio = "trot", pegaso_galactico = "trot", raio_luminoso = "trot", lobo_astral = "trot",
	besta_vazio = "trot", cerbero = "trot",
	urso_polar = "heavy", mamute = "heavy", triceratops_lava = "heavy", behemoth = "heavy",
	tartaruga_ancia = "heavy", dragao_esmeralda = "heavy", dragao_gelo = "heavy",
	dragao_inferno = "heavy", dragao_celestial = "heavy", dragao_apocalipse = "heavy",
	cel_dragao = "heavy", cel_leao = "heavy",
	salamandra = "crawl", salamandra_real = "crawl", crocodilo_lava = "crawl",
	aranha_fantasma = "spider", caranguejo_gigante = "spider", escorpiao_lava = "spider",
	garra_tempestade = "spider", torreta_viajante = "spider", cel_kraken = "spider",
	ent_ancestral = "stomp", yeti = "stomp", golem_magma = "stomp", golem_cristal = "stomp",
	golem_obsidiana = "stomp", pilha_pedras = "stomp", armadura_viva = "stomp", trex_ancestral = "stomp", trex = "stomp",
	flor_viva = "biped", cogumelo_gigante = "biped", garrafa_viva = "biped",
	pinguim = "waddle", foca = "seal",
	coruja_neve = "fly", coruja_astral = "fly", fenix = "fly", fenix_sombria = "fly", cel_fenix = "fly",
	morcego_cosmico = "hover", morcego_brasa = "hover", borboleta_eterea = "hover", diabrete = "hover",
	espectro_sombrio = "hover", estrela_viva = "hover", esfera_elemental = "hover", lamina_voadora = "hover",
	agua_viva = "jelly", bola_espinhos = "roll", tubarao_areia = "swim",
	lesma_magma = "slug", caramujo_gigante = "slug",
	serpente_magma = "serpent", serpente_nebulosa = "serpent", hidra_fogo = "serpent",
}

-- o que cada uma faz parada (sorteado)
local ACTS = {
	trot = { "look", "look", "sniff", "shake" },
	heavy = { "look", "look", "sniff", "rear" },
	hop = { "look", "jump", "shake" },
	crawl = { "look", "look", "shake" },
	spider = { "look", "rear", "shake" },
	stomp = { "look", "look", "roar" },
	biped = { "look", "jump", "shake" },
	waddle = { "look", "flap", "shake" },
	fly = { "look", "flap", "shake" },
	hover = { "look", "look" },
	serpent = { "look", "strike" },
	seal = { "look", "roar", "shake" },
	roll = { "look", "jump", "shake" },
	slug = { "look" },
	jelly = { "look" },
	swim = { "look", "look", "strike" },
}
local ACT_TIME = { look = 2.2, sniff = 2, shake = 0.8, rear = 2, roar = 1.8, jump = 0.8, flap = 1.3, strike = 0.9 }
local REAR = { unicornio = true, pegaso_galactico = true, raio_luminoso = true, cervo_encantado = true, grifo = true }
local HOWL = { lobo = true, lobo_glacial = true, lobo_astral = true, cao_infernal = true, cerbero = true, besta_vazio = true }

local LEGS = { Leg = true, Foot = true, Thigh = true, Paw = true, Flipper = true }
local ARMS = { Arm = true, Hand = true }
local WINGS = { Wing = true, WingTip = true, WingBone = true, Feather = true }
local TAILS = { Tail = true, TailTip = true, TailF = true, TailFin = true }

local sin, cos, abs, max, min, clamp = math.sin, math.cos, math.abs, math.max, math.min, math.clamp

local function smooth(a)
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function yawOf(v)
	return math.atan2(-v.X, -v.Z)
end

local function extents(cf, sz)
	local x, y, z = cf.XVector, cf.YVector, cf.ZVector
	return Vector3.new(
		0.5 * (abs(x.X) * sz.X + abs(y.X) * sz.Y + abs(z.X) * sz.Z),
		0.5 * (abs(x.Y) * sz.X + abs(y.Y) * sz.Y + abs(z.Y) * sz.Z),
		0.5 * (abs(x.Z) * sz.X + abs(y.Z) * sz.Y + abs(z.Z) * sz.Z)
	)
end

-- giro mais curto que leva a direção a até b
local function between(a, b)
	a, b = a.Unit, b.Unit
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-4 then
		return I
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(clamp(a:Dot(b), -1, 1)))
end

local function grow(g, e)
	g.mn = g.mn and Vector3.new(min(g.mn.X, e.mn.X), min(g.mn.Y, e.mn.Y), min(g.mn.Z, e.mn.Z)) or e.mn
	g.mx = g.mx and Vector3.new(max(g.mx.X, e.mx.X), max(g.mx.Y, e.mx.Y), max(g.mx.Z, e.mx.Z)) or e.mx
	table.insert(g.parts, e)
end

----------------------------------------------------------------------
-- montagem: list = { { name, cf (em relação ao Root), size, glow?, part? } }
----------------------------------------------------------------------
function PetMotion.Rig(list, key, plan)
	local r = { key = key, parts = list, body = {}, legs = {}, arms = {}, wings = {}, tail = {}, phase = math.random(), act = nil, nextAct = 1 + math.random() * 5, seed = math.random() * 20, fly = 0, turn = 0, lean = 0, w = 0, roll = 0 }
	local mn, mx
	for _, e in ipairs(list) do
		local ext = extents(e.cf, e.size)
		e.mn, e.mx = e.cf.Position - ext, e.cf.Position + ext
		local x, y, z = e.cf.XVector, e.cf.YVector, e.cf.ZVector
		e.ax = { Vector3.new(abs(x.X), abs(x.Y), abs(x.Z)), Vector3.new(abs(y.X), abs(y.Y), abs(y.Z)), Vector3.new(abs(z.X), abs(z.Y), abs(z.Z)) }
		if not e.ghost then
			mn = mn and Vector3.new(min(mn.X, e.mn.X), min(mn.Y, e.mn.Y), min(mn.Z, e.mn.Z)) or e.mn
			mx = mx and Vector3.new(max(mx.X, e.mx.X), max(mx.Y, e.mx.Y), max(mx.Z, e.mx.Z)) or e.mx
		end
	end
	mn, mx = mn or V0, mx or Vector3.new(1, 1, 1)
	r.ground, r.h, r.len = mn.Y, max(0.5, mx.Y - mn.Y), max(0.5, mx.Z - mn.Z)
	r.width = max(0.5, mx.X - mn.X)
	-- centro das patas em Z (separa dianteira/traseira)
	local lz, lzn, zmin, zmax = 0, 0, math.huge, -math.huge
	for _, e in ipairs(list) do
		if LEGS[e.name] then
			local z = e.cf.Position.Z
			lz += z
			lzn += 1
			zmin, zmax = min(zmin, z), max(zmax, z)
		end
	end
	lz = lzn > 0 and lz / lzn or 0
	local four = lzn > 0 and zmax - zmin > 0.12 * r.len
	local groups = {}
	local tails = {}
	for _, e in ipairs(list) do
		local p = e.cf.Position
		local side = p.X >= 0 and 1 or -1
		local kind = LEGS[e.name] and "legs" or ARMS[e.name] and "arms" or WINGS[e.name] and "wings"
		if kind then
			local front = kind == "legs" and four and (p.Z < lz and "F" or "B") or ""
			local id = kind .. side .. front
			if not groups[id] then
				groups[id] = { side = side, front = front ~= "B", parts = {} }
				table.insert(r[kind], groups[id])
			end
			grow(groups[id], e)
		elseif TAILS[e.name] then
			table.insert(tails, e)
		else
			table.insert(r.body, e)
		end
	end
	for _, g in ipairs(r.legs) do
		local c = (g.mn + g.mx) / 2
		local spread = abs(c.X) > 0.3 * r.width and (g.mx.X - g.mn.X) > 0.8 * (g.mx.Y - g.mn.Y)
		-- pata aberta (aranha): quadril do lado de dentro
		g.hip = Vector3.new(spread and (g.side > 0 and g.mn.X or g.mx.X) or c.X, g.mx.Y - 0.12 * (g.mx.Y - g.mn.Y), c.Z)
		g.foot = Vector3.new(spread and (g.side > 0 and g.mx.X or g.mn.X) or c.X, g.mn.Y, c.Z)
	end
	for _, g in ipairs(r.arms) do
		local c, s = (g.mn + g.mx) / 2, g.mx - g.mn
		g.tall = s.Y >= 0.9 * max(s.X, s.Z)
		if g.tall then
			g.pivot = Vector3.new(c.X - g.side * s.X * 0.15, g.mx.Y - 0.12 * s.Y, c.Z)
		else
			g.pivot = Vector3.new(g.side > 0 and g.mn.X or g.mx.X, c.Y, s.Z > s.X and g.mx.Z or c.Z)
		end
	end
	for _, g in ipairs(r.wings) do
		local c = (g.mn + g.mx) / 2
		g.pivot = Vector3.new(g.side > 0 and g.mn.X or g.mx.X, c.Y + ((g.mx.Y - g.mn.Y) > 1.8 * (g.mx.X - g.mn.X) and 0.35 or 0) * (g.mx.Y - g.mn.Y), c.Z)
	end
	-- cauda: elos do corpo para a ponta
	local bodyC = V0
	table.sort(tails, function(a, b)
		return (a.cf.Position - bodyC).Magnitude < (b.cf.Position - bodyC).Magnitude
	end)
	for _, e in ipairs(tails) do
		local last = r.tail[#r.tail]
		if last and ((last.mn + last.mx) / 2 - e.cf.Position).Magnitude < 0.45 * (e.mx - e.mn).Magnitude and key ~= "agua_viva" and #last.parts < 6 then
			grow(last, e)
		else
			local g = { parts = {} }
			grow(g, e)
			table.insert(r.tail, g)
		end
	end
	for _, g in ipairs(r.tail) do
		local c, s = (g.mn + g.mx) / 2, g.mx - g.mn
		if key == "agua_viva" or key == "espectro_sombrio" then
			g.pivot, g.hang = Vector3.new(c.X, g.mx.Y, c.Z), true
		elseif c.Z < -0.1 * r.len then
			g.pivot = Vector3.new(c.X, g.mn.Y, g.mx.Z) -- língua do Mímico (na frente)
		elseif s.Y > 1.3 * s.Z then
			g.pivot = Vector3.new(c.X, g.mn.Y, c.Z)
			g.up = true
		else
			g.pivot = Vector3.new(c.X, c.Y, g.mn.Z)
		end
	end
	local gait = GAIT[key]
	if not gait then
		gait = (plan == "bird" and "fly") or (plan == "serpent" and "serpent") or (plan == "biped" and "biped") or (plan == "star" and "hover")
			or (#r.legs >= 4 and "trot") or (#r.legs == 2 and "biped") or "hop"
	end
	if #r.legs == 0 and (gait == "trot" or gait == "heavy" or gait == "biped" or gait == "stomp" or gait == "crawl" or gait == "spider") then
		gait = "hop"
	end
	r.gait = gait
	-- passada
	local legLen = 0.3 * r.h
	if r.legs[1] then
		legLen = 0
		for _, g in ipairs(r.legs) do
			legLen += (g.hip - g.foot).Magnitude / #r.legs
		end
	end
	r.legLen = legLen
	r.hipY = r.legs[1] and r.legs[1].hip.Y or r.ground + 0.3 * r.h
	local amp = 0.5 * legLen
	if gait == "crawl" or gait == "swim" then
		amp = 0.08 * r.len
	elseif gait == "spider" then
		amp = 0.42 * legLen
	elseif gait == "waddle" or gait == "biped" then
		amp = max(0.35 * legLen, 0.08 * r.h)
	elseif gait == "seal" then
		amp = 0.12 * r.len
	end
	r.amp = amp
	r.duty = (gait == "heavy" and 0.68) or (gait == "stomp" and 0.6) or 0.54
	for _, g in ipairs(r.legs) do
		local ph
		if #r.legs <= 2 then
			ph = g.side > 0 and 0 or 0.5
			if gait == "seal" then
				ph = 0
			end
		elseif gait == "heavy" then -- traseira esq., dianteira esq., traseira dir., dianteira dir.
			ph = (g.side > 0 and 0 or 0.5) + (g.front and 0.25 or 0)
		else
			ph = ((g.side > 0) == g.front) and 0 or 0.5
		end
		g.ph = ph
	end
	-- pivô do corpo: entre as patas de trás (para empinar) e no meio
	local rearZ = 0.2 * r.len
	for _, g in ipairs(r.legs) do
		if not g.front then
			rearZ = g.hip.Z
		end
	end
	r.rear = Vector3.new(0, r.hipY, rearZ)
	r.mid = Vector3.new(0, r.hipY, 0)
	return r
end

----------------------------------------------------------------------
-- deslocamento: walk = { from, to, t0, dur } (vem do servidor)
----------------------------------------------------------------------
local function place(r, now, walk, rest)
	if not walk then
		return rest, 0, nil
	end
	local a = (now - walk.t0) / walk.dur
	if a >= 1 then
		return walk.to, 0, nil
	elseif a < 0 then
		return walk.from, 0, nil
	end
	local flat = Vector3.new(walk.to.X - walk.from.X, 0, walk.to.Z - walk.from.Z)
	local dist = flat.Magnitude
	if dist < 0.1 then
		return walk.to, 0, nil
	end
	local dir = flat.Unit
	if r.gait == "hop" then
		-- pulos inteiros: agacha parado, avança só no ar, amortece parado
		local period = clamp(0.5 * math.sqrt(r.h / 4.5), 0.45, 1.1)
		local n = max(1, math.floor(walk.dur / period + 0.5))
		local k, u = math.modf(a * n)
		r.hopU = u
		r.hopD = dist / n
		return walk.from:Lerp(walk.to, (k + smooth((u - 0.22) / 0.5)) / n), 1, dir
	end
	-- acelera, anda em velocidade constante e freia
	local ramp = clamp(0.5 / walk.dur, 0.05, 0.3)
	local s
	if a < ramp then
		s = a * a / (2 * ramp)
	elseif a > 1 - ramp then
		s = 1 - ramp - (1 - a) * (1 - a) / (2 * ramp)
	else
		s = a - ramp / 2
	end
	s /= 1 - ramp
	if r.gait == "roll" then
		-- voltas inteiras, para terminar em pé
		local turns = max(1, math.floor(dist / (math.pi * r.h) + 0.5))
		r.roll = -TAU * turns * s
	end
	return walk.from:Lerp(walk.to, s), min(1, min(a, 1 - a) / ramp), dir
end

-- ponta do pé no ciclo: recua plantada (apoio) e volta por cima (balanço)
local function footCycle(p, duty)
	p %= 1
	if p < duty then
		return 1 - 2 * p / duty, 0
	end
	local s = (p - duty) / (1 - duty)
	return -1 + 2 * smooth(s), sin(math.pi * s)
end

local function about(pivot, rot)
	return CFrame.new(pivot) * rot * CFrame.new(-pivot)
end

----------------------------------------------------------------------
-- um quadro: calcula e.out (CFrame no mundo) e e.outSize de cada peça; devolve o CFrame do Root
----------------------------------------------------------------------
function PetMotion.Update(r, now, dt, walk, rest)
	local H, gait = r.h, r.gait
	r.roll = 0
	local pos, wTarget, dir = place(r, now, walk, rest)
	local last = r.pos or pos
	local v = dt > 0 and (Vector3.new(pos.X - last.X, 0, pos.Z - last.Z)).Magnitude / dt or 0
	if v > 60 then
		v = 0
	end
	r.pos = pos
	-- virar (as grandes viram mais devagar), inclinando para dentro da curva
	r.yaw = r.yaw or 0
	local before = r.yaw
	if dir then
		local goal = yawOf(dir) + (r.key == "caranguejo_gigante" and math.pi / 2 or 0) -- caranguejo anda de lado
		local d = (goal - r.yaw + math.pi) % TAU - math.pi
		r.yaw += d * (1 - math.exp(-dt * clamp(9 * math.sqrt(4.5 / H), 3.5, 9)))
	end
	local rate = dt > 0 and clamp((r.yaw - before) / dt, -6, 6) or 0
	r.turn += (rate - r.turn) * min(1, dt * 8)
	r.w += (max(wTarget, min(1, abs(r.turn) * 0.5)) - r.w) * min(1, dt * 10)
	local w = r.w
	local t = now + r.seed
	-- ritmo da passada pela velocidade: o pé apoiado não escorrega
	local eff = v + abs(r.turn) * 0.25 * r.len
	local slow = clamp(math.sqrt(4.5 / H), 0.35, 1) -- bicho grande respira e balança mais devagar
	local freq = eff * r.duty / max(0.05, 2 * r.amp)
	if gait == "fly" or gait == "hover" or gait == "serpent" or gait == "slug" or gait == "jelly" then
		freq = eff / (0.75 * r.len)
	end
	r.phase += min(freq, 3.2) * dt
	local ph = r.phase
	local c1, s1 = cos(TAU * ph), sin(TAU * ph)
	local s2 = sin(2 * TAU * ph)
	local breath = sin(t * 2.2 * slow)

	-- o que está fazendo parada
	local act, k, a = nil, 0, 0
	if wTarget > 0 then
		r.act = nil
		r.nextAct = now + 0.6 + math.random() * 2.5
	elseif r.act then
		a = (now - r.actAt) / (ACT_TIME[r.act] / max(0.6, slow))
		if a >= 1 or a < 0 then
			r.act = nil
			r.nextAct = now + 0.8 + math.random() * 3
		else
			act = r.act
			k = smooth(min(a, 1 - a) * 3.4)
		end
	elseif now >= r.nextAct then
		local list = ACTS[gait] or ACTS.trot
		r.act = r.forceAct or list[math.random(#list)]
		if r.act == "sniff" and math.random() < 0.6 then
			r.act = (REAR[r.key] and "rear") or (HOWL[r.key] and "roar") or "sniff"
		end
		r.actAt = now
		r.actSide = math.random() < 0.5 and -1 or 1
	end

	-- corpo
	local dx, dy, dz, pitch, yaw, roll = 0, 0.008 * H * breath, 0, 0.012 * breath, 0, 0
	local sy, sz = 1, 1 -- achatar / esticar
	local air = 0 -- 1 = patas soltas do chão, junto com o corpo
	local flapA, flapW, wingUp = 0.1, 2.2 * slow, 0
	local wagA, wagW, tailPitch = 0.2, 3 * slow, 0
	local lift = 0.35 * r.legLen
	local armSwing, armOut = 0, 0.04 * breath
	r.lean += (clamp(r.turn * 0.035, -0.14, 0.14) * w - r.lean) * min(1, dt * 6)
	roll += r.lean

	if gait == "trot" then
		dy += 0.022 * H * w * -cos(2 * TAU * ph)
		pitch += 0.035 * w * s2
		roll += 0.035 * w * s1
		yaw += 0.045 * w * c1
		wagA += 0.12 * w
		wagW += 4 * w
		wingUp = 0.12
	elseif gait == "heavy" then
		dy -= 0.016 * H * w * (0.5 + 0.5 * cos(2 * TAU * ph))
		pitch += 0.028 * w * s2
		roll += 0.055 * w * s1
		yaw += 0.05 * w * c1
		wagA += 0.08 * w
		lift = 0.28 * r.legLen
	elseif gait == "crawl" then
		yaw += 0.16 * w * s1
		roll += 0.05 * w * c1
		wagA = 0.12 + 0.3 * w
		wagW = 0
		lift = 0.3 * r.legLen
	elseif gait == "spider" then
		dy += 0.012 * H * w * s2
		roll += 0.02 * w * s1
		pitch += 0.015 * w * c1
		lift = 0.3 * r.legLen
		wagA, wagW = 0.12, 1.8
	elseif gait == "stomp" then
		dy -= 0.03 * H * w * (0.5 + 0.5 * cos(2 * TAU * ph))
		roll += -0.07 * w * s1
		yaw += 0.09 * w * c1
		pitch += -0.05 * w + 0.02 * w * s2
		armSwing = 0.5 * w
		lift = 0.45 * r.legLen
		wagA = 0.15 + 0.1 * w
	elseif gait == "biped" then
		dy += 0.035 * H * w * abs(s1)
		roll += -0.11 * w * s1
		yaw += 0.08 * w * c1
		armSwing = 0.7 * w
		armOut += 0.15 * w
		lift = 0.7 * r.legLen
		sy = 1 + 0.025 * breath + 0.03 * w * s2
	elseif gait == "waddle" then
		roll += -0.17 * w * s1
		yaw += 0.14 * w * c1
		dy += 0.015 * H * w * abs(s1)
		flapA, flapW, wingUp = 0.06 + 0.12 * w, 3 + 8 * w, 0.1 + 0.3 * w
		lift = 0.09 * H
	elseif gait == "hop" then
		sy = 1 + 0.03 * breath
		if wTarget > 0 and r.hopU then
			local u = r.hopU
			if u < 0.22 then -- agacha
				sy = 1 - 0.2 * smooth(u / 0.22)
				pitch += 0.06 * smooth(u / 0.22)
			elseif u < 0.72 then -- no ar: sobe esticado, desce de focinho para baixo
				local f = (u - 0.22) / 0.5
				dy += min(0.32 * H, 0.5 * r.hopD + 0.08 * H) * 4 * f * (1 - f)
				sy = 0.8 + 0.34 * smooth(f * 5) - 0.1 * f
				pitch += 0.26 * (1 - 2 * f) * smooth(f * 6)
				air = smooth(min(f, 1 - f) * 8)
			else -- amortece
				local f = (u - 0.72) / 0.28
				sy = 1 - 0.18 * sin(math.pi * min(1, f * 1.3)) * (1 - 0.3 * f)
				pitch -= 0.05 * (1 - f)
			end
		end
	elseif gait == "fly" or gait == "hover" then
		local goal = gait == "hover" and 1 or (wTarget > 0 and 1 or 0)
		r.fly += (goal - r.fly) * min(1, dt * (goal > r.fly and 4 or 3))
		local f = r.fly
		local base = gait == "hover" and (0.16 + 0.03 * sin(t * 1.7 * slow)) or 0.3
		flapW = (3 + 9 * f) * max(0.5, slow)
		flapA = 0.06 + 0.5 * f
		wingUp = 0.16 * f
		dy += base * H * f - 0.03 * H * f * sin(t * flapW) * (#r.wings > 0 and 1 or 0)
		pitch -= 0.2 * f * wTarget
		air = f > 0.12 and 1 or f / 0.12
		wagA, wagW = 0.12, 3
		armSwing = 0
		if #r.wings == 0 then
			roll += 0.06 * sin(t * 1.3)
			dx += 0.02 * H * sin(t * 0.9)
		end
	elseif gait == "serpent" then
		-- corpo em S; parada, balança como naja
		local s = sin(TAU * ph)
		dx += 0.05 * r.width * w * s + 0.02 * H * (1 - w) * sin(t * 1.1)
		yaw += 0.13 * w * cos(TAU * ph)
		roll += 0.07 * w * s + 0.05 * (1 - w) * sin(t * 1.1)
		pitch += -0.05 * w + 0.03 * sin(t * 1.5)
		wagA, wagW = 0.14 + 0.12 * w, 1.6
	elseif gait == "slug" then
		-- estica a frente e puxa o resto
		sz = 1 + 0.09 * w * s1 + 0.015 * breath
		sy = 1 - 0.07 * w * s1 + 0.015 * breath
		dz -= 0.03 * r.len * w * s1
		wagA = 0.1
	elseif gait == "seal" then
		-- arremete com as nadadeiras e desliza de barriga
		local u = max(0, s1)
		dy += 0.07 * H * w * u
		pitch += 0.16 * w * sin(TAU * ph + 0.6)
		sz = 1 + 0.05 * w * s1
		sy = 1 - 0.05 * w * s1
		tailPitch = 0.35 * w * sin(TAU * ph - 0.8)
		wagA = 0.08
		lift = 0.4 * r.legLen
	elseif gait == "jelly" then
		-- sino contrai e solta; sobe no impulso
		local p = sin(t * (2.2 + 1.8 * w))
		sy, sz = 1 + 0.1 * p, 1 - 0.07 * p
		dy += H * (0.12 + 0.05 * sin(t * (2.2 + 1.8 * w) - 0.9))
		pitch -= 0.16 * w
	elseif gait == "swim" then
		yaw += (0.05 + 0.13 * w) * sin(TAU * ph + t * 0.6)
		roll += 0.05 * w * c1
		wagA, wagW = 0.18 + 0.25 * w, 1.5
	end

	-- ações paradas
	local rearA = 0
	if act == "look" then
		yaw += 0.26 * k * r.actSide * sin(TAU * min(1, a * 1.1))
		roll += 0.06 * k * r.actSide
	elseif act == "sniff" then
		rearA = -0.17 * k - 0.025 * k * sin(t * 13)
	elseif act == "rear" then
		rearA = (gait == "spider" and 0.22 or 0.42) * k + 0.02 * k * sin(t * 9)
		wingUp += 0.5 * k
		flapA += 0.25 * k
		flapW = max(flapW, 6 * max(0.6, slow))
	elseif act == "roar" then
		rearA = (#r.legs >= 4 and 0.16 or 0.12) * k + 0.018 * k * sin(t * 26)
		armOut += 0.5 * k
		tailPitch += 0.15 * k
	elseif act == "shake" then
		roll += 0.09 * k * sin(t * 34)
		yaw += 0.05 * k * sin(t * 34 + 1)
		wagA += 0.15 * k
	elseif act == "flap" then
		flapA, flapW, wingUp = 0.45, 13, 0.35 * k
		dy += 0.03 * H * k * abs(sin(t * 6.5))
	elseif act == "jump" then
		if a < 0.25 then
			sy *= 1 - 0.16 * smooth(a / 0.25)
		elseif a < 0.75 then
			local f = (a - 0.25) / 0.5
			dy += 0.22 * H * 4 * f * (1 - f)
			sy *= 1.08
			air = max(air, smooth(min(f, 1 - f) * 8))
		else
			sy *= 1 - 0.14 * sin(math.pi * (a - 0.75) / 0.25)
		end
	elseif act == "strike" then
		local f = a < 0.45 and -0.35 * smooth(a / 0.45) or (a < 0.6 and -0.35 + 1.35 * smooth((a - 0.45) / 0.15) or 1 - smooth((a - 0.6) / 0.4))
		dz -= 0.14 * r.len * f
		pitch -= 0.16 * f
	end

	local rootCF = CFrame.new(pos) * CFrame.Angles(0, r.yaw, 0)
	local B
	if gait == "roll" then
		local mid = Vector3.new(0, r.ground + 0.5 * H, 0)
		B = CFrame.new(0, dy, 0) * about(mid, CFrame.Angles(r.roll + pitch, yaw, roll))
		sy *= 1 + 0.02 * breath
		air = max(air, r.roll ~= 0 and 1 or 0)
	else
		B = CFrame.new(dx, dy, dz) * about(r.mid, CFrame.Angles(pitch, yaw, roll))
		if rearA ~= 0 then
			B = B * about(r.rear, CFrame.Angles(rearA, 0, 0))
		end
	end
	-- achatar/esticar a partir do chão, mantendo o volume
	local sx = 1 / math.sqrt(max(0.3, sy * sz))
	local zz = gait == "slug" and sz or (gait == "seal" and sz or sx)
	if gait == "jelly" then
		sx, zz = sz, sz
	elseif gait == "slug" or gait == "seal" then
		sx = 1
	end
	local S = Vector3.new(sx, sy, zz)
	local function sq(p)
		return Vector3.new(p.X * S.X, r.ground + (p.Y - r.ground) * S.Y, p.Z * S.Z)
	end
	local base = rootCF * B
	local changed = sx ~= 1 or sy ~= 1 or zz ~= 1

	-- corpo (e brilho)
	for _, e in ipairs(r.body) do
		local cf = CFrame.new(sq(e.cf.Position)) * e.cf.Rotation
		if e.glow and r.key == "esfera_elemental" then -- anéis girando
			cf = about(e.cf.Position, CFrame.Angles(0.25 * sin(t), t * 1.6, 0)) * cf
		end
		e.out = base * cf
		if changed then
			e.outSize = Vector3.new(e.size.X * e.ax[1]:Dot(S), e.size.Y * e.ax[2]:Dot(S), e.size.Z * e.ax[3]:Dot(S))
		else
			e.outSize = e.size
		end
	end

	-- patas
	local moveDir = Vector3.new(0, 0, -1)
	if r.key == "caranguejo_gigante" then
		moveDir = Vector3.new(1, 0, 0)
	end
	for _, g in ipairs(r.legs) do
		local along, up = footCycle(ph + g.ph, r.duty)
		local planted = g.foot + moveDir * (along * r.amp * w) + Vector3.new(0, up * lift * w, 0)
		local loose = air
		if g.front and #r.legs >= 4 and (act == "rear") then
			loose = max(loose, k)
		end
		local hip = B * sq(g.hip)
		local held = B * sq(g.foot)
		if gait == "hop" and air > 0 and r.hopU and wTarget > 0 then
			-- impulso: traseiras para trás, dianteiras para a frente
			local f = (r.hopU - 0.22) / 0.5
			held += Vector3.new(0, 0.12 * r.legLen, (g.front and -0.4 or 0.75) * r.legLen * (1 - f) * air)
		elseif gait == "fly" or gait == "hover" then
			held += Vector3.new(0, 0.15 * r.legLen, 0.35 * r.legLen * air)
		elseif act == "rear" and g.front then
			held += Vector3.new(0, 0.1 * r.legLen * k, (0.15 + 0.25 * sin(t * 9 + g.side)) * r.legLen * k)
		end
		local foot = planted:Lerp(held, loose)
		local Q = I:Lerp(B.Rotation, loose)
		local rot = between(Q * (g.hip - g.foot), hip - foot) * Q
		if gait == "roll" then
			rot = B.Rotation
		end
		local m = rootCF * CFrame.new(foot) * rot * CFrame.new(-g.foot)
		for _, e in ipairs(g.parts) do
			e.out = m * e.cf
		end
	end

	-- braços / garras
	for _, g in ipairs(r.arms) do
		local rot
		if gait == "spider" then
			-- garras: abrem e fecham, erguidas ao ameaçar
			rot = CFrame.Angles(0.08 * sin(t * 1.7 + g.side) + (act == "rear" and 0.35 * k or 0), g.side * (0.1 * sin(t * 2.3) + (act == "rear" and 0.3 * k * sin(t * 12) or 0)), 0)
		elseif g.tall then
			-- braço oposto à perna do mesmo lado
			rot = CFrame.Angles(armSwing * g.side * -cos(TAU * ph) + (act == "roar" and 0.4 * k or 0), 0, g.side * max(0, armOut))
		else
			rot = CFrame.Angles(0, 0, g.side * (0.12 * sin(t * 2.4) + 0.3 * w * sin(TAU * ph + (g.side > 0 and 0 or math.pi)) + armOut))
		end
		local m = base * CFrame.new(sq(g.pivot)) * rot * CFrame.new(-g.pivot)
		for _, e in ipairs(g.parts) do
			e.out = m * e.cf
		end
	end

	-- asas: descem com força, torcendo no caminho
	r.flap = (r.flap or r.seed) + dt * flapW
	for _, g in ipairs(r.wings) do
		local beat = sin(r.flap)
		local ang = wingUp + flapA * (beat + 0.25 * sin(2 * r.flap))
		local m = base * CFrame.new(sq(g.pivot)) * CFrame.Angles(0.35 * flapA * cos(r.flap), 0, g.side * ang) * CFrame.new(-g.pivot)
		for _, e in ipairs(g.parts) do
			e.out = m * e.cf
		end
	end

	-- cauda: onda da base para a ponta, com atraso; nas curvas fica para trás
	r.wag = (r.wag or r.seed) + dt * wagW
	local chain = base
	for i, g in ipairs(r.tail) do
		local lag = (i - 1) * 0.9
		local swing = wagA * sin(r.wag - lag + ((gait == "crawl" or gait == "swim" or gait == "serpent") and TAU * ph + math.pi or 0))
		local rot
		if g.hang then
			rot = CFrame.Angles(0.12 * sin(t * 2.1 - lag) + 0.3 * w, 0, 0.12 * sin(t * 1.7 - lag * 1.6))
		elseif g.up then
			local curl = gait == "spider" and (act == "rear" and -0.45 * k * max(0, sin(t * 7)) or 0) or 0
			rot = CFrame.Angles(0.06 * sin(t * 1.9 - lag) + curl, 0, swing * 0.6)
		else
			rot = CFrame.Angles(tailPitch + 0.05 * sin(t * 1.4 * slow - lag), swing - clamp(r.turn * 0.08, -0.3, 0.3), 0)
		end
		local parent = g.hang and base or chain
		local pv = i == 1 and sq(g.pivot) or g.pivot
		chain = parent * CFrame.new(pv) * rot * CFrame.new(-g.pivot)
		for _, e in ipairs(g.parts) do
			e.out = chain * e.cf
		end
	end
	return base
end

-- longe da câmera: tudo na posição de repouso
function PetMotion.Rest(r, pos)
	r.pos = pos
	local rootCF = CFrame.new(pos) * CFrame.Angles(0, r.yaw or 0, 0)
	for _, e in ipairs(r.parts) do
		e.out = rootCF * e.cf
		e.outSize = e.size
	end
	return rootCF
end

return PetMotion
