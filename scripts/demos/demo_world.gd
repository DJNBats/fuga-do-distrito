class_name DemoWorld
extends World
## Base das demos que usam um mapa ASCII (FSM, Esquadrão, Behavior Tree):
## mapa pequeno visto por inteiro (câmara fixa), jogador invulnerável e painel lateral.

var panel: DemoPanel


func _ready() -> void:
	super._ready()
	if player != null:
		player.invulnerable = true
		if player.camera != null:
			player.camera.enabled = false
	panel = DemoPanel.new()
	add_child(panel)
	_build_panel()


## Substituído por cada demo.
func _build_panel() -> void:
	pass


