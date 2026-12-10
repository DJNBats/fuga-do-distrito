# 4. Guia de Testes (como verificar cada funcionalidade)

Abrir o projeto no Godot 4.3+ e carregar em **F5** (cena principal = menu). Teclas de debug em qualquer cena: **F1** perceção · **F2** caminhos · **F3** vetores de steering · **F4** etiquetas de estado · **F5** grelha.

## Demos (menu → coluna da direita)

| # | Cena | Teste | Resultado esperado |
|---|---|---|---|
| 1 | Steering | Cenário *Seek* e mover o rato | O agente vermelho acelera em direção ao rato; o vetor vermelho aponta para o alvo |
| 1 | | *Arrive* | Abranda ao entrar no raio de travagem e pára no rato sem oscilar |
| 1 | | *Flee* com o rato perto ou longe | Foge só dentro da distância de pânico (slider) |
| 1 | | *Pursuit* | Interceta o verde à frente dele, não atrás |
| 1 | | *Evasion* | Foge do verde (que o persegue), antecipando a direção dele |
| 1 | | *Wander* | Trajetória suave e aleatória; o círculo e o ponto amarelo ficam visíveis com F3 |
| 1 | | *Obstacle Avoidance* | Contorna os caixotes; a caixa laranja cresce com a velocidade |
| 1 | | *Wall Avoidance* (rato do outro lado de uma parede) | Encosta-se e desliza ao longo da parede, sem a atravessar |
| 1 | | *Path Following* | Percorre o circuito em loop |
| 1 | | *Offset Pursuit* | Três agentes mantêm o V atrás do verde |
| 1 | | *Flocking* e mexer nos pesos | Com menos Separation os agentes juntam-se mais; com menos Cohesion o bando fica mais solto |
| 2 | Pathfinding | Clicar em vários destinos com cada heurística | Dijkstra explora mais nós do que Octile; o custo é igual com w = 1 |
| 2 | | w = 3 | Explora muito menos nós; o caminho pode deixar de ser ótimo |
| 2 | | "Destino segue o rato" | O caminho recalcula-se enquanto o agente anda |
| 2 | | Desenhar uma parede no caminho (Shift + arrastar) | O caminho contorna a parede ao soltar |
| 3 | FSM + Perceção | Entrar no cone e sair logo | A barra amarela sobe e desce; o guarda passa a INVESTIGATE se a suspeita passar 50 % |
| 3 | | Ficar no cone | CALL REINFORCEMENTS → CHASE → ATTACK |
| 3 | | Fugir e esconder atrás de uma parede | CHASE → SEARCH (vai onde o jogador foi visto + previsão) → RETURN TO POST → PATROL |
| 3 | | Atirar uma pedra (botão direito) | INVESTIGATE na posição da pedra |
| 3 | | "Ferir guarda" 3× | FLEE; recupera vida longe do jogador e depois regressa ao posto |
| 3 | | Agachar (Ctrl) atrás do guarda | Não é ouvido; o alcance de visão efetivo baixa para 60 % |
| 4 | Flocking | Mover o rato depressa junto do bando | O susto propaga-se aos vizinhos, que dispersam, e o bando reagrupa |
| 5 | Esquadrão | Clicar num ponto distante | O líder usa A* e os seguidores vão em V; ao chegar fazem SEARCH em grupo e depois RETURN |
| 5 | | Ficar visível perto do esquadrão | Todos passam a ENGAGE (perceção partilhada) |
| 6 | Behavior Tree | Ser visto | O ramo "Pedir reforços" fica ▶ uma vez e depois "Combater" |
| 6 | | Ser perseguido pelo guarda vermelho | O Elite mostra "Flanquear" e tenta cortar o caminho |
| 6 | | "Ferir o Elite" | "Sobreviver" interrompe tudo até a vida voltar aos 70 % |
| 7 | Q-Learning | Velocidade 500 e esperar | A taxa de sucesso tende para mais de 90 % e as setas formam um caminho até G |

## Jogo completo

| Teste | Esperado |
|---|---|
| Correr perto dos pombos | Os pombos levantam voo e os guardas próximos vêm investigar |
| Apanhar os 3 documentos e entrar na extração | Ecrã "MISSÃO CUMPRIDA" com estatísticas |
| Morrer | Ecrã "APANHADO!"; R recomeça |
| Ganhar 2 vezes seguidas (dificuldade adaptativa ligada) | No menu, o "offset aprendido" sobe e a visão e a reação dos guardas melhoram |
| Ser detetado muitas vezes em 20 s | O "offset ao vivo" desce (visível na HUD) |
| Guarda ferido no jogo | Foge e pede reforços; o esquadrão sai do quartel em formação |

## Teste automático (regressão)
`tests/smoke_test.tscn` carrega o nível e todas as demos sem janela e verifica 41 comportamentos de IA:
- patrulha e ruído → INVESTIGATE;
- deteção → CALL_REINFORCEMENTS → CHASE e esquadrão ativado;
- jogador perdido → SEARCH;
- vida baixa → FLEE;
- BT do Elite ativa;
- susto dos pombos propagado, com ruído;
- itens recolhidos → vitória;
- os 11 cenários de steering;
- heurísticas do A*;
- ciclo DEPLOY → SEARCH → RETURN → IDLE do esquadrão em formação;
- convergência do Q-learning.

Correr antes de cada merge:

```
godot --headless --path . res://tests/smoke_test.tscn --fixed-fps 60
```

Termina com código 0 se tudo passar e mostra `[PASS]`/`[FAIL]` por verificação. O teste repõe a aprendizagem da dificuldade adaptativa no fim.

## Teste de desempenho
Duplicar guardas no mapa (por exemplo, acrescentar `6`, `7`, `8` ao ASCII) e confirmar 60 FPS. Ver *Debugger → Monitors → FPS* no editor.
