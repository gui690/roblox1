--!nocheck
-- Catálogo das criaturas e ovos por zona (4 zonas x 9 raridades).
-- Cada criatura: key, name, rarity (1..9), plan (formato do corpo), size, c/a/c2 (cores),
-- glow (partes neon + luz), shape (compat: "dragon"/"star" = voador no PetFollow), p (parâmetros do formato).
-- Config monta Config.Pets / Config.Eggs a partir daqui; PetModels / EggModels constroem os modelos.
local Creatures = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local WHITE = rgb(255, 255, 255)

Creatures.ZoneNames = { "Floresta Verde", "Bosque Nevado", "Vulcão", "Jardim Cósmico" }

Creatures.Zones = {
	{ -- 1. Floresta Verde
		{ key = "sapo", name = "Sapo", rarity = 1, plan = "blob", size = 0.8, c = rgb(110, 210, 60), a = rgb(235, 225, 110), c2 = rgb(230, 240, 120), p = { frog = true } },
		{ key = "coelho", name = "Coelho", rarity = 2, plan = "quad", size = 0.85, c = rgb(250, 250, 252), a = rgb(255, 160, 190), c2 = WHITE, p = { ears = "long", tail = "puff", len = 0.75, legH = 0.55, snout = 0.6 } },
		{ key = "raposa", name = "Raposa", rarity = 3, plan = "quad", size = 1, c = rgb(235, 115, 40), a = rgb(60, 40, 30), c2 = rgb(255, 245, 235), p = { ears = "point", tail = "bushy", snout = 1.3 } },
		{ key = "javali", name = "Javali", rarity = 4, plan = "quad", size = 1.15, c = rgb(115, 82, 60), a = rgb(245, 238, 220), c2 = rgb(150, 115, 90), p = { ears = "point", horn = "tusk", snout = 1, mane = true, maneC = rgb(70, 50, 38), legH = 0.7, w = 1.15, tail = "short" } },
		{ key = "lobo", name = "Lobo", rarity = 5, plan = "quad", size = 1.25, c = rgb(125, 125, 138), a = rgb(80, 80, 95), c2 = rgb(220, 220, 228), p = { ears = "point", tail = "bushy", snout = 1.3, fangs = true, legH = 1.1, mane = true } },
		{ key = "cervo_encantado", name = "Cervo Encantado", rarity = 6, plan = "quad", size = 1.4, glow = true, c = rgb(215, 135, 60), a = rgb(240, 190, 120), c2 = rgb(250, 235, 210), p = { ears = "round", horn = "antler", legH = 1.4, neck = 0.5, tail = "short", spots = true } },
		{ key = "grifo", name = "Grifo", rarity = 7, plan = "quad", size = 1.6, glow = true, c = rgb(150, 100, 55), a = rgb(255, 200, 50), c2 = WHITE, p = { beak = true, headC = WHITE, wings = "feather", ears = "point", tail = "tuft", legH = 1.05 } },
		{ key = "dragao_esmeralda", name = "Dragão Esmeralda", rarity = 8, plan = "quad", shape = "dragon", size = 1.9, glow = true, c = rgb(60, 180, 80), a = rgb(255, 210, 60), c2 = rgb(180, 240, 150), p = { horn = "horns", wings = "bat", tail = "croc", spikes = 4, neck = 0.5, snout = 1.4, fangs = true } },
		{ key = "ent_ancestral", name = "Ent Ancestral", rarity = 9, plan = "biped", size = 2.2, glow = true, c = rgb(110, 78, 50), a = rgb(110, 240, 90), c2 = rgb(70, 140, 55), p = { leaves = true, core = true, eyesGlow = true, w = 1.15 } },
	},
	{ -- 2. Bosque Nevado
		{ key = "pinguim", name = "Pinguim", rarity = 1, plan = "bird", size = 0.85, c = rgb(35, 40, 55), a = rgb(255, 160, 40), c2 = WHITE, p = { upright = true } },
		{ key = "foca", name = "Foca", rarity = 2, plan = "blob", size = 0.9, c = rgb(235, 240, 248), a = rgb(60, 60, 72), c2 = rgb(255, 255, 255), p = { seal = true } },
		{ key = "raposa_artica", name = "Raposa Ártica", rarity = 3, plan = "quad", size = 1, c = rgb(245, 248, 255), a = rgb(150, 200, 255), c2 = WHITE, p = { ears = "point", tail = "bushy", snout = 1.2 } },
		{ key = "coruja_neve", name = "Coruja da Neve", rarity = 4, plan = "bird", size = 1.1, c = rgb(240, 245, 255), a = rgb(255, 185, 50), c2 = rgb(150, 200, 255), p = { tufts = true, spots = true, disc = true } },
		{ key = "lobo_glacial", name = "Lobo Glacial", rarity = 5, plan = "quad", size = 1.25, c = rgb(225, 240, 255), a = rgb(110, 190, 255), c2 = rgb(255, 255, 255), p = { ears = "point", tail = "bushy", snout = 1.3, fangs = true, legH = 1.1, spikes = 3 } },
		{ key = "urso_polar", name = "Urso Polar", rarity = 6, plan = "quad", size = 1.45, glow = true, c = rgb(245, 248, 255), a = rgb(140, 220, 255), c2 = rgb(225, 230, 240), p = { ears = "round", w = 1.3, len = 1.15, legH = 0.9, snout = 0.9, tail = "short", head = 1.1 } },
		{ key = "mamute", name = "Mamute", rarity = 7, plan = "quad", size = 1.75, glow = true, c = rgb(130, 90, 70), a = rgb(170, 230, 255), c2 = rgb(100, 70, 55), p = { horn = "tusk", tuskLen = 1.8, trunk = true, ears = "big", w = 1.35, len = 1.2, legH = 1.2, mane = true, maneC = rgb(95, 62, 48), tail = "short", head = 1.2 } },
		{ key = "yeti", name = "Yeti", rarity = 8, plan = "biped", size = 1.95, glow = true, c = rgb(235, 240, 250), a = rgb(120, 200, 255), c2 = rgb(150, 180, 220), p = { horn = "horns", fangs = true, furry = true, w = 1.2 } },
		{ key = "dragao_gelo", name = "Dragão de Gelo", rarity = 9, plan = "quad", shape = "dragon", size = 2.2, glow = true, c = rgb(150, 210, 255), a = rgb(215, 250, 255), c2 = rgb(90, 150, 230), p = { horn = "horns", wings = "bat", tail = "croc", spikes = 5, neck = 0.6, snout = 1.4, fangs = true, eyesGlow = true } },
	},
	{ -- 3. Vulcão
		{ key = "salamandra", name = "Salamandra", rarity = 1, plan = "quad", size = 0.85, c = rgb(45, 35, 40), a = rgb(255, 120, 30), c2 = rgb(255, 120, 30), p = { legH = 0.35, len = 1.2, flat = true, tail = "croc", snout = 1, spots = true, ears = "none" } },
		{ key = "lesma_magma", name = "Lesma de Magma", rarity = 2, plan = "blob", size = 0.95, c = rgb(255, 175, 40), a = rgb(255, 90, 20), c2 = rgb(255, 215, 90), p = { drips = true, cracks = true } },
		{ key = "cao_infernal", name = "Cão Infernal", rarity = 3, plan = "quad", size = 1.1, c = rgb(38, 30, 34), a = rgb(255, 100, 20), c2 = rgb(90, 60, 60), p = { lava = true, ears = "point", tail = "flame", fangs = true, snout = 1.2, eyesGlow = true, horn = "horns", legH = 1.05 } },
		{ key = "golem_magma", name = "Golem de Magma", rarity = 4, plan = "biped", size = 1.3, c = rgb(70, 60, 60), a = rgb(255, 110, 20), c2 = rgb(95, 82, 80), p = { rocky = true, core = true, eyesGlow = true, w = 1.2 } },
		{ key = "crocodilo_lava", name = "Crocodilo de Lava", rarity = 5, plan = "quad", size = 1.4, c = rgb(200, 70, 30), a = rgb(255, 170, 40), c2 = rgb(255, 150, 70), p = { lava = true, legH = 0.4, len = 1.6, flat = true, tail = "croc", snout = 2.1, fangs = true, spikes = 5, ears = "none", head = 0.85 } },
		{ key = "fenix", name = "Fênix", rarity = 6, plan = "bird", shape = "star", size = 1.55, glow = true, c = rgb(255, 90, 30), a = rgb(255, 215, 60), c2 = rgb(255, 170, 60), p = { crest = 3, fan = true, spread = true, flames = true } },
		{ key = "serpente_magma", name = "Serpente de Magma", rarity = 7, plan = "serpent", size = 1.6, glow = true, c = rgb(52, 36, 36), a = rgb(255, 100, 20), c2 = rgb(120, 70, 50), p = { frill = true, segs = 7, bands = true } },
		{ key = "triceratops_lava", name = "Triceratops de Lava", rarity = 8, plan = "quad", size = 1.95, glow = true, c = rgb(95, 45, 35), a = rgb(255, 140, 30), c2 = rgb(150, 80, 55), p = { lava = true, horn = "tri", tail = "croc", spikes = 5, legH = 1.1, len = 1.4, w = 1.3, snout = 1, ears = "none", head = 1.15 } },
		{ key = "dragao_inferno", name = "Dragão Infernal", rarity = 9, plan = "quad", shape = "dragon", size = 2.3, glow = true, c = rgb(110, 25, 25), a = rgb(255, 110, 20), c2 = rgb(60, 20, 20), p = { lava = true, horn = "horns", wings = "bat", tail = "croc", spikes = 6, neck = 0.6, snout = 1.4, fangs = true, eyesGlow = true } },
	},
	{ -- 4. Jardim Cósmico
		{ key = "slime_estelar", name = "Slime Estelar", rarity = 1, plan = "blob", size = 0.85, c = rgb(90, 140, 255), a = rgb(255, 225, 60), c2 = rgb(150, 190, 255), p = { innerStar = true, stars = true } },
		{ key = "coelho_lunar", name = "Coelho Lunar", rarity = 2, plan = "quad", size = 0.95, c = rgb(235, 225, 255), a = rgb(255, 170, 220), c2 = WHITE, p = { ears = "long", tail = "puff", len = 0.75, legH = 0.55, snout = 0.6, stars = true } },
		{ key = "coruja_astral", name = "Coruja Astral", rarity = 3, plan = "bird", size = 1.05, c = rgb(200, 180, 255), a = rgb(90, 220, 255), c2 = rgb(255, 255, 255), p = { tufts = true, disc = true, stars = true } },
		{ key = "gato_cosmico", name = "Gato Cósmico", rarity = 4, plan = "quad", size = 1.15, c = rgb(25, 30, 80), a = rgb(80, 220, 255), c2 = rgb(120, 90, 200), p = { ears = "point", tail = "long", snout = 0.7, stars = true, eyesGlow = true } },
		{ key = "unicornio", name = "Unicórnio", rarity = 5, plan = "quad", size = 1.35, c = WHITE, a = rgb(255, 130, 230), c2 = rgb(180, 220, 255), p = { horn = "uni", mane = true, legH = 1.3, neck = 0.5, tail = "long", ears = "point" } },
		{ key = "serpente_nebulosa", name = "Serpente Nebulosa", rarity = 6, plan = "serpent", size = 1.5, glow = true, c = rgb(90, 70, 200), a = rgb(90, 240, 255), c2 = rgb(240, 140, 220), p = { frill = true, segs = 7, bands = true } },
		{ key = "pegaso_galactico", name = "Pégaso Galáctico", rarity = 7, plan = "quad", size = 1.75, glow = true, c = rgb(255, 255, 255), a = rgb(170, 110, 255), c2 = rgb(220, 210, 255), p = { wings = "feather", mane = true, legH = 1.3, neck = 0.5, tail = "long", ears = "point", stars = true } },
		{ key = "estrela_viva", name = "Estrela Viva", rarity = 8, plan = "star", shape = "star", size = 1.7, glow = true, c = rgb(255, 220, 40), a = rgb(120, 230, 255), c2 = WHITE, p = {} },
		{ key = "dragao_celestial", name = "Dragão Celestial", rarity = 9, plan = "quad", shape = "dragon", size = 2.4, glow = true, c = rgb(130, 200, 255), a = rgb(230, 250, 255), c2 = rgb(255, 255, 255), p = { horn = "horns", wings = "bat", tail = "croc", spikes = 6, neck = 0.6, snout = 1.4, stars = true, eyesGlow = true, fangs = true } },
	},
}

Creatures.Eggs = {
	{ key = "ovo_floresta", name = "Ovo da Floresta", style = "leaf", colors = { base = rgb(248, 240, 205), spot = rgb(95, 175, 60), glow = rgb(130, 220, 80) } },
	{ key = "ovo_neve", name = "Ovo Nevado", style = "ice", colors = { base = rgb(175, 220, 255), spot = rgb(110, 185, 255), glow = rgb(190, 240, 255) } },
	{ key = "ovo_vulcao", name = "Ovo Vulcânico", style = "lava", colors = { base = rgb(58, 42, 42), spot = rgb(255, 110, 30), glow = rgb(255, 140, 40) } },
	{ key = "ovo_cosmico", name = "Ovo Cósmico", style = "cosmic", colors = { base = rgb(55, 30, 110), spot = rgb(80, 225, 255), glow = rgb(150, 90, 255) } },
}

-- índice por chave: ByKey[key] = criatura (+ .zone)
Creatures.ByKey = {}
for z, list in ipairs(Creatures.Zones) do
	for _, c in ipairs(list) do
		c.zone = z
		c.shape = c.shape or c.plan
		Creatures.ByKey[c.key] = c
	end
end

function Creatures.Get(key)
	return key and Creatures.ByKey[key]
end

return Creatures
