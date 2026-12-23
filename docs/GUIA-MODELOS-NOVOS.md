# Modelos novos: Dragão, Serpente e Ovo Lendário

Os 3 modelos já estão convertidos e o código já está pronto. Só falta importar no Studio, como você fez com a aranha.

## Importar (para cada modelo)

| Arquivo | Onde colocar no Studio | Nome do Model | Salvar como |
|---|---|---|---|
| `assets/models/dragao.glb` | `ReplicatedStorage.BossMeshes` | `dragao` | `assets/BossMeshes/dragao.rbxm` |
| `assets/models/serpente.glb` | `ReplicatedStorage.BossMeshes` | `serpente` | `assets/BossMeshes/serpente.rbxm` |
| `assets/models/ovo_lendario.glb` | `ReplicatedStorage.EggMeshes` | (pode ficar o nome que vier) | `assets/EggMeshes/ovo_lendario.rbxm` |

1. Abra o **3D Importer** (aba Home → Import 3D) e escolha o `.glb`.
2. Arraste o Model importado para a pasta da tabela e renomeie, se for preciso.
3. Clique com o botão direito no Model → **Save to File…** e salve por cima do caminho da tabela (substitua o `.rbxm` antigo).
4. Faça `git add`, commit e push.

## Conferir os nomes das peças

O importador pode criar pastas no meio; não tem problema. O que importa é o nome de cada MeshPart.

- **Dragão:** `body`, `bodyWing` (asas), `bodyTail` (cauda), `armL`, `armR`, `legL`, `legR`, `Glow_body` (olhos). A cor vem da textura original recolorida (o importador traz a textura junto).
- **Serpente:** `body`, `Glow_body` (olhos).
- **Ovo:** `egg_lendario__Top` e `egg_lendario__Bottom` (a escultura foi dividida em 2 porque o Roblox aceita no máximo 20 mil triângulos por peça).

Se algum nome chegar com sufixo (`.001`, por exemplo), apague o sufixo.

## O que testar

- **Dragão e Serpente:** vá até a zona de cada boss. O modelo deve aparecer no tamanho certo, de frente para você, com os olhos e as marcas em neon. O dragão anda com as patas da frente e de trás separadas.
- **Ovo Lendário:** abra o ovo de uma criatura Lendária (raridade 5). Ele deve aparecer com escamas roxas e douradas e fendas brilhando. Se o ovo não estiver em `EggMeshes`, o jogo continua usando o ovo de blocos antigo.
- No Output, procure erros começando com `[BossService]` ou `[EggModels]`.

## Créditos

Dragão e Serpente são CC-BY 3.0 e exigem crédito. O texto para a descrição do jogo está em `CREDITS.md`.


## Modelos fiéis ao download
Os 3 modelos mantêm a forma original do arquivo baixado; só as cores mudaram. Scripts: `assets/models/boss_dragao_fiel_blender.py`, `boss_serpente_fiel_blender.py` e `ovo_lendario_fiel_blender.py`.

## Animações (Dragão e Serpente com esqueleto)
Os arquivos `dragao.glb` e `serpente.glb` agora vêm com **ossos** (Bones). Quem anima é o cliente (`src/client/BeastClient.luau`),
igual à aranha. Ao importar no Studio (3D Importer):
1. Deixe o importador detectar o esqueleto (rig **Custom**). Depois de importar, abra as peças e confira que existem objetos
   **Bone** dentro delas (dragão: `Hips`, `Chest`, `Neck1`, `Head`, `Jaw`, `WingRoot_L`, `Tail1`…; serpente: `S01` … `S26`).
2. Não converta para R15/Humanoid. Pode apagar `AnimationController`/`Humanoid` se o importador criar.
3. Salve como antes em `assets/BossMeshes/dragao.rbxm` e `serpente.rbxm`.
Se o modelo importado não tiver ossos, o jogo continua funcionando com o boss parado (sem animação).

**Dragão**: decola ao acordar e persegue voando baixo (sobe só ~4 studs), batendo as asas com som; pousa para dar o bote;
anda no chão com passo cruzado; mexe a cauda o tempo todo; para longe, puxa o ar e **sopra fogo** num cone (dá dano).
**Serpente**: parada, fica **enrolada**; ao acordar ergue o pescoço (postura de naja) e balança; rasteja em **S** (cada parte
do corpo passa pelo rastro da cabeça); **arma o bote** (pescoço em S) e dispara; faz sons de sibilo, bote e rastejar.

## Sons novos (suba no Creator Hub → Audio e cole os ids em `Config.BossSounds`)
- `assets/sounds/dragao_asa.ogg`, `dragao_fogo.ogg`, `dragao_rugido.ogg`
- `assets/sounds/cobra_sibilo.ogg`, `cobra_bote.ogg`, `cobra_rastejar.ogg`
Enquanto o id for 0, toca um som padrão no lugar (o rastejar fica mudo).

## T-Rex (pet) e enfeites de Natal

1. Importe `assets/models/trex.glb` e mova as 6 peças `trex__*` para dentro de `ReplicatedStorage/PetMeshes`
   (salve como `assets/PetMeshes/trex.rbxm`). O T-Rex Ancestral é o Lendário do ovo da Floresta Ancestral
   (substituiu a Lâmina Voadora; quem tinha ela ganha o T-Rex).
2. Importe `assets/models/natal.glb` e coloque as peças `natal_arvore__*` e `natal_boneco__*` em
   `ReplicatedStorage/DecorMeshes` (salve como `assets/DecorMeshes/natal.rbxm`).
   A árvore da praça vira a importada (bolinhas e estrela em neon) e aparecem 4 bonecos de neve.
   Sem o arquivo, fica a árvore de blocos e sem bonecos.
