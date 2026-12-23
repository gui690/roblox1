--!nocheck
-- Constrói as criaturas em blocos (voxel "robusto") a partir de Creatures (por def.key).
-- Formatos reutilizáveis: quad (mamíferos, dinos, dragões), biped, bird, serpent, blob, star.
-- Todos olham para -Z; PrimaryPart = "Root" (ancorado), demais peças soldadas nele.
local Creatures = require(script.Parent.Creatures)

local PetModels = {}

local BLACK = Color3.fromRGB(25, 22, 30)
local WHITE = Color3.fromRGB(255, 255, 255)
local NEON = Enum.Material.Neon
local SMOOTH = Enum.Material.SmoothPlastic
local roundOff -- definida abaixo
local Config
local function cfg()
	if Config == nil then
		local ok, result = pcall(require, script.Parent.Config)
		Config = ok and result or false
	end
	return Config or nil
end
local LEGACY_RARITY = { ["Comum"] = 1, ["Incomum"] = 2, ["Raro"] = 3, ["Épico"] = 4, ["Lendário"] = 5, ["Mítico"] = 6, ["Secreto"] = 7, ["Supremo"] = 8, ["Celestial"] = 9 }

-- contexto de construção (uma construção por vez, sem yields)
local M, S = nil, 1

local function P(name, x, y, z, cf, color, mat)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(x * S, y * S, z * S)
	p.CFrame = cf
	p.Color = color
	p.Material = mat or SMOOTH
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = M
	return p
end

local function C(x, y, z, rx, ry, rz)
	return CFrame.new(x * S, y * S, z * S) * CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
end

local SIDES = { -1, 1 }

local function eyes(headCF, fz, sp, h, sc, glowing, col)
	for _, sd in ipairs(SIDES) do
		local e = headCF * C(sd * sp, h, -fz - 0.02)
		-- olhos grandes e brilhantes (estilo fofo)
		local eye = P("Eye", 0.08, 0.42 * sc, 0.42 * sc, e * CFrame.Angles(0, math.rad(90), 0), glowing and col or BLACK, glowing and NEON or nil)
		eye.Shape = Enum.PartType.Cylinder
		if not glowing then
			P("Shine", 0.13 * sc, 0.13 * sc, 0.03, e * C(0.07 * sc, 0.09 * sc, -0.05), WHITE, NEON)
			P("Shine", 0.06 * sc, 0.06 * sc, 0.03, e * C(-0.08 * sc, -0.08 * sc, -0.05), WHITE, NEON)
		end
	end
end

local function starDots(pos, col)
	for i, v in ipairs(pos) do
		P("StarDot", 0.16, 0.16, 0.16, C(v[1], v[2], v[3], 45, 45, 0), col, NEON)
	end
end

----------------------------------------------------------------------
-- Quadrúpede (também grifo, dino, dragão)
----------------------------------------------------------------------
local function quad(c, a, c2, glow, p)
	local L, H, W, hs = p.len or 1, p.legH or 1, p.w or 1, (p.head or 1) * 1.3 -- cabeça grande (fofo)
	local gm = glow and NEON or nil
	local dark = c:Lerp(BLACK, 0.25)
	local root = P("Root", 1.5 * W, 1.2, 2 * L, C(0, 0, 0), c)
	P("Back", 1.2 * W, 0.25, 1.7 * L, C(0, 0.7, 0), c:Lerp(WHITE, 0.06))
	P("Belly", 1.2 * W, 0.2, 1.6 * L, C(0, -0.65, 0), c2)
	-- pernas
	local lx = p.flat and 0.9 * W or 0.5 * W
	local lz = L - 0.35
	for _, sx in ipairs(SIDES) do
		for _, sz in ipairs(SIDES) do
			P("Leg", 0.45, 0.1 + 0.7 * H, 0.45, C(sx * lx, -0.55 - 0.35 * H, sz * lz), dark)
			P("Paw", 0.52, 0.22, 0.58, C(sx * lx, -0.61 - 0.7 * H, sz * lz - 0.05), p.flat and c or c2:Lerp(dark, 0.5))
		end
	end
	-- pescoço + cabeça
	local neck = p.neck or 0
	local headCF = C(0, 0.55 + neck, -L - 0.45)
	if neck > 0.2 then
		P("Neck", 0.75 * hs, 0.7 + neck, 0.75, C(0, 0.35 + neck * 0.5, -L + 0.05, -20, 0, 0), c)
	end
	P("Head", 1.1 * hs, 1.0 * hs, 1.0 * hs, headCF, p.headC or c)
	local fz = 0.5 * hs
	local sn = p.snout or 1
	if p.beak then
		P("Beak", 0.42, 0.35, 0.55, headCF * C(0, -0.05, -fz - 0.25), a)
		P("BeakTip", 0.3, 0.22, 0.25, headCF * C(0, -0.22, -fz - 0.5, 20, 0, 0), a:Lerp(BLACK, 0.2))
	elseif p.trunk then
		P("Trunk", 0.38, 0.9, 0.38, headCF * C(0, -0.55, -fz - 0.15), c)
		P("Trunk2", 0.3, 0.55, 0.3, headCF * C(0, -1.1, -fz - 0.05, 20, 0, 0), c)
	else
		P("Snout", 0.72 * hs, 0.45, 0.45 * sn, headCF * C(0, -0.2, -fz - 0.225 * sn), c2:Lerp(c, 0.45))
		P("Nose", 0.28, 0.16, 0.08, headCF * C(0, -0.03, -fz - 0.45 * sn - 0.02), BLACK)
		if p.fangs then
			for _, sd in ipairs(SIDES) do
				P("Fang", 0.1, 0.2, 0.1, headCF * C(sd * 0.22, -0.48, -fz - 0.4 * sn + 0.05), WHITE)
			end
		end
	end
	eyes(headCF, fz, 0.27 * hs, 0.1 * hs, hs * 0.85, p.eyesGlow, a)
	-- rachaduras de lava pelo corpo
	if p.lava then
		for _, sd in ipairs(SIDES) do
			P("Crack", 0.06, 0.1, 1.4 * L, C(sd * 0.76 * W, 0.15, 0, 25, 0, 0), a, NEON)
			P("Crack", 0.06, 0.1, 0.9 * L, C(sd * 0.76 * W, -0.25, 0.3, -30, 0, 0), a, NEON)
		end
		P("Crack", 0.1, 0.06, 1.3 * L, C(0.15, 0.84, 0, 0, 20, 0), a, NEON)
	end
	-- orelhas
	local ears = p.ears
	for _, sd in ipairs(SIDES) do
		if ears == "point" then
			local e = headCF * C(sd * 0.34 * hs, 0.6 * hs, 0.15, 0, 0, sd * -12)
			P("Ear", 0.3, 0.45, 0.2, e, c)
			P("EarIn", 0.15, 0.28, 0.05, e * C(0, -0.03, -0.11), c2)
		elseif ears == "round" then
			P("Ear", 0.36, 0.3, 0.2, headCF * C(sd * 0.42 * hs, 0.55 * hs, 0.1), c)
		elseif ears == "long" then
			local e = headCF * C(sd * 0.24, 0.95, 0.12, -8, 0, sd * -6)
			P("Ear", 0.27, 1.0, 0.2, e, c)
			P("EarIn", 0.13, 0.75, 0.05, e * C(0, -0.03, -0.11), a)
		elseif ears == "big" then
			P("Ear", 0.15, 1.0, 0.85, headCF * C(sd * 0.65 * hs, 0, 0.25, 0, sd * 20, 0), c:Lerp(BLACK, 0.1))
		end
	end
	-- chifres
	local horn = p.horn
	if horn == "antler" then
		for _, sd in ipairs(SIDES) do
			local st = headCF * C(sd * 0.3, 0.75, 0.15, 0, 0, sd * -20)
			P("Antler", 0.15, 0.8, 0.15, st, a, gm)
			P("AntlerB", 0.5, 0.13, 0.13, st * C(sd * 0.22, 0.15, 0, 0, 0, sd * 35), a, gm)
			P("AntlerT", 0.13, 0.5, 0.13, st * C(sd * 0.08, 0.6, -0.1, -20, 0, sd * -15), a, gm)
		end
	elseif horn == "horns" then
		for _, sd in ipairs(SIDES) do
			local b = headCF * C(sd * 0.35 * hs, 0.55 * hs, 0.25, -35, 0, sd * -20)
			P("Horn", 0.22, 0.55, 0.22, b, a, gm)
			P("HornTip", 0.14, 0.42, 0.14, b * C(0, 0.42, 0.1, -25, 0, 0), a:Lerp(WHITE, 0.35), gm)
		end
	elseif horn == "uni" then
		local h = headCF * C(0, 0.7, -0.25, -25, 0, 0)
		P("Horn", 0.24, 0.5, 0.24, h, a, NEON)
		P("HornTip", 0.13, 0.42, 0.13, h * C(0, 0.42, 0), WHITE, NEON)
	elseif horn == "tri" then
		P("Frill", 1.7 * hs, 1.3 * hs, 0.25, headCF * C(0, 0.6, 0.5, -25, 0, 0), c2)
		P("FrillEdge", 1.9 * hs, 0.22, 0.22, headCF * C(0, 1.2 * hs, 0.78, -25, 0, 0), a, gm)
		for _, sd in ipairs(SIDES) do
			P("Horn", 0.2, 0.9, 0.2, headCF * C(sd * 0.3, 0.5, -0.3, -65, 0, 0), Color3.fromRGB(245, 240, 225))
		end
		P("NoseHorn", 0.18, 0.4, 0.18, headCF * C(0, 0.1, -fz - 0.35 * sn, -30, 0, 0), Color3.fromRGB(245, 240, 225))
	elseif horn == "tusk" then
		local tl = p.tuskLen or 1
		for _, sd in ipairs(SIDES) do
			local t = headCF * C(sd * 0.32, -0.5, -fz - 0.25 * tl, 25, 0, 0)
			P("Tusk", 0.16, 0.16, 0.6 * tl, t, p.trunk and Color3.fromRGB(250, 245, 230) or a)
			P("TuskTip", 0.13, 0.13, 0.35 * tl, t * C(0, 0.12 * tl, -0.4 * tl, -45, 0, 0), WHITE, p.trunk and gm or nil)
		end
	end
	-- crina
	if p.mane then
		local mc = p.maneC or a
		P("Mane", 0.45 * W + 0.2, 0.55, 0.9, headCF * C(0, 0.45, 0.5), mc, p.maneC and nil or gm)
		P("Mane2", 0.4 * W + 0.2, 0.35, 1.1 * L, C(0, 0.95, -0.4 * L), mc, p.maneC and nil or gm)
	end
	-- cauda
	local tail = p.tail
	if tail == "short" then
		P("Tail", 0.3, 0.3, 0.35, C(0, 0.4, L + 0.1, -30, 0, 0), c)
	elseif tail == "puff" then
		P("Tail", 0.45, 0.45, 0.35, C(0, 0.2, L + 0.12), c2)
	elseif tail == "bushy" then
		local t = C(0, 0.35, L + 0.35, -30, 0, 0)
		P("Tail", 0.45, 0.45, 0.8, t, c)
		P("TailTip", 0.5, 0.5, 0.4, t * C(0, 0, 0.55), c2)
	elseif tail == "long" or tail == "tuft" or tail == "flame" then
		local t = C(0, 0.3, L + 0.4, -20, 0, 0)
		P("Tail", 0.25, 0.25, 0.9, t, c)
		local t2 = t * C(0, 0.1, 0.75, -25, 0, 0)
		P("Tail2", 0.2, 0.2, 0.7, t2, tail == "long" and (p.mane and a or c) or c, tail == "long" and p.mane and gm or nil)
		if tail ~= "long" then
			P("TailTip", 0.42, 0.5, 0.42, t2 * C(0, 0.05, 0.45), tail == "flame" and a or c2, tail == "flame" and NEON or gm)
		end
	elseif tail == "croc" then
		local t1 = C(0, 0.05, L + 0.55, 8, 0, 0)
		P("Tail", 0.85 * W, 0.6, 1.2, t1, c)
		local t2 = t1 * C(0, -0.05, 1.05)
		P("Tail2", 0.55 * W, 0.45, 1.0, t2, c)
		P("TailTip", 0.3, 0.3, 0.8, t2 * C(0, -0.03, 0.85), p.wings == "bat" and a or c, p.wings == "bat" and gm or nil)
	end
	-- espinhos nas costas
	local n = p.spikes or 0
	for i = 1, n do
		local z = n > 1 and (-0.85 * L + (i - 1) * (1.7 * L + 0.6) / (n - 1)) or 0
		local sz = 0.28 + 0.1 * math.sin(math.pi * (i - 0.5) / n)
		P("Spike", sz, sz, sz, C(0, 0.85 + (z > L and -0.45 or 0), z, 0, 0, 45), a, gm)
	end
	-- asas
	if p.wings then
		local bat = p.wings == "bat"
		local wc = bat and a:Lerp(c, 0.45) or c2
		for _, sd in ipairs(SIDES) do
			local w = C(sd * (0.75 * W + 0.7), 0.85, -0.25, 0, sd * -8, sd * 28)
			P("Wing", 1.5, 0.14, 1.1, w, wc, bat and nil or gm)
			P("WingTip", 0.95, 0.12, 0.75, w * C(sd * 1.05, 0, 0.15, 0, 0, sd * 18), bat and a or wc:Lerp(WHITE, 0.4), gm)
			P("WingBone", 2.0, 0.2, 0.2, w * C(sd * 0.3, 0.06, -0.5), bat and c or a, bat and nil or gm)
		end
	end
	-- manchas / estrelas
	if p.spots then
		for i, v in ipairs({ { -0.35, -0.4 }, { 0.3, 0.15 }, { -0.15, 0.55 } }) do
			P("Spot", 0.34, 0.06, 0.34, C(v[1] * W, 0.85, v[2] * L), glow and a or c2, gm)
		end
	end
	if p.stars then
		starDots({ { -0.4 * W, 0.9, -0.3 }, { 0.35 * W, 0.9, 0.4 }, { 0.78 * W, 0.2, 0 }, { -0.78 * W, 0.1, 0.5 } }, a)
	end
	return root
end

----------------------------------------------------------------------
-- Bípede (yeti, golem, ent)
----------------------------------------------------------------------
local function biped(c, a, c2, glow, p)
	local W = p.w or 1
	local gm = glow and NEON or nil
	local dark = c:Lerp(BLACK, 0.25)
	local root = P("Root", 1.5 * W, 1.6, 1.1, C(0, 0, 0), c)
	P("Belly", 1.0 * W, 1.1, 0.1, C(0, -0.1, -0.58), c2)
	local headCF = C(0, 1.3, -0.05)
	P("Head", 1.15, 1.0, 1.0, headCF, c)
	eyes(headCF, 0.5, 0.26, 0.12, 1.05, p.eyesGlow, a)
	P("Mouth", 0.5, 0.12, 0.05, headCF * C(0, -0.25, -0.52), BLACK)
	if p.fangs then
		for _, sd in ipairs(SIDES) do
			P("Fang", 0.12, 0.2, 0.08, headCF * C(sd * 0.17, -0.35, -0.53), WHITE)
		end
	end
	if p.horn == "horns" then
		for _, sd in ipairs(SIDES) do
			local b = headCF * C(sd * 0.5, 0.45, 0.1, 0, 0, sd * -50)
			P("Horn", 0.24, 0.5, 0.24, b, a, gm)
			P("HornTip", 0.16, 0.4, 0.16, b * C(0, 0.38, 0, 0, 0, sd * 40), a:Lerp(WHITE, 0.4), gm)
		end
	end
	for _, sd in ipairs(SIDES) do
		local ac = C(sd * (0.75 * W + 0.28), 0.05, 0, 0, 0, sd * 8)
		P("Arm", 0.52, 1.4, 0.58, ac, c)
		P("Hand", 0.58, 0.42, 0.62, ac * C(0, -0.88, -0.05), p.rocky and dark or c2)
		P("Leg", 0.6, 0.7, 0.6, C(sd * 0.4 * W, -1.1, 0), dark)
		P("Foot", 0.66, 0.22, 0.82, C(sd * 0.4 * W, -1.52, -0.1), p.rocky and dark or c2)
	end
	if p.furry then
		P("Fur", 1.7 * W, 0.35, 1.25, C(0, 0.65, 0), c)
		P("Fur2", 1.6 * W, 0.3, 1.2, C(0, -0.62, 0), c:Lerp(c2, 0.3))
		P("Brow", 1.2, 0.22, 0.25, headCF * C(0, 0.3, -0.42), c)
	end
	if p.rocky then
		for _, sd in ipairs(SIDES) do
			P("Rock", 0.75, 0.5, 0.75, C(sd * (0.75 * W + 0.25), 0.8, 0, 0, 0, sd * -15), dark)
			P("Crack", 0.1, 0.9, 0.05, C(sd * 0.35, 0.05, -0.57, 0, 0, sd * 15), a, NEON)
		end
		P("HeadCrack", 0.5, 0.08, 0.05, headCF * C(0.1, 0.3, -0.52, 0, 0, 20), a, NEON)
	end
	if p.core then
		P("Core", 0.45, 0.45, 0.15, C(0, 0.2, -0.64, 0, 0, 45), a, NEON)
	end
	if p.leaves then
		for i = 0, 4 do
			local ang = i * 72
			local r = math.rad(ang)
			P("Leaf", 0.6, 0.3, 0.6, headCF * C(math.cos(r) * 0.4, 0.62 + (i % 2) * 0.15, math.sin(r) * 0.4, 0, ang, 15), a, i % 2 == 0 and gm or nil)
		end
		for _, sd in ipairs(SIDES) do
			local b = C(sd * 0.6 * W, 1.15, 0.35, 0, 0, sd * -30)
			P("Branch", 0.22, 1.0, 0.22, b, c)
			P("Leaves", 0.9, 0.65, 0.9, b * C(0, 0.6, 0, 0, 30, 0), c2)
			P("Leaves2", 0.6, 0.45, 0.6, b * C(sd * 0.1, 1.0, 0, 0, 10, 0), a, gm)
		end
		P("Moss", 1.55 * W, 0.15, 1.15, C(0, 0.85, 0), c2)
	end
	return root
end

----------------------------------------------------------------------
-- Ave
----------------------------------------------------------------------
local function bird(c, a, c2, glow, p)
	local gm = glow and NEON or nil
	local up = p.upright
	local h = up and 1.7 or 1.3
	local wc = c:Lerp(a, 0.25)
	local root = P("Root", 1.4, h, 1.5, C(0, 0, 0), c)
	P("Belly", 1.0, h - 0.4, 0.1, C(0, -0.1, -0.76), c2)
	local headCF = up and C(0, 1.25, -0.1) or C(0, 0.8, -0.7)
	P("Head", 1.3, 1.2, 1.2, headCF, c)
	local fz = 0.6
	if p.disc then
		P("Disc", 0.9, 0.75, 0.06, headCF * C(0, 0, -0.5), c2)
		fz = 0.53
	end
	eyes(headCF, fz, 0.3, 0.12, 1.15, p.eyesGlow, a)
	P("Beak", 0.32, 0.24, 0.38, headCF * C(0, -0.14, -fz - 0.18), a)
	P("BeakTip", 0.2, 0.14, 0.2, headCF * C(0, -0.26, -fz - 0.35), a:Lerp(BLACK, 0.2))
	for _, sd in ipairs(SIDES) do
		if p.spread then
			local w = C(sd * 1.15, 0.45, 0.15, 0, 0, sd * 22)
			P("Wing", 1.3, 0.18, 1.0, w, wc, gm)
			P("WingTip", 1.0, 0.14, 0.8, w * C(sd * 1.05, 0, 0.15, 0, 0, sd * 15), a, gm)
			P("Feather", 1.1, 0.1, 0.35, w * C(sd * 0.25, -0.05, 0.62), c2, gm)
		elseif up then
			P("Wing", 0.18, 1.1, 0.5, C(sd * 0.78, -0.05, 0, 0, 0, sd * -15), c)
		else
			local w = C(sd * 0.78, 0, 0.1, 0, 0, sd * -8)
			P("Wing", 0.2, 1.0, 1.25, w, wc)
			P("WingTip", 0.16, 0.5, 0.6, w * C(0, -0.35, 0.5), c2)
		end
		if up then
			P("Foot", 0.45, 0.15, 0.55, C(sd * 0.35, -h / 2 - 0.07, -0.25), a)
		else
			P("Leg", 0.15, 0.45, 0.15, C(sd * 0.35, -h / 2 - 0.2, 0), a:Lerp(BLACK, 0.2))
			P("Foot", 0.35, 0.12, 0.45, C(sd * 0.35, -h / 2 - 0.45, -0.12), a)
		end
		if p.tufts then
			P("Tuft", 0.22, 0.42, 0.2, headCF * C(sd * 0.38, 0.6, 0.1, 0, 0, sd * -20), wc)
		end
	end
	if p.fan then
		for i = -1, 1 do
			P("TailF", 0.3, 0.12, 1.1, C(i * 0.25, 0.1, 1.05, -25, i * -18, 0), i == 0 and a or wc, gm)
		end
	else
		P("Tail", 0.7, 0.18, 0.5, C(0, up and -0.6 or -0.05, 0.9, -20, 0, 0), wc)
	end
	local n = p.crest or 0
	for i = 1, n do
		local o = i - (n + 1) / 2
		P("Crest", 0.15, 0.5, 0.15, headCF * C(o * 0.15, 0.6, 0.1 + math.abs(o) * 0.1, -30, 0, o * -20), a, gm)
	end
	if p.spots then
		for _, v in ipairs({ { -0.3, 0.66, 0.2 }, { 0.3, 0.66, -0.1 }, { 0, 0.66, 0.5 } }) do
			P("Spot", 0.22, 0.05, 0.22, C(v[1], v[2], v[3]), c2)
		end
	end
	if p.flames then
		P("Flame", 0.55, 0.7, 0.55, C(0, 0.8, 0.35, 0, 45, 0), a, NEON)
		P("Flame2", 0.35, 0.5, 0.35, C(0, 1.25, 0.5, 0, 45, 0), WHITE:Lerp(a, 0.5), NEON)
	end
	if p.stars then
		starDots({ { 0.72, 0.3, 0.2 }, { -0.72, -0.1, 0.4 }, { 0.2, 0.68, 0.3 } }, a)
	end
	return root
end

----------------------------------------------------------------------
-- Serpente (corpo em segmentos, cabeça erguida)
----------------------------------------------------------------------
local function serpent(c, a, c2, glow, p)
	local gm = glow and NEON or nil
	local n = p.segs or 7
	local root
	for i = 1, n do
		local r = 0.95 - 0.5 * (i - 1) / (n - 1)
		local y = i == 1 and 0.75 or (r / 2 - 0.45)
		local cf = C(math.sin(i * 1.1) * 0.55, y, -0.4 + (i - 2) * 0.7, i == 1 and -35 or 0, math.cos(i * 1.1) * 25, 0)
		local seg = P(i == 3 and "Root" or "Seg", r, r, 0.85, cf, c)
		if i == 3 then
			root = seg
		end
		if p.bands then
			P("Band", r * 0.5, 0.06, 0.3, cf * C(0, r / 2 + 0.02, 0), a, gm)
		end
		P("Under", r * 0.8, 0.06, 0.7, cf * C(0, -r / 2 - 0.02, 0), c2)
	end
	local headCF = C(0, 1.45, -1.0)
	P("Head", 1.0, 0.7, 1.1, headCF, c)
	P("Jaw", 0.85, 0.25, 0.9, headCF * C(0, -0.45, -0.05), c2)
	eyes(headCF, 0.55, 0.28, 0.12, 1, glow, a)
	P("Tongue", 0.12, 0.05, 0.45, headCF * C(0, -0.36, -0.75), Color3.fromRGB(230, 60, 90))
	for _, sd in ipairs(SIDES) do
		P("Fang", 0.09, 0.2, 0.09, headCF * C(sd * 0.25, -0.38, -0.48), WHITE)
		if p.frill then
			P("Frill", 0.12, 1.05, 0.85, headCF * C(sd * 0.62, 0.15, 0.35, 0, sd * -25, sd * -22), a, gm)
		end
	end
	if p.frill then
		P("Fin", 0.12, 0.6, 0.8, headCF * C(0, 0.55, 0.3, -15, 0, 0), a, gm)
	end
	return root
end

----------------------------------------------------------------------
-- Blob (sapo, foca, slime, lesma)
----------------------------------------------------------------------
local function blob(c, a, c2, glow, p)
	local gm = glow and NEON or nil
	local root = P("Root", 1.9, 1.5, 1.7, C(0, 0, 0), c, glow and Enum.Material.Glass or nil)
	P("Top", 1.4, 0.35, 1.3, C(0, 0.88, 0), c)
	P("Bottom", 1.7, 0.3, 1.5, C(0, -0.85, 0), c:Lerp(BLACK, 0.1))
	P("Belly", 1.2, 0.8, 0.08, C(0, -0.25, -0.86), c2)
	if p.frog then
		for _, sd in ipairs(SIDES) do
			local bump = C(sd * 0.5, 0.95, -0.4)
			P("EyeBump", 0.6, 0.55, 0.6, bump, c)
			P("Eye", 0.3, 0.32, 0.06, bump * C(0, 0.02, -0.32), BLACK)
			P("Shine", 0.1, 0.11, 0.03, bump * C(0.06, 0.09, -0.36), WHITE, NEON)
			P("Thigh", 0.5, 0.55, 0.95, C(sd * 0.98, -0.5, 0.3), c)
			P("Foot", 0.6, 0.15, 0.6, C(sd * 1.05, -0.95, -0.15), a)
			P("Hand", 0.35, 0.15, 0.4, C(sd * 0.55, -0.95, -0.85), a)
		end
		P("Mouth", 1.2, 0.08, 0.05, C(0, 0.05, -0.93), c:Lerp(BLACK, 0.5))
		for _, v in ipairs({ { -0.4, 0.3 }, { 0.35, 0.5 } }) do
			P("Spot", 0.3, 0.06, 0.3, C(v[1], 1.07, v[2]), c2)
		end
		return root
	end
	eyes(C(0, 0.15, 0), 0.92, 0.42, 0.1, 1.2, false, a)
	P("Mouth", 0.4, 0.1, 0.06, C(0, -0.2, -0.94), c:Lerp(BLACK, 0.5))
	if p.seal then
		P("Nose", 0.24, 0.14, 0.06, C(0, -0.06, -0.95), BLACK)
		for _, sd in ipairs(SIDES) do
			P("Flipper", 0.7, 0.14, 0.45, C(sd * 1.1, -0.75, -0.3, 0, sd * 25, sd * -15), c:Lerp(BLACK, 0.15))
			P("Whisker", 0.5, 0.04, 0.04, C(sd * 0.45, -0.1, -0.95, 0, 0, sd * 10), WHITE)
		end
		P("TailFin", 1.0, 0.14, 0.5, C(0, -0.82, 1.05), c:Lerp(BLACK, 0.15))
	end
	if p.drips or p.cracks then
		for _, v in ipairs({ { -0.55, -0.55 }, { 0.6, -0.65 }, { 0.1, -0.7 } }) do
			P("Drip", 0.3, 0.45, 0.12, C(v[1], v[2], -0.92), a, NEON)
		end
		P("Crack", 0.1, 0.06, 1.2, C(0.3, 1.07, 0, 0, 30, 0), a, NEON)
		P("Crack2", 0.1, 0.06, 0.9, C(-0.35, 1.07, 0.1, 0, -40, 0), a, NEON)
		P("Shell", 1.1, 0.6, 1.0, C(0, 1.2, 0.3, 15, 0, 0), c2)
		P("ShellTop", 0.6, 0.4, 0.6, C(0, 1.55, 0.4, 15, 0, 0), c2:Lerp(a, 0.3))
	end
	if p.innerStar then
		root.Transparency = 0.35
		for i = 0, 4 do
			P("InnerStar", 0.32, 0.55, 0.2, C(0, 0, 0.1, 0, 0, i * 72) * C(0, 0.3, 0), a, NEON)
		end
		P("InnerStarCore", 0.4, 0.4, 0.2, C(0, 0, 0.1, 0, 0, 45), a, NEON)
	end
	if p.stars then
		P("Antenna", 0.12, 0.6, 0.12, C(0.05, 1.3, 0, 0, 0, -10), c2)
		P("AntennaStar", 0.36, 0.36, 0.36, C(0.15, 1.7, 0, 45, 0, 45), a, NEON)
		starDots({ { -0.6, 0.6, -0.5 }, { 0.75, 0.3, 0.2 }, { -0.3, 0.9, 0.5 } }, a)
	end
	if glow then
		P("Core", 1.0, 0.8, 0.9, C(0, -0.05, 0), a, NEON)
	end
	return root
end

----------------------------------------------------------------------
-- Estrela viva (espírito flutuante)
----------------------------------------------------------------------
local function star(c, a, c2, glow, p)
	local gm = glow and NEON or nil
	local root = P("Root", 1.6, 1.6, 0.8, C(0, 0, 0), c, gm)
	P("Diamond", 1.6, 1.6, 0.7, C(0, 0, 0, 0, 0, 45), c, gm)
	P("Puff", 1.3, 1.3, 1.0, C(0, 0, 0), c:Lerp(WHITE, 0.15))
	for i = 0, 4 do
		local pc = C(0, 0, 0, 0, 0, i * 72) * C(0, 1.15, 0)
		P("Point", 0.62, 0.8, 0.62, pc, c:Lerp(WHITE, 0.15), gm)
		P("PointTip", 0.34, 0.45, 0.4, pc * C(0, 0.55, 0), a, gm)
	end
	eyes(C(0, 0.05, 0), 0.5, 0.32, 0, 1, false, a)
	P("Mouth", 0.3, 0.1, 0.05, C(0, -0.32, -0.53), BLACK)
	for i = 0, 7 do
		local r = math.rad(i * 45)
		P("Halo", 0.5, 0.12, 0.2, C(math.cos(r) * 1.9, math.sin(r) * 1.9, 0.3, 0, 0, i * 45 + 90), a, NEON)
	end
	return root
end

local PLANS = { quad = quad, biped = biped, bird = bird, serpent = serpent, blob = blob, star = star }

-- spec para defs antigas / chaves desconhecidas
local function legacySpec(def)
	local shape = def.shape or "blob"
	local p = { ears = def.ears or "point", tail = "short" }
	local plan = "blob"
	if shape == "bird" then
		plan = "bird"
	elseif shape == "star" then
		plan = "star"
	elseif shape == "quad" or shape == "dragon" then
		plan = "quad"
		if def.horns then
			p.horn = "antler"
		end
		if def.horn then
			p.horn, p.mane = "uni", true
		end
		if shape == "dragon" then
			p = { horn = "horns", wings = "bat", tail = "croc", spikes = 3, neck = 0.4, snout = 1.3 }
		end
	end
	return {
		plan = plan,
		size = def.size or 1,
		c = def.color or WHITE,
		a = def.accent or BLACK,
		c2 = (def.color or WHITE):Lerp(WHITE, 0.4),
		glow = def.glow,
		rarity = LEGACY_RARITY[def.rarity] or tonumber(def.rarity) or 1,
		p = p,
	}
end

local function specOf(def)
	return (def and (Creatures.ByKey[def.key] or Creatures.ByKey[def.mesh])) or legacySpec(def or {})
end

-- Modelo 3D próprio (importado no Studio): ReplicatedStorage.PetMeshes.<chave do pet>
-- Pode ser um Model ou uma MeshPart. Ele é centralizado num Root invisível, virado para -Z
-- e escalado para a altura do pet de blocos (~2.6 * size). Sem modelo, usa o de blocos.
-- Também aceita um arquivo com várias criaturas (ex.: criaturas.rbxm do Blender): peças
-- chamadas <chave>__<Parte>; Leg/Arm/Wing/Tail são animadas e Glow vira neon.
local LIMB_NAMES = { "Leg", "Arm", "Wing", "Tail", "Glow" }
local prefixed -- [chave] = { peças }

-- Criaturas com ossos (assets/models/*_ossos.glb): Model importado com a malha <chave>__Body e
-- Bones. Têm preferência sobre as versões de peças soltas; quem dobra os ossos é o PetAnimator.
local function riggedModel(p, folder)
	local a = p.Parent
	while a and a ~= folder and a:IsA("Model") do
		if a:FindFirstChildWhichIsA("Bone", true) then
			return a
		end
		a = a.Parent
	end
	return nil
end

local rigged -- [chave] = Model importado
local function riggedSource(folder, key)
	if not rigged then
		rigged = {}
		for _, d in ipairs(folder:GetDescendants()) do
			local k = d:IsA("BasePart") and string.match(d.Name, "^(.-)__Body")
			local m = k and riggedModel(d, folder)
			if m then
				rigged[k] = m
			end
		end
	end
	return rigged[key]
end
local function prefixedParts(folder, key)
	if not prefixed then
		prefixed = {}
		for _, d in ipairs(folder:GetDescendants()) do
			if d:IsA("BasePart") then
				local k = string.match(d.Name, "^(.-)__")
				if k and k ~= "" and not riggedModel(d, folder) then
					prefixed[k] = prefixed[k] or {}
					table.insert(prefixed[k], d)
				end
			end
		end
	end
	return prefixed[key]
end

-- peça <chave>__<Parte>: troca o nome pelo que o PetAnimator conhece (Leg/Arm/Wing/Tail/Body)
-- e deixa o Glow em neon. Peças sem "__" ficam como estão.
local function preparePart(c, spec)
	local part = string.match(c.Name, "^.-__(.+)$")
	if not part then
		return
	end
	c.Name = "Body"
	for _, n in ipairs(LIMB_NAMES) do
		if string.sub(part, 1, #n) == n then
			c.Name = n
			break
		end
	end
	if c.Name == "Glow" then
		c.Material = NEON
		c.Color = spec.a or WHITE
		pcall(function()
			c.TextureID = ""
		end)
		for _, sa in ipairs(c:GetChildren()) do
			if sa:IsA("SurfaceAppearance") then
				sa:Destroy()
			end
		end
	end
end

-- a criatura já tem o modelo com ossos importado?
function PetModels.HasBones(def)
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("PetMeshes")
	return folder ~= nil and def ~= nil and riggedSource(folder, def.mesh or def.key) ~= nil
end

local function customRig(src, def, spec)
	local clone = src:Clone()
	-- vira a frente para -Z: o lado direito (patas/braços R) tem que ficar em +X
	local l, r
	for _, b in ipairs(clone:GetDescendants()) do
		if b:IsA("Bone") then
			if string.match(b.Name, "^LegL.*1$") or b.Name == "ArmL1" then
				l = l or b.WorldPosition
			elseif string.match(b.Name, "^LegR.*1$") or b.Name == "ArmR1" then
				r = r or b.WorldPosition
			end
		end
	end
	if l and r then
		local d = r - l
		-- pernas de pares diferentes podem vir misturadas: arredonda para 90 graus
		local yaw = math.floor(math.atan2(-d.Z, d.X) / (math.pi / 2) + 0.5) * (math.pi / 2)
		clone:PivotTo(CFrame.Angles(0, -yaw, 0) * clone:GetPivot())
	end
	local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	local model = Instance.new("Model")
	model.Name = def.name or spec.name or "Pet"
	local keep = {}
	for _, p in ipairs(clone:GetDescendants()) do
		if p:IsA("BasePart") then
			table.insert(keep, p)
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
			if p:IsA("MeshPart") and string.find(p.Name, "__", 1, true) then
				preparePart(p, spec)
				local cf, sz = p.CFrame, p.Size
				local ext = Vector3.new(
					0.5 * (math.abs(cf.XVector.X) * sz.X + math.abs(cf.YVector.X) * sz.Y + math.abs(cf.ZVector.X) * sz.Z),
					0.5 * (math.abs(cf.XVector.Y) * sz.X + math.abs(cf.YVector.Y) * sz.Y + math.abs(cf.ZVector.Y) * sz.Z),
					0.5 * (math.abs(cf.XVector.Z) * sz.X + math.abs(cf.YVector.Z) * sz.Y + math.abs(cf.ZVector.Z) * sz.Z)
				)
				mn, mx = mn:Min(cf.Position - ext), mx:Max(cf.Position + ext)
			else
				-- RootPart do importador: guarda os ossos; as juntas dela com as malhas têm que ficar
				p.Transparency = 1
				p.Size = Vector3.new(0.05, 0.05, 0.05)
			end
		end
	end
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.CanCollide, root.CanQuery, root.CanTouch = false, false, false
	root.Anchored = true
	root.CFrame = CFrame.new((mn + mx) / 2)
	root.Parent = model
	for _, p in ipairs(keep) do
		p.Parent = model
	end
	clone:Destroy()
	model.PrimaryPart = root
	local c0 = cfg()
	local target = (c0 and c0.PetBaseHeight or 2.6) * (def.size or spec.size or 1)
	pcall(function()
		model:ScaleTo(target / math.max(0.1, mx.Y - mn.Y))
	end)
	model:SetAttribute("CustomMesh", true)
	model:SetAttribute("Rigged", true)
	return model, root
end

local function customMesh(def, spec)
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("PetMeshes")
	if not folder or not def or not def.key then
		return nil
	end
	local meshKey = def.mesh or def.key
	local rigSrc = riggedSource(folder, meshKey)
	if rigSrc then
		return customRig(rigSrc, def, spec)
	end
	local src = folder:FindFirstChild(meshKey)
	local clone, parts = nil, {}
	if src and (src:IsA("Model") or src:IsA("BasePart")) then
		clone = src:Clone()
		if clone:IsA("BasePart") then
			preparePart(clone, spec)
			table.insert(parts, clone)
		else
			for _, d in ipairs(clone:GetDescendants()) do
				if d:IsA("BasePart") then
					preparePart(d, spec)
					table.insert(parts, d)
				end
			end
		end
	else
		for _, d in ipairs(prefixedParts(folder, meshKey) or {}) do
			local c = d:Clone()
			preparePart(c, spec)
			table.insert(parts, c)
		end
	end
	if #parts == 0 then
		if clone then
			clone:Destroy()
		end
		return nil
	end
	-- aves: o corpo vinha solto no ar, acima dos pés; desce até encostar
	local legTop, bodyLow, low, high = math.huge, nil, math.huge, -math.huge
	for _, p in ipairs(parts) do
		local y, hy = p.Position.Y, p.Size.Y / 2
		low, high = math.min(low, y - hy), math.max(high, y + hy)
		if p.Name == "Leg" then
			legTop = math.min(legTop, y + hy)
		elseif p.Name == "Body" then
			bodyLow = math.min(bodyLow or math.huge, y - hy)
		end
	end
	if bodyLow and legTop < math.huge and bodyLow > legTop then
		local drop = Vector3.new(0, bodyLow - legTop + 0.04 * (high - low), 0)
		for _, p in ipairs(parts) do
			if p.Name ~= "Leg" then
				p.CFrame -= drop
			end
		end
	end
	local model = Instance.new("Model")
	model.Name = def.name or spec.name or "Pet"
	-- caixa envolvente
	local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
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
	local center, height = (mn + mx) / 2, math.max(0.1, mx.Y - mn.Y)
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.CanCollide, root.CanQuery, root.CanTouch = false, false, false
	root.Anchored = true
	root.CFrame = CFrame.new(center)
	root.Parent = model
	for _, p in ipairs(parts) do
		p.Anchored, p.CanCollide, p.Massless = false, false, true
		p.Parent = model
	end
	if clone then
		clone:Destroy()
	end
	model.PrimaryPart = root
	local c0 = cfg()
	local target = (c0 and c0.PetBaseHeight or 2.6) * (def.size or spec.size or 1)
	pcall(function()
		model:ScaleTo(target / height)
	end)
	model:SetAttribute("CustomMesh", true)
	return model, root
end

-- Arredonda as peças grandes: cada caixa vira 3 caixas cruzadas (arestas chanfradas),
-- deixando as criaturas menos quadradas. Detalhes pequenos/neon/olhos ficam como estão.
local NO_ROUND = { Eye = true, Shine = true, Nose = true, Mouth = true, StarDot = true, Crack = true }
local K = 0.8
roundOff = function(model, root)
	for _, p in ipairs(model:GetChildren()) do
		if p.ClassName == "Part" and p.Shape == Enum.PartType.Block and p.Material ~= NEON and p.Transparency < 0.5 and not NO_ROUND[p.Name] then
			local sz = p.Size
			if math.min(sz.X, sz.Y, sz.Z) >= 0.28 and math.max(sz.X, sz.Y, sz.Z) >= 0.45 then
				local name = (p == root) and "Body" or p.Name
				p.Size = Vector3.new(sz.X * K, sz.Y, sz.Z * K)
				local a = p:Clone()
				a.Name = name
				a.Size = Vector3.new(sz.X, sz.Y * K, sz.Z * K)
				a.Parent = model
				local b = p:Clone()
				b.Name = name
				b.Size = Vector3.new(sz.X * K, sz.Y * K, sz.Z)
				b.Parent = model
			end
		end
	end
end

local function buildRaw(def)
	local spec = specOf(def)
	local cm, croot = customMesh(def, spec)
	if cm then
		return cm, croot, spec
	end
	local model = Instance.new("Model")
	model.Name = def.name or spec.name or "Pet"
	M, S = model, def.size or spec.size or 1
	local ok, root = pcall(PLANS[spec.plan] or blob, spec.c, spec.a, spec.c2 or spec.c, spec.glow, spec.p or {})
	M = nil
	if not ok then
		warn("PetModels: " .. tostring(root))
		model:ClearAllChildren()
		M = model
		root = P("Root", 1.5, 1.5, 1.5, CFrame.new(), spec.c or WHITE)
		M = nil
	end
	-- neon só nos detalhes: peças grandes neon ofuscam a criatura inteira
	local h = math.max(0.5, model:GetExtentsSize().Y)
	for _, part in ipairs(model:GetChildren()) do
		if part:IsA("BasePart") and part.Material == NEON and part.Name ~= "Eye" then
			local sz = part.Size
			if math.max(sz.X, sz.Y, sz.Z) >= 0.25 * h then
				part.Material = SMOOTH
			end
		end
	end
	roundOff(model, root)
	model.PrimaryPart = root
	local c0 = cfg()
	local boost = (c0 and c0.PetBaseHeight or 2.6) / 2.6
	if boost ~= 1 then
		pcall(function()
			model:ScaleTo(boost)
		end)
	end
	return model, root, spec
end

local function applyRarity(spec, root)
	local r = spec.rarity or 1
	local col = spec.a or WHITE
	if spec.glow then
		local light = Instance.new("PointLight")
		light.Color = col
		light.Range = 5 + r * 0.5
		light.Brightness = 0.3 + r * 0.05
		light.Shadows = false
		light.Parent = root
	end
	if r >= 4 then
		local e = Instance.new("ParticleEmitter")
		e.Name = "Sparkle"
		e.Color = ColorSequence.new(col, WHITE)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.3, 0.25 + r * 0.03), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.5) })
		e.Lifetime = NumberRange.new(0.6, 1.3)
		e.Rate = r * 1.2
		e.Speed = NumberRange.new(0.8, 2)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Rotation = NumberRange.new(0, 360)
		e.Parent = root
	end
end

-- Root ancorado, demais peças soldadas (funciona com PivotTo e com física)
local function weld(model, root)
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") and p ~= root then
			p.Anchored = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = p
			w.Parent = p
		end
	end
	root.Anchored = true
end

-- Visual dourado (pet fundido)
local GOLD = Color3.fromRGB(255, 200, 45)
local KEEP_COLOR = { Eye = true, Shine = true, Mouth = true, Nose = true }
local function applyGolden(model, root)
	root = root or model.PrimaryPart
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and not KEEP_COLOR[p.Name] then
			p.Color = p.Color:Lerp(GOLD, 0.6)
			if p.Material ~= NEON then
				p.Material = Enum.Material.Foil
				p.Reflectance = 0.15
			end
		end
	end
	local light = Instance.new("PointLight")
	light.Name = "GoldenLight"
	light.Color = GOLD
	light.Range = 8
	light.Brightness = 0.6
	light.Shadows = false
	light.Parent = root
	local e = Instance.new("ParticleEmitter")
	e.Name = "GoldenSparkle"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 240, 150), GOLD)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.4) })
	e.Lifetime = NumberRange.new(0.6, 1.2)
	e.Rate = 8
	e.Speed = NumberRange.new(0.8, 2.2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.Parent = root
	model:SetAttribute("Golden", true)
end
PetModels.ApplyGolden = applyGolden

-- Mutações de cor/tamanho (Config.ColorMutations / Config.SizeMutations)

local function emitter(root, name, c1, c2, rate, size)
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Color = ColorSequence.new(c1, c2)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.5) })
	e.Lifetime = NumberRange.new(0.6, 1.4)
	e.Rate = rate
	e.Speed = NumberRange.new(0.8, 2.2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.Parent = root
	return e
end

local function light(root, name, col, range, brightness)
	local l = Instance.new("PointLight")
	l.Name = name
	l.Color = col
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = root
	return l
end

local function applyColorMutation(model, root, mut)
	local i = 0
	local bodyH = math.max(0.5, model:GetExtentsSize().Y)
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and not KEEP_COLOR[p.Name] then
			i += 1
			local _, _, v = p.Color:ToHSV()
			if mut.rainbow then
				p.Color = Color3.fromHSV((i * 0.13) % 1, 0.85, 1)
				p:SetAttribute("RainbowOffset", (i * 0.13) % 1)
			elseif mut.color2 then
				-- neon: partes claras num tom, escuras no outro
				p.Color = (v > 0.55) and mut.color2 or mut.color
			elseif mut.key == "sombra" then
				p.Color = mut.color:Lerp(p.Color, 0.12)
			else
				p.Color = p.Color:Lerp(mut.color, 0.7)
			end
			if mut.material and not (p.Material == NEON and mut.key == "sombra") then
				-- mutações neon: só as peças pequenas brilham (senão a criatura vira um borrão)
				local sz = p.Size
				if mut.material == NEON and math.max(sz.X, sz.Y, sz.Z) >= 0.25 * bodyH then
					p.Material = SMOOTH
				else
					p.Material = mut.material
				end
			end
			if mut.transparency then
				p.Transparency = math.max(p.Transparency, mut.transparency)
				p.Reflectance = 0.35
			end
		end
	end
	local glow = mut.glow or mut.color2 or mut.color
	light(root, "MutationLight", glow, 8, 0.6)
	local c2 = mut.rainbow and Color3.fromRGB(80, 160, 255) or (mut.color2 or WHITE)
	emitter(root, "MutationSparkle", glow, c2, 6 + math.min(mut.mult or 1, 60) * 0.3, 0.35)
	model:SetAttribute("Mutation", mut.key)
	if mut.rainbow then
		model:SetAttribute("Rainbow", true)
	end
end

-- size: key de Config.SizeMutations ou número (escala). Devolve a escala (1 = normal).
function PetModels.ScaleOf(size)
	if type(size) == "number" then
		return size > 0 and size or 1
	end
	local c = cfg()
	local m = c and c.SizeMutationByKey and c.SizeMutationByKey[size]
	return m and m.scale or 1
end

-- def: entrada de Config.Pets (usa def.key; def.size sobrepõe o tamanho do catálogo)
-- opts (opcional): { golden = true, mutation = "neon", size = "gigante" | 2.0 }
function PetModels.Build(def, opts)
	local model, root, spec = buildRaw(def)
	model:SetAttribute("PetKey", def.mesh or def.key) -- o PetMotion escolhe o jeito de andar por aqui
	weld(model, root)
	applyRarity(spec, root)
	if type(opts) ~= "table" then
		return model
	end
	local c = cfg()
	local mut = opts.mutation and c and c.ColorMutationByKey and c.ColorMutationByKey[opts.mutation]
	if opts.golden or (mut and mut.key == "dourado") then
		applyGolden(model, root)
	end
	if mut and mut.key ~= "dourado" then
		applyColorMutation(model, root, mut)
	elseif mut then
		model:SetAttribute("Mutation", mut.key)
	end
	local scale = PetModels.ScaleOf(opts.size)
	if scale ~= 1 then
		-- ScaleTo é absoluto: multiplica pela escala já aplicada em buildRaw (altura do pet)
		model:ScaleTo(model:GetScale() * scale)
		model:SetAttribute("SizeScale", scale)
		if type(opts.size) == "string" then
			model:SetAttribute("SizeMutation", opts.size)
		end
	end
	return model
end

-- Distância (studs) do chão até o centro do Root (calculada pela geometria, em cache)
local offsets = {}
function PetModels.GroundOffset(def, size)
	local scale = PetModels.ScaleOf(size)
	local spec = specOf(def)
	local id = tostring(def.key or def.name) .. "|" .. tostring(def.size or spec.size)
	if offsets[id] then
		return offsets[id] * scale
	end
	local model, root = buildRaw(def)
	local minY = math.huge
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") and p.Name ~= "RootPart" then
			local cf, sz = p.CFrame, p.Size
			local ext = 0.5 * (math.abs(cf.XVector.Y) * sz.X + math.abs(cf.YVector.Y) * sz.Y + math.abs(cf.ZVector.Y) * sz.Z)
			minY = math.min(minY, cf.Y - ext)
		end
	end
	local off = root.Position.Y - minY
	model:Destroy()
	offsets[id] = off
	return off * scale
end

-- Spec do catálogo (plan, cores, rarity...) para quem precisar
PetModels.Spec = specOf

return PetModels
