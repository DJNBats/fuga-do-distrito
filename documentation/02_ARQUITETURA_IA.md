# 2. Arquitetura de IA

## 2.1 Princípio: três camadas separadas

```
 ┌──────────────────────────────────────────────────────────────────────────┐
 │  PERCEÇÃO  (perception.gd)                                               │
 │  visão: cone + RayCast2D · audição: EventBus.noise_emitted ·             │
 │  memória: última posição/velocidade · alarmes partilhados                │
 └───────────────┬──────────────────────────────────────────────────────────┘
                 │ is_target_detected, suspicion, heard_noise, last_known_position…
 ┌───────────────▼──────────────────────────────────────────────────────────┐
 │  DECISÃO  — "o quê?"                                                     │
 │  Guarda: FSM (state_machine.gd + guard_states/*)                         │
 │  Elite : Behavior Tree (behavior_tree/core/* + elite_guard.gd)           │
 │  Squad : FSM de grupo (squad.gd)   ·   Pombos: regras reativas (bird.gd) │
 │  Global: DifficultyManager (DDA) ajusta parâmetros · QLearner (demo)     │
 └───────────────┬──────────────────────────────────────────────────────────┘
                 │ ações: move_to(), chase(), flee_from(), attack_player()…
 ┌───────────────▼──────────────────────────────────────────────────────────┐
 │  NAVEGAÇÃO / LOCOMOÇÃO  — "como?"                                        │
 │  GridPathfinder (AStarGrid2D + suavização) → SteeringPath                │
 │  SteeringBehaviors (13 comportamentos, soma ponderada com prioridades)   │
 │  SteeringAgent (CharacterBody2D: força → aceleração → velocidade)        │
 └──────────────────────────────────────────────────────────────────────────┘

 Comunicação entre NPCs/sistemas: EventBus (autoload) — noise_emitted,
 alarm_raised, reinforcements_requested, player_spotted, item_collected…
```

## 2.2 Hierarquia de classes

```
CharacterBody2D
 ├── Player                      (scripts/player/player.gd)
 └── SteeringAgent               (scripts/ai/agents/steering_agent.gd)
      ├── Bird                   (group_behavior/bird.gd)         — flocking
      └── EnemyBase              (agents/enemy_base.gd)           — vida, perceção, ações
           ├── Guard             (agents/guard.gd)                — FSM
           ├── EliteGuard        (behavior_tree/elite/...)        — Behavior Tree
           └── SquadMember       (group_behavior/squad_member.gd) — comandado pelo Squad
Node2D: Squad (coordenador de grupo), World (construtor de mapas ASCII), Perception
RefCounted: SteeringBehaviors, SteeringPath, GridPathfinder, AStarCustom,
            BTNode (+ Selector, Sequence, Inverter, Cooldown, Condition, Action),
            BehaviorTree, QLearner
Autoloads: EventBus, DebugSettings, DifficultyManager, GameManager
```

## 2.3 Steering Behaviors (`scripts/ai/steering/steering_behaviors.gd`)

Integração em `SteeringAgent._apply_steering()`: `a = F/m; v += a·dt; |v| ≤ v_max; move_and_slide()`.

**Combinação:** soma ponderada truncada **com prioridades** (Buckland). A ordem é Wall Avoidance → Obstacle Avoidance → Evasion → Flee → Separation → Alignment → Cohesion → Seek → Arrive → Pursuit → Offset Pursuit → Path Following → Wander. As forças acumulam-se até se atingir `max_force`, por isso evitar paredes nunca é "abafado" por um Seek forte.

| Comportamento | Fórmula / ideia | Onde é usado no jogo |
|---|---|---|
| Seek | `desejada = (alvo−pos)·v_max ; F = desejada − v` | base de Path Following |
| Flee | inverso do Seek, só dentro da `panic_distance` | demo; base de Evasion |
| Arrive | Seek com travagem dentro de `arrive_slowing_radius` | último waypoint, investigar, regressar ao posto, pombos a voltar a casa |
| Pursuit | Seek à posição prevista `p + v·(d/(v_max+|v|))` | Guarda/Elite/Esquadrão em CHASE com linha de visão |
| Evasion | Flee da posição prevista do perseguidor | Guardas em FLEE, pombos assustados |
| Wander | alvo aleatório num círculo projetado à frente | Pombos |
| Obstacle Avoidance | caixa de deteção ∝ velocidade; força lateral + travagem | Caixotes (grupo `obstacles`) |
| Wall Avoidance | 3 feelers com raycast; força = normal × penetração | Todos os NPCs |
| Path Following | Seek ao waypoint atual, Arrive no último | Todas as deslocações com A* |
| Offset Pursuit | Arrive a `líder + offset` rodado pela direção do líder | Formação em V do esquadrão |
| Separation | Σ normalizar(pos−viz)·k/d | Todos os inimigos (grupo `enemies`), pombos, esquadrão |
| Alignment | direção média dos vizinhos | Pombos, busca em grupo do esquadrão |
| Cohesion | Seek ao centro de massa dos vizinhos | Pombos, busca em grupo do esquadrão |

Cada comportamento liga-se com `steering.set_on(Behavior.X, on)` e ajusta-se com `steering.weights[...]` e com os parâmetros públicos. A **Demo 1** expõe tudo isto em checkboxes e sliders.

## 2.4 Pathfinding (`scripts/ai/pathfinding/`)

1. `World` converte o mapa ASCII numa grelha e marca como sólidas as paredes (`#`) e os caixotes (`O`).
2. `GridPathfinder` usa o **`AStarGrid2D`** nativo (heurística Octile, diagonais sem cortar cantos).
3. **Suavização ("string pulling"):** remove waypoints intermédios enquanto houver linha de visão com folga igual ao raio do agente.
4. O caminho passa a ser um `SteeringPath` seguido pelo **Path Following** (steering), o que dá movimento suave e natural.
5. **Recálculo quando o alvo muda:** `EnemyBase.move_to()` só recalcula se o destino se moveu mais de 24 px, com um intervalo mínimo de 0,4 s.
6. **Chase híbrido:** com linha de visão usa Pursuit puro; sem ela usa A* até à última posição conhecida.
7. **Wall Avoidance só sem caminho.** Enquanto segue um caminho A*, o agente desliga o Wall Avoidance. Nas portas de 1 célula, as antenas laterais tocavam nos dois lados do vão e empurravam o agente para trás, deixando-o preso (bug encontrado pelo teste automático). O caminho suavizado já tem folga igual ao raio do agente e o `move_and_slide()` resolve contactos residuais. O Wall Avoidance volta a ligar-se no Pursuit direto, no Arrive, na formação e na fuga.

`AStarCustom` é um A* didático em GDScript que devolve os nós explorados. Na **Demo 2** compara as heurísticas Manhattan, Euclidiana, Octile e Dijkstra, e o peso `w`, com o AStarGrid2D.

> **NavigationAgent2D:** não se usou porque o mapa já é uma grelha. O AStarGrid2D é mais simples, determinístico e fácil de explicar. A camada `move_to()` isola esta decisão: trocar para NavigationAgent2D só altera esse método.

## 2.5 Máquina de Estados Finita — Guarda

```
                 ┌───────── ruído / alarme / vislumbre ─────────┐
                 ▼                                              │
  ┌────────┐  ┌─────────────┐  vê jogador  ┌──────────────────┐ │
  │ PATROL │─▶│ INVESTIGATE │─────────────▶│CALL_REINFORCEMENTS│ │
  └───▲────┘  └──────┬──────┘  (cooldown)  └────────┬─────────┘ │
      │       chegou + olhou                  0.8 s │           │
      │              ▼                              ▼           │
  ┌───┴──────────┐   │   ┌────────┐  em alcance  ┌────────┐     │
  │RETURN_TO_POST│◀──┴───│ SEARCH │◀─perdeu-o────│ CHASE  │◀────┘
  └───▲──────────┘ timeout└───┬────┘              └──┬──▲──┘
      │                       └──── vê jogador ──────┘  │ fora de alcance
      │                                             ┌───▼────┐
      │        (qualquer estado) vida < 35 %        │ ATTACK │
      └──── recuperou 70 % ──── ┌──────┐ ◀──────────└────────┘
                                │ FLEE │  (pede reforços ao entrar)
                                └──────┘
```

As transições dependem de: **visão** (`is_target_detected`, `suspicion`), **audição** (`heard_noise`), **distância** (`can_attack`), **vida** (`is_badly_hurt`), **aliados** (o pedido de reforços ativa o Squad), **alarmes** (`alarm_active`, com raio de 650 px) e **memória** (`time_since_seen`). As verificações partilhadas estão em `guard_state.gd` (`check_threats`, `check_suspicion`, `check_hearing`).

## 2.6 Behavior Tree — Guarda Elite

```
? Raiz (Selector reativo = prioridades)
├─ → Sobreviver         [Ferido? (<35 %, histerese até 70 %)] → Fugir e recuperar
├─ → Pedir reforços     [Detetado?] [Aliados perto?] → Cooldown(25 s) → Rádio
├─ → Combater           [Detetado?] → ? Tática
│                                      ├─ → [Em alcance?] → Atacar
│                                      ├─ → [Aliado já persegue?] → Flanquear
│                                      └─ Perseguir (Pursuit)
├─ → Caçar pela memória [Lembra-se?] → Ir à última posição conhecida
├─ → Investigar ruído   [Ouviu ruído/alarme?] → Investigar
└─ Patrulhar
```

Os nós estão em `behavior_tree/core/`: Selector, Sequence, Inverter, Cooldown, Condition e Action. A árvore é reavaliada a cada tick, por isso um ramo mais prioritário interrompe os de baixo. O blackboard guarda `delta` e a ação ativa. A **Demo 6** mostra a árvore em tempo real (▶ RUNNING, ✔ SUCCESS, ✘ FAILURE).

## 2.7 Perceção (`scripts/ai/perception/`)

- **Visão:** o jogador é visível se estiver dentro do alcance × `visibility` do jogador (0,6 se agachado), dentro do cone (`|ângulo| < metade do ângulo de visão`) **e** se a linha de visão estiver livre (`RayCast2D.force_raycast_update()` contra a camada `world`). Abaixo de 36 px deteta mesmo pelas costas.
- **Suspeita / tempo de reação:** `suspicion += dt / reaction_time`. Ao chegar a 1 o jogador fica DETETADO. Sem visão, decai.
- **Audição:** `NoiseSystem.emit_noise(pos, raio)` → `EventBus.noise_emitted`. É ouvido se `distância ≤ raio × audição`, com o raio a 50 % quando há paredes no meio.
- **Memória:** guarda `last_known_position`, `last_known_velocity` (usada para prever para onde o jogador fugiu no SEARCH) e `time_since_seen` (esquece ao fim de 10–14 s).
- **Eventos partilhados:** `alarm_raised` (o rádio chega aos NPCs a menos de 650 px), `reinforcements_requested` (ativa o Squad) e perceção partilhada dentro do esquadrão.
- **Cone desenhado:** cone recortado pelas paredes com 18 raycasts (F1). Verde = calmo, amarelo = suspeita, vermelho = detetado.

## 2.8 Comportamento de grupo

**Esquadrão (`squad.gd`):** FSM de grupo IDLE → DEPLOY → ENGAGE → SEARCH → RETURN.
- **Leader Following / Offset Pursuit:** os seguidores ocupam slots em V no espaço local do líder. Se ficarem sem linha de visão para o líder, usam A* até ao seu slot.
- **Flocking:** durante o SEARCH, Separation, Alignment e Cohesion juntam-se ao Offset Pursuit (com peso 0,6), o que dá uma busca "solta" em grupo.
- **Perceção partilhada:** se um membro vê o jogador, todos recebem a posição (`shared_last_known`).
- **Reforços coordenados:** são ativados por qualquer guarda em CALL_REINFORCEMENTS ou FLEE, ou pelo Elite.

**Pombos (`bird.gd`):** boids (Wander + S/A/C + Arrive para casa). Quando se assustam ligam Evasion forte e **propagam** o susto aos vizinhos. O primeiro emite um ruído de 240 px, o que transforma flocking em mecânica de jogo.

## 2.9 Aprendizagem

**Dificuldade adaptativa (no jogo): `difficulty_manager.gd`**

`d = preset + offset_aprendido + offset_ao_vivo` (com `d` entre 0 e 1)
- **Ao vivo:** a cada 20 s, 3 ou mais deteções baixam 0,05 e nenhuma deteção sobe 0,03 (limite de ±0,2).
- **Entre partidas:** uma vitória sobe 0,05 (+0,05 extra se houve 2 ou menos deteções) e uma derrota baixa 0,08 (limite de ±0,3). Os valores ficam guardados em `user://difficulty.cfg`, por isso o jogo "lembra-se" do jogador.
- Todos os NPCs leem os parâmetros em tempo real (visão, reação, velocidade, audição, dano).

**Q-Learning (Demo 7): `q_learner.gd`.** Q-learning tabular genérico (α, γ, ε-greedy com decaimento, guardar/carregar). Na demo, um agente aprende a atravessar uma grelha com guardas.

**Expansão proposta (fase 8+):** aplicar o `QLearner` à camada tática do Elite.
- Estado = (distância ao jogador: perto/médio/longe, vida: alta/baixa, aliados a perseguir: sim/não, jogador visível: sim/não), ou seja 24 estados.
- Ações = {Perseguir, Flanquear, Pedir reforços, Emboscar na última posição}.
- Recompensa: +1 por segundo com o jogador em alcance, +10 se o jogador perde, −5 se o jogador escapa (SEARCH falhado), −0,01 por segundo.
- Integração: substituir o Selector "Tática" por um nó `BTQLearningSelector` que pergunta ao `QLearner` qual filho executar e atualiza Q quando o filho termina. A tabela fica em `user://` e aprende ao longo das partidas.

Alternativa simples: um **algoritmo genético** para otimizar os pesos de steering (por exemplo, a formação do esquadrão), avaliando cada indivíduo pelo tempo até apanhar um jogador simulado.
