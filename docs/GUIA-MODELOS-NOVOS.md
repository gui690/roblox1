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
