# Guia de animação da aranha boss

Resumo da pesquisa de 3 agentes (GitHub, docs do Roblox e DevForum, Blender → Roblox), e de como ficou implementado.

## O que está implementado neste projeto

| Item do guia | Onde |
|---|---|
| Marcha e poses no CLIENTE (o servidor só manda atributos) | `src/client/SpiderClient.luau`; o servidor publica `Root`, `Raise`, `Lean`, `Grab`, `Chomp`, `State` e `Victim` no modelo do boss (`BossService.luau`) |
| Patas em 2 segmentos (fêmur `_A` + tíbia `_B`) com IK de 2 ossos | Malha: `assets/models/boss_aranha_blender.py`. Quadril, joelho e pé: `Config.SpiderRig` |
| Tetrápode alternado (A = L1, R2, L3, R4; B = R1, L2, R3, L4) | `Config.SpiderRig.group` + regra "só um grupo no ar" (pânico se passar de 2,2× o limite) |
| Pé plantado, passo em arco com pé previsto (`lead`) | `SpiderClient.update` |
| Virar e andar de lado ou de ré "de graça" | Os pontos de casa giram e andam com o corpo. O servidor faz a aranha andar de lado ou de ré na patrulha, girar no lugar antes de andar e recuar de ré depois do ataque |
| Agarrar e comer: aviso → bote → segura → puxa → 4 mordidas | Estados `windup` → `slam` → `eat` no servidor; patas da frente fecham na vítima e presas mastigam no cliente |
| Jogador preso: `PlatformStand` + controles desligados | Servidor: `PlatformStand` e raiz ancorada; atributo `HeldBy` no jogador. Cliente: `PlayerModule:GetControls():Disable()` em loop |
| Teia: aviso, projétil mirando à frente, casulo, "aperte para escapar" (8×), depois puxa e come | Estados `web` → `webbed` → `pull` → `eat`; `Remotes.Boss` ("struggle") |
| Susto 3D: silêncio antes, corte seco, viewport 1,15× com fundo preto, ≤ 2 s | `src/client/Jumpscare.luau` (`playSpider`); completo na 1ª vez, curto nas próximas |
| Sem gore | A cena corta na mordida |

Não feito (opcional): clipes feitos à mão no Blender (item 7), Beam para a teia, raycast de altura do corpo pela média dos pés e opção de reduzir sustos.

---

## 0. Arquitetura
- O servidor replica a ~20 Hz e o cliente desenha a 60+ fps: animação de CFrame feita no servidor fica travada.
- **Servidor:** só a raiz (posição e direção), o estado da IA em Attributes e os acertos.
- **Cliente:** lê a raiz a cada quadro e calcula patas, presas, balanço do corpo e poses de ataque. A raiz é suavizada com lerp.
- **Maior ganho visual:** pata em 2 segmentos (fêmur + tíbia) para o pé ficar plantado sem escorregar.

## 1. Marcha pata por pata (tetrápode alternado)
- Cada pata guarda `planted`, `from`, `to`, `t`, `stepping` e `group`.
- **Por quadro:**
  - raycast do ponto de casa até o chão;
  - se o pé passou de `stepDist` e o outro grupo está no chão, começa um passo;
  - alvo = casa + `vel*(stepTime+lead)`;
  - arco = `lerp(smoothstep(t)) + up*lift*sin(pi*t)`.
- **Números:** `stepDist ≈ 0,3–0,35 × alcance`, `stepTime 0,13–0,26 s`, `lead 0,09 s`, passada máxima de 0,6 × alcance.
- **Corpo:** pequena descida a cada pisada, balanço leve e inclinação para onde anda.

## 2. Virar
Gire a raiz com velocidade limitada: os pontos de casa giram junto e as patas pisam sozinhas em ordem de tetrápode. Telegrafe com uma pausa curta e depois um giro rápido.

## 3. Frente, trás, esquerda e direita
Separe a direção do olhar da direção do movimento. Use a velocidade local (`VectorToObjectSpace`). O corpo inclina ~5° para onde vai.

## 4. Ataque: agarra e come
| Fase | Tempo | O que acontece |
|---|---|---|
| Aviso | 0,4–0,8 s | Corpo empina, L1/R1 sobem e abrem, presas abrem |
| Bote | 0,15–0,25 s | Avanço rápido; o hitbox checa aqui (dá para desviar) |
| Segura e puxa | 0,3–0,6 s | Pontas de L1/R1 no jogador, que é puxado até as presas |
| Come | 1–1,5 s | 3–4 mordidas, dano por mordida |

## 5. Teia
- **Aviso:** 0,4–0,6 s, depois o projétil com mira à frente.
- **Ao acertar:** casulo, controles desligados, 2–3 s com "aperte para escapar" (~8 toques), depois puxa até a aranha e emenda no ataque 4.

## 6. Jumpscare 3D
| Tempo | O que acontece |
|---|---|
| −0,3 s | Silêncio |
| 0 | Corte seco para tela preta, com uma ViewportFrame 1,15× maior que a tela, grito e flash |
| 0 → 0,4 s | A aranha avança para a lente, as presas batem e a tela treme |
| ~1,2–1,5 s | Fade |

Use pouco: só quando a aranha come.

## 7. (Opcional) Clipes feitos no Blender
Armature com 3 ossos por pata. Faça os clipes com bake e grave as transformações num `.lua`. Um player em Luau aplica `Motor6D.Transform` misturado com a marcha procedural.

## Fontes
- **Licença MIT** (pode adaptar mantendo o aviso):
  - majidmanzarpour/threejs-procedural-spider
  - scenario-labs/skills (`AnimIK.luau`)
  - skyzwrl/procedural-animation
  - teddycitrus/ngmi
  - bzdghf/godot-spider
  - iltaen/spider_walker
  - datlass/Rbx-CCDIK
- **Docs:**
  - create.roblox.com/docs/animation/inverse-kinematics
  - /ui/viewport-frames
  - /physics/network-ownership
  - devforum.roblox.com/t/procedurally-animated-spider/1214067
