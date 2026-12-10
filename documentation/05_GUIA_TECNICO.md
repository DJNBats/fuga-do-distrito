# 5. Guia Técnico (para quem vai mexer no projeto)

## 5.1 Como os scripts se ligam às cenas
- **Autoloads** (Project Settings → Autoload, já configurados): `EventBus`, `DebugSettings`, `DifficultyManager`, `GameManager`.
- **`guard.tscn`**: raiz `CharacterBody2D` com `guard.gd`. Filhos: `CollisionShape2D`, `Perception` (Node2D + `perception.gd`) e `StateMachine` (Node + `state_machine.gd`), que por sua vez tem 8 filhos `Node`, cada um com o script do seu estado. O **nome do nó é o nome do estado** usado em `transition_to("Chase")`.
- **`elite_guard.tscn` / `squad_member.tscn`**: o mesmo padrão, mas sem StateMachine (a decisão vem da Behavior Tree ou do `Squad`).
- **Níveis**: um `Node2D` com um script que estende `World` e devolve o mapa em `get_layout()`. O `World` cria as paredes, a grelha do A\* e instancia NPCs, itens e jogador.
- **Demos**: cada `demo_*.tscn` é um `Node2D` com o script da demo, que constrói tudo em código.

## 5.2 Como criar um nível novo
1. Copiar `scripts/world/level_district.gd` com outro nome.
2. Editar o mapa, que é só texto:

| Símbolo | Significado | Símbolo | Significado |
|---|---|---|---|
| `#` | parede | `1`–`9` | guarda (FSM) |
| `.` | chão | `E` | guarda elite (Behavior Tree) |
| `O` | caixote | `S` | esquadrão |
| `P` | jogador | `B` | bando de pombos |
| `I` | documento | `a`–`z` | pontos de patrulha |
| `X` | extração | | |

3. Definir as rotas em `get_patrol_routes()`, por exemplo `{"1": "abcd"}` (o guarda 1 passa pelos pontos a, b, c, d).
4. Criar uma cena com um `Node2D` que use esse script e um filho `CanvasLayer` com `scripts/ui/hud.gd`.

## 5.3 Estrutura de scripts
```
scripts/
├── managers/            EventBus, GameManager, DebugSettings (autoloads)
├── player/              player.gd, stone.gd
├── ai/
│   ├── agents/          SteeringAgent → EnemyBase → Guard
│   ├── steering/        SteeringBehaviors (13), SteeringPath
│   ├── pathfinding/     GridPathfinder (AStarGrid2D), AStarCustom (didático)
│   ├── fsm/             StateMachine, State, guard_states/ (8 estados)
│   ├── behavior_tree/   core/ (Selector, Sequence, Inverter, Cooldown…), elite/
│   ├── perception/      Perception (visão/audição/memória), NoiseSystem
│   ├── group_behavior/  Squad, SquadMember, Bird
│   └── learning/        DifficultyManager (autoload), QLearner
├── world/               World (mapas em texto), level_district.gd, crate.gd
├── items/               Collectible, ExtractionZone
├── ui/                  hud.gd, main_menu.gd
└── demos/               scripts das demos + DemoPanel, DemoArena, MouseTarget
```

## 5.4 Ferramentas em `tests/`
- **`smoke_test.tscn`**: teste automático com 41 verificações (ver [guia de testes](04_GUIA_TESTES.md)). Correr antes de cada *merge*.
- **`screenshot.tscn`**: guarda uma captura PNG de qualquer cena, útil para o relatório:

```
godot --path . res://tests/screenshot.tscn -- res://scenes/demos/demo_fsm.tscn captura.png 120
```

## 5.5 Git
- A pasta `.godot/` é uma cache local e não vai para o repositório.
- Os ficheiros `.uid` **vão** para o repositório. O Godot 4.4+ usa-os para identificar cada script; sem eles, cada pessoa geraria os seus e haveria conflitos.
- A pasta `documentation/` tem um ficheiro `.gdignore`, para o Godot não importar as imagens como recursos do jogo.
