class_name SquadMember
extends EnemyBase
## Membro do Esquadrão de Reforço. A decisão de grupo é tomada pelo Squad
## (coordenador); o membro só decide sozinho quando está muito ferido (foge).

var squad: Squad = null
var is_leader: bool = false
## Posição na formação, no espaço local do líder (x = frente, y = lado).
var formation_offset: Vector2 = Vector2.ZERO
## Verdadeiro enquanto o Squad o mandou perseguir o jogador.
var engaging: bool = false


func _update_ai(delta: float) -> void:
	if squad != null:
		squad.update_member(self, delta)


func is_engaging_player() -> bool:
	return engaging


func _draw_body() -> void:
	super._draw_body()
	if is_leader:
		# Líder: marca em forma de estrela/losango.
		var s := 5.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, -radius - 10), Vector2(s, -radius - 5),
			Vector2(0, -radius), Vector2(-s, -radius - 5)]), Color(1, 0.85, 0.2))
