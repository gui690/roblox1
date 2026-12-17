# Prompt para gerar os modelos 3D do jogo

Copie o bloco abaixo inteiro para a IA/ferramenta 3D (ou gere item por item usando a lista).

---

Crie modelos 3D para um jogo de Roblox chamado **"Machado & Ovo"** (simulador infantil de cortar árvores, chocar ovos e colecionar criaturas).

## Estilo visual (vale para TODOS os modelos)
- Low-poly fofinho e "chunky", estilo brinquedo/cartoon, proporções exageradas (cabeça grande, olhos grandes e brilhantes), cores vivas e saturadas, contorno de formas simples e legíveis de longe.
- Público: crianças. Nada assustador demais (os bosses podem ser intimidadores, mas cartoon).
- Texturas simples (cores chapadas ou gradientes leves), sem fotorrealismo.
- Até ~5.000 triângulos por criatura, ~10.000 por boss, ~3.000 por prop.
- Exportar em **FBX** ou **GLB** com material/textura embutido (cor por vértice NÃO funciona no Roblox).
- Frente do modelo virada para **-Z**, em pé no eixo **Y**, pivô no centro da base, escala ~1 unidade = 1 stud.
- Um arquivo por modelo, com o nome exatamente igual à **chave** indicada entre parênteses.

## Mundo
Corredor central com 4 zonas de árvores, liberadas por Força e Velocidade:
1. **Floresta Verde** — árvores verdes redondas; fruta: **Maçã** (vermelha brilhante).
2. **Bosque Nevado** — pinheiros com neve; fruta: **Fruta de Gelo** (cristal azul-claro).
3. **Vulcão** — árvores carbonizadas com rachaduras de lava; fruta: **Fruta de Magma** (laranja incandescente).
4. **Jardim Cósmico** — árvores alienígenas roxas/ciano com brilho neon; fruta: **Fruta Estelar** (estrela dourada brilhante).

Para cada zona: 1 árvore inteira (arvore_z1..z4), 1 toco cortado (toco_z1..z4) e a fruta (fruta_z1..z4).

## Criaturas (pets) — 9 por zona, da mais comum à mais rara
Raridades: Comum, Incomum, Raro, Épico, Lendário, Mítico, Secreto, Supremo, Celestial. Quanto mais rara, mais detalhada, imponente e brilhante (asas, chifres, aura, partes luminosas).

**Zona 1 – Floresta Verde (verdes, marrons, folhas):**
Sapo (sapo), Coelho (coelho), Raposa (raposa), Javali (javali), Lobo (lobo), Cervo Encantado (cervo_encantado), Grifo (grifo), Dragão Esmeralda (dragao_esmeralda), Ent Ancestral (ent_ancestral)

**Zona 2 – Bosque Nevado (brancos, azuis, gelo):**
Pinguim (pinguim), Foca (foca), Raposa Ártica (raposa_artica), Coruja da Neve (coruja_neve), Lobo Glacial (lobo_glacial), Urso Polar (urso_polar), Mamute (mamute), Yeti (yeti), Dragão de Gelo (dragao_gelo)

**Zona 3 – Vulcão (pretos, vermelhos, lava brilhante):**
Salamandra (salamandra), Lesma de Magma (lesma_magma), Cão Infernal (cao_infernal), Golem de Magma (golem_magma), Crocodilo de Lava (crocodilo_lava), Fênix (fenix), Serpente de Magma (serpente_magma), Triceratops de Lava (triceratops_lava), Dragão Infernal (dragao_inferno)

**Zona 4 – Jardim Cósmico (roxo, ciano, rosa, estrelas):**
Slime Estelar (slime_estelar), Coelho Lunar (coelho_lunar), Coruja Astral (coruja_astral), Gato Cósmico (gato_cosmico), Unicórnio (unicornio), Serpente Nebulosa (serpente_nebulosa), Pégaso Galáctico (pegaso_galactico), Estrela Viva (estrela_viva), Dragão Celestial (dragao_celestial)

Obs.: as mutações (Dourado, Cristal, Sombra, Neon, Arco-íris e tamanhos Grande/Gigante/Enorme/Colossal) são aplicadas pelo código — NÃO precisa modelar versões separadas.

## Ovos (1 por zona, formato de ovo grande com manchas)
Ovo da Floresta (ovo_floresta) — creme com manchas verdes;
Ovo Nevado (ovo_neve) — azul-gelo com cristais;
Ovo Vulcânico (ovo_vulcao) — preto com rachaduras de lava;
Ovo Cósmico (ovo_cosmico) — roxo-escuro com pontos neon ciano.

## Machados (o jogador segura; cabo vertical, lâmina para frente)
Machado de Madeira (machado_madeira), de Pedra (machado_pedra), de Ferro (machado_ferro), de Ouro (machado_ouro), de Diamante (machado_diamante), de Lava (machado_lava, brilhante), de Cristal (machado_cristal, roxo translúcido), Cósmico (machado_cosmico, escuro com estrelas). Tamanho ~4 studs de altura, empunhadura na parte de baixo do cabo.

## Bosses (perseguem o jogador que pega a fruta; ~2,5x a altura do jogador)
Golem de Madeira (boss_golem_madeira) — tronco e musgo, olhos verdes;
Yeti Gigante (boss_yeti) — pelo branco, gelo nos ombros;
Demônio de Magma (boss_demonio_magma) — rocha preta com lava e chifres;
Guardião Cósmico (boss_guardiao_cosmico) — armadura roxa com estrelas e núcleo brilhante.
Pose neutra em T ou A (para animar depois).

## Props da base do jogador
Arco de entrada (prop_arco), Ninho/pedestal do ovo (prop_ninho), Chocadeira/incubadora com cúpula de vidro (prop_chocadeira), Toco de treino de força (prop_toco_treino), Esteira de corrida (prop_esteira), Cerca de madeira modular (prop_cerca), Placa do cercado (prop_placa), Poste de luz (prop_poste), Caixa de correio (prop_correio), Baú de recompensa diária (prop_bau).

---

## Como importar no Roblox
1. Studio → aba **Avatar/Home → Import 3D** → escolha o FBX/GLB.
2. Renomeie o modelo importado com a **chave** (ex.: `dragao_esmeralda`).
3. Pets: coloque dentro de uma pasta `ReplicatedStorage/PetMeshes` — o jogo usa automaticamente no lugar do modelo procedural (o tamanho é ajustado sozinho).
