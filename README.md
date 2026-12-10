# Fuga do Distrito

**Projeto final de Inteligência Artificial para Jogos** · 4.º ano de Engenharia Informática e Telecomunicações
Feito em Godot 4 (2D), só com GDScript e formas geométricas simples.

![Mapa completo do jogo, com os guardas, os seus campos de visão e as rotas de patrulha](documentation/imagens/mapa.png)

> **A ideia numa frase:** és um infiltrado num distrito vigiado; tens de roubar 3 documentos e fugir, e tudo o que te tenta impedir é controlado por um algoritmo estudado na disciplina.

**Índice:** [O jogo](#o-jogo-em-1-minuto) · [Porquê este jogo](#porque-escolhemos-este-jogo) · [Como pensa um guarda](#como-pensa-um-guarda) · [Matéria → jogo](#da-matéria-para-o-jogo) · [Os algoritmos](#os-algoritmos-explicados-de-forma-simples) · [Como correr](#como-correr) · [Roteiro de 10 minutos](#roteiro-de-10-minutos-para-avaliar) · [Limitações](#o-que-ficou-de-fora-e-porquê)

---

## O jogo em 1 minuto

O jogador é o círculo **azul**. Precisa de:

1. apanhar os **3 documentos** (losangos amarelos);
2. chegar à zona de **extração**, no canto superior direito;
3. não ser apanhado. Se a vida chegar a zero, perde.

Não ganha quem dispara melhor, ganha quem **percebe como os inimigos pensam**. É por isso que o jogo serve para mostrar IA:

| O jogador faz… | …e a IA reage assim |
|---|---|
| Corre | Faz barulho. Os guardas próximos ouvem e vêm ver. |
| Anda agachado | Não faz barulho e é mais difícil de ver, mas é lento. |
| Atira uma pedra | Os guardas vão investigar o sítio onde ela caiu. |
| Usa o taser | O guarda fica atordoado e ferido. Se ficar muito ferido, foge. |
| Corre perto dos pombos | O bando levanta voo e o barulho denuncia-o. |

### Quem é quem

| Personagem | Como se reconhece | O que o controla |
|---|---|---|
| **Guarda** | vermelho | Máquina de Estados Finita (FSM) |
| **Guarda Elite** | roxo, com anel amarelo | Behavior Tree |
| **Esquadrão de reforço** | laranja, um líder e três seguidores | Comportamento de grupo |
| **Pombos** | pequenas setas cinzentas | Flocking |

---

## Porque escolhemos este jogo

Comparámos seis ideias (floresta, trânsito, defesa de base, drones de resgate, futebol robótico e esta). Escolhemos o jogo de infiltração porque, aqui, **a IA não é um enfeite: é o próprio jogo**. Sem guardas que veem, ouvem, procuram e se coordenam, não havia nada para jogar.

Partimos da matéria para o jogo, e não ao contrário. Para cada tema perguntámos: *que situação do jogo só funciona se este algoritmo existir?*

- Queríamos mostrar **perceção** → o jogador tem de se poder esconder e fazer barulho.
- Queríamos mostrar **pathfinding** → o mapa tem salas, portas e obstáculos.
- Queríamos mostrar **flocking** → os pombos são um alarme vivo, e não só decoração.
- Queríamos mostrar **coordenação** → um guarda sozinho pode pedir reforços.

A comparação completa das seis ideias está em [Decisão e design](documentation/01_DECISAO_E_DESIGN.md).

---

## Como pensa um guarda

Todos os inimigos seguem os mesmos três passos, dezenas de vezes por segundo:

```mermaid
flowchart LR
    A["1 · PERCEBER<br/>O que vejo? O que ouço?<br/>Onde o vi pela última vez?"] --> B["2 · DECIDIR<br/>Patrulho, investigo,<br/>persigo ou fujo?"]
    B --> C["3 · MOVER<br/>Que caminho faço?<br/>Como evito obstáculos?"]
    C --> A
```

No código, cada passo está separado dos outros. Por isso foi possível dar ao Guarda uma FSM e ao Elite uma Behavior Tree **sem mudar nada na forma como veem ou andam**.

### Um exemplo, passo a passo

![Um guarda em perseguição: o cone de visão está vermelho e os reforços já vêm a caminho](documentation/imagens/perseguicao.png)

1. O guarda patrulha. O jogador entra no cone de visão → **perceção**
2. O guarda desconfia durante uma fração de segundo, até ter a certeza → **tempo de reação**
3. Pára e pede reforços pelo rádio → a **FSM** muda de estado
4. O esquadrão sai da base pelo caminho mais curto → **A\***
5. Os três seguidores mantêm a formação atrás do líder → **Offset Pursuit**
6. O guarda persegue, apontando para onde o jogador *vai estar* → **Pursuit**
7. O jogador esconde-se. O guarda vai ao último sítio onde o viu e procura à volta → **memória**
8. Não encontra nada, desiste e volta ao posto → a **FSM** regressa à patrulha

Na imagem, as linhas azuis são os caminhos calculados e a palavra por cima do guarda (`CHASE`) é o estado em que está. Estas ajudas visuais ligam-se e desligam-se com as teclas **F1 a F5**.

---

## Da matéria para o jogo

| Tema da disciplina | Em palavras simples | Onde aparece no jogo | Ver isolado |
|---|---|---|---|
| **Steering Behaviors** | Forças que empurram a personagem de forma natural | Todos os movimentos dos NPCs | Demo 1 |
| **Pathfinding (A\*)** | Encontrar o caminho mais curto sem atravessar paredes | Patrulhas, perseguições, reforços | Demo 2 |
| **Máquina de Estados (FSM)** | "Estou a fazer *isto*, até acontecer *aquilo*" | Guarda | Demo 3 |
| **Perceção artificial** | Ver, ouvir e lembrar-se | Todos os inimigos | Demo 3 |
| **Flocking** | Cada um segue 3 regras simples e nasce um bando | Pombos; buscas do esquadrão | Demo 4 |
| **Comportamento de grupo** | Um líder e seguidores em formação | Esquadrão de reforço | Demo 5 |
| **Behavior Tree** | Uma lista de prioridades, da mais urgente para a menos | Guarda Elite | Demo 6 |
| **Tomada de decisão** | Escolher a tática conforme a situação | Elite: atacar, flanquear ou perseguir | Demo 6 |
| **Aprendizagem** | Melhorar com a experiência | Dificuldade que se adapta ao jogador; Q-learning em demo própria | Demo 7 |

---

## Os algoritmos, explicados de forma simples

### 1. Steering Behaviors: andar de forma natural

Em vez de "salta para a posição X", cada personagem recebe **pequenas forças**: uma puxa para o alvo, outra afasta das paredes, outra afasta dos colegas. A soma dá um movimento com aceleração e curvas.

| Grupo | Comportamentos |
|---|---|
| Ir e fugir | Seek (ir), Flee (fugir), Arrive (ir e travar a tempo) |
| Prever | Pursuit (cortar o caminho ao alvo), Evasion (fugir de onde o outro *vai* estar) |
| Passear e seguir | Wander (passeio aleatório suave), Path Following (seguir um caminho) |
| Não bater | Obstacle Avoidance (caixotes), Wall Avoidance (paredes) |
| Em grupo | Offset Pursuit (manter lugar na formação), Separation, Alignment, Cohesion |

São **13 comportamentos**. Quando há várias forças ao mesmo tempo, as mais urgentes contam primeiro: não bater na parede vale mais do que chegar depressa.

![Demo 1: um agente a seguir um circuito, com as forças desenhadas](documentation/imagens/demo_steering.png)

Código: [`steering_behaviors.gd`](scripts/ai/steering/steering_behaviors.gd)

### 2. Pathfinding: encontrar o caminho

O mapa é uma grelha de quadrados. O **A\*** explora primeiro os quadrados que parecem levar mais depressa ao destino, somando *o que já andou* com *uma estimativa do que falta*.

Depois o caminho é alisado, para o guarda não andar aos ziguezagues, e entregue ao steering. Ou seja: **o A\* diz por onde ir, o steering diz como andar.**

Fizemos duas versões: a que vem com o Godot, usada no jogo por ser rápida, e uma **escrita por inteiro em GDScript**, para mostrar como funciona por dentro.

![Demo 2: os quadrados coloridos são os que o A* explorou](documentation/imagens/demo_pathfinding.png)

Na Demo 2 pode trocar-se a heurística e ver a diferença: o Dijkstra explora quase tudo, o A\* vai quase direto.

Código: [`grid_pathfinder.gd`](scripts/ai/pathfinding/grid_pathfinder.gd) · [`astar_custom.gd`](scripts/ai/pathfinding/astar_custom.gd)

### 3. FSM: o cérebro do Guarda

O guarda está sempre em **um** de 8 estados, e só muda quando acontece alguma coisa:

```mermaid
stateDiagram-v2
    state "Pedir reforços" as PedirReforcos
    [*] --> Patrulhar
    Patrulhar --> Investigar: ouviu ou vislumbrou algo
    Investigar --> Voltar: não era nada
    Patrulhar --> PedirReforcos: viu o jogador
    Investigar --> PedirReforcos: viu o jogador
    PedirReforcos --> Perseguir: avisou pelo rádio
    Perseguir --> Atacar: está perto
    Atacar --> Perseguir: o jogador afastou-se
    Perseguir --> Procurar: perdeu-o de vista
    Procurar --> Voltar: desistiu
    Voltar --> Patrulhar: chegou ao posto
    Atacar --> Fugir: vida baixa
    Perseguir --> Fugir: vida baixa
    Fugir --> Voltar: recuperou
```

O diagrama mostra as mudanças principais. Há dois casos que valem para quase todos os estados: com vida baixa, o guarda foge; e se já pediu reforços há pouco tempo, passa logo à perseguição.

Código: [`state_machine.gd`](scripts/ai/fsm/state_machine.gd) · [um ficheiro por estado](scripts/ai/fsm/guard_states)

### 4. Perceção: os sentidos

- **Visão:** um cone à frente do guarda, que as paredes tapam. Agachado, o jogador só é visto a 60 % da distância normal.
- **Audição:** cada ação tem um alcance de ruído. As paredes abafam-no para metade.
- **Memória:** o guarda lembra-se do último sítio onde viu o jogador e em que direção ele ia. Ao fim de algum tempo, esquece.
- **Alarme:** quando um guarda avisa, os que estão perto também ficam a saber.

O guarda **não faz batota**: não sabe onde está o jogador, só sabe o que viu ou ouviu. A cor do cone mostra o que ele sente: verde = calmo, amarelo = desconfiado, vermelho = detetou.

Código: [`perception.gd`](scripts/ai/perception/perception.gd)

### 5. Flocking: os pombos

Cada pombo só olha para os vizinhos e segue três regras: **não chocar** (Separation), **ir na mesma direção** (Alignment) e **ficar perto** (Cohesion). Ninguém comanda o bando; ele aparece sozinho.

![Demo 4: o círculo amarelo mostra os vizinhos que um pombo tem em conta](documentation/imagens/demo_flocking.png)

Quando um pombo se assusta, assusta os que estão à volta, e o susto espalha-se pelo bando.

Código: [`bird.gd`](scripts/ai/group_behavior/bird.gd)

### 6. Esquadrão: trabalhar em equipa

O líder calcula o caminho e os três seguidores mantêm a formação em V. Se um deles ficar para trás de uma parede, usa o A\* para recuperar o lugar. E os quatro **partilham o que veem**: se um encontra o jogador, todos ficam a saber.

![Demo 5: o esquadrão a caminho, em formação](documentation/imagens/demo_esquadrao.png)

Código: [`squad.gd`](scripts/ai/group_behavior/squad.gd)

### 7. Behavior Tree: o cérebro do Elite

O Elite percorre uma lista de prioridades, de cima para baixo, e faz a primeira que se aplicar:

1. Estou muito ferido? → **fugir e recuperar**
2. Vejo o jogador e há colegas perto? → **pedir reforços**
3. Vejo o jogador? → **atacar**, se estiver perto; **flanquear**, se um colega já o persegue; senão, **perseguir**
4. Lembro-me de onde ele estava? → **ir lá ver**
5. Ouvi alguma coisa? → **investigar**
6. Nada disto? → **patrulhar**

![Demo 6: a árvore à direita mostra, em direto, o que o Elite está a decidir](documentation/imagens/demo_behavior_tree.png)

**FSM ou Behavior Tree?** Usámos as duas de propósito, para as comparar. A FSM é mais simples de perceber, mas cada estado novo obriga a pensar em todas as ligações. Na Behavior Tree basta encaixar um ramo no nível de prioridade certo.

Código: [`elite_guard.gd`](scripts/ai/behavior_tree/elite/elite_guard.gd)

### 8. Aprendizagem

**No jogo: dificuldade adaptativa.** O jogo observa como a pessoa se safa. Se for apanhada muitas vezes, os guardas passam a ver menos longe e a reagir mais devagar; se passar despercebida, ficam mais atentos. O ajuste fica guardado de uma partida para a outra. São regras simples de ajuste, e não aprendizagem automática em sentido estrito.

**Na Demo 7: Q-learning.** Aqui há mesmo aprendizagem por reforço. Um agente começa sem saber nada e recebe só prémios e castigos (+10 por chegar à saída, −10 por ser apanhado). Ao fim de muitas tentativas descobre sozinho um caminho seguro.

![Demo 7: depois do treino, as setas mostram o caminho que o agente aprendeu](documentation/imagens/demo_qlearning.png)

Código: [`difficulty_manager.gd`](scripts/ai/learning/difficulty_manager.gd) · [`q_learner.gd`](scripts/ai/learning/q_learner.gd)

---

## Como correr

1. Instalar o [Godot](https://godotengine.org/download), versão **4.3 ou mais recente** (edição normal, não a .NET). O projeto foi testado nas versões 4.3 e 4.7.2.
2. Descarregar este repositório: botão verde **Code → Download ZIP**, e extrair.
3. No Godot: **Importar** → escolher o ficheiro `project.godot`.
4. Carregar em **F5**. Abre o menu, de onde se entra no jogo ou em qualquer demo.

### Teclas

| Tecla | Ação | | Tecla | Ajuda visual |
|---|---|---|---|---|
| WASD ou setas | mover | | F1 | o que os guardas veem |
| Shift | correr | | F2 | caminhos calculados |
| Ctrl ou C | agachar | | F3 | forças do steering |
| Espaço | taser | | F4 | estado de cada NPC |
| Q ou botão direito | atirar pedra | | F5 | grelha do A\* |
| Tab | afastar/aproximar a câmara | | R / Esc | recomeçar / menu |

---

## Roteiro de 10 minutos para avaliar

| Tempo | O que abrir | O que observar |
|---|---|---|
| 2 min | **Demo 1**: trocar entre *Seek*, *Arrive* e *Pursuit* | O *Arrive* trava antes do alvo; o *Pursuit* corta o caminho |
| 1 min | **Demo 2**: trocar a heurística para *Dijkstra* | O número de nós explorados dispara |
| 2 min | **Demo 3**: entrar e sair do cone de visão | O estado e o histórico mudam no painel |
| 1 min | **Demo 4**: mover o rato depressa contra o bando | O susto passa de uns pombos para os outros |
| 1 min | **Demo 6**: carregar em *Ferir o Elite* duas vezes | "Sobreviver" passa à frente de tudo |
| 1 min | **Demo 7**: carregar em *Treinar 500 episódios* | As setas organizam-se num caminho até à saída |
| 2 min | **Jogar** com as ajudas visuais ligadas | Tudo a funcionar ao mesmo tempo |

## Como sabemos que funciona

O projeto tem um teste automático que joga sozinho: faz barulho, deixa-se ver, esconde-se, fere guardas, apanha os documentos e confirma se a IA reage como deve. São **41 verificações**.

```
godot --headless --path . res://tests/smoke_test.tscn --fixed-fps 60
```

Este teste apanhou erros a sério. Um exemplo: o esquadrão ficava preso nas portas estreitas, porque o *Wall Avoidance* via parede dos dois lados e o empurrava para trás. Solução: enquanto segue um caminho do A\*, que já evita as paredes, esse comportamento desliga-se.

## O que ficou de fora, e porquê

- **O Q-learning não controla os inimigos do jogo**, só a Demo 7. Numa partida de poucos minutos não há tentativas suficientes para aprender algo útil. A forma de o ligar ao Elite está descrita na [arquitetura](documentation/02_ARQUITETURA_IA.md).
- **Não usámos o NavigationAgent2D** do Godot. Como o mapa já é uma grelha, o A\* em grelha é mais simples de explicar e de mostrar.
- **Há um só nível e não há som.** A prioridade foi a IA.
- **O equilíbrio da dificuldade** ainda precisa de ser afinado com mais jogadores.

## Como está organizado

```
scenes/          cenas do Godot: menu, nível, personagens e as 7 demos
scripts/
  ai/            toda a inteligência artificial, uma pasta por tema
    steering/        pathfinding/     fsm/          behavior_tree/
    perception/      group_behavior/  learning/     agents/
  player/  world/  items/  ui/  managers/  demos/
tests/           teste automático
documentation/   documentos e imagens
```

## Para saber mais

| Documento | Conteúdo |
|---|---|
| [1. Decisão e design](documentation/01_DECISAO_E_DESIGN.md) | Comparação das seis ideias e regras do jogo |
| [2. Arquitetura de IA](documentation/02_ARQUITETURA_IA.md) | Fórmulas, diagramas e detalhes de cada algoritmo |
| [3. Roadmap e equipas](documentation/03_ROADMAP_E_EQUIPAS.md) | Plano de 7 semanas e divisão da turma |
| [4. Guia de testes](documentation/04_GUIA_TESTES.md) | O que deve acontecer em cada situação |
| [5. Guia técnico](documentation/05_GUIA_TECNICO.md) | Como as cenas e os scripts se ligam; como criar um nível novo |

**Referências:** Craig Reynolds, *Steering Behaviors for Autonomous Characters* (1999) · Mat Buckland, *Programming Game AI by Example* (2005) · [documentação do Godot](https://docs.godotengine.org)
