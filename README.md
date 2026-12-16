# 🪓🥚 Machado & Ovo

Simulador original para Roblox: corte árvores, carregue as frutas na cabeça e use-as para chocar pets que geram moedas sem parar.

## Como se joga

1. **Corte árvores** com o machado: clique (ou segure) para golpear a árvore mirada ou a mais próxima. Cada árvore tem vida; quando cai, **uma fruta** despenca do topo.
2. **Pegue a fruta** (encostando ou com a tecla E). Ela fica **em cima da sua cabeça**. Por alguns segundos só quem cortou a árvore pode pegá-la.
3. Leve a fruta a um destes lugares:
   - **Seu ninho**, para **alimentar o ovo** (o valor da fruta vira crescimento);
   - **A barraca de venda** na praça, para **vender** a fruta por `valor × 2` moedas.
4. Quando o ovo enche, aperte **E no ninho para chocar**. Sai um pet sorteado de acordo com as chances do ovo.
5. **Todos os pets do inventário geram moedas por segundo.** Os **equipados** (até 3) seguem você e aumentam o **dano do machado** conforme a raridade.

Para progredir:

- **Machados**: mais dano por golpe. São comprados em ordem na loja.
- **Ovos**: mais caros, pedem mais comida e dão pets melhores. Um ovo já comprado volta ao ninho de graça.
- **Zonas**: áreas novas com árvores mais resistentes e frutas mais valiosas. São desbloqueadas em ordem; as que você ainda não comprou ficam fechadas por paredes.
- **Renascimento**: zera moedas, machado e zonas, mas você **mantém pets, ovos e índice** e ganha **+50% de moedas, dano e crescimento** a cada renascimento.
- **Presente grátis**: a cada 10 minutos (botão 🎁 ou barraca na praça).
- **Índice**: lista todos os pets de cada ovo e mostra quais você já descobriu.
- **Pets**: equipe e desequipe, use "Equipar melhores" ou libere pets em troca de moedas (`cps × 30`).

## Tabelas

### Zonas

| Zona | Preço | Fruta | Valor da fruta | Vida da árvore |
|---|---|---|---|---|
| Floresta Verde | grátis | Maçã | 1 | 8 |
| Bosque Nevado | 500 | Fruta de Gelo | 6 | 60 |
| Vulcão | 10.000 | Fruta de Magma | 40 | 450 |
| Jardim Cósmico | 150.000 | Fruta Estelar | 300 | 4.000 |

Ao cair, a fruta sorteia um tamanho que multiplica o valor: Normal ×1 (70%), Grande ×3 (20%), Gigante ×10 (8%), MEGA ×50 (2%).

### Machados

| Machado | Dano | Preço |
|---|---|---|
| Machado de Madeira | 1 | grátis |
| Machado de Pedra | 3 | 150 |
| Machado de Ferro | 8 | 1.000 |
| Machado de Ouro | 22 | 6.000 |
| Machado de Diamante | 60 | 40.000 |
| Machado de Lava | 160 | 200.000 |
| Machado de Cristal | 450 | 1.200.000 |
| Machado Cósmico | 1.200 | 8.000.000 |

Dano real = `dano do machado × bônus de renascimento × (1 + poder dos pets equipados)`. Poder por raridade: Comum 0,05 · Raro 0,15 · Épico 0,4 · Lendário 1,0 · Mítico 2,5.

### Ovos e pets

| Ovo | Preço | Comida necessária | Pets (raridade, chance, moedas/s) |
|---|---|---|---|
| Ovo Comum | grátis | 12 | Pintinho (Comum, 50%, 1) · Coelho (Comum, 30%, 2) · Raposa (Raro, 15%, 6) · Coruja (Épico, 4,5%, 20) · Cervo Dourado (Lendário, 0,5%, 120) |
| Ovo de Neve | 750 | 150 | Pinguim (Comum, 50%, 15) · Foca (Comum, 28%, 25) · Raposa Ártica (Raro, 15%, 70) · Urso Polar (Épico, 6%, 220) · Dragão de Gelo (Lendário, 1%, 1.500) |
| Ovo de Lava | 15.000 | 1.800 | Salamandra (Comum, 50%, 300) · Golem de Magma (Comum, 30%, 520) · Lobo Brasa (Raro, 14%, 1.400) · Fênix (Épico, 5%, 4.500) · Dragão de Lava (Lendário, 1%, 30.000) |
| Ovo Cósmico | 300.000 | 25.000 | Alienzinho (Comum, 50%, 6.000) · Estrelinha (Raro, 30%, 11.000) · Polvo Espacial (Épico, 15%, 30.000) · Unicórnio Galáctico (Lendário, 4,5%, 120.000) · Dragão Cósmico (Mítico, 0,5%, 1.000.000) |

### Outros números

- Máximo de **60 pets** no inventário e **3 equipados**.
- Renascimento: custa `1.000.000 × 4^renascimentos` e dá +50% de bônus por renascimento.
- Presente: `100 × bônus + moedas/s × 120 × (1 a 2)`, a cada 600 s.
- Frutas no chão somem depois de 90 s. As árvores voltam em 6 a 9 s, conforme a zona.
- Salvamento automático a cada 120 s e ao sair.

## Como abrir no Roblox Studio

### a) Jeito mais fácil: arquivo pronto

1. Baixe o arquivo **`MachadoEOvo.rbxlx`** deste repositório.
2. No Roblox Studio: **Arquivo → Abrir** e escolha o arquivo.
3. Aperte **Play**. O mapa inteiro é montado por código quando o jogo começa.

### b) Com Rojo (para editar o código e sincronizar ao vivo)

1. Instale o **Rojo 7.4**: pelo [aftman](https://github.com/LPGhatguy/aftman) ou [rokit](https://github.com/rojo-rbx/rokit), ou baixe o binário em [releases do Rojo](https://github.com/rojo-rbx/rojo/releases). Com rokit, por exemplo:

```bash
rokit add rojo-rbx/rojo@7.4.4
```

2. Instale o **plugin do Rojo** no Studio. Pela Creator Store, ou com:

```bash
rojo plugin install
```

3. Na pasta do projeto, inicie o servidor:

```bash
rojo serve
```

4. No Studio, abra um place (pode ser o `MachadoEOvo.rbxlx`) e clique em **Rojo → Connect**. Tudo o que você salvar em `src/` aparece no Studio na hora.

Para gerar o arquivo do place de novo a partir do código:

```bash
rojo build -o MachadoEOvo.rbxlx
```

## Para salvar o progresso

O jogo usa **DataStore**. Para o progresso ser salvo:

1. Publique o jogo (**Arquivo → Publicar no Roblox**).
2. Em **Game Settings → Security**, ative **"Enable Studio Access to API Services"** (para salvar também ao testar no Studio).

Sem isso o jogo funciona normalmente, mas **não salva nada** e avisa "⚠️ Progresso não será salvo (DataStore indisponível)". Nesse caso os dados salvos nunca são sobrescritos.

## Número de jogadores

O mapa tem **6 ninhos**. Em **Game Settings → Places → Max Players**, deixe o servidor com no máximo **6 jogadores** (ou adicione posições em `Config.PlotPositions`).

## Estrutura de pastas

```
default.project.json            Mapa do Rojo: src/shared → ReplicatedStorage.Shared, src/server → ServerScriptService.Server, src/client → StarterPlayerScripts.Client, e a iluminação
MachadoEOvo.rbxlx               Place pronto para abrir no Studio (gerado com rojo build)
src/shared/Config.luau          Todo o balanceamento: zonas, machados, ovos, pets, raridades, economia
src/shared/Remotes.luau         Cria e encontra os RemoteEvents/RemoteFunctions
src/shared/Format.luau          Formata números (1.2K, 3.4M) e tempo
src/shared/PetModels.luau       Monta os pets em blocos (estilo voxel) a partir de Config.Pets
src/server/Main.server.luau     Entrada do servidor: liga os serviços, leaderstats, renda passiva e salvamento automático
src/server/DataService.luau     Carrega e salva o progresso no DataStore
src/server/MapBuilder.luau      Monta o mapa por código: chão, zonas, praça com loja, venda, presente e renascimento
src/server/TreeService.luau     Árvores: vida, golpes, queda, fruta e reaparecimento
src/server/FruitService.luau    Frutas: tamanho sorteado, pegar, carregar na cabeça, sumir
src/server/PlotService.luau     Ninhos dos jogadores: ovo que cresce, alimentar, chocar, teleporte para casa
src/server/GameService.luau     Regras: moedas, dano, compras, chocar, pets, presente e renascimento
src/client/Main.client.luau     Entrada do cliente
src/client/UI.luau              Interface: moedas, botões laterais, loja, pets, índice, renascer, animação de chocar
src/client/Widgets.luau         Utilitários para montar a interface por código
src/client/AxeController.luau   Clique ou segure para cortar a árvore mirada ou a mais próxima
src/client/Effects.luau         Números de dano, crescimento do ovo e moedas na tela
src/client/PetFollow.luau       Pets equipados seguindo o dono (só visual)
src/client/ZoneWalls.luau       Paredes em volta das zonas que o jogador ainda não comprou
```

## Como ajustar o balanceamento

Tudo fica em **`src/shared/Config.luau`**. Basta mudar os números e dar Play (ou deixar o `rojo serve` sincronizar):

- **Economia geral**: `SellMultiplier`, `GiftCooldown`, `RebirthBaseCost`, `RebirthCostGrowth`, `RebirthBonus`, `DeletePetRefund`, `MaxPets`, `MaxEquipped`.
- **Corte**: `ChopRange`, `ChopCooldown`, `PickupLockSeconds`, `FruitDespawn`.
- **`Config.Zones`**: `price`, `treeHP`, `fruitValue`, `respawn`, cores e nome da fruta.
- **`Config.Axes`**: `damage` e `price` de cada machado.
- **`Config.Eggs`**: `price`, `growth` (comida necessária) e a lista `pets` com os pesos de chance. Os pesos não precisam somar 100; a chance é calculada sozinha.
- **`Config.Pets`**: `cps` (moedas por segundo), `rarity` e aparência (`shape`, `color`, `accent`, `size`, `glow`).
- **`Config.Rarities`**: cor e `power` (bônus de dano quando equipado).
- **`Config.FruitSizes`**: chance e multiplicador dos tamanhos de fruta.

Para criar um pet novo, adicione-o em `Config.Pets` e coloque a chave dele na lista `pets` de um ovo.

> Se o jogo já estiver publicado com progresso salvo, mudar `DataStoreName` começa um save novo do zero para todo mundo.
