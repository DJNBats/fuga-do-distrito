# 3. Roadmap (7 semanas) e Divisão da Turma (15 alunos)

> O repositório já traz uma **implementação de referência** das fases 1 a 8. Para a turma, cada fase passa a ser *compreender → testar → melhorar/expandir → documentar*. As fases sobrepõem-se porque as equipas trabalham em paralelo, cada uma na sua pasta.

## 3.1 Calendário

| Semana | Fases | Marco no fim da semana |
|---|---|---|
| S1 | F1 Protótipo básico · F2 Steering | Toda a gente abre o projeto, joga e corre a Demo 1. Fica definida a convenção de código e o Git. |
| S2 | F3 Pathfinding · F4 FSM | Guarda patrulha, investiga e persegue pelo labirinto (Demos 2 e 3). |
| S3 | F5 Perceção | Cone, suspeita, audição, memória e alarme afinados. Primeiro teste com colegas. |
| S4 | F6 Comportamento de grupo | Esquadrão e pombos integrados no nível (Demos 4 e 5). |
| S5 | F7 Behavior Tree · F8 Aprendizagem | Elite com BT, DDA calibrada, Q-learning (Demos 6 e 7) e protótipo da extensão tática. |
| S6 | F9 Polimento e testes | 2.º nível, balanceamento, correção de bugs, sessão de testes com 5 ou mais jogadores. |
| S7 | F10 Documentação e apresentação | Relatório, vídeo de 3 min, ensaio da apresentação, build exportada. |

## 3.2 Fases

### F1 — Protótipo básico
- **Objetivo:** projeto Godot 4 a correr com o jogador, o mapa ASCII, o menu e a HUD.
- **Tarefas:** estrutura de pastas, autoloads (EventBus, GameManager, DebugSettings), Input Map em código, `World` com construtor ASCII, `Player`.
- **Ficheiros:** `project.godot`, `scripts/managers/*`, `scripts/world/world.gd`, `scripts/player/*`, `scenes/main/*`, `scenes/levels/*`, `scripts/ui/*`.
- **Concluído quando:** o jogador anda, colide com as paredes, recolhe documentos e vence na extração.
- **Problemas possíveis:** caminhos `res://` errados, autoloads com `class_name` igual ao nome do autoload (dá conflito), CRLF/LF no Git.

### F2 — Movimento e Steering
- **Objetivo:** os 13 steering behaviors com movimento suave, ligáveis, desligáveis e ajustáveis.
- **Tarefas:** `SteeringAgent` (integração física), `SteeringBehaviors` (comportamentos + soma com prioridades), `SteeringPath`, Demo 1.
- **Ficheiros:** `scripts/ai/agents/steering_agent.gd`, `scripts/ai/steering/*`, `scripts/demos/demo_steering.gd`.
- **Concluído quando:** cada cenário da Demo 1 funciona e os vetores (F3) fazem sentido.
- **Problemas possíveis:** agentes a tremer (força máxima alta e massa baixa), presos em cantos (aumentar o peso de Wall Avoidance ou o comprimento das feelers), rotação brusca (usar `turn_rate`).

### F3 — Pathfinding
- **Objetivo:** A* (AStarGrid2D) + Path Following, com recálculo quando o alvo muda.
- **Tarefas:** `GridPathfinder` (grelha, conversões, suavização), `AStarCustom` didático, `EnemyBase.move_to()`, Demo 2.
- **Ficheiros:** `scripts/ai/pathfinding/*`, `scripts/ai/agents/enemy_base.gd`, `scripts/demos/demo_pathfinding.gd`.
- **Concluído quando:** NPCs atravessam o mapa sem tocar nas paredes e a Demo 2 mostra a diferença entre heurísticas.
- **Problemas possíveis:** alvo dentro de parede (usar `nearest_walkable`), custo de recalcular todos os frames (throttle), suavização demasiado agressiva (aumentar `clearance`).

### F4 — FSM
- **Objetivo:** Guarda com 8 estados e transições claras.
- **Tarefas:** `StateMachine`, `State`, `GuardState` (transições partilhadas), 8 estados, `guard.tscn`, Demo 3.
- **Ficheiros:** `scripts/ai/fsm/*`, `scripts/ai/agents/guard.gd`, `scenes/enemies/guard.tscn`.
- **Concluído quando:** o diagrama da secção 2.5 é reproduzível na Demo 3 e as transições aparecem na consola.
- **Problemas possíveis:** oscilação entre estados (usar histerese/timers), estados que não limpam o steering (chamar sempre `clear_movement()` em `enter`).

### F5 — Perceção
- **Objetivo:** visão (cone + raycast), audição, memória e alarmes.
- **Tarefas:** `Perception`, `NoiseSystem`, ruídos do jogador (correr, taser, pedra), cone recortado pelas paredes.
- **Ficheiros:** `scripts/ai/perception/*`, `scripts/player/player.gd`, `scripts/player/stone.gd`.
- **Concluído quando:** agachar atrás de paredes evita a deteção, a pedra distrai e o guarda procura onde o jogador foi visto pela última vez.
- **Problemas possíveis:** raycast a colidir com o próprio NPC (usar camadas: world = 1), deteção instantânea frustrante (afinar `reaction_time`).

### F6 — Comportamento de grupo
- **Objetivo:** esquadrão em formação (Offset Pursuit / Leader Following + Flocking) e pombos (boids).
- **Tarefas:** `Squad`, `SquadMember`, `Bird`, Demos 4 e 5.
- **Ficheiros:** `scripts/ai/group_behavior/*`, `scenes/enemies/squad_member.tscn`.
- **Concluído quando:** o esquadrão chega em V ao local do pedido, faz a busca em grupo e regressa. Os pombos dispersam e alertam os guardas.
- **Problemas possíveis:** seguidores presos atrás de paredes (fallback A*), bandos que se separam (subir Cohesion ou o raio de vizinhança).

### F7 — Behavior Tree
- **Objetivo:** Guarda Elite com prioridades (fugir > reforços > combater > memória > ruído > patrulha).
- **Tarefas:** nós genéricos, `BehaviorTree` (com `describe()`), `EliteGuard`, Demo 6.
- **Ficheiros:** `scripts/ai/behavior_tree/**`, `scenes/enemies/elite_guard.tscn`.
- **Concluído quando:** cada ramo é ativável na Demo 6 e o flanqueamento acontece quando um aliado persegue.
- **Problemas possíveis:** ações que não reinicializam ao mudar de ramo (usar `_enter_mode`), cooldown a contar antes do SUCCESS.

### F8 — Aprendizagem automática
- **Objetivo:** dificuldade adaptativa no jogo e Q-learning demonstrável.
- **Tarefas:** `DifficultyManager` (persistência), `QLearner`, Demo 7, protótipo opcional do `BTQLearningSelector` (secção 2.9).
- **Ficheiros:** `scripts/ai/learning/*`, `scripts/demos/demo_qlearning.gd`.
- **Concluído quando:** após 2 vitórias o jogo fica visivelmente mais difícil (e o inverso). Na Demo 7 o agente converge (taxa de sucesso acima de 90 %).
- **Problemas possíveis:** oscilação da DDA (limites e janelas), Q-learning sem convergir (α demasiado alto, ε sem decaimento).

### F9 — Polimento e testes
- **Objetivo:** jogo estável, equilibrado e agradável.
- **Tarefas:** 2.º nível (só texto ASCII), sons gratuitos (opcional, ex.: Kenney.nl, CC0), afinar parâmetros, testes com o checklist do `04_GUIA_TESTES.md`, medir FPS com 20+ NPCs.
- **Concluído quando:** não há bugs bloqueantes e 5 jogadores externos terminam o nível em 3 a 10 minutos.
- **Problemas possíveis:** desempenho dos cones com muitos NPCs (desligar F1 ou reduzir os raios).

### F10 — Documentação e apresentação
- **Objetivo:** relatório e apresentação que mostrem cada algoritmo.
- **Tarefas:** relatório (pode reutilizar esta pasta), diagramas, vídeo, guião da apresentação (uma demo por algoritmo e depois o jogo completo com overlays ligados), export Windows/Linux.
- **Concluído quando:** a apresentação corre em 15 minutos sem improvisos.

## 3.3 Divisão da turma (7 equipas, 15 alunos)

| Equipa | Alunos | Responsabilidade (pastas) | Entregáveis |
|---|---|---|---|
| **A. Motor e arquitetura** | 2 | `managers/`, `world/`, `project.godot`, integração, Git, revisão de código | Convenções, merges semanais, export final |
| **B. Steering** | 2 | `ai/steering/`, `ai/agents/steering_agent.gd`, Demo 1 | Afinação dos 13 comportamentos, secção do relatório |
| **C. Pathfinding** | 2 | `ai/pathfinding/`, `move_to()`, Demo 2 | Comparação de heurísticas (tabela de nós explorados e tempo) |
| **D. Decisão (FSM + BT)** | 3 | `ai/fsm/`, `ai/behavior_tree/`, Demos 3 e 6 | Diagramas de estados e da árvore, novos estados/ramos |
| **E. Perceção** | 2 | `ai/perception/`, ruídos do jogador | Afinação da stealth, testes de visão e audição |
| **F. Grupo e aprendizagem** | 2 | `ai/group_behavior/`, `ai/learning/`, Demos 4, 5 e 7 | Formações, DDA calibrada, extensão Q-learning |
| **G. Level design, UI, testes e documentação** | 2 | `levels/`, `ui/`, `documentation/` | 2.º nível, HUD/menu, plano de testes, relatório e slides |

**Regras de colaboração**
- Uma branch por equipa (`feat/steering`, …) e um *pull request* revisto pela equipa A.
- As interfaces entre módulos ficam congeladas a partir da S2: `move_to()`, `chase()`, `flee_from()`, `perception.*` e os sinais do `EventBus`. Para as mudar é preciso combinar com a equipa A.
- Cada equipa mantém a sua cena de demonstração a funcionar (servem de teste de regressão).
- Reunião de 15 minutos por semana com todos os responsáveis de equipa.
