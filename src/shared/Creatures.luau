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

Creatures.ZoneNames = { "Floresta Verde", "Bosque Nevado", "Vulcão", "Jardim Cósmico", "Floresta Ancestral", "Recife Glacial", "Abismo Estelar", "Terras Infernais" }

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
	{ -- 5. Floresta Ancestral
		{ key = "flor_viva", name = "Flor Viva", rarity = 1, plan = "blob", size = 0.85, c = rgb(240, 80, 200), a = rgb(255, 220, 60), c2 = rgb(80, 180, 60), p = {} },
		{ key = "cogumelo_gigante", name = "Cogumelo Gigante", rarity = 2, plan = "blob", size = 0.95, c = rgb(230, 50, 45), a = rgb(255, 255, 255), c2 = rgb(245, 230, 200), p = { spots = true } },
		{ key = "bola_espinhos", name = "Bola de Espinhos", rarity = 3, plan = "blob", size = 1, c = rgb(90, 190, 60), a = rgb(255, 90, 170), c2 = rgb(60, 150, 50), p = { spikes = true } },
		{ key = "pilha_pedras", name = "Pilha de Pedras", rarity = 4, plan = "biped", size = 1.15, c = rgb(120, 110, 100), a = rgb(255, 210, 90), c2 = rgb(90, 85, 80), p = { rocky = true, w = 1.2 } },
		{ key = "trex_ancestral", name = "T-Rex Ancestral", rarity = 5, plan = "quad", mesh = "trex", size = 1.3, c = rgb(150, 110, 75), a = rgb(60, 45, 35), c2 = rgb(205, 175, 135), p = { ears = "none", tail = "croc", snout = 1.6, fangs = true, legH = 1.0, head = 1.1, spikes = 4 } }, -- modelo: "Minecraft Tyrannosaurus Rig" de GreenPython (CC-BY 3.0)
		{ key = "espectro_sombrio", name = "Espectro Sombrio", rarity = 6, plan = "blob", shape = "star", size = 1.4, glow = true, c = rgb(60, 40, 110), a = rgb(190, 110, 255), c2 = rgb(120, 80, 200), p = {} },
		{ key = "golem_cristal", name = "Golem de Cristal", rarity = 7, plan = "biped", size = 1.6, glow = true, c = rgb(90, 160, 240), a = rgb(170, 240, 255), c2 = rgb(60, 110, 200), p = { rocky = true, core = true, eyesGlow = true, w = 1.2 } },
		{ key = "torreta_viajante", name = "Torreta Viajante", rarity = 8, plan = "quad", size = 1.8, glow = true, c = rgb(150, 100, 70), a = rgb(255, 200, 80), c2 = rgb(200, 80, 50), p = { legH = 1.4, ears = "none", tail = "short", w = 1.2 } },
		{ key = "raio_luminoso", name = "Raio Luminoso", rarity = 9, plan = "quad", size = 2.1, glow = true, c = rgb(255, 225, 60), a = rgb(255, 255, 200), c2 = rgb(255, 245, 160), p = { horn = "antler", legH = 1.4, neck = 0.5, tail = "short", ears = "point", eyesGlow = true } },
	},
	{ -- 6. Recife Glacial
		{ key = "slime_arcoiris", name = "Slime Arco-íris", rarity = 1, plan = "blob", size = 0.85, c = rgb(255, 150, 220), a = rgb(255, 230, 80), c2 = rgb(150, 220, 255), p = {} },
		{ key = "caranguejo_gigante", name = "Caranguejo Gigante", rarity = 2, plan = "quad", size = 0.95, c = rgb(220, 50, 40), a = rgb(255, 230, 200), c2 = rgb(250, 120, 90), p = { legH = 0.5, flat = true, ears = "none", tail = "short" } },
		{ key = "garrafa_viva", name = "Garrafa Viva", rarity = 3, plan = "blob", size = 1, glow = true, c = rgb(60, 140, 230), a = rgb(140, 240, 255), c2 = rgb(150, 110, 70), p = {} },
		{ key = "planta_carnivora", name = "Planta Carnívora", rarity = 4, plan = "blob", size = 1.15, c = rgb(70, 160, 50), a = rgb(220, 40, 60), c2 = rgb(255, 240, 220), p = {} },
		{ key = "agua_viva", name = "Água-viva Venenosa", rarity = 5, plan = "blob", shape = "star", size = 1.25, glow = true, c = rgb(120, 160, 255), a = rgb(230, 120, 255), c2 = rgb(200, 230, 255), p = {} },
		{ key = "tubarao_areia", name = "Tubarão de Areia", rarity = 6, plan = "quad", size = 1.45, c = rgb(215, 180, 110), a = rgb(255, 245, 220), c2 = rgb(240, 225, 190), p = { legH = 0.4, len = 1.6, flat = true, tail = "croc", snout = 1.8, fangs = true, ears = "none" } },
		{ key = "mimico", name = "Mímico", rarity = 7, plan = "blob", size = 1.6, glow = true, c = rgb(150, 95, 50), a = rgb(255, 200, 60), c2 = rgb(220, 60, 80), p = {} },
		{ key = "aranha_fantasma", name = "Aranha Fantasma", rarity = 8, plan = "quad", size = 1.8, glow = true, c = rgb(220, 230, 245), a = rgb(120, 220, 255), c2 = rgb(160, 175, 200), p = { legH = 1.2, flat = true, ears = "none", eyesGlow = true, tail = "short" } },
		{ key = "tartaruga_ancia", name = "Tartaruga Anciã", rarity = 9, plan = "quad", size = 2.2, glow = true, c = rgb(90, 140, 90), a = rgb(80, 230, 255), c2 = rgb(110, 90, 60), p = { legH = 0.7, w = 1.4, len = 1.3, ears = "none", tail = "short", head = 0.9 } },
	},
	{ -- 7. Abismo Estelar
		{ key = "caramujo_gigante", name = "Caramujo Gigante", rarity = 1, plan = "blob", size = 0.85, c = rgb(240, 200, 170), a = rgb(90, 200, 255), c2 = rgb(230, 130, 200), p = {} },
		{ key = "esfera_elemental", name = "Esfera Elemental", rarity = 2, plan = "star", shape = "star", size = 0.95, glow = true, c = rgb(255, 120, 40), a = rgb(255, 230, 80), c2 = rgb(90, 220, 255), p = {} },
		{ key = "morcego_cosmico", name = "Morcego Cósmico", rarity = 3, plan = "bird", shape = "star", size = 1.05, glow = true, c = rgb(60, 70, 150), a = rgb(120, 220, 255), c2 = rgb(150, 110, 220), p = { spread = true } },
		{ key = "borboleta_eterea", name = "Borboleta Etérea", rarity = 4, plan = "bird", shape = "star", size = 1.15, glow = true, c = rgb(90, 160, 255), a = rgb(255, 140, 230), c2 = rgb(255, 230, 120), p = { spread = true } },
		{ key = "armadura_viva", name = "Armadura Viva", rarity = 5, plan = "biped", size = 1.35, glow = true, c = rgb(110, 100, 105), a = rgb(255, 200, 70), c2 = rgb(70, 60, 70), p = { horn = "horns", w = 1.15, eyesGlow = true } },
		{ key = "lobo_astral", name = "Lobo Astral", rarity = 6, plan = "quad", size = 1.5, glow = true, c = rgb(90, 140, 230), a = rgb(170, 240, 255), c2 = rgb(30, 40, 90), p = { ears = "point", tail = "bushy", snout = 1.3, fangs = true, legH = 1.1, stars = true, eyesGlow = true } },
		{ key = "garra_tempestade", name = "Garra da Tempestade", rarity = 7, plan = "quad", size = 1.65, glow = true, c = rgb(40, 90, 140), a = rgb(120, 240, 255), c2 = rgb(20, 40, 70), p = { legH = 0.6, flat = true, tail = "croc", spikes = 4, ears = "none", fangs = true } },
		{ key = "besta_vazio", name = "Besta do Vazio", rarity = 8, plan = "quad", size = 1.9, glow = true, c = rgb(45, 25, 75), a = rgb(200, 80, 255), c2 = rgb(80, 40, 130), p = { ears = "point", tail = "long", snout = 1.4, fangs = true, legH = 1.1, spikes = 5, horn = "horns", eyesGlow = true } },
		{ key = "fenix_sombria", name = "Fênix Sombria", rarity = 9, plan = "bird", shape = "star", size = 2.3, glow = true, c = rgb(50, 25, 70), a = rgb(255, 60, 200), c2 = rgb(170, 60, 255), p = { crest = 3, fan = true, spread = true, flames = true } },
	},
	{ -- 8. Terras Infernais
		{ key = "diabrete", name = "Diabrete", rarity = 1, plan = "biped", size = 0.85, c = rgb(200, 50, 40), a = rgb(255, 200, 60), c2 = rgb(120, 30, 25), p = { horn = "horns", w = 0.9 } },
		{ key = "morcego_brasa", name = "Morcego de Brasa", rarity = 2, plan = "bird", shape = "star", size = 0.95, glow = true, c = rgb(60, 30, 30), a = rgb(255, 120, 20), c2 = rgb(120, 50, 30), p = { spread = true } },
		{ key = "escorpiao_lava", name = "Escorpião de Lava", rarity = 3, plan = "quad", size = 1.05, c = rgb(70, 40, 35), a = rgb(255, 110, 20), c2 = rgb(120, 60, 40), p = { legH = 0.5, flat = true, tail = "croc", ears = "none", spikes = 3 } },
		{ key = "cerbero", name = "Cérbero", rarity = 4, plan = "quad", size = 1.2, glow = true, c = rgb(40, 30, 30), a = rgb(255, 90, 20), c2 = rgb(90, 60, 55), p = { ears = "point", tail = "flame", fangs = true, snout = 1.2, eyesGlow = true, legH = 1.05, mane = true } },
		{ key = "golem_obsidiana", name = "Golem de Obsidiana", rarity = 5, plan = "biped", size = 1.35, glow = true, c = rgb(35, 25, 45), a = rgb(255, 70, 30), c2 = rgb(60, 45, 75), p = { rocky = true, core = true, eyesGlow = true, w = 1.25 } },
		{ key = "salamandra_real", name = "Salamandra Real", rarity = 6, plan = "quad", size = 1.5, glow = true, c = rgb(255, 120, 30), a = rgb(255, 220, 70), c2 = rgb(200, 50, 20), p = { legH = 0.45, len = 1.4, flat = true, tail = "croc", snout = 1.1, spots = true, ears = "none", horn = "horns" } },
		{ key = "hidra_fogo", name = "Hidra de Fogo", rarity = 7, plan = "serpent", size = 1.65, glow = true, c = rgb(150, 30, 25), a = rgb(255, 160, 30), c2 = rgb(90, 20, 20), p = { frill = true, segs = 7, bands = true } },
		{ key = "behemoth", name = "Behemoth Flamejante", rarity = 8, plan = "quad", size = 1.95, glow = true, c = rgb(80, 35, 30), a = rgb(255, 100, 20), c2 = rgb(140, 70, 50), p = { lava = true, horn = "tusk", tuskLen = 1.6, w = 1.4, len = 1.3, legH = 1.1, mane = true, tail = "short", head = 1.2 } },
		{ key = "dragao_apocalipse", name = "Dragão do Apocalipse", rarity = 9, plan = "quad", shape = "dragon", size = 2.4, glow = true, c = rgb(35, 15, 15), a = rgb(255, 60, 10), c2 = rgb(120, 25, 15), p = { lava = true, horn = "horns", wings = "bat", tail = "croc", spikes = 7, neck = 0.6, snout = 1.4, fangs = true, eyesGlow = true } },
	},
}

Creatures.Eggs = {
	{ key = "ovo_floresta", name = "Ovo da Floresta", style = "leaf", colors = { base = rgb(248, 240, 205), spot = rgb(95, 175, 60), glow = rgb(130, 220, 80) } },
	{ key = "ovo_neve", name = "Ovo Nevado", style = "ice", colors = { base = rgb(175, 220, 255), spot = rgb(110, 185, 255), glow = rgb(190, 240, 255) } },
	{ key = "ovo_vulcao", name = "Ovo Vulcânico", style = "lava", colors = { base = rgb(58, 42, 42), spot = rgb(255, 110, 30), glow = rgb(255, 140, 40) } },
	{ key = "ovo_cosmico", name = "Ovo Cósmico", style = "cosmic", colors = { base = rgb(55, 30, 110), spot = rgb(80, 225, 255), glow = rgb(150, 90, 255) } },
	{ key = "ovo_ancestral", name = "Ovo Ancestral", style = "leaf", colors = { base = rgb(120, 85, 50), spot = rgb(110, 240, 90), glow = rgb(120, 255, 100) } },
	{ key = "ovo_recife", name = "Ovo do Recife", style = "ice", colors = { base = rgb(235, 245, 255), spot = rgb(80, 200, 240), glow = rgb(150, 240, 255) } },
	{ key = "ovo_abismo", name = "Ovo do Abismo", style = "cosmic", colors = { base = rgb(25, 15, 50), spot = rgb(200, 80, 255), glow = rgb(190, 90, 255) } },
	{ key = "ovo_infernal", name = "Ovo Infernal", style = "lava", colors = { base = rgb(45, 20, 18), spot = rgb(255, 60, 15), glow = rgb(255, 90, 20) } },
}

-- Criaturas Celestiais PAGAS (gamepass): não saem de ovo. Corpo arredondado e cara agressiva.
-- Config.PaidPets gera uma versão por zona (chave .. "_z" .. zona) que acompanha o jogador.
Creatures.Paid = {
	{ key = "cel_dragao", name = "Dragão Astral", rarity = 9, plan = "quad", shape = "dragon", size = 1.0, glow = true, c = rgb(70, 40, 150), a = rgb(120, 240, 255), c2 = rgb(200, 170, 255), p = { horn = "horns", wings = "bat", tail = "croc", spikes = 6, neck = 0.5, snout = 1.2, fangs = true, eyesGlow = true, stars = true, w = 1.25, head = 1.2 } },
	{ key = "cel_leao", name = "Leão Solar", rarity = 9, plan = "quad", size = 1.0, glow = true, c = rgb(255, 190, 60), a = rgb(255, 90, 20), c2 = rgb(255, 235, 170), p = { ears = "round", mane = true, maneC = rgb(255, 110, 30), fangs = true, eyesGlow = true, tail = "tuft", w = 1.3, head = 1.25, snout = 0.9, legH = 0.9 } },
	{ key = "cel_fenix", name = "Fênix Estelar", rarity = 9, plan = "bird", shape = "star", size = 1.0, glow = true, c = rgb(255, 70, 140), a = rgb(255, 230, 90), c2 = rgb(255, 160, 60), p = { crest = 3, fan = true, spread = true, flames = true } },
	{ key = "cel_kraken", name = "Kraken do Vazio", rarity = 9, plan = "blob", shape = "star", size = 1.0, glow = true, c = rgb(40, 20, 80), a = rgb(255, 60, 200), c2 = rgb(110, 60, 190), p = { stars = true } },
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
for _, c in ipairs(Creatures.Paid) do
	c.shape = c.shape or c.plan
	c.paid = true
	Creatures.ByKey[c.key] = c
end

function Creatures.Get(key)
	return key and Creatures.ByKey[key]
end

return Creatures
