extends Node
## EventBus (autoload) — barramento global de eventos.
##
## Permite que sistemas desacoplados comuniquem sem referências diretas.
## Exemplos: o jogador emite um ruído -> todos os NPCs com audição recebem;
## um guarda dá o alarme -> o esquadrão de reforço é ativado.
##
## Uso:  EventBus.noise_emitted.emit(global_position, 200.0, self)
##       EventBus.noise_emitted.connect(_on_noise)

## Um ruído foi produzido no mundo (passos a correr, pedra atirada, pombos a fugir...).
signal noise_emitted(position: Vector2, radius: float, source: Node)

## Um NPC deu o alarme geral numa posição (todos os guardas ficam alerta).
signal alarm_raised(position: Vector2, source: Node)

## Um NPC pediu reforços para uma posição (ativa o esquadrão).
signal reinforcements_requested(position: Vector2, requester: Node)

## Um NPC viu o jogador (útil para HUD, estatísticas e dificuldade adaptativa).
signal player_spotted(by: Node, position: Vector2)

## Um NPC perdeu o rasto do jogador.
signal player_lost(by: Node, last_known_position: Vector2)

## O jogador recolheu um item.
signal item_collected(collected: int, required: int)

## A vida do jogador mudou.
signal player_health_changed(current: float, maximum: float)

## Um NPC foi atingido pelo jogador (taser).
signal npc_damaged(npc: Node, current: float, maximum: float)

## Fim do jogo (vitória ou derrota).
signal game_finished(victory: bool)

## As definições de debug mudaram (para redesenhar overlays).
signal debug_settings_changed
