# 1. Decisão e Documento de Design — *Fuga do Distrito*

## 1.1 Análise das seis ideias

Critérios avaliados de 1 a 5: **IA** = quantos algoritmos obrigatórios a ideia demonstra de forma natural; **Viab.** = viabilidade em 7 semanas com 15 alunos de nível iniciante/intermédio; **Mód.** = facilidade de dividir em módulos independentes; **Jog.** = facilidade de ter um protótipo jogável cedo; **Exp.** = potencial de expansão; **Apres.** = clareza numa apresentação académica.

| Ideia | IA | Viab. | Mód. | Jog. | Exp. | Apres. | Total | Comentário |
|---|---|---|---|---|---|---|---|---|
| **1. Fuga do Distrito** (stealth) | **5** | **5** | **5** | **5** | 5 | **5** | **30** | Todos os algoritmos têm um papel *visível*. Guardas = FSM, elite = BT, visão/audição são a mecânica central. |
| 2. Guardiões da Floresta | 4 | 4 | 4 | 4 | 5 | 4 | 25 | Flocking muito natural; FSM/BT e perceção ficam menos centrais. Sobrevivência exige inventário/crafting (fora do tema de IA). |
| 3. Trânsito Inteligente | 3 | 3 | 4 | 2 | 4 | 4 | 20 | É uma simulação, não um jogo. Pouca perceção e Behavior Trees forçadas. Faixas e cruzamentos são trabalhosos. |
| 4. Defesa da Base | 4 | 3 | 4 | 4 | 4 | 3 | 22 | Muitas unidades exigem balanceamento e economia; a stealth e a perceção ficam de fora. |
| 5. Resgate Urbano | 4 | 4 | 4 | 3 | 4 | 4 | 23 | Boa coordenação multiagente, mas falta um antagonista: Pursuit/Evasion, ataque e fuga ficam artificiais. |
| 6. Futebol Robótico | 4 | 2 | 3 | 3 | 3 | 4 | 19 | A física da bola e as táticas são difíceis de afinar; o pathfinding em A* faz pouco sentido num campo aberto. |

## 1.2 Decisão: **Ideia 1 — Fuga do Distrito**

**Justificação**

- **Maior demonstração de IA.** Num jogo de stealth a IA *é* o jogo. O jogador interage diretamente com a perceção (esconder-se, fazer ruído), com a FSM (ver os guardas mudarem de estado), com o pathfinding (perseguições pelo labirinto) e com o comportamento de grupo (reforços em formação). Os 13 steering behaviors têm um uso concreto, e os pombos acrescentam flocking puro.
- **Viável para a turma.** Tudo é 2D top-down com formas geométricas desenhadas em código: não há animações, sprites nem física complexa. O mapa é um ficheiro de texto ASCII, por isso qualquer aluno edita níveis sem aprender TileMaps.
- **Complexidade adequada.** O núcleo (jogador + guarda FSM + A*) fica jogável na semana 2. Tudo o resto acrescenta-se por camadas.
- **Divisão em módulos.** Steering, pathfinding, perceção, FSM, BT, grupo, aprendizagem, nível e UI ficam em pastas independentes, com interfaces simples (`move_to()`, `perception.is_target_detected`, sinais do `EventBus`).
- **Qualidade do resultado.** Os overlays de debug (cones de visão, caminhos, vetores, estados) tornam cada algoritmo *visível* durante a apresentação.
- **Tempo estimado:** 7 semanas (ver roadmap). O protótipo atual já cobre as fases 1 a 8.

## 1.3 Documento de design (GDD)

| Campo | Valor |
|---|---|
| **Nome** | Fuga do Distrito |
| **Género** | Stealth / sobrevivência |
| **Plataforma** | PC (Windows/Linux/macOS), Godot 4.3+, renderer *Compatibility* (corre em computadores modestos) |
| **Perspetiva** | 2D top-down |
| **Arte** | Formas geométricas desenhadas com `_draw()`, sem assets pagos nem externos |

**Objetivo do jogador:** infiltrar-se no distrito vigiado, recolher **3 documentos secretos** e chegar à **zona de extração**.

**Regras principais**
- Correr (Shift) é rápido mas gera ruído (raio de 210 px). Andar gera pouco ruído (70 px). Agachado (Ctrl) não faz ruído, é lento e os guardas veem-no a 60 % da distância.
- Estar no cone de visão de um guarda enche a barra de **suspeita**; quando chega a 100 % o jogador fica **detetado**. O tempo de reação depende da dificuldade.
- **Taser** (Espaço): atordoa e fere os guardas a curta distância (cooldown de 1 s, faz ruído). Um guarda muito ferido **foge** e pede reforços.
- **Pedra** (Q ou botão direito): ruído à distância que **distrai** os guardas (cooldown de 3 s).
- Os **pombos** assustam-se se o jogador correr perto deles e o bater de asas é um ruído que alerta os guardas.
- Os guardas causam dano por segundo em alcance curto.

**Vitória:** entrar na extração com os 3 documentos. **Derrota:** vida a 0.

**Tipos de NPC**

| NPC | Cor | Decisão | Algoritmos em destaque |
|---|---|---|---|
| Guarda | vermelho | **FSM** (8 estados) | Path Following + A*, Pursuit, Flee/Evasion, perceção, memória |
| Guarda Elite | roxo com coroa | **Behavior Tree** | Prioridades, cooldown, flanqueamento tático |
| Esquadrão de Reforço (líder + 3) | laranja (líder com losango) | FSM de **grupo** (Squad) | Offset Pursuit, Leader Following, Flocking, perceção partilhada |
| Pombos | cinzento | Flocking reativo | Separation, Alignment, Cohesion, Wander, Evasion, propagação do susto |

**Mapa:** "O Distrito", com 40×23 células de 32 px: armazém, rua, banca do mercado, escritórios, sala de extração (vigiada pelo guarda 5), praça com pombos, mercado, beco de partida e quartel do esquadrão. Está definido em ASCII em `scripts/world/level_district.gd`.

**Interface (HUD):** documentos (x/3), barra de vida, cooldowns do taser e da pedra, postura, dificuldade atual (com os valores aprendidos), estado do esquadrão, mensagens (por exemplo, "Foste detetado!") e ecrã de fim de jogo com estatísticas.

**Níveis de dificuldade:** Fácil, Normal e Difícil (valor base `d` = 0,2 / 0,5 / 0,8) mais **dificuldade adaptativa** opcional. `d` controla o alcance de visão (200 a 340 px), o ângulo (70° a 110°), o tempo de reação (0,9 a 0,25 s), a velocidade (×0,85 a ×1,15), a audição (×0,8 a ×1,3) e o dano por segundo (12 a 30).

**Controlos:** WASD ou setas · Shift · Ctrl/C · Espaço · Q ou botão direito · Tab (câmara) · R (recomeçar) · Esc (menu) · F1–F5 (debug).
